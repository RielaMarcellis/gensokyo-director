extends SceneTree

const Host = preload("res://tests/host.gd")
const ENTRY: String = "res://mods/autoloads/GensokyoDirector.gd"
const CID: String = "char_aya_th09"
const VISIT: String = "aya_interview"
const SOUND: String = "market_bell"
const BASE: Dictionary = {"player_action": "随意走走", "romance_and_memo_context": ["别的备注"], "affection_deltas": {}}

# Godot 的脚本运行错误不一定使进程返回非零；测试不能只看进程是否退出。
class ErrorCounter extends Logger:
	var errors: int = 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors += 1

var diagnostics: ErrorCounter = ErrorCounter.new()
var failures: int = 0
var checks: int = 0
var group_before: int = 0
var seen_groups: int = 0
var bus: Host.Bus
var cards: Host.Cards
var world: Host.World
var schedule: Host.Schedule
var director: Node
var right: VBoxContainer
var suite_dir: String
var case_dir: String
var case_index: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func group(label: String) -> void:
	print("%s %s" % ["PASS" if failures == group_before else "FAIL", label])
	group_before = failures
	seen_groups += 1

func _run() -> void:
	OS.add_logger(diagnostics)
	var version: Dictionary = Engine.get_version_info()
	check([version.major, version.minor, version.patch] == [4, 7, 2], "必须用 Godot 4.7.2")
	check(ResourceLoader.exists(ENTRY), "生产入口存在")
	if failures:
		quit(1)
		return
	# 每个用例有独立文件夹；不清空或借用游戏的 user://。
	suite_dir = "res://build/phase1/%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(640, 480)
	var main: Control = Control.new()
	root.add_child(main)
	current_scene = main
	right = VBoxContainer.new()
	right.name = "RightPanel"
	right.size = Vector2(240, 400)
	main.add_child(right)
	await mount_tests()
	await turn_tests()
	await guard_tests()
	await load_tests()
	await disable_tests()
	await file_tests()
	await pace_tests()
	await ownership_tests()
	await arrival_table_tests()
	await boundary_tests()
	check(seen_groups == 10, "每个测试组都执行到末尾")
	check(diagnostics.errors == 0, "测试运行期间无引擎或脚本错误")
	OS.remove_logger(diagnostics)
	print("Phase 1: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)

func put_file(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	check(f != null, "测试文件可写")
	if f != null:
		f.store_string(text)
		f.close()

func filename(kind: String) -> String:
	return case_dir.path_join("gensokyo_director_" + kind)

func config(options: Dictionary) -> void:
	put_file(filename("config.json"), JSON.stringify({"options": options}))

func force(id: String = VISIT, frequency: String = "medium") -> void:
	config({"debug_force_next": true, "debug_card_id": id, "frequency": frequency})

func state() -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(filename("state.json")))
	return raw if raw is Dictionary else {}

func slot() -> Dictionary:
	var w: Dictionary = state().get("worlds", {})
	return w.get(director.get("_world_key"), {})

func records() -> Array:
	return slot().get("records", [])

func fresh() -> void:
	if is_instance_valid(director):
		director.free()
	if is_instance_valid(bus):
		bus.free()
	if is_instance_valid(world):
		world.free()
	if is_instance_valid(schedule):
		schedule.free()
	if is_instance_valid(cards):
		cards.free()
	cards = Host.Cards.new()
	cards.name = "CardDB"
	root.add_child(cards)
	case_index += 1
	case_dir = suite_dir.path_join(str(case_index))
	check(DirAccess.make_dir_recursive_absolute(case_dir) == OK, "建立隔离目录")
	bus = Host.Bus.new()
	bus.name = "ModManagerUI"
	root.add_child(bus)
	world = Host.World.new()
	world.name = "GameState"
	root.add_child(world)
	schedule = Host.Schedule.new()
	schedule.name = "ScheduleManager"
	root.add_child(schedule)

func add_director() -> void:
	director = load(ENTRY).new()
	director.name = "GensokyoDirector"
	director.get("_store").directory = case_dir
	director.get("_store").defaults_dir = "res://build/no_defaults"
	root.add_child(director)

func mount() -> void:
	add_director()
	await process_frame
	await process_frame
	await process_frame

func pb(input: Dictionary = BASE) -> Dictionary:
	return bus.hooks.pb[1].call(input.duplicate(true), "随意走走")

func gs(data: Dictionary = {"narrative": "河岸的脚步声渐渐远去。"}) -> void:
	bus.hooks.gs[1].call(data)

func turn(data: Dictionary = {"narrative": "远处传来一阵脚步声。"}) -> void:
	pb()
	gs(data)

func idle_turns(count: int) -> void:
	for i: int in count:
		turn()

func note(payload: Dictionary) -> String:
	var ctx: Array = payload.get("romance_and_memo_context", [])
	return str(ctx.back()) if ctx.size() > 1 else ""

func budget(payload: Dictionary, term: String) -> void:
	var text: String = note(payload)
	var delta: int = JSON.stringify(payload).length() - JSON.stringify(BASE).length()
	check(text.contains(term) and text.length() >= 200 and delta <= 650, "提示语义与实际增量：" + term)
	check(payload.player_action == BASE.player_action and payload.romance_and_memo_context[0] == "别的备注" and payload.affection_deltas == {}, "保留原协议")

func clear_button() -> Button:
	var panel := right.get_node_or_null("GensokyoDirectorCard")
	if panel != null:
		for button: Button in panel.find_children("*", "Button", true, false):
			if button.text.begins_with("清空临时在场"):
				return button
	return null

func mount_tests() -> void:
	fresh()
	bus.free()
	await mount()
	check(not FileAccess.file_exists(filename("state.json")) and right.get_child_count() == 0, "无总线静默")
	fresh()
	bus.version = "1.9"
	await mount()
	check(bus.hooks.is_empty() and right.get_child_count() == 0, "版本不符休眠")
	fresh()
	add_director()
	check(bus.hooks.is_empty(), "不在 ready 抢挂")
	await process_frame
	check(bus.hooks.is_empty(), "第一帧不挂")
	await process_frame
	await process_frame
	check(bus.hooks.keys().size() == 2 and bus.hooks.gs[0] == director.name and bus.hooks.pb[2] == 975 and bus.hooks.gs[2] == 1010, "模式 A 两钩子：GS 在名单锁 1000 之后")
	var panel := right.get_node_or_null("GensokyoDirectorCard") as Panel
	check(root.get_meta("_gensokyo_director_cfg").debug_force_next == false, "强制默认为关")
	check(panel != null and panel.clip_contents and right.get_child_count() == 1 and clear_button() != null, "RightPanel 仅一个剪裁面板，含紧急按钮")
	director.free()
	check(bus.hooks.is_empty() and bus.unregisters == 1, "卸载仅注销本 MOD")
	group("总线、两帧挂载、RightPanel 和卸载")

func turn_tests() -> void:
	fresh()
	force()
	await mount()
	gs()
	check(schedule.arrivals.is_empty(), "无 PB 令牌不结算")
	check(pb() == BASE, "首次 PB 不提前注入")
	gs()
	var disk: String = FileAccess.get_file_as_string(filename("state.json"))
	gs({"force_move_to": "x"})
	check(schedule.arrivals == [[CID]] and records().size() == 1 and FileAccess.get_file_as_string(filename("state.json")) == disk, "同令牌二入不清场、不重拉、不双扣")
	check(records()[0].idle_base == 0 and records()[0].idle_ticks == [] and director.get_ui_snapshot().cooldown_remaining_turns == 5 and slot().char_until[CID] == 2100 and slot().get("recent_cast") == [CID], "触发归零、尚欠五轮，个人分钟与最近出场落盘")
	check(slot().get("visitors", {}).has(CID) and world.active_portraits == {}, "只记导演账本，不碰立绘")
	var button: Button = clear_button()
	check(not button.disabled, "拉人后紧急按钮立即可点，无需等下一次轮询")
	check(not root.get_meta("_gensokyo_director_cfg").debug_force_next and not JSON.parse_string(FileAccess.get_file_as_string(filename("config.json"))).options.debug_force_next, "强制开关内存与硬盘均复位")
	budget(pb(), "cast_sync_cast")
	gs({"narrative": "她收起手帐，沿着石阶下了山。", "chat_flow_control": {"departed_chars": [CID, "other"]}})
	check(not schedule.scene_presence_overrides.has(CID) and schedule.scene_presence_overrides.has("other"), "只清已离场且归导演的角色")
	budget(pb(), "刚刚已告辞")
	gs()
	check(pb() == BASE and world.memory_hooks.is_empty(), "退场只提示一次，不写记忆")
	gs()
	force(SOUND)
	idle_turns(3)  # 退场后的前两轮已在上面结算。
	world.time_mins = 660
	turn()
	check(records().size() == 2 and schedule.arrivals.size() == 1, "场外卡不拉人")
	budget(pb(), "state_and_memory_updates.add_memory_hooks")
	group("同令牌幂等、双卡、提示字数、自然退场和强制复位")

func guard_tests() -> void:
	var cases: Array = [
		["character_created", false, {}], ["", null, {"narrative": "  "}], ["", null, {"narrative": "抱歉，我无法生成这段内容。"}],
		["", null, {"trigger_danmaku": {}}], ["", null, {"ending_and_special_triggers": {"is_game_over": true}}],
		["", null, {"ending_and_special_triggers": {"trigger_ending": "end"}}], ["", null, {"ending_and_special_triggers": {"trigger_special_scene": {"id": 1}}}],
		["", null, {"family_updates": {"reproductive_intimacy": true}}],
		["active_portraits", {"a": 1, "b": 1, "c": 1, "d": 1, "e": 1}, {}], ["", null, {"voluntary_move_to": "桥头"}], ["", null, {"force_move_to": "桥头"}],
		["time_mins", null, {}], ["day", -1, {}], ["recent_history", {}, {}], ["companion_ids", null, {}], ["active_portraits", [], {}],
		["played_canon_id", CID, {}], ["companion_ids", [CID], {}], ["active_portraits", {CID: "立绘"}, {}]]
	for c: Array in cases:
		fresh()
		force()
		if c[0] != "":
			world.set(c[0], c[1])
		await mount()
		var data: Dictionary = {"narrative": "岸边有行人收起了伞。"}
		data.merge(c[2], true)
		turn(data)
		check(schedule.arrivals.is_empty() and records().is_empty() and root.get_meta("_gensokyo_director_cfg").debug_force_next, "红线或硬排除：%s %s" % [c[0], c[2].keys()])
	for location: Array in [["current_sub_spot", "卧室"], ["current_node", "test_inner"]]:
		fresh()
		force()
		world.set(location[0], location[1])
		await mount()
		turn()
		check(schedule.arrivals == [[CID]] and records().size() == 1, "无亲密红线时，房间名或地点显示名不再硬拦")
	fresh()
	force()
	await mount()
	turn()
	pb()
	world.current_node = "hakurei_shrine"
	gs({"narrative": "", "trigger_danmaku": {}})
	check(schedule.scene_presence_overrides.keys() == ["other"] and records().size() == 1, "叠加红线时地点变化先清场")
	budget(pb(), "刚刚已告辞")
	fresh()
	force()
	schedule.scene_presence_overrides[CID] = "他方安排"
	await mount()
	turn()
	check(schedule.arrivals.is_empty() and records().is_empty() and schedule.scene_presence_overrides[CID] == "他方安排", "同 ID 既有覆盖不能认领")
	fresh()
	force()
	world.free()
	var missing: Node = Node.new()
	missing.name = "GameState"
	root.add_child(missing)
	await mount()
	turn()
	check(records().is_empty() and schedule.arrivals.is_empty() and FileAccess.get_file_as_string(filename("debug.log")).contains("R8"), "宿主关键属性不存在")
	missing.free()
	group("八条退让红线、硬排除与移动先清场")

func load_tests() -> void:
	fresh()
	force(SOUND)
	await mount()
	turn()
	idle_turns(5)
	world.recent_history.append("后来")
	world.time_mins = 660
	force()
	turn()
	check(records().size() == 2, "读档前两条真实记录")
	var epoch: int = director.get("_world_epoch")
	world.recent_history.pop_back()
	force(SOUND)
	turn()
	check(director.get("_world_epoch") == epoch + 1 and records().size() == 1 and records()[0].hist_len == 1 and slot().recent_cast.is_empty(), "同分钟仅按历史长度撤销未来并作废在途回合")
	check(records()[0].idle_ticks.size() == 5 and director.get_ui_snapshot().cooldown_remaining_turns == 0 and schedule.scene_presence_overrides.keys() == ["other"], "恢复过去已走完的冷却，清掉未来的临时来访")
	turn()
	check(records().size() == 2, "读档回合让路，下一合法回合可用")
	world.time_mins = 500
	world.recent_history.append("另一条支线")
	turn()
	check(records().size() == 1 and records()[0].total_mins == 1920, "分钟回退即使历史更长也裁剪")
	world.time_mins = 660
	force()
	turn()
	var key_a: String = director.get("_world_key")
	var before_switch: int = director.get("_world_epoch")
	var old_table: Dictionary = schedule.scene_presence_overrides
	world.character_bio = "合成世界乙"
	schedule.scene_presence_overrides = {CID: "另一个世界的其他安排", "other": true}
	turn()
	check(records().is_empty() and director.get("_world_key") != key_a and director.get("_world_epoch") == before_switch + 1, "同名不同世界分槽换代")
	check(not old_table.has(CID) and schedule.scene_presence_overrides[CID] == "另一个世界的其他安排" and pb() == BASE, "切档不误删新世界同名角色、不带入旧提示")
	world.character_created = false
	gs()
	check(director.get("_world_epoch") == before_switch + 2, "建角状态变化作废在途回合")
	world.character_created = true
	world.character_bio = "合成世界甲"
	world.time_mins = 500
	turn()
	check(director.get("_world_key") == key_a and records().size() == 1 and slot().visitors.is_empty(), "返回旧世界保留合法历史、裁掉未来")
	group("同分钟 SL、双轴裁剪、跨档与建角换代")

func emit_click(button: Button) -> void:
	var point: Vector2 = button.get_global_rect().get_center()
	var hover: InputEventMouseMotion = InputEventMouseMotion.new()
	hover.position = point
	hover.global_position = point
	root.push_input(hover, true)
	check(root.gui_get_hovered_control() == button, "鼠标实际命中按钮")
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func disable_tests() -> void:
	for kind: String in ["F12", "总开关"]:
		fresh()
		force()
		await mount()
		turn()
		var before: String = FileAccess.get_file_as_string(filename("state.json"))
		var token: int = director.get("_turn_token")
		if kind == "F12":
			bus.disabled = true
		else:
			config({"enabled": false, "debug_force_next": true})
		world.current_node = "另一处"
		check(pb() == BASE, kind + " 透传 PB")
		gs({"force_move_to": "x", "chat_flow_control": {"departed_chars": [CID]}})
		check(schedule.arrivals.size() == 1 and schedule.scene_presence_overrides.has(CID) and director.get("_turn_token") == token and FileAccess.get_file_as_string(filename("state.json")) == before, kind + " 回合钩子不结算、不清场、不写状态")
		var button: Button = clear_button()
		button.pressed.emit()
		if kind == "F12":
			check(schedule.scene_presence_overrides.has(CID) and FileAccess.get_file_as_string(filename("state.json")) == before, "F12 连紧急按钮也不清场、不写状态")
		else:
			check(button.is_visible_in_tree() and button.disabled and schedule.scene_presence_overrides.keys() == ["other"] and slot().visitors.is_empty() and director.get("_turn_token") == token, "暂停仍可用原按钮精准清场并写盘，不恢复回合钩子")
	fresh()
	force()
	await mount()
	turn()
	budget(pb(), "cast_sync_cast")  # 先开场，本用例才应当给出离场提示。
	var b: Button = clear_button()
	await process_frame
	var card := right.get_node("GensokyoDirectorCard") as Panel
	check(b.is_visible_in_tree() and not b.disabled and b.size.x >= 100 and b.size.y >= 28 and card.get_global_rect().encloses(b.get_global_rect()), "紧急按钮符合新面板 28px 高度且热区完整在侧栏内")
	emit_click(b)
	check(schedule.scene_presence_overrides.keys() == ["other"] and slot().visitors.is_empty() and b.disabled, "紧急按钮实际信号精准清场并写盘")
	budget(pb(), "刚刚已告辞")
	gs()
	check(pb() == BASE, "按钮退场提示自动过期")
	for off: String in ["F12", "总开关"]:
		fresh()
		force()
		await mount()
		pb()
		if off == "F12":
			bus.disabled = true
		else:
			config({"enabled": false, "debug_force_next": true})
		var raw_disk: String = FileAccess.get_file_as_string(filename("state.json"))
		gs()
		check(schedule.arrivals.is_empty() and records().is_empty() and FileAccess.get_file_as_string(filename("state.json")) == raw_disk, off + " 在 PB 与 GS 之间关闭也不结算")
	fresh()
	bus.disabled = true
	await mount()
	turn()
	check(not FileAccess.file_exists(filename("state.json")) and not FileAccess.file_exists(filename("config.json")) and not FileAccess.file_exists(filename("debug.log")), "F12 关闭时冷启动不写文件")
	group("F12 与总开关停回合，用户暂停仍可紧急清场")

func file_tests() -> void:
	for bad: String in ["缺失", "{oops", "[]", '{"worlds":{"broken":{"records":[null]}}}']:
		fresh()
		if bad != "缺失":
			put_file(filename("state.json"), bad)
		await mount()
		pb()
		check(state().has("worlds") and records().is_empty(), "损坏或缺失状态静默重建")
		check(FileAccess.get_file_as_string(filename("debug.log")).contains("state_rebuilt"), "自愈日志可定位")
	fresh()
	force()
	await mount()
	turn()
	pb()
	director.free()
	await mount()
	turn()
	check(records().size() == 1 and schedule.arrivals.size() == 1 and slot().visitors.is_empty() and not schedule.scene_presence_overrides.has(CID), "重新装载读真实文件并清理临时在场")
	check(not FileAccess.get_file_as_string(filename("state.json")).contains(world.player_name), "分槽不落原始身份")
	put_file(filename("debug.log"), "x".repeat(128 * 1024))
	turn()
	check(FileAccess.file_exists(filename("debug.log.1")) and FileAccess.get_file_as_bytes(filename("debug.log")).size() < 1024, "按上限轮转日志")
	fresh()
	force()
	schedule.accept_arrival = false
	await mount()
	turn()
	check(records().is_empty() and slot().get("visitors", {}).is_empty() and root.get_meta("_gensokyo_director_cfg").debug_force_next, "宿主未到场不收费、不误认领")
	fresh()
	put_file(filename("config.json"), JSON.stringify({"enabled": true, "debug_force_next": true, "local_extra": 7}))
	world.companion_ids = [CID]
	await mount()
	turn()
	var flat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(filename("config.json")))
	check(records().size() == 1 and records()[0].card == SOUND and schedule.arrivals.is_empty() and flat.local_extra == 7 and not flat.debug_force_next, "扁平配置不指定卡时强制命中合法卡，保留未知选项")
	fresh()
	force("test_missing_card")
	await mount()
	turn()
	check(records().is_empty() and root.get_meta("_gensokyo_director_cfg").debug_force_next, "指定无效卡安全跳过，不误自复位")
	group("文件自愈、重启恢复、日志轮转与拉人失败")

func pace_tests() -> void:
	for pace: Array in [["low", 8, 1], ["medium", 5, 2], ["high", 3, 3]]:
		fresh()
		force(SOUND, pace[0])
		await mount()
		if pace[0] == "low":
			idle_turns(3)
		for i: int in range(pace[2]):
			world.time_mins = 480 + i * 100  # 单卡仍需 90 游戏分钟。
			force(SOUND, pace[0])
			turn()
			check(records().size() == i + 1 and director.get_ui_snapshot().cooldown_remaining_turns == pace[1], "各档命中后设置精确空闲回合")
			force(SOUND, pace[0])
			idle_turns(pace[1])
			check(records().size() == i + 1 and director.get_ui_snapshot().cooldown_remaining_turns == 0 and root.get_meta("_gensokyo_director_cfg").debug_force_next, "强制不绕过冷却，最后一个空闲回合也不触发")
		world.time_mins += 100
		turn()
		check(records().size() == int(pace[2]), "同日额度不超支")
		world.day = 2
		world.time_mins = 0
		if pace[0] == "low":
			idle_turns(3)
			check(records().size() == int(pace[2]), "低频跨日保留三个空闲回合，不能抢晨签")
		turn()
		check(records().size() == int(pace[2]) + 1, "零点后按游戏日结算")
	fresh()
	world.time_mins = 1400
	force(SOUND, "high")
	await mount()
	turn()
	world.day = 2
	world.time_mins = 49
	force(SOUND, "high")
	turn()
	check(records().size() == 1 and director.get_ui_snapshot().cooldown_remaining_turns == 0, "跨日全局计数归零，但不能提前解除单卡分钟锁")
	world.time_mins = 50
	turn()
	check(records().size() == 2, "跨日冷却恰满时放行")
	group("三档空闲回合、单卡分钟边界与每日上限")

func ownership_tests() -> void:
	fresh()
	force()
	await mount()
	turn()
	var original: Dictionary = schedule.scene_presence_overrides.duplicate(true)
	budget(pb(), "cast_sync_cast")  # 要读回的是已出场、尚未退场的那个时刻。
	world.recent_history.append("后一天的来信")
	world.time_mins += 20
	turn({"narrative": "她挥挥手走远了。", "chat_flow_control": {"departed_chars": [CID]}})
	world.time_mins -= 20
	world.recent_history.pop_back()
	schedule.scene_presence_overrides = original.duplicate(true)
	budget(pb(), "刚刚已告辞")
	gs()
	check(schedule.scene_presence_overrides.keys() == ["other"] and records().size() == 1 and slot().visitors.is_empty(), "读回离场前存档：清已恢复的本人条目，保留额度")
	check(pb() == BASE, "读档清场提示不重放")
	gs()
	idle_turns(4)
	world.time_mins += 180
	force()
	turn()
	check(slot().visitors.has(CID) and schedule.arrivals.size() == 2, "接管测试前角色确已再次到场")
	schedule.scene_presence_overrides[CID] = {"node": "外部接管"}
	var b: Button = clear_button()
	b.pressed.emit()
	check(schedule.scene_presence_overrides[CID] == {"node": "外部接管"} and pb() == BASE, "同角色被接管后按钮不删人也不误报离场")
	gs()
	fresh()
	force()
	await mount()
	turn()
	pb()
	var table: Dictionary = schedule.scene_presence_overrides
	schedule.scene_presence_overrides = table.duplicate(true)
	force(SOUND)
	pb()
	gs()
	check(table.keys() == ["other"] and schedule.scene_presence_overrides.keys() == ["other"] and records().size() == 1, "读同一时刻同长度的档也识别原版换表")
	fresh()
	force(SOUND)
	await mount()
	turn()
	# 在临时文件的位置放目录，制造真实打开失败，不改权限也不碰外部目录。
	idle_turns(5)
	world.time_mins += 180
	force()
	check(DirAccess.make_dir_absolute(filename("state.json.tmp")) == OK, "制造原子写失败")
	turn()
	check(schedule.arrivals == [[CID]] and schedule.scene_presence_overrides.keys() == ["other"] and records().size() == 1 and root.get_meta("_gensokyo_director_cfg").debug_force_next, "原子写失败撤销刚拉的人、不占额度")
	check(FileAccess.get_file_as_string(filename("debug.log")).contains("state_write_failed"), "写失败有本地原因码")
	# 重开同一存档分支：相同原生字段，普通路径不依赖导演令牌计数。
	var first: String = ""
	for index: int in range(3):
		fresh()
		await mount()
		for unused: int in range(index):
			pb()
		turn()
		var result: String = "idle" if records().is_empty() else str(records()[0].card)
		if index == 0:
			first = result
		check(result == first, "相同时间与历史下样卡选择可复现")
	fresh()
	force()
	await mount()
	turn()
	var counter: int = schedule.arrivals.size()
	pb()
	schedule.free()
	var incomplete: Node = Node.new()
	incomplete.name = "ScheduleManager"
	root.add_child(incomplete)
	turn({"narrative": "桥下的水响了两声。", "force_move_to": "桥头"})
	check(counter == 1 and slot().visitors.is_empty() and records().size() == 1, "覆盖表属性不存在时清理不报错")
	incomplete.free()
	fresh()
	force()
	await mount()
	turn()
	budget(pb(), "cast_sync_cast")
	schedule.scene_presence_overrides.erase(CID)
	budget(pb(), "刚刚已告辞")
	check(slot().visitors.is_empty() and records().size() == 1, "原生日程自行移除覆盖时不留幽灵账本")
	gs()
	check(pb() == BASE, "无显式 departed_chars 的退场也只注入一次")
	fresh()
	force()
	await mount()
	turn()
	# 其他 MOD 可在同一张表里重放内容相同、但并非原对象的安排。
	var takeover: Dictionary = schedule.scene_presence_overrides[CID].duplicate(true)
	schedule.scene_presence_overrides[CID] = takeover
	var button: Button = clear_button()
	button.pressed.emit()
	check(schedule.scene_presence_overrides.has(CID) and pb() == BASE, "同内容的新覆盖对象也不能按导演账本误删")
	fresh()
	force()
	await mount()
	check(DirAccess.make_dir_absolute(filename("config.json.tmp")) == OK, "制造配置写入失败")
	turn()
	check(schedule.arrivals.is_empty() and records().is_empty() and root.get_meta("_gensokyo_director_cfg").debug_force_next, "强制开关无法持久自复位时不能拉人收费")
	check(DirAccess.rename_absolute(filename("config.json.tmp"), filename("test_obstacle")) == OK, "解除本用例写入障碍")
	turn()
	check(schedule.arrivals == [[CID]] and records().size() == 1 and not root.get_meta("_gensokyo_director_cfg").debug_force_next, "写入恢复后下一合法时段仅触发一次")
	group("读档恢复、同名归属保护、写失败回滚与原生种子")

func last_log_line() -> String:
	var lines := FileAccess.get_file_as_string(filename("debug.log")).strip_edges().split("\n", false)
	return "" if lines.is_empty() else lines[-1]

func arrival_table_tests() -> void:
	for fixture: Array in [
		["仅 SM", true, false, "sm_tbl=true sm_has=true sm_n=2 gs_tbl=false gs_has=false gs_n=0 same_tbl=false"],
		["仅 GS", false, true, "sm_tbl=false sm_has=false sm_n=0 gs_tbl=true gs_has=true gs_n=2 same_tbl=false"],
		["双表只写 SM", true, false, "sm_tbl=true sm_has=true sm_n=2 gs_tbl=true gs_has=false gs_n=1 same_tbl=false"],
		["双表只写 GS", false, true, "sm_tbl=true sm_has=false sm_n=1 gs_tbl=true gs_has=true gs_n=2 same_tbl=false"],
		["双表异对象", true, true, "sm_tbl=true sm_has=true sm_n=2 gs_tbl=true gs_has=true gs_n=2 same_tbl=false"],
		["双属性同表", true, true, "sm_tbl=true sm_has=true sm_n=2 gs_tbl=true gs_has=true gs_n=2 same_tbl=true"],
	]:
		fresh()
		force()
		var api: Host.ScheduleAPI = schedule
		var sm_table: Dictionary = schedule.scene_presence_overrides
		var gs_table: Dictionary = {"other_gs": {"node": "其他安排"}}
		schedule.write_sm = fixture[1]
		if fixture[0] == "仅 GS":
			schedule.free()
			api = Host.ScheduleAPI.new()
			api.name = "ScheduleManager"
			root.add_child(api)
		if fixture[0] == "双属性同表":
			gs_table = sm_table
		if fixture[0] != "仅 SM":
			world.scene_presence_overrides = gs_table
		api.write_gs = fixture[2]
		await mount()
		turn()
		var line := last_log_line()
		check(api.arrivals == [[CID]] and records().size() == 1 and slot().get("visitors", {}).has(CID), "只请求宿主一次且登记：" + fixture[0])
		check("trigger " + VISIT in line and "card=" + VISIT + " cid=" + CID + " ret=Nil" in line and fixture[3] in line, "触发日志区分覆盖来源：" + fixture[0])
		check(note(pb()).contains("cast_sync_cast") and world.active_portraits.is_empty(), "下回合只提示名单锁：" + fixture[0])
		gs({"narrative": "客人道别。", "chat_flow_control": {"departed_chars": [CID, "other", "other_gs"]}})
		check(sm_table.has("other") and gs_table.size() == 1 and not sm_table.has(CID) and not gs_table.has(CID) and slot().get("visitors", {}).is_empty(), "双源精准退场后保留他方：" + fixture[0])
		if fixture[0] == "仅 GS":
			api.free()
	for response: Variant in [true, {"message": "合成回执正文"}, "合成回执正文"]:
		fresh()
		force()
		world.scene_presence_overrides = {"other_gs": {"node": "合成隐私地点"}}
		schedule.arrival_reply = response
		schedule.accept_arrival = false
		await mount()
		turn({"narrative": "合成对话正文。"})
		var line := last_log_line()
		var ret := "true" if response is bool else type_string(typeof(response))
		check("skip arrival_unconfirmed" in line and "card=" + VISIT + " cid=" + CID + " ret=" + ret in line, "宿主回执不证明到场")
		check("sm_tbl=true sm_has=false sm_n=1 gs_tbl=true gs_has=false gs_n=1 same_tbl=false" in line, "双表未命中可诊断")
		check(not "合成回执正文" in line and not "合成隐私地点" in line and not "合成对话正文" in line and not world.player_name in line, "不打印宿主对象、回执字符串或原文")
		var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(filename("config.json")))
		check(schedule.arrivals == [[CID]] and records().is_empty() and slot().get("visitors", {}).is_empty() and slot().get("next_eligible_total_mins") == 0 and disk.options.debug_force_next, "未确认不收费且持久归还强制开关")
	fresh()
	force()
	# 既有 GS 覆盖也要硬排除，不向 SM 请求、覆盖或误认领它。
	world.scene_presence_overrides = {CID: {"node": "合成外部覆盖"}}
	await mount()
	turn()
	check(schedule.arrivals.is_empty() and records().is_empty() and world.scene_presence_overrides.has(CID), "双表保留名单取并集")
	for takeover_mode: String in ["对象", "签名"]:
		fresh()
		force()
		schedule.write_gs = true
		world.scene_presence_overrides = {}
		await mount()
		turn()
		var takeover: Dictionary = world.scene_presence_overrides[CID]
		if takeover_mode == "对象":
			takeover = takeover.duplicate(true)
			world.scene_presence_overrides[CID] = takeover
		else:
			takeover.node = "合成外部接管地点"
		director.call("emergency_clear_visitors")
		check(schedule.scene_presence_overrides.keys() == ["other"] and is_same(world.scene_presence_overrides.get(CID), takeover) and slot().get("visitors", {}).is_empty(), "清理未接管侧，保留已接管的" + takeover_mode)
		check(pb() == BASE, "仍有外部覆盖时不提示告辞")
	fresh()
	force()
	schedule.write_gs = true
	world.scene_presence_overrides = {"other_gs": true}
	await mount()
	turn()
	var epoch: int = director.get("_world_epoch")
	var old_gs: Dictionary = world.scene_presence_overrides
	var replacement := old_gs.duplicate(true)
	world.scene_presence_overrides = replacement
	turn()
	check(director.get("_world_epoch") == epoch and slot().get("visitors", {}).has(CID), "双表仅一侧换引用时仍保留另一侧的在场绑定")
	director.call("emergency_clear_visitors")
	check(not old_gs.has(CID) and not schedule.scene_presence_overrides.has(CID) and replacement.has(CID) and pb() == BASE, "不认领外来新表的同值条目")
	fresh()
	force()
	schedule.write_gs = true
	world.scene_presence_overrides = {"other_gs": true}
	await mount()
	turn()
	pb()
	var sm_copy := schedule.scene_presence_overrides.duplicate(true)
	var gs_copy: Dictionary = world.scene_presence_overrides.duplicate(true)
	director.free()
	schedule.scene_presence_overrides = sm_copy
	world.scene_presence_overrides = gs_copy
	await mount()
	check(sm_copy.keys() == ["other"] and gs_copy.keys() == ["other_gs"] and records().size() == 1 and slot().get("visitors", {}).is_empty(), "重启用账本分别核验异签名的两张恢复表")
	fresh()
	force()
	await mount()
	turn()
	var legacy := state()
	legacy.worlds[director.get("_world_key")].records[0].erase("presence_sources")
	legacy.worlds[director.get("_world_key")].records[0].erase("pending")
	legacy.worlds[director.get("_world_key")].records[0]["opened"] = {"total_mins": 1920, "hist_len": 1}
	put_file(filename("state.json"), JSON.stringify(legacy))
	var other_copy: Dictionary = schedule.scene_presence_overrides.duplicate(true)
	world.scene_presence_overrides = other_copy
	director.free()
	await mount()
	check(not schedule.scene_presence_overrides.has(CID) and other_copy.has(CID) and records().size() == 1, "旧账本签名只授权 SM，不扩展到 GS 同值对象")
	fresh()
	force()
	schedule.write_gs = true
	world.scene_presence_overrides = {"other_gs": true}
	await mount()
	check(DirAccess.make_dir_absolute(filename("state.json.tmp")) == OK, "制造双表到场的账本写入失败")
	turn()
	check(schedule.arrivals == [[CID]] and schedule.scene_presence_overrides.keys() == ["other"] and world.scene_presence_overrides.keys() == ["other_gs"] and records().is_empty() and root.get_meta("_gensokyo_director_cfg").debug_force_next, "双表回滚不留来访、不扣冷却、归还强制开关")
	group("SM/GS 双源到场、日志脱敏、精准退场与双表恢复")

func boundary_tests() -> void:
	for route: String in ["node", "voluntary_move_to", "force_move_to", "monitor"]:
		fresh()
		config({"arrival_draw": false, "debug_force_next": true, "debug_card_id": VISIT, "frequency": "medium"})
		world.recent_history = ["合成开场", 2, 3, 4, 5]
		await mount()
		turn()
		var epoch: int = director.get("_world_epoch")
		var table := schedule.scene_presence_overrides
		config({"arrival_draw": false, "debug_force_next": true, "debug_card_id": SOUND, "frequency": "medium"})
		pb()
		world.time_mins += 180
		world.recent_history = ["合成移动回合"]
		var data := {"narrative": "走到桥边。"}
		if route in ["node", "monitor"]:
			world.current_node = "test_bridge"
		else:
			data[route] = "test_bridge"
		if route == "node":
			# 移动时整表也可能替换；新表的同值对象没有归属证明。
			schedule.scene_presence_overrides = table.duplicate(true)
		if route == "monitor":
			director.call("_process", 0.45)
		gs(data)
		check("skip R7 moved pool=not_evaluated" in last_log_line() and director.get("_world_epoch") == epoch, "移动优先、不换代：" + route)
		check(records().size() == 1 and records()[0].hist_len == 5 and not "trim_future" in FileAccess.get_file_as_string(filename("debug.log")), "不误裁移动前记录：" + route)
		check(not table.has(CID) and schedule.scene_presence_overrides.has(CID) == (route == "node") and slot().get("visitors", {}).is_empty() and root.get_meta("_gensokyo_director_cfg").debug_force_next, "移动精确清场、保留外部覆盖，不抽卡：" + route)
		idle_turns(5)
		turn()
		check(records().size() == 2 and records()[1].card == SOUND, "移动后保留冷却，走完后的正常回合可触发：" + route)
	for boundary: String in ["短历史", "倒退", "轮询已处理", "轮询中有在途"]:
		fresh()
		force(SOUND)
		await mount()
		turn()
		idle_turns(5)
		world.time_mins += 180
		world.recent_history = ["开场", 2, 3, 4, 5]
		force()
		turn()
		var epoch: int = director.get("_world_epoch")
		force()
		if boundary != "轮询已处理":
			pb()
		if boundary == "倒退":
			world.time_mins -= 1
			world.current_node = "test_other_node"
		else:
			world.recent_history = ["开场"]
		if boundary.begins_with("轮询"):
			director.call("_process", 0.45)
		if boundary != "轮询已处理":
			var data := {"narrative": "迟来的回复。"}
			if boundary in ["倒退", "轮询中有在途"]:
				data.force_move_to = "test_stale_destination"
			gs(data)
			check(director.get("_turn_epoch") != director.get("_world_epoch") and "skip R7 reload pool=not_evaluated" in last_log_line(), "在途旧结算拦截且不把回退改判移动：" + boundary)
			gs(data)
		check(director.get("_world_epoch") == epoch + 1 and records().size() == 1 and records()[0].card == SOUND and not schedule.scene_presence_overrides.has(CID) and root.get_meta("_gensokyo_director_cfg").debug_force_next, "读档当下换代、裁未来、清到场且不抽卡：" + boundary)
		world.time_mins = 660
		turn()
		check(records().size() == 2 and records()[1].card == VISIT and schedule.arrivals == [[CID], [CID]] and "trigger " + VISIT in last_log_line(), "读档稳定后第一个正常回合放行：" + boundary)
	group("跨区历史清空、同地回档、轮询交接与在途令牌")
