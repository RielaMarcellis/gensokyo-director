extends "res://tests/phase1.gd"
## gensokyo-director v1.2 UX 修补包 · 单元测试 + 集成测试（Godot 4.7.2 无头可执行）

const Store = preload("res://mods/gensokyo_director/store.gd")
const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const DirectorUI = preload("res://mods/gensokyo_director/director_ui.gd")
const TasteBridge = preload("res://mods/gensokyo_director/taste_bridge.gd")
const DirectorScript = preload("res://mods/autoloads/GensokyoDirector.gd")

class FakeStore extends "res://mods/gensokyo_director/store.gd":
	var lines: Array[String] = []
	var flushes: int = 0
	func flush() -> bool:
		flushes += 1
		dirty = false
		return true
	func log_line(code: String) -> void:
		lines.append(code)

func _ok(name: String, cond: bool) -> void:
	check(cond, name)

func _stamp(day: int, mins: int, hist: int) -> Dictionary:
	return {"day": day, "mins": mins, "total": day * 1440 + mins, "hist": hist}

func _director() -> Node:
	var d: Node = DirectorScript.new()
	var fs: FakeStore = FakeStore.new()
	fs.loaded = true
	fs.options = Store.OPTION_DEFAULTS.duplicate(true)
	fs.options.merge({"enabled": true, "frequency": "medium", "debug_force_next": false, "debug_card_id": ""})
	d._store = fs
	d._world_key = "w_test"
	d._world_epoch = 1
	return d

func _seed_two_records(bucket: Dictionary) -> Dictionary:
	var s1: Dictionary = _stamp(5, 600, 10)
	bucket.records.append({"total_mins": s1.total, "hist_len": s1.hist, "day": 5, "card": "motive_favor", "cid": "char_reimu_th06",
		"idle_base": 0, "idle_ticks": [{"total_mins": s1.total + 30, "hist_len": 11}, {"total_mins": s1.total + 60, "hist_len": 12},
		{"total_mins": s1.total + 90, "hist_len": 13}, {"total_mins": s1.total + 120, "hist_len": 14}, {"total_mins": s1.total + 150, "hist_len": 15}],
		"card_until": s1.total + 120, "char_until": s1.total + 180, "opened": {"total_mins": s1.total, "hist_len": 11},
		"left": {"total_mins": s1.total + 25, "hist_len": 11}})
	Store._rebuild(bucket)
	var before: Dictionary = {
		"today": Store.today(bucket, 5),
		"idle": Store.idle_count(bucket, 5, s1.total + 200, "medium"),
		"char_until": bucket.char_until.duplicate(true),
		"card_until": bucket.card_until.duplicate(true),
		"recent_cast": bucket.recent_cast.duplicate(),
		"next": int(bucket.next_eligible_total_mins),
	}
	var s2: Dictionary = _stamp(5, 800, 20)
	bucket.visitors["char_marisa_th06"] = {"sig": "x"}
	bucket.records.append({"total_mins": s2.total, "hist_len": s2.hist, "day": 5, "card": "marisa_borrow_item", "cid": "char_marisa_th06",
		"idle_base": 0, "idle_ticks": [], "card_until": s2.total + 720, "presence": {"sig": "x"}, "pending": true,
		"presence_sources": {"sm": "x"}, "budget": 4, "char_until": s2.total + Rules.CHAR_COOLDOWN})
	Store._rebuild(bucket)
	return before

func _ledger(bucket: Dictionary) -> Dictionary:
	return {
		"today": Store.today(bucket, 5),
		"idle": Store.idle_count(bucket, 5, 5 * 1440 + 800, "medium"),
		"char_until": bucket.char_until.duplicate(true),
		"card_until": bucket.card_until.duplicate(true),
		"recent_cast": bucket.recent_cast.duplicate(),
		"next": int(bucket.next_eligible_total_mins),
	}

func _all_log_lines() -> Array[String]:
	var text: String = FileAccess.get_file_as_string(filename("debug.log"))
	var out: Array[String] = []
	for line: String in text.split("\n", false):
		var t: String = line.strip_edges()
		if not t.is_empty():
			out.append(t)
	return out

func _current_idle() -> int:
	var store: Variant = director.get("_store")
	var wkey: String = str(director.get("_world_key"))
	var bucket: Dictionary = store.slot(wkey)
	var total_mins: int = int(world.day) * 1440 + int(world.time_mins)
	var freq: String = str(store.options.get("frequency", "medium"))
	return Store.idle_count(bucket, int(world.day), total_mins, freq)

# ---------------------------------------------------------------------------
# 3. P0-2 方案 C：幽灵记账撤销
# ---------------------------------------------------------------------------
func test_void_pending_restores_ledger() -> void:
	var store: FakeStore = FakeStore.new()
	var bucket: Dictionary = store.slot("w")
	var before: Dictionary = _seed_two_records(bucket)
	var mid: Dictionary = _ledger(bucket)
	_ok("拉人后账本确实变化（今日 +1、空闲归零、魔理沙进冷却与连庄）", mid.today == before.today + 1 and mid.idle == 0
		and mid.char_until.has("char_marisa_th06") and mid.recent_cast.has("char_marisa_th06"))
	_ok("pending_unseen 识别未送达", Store.pending_unseen(bucket, "char_marisa_th06"))
	var voided: bool = store.void_pending(bucket, "char_marisa_th06")
	var after: Dictionary = _ledger(bucket)
	_ok("void_pending 返回 true 并标记 dirty", voided and store.dirty)
	_ok("撤销后 today 复原", after.today == before.today)
	_ok("撤销后 idle_count 复原（回到上一条记录的 idle_base + ticks）", after.idle == before.idle)
	_ok("撤销后 char_until 复原", after.char_until == before.char_until)
	_ok("撤销后 card_until 复原", after.card_until == before.card_until)
	_ok("撤销后 recent_cast 复原", after.recent_cast == before.recent_cast)
	_ok("撤销后 next_eligible 复原", after.next == before.next)
	_ok("撤销后 visitors 擦除", not bucket.visitors.has("char_marisa_th06"))
	_ok("同一人再次 void 返回 false", not store.void_pending(bucket, "char_marisa_th06"))
	group("P0-2 void_pending 账本复原")

func test_void_pending_keeps_presented() -> void:
	var store: FakeStore = FakeStore.new()
	var bucket: Dictionary = store.slot("w")
	_seed_two_records(bucket)
	bucket.records.back().erase("pending")
	bucket.records.back().opened = {"total_mins": 5 * 1440 + 800, "hist_len": 21}
	var n: int = bucket.records.size()
	_ok("已送达（opened）的记录不撤销", not store.void_pending(bucket, "char_marisa_th06") and bucket.records.size() == n)
	_ok("已离场记录不撤销", not store.void_pending(bucket, "char_reimu_th06"))
	_ok("无记录的人返回 false", not store.void_pending(bucket, "char_nobody"))
	group("P0-2 void_pending 保护已送达与已离场")

func test_release_voids_unseen_but_button_keeps() -> void:
	for why: String in ["move", "pb_dropped", "schedule_ended", "load"]:
		var d: Node = _director()
		var bucket: Dictionary = d._store.slot(d._world_key)
		var before: Dictionary = _seed_two_records(bucket)
		d._director_visitors = bucket.visitors
		d._pending_pick = {"cid": "char_marisa_th06", "card": {"id": "marisa_borrow_item"}}
		d._release("char_marisa_th06", why, _stamp(5, 830, 21), false)
		var after: Dictionary = _ledger(bucket)
		_ok("_release(%s) 撤销未出场记录并复原账本" % why, after == before and d._pending_pick.is_empty())
		_ok("_release(%s) 日志带 voided" % why, d._store.lines.back().ends_with("voided"))
		d.free()
	var d2: Node = _director()
	var b2: Dictionary = d2._store.slot(d2._world_key)
	var before2: Dictionary = _seed_two_records(b2)
	d2._director_visitors = b2.visitors
	d2._release("char_marisa_th06", "button", _stamp(5, 830, 21), false)
	_ok("紧急清场保持旧逻辑：记录保留并写 left，today 不回滚", b2.records.back().has("left") and Store.today(b2, 5) == before2.today + 1)
	d2.free()
	group("P0-2 _release 撤销与紧急清场区分")

# ---------------------------------------------------------------------------
# 1. P0-1 方案 A：R7 moved / R6 crowded 推进空闲；红线与访客在场不推进
# ---------------------------------------------------------------------------
func test_blocked_turns_tick_idle() -> void:
	var d: Node = _director()
	var bucket: Dictionary = d._store.slot(d._world_key)
	var s: Dictionary = _stamp(5, 600, 30)
	s.created = true
	var i0: int = Store.idle_count(bucket, 5, s.total, "medium")
	_ok("_tick_blocked 在无访客时推进 1 回合", d._tick_blocked(s) and Store.idle_count(bucket, 5, s.total, "medium") == i0 + 1)
	d._turn_had_visit = true
	var i1: int = Store.idle_count(bucket, 5, s.total, "medium")
	_ok("本回合带过访客：不推进", d._tick_blocked(s) and Store.idle_count(bucket, 5, s.total, "medium") == i1)
	d._turn_had_visit = false
	d._director_visitors = {"char_x": {}}
	_ok("访客在场：不推进", d._tick_blocked(s) and Store.idle_count(bucket, 5, s.total, "medium") == i1)
	d.free()

	# [集成 a] current_node 改变 + arrival_draw=false -> skip R7 moved 且 idle +1
	fresh()
	config({"arrival_draw": false, "frequency": "medium", "debug_force_next": false})
	await mount()
	var ia0: int = _current_idle()
	pb()
	world.current_node = "hakurei_shrine"
	gs()
	_ok("[集成 a] R7 moved (arrival_draw=false) 记 skip R7 moved 且 idle +1",
		last_log_line().contains("skip R7 moved") and _current_idle() == ia0 + 1)

	# [集成 b] 公共区 5 名其他 NPC -> skip R6 crowded 且 idle +1
	fresh()
	config({"frequency": "medium", "debug_force_next": false})
	await mount()
	world.active_portraits = {"n1": 1, "n2": 1, "n3": 1, "n4": 1, "n5": 1}
	var ib0: int = _current_idle()
	turn()
	_ok("[集成 b] R6 crowded 记 skip R6 crowded 且 idle +1",
		last_log_line().contains("skip R6 crowded") and _current_idle() == ib0 + 1)

	# [集成 c] 红线 R2/R3/R4/R5 (allow_intimacy_visitor=false) -> idle 不变
	var redlines: Array[Dictionary] = [
		{"tag": "R2 refusal", "ai": {"narrative": "抱歉，我无法生成这段内容。"}},
		{"tag": "R3 danmaku", "ai": {"narrative": "弹幕展开。", "trigger_danmaku": {}}},
		{"tag": "R4 ending", "ai": {"narrative": "终幕。", "ending_and_special_triggers": {"is_game_over": true}}},
		{"tag": "R5 intimacy", "ai": {"narrative": "亲密时刻。", "family_updates": {"reproductive_intimacy": true}}},
	]
	for item: Dictionary in redlines:
		fresh()
		config({"frequency": "medium", "allow_intimacy_visitor": false, "debug_force_next": false})
		await mount()
		var ic0: int = _current_idle()
		pb()
		gs(item.ai)
		_ok("[集成 c] %s 红线不推进 idle" % item.tag, _current_idle() == ic0)

	# [集成 d] 读档(hist回退) -> skip R7 reload 不推进; 换世界 -> R7 load_or_switch 不推进; 旧回合 -> R7 stale_world 不推进
	fresh()
	config({"frequency": "medium", "debug_force_next": false})
	await mount()
	var id_base: int = _current_idle()
	world.recent_history.append("t1")
	world.recent_history.append("t2")
	turn()
	world.recent_history.resize(1)
	turn()
	var d1_log: String = "\n".join(_all_log_lines())
	_ok("[集成 d1] 读档 hist 回退记 skip R7 reload 且不额外推进 idle",
		d1_log.contains("skip R7 reload") and _current_idle() == id_base)

	fresh()
	config({"frequency": "medium", "debug_force_next": false})
	await mount()
	var sw_base: int = _current_idle()
	turn()
	world.player_name = "测试乙"
	world.character_bio = "合成世界乙"
	turn()
	var id_sw: int = _current_idle()
	var d2_log: String = "\n".join(_all_log_lines())
	_ok("[集成 d2] 换世界记 R7 load_or_switch 且新世界不额外推进 idle",
		d2_log.contains("R7 load_or_switch") and id_sw == sw_base)

	fresh()
	config({"frequency": "medium", "debug_force_next": false})
	await mount()
	pb()
	director.set("_world_epoch", int(director.get("_world_epoch")) + 1)
	var id_st0: int = _current_idle()
	gs()
	_ok("[集成 d3] 旧回合 epoch 不匹配记 R7 stale_world 且 idle 不变",
		last_log_line().contains("R7 stale_world") and _current_idle() == id_st0)

	group("P0-1 方案 A：受阻回合空闲推进（单元+集成）")

# ---------------------------------------------------------------------------
# 2. P0-1 方案 B：arrival_draw 开 / 关
# ---------------------------------------------------------------------------
func test_arrival_draw_switch() -> void:
	var d: Node = _director()
	d._turn_origin = {"location": "human_village", "spot": "主区域"}
	var s: Dictionary = {"location": "hakurei_shrine", "spot": "主区域"}
	_ok("arrival_draw=true 且已落到新地点 → 允许抽签", d._arrival_draw_ok(s, {}))
	_ok("同节点换子地点也算到达", d._arrival_draw_ok({"location": "human_village", "spot": "村中汤屋·大众浴池"}, {}))
	_ok("移动尚未落到 GameState（地点没变）→ 不抽，走方案 A", not d._arrival_draw_ok({"location": "human_village", "spot": "主区域"}, {}))
	_ok("force_move_to 剧情强制带走 → 不抽", not d._arrival_draw_ok(s, {"force_move_to": "hakurei_shrine"}))
	d._store.options.arrival_draw = false
	_ok("arrival_draw=false → 回退旧行为", not d._arrival_draw_ok(s, {}))
	d._store.options.arrival_draw = true
	d._turn_origin = {}
	_ok("无本回合基线（首回合 / 读档后）→ 不抽", not d._arrival_draw_ok(s, {}))
	d.free()

	# [集成 1] arrival_draw=true：无访客移动落到新地点，同回合直接抽签（非 skip R7 moved）
	fresh()
	config({"arrival_draw": true, "debug_force_next": true, "debug_card_id": VISIT, "frequency": "medium"})
	await mount()
	pb()
	world.current_node = "hakurei_shrine"
	gs()
	_ok("[集成] arrival_draw=true 移动落新地同回合直接抽签触发（非 skip R7 moved）",
		last_log_line().contains("trigger " + VISIT) and not last_log_line().contains("skip R7 moved"))

	# [集成 2] arrival_draw=true：带着已送达访客移动，旧地点访客清场，本回合仍为 visitor_departed（不连续撞车）
	fresh()
	config({"arrival_draw": true, "debug_force_next": true, "debug_card_id": VISIT, "frequency": "medium"})
	await mount()
	turn()
	pb()
	# 此时访客已送达（opened）；移动换图
	world.current_node = "hakurei_shrine"
	world.time_mins += 30
	gs()
	pb()
	world.time_mins += 30
	gs()
	var dep_logs: String = "\n".join(_all_log_lines())
	_ok("[集成] 带着访客移动清场后该回合记 visitor_departed 且含 cleanup move",
		dep_logs.contains("cleanup move") and dep_logs.contains("visitor_departed"))

	# [集成 3] arrival_draw=false：同场景日志 skip R7 moved 且 idle +1
	fresh()
	config({"arrival_draw": false, "debug_force_next": true, "debug_card_id": VISIT, "frequency": "medium"})
	await mount()
	var i_off: int = _current_idle()
	pb()
	world.current_node = "hakurei_shrine"
	gs()
	_ok("[集成] arrival_draw=false 移动回合记 skip R7 moved 且 idle +1",
		last_log_line().contains("skip R7 moved") and _current_idle() == i_off + 1)

	group("P0-1 方案 B：arrival_draw 双态（单元+集成）")

# ---------------------------------------------------------------------------
# 5. P1-2：拥挤剔除主角与同行 + 总立绘硬上限 6
# ---------------------------------------------------------------------------
func test_crowd_excludes_played_and_companions() -> void:
	var d: Node = _director()
	var s: Dictionary = {"scene_type": "public", "played": "char_me", "companions": ["char_c1", "char_c2"],
		"portraits": {"char_me": true, "char_c1": true, "char_c2": true, "n1": true, "n2": true}}
	_ok("只数其他 NPC：2 人", DirectorScript._crowd_count(s) == 2)
	_ok("公共区 5 档：主角 + 2 同行 + 2 NPC 不拥挤", not d._crowded(s, false))
	s.portraits["n3"] = true
	_ok("总立绘 6 张硬上限 → 拥挤", d._crowded(s, false))
	var priv: Dictionary = {"scene_type": "other_private", "played": "char_me", "companions": ["char_c1"],
		"portraits": {"char_me": true, "char_c1": true, "n1": true, "n2": true}}
	_ok("私密 3 档：2 名其他 NPC 不拥挤", not d._crowded(priv, false))
	priv.portraits["n3"] = true
	_ok("私密 3 档：3 名其他 NPC 拥挤", d._crowded(priv, false))
	_ok("亲密回合按私密档", d._crowded({"scene_type": "public", "played": "", "companions": [],
		"portraits": {"a": true, "b": true, "c": true}}, true))
	d._store.options.crowd_limit_total = 4
	_ok("crowd_limit_total 可配置", d._crowded({"scene_type": "public", "played": "char_me", "companions": ["c1", "c2", "c3"],
		"portraits": {"char_me": true, "c1": true, "c2": true, "c3": true}}, false))
	d.free()
	group("P1-2 拥挤剔除主角与同行 + 总上限 6")

# ---------------------------------------------------------------------------
# 4. P1-1：三档外门系数（与 card_tester.py GATE_MULT 对拍）
# ---------------------------------------------------------------------------
func test_gate_mult_tiers() -> void:
	var lo: float = Rules.gate_mult("low")
	var md: float = Rules.gate_mult("medium")
	var hi: float = Rules.gate_mult("high")
	_ok("low < medium < high", lo < md and md < hi)
	_ok("medium = 1.0（校准锚点）", is_equal_approx(md, 1.0))
	_ok("未知档位按 1.0", is_equal_approx(Rules.gate_mult("bogus"), 1.0) and is_equal_approx(Rules.gate_mult(""), 1.0))
	_ok("p_roll = (1-idle_share)×quiet×gate", absf(Rules.roll_chance(0.67, 1.0, hi) - 0.33 * hi) < 1e-6)
	_ok("p_roll 钳到 1", is_equal_approx(Rules.roll_chance(0.0, 1.0, 5.0), 1.0))
	_ok("旧调用方（不传 gate）结果不变", absf(Rules.roll_chance(0.67, 0.5) - 0.165) < 1e-6)
	group("P1-1 三档外门系数 gate_mult")

# ---------------------------------------------------------------------------
# 6. P1-3：presented 日志（集成）
# ---------------------------------------------------------------------------
func test_presented_log_line() -> void:
	# 1) + 2) 触发 VISIT 后下回合 PB 正常送达 -> 仅 1 行 presented VISIT CID
	fresh()
	force(VISIT)
	await mount()
	turn()
	var l1: String = last_log_line()
	_ok("[集成 1] GS 后日志末行含 trigger " + VISIT, l1.contains("trigger " + VISIT))
	pb()
	var lines1: Array[String] = _all_log_lines()
	var pres1: int = 0
	for l: String in lines1:
		if l.ends_with("presented %s %s" % [VISIT, CID]):
			pres1 += 1
		_ok("[集成 5] 日志不含角色显示名或地点原文", not ("射命丸文" in l) and not ("魔理沙" in l) and not ("人间之里" in l))
	_ok("[集成 2] 正常送达后出现且只出现一行 presented %s %s" % [VISIT, CID], pres1 == 1)

	# 3) GS 抽中后玩家移动 -> PB 日志出现 cleanup move voided 且无 presented
	fresh()
	force(VISIT)
	await mount()
	turn()
	world.current_node = "hakurei_shrine"
	pb()
	var lines3: Array[String] = _all_log_lines()
	var has_voided: bool = false
	var has_pres3: bool = false
	for l: String in lines3:
		if l.contains("cleanup move voided"):
			has_voided = true
		if l.contains("presented "):
			has_pres3 = true
	_ok("[集成 3] 抽中后移动记 cleanup move voided 且无 presented", has_voided and not has_pres3)

	# 4) 场外动静签（cid 为空）送达 -> presented SOUND -
	fresh()
	force(SOUND)
	await mount()
	turn()
	pb()
	var lines4: Array[String] = _all_log_lines()
	var has_sound_pres: bool = false
	for l: String in lines4:
		if l.ends_with("presented %s -" % SOUND):
			has_sound_pres = true
	_ok("[集成 4] 场外动静签送达记 presented %s -" % SOUND, has_sound_pres)
	group("P1-3 presented 送达日志（集成）")

# ---------------------------------------------------------------------------
# 7. P1-4：面板原因后缀（不改控件，只改「下次」文案）
# ---------------------------------------------------------------------------
func test_ui_skip_suffix() -> void:
	_ok("赶路中", "余 3 回合" + DirectorUI._skip_suffix("余 3 回合", "R7 moved") == "余 3 回合（赶路中）")
	_ok("人多稍候", DirectorUI._skip_suffix("就绪", "R6 crowded") == "（人多稍候）")
	_ok("赴约保护中", DirectorUI._skip_suffix("就绪", "M1 player_date_window") == "（赴约保护中）")
	_ok("敏感场景", DirectorUI._skip_suffix("就绪", "R5 reproductive_intimacy") == "（敏感场景）"
		and DirectorUI._skip_suffix("就绪", "R3 danmaku") == "（敏感场景）")
	_ok("访客在场 / 已暂停 / 今日已满 / -- 不加后缀", DirectorUI._skip_suffix("访客在场", "R7 moved") == ""
		and DirectorUI._skip_suffix("已暂停", "R6 crowded") == "" and DirectorUI._skip_suffix("今日已满", "R6 crowded") == ""
		and DirectorUI._skip_suffix("--", "R7 moved") == "")
	_ok("空原因 / 冷却 / R2 / 未知原因 不加后缀（旧字符串逐字不变）", DirectorUI._skip_suffix("就绪", "") == ""
		and DirectorUI._skip_suffix("余 2 回合", "cooldown") == "" and DirectorUI._skip_suffix("就绪", "R2 refusal") == ""
		and DirectorUI._skip_suffix("就绪", "visitor_present") == "")
	# [集成] get_ui_snapshot() 含 last_skip 键；GS 写入 skip R7 moved 后快照 last_skip == "R7 moved"
	fresh()
	config({"arrival_draw": false, "frequency": "medium"})
	await mount()
	pb()
	world.current_node = "hakurei_shrine"
	gs()
	var snap: Dictionary = director.call("get_ui_snapshot")
	_ok("[集成] get_ui_snapshot 含 last_skip 且等于 R7 moved", snap.has("last_skip") and str(snap.get("last_skip", "")) == "R7 moved")
	group("P1-4 面板原因后缀（单元+集成）")

# ---------------------------------------------------------------------------
# 8. P2：饮食标签自然化 + 初始化日志拆分
# ---------------------------------------------------------------------------
func _h_card_characters() -> Dictionary:
	return {"char_suika_th075": {"name": "伊吹萃香", "tags": []}, "char_mystia_th08": {"name": "米斯蒂娅·萝蕾拉", "tags": []},
		"char_reimu_th06": {"name": "博丽灵梦", "tags": []}}

func test_taste_natural_phrases() -> void:
	_ok("高酒精 → 烈酒", TasteBridge.natural_phrase("高酒精", true) == "烈酒")
	_ok("下酒 → 下酒小菜", TasteBridge.natural_phrase("下酒", false) == "下酒小菜")
	for tag: String in ["适合拍照", "力量涌现", "饱腹", "大份", "招牌", "实惠", "流行喜爱", "猎奇", "毒"]:
		_ok("机制标签不出引子：" + tag, TasteBridge.natural_phrase(tag, false).is_empty())
	for tag: String in ["直饮", "古典", "现代"]:
		_ok("酒水机制标签不出引子：" + tag, TasteBridge.natural_phrase(tag, true).is_empty())
	var tb: TasteBridge = TasteBridge.new()
	var logs: Array[String] = []
	tb.refresh(_h_card_characters(), {"characters": {}}, func(line: String) -> void: logs.append(line))
	_ok("初始化只写 1 行日志", logs.size() == 1)
	_ok("日志含拆分字段且三项之和 = skipped", logs[0].contains("skipped_not_in_roster=") and logs[0].contains("skipped_unmatched=")
		and logs[0].contains("skipped_invalid=") and tb.external_skipped == tb.external_skipped_not_in_roster + tb.external_skipped_unmatched + tb.external_skipped_invalid)
	_ok("日志仍以 taste_bridge mode= 开头（Phase3Probe 兼容）", logs[0].begins_with("taste_bridge mode="))
	for cid: String in ["char_suika_th075", "char_mystia_th08", "char_reimu_th06"]:
		for slot: String in ["morning", "noon", "evening", "night"]:
			var t: Dictionary = tb.pick_social_treat(cid, slot, "盛夏")
			if t.is_empty():
				continue
			_ok("%s/%s 引子是自然短语" % [cid, slot], not str(t.get("phrase", "")).is_empty()
				and str(t.phrase) == TasteBridge.natural_phrase(str(t.tag), t.kind == "drink"))
	# [集成] _taste_hook 生成自然短语且 <= 70 字
	fresh()
	await mount()
	cards.characters["char_suika_th075"] = {"name": "伊吹萃香", "tags": []}
	var d_tb: Variant = director.get("_taste")
	d_tb.refresh(cards.characters, {"characters": {}}, func(_m: String) -> void: pass)
	var t_cfg: Dictionary = director.call("_taste_cfg")
	var t_cid_card: String = str((t_cfg.get("card_ids", ["motive_gift"]) as Array)[0])
	var hook: String = str(director.call("_taste_hook",
		{"day": 1, "time_slot": "evening"},
		{"cid": "char_suika_th075", "name": "伊吹萃香", "negative": false, "card": {"id": t_cid_card}}))
	_ok("[集成] _taste_hook 产出自然短语且 <= 70 字：" + hook,
		not hook.is_empty() and hook.length() <= 70 and ("偏爱" in hook) and not ("高酒精" in hook))
	group("P2 饮食标签自然化与日志拆分（单元+集成）")

# ---------------------------------------------------------------------------
# 配置单一真相源
# ---------------------------------------------------------------------------
## v1.2.1：对话条数按地点各自计数；换地点后变短不能把「时间更早」的记录当作未来裁掉。
func test_trim_keeps_earlier_stamp_with_longer_hist() -> void:
	var store: FakeStore = FakeStore.new()
	var bucket: Dictionary = {"records": [], "opening_ticks": {"4": [
		{"total_mins": 7000.0, "hist_len": 8.0},
		{"total_mins": 7100.0, "hist_len": 9.0},
		{"total_mins": 7100.0, "hist_len": 1.0},
		{"total_mins": 7200.0, "hist_len": 0.0}]}}
	store.trim(bucket, 7100, 1)
	var kept: Array = bucket.opening_ticks.get("4", [])
	_ok("v1.2.1 时间更早但 hist_len 更大的记录不被误裁", kept.size() == 2 and kept[0].hist_len == 8.0)
	_ok("v1.2.1 同一分钟内 hist_len 更大仍视为回档裁掉", kept.size() == 2 and kept[1].hist_len == 1.0)
	_ok("v1.2.1 时间更晚的记录照常裁掉", not kept.any(func(t: Dictionary) -> bool: return t.total_mins > 7100.0))

## v1.2.1：缺绘卷总线（版本不符 / 根节点缺失）时必须安静退出，不挂 UI、不注册钩子。
func test_missing_framework_silent_exit() -> void:
	# 前面的集成用例会留下 2.0 总线；先清场，保证 /root/ModManagerUI 只可能是本用例新加的。
	if is_instance_valid(director):
		director.free()
	if is_instance_valid(bus):
		bus.free()
	var bus19: Host.Bus = Host.Bus.new()
	bus19.name = "ModManagerUI"
	bus19.version = "1.9"
	root.add_child(bus19)
	var d: Node = _director()
	var fs: FakeStore = d.get("_store")
	root.add_child(d)
	await process_frame
	await process_frame
	await process_frame
	_ok("v1.2.1 总线版本不符：_mm 不接", d.get("_mm") == null)
	_ok("v1.2.1 总线版本不符：不挂 UI", d.get("_ui") == null)
	_ok("v1.2.1 总线版本不符：记录 bus_missing reason=bad_bus_version", fs.lines.has("bus_missing reason=bad_bus_version"))
	_ok("v1.2.1 总线版本不符：不注册钩子", bus19.hooks.is_empty())
	d.free()
	bus19.free()

	var d2: Node = _director()
	var fs2: FakeStore = d2.get("_store")
	root.add_child(d2)
	await process_frame
	await process_frame
	await process_frame
	_ok("v1.2.1 缺总线：_mm 为空", d2.get("_mm") == null)
	_ok("v1.2.1 缺总线：不挂 UI", d2.get("_ui") == null)
	_ok("v1.2.1 缺总线：记录 bus_missing reason=missing_root", fs2.lines.has("bus_missing reason=missing_root"))
	_ok("v1.2.1 缺总线：不挂 GensokyoDirectorCard", root.get_node_or_null("GensokyoDirectorCard") == null)
	d2.free()
	group("v1.2.1 缺绘卷总线静默停用（无头单测）")

func test_option_defaults_new_keys() -> void:
	_ok("arrival_draw 默认 true", Store.OPTION_DEFAULTS.get("arrival_draw") == true)
	_ok("crowd_limit_total 默认 6 且有范围", int(Store.OPTION_DEFAULTS.get("crowd_limit_total", 0)) == 6 and Store.INT_RANGES.has("crowd_limit_total"))
	# [集成] 配置文件手写 "arrival_draw": "yes" / "crowd_limit_total": 99 -> 逐键回退到默认，且不回写玩家文件
	fresh()
	var raw_cfg: String = JSON.stringify({"arrival_draw": "yes", "crowd_limit_total": 99, "frequency": "medium"})
	put_file(filename("config.json"), raw_cfg)
	await mount()
	var opts: Dictionary = director.get("_store").options
	var after_raw: String = FileAccess.get_file_as_string(filename("config.json"))
	_ok("[集成] 非法 arrival_draw/crowd_limit_total 逐键回退到默认且不回写玩家文件",
		opts.get("arrival_draw") == true and int(opts.get("crowd_limit_total", 0)) == 6 and after_raw == raw_cfg)
	group("配置单一真相源（单元+集成）")

func _run() -> void:
	OS.add_logger(diagnostics)
	suite_dir = "res://build/phase3/v1_2_ux-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(640, 480)
	var main: Control = Control.new()
	root.add_child(main)
	current_scene = main
	right = VBoxContainer.new()
	right.name = "RightPanel"
	right.size = Vector2(240, 400)
	main.add_child(right)
	test_void_pending_restores_ledger()
	test_void_pending_keeps_presented()
	test_release_voids_unseen_but_button_keeps()
	await test_blocked_turns_tick_idle()
	await test_arrival_draw_switch()
	test_crowd_excludes_played_and_companions()
	test_gate_mult_tiers()
	test_trim_keeps_earlier_stamp_with_longer_hist()
	await test_missing_framework_silent_exit()
	await test_presented_log_line()
	await test_ui_skip_suffix()
	await test_taste_natural_phrases()
	await test_option_defaults_new_keys()
	check(diagnostics.errors == 0, "测试运行期间无引擎或脚本错误")
	OS.remove_logger(diagnostics)
	print("v1.2 UX Fix: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)
