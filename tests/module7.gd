extends "res://tests/phase1.gd"
## 同一份合成快照交给真实 GDScript 和 Python；不要求两个不同的随机数发生器逐签相同。
const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const World = preload("res://mods/gensokyo_director/world.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const OWNER := "char_flandre_th06"
const PLAN := {"incoming":[{"node":"hall", "start":840.9, "end":900.9}],
	"remote":[{"node":"hall", "start":900.8, "end":940.0}]}

class ScheduleWithPlan extends Host.Schedule:
	pass

var max_error := 0.0
var compared_rows := 0

func near(actual: float, expected: float, label: String) -> void:
	var error := absf(actual - expected)
	max_error = maxf(max_error, error)
	check(is_finite(error) and error < 1e-6, label + " 绝对误差=" + str(error))

func fixture() -> Dictionary:
	fresh()
	schedule.free()
	schedule = ScheduleWithPlan.new()
	schedule.name = "ScheduleManager"
	schedule.daily_roam_plan = PLAN.duplicate(true)
	root.add_child(schedule)
	world.current_node = "hall"
	world.played_canon_id = "hero"
	cards.characters = {OWNER:{"bind_node":"hall"}, "resident":{"bind_node":"hall"}, "incoming":{},
		"outgoing":{}, "lover":{}, "remote":{}, "newcomer":{}, "male":{}, "hero":{}, "present":{}}
	world.met_characters = [OWNER,"resident","incoming","outgoing","lover","remote","present"]
	world.affection = {"incoming":37, "remote":-14}
	world.char_episodic_memos = {"incoming":[1,2,3], "remote":[1]}
	var chars := Content.characters({"characters":{OWNER:{"close_to":["outgoing"]},
		"incoming":{"close_to":[OWNER],"tags":["post"]}, "male":{"gender":"male"}, "far":{"tags":["爱热闹"]}}})
	var snaps := []
	for row: Array in [["禁忌地下室",839,false],["禁忌地下室",840,false],["禁忌地下室",900,false],
		["私宅主卧",840,false],["村中汤屋·大众浴池",840,true],["村中汤屋·大众浴池",840,false],
		["私宅汤池",840,true],["私宅汤池",840,false],["主区域",840,false]]:
		world.current_sub_spot = row[0]
		world.time_mins = row[1]
		world.active_portraits = {"hero":1, "present":1} if row[2] else {"hero":1}
		var s := World.sample(world).merged(World.social(world, cards, chars))
		s.merge({"reserved":{}, "departed":[], "can_arrive":true})
		# 此处测 ⑤→② 的 is_lover 布尔契约，不用假设原版游戏怎样存伴侣。
		s.people.lover.is_lover = true
		snaps.append(s)
	# 同一批人、同一分钟：仅改公共区/私汤。只数三名启用的熟人；被禁用的第四人不计。
	for idx: int in [8, 7]:
		var early: Dictionary = snaps[idx].duplicate(true)
		for cid: String in early.people:
			early.people[cid].known = cid in [OWNER,"incoming","lover","resident"]
		early.people.resident.enabled = false
		snaps.append(early)
	# v1.2 Phase 3 item8：非中性快照（异变活跃 + 流言持有 + 不可用名单 + 未探索远客）。
	var far_db := Host.Cards.new()
	far_db.characters = cards.characters.duplicate(true)
	far_db.characters["far"] = {"bind_node": "chireiden"}
	root.add_child(far_db)
	var s_far: Dictionary = World.sample(world).merged(World.social(world, far_db, chars))
	s_far.merge({"reserved":{}, "departed":[], "can_arrive":true})
	var wcfg: Dictionary = Store.OPTION_DEFAULTS.world.duplicate(true)
	wcfg.season = "盛夏"
	wcfg.incident = {"active": true, "stage": 2, "age_days": 1, "culprit_id": "newcomer"}
	wcfg.rumor_holders = {"resident": true}
	wcfg.taste = Store.OPTION_DEFAULTS.taste.duplicate(true)
	wcfg.incident_card_tags = ["正事", "猎奇", "调查", "post"]
	var rcfg: Dictionary = Store.OPTION_DEFAULTS.remote.duplicate(true)
	rcfg.visited_clusters = {}
	rcfg.incident_active = true
	rcfg.crisis = 1.6
	rcfg.related_clusters = ["underworld"]
	s_far.world = wcfg
	s_far.remote = rcfg
	s_far.ineligible = {"outgoing": "sick"}
	s_far.intimacy_partner_only = false
	s_far["phase3_probe"] = true
	snaps.append(s_far)
	far_db.free()
	var events := Content.events({"defaults":{"idle_share":0.67},"cards":[
		{"id":"visit","director_note":"送一封信。","weight_modifiers":[{"op":"add","val":3,"if_tag":"post"}]},
		{"id":"bell","type":"offstage","director_note":"隔墙传来铃声。"},
		{"id":"after_dark","time_slots":["night"],"director_note":"来取灯。"},
		{"id":"season_incident","director_note":"异变里捎来消息。","season_affinity":["盛夏"],"when":{"any_tags":["post"]}}]})
	return {"plan":PLAN, "snapshots":snaps, "events":events,
		"ledger":{"card_until":{}, "char_until":{"remote":2000}, "recent_cast":["remote","remote"]},
		"turns":["new_day","redline","visitor","idle","idle","idle","triggered","visitor","idle","new_day"]}

func parity(data: Dictionary) -> void:
	var path := case_dir.path_join("snapshot.json")
	put_file(path, JSON.stringify(data, "", true, true))
	var output := []
	var rc := OS.execute("python", ["-B", ProjectSettings.globalize_path("res://tests/module7_oracle.py"), ProjectSettings.globalize_path(path)], output, true)
	check(rc == 0, "正式 Python 慢速引擎运行成功，退出码=" + str(rc))
	if rc != 0:
		return
	var result: Variant = JSON.parse_string("".join(output))
	check(result is Dictionary and result.get("cases", []).size() == data.snapshots.size(), "Python 对每一份快照都有返回")
	if not result is Dictionary or result.get("cases", []).size() != data.snapshots.size():
		return
	for i: int in data.snapshots.size():
		var s: Dictionary = data.snapshots[i]
		var py: Dictionary = result.cases[i]
		var pool := Rules.build_pool(s, data.ledger, data.events)
		check(s.roaming_here == py.here and s.roaming_here == Rules.roaming_here(PLAN,s.location,s.mins), "真实日程适配、GDScript 和 Python 同时判定区间")
		check(s.roaming_here == ({} if s.mins == 839 else {"incoming":true} if s.mins == 840 else {"remote":true}), "浮点分钟转整，起点含、终点不含")
		# JSON 解码的计数是 float；容器深比较还会比较类型。逐键比较实际数值。
		check(pool.skipped.size() == py.skipped.size() and pool.rows.size() == py.rows.size(), "剔除原因数、候选数一致")
		for reason: String in pool.skipped:
			check(py.skipped.get(reason) == pool.skipped[reason], "剔除数量 " + reason + ": GD=" + str(pool.skipped[reason]) + " Python=" + str(py.skipped.get(reason)))
		for k: String in ["p_roll","floor","total"]:
			near(pool[k], py[k], k)
		check(pool.has("early_bonus") and py.has("early_bonus"), "两端输出开局加成")
		if pool.has("early_bonus") and py.has("early_bonus"):
			near(pool.early_bonus, py.early_bonus, "early_bonus")
			if i >= 9 and not s.get("phase3_probe", false):
				near(pool.early_bonus, 0.9 if s.scene_type == "public" else 0.0, "三熟人同快照场景开关")
		var seen := {}
		for r: Dictionary in pool.rows:
			var key: String = r.card.id + "/" + r.cid
			check(not seen.has(key) and py.rows.has(key), "候选按卡和角色逐个匹配：" + key)
			seen[key] = true
			if not py.rows.has(key):
				continue
			var other: Dictionary = py.rows[key]
			check(r.relation == other.relation and r.roam == other.roam, "关系档位与顺路标志：" + key)
			for k: String in ["weight","pre_scene","scene_mult","budget"]:
				near(r[k], other[k], key + " " + k)
			near(float(r.get("world_mult",1.0)), float(other.get("world_mult",1.0)), key + " world_mult")
			check(bool(r.get("remote",false)) == bool(other.get("remote",false)), "远客标志：" + key)
			if bool(r.get("remote",false)):
				near(float(r.get("explore",1.0)), float(other.get("explore",1.0)), key + " explore")
				check(str(r.get("cluster","")) == str(other.get("cluster","")), "远客群落：" + key)
			compared_rows += 1
		if s.scene_type == "other_private":
			var expected := {OWNER:["owner",3.0], "lover":["lover",1.5], "incoming":["known",0.05],
				"outgoing":["known",0.05], "resident":["known",0.05], "remote":["known",0.05], "newcomer":["stranger",0.05]}
			for cid: String in expected:
				var r: Dictionary = py.rows.get("visit/" + cid, {})
				check([r.get("relation"),r.get("scene_mult")] == expected[cid], "私室房主、双向单边私交、同节点及外地客不串档：" + cid)
		if s.scene_type == "home_bedroom":
			check(py.rows["visit/lover"].scene_mult == 1.5 and py.rows["visit/remote"].scene_mult == 0.4 and py.rows["visit/newcomer"].scene_mult == 0.05, "自家主卧用定稿乘子")
		if s.bath_same_gender:
			var occupied: bool = s.portraits.has("present")
			check(s.present_npc_genders == (["female"] if occupied else []) and seen.has("visit/male") != occupied and seen.has("visit/incoming"), "两种浴区：有女 NPC 过滤男性，仅玩家在场则不过滤")
	var clock := []
	var idle := 0
	for kind: String in data.turns:
		idle = Rules.idle_next(idle, kind)
		clock.append([idle, Rules.pace_block(idle,0,"low"), Rules.pace_block(idle,0,"medium"), Rules.pace_block(idle,0,"high")])
	check(clock.size() == result.clock.size() and clock[0] == [5,"cooldown","",""] and clock[-1] == clock[0], "new_day 在两次日初都回到五")
	for i: int in mini(clock.size(),result.clock.size()):
		var py_turn: Array = result.clock[i]
		check(py_turn.size() == 4 and py_turn[0] == clock[i][0] and py_turn.slice(1) == clock[i].slice(1), "两端逐回合计数及三档门控：" + str(i))
	check([Rules.idle_left(idle,"low"),Rules.idle_left(idle,"medium"),Rules.idle_left(idle,"high")] == [3,0,0], "三档显示的是尚余回合，非累计值")
	group("五场景同快照跨语言对拍")

func draw_reasons(data: Dictionary) -> void:
	var s: Dictionary = data.snapshots[6].duplicate(true)
	s.people = {"newcomer":s.people.newcomer}
	var events: Dictionary = data.events.duplicate(true)
	events.cards.resize(1)
	var pool := Rules.build_pool(s, data.ledger, events)
	check(pool.floor == 40.0 and pool.rows.size() == 1 and pool.rows[0].weight > 0 and pool.floor / pool.total > 0.85, "私汤只剩低权陌生人时保留空签")
	var seen := {}
	for native_seed: int in 256:
		var result := Rules.draw(pool, native_seed)
		seen[result.get("reason","pick")] = true
	check(seen.has("gate") and seen.has("floor"), "同一小池可分别被外门和固定空签拦下")
	events.pool.idle_share = 1.0
	pool = Rules.build_pool(s, data.ledger, events)
	check(Rules.draw(pool,7).get("reason") == "idle_share" and Rules.draw(pool,7,true,"visit").pick.cid == "newcomer", "全留白枚举与指定重试跳过双门")
	var tied := {"rows":[{"weight":2.0,"card":{"id":"b"},"cid":"b"}, {"weight":2.0,"card":{"id":"a"},"cid":"z"},
		{"weight":3.0,"card":{"id":"b"},"cid":"x"}, {"weight":2.0,"card":{"id":"a"},"cid":"a"}]}
	var ranking := Rules.top_rows(tied)
	check(ranking.map(func(r: Dictionary) -> String: return r.cid) == ["x","a","z"] and tied.rows[0].cid == "b", "Top-3 同分按卡和角色排序，排查日志不改抽签顺序")
	group("固定空签与三种轮空原因")

func _run() -> void:
	OS.add_logger(diagnostics)
	suite_dir = "res://build/final_merge/parity-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var data := fixture()
	parity(data)
	draw_reasons(data)
	check(seen_groups == 2 and compared_rows > 0 and diagnostics.errors == 0, "两组均完成且无运行错误")
	print("Parity: %d snapshots, %d candidate pairs, max_abs_error=%.16f" % [data.snapshots.size(),compared_rows,max_error])
	OS.remove_logger(diagnostics)
	print("Module 7: %d checks, %d failures" % [checks,failures])
	quit(int(failures != 0))
