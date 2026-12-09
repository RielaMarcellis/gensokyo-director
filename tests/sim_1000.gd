extends "res://tests/phase1.gd"
## 同一条时间轴分别跑三档。探针只观察生产入口返回的抽签池和结果，不替它算权重或抽签。
const Kernel = preload("res://mods/gensokyo_director/director_engine.gd")
const DAYS := 12
const TURNS := 1000

class Probe extends "res://mods/autoloads/GensokyoDirector.gd":
	var observed: Dictionary = {}
	var outcome := "not_evaluated"
	func _try_event(s: Dictionary, left: Array, trace: Dictionary) -> String:
		var why := super(s, left, trace)
		observed = trace
		outcome = why
		return why

func add_director() -> void:
	director = Probe.new()
	director.name = "GensokyoDirector"
	director.get("_store").directory = case_dir
	root.add_child(director)

func clock_steps() -> Array[int]:
	var clock := RandomNumberGenerator.new()
	clock.seed = 20261209
	var steps: Array[int] = []
	for batch: int in 40:
		# 每块 25 回合共 432 分钟。打散顺序；三档共用 12 个整日，没有残日分母偏差。
		var block: Array[int] = [12]
		for j: int in 12:
			var short_step := 5 + ((j + batch) % 13)
			block.append(short_step)
			block.append(35 - short_step)
		for j: int in range(block.size() - 1, 0, -1):
			var i := clock.randi_range(0, j)
			var tmp := block[j]
			block[j] = block[i]
			block[i] = tmp
		steps.append_array(block)
	return steps

func populate() -> void:
	cards.characters.clear()
	for i: int in 38:
		var cid := CID if i == 0 else "char_guest_%02d" % i
		cards.characters[cid] = {"name":"试演访客%02d" % i, "tags":["爱热闹"] if i % 3 == 0 else []}
		if i < 8:
			if i % 2 == 0:
				world.met_characters.append(cid)
			else:
				world.first_met_day[cid] = 0
			world.affection[cid] = [-14, 0, 0, 10, 25, 40, 60, 85][i]
			world.char_episodic_memos[cid] = range([5, 0, 1, 2, 4, 7, 9, 14][i])
	world.memory_hooks = ["约char_guest_03取杯子。", "约char_guest_36到桥头。"]

func inspect_pool(p: Dictionary) -> void:
	var total := 0.0
	var capped := 0.0
	for r: Dictionary in p.rows:
		check(is_finite(r.weight) and r.weight >= 0 and r.weight <= 1000, "候选权重有限且未越界")
		check(is_finite(r.f) and r.f >= 0 and r.f <= 1 and is_finite(r.decay) and r.decay >= 0 and r.decay <= 1, "熟悉度/衰减有效")
		check(is_finite(r.budget) and r.budget >= 2 and r.budget <= 8 and r.k >= 0 and r.k <= 10, "留场预算/窗口有界")
		total += r.weight
		if r.group == "stranger":
			capped += r.weight
	check(p.known == 0 or capped <= p.known * 0.30 + 0.00001, "生面孔等比上限")
	check(p.scale >= 0 and p.scale <= 1 and is_finite(p.idle) and p.idle >= 0 and is_finite(p.total) and p.total > 0 and is_equal_approx(total + p.idle, p.total), "实际单池包含留白且账实相符")
	check(is_equal_approx(p.idle / p.total, 0.15), "每个合法池的留白概率")

func simulate(frequency: String, steps: Array[int]) -> void:
	fresh()
	populate()
	world.day = 1
	world.time_mins = 0
	config({"frequency":frequency})
	await mount()
	var probe: Probe = director as Probe
	var elapsed := 0
	var gates := 0
	var draws := {"known":0, "stranger":0, "offstage":0, "idle":0}
	var last_day := {}
	var card_next := {}
	var char_next := {}
	var next := 0
	for step: int in steps:
		world.day = 1 + floori(float(elapsed) / 1440)
		world.time_mins = elapsed % 1440
		world.recent_history.append(elapsed)
		var now: int = world.day * 1440 + world.time_mins
		probe.outcome = "not_evaluated"
		probe.observed = {}
		turn()
		if probe.outcome in ["cooldown", "daily_limit"]:
			gates += 1
			check(now < next if probe.outcome == "cooldown" else last_day.get(world.day, 0) >= Kernel.PACE[frequency][1], "硬门控跳过有账可依")
		else:
			check(not probe.observed.is_empty(), "合法回合必须经过实际生产抽签器")
			inspect_pool(probe.observed)
			if probe.outcome == "idle":
				draws.idle += 1
			else:
				check(probe.outcome.is_empty(), "模拟不应有其他拦截")
				var r: Dictionary = probe.get("_pending_pick")
				draws[r.group] += 1
				check(now >= next and now >= int(card_next.get(r.card.id, 0)) and now >= int(char_next.get(r.cid, 0)), "不得在全局、单卡或单人硬冷却内连庄")
				last_day[world.day] = 1 + int(last_day.get(world.day, 0))
				check(last_day[world.day] <= Kernel.PACE[frequency][1], "游戏日限额")
				next = now + int(Kernel.PACE[frequency][0])
				card_next[r.card.id] = now + int(r.card.cooldown_mins)
				if r.cid != "":
					char_next[r.cid] = now + Kernel.CHAR_COOLDOWN
		elapsed += step
	var hits: int = draws.known + draws.stranger + draws.offstage
	var legal: int = hits + draws.idle
	check(elapsed == DAYS * 1440 and legal + gates == TURNS, "1000 回合归类完整，覆盖整日")
	check(records().size() == hits and legal > 0 and hits > 0, "输出分母与磁盘事件账一致")
	print("%s: turns=%d days=%d triggers=%d avg/day=%.3f legal_draws=%d pace_skips=%d" % [frequency, steps.size(), DAYS, hits, float(hits)/DAYS, legal, gates])
	print("  legal_draws: known=%d (%.2f%%), stranger=%d (%.2f%%), idle=%d (%.2f%%), offstage=%d (%.2f%%)" % [draws.known, 100.0*draws.known/legal, draws.stranger, 100.0*draws.stranger/legal, draws.idle, 100.0*draws.idle/legal, draws.offstage, 100.0*draws.offstage/legal])
	group(frequency + "：成对分钟与实际总线结算")

func _run() -> void:
	OS.add_logger(diagnostics)
	var v := Engine.get_version_info()
	check([v.major, v.minor, v.patch] == [4, 7, 2], "Godot 4.7.2")
	suite_dir = "res://build/phase2/sim-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var steps := clock_steps()
	check(steps.size() == TURNS and steps.min() == 5 and steps.max() == 30, "时间序列范围")
	print("Roster: 8 known (including -14), 30 strangers; 5..30 game minutes/turn. Shares use legal draws; offstage and pace skips are separate.")
	for frequency: String in ["low", "medium", "high"]:
		await simulate(frequency, steps)
	check(seen_groups == 3 and diagnostics.errors == 0, "三档全部执行且无引擎错误")
	OS.remove_logger(diagnostics)
	print("Simulation: %d x %d turns, %d checks, %d failures" % [seen_groups, TURNS, checks, failures])
	quit(0 if failures == 0 else 1)
