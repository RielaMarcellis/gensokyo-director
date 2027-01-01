extends Node

## 绘卷按自动加载脚本的文件名（也是节点名）路由 F12。配置文件另用蛇形名。
const MOD_ID: String = "GensokyoDirector"
const CFG_META: String = "_gensokyo_director_cfg"
const PB_PRIORITY := 975
const GS_PRIORITY := 1010
const Store = preload("res://mods/gensokyo_director/store.gd")
const World = preload("res://mods/gensokyo_director/world.gd")
const Notes = preload("res://mods/gensokyo_director/notes.gd")
const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const CharacterAdapter = preload("res://mods/gensokyo_director/character_adapter.gd")
const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const Types = preload("res://mods/gensokyo_director/director_types.gd")
const Rhythm = preload("res://mods/gensokyo_director/director_rhythm.gd")
const Admission = preload("res://mods/gensokyo_director/director_admission.gd")
const TasteBridge = preload("res://mods/gensokyo_director/taste_bridge.gd")
const WorldSignals = preload("res://mods/gensokyo_director/world_signals.gd")
const PublicLocker = preload("res://mods/gensokyo_director/public_locker.gd")
const WritebackGate = preload("res://mods/gensokyo_director/writeback_gate.gd")
const Governor = preload("res://mods/gensokyo_director/external_hook_governor.gd")
const DIRECTOR_VERSION: String = "1.7.1"
const VARIANT_MARKER_NAMES: Array[String] = ["personal", "public", "lite"]
const VARIANT_MARKER_DIR: String = Defaults.DEFAULTS_DIR + "/variant_markers"
const MAX_GRACE_TURNS: int = 2
const TRIP_CLEANUP_REASONS: Array[String] = [
	"button",
	"farewell",
	"departed",
	"move",
	"schedule_ended",
	"pb_dropped",
]
const FAREWELL_WORDS: Array[String] = ["再见", "告辞", "拜拜", "慢走", "先走了", "回去吧", "走吧", "早点休息", "失陪", "散了吧", "送客", "回头见", "下次见", "保重"]
const NON_ENGAGE_ACTIONS: Array[String] = ["睡觉", "入睡", "去睡", "休息", "离开", "前往", "移动", "出门", "回家", "返回"]
const SECOND_PERSON_TOKENS: Array[String] = ["你", "您", "妳"]
const OPT_META: Array[Dictionary] = [
	{ "key": "enabled", "title": "启用导演", "desc": "关闭后不介入回合。", "default": true },
	{
		"key": "frequency",
		"title": "来访频率",
		"desc": "控制来访频率与节奏门槛。",
		"default": "medium",
		"values": ["low", "medium", "high"],
	},
	{ "key": "debug_force_next", "title": "测试下一次", "desc": "仅在合法时段触发一次。", "default": false, "hidden": true },
	{ "key": "debug_card_id", "title": "指定样卡", "desc": "留空则不指定。", "default": "", "hidden": true },
]

## v1.2 Phase 1A：OPT_META 之后追加 Defaults.OPTION_DEFAULTS 的高级项（拥挤度、亲密放行、偏远区），面板不显示。
var _schema: Array[Dictionary] = _build_schema()


static func _build_schema() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(OPT_META)
	out.append_array(Store.option_schema())
	return out


var _store: Store = Store.new()
var _taste: TasteBridge = TasteBridge.new()
var _mm: Node
var _world_epoch: int = 0
var _ui_reload_nonce: int = 0
var _ui_reload_sig: String = ""
var _epoch_reason: String = ""
var _world_key: String = ""
var _last: Dictionary = {}
var _bound_tables: Dictionary = {}
var _director_visitors: Dictionary = {}
var _live_entries: Dictionary = {}  # cid -> 每张物理表的原始条目与签名。
var _visit_trips: Dictionary = {}  # cid -> 本次运行追加的 gd_visit 行程（内存态，不落盘）。
var _turn_token: int = 0
var _settled_token: int = 0
var _turn_epoch: int = 0
var _turn_skip: String = ""
var _turn_had_visit := false
var _pending_pick: Dictionary = {}
var _departure: Array[String] = []
var _stays: Dictionary = {}  # 与独立槽位共用；姓名不落盘。
var _offered: Array = []
## v1.2 UX：最近一个 GS 回合的跳过原因（只给面板显示原因后缀用，不落盘）。
var _last_skip: String = ""
## v1.2 UX：本回合 PB 观测前的地点基线，用来判断移动是否已经落到 GameState 上（arrival_draw 用）。
var _turn_origin: Dictionary = {}
var _ui: RefCounted = null
var _hidden_by_framework: bool = false
var _tick: float = 0.0
var _last_obs: Dictionary = {}
var _last_engaged_cid: String = ""
var _writeback: WritebackGate = WritebackGate.new()
var _locker_rev: int = 0
var _last_locker_sig: String = ""
var _saga_seq: int = 0
var _variant_conflict_disabled: bool = false
var _variant_conflicts: Array[String] = []
var _director_ui_conflict_warned: bool = false

## v1.2.1：缺绘卷总线的提示窗每个进程最多弹一次（headless 与测试模式不创建）。
static var _missing_framework_notified: bool = false


func _enter_tree() -> void:
	_locker_rev = 1
	PublicLocker.initialize(get_instance_id(), DIRECTOR_VERSION, _build_locker_snapshot(), get_tree())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree() and get_tree().auto_accept_quit:
		PublicLocker.cleanup(get_instance_id())


static func _parse_bus_major(raw: String) -> int:
	var trimmed: String = raw.strip_edges()
	if trimmed.is_empty():
		return -1
	var parts: PackedStringArray = trimmed.split(".", true)
	if parts.is_empty():
		return -1
	for seg: String in parts:
		if seg.is_empty():
			return -1
		for i: int in range(seg.length()):
			var code: int = seg.unicode_at(i)
			if code < 48 or code > 57:
				return -1
	return int(parts[0])


static func _is_supported_bus_version(raw: String) -> bool:
	return _parse_bus_major(raw) >= 2


func _detect_variant_conflicts() -> Array[String]:
	var hits: Array[String] = []
	for variant_name: String in VARIANT_MARKER_NAMES:
		var marker_path: String = VARIANT_MARKER_DIR.path_join(variant_name + ".marker")
		if FileAccess.file_exists(marker_path):
			hits.append(variant_name)
	if hits.size() >= 2:
		return hits
	var empty: Array[String] = []
	return empty


func _ready() -> void:
	set_process(false)
	_variant_conflicts = _detect_variant_conflicts()
	if _variant_conflicts.size() >= 2:
		_variant_conflict_disabled = true
		PublicLocker.cleanup(get_instance_id())
		push_error(
			"[GensokyoDirector] 检测到多个变体同时启用：%s。请在 MOD 管理器中只保留一个包！本 MOD 已安全停用，防止静默覆盖。"
			% ", ".join(_variant_conflicts)
		)
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var mm: Node = get_node_or_null("/root/ModManagerUI")
	if mm == null:
		_notify_missing_framework("missing_root")
		return
	if not mm.has_method("get_bus_version"):
		_notify_missing_framework("missing_get_bus_version")
		return
	var bus_ver: String = str(mm.call("get_bus_version"))
	if not _is_supported_bus_version(bus_ver):
		_notify_missing_framework("bad_bus_version")
		return
	for method: String in ["register_pb_turn_hook", "register_gs_turn_hook", "is_mod_disabled", "unregister_mod_hooks"]:
		if not mm.has_method(method):
			_notify_missing_framework("missing_method:" + method)
			return
	_mm = mm
	mm.call("register_pb_turn_hook", MOD_ID, _on_pb_turn, PB_PRIORITY)
	mm.call("register_gs_turn_hook", MOD_ID, _on_gs_turn, GS_PRIORITY)
	_ui = (load(Defaults.DIRECTOR_UI_SCRIPT_PATH) as GDScript).new()
	_ui.call("attach", self)
	_check_director_ui_conflict()
	set_process(true)
	if not _framework_enabled():
		return
	if _director_enabled():
		_store._persist.log_line("bus_ready version=" + bus_ver)
		_store.content(Content.EVENTS)
		_store.content(Content.CHARACTERS)
		_ensure_taste()
		if not is_external_timestop_active():
			_observe_between_hooks()
			_publish_locker(true)
	_sync_director_ui()


## v1.2.1：缺总线时始终留原因码与警告；仅非无头、非测试模式弹一次性中文提示窗。
func _notify_missing_framework(reason: String) -> void:
	PublicLocker.cleanup(get_instance_id())
	_store._persist.log_line("bus_missing reason=" + reason)
	push_warning("【更真实的幻想乡：主动社交生态】未检测到绘卷总线 2.0+（" + reason + "），MOD 已自动静默停用。")
	if _missing_framework_notified or not _should_show_missing_framework_dialog():
		return
	_missing_framework_notified = true
	var dlg := AcceptDialog.new()
	dlg.title = "更真实的幻想乡：主动社交生态"
	dlg.dialog_text = "未检测到兼容的「东方幻想绘卷框架（总线 2.0+）」，本 MOD 已自动静默停用，不影响原版游戏正常运行。安装或升级至绘卷框架 v2.0+ 后即可生效。"
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)
	get_tree().root.add_child(dlg)
	dlg.popup_centered()


func _should_show_missing_framework_dialog() -> bool:
	if DisplayServer.get_name() == "headless" or OS.has_feature("headless"):
		return false
	for arg: String in OS.get_cmdline_args():
		if arg == "--headless" or arg == "--script":
			return false
	return true


func _exit_tree() -> void:
	if _variant_conflict_disabled:
		PublicLocker.cleanup(get_instance_id())
		return
	PublicLocker.cleanup(get_instance_id())
	if _ui != null:
		_ui.call("cleanup")
		_ui = null
	if is_instance_valid(_mm):
		_mm.call("unregister_mod_hooks", MOD_ID)
		if get_tree().root.has_meta(CFG_META):
			get_tree().root.remove_meta(CFG_META)


func _framework_enabled() -> bool:
	return not _variant_conflict_disabled and is_instance_valid(_mm) and not bool(_mm.call("is_mod_disabled", MOD_ID))


func _director_enabled() -> bool:
	if not _framework_enabled():
		return false
	var cfg: Dictionary = _store.read_options(_schema, true)
	_sync_config_meta(cfg)
	return bool(cfg.get("enabled", true))


func _sync_config_meta(cfg: Dictionary) -> void:
	var root: Window = get_tree().root
	if root.get_meta(CFG_META, {}) != cfg:
		root.set_meta(CFG_META, cfg.duplicate())


func get_ui_snapshot() -> Dictionary:
	var cfg: Dictionary = _store.options if not _store.options.is_empty() else _store.peek_options(_schema)
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	var created := gs != null and is_same(gs.get("character_created"), true)
	var day: int = 0
	var mins: int = 0
	var bucket := {}
	if created:
		var time := World.clock(gs)
		if not time.is_empty():
			day = time.day
			mins = time.mins
			bucket = _store.peek_slot(World.identity(gs).get("key", ""))
	var total := day * 1440 + mins
	var next := int(bucket.get("next_eligible_total_mins", 0))
	@warning_ignore("integer_division")
	var next_day: int = next / 1440
	var visitors: Array = []
	for cid: String in _director_visitors:
		visitors.append({ "cid": cid, "name": _name_for(cid) })
	var cd_turns := 0
	if created:
		var ctx: Dictionary = Defaults.rhythm_context()
		var rh_v: Variant = gs.get("recent_history")
		var rh_len: int = (rh_v as Array).size() if rh_v is Array else 0
		var cn_v: Variant = gs.get("current_node")
		var cn_str: String = str(cn_v) if cn_v is String else ""
		cd_turns = maxi(
			0,
			maxi(
				1,
				int(Dictionary(ctx.get("scheduler", {})).get("min_gap_turns", 1)),
			) - int(Rules._turn_timing({ "total": total, "hist": rh_len, "location": cn_str }, bucket, ctx).get("elapsed_turns", 1 << 30)),
		)
	return {
		"enabled": bool(cfg.get("enabled", true)),
		"f12_enabled": _framework_enabled(),
		"hidden_by_framework": _hidden_by_framework,
		"character_created": created,
		"frequency": cfg.frequency,
		"preset": cfg.get("preset", cfg.frequency),
		"pace_mult": cfg.get("pace_mult", Defaults.PACE_ANCHOR_MEDIUM),
		"familiarity_bias": cfg.get("familiarity_bias", Defaults.FAMILIARITY_BIAS_DEFAULT),
		"crowd_limit_total": cfg.get("crowd_limit_total", Defaults.CROWD_LIMIT_DEFAULT),
		"crowd_limit_public": cfg.get("crowd_limit_public", Defaults.OPTION_DEFAULTS["crowd_limit_public"]),
		"crowd_limit_private": cfg.get("crowd_limit_private", Defaults.OPTION_DEFAULTS["crowd_limit_private"]),
		"discovered_count": _discovered_count(),
		"world_epoch": _world_epoch,
		"ui_reload_nonce": _ui_reload_nonce,
		"today_count": Store.day_total(bucket, day) if not bucket.is_empty() else 0,
		"cur_day": day,
		"cur_time_mins": mins,
		"cur_total_mins": total,
		"next_eligible_total_mins": next,
		"cooldown_remaining_mins": maxi(0, next - total),
		"cooldown_remaining_turns": cd_turns,
		"next_eligible_day": next_day,
		"next_eligible_time_mins": next % 1440,
		"active_visitors": visitors,
		"has_active_visitors": not visitors.is_empty(),
		"last_skip": _last_skip,
	}


func save_console_config(payload: Dictionary) -> Dictionary:
	if not _framework_enabled():
		return { "ok": false, "error": "绘卷已停用导演" }
	if payload.is_empty():
		return { "ok": false, "error": "没有可保存的设置" }
	for key: Variant in payload:
		if not key is String or key not in Defaults.UI_PERSISTED_KEYS:
			return { "ok": false, "error": "包含控制台以外的设置" }
	_store.read_options(_schema, false)
	if not _store.save_options(payload):
		return { "ok": false, "error": "保存失败，请检查配置文件是否可写。草稿已保留。" }
	_sync_config_meta(_store.options)
	_sync_director_ui()
	return { "ok": true }


## 快照不走 Store.content 的首次迁移与日志写入。L1 自行读取底本、外挂和本地差量。
func _adapter_rules() -> Dictionary:
	if FileAccess.file_exists(Defaults.DEFAULTS_DIR.path_join(Content.CHARACTERS)):
		return {}
	return Content.sample_characters()


func _adapter_ids() -> Array[String]:
	var ids: Array[String] = []
	var db := get_node_or_null("/root/CardDB") if is_inside_tree() else null
	var raw: Variant = db.get("characters") if db != null else null
	if raw is Dictionary:
		var cards: Dictionary = raw
		for cid: Variant in cards:
			if Content.is_adapter_id(cid) and cards[cid] is Dictionary:
				ids.append(cid)
	return ids


func _discovered_count() -> int:
	var ids := _adapter_ids()
	if ids.is_empty():
		return 0
	var layers := Content.character_layers(_adapter_rules())
	var count := 0
	for cid: String in ids:
		if not layers.explicit_ids.has(cid):
			count += 1
	return count


func _catalog(db: Node) -> Dictionary:
	return World.build_catalog(_nodes_cfg(), _store.resolved_disabled_nodes(), db)


func get_adapter_snapshot() -> Dictionary:
	var db := get_node_or_null("/root/CardDB") if is_inside_tree() else null
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	return World.adapter_snapshot(db, _adapter_rules(), _catalog(db), _immersion_cfg(), gs)


func _all_character_ids() -> Array[String]:
	var ids: Array[String] = []
	var db := get_node_or_null("/root/CardDB") if is_inside_tree() else null
	var raw: Variant = db.get("characters") if db != null else null
	if raw is Dictionary:
		var cards: Dictionary = raw
		for cid: Variant in cards:
			if Content.identifier(cid) and cards[cid] is Dictionary:
				ids.append(str(cid))
	return ids


## 空选区表示所有尚未自定义、未禁用的扩展角色。
func build_adapter_prompt(cids: Array) -> String:
	var targets: Array[Dictionary] = []
	var snap := get_adapter_snapshot()
	var rows: Variant = snap.get("discovered")
	if rows is Array:
		for item: Variant in rows:
			if not item is Dictionary:
				continue
			var row: Dictionary = item
			if (cids.is_empty() and row.get("status") == "默认通用") or row.get("cid") in cids:
				targets.append(row)
	var roster: Array = snap.get("roster") if snap.get("roster") is Array else []
	return CharacterAdapter.build_adapter_prompt(targets, Defaults.vocabulary(), Defaults.adapter_limits(), roster)


func preview_adapter_import(raw_text: String) -> Dictionary:
	return CharacterAdapter.parse_and_validate_import(
		raw_text, _adapter_ids(), Defaults.vocabulary(), Defaults.adapter_limits(), _all_character_ids(),
	)


func _after_adapter_edit(result: Dictionary) -> Dictionary:
	if is_same(result.get("ok"), true):
		# Content 写盘后已使自身缓存失效；Store 按原文判变，下一次抽签自动重读。
		_sync_director_ui()
		if _ui != null:
			_ui.call("refresh_adapter")
	return result


func save_character_overrides(patches: Dictionary) -> Dictionary:
	if not _framework_enabled():
		return { "ok": false, "error": "绘卷已停用导演" }
	return _after_adapter_edit(Content.save_character_overrides(patches, _adapter_ids(), _all_character_ids()))


func clear_character_override(cid: String) -> Dictionary:
	if not _framework_enabled():
		return { "ok": false, "error": "绘卷已停用导演" }
	return _after_adapter_edit(Content.clear_character_override(cid))


func uses_paper_theme() -> bool:
	var bridge := get_node_or_null("/root/GensokyoFrameworkBridge")
	var preset: Variant = bridge.get("_ui_preset") if bridge != null else null
	if not preset is Dictionary:
		return false
	var theme: Dictionary = preset
	var raw: Variant = theme.get("colors")
	if not raw is Dictionary:
		return false
	var colors: Dictionary = raw
	var paper: Variant = colors.get("paper_bg")
	if paper is String and Color.html_is_valid(str(paper).strip_edges()):
		paper = Color.html(str(paper).strip_edges())
	return paper is Color and (paper as Color).get_luminance() >= 0.45


## 总控对点击和滚轮共用此接口。不要暴露 _win 等后备属性：总控会直接改 visible，绕过草稿清理。
func is_point_in_mod_popup(pt: Vector2) -> bool:
	return _ui != null and bool(_ui.call("is_point_in_mod_popup", pt))


func is_mod_modal_open() -> bool:
	return _ui != null and bool(_ui.call("is_mod_modal_open"))


## 桥先于 GUI 接收滚轮。只有总控护盾开启且此次命中时，才可交给原生文本框。
func framework_passes_wheel(pt: Vector2) -> bool:
	if not is_instance_valid(_mm) or not _mm.has_method("is_point_in_any_mod_popup"):
		return false
	if _mm.has_method("is_framework_wheel_shield_enabled") and not bool(_mm.call("is_framework_wheel_shield_enabled")):
		return false
	return bool(_mm.call("is_point_in_any_mod_popup", pt))


## 复用绘卷总控的「打开」和 Esc 关闭入口，不注册快捷键。
func can_open_mod_panel() -> bool:
	return not _variant_conflict_disabled and _framework_enabled() and _ui != null


func _toggle_modal() -> void:
	if is_mod_modal_open():
		_ui.call("_close")
	elif can_open_mod_panel():
		_sync_director_ui()
		_ui.call("_open_from_manager")


func set_director_enabled(value: bool) -> bool:
	return _set_ui_option("enabled", value)


func set_frequency(preset: String) -> bool:
	return Defaults.PACE is Dictionary and (Defaults.PACE as Dictionary).has(preset) and _set_ui_option("frequency", preset)


func _set_ui_option(key: String, value: Variant) -> bool:
	if not _framework_enabled():
		return false
	_store.read_options(_schema, false)
	if not _save_option(key, value):
		return false
	_sync_director_ui()
	return true


func _save_option(key: String, value: Variant) -> bool:
	var cfg: Dictionary = _store.options
	var old: Variant = cfg[key]
	cfg[key] = value
	if not _store.save_options():
		cfg[key] = old
		return false
	_sync_config_meta(cfg)
	return true


func _presence_tables() -> Dictionary:
	# 脱离场景树（如纯函数离线测试）时无宿主节点可读，直接返回空表，避免绝对路径取节点报错。
	if not is_inside_tree():
		return {}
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


static func _kept_by_host(gs: Node, cid: String) -> bool:
	if gs == null:
		return false
	var companions: Variant = gs.get("companion_ids")
	return is_same(gs.get("played_canon_id"), cid) or (companions is Array and cid in companions)


static func _signature(value: Variant) -> String:
	# 用同一 JSON 表示比较原版条目，账本不保存原始地点文本。
	return JSON.stringify(JSON.parse_string(JSON.stringify(value))).md5_text()


func _bind_entry(cid: String, table: Dictionary, signature: String) -> void:
	var bindings: Array = _live_entries.get_or_add(cid, [])
	for binding: Dictionary in bindings:
		if is_same(binding.table, table):
			return
	bindings.append({ "table": table, "entry": table[cid], "signature": signature })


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
			(binding.table as Dictionary).erase(cid)
	_live_entries.erase(cid)


func _name_for(cid: String) -> String:
	var db: Node = get_node_or_null("/root/CardDB")
	if db != null:
		var chars_v: Variant = db.get("characters")
		if chars_v is Dictionary:
			var chars: Dictionary = chars_v
			if chars.get(cid) is Dictionary:
				return World.display_name(chars[cid], cid)
	return cid


func _departed_name(cid: String) -> String:
	var full := _name_for(cid)
	# 清场前的世界观测也可能先释放已没有覆盖的来访者。
	if full not in _departure and not _kept_by_host(get_node_or_null("/root/GameState"), cid):
		_departure.append(full)
	return full


func _release(cid: String, why: String, stamp: Dictionary, notify: bool = true) -> void:
	if not _director_visitors.has(cid):
		return
	_erase_owned(cid)
	if why == "load" or why == "switch_world":
		_visit_trips.erase(cid)
	elif why in TRIP_CLEANUP_REASONS:
		_clear_visit_trip(cid)
	var replaced := _has_presence(_bound_tables, cid)
	var bucket: Dictionary = _store.slot(_world_key)
	var was_pending: bool = _pending_pick.get("cid") == cid
	# v1.2 UX（P0-2）：从未在 PB 送达玩家的访客整条撤销记账（当日次数、空闲、冷却、连庄全部复原）。
	# 玩家主动「紧急清场」保持旧逻辑：只记离场，不撤销。
	var unseen: bool = why != "button" and (was_pending or Store.pending_unseen(bucket, cid))
	_director_visitors.erase(cid)
	_stays.erase(cid)
	var voided: bool = unseen and _store.void_pending(bucket, cid)
	if not voided:
		_store.close_visit(bucket, cid, stamp)
	_store.dirty = true
	if was_pending:
		_pending_pick = {}
	if notify and not replaced and not was_pending and not unseen:
		_departed_name(cid)
	_sync_director_ui()
	_publish_locker(true)
	_store._persist.log_line("cleanup " + why + (" foreign_replacement" if replaced else "") + (" voided" if voided else ""))


func _release_all(why: String, stamp: Dictionary, notify: bool = true) -> void:
	for cid: String in _director_visitors.keys():
		_release(cid, why, stamp, notify)


func _reset_notes() -> void:
	_pending_pick = {}
	_departure = []
	_offered = []


func _adopt_loaded(s: Dictionary, previous_tables: Dictionary, notify: bool) -> void:
	_visit_trips.clear()
	var bucket: Dictionary = _store.slot(_world_key)
	var prior := _director_visitors.keys()
	for cid: String in prior:
		_erase_owned(cid)
	_store.trim(bucket, s.total, s.hist, s.location)
	_store.migrate_clock(bucket, s, _store.options.get("frequency", "medium"))
	_director_visitors = bucket.visitors
	bucket.stays = {}
	_stays = bucket.stays
	# 读档可重建覆盖表。只在新表上从该世界未告辞的记录恢复绑定，
	# 原表中被替换过的同名条目不能因读档而重新认领。
	if not _director_visitors.is_empty():
		_director_visitors.clear()
		_store.dirty = true
	var b_recs: Array = bucket.records
	for i: int in range(b_recs.size() - 1, -1, -1):
		var r: Dictionary = b_recs[i]
		if r.has("presence") and not r.has("left") and not _director_visitors.has(r.cid):
			_director_visitors[r.cid] = r.presence
			var sources: Dictionary = r.get("presence_sources", { "sm": r.presence })
			for side: String in sources:
				var table: Variant = _bound_tables.get(side)
				if table is Dictionary:
					var td: Dictionary = table
					if not _has_table(
						previous_tables,
						td,
					) and td.get(r.cid) is Dictionary and _signature(td[r.cid]) == sources[side]:
						_bind_entry(r.cid, td, sources[side])
	# 重挂时从未送达 PB 的记录也不能生成告辞；旧版本没有此标记，保留原行为。
	var silent := {}
	for r: Dictionary in bucket.records:
		if not r.has("left") and r.get("pending", false):
			silent[r.cid] = true
	for pcid: String in Store.pick_cids(_pending_pick):
		silent[pcid] = true
	for cid: String in _director_visitors.keys():
		_release(cid, "load", s, notify and not silent.has(cid))
	if notify:
		for cid: String in prior:
			if not silent.has(cid) and not _has_presence(_bound_tables, cid):
				_departed_name(cid)
	_publish_locker(true)


## 拥挤度分档：公共场景用 crowd_limit_public（默认 5），私密场景与亲密回合用 crowd_limit_private（默认 3）。
## 私密 = world.gd 判出的 other_private / home_bedroom / public_bath / private_bath。
func _crowd_limit(s: Dictionary, intimate: bool) -> int:
	var cfg: Dictionary = _store.options
	if intimate or Defaults.is_scene_private_crowd(str(s.get("scene_type", "public"))):
		return int(cfg.get("crowd_limit_private", Defaults.OPTION_DEFAULTS.crowd_limit_private))
	return int(cfg.get("crowd_limit_public", Defaults.OPTION_DEFAULTS.crowd_limit_public))


## v1.2 UX（P1-2）：分档人数只数「其他 NPC」，不含主角扮演角色与同行伙伴；另设舞台总立绘硬上限（含所有人）。
static func _crowd_count(s: Dictionary) -> int:
	var played: String = str(s.get("played", ""))
	var companions: Array = s.companions if s.get("companions") is Array else []
	var n: int = 0
	for key: Variant in s.portraits:
		var cid: String = str(key)
		if cid == played or companions.has(cid):
			continue
		n += 1
	return n


func _crowded(s: Dictionary, intimate: bool) -> bool:
	var total_cap: int = int(_store.options.get("crowd_limit_total", Defaults.OPTION_DEFAULTS.crowd_limit_total))
	if (s.portraits as Dictionary).size() >= total_cap:
		return true
	return _crowd_count(s) >= _crowd_limit(s, intimate)


## v1.2 UX（P0-1 方案 B）：到达新地点的回合允许抽签。前提：开关 arrival_draw 打开、不是剧情强制带走，
## 且移动已经落到 GameState（当前快照的节点 / 子地点与本回合 PB 前的基线不同）。移动还没生效时按方案 A 跳过。
func _arrival_draw_ok(s: Dictionary, ai: Dictionary) -> bool:
	if _store.options.get("arrival_draw", true) != true:
		return false
	if World.move_signal(ai.get("force_move_to")):
		return false
	if _turn_origin.is_empty():
		return false
	var here: String = str(s.get("location", ""))
	var spot: String = str(s.get("spot", ""))
	return here != str(_turn_origin.get("location", here)) or spot != str(_turn_origin.get("spot", spot))


func _remote_cfg() -> Dictionary:
	var cfg: Variant = _store.options.get("remote")
	var out: Dictionary = ((cfg if cfg is Dictionary else Defaults.OPTION_DEFAULTS.remote) as Dictionary).duplicate(true)
	var regions: Dictionary = (out.get("regions", {}) as Dictionary).duplicate()
	var nodes := _nodes_cfg()
	for node: Variant in nodes:
		var row: Variant = nodes[node]
		if row is Dictionary:
			var rd: Dictionary = row
			var cl: Variant = rd.get("cluster")
			if cl is String and not (cl as String).is_empty():
				regions[str(node)] = cl
	out["regions"] = regions
	return out


func _nodes_cfg() -> Dictionary:
	return _store.resolved_nodes()


func _immersion_cfg() -> Dictionary:
	var cfg: Variant = _store.options.get("immersion")
	return cfg if cfg is Dictionary else Defaults.OPTION_DEFAULTS.immersion


## v1.5 Wave 1A W-3：快照侧只传私密词配置这一项，缺省与 Defaults 单一真源一致。
func _snapshot_options() -> Dictionary:
	var extra: Variant = _store.options.get(
		"private_sub_spot_keywords_extra",
		Defaults.OPTION_DEFAULTS.private_sub_spot_keywords_extra,
	)
	return { "private_sub_spot_keywords_extra": extra if extra is Array else [] }


## v1.3 总开关：关闭时不隐藏非本地角色的 {agenda}。
static func agenda_hidden(immersion: Dictionary) -> bool:
	return immersion.get("enabled", true) == true and immersion.get("hide_nonlocal_agenda", true) == true


func _is_reload(s: Dictionary, moved: bool, table_swap: bool, move_signal: bool) -> bool:
	var hist_break: bool = World.history_discontinuity(_last, s)
	# 绝对时刻倒退一定是回档；正常换区可同时换表和重置局部历史。
	# v1.5 PT-202：真实读档 load_from_slot() 会重建替换 scene_presence_overrides（table_swap=true）；
	# 玩家手动点地图换区无 move_signal 且重置局部历史，但仍保留同一物理表引用（table_swap=false）。
	# 以 table_swap 区分真实跨地点非倒退读档与手动换区，避免把手动换区误判为读档。
	var cross_loc_reload: bool = (not move_signal) and moved and s.total >= _last.total and table_swap
	return s.total < _last.total or cross_loc_reload or (not moved and (hist_break or table_swap))


func _check_reload_during_timestop() -> void:
	if _world_epoch == 0 or _last.is_empty():
		return
	var s := World.sample(get_node_or_null("/root/GameState"), _snapshot_options())
	if s.is_empty():
		return
	var table_swap := _tables_replaced(_bound_tables, _presence_tables())
	if s.key == _world_key and (not s.created or not _is_reload(s, s.location != _last.location, table_swap, false)):
		return
	# 冻结期间观测基线保持不变，重复轮询同一次读档不能再清玩家新写的草稿。
	var sig := JSON.stringify([s.key, s.get("total"), s.get("location"), s.get("hist"), s.get("tail"), table_swap])
	if sig != _ui_reload_sig:
		_ui_reload_sig = sig
		_ui_reload_nonce += 1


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
		_visit_trips.clear()
		# v1.5 Wave 1A：读档/切档时清空会话级到场拒绝负向缓存。
		Admission.clear_arrival_reject_cache()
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
		var table_swap: bool = _tables_replaced(previous_tables, _bound_tables)
		if _is_reload(s, moved, table_swap, move_signal):
			_departure = []
			_offered = []
			_adopt_loaded(s, previous_tables, true)
			_pending_pick = {}
			# v1.5 Wave 1A：SL 读档时清空会话级到场拒绝负向缓存。
			Admission.clear_arrival_reject_cache()
			_world_epoch += 1
			reason = "R7 reload"
			_epoch_reason = reason
		elif moved or s.spot != _last.spot:
			_release_all("move", s)
			_pending_pick = {}  # 无访客的场外签
			reason = "R7 moved"
		else:
			for cid: String in _director_visitors.keys():
				if not _has_live_visit(cid):
					_release(cid, "schedule_ended", s)
	if s.created and not _world_key.is_empty():
		_store.mark_visited(_store.slot(_world_key), s, _remote_cfg().get("regions", {}))
	_last = s
	if _store.dirty and not _store.flush():
		return "state_unwritable"
	return reason


static func _is_strict_true(value: Variant) -> bool:
	return value is bool and value == true


static func _method_accepts_argc(obj: Object, method: String, expected_argc: int) -> bool:
	if not is_instance_valid(obj) or not obj.has_method(method):
		return false
	for info: Dictionary in obj.get_method_list():
		if info.name != method:
			continue
		var argc: int = (info.args as Array).size()
		var required: int = argc - (info.default_args as Array).size()
		var variadic: bool = (int(info.flags) & METHOD_FLAG_VARARG) != 0
		return required <= expected_argc and (variadic or expected_argc <= argc)
	return false


static func _node_call_bool(node: Object, method: String) -> bool:
	return _method_accepts_argc(node, method, 0) and _is_strict_true(node.call(method))


static func _check_external_timestop_nodes(gs: Node, clock_node: Node, buses: Array) -> bool:
	# 时间循环中角色照常活动；缺少循环接口的旧版按普通时停处理。
	if _node_call_bool(gs, "ts_active") and not _node_call_bool(gs, "ts_loop_mode"):
		return true
	for bus: Node in buses:
		if _method_accepts_argc(bus, "is_mod_disabled", 1):
			if _is_strict_true(bus.call("is_mod_disabled", "rfs_clock")):
				return false
			break
	# 分档接口会创建空桶。只有已安装且没有可用权威接口的怀表才需要兜底。
	if clock_node == null:
		return false
	if _method_accepts_argc(clock_node, "_clock_on", 0):
		return _is_strict_true(clock_node.call("_clock_on"))
	# 注册钩子的总线未必提供分档接口。只读取首个兼容总线，不混用两份状态。
	for bus: Node in buses:
		if not _method_accepts_argc(bus, "fw_slot_data", 1):
			continue
		if bus.has_method("fw_get_slot_context"):
			if not _method_accepts_argc(bus, "fw_get_slot_context", 0):
				return false
			var ctx: Variant = bus.call("fw_get_slot_context")
			if (not ctx is Dictionary
					or not _is_strict_true((ctx as Dictionary).get("enabled"))
					or not _is_strict_true((ctx as Dictionary).get("ready"))):
				return false
		var slot_v: Variant = bus.call("fw_slot_data", "rfs_clock")
		return slot_v is Dictionary and _is_strict_true((slot_v as Dictionary).get("rfs_clock_stopped"))
	return false


func is_external_timestop_active() -> bool:
	if not is_inside_tree():
		return false
	var gs: Node = get_node_or_null("/root/GameState")
	var clock_node: Node = get_node_or_null("/root/rfs_clock")
	var buses := [_mm, get_node_or_null("/root/ModManagerUI"), get_node_or_null("/root/ModManager")]
	return _check_external_timestop_nodes(gs, clock_node, buses)


func _check_director_ui_conflict() -> bool:
	if _director_ui_conflict_warned or not is_inside_tree():
		return false
	if get_node_or_null("/root/DirectorUI") == null:
		return false
	_director_ui_conflict_warned = true
	push_warning(
		"[GensokyoDirector] 检测到工坊互斥 Mod DirectorUI（/root/DirectorUI），可能发生提示词注入冲突；请避免同时启用。"
	)
	_store._persist.log_line("conflict_mod_detected node=DirectorUI")
	return true


func _abort_inflight_turn() -> void:
	if _turn_token == _settled_token:
		return
	# 只撤销本回合的结算依据，未送达的备注仍归下一次 PB。
	_settled_token = _turn_token
	_offered = []
	_turn_skip = ""
	_turn_had_visit = false
	_turn_origin = {}


func _on_pb_turn(payload: Dictionary, player_action: String) -> Dictionary:
	if _variant_conflict_disabled or not _director_enabled():
		return payload
	if is_external_timestop_active():
		_abort_inflight_turn()
		return payload
	_turn_token += 1
	_offered = []  # 告辞意向只为本轮 GS 签收；红线后若新 PB 无法注入，不沿用上轮。
	_turn_had_visit = not _director_visitors.is_empty()
	_turn_origin = {
		"location": _last.get("location", ""),
		"spot": _last.get("spot", ""),
	} if not _last.is_empty() else {}
	var s: Dictionary = World.sample(get_node_or_null("/root/GameState"), _snapshot_options())
	_turn_skip = _observe(s)
	_turn_epoch = _world_epoch
	var unusable: bool = s.is_empty() or not s.created or _turn_skip == "state_unwritable"
	var blocked: bool = unusable or not _turn_skip.is_empty() or _crowded(s, _pending_pick.get("soft_move", false) == true) or not payload.get(Notes.CONTEXT, []) is Array
	if blocked and not _pending_pick.is_empty():
		var drop_cids: Array[String] = Store.pick_cids(_pending_pick)  # 次成员先、主成员后，名单先取完再释放。
		for dcid: String in drop_cids:
			_release(dcid, "pb_dropped", _last, false)  # 即使本次时钟无效，仍有上次确认到场的有效戳。
		if not drop_cids.is_empty() and _turn_skip != "state_unwritable" and not _store.flush():
			_turn_skip = "state_unwritable"
		_pending_pick = {}
	if unusable or _turn_skip == "state_unwritable" or not payload.get(Notes.CONTEXT, []) is Array:
		return payload
	var pick := _pending_pick
	var departed := _departure
	_reset_notes()
	if not blocked:
		evaluate_stay_grace(player_action)
	var due := {}
	if not blocked:
		for cid: String in _stays:
			if (_stays[cid] as Dictionary).get("due", false) == true:
				due[cid] = _name_for(cid)
	var ctx := { "indoor_state": s.indoor_state, "time_slot": s.time_slot, "day": s.day }
	var cid: String = pick.get("cid", "")
	if not cid.is_empty():
		var gs := get_node("/root/GameState")
		var sm := get_node_or_null("/root/ScheduleManager")
		var memos: Variant = gs.get("char_episodic_memos")
		ctx.memos = (memos as Dictionary).get(cid, []) if memos is Dictionary else []
		var char_rec: Dictionary = (_store.content(Content.CHARACTERS).characters as Dictionary).get(cid, {})
		ctx.agenda = char_rec.get("agenda", [])
		ctx.recent_agenda = Store.recent_agenda(_store.slot(_world_key), cid)
		ctx.hide_nonlocal_agenda = agenda_hidden(_immersion_cfg())
		ctx.hooks = gs.get("memory_hooks")
		ctx.daily_roam_plan = sm.get("daily_roam_plan") if sm != null else null
		if pick.get("soft_move", false) != true:
			ctx.date_promise = World.date_promise(gs, sm, cid, s.day, s.mins)
			var hook := _world_hook(s, cid)
			ctx.world_hook = hook.get("text", "")
			if hook.has("tag"):
				ctx.world_hook_tag = hook.tag
			ctx.taste_hook = _taste_hook(s, pick)
	var note := Notes.compose(payload, pick, departed, due, ctx)
	if not cid.is_empty():
		_store.presented(_store.slot(_world_key), s, note)
	if not pick.is_empty():
		# v1.2 UX（P1-3）：区分「后台抽中」与「玩家真的见到」。只记卡 ID 与角色 ID。
		_store._persist.log_line("presented %s %s" % [str((pick.card as Dictionary).get("id", "")), cid if not cid.is_empty() else "-"])
	_offered = note.offered
	# v1.5 #1：一旦向玩家输出告辞提示，不可逆置 offered=true，此后禁止再续期。
	for offered_cid: Variant in _offered:
		var oc := str(offered_cid)
		if _stays.has(oc):
			_stays[oc]["offered"] = true
			_store.dirty = true
	return note.payload


func _on_gs_turn(ai: Dictionary) -> void:
	if _variant_conflict_disabled or not _director_enabled():
		return
	if is_external_timestop_active():
		_abort_inflight_turn()
		return
	if _settled_token == _turn_token:
		return
	_settled_token = _turn_token
	var s: Dictionary = World.sample(get_node_or_null("/root/GameState"), _snapshot_options())
	# 旧回合的移动信号不能解释新基线，也不能驱动清场或抽卡。
	var moved := _turn_epoch == _world_epoch and (World.move_signal(ai.get("force_move_to")) or World.move_signal(ai.get("voluntary_move_to")))
	var reason := _observe(s, moved)
	if _turn_epoch != _world_epoch:
		if reason != "state_unwritable":
			reason = _epoch_reason if not _epoch_reason.is_empty() else "R7 stale_world"
	elif reason.is_empty():
		reason = _turn_skip
	if reason == "R7 moved" and _arrival_draw_ok(s, ai):
		reason = ""  # 刚到新地点：旧地点访客已清场，按新地点快照照常判红线与抽签
	if not reason.is_empty():
		_last_skip = reason
		var skip_obs := { "location": str(s.get("location", "")), "miss_streak": 0 }
		if not _world_key.is_empty() and _store.worlds.has(_world_key):
			var world_bucket: Variant = _store.worlds[_world_key]
			if world_bucket is Dictionary:
				skip_obs["miss_streak"] = Rhythm.track_b_miss_streak(world_bucket)
		_store.log_turn("skip " + reason, {}, skip_obs)
		_sync_director_ui()
		return
	var flow: Variant = ai.get("chat_flow_control", {})
	var left: Variant = (flow as Dictionary).get("departed_chars", []) if flow is Dictionary else null
	if left is Array:
		for cid: Variant in (left as Array):
			if cid is String:
				_release(cid, "departed", _last)
	else:
		reason = "bad_departure_data"
	var intimate := false
	if reason.is_empty():
		reason = World.red_line(s, ai)
		# world.gd 的 R6 固定按 3 人判；R6 是 red_line 的最后一项，返回空或 R6 都说明前面各线已通过，可按分档改判。
		if reason.is_empty() or reason == "R6 crowded":
			reason = "R6 crowded" if _crowded(s, false) else ""
		elif reason == "R5 reproductive_intimacy" and _store.options.get("allow_intimacy_visitor", false) == true:
			# M4：R5 之前的 R2/R3/R4 已通过；放行前补判被 R5 截断的拥挤度（亲密回合一律按私密档）。
			if _crowded(s, true):
				reason = "R6 crowded"
			elif _director_visitors.is_empty() and not _turn_had_visit:
				reason = ""
				intimate = true
			# 本回合有导演访客在场或刚离场：维持 v1.1 亲密红线整回合跳过。
	var excluded: Array = (left as Array).duplicate() if left is Array else []
	if reason.is_empty():
		for cid: String in _offered:
			_release(cid, "farewell", s)
			excluded.append(cid)
		# 新到场的人不在这里：从其第一轮完整对白的结算开始计时。
		for cid: String in _stays:
			var stay: Dictionary = _stays[cid]
			var grace_left: int = int(stay.get("grace_left", 0))
			if grace_left > 0:
				stay.turns += 1
				stay["grace_left"] = grace_left - 1
				# v1.5 #1：宽限期内硬保持 due=false，稳续满 MAX_GRACE_TURNS 回合，不提前弹告辞。
				stay.due = (grace_left - 1) <= 0
				_store.dirty = true
			elif not stay.due:
				stay.turns += 1
				stay.due = Rules.should_leave(s, cid, stay.turns, stay.budget)
				_store.dirty = true
	if _store.dirty and not _store.flush():
		reason = "state_unwritable"
	var trace := {}
	_last_obs = {"track": "-", "location": str(s.get("location", "")), "hook_id": "-", "nothing_w": -1.0,
		"miss_streak": Rhythm.track_b_miss_streak(_store.slot(_world_key)) if not _world_key.is_empty() else 0}
	if reason.is_empty():
		reason = _try_event(s, excluded, trace, intimate)
	_last_skip = reason
	_store.log_turn(
		"skip " + reason if not reason.is_empty() else "trigger " + str(_pending_pick.card.id),
		trace,
		_last_obs,
	)
	_sync_director_ui()


func _arrival_diagnostics(card: String, cid: String, returned: String) -> String:
	var fields := "card=%s cid=%s ret=%s" % [card, "-" if cid.is_empty() else cid, returned]
	for side: String in ["sm", "gs"]:
		var table: Variant = _bound_tables.get(side)
		var has_table: bool = table is Dictionary
		fields += " %s_tbl=%s %s_has=%s %s_n=%d" % [
			side,
			has_table,
			side,
			has_table and not cid.is_empty() and (table as Dictionary).has(cid),
			side,
			(table as Dictionary).size() if has_table else 0,
		]
	return fields + " same_tbl=" + str(_bound_tables.size() == 2 and is_same(_bound_tables.sm, _bound_tables.gs))


func _set_force(value: bool) -> bool:
	return _save_option("debug_force_next", value)


func _settle_idle(bucket: Dictionary, s: Dictionary, idle: int, why: String) -> String:
	_sync_director_ui()
	return why


## Stage P1 硬锁集合：显式 bind_node=="" 或宿主 get_npc_node(cid)=="" 的角色（纯只读，不写宿主）。
func _hard_locked_map(cids: Array) -> Dictionary:
	var out := {}
	var db := get_node_or_null("/root/CardDB")
	var characters: Dictionary = {}
	if db != null and db.get("characters") is Dictionary:
		characters = db.get("characters")
	var sm := get_node_or_null("/root/ScheduleManager")
	var has_npc: bool = sm != null and sm.has_method("get_npc_node")
	for raw: Variant in cids:
		var cid := str(raw)
		if cid.is_empty():
			continue
		var npc: Variant = null
		if has_npc:
			npc = sm.call("get_npc_node", cid)
		if Admission.stage_p1_should_lock(characters.get(cid), npc):
			out[cid] = true
	return out


## 安全临时来访通道（SPEC §5.2）：已在当前节点直接 try_sync；否则强校验 trip 后仅以追加模式写入宿主。
## 无 get_npc_node / add_future_roam_trip 能力的宿主（既有回归合成宿主）保持旧直达通道，行为完全不变。
func _build_locker_snapshot() -> Dictionary:
	var visitors: Array[String] = []
	for cid: String in _director_visitors.keys():
		visitors.append(cid)
	var freq := "medium"
	var enabled := true
	if not _store.options.is_empty():
		freq = str(_store.options.get("frequency", "medium"))
		enabled = bool(_store.options.get("enabled", true))
	var loc := str(_last.get("location", ""))
	var scene_type := str(_last.get("scene_type", "public"))
	var day := int(_last.get("day", 0))
	var total := int(_last.get("total", 0))
	return {
		"active_visitors": visitors,
		"last_track": str(_last_obs.get("track", "-")),
		"last_card_id": str((_pending_pick.get("card") as Dictionary).get("id", "")) if _pending_pick.get("card") is Dictionary else "",
		"location": loc,
		"scene_type": scene_type,
		"day": day,
		"total_mins": total,
		"enabled": enabled,
		"frequency": freq,
		"revision": _locker_rev,
	}


func _publish_locker(notify: bool = true) -> void:
	if not is_inside_tree():
		return
	var snap := _build_locker_snapshot()
	var sig_copy := snap.duplicate(true)
	sig_copy.erase("revision")
	var sig := JSON.stringify(sig_copy)
	if sig == _last_locker_sig:
		return
	_last_locker_sig = sig
	_locker_rev += 1
	snap["revision"] = _locker_rev
	var res: Dictionary = PublicLocker.publish(get_instance_id(), DIRECTOR_VERSION, snap, {}, _locker_rev)
	if notify and bool(res.get("ok", false)):
		PublicLocker.notify_listeners(get_tree())


## v1.5 #5：事件提交后尽最大努力执行 Tier A 后置写回；失败绝不回滚已提交事件。
func _apply_post_writeback(pick: Dictionary, s: Dictionary) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var row := Types.CandidateRow.from_dict(pick)
	if row.card.is_empty():
		return results
	var effects: Variant = row.card.get("post_effects")
	if not effects is Array or (effects as Array).is_empty():
		return results
	var gs := get_node_or_null("/root/GameState") if is_inside_tree() else null
	var sm := get_node_or_null("/root/ScheduleManager") if is_inside_tree() else null
	for raw: Variant in (effects as Array):
		if not raw is Dictionary:
			continue
		var eff: Dictionary = raw
		var method := str(eff.get("method", ""))
		var res: Dictionary = {}
		if method == "spawn_rumor":
			var rumor: Variant = eff.get("rumor")
			if rumor is Dictionary:
				var payload := (rumor as Dictionary).duplicate(true)
				if not payload.has("day"):
					payload["day"] = int(s.get("day", 0))
				res = _writeback.spawn_rumor(sm, payload)
		elif method == "set_temp_mood":
			var target_cid := str(eff.get("cid", row.cid))
			var mood := str(eff.get("mood", ""))
			if not target_cid.is_empty() and not mood.is_empty():
				res = _writeback.set_temp_mood(gs, target_cid, mood)
		else:
			res = _writeback.attempt(sm, method)
		if not res.is_empty():
			results.append(res)
			if not bool(res.get("ok", false)):
				_store._persist.log_line("writeback_%s method=%s reason=%s" % [str(res.get("status", "failed")), method, str(res.get("reason", ""))])
	return results


## v1.5 #1：纯导演侧搭话挽留宽限期状态机（不调用 protect_intimate_stay）。
func _text_has_any(text: String, words: Array[String]) -> bool:
	for w: String in words:
		if not w.is_empty() and text.contains(w):
			return true
	return false


func _aliases_for(cid: String) -> Array[String]:
	var out: Array[String] = []
	var full := _name_for(cid).strip_edges()
	if not full.is_empty() and full != cid:
		out.append(full)
	var db: Node = get_node_or_null("/root/CardDB") if is_inside_tree() else null
	var chars: Variant = db.get("characters") if db != null else null
	if chars is Dictionary and (chars as Dictionary).get(cid) is Dictionary:
		var rec: Dictionary = (chars as Dictionary)[cid]
		var short_nm := str(rec.get("short_name", "")).strip_edges()
		if not short_nm.is_empty() and short_nm not in out:
			out.append(short_nm)
		var aliases: Variant = rec.get("aliases")
		if aliases is Array:
			for a: Variant in (aliases as Array):
				var s := str(a).strip_edges()
				if not s.is_empty() and s not in out:
					out.append(s)
	return out


func _mentions_cid(text: String, cid: String) -> bool:
	for alias: String in _aliases_for(cid):
		if text.contains(alias):
			return true
	return false


func _direct_address_match(text: String, cid: String) -> bool:
	var trimmed := text.strip_edges()
	var bad_prev := "和跟与找提说问看听想让叫把给替"
	var third_person: Array[String] = ["她", "他", "它"]
	for alias: String in _aliases_for(cid):
		if trimmed.begins_with(alias):
			var rest := trimmed.substr(alias.length(), 4)
			if (rest.is_empty()
					or rest.begins_with("，")
					or rest.begins_with(",")
					or rest.begins_with("：")
					or rest.begins_with(":")
					or rest.begins_with(" ")
					or rest.begins_with("！")
					or rest.begins_with("!")
					or rest.begins_with("？")
					or rest.begins_with("?")):
				if not _text_has_any(rest.substr(1, 2), third_person):
					return true
			elif _text_has_any(rest.left(1), SECOND_PERSON_TOKENS):
				return true
		var idx := trimmed.find(alias)
		if idx > 0:
			var prev_ch := trimmed.substr(idx - 1, 1)
			if (prev_ch not in [" ", "\t", "，", ",", "。", "！", "!", "？", "?", "；", ";", "：", ":", "、"]
					or bad_prev.contains(prev_ch)):
				continue
			var after := trimmed.substr(idx + alias.length(), 4)
			if after.begins_with("，") or after.begins_with(",") or after.begins_with("：") or after.begins_with(":"):
				if not _text_has_any(after.substr(1, 2), third_person):
					return true
			elif _text_has_any(after.left(1), SECOND_PERSON_TOKENS):
				return true
	return false


func evaluate_stay_grace(player_action: String) -> Array[String]:
	var extended: Array[String] = []
	var text := player_action.strip_edges()
	if text.is_empty() or _stays.is_empty():
		return extended
	# 1. 告别词一票否决：直接放行退场，绝不续期。
	if _text_has_any(text, FAREWELL_WORDS):
		return extended
	var live_cids: Array[String] = []
	for cid: String in _stays.keys():
		if _stays[cid] is Dictionary:
			live_cids.append(cid)
	if live_cids.is_empty():
		return extended
	var target_cid := ""
	if live_cids.size() == 1:
		# 3. 单访客在场：非纯移动/睡觉指令允许隐式触发挽留续期。
		if _text_has_any(text, NON_ENGAGE_ACTIONS):
			return extended
		target_cid = live_cids[0]
	else:
		# 4. 多访客同场（保守消歧）：仅明确呼语点名/别名+第二人称指向唯一访客，或延续上回合单对象对话。
		var mentioned: Array[String] = []
		var addressed: Array[String] = []
		for cid: String in live_cids:
			if _mentions_cid(text, cid):
				mentioned.append(cid)
			if _direct_address_match(text, cid):
				addressed.append(cid)
		if addressed.size() == 1 and mentioned.size() <= 1:
			target_cid = addressed[0]
		elif (mentioned.is_empty()
				and not _text_has_any(text, NON_ENGAGE_ACTIONS)
				and not _last_engaged_cid.is_empty()
				and _stays.has(_last_engaged_cid)):
			var prev: Dictionary = _stays[_last_engaged_cid]
			if int(prev.get("last_engaged_turn", -99)) == _turn_token - 1:
				target_cid = _last_engaged_cid
		else:
			return extended
	if target_cid.is_empty() or not _stays.has(target_cid):
		return extended
	var stay: Dictionary = _stays[target_cid]
	_last_engaged_cid = target_cid
	stay["last_engaged_turn"] = _turn_token
	# 2. 一次来访限挽留 1 次、最多续 MAX_GRACE_TURNS 回合，且 offered==true 后不可逆禁止再续期。
	if stay.get("offered", false) == true or int(stay.get("grace_used", 0)) >= MAX_GRACE_TURNS:
		return extended
	if stay.get("due", false) == true:
		stay["due"] = false
		stay["grace_used"] = MAX_GRACE_TURNS
		stay["grace_left"] = MAX_GRACE_TURNS
		stay["budget"] = int(stay.get("turns", 0)) + MAX_GRACE_TURNS
		_store.dirty = true
		extended.append(target_cid)
	return extended


## v1.5 #2：解析卡片到场名单；多人卡取 card.arrival_chars，否则走单人 [pick.cid]。
static func _arrival_targets(pick: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var row := Types.CandidateRow.from_dict(pick)
	if not row.card.is_empty():
		var arr: Variant = row.card.get("arrival_chars")
		if arr is Array and not (arr as Array).is_empty():
			for item: Variant in (arr as Array):
				var cid := str(item).strip_edges()
				if not cid.is_empty() and cid not in out:
					out.append(cid)
	if out.is_empty():
		var solo := row.cid.strip_edges()
		if not solo.is_empty():
			out.append(solo)
	return out


## v1.5 #2：顺序单元素 [cid] 多人原子上门 Saga（绝不向 try_sync_npc_arrival 传多人数组，0 触碰 active_portraits）。
func _run_multi_arrival_saga(
	sm: Node,
	targets: Array[String],
	s: Dictionary,
	trip_window: int,
	card_id: String,
	diagnostics: Array[String],
) -> Dictionary:
	# Phase 0：现场保护快照，后续回滚严禁误删 pre_existing 原住民。
	var pre_existing := {}
	for table: Dictionary in _presence_tables().values():
		for existing_cid: Variant in table.keys():
			pre_existing[str(existing_cid)] = true
	var hard_locked := _hard_locked_map(targets)
	var staged: Array[Dictionary] = []
	var failed_cid := ""
	var failed_ret := ""
	# Phase 1：STAGING 顺序逐人单元素 [cid] 入场并逐人核验（先过 P1 硬锁与已在场预检，绝不绕过）。
	for target_cid: String in targets:
		if hard_locked.has(target_cid):
			failed_cid = target_cid
			failed_ret = "hard_locked"
			diagnostics.append(_arrival_diagnostics(card_id, target_cid, failed_ret))
			break
		if pre_existing.has(target_cid):
			diagnostics.append(_arrival_diagnostics(card_id, target_cid, "pre_existing"))
			continue
		var channel := _safe_arrival(sm, target_cid, s, trip_window)
		_bound_tables = _presence_tables()
		var ret := str(channel.get("ret", "Nil"))
		diagnostics.append(_arrival_diagnostics(card_id, target_cid, ret))
		var target_sources := {}
		for side: String in _bound_tables:
			var table: Dictionary = _bound_tables[side]
			if table.get(target_cid) is Dictionary:
				target_sources[side] = _signature(table[target_cid])
				_bind_entry(target_cid, table, target_sources[side])
		if target_sources.is_empty():
			failed_cid = target_cid
			failed_ret = ret
			break
		staged.append({ "cid": target_cid, "sources": target_sources, "trip": channel.get("trip", {}) })
	# Phase 2：全员成功或逆序全量回滚。
	var expected_staged := 0
	for target_cid: String in targets:
		if not pre_existing.has(target_cid):
			expected_staged += 1
	if failed_cid.is_empty() and staged.size() == expected_staged:
		_saga_seq += 1
		return {
			"ok": true,
			"staged": staged,
			"all_pre_existing": expected_staged == 0,
			"group_id": "saga_%d_%d" % [int(s.get("total", 0)), _saga_seq],
		}
	for i: int in range(staged.size() - 1, -1, -1):
		var item: Dictionary = staged[i]
		var rc := str(item.get("cid", ""))
		if pre_existing.has(rc):
			continue
		_erase_owned(rc)
		var rtrip: Variant = item.get("trip")
		if rtrip is Dictionary and not (rtrip as Dictionary).is_empty():
			_rollback_trip(sm, rc, rtrip as Dictionary)
		_bound_tables = _presence_tables()
		if _has_presence(_bound_tables, rc):
			_store._persist.log_line("COMPENSATION_RESIDUAL cid=%s card=%s" % [rc, card_id])
	return { "ok": false, "failed_cid": failed_cid, "failed_ret": failed_ret, "staged": [] }


func _safe_arrival(sm: Node, cid: String, s: Dictionary, trip_window: int) -> Dictionary:
	var arrivals: Array[String] = [cid]
	if not (sm.has_method("get_npc_node") and sm.has_method("add_future_roam_trip")):
		var reply: Variant = sm.call("try_sync_npc_arrival", arrivals)
		return { "ret": str(reply) if reply is bool else type_string(typeof(reply)), "trip": {} }
	var current_node: String = str(s.get("location", ""))
	var npc_node: Variant = sm.call("get_npc_node", cid)
	if npc_node is String and not current_node.is_empty() and npc_node == current_node:
		var direct: Variant = sm.call("try_sync_npc_arrival", arrivals)
		return { "ret": str(direct) if direct is bool else type_string(typeof(direct)), "trip": {} }
	# Stage P4 原生日程撞车预检：不覆盖、不强拉。
	var plan: Variant = sm.get("daily_roam_plan")
	var mins: int = int(s.get("mins", 0))
	var day: int = int(s.get("day", 0))
	if World.has_native_conflict(plan, cid, current_node, mins, day):
		return { "ret": "conflict", "trip": {} }
	# 构造并强校验 trip；任何字段不合法直接中止（绝不写入宿主）。
	var trip := _build_trip(current_node, s, trip_window)
	if trip.is_empty():
		return { "ret": "invalid_trip", "trip": {} }
	# 仅限追加模式 add_future_roam_trip(..., append=true)，保留目标原生日程、不污染他人。
	sm.call("add_future_roam_trip", cid, day, trip, true)
	var reply2: Variant = sm.call("try_sync_npc_arrival", arrivals)
	# 到场未确认：本次事件彻底作废，先清掉刚追加的 gd_visit 行程，再交回重试/干净空过。
	if not _arrival_confirmed(sm, cid):
		_rollback_trip(sm, cid, trip)
		return { "ret": "arrival_unconfirmed", "trip": {} }
	return { "ret": str(reply2) if reply2 is bool else type_string(typeof(reply2)), "trip": trip }


## 到场确认口径：宿主在 scene_presence_overrides[cid] 给出 Dictionary 才算真到场（与 SPEC §5.2 一致）。
func _arrival_confirmed(sm: Node, cid: String) -> bool:
	var table: Variant = sm.get("scene_presence_overrides")
	return table is Dictionary and (table as Dictionary).get(cid) is Dictionary


## 对称清理指定访客的导演临时行程：优先按内存追踪精准回滚；无追踪时仅移除 reason=="gd_visit"。
func _clear_visit_trip(cid: String) -> void:
	var tracked_trip: Dictionary = {}
	if _visit_trips.has(cid):
		var raw_trip: Variant = _visit_trips[cid]
		_visit_trips.erase(cid)
		if raw_trip is Dictionary:
			tracked_trip = raw_trip as Dictionary
	var sm: Node = get_node_or_null("/root/ScheduleManager") if is_inside_tree() else null
	if sm == null:
		return
	if not tracked_trip.is_empty():
		_rollback_trip(sm, cid, tracked_trip)
		return
	_remove_plan_rows(sm, cid, func(rec: Dictionary, _removed: bool) -> bool:
		return str(rec.get("reason", "")) == "gd_visit")


func _remove_plan_rows(sm: Node, cid: String, pred: Callable, fallback_if_absent: bool = false) -> void:
	if sm == null:
		return
	var plan: Variant = sm.get("daily_roam_plan")
	var removed := false
	if plan is Dictionary and (plan as Dictionary).get(cid) is Array:
		var plan_dict: Dictionary = plan as Dictionary
		var rows: Array = plan_dict.get(cid) as Array
		var kept: Array = []
		for row: Variant in rows:
			if row is Dictionary and pred.call(row as Dictionary, removed):
				removed = true
				continue
			kept.append(row)
		if removed and not plan_dict.is_read_only():
			plan_dict[cid] = kept
			return
		if not removed and not fallback_if_absent:
			return
	elif not fallback_if_absent:
		return
	if sm.has_method("conclude_active_trip_on_departure"):
		sm.call("conclude_active_trip_on_departure", cid)


## 到场未确认时回滚本次追加行程：优先精准移除 reason=gd_visit 且 node/start 匹配的条目；
## 容器不可直接删改时退回宿主退场截断，确保 daily_roam_plan 零幽灵残留。
func _rollback_trip(sm: Node, cid: String, trip: Dictionary) -> void:
	var want_node: String = str(trip.get("node", ""))
	var want_start: Variant = trip.get("start")
	_remove_plan_rows(sm, cid, func(rec: Dictionary, removed: bool) -> bool:
		if removed:
			return false
		var start_ok: bool = Content.finite(want_start) and Content.finite(rec.get("start")) \
				and float(rec.get("start")) == float(want_start)
		return str(rec.get("reason", "")) == "gd_visit" and str(rec.get("node", "")) == want_node and start_ok, true)


## 构造导演临时行程字典并强校验（SPEC §5.2）：
## node 非空 String、start/end 合法半开 float 窗口、sub_spot String、reason 固定 "gd_visit"。
func _build_trip(current_node: String, s: Dictionary, trip_window: int) -> Dictionary:
	var mins: int = int(s.get("mins", 0))
	var spot: Variant = s.get("spot")
	if current_node.strip_edges().is_empty() or not spot is String:
		return {}
	var start: float = float(mins)
	var end: float = float(mini(mins + maxi(trip_window, 1), 1439))
	if not (is_finite(start) and is_finite(end) and start >= 0.0 and start < end and end <= 1440.0):
		return {}
	return { "node": current_node, "start": start, "end": end, "sub_spot": spot, "reason": "gd_visit" }

# ---------------------------------------------------------------------------
# v1.2 Phase 1B · M1 世界状态 / M3 饮食桥接的组装（世界读取全部在 world.gd，常数全部在 director_defaults.gd）
# ---------------------------------------------------------------------------


func _world_cfg() -> Dictionary:
	var cfg: Variant = _store.options.get("world")
	return cfg if cfg is Dictionary else Defaults.OPTION_DEFAULTS.world


func _taste_cfg() -> Dictionary:
	var cfg: Variant = _store.options.get("taste")
	return cfg if cfg is Dictionary else Defaults.OPTION_DEFAULTS.taste


func _ensure_taste() -> void:
	if _taste.is_ready():
		return
	var db := get_node_or_null("/root/CardDB")
	var cards: Variant = db.get("characters") if db != null else null
	if cards is Dictionary:
		_taste.refresh(cards, _store.content(Content.CHARACTERS), _store._persist.log_line)


## 活跃流言：world.gd 给出按 day 降序的全部条目，这里去掉超龄（> rumor_max_age_days）与已注入满次数（≥ rumor_max_uses）的，再取前 rumor_top_n 条。
func _active_rumors(bucket: Dictionary, day: int) -> Array:
	var cfg := _world_cfg()
	var out: Array = []
	for r: Dictionary in World.rumors_of(get_node_or_null("/root/ScheduleManager")):
		if out.size() >= int(cfg.get("rumor_top_n", 0)):
			break
		if (day - int(r.day) > int(cfg.get("rumor_max_age_days", 0))
				or Store.rumor_uses(bucket, str(r.key).hash()) >= int(cfg.get("rumor_max_uses", 0))):
			continue
		out.append(r)
	return out


## M1 世界快照：world 交给 director_engine（季节 / 异变 / 流言持有者 / 常数），ineligible 与 date_window 来自 world.availability()。
func _world_snapshot(s: Dictionary, bucket: Dictionary, cids: Array) -> Dictionary:
	var gs := get_node_or_null("/root/GameState")
	var sm := get_node_or_null("/root/ScheduleManager")
	var cfg := _world_cfg()
	var holders := {}
	for r: Dictionary in _active_rumors(bucket, s.day):
		for cid: String in r.holders:
			holders[cid] = true
	var facts := World.availability(gs, sm, cids, s.day, s.mins, s.location, int(cfg.get("date_guard_mins", 0)))
	var incident := World.incident_of(gs, s.day)
	return {"world": cfg.merged({ "season": World.season_of(gs, s.day), "incident": incident, "rumor_holders": holders, "taste": _taste_cfg() }, true),
		"ineligible": facts.blocked, "date_window": facts.date_window, "incident": incident}


## M2 ← M1 接入口：异变活跃时按 stage 取 crisis_by_stage，并把涉案节点经 remote.regions 映射成区域。
## 异变 MOD 未装、未活跃或数据缺键时返回中性值（pending），不抛错。
func _remote_context(s: Dictionary, incident: Dictionary = {}) -> Dictionary:
	var neutral := { "crisis": 1.0, "incident_active": false, "related_clusters": [] }
	var inc := incident if not incident.is_empty() else World.incident_of(get_node_or_null("/root/GameState"), s.day)
	if inc.get("active", false) != true:
		return neutral
	var regions: Dictionary = _remote_cfg().get("regions", {})
	var clusters: Array = []
	for node: Variant in inc.get("related_nodes", []):
		var cluster: Variant = regions.get(node, "")
		if cluster is String and not (cluster as String).is_empty() and cluster not in clusters:
			clusters.append(cluster)
	var table: Variant = _world_cfg().get("crisis_by_stage", [])
	var crisis := 1.0
	if table is Array:
		var ta: Array = table
		if not ta.is_empty():
			crisis = float(ta[clampi(int(inc.get("stage", 0)), 0, ta.size() - 1)])
	return { "crisis": crisis, "incident_active": true, "related_clusters": clusters }


## 与 notes.gd 的 _complete() 同规则补句末标点，长度按实际注入的文本判断，避免恰好 70 字的条目被便签端丢掉。
static func _hook_text(text: String) -> String:
	return text if text.rstrip("”’」』）)").right(1) in "。！？!?；;.…" else text + "。"


static func _first_sentence(text: String) -> String:
	var cut := text.length()
	for mark: String in ["。", "！", "？", "!", "?"]:
		var i := text.find(mark)
		if i >= 0:
			cut = mini(cut, i + 1)
	return text.left(cut).strip_edges()


## {world_hook}：访客持有的流言 → 异变氛围句（stage ≥ 1）→ 其余活跃流言；整句超过 hook_max 就换下一条，不截断。
func _world_hook(s: Dictionary, cid: String) -> Dictionary:
	var cfg := _world_cfg()
	var limit := int(cfg.get("hook_max", 0))
	if limit <= 0:
		return {}
	var rumors := _active_rumors(_store.slot(_world_key), s.day)
	var prefix := str(cfg.get("rumor_prefix", ""))
	var held := rumors.filter(func(r: Dictionary) -> bool: return cid in r.holders)
	for r: Dictionary in held:
		var text := _hook_text(prefix + _first_sentence(r.topic))
		if text.length() <= limit:
			return { "text": text, "tag": str(r.key).hash() }
	var inc := World.incident_of(get_node_or_null("/root/GameState"), s.day)
	var lines: Variant = cfg.get("incident_hooks", [])
	if inc.active and int(inc.stage) >= 1 and lines is Array:
		var la: Array = lines
		if not la.is_empty():
			return { "text": _hook_text(str(la[posmod(("%s|%d" % [cid, s.day]).hash(), la.size())])) }
	for r: Dictionary in rumors:
		var text := _hook_text(prefix + _first_sentence(r.topic))
		if text.length() <= limit:
			return { "text": text, "tag": str(r.key).hash() }
	return {}


## M3 饮食引子：只在 taste.card_ids 的卡上；负好感、异变 stage ≥ suppress_stage、此人最近 cooldown_visits 次来访用过，都不给。
func _taste_hook(s: Dictionary, pick: Dictionary) -> String:
	var cfg := _taste_cfg()
	var row := Types.CandidateRow.from_dict(pick)
	if row.card.get("id", "") not in cfg.get("card_ids", []) or row.negative:
		return ""
	var gs := get_node_or_null("/root/GameState")
	var inc := World.incident_of(gs, s.day)
	if inc.active and int(inc.stage) >= int(cfg.get("suppress_stage", 99)):
		return ""
	if Store.taste_recent(_store.slot(_world_key), row.cid, int(cfg.get("cooldown_visits", 0))):
		return ""
	_ensure_taste()
	var treat := _taste.pick_social_treat(row.cid, s.time_slot, World.season_of(gs, s.day))
	if treat.is_empty():
		return ""
	var who: String = row.name.strip_escapes().left(12)
	# v1.2 UX（P2）：用 taste_bridge 映射好的自然短语（如「烈酒」「下酒小菜」），不再直接拼夜雀食堂的机制标签。
	var text: String = "%s偏爱%s，带来的东西可以贴着这个口味，点到为止。" % [who, str(treat.get("phrase", ""))]
	if str(treat.get("phrase", "")).is_empty():
		return ""
	return text if text.length() <= int(cfg.get("hook_max", 0)) else ""


## 偏远区快照：配置 + 玩家已踏足的区域 + 异变上下文，交给 director_engine.remote_info()。
func _remote_snapshot(bucket: Dictionary, ctx: Dictionary) -> Dictionary:
	var cfg := _remote_cfg()
	var regions: Dictionary = cfg.get("regions", {})
	var visited := {}
	for node: Variant in bucket.get("visited_nodes", {}):
		var cluster: Variant = regions.get(node, "")
		if cluster is String and not (cluster as String).is_empty():
			visited[cluster] = true
	return cfg.merged(ctx, true).merged({ "visited_clusters": visited }, true)


## 远客来访理由：按区域取理由池（缺区域用 _default），异变期用 incident / related，空池回退 normal。
func _arrival_reason(pick: Dictionary, s: Dictionary, ctx: Dictionary) -> String:
	var reasons: Variant = _remote_cfg().get("arrival_reasons", {})
	if not reasons is Dictionary:
		return ""
	var row := Types.CandidateRow.from_dict(pick)
	var cluster: String = row.cluster
	var reas_d: Dictionary = reasons
	var pools: Variant = reas_d.get(cluster, reas_d.get("_default", {}))
	if not pools is Dictionary:
		return ""
	var pools_d: Dictionary = pools
	var kind := "normal"
	if ctx.get("incident_active", false) == true:
		kind = "related" if cluster in ctx.get("related_clusters", []) else "incident"
	var lines: Variant = pools_d.get(kind, [])
	if not lines is Array or (lines as Array).is_empty():
		lines = pools_d.get("normal", [])
	if not lines is Array or (lines as Array).is_empty():
		return ""
	var la: Array = lines
	return str(la[posmod(("%s|%d|%s" % [row.cid, s.day, str(row.card.get("id", ""))]).hash(), la.size())])


func _layer_trace(rows: Array, snap: Dictionary) -> Dictionary:
	var total := 0.0
	var offstage := 0.0
	for row: Dictionary in rows:
		total += float(row.get("weight", 0.0))
		if str(row.get("group", "")) == "offstage":
			offstage += float(row.get("weight", 0.0))
	return {"rows": rows, "known": 0.0, "strangers": 0.0, "scale": 1.0, "active": total, "offstage": offstage,
		"scene": Rules.scene_of(snap), "quiet": 1.0, "early_bonus": 0.0, "gate_mult": 1.0, "p_roll": 1.0, "floor": 0.0,
		"remote_weight": 0.0, "remote_scale": 1.0, "idle": 0.0, "idle_only": false, "total": total, "skipped": {}}


## v1.4 双档同框：optional_co_present 的配角缺席时不拦截，给卡面补一句单人表现指令；同框者在场时点明可按双人展开。
func _apply_co_present(pick: Dictionary) -> Dictionary:
	var row := Types.CandidateRow.from_dict(pick)
	if row.card.is_empty():
		return pick
	var optional: Variant = row.card.get("optional_co_present")
	if not optional is Array or (optional as Array).is_empty():
		return pick
	var present: Array = row.co_present_ids if row.has_co_present_ids else []
	var shown: Array = optional if present.is_empty() else present
	var names: Array[String] = []
	for cid: Variant in shown:
		if cid is String and not (cid as String).is_empty():
			var label: String = _name_for(cid as String).strip_escapes()
			if not label.is_empty() and label not in names:
				names.append(label)
	if names.is_empty():
		return pick
	var host: String = row.name.strip_escapes()
	var line: String = ""
	if present.is_empty():
		line = "同框：%s此刻不在场也未同行，只写%s一人的单人表现，不提缺席角色。" % ["、".join(names), host]
	else:
		line = "同框：%s此刻在场或同行，可依卡面展开双人互动。" % "、".join(names)
	var out := pick.duplicate()
	var c: Dictionary = row.card.duplicate(true)
	var note: String = str(c.get("director_note", ""))
	if not note.is_empty() and not note.ends_with("\n"):
		note += "\n"
	c["director_note"] = note + line
	out["card"] = c
	return out


## 把 plan_turn 的分层跳过统计（reactive:/signature: 前缀）并入 trace.skipped，保留 build_pool 的 Track-A 计数。
static func _merge_layer_skipped(trace: Dictionary, decision: Dictionary) -> void:
	var layer_skips: Variant = decision.get("layer_skipped", {})
	if not layer_skips is Dictionary or (layer_skips as Dictionary).is_empty():
		return
	var merged: Dictionary = {}
	var base: Variant = trace.get("skipped", {})
	if base is Dictionary:
		merged = (base as Dictionary).duplicate()
	merged.merge(layer_skips, true)
	trace["skipped"] = merged


## intimate：亲密回合放行。只增加“伴侣到门外”这一种结果；没成功时不写空闲戳，开关开 / 关时非亲密回合的节奏账本完全一致。
## v1.5 Wave 2B #4：world_signals 双轨过期催办 → 只读钩子条目（落地前不销账）。
func _expired_hooks(s: Dictionary, ext_hooks: Array, people: Dictionary, gs_override: Variant = null) -> Array:
	var gs: Variant = gs_override if gs_override != null else (get_node_or_null("/root/GameState") if is_inside_tree() else null)
	var day: int = int(s.get("day", 0))
	var ext_view: Array = []
	var by_id := {}
	for item: Variant in ext_hooks:
		var h := item as Dictionary
		if h == null:
			continue
		var hi := Types.HookItem.from_dict(h)
		var hid: String = hi.hook_id
		if hid.is_empty() or by_id.has(hid):
			continue
		by_id[hid] = h
		if not hi.has_expires or hi.expires_day < 0:
			continue
		ext_view.append({ "id": hid, "due_day": hi.expires_day, "text": hi.summary })
	var consumed: Dictionary = {}
	if not _world_key.is_empty() and _store.worlds.has(_world_key):
		var bucket: Variant = _store.worlds[_world_key]
		if bucket is Dictionary and (bucket as Dictionary).get("consumed_hooks") is Dictionary:
			consumed = (bucket as Dictionary).consumed_hooks
	var scan: Dictionary = WorldSignals.scan_expired(gs, day, ext_view, consumed)
	var out: Array = []
	for hit: Dictionary in scan.external:
		# 扫描器只给出期限，按 ID 接回信箱原条目，复用 Governor._kind_of 防 grudge/other 误升格 promise。
		var origin: Dictionary = by_id[hit.hook_id]
		var gkind: String = Governor._kind_of(origin)
		var raw_type := str(origin.get("type", "")).strip_edges()
		var htype := raw_type if not raw_type.is_empty() else gkind
		var types: Array = [htype]
		if gkind == Governor.KIND_GRUDGE and "grudge" not in types:
			types.append("grudge")
		elif gkind == Governor.KIND_PROMISE:
			if "promise" not in types: types.append("promise")
			if "untracked_promise" not in types: types.append("untracked_promise")
		types.append("expired")
		out.append(origin.merged({"kind": gkind, "types": types, "source": "external", "is_promise": gkind == Governor.KIND_PROMISE,
			"expires_day": hit.due_day, "overdue_days": hit.overdue_days}, true))
	for item: Variant in scan.get("native", []):
		var hit := item as Dictionary
		if hit == null:
			continue
		var text := str(hit.get("text", ""))
		var owner: String = Rules.hook_owner(text, people)
		if owner.is_empty():
			continue
		var normalized: Dictionary = Admission.normalize_promise_text(text)
		if bool(normalized.get("done", false)):
			continue
		var key: String = str(normalized.text)
		var memory_id: String = Admission.memory_hook_id(key, owner)
		if consumed.has(memory_id):
			continue
		out.append({"hook_id": memory_id, "char_id": owner, "types": ["memory_hook", "promise", "untracked_promise", "expired"],
			"summary": text, "source": "native", "is_promise": true,
			"expires_day": int(hit.get("due_day", 0)), "overdue_days": int(hit.get("overdue_days", 0))})
	return out


func _restore_track_b_miss(
	bucket: Dictionary,
	previous: Variant,
	had: bool,
	stamp: Dictionary,
	miss_marked: bool,
) -> void:
	_store.restore_track_b_miss(bucket, previous, had, stamp, miss_marked)


func _build_turn_snap(
	s: Dictionary,
	left: Array,
	social: Dictionary,
	catalog: Dictionary,
	world: Dictionary,
	bucket: Dictionary,
	cfg: Dictionary,
	intimate: bool,
) -> Dictionary:
	var gs := get_node_or_null("/root/GameState")
	var sm := get_node_or_null("/root/ScheduleManager")
	var snap := s.merged(social)
	snap.departed = left
	var reserved := {}
	for table: Dictionary in _bound_tables.values():
		reserved.merge(table)
	snap.reserved = reserved
	snap.can_arrive = not _bound_tables.is_empty() and sm != null and sm.has_method("try_sync_npc_arrival")
	snap.intimacy_partner_only = intimate
	snap.frequency = str(cfg.frequency)
	snap.options = cfg
	snap.world = world.world
	snap.ineligible = world.ineligible
	# v1.5 Wave 1A：真黑名单动态世界目录（拉黑 > 覆写 > 运行时动态发现默认开放）。
	snap.nodes = catalog.nodes
	snap.node_disabled = (catalog.disabled as Dictionary).has(str(s.get("location", "")))
	snap.hard_locked = _hard_locked_map((social.people as Dictionary).keys())
	snap.immersion = _immersion_cfg()
	snap.char_until = bucket.get("char_until", {})
	var people_map: Dictionary = social.get("people") if social.get("people") is Dictionary else {}
	var raw_ext_hooks: Array = _store.external_hooks()
	var ext_hooks: Array = Rules.govern_active_hooks(
		snap.get("hooks"),
		raw_ext_hooks,
		people_map,
		bucket.get("consumed_hooks"),
		int(s.get("day", 0)),
		int(s.get("total", 0)),
	)
	snap.external_hooks = ext_hooks
	snap.hooks_governed = true
	snap.signals = WorldSignals.collect_all(gs, sm)
	snap.expired_hooks = _expired_hooks(s, raw_ext_hooks, social.people)
	var remote_ctx := _remote_context(s, world.incident)
	snap.remote = _remote_snapshot(bucket, remote_ctx)
	return { "snap": snap, "remote_ctx": remote_ctx, "sm": sm }


func _resolve_plan_pick(decision: Dictionary, turn: Dictionary) -> Dictionary:
	var layer: String = str(decision.get("layer", "ambient"))
	var bucket: Dictionary = turn.bucket
	var s: Dictionary = turn.s
	var snap: Dictionary = turn.snap
	var trace: Dictionary = turn.trace
	var idle: int = int(turn.idle)
	var intimate: bool = bool(turn.intimate)
	var miss_marked: bool = bool(turn.miss_marked)
	var dirty_before: bool = bool(turn.dirty_before)
	_last_obs["track"] = layer
	_last_obs["nothing_w"] = float(decision.get("w_nothing", -1.0))
	_last_obs["miss_streak"] = Rhythm.track_b_miss_streak(bucket)
	if layer == "blocked":
		var reason: String = str(decision.get("reason", "track_b_buffer"))
		trace["skipped"] = decision.get("layer_skipped", {})
		trace["layer"] = layer
		if reason == "min_gap":
			_store.record_gap_turn(bucket, s)
		if intimate:
			return { "exit": "R5 partner_only " + reason }
		return { "exit": _settle_idle(bucket, s, idle, reason) }
	var pool := {}
	var result := {}
	var layer_rows: Array = []
	var pick := {}
	if layer == "ambient":
		if bool(decision.get("nothing", false)):
			# Step 1 抽中空签（miss 已于上方 mark）：坐实空过，不再二次抽 ambient。
			if intimate:
				_restore_track_b_miss(bucket, turn.miss_before, bool(turn.had_miss), s, miss_marked)
				if not dirty_before:
					_store.dirty = false
				return { "exit": "R5 partner_only nothing" }
			if miss_marked and not _store.flush():
				_restore_track_b_miss(bucket, turn.miss_before, bool(turn.had_miss), s, miss_marked)
				_store.dirty = dirty_before
				return { "exit": "state_unwritable" }
			return { "exit": _settle_idle(bucket, s, idle, "nothing") }
		if decision.has("pick"):
			layer_rows = decision.get("rows", [])
			pick = decision.pick
			trace.merge(_layer_trace(layer_rows, snap))
			trace["skipped"] = decision.get("skipped", {})
			trace["layer"] = "ambient"
		else:
			# 罕见兜底：ambient 轨除空签外无候选，走 Track-A 池抽签保持旧基准（日上限已在上方拦截）。
			pool = Rules.build_pool(snap, bucket, turn.events)
			trace.merge(pool)
			_merge_layer_skipped(trace, decision)
			result = Rules.draw(pool, int(turn.native_seed), bool(turn.forced), str(turn.requested))
			if not result.has("pick"):
				return { "exit": _settle_idle(bucket, s, idle, str(result.get("reason", "empty_pool"))) }
			pick = result.pick
	else:
		layer_rows = decision.get("rows", [])
		pick = decision.pick
		trace.merge(_layer_trace(layer_rows, snap))
		trace["skipped"] = decision.get("skipped", {})
		trace["layer"] = layer
	return { "layer": layer, "pool": pool, "result": result, "layer_rows": layer_rows, "pick": pick }


func _retry_solo_pick(
	plan: Dictionary,
	turn: Dictionary,
	excluded_cid: String,
	attempt: int,
	solo_only: bool,
) -> Dictionary:
	var layer: String = str(plan.layer)
	var pool: Dictionary = plan.pool
	var layer_rows: Array = plan.layer_rows
	var keep := func(r: Dictionary) -> bool:
		if r.cid == excluded_cid or _has_presence(_bound_tables, r.cid):
			return false
		return not solo_only or _arrival_targets(r).size() <= 1
	if layer == "ambient" and pool.has("rows"):
		# 同一次进池，不重建、不重开外门；所有卡一并剔除被拒者及宿主刚接管的人。
		pool.rows = (pool.rows as Array).filter(keep)
		var res := Rules.draw(pool, int(turn.native_seed) + attempt + 1, bool(turn.forced), str(turn.requested), true)
		plan.result = res
		return res.pick if res.has("pick") else {}
	layer_rows = layer_rows.filter(keep)
	plan.layer_rows = layer_rows
	if layer_rows.is_empty():
		return {}
	var stream_prefix := "retry_solo_" if solo_only else "retry_"
	var next_row := Rules.pick_from_rows(layer_rows, turn.snap, stream_prefix + layer + "_" + str(attempt))
	if not next_row.is_empty() and layer == "reactive":
		next_row = Rules.inject_hook(next_row, str(next_row.get("hook_summary", "")), turn.cfg)
	return next_row


func _attempt_arrivals(sm: Node, turn: Dictionary, plan: Dictionary) -> Dictionary:
	var s: Dictionary = turn.s
	var cfg: Dictionary = turn.cfg
	var trace: Dictionary = turn.trace
	var pick: Dictionary = plan.pick
	var cid: String = ""
	var sources := {}
	var solo_trip := {}
	var staged_group: Array[Dictionary] = []
	var group_id: String = ""
	var saga_fallback_used := false
	var diagnostics: Array[String] = []
	var max_retries: int = clampi(int(cfg.get("max_arrival_retries", Defaults.OPTION_DEFAULTS.max_arrival_retries)),
		int(Defaults.INT_RANGES.max_arrival_retries[0]), int(Defaults.INT_RANGES.max_arrival_retries[1]))
	var trip_window: int = clampi(int(cfg.get("trip_window_mins", Defaults.OPTION_DEFAULTS.trip_window_mins)),
		int(Defaults.INT_RANGES.trip_window_mins[0]), int(Defaults.INT_RANGES.trip_window_mins[1]))
	var max_attempts: int = maxi(max_retries + 1, 2) if _arrival_targets(pick).size() > 1 else max_retries + 1
	for attempt: int in max_attempts:
		var targets := _arrival_targets(pick)
		cid = targets[0] if not targets.is_empty() else ""
		if targets.is_empty():
			diagnostics.append(_arrival_diagnostics(pick.card.id, "", "not_called"))
			break
		if targets.size() > 1:
			# v1.5 #2：多人结伴上门走顺序单元素 [cid] 原子 Saga。
			var saga := _run_multi_arrival_saga(sm, targets, s, trip_window, str(pick.card.id), diagnostics)
			if bool(saga.get("ok", false)):
				staged_group = saga.get("staged", [])
				var all_pre_existing := bool(saga.get("all_pre_existing", false))
				group_id = str(saga.get("group_id", ""))
				if not staged_group.is_empty():
					sources = (staged_group[0] as Dictionary).get("sources", {})
					var prev_cid: String = str(pick.get("cid", ""))
					cid = str((staged_group[0] as Dictionary).get("cid", cid))
					pick = pick.duplicate()
					pick["cid"] = cid
					if cid != prev_cid:
						pick["name"] = _name_for(cid)
					var extra_members: Array[Dictionary] = []
					for item: Dictionary in staged_group:
						extra_members.append({ "cid": str(item.get("cid", "")), "sources": item.get("sources", {}) })
					pick["group_members"] = extra_members
				elif all_pre_existing:
					# 全部目标已在场：清空 cid/pick["cid"]，避免 _store.record() 写入空 presence 导致读档清盘。
					cid = ""
					sources = {}
					pick = pick.duplicate()
					pick["cid"] = ""
				break
			var failed_cid := str(saga.get("failed_cid", ""))
			if not failed_cid.is_empty():
				Admission.mark_arrival_rejected(failed_cid, s)
			# 组合卡失败后仅允许静默重抽普通单人卡最多 1 次，再失败干净空过。
			if saga_fallback_used:
				sources = {}
				staged_group = []
				break
			saga_fallback_used = true
			var solo_next := _retry_solo_pick(plan, turn, failed_cid, attempt, true)
			if solo_next.is_empty():
				sources = {}
				staged_group = []
				break
			pick = solo_next
			continue
		# 安全临时来访通道：已在当前节点直接 try_sync；否则强校验 trip 后 add_future_roam_trip(..., true)。
		var channel := _safe_arrival(sm, cid, s, trip_window)
		solo_trip = channel.get("trip", {}) if channel.get("trip") is Dictionary else {}
		_bound_tables = _presence_tables()
		# 返回值只用于诊断；不把宿主回执的正文、数值或对象写进日志。
		diagnostics.append(_arrival_diagnostics(pick.card.id, cid, str(channel.get("ret", "Nil"))))
		for side: String in _bound_tables:
			var table: Dictionary = _bound_tables[side]
			if table.get(cid) is Dictionary:
				sources[side] = _signature(table[cid])
				_bind_entry(cid, table, sources[side])
		if not sources.is_empty() or saga_fallback_used or attempt == max_retries:
			break
		# 撞车/拒收零消耗：记入会话负向缓存，改抽池中下一合格候选（不写记录、不扣冷却、不推进 miss_streak）。
		Admission.mark_arrival_rejected(cid, s)
		var next_pick := _retry_solo_pick(plan, turn, cid, attempt, false)
		if next_pick.is_empty():
			break
		pick = next_pick
	trace.arrival = " | ".join(diagnostics)
	if not pick.is_empty():
		pick = _apply_co_present(pick)
		var chosen_hook := str(pick.get("hook_id", ""))
		_last_obs["hook_id"] = "-" if chosen_hook.is_empty() else chosen_hook
	return {
		"pick": pick,
		"cid": cid,
		"sources": sources,
		"solo_trip": solo_trip,
		"staged_group": staged_group,
		"group_id": group_id,
	}


func _commit_or_rollback_arrival(sm: Node, turn: Dictionary, arrival: Dictionary) -> String:
	var s: Dictionary = turn.s
	var bucket: Dictionary = turn.bucket
	var snap: Dictionary = turn.snap
	var idle: int = int(turn.idle)
	var intimate: bool = bool(turn.intimate)
	var forced: bool = bool(turn.forced)
	var miss_before: Variant = turn.miss_before
	var had_miss: bool = bool(turn.had_miss)
	var miss_marked: bool = bool(turn.miss_marked)
	var pick: Dictionary = arrival.pick
	var cid: String = str(arrival.cid)
	var sources: Dictionary = arrival.sources
	var solo_trip: Dictionary = arrival.solo_trip
	var staged_group: Array[Dictionary] = arrival.staged_group
	var group_id: String = str(arrival.group_id)
	if not cid.is_empty():
		if sources.is_empty():
			if forced and not _set_force(true):
				_restore_track_b_miss(bucket, miss_before, had_miss, s, miss_marked)
				return "config_unwritable"
			# 撞车与拒收零消耗铁律：到场未确认时本回合彻底作废——
			# 不写 s.records、不扣冷却、不改 miss_streak、不消耗日上限、不销账 consumed_hooks、不推进空闲。
			_restore_track_b_miss(bucket, miss_before, had_miss, s, miss_marked)
			if intimate:
				return "R5 partner_only arrival_unconfirmed"
			return "arrival_unconfirmed"
		if not staged_group.is_empty():
			for item: Dictionary in staged_group:
				var mcid := str(item.get("cid", ""))
				var msources: Dictionary = item.get("sources", {})
				_director_visitors[mcid] = msources.get("sm", msources.get("gs"))
				_stays[mcid] = { "turns": 0, "budget": pick.budget, "due": false, "grace_used": 0, "grace_left": 0, "offered": false, "last_engaged_turn": -1, "group_id": group_id }
		else:
			_director_visitors[cid] = sources.get("sm", sources.get("gs"))
			_stays[cid] = { "turns": 0, "budget": pick.budget, "due": false, "grace_used": 0, "grace_left": 0, "offered": false, "last_engaged_turn": -1 }
	if intimate or pick.get("remote", false) == true or not group_id.is_empty():
		pick = pick.duplicate()  # 浅拷贝：card 仍是同一引用，只给本次待注入签加标记，不回写池行。
		if intimate:
			pick["soft_move"] = true
		if pick.get("remote", false) == true:
			pick["remote_cooldown_mins"] = int((snap.remote as Dictionary).get("cooldown_mins", 0))
			pick["arrival_reason"] = _arrival_reason(pick, s, turn.remote_ctx)
		if not group_id.is_empty():
			pick["group_id"] = group_id
	if not _store.record(bucket, s, pick, idle, sources):
		_restore_track_b_miss(bucket, miss_before, had_miss, s, miss_marked)
		if not staged_group.is_empty():
			for item: Dictionary in staged_group:
				var mcid := str(item.get("cid", ""))
				_release(mcid, "write_rollback", s, false)
				var mtrip: Variant = item.get("trip")
				if mtrip is Dictionary and not (mtrip as Dictionary).is_empty():
					_rollback_trip(sm, mcid, mtrip as Dictionary)
		elif not cid.is_empty():
			_release(cid, "write_rollback", s, false)
			if not solo_trip.is_empty():
				_rollback_trip(sm, cid, solo_trip)
		_store.flush()
		if forced:
			_set_force(true)
		return "state_unwritable"
	if not cid.is_empty():
		if not staged_group.is_empty():
			for item: Dictionary in staged_group:
				var mcid := str(item.get("cid", ""))
				var mtrip_v: Variant = item.get("trip")
				if not mcid.is_empty() and mtrip_v is Dictionary and not (mtrip_v as Dictionary).is_empty():
					_visit_trips[mcid] = (mtrip_v as Dictionary).duplicate(true)
		elif not solo_trip.is_empty():
			_visit_trips[cid] = solo_trip.duplicate(true)
	_pending_pick = pick
	_apply_post_writeback(pick, s)
	_sync_director_ui()
	_publish_locker(true)
	return ""


func _try_event(s: Dictionary, left: Array, trace: Dictionary, intimate: bool = false) -> String:
	var bucket: Dictionary = _store.slot(_world_key)
	var cfg: Dictionary = _store.options
	_last_obs = {"track": "-", "location": str(s.get("location", "")), "hook_id": "-", "nothing_w": -1.0,
		"miss_streak": Rhythm.track_b_miss_streak(bucket)}
	if _turn_had_visit or not _director_visitors.is_empty():
		return "visitor_departed" if _director_visitors.is_empty() else "visitor_present"
	var db := get_node_or_null("/root/CardDB")
	var catalog := _catalog(db)
	var social := World.social(
		get_node_or_null("/root/GameState"),
		db,
		_store.content(Content.CHARACTERS),
		_immersion_cfg(),
		catalog,
	)
	if social.is_empty():
		return "R8 bad_social_state"
	var idle := Store.idle_count(bucket, s.day, s.total, cfg.frequency)
	var world := _world_snapshot(s, bucket, (social.people as Dictionary).keys())
	# M1 正式赴约保护：玩家正在未完成约定的地点与时间窗内，压制一切随机来访（不扣空闲，同红线）。
	if world.date_window:
		return "M1 player_date_window"
	var built := _build_turn_snap(s, left, social, catalog, world, bucket, cfg, intimate)
	var snap: Dictionary = built.snap
	var sm: Node = built.sm
	var events: Dictionary = _store.content(Content.EVENTS)
	var native_seed := Rules.seed_for(s)
	var forced: bool = cfg.debug_force_next
	var requested: String = cfg.debug_card_id if forced else ""
	# SPEC §4.1：玩家拉黑节点整点禁用（干净空过，不消耗节奏、不记账）。
	if snap.get("node_disabled", false) == true:
		return "N node_disabled"
	# v1.5：custom_daily_cap > 0 时对全轨道当日触发总数硬生效（reactive 也不得绕过）。
	var cap_now: int = int(cfg.get("custom_daily_cap", 0))
	if cap_now > 0 and Store.day_total(bucket, s.day) >= cap_now:
		if intimate:
			return "R5 partner_only daily_limit"
		return _settle_idle(bucket, s, idle, "daily_limit")
	var miss_before: Variant = bucket.get("track_b_miss")
	var had_miss: bool = bucket.has("track_b_miss")
	var decision: Dictionary = Rules.plan_turn(snap, bucket, events, cfg, idle, forced, requested)
	var miss_marked: bool = decision.has("miss_streak")
	var dirty_before: bool = _store.dirty
	if miss_marked:
		_store.mark_track_b_miss(bucket, int(decision.miss_streak), s)
	var turn := {
		"s": s,
		"bucket": bucket,
		"snap": snap,
		"events": events,
		"cfg": cfg,
		"idle": idle,
		"native_seed": native_seed,
		"forced": forced,
		"requested": requested,
		"intimate": intimate,
		"miss_before": miss_before,
		"had_miss": had_miss,
		"miss_marked": miss_marked,
		"dirty_before": dirty_before,
		"trace": trace,
		"remote_ctx": built.remote_ctx,
	}
	var plan := _resolve_plan_pick(decision, turn)
	if plan.has("exit"):
		return str(plan.exit)
	# 先落实隐藏开关的一次性消费，再请求到场。宿主拒绝或记账失败则归还。
	if forced and not _set_force(false):
		_restore_track_b_miss(bucket, miss_before, had_miss, s, miss_marked)
		return "config_unwritable"
	var arrival := _attempt_arrivals(sm, turn, plan)
	return _commit_or_rollback_arrival(sm, turn, arrival)


func emergency_clear_visitors() -> Dictionary:
	var cleared: Array[String] = []
	var names: Array[String] = []
	var result := { "ok": false, "cleared": cleared, "cleared_names": names, "portrait_synced": false }
	if not _framework_enabled():
		return result
	if not _director_visitors.is_empty():
		var candidates := _director_visitors.keys()
		var pending_cids: Array[String] = Store.pick_cids(_pending_pick)
		var epoch := _world_epoch
		_observe_between_hooks()
		_release_all("button", _last, false)
		var gs := get_node_or_null("/root/GameState")
		var identity := World.identity(gs)
		# 不拿旧账本改新舞台，也不请走仍被原版或他方留场的角色。
		if epoch == _world_epoch and identity.get("created", false) and identity.key == _world_key:
			var tables := _presence_tables()
			for cid: String in candidates:
				if not _has_presence(tables, cid) and not _kept_by_host(gs, cid):
					cleared.append(cid)
					names.append(_name_for(cid) if pending_cids.has(cid) else _departed_name(cid))
			result.portrait_synced = _sync_cleared_portraits(gs, cleared)
	result.ok = not _store.dirty or _store.flush()
	_sync_director_ui()
	_store._persist.log_line("emergency_clear cleared=%d portrait_synced=%s state_saved=%s" % [cleared.size(), result.portrait_synced, result.ok])
	return result


func _portrait_scene() -> Node:
	var scene := get_tree().current_scene
	if is_instance_valid(scene) and not scene.is_queued_for_deletion() and "_last_portraits" in scene:
		return scene
	# 加载桥也可能将主场景直接挂在 root 下。
	for child: Node in get_tree().root.get_children():
		if not child.is_queued_for_deletion() and "_last_portraits" in child and child.has_method("_update_vn_stage"):
			return child
	return null


func _sync_cleared_portraits(gs: Node, cleared: Array[String]) -> bool:
	if cleared.is_empty():
		return false
	var main := _portrait_scene()
	var active: Variant = gs.get("active_portraits") if "active_portraits" in gs else null
	var last: Variant = main.get("_last_portraits") if main != null else null
	# 只由紧急清场调用。正常回合的立绘完全交给名单锁。
	for cid: String in cleared:
		if active is Dictionary:
			(active as Dictionary).erase(cid)
		if last is Dictionary:
			(last as Dictionary).erase(cid)
	if not (active is Dictionary and last is Dictionary):
		return false
	if not main.is_inside_tree() or not main.is_node_ready() or not main.has_method("_update_vn_stage"):
		return false
	if "_portrait_row" in main:
		var row: Variant = main.get("_portrait_row")
		if typeof(row) != TYPE_OBJECT or not is_instance_valid(row) or not row is Control:
			return false
		var row_c := row as Control
		if not row_c.is_inside_tree() or row_c.is_queued_for_deletion():
			return false
	main.call("_update_vn_stage")
	return true


func _process(delta: float) -> void:
	if _variant_conflict_disabled:
		return
	_tick += delta
	if _tick < 0.45:
		return
	_tick = 0.0
	_monitor()


func _monitor() -> void:
	if _variant_conflict_disabled:
		return
	_check_director_ui_conflict()
	if is_external_timestop_active():
		if _store.dirty:
			_store.flush()
		_check_reload_during_timestop()
	else:
		_ui_reload_sig = ""
		# 用户开关只停回合；已启动的账本仍需清理和补写，F12 禁用则不处理。
		var initialized := not _director_visitors.is_empty() or _store.dirty or _store.loaded
		if _director_enabled() or (initialized and _framework_enabled()):
			_observe_between_hooks()
			_publish_locker(true)
	_sync_director_ui()


func _observe_between_hooks() -> void:
	var change := _observe(World.sample(get_node_or_null("/root/GameState"), _snapshot_options()))
	# 读档已换代；移动只转交给已经发出去、尚未结算的回合。
	if change == "R7 moved" and _turn_token != _settled_token:
		_turn_skip = change


func _sync_director_ui() -> void:
	if _ui == null:
		return
	if not _framework_enabled():
		_ui.call("set_visible_override", _hidden_by_framework, false)
		return
	_ui.call("sync_ui", get_tree().current_scene, get_ui_snapshot())


func set_external_hide_ui(hide_entry: bool) -> void:
	_hidden_by_framework = hide_entry
	if _variant_conflict_disabled:
		return
	if _ui != null:
		_ui.call("set_visible_override", hide_entry, _framework_enabled())
