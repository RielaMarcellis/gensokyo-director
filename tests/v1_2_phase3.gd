extends "res://tests/phase1.gd"
## v1.2 Phase 3 十项实测的离线部分（1–4、6–8、10；5 的 connected 与 9 的实机立绘时机在运行态探针里）。
## 只调用生产入口、world.gd、store.gd、notes.gd，不复制公式。

const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const World = preload("res://mods/gensokyo_director/world.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Notes = preload("res://mods/gensokyo_director/notes.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const TasteBridge = preload("res://mods/gensokyo_director/taste_bridge.gd")
const SeasonsBase = preload("res://tests/fixtures/seasons_base.gd")
const SeasonsHot = preload("res://tests/fixtures/seasons_hot.gd")

class IncidentIdle extends Node:
	func is_incident_active() -> bool:
		return false
	func get_incident_stage() -> int:
		return 0
	func get_incident_data() -> Dictionary:
		return {"active": false, "current": {}, "resolved_history": []}

class IncidentActive extends Node:
	var data: Dictionary = {
		"active": true,
		"current": {
			"id": "inc_probe",
			"culprit_id": "char_aya_th09",
			"faction_chars": ["char_aya_th09"],
			"raider_ids": [],
			"clues": [{"node": "human_village"}, {"node": "old_hell_street"}, {"node": "human_village"}],
			"culprit_node": "chireiden",
			"start_day": 3.0,
		},
		"resolved_history": [],
	}
	func is_incident_active() -> bool:
		return true
	func get_incident_stage() -> int:
		return 2
	func get_incident_data() -> Dictionary:
		return data

func seasons_tests() -> void:
	var base := SeasonsBase.new()
	var hot := SeasonsHot.new()
	root.add_child(base)
	root.add_child(hot)
	var seq: Array[String] = []
	for day: int in [1, 30, 31, 61, 91, 121]:
		seq.append(World.season_of(hot, day))
	check(seq == ["盛夏", "盛夏", "深秋", "寒冬", "早春", "盛夏"], "item1 热挂子类基类常量：第 1/30/31/61/91/121 天")
	check(World.season_of(base, 31) == "深秋", "item1 纯本体常量表")
	var plain := Node.new()
	root.add_child(plain)
	check(World.season_of(plain, 31) == "", "item1 常量缺失时 pending 返回空串")
	base.free()
	hot.free()
	plain.free()
	group("item 1 季节常量")

func incident_tests() -> void:
	var absent := Node.new()
	root.add_child(absent)
	var off := World.incident_of(absent, 4)
	check(not off.available and not off.active and off.id == "", "item2 未装异变录：available=false、零报错")
	var idle := IncidentIdle.new()
	root.add_child(idle)
	var off2 := World.incident_of(idle, 4)
	check(off2.available and not off2.active and off2.stage == 0, "item2 已装但无异变：available=true、active=false")
	var active := IncidentActive.new()
	root.add_child(active)
	var before := JSON.stringify(active.data)
	var inc := World.incident_of(active, 4)
	check(inc.active and inc.stage == 2 and inc.id == "inc_probe", "item2 活跃异变：stage 走方法")
	check(inc.related_nodes == ["human_village", "old_hell_street", "chireiden"], "item2 related_nodes = clues[].node ∪ culprit_node")
	check(inc.age_days == 1 and inc.culprit_id == CID and inc.faction_chars == [CID], "item2 age_days 用 day - start_day")
	check(JSON.stringify(active.data) == before, "item3 get_incident_data 调用前后零污染")
	absent.free()
	idle.free()
	active.free()
	group("items 2-3 异变三接口")

func store_rollback_tests() -> void:
	fresh()
	var st := Store.new()
	st.directory = case_dir
	var s := {"records": [], "visitors": {}}
	s.records = [
		{"card": "visit", "cid": CID, "total_mins": 1440, "hist_len": 1, "day": 1},
		{"card": "visit", "cid": CID, "total_mins": 1441, "hist_len": 2, "day": 1},
		{"card": "visit", "cid": CID, "total_mins": 1442, "hist_len": 3, "day": 1,
			"taste_used": {"total_mins": 1500, "hist_len": 4},
			"rumor_used": {"total_mins": 1500, "hist_len": 4, "tag": 777}},
	]
	check(not Store.taste_recent(s, CID, 0), "item4 cooldown_visits=0 关闭饮食冷却")
	check(Store.taste_recent(s, CID, 1, false), "item4 当前待注入的这次在 skip_last=false 时计入")
	check(not Store.taste_recent(s, CID, 1, true), "item4 当前待注入签在 skip_last=true 时不计入")
	check(Store.rumor_uses(s, 777) == 1, "item4 流言使用次数由记录推出")
	st.trim(s, 1442, 3)
	check(s.records.size() == 3 and not Store.taste_recent(s, CID, 1, false), "item4 读档 trim 回滚未来 taste_used")
	check(Store.rumor_uses(s, 777) == 0, "item4 读档 trim 回滚未来 rumor_used")
	var s2 := {"records": [], "visitors": {}}
	s2.records = [
		{"card": "visit", "cid": CID, "total_mins": 1440, "hist_len": 1, "day": 1},
		{"card": "visit", "cid": CID, "total_mins": 1441, "hist_len": 2, "day": 1, "taste_used": {"total_mins": 1441, "hist_len": 2}},
		{"card": "visit", "cid": CID, "total_mins": 1442, "hist_len": 3, "day": 1},
	]
	check(Store.taste_recent(s2, CID, 1, true), "item4 上一次来访用过饮食引子 → 本次冷却")
	var sch := Host.Schedule.new()
	sch.active_rumors = [
		{"topic": " 甲 ", "source": "src", "day": 1, "holders": {CID: 1}},
		{"topic": "甲", "source": "src", "day": 1, "holders": {}},
		{"topic": "乙", "source": "src", "day": 2},
		{"topic": "", "source": "x", "day": 1},
	]
	var rs := World.rumors_of(sch)
	check(rs.size() == 2 and int(rs[0].day) == 2 and rs[1].key == "1|src|甲" and rs[1].holders == [CID], "item4 流言组合键去重与降序")
	sch.free()
	await mount()
	schedule.active_rumors = [{"topic": "远方的传闻", "source": "src", "day": 1, "holders": {CID: 1}}]
	var key := "1|src|远方的传闻"
	var tag: int = key.hash()
	var bucket := {"records": [{"card": "visit", "cid": CID, "total_mins": 1440, "hist_len": 1, "day": 1,
		"rumor_used": {"total_mins": 1440, "hist_len": 1, "tag": tag}}], "visitors": {}}
	check((director.call("_active_rumors", bucket, 1) as Array).size() == 1, "item4 未达上限的流言仍在活跃池")
	bucket.records.append({"card": "visit", "cid": CID, "total_mins": 1441, "hist_len": 2, "day": 1,
		"rumor_used": {"total_mins": 1441, "hist_len": 2, "tag": tag}})
	check((director.call("_active_rumors", bucket, 1) as Array).is_empty(), "item4 注入满次数后退出活跃池")
	group("item 4 流言疲劳、饮食冷却与回滚")

func taste_fallback_tests() -> void:
	var tb := TasteBridge.new()
	var calls: Array[String] = []
	var log_fn := func(msg: String) -> void: calls.append(msg)
	tb.refresh({CID: {"name": "射命丸文", "tags": ["爱热闹"]}}, Content.characters({"characters": {}}), log_fn)
	check(tb.health() == "fallback_only" and tb.external_mapped == 0, "item5 缺失外部库：fallback_only")
	check(calls.size() == 1 and "fallback_only" in calls[0], "item5 缺失时只记 1 条日志")
	var profile: Dictionary = tb.get_taste_profile(CID)
	check(profile is Dictionary and profile.has("likes") and profile.has("drinks"), "item5 查询只读副本含三列口径")
	check(tb.pick_social_treat(CID, "noon", "盛夏") == tb.pick_social_treat(CID, "noon", "盛夏"), "item5 同一人同一时段结果稳定")
	group("item 5 外部饮食库缺失降级")

func date_guard_tests() -> void:
	fresh()
	force()
	await mount()
	var plan := {CID: [{"node": "human_village", "start": 480, "end": 600,
		"is_player_date": true, "target_day": 1}]}
	schedule.daily_roam_plan = plan.duplicate(true)
	var before := JSON.stringify(schedule.daily_roam_plan)
	var facts := World.availability(world, schedule, [CID], 1, 480, "human_village", 300)
	check(facts.date_window and facts.blocked.get(CID) == "player_date", "item6 约定地点保护窗与角色门控")
	var promise := World.date_promise(world, schedule, CID, 1, 480)
	check("human_village" in promise and "有约" in promise, "item6 pending_promise 只读升级")
	turn()
	check(last_log_line().contains("skip M1 player_date_window"), "item6 时间窗内进入约定地点：skip M1 player_date_window")
	check(schedule.arrivals.is_empty() and records().is_empty(), "item6 保护窗内不拉走约定角色")
	check(JSON.stringify(schedule.daily_roam_plan) == before, "item6 全程零写入 is_player_date")
	check(not FileAccess.get_file_as_string(filename("state.json")).contains("is_player_date"), "item6 账本不落约定字段")
	fresh()
	force()
	await mount()
	schedule.daily_roam_plan = {CID: [{"node": "human_village", "start": 480, "end": 600,
		"is_player_date": true, "met_player": true, "target_day": 1}]}
	var done := World.availability(world, schedule, [CID], 1, 480, "human_village", 300)
	check(not done.date_window and not done.blocked.has(CID), "item6 已赴约后解除保护")
	group("item 6 正式赴约保护")

func notes_budget_tests() -> void:
	var payload := {"romance_and_memo_context": ["旧备注"], "player_action": "随意走走"}
	var pick := {"cid": CID, "name": "射命丸文", "tone": "熟人", "negative": false,
		"arrival_reason": "由".repeat(36),
		"card": {"id": "probe_card", "type": "visitor_arrival", "appointment": false,
			"director_note": "{char_name}来串门。\n{pending_promise}\n{arrival_reason}"}}
	var ctx := {"day": 1, "time_slot": "noon", "indoor_state": "outdoor",
		"world_hook": "长".repeat(71), "taste_hook": "味".repeat(71),
		"date_promise": "今天20:00在神社与玩家有约"}
	var out := Notes.compose(payload, pick, [], {}, ctx)
	var text: String = out.payload.romance_and_memo_context.back()
	var delta: int = JSON.stringify(out.payload).length() - JSON.stringify(payload).length()
	check(delta <= 650, "item7 650 字硬预算：增量=" + str(delta))
	check(not text.contains("长".repeat(71)) and not text.contains("味".repeat(71)), "item7 超预算 world/taste hook 整行省略")
	check(not text.contains("由".repeat(36)), "item7 超 35 字来访理由整句省略")
	check("今天20:00在神社" in text and "尚未了结的约定" in text, "item7 pending_promise 优先命中正式约定")
	check(out.payload.player_action == "随意走走" and out.payload.romance_and_memo_context[0] == "旧备注", "item7 原协议保留")
	var ctx2 := {"day": 1, "time_slot": "noon", "indoor_state": "outdoor",
		"world_hook": "长".repeat(69) + "。", "taste_hook": ""}
	var out2 := Notes.compose(payload, pick, [], {}, ctx2)
	var text2: String = out2.payload.romance_and_memo_context.back()
	check(text2.contains("长".repeat(69)), "item7 恰好 70 字的 hook 仍注入")
	group("item 7 650 字预算与便签")

func crowd_tests() -> void:
	fresh()
	force()
	await mount()
	var public4 := {"scene_type": "public", "portraits": {"a": 1, "b": 1, "c": 1, "d": 1}}
	var public5 := {"scene_type": "public", "portraits": {"a": 1, "b": 1, "c": 1, "d": 1, "e": 1}}
	var private2 := {"scene_type": "other_private", "portraits": {"a": 1, "b": 1}}
	var private3 := {"scene_type": "other_private", "portraits": {"a": 1, "b": 1, "c": 1}}
	check(int(director.call("_crowd_limit", public4, false)) == 5 and not director.call("_crowded", public4, false), "item10 公共区 4 人放行")
	check(director.call("_crowded", public5, false), "item10 公共区 5 人拦")
	check(int(director.call("_crowd_limit", private2, false)) == 3 and not director.call("_crowded", private2, false), "item10 私密区 2 人放行")
	check(director.call("_crowded", private3, false), "item10 私密区 3 人拦")
	check(int(director.call("_crowd_limit", public4, true)) == 3 and director.call("_crowded", private3, true), "item10 亲密回合一律按私密档")
	fresh()
	force()
	await mount()
	world.active_portraits = {"a": 1, "b": 1, "c": 1, "d": 1, "e": 1}
	turn()
	check(last_log_line().contains("R6 crowded") and records().is_empty(), "item10 公共区 5 人实测 skip R6 crowded")
	fresh()
	force()
	world.current_sub_spot = "私宅主卧"
	await mount()
	world.active_portraits = {"a": 1, "b": 1, "c": 1}
	turn()
	check(last_log_line().contains("R6 crowded") and records().is_empty(), "item10 私宅主卧 3 人实测 skip R6 crowded")
	fresh()
	config({"allow_intimacy_visitor": true, "debug_force_next": true, "debug_card_id": VISIT, "frequency": "medium"})
	world.lover_ids = [CID]
	world.current_sub_spot = "私宅主卧"
	await mount()
	world.active_portraits = {"a": 1, "b": 1}
	pb()
	gs({"narrative": "门外传来脚步声。", "family_updates": {"reproductive_intimacy": true}})
	check(records().size() == 1 and director.get("_pending_pick").get("soft_move") == true, "item9/10 亲密回合伴侣放行并标记 SOFT_CAST")
	var soft := pb()
	var text: String = soft.romance_and_memo_context.back()
	check("cast_sync_cast" in text and CID in text and "门外" in text, "item9 SOFT_CAST 只写门外征兆并列出门外伴侣 ID")
	check(not text.contains("若聊得顺") and not text.contains("偏好「"), "item9 亲密回合不拼流言/饮食钩子")
	fresh()
	config({"allow_intimacy_visitor": true, "debug_force_next": true, "debug_card_id": VISIT, "frequency": "medium"})
	world.lover_ids = [CID]
	world.current_sub_spot = "私宅主卧"
	await mount()
	world.active_portraits = {"a": 1, "b": 1, "c": 1}
	pb()
	gs({"narrative": "门外传来脚步声。", "family_updates": {"reproductive_intimacy": true}})
	check(last_log_line().contains("R6 crowded") and records().is_empty(), "item10 亲密回合 3 人按私密档拦")
	group("items 9-10 拥挤分档与 SOFT_CAST")

func _run() -> void:
	OS.add_logger(diagnostics)
	suite_dir = "res://build/phase3/v1_2-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(640, 480)
	var main := Control.new()
	root.add_child(main)
	current_scene = main
	right = VBoxContainer.new()
	right.name = "RightPanel"
	right.size = Vector2(240, 400)
	main.add_child(right)
	await seasons_tests()
	await incident_tests()
	await store_rollback_tests()
	await taste_fallback_tests()
	await date_guard_tests()
	await notes_budget_tests()
	await crowd_tests()
	check(diagnostics.errors == 0, "测试运行期间无引擎或脚本错误")
	OS.remove_logger(diagnostics)
	print("v1.2 Phase 3: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)