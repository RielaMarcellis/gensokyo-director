extends SceneTree
## 临时"先红"探针：验证 v1.4-engine-r2 盲审返工的 4 项源码缺陷在当前 HEAD 的真实表现。
## 仅用于开发期确认红灯，结束后删除，不入库。

const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Notes = preload("res://mods/gensokyo_director/notes.gd")

const PRES := "0123456789abcdef0123456789abcdef"
const DAY := 5
const REIMU := "char_reimu_th06"
const MARISA := "char_marisa_th06"

var seq := 0
var suite_dir := ""

func _initialize() -> void:
	call_deferred("run")

func slot_of(mins: int) -> String:
	if mins >= 1260 or mins < 360: return "night"
	if mins < 660: return "morning"
	if mins < 840: return "noon"
	if mins < 1020: return "afternoon"
	return "evening"

func person(bind_node: String, extra: Dictionary = {}) -> Dictionary:
	var p := {"name": "测试角色", "known": true, "enabled": true, "gender": "female", "close_to": [],
		"bind_node": bind_node, "is_lover": false, "agenda": [], "affection": 0, "memos": 0, "deep": 0,
		"tags": [], "trait_mult": 1.0, "power_tier": 5, "exempt_nodes": []}
	p.merge(extra, true)
	return p

func snap_at(location: String, people: Dictionary, day: int = DAY, mins: int = 480, hist: int = 1, extra: Dictionary = {}) -> Dictionary:
	var s := {"key": "r1r9", "day": day, "mins": mins, "total": day * 1440 + mins, "hist": hist,
		"location": location, "spot": "", "indoor_state": "outdoor", "scene_type": "public", "room_owner_id": "",
		"time_slot": slot_of(mins), "people": people, "nodes": Store.OPTION_DEFAULTS.nodes.duplicate(true),
		"immersion": Store.OPTION_DEFAULTS.immersion.duplicate(true), "roaming_here": {}, "roaming_elsewhere": {},
		"resting_elsewhere": {}, "played": "", "companions": [], "portraits": {}, "departed": [], "can_arrive": true,
		"reserved": {}, "intimacy_partner_only": false, "frequency": "medium", "hooks": [], "world": {}, "remote": {},
		"char_until": {}, "external_hooks": [], "ineligible": {}}
	s.merge(extra, true)
	return s

func stamp_of(day: int, mins: int, location: String, hist: int = 1) -> Dictionary:
	return {"day": day, "mins": mins, "total": day * 1440 + mins, "hist": hist, "location": location}

func fresh(tag: String) -> Store:
	seq += 1
	var st: Store = Store.new()
	st.directory = suite_dir.path_join("%02d_%s" % [seq, tag])
	st.defaults_dir = "res://build/v1_4_no_defaults"
	st.options = Store.OPTION_DEFAULTS.duplicate(true)
	return st

func empty_bucket() -> Dictionary:
	return {"records": [], "visitors": {}, "card_triggers": {}, "consumed_hooks": {},
		"card_until": {}, "char_until": {}, "recent_cast": [], "remote_until": -1}

func make_pick(card: Dictionary, cid: String, track: String = "ambient", cooldown: int = 0, hook_id: String = "") -> Dictionary:
	var pick := {"card": card, "cid": cid, "name": cid, "track": track, "budget": 4.0}
	if cooldown > 0: pick["cooldown_mins"] = cooldown
	if not hook_id.is_empty(): pick["hook_id"] = hook_id
	return pick

func rec(st: Store, b: Dictionary, stamp: Dictionary, pick: Dictionary, idle: int = 5) -> void:
	var cid: String = str(pick.get("cid", ""))
	var sources := {}
	if not cid.is_empty():
		var visitors: Dictionary = b.get("visitors", {})
		visitors[cid] = PRES
		b["visitors"] = visitors
		sources = {"sm": PRES}
	st.record(b, stamp, pick, idle, sources)

func sig(card_id: String, cid: String, when_extra: Dictionary = {}, extra: Dictionary = {}) -> Dictionary:
	var when := {"ids": [cid]}
	when.merge(when_extra, true)
	var card := {"id": card_id, "title": "专属测试卡", "track": "signature", "rarity_tier": "common",
		"cadence_tier": "short", "when": when, "director_note": "{char_name}带着一件具体的事找来。"}
	card.merge(extra, true)
	return card

func amb(card_id: String, when: Dictionary = {}, extra: Dictionary = {}) -> Dictionary:
	var card := {"id": card_id, "title": "日常测试卡", "base_weight": 24.0, "salience": 10,
		"cooldown_mins": 0, "base_turns": 3.0, "when": when.duplicate(true), "director_note": "{char_name}带来一件东西。"}
	card.merge(extra, true)
	return card

func write_text(path: String, text: String) -> bool:
	var abs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("res://") or path.begins_with("user://")) else path
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null: return false
	f.store_string(text); f.close(); return true

func base_opts() -> Dictionary:
	return Store.OPTION_DEFAULTS.duplicate(true)

func gate_opts(g: float) -> Dictionary:
	var o := base_opts(); o.track_b.gate_chance = g; return o

func run() -> void:
	suite_dir = "res://build/_repro_r2/%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(suite_dir))
	# ---- 缺陷1：tick_idle 满额停写导致驻留锁死锁 ----
	do_p1()
	# ---- 缺陷2：offstage 反应卡被 _blocked 误杀 ----
	do_p2()
	# ---- 缺陷3：_inject_hook {hook_summary} ----
	do_p3()
	# ---- 缺陷4a：无专属候选跳过 track_b_buffer ----
	do_p4a()
	# ---- 缺陷4b：损坏标记非限次卡 flush 覆盖原现场 ----
	do_p4b()
	quit(0)

func do_p1() -> void:
	var st := fresh("p1")
	var b := empty_bucket()
	var sigcard := sig("sig_p", REIMU)
	rec(st, b, stamp_of(DAY, 480, "hakurei_shrine", 1), make_pick(sigcard, REIMU, "signature", 720))
	var people := {REIMU: person("hakurei_shrine", {"name": "灵梦"})}
	for i in range(8):
		st.tick_idle(b, stamp_of(DAY, 490 + i, "hakurei_shrine", 2 + i), i)
	var s_shrine := snap_at("hakurei_shrine", people, DAY, 500, 3)
	var locked_inplace := Rules._signature_residence_locked(s_shrine, b, base_opts())
	for i in range(8, 16):
		st.tick_idle(b, stamp_of(DAY, 600 + i, "human_village", 30 + i), i)
	var ticks_len: int = (b.records.back() as Dictionary).idle_ticks.size()
	var locked_after := Rules._signature_residence_locked(s_shrine, b, base_opts())
	print("PROBE P1 tick_full_cap | inplace_locked=%s after_move_locked=%s idle_ticks=%d  => %s" % [str(locked_inplace), str(locked_after), ticks_len, "RED(死锁未解锁)" if locked_after else "GREEN(已解锁)"])

func do_p2() -> void:
	var offcard := {"id": "rxn_off", "type": "offstage", "enabled": true, "appointment": false,
		"base_weight": 30.0, "salience": 10, "cooldown_mins": 0, "base_turns": 3.0,
		"when": {"hook_types": ["promise"]}, "director_note": "远处传来一声约定。", "title": "场外约定",
		"weight_modifiers": [], "encounter": "purposeful"}
	var rep := Content.events_report({"defaults": {}, "cards": [offcard]})
	var ev := rep if not rep.has("error") else {"cards": [], "rejected": []}
	var people := {REIMU: person("hakurei_shrine", {"name": "灵梦"})}
	var s := snap_at("hakurei_shrine", people, DAY, 480, 1, {"hooks": ["答应帮灵梦整理赛钱箱的账目"]})
	var bus := Rules.hook_bus(s, empty_bucket(), base_opts())
	var rows := Rules.reactive_rows(s, empty_bucket(), ev, base_opts(), bus)
	print("PROBE P2 offstage_reactive | loaded_cards=%d bus=%d reactive_rows=%d  => %s" % [(rep.get("cards", []) as Array).size(), bus.size(), rows.size(), "RED(offstage被拦)" if rows.is_empty() else "GREEN(放行)"])

func do_p3() -> void:
	var row := {"card": {"director_note": "她带来一件事：{hook_summary}", "title": "t"}, "cid": REIMU, "hook_summary": "整理赛钱箱"}
	var outr := Rules.inject_hook(row, "整理赛钱箱")
	var note := str(outr.get("card", {}).get("director_note", ""))
	var placeholder_left := note.contains("{hook_summary}")
	print("PROBE P3 hook_summary | note=%s placeholder_left=%s  => %s" % [note, str(placeholder_left), "RED(占位符未替换)" if placeholder_left else "GREEN(已替换)"])

func do_p4a() -> void:
	var st := fresh("p4a")
	var b := empty_bucket()
	var ambcard := amb("amb_x")
	rec(st, b, stamp_of(DAY, 480, "hakurei_shrine", 1), make_pick(ambcard, REIMU, "ambient", 0))
	var ev := Content.events_report({"defaults": {}, "cards": [ambcard]})
	var people := {REIMU: person("hakurei_shrine", {"name": "灵梦"})}
	var s := snap_at("hakurei_shrine", people, DAY, 490, 2)
	var plan := Rules.plan_turn(s, b, ev, gate_opts(1.0), 0)
	# 变体：有 signature 卡但当日已用过，同地 idle=0
	var st2 := fresh("p4a2")
	var b2 := empty_bucket()
	var sigcard := sig("sig_y", REIMU)
	var ev2 := Content.events_report({"defaults": {}, "cards": [sigcard]})
	rec(st2, b2, stamp_of(DAY, 480, "hakurei_shrine", 1), make_pick(sigcard, REIMU, "signature", 720))
	var plan2 := Rules.plan_turn(snap_at("hakurei_shrine", people, DAY, 490, 2), b2, ev2, gate_opts(1.0), 0)
	print("PROBE P4a no_sig_buffer | pure_ambient_layer=%s reason=%s ; sig_used_layer=%s reason=%s  => %s" % [str(plan.get("layer")), str(plan.get("reason", "")), str(plan2.get("layer")), str(plan2.get("reason", "")), "GREEN(无候选回ambient)" if str(plan.get("layer")) == "ambient" else "RED(被buffer拦)"])

func do_p4b() -> void:
	var st := fresh("p4b")
	var key := "1".repeat(32)
	var slot_doc := {"records": [], "visitors": {}, "opening_ticks": {}, "visited_nodes": {},
		"card_triggers": {"sig_once": "tampered"}, "consumed_hooks": {}}
	write_text(st.directory.path_join(Store.STATE), JSON.stringify({"version": 1, "worlds": {key: slot_doc}}))
	st.load_state()
	var disk1: Variant = JSON.parse_string(FileAccess.get_file_as_string(st.directory.path_join(Store.STATE)))
	var dct1: Variant = null
	var flag1 := false
	if disk1 is Dictionary and (disk1.get("worlds", {}) as Dictionary).get(key, {}) is Dictionary:
		var wd: Dictionary = disk1.worlds[key]
		dct1 = wd.get("card_triggers")
		flag1 = wd.get("card_triggers_corrupt", false) == true
	# 非限次卡触发一次 record，观察是否覆盖原现场
	var bucket: Dictionary = st.slot(key)
	var ambcard := amb("amb_z")
	rec(st, bucket, stamp_of(DAY, 480, "hakurei_shrine", 1), make_pick(ambcard, REIMU, "ambient", 0))
	var disk2: Variant = JSON.parse_string(FileAccess.get_file_as_string(st.directory.path_join(Store.STATE)))
	var dct2: Variant = null
	if disk2 is Dictionary and (disk2.get("worlds", {}) as Dictionary).get(key, {}) is Dictionary:
		dct2 = (disk2.worlds[key] as Dictionary).get("card_triggers")
	print("PROBE P4b corrupt_flush | disk_after_load=%s flag=%s ; disk_after_nonlimit_record=%s  => %s" % [str(dct1), str(flag1), str(dct2), "RED(原现场被覆盖)" if str(dct1) == "{}" else "GREEN(原现场保留)"])
