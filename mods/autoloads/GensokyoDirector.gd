extends Node
## 绘卷按自动加载脚本的文件名（也是节点名）路由 F12。配置文件另用蛇形名。
const MOD_ID: String = "GensokyoDirector"
const CFG_META: String = "_gensokyo_director_cfg"
const PRIORITY: int = 975
const Store = preload("res://mods/gensokyo_director/store.gd")
const World = preload("res://mods/gensokyo_director/world.gd")
const Notes = preload("res://mods/gensokyo_director/notes.gd")
const PACE: Dictionary = {"low": [360, 1], "medium": [180, 2], "high": [90, 3]}
const OPT_META: Array[Dictionary] = [
	{"key": "enabled", "title": "启用导演", "desc": "关闭后不介入回合。", "default": true},
	{"key": "frequency", "title": "来访频率", "desc": "控制游戏内冷却与每日上限。", "default": "medium", "values": ["low", "medium", "high"]},
	{"key": "debug_force_next", "title": "测试下一次", "desc": "仅在合法时段触发一次。", "default": false, "hidden": true},
	{"key": "debug_card_id", "title": "指定样卡", "desc": "留空则不指定。", "default": "", "hidden": true},
]

var _store: Store = Store.new()
var _mm: Node
var _world_epoch: int = 0
var _world_key: String = ""
var _last: Dictionary = {}
var _bound_table: Variant = null
var _director_visitors: Dictionary = {}
var _live_entries: Dictionary = {}  # 同一覆盖表内，区分同值但已被外部替换的对象。
var _turn_token: int = 0
var _settled_token: int = 0
var _turn_epoch: int = 0
var _turn_skip: String = ""
var _boundary: String = ""
var _pending_card: String = ""
var _departure: bool = false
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

func _overrides() -> Variant:
	var sm: Node = get_node_or_null("/root/ScheduleManager")
	if sm != null and "scene_presence_overrides" in sm:
		var v: Variant = sm.get("scene_presence_overrides")
		if v is Dictionary:
			return v
	return null

static func _signature(value: Variant) -> String:
	# 用同一 JSON 表示比较原版条目，账本不保存原始地点文本。
	return JSON.stringify(JSON.parse_string(JSON.stringify(value))).md5_text()

func _matches(table: Dictionary, cid: String, signature: String) -> bool:
	return (not _live_entries.has(cid) or is_same(table[cid], _live_entries[cid])) and _signature(table[cid]) == signature

func _erase_owned(table: Variant, cid: String, signature: String) -> bool:
	if table is Dictionary and table.has(cid) and _matches(table, cid, signature):
		table.erase(cid)
		return true
	return false

func _release(cid: String, why: String, stamp: Dictionary, notify: bool = true) -> void:
	if not _director_visitors.has(cid):
		return
	var signature: String = _director_visitors[cid]
	var replaced: bool = _bound_table is Dictionary and _bound_table.has(cid) and not _matches(_bound_table, cid, signature)
	_erase_owned(_bound_table, cid, signature)
	_director_visitors.erase(cid)
	_live_entries.erase(cid)
	_store.close_visit(_store.slot(_world_key), cid, stamp)
	_store.dirty = true
	if _pending_card == Notes.VISIT:
		_pending_card = ""
	if notify and not replaced:
		_departure = true
	_update_button()
	_store.log_line("cleanup " + why + (" foreign_replacement" if replaced else ""))

func _release_all(why: String, stamp: Dictionary, notify: bool = true) -> void:
	for cid: String in _director_visitors.keys():
		_release(cid, why, stamp, notify)

func _reset_notes() -> void:
	_pending_card = ""
	_departure = false

func _adopt_loaded(s: Dictionary, table: Variant, notify: bool) -> void:
	var bucket: Dictionary = _store.slot(_world_key)
	_store.trim(bucket, s.total, s.hist)
	_live_entries.clear()
	_director_visitors = bucket.visitors
	# 存档会重建整张覆盖表，还可能把早先已经告辞的人读回来。只认该时刻
	# 尚未告辞的历史来访，且核对原条目签名；不凭 ID 认领同名外部条目。
	if not _director_visitors.is_empty():
		_director_visitors.clear()
		_store.dirty = true
	_bound_table = table
	for r: Dictionary in bucket.records:
		if r.has("presence") and not r.has("left"):
			_director_visitors[r.cid] = r.presence
	_release_all("load", s, notify)

func _observe(s: Dictionary) -> String:
	if not _store.load_state():
		return "state_unwritable"
	if s.is_empty():
		return "R8 bad_game_state"
	var table: Variant = _overrides()
	var reason: String = ""
	if _world_epoch == 0 or s.key != _world_key:
		var first: bool = _world_epoch == 0
		if not _world_key.is_empty():
			_release_all("switch_world", _last, false)
		_reset_notes()
		_director_visitors = {}
		_world_epoch += 1
		_world_key = s.key
		_bound_table = table
		if s.created:
			var returning: bool = _store.worlds.has(_world_key)
			_adopt_loaded(s, table, first and returning)
			if not first or returning:
				reason = "R7 load_or_switch"
		else:
			reason = "R1 not_created"
	elif not s.created:
		return "R1 not_created"
	elif World.discontinuity(_last, s) or not is_same(_bound_table, table):
		_reset_notes()
		# 松开旧对象，不拿旧世界的字典引用去删新字典的键。
		if is_same(_bound_table, table):
			_release_all("reload", s)
		else:
			for cid: String in _director_visitors:
				if _erase_owned(_bound_table, cid, _director_visitors[cid]) and (not table is Dictionary or not table.has(cid)):
					_departure = true
		_adopt_loaded(s, table, true)
		reason = "R7 reload"
	elif s.location != _last.location or s.spot != _last.spot:
		_pending_card = ""
		_release_all("move", s)
		reason = "R7 moved"
	elif table is Dictionary:
		for cid: String in _director_visitors.keys():
			if not table.has(cid) or not _matches(table, cid, _director_visitors[cid]):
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
	if _turn_skip.is_empty():
		_turn_skip = _boundary
	_boundary = ""
	_turn_epoch = _world_epoch
	var card: String = _pending_card
	var departed: bool = _departure
	_reset_notes()
	if s.is_empty() or not s.created or _turn_skip == "state_unwritable":
		return payload
	if not _turn_skip.is_empty() or World.private_scene(s) or s.portraits.size() >= 3:
		card = ""
	return Notes.inject(payload, card, departed)

func _on_gs_turn(ai: Dictionary) -> void:
	if not _enabled():
		return
	if _settled_token == _turn_token:
		return
	_settled_token = _turn_token
	var s: Dictionary = World.sample(get_node_or_null("/root/GameState"))
	var reason: String = _observe(s)
	if reason.is_empty():
		reason = _boundary if not _boundary.is_empty() else _turn_skip
	_boundary = ""
	if _turn_epoch != _world_epoch or (not s.is_empty() and not s.created):
		_store.log_line("skip " + (reason if not reason.is_empty() else "R7 stale_world"))
		return
	var moved: bool = World.move_signal(ai.get("force_move_to")) or World.move_signal(ai.get("voluntary_move_to"))
	var flow: Variant = ai.get("chat_flow_control", {})
	var left: Variant = flow.get("departed_chars", []) if flow is Dictionary else null
	if moved:
		_pending_card = ""
		_release_all("move_signal", _last)
		reason = "R7 moved"
	elif left is Array:
		for cid: Variant in left:
			if cid is String:
				_release(cid, "departed", _last)
	else:
		reason = "bad_departure_data"
	if _store.dirty and not _store.flush():
		reason = "state_unwritable"
	if reason.is_empty():
		reason = World.red_line(s, ai)
	if reason.is_empty():
		reason = _try_event(s, left)
	if not reason.is_empty():
		_store.log_line("skip " + reason)

func _can_visit(s: Dictionary, left: Array) -> bool:
	var cid: String = Notes.CID
	var sm: Node = get_node_or_null("/root/ScheduleManager")
	if s.played == cid or cid in s.companions or s.portraits.has(cid) or cid in left:
		return false
	if _director_visitors.has(cid) or not _bound_table is Dictionary or _bound_table.has(cid):
		return false
	return sm != null and sm.has_method("try_sync_npc_arrival")

func _set_force(value: bool) -> bool:
	var cfg: Dictionary = _store.options
	var old: bool = cfg.debug_force_next
	cfg.debug_force_next = value
	if not _store.save_options():
		cfg.debug_force_next = old
		return false
	get_tree().root.set_meta(CFG_META, cfg.duplicate())
	return true

func _try_event(s: Dictionary, left: Array) -> String:
	var bucket: Dictionary = _store.slot(_world_key)
	var cfg: Dictionary = _store.options
	var pace: Array = PACE[cfg.frequency]
	if s.total < bucket.next_eligible_total_mins:
		return "cooldown"
	if Store.today(bucket, s.day) >= int(pace[1]):
		return "daily_limit"
	var legal: Array[String] = [Notes.SOUND]
	if _can_visit(s, left):
		legal.append(Notes.VISIT)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(_world_key + "|" + str(s.day) + "|" + str(s.mins) + "|" + str(s.hist))
	var card: String
	if cfg.debug_force_next and not cfg.debug_card_id.is_empty():
		card = cfg.debug_card_id
		if card not in legal:
			return "requested_card_ineligible"
	else:
		# 施工样卡等概率，额外一个不演出的签；没有 Phase 2 的打分或分池。
		var pick: int = rng.randi_range(0, legal.size() - 1 if cfg.debug_force_next else legal.size())
		if pick == legal.size():
			return "no_event"
		card = legal[pick]
	# 先落实隐藏开关的一次性消费，再请求到场。宿主拒绝或记账失败则归还。
	var forced: bool = cfg.debug_force_next
	if forced and not _set_force(false):
		return "config_unwritable"
	var cid: String = ""
	if card == Notes.VISIT:
		cid = Notes.CID
		var arrivals: Array[String] = [cid]
		get_node("/root/ScheduleManager").call("try_sync_npc_arrival", arrivals)
		var table: Variant = _overrides()
		if not table is Dictionary or not table.has(cid):
			if forced:
				_set_force(true)
			return "arrival_unconfirmed"
		_bound_table = table
		_director_visitors[cid] = _signature(table[cid])
		_live_entries[cid] = table[cid]
	if not _store.record(bucket, s, card, cid, pace[0]):
		if not cid.is_empty():
			_release(cid, "write_rollback", s, false)
		_store.flush()
		if forced:
			_set_force(true)
		return "state_unwritable"
	_pending_card = card
	_update_button()
	_store.log_line("trigger " + card)
	return ""

func _emergency_clear() -> void:
	if not _enabled():
		return
	var s: Dictionary = World.sample(get_node_or_null("/root/GameState"))
	var change: String = _observe(s)
	if not change.is_empty():
		_boundary = change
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
	var change: String = _observe(World.sample(get_node_or_null("/root/GameState")))
	if not change.is_empty():
		_boundary = change
	_ensure_panel()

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
