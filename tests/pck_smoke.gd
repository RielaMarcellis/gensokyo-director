extends SceneTree
## 从不含 mods/ 的隔离工程启动；挂包前入口必须不存在，避免源码掩盖漏包。
const Host = preload("res://tests/host.gd")
const ENTRY := "res://mods/autoloads/GensokyoDirector.gd"
const FRONTEND := "res://mods/gensokyo_director/director_ui.gd"
const DEFAULT_CHARS := "res://mods/gensokyo_director/defaults/gensokyo_director_characters.json"
const DEFAULT_EVENTS := "res://mods/gensokyo_director/defaults/gensokyo_director_events.json"
const DEFAULT_PACK := "res://../../../dist/gensokyo_director.pck"
const CID := "char_aya_th09"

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

func _parse_args() -> Dictionary:
	var opts := {"pck": DEFAULT_PACK, "variant": "full"}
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

func run() -> void:
	OS.add_logger(diagnostics)
	var opts := _parse_args()
	var pack_path: String = opts.pck
	var variant: String = opts.variant
	var is_lite := variant == "lite"
	var card_id := "aya_interview" if is_lite else "aya_scoop_visit"
	var version := Engine.get_version_info()
	check([version.major, version.minor, version.patch] == [4, 7, 2] and version.status == "stable", "官方 Godot 4.7.2")
	check(not ResourceLoader.exists(ENTRY) and not ResourceLoader.exists(FRONTEND), "隔离工程不含入口或 UI 源码")
	if failures:
		quit(1)
		return
	var mounted := ProjectSettings.load_resource_pack(pack_path)
	check(mounted and ResourceLoader.exists(ENTRY) and ResourceLoader.exists(FRONTEND), "入口与前端均由最终 PCK 提供")
	if is_lite:
		check(not FileAccess.file_exists(DEFAULT_CHARS) and not FileAccess.file_exists(DEFAULT_EVENTS), "纯净轻量版不含内置默认双表")
	else:
		check(FileAccess.file_exists(DEFAULT_CHARS) and FileAccess.file_exists(DEFAULT_EVENTS), "完整一键版内置公开默认双表")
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
	node.free()
	check(mm.hooks.is_empty(), "成品卸载注销钩子")
	await process_frame
	check(right.get_child_count() == 0 and not is_instance_valid(card), "成品卸载释放侧栏卡片")
	check(diagnostics.errors == 0, "成品从加载到卸载无引擎或脚本错误")
	OS.remove_logger(diagnostics)
	print("PCK smoke [%s]: pack-only UI mount, bus, GS arrival, PB note, move cleanup, JSON and unload; %d checks, %d failures" % [variant, checks, failures])
	quit(0 if failures == 0 else 1)
