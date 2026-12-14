extends "res://tests/phase1.gd"
## 复用 Phase 1 的真实总线回调、隔离目录和错误计数器；不运行或改写其断言。
const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Adapter = preload("res://mods/gensokyo_director/world.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const Notes = preload("res://mods/gensokyo_director/notes.gd")
const MATE := "char_guest"

func _run() -> void:
	OS.add_logger(diagnostics)
	var v := Engine.get_version_info()
	check([v.major, v.minor, v.patch] == [4, 7, 2] and v.status == "stable", "官方基线版本")
	suite_dir = "res://build/phase2/unit-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	curve_and_hooks()
	pool_math()
	gates_and_randomness()
	schema_and_notes()
	await external_files()
	await farewell()
	await history_and_legacy()
	check(seen_groups == 7, "每组均执行到末尾")
	check(diagnostics.errors == 0, "运行期无脚本或引擎错误")
	OS.remove_logger(diagnostics)
	print("Phase 2: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)

func person(full: String, known: bool = false) -> Dictionary:
	return {"name": full, "known": known, "memos": 0, "deep": 0, "affection": 0, "tags": [], "trait_mult": 1.0}

func snapshot() -> Dictionary:
	return {"key": "fixture", "day": 1, "mins": 100, "total": 1540, "hist": 4, "location": "bridge", "played": "",
		"companions": [], "portraits": {}, "reserved": {}, "can_arrive": true, "departed": [], "hooks": [],
		"time_slot": "morning",
		"people": {"a": person("熟客甲", true), "b": person("访客乙"), "c": person("访客丙")}}

func empty_index() -> Dictionary:
	return {"card_until": {}, "char_until": {}, "recent_cast": []}

func card(id: String, extra: Dictionary = {}) -> Dictionary:
	return {"id": id, "director_note": "{char_name}捎来一封回信。"}.merged(extra, true)

func pack(rows: Array, defaults: Dictionary = {}) -> Dictionary:
	return Content.events({"cards": rows, "defaults": defaults})

func close_to(x: float, y: float, label: String) -> void:
	check(is_equal_approx(x, y), label)

func curve_and_hooks() -> void:
	for pair: Array in [[-3, 0.0], [0, 0.0], [1, 1.0/6], [5, 0.5], [14, 14.0/19.0]]:
		close_to(Rules.familiarity(pair[0]), pair[1], "双曲线 x=%d" % pair[0])
	close_to(Rules.familiarity(8, 8), 0.5, "半饱和点可配置")
	check(Rules.tone(false, 50, 3, 1) == "生面孔" and Rules.tone(true, 0, 0, 0) == "一面之缘", "见面字段优先")
	check(Rules.tone(true, -14, 0, 0) == "熟人" and Rules.tone(true, 0, 0, 1) == "熟人", "负好感与深度事件措辞")
	var people := {"char_aya": person("射命丸文"), "char_yukari": person("紫"), "char_ran": person("蓝")}
	for bad: Variant in [null, {}, "射命丸文", [], [null, 4]]:
		check(Rules.hook_bonuses(bad, people).is_empty(), "无效备忘安全返回零")
	var old := ["射命丸文来取信"]
	for i: int in 16:
		old.append("远处有紫蓝色的云。")
	check(Rules.hook_bonuses(old, people).is_empty(), "只取尾十六项，裸单字不算")
	check(Rules.hook_bonuses(["约(char_yukari)取信", "明天找CHAR_YUKARI。", "char_yukari2与xchar_ran还有char_aya_next"], people) == {"char_yukari": 8}, "原生 ID 双侧边界")
	check(Rules.hook_bonuses(["射命丸文往桥头去", " 射命丸文往桥头去 ", "[x] 射命丸文另送一封"], people) == {"char_aya": 4}, "有效条目去重，过滤完成标记")
	check(Rules.hook_bonuses(["射命丸文往桥头去", "【已完成】射命丸文往桥头去"], people).is_empty(), "已关闭副本覆盖同一待办")
	check(Rules.hook_bonuses(["射命丸文与char_ran一起送信", "等待射命丸文。明早等char_ran！"], people) == {"char_aya": 4, "char_ran": 4}, "同句多人跳过，分句唯一可归属")
	check(Rules.hook_bonuses(["射命丸文甲", "射命丸文乙", "射命丸文丙"], people) == {"char_aya": 8}, "三条封顶八分")
	people.char_other = person("射命丸文")
	check(Rules.hook_bonuses(["射命丸文前来"], people).is_empty(), "同名全名歧义不加分")
	people.char_missing = person("char_missing")
	check(Rules.hook_bonuses(["等char_missing_2取信"], people).is_empty(), "无显示名时 ID 不能退化为裸子串")
	for turns: int in range(3):
		check(Rules.leave_probability(turns, 1.0) == 0, "前两轮保护优先于除零")
	for tiny: float in [-1.0, 0.0, 2.0]:
		check(Rules.leave_probability(3, tiny) == 1.0, "短预算保护期后必告辞")
	close_to(Rules.leave_probability(4, 6), 0.5, "线性中点")
	close_to(Rules.leave_probability(9, 8), 1.0, "到期必告辞")
	close_to(Rules.stay_budget(5, 1.5, "熟人"), 8, "留场封顶")
	close_to(Rules.stay_budget(1, 0.7, "生面孔"), 2, "留场保底")
	close_to(Rules.stay_budget(5, 0.7, "熟人"), 4.55, "三项相乘保留小数")
	group("连续熟悉度、句内唯一约定、三档措辞与线性保护区")

func pool_math() -> void:
	var s := snapshot()
	var b := empty_index()
	var evt := pack([card("v")])
	# 非开局的固定底噪测试：11 位同伴已相识但不能进池，与原来的三张有效签完全相同。
	for i: int in 11:
		var cid := "companion_%d" % i
		s.people[cid] = person(cid, true)
		s.companions.append(cid)
	s.people.c.affection = 100
	var orig := s.duplicate(true)
	var pool := Rules.build_pool(s, b, evt)
	check(s == orig and b == empty_index(), "纯函数不改输入")
	check(pool.rows.size() == 3, "无隐藏门槛，所有卡人组合位于同池")
	close_to(pool.strangers * pool.scale, 40.0 * 0.30, "少量熟人时用固定底噪作为封顶参照下限")
	close_to(pool.rows[2].weight / pool.rows[1].weight, 1.5, "封顶保留个体比例")
	close_to(pool.p_roll, 0.33, "样卡公共区外门：1 − idle_share")
	close_to(pool.total - pool.active, 40.0, "入池后空签是固定权重，不是固定比例")
	# 让熟人总权超过底噪，且新人足够多，才能检出 cap > 1 被错误钳位。
	s.people.a.memos = 50
	evt.cards[0].base_weight = 200.0
	for i: int in 8:
		s.people["extra_%d" % i] = person("远客")
	evt.pool.stranger_cap = 1.5
	pool = Rules.build_pool(s, b, evt)
	close_to(pool.strangers * pool.scale, pool.known * 1.5, "上限相对熟人权，不是强制至多一倍")
	s = orig.duplicate(true)
	var tiny := Rules.build_pool(s, b, pack([card("tiny", {"base_weight":1e-100})], {"idle_share":0}))
	check(Rules.draw(tiny, 1, true).has("pick"), "跳过固定空签后，极小正权签之间仍能抽选")
	# 零熟人且不适用公共区破冰时的硬封顶。
	s.scene_type = "home_bedroom"
	s.people.a.known = false
	evt.pool.stranger_cap = 0.0
	pool = Rules.build_pool(s, b, evt)
	check(pool.scale == 0.0 and pool.active == 0.0 and Rules.draw(pool, 1, true).reason == "empty_pool", "零熟人且 cap=0 也不硬塞生面孔")
	s.people.a.known = true
	pool = Rules.build_pool(s, b, evt)
	check(pool.scale == 0.0 and Rules.draw(pool, 1, true).pick.group == "known", "有熟人时允许完全关闭生面孔份额")
	s.scene_type = "public"
	for share: float in [-0.8, 0.0, 1.0, 1.4]:
		evt.pool.idle_share = share
		pool = Rules.build_pool(s, b, evt)
		check(is_finite(pool.total) and pool.floor == 40.0 and pool.p_roll == (1.0 if share <= 0 else 0.0), "越界只钳位外门概率，不改底噪")
		var draw := Rules.draw(pool, 19)
		check((draw.has("pick") or draw.get("reason") == "floor") if share <= 0 else draw.get("reason") == "idle_share", "留白上下边界")
	evt = pack([card("sound", {"type": "offstage"}), card("v")])
	pool = Rules.build_pool(s, b, evt)
	check(pool.rows.size() == 4 and pool.rows[0].cid == "", "场外动静只有一张，不冒充熟人或新人")
	close_to(pool.strangers * pool.scale, 40.0 * 0.3, "中性场外权不抬高生面孔上限")
	var mods := [{"op": "add", "val": 4}, {"op": "factor", "val": 3}]
	close_to(Rules.modified_weight(2, mods, []), 18.0, "add 后 factor")
	mods.reverse()
	close_to(Rules.modified_weight(2, mods, []), 10.0, "factor 后 add")
	check(Rules.modified_weight(-1, [], []) == 0 and Rules.modified_weight(2000, [], []) == 1000, "调权上下钳位")
	check(Rules.modified_weight(1, [{"op":"factor", "val":0}, {"op":"add", "val":9}], []) == 0, "零因子不复活")
	check(Rules.modified_weight(1, [{"op":"add", "val":9, "if_tag":"忙碌"}], []) == 1, "标签修正不命中")
	s.people.a.affection = -14
	s.people.a.memos = 5
	evt = pack([card("v")], {"familiarity_floor": 0.2, "base_weight": 20.0})
	pool = Rules.build_pool(s, b, evt)
	close_to(pool.rows[0].weight, 20 * 0.6 * 0.93, "负好感独立进入权重，不污染 F")
	s.hooks = ["熟客甲到桥边取信"]
	var boosted := Rules.build_pool(s, b, evt)
	close_to(boosted.rows[0].weight - pool.rows[0].weight, 4, "约定只加四分")
	check(boosted.idle > 0 and boosted.rows.size() == 3, "有约也不强触发")
	group("单池总权、等比封顶、独立留白与 CK3 顺序修正")

func gates_and_randomness() -> void:
	var s := snapshot()
	var b := empty_index()
	var evt := pack([card("v")])
	s.played = "a"
	s.companions = ["b"]
	s.portraits = {"c": true}
	check(Rules.build_pool(s, b, evt).rows.is_empty(), "玩家、同行、立绘硬排除")
	s = snapshot()
	s.reserved = {"a": true}
	s.departed = ["b"]
	b.char_until.c = s.total + 1
	check(Rules.build_pool(s, b, evt).rows.is_empty(), "他方覆盖、刚离场、角色冷却硬排除")
	s = snapshot()
	b.card_until.v = s.total + 1
	check(Rules.build_pool(s, b, evt).rows.is_empty(), "卡冷却一分也不能提前")
	b.card_until.v = s.total
	b.char_until.a = s.total
	b.recent_cast = ["a", "b", "a"]
	var r: Dictionary = Rules.build_pool(s, b, evt).rows[0]
	close_to(r.decay, Rules.recovery(s.total, s.total) * pow(0.65, 2), "近十次 k 次乘方")
	check(Rules.recovery(99, 100) == 0 and Rules.recovery(100, 100) > 0 and Rules.recovery(110, 100) > Rules.recovery(100, 100) and Rules.recovery(3000, 100) <= 1, "硬边界放行并平滑恢复")
	b = empty_index()
	evt = pack([card("met", {"when":{"need_met":true}}), card("here", {"when":{"locations":["park"]}}), card("disabled", {"enabled":false})])
	check(Rules.build_pool(s, b, evt).rows.size() == 1 and Rules.build_pool(s, b, evt).rows[0].cid == "a", "仅显式门槛限制角色")
	s.people.b.tags = ["正事"]
	evt = pack([card("tag", {"when":{"any_tags":["正事"], "exclude_tags":["忙碌"]}})])
	check(Rules.build_pool(s, b, evt).rows[0].cid == "b", "标签入围")
	s.people.b.tags.append("忙碌")
	check(Rules.build_pool(s, b, evt).rows.is_empty(), "标签排除优先")
	evt = pack([card("edge", {"salience":10}), card("high", {"salience":20}), card("below", {"salience":9}), card("closed", {"enabled":false,"salience":100})])
	var pool := Rules.build_pool(s, b, evt)
	check(pool.rows.size() == 6 and pool.skipped.get("salience") == 3, "先排除再裁剪，差十保留、十一剔除")
	var native := Rules.seed_for(s)
	check(native == hash("fixture|1|100|4"), "原生种子精确字段顺序")
	var fixed := Rules.draw(pool, native)
	s.hist += 1
	check(Rules.seed_for(s) != native, "零分钟推进用历史长度防撞")
	s.hist -= 1
	check(Rules.draw(pool, Rules.seed_for(s)) == fixed, "读回同一原生时刻重放同签")
	var a := s.people as Dictionary
	s.people = {"c": a.c, "b": a.b, "a": a.a}
	check(Rules.draw(Rules.build_pool(s, b, evt), native) == fixed, "角色字典重排不改签")
	check(Rules.should_leave(s, "a", 4, 6) == Rules.should_leave(s, "a", 4, 6), "告辞子流可重放")
	group("显式门控、绝对冷却、衰减、显著性与原生种子")

func schema_and_notes() -> void:
	var std := Content.events(Content.sample_events())
	check(std.cards.size() >= 4 and std.cards.size() <= 6, "内置示例卡数量")
	var inherited := pack([card("v", {"when":{"ids":[MATE]}})], {"when":{"need_met":true}, "cooldown_mins":777})
	check(inherited.cards[0].cooldown_mins == 777 and inherited.cards[0].when.get("need_met", false), "卡定向不丢 defaults 的其他硬门控")
	for doc: Variant in [null, [], {"defaults":{"cooldown_mins":-1},"cards":[card("v", {"cooldown_mins":2})]}]:
		check(Content.events(doc).is_empty(), "坏文档或坏 defaults 仍拒收整表")
	for bad: Variant in [null, card("v", {"when":{"typo":1}}), card("v", {"weight_modifiers":[{"op":"nope"}]}), card("v", {"cooldown_mins":"5"})]:
		var partial := Content.events({"cards":[bad, card("good")]})
		check(partial.cards.size() == 1 and partial.cards[0].id == "good" and partial.rejected.size() == 1 and partial.rejected[0].index == 0, "坏卡门槛不能放宽，也不能吞掉相邻好卡")
	var dup := Content.events({"cards":[card("v"),card("v")]})
	check(dup.cards.size() == 1 and dup.cards[0].id == "v" and dup.rejected == [{"id":"v","index":1,"reason":"duplicate_id"}], "同一文件不重复计票")
	check(not pack([]).is_empty() and Rules.draw(Rules.build_pool(snapshot(), empty_index(), pack([], {"idle_share":0})), 0).reason == "empty_pool", "通过外门后，显式空卡包不被保底卡取代")
	check(Content.characters({"characters": {MATE:{"trait_stay_mult": 0}}}).get("characters") == {}, "坏倍率拒收")
	var s := snapshot()
	var pick: Dictionary = Rules.build_pool(s, empty_index(), pack([card("v")])).rows[0].duplicate(true)
	for t: String in ["生面孔", "一面之缘", "熟人"]:
		pick.tone = t
		pick.negative = t == "熟人"
		var msg: Dictionary = Notes.compose(BASE, pick, [], {}).payload
		budget(msg, {"生面孔":"初次碰面", "一面之缘":"只打过照面", "熟人":"芥蒂"}[t])
	pick.card.director_note = "\"铃\"".repeat(500)
	pick.card.appointment = true
	var mixed := Notes.compose(BASE, pick, ["另一位访客"], {MATE:"告辞的访客"})
	budget(mixed.payload, "add_memory_hooks")
	check(mixed.offered == [MATE] and note(mixed.payload).contains("刚刚已告辞"), "同一备注容纳来访、告辞与反惯性")
	# 宿主可能尚未建立整个注入字段，键名、数组与转义也占 650 字预算。
	pick.cid = "c".repeat(64)
	pick.name = "名".repeat(28)
	var sparse: Dictionary = Notes.compose({}, pick, ["客".repeat(40)], {MATE:"将告辞的访客"}).payload
	check(JSON.stringify(sparse).length() - JSON.stringify({}).length() <= 650 and "add_memory_hooks" in str(sparse), "空 PB 字段的真实 JSON 增量也须守 650")
	pick.card.director_note = "\u0001".repeat(180)
	budget(Notes.compose(BASE, pick, [], {}).payload, "add_memory_hooks")
	check(Notes.compose({"romance_and_memo_context": null}, {}, [], {MATE:"访客"}).offered.is_empty(), "注入不成功绝不签收退场")
	group("双包结构、继承、坏输入与实际 JSON 提示预算")

func external_files() -> void:
	fresh()
	await mount()
	var store: Store = director.get("_store")
	for file: String in [Content.EVENTS, Content.CHARACTERS]:
		check(FileAccess.file_exists(case_dir.path_join(file)), "缺失时生成可编辑样本")
		put_file(case_dir.path_join(file), "{broken")
	check(store.content(Content.EVENTS).cards.size() == 4 and store.content(Content.CHARACTERS).trait_multipliers["正事"] == 0.7, "两份坏 JSON 独立回退")
	check(FileAccess.get_file_as_string(case_dir.path_join(Content.EVENTS)) == "{broken", "不覆盖玩家待修的坏文件")
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"cards":[card("v", {"when":{"need_met":0}})]}))
	put_file(case_dir.path_join(Content.CHARACTERS), JSON.stringify({"characters":[]}))
	var partial := store.content(Content.EVENTS)
	check(partial.cards.is_empty() and partial.rejected == [{"id":"v","index":0,"reason":"invalid_card"}], "非法单卡只留拒收记录，不启用样卡")
	check(store.content(Content.CHARACTERS).characters.has(CID), "角色表结构非法仍独立回退")
	var log_text := FileAccess.get_file_as_string(filename("debug.log"))
	for code: String in ["events_fallback missing", "characters_fallback missing", "events_fallback invalid", "characters_fallback invalid"]:
		check(code in log_text, code)
	cards.characters[MATE] = {"name":"访客乙 （卡面）", "tags":["爱热闹"]}
	cards.characters["char_unknown"] = {"name":"访客丙"}
	world.first_met_day = {MATE: 0}
	world.affection = {MATE: -14}
	world.char_deep_events = {MATE: 2.0}
	world.char_episodic_memos = {MATE: [1, 2, 3, 4, 5]}
	world.memory_hooks = "非数组"
	var social := Adapter.social(world, cards, store.content(Content.CHARACTERS))
	check(social.people[MATE].known and social.people[MATE].memos == 5 and social.people[MATE].trait_mult == 1.5 and social.people[MATE].name == "访客乙", "原生首见日零、标签、姓名与备忘读入")
	check(social.people.char_unknown.trait_mult == 1 and social.people[MATE].deep > 0, "未知标签兜底；实档数值深度事件不叠加到备忘")
	put_file(case_dir.path_join(Content.CHARACTERS), JSON.stringify({"characters":{MATE:{"trait_stay_mult":1.6}}}))
	var raw := {"cards":[card("delivery", {"director_note":"热改的纸风车", "when":{"ids":[MATE]}})], "defaults":{"cooldown_mins":600}}
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify(raw))
	force("delivery")
	turn()
	check(records().size() == 1 and records()[0].cid == MATE and records()[0].budget == 8 and records()[0].card_until == 2520, "热修双包，下次抽中自定义卡、角色倍率和分钟冷却")
	var msg := pb()
	budget(msg, "热改的纸风车")
	check(note(msg).contains("有芥蒂"), "负好感老熟人说话分寸进入 PB")
	gs()
	raw.cards[0].director_note = "下一次改成纸灯笼"
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify(raw))
	world.time_mins += 600
	force("delivery")
	turn({"narrative":"告辞。", "chat_flow_control":{"departed_chars":[MATE]}})
	check(records().size() == 1, "结算中刚告辞的人不被重抽")
	idle_turns(5)
	turn()
	budget(pb(), "下一次改成纸灯笼")
	log_text = FileAccess.get_file_as_string(filename("debug.log"))
	for field: String in ["pool=", "stranger_scale=", "p_roll=", "floor=40.000", "top3=[delivery/", "F=0.500", "decay=", "relation=known", "scene=public", "skip visitor_departed"]:
		check(field in log_text, "排查日志字段 " + field)
	check(not log_text.contains("访客乙") and not log_text.contains("纸风车"), "日志不落显示名或叙事")
	var recovery_store := Store.new()
	recovery_store.directory = case_dir.path_join("recovery")
	recovery_store.defaults_dir = "res://build/no_defaults"
	var obstacle := recovery_store.directory.path_join(Content.EVENTS + ".tmp")
	check(DirAccess.make_dir_recursive_absolute(obstacle) == OK, "真实文件写入障碍")
	check(recovery_store.content(Content.EVENTS).cards.size() == 4, "样本不可写仍可使用保底")
	check(DirAccess.rename_absolute(obstacle, recovery_store.directory.path_join("obstacle")) == OK, "恢复该隔离目录")
	check(recovery_store.content(Content.EVENTS).cards.size() == 4 and FileAccess.file_exists(recovery_store.directory.path_join(Content.EVENTS)), "写入恢复后自动生成可编辑样本")
	group("外置双包自愈与热改、原生宿主读取、负好感提示和排查日志")

func short_visit() -> void:
	fresh()
	cards.characters[MATE] = {"name":"访客乙"}
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"cards":[card("short_visit", {"base_turns":1, "when":{"ids":[MATE]}})]}))
	force("short_visit")
	await mount()
	turn()

func farewell() -> void:
	await short_visit()
	check(schedule.arrivals == [[MATE]] and slot().visitors.has(MATE), "自然告辞用非样卡角色")
	for n: int in range(1, 4):
		world.recent_history.append(n)
		check(not note(pb()).contains("顺势告辞"), "保护期和抽中当轮不抢台词")
		gs()
		gs()
		check(slot().stays[MATE].turns == n and slot().stays[MATE].due == (n == 3) and schedule.scene_presence_overrides.has(MATE), "重复 GS 不双计；告辞意向落盘但不提前删人")
	check(pb({"romance_and_memo_context":null}) == {"romance_and_memo_context":null}, "无注入槽原样返回")
	gs()
	check(schedule.scene_presence_overrides.has(MATE), "未实际提示 AI 不结算离场")
	budget(pb(), "访客乙顺势告辞")
	check(schedule.scene_presence_overrides.has(MATE), "PB 只提示不动在场")
	gs({"narrative":"", "trigger_danmaku":{}})
	check(pb({"romance_and_memo_context":null}) == {"romance_and_memo_context":null}, "红线后本轮备注槽不可注入")
	gs()
	check(schedule.scene_presence_overrides.has(MATE), "本轮没有送达告辞意向，不沿用红线前的旧签收")
	budget(pb(), "访客乙顺势告辞")
	gs()
	check(schedule.scene_presence_overrides.keys() == ["other"] and slot().visitors.is_empty() and slot().stays.is_empty() and records()[0].has("left"), "GS 只删账本中此人并持久化")
	budget(pb(), "访客乙刚刚已告辞")
	gs()
	check(pb() == BASE, "反惯性恰好一轮")
	await short_visit()
	budget(pb(), "cast_sync_cast")  # 已开场的换图对照；未开场的静默分支在状态套件单测。
	world.current_node = "another_map"
	budget(pb(), "刚刚已告辞")
	gs()
	check(slot().stays.is_empty() and records().size() == 1 and schedule.scene_presence_overrides.keys() == ["other"], "换地图不等概率，先精准清场")
	await short_visit()
	for n: int in 3:
		turn()
	budget(pb(), "顺势告辞")
	schedule.scene_presence_overrides[MATE] = {"node":"接管"}
	gs()
	check(schedule.scene_presence_overrides.has(MATE) and slot().visitors.is_empty() and pb() == BASE, "告辞提示后被同 ID 接管：不删他方，不误报离开")
	group("跨 PB/GS 自然告辞、双结算、换图与同 ID 所有权")

func history_and_legacy() -> void:
	fresh()
	force(SOUND, "high")
	await mount()
	turn()
	idle_turns(3)
	world.time_mins += 90
	world.recent_history.append("支线")
	force(VISIT, "high")
	turn()
	check(slot().char_until.has(CID) and slot().card_until.has(VISIT), "卡与角色冷却分别落盘")
	world.recent_history.pop_back()
	turn()
	check(records().size() == 1 and not slot().char_until.has(CID) and not slot().card_until.has(VISIT) and slot().recent_cast.is_empty(), "同分钟回档撤销未来卡、角色与衰减记录")
	check(slot().card_until.has(SOUND) and director.get_ui_snapshot().cooldown_remaining_turns == 0 and records()[0].idle_ticks.size() == 3 and slot().stays.is_empty(), "保留过去额度并清掉未来停留预算")
	# 用 Phase 1 的真实磁盘格式启动；旧记录不追溯增加单卡或角色冷却。
	fresh()
	var key: String = Adapter.identity(world).key
	var old := {"card": SOUND, "cid":"", "day":1, "total_mins":1920, "hist_len":1, "next_eligible_total_mins":2100}
	put_file(filename("state.json"), JSON.stringify({"version":1, "worlds":{key:{"records":[old], "visitors":{}}}}))
	await mount()
	turn()
	check(records().size() == 1 and slot().next_eligible_total_mins == 2100, "旧槽升级不丢全局冷却或额度")
	idle_turns(4)  # 旧 180 分钟折为 5 回合，首个合法回合已扣一次。
	world.time_mins = 660
	force(VISIT)
	turn()
	check(records().size() == 2 and slot().card_until.has(VISIT), "旧槽能继续录入新卡状态")
	turn({"narrative":"访客收起速记本告辞。", "chat_flow_control":{"departed_chars":[CID]}})
	world.affection = null
	world.day = 2
	world.time_mins = 800
	force(SOUND)
	turn()
	check(records().size() == 2 and root.get_meta("_gensokyo_director_cfg").debug_force_next and "R8 bad_social_state" in FileAccess.get_file_as_string(filename("debug.log")), "社交关键字段损坏：不误抽、不收费")
	group("同分钟双轴裁剪、旧槽兼容及关键字段退让")
