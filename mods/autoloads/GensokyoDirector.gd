extends Node
## 绘卷按自动加载脚本的文件名（也是节点名）路由 F12。配置文件另用蛇形名。
const MOD_ID: String = "GensokyoDirector"
const CFG_META: String = "_gensokyo_director_cfg"
const PRIORITY: int = 975
const Store = preload("res://mods/gensokyo_director/store.gd")
const World = preload("res://mods/gensokyo_director/world.gd")
const Notes = preload("res://mods/gensokyo_director/notes.gd")
const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const OPT_META: Array[Dictionary] = [
	{"key": "enabled", "title": "启用导演", "desc": "关闭后不介入回合。", "default": true},
	{"key": "frequency", "title": "来访频率", "desc": "控制游戏内冷却与每日上限。", "default": "medium", "values": ["low", "medium", "high"]},
	{"key": "debug_force_next", "title": "测试下一次", "desc": "仅在合法时段触发一次。", "default": false, "hidden": true},
	{"key": "debug_card_id", "title": "指定样卡", "desc": "留空则不指定。", "default": "", "hidden": true},
]

var _store: Store = Store.new()
var _mm: Node
var _world_epoch: int = 0
var _epoch_reason: String = ""
var _world_key: String = ""
var _last: Dictionary = {}
var _bound_tables: Dictionary = {}
var _director_visitors: Dictionary = {}
var _live_entries: Dictionary = {}  # cid -> 每张物理表的原始条目与签名。
var _turn_token: int = 0
var _settled_token: int = 0
var _turn_epoch: int = 0
var _turn_skip: String = ""
var _pending_pick: Dictionary = {}
var _departure: Array[String] = []
var _stays: Dictionary = {}  # 与独立槽位共用；姓名不落盘。
var _offered: Array = []
var _sidebar: Panel
var _button: Button
var _hidden_by_framework: bool = false
var _tick: float = 0.0

func _ready() -> void:
	set_process(false)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var mm: Node = get_node_or_null("/root/ModManagerUI")
	if mm == null or not mm.has_method("get_bus_version") or str(mm.call("get_bus_version")) != "2.0":
		return
	for method: String in ["register_pb_turn_hook", "register_gs_turn_hook", "is_mod_disabled", "unregister_mod_hooks"]:
		if not mm.has_method(method):
			return
	_mm = mm
	mm.call("register_pb_turn_hook", MOD_ID, _on_pb_turn, PRIORITY)
	mm.call("register_gs_turn_hook", MOD_ID, _on_gs_turn, PRIORITY)
	set_process(true)
	if _enabled():
		print("【幻想乡动势】已接入绘卷总线 2.0")
		_store.log_line("bus_ready")
		_store.content(Content.EVENTS)
		_store.content(Content.CHARACTERS)
		_monitor()

func _exit_tree() -> void:
	if is_instance_valid(_mm):
		_mm.call("unregister_mod_hooks", MOD_ID)
		if get_tree().root.has_meta(CFG_META):
			get_tree().root.remove_meta(CFG_META)
	if is_instance_valid(_sidebar):
		if _sidebar.get_parent() != null:
			_sidebar.get_parent().remove_child(_sidebar)
		_sidebar.queue_free()

func _enabled() -> bool:
	if not is_instance_valid(_mm) or _mm.call("is_mod_disabled", MOD_ID):
		return false
	var cfg: Dictionary = _store.read_options(OPT_META, true)
	var root: Window = get_tree().root
	if root.get_meta(CFG_META, {}) != cfg:
		root.set_meta(CFG_META, cfg.duplicate())
	return cfg.enabled

func _presence_tables() -> Dictionary:
	var tables := {}
	for side: String in ["sm", "gs"]:
		var host := get_node_or_null("/root/ScheduleManager" if side == "sm" else "/root/GameState")
		if host != null and "scene_presence_overrides" in host:
			var value: Variant = host.get("scene_presence_overrides")
			if value is Dictionary:
				tables[side] = value
	return tables

static func _has_table(tables: Dictionary, table: Dictionary) -> bool:
	for current: Dictionary in tables.values():
		if is_same(current, table):
			return true
	return false

static func _tables_replaced(previous: Dictionary, tables: Dictionary) -> bool:
	# 同时支持两侧时，单侧换引用不能证明读档；保留同一物理表即仍有连续性。
	var replaced := false
	for side: String in tables:
		if _has_table(previous, tables[side]):
			return false
		replaced = replaced or previous.has(side)
	return replaced

static func _has_presence(tables: Dictionary, cid: String) -> bool:
	for table: Dictionary in tables.values():
		if table.has(cid):
			return true
	return false

static func _signature(value: Variant) -> String:
	# 用同一 JSON 表示比较原版条目，账本不保存原始地点文本。
	return JSON.stringify(JSON.parse_string(JSON.stringify(value))).md5_text()

func _bind_entry(cid: String, table: Dictionary, signature: String) -> void:
	var bindings: Array = _live_entries.get_or_add(cid, [])
	for binding: Dictionary in bindings:
		if is_same(binding.table, table):
			return
	bindings.append({"table": table, "entry": table[cid], "signature": signature})

static func _matches(binding: Dictionary, cid: String) -> bool:
	var table: Dictionary = binding.table
	return table.has(cid) and is_same(table[cid], binding.entry) and _signature(table[cid]) == binding.signature

func _has_live_visit(cid: String) -> bool:
	for binding: Dictionary in _live_entries.get(cid, []):
		if _has_table(_bound_tables, binding.table) and _matches(binding, cid):
			return true
	return false

func _erase_owned(cid: String) -> void:
	for binding: Dictionary in _live_entries.get(cid, []):
		if _matches(binding, cid):
			binding.table.erase(cid)
	_live_entries.erase(cid)

func _name_for(cid: String) -> String:
	var db: Node = get_node_or_null("/root/CardDB")
	if db != null and db.get("characters") is Dictionary and db.characters.get(cid) is Dictionary:
		return World.display_name(db.characters[cid], cid)
	return cid

func _departed_name(cid: String) -> void:
	var full := _name_for(cid)
	if full not in _departure:
		_departure.append(full)

func _release(cid: String, why: String, stamp: Dictionary, notify: bool = true) -> void:
	if not _director_visitors.has(cid):
		return
	_erase_owned(cid)
	var replaced := _has_presence(_bound_tables, cid)
	_director_visitors.erase(cid)
	_stays.erase(cid)
	_store.close_visit(_store.slot(_world_key), cid, stamp)
	_store.dirty = true
	if _pending_pick.get("cid") == cid:
		_pending_pick = {}
	if notify and not replaced:
		_departed_name(cid)
	_update_button()
	_store.log_line("cleanup " + why + (" foreign_replacement" if replaced else ""))

func _release_all(why: String, stamp: Dictionary, notify: bool = true) -> void:
	for cid: String in _director_visitors.keys():
		_release(cid, why, stamp, notify)

func _reset_notes() -> void:
	_pending_pick = {}
	_departure = []
	_offered = []

func _adopt_loaded(s: Dictionary, previous_tables: Dictionary, notify: bool) -> void:
	var bucket: Dictionary = _store.slot(_world_key)
	var prior := _director_visitors.keys()
	for cid: String in prior:
		_erase_owned(cid)
	_store.trim(bucket, s.total, s.hist)
	_director_visitors = bucket.visitors
	bucket.stays = {}
	_stays = bucket.stays
	# 读档可重建覆盖表。只在新表上从该世界未告辞的记录恢复绑定，
	# 原表中被替换过的同名条目不能因读档而重新认领。
	if not _director_visitors.is_empty():
		_director_visitors.clear()
		_store.dirty = true
	for i: int in range(bucket.records.size() - 1, -1, -1):
		var r: Dictionary = bucket.records[i]
		if r.has("presence") and not r.has("left") and not _director_visitors.has(r.cid):
			_director_visitors[r.cid] = r.presence
			var sources: Dictionary = r.get("presence_sources", {"sm": r.presence})
			for side: String in sources:
				var table: Variant = _bound_tables.get(side)
				if table is Dictionary and not _has_table(previous_tables, table) and table.get(r.cid) is Dictionary and _signature(table[r.cid]) == sources[side]:
					_bind_entry(r.cid, table, sources[side])
	_release_all("load", s, notify)
	if notify:
		for cid: String in prior:
			if not _has_presence(_bound_tables, cid):
				_departed_name(cid)

func _observe(s: Dictionary, move_signal: bool = false) -> String:
	if not _store.load_state():
		return "state_unwritable"
	if s.is_empty():
		return "R8 bad_game_state"
	var previous_tables := _bound_tables
	_bound_tables = _presence_tables()
	var reason: String = ""
	if _world_epoch == 0 or s.key != _world_key:
		var first: bool = _world_epoch == 0
		if not _world_key.is_empty():
			_release_all("switch_world", _last, false)
		_reset_notes()
		_director_visitors = {}
		_world_epoch += 1
		_world_key = s.key
		if s.created:
			var returning: bool = _store.worlds.has(_world_key)
			_adopt_loaded(s, previous_tables, first and returning)
			if not first or returning:
				reason = "R7 load_or_switch"
		else:
			reason = "R1 not_created"
		_epoch_reason = reason
	elif not s.created:
		return "R1 not_created"
	else:
		var moved: bool = move_signal or s.location != _last.location
		# 绝对时刻倒退一定是回档；正常换区可同时换表和重置局部历史。
		if s.total < _last.total or (not moved and (World.history_discontinuity(_last, s) or _tables_replaced(previous_tables, _bound_tables))):
			_reset_notes()
			_adopt_loaded(s, previous_tables, true)
			_world_epoch += 1
			reason = "R7 reload"
			_epoch_reason = reason
		elif moved or s.spot != _last.spot:
			_pending_pick = {}
			_release_all("move", s)
			reason = "R7 moved"
		else:
			for cid: String in _director_visitors.keys():
				if not _has_live_visit(cid):
					_release(cid, "schedule_ended", s)
	_last = s
	if _store.dirty and not _store.flush():
		return "state_unwritable"
	return reason

func _on_pb_turn(payload: Dictionary, _player_action: String) -> Dictionary:
	if not _enabled():
		return payload
	_turn_token += 1
	var s: Dictionary = World.sample(get_node_or_null("/root/GameState"))
	_turn_skip = _observe(s)
	_turn_epoch = _world_epoch
	var pick := _pending_pick
	var departed := _departure
	_reset_notes()
	if s.is_empty() or not s.created or _turn_skip == "state_unwritable":
		return payload
	var due := {}
	if not _turn_skip.is_empty() or World.private_scene(s) or s.portraits.size() >= 3:
		pick = {}
	else:
		for cid: String in _stays:
			if _stays[cid].due:
				due[cid] = _name_for(cid)
	var note := Notes.compose(payload, pick, departed, due)
	_offered = note.offered
	return note.payload

func _on_gs_turn(ai: Dictionary) -> void:
	if not _enabled():
		return
	if _settled_token == _turn_token:
		return
	_settled_token = _turn_token
	var s: Dictionary = World.sample(get_node_or_null("/root/GameState"))
	# 旧回合的移动信号不能解释新基线，也不能驱动清场或抽卡。
	var moved := _turn_epoch == _world_epoch and (World.move_signal(ai.get("force_move_to")) or World.move_signal(ai.get("voluntary_move_to")))
	var reason := _observe(s, moved)
	if _turn_epoch != _world_epoch:
		if reason != "state_unwritable":
			reason = _epoch_reason if not _epoch_reason.is_empty() else "R7 stale_world"
	elif reason.is_empty():
		reason = _turn_skip
	if not reason.is_empty():
		_store.log_turn("skip " + reason, {})
		return
	var flow: Variant = ai.get("chat_flow_control", {})
	var left: Variant = flow.get("departed_chars", []) if flow is Dictionary else null
	if left is Array:
		for cid: Variant in left:
			if cid is String:
				_release(cid, "departed", _last)
	else:
		reason = "bad_departure_data"
	if reason.is_empty():
		reason = World.red_line(s, ai)
	var excluded: Array = left.duplicate() if left is Array else []
	if reason.is_empty():
		for cid: String in _offered:
			_release(cid, "farewell", s)
			excluded.append(cid)
		# 新到场的人不在这里：从其第一轮完整对白的结算开始计时。
		for cid: String in _stays:
			var stay: Dictionary = _stays[cid]
			if not stay.due:
				stay.turns += 1
				stay.due = Rules.should_leave(s, cid, stay.turns, stay.budget)
				_store.dirty = true
	if _store.dirty and not _store.flush():
		reason = "state_unwritable"
	var trace := {}
	if reason.is_empty():
		reason = _try_event(s, excluded, trace)
	_store.log_turn("skip " + reason if not reason.is_empty() else "trigger " + str(_pending_pick.card.id), trace)

func _arrival_diagnostics(card: String, cid: String, returned: String) -> String:
	var fields := "card=%s cid=%s ret=%s" % [card, "-" if cid.is_empty() else cid, returned]
	for side: String in ["sm", "gs"]:
		var table: Variant = _bound_tables.get(side)
		var has_table: bool = table is Dictionary
		fields += " %s_tbl=%s %s_has=%s %s_n=%d" % [side, has_table, side, has_table and not cid.is_empty() and table.has(cid), side, table.size() if has_table else 0]
	return fields + " same_tbl=" + str(_bound_tables.size() == 2 and is_same(_bound_tables.sm, _bound_tables.gs))

func _set_force(value: bool) -> bool:
	var cfg: Dictionary = _store.options
	var old: bool = cfg.debug_force_next
	cfg.debug_force_next = value
	if not _store.save_options():
		cfg.debug_force_next = old
		return false
	get_tree().root.set_meta(CFG_META, cfg.duplicate())
	return true

func _try_event(s: Dictionary, left: Array, trace: Dictionary) -> String:
	var bucket: Dictionary = _store.slot(_world_key)
	var cfg: Dictionary = _store.options
	var reason := Rules.pace_block(s, bucket.next_eligible_total_mins, Store.today(bucket, s.day), cfg.frequency)
	if not reason.is_empty():
		return reason
	var social := World.social(get_node_or_null("/root/GameState"), get_node_or_null("/root/CardDB"), _store.content(Content.CHARACTERS))
	if social.is_empty():
		return "R8 bad_social_state"
	var sm := get_node_or_null("/root/ScheduleManager")
	var snap := s.merged(social)
	snap.departed = left
	var reserved := {}
	for table: Dictionary in _bound_tables.values():
		reserved.merge(table)
	snap.reserved = reserved
	snap.can_arrive = not _bound_tables.is_empty() and sm != null and sm.has_method("try_sync_npc_arrival")
	var pool := Rules.build_pool(snap, bucket, _store.content(Content.EVENTS))
	trace.merge(pool)
	var result := Rules.draw(pool, Rules.seed_for(s), cfg.debug_force_next, cfg.debug_card_id)
	if result.has("reason"):
		return result.reason
	var pick: Dictionary = result.pick
	# 先落实隐藏开关的一次性消费，再请求到场。宿主拒绝或记账失败则归还。
	var forced: bool = cfg.debug_force_next
	if forced and not _set_force(false):
		return "config_unwritable"
	var cid: String = pick.cid
	var sources := {}
	if not cid.is_empty():
		var arrivals: Array[String] = [cid]
		var reply: Variant = sm.call("try_sync_npc_arrival", arrivals)
		_bound_tables = _presence_tables()
		# 返回值只用于诊断；不把宿主回执的正文、数值或对象写进日志。
		trace.arrival = _arrival_diagnostics(pick.card.id, cid, str(reply) if reply is bool else type_string(typeof(reply)))
		for side: String in _bound_tables:
			var table: Dictionary = _bound_tables[side]
			if table.get(cid) is Dictionary:
				sources[side] = _signature(table[cid])
				_bind_entry(cid, table, sources[side])
		if sources.is_empty():
			if forced:
				_set_force(true)
			return "arrival_unconfirmed"
		_director_visitors[cid] = sources.get("sm", sources.get("gs"))
		_stays[cid] = {"turns": 0, "budget": pick.budget, "due": false}
	else:
		trace.arrival = _arrival_diagnostics(pick.card.id, cid, "not_called")
	if not _store.record(bucket, s, pick, Rules.PACE[cfg.frequency][0], sources):
		if not cid.is_empty():
			_release(cid, "write_rollback", s, false)
		_store.flush()
		if forced:
			_set_force(true)
		return "state_unwritable"
	_pending_pick = pick
	_update_button()
	return ""

func _emergency_clear() -> void:
	if not _enabled():
		return
	_observe_between_hooks()
	_release_all("button", _last)
	if _store.dirty:
		_store.flush()
	_update_button()

func _process(delta: float) -> void:
	_tick += delta
	if _tick < 0.45:
		return
	_tick = 0.0
	if _enabled():
		_monitor()
	elif is_instance_valid(_sidebar):
		_sidebar.hide()

func _monitor() -> void:
	_observe_between_hooks()
	_ensure_panel()

func _observe_between_hooks() -> void:
	var change := _observe(World.sample(get_node_or_null("/root/GameState")))
	# 读档已换代；移动只转交给已经发出去、尚未结算的回合。
	if change == "R7 moved" and _turn_token != _settled_token:
		_turn_skip = change

func _ensure_panel() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	if is_instance_valid(_sidebar) and _sidebar.is_inside_tree() and scene.is_ancestor_of(_sidebar):
		_update_button()
		return
	var right: VBoxContainer = scene.find_child("RightPanel", true, false) as VBoxContainer
	if right == null:
		return
	_sidebar = Panel.new()
	_sidebar.name = "GensokyoDirectorEmergency"
	_sidebar.clip_contents = true
	_sidebar.custom_minimum_size = Vector2(0, 36)
	_sidebar.mouse_filter = Control.MOUSE_FILTER_PASS
	right.add_child(_sidebar)
	_button = Button.new()
	_button.text = "清空临时在场"
	_button.tooltip_text = "只请走导演带来的临时来访者，保留其他角色。"
	_button.clip_text = true
	_button.mouse_filter = Control.MOUSE_FILTER_PASS
	_sidebar.add_child(_button)
	_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_button.pressed.connect(_emergency_clear)
	_update_button()

func _update_button() -> void:
	if is_instance_valid(_sidebar):
		_sidebar.visible = not _hidden_by_framework
		_button.disabled = _director_visitors.is_empty()

func set_external_hide_ui(hide_entry: bool) -> void:
	_hidden_by_framework = hide_entry
	if is_instance_valid(_sidebar):
		_sidebar.visible = not hide_entry and _enabled()
