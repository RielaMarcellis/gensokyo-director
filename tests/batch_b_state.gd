extends "res://tests/phase1.gd"
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Adapter = preload("res://mods/gensokyo_director/world.gd")
const HINT := "此刻在室内，按她的性格与能力自然进场，不要无交代直接站在屋里。"

class Schedule extends Host.Schedule:
	var refuse_count := 0
	func try_sync_npc_arrival(ids: Array[String]) -> Variant:
		accept_arrival = arrivals.size() >= refuse_count
		return super(ids)

class PendingProbe extends "res://mods/autoloads/GensokyoDirector.gd":
	var inject_skip := ""
	func _observe(s: Dictionary, move_signal: bool = false) -> String:
		var reason := super(s, move_signal)
		return inject_skip if reason.is_empty() else reason

func add_director() -> void:
	director = PendingProbe.new()
	director.name = "GensokyoDirector"
	director.get("_store").directory = case_dir
	director.get("_store").defaults_dir = "res://build/no_defaults"
	root.add_child(director)

func turns_left() -> int:
	return director.call("get_ui_snapshot").get("cooldown_remaining_turns", -1)

func setup_pool(visitors: int, rejects: int, floor_weight: float = Rules.W_FLOOR) -> Schedule:
	fresh()
	schedule.free()
	var sm := Schedule.new()
	schedule = sm
	sm.name = "ScheduleManager"
	sm.refuse_count = rejects
	root.add_child(sm)
	cards.characters.clear()
	for i: int in visitors:
		cards.characters["guest_%d" % i] = {"name":"访客%d" % i}
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"defaults":{"idle_share":0, "cooldown_mins":0, "w_floor":floor_weight}, "cards":[{"id":"a", "director_note":"送信。"}, {"id":"b", "director_note":"送伞。"}]}))
	return sm

func priority_and_retries() -> void:
	for ceiling: int in [0, 1, 3, 4]:
		# 隔离两个问题：用全熟人、零空签的合成池测次数上限；下组用原生空签测何时提前停。
		var sm := setup_pool(6, ceiling, 0.0)
		world.met_characters = cards.characters.keys()
		await mount()
		turn()
		var calls := sm.arrivals
		var seen := {}
		for ids: Array in calls:
			seen[ids[0]] = true
		check(calls.size() == mini(ceiling + 1, 4) and seen.size() == calls.size(), "首抽加至多三次重试，同人跨卡剔除：%d" % ceiling)
		check(records().size() == int(ceiling < 4) and slot().get("visitors", {}).size() == records().size(), "只有真正到场的一次收费")
		if ceiling == 0:
			check(bus.hooks.pb[2] == 975 and bus.hooks.gs[2] == 1010, "真实总线注册 PB 975、GS 1010")
	var limited := setup_pool(2, 3)
	force("a")
	await mount()
	turn()
	check(limited.arrivals.size() == 2 and records().is_empty() and root.get_meta("_gensokyo_director_cfg").debug_force_next, "池空即停，不收费，归还持久强制开关")
	limited.refuse_count = 2
	turn()
	check(records().size() == 1 and not root.get_meta("_gensokyo_director_cfg").debug_force_next, "下一回合可再请求，被拒角色不是永久拉黑")
	group("真实总线优先级、池内去重与重试上限")

# 首抽和第一次重试均使用真实引擎；以只打开外门的副本作对照，不依赖新接口。
func retry_seed_and_idle() -> void:
	for want_floor: bool in [true, false]:
		var sm := setup_pool(2, 1)
		world.current_sub_spot = "私宅汤池"
		world.met_characters = ["guest_0"]
		world.affection = {"guest_0":100}
		var path := case_dir.path_join(Content.EVENTS)
		put_file(path, JSON.stringify({"defaults":{"idle_share":0,"base_weight":800},"cards":[{"id":"visit","director_note":"递信。"}]}))
		await mount()
		var store: RefCounted = director.get("_store")
		var snap := Adapter.sample(world).merged(Adapter.social(world, cards, store.content(Content.CHARACTERS)))
		snap.merge({"departed":[], "can_arrive":true, "reserved":sm.scene_presence_overrides})
		var pool := Rules.build_pool(snap, store.slot(snap.key), store.content(Content.EVENTS))
		var retry := pool.duplicate()
		retry.rows = pool.rows.filter(func(r: Dictionary) -> bool: return r.cid != "guest_0")
		retry.p_roll = 1.0
		var found := false
		for hist: int in range(1, 20000):
			snap.hist = hist
			var seed_value := Rules.seed_for(snap)
			if Rules.draw(pool, seed_value).get("pick", {}).get("cid") != "guest_0":
				continue
			var second := Rules.draw(retry, seed_value + 1)
			if (second.get("reason") == "floor") != want_floor or Rules.passes_gate(pool.p_roll, seed_value + 1):
				continue
			world.recent_history.resize(hist)
			found = true
			break
		check(found, "找到可区分重开外门、跳过空签的原生种子")
		turn()
		check(sm.arrivals == ([["guest_0"]] if want_floor else [["guest_0"],["guest_1"]]), "私汤唯一熟人拒收，按 seed+1 只跳过外门")
		check(records().size() == int(not want_floor), "重试空签不收费；低权客中签才收费")
	group("真实重试的私汤空签与原生种子")

func pending_cleanup() -> void:
	for reason: String in ["move", "crowded", "R5", "bad_clock", "unwritable", "bad_payload", "reload", "button"]:
		fresh()
		force()
		await mount()
		turn()
		check(director.get("_pending_pick").get("cid") == CID, "确实已经拉人、尚未出场")
		var input := BASE.duplicate(true)
		match reason:
			"move": world.current_node = "bridge"
			"crowded": world.active_portraits = {"a":1,"b":1,"c":1,"d":1,"e":1}
			"R5":
				# PB 自身没有 ai_data；让观测返回红线，保留真实 GS 拉人和 PB 丢签逻辑。
				director.inject_skip = "R5 reproductive_intimacy"
			"bad_clock": world.day = 1.5
			"unwritable":
				check(DirAccess.make_dir_absolute(filename("state.json.tmp")) == OK, "创建写入障碍")
				director.get("_store").dirty = true
			"bad_payload": input.romance_and_memo_context = null
			"reload": schedule.scene_presence_overrides = schedule.scene_presence_overrides.duplicate(true)
			"button": director.emergency_clear_visitors()
		var reply := pb(input)
		check(reply == input and director.get("_director_visitors").is_empty() and director.get("_stays").is_empty() and director.get("_pending_pick").is_empty() and director.get("_departure").is_empty(), "未出场静默释放四项：" + reason)
		check(not schedule.scene_presence_overrides.has(CID), "清掉本人覆盖：" + reason)
		director.inject_skip = ""
		world.day = 1
		world.active_portraits = {}
		if reason == "unwritable":
			check(DirAccess.rename_absolute(filename("state.json.tmp"), filename("unblocked")) == OK, "解除写入障碍")
		gs()
		var rec_ok: bool = (records().size() == 1 and records()[0].has("left")) if reason == "button" else records().is_empty()
		check(pb() == BASE and slot().visitors.is_empty() and rec_ok, "后续不补空气告辞，写盘可恢复：" + reason)
	# 丢弃整个导演实例，只靠落盘记录重挂：开场提示是否送达必须可区分。
	for presented: bool in [false, true]:
		fresh()
		force()
		await mount()
		turn()
		if presented:
			check("cast_sync_cast" in note(pb()), "重挂前开场确实送达")
		var restored := schedule.scene_presence_overrides.duplicate(true)
		director.free()
		schedule.scene_presence_overrides = restored
		await mount()
		var first := pb()
		check(("刚刚已告辞" in note(first)) if presented else first == BASE, "冷启动只给已开场者告辞")
		var rec_ok2: bool = (records().size() == 1 and records()[0].has("left")) if presented else records().is_empty()
		check(not restored.has(CID) and slot().visitors.is_empty() and rec_ok2 and pb() == BASE, "重挂清覆盖、落盘且不重复告辞")
	# 回到 GS 拉入之后、第一条 PB 开场之前；当前分支见过的人，不一定在读回的分支出过场。
	for axis: String in ["mins", "history"]:
		fresh()
		force()
		await mount()
		turn()
		if axis == "mins": world.time_mins += 20
		else: world.recent_history.append("稍后开场")
		check("cast_sync_cast" in note(pb()), "新分支确实开了场：" + axis)
		gs()
		if axis == "mins": world.time_mins -= 20
		else: world.recent_history.pop_back()
		check(pb() == BASE and slot().visitors.is_empty() and not schedule.scene_presence_overrides.has(CID), "回到开场之前：保留触发记录，但不能注入未来的告辞：" + axis)
		check(records().is_empty(), "回到开场之前：P0-2 撤销未送达幽灵记录：" + axis)
	group("待开场丢签静默释放与恢复")

func midnight_departure() -> void:
	fresh()
	world.time_mins = 1410
	force()
	await mount()
	turn()
	world.day = 2
	world.time_mins = 60
	world.recent_history.append("次日")
	check("cast_sync_cast" in note(pb()), "跨夜访客在剧情中确已出场")
	gs({"narrative":"她挥手离开。", "chat_flow_control":{"departed_chars":[CID]}})
	check(turns_left() == 5, "凌晨退场，从零开始")
	force(SOUND)
	world.time_mins += 1
	world.recent_history.append("安静")
	turn()
	check(turns_left() == 4 and records().size() == 1, "第一个有效空闲回合累计一，不会立刻来人")
	director.free()
	await mount()
	check(turns_left() == 4, "重启后保留跨夜退场基准与一回合进度")
	world.time_mins = 50
	world.recent_history = ["开场"]
	turn()
	check(records().is_empty() and turns_left() == 0, "回到退场且开场前：P0-2 撤销未开场记录并清零冷却")
	world.day = 3
	check(turns_left() == 0, "未跨夜来访的普通新日仍解封至五")
	group("跨午夜告辞、空闲进度持久化和回撤")

func sample_clock() -> void:
	var samples := 0
	for name_in: String in DirAccess.get_files_at("res://research/_local_save_samples"):
		if not name_in.begins_with("sample_") or not name_in.ends_with(".json"):
			continue
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://research/_local_save_samples/" + name_in))
		check(raw is Dictionary and raw.get("day") is float and raw.get("time_mins") is float, "Godot 原生 JSON 解码样本时钟为浮点")
		if not raw is Dictionary:
			continue
		fresh()
		# 只使用采样需要的原生字段；不输出内容、文件名，不让样本触发拉人或写下真实人物 ID。
		for key: String in ["character_created","player_name","character_bio","played_canon_id","day","time_mins","recent_history","current_node","current_sub_spot","active_portraits","companion_ids"]:
			world.set(key, raw.get(key))
		put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"cards":[],"defaults":{"idle_share":1}}))
		await mount()
		var snap := Adapter.sample(world)
		var ui: Dictionary = director.get_ui_snapshot()
		turn()
		check(snap.get("day") is int and snap.get("mins") is int and ui.cur_day == raw.day and ui.cur_time_mins == raw.time_mins and not "R8 bad_game_state" in last_log_line() and "skip " in last_log_line(), "真实样本走完一次 PB/GS，时钟与 UI 一致")
		samples += 1
	check(samples == 3, "三份本地脱敏存档均实测")
	group("存档样本真实 JSON 时钟回归")

func pace_clock() -> void:
	for pair: Array in [["low", 8], ["medium", 5], ["high", 3]]:
		fresh()
		force(SOUND, pair[0])
		await mount()
		if pair[0] == "low":
			idle_turns(3)  # 新日已累计 5；低频门槛是 8。
		turn()
		check(turns_left() == pair[1], "场外成功后计满当前档")
		for i: int in pair[1]:
			turn()
			gs()
			check(turns_left() == pair[1] - i - 1 and records().size() == 1, "每个合法空闲令牌只扣一回合，扣到零本轮仍不抽")
	fresh()
	force()
	await mount()
	turn()
	turn()
	check(turns_left() == 5 and records().size() == 1, "在场不扣")
	turn({"narrative":"告别。", "chat_flow_control":{"departed_chars":[CID]}})
	check(turns_left() == 5 and slot().visitors.is_empty(), "告辞结算不扣")
	turn({"narrative":"", "trigger_danmaku":{}})
	check(turns_left() == 5, "红线不扣")
	world.affection = null
	turn()
	check(turns_left() == 5, "无效社交快照也不是空闲回合")
	world.affection = {}
	world.current_node = "bridge"
	turn()
	check(turns_left() == 4, "P0-1 换地图无访客时推进 1 空闲回合")
	world.recent_history.append("界标")
	world.time_mins += 10
	turn()
	check(turns_left() == 3, "下一合法空闲回合开始扣")
	world.recent_history.append("分支")
	world.time_mins += 10
	turn()
	check(turns_left() == 2, "第二次扣在独立账本")
	director.free()
	await mount()
	check(turns_left() == 2, "重启恢复回合进度")
	world.recent_history.pop_back()
	turn()
	check(turns_left() == 3 and records().size() == 1, "时间不变，只按历史轴撤销未来的空闲回合")
	world.time_mins -= 19
	turn()
	check(turns_left() == 4, "只按分钟轴撤销扣减")
	world.day += 1
	force(SOUND)
	turn()
	check(records().size() == 2 and turns_left() == 5, "跨日清零，日额度重开，当日新事件重新计回合")
	group("三档空闲回合、跨日、持久化与双轴裁剪")

func opening_and_frequency() -> void:
	fresh()
	force(SOUND, "medium")
	await mount()
	turn()
	world.day += 1
	force(SOUND, "low")
	turn({"narrative":""})
	check(turns_left() == 3 and records().size() == 1, "新日基数为五，红线不能吃掉低频的首个等待回合")
	world.time_mins += 10
	world.recent_history.append("日初")
	turn()
	gs()
	check(turns_left() == 2 and records().size() == 1, "新日首签前也只认一次空闲令牌")
	director.free()
	await mount()
	check(turns_left() == 2, "没有当日事件也能恢复早晨的空闲进度")
	world.recent_history.pop_back()
	turn()
	check(turns_left() == 3 and records().size() == 1, "仅撤回历史就能裁掉首签前的空闲进度")
	idle_turns(3)
	check(turns_left() == 0 and records().size() == 1, "低频第三个空闲回合结束才就绪")
	turn()
	check(turns_left() == 8 and records().size() == 2, "次日第四回合可收费一次")
	# 换档读实际积累的回合，而不是上次触发时的档位；全留白也应累计。
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"defaults":{"idle_share":1}, "cards":[{"id":"v","director_note":"信。"}]}))
	check(director.set_frequency("high") and turns_left() == 3, "换档后门槛立即按引擎计算")
	idle_turns(3)
	turn()
	check("skip idle_share " in last_log_line() and director.set_frequency("low") and turns_left() == 4, "通过节奏门后的留白也累计，切回低频只差四轮")
	world.day -= 1
	world.time_mins = 480
	turn()
	check(records().size() == 1 and turns_left() == 8, "跨天回档撤销次日事件及日初进度，按当前档读取旧触发点")
	world.day += 1
	check(turns_left() == 3, "再跨日不复用已裁掉分支的日初回合")
	group("新日解封、首签前持久化与跨频率累计")

func failed_tick_and_legacy() -> void:
	fresh()
	force(SOUND)
	await mount()
	turn()
	var before := FileAccess.get_file_as_string(filename("state.json"))
	check(DirAccess.make_dir_absolute(filename("state.json.tmp")) == OK, "制造本用例的扣回合写入失败")
	turn()
	check(turns_left() == 5 and FileAccess.get_file_as_string(filename("state.json")) == before and "state_unwritable" in last_log_line(), "扣回合写失败时内存与磁盘均不扣")
	check(DirAccess.rename_absolute(filename("state.json.tmp"), filename("unblocked")) == OK, "解除本用例写障碍")
	turn()
	check(turns_left() == 4 and records()[0].idle_ticks.size() == 1, "恢复写入后仅扣本次合法回合")
	fresh()
	var old := {"card":SOUND, "cid":"", "day":1, "total_mins":1920, "hist_len":1, "next_eligible_total_mins":2100}
	var key: String = Adapter.identity(world).key
	put_file(filename("state.json"), JSON.stringify({"version":1, "worlds":{key:{"records":[old], "visitors":{}}}}))
	world.time_mins = 570
	await mount()
	check(turns_left() == 3 and slot().next_eligible_total_mins == 2100, "旧档剩一半分钟时向上折为三回合，保留原字段")
	turn()
	world.time_mins = 480
	turn()
	check(turns_left() == 5 and records().size() == 1, "回到迁移前重新按旧字段折算，不沿用未来的扣减")
	# B 批原盘把档位门槛写作 idle_turns；已折算的分钟档则在此处写迁移时的剩余值。
	for migrated: bool in [false, true]:
		fresh()
		var old_clock := {"card":SOUND,"cid":"","day":1,"total_mins":1920,"hist_len":1,
			"idle_turns":3,"idle_ticks":[{"total_mins":2010,"hist_len":1}]}
		if migrated:
			old_clock.next_eligible_total_mins = 2100
			old_clock.migration = {"total_mins":2010,"hist_len":1}
		put_file(filename("state.json"), JSON.stringify({"version":1,"worlds":{key:{"records":[old_clock],"visitors":{}}}}))
		world.time_mins = 570
		await mount()
		check(records().size() == 1 and turns_left() == (2 if migrated else 4), "B 批两种已落盘时钟都能恢复并换算到当前档")
		director.set_frequency("low")
		idle_turns(4)
		director.free()
		await mount()
		check(records().size() == 1 and turns_left() == (1 if migrated else 3), "新档累计超过旧门槛后重挂也不误判坏档")
	group("落盘失败恢复与旧字段迁移回滚")

func rooms_and_context() -> void:
	var sm := setup_pool(1, 0)
	cards.characters["guest_0"]["bind_node"] = "human_village"
	world.current_sub_spot = "馆主私室"
	world.char_episodic_memos = {"guest_0":[{"text":"从前的风车"}]}
	world.memory_hooks = ["guest_0明日（第2天）修琴"]
	var template := "去修灯。{agenda}{last_memo}{pending_promise}"
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"cards":[{"id":"room", "director_note":template,"cooldown_mins":0}]}))
	put_file(case_dir.path_join(Content.CHARACTERS), JSON.stringify({"characters":{"guest_0":{"agenda":["修袖口", "送木尺"]}}}))
	force("room")
	await mount()
	for blocked: Dictionary in [{"family_updates":{"reproductive_intimacy":true}}, {"trigger_danmaku":{}}, {"ending_and_special_triggers":{"is_game_over":true}}]:
		turn(blocked.merged({"narrative":"有人经过。"}))
		check(sm.arrivals.is_empty() and records().is_empty(), "私室里亲密、战斗、结局仍先让路")
	world.active_portraits = {"a":1,"b":1,"c":1}
	turn()
	check(sm.arrivals.is_empty() and "R6 crowded" in last_log_line(), "私室也保留拥挤红线")
	world.active_portraits = {}
	turn({"narrative":"来客敲门。", "family_updates":{"reproductive_intimacy":null}})
	world.char_episodic_memos.guest_0.append({"text":"新补的风车"})
	var text := note(pb())
	check(records().size() == 1 and HINT in text and "新补的风车" in text and not "从前的风车" in text and "修琴" in text and "修袖口" in text, "私室可来访，PB 使用本回合最新原生备忘和日程")
	gs({"narrative":"她先告辞。", "chat_flow_control":{"departed_chars":["guest_0"]}})
	world.day += 1
	sm.daily_roam_plan["guest_0"] = [{"node":"bridge", "start":710.0, "end":750.0}]
	force("room")
	turn()
	text = note(pb())
	check("送木尺" in text and not "修袖口" in text and not "修琴" in text, "跨日按人防复读，真实日程拦重复约定")
	var disk := FileAccess.get_file_as_string(filename("state.json")) + FileAccess.get_file_as_string(filename("debug.log"))
	check(not "修琴" in disk and not "风车" in disk and not "修袖口" in disk, "账本及日志无备忘、约定或事务正文")
	group("PB/GS 私室放行、保留安全红线与真实上下文")

func packs_reload() -> void:
	fresh()
	await mount()
	var store: RefCounted = director.get("_store")
	var dir := case_dir.path_join("gensokyo_director_packs")
	check(DirAccess.make_dir_absolute(dir) == OK, "隔离卡包目录")
	var main := {"cards":[{"id":"v", "director_note":"主表。"}, {"id":"bad_base","typo":true}]}
	var pkg := {"cards":[{"id":"v", "director_note":"甲包。"},{"id":"bad_pack","typo":"不写日志的文本"}]}
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify(main))
	var log_start := FileAccess.get_file_as_string(filename("debug.log"))
	check(store.content(Content.EVENTS).cards[0].director_note == "主表。", "新主表可用")
	var path := dir.path_join("玩家自取的文件名.json")
	put_file(path, JSON.stringify(pkg))
	check(store.content(Content.EVENTS).cards[0].director_note == "甲包。", "只新增卡包即覆盖同 ID")
	pkg.cards[0].director_note = "乙包。"
	put_file(path, JSON.stringify(pkg))
	check(store.content(Content.EVENTS).cards[0].director_note == "乙包。", "同秒同长度修改也会重载")
	var log_text := FileAccess.get_file_as_string(filename("debug.log"))
	check("bad_base" in log_text and "bad_pack" in log_text and "unknown_key" in log_text and not "玩家自取" in log_text and not "不写日志" in log_text and log_text != log_start, "拒收可定位但不记包名、未知键值或正文")
	store.content(Content.EVENTS)
	check(log_text == FileAccess.get_file_as_string(filename("debug.log")), "缓存命中不刷重复拒收")
	check(DirAccess.rename_absolute(path, path + ".off") == OK and store.content(Content.EVENTS).cards[0].director_note == "主表。", "只移除卡包立即恢复前一层")
	group("卡包独立增删改与拒收日志")

func _run() -> void:
	OS.add_logger(diagnostics)
	suite_dir = "res://build/batch_b/state-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	await priority_and_retries()
	await retry_seed_and_idle()
	await pending_cleanup()
	await midnight_departure()
	if "--samples" in OS.get_cmdline_user_args():
		await sample_clock()
	await pace_clock()
	await opening_and_frequency()
	await failed_tick_and_legacy()
	await rooms_and_context()
	await packs_reload()
	check(seen_groups == (10 if "--samples" in OS.get_cmdline_user_args() else 9) and diagnostics.errors == 0, "各组跑到末尾且无脚本错误")
	OS.remove_logger(diagnostics)
	print("Batch B state: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))
