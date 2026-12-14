extends "res://tests/phase1.gd"
## 与生产入口相同：sample() 是轻采样，抽签时才叠加 social()。
const Adapter = preload("res://mods/gensokyo_director/world.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")

class Game extends Host.World:
	var char_relation_tags := {"guest":"恋人"}
	func _init() -> void:
		lover_ids = ["partner"]
		spouse_ids = ["spouse"]
	var platonic_ids := ["guest"]
	var mirror_reads := 0
	var roam_plan: Dictionary:
		get:
			mirror_reads += 1
			return {"wrong_host":[{"node":"village","start":0,"end":1440}]}

class Schedule extends Node:
	var daily_roam_plan: Variant = {}

var gs_host := Game.new()
var db := Host.Cards.new()
var sm := Schedule.new()
var rules := Content.characters({"characters":{}})

func snap() -> Dictionary:
	return Adapter.sample(gs_host).merged(Adapter.social(gs_host, db, rules))

func locations() -> void:
	for row: Array in [
		["kourindou","", "indoor","public",""], ["scarlet_devil_mansion_interior","主区域","indoor","public",""],
		["village","主区域","outdoor","public",""], ["village","我的私宅院落","outdoor","public",""],
		["mod_unknown","未收录的展台","unknown","public",""], ["village","旅笼客房","indoor","public",""],
		["village","新建的卧室","indoor","other_private",""], ["village","私宅主卧","indoor","home_bedroom",""],
		["eientei"," 铃仙的侍从居室 ","indoor","other_private","char_reisen_th08"],
		["mansion","禁忌地下室","indoor","other_private","char_flandre_th06"],
		["chireiden","地灵殿·觉的书斋","indoor","other_private","char_satori_th11"],
		["village","村中汤屋","indoor","public",""], ["village","村中汤屋·大众浴池","indoor","public_bath",""],
		["mountain","山麓秘汤野温泉","indoor","public_bath",""], ["village","村中汤屋·贷切私汤","indoor","private_bath",""],
		["village","私宅汤池","indoor","private_bath",""]]:
		gs_host.current_node = row[0]
		gs_host.current_sub_spot = row[1]
		var s := snap()
		check([s.get("indoor_state"),s.get("scene_type"),s.get("room_owner_id")] == row.slice(2), "三态、场景、房主：" + row[1])
		check(s.get("bath_same_gender") == (row[3] in ["public_bath","private_bath"]), "洗浴区不等于汤屋门厅：" + row[1])
	var owners := {}
	for room: String in Adapter.Spots.PRIVATE_ROOMS:
		if room == "私宅主卧":
			continue
		gs_host.current_sub_spot = room
		var s := Adapter.sample(gs_host)
		check(s.scene_type == "other_private" and Content.identifier(s.room_owner_id) and not owners.has(s.room_owner_id), "云端私室逐个有明确且无串位的房主：" + room)
		owners[s.room_owner_id] = true
	check(owners.size() == 15, "十五间有主私室均有映射")
	group("三态、五种场景与房主")

func clock_and_plan() -> void:
	for row: Array in [[0,"night"],[359,"night"],[360,"morning"],[659,"morning"],[660,"noon"],[839,"noon"],
		[840,"afternoon"],[1019,"afternoon"],[1020,"evening"],[1259,"evening"],[1260,"night"],[1439,"night"]]:
		gs_host.time_mins = row[0]
		check(Adapter.sample(gs_host).get("time_slot") == row[1], "分钟边界 " + str(row[0]))
	gs_host.time_mins = 480
	gs_host.current_node = "village"
	sm.daily_roam_plan = {"here":[null,{"node":"village","start":480.0,"end":600.0,"sub_spot":42,"concluded":true}],
		"left":[{"node":"village","start":0.0,"end":480.0}],"later":[{"node":"village","start":481,"end":800}],
		"away":[{"node":"elsewhere","start":480,"end":600}],"empty":[],"bad_row":1,
		"bad_min":[{"node":"village","start":null,"end":600},{"node":"village","start":"480","end":600},
			{"node":"village","start":-5,"end":600},{"node":"village","start":0,"end":1e50}, {"node":{},"start":0,"end":600}]}
	var before: Dictionary = sm.daily_roam_plan.duplicate(true)
	check(snap().get("roaming_here") == {} and snap().get("roaming_elsewhere") == {"away":true}, "仅读活动计划的节点和半开分钟区间（v1.3 过滤已结案行）")
	gs_host.day = 4.0
	gs_host.time_mins = 480.0
	check(snap().get("roaming_here") == {} and snap().get("roaming_elsewhere") == {"away":true}, "整数值浮点分钟也按在途计划加权（v1.3 过滤已结案行）")
	gs_host.time_mins = 740.0
	var integral := Adapter.sample(gs_host)
	check(integral.get("day") is int and integral.get("mins") is int and integral.get("day") == 4 and integral.get("mins") == 740, "JSON 时钟无损转为两个整数")
	for bad: Variant in [4.5, NAN, INF, -INF, null, "4", true]:
		gs_host.day = bad
		check(Adapter.sample(gs_host).is_empty(), "拒绝不可用的天数")
		gs_host.day = 4.0
		gs_host.time_mins = bad
		check(Adapter.sample(gs_host).is_empty(), "拒绝不可用的分钟")
		gs_host.time_mins = 740.0
	gs_host.time_mins = 600
	check(snap().get("roaming_here") == {"later":true}, "浮点结束分钟不再命中")
	check(sm.daily_roam_plan == before and gs_host.mirror_reads == 0, "不写日程、不读 GameState 镜像")
	sm.daily_roam_plan = null
	check(snap().get("roaming_here") == {}, "异常或空日程不凭空加权")
	root.remove_child(sm)
	check(snap().get("roaming_here") == {}, "没有 ScheduleManager 的宿主仍可读人物")
	root.add_child(sm)
	group("五时段、只读日程及读档浮点")

func persons() -> void:
	rules = Content.characters({"characters":{"guest":{"enabled":false,"gender":"male","close_to":["partner"],"agenda":["来还借走的书"],"tags":["同乡"]},
		"folded":{"gender":"male"}}})
	db.characters = {"guest":{"bind_node":"village"},"partner":{},"spouse":{},"hero":{}}
	gs_host.met_characters = ["guest"]
	gs_host.affection = {"guest":23, "hero":100}
	gs_host.char_episodic_memos = {"guest":["甲","乙"]}
	gs_host.played_canon_id = "hero"
	gs_host.current_sub_spot = "私宅汤池"
	gs_host.active_portraits = {"hero":1,"guest":2}
	var s := snap()
	var g: Dictionary = s.people.guest
	var required := {"enabled":false,"gender":"male","close_to":["partner"],"bind_node":"village","is_lover":false,
		"known":true,"affection":23,"memos":2,"tags":["同乡"],"agenda":["来还借走的书"]}
	for key: String in required:
		check(g.get(key) == required[key], "②人物契约：" + key)
	check(not s.people.has("folded"), "再完整的配置也不能复活 CardDB 已收起的人")
	check(s.people.partner.get("is_lover") == true and s.people.spouse.get("is_lover") == true and s.people.hero.get("is_lover") == false, "恋人/配偶来自宿主而非好感阈值")
	var p: Dictionary = s.people.partner
	check(p.get("enabled") == true and p.get("gender") == "female" and p.get("close_to") == [] and p.get("agenda") == [] and p.get("bind_node") == "", "无配置实时角色使用缺省值")
	var genders: Variant = s.get("present_npc_genders")
	check(genders is Array[String] and genders == ["male"], "汤池采集真实在场性别，排除主角，禁用仅影响候选")
	gs_host.active_portraits = {"hero":1}
	check(snap().get("present_npc_genders") == [], "只有主角时不过滤性别")
	gs_host.active_portraits = {"partner":1,"guest":2}
	check(snap().get("present_npc_genders") == ["female","male"], "不同性别均保留给②")
	gs_host.current_sub_spot = "村中汤屋"
	check(snap().get("present_npc_genders") == [], "门厅不是同性过滤区")
	db.characters.erase("guest")
	db.characters["folded"] = {"bind_node":"new_node"}
	var restored: Dictionary = snap().people
	check(not restored.has("guest") and restored.has("folded") and restored.folded.get("bind_node") == "new_node", "实时收起、恢复不沿用上次名单")
	gs_host.spouse_ids = []
	gs_host.spouse_id = "spouse"
	check(snap().people.spouse.is_lover, "旧单值配偶字段也可读")
	gs_host.lover_ids = ["char_reimu_th06"]
	db.characters["char_reimu_th06"] = {}
	db.characters["guest"] = {}
	var social := Adapter.social(gs_host, db, rules)
	var engine := preload("res://mods/gensokyo_director/director_engine.gd")
	check(engine.relation_of("char_reimu_th06", social.people.char_reimu_th06, "", {}) == "lover" and not social.people.guest.is_lover, "本体恋人 ID 名单直达关系档，标签或挚友不是伴侣")
	for field: String in ["affection", "char_episodic_memos", "char_deep_events"]:
		var original: Dictionary = gs_host.get(field)
		gs_host.set(field, original.merged({"guest":null}, true))
		var expected: Dictionary = social.people.duplicate()
		expected.erase("guest")
		check(Adapter.social(gs_host, db, rules).get("people") == expected, "单人脏字段不影响其他在册者：" + field)
		gs_host.set(field, original)
	check(Adapter.social(null, db, rules).is_empty() and Adapter.social(gs_host, null, rules).is_empty() and Adapter.social(gs_host, db, {"characters":[]}).is_empty(), "无宿主或非法角色表不产生部分人物池")
	group("动态在册、十项人物契约与洗浴在场性别")

func _run() -> void:
	OS.add_logger(diagnostics)
	gs_host.name = "GameState"
	sm.name = "ScheduleManager"
	db.name = "CardDB"
	for host: Node in [gs_host,sm,db]:
		root.add_child(host)
	locations()
	clock_and_plan()
	persons()
	check(seen_groups == 3 and diagnostics.errors == 0, "每组均执行到底、无脚本或引擎错误")
	OS.remove_logger(diagnostics)
	print("Batch A world: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)
