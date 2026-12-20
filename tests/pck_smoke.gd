extends SceneTree
## 从不含 mods/ 的隔离工程启动；挂包前入口必须不存在，避免源码掩盖漏包。
const Host = preload("res://tests/host.gd")
const ENTRY := "res://mods/autoloads/GensokyoDirector.gd"
const FRONTEND := "res://mods/gensokyo_director/director_ui.gd"
const DEFAULT_CHARS := "res://mods/gensokyo_director/defaults/gensokyo_director_characters.json"
const DEFAULT_EVENTS := "res://mods/gensokyo_director/defaults/gensokyo_director_events.json"
const TEMPLATES := "res://mods/gensokyo_director/defaults/narrative_templates.json"
const TASTE_FALLBACK := "res://mods/gensokyo_director/defaults/taste_fallback_db.json"
const ROOM_OWNERS := "res://mods/gensokyo_director/defaults/room_owners.json"
const NODE_OVERRIDES := "res://mods/gensokyo_director/defaults/node_overrides.json"
const CID := "char_aya_th09"
const EXPECTED_RUNTIME_GD := 13

class ErrorCounter extends Logger:
	var errors := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors += 1

var diagnostics := ErrorCounter.new()
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func _collect_gd(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for name: String in dir.get_files():
		if name.ends_with(".gd"):
			out.append(dir_path.path_join(name))
	for sub: String in dir.get_directories():
		_collect_gd(dir_path.path_join(sub), out)

func _pack_stats(builtin_dir: String, base_ids: Dictionary) -> Dictionary:
	var dir := DirAccess.open(builtin_dir)
	if dir == null:
		return {"exists": false}
	var files: Array[String] = []
	for name: String in dir.get_files():
		if name.ends_with(".json"):
			files.append(name)
	files.sort()
	var seen := base_ids.duplicate()
	var cards := 0
	var empty_packs := 0
	for name in files:
		var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(builtin_dir.path_join(name)))
		if not doc is Dictionary or not doc.get("cards") is Array:
			return {"exists": true, "error": name}
		var rows: Array = doc.get("cards")
		if rows.is_empty():
			empty_packs += 1
		for card: Variant in rows:
			cards += 1
			if card is Dictionary:
				var cid := str(card.get("id", ""))
				if not seen.has(cid):
					seen[cid] = true
	return {"exists": true, "packs": files.size(), "cards": cards,
		"empty_packs": empty_packs, "unique": seen.size()}

func _public_leaks(cards: Array, whitelist: Dictionary) -> int:
	var token_re := RegEx.create_from_string("\\bchar_[a-z0-9_]+")
	var suffix_re := RegEx.create_from_string("^(char_[a-z0-9_]+)_c\\d{3}$")
	var leaks := 0
	for card: Variant in cards:
		for match_obj: RegExMatch in token_re.search_all(JSON.stringify(card)):
			var token := match_obj.get_string()
			if token == "char_name" or whitelist.has(token):
				continue
			var suffix := suffix_re.search(token)
			if suffix != null and whitelist.has(suffix.get_string(1)):
				continue
			leaks += 1
	return leaks

func _json_leaks(doc: Variant, whitelist: Dictionary) -> int:
	var token_re := RegEx.create_from_string("\\bchar_[a-z0-9_]+")
	var suffix_re := RegEx.create_from_string("^(char_[a-z0-9_]+)_c\\d{3}$")
	var leaks := 0
	for match_obj: RegExMatch in token_re.search_all(JSON.stringify(doc)):
		var token := match_obj.get_string()
		if token == "char_name" or whitelist.has(token):
			continue
		var suffix := suffix_re.search(token)
		if suffix != null and whitelist.has(suffix.get_string(1)):
			continue
		leaks += 1
	return leaks

func _parse_args() -> Dictionary:
	var opts := {"pck": "", "variant": "personal"}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var arg := args[i]
		if arg.begins_with("--pck="):
			opts.pck = arg.trim_prefix("--pck=")
		elif arg == "--pck" and i + 1 < args.size():
			opts.pck = args[i + 1]
			i += 1
		elif arg.begins_with("--variant="):
			opts.variant = arg.trim_prefix("--variant=")
		elif arg == "--variant" and i + 1 < args.size():
			opts.variant = args[i + 1]
			i += 1
		i += 1
	return opts

func _repo_root() -> String:
	# 从隔离工程 res:// 向上寻找含 modmeta/mod.json 的仓库根；找不到返回空串。
	var dir := ProjectSettings.globalize_path("res://")
	for _i in range(8):
		if dir == "":
			break
		if FileAccess.file_exists(dir.path_join("modmeta/mod.json")):
			return dir
		var parent := dir.get_base_dir()
		if parent == "" or parent == dir:
			break
		dir = parent
	return ""

func _default_pack_path(variant: String) -> String:
	# P2：未传 --pck 时按 --variant 与 modmeta/mod.json 版本号拼 dist/gensokyo_director_{variant}_v{ver}.pck。
	var root := _repo_root()
	if root == "":
		return ""
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(root.path_join("modmeta/mod.json")))
	var ver := ""
	if meta is Dictionary:
		ver = str(meta.get("version", ""))
	if ver == "":
		return ""
	return root.path_join("dist").path_join("gensokyo_director_%s_v%s.pck" % [variant, ver])

func _smoke_bucket() -> Dictionary:
	return {"records": [], "visitors": {}, "card_triggers": {}, "consumed_hooks": {},
		"card_until": {}, "char_until": {}, "recent_cast": [], "remote_until": -1}

func run() -> void:
	OS.add_logger(diagnostics)
	var opts := _parse_args()
	var variant: String = opts.variant
	if variant == "full":
		variant = "personal"
	var pack_path: String = opts.pck
	if pack_path == "":
		pack_path = _default_pack_path(variant)
		if pack_path == "":
			printerr("FAIL 未能从 --variant 与 modmeta/mod.json 推导默认成品路径，请显式传 --pck")
			quit(1)
			return
		if not FileAccess.file_exists(pack_path):
			printerr("FAIL 默认成品 PCK 缺失（拒绝静默挂载旧包）: " + pack_path)
			quit(1)
			return
	var is_lite := variant == "lite"
	var is_public := variant == "public"
	var card_id := "aya_interview" if is_lite else "aya_scoop_visit"
	var version := Engine.get_version_info()
	check([version.major, version.minor, version.patch] == [4, 7, 2] and version.status == "stable", "官方 Godot 4.7.2")
	check(not ResourceLoader.exists(ENTRY) and not ResourceLoader.exists(FRONTEND), "隔离工程不含入口或 UI 源码")
	if failures:
		quit(1)
		return
	var mounted := ProjectSettings.load_resource_pack(pack_path)
	check(mounted and ResourceLoader.exists(ENTRY) and ResourceLoader.exists(FRONTEND), "入口与前端均由成品 PCK 提供")
	var gd_paths: Array[String] = []
	_collect_gd("res://mods", gd_paths)
	gd_paths.sort()
	check(gd_paths.size() == EXPECTED_RUNTIME_GD, "包内 .gd 数量=%d（实际 %d）" % [EXPECTED_RUNTIME_GD, gd_paths.size()])
	var gd_bad := 0
	for gd_path in gd_paths:
		var script: Variant = load(gd_path)
		if script == null or not script is GDScript or not script.can_instantiate():
			gd_bad += 1
			print("FAIL 包内脚本不可实例化: ", gd_path)
	check(gd_bad == 0, "包内全部 .gd 均可 load 且 can_instantiate=true")
	print("MOUNT variant=%s load_resource_pack=true gd_total=%d gd_ok=%d" % [variant, gd_paths.size(), gd_paths.size() - gd_bad])
	if is_lite:
		check(not FileAccess.file_exists(DEFAULT_CHARS) and not FileAccess.file_exists(DEFAULT_EVENTS), "纯净轻量版不含内置默认双表")
	else:
		check(FileAccess.file_exists(DEFAULT_CHARS) and FileAccess.file_exists(DEFAULT_EVENTS), "完整一键版内置公开默认双表")
	var tpl := FileAccess.get_file_as_string(TEMPLATES)
	var tpl_doc: Variant = JSON.parse_string(tpl)
	check(tpl_doc is Dictionary and tpl_doc.get("header") is String and tpl_doc.get("tones") is Dictionary, "双变体均携带可用叙事模板")
	# v1.5 冒烟：4 份外置 defaults JSON + 3 个新增模块均由 PCK 提供且可正常加载。
	for json_path: String in [
		"res://mods/gensokyo_director/defaults/taste_fallback_db.json",
		"res://mods/gensokyo_director/defaults/indoor_spots.json",
		"res://mods/gensokyo_director/defaults/node_overrides.json",
		"res://mods/gensokyo_director/defaults/room_owners.json",
	]:
		check(FileAccess.file_exists(json_path) and JSON.parse_string(FileAccess.get_file_as_string(json_path)) is Dictionary, "PCK 内置 v1.5 静态 JSON 可解析: " + json_path.get_file())
	for gd_path: String in [
		"res://mods/gensokyo_director/world_signals.gd",
		"res://mods/gensokyo_director/public_locker.gd",
		"res://mods/gensokyo_director/writeback_gate.gd",
	]:
		check(load(gd_path) != null, "PCK 内置 v1.5 运行时模块可加载: " + gd_path.get_file())
	if failures:
		quit(1)
		return
	# 内置卡包：personal / public 必须由包内 BUILTIN_PACKS_DIR 实载；lite 必须没有该目录。
	var content_probe: GDScript = load("res://mods/gensokyo_director/director_content.gd")
	var constants: Dictionary = content_probe.get_script_constant_map() if content_probe != null else {}
	var builtin_dir := str(constants.get("BUILTIN_PACKS_DIR", ""))
	check(not builtin_dir.is_empty(), "包内 Content.BUILTIN_PACKS_DIR 常量可用")
	var base_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_EVENTS)) if FileAccess.file_exists(DEFAULT_EVENTS) else null
	var base_ids := {}
	if base_doc is Dictionary and base_doc.get("cards") is Array:
		for card: Variant in base_doc.get("cards"):
			if card is Dictionary:
				base_ids[str(card.get("id", ""))] = true
	var pack_stats: Dictionary = _pack_stats(builtin_dir, base_ids) if not builtin_dir.is_empty() else {"exists": false}
	if is_lite:
		check(not pack_stats.get("exists", false), "分离版无内置 event_packs 目录")
	else:
		check(pack_stats.get("exists", false) and not pack_stats.has("error"), "完整/公开版内置 event_packs 目录可读")
		check(int(pack_stats.get("empty_packs", 1)) == 0, "内置卡包无 0 卡空包")
		if variant == "personal":
			check(int(pack_stats.get("packs", 0)) == 21 and int(pack_stats.get("cards", 0)) == 392, "自用完整版内置 21 包 / 392 卡")
		else:
			check(int(pack_stats.get("packs", 0)) > 0 and int(pack_stats.get("cards", 0)) > 0, "公开版内置卡包非空")
		var probe_dir := ProjectSettings.globalize_path("res://runs/%s-packs-%d-%d" % [variant, OS.get_process_id(), Time.get_ticks_usec()])
		check(DirAccess.make_dir_recursive_absolute(probe_dir) == OK, "空用户卡包目录可建立")
		var loaded: Dictionary = content_probe.call("load_event_packs", base_doc, probe_dir, builtin_dir)
		check(not loaded.has("error") and (loaded.get("rejected", []) as Array).is_empty(), "内置卡包 load_event_packs 0 拒载")
		var loaded_cards: Array = loaded.get("cards", [])
		check(loaded_cards.size() == int(pack_stats.get("unique", -1)), "内置卡包实载卡数与会话统计一致")
		if is_public:
			var chars_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFAULT_CHARS))
			var whitelist := {}
			if chars_doc is Dictionary and chars_doc.get("characters") is Dictionary:
				for cid: Variant in chars_doc.get("characters"):
					whitelist[str(cid)] = true
			check(whitelist.size() == 37, "公开版内置 37 原版角色白名单")
			var leaks := _public_leaks(loaded_cards, whitelist)
			check(leaks == 0, "公开版实载卡 0 非原版角色引用（实际 %d）" % leaks)
			print("PUBLIC leaks=%d" % leaks)
			# P1：public 变体 3 张内置运行时 JSON 必须 0 非原版 char_* 残留。
			for json_path: String in [TASTE_FALLBACK, ROOM_OWNERS, NODE_OVERRIDES]:
				if FileAccess.file_exists(json_path):
					var jdoc: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
					var jleaks := _json_leaks(jdoc, whitelist)
					check(jleaks == 0, "公开版内置 JSON 0 非原版角色引用 (%s=%d)" % [json_path.get_file(), jleaks])
				else:
					check(false, "公开版缺少内置运行时 JSON: " + json_path)
		print("BUILTIN variant=%s packs=%d cards=%d loaded=%d empty=%d" % [variant, int(pack_stats.get("packs", 0)), int(pack_stats.get("cards", 0)), loaded_cards.size(), int(pack_stats.get("empty_packs", 0))])
	if failures:
		quit(1)
		return
	var main := Control.new()
	root.add_child(main)
	current_scene = main
	var right := VBoxContainer.new()
	right.name = "RightPanel"
	right.size = Vector2(210, 400)
	main.add_child(right)
	var mm := Host.Bus.new()
	mm.name = "ModManagerUI"
	root.add_child(mm)
	var gs := Host.World.new()
	gs.name = "GameState"
	gs.scene_presence_overrides = {"other_gs": {"node": "合成的外部安排"}}
	gs.day = 4.0
	gs.time_mins = 740.0
	gs.recent_history = [1, 2, 3, 4, 5]
	root.add_child(gs)
	var db := Host.Cards.new()
	db.name = "CardDB"
	root.add_child(db)
	var sm := Host.ScheduleAPI.new()
	sm.name = "ScheduleManager"
	sm.write_gs = true
	root.add_child(sm)
	var isolated := ProjectSettings.globalize_path("res://runs/%s-%d-%d" % [variant, OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(isolated) != OK:
		print("FAIL 隔离数据目录不可写")
		quit(1)
		return
	var cfg := FileAccess.open(isolated.path_join("gensokyo_director_config.json"), FileAccess.WRITE)
	if cfg == null:
		print("FAIL 无法建立隔离配置")
		quit(1)
		return
	cfg.store_string(JSON.stringify({"options":{"debug_force_next":true, "debug_card_id":card_id}}))
	cfg.close()
	var entry: GDScript = load(ENTRY)
	if entry == null or not entry.can_instantiate():
		print("FAIL 包内入口或依赖无法编译")
		quit(1)
		return
	var node: Node = entry.new()
	node.get("_store").directory = isolated
	node.name = "GensokyoDirector"
	root.add_child(node)
	await process_frame
	await process_frame
	await process_frame
	if mm.hooks.size() != 2:
		print("FAIL 包内脚本未接入总线")
		quit(1)
		return
	check(mm.hooks.pb[2] == 975 and mm.hooks.gs[2] == 1010, "成品实际注册 PB 975 / GS 1010")
	var card := right.get_node_or_null("GensokyoDirectorCard") as Panel
	check(card != null and right.get_child_count() == 1 and card.get_class() == "Panel" and card.clip_contents and card.is_visible_in_tree(), "成品面板正确挂入 RightPanel")
	var ui: RefCounted = node.get("_ui") if card != null else null
	var ui_script: GDScript = load(FRONTEND)
	check(ui != null and ui_script != null and ui.get_script() == ui_script, "挂载实例运行的是包内 director_ui.gd")
	if failures:
		quit(1)
		return
	var snapshot: Dictionary = node.get_ui_snapshot()
	check(snapshot.cur_day == 4 and snapshot.cur_time_mins == 740 and snapshot.cur_total_mins == 6500, "成品用整数值浮点时钟采样面板")
	var clear: Button = ui.get("_clear_btn")
	check(clear.disabled, "成品空来访时清场置灰")
	mm.hooks.pb[1].call({}, "")
	mm.hooks.gs[1].call({"narrative":"桥边有水声。"})
	var arrival: Dictionary = mm.hooks.pb[1].call({}, "")
	check(sm.arrivals == [[CID]] and gs.scene_presence_overrides.has(CID) and "cast_sync_cast" in str(arrival), "成品支持 GS 单侧到场与导演备注")
	check(not clear.disabled and clear.text == "清空临时在场（1）", "成品来访状态即时更新清场按钮")
	var epoch: int = node.get("_world_epoch")
	gs.current_node = "bridge"
	gs.recent_history = [6]
	mm.hooks.gs[1].call({"narrative":"走到桥边。"})
	check(gs.scene_presence_overrides.keys() == ["other_gs"] and node.get("_world_epoch") == epoch, "成品换图只清来访者且不换代")
	var log_text := FileAccess.get_file_as_string(isolated.path_join("gensokyo_director_debug.log"))
	check("floor=40.000" in log_text and "scene=public" in log_text and "p_roll=" in log_text, "包内引擎的固定空签、场景与外门进入真实日志")
	check("early_bonus=1.200" in log_text and "p_roll=0.3300" in log_text, "成品公共区开局有破冰加成，实际外门使用原生 0.67")
	check("sm_tbl=false sm_has=false sm_n=0 gs_tbl=true gs_has=true gs_n=2 same_tbl=false" in log_text, "成品输出双表诊断")
	check("cleanup move" in log_text and "skip visitor_departed pool=not_evaluated" in log_text and not "trim_future" in log_text, "成品换区缩短历史不裁记录")
	for kind: String in ["events", "characters", "state"]:
		check(FileAccess.file_exists(isolated.path_join("gensokyo_director_%s.json" % kind)), "成品生成双包与账本")
	var events_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(isolated.path_join("gensokyo_director_events.json")))
	var chars_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(isolated.path_join("gensokyo_director_characters.json")))
	if is_lite:
		check(not ("seed_default_pack" in log_text), "纯净版不触发默认包释放日志")
		check(events_doc is Dictionary and events_doc.get("cards", []).size() == 4, "纯净版只生成 4 张保底日常卡")
	else:
		check(("seed_default_pack file=gensokyo_director_events.json" in log_text) and ("seed_default_pack file=gensokyo_director_characters.json" in log_text), "完整版记录默认双表自释放日志")
		check(chars_doc is Dictionary and chars_doc.get("characters", {}).size() == 37, "完整版自动释放 37 角色公开表")
		check(events_doc is Dictionary and events_doc.get("cards", []).size() == 22, "完整版自动释放 22 张公开事件卡")
	gs.day += 1
	check(node.set_frequency("low") and ui.get("_next_val_lbl").text == "余 3 回合", "成品低频新日将已累计五回合显示为余三回合")
	# v1.4 三层漏斗冒烟：包内引擎脚本在内联事件包上依次命中 reactive → signature → ambient，不依赖默认双表，full/lite 同测。
	var engine_script: GDScript = load("res://mods/gensokyo_director/director_engine.gd")
	var content_script: GDScript = load("res://mods/gensokyo_director/director_content.gd")
	check(engine_script != null and content_script != null, "包内提供 v1.4 引擎与内容脚本")
	if engine_script != null and content_script != null:
		var live_store: Variant = node.get("_store")
		var cfg_options: Dictionary = {}
		if live_store != null and live_store.get("options") is Dictionary:
			cfg_options = (live_store.get("options") as Dictionary).duplicate(true)
		var person: Dictionary = {"name": "射命丸文", "known": true, "enabled": true, "gender": "female", "close_to": [],
			"bind_node": "human_village", "is_lover": false, "agenda": [], "affection": 0, "memos": 0, "deep": 0,
			"tags": [], "trait_mult": 1.0, "power_tier": 5, "exempt_nodes": []}
		var snap: Dictionary = {"key": "smoke", "day": 4, "mins": 740, "total": 6500, "hist": 1,
			"location": "human_village", "spot": "", "indoor_state": "outdoor", "scene_type": "public", "room_owner_id": "",
			"time_slot": "noon", "people": {CID: person}, "hooks": [], "external_hooks": [], "companions": [],
			"portraits": {}, "roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {}, "played": "",
			"departed": [], "can_arrive": true, "reserved": {}, "intimacy_partner_only": false, "frequency": "medium",
			"world": {}, "remote": {}, "char_until": {}, "ineligible": {},
			"nodes": (cfg_options.get("nodes", {}) as Dictionary).duplicate(true),
			"immersion": (cfg_options.get("immersion", {}) as Dictionary).duplicate(true)}
		var cards: Array = [
			{"id": "smoke_reactive", "title": "冒烟追问", "base_weight": 30.0, "salience": 10, "cooldown_mins": 0,
				"base_turns": 3.0, "when": {"ids": [CID], "has_promise": true, "hook_types": ["promise"]},
				"director_note": "{char_name}带着一件具体的东西找来。"},
			{"id": "smoke_signature", "title": "冒烟专属", "track": "signature", "rarity_tier": "common",
				"cadence_tier": "short", "when": {"ids": [CID], "locations": ["human_village"]},
				"director_note": "{char_name}带着一件具体的事找来，只提最贴合当下的一条线索，把接话留给玩家。"},
			{"id": "smoke_ambient", "title": "冒烟日常", "base_weight": 24.0, "salience": 10, "cooldown_mins": 0,
				"base_turns": 3.0, "when": {}, "director_note": "{char_name}带着一件具体的东西找来。"}]
		var ev: Dictionary = content_script.call("events_report", {"defaults": {}, "cards": cards})
		check(not ev.has("error") and (ev.get("rejected", []) as Array).is_empty(), "内联三层漏斗事件包可解析")
		var flow_opts: Dictionary = cfg_options.duplicate(true)
		flow_opts["track_b"] = flow_opts.get("track_b", {}).duplicate(true)
		flow_opts.track_b["nothing_weight"] = 0.0
		flow_opts.track_b["nothing_weight_floor"] = 0.0
		var with_hook: Dictionary = snap.duplicate(true)
		with_hook["hooks"] = ["答应帮射命丸文补完采访记录"]
		var no_target: Dictionary = snap.duplicate(true)
		no_target["people"] = {}
		var layer_1: String = str(engine_script.call("plan_turn", with_hook, _smoke_bucket(), ev, flow_opts, 0).get("layer", ""))
		var layer_2: String = str(engine_script.call("plan_turn", snap, _smoke_bucket(), ev, flow_opts, 0).get("layer", ""))
		var layer_3: String = str(engine_script.call("plan_turn", no_target, _smoke_bucket(), ev, flow_opts, 0).get("layer", ""))
		check(layer_1 == "reactive" and layer_2 == "signature" and layer_3 == "ambient",
			"三层漏斗 reactive→signature→ambient 依次命中 (%s/%s/%s)" % [layer_1, layer_2, layer_3])
	node.free()
	check(mm.hooks.is_empty(), "成品卸载注销钩子")
	await process_frame
	check(right.get_child_count() == 0 and not is_instance_valid(card), "成品卸载释放侧栏卡片")
	check(diagnostics.errors == 0, "成品从加载到卸载无引擎或脚本错误")
	OS.remove_logger(diagnostics)
	print("PCK smoke [%s]: pack-only UI mount, bus, GS arrival, PB note, move cleanup, JSON and unload; %d checks, %d failures" % [variant, checks, failures])
	quit(0 if failures == 0 else 1)
