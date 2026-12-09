extends SceneTree
## 从不含 mods/ 的隔离工程启动；挂包前入口必须不存在，避免源码掩盖漏包。
const Host = preload("res://tests/host.gd")
const ENTRY := "res://mods/autoloads/GensokyoDirector.gd"
const CID := "char_aya_th09"
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)

func run() -> void:
	if ResourceLoader.exists(ENTRY):
		print("FAIL 隔离工程不应含运行时源码")
		quit(1)
		return
	var mounted := ProjectSettings.load_resource_pack("res://../../../dist/gensokyo_director_phase12_test.pck")
	check(mounted and ResourceLoader.exists(ENTRY), "入口只能由测试包提供")
	if failures:
		quit(1)
		return
	var mm := Host.Bus.new()
	mm.name = "ModManagerUI"
	root.add_child(mm)
	var gs := Host.World.new()
	gs.name = "GameState"
	root.add_child(gs)
	var db := Host.Cards.new()
	db.name = "CardDB"
	root.add_child(db)
	var sm := Host.Schedule.new()
	sm.name = "ScheduleManager"
	root.add_child(sm)
	var isolated := ProjectSettings.globalize_path("res://runs/%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if DirAccess.make_dir_recursive_absolute(isolated) != OK:
		print("FAIL 隔离数据目录不可写")
		quit(1)
		return
	var cfg := FileAccess.open(isolated.path_join("gensokyo_director_config.json"), FileAccess.WRITE)
	if cfg == null:
		print("FAIL 无法建立隔离配置")
		quit(1)
		return
	cfg.store_string(JSON.stringify({"options":{"debug_force_next":true, "debug_card_id":"aya_interview"}}))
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
	mm.hooks.pb[1].call({}, "")
	mm.hooks.gs[1].call({"narrative":"桥边有水声。"})
	var arrival: Dictionary = mm.hooks.pb[1].call({}, "")
	check(sm.arrivals == [[CID]] and "cast_sync_cast" in str(arrival), "成品到场与导演备注")
	mm.hooks.gs[1].call({"force_move_to":"bridge"})
	check(sm.scene_presence_overrides.keys() == ["other"], "成品换图只清来访者")
	for kind: String in ["events", "characters", "state"]:
		check(FileAccess.file_exists(isolated.path_join("gensokyo_director_%s.json" % kind)), "成品生成双包与账本")
	node.free()
	check(mm.hooks.is_empty(), "成品卸载注销钩子")
	print("PCK smoke: pack-only mount, bus, arrival, PB note, move cleanup, JSON and unload; %d failures" % failures)
	quit(0 if failures == 0 else 1)
