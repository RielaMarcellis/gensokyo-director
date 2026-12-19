extends "res://tests/phase1.gd"
## v1.5 Wave 1A 黑盒验收（Godot 4.7.2 无头）：真黑名单世界目录 + 非漫游池安全来访 + 撞车零消耗。
## 覆盖 SPEC_v1_5_WORLD_AND_DATA.md 第 6 节 W-2、W-3、W-4、W-5、W-6。逐场景打人类可读明细。

const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Adapter = preload("res://mods/gensokyo_director/world.gd")
const ENTRY2 = "res://mods/autoloads/GensokyoDirector.gd"

## 带 locations 的假 CardDB：模拟宿主动态发现第三方新地图。
class LocCards extends Host.Cards:
	var locations: Dictionary = {}

## 支持 get_npc_node / add_future_roam_trip 的假 ScheduleManager：记录行程调用，用于验证安全来访通道。
class TripSchedule extends Host.Schedule:
	var trip_calls: Array = []
	var npc_nodes: Dictionary = {}

	func get_npc_node(cid: String) -> String:
		return str(npc_nodes.get(cid, ""))

	func add_future_roam_trip(cid: String, day: int, trip: Variant, append_mode: bool) -> void:
		var copy: Variant = (trip as Dictionary).duplicate(true) if trip is Dictionary else null
		trip_calls.append({"cid": cid, "day": day, "trip": copy, "append": append_mode})

## 会真实追加行程却拒绝到场确认的假宿主：用于验证到场未确认后的幽灵行程回滚。
class GhostTripSchedule extends TripSchedule:
	func add_future_roam_trip(cid: String, day: int, trip: Variant, append_mode: bool) -> void:
		var copy: Variant = (trip as Dictionary).duplicate(true) if trip is Dictionary else null
		trip_calls.append({"cid": cid, "day": day, "trip": copy, "append": append_mode})
		if copy is Dictionary:
			var rows: Array = daily_roam_plan.get_or_add(cid, [])
			rows.append((copy as Dictionary).duplicate(true))

	func try_sync_npc_arrival(ids: Array[String]) -> Variant:
		arrivals.append(ids.duplicate())
		return false

var trip_sm: TripSchedule

func _slot(mins: int) -> String:
	if mins < 360 or mins >= 1260:
		return "night"
	if mins < 660:
		return "morning"
	if mins < 840:
		return "noon"
	if mins < 1020:
		return "afternoon"
	return "evening"

func make_person(name: String, bind_node: String = "", domain: Array = [], home: Array = []) -> Dictionary:
	return {"name": name, "known": true, "enabled": true, "gender": "female", "close_to": [], "bind_node": bind_node,
		"is_lover": false, "agenda": [], "exempt_nodes": [], "affection": 0, "memos": 0, "deep": 0, "tags": [],
		"trait_mult": 1.0, "power_tier": 5, "domain_tags": domain, "home_nodes": home}

func make_snap(location: String, people: Dictionary, nodes: Dictionary, day: int = 1, mins: int = 480,
		spot: Variant = "", indoor: String = "outdoor", scene: String = "public") -> Dictionary:
	return {"key": "v15wa", "day": day, "mins": mins, "total": day * 1440 + mins, "hist": 1,
		"location": location, "spot": spot, "indoor_state": indoor, "scene_type": scene, "room_owner_id": "",
		"time_slot": _slot(mins), "people": people, "nodes": nodes, "immersion": Store.OPTION_DEFAULTS.immersion.duplicate(true),
		"roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {}, "played": "", "companions": [],
		"portraits": {}, "departed": [], "can_arrive": true, "reserved": {}, "intimacy_partner_only": false,
		"frequency": "medium", "hooks": [], "world": {}, "remote": {}}

# ---------------------------------------------------------------------------
# W-2：第三方新地图默认开放并正常进入抽签池
# ---------------------------------------------------------------------------
func w2_catalog() -> void:
	var db := LocCards.new()
	db.locations = {"junko_palace": {"name": "月都"}, "thwiki_suzunaan": {"name": "红魔馆书库"}, "thwiki_user_test": {}}
	db.characters = {"char_junko": {"bind_node": "junko_palace"}}
	# 模拟「无任何 node_overrides 条目的未知新节点」：先从已知覆写层剔除，仅靠运行时动态发现兜底。
	var base_nodes: Dictionary = Store.OPTION_DEFAULTS.nodes.duplicate(true)
	for nid: String in ["junko_palace", "thwiki_suzunaan", "thwiki_user_test"]:
		base_nodes.erase(nid)
	var cat: Dictionary = Adapter.build_catalog(base_nodes, ["thwiki_user_test"], db)
	for nid: String in ["junko_palace", "thwiki_suzunaan"]:
		check(cat.nodes.has(nid) and str(cat.nodes[nid].get("access")) == "open", "W-2 未知新地图默认开放 access=open：" + nid)
		check(str(cat.nodes[nid].get("visitor_mode")) == "prob" and int(cat.nodes[nid].get("max_tier", 0)) == 5, "W-2 默认档案 prob/max_tier=5：" + nid)
	check(cat.disabled.has("thwiki_user_test"), "W-2 玩家拉黑节点进入 disabled 集合（不删除条目）")
	check(cat.nodes.get("junko_palace", {}).get("residents", []) == ["char_junko"], "W-2 仅从角色卡 bind_node 自动关联 residents")
	var s := make_snap("junko_palace", {}, cat.nodes)
	check(str(Rules.node_profile(s, "junko_palace").get("access")) == "open", "W-2 build_pool 视角未知节点仍为 open")
	# 未在 48 节点表中的角色照常进抽签池
	var people := {"char_junko": make_person("纯狐", "junko_palace")}
	var s2 := make_snap("junko_palace", people, cat.nodes)
	var ev := Content.events_report({"cards": [{"id": "c_junko", "director_note": "远客自月都而来。", "when": {"ids": ["char_junko"]}}]})
	var pool := Rules.build_pool(s2, Store.new().slot("w2"), ev)
	var ids: Array = pool.rows.map(func(r: Dictionary) -> String: return str(r.get("cid", "")))
	check(not pool.rows.is_empty() and "char_junko" in ids, "W-2 未收录新地图角色正常进入抽签池（不被 48 表拦截）")
	# 拉黑清单走节点 ID 清洗：>20 字合法节点 ID 不得被短关键词上限误删。
	var long_ids: Array = Store.coerce_option("disabled_nodes", [],
		["scarlet_devil_mansion_interior", "thwiki_user_9edd3ea7c129a41e", "not a node id", "x".repeat(129)])
	check(long_ids == ["scarlet_devil_mansion_interior", "thwiki_user_9edd3ea7c129a41e"],
		"W-2 disabled_nodes 保留 >20 字合法节点 ID，剔除非法与超长项")
	var cat_long: Dictionary = Adapter.build_catalog(Store.OPTION_DEFAULTS.nodes.duplicate(true), long_ids, db)
	check(cat_long.disabled.has("scarlet_devil_mansion_interior"), "W-2 长节点 ID 经 coerce → build_catalog 成功拉黑")
	var short_words: Array = Store.coerce_option("private_sub_spot_keywords_extra", [], ["内殿", "abcdefghijklmnopqrstu"])
	check(short_words == ["内殿"], "W-2 额外私密词仍保持短关键词清洗（>20 字丢弃）")
	group("W-2 第三方新地图默认开放并入池")

# ---------------------------------------------------------------------------
# W-3：中文私密房间拦截（极简中文词，不误归属）
# ---------------------------------------------------------------------------
func w3_private() -> void:
	check(Adapter.is_private_sub_spot("私宅主卧"), "W-3 私宅主卧 → 私密")
	check(Adapter.is_private_sub_spot("私宅汤池"), "W-3 私宅汤池 → 私密")
	check(not Adapter.is_private_sub_spot(""), "W-3 主区域空串 → 非私密（大地图主区域）")
	check(not Adapter.is_private_sub_spot("神社偏院厢房") and not Adapter.is_private_sub_spot("大厅"), "W-3 公共房间 → 非私密")
	check(not Adapter.is_private_sub_spot("静海离宫内殿"), "W-3 默认词表不含「内殿」，未加词 → 非私密")
	check(Adapter.is_private_sub_spot("静海离宫内殿", ["内殿"]), "W-3 玩家配置加词「内殿」后 → 私密")
	check(Adapter.is_private_sub_spot("私宅主卧", ["内殿"]) and not Adapter.is_private_sub_spot("静海离宫正殿", ["内殿"]), "W-3 增词不外溢、不把别房误判")
	var words := Adapter.private_sub_spot_keywords(["内殿", "汤池", ""])
	check("内殿" in words and words.count("汤池") == 1 and "" not in words, "W-3 私密词表合并去重、丢空串")
	var rm_words := Adapter.private_sub_spot_keywords(["-汤池", "内殿"])
	check("汤池" not in rm_words and "内殿" in rm_words, "W-3 私密词表支持 -词 移除默认词")
	# 盲审回归：W-1 4 份 defaults JSON 语义加载 + 经 World.social() 的 Stage P1 缺键 vs 显式 "" 区分。
	var db_p1 := LocCards.new()
	db_p1.characters = {"char_nobind": {"name": "无绑定角"}, "char_locked": {"name": "显式锁死", "bind_node": ""}}
	var gs_p1 := Host.World.new()
	var soc_p1 := Adapter.social(gs_p1, db_p1, {"characters": {}, "trait_multipliers": {}})
	check(not soc_p1.people["char_nobind"].has("bind_node") and soc_p1.people["char_locked"].get("bind_node", null) == "",
		"W-4 World.social 严格区分缺 bind_node 键与显式 bind_node==\"\"")
	check(not Rules.stage_p1_should_lock(db_p1.characters["char_nobind"], "hakurei_shrine")
		and Rules.stage_p1_should_lock(db_p1.characters["char_locked"], "hakurei_shrine"),
		"W-4 Stage P1 仅锁定显式 bind_node==\"\" 不误杀缺键角色")
	# 盲审回归：局部覆写节点用 CATALOG_DEFAULT_OPEN 补底。
	var part_cat := Adapter.build_catalog({"partial_node": {"access": "open"}}, [], db_p1)
	check(str(part_cat.nodes["partial_node"].get("visitor_mode", "")) == "prob" and int(part_cat.nodes["partial_node"].get("max_tier", 0)) == 5,
		"W-2 局部覆写节点由 CATALOG_DEFAULT_OPEN 补齐缺键")
	# 盲审回归：extra_private 联动 indoor_state，且 "-词" 在 _scene_type 与 classify_indoor_state 同步生效。
	check(Adapter.Spots.classify_indoor_state("seirei_palace", "静海离宫内殿", ["内殿"]) == "indoor",
		"W-3 extra_private 词表同步驱动 indoor_state==indoor")
	check(Adapter._scene_type("测试卧室", ["-卧室"]) == "public" and Adapter.Spots.classify_indoor_state("test_node", "测试卧室", ["-卧室"]) == "unknown",
		"W-3 -卧室 同步从 _scene_type 与 classify_indoor_state 移除")
	db_p1.free()
	gs_p1.free()
	# 生产链路端到端：world.sample() 必须把配置里的额外私密词带进 scene_type。
	var gs := Host.World.new()
	gs.current_node = "seirei_palace"
	gs.current_sub_spot = "静海离宫内殿"
	var plain: Dictionary = Adapter.sample(gs)
	check(str(plain.get("scene_type")) == "public", "W-3 生产快照未加词：内殿仍为 public")
	var added: Dictionary = Adapter.sample(gs, {"private_sub_spot_keywords_extra": ["内殿"]})
	check(str(added.get("scene_type")) == "other_private", "W-3 生产快照配置加词「内殿」→ 私密室内")
	gs.free()
	group("W-3 中文私密房间判定")

# ---------------------------------------------------------------------------
# Stage P3：反应层 reach_mode（缺省 local_only / pursue 跨区 / P2 硬红线）
# ---------------------------------------------------------------------------
func p3_reach() -> void:
	var nodes: Dictionary = Store.OPTION_DEFAULTS.nodes.duplicate(true)
	var opts: Dictionary = Store.OPTION_DEFAULTS.duplicate(true)
	var bucket := {"records": [], "visitors": {}, "card_triggers": {}, "consumed_hooks": {},
		"card_until": {}, "char_until": {}, "recent_cast": [], "remote_until": -1}
	var bus := [{"hook_id": "h_reach", "char_id": "char_remilia", "types": ["promise"],
		"summary": "她记着未回的那句话。", "source": "memory", "is_promise": true}]
	var base := {"id": "rxn_reach", "title": "追访", "base_weight": 30.0, "salience": 10, "cooldown_mins": 0,
		"base_turns": 3.0, "encounter": "purposeful", "when": {"ids": ["char_remilia"], "has_promise": true},
		"director_note": "她循着未回的那句话找来。"}
	var traveler := make_person("蕾米莉亚", "scarlet_devil_mansion")
	var s := make_snap("human_village", {"char_remilia": traveler}, nodes)
	var skipped_default := {}
	var rows_default: Array = Rules.reactive_rows(s, bucket, Content.events_report({"cards": [base]}),
		opts, bus, skipped_default)
	check(rows_default.is_empty() and int(skipped_default.get("reach_local_only", 0)) == 1,
		"P3-1 反应卡缺省 reach_mode 按 local_only 拦跨区")
	var local_card: Dictionary = base.duplicate(true)
	local_card["id"] = "rxn_local"
	local_card["reach_mode"] = "local_only"
	var skipped_local := {}
	var rows_local: Array = Rules.reactive_rows(s, bucket, Content.events_report({"cards": [local_card]}),
		opts, bus, skipped_local)
	check(rows_local.is_empty() and int(skipped_local.get("reach_local_only", 0)) == 1,
		"P3-2 显式 local_only 反应卡同样拦跨区")
	var pursue_card: Dictionary = base.duplicate(true)
	pursue_card["id"] = "rxn_pursue"
	pursue_card["reach_mode"] = "pursue"
	var ev_pursue: Dictionary = Content.events_report({"cards": [pursue_card]})
	check(Rules.reactive_rows(s, bucket, ev_pursue, opts, bus).size() == 1, "P3-3 pursue 允许跨区追访")
	var domain_traveler := make_person("蕾米莉亚", "scarlet_devil_mansion", ["indoor_only"])
	var s_domain := make_snap("human_village", {"char_remilia": domain_traveler}, nodes)
	var skipped_domain := {}
	var rows_domain: Array = Rules.reactive_rows(s_domain, bucket, ev_pursue, opts, bus, skipped_domain)
	check(rows_domain.is_empty() and int(skipped_domain.get("domain_indoor", 0)) == 1,
		"P3-4 pursue 仍服从 Stage P2 空间硬红线")
	var exempt_card: Dictionary = pursue_card.duplicate(true)
	exempt_card["id"] = "rxn_exempt"
	exempt_card["ignore_time_domain"] = true
	var ev_exempt: Dictionary = Content.events_report({"cards": [exempt_card]})
	check(Rules.reactive_rows(s_domain, bucket, ev_exempt, opts, bus).size() == 1,
		"P3-5 ignore_time_domain=true 时 P2 破例放行")
	var ambient_card := {"id": "amb_reach", "title": "街头偶遇", "base_weight": 24.0, "salience": 10,
		"cooldown_mins": 0, "base_turns": 3.0, "encounter": "purposeful", "when": {"ids": ["char_remilia"]},
		"director_note": "旅人在街口停了一步。"}
	var pool: Dictionary = Rules.build_pool(s, bucket, Content.events_report({"cards": [ambient_card]}))
	check(pool.rows.size() == 1, "P3-6 ambient 环境卡不受缺省 local_only 影响（traveler 机制保留）")
	group("Stage P3 反应层跨区追访门控")

# ---------------------------------------------------------------------------
# W-4：宿主/MOD 硬锁尊重（Stage P1 100% 剔除，绝不调 add_future_roam_trip）
# ---------------------------------------------------------------------------
func w4_hardlock() -> void:
	check(Rules.stage_p1_should_lock({"bind_node": ""}, "somewhere"), "W-4 显式 bind_node 为空串 → 硬锁（TH16 阶段0 类）")
	check(Rules.stage_p1_should_lock({"bind_node": "x"}, ""), "W-4 get_npc_node==\"\" 硬锁（盛夏/夜间锁定类）")
	check(not Rules.stage_p1_should_lock({"bind_node": "scarlet"}, "scarlet"), "W-4 bind_node 非空且可到场 → 不锁")
	check(not Rules.stage_p1_should_lock({}, null), "W-4 缺 bind_node 键的普通角色 → 不锁（保护既有合成卡）")
	# build_pool 抽前剔除 hard_locked
	var people := {"char_lily": make_person("莉莉白", "")}
	var s := make_snap("human_village", people, Store.OPTION_DEFAULTS.nodes.duplicate(true))
	s.hard_locked = {"char_lily": true}
	var ev := Content.events_report({"cards": [{"id": "c_lily", "director_note": "白昼的花精。", "when": {"ids": ["char_lily"]}}]})
	var pool := Rules.build_pool(s, Store.new().slot("w4"), ev)
	check(pool.rows.is_empty() and int(pool.skipped.get("hard_locked", 0)) == 1, "W-4 build_pool 抽前 100% 剔除硬锁角色")
	# 端到端：强制抽硬锁角色也绝不请求 add_future_roam_trip
	trip_setup({}, {"char_lily": {"name": "莉莉白"}}, {"char_lily": ""}, {})
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"defaults": {"idle_share": 0, "cooldown_mins": 0},
		"cards": [{"id": "visit", "director_note": "白昼的花精。", "when": {"ids": ["char_lily"]}}]}))
	force("visit")
	await mount()
	turn()
	check(records().is_empty() and trip_sm.trip_calls.is_empty() and schedule.arrivals.is_empty(), "W-4 硬锁角色端到端绝不调用 add_future_roam_trip / try_sync，不记账")
	group("W-4 宿主/MOD 硬锁尊重")

# ---------------------------------------------------------------------------
# W-5：非漫游池安全到场与零污染（追加模式 + 强校验 trip + 畸形拦截）
# ---------------------------------------------------------------------------
func w5_safe_visit() -> void:
	# 纯函数：_build_trip 强校验合法/畸形
	var d: Node = load(ENTRY2).new()
	var good_snap := make_snap("human_village", {}, {}, 1, 480, "神社偏院")
	var trip: Dictionary = d.call("_build_trip", "human_village", good_snap, 60)
	var trip_ok: bool = str(trip.get("node")) == "human_village" and str(trip.get("reason")) == "gd_visit" and str(trip.get("sub_spot")) == "神社偏院"
	trip_ok = trip_ok and float(trip.get("start")) == 480.0 and float(trip.get("end")) == 540.0
	check(trip_ok, "W-5 trip 字段严格合法（node/start/end/sub_spot/reason）")
	var empty_node: Dictionary = d.call("_build_trip", "", good_snap, 60)
	check(empty_node.is_empty(), "W-5 空 node 畸形 trip 调用前被拦截")
	var bad_spot := make_snap("human_village", {}, {}, 1, 480, 123)
	var bad_spot_trip: Dictionary = d.call("_build_trip", "human_village", bad_spot, 60)
	check(bad_spot_trip.is_empty(), "W-5 非 String sub_spot 畸形 trip 被拦截")
	# 追加模式 + 到场核验
	var sm_probe := TripSchedule.new()
	sm_probe.npc_nodes = {"char_remilia": "scarlet_devil_mansion"}
	var r: Dictionary = d.call("_safe_arrival", sm_probe, "char_remilia", make_snap("human_village", {}, {}, 1, 480, ""), 60)
	check(sm_probe.trip_calls.size() == 1 and sm_probe.trip_calls[0].append == true, "W-5 仅以追加模式 add_future_roam_trip(..., true) 写入")
	check(sm_probe.scene_presence_overrides.get("char_remilia") is Dictionary, "W-5 到场后 scene_presence_overrides[cid] 为 Dictionary")
	# 畸形 trip 0 写入宿主
	var sm_bad := TripSchedule.new()
	d.call("_safe_arrival", sm_bad, "char_remilia", make_snap("", {}, {}, 1, 480, ""), 60)
	check(sm_bad.trip_calls.is_empty(), "W-5 畸形 trip 0 畸形行写入宿主")
	# 到场未确认：本次追加的 gd_visit 行程必须回滚，原生日程原样保留。
	var sm_ghost := GhostTripSchedule.new()
	sm_ghost.npc_nodes = {"char_remilia": "scarlet_devil_mansion"}
	sm_ghost.daily_roam_plan = {"char_remilia": [
		{"node": "scarlet_devil_mansion", "start": 900.0, "end": 960.0, "reason": "native"}]}
	var ghost: Dictionary = d.call("_safe_arrival", sm_ghost, "char_remilia",
		make_snap("human_village", {}, {}, 1, 480, ""), 60)
	var ghost_rows: Array = sm_ghost.daily_roam_plan.get("char_remilia", [])
	var no_ghost: bool = ghost_rows.size() == 1 and str((ghost_rows[0] as Dictionary).get("reason", "")) == "native"
	check(str(ghost.get("ret")) == "arrival_unconfirmed" and sm_ghost.trip_calls.size() == 1,
		"W-5 到场未确认返回 arrival_unconfirmed（已追加后回滚）")
	check(no_ghost, "W-5 到场未确认后 daily_roam_plan[cid] 零 gd_visit 残留、原生日程不改")
	sm_ghost.free()
	sm_probe.free()
	sm_bad.free()
	d.free()
	# 端到端：非漫游池角色当日合法到场，且不污染他人 schedule / bind_node
	var plan_before := {}
	trip_setup({}, {"char_remilia": {"name": "蕾米莉亚"}}, {"char_remilia": "scarlet_devil_mansion"}, plan_before)
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"defaults": {"idle_share": 0, "cooldown_mins": 0},
		"cards": [{"id": "visit", "director_note": "夜之眷属来访。", "when": {"ids": ["char_remilia"]}}]}))
	force("visit")
	await mount()
	turn()
	var got: bool = records().size() == 1 and trip_sm.trip_calls.size() == 1
	if got:
		var t: Dictionary = trip_sm.trip_calls[0].trip
		got = str(t.get("node")) == "human_village" and str(t.get("reason")) == "gd_visit" and trip_sm.trip_calls[0].append == true
	check(got, "W-5 非漫游池角色经 add_future_roam_trip(..., true) 当日合法到场并记账")
	check(trip_sm.daily_roam_plan == plan_before.duplicate(true), "W-5 其余角色 daily_roam_plan 0 改动")
	check(not cards.characters.char_remilia.has("bind_node") or str(cards.characters.char_remilia.get("bind_node")) == "", "W-5 目标角色 bind_node 0 改动")
	group("W-5 非漫游池安全到场与零污染")

# ---------------------------------------------------------------------------
# W-6：撞车不抢人与零消耗
# ---------------------------------------------------------------------------
func w6_conflict() -> void:
	var plan := {"char_remilia": [{"node": "scarlet_devil_mansion", "start": 420.0, "end": 900.0, "concluded": false}]}
	check(Adapter.has_native_conflict(plan, "char_remilia", "human_village", 480, 1), "W-6 当前时刻原生外部行程 → 判定撞车")
	check(not Adapter.has_native_conflict(plan, "char_remilia", "scarlet_devil_mansion", 480, 1), "W-6 同节点不算撞车")
	check(not Adapter.has_native_conflict(plan, "char_remilia", "human_village", 300, 1), "W-6 窗口外不算撞车")
	check(not Adapter.has_native_conflict(plan, "char_other", "human_village", 480, 1), "W-6 他人行程不算撞车")
	# _safe_arrival 撞车：不强拉、不写宿主
	var d: Node = load(ENTRY2).new()
	var sm := TripSchedule.new()
	sm.npc_nodes = {"char_remilia": "scarlet_devil_mansion"}
	sm.daily_roam_plan = plan.duplicate(true)
	var r: Dictionary = d.call("_safe_arrival", sm, "char_remilia", make_snap("human_village", {}, {}, 1, 480, ""), 60)
	check(str(r.get("ret")) == "conflict" and sm.trip_calls.is_empty(), "W-6 撞车时到访通道返回 conflict 且不改写宿主日程")
	sm.free()
	d.free()
	# 端到端：撞车回合不抢人、不记账、不进冷却、不扣保底
	trip_setup({}, {"char_remilia": {"name": "蕾米莉亚"}}, {"char_remilia": "scarlet_devil_mansion"}, plan)
	var snapshot_plan := plan.duplicate(true)
	put_file(case_dir.path_join(Content.EVENTS), JSON.stringify({"defaults": {"idle_share": 0, "cooldown_mins": 0},
		"cards": [{"id": "visit", "director_note": "夜之眷属来访。", "when": {"ids": ["char_remilia"]}}]}))
	force("visit")
	await mount()
	turn()
	check(records().is_empty() and trip_sm.trip_calls.is_empty(), "W-6 撞车不抢人、不强拉、不记账")
	check(trip_sm.daily_roam_plan == snapshot_plan, "W-6 不覆盖、不删除目标原生日程行")
	check(not slot().get("char_until", {}).has("char_remilia"), "W-6 撞车不进角色冷却")
	check(Store.track_b_miss_streak(slot()) == 0, "W-6 撞车不扣保底进度（miss_streak 不变）")
	check(root.get_meta("_gensokyo_director_cfg").debug_force_next == true, "W-6 撞车零消耗：强制开关完整归还")
	group("W-6 撞车不抢人与零消耗")

# ---------------------------------------------------------------------------
# 组装：替换为 TripSchedule / LocCards，保留 phase1 的 bus/world 与隔离目录
# ---------------------------------------------------------------------------
func trip_setup(locations: Dictionary, chars: Dictionary, npc: Dictionary, plan: Dictionary) -> void:
	fresh()
	schedule.free()
	var sm := TripSchedule.new()
	sm.name = "ScheduleManager"
	schedule = sm
	trip_sm = sm
	root.add_child(sm)
	sm.npc_nodes = npc
	sm.daily_roam_plan = plan
	cards.free()
	var lc := LocCards.new()
	lc.name = "CardDB"
	lc.characters = chars
	lc.locations = locations
	cards = lc
	root.add_child(lc)

func _run() -> void:
	OS.add_logger(diagnostics)
	suite_dir = "res://build/v1_5_wa/%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(DirAccess.make_dir_recursive_absolute(suite_dir) == OK, "隔离目录可写")
	w2_catalog()
	w3_private()
	p3_reach()
	await w4_hardlock()
	await w5_safe_visit()
	await w6_conflict()
	check(seen_groups == 6 and diagnostics.errors == 0, "六组均执行到底、无脚本或引擎错误")
	OS.remove_logger(diagnostics)
	print("v1.5 Wave1A: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)
