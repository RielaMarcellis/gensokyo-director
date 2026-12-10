extends "res://tests/phase1.gd"

class Stage extends Control:
	var _last_portraits: Variant = {}
	var _portrait_row: HBoxContainer
	var right_panel: Variant
	var rendered_portraits: Dictionary = {}
	var active_at_refresh: Dictionary = {}
	var refreshes: int = 0

	func _update_vn_stage() -> void:
		refreshes += 1
		rendered_portraits = _last_portraits.duplicate()
		active_at_refresh = get_node("/root/GameState").get("active_portraits").duplicate()

const OTHER: String = "other"
const GS_OTHER: Dictionary = {OTHER: {"node": "原版安排"}}
const SM_OTHER: Dictionary = {OTHER: {"node": "外部安排"}}
const GS_PORTRAITS: Dictionary = {OTHER: "普通"}
const STAGE_PORTRAITS: Dictionary = {OTHER: "微笑"}
const TEST_NAME: String = "合成来访者"

var main: Stage

func _run() -> void:
	OS.add_logger(diagnostics)
	var v := Engine.get_version_info()
	check([v.major, v.minor, v.patch] == [4, 7, 2], "必须用 Godot 4.7.2")
	suite_dir = "res://build/phase3/cases-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(640, 480)
	main = Stage.new()
	root.add_child(main)
	current_scene = main
	main._portrait_row = HBoxContainer.new()
	main.add_child(main._portrait_row)
	right = VBoxContainer.new()
	right.name = "RightPanel"
	right.size = Vector2(240, 400)
	main.add_child(right)
	await button_and_normal_turns()
	if director.has_method("get_ui_snapshot"):
		await snapshots()
		await pause_and_f12()
		await frequency_and_config_failure()
		await ownership_and_stage_fallback()
		await clear_write_failure()
		await retained_cast_clear()
		await paused_world_cleanup()
		await paused_flush_retry()
	else:
		check(false, "缺少冻结的后端 UI API")
	check(seen_groups == 9, "所有测试组均执行到末尾")
	check(diagnostics.errors == 0, "测试运行期间无引擎或脚本错误")
	OS.remove_logger(diagnostics)
	print("Phase 3 backend: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)

func visit_fixture() -> void:
	fresh()
	world.scene_presence_overrides = GS_OTHER.duplicate(true)
	schedule.write_gs = true
	cards.characters[CID].name = TEST_NAME + "（测试称号）"
	world.active_portraits = GS_PORTRAITS.duplicate()
	main._last_portraits = STAGE_PORTRAITS.duplicate()
	main.rendered_portraits = main._last_portraits.duplicate()
	main.refreshes = 0
	force()
	await mount()
	turn()
	check(schedule.arrivals == [[CID]] and world.scene_presence_overrides.has(CID) and schedule.scene_presence_overrides.has(CID), "生产钩子已在两张覆盖表拉人")
	check(world.active_portraits == GS_PORTRAITS and main._last_portraits == STAGE_PORTRAITS and main.refreshes == 0, "正常到场不写两处立绘或调用刷新")
	# 模拟名单锁和主场景已将来访者画上舞台；导演并不参与这一步。
	world.active_portraits[CID] = "正常"
	main._last_portraits[CID] = "惊讶"
	main.rendered_portraits = main._last_portraits.duplicate()

func button_and_normal_turns() -> void:
	await visit_fixture()
	var gs_map: Dictionary = world.active_portraits.duplicate()
	var stage_map: Dictionary = main._last_portraits.duplicate()
	turn()
	check(world.active_portraits == gs_map and main._last_portraits == stage_map and main.refreshes == 0, "正常 PB / GS 结算不碰已有的立绘")
	var button: Button = clear_button()
	await process_frame
	emit_click(button)
	check(world.scene_presence_overrides == GS_OTHER and schedule.scene_presence_overrides == SM_OTHER, "按钮只撤两张表的导演来访者")
	check(world.active_portraits == GS_PORTRAITS and main._last_portraits == STAGE_PORTRAITS, "按钮只撤两张立绘表的导演来访者")
	check(main.refreshes == 1 and main.active_at_refresh == GS_PORTRAITS and main.rendered_portraits == STAGE_PORTRAITS, "两张表先删，再立即重绘舞台")
	check(slot().get("visitors") == {} and records()[0].has("left") and button.disabled, "按钮清理账本、写盘、禁用空按钮")
	budget(pb(), TEST_NAME + "刚刚已告辞")
	gs()
	check(pb() == BASE and world.memory_hooks.is_empty(), "只提示一次且不写记忆")
	await visit_fixture()
	gs_map = world.active_portraits.duplicate()
	stage_map = main._last_portraits.duplicate()
	turn({"narrative": "她顺着街巷走远。", "chat_flow_control": {"departed_chars": [CID]}})
	check(world.scene_presence_overrides == GS_OTHER and schedule.scene_presence_overrides == SM_OTHER, "常规告辞仍释放导演覆盖")
	check(world.active_portraits == gs_map and main._last_portraits == stage_map and main.refreshes == 0, "常规告辞也不改立绘、不触发舞台刷新")
	group("紧急按钮回归与正常回合立绘边界")

func expect_snapshot(changes: Dictionary, label: String) -> void:
	var expected := {
		"enabled": true, "f12_enabled": true, "hidden_by_framework": false, "character_created": false,
		"frequency": "medium", "today_count": 0, "daily_cap": 2, "cur_day": 0, "cur_time_mins": 0,
		"cur_total_mins": 0, "next_eligible_total_mins": 0, "cooldown_remaining_mins": 0,
		"next_eligible_day": 0, "next_eligible_time_mins": 0, "active_visitors": [], "has_active_visitors": false,
	}.merged(changes, true)
	var actual: Dictionary = director.call("get_ui_snapshot")
	check(actual == expected, "快照精确键和值：" + label)
	for key: String in expected:
		check(typeof(actual.get(key)) == typeof(expected[key]), "快照类型：" + key)

func snapshots() -> void:
	fresh()
	world.free()
	bus.disabled = true
	await mount()
	expect_snapshot({"f12_enabled": false}, "无 GameState")
	check(not FileAccess.file_exists(filename("state.json")) and not FileAccess.file_exists(filename("config.json")) and not root.has_meta("_gensokyo_director_cfg"), "冷启动读取快照不写文件或 meta")
	fresh()
	world.character_created = false
	await mount()
	var before: String = FileAccess.get_file_as_string(filename("state.json"))
	var store: RefCounted = director.get("_store")
	expect_snapshot({}, "标题画面即使宿主留有时钟也归零")
	check(store.get("worlds").is_empty() and not store.get("dirty") and FileAccess.get_file_as_string(filename("state.json")) == before, "读取未创角不写入或分槽")
	fresh()
	world.time_mins = 1400
	force()
	await mount()
	expect_snapshot({"character_created": true, "cur_day": 1, "cur_time_mins": 1400, "cur_total_mins": 2840}, "已创角未触发")
	turn()
	var cooling := {"character_created": true, "today_count": 1, "cur_day": 1, "cur_time_mins": 1400,
		"cur_total_mins": 2840, "next_eligible_total_mins": 3020, "cooldown_remaining_mins": 180,
		"next_eligible_day": 2, "next_eligible_time_mins": 140,
		"has_active_visitors": true, "active_visitors": [{"cid": CID, "name": "射命丸文"}]}
	expect_snapshot(cooling, "触发后来访、冷却跨午夜")
	var copy: Dictionary = director.call("get_ui_snapshot")
	copy.active_visitors[0].name = "被调用方改写的副本"
	copy.active_visitors.clear()
	copy.enabled = false
	world.day = 2
	world.time_mins = 30
	var disk: String = FileAccess.get_file_as_string(filename("state.json"))
	var meta: Dictionary = root.get_meta("_gensokyo_director_cfg").duplicate()
	var log_text: String = FileAccess.get_file_as_string(filename("debug.log"))
	var epoch: int = director.get("_world_epoch")
	expect_snapshot(cooling.merged({"cur_day": 2, "cur_time_mins": 30, "cur_total_mins": 2910, "today_count": 0, "cooldown_remaining_mins": 110}, true), "新一日、未结算，返回值不外泄引用")
	check(director.get("_world_epoch") == epoch and FileAccess.get_file_as_string(filename("state.json")) == disk and FileAccess.get_file_as_string(filename("debug.log")) == log_text and root.get_meta("_gensokyo_director_cfg") == meta, "快照不观察世界、不刷盘、不记日志、不动 meta")
	fresh()
	force(SOUND, "low")
	await mount()
	turn()
	world.time_mins = 841
	var at_cap := {"character_created": true, "frequency": "low", "daily_cap": 1, "today_count": 1,
		"cur_day": 1, "cur_time_mins": 841, "cur_total_mins": 2281, "next_eligible_total_mins": 2280,
		"next_eligible_day": 1, "next_eligible_time_mins": 840}
	expect_snapshot(at_cap, "冷却已过，今日额度已用完")
	check(director.call("set_director_enabled", false), "为暂停后的冷启动落盘")
	disk = FileAccess.get_file_as_string(filename("state.json"))
	log_text = FileAccess.get_file_as_string(filename("debug.log"))
	director.free()
	await mount()
	store = director.get("_store")
	expect_snapshot(at_cap.merged({"enabled": false}, true), "暂停后重挂仍能读取已落盘的额度与时刻")
	check(not store.get("loaded") and store.get("worlds").is_empty() and not store.get("dirty") and FileAccess.get_file_as_string(filename("state.json")) == disk and FileAccess.get_file_as_string(filename("debug.log")) == log_text, "只读快照不启动账本、不改落盘数据")
	group("精确只读快照、跨日冷却与日额度")

func config_options() -> Dictionary:
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(filename("config.json")))
	return doc.get("options", doc) if doc is Dictionary else {}

func pause_and_f12() -> void:
	await visit_fixture()
	var button: Button = clear_button()
	check(director.call("set_director_enabled", false) and config_options().get("enabled") == false and root.get_meta("_gensokyo_director_cfg").enabled == false, "暂停持久化并同步 meta")
	director.call("_process", 0.45)
	var paused: Dictionary = director.call("get_ui_snapshot")
	check(not paused.enabled and paused.f12_enabled and not paused.hidden_by_framework and paused.has_active_visitors and button.is_visible_in_tree() and not button.disabled, "暂停只停回合，面板与清场按钮仍可用")
	var disk: String = FileAccess.get_file_as_string(filename("state.json"))
	var token: int = director.get("_turn_token")
	check(pb() == BASE, "暂停时有待出场备注也透传 PB")
	gs({"narrative": "桥上有人走过。", "chat_flow_control": {"departed_chars": [CID]}})
	check(director.get("_turn_token") == token and schedule.arrivals == [[CID]] and world.scene_presence_overrides.has(CID) and world.active_portraits.has(CID) and FileAccess.get_file_as_string(filename("state.json")) == disk, "暂停时回合不改在场、立绘或账本")
	director.call("set_external_hide_ui", true)
	director.call("_process", 0.45)
	check(not button.is_visible_in_tree() and director.call("get_ui_snapshot").hidden_by_framework, "外部隐藏标记生效")
	director.call("set_external_hide_ui", false)
	check(button.is_visible_in_tree(), "取消外部隐藏不受暂停影响")
	bus.disabled = true
	director.call("_process", 0.45)
	director.call("set_external_hide_ui", false)
	check(not button.is_visible_in_tree() and director.call("get_ui_snapshot") == paused.merged({"f12_enabled": false}, true), "F12 禁用独立于用户开关，取消外部隐藏也不可见")
	var cfg: String = FileAccess.get_file_as_string(filename("config.json"))
	var log_text: String = FileAccess.get_file_as_string(filename("debug.log"))
	var blocked: Dictionary = director.call("emergency_clear_visitors")
	check(blocked == {"ok": false, "cleared": [], "cleared_names": [], "portrait_synced": false}, "F12 禁用拒绝紧急清场")
	check(not director.call("set_director_enabled", true) and not director.call("set_frequency", "high"), "F12 禁用拒绝设置")
	check(FileAccess.get_file_as_string(filename("config.json")) == cfg and FileAccess.get_file_as_string(filename("state.json")) == disk and FileAccess.get_file_as_string(filename("debug.log")) == log_text and main.refreshes == 0, "F12 禁用不写盘或刷新")
	bus.disabled = false
	director.call("_process", 0.45)
	check(button.is_visible_in_tree() and not director.call("get_ui_snapshot").enabled, "F12 重新启用恢复 UI，保留暂停")
	var cleared: Dictionary = director.call("emergency_clear_visitors")
	check(cleared == {"ok": true, "cleared": [CID], "cleared_names": [TEST_NAME], "portrait_synced": true}, "暂停仍能真正清场并回报角色")
	check(cleared.cleared.get_typed_builtin() == TYPE_STRING and cleared.cleared_names.get_typed_builtin() == TYPE_STRING, "清场返回 Array[String]")
	check(pb() == BASE and not director.call("get_ui_snapshot").has_active_visitors, "暂停不消费退场提示")
	check(director.call("set_director_enabled", true) and config_options().get("enabled") == true and root.get_meta("_gensokyo_director_cfg").enabled == true, "恢复持久化并同步 meta")
	budget(pb(), TEST_NAME + "刚刚已告辞")
	gs()
	check(pb() == BASE, "恢复后只消费一次反惯性提示")
	group("用户暂停、外部隐藏、F12 与紧急清场的独立性")

func frequency_and_config_failure() -> void:
	fresh()
	config({"enabled": false, "frequency": "low", "local_extra": 7})
	bus.disabled = true
	await mount()
	expect_snapshot({"enabled": false, "f12_enabled": false, "character_created": true,
		"frequency": "low", "daily_cap": 1, "cur_day": 1, "cur_time_mins": 480, "cur_total_mins": 1920}, "F12 冷启动仍反映已存用户偏好")
	check(not root.has_meta("_gensokyo_director_cfg") and right.get_child_count() == 0, "F12 冷启动不挂面板、不写 meta")
	bus.disabled = false
	for pair: Array in [["low", 1], ["medium", 2], ["high", 3]]:
		check(director.call("set_frequency", pair[0]) and config_options().frequency == pair[0] and root.get_meta("_gensokyo_director_cfg").frequency == pair[0], "合法档位写盘与 meta：" + pair[0])
		var snap: Dictionary = director.call("get_ui_snapshot")
		check(snap.frequency == pair[0] and snap.daily_cap == pair[1] and not snap.enabled and config_options().local_extra == 7, "精确日额度、保留其余配置：" + pair[0])
	var meta: Dictionary = root.get_meta("_gensokyo_director_cfg").duplicate()
	var disk: String = FileAccess.get_file_as_string(filename("config.json"))
	check(not director.call("set_frequency", "invalid") and not director.call("set_frequency", ""), "拒绝非法或空档位")
	check(DirAccess.make_dir_absolute(filename("config.json.tmp")) == OK, "构造配置原子写失败")
	check(not director.call("set_frequency", "low") and not director.call("set_director_enabled", true), "写入失败如实返回 false")
	check(FileAccess.get_file_as_string(filename("config.json")) == disk and root.get_meta("_gensokyo_director_cfg") == meta and director.call("get_ui_snapshot").frequency == "high" and not director.call("get_ui_snapshot").enabled, "验证失败保留磁盘、meta 和快照")
	check(DirAccess.rename_absolute(filename("config.json.tmp"), filename("config_blocker")) == OK and director.call("set_frequency", "medium"), "恢复后可重新设频率")
	director.free()
	await mount()
	var reloaded: Dictionary = director.call("get_ui_snapshot")
	var button: Button = clear_button()
	check(reloaded.frequency == "medium" and not reloaded.enabled and button.is_visible_in_tree(), "重挂读取真实落盘档位与暂停，面板可见")
	group("频率校验、配置写入回滚与重挂恢复")

func ownership_and_stage_fallback() -> void:
	await visit_fixture()
	var takeover := {"node": "他方重新安排"}
	world.scene_presence_overrides[CID] = takeover
	var held: Dictionary = director.call("emergency_clear_visitors")
	check(held == {"ok": true, "cleared": [], "cleared_names": [], "portrait_synced": false}, "同 cid 已被他方接管不报清离")
	check(schedule.scene_presence_overrides == SM_OTHER and is_same(world.scene_presence_overrides[CID], takeover), "仍释放导演自己的表项，不覆盖同 cid 的他方条目")
	check(world.active_portraits.has(CID) and main._last_portraits.has(CID) and main.refreshes == 0 and pb() == BASE, "接管角色的立绘与退场提示不受影响")
	await visit_fixture()
	current_scene = null
	var detached: Dictionary = director.call("emergency_clear_visitors")
	check(detached.portrait_synced and main.refreshes == 1 and main.rendered_portraits == STAGE_PORTRAITS, "加载桥将主场景直挂 root 时仍重绘")
	current_scene = main
	await visit_fixture()
	main._last_portraits = []
	var invalid: Dictionary = director.call("emergency_clear_visitors")
	check(invalid.ok and not invalid.portrait_synced and world.active_portraits == GS_PORTRAITS and main._last_portraits == [] and main.refreshes == 0, "异常舞台缓存时只处理有效的 GS 立绘")
	await visit_fixture()
	main.remove_child(main._portrait_row)
	var unready: Dictionary = director.call("emergency_clear_visitors")
	check(unready.ok and not unready.portrait_synced and main._last_portraits == STAGE_PORTRAITS and main.refreshes == 0, "舞台行未挂载时清缓存但不调用刷新")
	main.add_child(main._portrait_row)
	await visit_fixture()
	main._portrait_row.free()
	var errors_before := diagnostics.errors
	var freed: Dictionary = director.call("emergency_clear_visitors")
	check(freed == {"ok": true, "cleared": [CID], "cleared_names": [TEST_NAME], "portrait_synced": false}, "舞台行已释放时仍返回清场回执")
	check(world.active_portraits == GS_PORTRAITS and main._last_portraits == STAGE_PORTRAITS and main.refreshes == 0 and diagnostics.errors == errors_before, "舞台行已释放时只清有效缓存，不刷新或报脚本错")
	main._portrait_row = HBoxContainer.new()
	main.add_child(main._portrait_row)
	await visit_fixture()
	world.active_portraits = null
	var invalid_gs: Dictionary = director.call("emergency_clear_visitors")
	check(invalid_gs.ok and not invalid_gs.portrait_synced and world.active_portraits == null and main._last_portraits == STAGE_PORTRAITS and main.refreshes == 0, "宿主立绘为空时仍清有效舞台缓存但不强行刷新")
	await visit_fixture()
	world.character_bio = "合成世界乙"
	world.scene_presence_overrides = GS_OTHER.duplicate(true)
	schedule.scene_presence_overrides = SM_OTHER.duplicate(true)
	var switched: Dictionary = director.call("emergency_clear_visitors")
	check(switched.ok and switched.cleared.is_empty() and world.active_portraits.has(CID) and main._last_portraits.has(CID) and main.refreshes == 0, "跨世界时不拿旧账本移除新世界的同 cid 立绘")
	await visit_fixture()
	world.character_created = false
	var title: Dictionary = director.call("emergency_clear_visitors")
	check(title.ok and not title.portrait_synced and main.refreshes == 0, "退回标题时不刷新舞台")
	group("同名归属保护与不可用舞台安全退让")

func clear_write_failure() -> void:
	await visit_fixture()
	check(DirAccess.make_dir_absolute(filename("state.json.tmp")) == OK, "构造账本原子写失败")
	var first: Dictionary = director.call("emergency_clear_visitors")
	check(not first.ok and first.cleared == [CID] and first.portrait_synced and world.active_portraits == GS_PORTRAITS, "写盘失败也立即清场，明确报告未保存")
	check(not records()[0].has("left") and director.get("_store").dirty, "失败保留待写状态，不伪造持久化")
	var log_text: String = FileAccess.get_file_as_string(filename("debug.log"))
	check(log_text.contains("emergency_clear cleared=1 portrait_synced=true state_saved=false") and not log_text.contains(TEST_NAME), "紧急清场只记录计数与结果，不记录显示名")
	check(DirAccess.rename_absolute(filename("state.json.tmp"), filename("state_blocker")) == OK, "解除状态写入障碍")
	var retry: Dictionary = director.call("emergency_clear_visitors")
	check(retry.ok and retry.cleared.is_empty() and retry.cleared_names.is_empty() and not retry.portrait_synced and main.refreshes == 1, "空账本重试只补写，不重新清人或刷新")
	check(records()[0].has("left") and not director.get("_store").dirty, "重试恢复真实落盘")
	budget(pb(), TEST_NAME + "刚刚已告辞")
	gs()
	check(pb() == BASE, "失败重试不提前消耗或重复提示")
	group("紧急清场写盘失败、重试与脱敏日志")

func retained_cast_clear() -> void:
	for takeover: String in ["同行接管", "同行接管且宿主已撤覆盖", "玩家扮演"]:
		await visit_fixture()
		var old_key: String = director.get("_world_key")
		if takeover == "玩家扮演":
			world.played_canon_id = CID
		else:
			world.companion_ids = [CID]
		if takeover == "同行接管且宿主已撤覆盖":
			world.scene_presence_overrides.erase(CID)
			schedule.scene_presence_overrides.erase(CID)
		var result: Dictionary = director.call("emergency_clear_visitors")
		var old_slot: Dictionary = state().get("worlds", {}).get(old_key, {})
		check(result == {"ok": true, "cleared": [], "cleared_names": [], "portrait_synced": false}, "原版留场不计入清离回执：" + takeover)
		check(world.active_portraits == GS_PORTRAITS.merged({CID: "正常"}) and main._last_portraits == STAGE_PORTRAITS.merged({CID: "惊讶"}) and main.refreshes == 0, "原版留场保留游戏立绘及舞台缓存：" + takeover)
		check(world.scene_presence_overrides == GS_OTHER and schedule.scene_presence_overrides == SM_OTHER and old_slot.get("visitors") == {} and old_slot.records[0].has("left") and clear_button().disabled, "原版留场仍释放导演归属并落盘：" + takeover)
		check(pb() == BASE, "原版留场不注入退场提示：" + takeover)
	group("紧急清场保留同行与玩家扮演角色")

func paused_world_cleanup() -> void:
	fresh()
	config({"enabled": false})
	var cold_config: String = FileAccess.get_file_as_string(filename("config.json"))
	await mount()
	director.call("_process", 0.45)
	var cold_store: RefCounted = director.get("_store")
	check(not director.call("get_ui_snapshot").enabled and not cold_store.loaded and not cold_store.dirty and director.get("_world_epoch") == 0, "暂停冷启动轮询不初始化账本")
	check(DirAccess.get_files_at(case_dir) == PackedStringArray(["gensokyo_director_config.json"]) and FileAccess.get_file_as_string(filename("config.json")) == cold_config, "暂停冷启动轮询不写现有配置或新文件")
	for reload: bool in [false, true]:
		await visit_fixture()
		var label := "同分钟读档" if reload else "换地图"
		check(director.call("set_director_enabled", false), "暂停后测试" + label)
		var disk: String = FileAccess.get_file_as_string(filename("state.json"))
		var log_text: String = FileAccess.get_file_as_string(filename("debug.log"))
		var epoch: int = director.get("_world_epoch")
		var token: int = director.get("_turn_token")
		if reload:
			world.recent_history = []
		else:
			world.current_node = "test_bridge"
		check(director.call("get_ui_snapshot").has_active_visitors and director.get("_world_epoch") == epoch and FileAccess.get_file_as_string(filename("state.json")) == disk, "快照不主动清场或写盘：" + label)
		bus.disabled = true
		director.call("_process", 0.45)
		check(director.get("_world_epoch") == epoch and world.scene_presence_overrides.has(CID) and schedule.scene_presence_overrides.has(CID) and FileAccess.get_file_as_string(filename("state.json")) == disk and FileAccess.get_file_as_string(filename("debug.log")) == log_text, "F12 禁用时轮询零处理、零写入：" + label)
		bus.disabled = false
		director.call("_process", 0.45)
		check(world.scene_presence_overrides == GS_OTHER and schedule.scene_presence_overrides == SM_OTHER and not director.call("get_ui_snapshot").has_active_visitors, "暂停轮询只清导演覆盖和账本：" + label)
		var button: Button = clear_button()
		check(button.is_visible_in_tree() and button.disabled and director.get("_turn_token") == token and schedule.arrivals == [[CID]], "暂停清理更新按钮，不运行回合：" + label)
		check(world.active_portraits.has(CID) and main._last_portraits.has(CID) and main.refreshes == 0, "自动清理不改立绘：" + label)
		if reload:
			check(director.get("_world_epoch") == epoch + 1 and records().is_empty() and slot().get("visitors") == {}, "暂停同分钟读档换代并落盘裁剪未来记录")
		else:
			check(director.get("_world_epoch") == epoch and records()[0].has("left") and slot().get("visitors") == {}, "暂停换图落盘告辞，不作读档换代")
	group("暂停只停结算，继续换地图与读档清理；F12 与冷启动边界")

func paused_flush_retry() -> void:
	await visit_fixture()
	check(director.call("set_director_enabled", false), "暂停后测试清场写入恢复")
	check(DirAccess.make_dir_absolute(filename("state.json.tmp")) == OK, "构造暂停时账本写入障碍")
	var result: Dictionary = director.call("emergency_clear_visitors")
	var store: RefCounted = director.get("_store")
	var disk: String = FileAccess.get_file_as_string(filename("state.json"))
	var log_text: String = FileAccess.get_file_as_string(filename("debug.log"))
	check(not result.ok and store.dirty and not records()[0].has("left") and not director.call("get_ui_snapshot").has_active_visitors, "暂停清场成功但写盘失败，空来访账本仍待写")
	check(DirAccess.rename_absolute(filename("state.json.tmp"), filename("paused_state_blocker")) == OK, "解除暂停时账本写入障碍")
	bus.disabled = true
	director.call("_process", 0.45)
	check(store.dirty and FileAccess.get_file_as_string(filename("state.json")) == disk and FileAccess.get_file_as_string(filename("debug.log")) == log_text, "F12 禁用时不重试已解除障碍的写入")
	bus.disabled = false
	director.call("_process", 0.45)
	check(not store.dirty and records()[0].has("left") and slot().get("visitors") == {}, "暂停下只靠轮询重试并落盘，不需点击或恢复回合")
	check(not director.call("get_ui_snapshot").enabled and main.refreshes == 1 and clear_button().disabled, "重试不恢复导演或重复刷新舞台")
	group("暂停时脏账本自动恢复，F12 禁用不写")
