extends SceneTree
## v1.3-unified-r4 Step 2：R1–R11 离线边界回归。R11 先于 r4 实现落盘并复现失败。
## 只使用合成快照与纯函数，不读写真实存档。

const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const World = preload("res://mods/gensokyo_director/world.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Notes = preload("res://mods/gensokyo_director/notes.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const Director = preload("res://mods/autoloads/GensokyoDirector.gd")

var checks: int = 0
var failures: int = 0
var group_before: int = 0
var groups: int = 0

class FakeSchedule extends Node:
	var daily_roam_plan: Variant = {}
	var sick_npcs: Dictionary = {}
	var grudge_npcs: Array = []

class FakeGame extends Node:
	var day: Variant = 5
	var time_mins: Variant = 720
	var current_node: String = "human_village"
	var current_sub_spot: String = ""
	var met_characters: Variant = []
	var first_met_day: Dictionary = {}
	var affection: Dictionary = {}
	var char_episodic_memos: Dictionary = {}
	var char_deep_events: Dictionary = {}
	var memory_hooks: Array = []
	var active_portraits: Dictionary = {}
	var companion_ids: Array = []
	var played_canon_id: String = ""
	var lover_ids: Array = []
	var spouse_ids: Array = []
	var lover_id: String = ""
	var spouse_id: String = ""
	var danmaku_state: Dictionary = {}

class FakeCards extends Node:
	var characters: Dictionary = {}

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func group(label: String) -> void:
	print("%s %s" % ["PASS" if failures == group_before else "FAIL", label])
	group_before = failures
	groups += 1

func person(bind_node: String, tier: int, close_to: Array = [], known: bool = true,
		enabled: bool = true, lover: bool = false, tags: Array = [], exempt_nodes: Array = []) -> Dictionary:
	return {"name": "测试角色", "known": known, "enabled": enabled, "gender": "female",
		"close_to": close_to, "bind_node": bind_node, "is_lover": lover, "agenda": [],
		"affection": 0, "memos": 0, "deep": 0, "tags": tags, "trait_mult": 1.0,
		"power_tier": tier, "exempt_nodes": exempt_nodes}

func card(id: String, encounter: String = "purposeful", when: Dictionary = {},
		type: String = "visitor_arrival") -> Dictionary:
	return {"id": id, "title": id, "type": type, "enabled": true, "base_weight": 10.0,
		"salience": 10, "cooldown_mins": 0, "base_turns": 3.0, "when": when,
		"weight_modifiers": [], "appointment": false, "encounter": encounter,
		"director_note": "{char_name}带着一件具体的东西找来。"}

func events(cards: Array, floor_w: float = 40.0) -> Dictionary:
	var pool: Dictionary = Content.POOL.duplicate(true)
	pool["stranger_cap"] = 0.30
	pool["w_floor"] = floor_w
	pool["idle_share"] = 0.67
	pool["familiarity_half"] = 5.0
	pool["familiarity_floor"] = 0.30
	return {"pool": pool, "cards": cards}

func node_profile(access: String = "open", max_tier: int = 5, home_group: String = "",
		residents: Array = [], extra: Dictionary = {}) -> Dictionary:
	var row := {"access": access, "max_tier": max_tier}
	if not home_group.is_empty():
		row["home_group"] = home_group
	if not residents.is_empty():
		row["residents"] = residents
	for key: String in extra:
		row[key] = extra[key]
	return row

func snap(location: String, spot: String, indoor: String, scene: String, owner: String,
		people: Dictionary, nodes: Dictionary, roam_here: Dictionary = {},
		roam_away: Dictionary = {}, resting: Dictionary = {}, day: int = 5,
		mins: int = 480, extra: Dictionary = {}) -> Dictionary:
	var s := {
		"key": "r1r9", "day": day, "mins": mins, "total": day * 1440 + mins,
		"hist": 1, "location": location, "spot": spot, "indoor_state": indoor,
		"scene_type": scene, "room_owner_id": owner, "time_slot": _slot(mins),
		"people": people, "nodes": nodes, "immersion": _immersion(),
		"roaming_here": roam_here, "roaming_elsewhere": roam_away,
		"resting_elsewhere": resting, "played": "", "companions": [],
		"portraits": {}, "departed": [], "can_arrive": true, "reserved": {},
		"intimacy_partner_only": false, "frequency": "medium",
		"hooks": [], "world": {}, "remote": {}, "char_until": {}
	}
	for k: String in extra:
		s[k] = extra[k]
	return s

func _immersion() -> Dictionary:
	return {"enabled": true, "pending_power_tier": 5, "curfew_min_tier": 5,
		"nocturnal_tag": "夜行", "secluded_traveler_mult": 0.25,
		"secluded_local_mult": 2.3, "secluded_invited_cap": 0.30, "secluded_traveler_cap": 0.20,
		"local_exempt_penalty_tags": ["宅居"], "hide_nonlocal_agenda": true,
		"rest_spot_keywords": ["客房", "卧室", "私室", "寝殿"],
		"rest_reason_keywords": ["歇息", "休息", "睡觉", "就寝"]}

func _slot(mins: int) -> String:
	if mins >= 1260 or mins < 360:
		return "night"
	if mins < 660:
		return "morning"
	if mins < 840:
		return "noon"
	if mins < 1020:
		return "afternoon"
	return "evening"

func bucket() -> Dictionary:
	return {"card_until": {}, "char_until": {}, "recent_cast": [], "remote_until": -1}

func rows_for(pool: Dictionary, card_id: String, cid: String) -> Array:
	var out: Array = []
	for row: Dictionary in pool.get("rows", []):
		if row.get("card", {}).get("id", "") == card_id and row.get("cid", "") == cid:
			out.append(row)
	return out

func no_row(pool: Dictionary, card_id: String, cid: String, label: String) -> void:
	check(rows_for(pool, card_id, cid).is_empty(), label)

func has_row(pool: Dictionary, card_id: String, cid: String, label: String) -> Dictionary:
	var rows := rows_for(pool, card_id, cid)
	check(rows.size() == 1, label)
	return rows[0] if rows.size() == 1 else {}

func run() -> void:
	_r1()
	_r2()
	_r3()
	_r4()
	_r5()
	_r6()
	_r7()
	_r8()
	_r9()
	_r10()
	_r11()
	print("v1.3 R1-R11: %d groups, %d checks, %d failures" % [groups, checks, failures])
	quit(0 if failures == 0 else 1)

func _r1() -> void:
	var nodes := {"eientei": node_profile("secluded", 2), "human_village": node_profile("open", 5, "village")}
	var renko := {"char_renko": person("human_village", 5, [], true)}
	var s := snap("eientei", "", "outdoor", "public", "", renko, nodes,
		{}, {"char_renko": true}, {}, 5, 67)
	var pool: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_share_news", "casual")]))
	no_row(pool, "motive_share_news", "char_renko", "R1 行程在别处歇息：拦截 motive_share_news")
	var s2 := snap("eientei", "", "outdoor", "public", "", renko, nodes, {}, {}, {}, 5, 67)
	var pool2: Dictionary = Rules.build_pool(s2, bucket(), events([card("motive_share_news", "casual")]))
	no_row(pool2, "motive_share_news", "char_renko", "R1 无行程 + casual + T5：仍拦截")
	group("R1 实机 Bug 1 复现")

func _r2() -> void:
	var nodes := {"bamboo_forest_of_the_lost": node_profile("secluded", 3),
		"hakurei_shrine": node_profile("open", 5)}
	var reimu := {"char_reimu_th06": person("hakurei_shrine", 0, [], true)}
	var s := snap("bamboo_forest_of_the_lost", "", "outdoor", "public", "", reimu, nodes, {}, {}, {}, 5, 680)
	var pool: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_passing_by", "casual")]))
	no_row(pool, "motive_passing_by", "char_reimu_th06", "R2 秘境外地人不得 casual 顺路")
	var pool2: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_ask_help", "purposeful")]))
	var row: Dictionary = has_row(pool2, "motive_ask_help", "char_reimu_th06", "R2 purposeful known 外地人放行")
	if not row.is_empty():
		check(row.get("presence", "") == "traveler", "R2 放行者应标为 traveler")
		check(is_equal_approx(float(row.get("traveler_mult", 1.0)), 0.25), "R2 秘境 traveler 权重 ×0.25")
		var agenda_card := card("motive_ask_help", "purposeful")
		agenda_card.director_note = "{char_name}带着一件具体东西来。{agenda}"
		var ctx := {"indoor_state": "outdoor", "time_slot": "morning", "day": 5,
			"hide_nonlocal_agenda": true, "agenda": ["核对旧卷"]}
		var note := Notes.compose({"romance_and_memo_context": []},
			{"cid": "char_reimu_th06", "name": "灵梦", "card": agenda_card, "tone": "熟人",
			 "negative": false, "presence": row.get("presence", "traveler")}, [], {}, ctx)
		check(not str(note.payload).contains("核对旧卷"), "R2 非 local 不注入 {agenda}")
		var local_ctx: Dictionary = ctx.duplicate(true)
		local_ctx["hide_nonlocal_agenda"] = false
		var local_note := Notes.compose({"romance_and_memo_context": []},
			{"cid": "char_reimu_th06", "name": "灵梦", "card": agenda_card, "tone": "熟人",
			 "negative": false, "presence": "local"}, [], {}, local_ctx)
		check(str(local_note.payload).contains("核对旧卷"), "R2 本地或关闭隐藏时保留 {agenda}")
	group("R2 实机 Bug 2 复现")

func _r3() -> void:
	var nodes := {"bamboo_forest_of_the_lost": node_profile("secluded", 3),
		"hakugyokurou": node_profile("secluded", 2),
		"kasen_palace": node_profile("secluded", 2),
		"scarlet_devil_mansion_interior": node_profile("secluded", 2),
		"eientei": node_profile("secluded", 2),
		"chireiden": node_profile("secluded", 2, "", [])}
	var people := {
		"char_mokou_th06": person("bamboo_forest_of_the_lost", 2),
		"char_yuyuko_th07": person("hakugyokurou", 0, [], true, true, false, ["吃货"]),
		"char_kasen": person("kasen_palace", 1),
		"char_koakuma_th06": person("scarlet_devil_mansion_interior", 3, [], true, true, false, ["吃货"]),
		"char_tewi_th08": person("eientei", 3, [], true, true, false, ["吃货"]),
		"char_cirno_th06": person("misty_lake", 3, [], false),
	}
	var c1 := card("motive_passing_by", "casual")
	var p1: Dictionary = Rules.build_pool(snap("bamboo_forest_of_the_lost", "", "outdoor", "public", "",
		people, nodes, {}, {}, {}, 5, 680), bucket(), events([c1]))
	var r1: Dictionary = has_row(p1, "motive_passing_by", "char_mokou_th06", "R3 本地人 casual 放行")
	if not r1.is_empty():
		check(r1.get("presence", "") == "local", "R3 本地人标 local")
	var p2: Dictionary = Rules.build_pool(snap("hakugyokurou", "", "outdoor", "public", "",
		people, nodes, {}, {}, {}, 5, 680), bucket(), events([card("motive_food", "purposeful")]))
	has_row(p2, "motive_food", "char_yuyuko_th07", "R3 白玉楼本地人 purposeful 放行")
	var p3: Dictionary = Rules.build_pool(snap("kasen_palace", "", "outdoor", "public", "",
		people, nodes, {}, {}, {}, 5, 680), bucket(), events([card("kasen_lecture", "casual")]))
	has_row(p3, "kasen_lecture", "char_kasen", "R3 华扇宫本地人 casual 放行")
	var p4: Dictionary = Rules.build_pool(snap("scarlet_devil_mansion_interior", "", "indoor", "public", "",
		people, nodes, {}, {}, {}, 5, 680), bucket(), events([card("motive_food", "purposeful")]))
	var r4: Dictionary = has_row(p4, "motive_food", "char_koakuma_th06", "R3 本地 T3 在红魔馆放行")
	if not r4.is_empty():
		check(r4.get("presence", "") == "local", "R3 本地 T3 标 local")
	var p5: Dictionary = Rules.build_pool(snap("eientei", "", "outdoor", "public", "",
		people, nodes, {}, {}, {}, 5, 680), bucket(), events([card("motive_food", "purposeful")]))
	has_row(p5, "motive_food", "char_tewi_th08", "R3 本地 T3 在永远亭放行")
	var p6: Dictionary = Rules.build_pool(snap("chireiden", "", "outdoor", "public", "",
		people, nodes, {}, {}, {}, 5, 680), bucket(), events([card("motive_ask_help", "purposeful")]))
	no_row(p6, "motive_ask_help", "char_cirno_th06", "R3 外地 T3 在 chireiden 拦截")
	group("R3 本地人不误杀与 T3 拦截")

func _r4() -> void:
	var nodes := {"magic_forest": node_profile("secluded", 3),
		"chireiden": node_profile("secluded", 2),
		"hakurei_shrine": node_profile("open", 5)}
	var people := {
		"char_kosuzu": person("suzunaan", 5, ["char_marisa_th06"], true, true, false, ["正事"]),
		"char_marisa_th06": person("magic_forest", 2, ["char_kosuzu"]),
		"char_akyuu": person("hieda_residence", 5, ["char_reimu_th06"]),
		"char_reimu_th06": person("hakurei_shrine", 0, ["char_akyuu"]),
	}
	var s := snap("magic_forest", "", "outdoor", "public", "", people, nodes, {}, {}, {}, 5, 720,
		{"companions": ["char_reimu_th06"]})
	var p1: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_inquire", "purposeful")]))
	var r1: Dictionary = has_row(p1, "motive_inquire", "char_kosuzu", "R4 双向 close_to 的熟人 purposeful 放行")
	if not r1.is_empty():
		check(r1.get("presence", "") == "invited", "R4 熟人标 invited")
	var p2: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_passing_by", "casual")]))
	no_row(p2, "motive_passing_by", "char_kosuzu", "R4 秘境 invited 不得 casual 顺路")
	var s2 := snap("chireiden", "", "outdoor", "public", "", people, nodes, {}, {}, {}, 5, 720,
		{"companions": ["char_reimu_th06"]})
	var p3: Dictionary = Rules.build_pool(s2, bucket(), events([card("motive_inquire", "purposeful")]))
	no_row(p3, "motive_inquire", "char_akyuu", "R4 同行者不授予 invited：阿求拦截")
	no_row(p3, "motive_inquire", "char_kosuzu", "R4 同行者不授予 invited：小铃拦截")
	group("R4 熟人圈与防同行穿透")

func _r5() -> void:
	var nodes := {"human_village": node_profile("open", 5, "village"),
		"suzunaan": node_profile("open", 5, "village"),
		"bamboo_forest_of_the_lost": node_profile("secluded", 3)}
	var people := {
		"char_kosuzu": person("suzunaan", 5, [], true, true, false, ["正事"]),
		"char_renko": person("human_village", 5),
		"char_kagerou_th14": person("bamboo_forest_of_the_lost", 3, [], true, true, false, ["夜行", "吃货"]),
	}
	var s := snap("human_village", "", "outdoor", "public", "", people, nodes, {}, {}, {}, 5, 1350)
	var p: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_inquire", "purposeful")]))
	var row: Dictionary = has_row(p, "motive_inquire", "char_kosuzu", "R5 开放同城互认放行")
	if not row.is_empty():
		check(row.get("presence", "") == "local", "R5 同城居民标 local")
	var s2 := snap("human_village", "", "outdoor", "public", "", people, nodes, {}, {}, {}, 5, 67,
		{"resting_elsewhere": {"char_renko": true}})
	var p2: Dictionary = Rules.build_pool(s2, bucket(), events([card("motive_share_news", "casual")]))
	no_row(p2, "motive_share_news", "char_renko", "R5 客房歇息判定 scheduled_elsewhere")
	var s3 := snap("bamboo_forest_of_the_lost", "", "outdoor", "public", "", people, nodes, {}, {}, {}, 5, 1350)
	var p3: Dictionary = Rules.build_pool(s3, bucket(), events([card("motive_food", "purposeful")]))
	var row3: Dictionary = has_row(p3, "motive_food", "char_kagerou_th14", "R5 夜行 T3 竹林夜间放行")
	if not row3.is_empty():
		check(row3.get("night_blocked", true) == false, "R5 夜行不触发 night_blocked")
	group("R5 开放同城互认、客房歇息与夜行")

func _r6() -> void:
	var nodes := {"hakugyokurou": node_profile("secluded", 2),
		"bamboo_forest_of_the_lost": node_profile("secluded", 3),
		"scarlet_devil_mansion_interior": node_profile("secluded", 2)}
	var people := {
		"char_koishi_th11": person("hakugyokurou", 3),
		"char_aya_th09": person("youkai_mountain", 1),
	}
	var p1: Dictionary = Rules.build_pool(snap("hakugyokurou", "", "outdoor", "public", "",
		people, nodes, {}, {}, {}, 5, 720), bucket(), events([card("koishi_whim", "special")]))
	has_row(p1, "koishi_whim", "char_koishi_th11", "R6 special 可跳过 inaccessible")
	var p2: Dictionary = Rules.build_pool(snap("hakugyokurou", "", "outdoor", "public", "",
		people, nodes, {}, {"char_koishi_th11": true}, {}, 5, 720), bucket(), events([card("koishi_whim", "special")]))
	no_row(p2, "koishi_whim", "char_koishi_th11", "R6 special 不可跳过 scheduled_elsewhere")
	var outdoor := card("aya_scoop_visit", "purposeful", {"outdoor_only": true})
	var p3: Dictionary = Rules.build_pool(snap("bamboo_forest_of_the_lost", "", "outdoor", "public", "",
		people, nodes, {}, {}, {}, 5, 720), bucket(), events([outdoor]))
	has_row(p3, "aya_scoop_visit", "char_aya_th09", "R6 文文室外 purposeful 放行")
	var p4: Dictionary = Rules.build_pool(snap("scarlet_devil_mansion_interior", "", "indoor", "public", "",
		people, nodes, {}, {}, {}, 5, 720), bucket(), events([outdoor]))
	no_row(p4, "aya_scoop_visit", "char_aya_th09", "R6 文文室内被 outdoor_only 拦截")
	group("R6 古明地恋与文文特例")

func _r7() -> void:
	var nodes := {"hakurei_shrine": node_profile("open", 5),
		"misty_lake": node_profile("open", 5),
		"human_village": node_profile("open", 5, "village"),
		"scarlet_devil_mansion_interior": node_profile("secluded", 2)}
	var bell := card("offstage_market_bell", "casual",
		{"locations": ["human_village", "old_hell_street", "thwiki_oldhell", "thwiki_kappasmarket", "thwiki_ryuujin", "thwiki_nitunting"], "outdoor_only": true}, "offstage")
	var rumor := card("offstage_distant_rumor", "purposeful", {"outdoor_only": true}, "offstage")
	var people := {}
	for loc: String in ["hakurei_shrine", "misty_lake"]:
		var p: Dictionary = Rules.build_pool(snap(loc, "", "outdoor", "public", "", people, nodes,
			{}, {}, {}, 5, 720), bucket(), events([bell]))
		no_row(p, "offstage_market_bell", "", "R7 收摊铃在 " + loc + " 拦截")
	var p2: Dictionary = Rules.build_pool(snap("human_village", "", "outdoor", "public", "", people, nodes,
		{}, {}, {}, 5, 720), bucket(), events([bell]))
	has_row(p2, "offstage_market_bell", "", "R7 收摊铃在人里室外放行")
	var p3: Dictionary = Rules.build_pool(snap("scarlet_devil_mansion_interior", "", "indoor", "public", "",
		people, nodes, {}, {}, {}, 5, 720), bucket(), events([rumor]))
	no_row(p3, "offstage_distant_rumor", "", "R7 远处传闻在室内拦截")
	group("R7 场外卡防出戏")

func _r8() -> void:
	var nodes := {"eientei": node_profile("secluded", 2)}
	var people := {"char_unknown_tier": person("human_village", 5, [], false)}
	people["char_unknown_tier"].erase("power_tier")
	var p1: Dictionary = Rules.build_pool(snap("custom_mod_town", "", "outdoor", "public", "",
		{"char_t5": person("custom_mod_town", 5)}, nodes, {}, {}, {}, 5, 720,
		{"nodes": nodes}), bucket(), events([card("motive_passing_by", "casual")]))
	var r1: Dictionary = has_row(p1, "motive_passing_by", "char_t5", "R8 未知第三方节点默认 open 放行")
	if not r1.is_empty():
		check(r1.get("presence", "") in ["local", "traveler"], "R8 未知节点 T5 放行且不为 inaccessible")
	var p2: Dictionary = Rules.build_pool(snap("eientei", "", "outdoor", "public", "",
		people, nodes, {}, {}, {}, 5, 720), bucket(), events([card("motive_ask_help", "purposeful")]))
	no_row(p2, "motive_ask_help", "char_unknown_tier", "R8 缺 power_tier 按 pending(5) 拦截 eientei")
	var expired := {"char_tewi_th08": [
		{"node": "elsewhere", "start": 0, "end": 1440, "target_day": 4, "concluded": false},
		{"node": "elsewhere", "start": 0, "end": 1440, "target_day": 5, "concluded": true}]}
	var gs := FakeGame.new()
	gs.met_characters = ["char_tewi_th08"]
	gs.first_met_day = {"char_tewi_th08": 1}
	gs.affection = {"char_tewi_th08": 0}
	gs.char_episodic_memos = {"char_tewi_th08": []}
	gs.char_deep_events = {"char_tewi_th08": 0}
	var db := FakeCards.new()
	db.characters = {"char_tewi_th08": {"name": "因幡帝", "bind_node": "eientei"}}
	var sm := FakeSchedule.new()
	sm.daily_roam_plan = expired
	root.add_child(gs)
	root.add_child(db)
	root.add_child(sm)
	var social: Dictionary = World.social(gs, db, Content.characters({"characters": {}}))
	check(not social.get("roaming_elsewhere", {}).has("char_tewi_th08"), "R8 过期/已结案行程不触发 scheduled_elsewhere")
	gs.queue_free()
	db.queue_free()
	sm.queue_free()
	group("R8 未知第三方地图与 pending 兜底")

func _r9() -> void:
	var nodes := {"hakugyokurou": node_profile("secluded", 2),
		"thwiki_aqshouse": node_profile("secluded", 5, "village", ["char_akyuu"]),
		"hieda_residence": node_profile("secluded", 5, "village", ["char_akyuu"]),
		"suzunaan": node_profile("open", 5, "village")}
	check(World.ROOM_OWNERS.get("稗田邸·阿求的卧室", "") == "char_akyuu",
		"R9 阿求卧室房主映射")
	check(World.ROOM_OWNERS.get("铃奈庵·小铃的卧室", "") == "char_kosuzu",
		"R9 小铃卧室房主映射")
	var people := {
		"char_renko": person("human_village", 5, [], true),
		"char_akyuu": person("suzunaan", 5, [], true),
		"char_koakuma_th06": person("hakugyokurou", 3, [], true),
		"char_youmu_th07": person("hakugyokurou", 3, ["char_yuyuko_th07"]),
		"char_yuyuko_th07": person("hakugyokurou", 0, ["char_youmu_th07"]),
	}
	var s := snap("hieda_residence", "", "outdoor", "public", "", people, nodes, {}, {}, {}, 5, 720)
	var p: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_ask_help", "purposeful")]))
	var renko: Dictionary = has_row(p, "motive_ask_help", "char_renko", "R9 人里村民进私宅为 traveler")
	if not renko.is_empty():
		check(renko.get("presence", "") == "traveler", "R9 私宅 home_group 不授予 local")
	var akyuu: Dictionary = has_row(p, "motive_ask_help", "char_akyuu", "R9 阿求由 residents 判 local")
	if not akyuu.is_empty():
		check(akyuu.get("presence", "") == "local", "R9 residents 稳定 local")
	var s2 := snap("hakugyokurou", "幽幽子的本殿私室", "indoor", "other_private",
		"char_yuyuko_th07", people, nodes, {}, {}, {}, 5, 720)
	var p2: Dictionary = Rules.build_pool(s2, bucket(), events([card("motive_ask_help", "purposeful")]))
	var ko: Dictionary = has_row(p2, "motive_ask_help", "char_koakuma_th06", "R9 同 bind_node 非双向仍进池")
	if not ko.is_empty():
		check(ko.get("relation", "") == "known", "R9 同 bind_node 非双向落 known")
		check(is_equal_approx(float(ko.get("scene_mult", 0.0)), 0.05), "R9 权重层为 known ×0.05")
	var circle: Dictionary = Rules.owner_circle(s2, "other_private")
	check(not circle.has("char_koakuma_th06"), "R9 owner_circle 不再透传同 bind_node")
	check(circle.has("char_youmu_th07"), "R9 owner_circle 保留房主双向 close_to")
	group("R9 私宅双节点、房主卧室与 owner_circle")

func _r10() -> void:
	var nodes := {"eientei": node_profile("secluded", 2)}
	var outsider := {"char_outsider": person("human_village", 5, [], false)}
	var off := _immersion()
	off["enabled"] = false
	var s := snap("eientei", "", "outdoor", "public", "", outsider, nodes, {}, {}, {}, 5, 720,
		{"immersion": off})
	var p: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_ask_help", "purposeful")]))
	var row: Dictionary = has_row(p, "motive_ask_help", "char_outsider", "R10 总开关关闭：T5 外地人进秘境 purposeful 放行")
	if not row.is_empty():
		check(str(row.get("presence", "")) == "local", "R10 总开关关闭：presence 统一按可出场")
		check(is_equal_approx(float(row.get("traveler_mult", 1.0)), 1.0), "R10 总开关关闭：不乘 secluded_traveler_mult")
	var casual: Dictionary = Rules.build_pool(s, bucket(), events([card("motive_passing_by", "casual")]))
	has_row(casual, "motive_passing_by", "char_outsider", "R10 总开关关闭：秘境外地人 casual 放行")
	var indoor := snap("eientei", "", "indoor", "public", "", outsider, nodes, {}, {}, {}, 5, 720,
		{"immersion": off})
	var only: Dictionary = Rules.build_pool(indoor, bucket(), events([card("aya_scoop_visit", "purposeful", {"outdoor_only": true})]))
	has_row(only, "aya_scoop_visit", "char_outsider", "R10 总开关关闭：outdoor_only 不拦截")
	var night := snap("eientei", "", "outdoor", "public", "", outsider, nodes, {}, {}, {}, 5, 1350,
		{"immersion": off})
	var pn: Dictionary = Rules.build_pool(night, bucket(), events([card("motive_ask_help", "purposeful")]))
	var rn: Dictionary = has_row(pn, "motive_ask_help", "char_outsider", "R10 总开关关闭：夜间 T5 放行")
	if not rn.is_empty():
		check(rn.get("night_blocked", true) == false, "R10 总开关关闭：night_blocked=false")
	var rest := snap("eientei", "", "outdoor", "public", "", outsider, nodes, {}, {}, {"char_outsider": true}, 5, 720,
		{"immersion": off})
	var pr: Dictionary = Rules.build_pool(rest, bucket(), events([card("motive_ask_help", "purposeful")]))
	has_row(pr, "motive_ask_help", "char_outsider", "R10 总开关关闭：忽略 resting_elsewhere")
	var away := snap("eientei", "", "outdoor", "public", "", outsider, nodes, {}, {"char_outsider": true}, {}, 5, 720,
		{"immersion": off})
	var pa: Dictionary = Rules.build_pool(away, bucket(), events([card("motive_ask_help", "purposeful")]))
	no_row(pa, "motive_ask_help", "char_outsider", "R10 总开关关闭：roaming_elsewhere 仍按 Step A 拦截")
	var on := snap("eientei", "", "outdoor", "public", "", outsider, nodes, {}, {}, {}, 5, 720)
	var pb: Dictionary = Rules.build_pool(on, bucket(), events([card("motive_ask_help", "purposeful")]))
	no_row(pb, "motive_ask_help", "char_outsider", "R10 总开关开启：同一 T5 外地人仍被拦")
	check(Director.agenda_hidden({"enabled": false, "hide_nonlocal_agenda": true}) == false,
		"R10 总开关关闭：不隐藏非本地 {agenda}")
	check(Director.agenda_hidden({"enabled": true, "hide_nonlocal_agenda": true}) == true,
		"R10 总开关开启：隐藏非本地 {agenda}")

	var gs := FakeGame.new()
	gs.current_node = "eientei"
	gs.time_mins = 720
	gs.met_characters = ["char_unknown_tier"]
	gs.first_met_day = {"char_unknown_tier": 1}
	gs.affection = {"char_unknown_tier": 0}
	gs.char_episodic_memos = {"char_unknown_tier": []}
	gs.char_deep_events = {"char_unknown_tier": 0}
	var db := FakeCards.new()
	db.characters = {"char_unknown_tier": {"name": "无档角色", "bind_node": "human_village"}}
	root.add_child(gs)
	root.add_child(db)
	var rules: Dictionary = Content.characters({"characters": {}})
	var s3: Dictionary = World.social(gs, db, rules, {"enabled": true, "pending_power_tier": 3})
	check(int(s3.get("people", {}).get("char_unknown_tier", {}).get("power_tier", -1)) == 3,
		"R10 pending_power_tier=3 生效")
	var s9: Dictionary = World.social(gs, db, rules, {"enabled": true, "pending_power_tier": 9})
	check(int(s9.get("people", {}).get("char_unknown_tier", {}).get("power_tier", -1)) == 5,
		"R10 pending_power_tier 越界钳到 5")
	gs.met_characters.append("char_rest3")
	gs.first_met_day["char_rest3"] = 1
	gs.affection["char_rest3"] = 0
	gs.char_episodic_memos["char_rest3"] = []
	gs.char_deep_events["char_rest3"] = 0
	db.characters["char_rest3"] = {"name": "歇息角色", "bind_node": "eientei"}
	var sm := FakeSchedule.new()
	sm.name = "ScheduleManager"
	sm.daily_roam_plan = {"char_rest3": [{"node": "eientei", "sub_spot": "", "reason": "歇息",
		"start": 0, "end": 1440, "target_day": 5}]}
	root.add_child(sm)
	var social_off: Dictionary = World.social(gs, db, rules, off)
	check(social_off.get("resting_elsewhere", {}).is_empty() and social_off.get("roaming_here", {}).has("char_rest3"),
		"R10 总开关关闭：world.social 不产出 resting_elsewhere")
	var social_on: Dictionary = World.social(gs, db, rules, _immersion())
	check(social_on.get("resting_elsewhere", {}).has("char_rest3"),
		"R10 总开关开启：world.social 正常判客房歇息")
	sm.queue_free()
	gs.queue_free()
	db.queue_free()

	var plan := {"char_rest": [{"node": "human_village", "sub_spot": "", "reason": "在客房歇息",
		"start": 0, "end": 1440, "target_day": 5}]}
	var maps: Dictionary = World.roaming_maps(plan, "human_village", 720, 5, "")
	check(maps.get("resting_elsewhere", {}).has("char_rest"), "R10 空 sub_spot 歇息归 resting_elsewhere")
	check(not maps.get("roaming_here", {}).has("char_rest"), "R10 空 sub_spot 歇息不进 roaming_here")
	var named := {"char_rest2": [{"node": "human_village", "sub_spot": "客房", "reason": "歇息",
		"start": 0, "end": 1440, "target_day": 5}]}
	check(World.roaming_maps(named, "human_village", 720, 5, "").get("resting_elsewhere", {}).has("char_rest2"),
		"R10 具名客房歇息归 resting_elsewhere")
	check(World.roaming_maps(named, "human_village", 720, 5, "客房").get("roaming_here", {}).has("char_rest2"),
		"R10 玩家同房时视为在场")

	var opts := {"nodes": {"eientei": {"access": "secluded", "max_tier": 2, "cluster": ""}}}
	var raw := {"nodes": {"eientei": {"cluster": ""}}, "remote": {"regions": {"eientei": "underworld"}}}
	Store._merge_legacy_regions(opts, raw)
	check(str(opts["nodes"]["eientei"].get("cluster", "")) == "",
		"R10 显式空 cluster 不被旧 remote.regions 覆盖")
	var opts2 := {"nodes": {"eientei": {"access": "secluded", "max_tier": 2}}}
	Store._merge_legacy_regions(opts2, {"remote": {"regions": {"eientei": "underworld"}}})
	check(str(opts2["nodes"]["eientei"].get("cluster", "")) == "underworld",
		"R10 未给 cluster 时仍兼容旧 remote.regions")
	group("R10 浸入感总开关、pending 档位、歇息误判与 cluster 兼容")

func _r11() -> void:
	var nodes: Dictionary = Store.OPTION_DEFAULTS.nodes
	check(nodes.size() == 48, "R11 节点表仍为 48 个")
	check(is_equal_approx(float(nodes.get("bamboo_forest_of_the_lost", {}).get("traveler_cap", -1.0)), 0.25),
		"R11 迷途竹林 traveler_cap=0.25")
	check(is_equal_approx(float(nodes.get("eientei", {}).get("traveler_cap", -1.0)), 0.15),
		"R11 永远亭 traveler_cap=0.15")
	check(is_equal_approx(float(nodes.get("hakugyokurou", {}).get("traveler_cap", -1.0)), 0.15),
		"R11 白玉楼 traveler_cap=0.15")
	for id: String in ["thwiki_aqshouse", "hieda_residence"]:
		var row: Dictionary = nodes.get(id, {})
		check(is_equal_approx(float(row.get("local_mult", -1.0)), 2.6)
			and is_equal_approx(float(row.get("traveler_cap", -1.0)), 0.30),
			"R11 " + id + " local_mult=2.6 且 traveler_cap=0.30")
	check(nodes.get("kasen_palace", {}).get("visitor_mode", "") == "whitelist"
		and nodes.get("kasen_palace", {}).get("allowed_visitors", []) == ["char_komachi_th09", "char_reimu_th06"],
		"R11 华扇宫 whitelist 原著白名单")
	check(nodes.get("chireiden", {}).get("visitor_mode", "") == "whitelist"
		and nodes.get("chireiden", {}).get("allowed_visitors", []) == ["char_reimu_th06", "char_marisa_th06"],
		"R11 地灵殿 whitelist 原著白名单")
	check(nodes.get("scarlet_devil_mansion_interior", {}).get("visitor_mode", "") == "whitelist"
		and nodes.get("scarlet_devil_mansion_interior", {}).get("allowed_visitors", []) == [
			"char_reimu_th06", "char_marisa_th06", "char_aya_th09", "char_alice_th07", "char_youmu_th07",
			"char_yuyuko_th07", "char_yukari_th07", "char_komachi_th09", "char_sanae_x1", "char_cirno_th06", "char_reisen_th08"],
		"R11 红魔馆内部 whitelist 原著白名单")
	var imm: Dictionary = Store.OPTION_DEFAULTS.immersion
	check(is_equal_approx(float(imm.get("secluded_local_mult", -1.0)), 2.3)
		and is_equal_approx(float(imm.get("secluded_invited_cap", -1.0)), 0.30)
		and is_equal_approx(float(imm.get("secluded_traveler_cap", -1.0)), 0.20)
		and imm.get("local_exempt_penalty_tags", []) == ["宅居"],
		"R11 immersion 新增 r4 默认键")
	var coerced: Dictionary = Store._coerce_nodes({"hieda_residence": {
		"local_mult": 9.0, "traveler_cap": 0.2, "visitor_mode": "bogus", "allowed_visitors": ["char_reimu_th06"]}})
	var ch: Dictionary = coerced.get("hieda_residence", {})
	check(is_equal_approx(float(ch.get("local_mult", -1.0)), 2.6)
		and is_equal_approx(float(ch.get("traveler_cap", -1.0)), 0.2)
		and not ch.has("visitor_mode") and ch.get("allowed_visitors", []) == ["char_reimu_th06"],
		"R11 _coerce_nodes 逐键校验新字段并回退非法值")
	var custom: Dictionary = Store._coerce_nodes({"custom_node": {
		"access": "secluded", "max_tier": 2, "visitor_mode": "whitelist",
		"allowed_visitors": ["char_reimu_th06"], "local_mult": 3.0, "invited_cap": 0.1, "traveler_cap": 0.2}})
	var cu: Dictionary = custom.get("custom_node", {})
	check(cu.get("visitor_mode", "") == "whitelist" and cu.get("allowed_visitors", []) == ["char_reimu_th06"]
		and is_equal_approx(float(cu.get("local_mult", -1.0)), 3.0)
		and is_equal_approx(float(cu.get("invited_cap", -1.0)), 0.1)
		and is_equal_approx(float(cu.get("traveler_cap", -1.0)), 0.2),
		"R11 _coerce_nodes 接受合法自定义 whitelist 与倍率/封顶")
	var bad_custom: Dictionary = Store._coerce_nodes({"custom_bad": {
		"access": "secluded", "max_tier": 2, "visitor_mode": "whitelist",
		"allowed_visitors": ["bad id"], "local_mult": 0.5, "invited_cap": 1.5, "traveler_cap": -1.0}})
	var cb: Dictionary = bad_custom.get("custom_bad", {})
	check(not cb.has("allowed_visitors") and not cb.has("local_mult")
		and not cb.has("invited_cap") and not cb.has("traveler_cap"),
		"R11 _coerce_nodes 丢弃非法白名单与越界倍率")
	var imm_co: Dictionary = Store._coerce_immersion({
		"secluded_local_mult": 4.5, "secluded_invited_cap": 0.2,
		"secluded_traveler_cap": 0.7, "local_exempt_penalty_tags": ["宅居", "懒散"]})
	check(is_equal_approx(float(imm_co.get("secluded_local_mult", -1.0)), 2.3)
		and is_equal_approx(float(imm_co.get("secluded_invited_cap", -1.0)), 0.2)
		and is_equal_approx(float(imm_co.get("secluded_traveler_cap", -1.0)), 0.20)
		and imm_co.get("local_exempt_penalty_tags", []) == ["宅居", "懒散"],
		"R11 _coerce_immersion 校验新键范围并回退")
	check(is_equal_approx(float(Store._coerce_immersion({"secluded_local_mult": 3.5}).get("secluded_local_mult", -1.0)), 3.5),
		"R11 _coerce_immersion 接受范围内 secluded_local_mult")

	var parsed: Dictionary = Content.characters({"characters": {
		"char_ok": {"exempt_nodes": ["hakugyokurou"]},
		"char_bad_id": {"exempt_nodes": ["坏 id"]},
		"char_bad_type": {"exempt_nodes": "hakugyokurou"},
		"char_after": {"gender": "male"}}})
	check(parsed.get("characters", {}).has("char_ok") and parsed.get("characters", {}).has("char_after")
		and not parsed.get("characters", {}).has("char_bad_id")
		and not parsed.get("characters", {}).has("char_bad_type"),
		"R11 characters 白名单接收合法 exempt_nodes 并只剔除坏条目")

	var wl_nodes := {
		"kasen_palace": node_profile("secluded", 2, "", [], {"visitor_mode": "whitelist",
			"allowed_visitors": ["char_komachi_th09", "char_reimu_th06"]}),
		"chireiden": node_profile("secluded", 2, "", [], {"cluster": "underworld", "visitor_mode": "whitelist",
			"allowed_visitors": ["char_reimu_th06", "char_marisa_th06"]}),
		"hakurei_shrine": node_profile("open", 5),
		"human_village": node_profile("open", 5, "village"),
	}
	var wl_people := {
		"char_kasen": person("kasen_palace", 1),
		"char_reimu_th06": person("hakurei_shrine", 0),
		"char_outsider": person("human_village", 0),
	}
	var s_wl := snap("kasen_palace", "", "outdoor", "public", "", wl_people, wl_nodes, {}, {}, {}, 5, 600)
	check(Rules.presence_of("char_outsider", wl_people.char_outsider, s_wl) == "inaccessible",
		"R11 华扇宫白名单拦截非白名单 T0 外地人")
	check(Rules.presence_of("char_reimu_th06", wl_people.char_reimu_th06, s_wl) == "traveler",
		"R11 华扇宫放行原著白名单访客")
	var p_wl: Dictionary = Rules.build_pool(s_wl, bucket(), events([card("motive_ask_help", "purposeful")]))
	has_row(p_wl, "motive_ask_help", "char_kasen", "R11 华扇宫本地人放行")
	has_row(p_wl, "motive_ask_help", "char_reimu_th06", "R11 华扇宫白名单访客进池")
	no_row(p_wl, "motive_ask_help", "char_outsider", "R11 华扇宫非白名单拦截")
	var p_wl2: Dictionary = Rules.build_pool(snap("chireiden", "", "outdoor", "public", "",
		wl_people, wl_nodes, {}, {}, {}, 5, 600), bucket(), events([card("motive_ask_help", "purposeful")]))
	no_row(p_wl2, "motive_ask_help", "char_outsider", "R11 地灵殿白名单拦截非白名单 T0 外地人")

	var hm_nodes := {
		"hieda_residence": node_profile("secluded", 5, "village", ["char_akyuu"],
			{"local_mult": 2.6, "traveler_cap": 0.30}),
		"bamboo_forest_of_the_lost": node_profile("secluded", 3, "", [], {"traveler_cap": 0.25}),
	}
	var s_hm := snap("hieda_residence", "", "outdoor", "public", "",
		{"char_akyuu": person("suzunaan", 5)}, hm_nodes, {}, {}, {}, 5, 600)
	var p_hm: Dictionary = Rules.build_pool(s_hm, bucket(), events([card("motive_ask_help", "purposeful")]))
	var row_hm: Dictionary = has_row(p_hm, "motive_ask_help", "char_akyuu", "R11 稗田邸 residents 判 local 进池")
	if not row_hm.is_empty():
		check(row_hm.get("presence", "") == "local", "R11 稗田邸 residents 标 local")
		check(is_equal_approx(float(row_hm.get("weight", 0.0)), 7.8),
			"R11 稗田邸 local_mult=2.6 加权（10×0.3×2.6）")
	var p_bam: Dictionary = Rules.build_pool(snap("bamboo_forest_of_the_lost", "", "outdoor", "public", "",
		{"char_mokou_th06": person("bamboo_forest_of_the_lost", 2)}, hm_nodes, {}, {}, {}, 5, 600),
		bucket(), events([card("motive_ask_help", "purposeful")]))
	var row_bam: Dictionary = has_row(p_bam, "motive_ask_help", "char_mokou_th06", "R11 竹林本地人进池")
	if not row_bam.is_empty():
		check(is_equal_approx(float(row_bam.get("weight", 0.0)), 6.9),
			"R11 竹林默认 secluded_local_mult=2.3 加权（10×0.3×2.3）")

	var many_people := {"char_akyuu": person("suzunaan", 5)}
	for i: int in 10:
		many_people["char_trav_%d" % i] = person("human_village", 5)
	var p_cap: Dictionary = Rules.build_pool(snap("hieda_residence", "", "outdoor", "public", "",
		many_people, hm_nodes, {}, {}, {}, 5, 600), bucket(),
		events([card("motive_ask_help", "purposeful")], 0.0))
	var trav_total := 0.0
	var local_total := 0.0
	for row: Dictionary in p_cap.get("rows", []):
		if row.get("card", {}).get("id", "") != "motive_ask_help":
			continue
		if row.get("presence", "") == "traveler":
			trav_total += float(row.get("weight", 0.0))
		elif row.get("presence", "") == "local":
			local_total += float(row.get("weight", 0.0))
	var trav_limit: float = (0.30 / 0.70) * local_total
	check(trav_total > 0.0 and trav_total <= trav_limit + 0.0001,
		"R11 稗田邸 traveler_cap=0.30 分桶封顶（%.4f ≤ %.4f）" % [trav_total, trav_limit])

	var inv_people := {"char_akyuu": person("suzunaan", 5)}
	var close_ids: Array = []
	for i: int in 5:
		var cid := "char_inv_%d" % i
		close_ids.append(cid)
		inv_people[cid] = person("human_village", 5, ["char_akyuu"])
	inv_people["char_akyuu"] = person("suzunaan", 5, close_ids)
	var p_inv: Dictionary = Rules.build_pool(snap("hieda_residence", "", "outdoor", "public", "",
		inv_people, hm_nodes, {}, {}, {}, 5, 600), bucket(),
		events([card("motive_ask_help", "purposeful")], 0.0))
	var inv_total := 0.0
	local_total = 0.0
	for row: Dictionary in p_inv.get("rows", []):
		if row.get("card", {}).get("id", "") != "motive_ask_help":
			continue
		if row.get("presence", "") == "invited":
			inv_total += float(row.get("weight", 0.0))
		elif row.get("presence", "") == "local":
			local_total += float(row.get("weight", 0.0))
	var inv_limit: float = (0.30 / 0.70) * local_total
	check(inv_total > 0.0 and inv_total <= inv_limit + 0.0001,
		"R11 稗田邸 invited_cap=0.30 分桶封顶（%.4f ≤ %.4f）" % [inv_total, inv_limit])

	var ex_nodes := {
		"hieda_residence": node_profile("secluded", 5, "village", ["char_akyuu"],
			{"local_mult": 2.6, "traveler_cap": 0.30}),
		"hakugyokurou": node_profile("secluded", 2, "", [], {"traveler_cap": 0.15}),
		"eientei": node_profile("secluded", 2, "", [], {"traveler_cap": 0.15}),
		"mayohiga": node_profile("secluded", 2),
	}
	var ex_people := {
		"char_house_local": person("hieda_residence", 5, [], true, true, false, ["宅居"]),
		"char_house_trav": person("human_village", 5, [], true, true, false, ["宅居"]),
		"char_yukari_th07": person("mayohiga", 0, [], true, true, false, ["宅居"], ["hakugyokurou"]),
		"char_akyuu": person("suzunaan", 5),
	}
	var ex_card := card("motive_ask_help", "purposeful")
	ex_card.weight_modifiers = [{"if_tag": "宅居", "op": "factor", "val": 0.4}]
	var p_ex: Dictionary = Rules.build_pool(snap("hieda_residence", "", "outdoor", "public", "",
		ex_people, ex_nodes, {}, {}, {}, 5, 600), bucket(), events([ex_card]))
	var row_hl: Dictionary = has_row(p_ex, "motive_ask_help", "char_house_local", "R11 宅居本地人进池")
	if not row_hl.is_empty():
		check(is_equal_approx(float(row_hl.get("weight", 0.0)), 7.8),
			"R11 local 豁免宅居惩罚并吃 local_mult（10×0.3×2.6）")
	var row_ht: Dictionary = has_row(p_ex, "motive_ask_help", "char_house_trav", "R11 宅居外地人进池")
	if not row_ht.is_empty():
		check(is_equal_approx(float(row_ht.get("weight", 0.0)), 0.3),
			"R11 非 local 无 exempt_nodes 仍吃宅居惩罚（10×0.3×0.4×0.25）")
	var p_ex2: Dictionary = Rules.build_pool(snap("hakugyokurou", "", "outdoor", "public", "",
		ex_people, ex_nodes, {}, {}, {}, 5, 600), bucket(), events([ex_card]))
	var row_yk: Dictionary = has_row(p_ex2, "motive_ask_help", "char_yukari_th07", "R11 紫在白玉楼进池")
	if not row_yk.is_empty():
		check(is_equal_approx(float(row_yk.get("weight", 0.0)), 0.75),
			"R11 exempt_nodes 使外地人在指定节点视同 local 豁免宅居惩罚（10×0.3×0.25）")
	var p_ex3: Dictionary = Rules.build_pool(snap("eientei", "", "outdoor", "public", "",
		ex_people, ex_nodes, {}, {}, {}, 5, 600), bucket(), events([ex_card]))
	var row_yk2: Dictionary = has_row(p_ex3, "motive_ask_help", "char_yukari_th07", "R11 紫在永远亭进池")
	if not row_yk2.is_empty():
		check(is_equal_approx(float(row_yk2.get("weight", 0.0)), 0.3),
			"R11 非 exempt_nodes 节点仍吃宅居惩罚")

	var remote_cfg := {"regions": {"eientei": "underworld"}, "visited_clusters": {},
		"lore_mobility_floor": {}, "b_base": 0.35, "m_floor": 0.1, "tag_factors": {},
		"f_tags_min": 0.5, "f_tags_max": 1.6, "cap_normal": 0.06, "cap_incident": 0.15, "related_mult": 1.5}
	var p_rem: Dictionary = Rules.build_pool(snap("eientei", "", "outdoor", "public", "",
		{"char_tewi_th08": person("eientei", 3, [], false, true, false, ["宅居"])},
		{"eientei": node_profile("secluded", 2)}, {}, {}, {}, 5, 600, {"remote": remote_cfg}),
		bucket(), events([card("motive_ask_help", "purposeful")]))
	var row_rem: Dictionary = has_row(p_rem, "motive_ask_help", "char_tewi_th08", "R11 本地人绕过偏远区压权进池")
	if not row_rem.is_empty():
		check(row_rem.get("presence", "") == "local" and row_rem.get("remote", true) == false
			and is_equal_approx(float(row_rem.get("explore", 0.0)), 1.0),
			"R11 local 不受 remote 探索衰减")
	var sc_ev := events([card("motive_ask_help", "purposeful")], 0.0)
	sc_ev.pool["stranger_cap"] = 0.0
	var p_sc: Dictionary = Rules.build_pool(snap("human_village", "", "outdoor", "public", "",
		{"char_renko": person("human_village", 5, [], false)},
		{"human_village": node_profile("open", 5, "village")}, {}, {}, {}, 5, 600),
		bucket(), sc_ev)
	var row_sc: Dictionary = has_row(p_sc, "motive_ask_help", "char_renko", "R11 开放节点本地生面孔仍进池")
	if not row_sc.is_empty():
		check(is_equal_approx(float(row_sc.get("weight", -1.0)), 0.0)
			and is_equal_approx(float(p_sc.get("scale", -1.0)), 0.0),
			"R11 开放节点 local 仍计入生面孔封顶（保持 v1.2 底层权重口径）")
	var p_sc2: Dictionary = Rules.build_pool(snap("chireiden", "", "outdoor", "public", "",
		{"char_satori_th11": person("chireiden", 2, [], false)},
		{"chireiden": node_profile("secluded", 2, "", [], {"cluster": "underworld"})}, {}, {}, {}, 5, 600),
		bucket(), sc_ev)
	var row_sc2: Dictionary = has_row(p_sc2, "motive_ask_help", "char_satori_th11", "R11 闭塞节点本地生面孔进池")
	if not row_sc2.is_empty():
		check(is_equal_approx(float(row_sc2.get("weight", 0.0)), 6.9)
			and is_equal_approx(float(p_sc2.get("scale", -1.0)), 1.0),
			"R11 闭塞节点 local 不计入生面孔封顶并吃 local_mult（10×0.3×2.3）")

	var gs := FakeGame.new()
	var db := FakeCards.new()
	db.characters = {"char_yukari_th07": {"name": "八云紫", "bind_node": "mayohiga"}}
	root.add_child(gs)
	root.add_child(db)
	var rules: Dictionary = Content.characters({"characters": {"char_yukari_th07": {"exempt_nodes": ["hakugyokurou"]}}})
	var social: Dictionary = World.social(gs, db, rules)
	check(social.get("people", {}).get("char_yukari_th07", {}).get("exempt_nodes", []) == ["hakugyokurou"],
		"R11 world.social 透传 exempt_nodes")
	gs.queue_free()
	db.queue_free()
	group("R11 r4 节点倍率/封顶/白名单、exempt_nodes 与 local 豁免")
