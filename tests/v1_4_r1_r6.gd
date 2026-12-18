extends SceneTree
## v1.4-engine-r2 R1–R6 黑盒逐场景验收（Godot 4.7.2 无头模式）。
## 夹具卡全部先通过 Content.events_report 真实解析；引擎与存储直接调用真实实现。

const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Notes = preload("res://mods/gensokyo_director/notes.gd")
const Host = preload("res://tests/host.gd")
const Director = preload("res://mods/autoloads/GensokyoDirector.gd")

const PRES := "0123456789abcdef0123456789abcdef"
const DAY := 5
const PCK_PATH := "res://dist/gensokyo_director.pck"
const BASE_COMMIT := "ce9b1c7"
const REIMU := "char_reimu_th06"
const MARISA := "char_marisa_th06"
const RENKO := "char_renko"
const LOVE_NOTE := "{char_name}带着一件具体的事找来，只提最贴合当下的一条线索，把接话留给玩家。"
const AMB_NOTE := "{char_name}带着一件具体的东西找来。"
const RUNTIME_FILES := [
	"mods/autoloads/GensokyoDirector.gd",
	"mods/gensokyo_director/director_content.gd",
	"mods/gensokyo_director/director_engine.gd",
	"mods/gensokyo_director/director_ui.gd",
	"mods/gensokyo_director/indoor_spots_v1_1.gd",
	"mods/gensokyo_director/notes.gd",
	"mods/gensokyo_director/store.gd",
	"mods/gensokyo_director/taste_bridge.gd",
	"mods/gensokyo_director/taste_fallback_db.gd",
	"mods/gensokyo_director/world.gd",
	"modmeta/mod.json",
]
const DEFAULT_PATHS := [
	"mods/gensokyo_director/defaults/gensokyo_director_characters.json",
	"mods/gensokyo_director/defaults/gensokyo_director_events.json",
]
const DEFAULT_SOURCES := [
	"research/gensokyo_director_characters_v1.1_public.json",
	"research/gensokyo_director_events_v1.1_public.json",
]
const TEMPLATE_PATH := "mods/gensokyo_director/defaults/narrative_templates.json"
const RUNTIME_DEFAULT_PATHS := [
	"mods/gensokyo_director/defaults/taste_fallback_db.json",
	"mods/gensokyo_director/defaults/indoor_spots.json",
	"mods/gensokyo_director/defaults/node_overrides.json",
	"mods/gensokyo_director/defaults/room_owners.json",
]

class ErrorCounter extends Logger:
	var errors := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors += 1

class NameProbe extends "res://mods/autoloads/GensokyoDirector.gd":
	func _name_for(cid: String) -> String:
		return {"char_reimu_th06": "博丽灵梦", "char_marisa_th06": "雾雨魔理沙"}.get(cid, cid)

var checks: int = 0
var failures: int = 0
var group_before: int = 0
var groups: int = 0
var scenes_pass: int = 0
var scenes_fail: int = 0
var scenes_pending: int = 0
var suite_dir: String = ""
var dir_seq: int = 0
var diagnostics := ErrorCounter.new()
var pck_cache: Dictionary = {}
var _host_bus: Node = null
var _host_cards: Node = null
var _host_world: Node = null
var _host_schedule: Node = null
var _host_director: Node = null

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func scene(ok: bool, id: String, title: String, input_text: String, actual: String) -> void:
	if ok:
		scenes_pass += 1
		print("SCENE %s PASS | %s | 输入: %s | 实测: %s" % [id, title, input_text, actual])
	else:
		scenes_fail += 1
		print("SCENE %s FAIL | %s | 输入: %s | 实测: %s" % [id, title, input_text, actual])

func pending_scene(id: String, title: String, reason: String) -> void:
	scenes_pending += 1
	print("SCENE %s PENDING | %s | 原因: %s" % [id, title, reason])

func group(label: String) -> void:
	var delta: int = failures - group_before
	groups += 1
	print("%s %s (checks=%d, failures=%d)" % ["PASS" if delta == 0 else "FAIL", label, checks, delta])
	group_before = failures

# ---------------------------------------------------------------------------
# 夹具辅助
# ---------------------------------------------------------------------------

func sig(card_id: String, cid: String, when_extra: Dictionary = {}, extra: Dictionary = {}) -> Dictionary:
	var when := {"ids": [cid]}
	when.merge(when_extra, true)
	var card := {"id": card_id, "title": "专属测试卡", "track": "signature", "rarity_tier": "common",
		"cadence_tier": "short", "when": when, "director_note": LOVE_NOTE}
	card.merge(extra, true)
	return card

func amb(card_id: String, when: Dictionary = {}, extra: Dictionary = {}) -> Dictionary:
	var card := {"id": card_id, "title": "日常测试卡", "base_weight": 24.0, "salience": 10,
		"cooldown_mins": 0, "base_turns": 3.0, "when": when.duplicate(true), "director_note": AMB_NOTE}
	card.merge(extra, true)
	return card

func report(cards: Array, defaults: Dictionary = {}) -> Dictionary:
	return Content.events_report({"defaults": defaults, "cards": cards})

func events_for(cards: Array, label: String = "") -> Dictionary:
	var rep := report(cards)
	var ok: bool = not rep.has("error") and rep.get("rejected", []).is_empty()
	check(ok, "夹具事件包可加载 %s" % label)
	if not ok:
		print("  fixture reject: ", JSON.stringify(rep.get("rejected", rep)))
		return {"pool": Content.POOL.duplicate(true), "cards": [], "rejected": []}
	return rep

func card_by(ev: Dictionary, id: String) -> Dictionary:
	for cv: Variant in ev.get("cards", []):
		if cv is Dictionary and str(cv.get("id", "")) == id:
			return cv
	return {}

func row_ids(rows: Array) -> Array:
	var out: Array = []
	for rv: Variant in rows:
		var r: Dictionary = rv
		var c: Dictionary = r.get("card", {})
		out.append(str(c.get("id", "")))
	return out

func base_opts() -> Dictionary:
	return Store.OPTION_DEFAULTS.duplicate(true)

func gate_opts(gate: float) -> Dictionary:
	# v1.4-r3：空签槽与卡片同池一次抽取。gate=1.0 等价空签权重 0；gate=0.0 等价极高空签权重。
	var o := base_opts()
	o.track_b.nothing_weight = 0.0 if gate >= 1.0 else (1000000000.0 if gate <= 0.0 else (1.0 - gate) * 100.0)
	o.track_b.nothing_weight_floor = 0.0 if gate >= 1.0 else o.track_b.nothing_weight
	o.track_b.rest_mult = 1.0
	o.track_b.pity_div = 1.0
	return o

func person(bind_node: String, extra: Dictionary = {}) -> Dictionary:
	var p := {"name": "测试角色", "known": true, "enabled": true, "gender": "female", "close_to": [],
		"bind_node": bind_node, "is_lover": false, "agenda": [], "affection": 0, "memos": 0, "deep": 0,
		"tags": [], "trait_mult": 1.0, "power_tier": 5, "exempt_nodes": []}
	p.merge(extra, true)
	return p

func slot_of(mins: int) -> String:
	if mins >= 1260 or mins < 360:
		return "night"
	if mins < 660:
		return "morning"
	if mins < 840:
		return "noon"
	if mins < 1020:
		return "afternoon"
	return "evening"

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

func fresh_store(tag: String) -> Store:
	dir_seq += 1
	var st: Store = Store.new()
	st.directory = suite_dir.path_join("%02d_%s" % [dir_seq, tag])
	st.defaults_dir = "res://build/v1_4_no_defaults"
	st.options = base_opts()
	return st

func empty_bucket() -> Dictionary:
	return {"records": [], "visitors": {}, "card_triggers": {}, "consumed_hooks": {},
		"card_until": {}, "char_until": {}, "recent_cast": [], "remote_until": -1}

func make_pick(card: Dictionary, cid: String, track: String = "ambient", cooldown: int = 0, hook_id: String = "") -> Dictionary:
	var pick := {"card": card, "cid": cid, "name": cid, "track": track, "budget": 4.0}
	if cooldown > 0:
		pick["cooldown_mins"] = cooldown
	if not hook_id.is_empty():
		pick["hook_id"] = hook_id
	return pick

func rec(st: Store, b: Dictionary, stamp: Dictionary, pick: Dictionary, idle: int = 5) -> void:
	var cid: String = str(pick.get("cid", ""))
	var sources := {}
	if not cid.is_empty():
		var visitors: Dictionary = b.get("visitors", {})
		visitors[cid] = PRES
		b["visitors"] = visitors
		sources = {"sm": PRES}
	var ok: bool = st.record(b, stamp, pick, idle, sources)
	var pc: Dictionary = pick.get("card", {})
	check(ok, "记录写入 records: %s" % str(pc.get("id", "?")))

func write_text(path: String, text: String) -> bool:
	var abs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("res://") or path.begins_with("user://")) else path
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true

func write_external(st: Store, text: String) -> void:
	check(write_text(st.directory.path_join(Store.EXTERNAL_HOOKS), text), "写入外部信箱夹具")

func _host_cleanup() -> void:
	for node: Variant in [_host_director, _host_bus, _host_world, _host_schedule, _host_cards]:
		if is_instance_valid(node):
			node.free()
	_host_director = null
	_host_bus = null
	_host_world = null
	_host_schedule = null
	_host_cards = null

func _host_fresh(tag: String) -> String:
	_host_cleanup()
	_host_cards = Host.Cards.new()
	_host_cards.name = "CardDB"
	root.add_child(_host_cards)
	dir_seq += 1
	var case_dir: String = suite_dir.path_join("s7_%02d_%s" % [dir_seq, tag])
	check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(case_dir)) == OK, "S7 建立隔离目录 " + tag)
	_host_bus = Host.Bus.new()
	_host_bus.name = "ModManagerUI"
	root.add_child(_host_bus)
	_host_world = Host.World.new()
	_host_world.name = "GameState"
	root.add_child(_host_world)
	_host_schedule = Host.Schedule.new()
	_host_schedule.name = "ScheduleManager"
	root.add_child(_host_schedule)
	return case_dir

func _host_populate(cards: Dictionary) -> void:
	_host_cards.characters = cards
	var met: Array = []
	var first := {}
	var aff := {}
	var memos := {}
	var deep := {}
	for cid: Variant in cards:
		var key: String = str(cid)
		met.append(key)
		first[key] = 1
		aff[key] = 0
		memos[key] = []
		deep[key] = 0
	_host_world.met_characters = met
	_host_world.first_met_day = first
	_host_world.affection = aff
	_host_world.char_episodic_memos = memos
	_host_world.char_deep_events = deep

func _host_config(case_dir: String, options: Dictionary) -> void:
	check(write_text(case_dir.path_join(Store.CONFIG), JSON.stringify({"options": options})), "S7 写入配置")

func _host_events(case_dir: String, cards: Array) -> void:
	check(write_text(case_dir.path_join(Content.EVENTS), JSON.stringify({"defaults": {}, "cards": cards})), "S7 写入事件夹具")

func _host_mount(case_dir: String) -> void:
	_host_director = Director.new()
	_host_director.name = "GensokyoDirector"
	_host_director.get("_store").directory = case_dir
	_host_director.get("_store").defaults_dir = "res://build/no_defaults"
	root.add_child(_host_director)
	await process_frame
	await process_frame
	await process_frame

func _host_pb() -> Dictionary:
	return _host_bus.hooks.pb[1].call({"player_action": "随意走走", "romance_and_memo_context": ["别的备注"], "affection_deltas": {}}, "随意走走")

func _host_gs(data: Dictionary = {"narrative": "远处传来一阵脚步声。"}) -> void:
	_host_bus.hooks.gs[1].call(data)

func _host_last_log(case_dir: String) -> String:
	var lines: Array = _read_norm(case_dir.path_join(Store.LOGFILE)).strip_edges().split("\n", false)
	return "" if lines.is_empty() else str(lines[-1])

func blocked_reason(s: Dictionary, b: Dictionary, card: Dictionary, cid: String, p: Dictionary, bus: Variant = null) -> String:
	return Rules._blocked(s, b, card, cid, p, Rules.bath_genders(s), bus)

func _read_norm(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text().replace("\r\n", "\n")

func _disk_slot(path: String, key: String) -> Dictionary:
	var doc: Variant = JSON.parse_string(_read_norm(path))
	if doc is Dictionary and doc.get("worlds") is Dictionary:
		var worlds: Dictionary = doc.worlds
		if worlds.get(key) is Dictionary:
			return worlds[key]
	return {}

# ---------------------------------------------------------------------------
# R1 三层隔离 + 同卡限次 + 原地不刷新 + 离开 3 回合再回刷新
# ---------------------------------------------------------------------------

func _r1() -> void:
	var p_reimu := person("hakurei_shrine", {"name": "灵梦"})
	var p_marisa := person("hakurei_shrine", {"name": "雾雨魔理沙"})
	var people := {REIMU: p_reimu, MARISA: p_marisa}
	var rxn_promise := amb("rxn_promise", {"ids": [REIMU], "has_promise": true, "hook_types": ["promise"]}, {"base_weight": 30.0})
	var sig_reimu_a := sig("sig_reimu_a", REIMU, {"locations": ["hakurei_shrine"]})
	var sig_marisa_b := sig("sig_marisa_b", MARISA, {"locations": ["hakurei_shrine"]})
	var amb_visit := amb("amb_visit")
	var amb_off := amb("amb_offstage", {}, {"type": "offstage", "director_note": "街角的收摊铃响了一声，远处有人收了摊。"})
	var off_ev := events_for([amb_off], "R1-off")
	var off_card := card_by(off_ev, "amb_offstage")
	var ev := events_for([rxn_promise, sig_reimu_a, sig_marisa_b, amb_visit], "R1")
	var opts := gate_opts(1.0)
	var prompt := ["答应帮灵梦整理赛钱箱的账目"]
	var b1 := empty_bucket()
	var st1 := fresh_store("r1_1a")
	var s1 := snap_at("hakurei_shrine", people, DAY, 480, 1, {"hooks": prompt})
	var bus1 := Rules.hook_bus(s1, b1, opts)
	var before := failures
	check(bus1.size() == 1, "R1-1a 记忆钩子进入信号池")
	if bus1.size() == 1:
		check(str(bus1[0].get("char_id", "")) == REIMU, "R1-1a 钩子归属灵梦")
		check(str(bus1[0].get("hook_id", "")).begins_with("memory_"), "R1-1a 记忆钩子 ID 前缀")
		check("promise" in bus1[0].get("types", []), "R1-1a 钩子类型含 promise")
		check(bus1[0].get("is_promise", false) == true, "R1-1a 钩子 is_promise=true")
	var plan1 := Rules.plan_turn(s1, b1, ev, opts, 0)
	check(str(plan1.get("layer", "")) == "reactive", "R1-1a 第一层命中 reactive")
	var pick1: Dictionary = {}
	if plan1.get("pick") is Dictionary:
		pick1 = plan1.pick
		var card1: Dictionary = pick1.get("card", {})
		check(str(card1.get("id", "")) == "rxn_promise", "R1-1a 选中追问卡")
		check(str(pick1.get("track", "")) == "reactive", "R1-1a pick.track=reactive")
		check(str(pick1.get("cid", "")) == REIMU, "R1-1a pick.cid=灵梦")
		check(str(card1.get("director_note", "")).contains("答应帮灵梦整理赛钱箱的账目。"), "R1-1a 钩子摘要注入 note")
		check(not str(card1.get("director_note", "")).contains("钩子线索"), "R1-1a 注入不再带元词汇前缀")
		rec(st1, b1, stamp_of(DAY, 480, "hakurei_shrine", 1), pick1)
	var hid1 := str(plan1.get("hook_id", ""))
	check(b1.records.size() == 1 and str(b1.records[0].get("track", "")) == "reactive", "R1-1a 记录 track=reactive")
	check(Store.today(b1, DAY) == 0, "R1-1a 第一层不占第三层当日额度")
	check(b1.consumed_hooks.has(hid1), "R1-1a 已消费钩子落账")
	if b1.consumed_hooks.has(hid1):
		var ch: Dictionary = b1.consumed_hooks[hid1]
		check(int(ch.total_mins) == 7680 and int(ch.hist_len) == 1, "R1-1a consumed_hooks 时间戳 7680/1")
	var tr1: Array = b1.card_triggers.get("rxn_promise", [])
	check(tr1.size() == 1, "R1-1a card_triggers 记录 1 次")
	check(Rules.reactive_rows(s1, b1, ev, opts).is_empty(), "R1-1a 第一层当日达 daily_cap=1 后不再出卡")
	scene(failures == before, "R1-1a", "激活钩子优先进第一层且计入消费账本",
		"广场晨 480，灵梦+魔理沙，memory_hooks=答应帮灵梦整理赛钱箱的账目",
		"layer=%s card=%s hook_id=%s today_ambient=%d consumed=%s" % [str(plan1.get("layer", "")), str(pick1.get("card", {}).get("id", "")), hid1, Store.today(b1, DAY), str(b1.consumed_hooks.get(hid1, {}))])

	# R1-1b/1c：第一层已限额后让位第二层；好感是持续状态，不再伪造信号钩子
	var p_marisa_neg := person("hakurei_shrine", {"name": "雾雨魔理沙", "affection": -1})
	var s2 := snap_at("hakurei_shrine", {REIMU: p_reimu, MARISA: p_marisa_neg}, DAY, 500, 2, {"hooks": prompt})
	var bus2 := Rules.hook_bus(s2, b1, opts)
	before = failures
	check(bus2.is_empty(), "R1-1b 负好感不再伪造信号钩子")
	check(Rules.reactive_rows(s2, b1, ev, opts, bus2).is_empty(), "R1-1b 无信号钩子时第一层不出卡")
	check(not Rules._signature_daily_used(b1, "sig_reimu_a", DAY), "R1-1b 专属卡当日未使用")
	check(Rules.pace_block_cfg(5, 0, "medium", opts) == "", "R1-1b 节奏门槛已满足")
	var plan2 := Rules.plan_turn(s2, b1, ev, opts, 5)
	var plan2_id := str(plan2.get("pick", {}).get("card", {}).get("id", ""))
	check(str(plan2.get("layer", "")) == "signature", "R1-1b 第一层无信号后落入第二层")
	check(plan2_id == "sig_marisa_b", "R1-1b 灵梦在角色冷却，抽中魔理沙专属卡")
	scene(failures == before, "R1-1b", "第一层已用满/无信号后让位第二层且不挤占其额度",
		"神社 500/hist2，灵梦有 char_until=7860，魔理沙好感 -1，memory_hooks 已消费",
		"bus=%s layer=%s picked=%s" % [str(bus2.size()), str(plan2.get("layer", "")), plan2_id])

	# R1-2：同卡同日不重复
	var b2 := empty_bucket()
	var st2 := fresh_store("r1_2")
	var sA := snap_at("hakurei_shrine", people, DAY, 480, 1)
	var planA := Rules.plan_turn(sA, b2, ev, opts, 0)
	var first_id := str(planA.get("pick", {}).get("card", {}).get("id", ""))
	var other_id := "sig_marisa_b" if first_id == "sig_reimu_a" else "sig_reimu_a"
	before = failures
	check(str(planA.get("layer", "")) == "signature", "R1-2 首抽命中第二层")
	check(first_id == "sig_reimu_a" or first_id == "sig_marisa_b", "R1-2 首抽为当地专属卡之一")
	if planA.get("pick") is Dictionary:
		rec(st2, b2, stamp_of(DAY, 480, "hakurei_shrine", 1), planA.pick)
	check(int(b2.card_until.get(first_id, -1)) == 7680 + 720, "R1-2 short 档冷却 720 写入 card_until=8400")
	var sB := snap_at("hakurei_shrine", people, DAY, 600, 2)
	var rowsB := Rules.signature_rows(sB, b2, ev, opts, [])
	check(Rules._signature_daily_used(b2, first_id, DAY), "R1-2 已触发卡当日标记 used")
	check(not Rules._signature_daily_used(b2, other_id, DAY), "R1-2 另一张卡当日未用")
	check(rowsB.size() == 1 and row_ids(rowsB) == [other_id], "R1-2 当日候选仅剩另一张专属卡")
	scene(failures == before, "R1-2", "第二层同卡同日不重复",
		"神社 480 首抽后 600/hist2，双人在场",
		"first=%s other=%s card_until[first]=%d rows=%s" % [first_id, other_id, int(b2.card_until.get(first_id, -1)), str(row_ids(rowsB))])

	# R1-3：原地待着不刷新
	var sC := snap_at("hakurei_shrine", people, DAY, 590, 2)
	var sD := snap_at("hakurei_shrine", people, DAY, 700, 3)
	before = failures
	check(Rules._signature_residence_locked(sC, b2, opts), "R1-3 590 驻留锁生效")
	check(Rules._signature_residence_locked(sD, b2, opts), "R1-3 700 驻留锁仍生效")
	var planC := Rules.plan_turn(sC, b2, ev, opts, 1)
	var planD := Rules.plan_turn(sD, b2, ev, opts, 1)
	check(str(planC.get("layer", "")) == "ambient", "R1-3 590 驻留锁跳过第二层进入第三层")
	check(str(planD.get("layer", "")) == "ambient", "R1-3 700 驻留锁跳过第二层进入第三层")
	check(Rules.signature_rows(sD, b2, ev, opts, []).size() == 1, "R1-3 另一张卡仍是候选但被驻留锁拦")
	scene(failures == before, "R1-3", "原地待着不刷新第二次专属卡",
		"神社触发首张后原地 590/hist2 与 700/hist3，idle=1",
		"locked590=%s locked700=%s layer590=%s layer700=%s" % [str(Rules._signature_residence_locked(sC, b2, opts)), str(Rules._signature_residence_locked(sD, b2, opts)), str(planC.get("layer", "")), str(planD.get("layer", ""))])

	# R1-4a：离开 3 回合再回刷新当地另一张专属卡
	var b3 := empty_bucket()
	var st3 := fresh_store("r1_4a")
	var sA3 := snap_at("hakurei_shrine", people, DAY, 480, 1)
	var planA3 := Rules.plan_turn(sA3, b3, ev, opts, 0)
	var first3 := str(planA3.get("pick", {}).get("card", {}).get("id", ""))
	var other3 := "sig_marisa_b" if first3 == "sig_reimu_a" else "sig_reimu_a"
	before = failures
	check(str(planA3.get("layer", "")) == "signature", "R1-4a 首抽第二层")
	if planA3.get("pick") is Dictionary:
		rec(st3, b3, stamp_of(DAY, 480, "hakurei_shrine", 1), planA3.pick)
	rec(st3, b3, stamp_of(DAY, 520, "human_village", 2), make_pick(off_card, "", "ambient", 0))
	rec(st3, b3, stamp_of(DAY, 540, "human_village", 3), make_pick(off_card, "", "ambient", 0))
	var sBack := snap_at("hakurei_shrine", people, DAY, 550, 4)
	check(Rules._signature_residence_locked(sBack, b3, opts), "R1-4a 离开 2 回合回神社仍锁定")
	var planBack := Rules.plan_turn(sBack, b3, ev, opts, 1)
	check(str(planBack.get("layer", "")) == "ambient", "R1-4a 离开 2 回合回神社不触第二层")
	rec(st3, b3, stamp_of(DAY, 560, "human_village", 5), make_pick(off_card, "", "ambient", 0))
	var sRet := snap_at("hakurei_shrine", people, DAY, 600, 6)
	check(not Rules._signature_residence_locked(sRet, b3, opts), "R1-4a 离开满 3 回合返回解驻留锁")
	var planRet := Rules.plan_turn(sRet, b3, ev, opts, 1)
	var ret_id := str(planRet.get("pick", {}).get("card", {}).get("id", ""))
	check(str(planRet.get("layer", "")) == "signature", "R1-4a 返回后触发第二层")
	check(ret_id == other3, "R1-4a 返回触发当地另一张专属卡")
	if planRet.get("pick") is Dictionary:
		rec(st3, b3, stamp_of(DAY, 600, "hakurei_shrine", 6), planRet.pick)
	var sig_day := 0
	for rv: Variant in b3.records:
		var r: Dictionary = rv
		if int(r.get("day", -1)) == DAY and str(r.get("track", "")) == "signature":
			sig_day += 1
	check(sig_day == 2, "R1-4a 当日神社累计触发 2 张不同专属卡（无全天死上限）")
	check(Rules._signature_daily_used(b3, first3, DAY) and Rules._signature_daily_used(b3, other3, DAY), "R1-4a 两张专属卡当日均已使用")
	scene(failures == before, "R1-4a", "离开满 3 回合再回可触发当地另一张专属卡",
		"神社首抽→去人间之里 2 回合返回(锁)→再去 1 回合满 3 回合后 600 返回",
		"first=%s other=%s locked_at_2away=%s ret_layer=%s ret_card=%s day_signature=%d" % [first3, other3, str(Rules._signature_residence_locked(sBack, b3, opts)), str(planRet.get("layer", "")), ret_id, sig_day])

	# R1-4b：移动轨迹记在 idle_ticks 同样解除驻留锁
	var b4 := empty_bucket()
	var st4 := fresh_store("r1_4b")
	var sA4 := snap_at("hakurei_shrine", people, DAY, 480, 1)
	var planA4 := Rules.plan_turn(sA4, b4, ev, opts, 0)
	var first4 := str(planA4.get("pick", {}).get("card", {}).get("id", ""))
	var other4 := "sig_marisa_b" if first4 == "sig_reimu_a" else "sig_reimu_a"
	before = failures
	check(str(planA4.get("layer", "")) == "signature", "R1-4b 首抽第二层")
	if planA4.get("pick") is Dictionary:
		rec(st4, b4, stamp_of(DAY, 480, "hakurei_shrine", 1), planA4.pick)
	check(st4.tick_idle(b4, stamp_of(DAY, 520, "human_village", 2), 0), "R1-4b 离开空闲戳 1 写入")
	check(st4.tick_idle(b4, stamp_of(DAY, 525, "human_village", 3), 1), "R1-4b 离开空闲戳 2 写入")
	var last4: Dictionary = b4.records.back()
	check(last4.idle_ticks.size() == 2, "R1-4b 空闲戳计入记录 idle_ticks")
	var sTick := snap_at("hakurei_shrine", people, DAY, 580, 4)
	check(Rules._signature_residence_locked(sTick, b4, opts), "R1-4b 2 个离地空闲回合仍锁定")
	check(st4.tick_idle(b4, stamp_of(DAY, 535, "human_village", 4), 2), "R1-4b 离开空闲戳 3 写入")
	check(not Rules._signature_residence_locked(sTick, b4, opts), "R1-4b 3 个离地空闲回合解锁")
	check(st4.tick_idle(b4, stamp_of(DAY, 536, "human_village", 5), 3), "R1-4b 离开空闲戳 4 仍成功")
	var last4b: Dictionary = b4.records.back()
	check(last4b.idle_ticks.size() == 4, "R1-4b idle_ticks 累计 4 条")
	check(not Rules._signature_residence_locked(sTick, b4, opts), "R1-4b 第 4 条空闲戳后保持解锁")
	var sT4 := snap_at("hakurei_shrine", people, DAY, 600, 6)
	var planT4 := Rules.plan_turn(sT4, b4, ev, opts, 4)
	var planT4_id := str(planT4.get("pick", {}).get("card", {}).get("id", ""))
	check(str(planT4.get("layer", "")) == "signature" and planT4_id == other4, "R1-4b 轨迹解锁后返回触发另一张专属卡")
	scene(failures == before, "R1-4b", "idle_ticks 移动轨迹 3 回合后解除驻留锁",
		"神社首抽后 tick_idle 在 human_village 记 3 条后，再以 idle=4 在 600 返回",
		"first=%s other=%s locked_after_2=%s locked_after_3=%s ticks=%d ret_layer=%s ret_card=%s" % [first4, other4, str(Rules._signature_residence_locked(sTick, b4, opts)), str(Rules._signature_residence_locked(sTick, b4, opts)), (b4.records.back() as Dictionary).idle_ticks.size(), str(planT4.get("layer", "")), planT4_id])

	# R1-5：无第一/二层命中时第三层保持 v1.3 基准
	var ev_plain := events_for([amb_visit], "R1-plain")
	var b5 := empty_bucket()
	var s5 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 1)
	before = failures
	var plan5 := Rules.plan_turn(s5, b5, ev_plain, base_opts(), 5)
	check(str(plan5.get("layer", "")) == "ambient", "R1-5 无钩子无专属卡落入第三层")
	var pool5 := Rules.build_pool(s5, b5, ev_plain)
	var rows5: Array = pool5.get("rows", [])
	check(rows5.size() == 1 and row_ids(rows5) == ["amb_visit"] and str(rows5[0].get("cid", "")) == REIMU, "R1-5 第三层候选池为 amb_visit/灵梦")
	var draw5 := Rules.draw(pool5, Rules.seed_for(s5), true, "", false)
	check(str(draw5.get("pick", {}).get("card", {}).get("id", "")) == "amb_visit", "R1-5 draw force 抽中 amb_visit")
	var opts_off := base_opts()
	opts_off.signature_enabled = false
	var s5b := snap_at("hakurei_shrine", people, DAY, 480, 1)
	var plan5b := Rules.plan_turn(s5b, b5, ev, opts_off, 5)
	check(str(plan5b.get("layer", "")) == "ambient", "R1-5 signature_enabled=false 直接回落第三层")
	var pool5b := Rules.build_pool(s5, b5, ev)
	var rows5b: Array = pool5b.get("rows", [])
	var skipped5b: Dictionary = pool5b.get("skipped", {})
	check(rows5b.size() == 1 and row_ids(rows5b) == ["amb_visit"], "R1-5 build_pool 跳过专属与钩子卡只留日常卡")
	check(int(skipped5b.get("signature_track", 0)) == 2 and int(skipped5b.get("hook_types_only", 0)) == 1, "R1-5 跳过计数 signature_track=2 hook_types_only=1")
	scene(failures == before, "R1-5", "无第一/二层命中时第三层保持 v1.3 基准",
		"神社 480 仅灵梦，纯日常卡池 / 混合池关闭 signature_enabled",
		"plain_layer=%s pool_rows=%s skipped=%s off_layer=%s" % [str(plan5.get("layer", "")), str(row_ids(rows5)), str(skipped5b), str(plan5b.get("layer", ""))])
	group("R1 三层隔离 + 同卡限次 + 原地不刷新 + 离开 3 回合再回刷新")

# ---------------------------------------------------------------------------
# R2 穿透、同地缓冲、换图清缓冲与自定义节奏
# ---------------------------------------------------------------------------

func _r2() -> void:
	var sig_a := sig("sig_a", REIMU, {"locations": ["hakurei_shrine"]})
	var sig_v := sig("sig_v", RENKO, {"locations": ["human_village"]})
	var amb_long := amb("amb_long", {}, {"cooldown_mins": 1440})
	var ev := events_for([sig_a, sig_v, amb_long], "R2")
	var opts := gate_opts(1.0)
	var p_reimu := person("hakurei_shrine", {"name": "灵梦"})
	var p_renko := person("human_village", {"name": "莲子"})

	# R2-1：同地首回合拦连发，第 2 回合起第二层穿透第三层长冷却
	var b1 := empty_bucket()
	var st1 := fresh_store("r2_1")
	var stamp1 := stamp_of(DAY, 480, "hakurei_shrine", 1)
	rec(st1, b1, stamp1, make_pick(card_by(ev, "amb_long"), "", "ambient", 1440))
	var before := failures
	check(int(b1.card_until.get("amb_long", -1)) == 9120, "R2-1a amb_long 冷却 1440 → card_until=9120")
	check(Store.today(b1, DAY) == 1, "R2-1a 第三层当日计数 1")
	var s1 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 490, 2)
	check(Rules.signature_rows(s1, b1, ev, opts, []).size() == 1, "R2-1a 专属卡候选可用")
	var plan1 := Rules.plan_turn(s1, b1, ev, opts, 0)
	check(str(plan1.get("layer", "")) == "blocked" and str(plan1.get("reason", "")) == "track_b_buffer", "R2-1a 同地第 1 回合被缓冲拦截")
	var pool1 := Rules.build_pool(s1, b1, ev)
	var skipped1: Dictionary = pool1.get("skipped", {})
	check(pool1.get("rows", []).is_empty() and int(skipped1.get("card_cooldown", 0)) == 1, "R2-1a 日常长冷却卡在第三层被拦")
	check(Rules.pace_block_cfg(0, 1, "medium", opts) == "cooldown", "R2-1a 第三层节奏冷却中")
	scene(failures == before, "R2-1a", "同地第 1 回合拦连发且长冷却卡不可入池",
		"神社 480 记录 amb_long 冷却 1440，490/hist2 idle=0",
		"layer=%s reason=%s skipped.card_cooldown=%d card_until=%d" % [str(plan1.get("layer", "")), str(plan1.get("reason", "")), int(skipped1.get("card_cooldown", 0)), int(b1.card_until.get("amb_long", -1))])

	var s2 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 500, 3)
	before = failures
	var plan2 := Rules.plan_turn(s2, b1, ev, opts, 1)
	var plan2_id := str(plan2.get("pick", {}).get("card", {}).get("id", ""))
	check(str(plan2.get("layer", "")) == "signature" and plan2_id == "sig_a", "R2-1b 同地第 2 回合起第二层穿透")
	check(plan2_id == "sig_a" and str(plan2.get("pick", {}).get("track", "")) == "signature", "R2-1b 穿透选中的是专属卡")
	check(blocked_reason(s2, b1, card_by(ev, "amb_long"), REIMU, p_reimu) == "card_cooldown", "R2-1b 此时第三层日常卡仍在长冷却")
	check(Rules.pace_block_cfg(1, 1, "medium", opts) == "cooldown", "R2-1b 第三层节奏仍处于冷却")
	check(s2.total < 9120, "R2-1b 采样时刻早于 amb_long 冷却到期")
	if plan2.get("pick") is Dictionary:
		rec(st1, b1, stamp_of(DAY, 500, "hakurei_shrine", 3), plan2.pick)
	scene(failures == before, "R2-1b", "同地第 2 回合起第二层穿透第三层长冷却",
		"神社 500/hist3 idle=1，amb_long 冷却至 9120",
		"layer=%s card=%s amb_blocked=%s pace=%s" % [str(plan2.get("layer", "")), plan2_id, "card_cooldown", Rules.pace_block_cfg(1, 1, "medium", opts)])

	# R2-2：换图清缓冲不清第三层冷却
	var s3 := snap_at("human_village", {REIMU: p_reimu, RENKO: p_renko}, DAY, 510, 4)
	before = failures
	var plan3 := Rules.plan_turn(s3, b1, ev, opts, 0)
	var plan3_id := str(plan3.get("pick", {}).get("card", {}).get("id", ""))
	check(str(plan3.get("layer", "")) == "signature" and plan3_id == "sig_v", "R2-2 换图首回合清除缓冲触发当地专属卡")
	check(int(b1.card_until.get("amb_long", -1)) == 9120, "R2-2 换图不清第三层冷却")
	check(blocked_reason(s3, b1, card_by(ev, "amb_long"), REIMU, p_reimu) == "card_cooldown", "R2-2 日常长冷却卡仍被 card_cooldown 拦截")
	var pool3 := Rules.build_pool(s3, b1, ev)
	var skipped3: Dictionary = pool3.get("skipped", {})
	check(pool3.get("rows", []).is_empty() and int(skipped3.get("card_cooldown", 0)) == 2, "R2-2 两角色各记一次 card_cooldown")
	scene(failures == before, "R2-2", "换新地点首回合清零第二层缓冲而不清第三层冷却",
		"换到人间之里 510/hist4 idle=0，amb_long 仍在冷却",
		"layer=%s card=%s card_until=%d skipped.card_cooldown=%d" % [str(plan3.get("layer", "")), plan3_id, int(b1.card_until.get("amb_long", -1)), int(skipped3.get("card_cooldown", 0))])

	# R2-3：配置默认值单一真源
	before = failures
	var d: Dictionary = Store.OPTION_DEFAULTS
	check(d.get("signature_enabled", false) == true, "R2-3 signature_enabled 默认 true")
	check(int(d.get("custom_daily_cap", 99)) == 0, "R2-3 custom_daily_cap 默认 0")
	check(int(d.get("custom_idle_turns", 99)) == 0, "R2-3 custom_idle_turns 默认 0")
	check(int(d.get("reactive", {}).get("daily_cap", 99)) == 1, "R2-3 reactive.daily_cap 默认 1")
	var tb: Dictionary = d.get("track_b", {})
	check(int(tb.get("min_global_idle", -1)) == 2, "R2-3 min_global_idle 默认 2")
	check(int(tb.get("revisit_away_turns", -1)) == 3, "R2-3 revisit_away_turns 默认 3")
	check(is_equal_approx(float(tb.get("nothing_weight", -1.0)), 120.0), "R2-3 空签权重默认 120")
	check(is_equal_approx(float(tb.get("rest_mult", -1.0)), 2.0) and is_equal_approx(float(tb.get("pity_div", -1.0)), 1.35), "R2-3 休息倍率 2.0 / 保底除数 1.35")
	check(is_equal_approx(float(tb.get("nothing_weight_floor", -1.0)), 10.0), "R2-3 空签权重下限 10")
	check(Store.PACE.medium == [5, 2] and Store.TIME_SLOTS.size() == 5 and Store.HOOK_WINDOW_SIZE == 16, "R2-3 节奏/时段/窗口唯一真源在 Store")
	check(Store.PROMPT_LIMITS.budget == 650 and Store.PROMPT_LIMITS.hook_max == 70 and Store.PROMPT_LIMITS.arrival_max == 35, "R2-3 提示预算唯一真源在 Store")
	var rw: Dictionary = tb.get("rarity_weights", {})
	check(is_equal_approx(float(rw.get("common", -1.0)), 25.0) and is_equal_approx(float(rw.get("uncommon", -1.0)), 40.0), "R2-3 rarity 权重 common=25 uncommon=40")
	check(is_equal_approx(float(rw.get("rare", -1.0)), 60.0) and is_equal_approx(float(rw.get("landmark", -1.0)), 85.0), "R2-3 rarity 权重 rare=60 landmark=85")
	var cc: Dictionary = tb.get("cadence_cooldown_mins", {})
	check(int(cc.get("short", -1)) == 720 and int(cc.get("medium", -1)) == 1440, "R2-3 cadence short=720 medium=1440")
	check(int(cc.get("long", -1)) == 2880 and int(cc.get("once", -1)) == 0, "R2-3 cadence long=2880 once=0")
	check(Rules.PACE.low == [8, 1] and Rules.PACE.medium == [5, 2] and Rules.PACE.high == [3, 3], "R2-3 PACE 模板 low/medium/high 原值")
	var fb := Rules._track_b_cfg({})
	check(int(fb.min_global_idle) == 2 and int(fb.revisit_away_turns) == 3 and is_equal_approx(float(fb.nothing_weight), 120.0), "R2-3 引擎缺键回退 track_b 一致")
	var rcfg := Rules._reactive_cfg({})
	check(int(rcfg.get("daily_cap", -1)) == 1, "R2-3 引擎缺键回退 reactive.daily_cap=1")
	scene(failures == before, "R2-3", "统一节奏配置默认值收口单一真源",
		"Store.OPTION_DEFAULTS 与 Rules 缺键回退",
		"reactive=%d track_b idle=%d away=%d nothing=%.1f weights=%s cadence=%s" % [int(d.reactive.daily_cap), int(tb.min_global_idle), int(tb.revisit_away_turns), float(tb.nothing_weight), str(rw), str(cc)])

	# R2-4：配置项校验与配置文件读取
	before = failures
	check(int(Store.coerce_option("custom_daily_cap", 0, -1)) == -1, "R2-4 custom_daily_cap 接受 -1")
	check(int(Store.coerce_option("custom_daily_cap", 0, 3.0)) == 3, "R2-4 custom_daily_cap 接受 3.0→3")
	check(int(Store.coerce_option("custom_daily_cap", 0, 5)) == 5, "R2-4 custom_daily_cap 接受 5")
	check(int(Store.coerce_option("custom_daily_cap", 0, -2)) == 0, "R2-4 custom_daily_cap -2 越界回退 0")
	check(int(Store.coerce_option("custom_daily_cap", 0, 1001)) == 0, "R2-4 custom_daily_cap 1001 越界回退 0")
	check(int(Store.coerce_option("custom_idle_turns", 0, 12)) == 12, "R2-4 custom_idle_turns 接受 12")
	check(int(Store.coerce_option("custom_idle_turns", 0, -1)) == 0, "R2-4 custom_idle_turns -1 回退 0")
	check(int(Store.coerce_option("custom_idle_turns", 0, 1001)) == 0, "R2-4 custom_idle_turns 1001 回退 0")
	check(Store.coerce_option("signature_enabled", true, false) == false, "R2-4 signature_enabled 接受 false")
	check(Store.coerce_option("signature_enabled", true, "yes") == true, "R2-4 signature_enabled 非布尔回退 true")
	var r2: Dictionary = Store.coerce_option("reactive", Store.OPTION_DEFAULTS.reactive, {"daily_cap": 2})
	check(int(r2.daily_cap) == 2, "R2-4 reactive.daily_cap 接受 2")
	var r3: Dictionary = Store.coerce_option("reactive", Store.OPTION_DEFAULTS.reactive, {"daily_cap": -1})
	check(int(r3.daily_cap) == 1, "R2-4 reactive.daily_cap -1 回退 1")
	var r4: Dictionary = Store.coerce_option("reactive", Store.OPTION_DEFAULTS.reactive, {"daily_cap": 1.0})
	check(int(r4.daily_cap) == 1, "R2-4 reactive.daily_cap 1.0→1")
	var tb_part: Dictionary = Store.coerce_option("track_b", Store.OPTION_DEFAULTS.track_b, {"min_global_idle": 4, "revisit_away_turns": 6, "nothing_weight": 50.0, "rarity_weights": {"common": 10.0}, "cadence_cooldown_mins": {"short": 60}})
	check(int(tb_part.min_global_idle) == 4 and int(tb_part.revisit_away_turns) == 6 and is_equal_approx(float(tb_part.nothing_weight), 50.0), "R2-4 track_b 部分覆写生效")
	check(is_equal_approx(float(tb_part.rarity_weights.common), 10.0) and is_equal_approx(float(tb_part.rarity_weights.rare), 60.0), "R2-4 track_b rarity 未写键回退默认")
	check(int(tb_part.cadence_cooldown_mins.short) == 60 and int(tb_part.cadence_cooldown_mins.medium) == 1440, "R2-4 track_b cadence 未写键回退默认")
	var tb_bad: Dictionary = Store.coerce_option("track_b", Store.OPTION_DEFAULTS.track_b, {"min_global_idle": -5, "nothing_weight": -2.0})
	check(int(tb_bad.min_global_idle) == 2 and is_equal_approx(float(tb_bad.nothing_weight), 120.0), "R2-4 track_b 越界键回退默认")

	var stc := fresh_store("r2_4")
	stc.options = {}
	var cfg_text := JSON.stringify({"options": {"custom_daily_cap": -1, "custom_idle_turns": 12, "signature_enabled": false,
		"reactive": {"daily_cap": 2}, "track_b": {"min_global_idle": 4, "revisit_away_turns": 6, "nothing_weight": 50.0,
		"rarity_weights": {"common": 10.0}, "cadence_cooldown_mins": {"short": 60}}}})
	check(write_text(stc.directory.path_join(Store.CONFIG), cfg_text), "R2-4 写入配置文件夹具")
	var ro: Dictionary = stc.read_options(Store.option_schema(), false)
	check(int(ro.custom_daily_cap) == -1 and int(ro.custom_idle_turns) == 12 and ro.signature_enabled == false, "R2-4 配置文件自定义节奏生效")
	check(int(ro.reactive.daily_cap) == 2, "R2-4 配置文件 reactive.daily_cap=2")
	check(int(ro.track_b.min_global_idle) == 4 and int(ro.track_b.revisit_away_turns) == 6 and is_equal_approx(float(ro.track_b.nothing_weight), 50.0), "R2-4 配置文件 track_b 生效")
	check(is_equal_approx(float(ro.track_b.rarity_weights.common), 10.0) and is_equal_approx(float(ro.track_b.rarity_weights.rare), 60.0), "R2-4 配置文件 rarity 部分覆写回退")
	check(int(ro.track_b.cadence_cooldown_mins.short) == 60 and int(ro.track_b.cadence_cooldown_mins.medium) == 1440, "R2-4 配置文件 cadence 部分覆写回退")
	check(int(ro.crowd_limit_public) == 5 and ro.nodes.has("hakurei_shrine"), "R2-4 配置文件未写项保持默认")
	var stc2 := fresh_store("r2_4_empty")
	stc2.options = {}
	var ro2: Dictionary = stc2.read_options(Store.option_schema(), false)
	check(int(ro2.custom_daily_cap) == 0 and int(ro2.custom_idle_turns) == 0 and int(ro2.track_b.min_global_idle) == 2, "R2-4 无配置文件回落默认值")

	var ev_sig := events_for([sig("sig_gate", REIMU, {"locations": ["hakurei_shrine"]})], "R2-gate")
	var p_gate := person("hakurei_shrine", {"name": "灵梦"})
	var hit_hi := 0
	var hit_zero := 0
	var hit_def := 0
	var opts_hi := gate_opts(1.0)
	var opts_zero := gate_opts(0.0)
	var opts_def := base_opts()
	for k in range(60):
		var sk := snap_at("hakurei_shrine", {REIMU: p_gate}, DAY, 400 + k, 1)
		if str(Rules.plan_turn(sk, empty_bucket(), ev_sig, opts_hi, 0).get("layer", "")) == "signature":
			hit_hi += 1
		if str(Rules.plan_turn(sk, empty_bucket(), ev_sig, opts_zero, 0).get("layer", "")) == "signature":
			hit_zero += 1
		if str(Rules.plan_turn(sk, empty_bucket(), ev_sig, opts_def, 0).get("layer", "")) == "signature":
			hit_def += 1
	check(hit_hi == 60, "R2-4 空签 0 时 60/60 命中第二层")
	check(hit_zero == 0, "R2-4 空签极大时 0/60 命中第二层")
	check(hit_def > 0 and hit_def < 60, "R2-4 默认空签权重呈概率分布")
	scene(failures == before, "R2-4", "自定义节奏配置校验、读取与空签槽确定性",
		"coerce_option 边界 + config 文件读取 + 60 个不同 seed 的空签权重 0/巨大/默认",
		"coerce=PASS config=PASS nothing0=%d/60 nothingMax=%d/60 default=%d/60" % [hit_hi, hit_zero, hit_def])

	# R2-5：custom_daily_cap（-1/2/5）与 custom_idle_turns 生效；tick_idle 封顶
	before = failures
	var bm := empty_bucket()
	var stm := fresh_store("r2_5")
	rec(stm, bm, stamp_of(DAY, 480, "hakurei_shrine", 1), make_pick(card_by(ev, "amb_long"), "", "ambient", 0))
	rec(stm, bm, stamp_of(DAY, 490, "hakurei_shrine", 2), make_pick(card_by(ev, "amb_long"), "", "ambient", 0))
	rec(stm, bm, stamp_of(DAY, 500, "hakurei_shrine", 3), make_pick({"id": "rxn_probe"}, "", "reactive", 0, "hook_today"))
	rec(stm, bm, stamp_of(DAY, 510, "hakurei_shrine", 4), make_pick({"id": "sig_probe"}, "", "signature", 0))
	check(bm.records.size() == 4, "R2-5 四类记录写入")
	check(Store.today(bm, DAY) == 2, "R2-5 today 只统计 ambient 两条")
	var o2 := base_opts()
	o2.custom_daily_cap = 2
	check(Rules.pace_block_cfg(8, 2, "low", o2) == "daily_limit", "R2-5 cap=2 时 low 8/2 报 daily_limit")
	check(Rules.pace_block_cfg(8, 1, "low", o2) == "", "R2-5 cap=2 时 low 8/1 放行")
	var o5 := base_opts()
	o5.custom_daily_cap = 5
	var lim5 := Rules.pace_limits("high", o5)
	check(int(lim5.idle) == 3 and int(lim5.cap) == 5, "R2-5 cap=5 覆盖 high 模板上限")
	check(Rules.pace_block_cfg(3, 4, "high", o5) == "", "R2-5 cap=5 时 high 3/4 放行")
	check(Rules.pace_block_cfg(3, 5, "high", o5) == "daily_limit", "R2-5 cap=5 时 high 3/5 报 daily_limit")
	check(Rules.idle_left_cfg(2, "high", o5) == 1, "R2-5 high 空闲剩余 1")
	var oU := base_opts()
	oU.custom_daily_cap = -1
	var limU := Rules.pace_limits("medium", oU)
	check(int(limU.idle) == 5 and int(limU.cap) == -1, "R2-5 cap=-1 不限次")
	check(Rules.pace_block_cfg(5, 999, "medium", oU) == "", "R2-5 cap=-1 时 today=999 仍放行")
	check(Rules.pace_block_cfg(4, 0, "medium", oU) == "cooldown", "R2-5 cap=-1 仍保留空闲门槛")
	var oI := base_opts()
	oI.custom_idle_turns = 12
	var limI := Rules.pace_limits("medium", oI)
	check(int(limI.idle) == 12 and int(limI.cap) == 2, "R2-5 custom_idle_turns=12 覆盖空闲门槛")
	check(Rules.idle_left_cfg(11, "medium", oI) == 1, "R2-5 idle=11 时剩余 1")
	check(Rules.pace_block_cfg(11, 0, "medium", oI) == "cooldown", "R2-5 idle=11 仍 cooldown")
	check(Rules.pace_block_cfg(12, 0, "medium", oI) == "", "R2-5 idle=12 放行")

	var stn := fresh_store("r2_5_tick")
	stn.options = oI
	var bn := empty_bucket()
	rec(stn, bn, stamp_of(DAY, 490, "hakurei_shrine", 1), make_pick(card_by(ev, "amb_long"), "", "ambient", 0))
	var tick_ok := true
	for i in range(13):
		tick_ok = stn.tick_idle(bn, stamp_of(DAY, 500 + i, "hakurei_shrine", 2 + i), i) and tick_ok
	check(tick_ok, "R2-5 tick_idle 13 次调用均返回成功")
	var bn_last: Dictionary = bn.records.back()
	check(bn_last.idle_ticks.size() == 12, "R2-5 custom_idle_turns=12 时 idle_ticks 封顶 12 条")
	var std := fresh_store("r2_5_tick_default")
	var bd := empty_bucket()
	rec(std, bd, stamp_of(DAY, 490, "hakurei_shrine", 1), make_pick(card_by(ev, "amb_long"), "", "ambient", 0))
	for i in range(9):
		std.tick_idle(bd, stamp_of(DAY, 500 + i, "hakurei_shrine", 2 + i), i)
	var bd_last: Dictionary = bd.records.back()
	check(bd_last.idle_ticks.size() == 8, "R2-5 默认模板 idle_ticks 封顶 8 条")
	scene(failures == before, "R2-5", "custom_daily_cap（-1/2/5）与 custom_idle_turns 生效",
		"2 ambient+1 reactive+1 signature 记录；cap -1/2/5；idle 12；tick_idle 连续写入",
		"today_ambient=%d cap2=%s cap5=%s cap-1=%s idle12=%s tick_cap12=%d tick_cap_default=%d" % [Store.today(bm, DAY), Rules.pace_block_cfg(8, 2, "low", o2), Rules.pace_block_cfg(3, 5, "high", o5), Rules.pace_block_cfg(5, 999, "medium", oU), Rules.pace_block_cfg(11, 0, "medium", oI), bn_last.idle_ticks.size(), bd_last.idle_ticks.size()])

	# R2-6：pace_block 原签名与一致性
	before = failures
	var engine_text := _read_norm("res://mods/gensokyo_director/director_engine.gd")
	check(engine_text.contains("static func pace_block(idle_turns: int, today: int, frequency: String) -> String:"), "R2-6 pace_block 原函数签名保留")
	var mismatches := 0
	var combos := 0
	for freq: String in ["low", "medium", "high"]:
		for idle_v: int in [0, 1, 2, 3, 4, 5, 7, 8]:
			for today_v: int in [0, 1, 2, 3, 4]:
				combos += 1
				if Rules.pace_block(idle_v, today_v, freq) != Rules.pace_block_cfg(idle_v, today_v, freq, {}):
					mismatches += 1
	check(combos == 120 and mismatches == 0, "R2-6 120 组 pace_block 与 pace_block_cfg 默认一致")
	check(Rules.pace_block(4, 0, "medium") == "cooldown", "R2-6 medium idle=4 报 cooldown")
	check(Rules.pace_block(5, 0, "medium") == "", "R2-6 medium idle=5 today=0 放行")
	check(Rules.pace_block(5, 2, "medium") == "daily_limit", "R2-6 medium today=2 报 daily_limit")
	check(Rules.PACE.low == [8, 1] and Rules.PACE.medium == [5, 2] and Rules.PACE.high == [3, 3], "R2-6 PACE 三档未被改动")
	scene(failures == before, "R2-6", "pace_block 原签名与既有行为不变",
		"三频 × 8 个 idle × 5 个 today = 120 组比对",
		"signature_preserved=true combos=%d mismatches=%d" % [combos, mismatches])
	group("R2 穿透、同地缓冲、换图清缓冲与自定义节奏")

# ---------------------------------------------------------------------------
# R3 永久限次 + consumed_hooks + SL 回退 + void_pending
# ---------------------------------------------------------------------------

func _r3() -> void:
	var rxn_p := amb("rxn_promise", {"ids": [REIMU], "has_promise": true, "hook_types": ["promise"]}, {"base_weight": 30.0})
	var sig_once := sig("sig_once", REIMU, {"locations": ["hakurei_shrine"]}, {"max_triggers": 1})
	var amb_once := amb("amb_once", {"ids": [REIMU]}, {"max_triggers": 1, "base_weight": 60.0})
	var ev_once := events_for([sig_once], "R3-once")
	var ev_amb_once := events_for([amb_once], "R3-amb-once")
	var ev_p := events_for([rxn_p], "R3-p")
	var opts := gate_opts(1.0)
	var p_reimu := person("hakurei_shrine", {"name": "灵梦"})

	# R3-1a：max_triggers=1 永久限次（专属卡）
	var b1 := empty_bucket()
	var st1 := fresh_store("r3_1a")
	var s1 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 1)
	var plan1 := Rules.plan_turn(s1, b1, ev_once, opts, 0)
	var before := failures
	check(str(plan1.get("layer", "")) == "signature" and str(plan1.get("pick", {}).get("card", {}).get("id", "")) == "sig_once", "R3-1a 首次触发 sig_once")
	if plan1.get("pick") is Dictionary:
		rec(st1, b1, stamp_of(DAY, 480, "hakurei_shrine", 1), plan1.pick)
	var tr_once: Array = b1.card_triggers.get("sig_once", [])
	check(tr_once.size() == 1, "R3-1a card_triggers.sig_once 记录 1 次")
	if tr_once.size() == 1:
		var st_tr: Dictionary = tr_once[0]
		check(int(st_tr.get("total_mins", -1)) == 7680 and int(st_tr.get("hist_len", -1)) == 1, "R3-1a 触发时间戳 7680/1")
	var sF := snap_at("hakurei_shrine", {REIMU: p_reimu}, 20, 600, 2)
	check(blocked_reason(sF, b1, card_by(ev_once, "sig_once"), REIMU, p_reimu) == "max_triggers", "R3-1a 第 20 天仍被 max_triggers 拦截")
	check(not Rules._signature_daily_used(b1, "sig_once", 20), "R3-1a 第 20 天并非当日限次而是永久限次")
	check(Rules.signature_rows(sF, b1, ev_once, opts, []).is_empty(), "R3-1a 第 20 天候选为空")
	check(str(Rules.plan_turn(sF, b1, ev_once, opts, 5).get("layer", "")) == "ambient", "R3-1a 第 20 天落入第三层")
	scene(failures == before, "R3-1a", "max_triggers=1 专属卡永久不二次触发",
		"第 5 天 480 触发 sig_once 后，第 20 天 600/hist2 再访",
		"triggers[0]=%s blocked_day20=%s rows_empty=true layer_day20=ambient" % [str(tr_once[0]) if tr_once.size() == 1 else "{}", blocked_reason(sF, b1, card_by(ev_once, "sig_once"), REIMU, p_reimu)])

	# R3-1b：max_triggers=1 日常卡经 build_pool 也被拦
	var b2 := empty_bucket()
	var st2 := fresh_store("r3_1b")
	rec(st2, b2, stamp_of(DAY, 480, "hakurei_shrine", 1), make_pick(card_by(ev_amb_once, "amb_once"), REIMU, "ambient", 0))
	var sB2 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 700, 2)
	before = failures
	check(blocked_reason(sB2, b2, card_by(ev_amb_once, "amb_once"), REIMU, p_reimu) == "max_triggers", "R3-1b 日常限次卡报 max_triggers")
	var poolB2 := Rules.build_pool(sB2, b2, ev_amb_once)
	var skippedB2: Dictionary = poolB2.get("skipped", {})
	check(poolB2.get("rows", []).is_empty() and int(skippedB2.get("max_triggers", 0)) == 1, "R3-1b build_pool 跳过 max_triggers=1 卡")
	scene(failures == before, "R3-1b", "max_triggers=1 日常卡同日不再入池",
		"第 5 天 480 已触发 amb_once，700/hist2 再抽",
		"blocked=%s skipped.max_triggers=%d" % [blocked_reason(sB2, b2, card_by(ev_amb_once, "amb_once"), REIMU, p_reimu), int(skippedB2.get("max_triggers", 0))])

	# R3-2a：记忆钩子消费后跨天不二次触发
	var b3 := empty_bucket()
	var st3 := fresh_store("r3_2a")
	var prompt := ["答应帮灵梦整理赛钱箱的账目"]
	var s3 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 1, {"hooks": prompt})
	var bus3 := Rules.hook_bus(s3, b3, opts)
	before = failures
	check(bus3.size() == 1 and str(bus3[0].get("hook_id", "")).begins_with("memory_"), "R3-2a 记忆钩子进入信号池")
	var plan3 := Rules.plan_turn(s3, b3, ev_p, opts, 0)
	var hid3 := str(plan3.get("hook_id", ""))
	check(str(plan3.get("layer", "")) == "reactive" and str(plan3.get("pick", {}).get("card", {}).get("id", "")) == "rxn_promise", "R3-2a 第一层触发追问卡")
	if plan3.get("pick") is Dictionary:
		rec(st3, b3, stamp_of(DAY, 480, "hakurei_shrine", 1), plan3.pick)
	check(b3.consumed_hooks.has(hid3), "R3-2a consumed_hooks 记入钩子")
	var s6 := snap_at("hakurei_shrine", {REIMU: p_reimu}, 6, 480, 2, {"hooks": prompt})
	check(Rules.hook_bus(s6, b3, opts).is_empty(), "R3-2a 次日同钩子不再进入信号池")
	check(Rules.reactive_rows(s6, b3, ev_p, opts).is_empty(), "R3-2a 次日第一层无候选")
	check(str(Rules.plan_turn(s6, b3, ev_p, opts, 5).get("layer", "")) == "ambient", "R3-2a 次日回落第三层")
	scene(failures == before, "R3-2a", "已消费记忆钩子永不二次触发（含跨天）",
		"第 5 天触发后，第 6 天 480/hist2 再次携带同一 memory_hooks",
		"hook_id=%s consumed=%s day6_bus=0 day6_layer=ambient" % [hid3, str(b3.consumed_hooks.get(hid3, {}))])

	# R3-2b：外部信箱钩子消费后不重复，其他钩子保留
	var b4 := empty_bucket()
	var st4 := fresh_store("r3_2b")
	before = failures
	write_external(st4, JSON.stringify({"schema_version": 1, "hooks": [{"hook_id": "ext_r3", "char_id": REIMU, "type": "untracked_promise", "summary": "记得去神社还伞。", "source_day": DAY, "expires_day": 9, "hist_len": 1}]}))
	var ext1: Array = st4.external_hooks()
	check(ext1.size() == 1, "R3-2b 外部信箱解析 1 条")
	var ev_ext := events_for([amb("rxn_ext", {"ids": [REIMU], "hook_types": ["untracked_promise"]})], "R3-ext")
	var s4 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 1, {"external_hooks": ext1})
	var plan4 := Rules.plan_turn(s4, b4, ev_ext, opts, 0)
	var card4: Dictionary = plan4.get("pick", {}).get("card", {})
	check(str(plan4.get("layer", "")) == "reactive" and str(plan4.get("hook_id", "")) == "ext_r3", "R3-2b 外部钩子触发第一层")
	check(str(card4.get("director_note", "")).contains("记得去神社还伞。") and not str(card4.get("director_note", "")).contains("钩子线索"), "R3-2b 外部钩子摘要注入 note")
	if plan4.get("pick") is Dictionary:
		rec(st4, b4, stamp_of(DAY, 480, "hakurei_shrine", 1), plan4.pick)
	check(b4.consumed_hooks.has("ext_r3"), "R3-2b ext_r3 写入 consumed_hooks")
	if b4.consumed_hooks.has("ext_r3"):
		var ce: Dictionary = b4.consumed_hooks["ext_r3"]
		check(int(ce.total_mins) == 7680 and int(ce.hist_len) == 1, "R3-2b ext_r3 消费时间戳 7680/1")
	write_external(st4, JSON.stringify({"schema_version": 1, "hooks": [
		{"hook_id": "ext_r3", "char_id": REIMU, "type": "untracked_promise", "summary": "记得去神社还伞。", "source_day": DAY, "expires_day": 9, "hist_len": 1},
		{"hook_id": "ext_keep2", "char_id": REIMU, "type": "untracked_promise", "summary": "记得顺路把伞架修好。", "source_day": DAY, "expires_day": 9, "hist_len": 2}]}))
	var ext2: Array = st4.external_hooks()
	check(ext2.size() == 2, "R3-2b 信箱更新为 2 条")
	var s5 := snap_at("hakurei_shrine", {REIMU: p_reimu}, 6, 700, 2, {"external_hooks": ext2})
	var bus5 := Rules.hook_bus(s5, b4, opts)
	check(bus5.size() == 1 and str(bus5[0].get("hook_id", "")) == "ext_keep2", "R3-2b 已消费 ext_r3 被过滤，仅剩 ext_keep2")
	var rows5 := Rules.reactive_rows(s5, b4, ev_ext, opts)
	check(rows5.size() == 1 and str(rows5[0].get("hook_id", "")) == "ext_keep2", "R3-2b 新钩子可生成第一层候选")
	scene(failures == before, "R3-2b", "外部信箱已消费 hook_id 永不二次触发，其余钩子正常",
		"ext_r3 触发消费后信箱加入 ext_keep2，次日 700/hist2 再查",
		"consumed.ext_r3=%s bus_after=%s rows=%s" % [str(b4.consumed_hooks.get("ext_r3", {})), str(bus5[0].get("hook_id", "")) if bus5.size() == 1 else "-", str(rows5[0].get("hook_id", "")) if rows5.size() == 1 else "-"])

	# R3-3a：SL trim 回退同步恢复 consumed_hooks / card_triggers / 当日次数
	var b5 := empty_bucket()
	var st5 := fresh_store("r3_3a")
	var prompt5 := ["答应帮灵梦修补赛钱箱"]
	var s0 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 12, {"hooks": prompt5})
	before = failures
	var plan5 := Rules.plan_turn(s0, b5, ev_p, opts, 0)
	var hid5 := str(plan5.get("hook_id", ""))
	check(str(plan5.get("layer", "")) == "reactive", "R3-3a 回退前第一层已触发")
	if plan5.get("pick") is Dictionary:
		rec(st5, b5, stamp_of(DAY, 480, "hakurei_shrine", 12), plan5.pick)
	check(Rules.reactive_rows(s0, b5, ev_p, opts).is_empty(), "R3-3a 当日 cap 已满无候选")
	check(b5.consumed_hooks.has(hid5), "R3-3a 回退前已消费")
	st5.trim(b5, 7680, 10)
	check(b5.records.is_empty(), "R3-3a trim 删除未来记录")
	check(not b5.card_triggers.has("rxn_promise"), "R3-3a trim 回退 card_triggers")
	check(b5.consumed_hooks.is_empty(), "R3-3a trim 回退 consumed_hooks")
	var bus5b := Rules.hook_bus(s0, b5, opts)
	check(bus5b.size() == 1 and str(bus5b[0].get("hook_id", "")) == hid5, "R3-3a 回退后钩子重新进入信号池")
	check(Rules.reactive_rows(s0, b5, ev_p, opts).size() == 1, "R3-3a 回退后第一层候选恢复")
	var plan5b := Rules.plan_turn(s0, b5, ev_p, opts, 0)
	check(str(plan5b.get("layer", "")) == "reactive" and str(plan5b.get("hook_id", "")) == hid5, "R3-3a 回退后可再次触发同钩子")
	scene(failures == before, "R3-3a", "SL trim 回退同步恢复 consumed_hooks 与当日次数",
		"hist=12 触发后 trim(7680, 10)",
		"records_after=%d triggers_has=%s consumed_size=%d bus_after=%d layer=%s" % [b5.records.size(), str(b5.card_triggers.has("rxn_promise")), b5.consumed_hooks.size(), bus5b.size(), str(plan5b.get("layer", ""))])

	# R3-3b：两段 trim 回退依次恢复第二段与第一段状态
	var b6 := empty_bucket()
	var st6 := fresh_store("r3_3b")
	var ev_3b := events_for([rxn_p, sig_once], "R3-3b")
	var sA := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 10)
	before = failures
	var planA := Rules.plan_turn(sA, b6, ev_3b, opts, 0)
	check(str(planA.get("layer", "")) == "signature" and str(planA.get("pick", {}).get("card", {}).get("id", "")) == "sig_once", "R3-3b 第一段触发 sig_once")
	if planA.get("pick") is Dictionary:
		rec(st6, b6, stamp_of(DAY, 480, "hakurei_shrine", 10), planA.pick)
	var sB := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 665, 11, {"hooks": ["答应帮灵梦修补赛钱箱"]})
	var busB := Rules.hook_bus(sB, b6, opts)
	check(busB.size() == 1, "R3-3b 第二段出现记忆钩子")
	var hid_b := str(busB[0].get("hook_id", "")) if busB.size() == 1 else ""
	var planB := Rules.plan_turn(sB, b6, ev_3b, opts, 1)
	check(str(planB.get("layer", "")) == "reactive" and str(planB.get("hook_id", "")) == hid_b, "R3-3b 第二段触发 reactive")
	if planB.get("pick") is Dictionary:
		rec(st6, b6, stamp_of(DAY, 665, "hakurei_shrine", 11), planB.pick)
	st6.trim(b6, 7700, 10)
	check(b6.records.size() == 1 and str(b6.records[0].get("track", "")) == "signature", "R3-3b trim 回退第二段保留第一段")
	var tr6: Array = b6.card_triggers.get("sig_once", [])
	check(tr6.size() == 1, "R3-3b 保留 card_triggers.sig_once")
	check(not b6.card_triggers.has("rxn_promise"), "R3-3b 回退第二段 card_triggers.rxn_promise")
	check(b6.consumed_hooks.is_empty(), "R3-3b 回退第二段 consumed_hooks")
	check(Rules._signature_daily_used(b6, "sig_once", DAY), "R3-3b 当日同卡次数保留")
	check(Rules._signature_residence_locked(sB, b6, opts), "R3-3b 驻留锁保留")
	var rowsB := Rules.reactive_rows(sB, b6, ev_3b, opts)
	check(rowsB.size() == 1 and str(rowsB[0].get("hook_id", "")) == hid_b, "R3-3b 回退第二段后钩子可再次匹配")
	st6.trim(b6, 7679, 10)
	check(b6.records.is_empty(), "R3-3b 再次 trim 清空第一段记录")
	check(not b6.card_triggers.has("sig_once"), "R3-3b 再次 trim 回退 card_triggers.sig_once")
	check(not Rules._signature_daily_used(b6, "sig_once", DAY), "R3-3b 当日同卡次数恢复未用")
	check(not Rules._signature_residence_locked(sA, b6, opts), "R3-3b 驻留锁恢复解除")
	var planA2 := Rules.plan_turn(sA, b6, ev_3b, opts, 5)
	check(str(planA2.get("layer", "")) == "signature" and str(planA2.get("pick", {}).get("card", {}).get("id", "")) == "sig_once", "R3-3b 完全回退后可重抽 sig_once")
	scene(failures == before, "R3-3b", "SL 两段回退依次恢复各账本与驻留锁",
		"hist=10 sig_once→hist=11 reactive→trim(7700,10)→trim(7679,10)",
		"after_trim1 records=%d triggers=%s daily=%s locked=%s; after_trim2 records=%d triggers=%s daily=%s locked=%s" % [1, str(tr6.size()), str(Rules._signature_daily_used(b6, "sig_once", DAY)), str(Rules._signature_residence_locked(sB, b6, opts)), b6.records.size(), str(b6.card_triggers.has("sig_once")), str(Rules._signature_daily_used(b6, "sig_once", DAY)), str(Rules._signature_residence_locked(sA, b6, opts))])

	# R3-4a：void_pending 撤销未出场访客同步回退限次/锁
	var b7 := empty_bucket()
	var st7 := fresh_store("r3_4a")
	var s7 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 1)
	var plan7 := Rules.plan_turn(s7, b7, ev_once, opts, 0)
	before = failures
	check(str(plan7.get("layer", "")) == "signature", "R3-4a 触发 sig_once")
	if plan7.get("pick") is Dictionary:
		rec(st7, b7, stamp_of(DAY, 480, "hakurei_shrine", 1), plan7.pick)
	check(b7.records.size() == 1 and b7.records[0].get("pending", false) == true, "R3-4a 新访客记录 pending=true")
	check(Rules._signature_daily_used(b7, "sig_once", DAY), "R3-4a 撤销前当日已用")
	check(Rules._signature_residence_locked(s7, b7, opts), "R3-4a 撤销前驻留锁生效")
	check(st7.void_pending(b7, REIMU), "R3-4a void_pending 返回 true")
	check(b7.records.is_empty(), "R3-4a 撤销后记录清空")
	check(not b7.visitors.has(REIMU), "R3-4a 撤销后 visitors 清除")
	check(not b7.card_triggers.has("sig_once"), "R3-4a 撤销后 card_triggers 回退")
	check(not Rules._signature_daily_used(b7, "sig_once", DAY), "R3-4a 撤销后当日次数恢复")
	check(not Rules._signature_residence_locked(s7, b7, opts), "R3-4a 撤销后驻留锁解除")
	var plan7b := Rules.plan_turn(s7, b7, ev_once, opts, 0)
	check(str(plan7b.get("layer", "")) == "signature" and str(plan7b.get("pick", {}).get("card", {}).get("id", "")) == "sig_once", "R3-4a 撤销后可重新触发 sig_once")
	scene(failures == before, "R3-4a", "void_pending 撤回未出场访客同步恢复永久限次与驻留锁",
		"神社 480 触发 sig_once（pending）后立即 void_pending(灵梦)",
		"void=true records=0 triggers_has=false daily=false locked=false replan=%s" % str(plan7b.get("layer", "")))

	# R3-4b：已 presented 的记录禁止 void_pending；未 presented 的 reactive 记录可回退 consumed_hooks
	var b8 := empty_bucket()
	var st8 := fresh_store("r3_4b_presented")
	var prompt8 := ["答应帮灵梦修补赛钱箱"]
	var s8 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 11, {"hooks": prompt8})
	before = failures
	var plan8 := Rules.plan_turn(s8, b8, ev_p, opts, 0)
	var hid8 := str(plan8.get("hook_id", ""))
	check(str(plan8.get("layer", "")) == "reactive", "R3-4b 第一段 reactive 触发")
	if plan8.get("pick") is Dictionary:
		rec(st8, b8, stamp_of(DAY, 480, "hakurei_shrine", 11), plan8.pick)
	st8.presented(b8, stamp_of(DAY, 500, "hakurei_shrine", 12), {})
	check(not st8.void_pending(b8, REIMU), "R3-4b 已 presented 记录 void_pending 返回 false")
	check(b8.consumed_hooks.has(hid8), "R3-4b presented 后 consumed_hooks 保留")
	check(b8.card_triggers.has("rxn_promise"), "R3-4b presented 后 card_triggers 保留")
	check(b8.records.size() == 1, "R3-4b presented 后记录保留")
	var b9 := empty_bucket()
	var st9 := fresh_store("r3_4b_pending")
	var s9 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 11, {"hooks": prompt8})
	var plan9 := Rules.plan_turn(s9, b9, ev_p, opts, 0)
	var hid9 := str(plan9.get("hook_id", ""))
	check(str(plan9.get("layer", "")) == "reactive", "R3-4b 未 presented 分支触发 reactive")
	if plan9.get("pick") is Dictionary:
		rec(st9, b9, stamp_of(DAY, 480, "hakurei_shrine", 11), plan9.pick)
	check(st9.void_pending(b9, REIMU), "R3-4b 未 presented 记录 void_pending 返回 true")
	check(b9.records.is_empty() and b9.consumed_hooks.is_empty() and b9.card_triggers.is_empty(), "R3-4b 撤销后两张账本与记录清空")
	var bus9 := Rules.hook_bus(s9, b9, opts)
	check(bus9.size() == 1 and str(bus9[0].get("hook_id", "")) == hid9, "R3-4b 撤销后钩子重新可用")
	check(Rules.reactive_rows(s9, b9, ev_p, opts).size() == 1, "R3-4b 撤销后第一层候选恢复")
	var plan9b := Rules.plan_turn(s9, b9, ev_p, opts, 0)
	check(str(plan9b.get("layer", "")) == "reactive" and str(plan9b.get("hook_id", "")) == hid9, "R3-4b 撤销后可再次触发同一钩子")
	scene(failures == before, "R3-4b", "presented 后不可 void_pending；未出场 reactive 可完整回退",
		"同一 hist=11 的 reactive 记录分别走过 presented 与未 presented",
		"presented_void=false consumed_kept=true; pending_void=true consumed_after=0 bus_after=%d layer_after=%s" % [bus9.size(), str(plan9b.get("layer", ""))])
	group("R3 永久限次 + consumed_hooks + SL 回退 + void_pending")

# ---------------------------------------------------------------------------
# R4 双档同框、门控扩展与变体防绕过
# ---------------------------------------------------------------------------

func _r4() -> void:
	var probe := NameProbe.new()
	var p_reimu4 := person("hakurei_shrine", {"name": "博丽灵梦"})
	var p_marisa4 := person("hakurei_shrine", {"name": "雾雨魔理沙"})
	var people4 := {REIMU: p_reimu4, MARISA: p_marisa4}
	var opt_card := sig("sig_opt", REIMU, {"locations": ["hakurei_shrine"]}, {"optional_co_present": [MARISA]})
	var ev_opt := events_for([opt_card], "R4-opt")

	# R4-1a：optional_co_present 配角缺席不拦截并切换单人表现
	var s_abs := snap_at("hakurei_shrine", people4, DAY, 480, 1)
	var rows_abs := Rules.signature_rows(s_abs, empty_bucket(), ev_opt, gate_opts(1.0), [])
	var before := failures
	check(rows_abs.size() == 1, "R4-1a 配角缺席仍生成专属卡候选")
	if rows_abs.size() == 1:
		var row_a: Dictionary = rows_abs[0]
		check(row_a.get("solo", false) == true and row_a.get("co_present", true) == false, "R4-1a solo=true co_present=false")
		check((row_a.get("co_present_ids", ["x"]) as Array).is_empty(), "R4-1a co_present_ids 为空")
	var plan_abs := Rules.plan_turn(s_abs, empty_bucket(), ev_opt, gate_opts(1.0), 0)
	check(str(plan_abs.get("layer", "")) == "signature" and str(plan_abs.get("pick", {}).get("card", {}).get("id", "")) == "sig_opt", "R4-1a 缺席时仍触发 sig_opt")
	var pick_abs: Dictionary = plan_abs.get("pick", {})
	var out_abs: Dictionary = probe._apply_co_present(pick_abs) if not pick_abs.is_empty() else {}
	var note_abs := str(out_abs.get("card", {}).get("director_note", ""))
	var absent_line := "同框：雾雨魔理沙此刻不在场也未同行，只写博丽灵梦一人的单人表现，不提缺席角色。"
	check(note_abs.contains(absent_line), "R4-1a 缺勤注入完整单人表现句")
	check(note_abs.contains("单人表现") and note_abs.contains("雾雨魔理沙") and note_abs.contains("博丽灵梦"), "R4-1a 单人表现含配角与主角名")
	check(not note_abs.contains("双人互动"), "R4-1a 单人表现不含双人互动")
	var orig_note := str(pick_abs.get("card", {}).get("director_note", ""))
	check(not orig_note.contains("同框："), "R4-1a 原 pick.card 不被原地修改")
	scene(failures == before, "R4-1a", "optional_co_present 配角缺席不拦截并切单人表现",
		"神社 480，灵梦+魔理沙在 people，portraits={} companions=[]",
		"rows=%d solo=%s co_present=%s note_tail=%s" % [rows_abs.size(), str(rows_abs[0].get("solo", false)) if rows_abs.size() == 1 else "-", str(rows_abs[0].get("co_present", true)) if rows_abs.size() == 1 else "-", note_abs.right(46)])

	# R4-1b：optional_co_present 配角同行/在场时切双人表现
	var s_pre := snap_at("hakurei_shrine", people4, DAY, 480, 1, {"companions": [MARISA]})
	var rows_pre := Rules.signature_rows(s_pre, empty_bucket(), ev_opt, gate_opts(1.0), [])
	before = failures
	check(rows_pre.size() == 1, "R4-1b 同行时生成候选")
	var note_pre_show := ""
	if rows_pre.size() == 1:
		var row_b: Dictionary = rows_pre[0]
		check(row_b.get("co_present", false) == true and row_b.get("solo", true) == false, "R4-1b companions 命中 co_present=true solo=false")
		var ids_b: Array = row_b.get("co_present_ids", [])
		check(ids_b == [MARISA], "R4-1b co_present_ids=[魔理沙]")
		var out_pre: Dictionary = probe._apply_co_present(row_b)
		var note_pre := str(out_pre.get("card", {}).get("director_note", ""))
		note_pre_show = note_pre.right(30)
		var present_line := "同框：雾雨魔理沙此刻在场或同行，可依卡面展开双人互动。"
		check(note_pre.contains(present_line), "R4-1b 同框注入完整双人表现句")
		check(note_pre.contains("双人互动") and not note_pre.contains("单人表现"), "R4-1b 双人表现不含单人措辞")
	var s_pre2 := snap_at("hakurei_shrine", people4, DAY, 480, 1, {"portraits": {MARISA: true}})
	var rows_pre2 := Rules.signature_rows(s_pre2, empty_bucket(), ev_opt, gate_opts(1.0), [])
	check(rows_pre2.size() == 1 and rows_pre2[0].get("co_present", false) == true and (rows_pre2[0].get("co_present_ids", []) as Array) == [MARISA], "R4-1b portraits 命中同样 co_present=true")
	scene(failures == before, "R4-1b", "optional_co_present 配角在场/同行切双人表现",
		"companions=[魔理沙] 与 portraits={魔理沙:true} 两组",
		"companions_co=%s portraits_co=%s ids=%s note_tail=%s" % [str(rows_pre[0].get("co_present", false)) if rows_pre.size() == 1 else "-", str(rows_pre2[0].get("co_present", false)) if rows_pre2.size() == 1 else "-", str(rows_pre[0].get("co_present_ids", [])) if rows_pre.size() == 1 else "-", note_pre_show])

	# R4-2：required_co_present 跨房 100% 拦截；缺 portraits/companions 时 pending
	var req_card := sig("sig_req", REIMU, {"locations": ["hakurei_shrine"]}, {"required_co_present": [MARISA]})
	var ev_req := events_for([req_card], "R4-req")
	before = failures
	check(blocked_reason(s_abs, empty_bucket(), card_by(ev_req, "sig_req"), REIMU, p_reimu4) == "co_present_missing", "R4-2a 配角缺席报 co_present_missing")
	check(Rules.signature_rows(s_abs, empty_bucket(), ev_req, gate_opts(1.0), []).is_empty(), "R4-2a 必配缺席候选为空")
	check(str(Rules.plan_turn(s_abs, empty_bucket(), ev_req, gate_opts(1.0), 0).get("layer", "")) == "ambient", "R4-2a 必配缺席回落第三层")
	scene(failures == before, "R4-2a", "required_co_present 配角缺席 100% 拦截",
		"神社 480，required_co_present=[魔理沙]，portraits={} companions=[]",
		"blocked=co_present_missing rows=0 layer=ambient")
	before = failures
	var pend_variants: Array = []
	var sv1 := s_abs.duplicate(true)
	sv1.erase("portraits")
	pend_variants.append(sv1)
	var sv2 := s_abs.duplicate(true)
	sv2.erase("companions")
	pend_variants.append(sv2)
	var sv3 := s_abs.duplicate(true)
	sv3["portraits"] = []
	pend_variants.append(sv3)
	var pend_ok := 0
	var pend_detail: Array = []
	for vi in range(pend_variants.size()):
		var sv: Dictionary = pend_variants[vi]
		var br := blocked_reason(sv, empty_bucket(), card_by(ev_req, "sig_req"), REIMU, p_reimu4)
		var rows_v := Rules.signature_rows(sv, empty_bucket(), ev_req, gate_opts(1.0), [])
		var layer_v := str(Rules.plan_turn(sv, empty_bucket(), ev_req, gate_opts(1.0), 0).get("layer", ""))
		check(br == "co_present_pending", "R4-2b 变体%d 报 co_present_pending" % vi)
		check(rows_v.is_empty() and layer_v == "ambient", "R4-2b 变体%d 候选为空且回落第三层" % vi)
		if br == "co_present_pending" and rows_v.is_empty() and layer_v == "ambient":
			pend_ok += 1
		pend_detail.append(br)
	check(pend_ok == 3, "R4-2b 三种坏形状 3/3 pending 拦截")
	scene(failures == before, "R4-2b", "缺 portraits/companions 数据时 required 卡按 pending 拦截",
		"三变体：删除 portraits / 删除 companions / portraits=[]",
		"pending=%d/3 blocked=%s" % [pend_ok, str(pend_detail)])
	before = failures
	var s_ok := snap_at("hakurei_shrine", people4, DAY, 480, 1, {"companions": [MARISA], "portraits": {MARISA: true}})
	check(blocked_reason(s_ok, empty_bucket(), card_by(ev_req, "sig_req"), REIMU, p_reimu4) == "", "R4-2c 必配在场 blocked 为空")
	check(Rules.signature_rows(s_ok, empty_bucket(), ev_req, gate_opts(1.0), []).size() == 1, "R4-2c 必配在场生成候选")
	var plan_ok := Rules.plan_turn(s_ok, empty_bucket(), ev_req, gate_opts(1.0), 0)
	check(str(plan_ok.get("layer", "")) == "signature" and str(plan_ok.get("pick", {}).get("card", {}).get("id", "")) == "sig_req", "R4-2c 必配在场触发 sig_req")
	scene(failures == before, "R4-2c", "required_co_present 配角在场/同行放行",
		"神社 480，companions=[魔理沙] portraits={魔理沙:true}",
		"blocked='' rows=1 layer=%s card=%s" % [str(plan_ok.get("layer", "")), str(plan_ok.get("pick", {}).get("card", {}).get("id", ""))])

	# R4-3a：min_affection 精确门控
	var sig_min := sig("sig_min", REIMU, {"min_affection": 30})
	var sig_grump := sig("sig_grump", REIMU, {"max_affection": -1}, {"cadence_tier": "long"})
	var ev_gate := events_for([sig_min, sig_grump], "R4-gate")
	before = failures
	var p29 := person("hakurei_shrine", {"name": "灵梦", "affection": 29})
	var s29 := snap_at("hakurei_shrine", {REIMU: p29}, DAY, 480, 1)
	check(blocked_reason(s29, empty_bucket(), card_by(ev_gate, "sig_min"), REIMU, p29) == "min_affection", "R4-3a 好感 29 报 min_affection")
	check(Rules.signature_rows(s29, empty_bucket(), ev_gate, gate_opts(1.0), []).is_empty(), "R4-3a 好感 29 无候选")
	var p30 := person("hakurei_shrine", {"name": "灵梦", "affection": 30})
	var s30 := snap_at("hakurei_shrine", {REIMU: p30}, DAY, 480, 1)
	check(blocked_reason(s30, empty_bucket(), card_by(ev_gate, "sig_min"), REIMU, p30) == "", "R4-3a 好感 30 放行")
	var rows30 := Rules.signature_rows(s30, empty_bucket(), ev_gate, gate_opts(1.0), [])
	check(row_ids(rows30) == ["sig_min"], "R4-3a 好感 30 候选仅 sig_min")
	scene(failures == before, "R4-3a", "min_affection 精确门控（29 拒 / 30 过）",
		"同一 sig_min(min_affection=30)，affection 29 与 30",
		"aff29_blocked=min_affection aff30_rows=%s" % str(row_ids(rows30)))

	# R4-3b：max_affection 精确门控与负好感卡加载约束
	before = failures
	var p0 := person("hakurei_shrine", {"name": "灵梦", "affection": 0})
	var s0 := snap_at("hakurei_shrine", {REIMU: p0}, DAY, 480, 1)
	check(blocked_reason(s0, empty_bucket(), card_by(ev_gate, "sig_grump"), REIMU, p0) == "max_affection", "R4-3b 好感 0 报 max_affection")
	var pm1 := person("hakurei_shrine", {"name": "灵梦", "affection": -1})
	var sm1 := snap_at("hakurei_shrine", {REIMU: pm1}, DAY, 480, 1)
	check(blocked_reason(sm1, empty_bucket(), card_by(ev_gate, "sig_grump"), REIMU, pm1) == "", "R4-3b 好感 -1 放行")
	var rows_m1 := Rules.signature_rows(sm1, empty_bucket(), ev_gate, gate_opts(1.0), [])
	check(row_ids(rows_m1) == ["sig_grump"], "R4-3b 好感 -1 候选仅 sig_grump")
	var grump_short := sig("sig_grump_short", REIMU, {"max_affection": -1}, {"cadence_tier": "short"})
	var rep_bad := report([grump_short])
	check(rep_bad.get("cards", []).is_empty(), "R4-3b 负好感 short 档卡加载期拒收")
	var rej_bad: Array = rep_bad.get("rejected", [])
	check(rej_bad.size() == 1 and str(rej_bad[0].get("reason", "")) == "invalid_card", "R4-3b 拒收原因 invalid_card")
	scene(failures == before, "R4-3b", "max_affection 精确门控与负好感卡只许 long 档",
		"sig_grump(max_affection=-1,long) 对 affection 0/-1；sig_grump_short 加载",
		"aff0=max_affection aff-1_rows=%s short_rejected=%d" % [str(row_ids(rows_m1)), rej_bad.size()])

	# R4-3c：has_promise 精确门控（无 / 记忆钩子 / 外部钩子 / 要求无承诺）
	before = failures
	var p_r4c := person("hakurei_shrine", {"name": "灵梦"})
	var ev_hp := events_for([amb("rxn_has_promise", {"ids": [REIMU], "has_promise": true})], "R4-hp")
	var ev_nhp := events_for([amb("rxn_no_promise", {"ids": [REIMU], "has_promise": false})], "R4-nhp")
	var card_hp := card_by(ev_hp, "rxn_has_promise")
	var card_nhp := card_by(ev_nhp, "rxn_no_promise")
	var s_np := snap_at("hakurei_shrine", {REIMU: p_r4c}, DAY, 480, 1)
	check(blocked_reason(s_np, empty_bucket(), card_hp, REIMU, p_r4c) == "has_promise", "R4-3c 无承诺报 has_promise")
	check(Rules.reactive_rows(s_np, empty_bucket(), ev_hp, gate_opts(1.0), []).is_empty(), "R4-3c 无承诺第一层无候选")
	check(str(Rules.plan_turn(s_np, empty_bucket(), ev_hp, gate_opts(1.0), 0).get("layer", "")) == "ambient", "R4-3c 无承诺回落第三层")
	var pool_np := Rules.build_pool(s_np, empty_bucket(), ev_hp)
	var skipped_np: Dictionary = pool_np.get("skipped", {})
	check(pool_np.get("rows", []).is_empty() and int(skipped_np.get("has_promise", 0)) == 1, "R4-3c build_pool 拦截 has_promise")
	var s_wp := snap_at("hakurei_shrine", {REIMU: p_r4c}, DAY, 480, 1, {"hooks": ["答应帮灵梦修补赛钱箱"]})
	var bus_wp := Rules.hook_bus(s_wp, empty_bucket(), gate_opts(1.0))
	check(bus_wp.size() == 1, "R4-3c 记忆承诺钩子进入信号池")
	check(blocked_reason(s_wp, empty_bucket(), card_hp, REIMU, p_r4c) == "", "R4-3c 有记忆承诺放行")
	check(Rules.reactive_rows(s_wp, empty_bucket(), ev_hp, gate_opts(1.0)).size() == 1, "R4-3c 有记忆承诺第一层有候选")
	var plan_wp := Rules.plan_turn(s_wp, empty_bucket(), ev_hp, gate_opts(1.0), 0)
	check(str(plan_wp.get("layer", "")) == "reactive" and str(plan_wp.get("pick", {}).get("card", {}).get("id", "")) == "rxn_has_promise", "R4-3c 有记忆承诺触发 reactive")
	var stx := fresh_store("r4_3c")
	write_external(stx, JSON.stringify({"schema_version": 1, "hooks": [{"hook_id": "ext_p", "char_id": REIMU, "type": "untracked_promise", "summary": "记得归还借来的伞。", "source_day": DAY, "expires_day": 9, "hist_len": 1}]}))
	var ext := stx.external_hooks()
	check(ext.size() == 1, "R4-3c 外部承诺钩子解析")
	var s_xp := snap_at("hakurei_shrine", {REIMU: p_r4c}, DAY, 480, 1, {"external_hooks": ext})
	var rows_xp := Rules.reactive_rows(s_xp, empty_bucket(), ev_hp, gate_opts(1.0))
	check(rows_xp.size() == 1 and str(rows_xp[0].get("hook_id", "")) == "ext_p", "R4-3c 外部承诺匹配第一层")
	var plan_xp := Rules.plan_turn(s_xp, empty_bucket(), ev_hp, gate_opts(1.0), 0)
	check(str(plan_xp.get("layer", "")) == "reactive" and str(plan_xp.get("hook_id", "")) == "ext_p", "R4-3c 外部承诺触发 reactive")
	check(blocked_reason(s_np, empty_bucket(), card_nhp, REIMU, p_r4c) == "", "R4-3c has_promise=false 无承诺放行")
	check(blocked_reason(s_wp, empty_bucket(), card_nhp, REIMU, p_r4c) == "has_promise", "R4-3c has_promise=false 有承诺拦截")
	scene(failures == before, "R4-3c", "has_promise 精确门控（无/记忆/外部/要求无承诺）",
		"同一 has_promise:true/false 卡分别对无钩子、memory_hooks、外部 untracked_promise",
		"none=has_promise memory_plan=%s ext_plan=%s neg_no_promise='' neg_with_promise=%s" % [str(plan_wp.get("layer", "")), str(plan_xp.get("layer", "")), blocked_reason(s_wp, empty_bucket(), card_nhp, REIMU, p_r4c)])

	# R4-4：variants 越权卡加载期 100% 拒收
	before = failures
	var good_sig_var := sig("sig_variant", REIMU, {"locations": ["hakurei_shrine"]}, {"variants": [
		{"when": {"time_slots": ["morning"]}, "title": "清晨变体", "director_note": "清晨变体正文，只写一段当下的小事，把回应留给玩家。", "soft_move": false}]})
	var good_amb_var := amb("amb_variant", {}, {"variants": [
		{"when": {"has_memo": true, "has_agenda": false, "indoor": false}, "title": "备忘变体", "soft_move": true}]})
	var rogues: Array = [
		sig("rogue_weight", REIMU, {}, {"variants": [{"when": {"time_slots": ["morning"]}, "base_weight": 99.0}]}),
		sig("rogue_max", REIMU, {}, {"variants": [{"when": {}, "max_triggers": 5}]}),
		sig("rogue_co", REIMU, {}, {"variants": [{"when": {}, "required_co_present": [MARISA]}]}),
		sig("rogue_when", REIMU, {}, {"variants": [{"when": {"locations": ["hakurei_shrine"], "indoor": true}, "soft_move": true}]}),
		sig("rogue_note", REIMU, {}, {"variants": [{"director_note": "长".repeat(261), "soft_move": true}]}),
		sig("rogue_empty", REIMU, {}, {"variants": [{"when": {"indoor": true}}]}),
		sig("rogue_track", REIMU, {}, {"variants": [{"when": {}, "track": "ambient"}]}),
		sig("rogue_bool", REIMU, {}, {"variants": [{"when": {"has_memo": "yes"}}]}),
	]
	var all_cards: Array = [good_sig_var, good_amb_var]
	all_cards.append_array(rogues)
	var rep := report(all_cards)
	check(not rep.has("error"), "R4-4 事件包文档级合法")
	var kept_cards: Array = rep.get("cards", [])
	var rejected: Array = rep.get("rejected", [])
	var kept_ids: Array = []
	for kc: Variant in kept_cards:
		kept_ids.append(str((kc as Dictionary).get("id", "")))
	check(kept_cards.size() == 2 and kept_ids == ["sig_variant", "amb_variant"], "R4-4 仅两张合法变体卡通过")
	check(rejected.size() == 8, "R4-4 八张越权卡全部拒收")
	var all_invalid := true
	for rj: Variant in rejected:
		if not (rj is Dictionary) or str(rj.get("reason", "")) != "invalid_card":
			all_invalid = false
	check(all_invalid, "R4-4 拒收原因均为 invalid_card")
	var parsed_var := card_by(rep, "sig_variant")
	var pvars: Array = parsed_var.get("variants", [])
	check(pvars.size() == 1 and str(pvars[0].get("title", "")) == "清晨变体" and pvars[0].get("soft_move", true) == false, "R4-4 合法变体解析保留 title/soft_move")
	scene(failures == before, "R4-4", "variants 越权卡加载期 100% 拒收",
		"2 张合法变体卡 + 8 张越权变体卡（base_weight/max_triggers/required_co_present/when 越界/note 超长/空覆盖/track/bool 错型）",
		"kept=%d rejected=%d/%d invalid_card=true" % [kept_cards.size(), rejected.size(), rogues.size()])

	# R4-5：零引用 ForcePortraits
	before = failures
	var fp_files := [
		"mods/gensokyo_director/director_engine.gd",
		"mods/gensokyo_director/store.gd",
		"mods/gensokyo_director/director_content.gd",
		"mods/gensokyo_director/world.gd",
		"mods/gensokyo_director/notes.gd",
		"mods/gensokyo_director/director_ui.gd",
		"mods/autoloads/GensokyoDirector.gd",
	]
	var fp_hits := 0
	for fp: String in fp_files:
		var txt := _read_norm("res://" + fp)
		check(not txt.is_empty(), "R4-5 可读取 " + fp.get_file())
		if txt.contains("ForcePortraits"):
			fp_hits += 1
	check(fp_hits == 0, "R4-5 七个运行时脚本零 ForcePortraits 引用")
	scene(failures == before, "R4-5", "运行时零引用 ForcePortraits",
		"扫描 7 个运行时脚本全文",
		"files=%d force_portraits_hits=%d" % [fp_files.size(), fp_hits])

	# R4-4 的 rejected 数在 8 张越权卡中确为 8；此处释放探针节点。
	probe.free()
	group("R4 双档同框、门控扩展与变体防绕过")

# ---------------------------------------------------------------------------
# R5 损坏字段与坏信箱 pending 熔断
# ---------------------------------------------------------------------------

func _r5() -> void:
	var opts := gate_opts(1.0)
	var p_r := person("hakurei_shrine", {"name": "灵梦"})
	var p_marisa := person("hakurei_shrine", {"name": "雾雨魔理沙"})
	var sig_once := sig("sig_once", REIMU, {"locations": ["hakurei_shrine"]}, {"max_triggers": 1})
	var ev_s := events_for([sig_once], "R5-sig")
	var card_once := card_by(ev_s, "sig_once")
	var amb_plain := amb("amb_plain")
	var ev_plain := events_for([amb_plain], "R5-plain")
	var card_plain := card_by(ev_plain, "amb_plain")
	var rxn_p := amb("rxn_promise", {"ids": [REIMU], "has_promise": true, "hook_types": ["promise"]}, {"base_weight": 30.0})
	var ev_rxn := events_for([rxn_p], "R5-rxn")

	# R5-1a：六种非法 card_triggers 形状 → pending 熔断，普通卡不受影响
	var shapes: Array = [
		"bad",
		[],
		{"bad id!": []},
		{"sig_once": [{"total_mins": "x", "hist_len": 1}]},
		{"sig_once": [{"total_mins": -1, "hist_len": 0}]},
		{"sig_once": [{"total_mins": 1.5, "hist_len": 0}]},
	]
	var before := failures
	var ok_shapes := 0
	var shape_detail: Array = []
	for si in range(shapes.size()):
		var b := empty_bucket()
		b["card_triggers"] = shapes[si]
		Store._rebuild(b)
		var corrupt: bool = b.get("card_triggers_corrupt", false) == true
		var empty_ct: bool = b.card_triggers is Dictionary and (b.card_triggers as Dictionary).is_empty()
		var s := snap_at("hakurei_shrine", {REIMU: p_r}, DAY, 480, 1)
		var br := blocked_reason(s, b, card_once, REIMU, p_r)
		var rows_v := Rules.signature_rows(s, b, ev_s, opts, [])
		var layer_v := str(Rules.plan_turn(s, b, ev_s, opts, 0).get("layer", ""))
		var plain_ok := blocked_reason(s, b, card_plain, REIMU, p_r) == ""
		check(corrupt and empty_ct, "R5-1a 形状%d 标记损坏并清空" % si)
		check(br == "card_triggers_pending", "R5-1a 形状%d 限次卡报 card_triggers_pending" % si)
		check(rows_v.is_empty() and layer_v == "ambient", "R5-1a 形状%d 候选为空且回落第三层" % si)
		check(plain_ok, "R5-1a 形状%d 无 max_triggers 卡不受影响" % si)
		if corrupt and empty_ct and br == "card_triggers_pending" and rows_v.is_empty() and layer_v == "ambient" and plain_ok:
			ok_shapes += 1
		shape_detail.append(br)
	check(ok_shapes == 6, "R5-1a 六种非法形状 6/6 熔断")
	var b_old := {"records": [], "visitors": {}}
	Store._rebuild(b_old)
	var s_old := snap_at("hakurei_shrine", {REIMU: p_r}, DAY, 480, 1)
	check(b_old.get("card_triggers") is Dictionary and (b_old.get("card_triggers") as Dictionary).is_empty(), "R5-1a 老存档缺字段补空 card_triggers")
	check(b_old.get("consumed_hooks") is Dictionary and (b_old.get("consumed_hooks") as Dictionary).is_empty(), "R5-1a 老存档缺字段补空 consumed_hooks")
	check(not b_old.has("card_triggers_corrupt") and not b_old.has("consumed_hooks_corrupt"), "R5-1a 老存档不标损坏")
	check(blocked_reason(s_old, b_old, card_once, REIMU, p_r) == "", "R5-1a 老存档限次卡按 0 次放行")
	scene(failures == before, "R5-1a", "篡改 card_triggers 六种坏形状全部 pending 熔断",
		"形状 非字典/数组/非法键/非数值时间戳/负数/小数；另测老存档缺字段",
		"shapes_blocked=%d/6 old_save_clean=true detail=%s" % [ok_shapes, str(shape_detail)])

	# R5-1b：落盘存档篡改后读档不崩溃，损坏标记粘性
	before = failures
	var stl := fresh_store("r5_load")
	var key := "1".repeat(32)
	var slot_doc := {"records": [], "visitors": {}, "opening_ticks": {}, "visited_nodes": {},
		"card_triggers": {"sig_once": "tampered"}, "consumed_hooks": {}}
	check(write_text(stl.directory.path_join(Store.STATE), JSON.stringify({"version": 1, "worlds": {key: slot_doc}})), "R5-1b 写入篡改存档夹具")
	check(stl.load_state(), "R5-1b 篡改存档可加载不崩溃")
	var bucket: Dictionary = stl.slot(key)
	check(bucket.get("card_triggers_corrupt", false) == true, "R5-1b 读档后 card_triggers_corrupt=true")
	check(bucket.get("card_triggers") is Dictionary and (bucket.get("card_triggers") as Dictionary).is_empty(), "R5-1b 读档后 card_triggers 清空")
	var disk_doc: Variant = JSON.parse_string(_read_norm(stl.directory.path_join(Store.STATE)))
	var disk_corrupt := false
	if disk_doc is Dictionary and disk_doc.get("worlds", {}) is Dictionary:
		var wd: Dictionary = disk_doc.worlds
		if wd.get(key, {}) is Dictionary:
			disk_corrupt = (wd[key] as Dictionary).get("card_triggers_corrupt", false) == true
	check(disk_corrupt, "R5-1b 损坏标记已落盘")
	var s_l := snap_at("hakurei_shrine", {REIMU: p_r}, DAY, 480, 1)
	check(blocked_reason(s_l, bucket, card_once, REIMU, p_r) == "card_triggers_pending", "R5-1b 读档后限次卡 pending 拦截")
	check(str(Rules.plan_turn(s_l, bucket, ev_s, opts, 0).get("layer", "")) == "ambient", "R5-1b 读档后限次卡不触第二层")
	var stl2 := Store.new()
	stl2.directory = stl.directory
	stl2.defaults_dir = "res://build/v1_4_no_defaults"
	stl2.options = base_opts()
	check(stl2.load_state(), "R5-1b 二次读档成功")
	var bucket2: Dictionary = stl2.slot(key)
	check(bucket2.get("card_triggers_corrupt", false) == true, "R5-1b 损坏标记粘性保留")
	check(blocked_reason(s_l, bucket2, card_once, REIMU, p_r) == "card_triggers_pending", "R5-1b 二次读档后仍 pending 拦截")
	scene(failures == before, "R5-1b", "落盘 card_triggers 被篡改：读档不崩溃且损坏态粘性拦截",
		"state 文件 worlds[key].card_triggers={sig_once:'tampered'}，连续两次 Store.load_state",
		"loaded=true corrupt=%s disk_flag=%s blocked=%s layer=ambient reload_corrupt=%s" % [str(bucket.get("card_triggers_corrupt", false)), str(disk_corrupt), blocked_reason(s_l, bucket, card_once, REIMU, p_r), str(bucket2.get("card_triggers_corrupt", false))])

	# R5-1c：七种非法 consumed_hooks → hook_bus 整池空、第一层不出卡
	before = failures
	var bad_consumed: Array = [
		{"h": "oops"},
		[],
		{"": {"total_mins": 0, "hist_len": 0}},
		{"h": {"total_mins": "x", "hist_len": 1}},
		{"h": {"total_mins": -1, "hist_len": 0}},
		{"h": {"total_mins": 0, "hist_len": 0.5}},
		{"k".repeat(129): {"total_mins": 0, "hist_len": 0}},
	]
	var ok_consumed := 0
	var s_h := snap_at("hakurei_shrine", {REIMU: p_r}, DAY, 480, 1, {"hooks": ["答应帮灵梦修补赛钱箱"]})
	for ci in range(bad_consumed.size()):
		var bc := empty_bucket()
		bc["consumed_hooks"] = bad_consumed[ci]
		Store._rebuild(bc)
		var corrupt_c: bool = bc.get("consumed_hooks_corrupt", false) == true
		var empty_ch: bool = bc.consumed_hooks is Dictionary and (bc.consumed_hooks as Dictionary).is_empty()
		check(corrupt_c and empty_ch, "R5-1c 形状%d 标记 consumed_hooks_corrupt 并清空" % ci)
		var bus_c := Rules.hook_bus(s_h, bc, opts)
		var rows_c := Rules.reactive_rows(s_h, bc, ev_rxn, opts)
		var layer_c := str(Rules.plan_turn(s_h, bc, ev_rxn, opts, 0).get("layer", ""))
		check(bus_c.is_empty() and rows_c.is_empty() and layer_c == "ambient", "R5-1c 形状%d 信号池空且不触第一层" % ci)
		if corrupt_c and empty_ch and bus_c.is_empty() and rows_c.is_empty() and layer_c == "ambient":
			ok_consumed += 1
	check(ok_consumed == 7, "R5-1c 七种非法 consumed_hooks 形状 7/7 熔断")
	var s_flag := s_h.duplicate(true)
	s_flag["consumed_hooks_corrupt"] = true
	check(Rules.hook_bus(s_flag, empty_bucket(), opts).is_empty(), "R5-1c 快照侧 consumed_hooks_corrupt 也熔断信号池")
	scene(failures == before, "R5-1c", "篡改 consumed_hooks 七种坏形状全部熔断信号池",
		"形状 值非字典/数组/空键/非数值/负数/小数/超长键；另测快照侧标记",
		"shapes_blocked=%d/7 snapshot_flag_bus=0" % ok_consumed)

	# R5-2：坏同框数据下 required/pending 与 optional 单人兜底
	before = failures
	var sig_req := sig("sig_req", REIMU, {"locations": ["hakurei_shrine"]}, {"required_co_present": [MARISA]})
	var sig_opt := sig("sig_opt", REIMU, {"locations": ["hakurei_shrine"]}, {"optional_co_present": [MARISA]})
	var ev_co := events_for([sig_req, sig_opt], "R5-co")
	var ev_req_only := events_for([sig_req], "R5-req")
	var s_base := snap_at("hakurei_shrine", {REIMU: p_r, MARISA: p_marisa}, DAY, 480, 1)
	var co_variants: Array = []
	var cv1 := s_base.duplicate(true)
	cv1.erase("portraits")
	co_variants.append(cv1)
	var cv2 := s_base.duplicate(true)
	cv2.erase("companions")
	co_variants.append(cv2)
	var cv3 := s_base.duplicate(true)
	cv3["portraits"] = []
	co_variants.append(cv3)
	var ok_co := 0
	for vi in range(co_variants.size()):
		var sv: Dictionary = co_variants[vi]
		var br_req := blocked_reason(sv, empty_bucket(), card_by(ev_co, "sig_req"), REIMU, p_r)
		check(br_req == "co_present_pending", "R5-2 变体%d required 卡报 co_present_pending" % vi)
		var rows_co := Rules.signature_rows(sv, empty_bucket(), ev_co, gate_opts(1.0), [])
		var opt_ok: bool = rows_co.size() == 1 and row_ids(rows_co) == ["sig_opt"] and rows_co[0].get("solo", false) == true and rows_co[0].get("co_present", true) == false
		check(opt_ok, "R5-2 变体%d optional 卡仍以单人表现生成" % vi)
		var req_layer := str(Rules.plan_turn(sv, empty_bucket(), ev_req_only, gate_opts(1.0), 0).get("layer", ""))
		var co_layer := str(Rules.plan_turn(sv, empty_bucket(), ev_co, gate_opts(1.0), 0).get("layer", ""))
		var co_pick := str(Rules.plan_turn(sv, empty_bucket(), ev_co, gate_opts(1.0), 0).get("pick", {}).get("card", {}).get("id", ""))
		check(req_layer == "ambient", "R5-2 变体%d 仅 required 卡时回落第三层" % vi)
		check(co_layer == "signature" and co_pick == "sig_opt", "R5-2 变体%d 同池时只放行 optional 卡" % vi)
		if br_req == "co_present_pending" and opt_ok and req_layer == "ambient" and co_layer == "signature" and co_pick == "sig_opt":
			ok_co += 1
	check(ok_co == 3, "R5-2 三种坏形状 3/3 处理正确")
	scene(failures == before, "R5-2", "坏同框数据：required 按 pending 拦截，optional 切单人",
		"三变体：删除 portraits / 删除 companions / portraits=[]；同池含 sig_req+sig_opt",
		"variants_ok=%d/3 required_pending=true optional_solo=true" % ok_co)

	# R5-3：外部信箱损坏 / 非法结构 / 混合文档逐条过滤 / 未来 hist_len 失效
	before = failures
	var ste := fresh_store("r5_ext")
	check(ste.external_hooks().is_empty(), "R5-3 缺文件返回空")
	var bad_texts: Array = [
		"{ broken json",
		"{\"schema_version\":2,\"hooks\":[]}",
		"{\"schema_version\":1,\"hooks\":{}}",
		"{\"schema_version\":1}",
	]
	var ev_rxn_ext := events_for([amb("rxn_ext", {"ids": [REIMU], "hook_types": ["rumor_tip"]})], "R5-ext")
	var s_bad := snap_at("hakurei_shrine", {REIMU: p_r}, DAY, 480, 5, {"external_hooks": []})
	var ok_bad := 0
	for bi in range(bad_texts.size()):
		write_external(ste, str(bad_texts[bi]))
		var eh := ste.external_hooks()
		check(eh.is_empty(), "R5-3 坏信箱%d 解析为空" % bi)
		var plan_b := Rules.plan_turn(s_bad, empty_bucket(), ev_rxn_ext, opts, 0)
		check(str(plan_b.get("layer", "")) == "ambient", "R5-3 坏信箱%d 不触发第一层" % bi)
		if eh.is_empty() and str(plan_b.get("layer", "")) == "ambient":
			ok_bad += 1
	check(ok_bad == 4, "R5-3 四种坏信箱 4/4 静默跳过")
	var mixed := {"schema_version": 1, "hooks": [
		{"hook_id": "ext_ok", "char_id": REIMU, "type": "rumor_tip", "summary": "灵梦听见了集市附近的传言。", "source_day": DAY, "expires_day": 8},
		{"hook_id": "ext_future", "char_id": REIMU, "type": "rumor_tip", "summary": "未来的钩子。", "source_day": 9, "expires_day": 12},
		{"hook_id": "ext_expired", "char_id": REIMU, "type": "rumor_tip", "summary": "过期的钩子。", "source_day": 4, "expires_day": 4},
		{"hook_id": "ext_unknown", "char_id": "char_nobody", "type": "rumor_tip", "summary": "未知角色。", "source_day": DAY, "expires_day": 9},
		{"hook_id": "ext_badtype", "char_id": REIMU, "type": 7, "summary": "类型非法。", "source_day": DAY, "expires_day": 9},
		{"hook_id": "ext_nosrc", "char_id": REIMU, "type": "rumor_tip", "summary": "缺来源日。", "expires_day": 9},
		{"hook_id": "x".repeat(129), "char_id": REIMU, "type": "rumor_tip", "summary": "ID过长。", "source_day": DAY, "expires_day": 9},
		{"hook_id": "ext_badsum", "char_id": REIMU, "type": "rumor_tip", "summary": 123, "source_day": DAY, "expires_day": 9},
		"oops",
		{"hook_id": "  ", "char_id": REIMU, "type": "rumor_tip", "summary": "空ID。", "source_day": DAY, "expires_day": 9},
		{"hook_id": "ext_hist_future", "char_id": REIMU, "type": "rumor_tip", "summary": "旧局部 hist 很大。", "source_day": DAY, "expires_day": 8, "hist_len": 999},
		{"hook_id": "ext_total_future", "char_id": REIMU, "type": "rumor_tip", "summary": "全局时间在将来。", "source_day": DAY, "expires_day": 8, "source_total_mins": 99999, "hist_len": 1},
		{"hook_id": "ext_total_ok", "char_id": REIMU, "type": "rumor_tip", "summary": "全局时间已到。", "source_day": DAY, "expires_day": 8, "source_total_mins": 7000, "hist_len": 1},
		{"hook_id": "ext_legacy_nohist", "char_id": REIMU, "type": "rumor_tip", "summary": "旧版无 hist 字段。", "source_day": DAY, "expires_day": 8},
	]}
	write_external(ste, JSON.stringify(mixed))
	var ext_all := ste.external_hooks()
	var ext_ids: Array = []
	for ev2: Variant in ext_all:
		ext_ids.append(str((ev2 as Dictionary).get("hook_id", "")))
	check(ext_ids == ["ext_ok", "ext_future", "ext_expired", "ext_unknown", "ext_hist_future", "ext_total_future", "ext_total_ok", "ext_legacy_nohist"], "R5-3 混合文档保留 8 条结构合法条目")
	var s_mix := snap_at("hakurei_shrine", {REIMU: p_r}, DAY, 480, 5, {"external_hooks": ext_all})
	var bus_mix := Rules.hook_bus(s_mix, empty_bucket(), opts)
	var bus_ids: Array = []
	for hv: Variant in bus_mix:
		bus_ids.append(str((hv as Dictionary).get("hook_id", "")))
	check(bus_ids == ["ext_ok", "ext_hist_future", "ext_total_ok", "ext_legacy_nohist"], "R5-3 只按全局时间与来源日过滤，旧 hist_len 不再误杀")
	var rows_mix := Rules.reactive_rows(s_mix, empty_bucket(), ev_rxn_ext, opts)
	check(rows_mix.size() == 4, "R5-3 混合信箱生成 4 条第一层候选")
	var plan_mix := Rules.plan_turn(s_mix, empty_bucket(), ev_rxn_ext, opts, 0)
	check(str(plan_mix.get("layer", "")) == "reactive" and str(plan_mix.get("hook_id", "")) in bus_ids, "R5-3 混合信箱触发一条合法钩子")
	check(str(plan_mix.get("pick", {}).get("card", {}).get("director_note", "")).contains("灵梦听见了集市附近的传言。") or str(plan_mix.get("pick", {}).get("card", {}).get("director_note", "")).contains("全局时间已到。") or str(plan_mix.get("pick", {}).get("card", {}).get("director_note", "")).contains("旧局部") or str(plan_mix.get("pick", {}).get("card", {}).get("director_note", "")).contains("旧版无"), "R5-3 钩子摘要进入卡面")
	var stb := ste.slot("r1r9")
	check(stb.records.is_empty(), "R5-3 新桶为空")
	rec(ste, stb, stamp_of(DAY, 480, "hakurei_shrine", 5), make_pick(card_by(ev_rxn_ext, "rxn_ext"), REIMU, "reactive", 0, "ext_ok"))
	check(stb.consumed_hooks.has("ext_ok"), "R5-3 ext_ok 消费落账")
	if stb.consumed_hooks.has("ext_ok"):
		var cm: Dictionary = stb.consumed_hooks["ext_ok"]
		check(int(cm.total_mins) == 7680 and int(cm.hist_len) == 5, "R5-3 ext_ok 消费时间戳 7680/5")
	var ext_ref := ste.external_hooks()
	check(ext_ref.size() == 8, "R5-3 消费后外部信箱仍返回 8 条")
	var s_mix2 := snap_at("hakurei_shrine", {REIMU: p_r}, DAY, 600, 6, {"external_hooks": ext_ref})
	var bus_after := Rules.hook_bus(s_mix2, stb, opts)
	var after_ids: Array = []
	for hv: Variant in bus_after:
		after_ids.append(str((hv as Dictionary).get("hook_id", "")))
	check(after_ids == ["ext_hist_future", "ext_total_ok", "ext_legacy_nohist"], "R5-3 全局时间之后/过期/未知/已消费被过滤，已消费不复活")
	check(str(Rules.plan_turn(s_mix2, stb, ev_rxn_ext, opts, 1).get("layer", "")) == "ambient", "R5-3 第一层当日额度已用尽时回落第三层")
	check(Rules.hook_bus(s_mix2, stb, opts).size() == 3, "R5-3 消费后仍有 3 条合法信号")
	scene(failures == before, "R5-3", "坏信箱/未来全局时间/过期/未知角色 全部 0 误放行且 0 崩溃，旧 hist_len 忽略",
		"坏 JSON/schema2/hooks 非数组/缺 hooks；混合 14 条信箱 day=5 hist=5→6",
		"bad=%d/4 kept=%s bus=%s after_consumed=%s" % [ok_bad, str(ext_ids), str(bus_ids), str(after_ids)])
	group("R5 损坏字段与坏信箱 pending 熔断")

# ---------------------------------------------------------------------------
# B1 盲审返工必补黑盒：variants / hook 双分支 / 双钩共存 / 包加载 /
#    自定义节奏多回合 / 源码 1–4 项修复回归
# ---------------------------------------------------------------------------

func _b1() -> void:
	var opts := gate_opts(1.0)
	var p_reimu := person("hakurei_shrine", {"name": "灵梦"})

	# B1-1a：variants 运行期按 when 选中、覆盖三字段、不污染原卡
	var variant_raw := amb("amb_runtime_variant", {}, {"title": "原卡标题", "variants": [
		{"when": {"time_slots": ["morning"]}, "title": "清晨标题",
			"director_note": "清晨变体正文，只写当下的一件小事，把回应留给玩家。", "soft_move": true},
		{"when": {"time_slots": ["morning"], "has_memo": true}, "title": "备忘标题",
			"director_note": "备忘变体正文，接上最近一次记录里的细节。", "soft_move": false}]})
	var ev_var := events_for([variant_raw], "B1-variants")
	var vcard := card_by(ev_var, "amb_runtime_variant")
	var before := failures
	var ctx_morning := {"time_slot": "morning", "indoor_state": "outdoor"}
	var v_plain := Notes._variant(vcard, ctx_morning, "", "")
	check(str(v_plain.get("title", "")) == "清晨标题", "B1-1a 变体按 morning 选中并覆盖 title")
	check(str(v_plain.get("director_note", "")).contains("清晨变体正文"), "B1-1a 变体覆盖 director_note")
	check(v_plain.get("soft_move", false) == true, "B1-1a 变体覆盖 soft_move=true")
	var v_memo := Notes._variant(vcard, ctx_morning, "", "记得买茶叶")
	check(str(v_memo.get("title", "")) == "备忘标题", "B1-1a 多条件变体按条件规模取最具体")
	check(v_memo.get("soft_move", true) == false, "B1-1a 最具体变体覆盖 soft_move=false")
	var v_noon := Notes._variant(vcard, {"time_slot": "noon", "indoor_state": "outdoor"}, "", "")
	check(str(v_noon.get("title", "")) == "原卡标题", "B1-1a 无匹配保留原卡 title")
	check(str(v_noon.get("director_note", "")) == AMB_NOTE, "B1-1a 无匹配保留原卡 director_note")
	check(str(vcard.get("title", "")) == "原卡标题" and str(vcard.get("director_note", "")) == AMB_NOTE and not vcard.has("soft_move"), "B1-1a 运行期渲染不污染原卡字典")
	scene(failures == before, "B1-1a", "variants 运行期按 when 选中并覆盖 title/director_note/soft_move",
		"早间 ctx + 两条变体（条件规模 1/2）+ 午间无匹配",
		"plain=%s memo=%s noon=%s card_title=%s" % [str(v_plain.get("title", "")), str(v_memo.get("title", "")), str(v_noon.get("title", "")), str(vcard.get("title", ""))])

	# B1-1b：{hook_summary} 原位替换与无占位符末尾追加双分支
	before = failures
	var row_slot := {"card": {"id": "note_slot", "director_note": "她敲了敲门。{hook_summary}随后侧过身。"}}
	var out_slot := Rules.inject_hook(row_slot, "她托你带句话。")
	var note_slot := str(out_slot.get("card", {}).get("director_note", ""))
	check(note_slot == "她敲了敲门。她托你带句话。随后侧过身。", "B1-1b 占位符原位替换")
	check(not note_slot.contains("{hook_summary}") and not note_slot.contains("钩子线索"), "B1-1b 替换分支不残留占位符与追加句")
	var row_append := {"card": {"id": "note_append", "director_note": "她敲了敲门。"}}
	var out_append := Rules.inject_hook(row_append, "她托你带句话")
	var note_append := str(out_append.get("card", {}).get("director_note", ""))
	check(note_append == "她敲了敲门。\n她托你带句话。", "B1-1b 无占位符以自然句追加，不带元词汇前缀")
	var row_long := {"card": {"id": "note_long", "director_note": "她敲了敲门。"}}
	var out_long := Rules.inject_hook(row_long, "{" + "长".repeat(80) + "}")
	var note_long := str(out_long.get("card", {}).get("director_note", ""))
	check(note_long.contains("长".repeat(70)) and not note_long.contains("长".repeat(71)), "B1-1b 摘要剥离花括号并智能截断到 70 字")
	check(not note_long.contains("{") and not note_long.contains("钩子线索"), "B1-1b 摘要不超长且无元词汇")
	var row_empty := {"card": {"id": "note_empty", "director_note": "她敲了敲门。"}}
	check(str(Rules.inject_hook(row_empty, "  ").get("card", {}).get("director_note", "")) == "她敲了敲门。", "B1-1b 空摘要整行省略")
	check(str(row_slot.get("card", {}).get("director_note", "")) == "她敲了敲门。{hook_summary}随后侧过身。" and str(row_append.get("card", {}).get("director_note", "")) == "她敲了敲门。", "B1-1b 注入不污染原行卡字典")
	scene(failures == before, "B1-1b", "{hook_summary} 占位符替换与自然句追加双分支",
		"含占位符 / 无占位符 / 超长含花括号摘要 / 空摘要",
		"slot=%s append=%s long_tail=%s" % [note_slot, note_append, note_long.right(12)])

	# B1-2：external_hooks 与原生 memory_hooks 同回合共存
	before = failures
	var p_marisa := person("hakurei_shrine", {"name": "雾雨魔理沙"})
	var people := {REIMU: p_reimu, MARISA: p_marisa}
	var rxn_both := amb("rxn_both", {"ids": [REIMU], "hook_types": ["promise", "untracked_promise"]}, {"base_weight": 30.0})
	var ev_both := events_for([rxn_both], "B1-coexist")
	var prompt := ["答应帮灵梦整理赛钱箱的账目", "答应帮灵梦整理赛钱箱的账目"]
	var ext := [{"hook_id": "ext_coexist", "char_id": REIMU, "type": "untracked_promise", "summary": "记得把借走的伞还回来。", "source_day": DAY, "expires_day": 9, "hist_len": 1}]
	var b := empty_bucket()
	var st := fresh_store("b1_coexist")
	var s5 := snap_at("hakurei_shrine", people, DAY, 480, 1, {"hooks": prompt, "external_hooks": ext})
	var bus := Rules.hook_bus(s5, b, opts)
	check(bus.size() == 2, "B1-2 原生记忆钩子与外部钩子同回合共存")
	var mem_id := ""
	if bus.size() == 2:
		check(str(bus[0].get("source", "")) == "memory" and str(bus[0].get("hook_id", "")) != "", "B1-2 记忆钩子优先排在信号池前部")
		check(str(bus[1].get("source", "")) == "external" and str(bus[1].get("hook_id", "")) == "ext_coexist", "B1-2 外部钩子排在记忆钩子之后")
		mem_id = str(bus[0].get("hook_id", ""))
	check(mem_id != "" and mem_id != "ext_coexist", "B1-2 记忆钩子重复文本去重后仅一条")
	var mem_n := 0
	for hv: Variant in bus:
		if str((hv as Dictionary).get("source", "")) == "memory":
			mem_n += 1
	check(mem_n == 1, "B1-2 同回合记忆钩子 1 条")
	var rows := Rules.reactive_rows(s5, b, ev_both, opts, bus)
	check(rows.size() == 2 and str(rows[0].get("card", {}).get("id", "")) == "rxn_both" and str(rows[1].get("card", {}).get("id", "")) == "rxn_both", "B1-2 两个钩子各生成一条第一层候选")
	var plan := Rules.plan_turn(s5, b, ev_both, opts, 0)
	var first_hid := str(plan.get("hook_id", ""))
	check(str(plan.get("layer", "")) == "reactive" and str(plan.get("pick", {}).get("card", {}).get("id", "")) == "rxn_both", "B1-2 共存回合命中第一层")
	check(first_hid == mem_id or first_hid == "ext_coexist", "B1-2 同回合只抽中其中一条钩子")
	if plan.get("pick") is Dictionary:
		rec(st, b, stamp_of(DAY, 480, "hakurei_shrine", 1), plan.pick)
	check(b.consumed_hooks.size() == 1 and b.consumed_hooks.has(first_hid), "B1-2 同回合只消费一条钩子")
	check(Rules.reactive_rows(s5, b, ev_both, opts).is_empty(), "B1-2 daily_cap=1 下同回合不再出第二张")
	var s6 := snap_at("hakurei_shrine", people, 6, 480, 2, {"hooks": prompt, "external_hooks": ext})
	var bus6 := Rules.hook_bus(s6, b, opts)
	var remaining := "ext_coexist" if first_hid == mem_id else mem_id
	check(bus6.size() == 1 and str(bus6[0].get("hook_id", "")) == remaining, "B1-2 次日仅剩未消费钩子")
	var plan6 := Rules.plan_turn(s6, b, ev_both, opts, 5)
	check(str(plan6.get("layer", "")) == "reactive" and str(plan6.get("hook_id", "")) == remaining, "B1-2 次日接力触发未消费钩子")
	scene(failures == before, "B1-2", "外部信箱与原生记忆钩子同回合共存、去重与次日接力",
		"day5 重复承诺 + ext_coexist，同一追问卡；day6 hist2 再来",
		"bus=%d order=[%s,%s] first=%s day6_bus=%s day6_plan=%s" % [bus.size(), str(bus[0].get("source", "")) if bus.size() > 0 else "-", str(bus[1].get("source", "")) if bus.size() > 1 else "-", first_hid, str(bus6[0].get("hook_id", "")) if bus6.size() == 1 else "-", str(plan6.get("hook_id", ""))])

	# B1-3：Content.load_event_packs() 真实目录端到端加载
	before = failures
	var abs_packs := ProjectSettings.globalize_path(suite_dir).path_join("b1_packs")
	var main_doc := {"defaults": {}, "cards": [
		amb("pack_main", {}, {"base_weight": 30.0}),
		sig("pack_sig", REIMU, {"locations": ["hakurei_shrine"]})]}
	var pack_a := {"defaults": {}, "cards": [
		amb("pack_main", {}, {"title": "覆盖后标题", "base_weight": 50.0}),
		amb("pack_new")]}
	var pack_b := {"defaults": {}, "cards": [
		{"id": "pack_bad_weight", "title": "非法裸权重", "track": "signature", "rarity_tier": "common",
			"cadence_tier": "short", "when": {"ids": [REIMU]}, "director_note": LOVE_NOTE, "base_weight": 50.0},
		{"id": "pack_bad_cd", "title": "非法裸冷却", "track": "signature", "rarity_tier": "common",
			"cadence_tier": "short", "when": {"ids": [REIMU]}, "director_note": LOVE_NOTE, "cooldown_mins": 180},
		{"id": "pack_bad_ids", "title": "非法双人专属", "track": "signature", "rarity_tier": "common",
			"cadence_tier": "short", "when": {"ids": [REIMU, MARISA]}, "director_note": LOVE_NOTE},
		sig("pack_sig2", MARISA, {"locations": ["human_village"]})]}
	check(write_text(abs_packs.path_join("a_pack.json"), JSON.stringify(pack_a)), "B1-3 写入 a 包夹具")
	check(write_text(abs_packs.path_join("b_pack.json"), JSON.stringify(pack_b)), "B1-3 写入 b 包夹具")
	var loaded := Content.load_event_packs(main_doc, abs_packs)
	check(not loaded.has("error"), "B1-3 主文档与真实目录加载无文档级错误")
	var loaded_cards: Array = loaded.get("cards", [])
	check(loaded_cards.size() == 4, "B1-3 主 2 张 + a 包覆盖/新增 + b 包新增共 4 张")
	var main_card := card_by(loaded, "pack_main")
	check(str(main_card.get("title", "")) == "覆盖后标题" and is_equal_approx(float(main_card.get("base_weight", 0.0)), 50.0), "B1-3 同名卡按加载顺序原位覆盖")
	check(card_by(loaded, "pack_new").get("id", "") == "pack_new" and card_by(loaded, "pack_sig2").get("id", "") == "pack_sig2", "B1-3 包内新增卡全部并入")
	var rejected: Array = loaded.get("rejected", [])
	var rej_ids: Array = []
	var rej_packs_ok := true
	for rv: Variant in rejected:
		var rd: Dictionary = rv
		rej_ids.append(str(rd.get("id", "")))
		if int(rd.get("pack", -1)) != 2 or str(rd.get("reason", "")) != "invalid_card":
			rej_packs_ok = false
	rej_ids.sort()
	check(rejected.size() == 3 and rej_ids == ["pack_bad_cd", "pack_bad_ids", "pack_bad_weight"], "B1-3 Track B 裸 base_weight / 裸 cooldown_mins / 双人专属各拒收一张")
	check(rej_packs_ok, "B1-3 拒收条目归属 b 包且原因 invalid_card")
	var no_dir := Content.load_event_packs(main_doc, abs_packs + "_missing")
	check(not no_dir.has("error") and (no_dir.get("cards", []) as Array).size() == 2 and (no_dir.get("rejected", []) as Array).is_empty(), "B1-3 包目录不存在时仅返回主文档")

	# B1-3b：BUILTIN_PACKS_DIR 内置包加载、缺失静默跳过与外置同 id 原位覆盖
	var abs_builtin := ProjectSettings.globalize_path(suite_dir).path_join("b1_builtin")
	var abs_ext_override := ProjectSettings.globalize_path(suite_dir).path_join("b1_ext_override")
	var builtin_doc := {"defaults": {}, "cards": [
		sig("builtin_sig", REIMU, {"locations": ["hakurei_shrine"]}),
		amb("builtin_reactive", {"ids": [REIMU], "hook_types": ["promise"]}, {"base_weight": 30.0}),
		amb("shared_override", {}, {"title": "内置旧标题", "base_weight": 12.0})]}
	var ext_override_doc := {"defaults": {}, "cards": [
		amb("shared_override", {}, {"title": "外置覆盖标题", "base_weight": 33.0}),
		amb("ext_new")]}
	check(write_text(abs_builtin.path_join("01_builtin.json"), JSON.stringify(builtin_doc)), "B1-3 写入内置包夹具")
	check(write_text(abs_ext_override.path_join("01_ext.json"), JSON.stringify(ext_override_doc)), "B1-3 写入外置覆盖包夹具")
	var override_main := {"defaults": {}, "cards": [amb("base_only")]}
	var miss_builtin := Content.load_event_packs(override_main, abs_ext_override, abs_builtin + "_missing")
	var miss_dir_rej := 0
	for rv: Variant in miss_builtin.get("rejected", []):
		if str((rv as Dictionary).get("reason", "")) == "directory":
			miss_dir_rej += 1
	check(not miss_builtin.has("error") and miss_dir_rej == 0 and (miss_builtin.get("rejected", []) as Array).is_empty(), "B1-3 内置目录不存在时静默跳过且零 directory 拒收")
	var builtin_loaded := Content.load_event_packs(override_main, abs_ext_override, abs_builtin)
	var builtin_cards: Array = builtin_loaded.get("cards", [])
	check(not builtin_loaded.has("error") and (builtin_loaded.get("rejected", []) as Array).is_empty(), "B1-3 内置 signature/reactive 包合并零拒收")
	check(card_by(builtin_loaded, "builtin_sig").get("track", "") == "signature" and card_by(builtin_loaded, "builtin_reactive").get("id", "") == "builtin_reactive", "B1-3 内置 signature 与 reactive 卡并入 result.cards")
	var override_card := card_by(builtin_loaded, "shared_override")
	var shared_idx := -1
	var ext_idx := -1
	for ci: int in builtin_cards.size():
		var cid: String = str((builtin_cards[ci] as Dictionary).get("id", ""))
		if cid == "shared_override":
			shared_idx = ci
		elif cid == "ext_new":
			ext_idx = ci
	check(str(override_card.get("title", "")) == "外置覆盖标题" and is_equal_approx(float(override_card.get("base_weight", 0.0)), 33.0) and shared_idx == 3 and ext_idx == 4 and builtin_cards.size() == 5, "B1-3 外置同 id 卡原位覆盖内置卡且新增卡追加在后")
	var st_builtin := fresh_store("b1_builtin_store")
	st_builtin.builtin_packs_dir = abs_builtin
	check(write_text(st_builtin.directory.path_join(Content.EVENTS), JSON.stringify({"defaults": {}, "cards": [amb("base_only")]})), "B1-3 写入 Store 事件夹具")
	check(st_builtin.builtin_packs_dir == abs_builtin and Store.new().builtin_packs_dir == Content.BUILTIN_PACKS_DIR, "B1-3 Store.builtin_packs_dir 默认指向 Content.BUILTIN_PACKS_DIR")
	var st_parsed := st_builtin.content(Content.EVENTS)
	check(card_by(st_parsed, "builtin_sig").get("id", "") == "builtin_sig" and (st_parsed.get("rejected", []) as Array).is_empty(), "B1-3 Store.content 经 builtin_packs_dir 合并内置包")
	scene(failures == before, "B1-3", "load_event_packs 真实目录加载、覆盖、Track B 拒收、缺目录回退与内置包合并",
		"隔离目录 a/b 两个真实 JSON 包 + 不存在目录 + 内置/外置覆盖夹具",
		"cards=%d main_title=%s rejected=%s no_dir_cards=%d builtin_cards=%d miss_dir_rej=%d override=%s@%d" % [loaded_cards.size(), str(main_card.get("title", "")), str(rej_ids), (no_dir.get("cards", []) as Array).size(), builtin_cards.size(), miss_dir_rej, str(override_card.get("title", "")), shared_idx])

	# B1-4a：custom_daily_cap（-1/0/3）在 plan_turn 多回合推进中的门控
	before = failures
	var amb_seq := amb("amb_seq")
	var ev_seq := events_for([amb_seq], "B1-cap")
	var cap_cases := [{"cap": -1, "expect": 6}, {"cap": 0, "expect": 2}, {"cap": 3, "expect": 3}]
	var cap_detail: Array = []
	for cs: Dictionary in cap_cases:
		var o := base_opts()
		o.custom_daily_cap = int(cs.cap)
		o.custom_idle_turns = 1
		var cb := empty_bucket()
		var cst := fresh_store("b1_cap_%d" % int(cs.cap))
		var ambient_ok := 0
		var ok_n := 0
		var br_last := ""
		for i in 6:
			var snap := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480 + i * 10, i + 1)
			if str(Rules.plan_turn(snap, cb, ev_seq, o, 1).get("layer", "")) == "ambient":
				ambient_ok += 1
			var br := Rules.pace_block_cfg(1, Store.today(cb, DAY), "medium", o)
			if br == "":
				rec(cst, cb, stamp_of(DAY, 480 + i * 10, "hakurei_shrine", i + 1), make_pick(card_by(ev_seq, "amb_seq"), REIMU, "ambient", 0), 1)
				ok_n += 1
			else:
				br_last = br
		check(ambient_ok == 6, "B1-4a cap=%d 六回合均回落第三层" % int(cs.cap))
		check(ok_n == int(cs.expect), "B1-4a cap=%d 六回合成功 %d 次" % [int(cs.cap), int(cs.expect)])
		check(Store.today(cb, DAY) == ok_n, "B1-4a cap=%d 当日 ambient 计数与成功次数一致" % int(cs.cap))
		if int(cs.cap) == -1:
			check(br_last == "", "B1-4a cap=-1 无 daily_limit 拦截")
		else:
			check(br_last == "daily_limit", "B1-4a cap=%d 达上限后报 daily_limit" % int(cs.cap))
		cap_detail.append("%d:%d/%s" % [int(cs.cap), ok_n, br_last])
	scene(failures == before, "B1-4a", "custom_daily_cap（-1/0/3）多回合真实门控",
		"6 回合 plan_turn 纯日常池，idle 门槛固定满足",
		"results=%s" % str(cap_detail))

	# B1-4b：custom_idle_turns 在 plan_turn 多回合推进中的真实门控
	before = failures
	var idle_cases := [{"turns": 3, "blocked": 3, "ok": 3}, {"turns": 0, "blocked": 5, "ok": 1}]
	var idle_detail: Array = []
	for cs: Dictionary in idle_cases:
		var o_i := base_opts()
		o_i.custom_daily_cap = -1
		o_i.custom_idle_turns = int(cs.turns)
		var ib := empty_bucket()
		var ist := fresh_store("b1_idle_%d" % int(cs.turns))
		var idle := 0
		var blocked_n := 0
		var ok_n := 0
		var reasons := {}
		for i in 6:
			var snap_i := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480 + i * 10, i + 1)
			var plan_i := Rules.plan_turn(snap_i, ib, ev_seq, o_i, idle)
			check(str(plan_i.get("layer", "")) == "ambient", "B1-4b idle=%d 回合%d 回落第三层" % [int(cs.turns), i])
			var br := Rules.pace_block_cfg(idle, Store.today(ib, DAY), "medium", o_i)
			if br == "":
				rec(ist, ib, stamp_of(DAY, 480 + i * 10, "hakurei_shrine", i + 1), make_pick(card_by(ev_seq, "amb_seq"), REIMU, "ambient", 0), idle)
				ok_n += 1
			else:
				reasons[br] = int(reasons.get(br, 0)) + 1
				blocked_n += 1
				idle = Rules.idle_next(idle, "idle")
		check(blocked_n == int(cs.blocked), "B1-4b idle=%d 前 %d 回合被空闲门槛拦" % [int(cs.turns), int(cs.blocked)])
		check(ok_n == int(cs.ok), "B1-4b idle=%d 六回合成功 %d 次" % [int(cs.turns), int(cs.ok)])
		check(reasons.size() == 1 and reasons.has("cooldown"), "B1-4b idle=%d 拦截原因均为 cooldown" % int(cs.turns))
		idle_detail.append("%d:blocked=%d,ok=%d" % [int(cs.turns), blocked_n, ok_n])
	scene(failures == before, "B1-4b", "custom_idle_turns（3/默认 5）多回合空闲门槛",
		"两轮 6 回合 plan_turn，cap=-1 隔离每日上限",
		"results=%s" % str(idle_detail))

	# B1-5a：tick_idle 满额后切图 3 回合滚动保留轨迹并解锁驻留锁
	before = failures
	var sig_lock := sig("sig_lock", REIMU, {"locations": ["hakurei_shrine"]})
	var ev_lock := events_for([sig_lock], "B1-tick")
	var tb := empty_bucket()
	var tst := fresh_store("b1_tick_roll")
	var s0 := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 1)
	var plan0 := Rules.plan_turn(s0, tb, ev_lock, opts, 0)
	check(str(plan0.get("layer", "")) == "signature", "B1-5a 首次在神社触发专属卡")
	if plan0.get("pick") is Dictionary:
		rec(tst, tb, stamp_of(DAY, 480, "hakurei_shrine", 1), plan0.pick)
	check(Rules._signature_residence_locked(s0, tb, base_opts()), "B1-5a 触发后驻留锁生效")
	var tick_ok := true
	for i in 9:
		tick_ok = tst.tick_idle(tb, stamp_of(DAY, 500 + i, "hakurei_shrine", 2 + i), i) and tick_ok
	var rec_back: Dictionary = tb.records.back()
	var ticks: Array = rec_back.idle_ticks
	var home_n := 0
	for tv: Variant in ticks:
		if str((tv as Dictionary).get("location", "")) == "hakurei_shrine":
			home_n += 1
	check(tick_ok, "B1-5a 原地空闲戳连续写入成功")
	check(ticks.size() == 8 and home_n == 8, "B1-5a 满额 8 条全部为原地轨迹")
	tick_ok = tst.tick_idle(tb, stamp_of(DAY, 510, "human_village", 11), 9) and tick_ok
	tick_ok = tst.tick_idle(tb, stamp_of(DAY, 520, "human_village", 12), 10) and tick_ok
	check(tick_ok and Rules._signature_residence_locked(s0, tb, base_opts()), "B1-5a 满额后切图 2 回合仍锁定")
	check(tst.tick_idle(tb, stamp_of(DAY, 530, "human_village", 13), 11), "B1-5a 满额后第 3 条离地轨迹写入成功")
	var ticks2: Array = (tb.records.back() as Dictionary).idle_ticks
	var away_n := 0
	for tv: Variant in ticks2:
		if str((tv as Dictionary).get("location", "")) != "hakurei_shrine":
			away_n += 1
	check(ticks2.size() == 8 and away_n == 3, "B1-5a 滚动替换保留最近 3 条离地轨迹")
	check(not Rules._signature_residence_locked(s0, tb, base_opts()), "B1-5a 切图满 3 回合解锁驻留锁")
	scene(failures == before, "B1-5a", "tick_idle 满额后滚动保留离地轨迹并解除驻留锁",
		"神社触发后原地 tick 9 次，再切人间之里 tick 2/3 次",
		"ticks=%d home=%d away_after2=locked away_after3=%d unlocked=true" % [ticks2.size(), home_n, away_n])

	# B1-5b：offstage 反应卡命中 hook_types/has_promise 放行
	before = failures
	var off_card := amb("off_signal", {"hook_types": ["promise"], "has_promise": true}, {"type": "offstage", "director_note": "远处传来一声铃响，街角有人停下又走。"})
	var ev_off := events_for([off_card], "B1-off")
	var prompt_off := ["答应帮灵梦整理赛钱箱的账目"]
	var s_off := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 480, 1, {"hooks": prompt_off})
	var bus_off := Rules.hook_bus(s_off, empty_bucket(), opts)
	check(bus_off.size() == 1, "B1-5b 记忆承诺钩子进入信号池")
	var rows_off := Rules.reactive_rows(s_off, empty_bucket(), ev_off, opts, bus_off)
	check(rows_off.size() == 1, "B1-5b 无署名场外卡命中 hook_types/has_promise")
	if rows_off.size() == 1:
		check(str(rows_off[0].get("cid", "")) == "" and str(rows_off[0].get("group", "")) == "offstage", "B1-5b 候选按无署名场外行生成")
	var plan_off := Rules.plan_turn(s_off, empty_bucket(), ev_off, opts, 0)
	check(str(plan_off.get("layer", "")) == "reactive" and str(plan_off.get("pick", {}).get("card", {}).get("id", "")) == "off_signal", "B1-5b 场外反应卡进入第一层")
	check(str(plan_off.get("pick", {}).get("cid", "x")) == "", "B1-5b 场外卡 pick.cid 为空")
	check(str(plan_off.get("pick", {}).get("card", {}).get("director_note", "")).contains("答应帮灵梦整理赛钱箱的账目。"), "B1-5b 场外卡仍注入钩子摘要")
	var p_neg := person("hakurei_shrine", {"name": "灵梦", "affection": -1})
	var s_neg := snap_at("hakurei_shrine", {REIMU: p_neg}, DAY, 480, 1)
	var bus_neg := Rules.hook_bus(s_neg, empty_bucket(), opts)
	check(bus_neg.is_empty(), "B1-5b 负好感不再生成信号钩子")
	check(Rules.reactive_rows(s_neg, empty_bucket(), ev_off, opts, bus_neg).is_empty(), "B1-5b has_promise=true 对无承诺钩子仍拦截")
	scene(failures == before, "B1-5b", "offstage 反应卡按信号池类型匹配而非钩子归属人",
		"记忆承诺（正）/ 负好感无承诺（负）分别对同一场外卡",
		"rows=1 layer=%s cid='%s' neg_bus=0" % [str(plan_off.get("layer", "")), str(plan_off.get("pick", {}).get("cid", ""))])

	# B1-5c：无专属候选时跳过 track_b_buffer 回落 ambient
	before = failures
	var amb_seed := amb("amb_seed")
	var sig_absent := sig("sig_absent", MARISA, {"locations": ["hakurei_shrine"]})
	var sig_present := sig("sig_present", REIMU, {"locations": ["hakurei_shrine"]})
	var ev_absent := events_for([amb_seed, sig_absent], "B1-absent")
	var ev_present := events_for([amb_seed, sig_present], "B1-present")
	var bb := empty_bucket()
	var bst := fresh_store("b1_buffer")
	rec(bst, bb, stamp_of(DAY, 480, "hakurei_shrine", 1), make_pick(card_by(ev_absent, "amb_seed"), MARISA, "ambient", 0))
	var s_same := snap_at("hakurei_shrine", {REIMU: p_reimu}, DAY, 490, 2)
	var plan_absent := Rules.plan_turn(s_same, bb, ev_absent, opts, 0)
	check(str(plan_absent.get("layer", "")) == "ambient", "B1-5c 无专属候选时不报 track_b_buffer")
	var plan_present := Rules.plan_turn(s_same, bb, ev_present, opts, 0)
	check(str(plan_present.get("layer", "")) == "blocked" and str(plan_present.get("reason", "")) == "track_b_buffer", "B1-5c 有专属候选时同地缓冲仍拦截")
	scene(failures == before, "B1-5c", "无专属候选时跳过 track_b_buffer 回落第三层",
		"同地 480 已有记录，490/idle0；专属对象 缺席 vs 在场",
		"absent_layer=%s present_layer=%s present_reason=%s" % [str(plan_absent.get("layer", "")), str(plan_present.get("layer", "")), str(plan_present.get("reason", ""))])

	# B1-5d：损坏账本下非限次卡 flush 不覆盖磁盘原坏现场
	before = failures
	var cst2 := fresh_store("b1_corrupt_flush")
	var ckey := "2".repeat(32)
	var bad_doc := {"version": 1, "worlds": {ckey: {"records": [], "visitors": {}, "opening_ticks": {},
		"visited_nodes": {}, "card_triggers": {"sig_once": "tampered"}, "consumed_hooks": {}}}}
	check(write_text(cst2.directory.path_join(Store.STATE), JSON.stringify(bad_doc)), "B1-5d 写入损坏账本夹具")
	check(cst2.load_state(), "B1-5d 损坏账本可加载")
	var cbucket := cst2.slot(ckey)
	check(cbucket.get("card_triggers_corrupt", false) == true and (cbucket.card_triggers as Dictionary).is_empty(), "B1-5d 内存账本标记损坏并清空")
	var disk1 := _disk_slot(cst2.directory.path_join(Store.STATE), ckey)
	check(disk1.get("card_triggers") is Dictionary and str((disk1.card_triggers as Dictionary).get("sig_once", "")) == "tampered", "B1-5d 读档 flush 后磁盘仍保留原坏现场")
	var amb_flush := amb("amb_flush")
	var ev_flush := events_for([amb_flush], "B1-flush")
	rec(cst2, cbucket, stamp_of(DAY, 480, "hakurei_shrine", 1), make_pick(card_by(ev_flush, "amb_flush"), REIMU, "ambient", 0))
	var disk2 := _disk_slot(cst2.directory.path_join(Store.STATE), ckey)
	check(disk2.get("card_triggers") is Dictionary and str((disk2.card_triggers as Dictionary).get("sig_once", "")) == "tampered", "B1-5d 非限次卡日常 flush 不覆盖磁盘原坏现场")
	check(disk2.get("card_triggers_corrupt", false) == true, "B1-5d 损坏标记照常落盘")
	check(disk2.get("records") is Array and (disk2.records as Array).size() == 1, "B1-5d 新日常记录正常落盘")
	scene(failures == before, "B1-5d", "损坏账本下非限次卡 flush 保留磁盘原坏现场",
		"state 文件 card_triggers={sig_once:'tampered'}，读档后写一条日常记录",
		"disk_before=%s disk_after=%s corrupt_flag=%s records=%d" % [str((disk1.card_triggers as Dictionary).get("sig_once", "")) if disk1.get("card_triggers") is Dictionary else "-", str((disk2.card_triggers as Dictionary).get("sig_once", "")) if disk2.get("card_triggers") is Dictionary else "-", str(disk2.get("card_triggers_corrupt", false)), (disk2.get("records", []) as Array).size()])

	group("B1 盲审返工必补黑盒：variants / 双钩共存 / 包加载 / 自定义节奏 / 源码修复回归")

# ---------------------------------------------------------------------------
# R6 L3 成品包与三处隐私扫描（引擎内独立校验，外部确定性脚本另附）
# ---------------------------------------------------------------------------

func _sha256_hex(data: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	return ctx.finish().hex_encode()

func _md5_bytes(data: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(data)
	return ctx.finish()

func _pck_parse(raw: PackedByteArray) -> Dictionary:
	var res := {"ok": false, "error": "", "entries": {}, "sha256": _sha256_hex(raw), "bytes": raw.size()}
	if raw.size() < 112:
		res["error"] = "文件过小"
		return res
	if raw.slice(0, 4).get_string_from_ascii() != "GDPC":
		res["error"] = "magic 非 GDPC"
		return res
	var fmt := raw.decode_u32(4)
	var major := raw.decode_u32(8)
	var minor := raw.decode_u32(12)
	var patch := raw.decode_u32(16)
	var flags := raw.decode_u32(20)
	var base := raw.decode_u64(24)
	var directory := raw.decode_u64(32)
	if fmt != 4 or major != 4 or minor != 7 or patch != 2 or flags != 2 or base != 112:
		res["error"] = "文件头不符"
		return res
	if directory < base or directory > raw.size():
		res["error"] = "目录偏移越界"
		return res
	for i in range(40, 112):
		if raw[i] != 0:
			res["error"] = "保留区非零"
			return res
	if directory + 4 > raw.size():
		res["error"] = "缺少目录计数"
		return res
	var count := raw.decode_u32(directory)
	var pos: int = directory + 4
	var entries := {}
	var cursor: int = base
	for idx in range(count):
		if pos + 4 > raw.size():
			res["error"] = "目录截断"
			return res
		var plen := raw.decode_u32(pos)
		pos += 4
		if plen == 0 or plen % 4 != 0 or pos + plen + 36 > raw.size():
			res["error"] = "路径长度非法"
			return res
		var padded := raw.slice(pos, pos + plen)
		pos += plen
		var name := ""
		for bi in range(padded.size()):
			if padded[bi] == 0:
				break
			name += String.chr(padded[bi])
		if name.is_empty():
			res["error"] = "空路径"
			return res
		var offset := raw.decode_u64(pos)
		var size := raw.decode_u64(pos + 8)
		var md5 := raw.slice(pos + 16, pos + 32)
		var eflags := raw.decode_u32(pos + 32)
		pos += 36
		if eflags != 0:
			res["error"] = "条目标志非法"
			return res
		if base + offset != cursor or cursor + size > directory:
			res["error"] = "载荷范围非法"
			return res
		var data := raw.slice(cursor, cursor + size)
		if _md5_bytes(data) != md5:
			res["error"] = "MD5 不符"
			return res
		entries[name] = data
		cursor += size
	if cursor != directory or pos != raw.size():
		res["error"] = "目录尾部有多余数据"
		return res
	if entries.size() != count:
		res["error"] = "条目重名"
		return res
	res["entries"] = entries
	res["ok"] = true
	return res

func _regex_escape(text: String, bs: String) -> String:
	var out := ""
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		if ch == bs or ch in [".", "+", "*", "?", "(", ")", "[", "]", "{", "}", "^", "$", "|"]:
			out += bs + ch
		else:
			out += ch
	return out

func _collect_sample_literals(dir_path: String, out: Dictionary) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(dir_path) if (dir_path.begins_with("res://") or dir_path.begins_with("user://")) else dir_path
	var d := DirAccess.open(abs_dir)
	if d == null:
		return
	for name: String in d.get_files():
		var lower := name.to_lower()
		if lower.ends_with(".json") or lower.ends_with(".sav") or lower.ends_with(".save"):
			if lower.length() >= 3:
				out[lower] = true
			var stem := lower.get_basename()
			if stem.length() >= 3:
				out[stem] = true
	for sub: String in d.get_directories():
		_collect_sample_literals(abs_dir.path_join(sub), out)

func _scan_patterns() -> Array:
	# 与 tools/pack_pck.py 的 PRIVACY 确定性规则等价；反斜杠由 String.chr(92) 运行时拼接。
	var bs := String.chr(92)
	var dq := String.chr(34)
	var sq := String.chr(39)
	var parts: Array = []
	parts.append("(?<![a-z])[a-z]:[" + bs + bs + "/](?!/)")
	parts.append("(?<!" + bs + bs + ")(?:" + bs + bs + "{2}|" + bs + bs + "{4})[a-z0-9][a-z0-9_.-]*" + bs + bs + "{1,2}[a-z0-9_$]")
	parts.append("(?<![a-z0-9:/])/(?:home|users|mnt|tmp|var/(?:tmp|log)|private|opt|volumes|downloads|workspaces?)/[^" + bs + "s/]+")
	parts.append("(?:auth|token)[.]json" + bs + "b")
	parts.append("-----BEGIN (?:[A-Z ]+ )?PRIVATE KEY-----")
	parts.append("(?:sk-|gh[pousr]_|github_pat_|AKIA|AIza)[a-z0-9_" + bs + "-]{15,}")
	parts.append("(?:api[_-]?key|pass(?:word|wd)|access[_-]?token|secret[_-]?key)" + bs + "s*[:=]" + bs + "s*[" + dq + sq + "][^" + dq + sq + bs + "r" + bs + "n]{8,}")
	parts.append(bs + "b(?:save[_-]?slot|game[_-]?save)[a-z0-9_.-]*[.](?:json|sav|save|dat|bin)" + bs + "b")
	var patterns: Array = [RegEx.create_from_string("(?i)" + "|".join(parts))]
	var names := {}
	for env_key: String in ["USERNAME", "USER", "USERPROFILE"]:
		var v: String = OS.get_environment(env_key)
		if not v.is_empty():
			names[v.to_lower()] = true
			var bn := v.replace(bs, "/").get_file().to_lower()
			if bn.length() >= 3:
				names[bn] = true
	_collect_sample_literals("res://research/_local_save_samples", names)
	var literals: Array = []
	for name: String in names:
		if name.length() >= 3:
			literals.append(_regex_escape(name, bs))
	literals.sort()
	if not literals.is_empty():
		patterns.append(RegEx.create_from_string("(?i)(?<![a-z0-9_])(?:" + "|".join(literals) + ")(?![a-z0-9_])"))
	return patterns

func _privacy_hits(text: String, patterns: Array) -> int:
	var total := 0
	for p: RegEx in patterns:
		if p != null:
			total += p.search_all(text).size()
	return total

func _collect_text_files(dir_path: String, exts: Array, out: Array) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(dir_path) if (dir_path.begins_with("res://") or dir_path.begins_with("user://")) else dir_path
	var d := DirAccess.open(abs_dir)
	if d == null:
		return
	for name: String in d.get_files():
		var lower := name.to_lower()
		for ext: String in exts:
			if lower.ends_with(ext):
				out.append(abs_dir.path_join(name))
				break
	for sub: String in d.get_directories():
		if sub.begins_with(".") or sub == "__pycache__":
			continue
		_collect_text_files(abs_dir.path_join(sub), exts, out)

func _git_output(args: Array) -> Dictionary:
	var out_lines: Array = []
	var packed := PackedStringArray(args)
	var code: int = OS.execute("git", packed, out_lines, false)
	if code != 0:
		var cmd_args: Array = ["/c", "git"]
		cmd_args.append_array(args)
		out_lines = []
		code = OS.execute("cmd", PackedStringArray(cmd_args), out_lines, false)
	return {"code": code, "text": "\n".join(PackedStringArray(out_lines))}

func _r6() -> void:
	var patterns := _scan_patterns()
	if not FileAccess.file_exists(PCK_PATH):
		pending_scene("R6-1", "未压缩成品 PCK 结构与源码一致性", "dist/gensokyo_director.pck 尚未打包")
	else:
		var raw := FileAccess.get_file_as_bytes(PCK_PATH)
		var parsed := _pck_parse(raw)
		var before := failures
		check(parsed.get("ok", false) == true, "R6-1 PCK 结构合法 (%s)" % str(parsed.get("error", "")))
		var entries: Dictionary = {}
		var runtime_match := 0
		var runtime_total := 0
		var defaults_match := 0
		var defaults_total := 0
		var meta_ok := false
		var meta_text := "-"
		if parsed.get("ok", false) == true:
			entries = parsed.get("entries", {})
			check(entries.size() == 18, "R6-1 PCK 恰 18 条目")
			for name: String in RUNTIME_FILES:
				check(entries.has(name), "R6-1 PCK 含条目 " + name)
				if name.ends_with(".gd"):
					runtime_total += 1
					var pb: PackedByteArray = entries.get(name, PackedByteArray())
					var in_pck := pb.get_string_from_utf8()
					var on_disk := _read_norm("res://" + name)
					if in_pck == on_disk:
						runtime_match += 1
					else:
						print("FAIL R6-1 源码不一致: ", name)
			check(runtime_total == 10 and runtime_match == 10, "R6-1 十个运行时脚本与工作树逐字节文本一致")
			for di in range(DEFAULT_PATHS.size()):
				defaults_total += 1
				var dpb: PackedByteArray = entries.get(DEFAULT_PATHS[di], PackedByteArray())
				var pck_dt := dpb.get_string_from_utf8()
				var disk_dt := _read_norm("res://" + DEFAULT_SOURCES[di])
				if not pck_dt.is_empty() and pck_dt == disk_dt:
					defaults_match += 1
				else:
					print("FAIL R6-1 默认表不一致: ", DEFAULT_PATHS[di])
			check(defaults_total == 2 and defaults_match == 2, "R6-1 两张公开默认表与公开源一致")
			var tpb: PackedByteArray = entries.get(TEMPLATE_PATH, PackedByteArray())
			check(not tpb.is_empty() and tpb.get_string_from_utf8() == _read_norm("res://" + TEMPLATE_PATH), "R6-1 叙事模板随包且与工作树一致")
			var rd_match := 0
			for rd: String in RUNTIME_DEFAULT_PATHS:
				var rpb: PackedByteArray = entries.get(rd, PackedByteArray())
				var pck_rd := rpb.get_string_from_utf8()
				var disk_rd := _read_norm("res://" + rd)
				if not pck_rd.is_empty() and pck_rd == disk_rd:
					rd_match += 1
				else:
					print("FAIL R6-1 运行时默认表不一致: ", rd)
			check(rd_match == RUNTIME_DEFAULT_PATHS.size(), "R6-1 四份运行时默认 JSON 随包且与工作树逐字节一致")
			var mbytes: PackedByteArray = entries.get("modmeta/mod.json", PackedByteArray())
			meta_text = mbytes.get_string_from_utf8()
			var meta_v: Variant = JSON.parse_string(meta_text)
			if meta_v is Dictionary:
				var mid := str(meta_v.get("id", ""))
				var mver := str(meta_v.get("version", ""))
				var mdesc := str(meta_v.get("description", ""))
				meta_ok = mid == "GensokyoDirector" and mver == "1.2.2" and mdesc.contains("完整一键版")
				meta_text = "%s@%s" % [mid, mver]
			check(meta_ok, "R6-1 modmeta 保持 1.2.2 且带完整一键版标签")
			pck_cache = {"ok": true, "entries": entries, "sha256": parsed.get("sha256", ""), "bytes": raw.size()}
		scene(failures == before, "R6-1", "未压缩成品 PCK 结构与源码一致性",
			"dist/gensokyo_director.pck（full 变体，18 条目）",
			"bytes=%d sha256=%s entries=%d runtime_match=%d/%d defaults_match=%d/%d modmeta=%s uncompressed=true" % [raw.size(), str(parsed.get("sha256", "")), entries.size(), runtime_match, runtime_total, defaults_match, defaults_total, meta_text])

	# R6-2：源码与配置（含新增测试与验收报表）隐私扫描
	var files: Array = []
	_collect_text_files("res://mods", [".gd", ".json"], files)
	_collect_text_files("res://modmeta", [".json"], files)
	_collect_text_files("res://tests", [".gd", ".py", ".json", ".md", ".txt"], files)
	_collect_text_files("res://tools", [".py", ".gd", ".json", ".md", ".txt"], files)
	for extra: String in ["res://project.godot", "res://LOG.md", "res://research/v1_4_engine_r2_test_receipt.md", "res://research/v1_4_engine_r3_test_receipt.md"]:
		if FileAccess.file_exists(extra):
			files.append(ProjectSettings.globalize_path(extra))
	var seen := {}
	var hits2 := 0
	var scanned := 0
	for path: String in files:
		if seen.has(path):
			continue
		seen[path] = true
		scanned += 1
		hits2 += _privacy_hits(_read_norm(path), patterns)
	var before2 := failures
	check(hits2 == 0, "R6-2 源码与配置隐私扫描 0 命中")
	scene(failures == before2, "R6-2", "源码/配置/测试/验收报表隐私扫描",
		"集合 mods+modmeta+tests+tools+project.godot+LOG.md+research/v1_4_engine_r2/r3_test_receipt.md",
		"files_scanned=%d privacy_hits=%d" % [scanned, hits2])

	# R6-3：最终成品包内容隐私扫描
	if bool(pck_cache.get("ok", false)) != true:
		pending_scene("R6-3", "成品 PCK 内容隐私扫描", "PCK 未打包或未通过结构校验")
	else:
		var entries3: Dictionary = pck_cache.get("entries", {})
		var hits3 := 0
		for name: String in entries3:
			var pb3: PackedByteArray = entries3[name]
			hits3 += _privacy_hits(pb3.get_string_from_utf8(), patterns)
		var before3 := failures
		check(hits3 == 0, "R6-3 成品包内容隐私扫描 0 命中")
		scene(failures == before3, "R6-3", "成品 PCK 内容隐私扫描",
			"dist/gensokyo_director.pck 全部条目文本",
			"entries_scanned=%d privacy_hits=%d" % [entries3.size(), hits3])

	# R6-4：本分支 Git 历史隐私扫描（HEAD 可达提交消息 + 相对基线 ce9b1c7 的改动）
	var repo_dir := ProjectSettings.globalize_path("res://")
	var log_res := _git_output(["-C", repo_dir, "log", "--format=%B", "HEAD"])
	var diff_res := _git_output(["-C", repo_dir, "diff", BASE_COMMIT, "HEAD"])
	if int(log_res.get("code", 1)) != 0 or str(log_res.get("text", "")).strip_edges().is_empty():
		pending_scene("R6-4", "本分支 Git 历史隐私扫描", "git 不可用或分支无提交")
	else:
		var hits4 := _privacy_hits(str(log_res.get("text", "")), patterns)
		var diff_code := int(diff_res.get("code", 1))
		if diff_code == 0:
			hits4 += _privacy_hits(str(diff_res.get("text", "")), patterns)
		var before4 := failures
		check(hits4 == 0, "R6-4 本分支 Git 历史隐私扫描 0 命中")
		scene(failures == before4, "R6-4", "本分支 Git 历史隐私扫描",
			"HEAD 可达提交消息 + 相对基线 ce9b1c7 的改动 diff",
			"git_history_privacy_hits=%d diff_checked=%s" % [hits4, str(diff_code == 0)])
	group("R6 成品包与隐私扫描（引擎内）")

func _sim_run(tag: String, turns: int) -> Dictionary:
	var st := fresh_store(tag)
	var b := empty_bucket()
	var p := person("hakurei_shrine", {"name": "灵梦"})
	var ev := events_for([sig("sig_sim", REIMU, {"locations": ["hakurei_shrine"]}), amb("amb_sim")], "SIM-" + tag)
	var opts := base_opts()
	var seq: Array = []
	var sig_n := 0
	var amb_n := 0
	var max_amb_day := 0
	var amb_by_day := {}
	for i: int in range(turns):
		var day: int = 1 + int(i / 3.0)
		var mins: int = [480, 600, 900][i % 3]
		if i % 3 == 1:
			# 固定“离开本地点”的日常记录，制造驻留锁所需的离场回合（不消耗角色）。
			rec(st, b, stamp_of(day, mins, "human_village", i + 1), make_pick({"id": "amb_away", "cooldown_mins": 0}, "", "ambient", 0), 5)
			seq.append("away")
			continue
		var s := snap_at("hakurei_shrine", {REIMU: p}, day, mins, i + 1)
		var plan := Rules.plan_turn(s, b, ev, opts, 5)
		var layer := str(plan.get("layer", ""))
		if layer == "blocked":
			seq.append("blocked")
			continue
		var pick: Dictionary = (plan.get("pick", {}) as Dictionary).duplicate()
		if layer == "ambient" and pick.is_empty():
			var pool := Rules.build_pool(s, b, ev)
			var drawn := Rules.draw(pool, Rules.seed_for(s), true, "", false)
			if drawn.get("pick") is Dictionary:
				pick = drawn.pick
		seq.append(str(pick.get("card", {}).get("id", "")) if not pick.is_empty() else "-")
		if layer == "signature":
			sig_n += 1
		if not pick.is_empty():
			amb_n += int(layer == "ambient")
			rec(st, b, stamp_of(day, mins, "hakurei_shrine", i + 1), pick, 5)
			if layer == "ambient" and str(pick.get("cid", "")) != "":
				amb_by_day[day] = int(amb_by_day.get(day, 0)) + 1
				max_amb_day = maxi(max_amb_day, int(amb_by_day[day]))
	return {"sig": sig_n, "amb": amb_n, "seq": seq, "bucket": b, "max_amb_day": max_amb_day}

func _pity_hits(streak: int) -> int:
	var ev := events_for([sig("sig_pity", REIMU, {"locations": ["hakurei_shrine"]})], "PITY")
	var p := person("hakurei_shrine", {"name": "灵梦"})
	var opts := base_opts()
	var hits := 0
	for k: int in range(24):
		var b := empty_bucket()
		if streak > 0:
			b["track_b_miss"] = {"streak": streak, "stamp": {"total_mins": 0, "hist_len": 0}}
		var s := snap_at("hakurei_shrine", {REIMU: p}, DAY, 400 + k * 5, 1)
		if str(Rules.plan_turn(s, b, ev, opts, 5).get("layer", "")) == "signature":
			hits += 1
	return hits

## v1.4-r3 新增验收：SSOT 去硬编码静态扫描、R5 零元词汇静默红线、300 日节奏模拟、空签保底与 SL 回退。
func _r7() -> void:
	var before := failures
	var files := {}
	for name: String in RUNTIME_FILES:
		if name.ends_with(".gd"):
			files[name] = _read_norm("res://" + name)
	check(files.size() == 10, "S1 恰好扫描 10 个运行时脚本")
	for name: String in files:
		var text: String = files[name]
		check(not text.contains("gate_chance"), "S1 无 gate_chance 硬门禁残留：" + name)
		check(not text.contains("钩子线索"), "S1 无「钩子线索」元词汇：" + name)
	var engine_text := str(files.get("mods/gensokyo_director/director_engine.gd", ""))
	var notes_text := str(files.get("mods/gensokyo_director/notes.gd", ""))
	var content_text := str(files.get("mods/gensokyo_director/director_content.gd", ""))
	check(not engine_text.contains("hooks.size() - 16") and not engine_text.contains("\"low\": [8, 1]"), "S1 引擎不再复制窗口/PACE 常量")
	check(engine_text.contains("Store.PACE") and engine_text.contains("Store.TIME_SLOTS") and engine_text.contains("Store.HOOK_WINDOW_SIZE"), "S1 引擎改用 Store 别名")
	check(not engine_text.contains("affection_"), "S1 引擎无伪钩子静态 ID")
	check(not notes_text.contains("const HEADER :=") and not notes_text.contains("const AFTER :=") and not notes_text.contains("const BUDGET := 650"), "S1 叙事模板与预算不再写死在 notes.gd")
	check(not notes_text.contains("玩家") and not content_text.contains("玩家"), "S1 模板与内置卡不写「玩家」")
	check(FileAccess.file_exists("res://" + TEMPLATE_PATH), "S1 叙事模板外置文件存在")
	var tpl: Variant = JSON.parse_string(_read_norm("res://" + TEMPLATE_PATH))
	check(tpl is Dictionary and tpl.get("header") is String and (tpl.get("soft_moves") as Array).size() >= 4, "S1 叙事模板含头部与门外征兆")
	var pick := {"cid": REIMU, "name": "灵梦", "tone": "熟人", "negative": false, "presence": "local",
		"card": {"id": "vocab_probe", "type": "visitor_arrival", "director_note": "{char_name}递来一封信。{hook_summary}她等在原地。", "appointment": true}, "budget": 5.0}
	var payload := Notes.compose({}, pick, ["雾雨魔理沙"], {REIMU: "灵梦"}, {"time_slot": "morning", "indoor_state": "outdoor", "day": DAY, "world_hook": "东边的钟响过一声。", "taste_hook": "檐下飘着茶香。"})
	var text_all := JSON.stringify(payload.get("payload", {}))
	for banned: String in ["玩家", "钩子线索", "visitor_arrival", "untracked_promise"]:
		check(not text_all.contains(banned), "S2 注入正文零元词汇：" + banned)
	var soft := Notes.compose({}, pick.merged({"soft_move": true}, true), [], {}, {})
	check(not JSON.stringify(soft.get("payload", {})).contains("玩家") and not JSON.stringify(soft.get("payload", {})).contains("钩子线索"), "S2 亲密回合模板零元词汇")
	var sim_a := _sim_run("sim_a", 900)
	var sim_b := _sim_run("sim_b", 900)
	var sig_n: int = int(sim_a.sig)
	var turn: int = (sim_a.seq as Array).size()
	check(turn == 900, "S3 300 天 × 3 回合全部返回分层")
	check(sig_n > 0 and int(sim_a.amb) > 0, "S3 300 天模拟同时出现专属与日常")
	check(int(sim_a.max_amb_day) <= 2, "S3 每日日常次数不超 medium 上限")
	check(sim_a.seq == sim_b.seq, "S3 相同世界状态两次模拟逐回合一致")
	check((sim_a.bucket as Dictionary).records.size() == int(sim_a.sig) + int(sim_a.amb) + int(turn / 3.0), "S3 记录数与实际命中/离场回合一致")
	var pity_base := _pity_hits(0)
	var pity_high := _pity_hits(30)
	check(pity_high > pity_base + 2 and pity_high >= 9, "S4 连空 30 次后空签权重衰减显著提高命中")
	var st := fresh_store("miss_trim")
	var mb := empty_bucket()
	mb["track_b_miss"] = {"streak": 6, "stamp": {"total_mins": DAY * 1440 + 480, "hist_len": 5}}
	check(Store.track_b_miss_streak(mb) == 6, "S4 空签连击读取")
	st.trim(mb, DAY * 1440 + 470, 5)
	check(Store.track_b_miss_streak(mb) == 0, "S4 回档后空签连击清零")
	scene(failures == before, "S1-S4", "SSOT/零元词汇/300 日模拟/空签保底与回档",
		"静态扫描 10 脚本 + 模板注入 + 900 回合双跑 + 12 seed 保底对比 + SL 回退",
		"files=%d turns=%d sim_sig=%d sim_amb=%d max_day_amb=%d pity=%d/%d" % [files.size(), turn, sig_n, int(sim_a.amb), int(sim_a.max_amb_day), pity_high, pity_base])
	# S5：v1.4-r3-fix1 盲审 P0/P1 回归验证（双 trim 无崩溃、CK3 休整不粘滞+事务回滚、grudge 放行且空摘要不泄漏、负好感日常不劫持、中文标点截断）
	var before_s5 := failures
	# S5-1：Store.trim() 连续两次调用（空 stamp）不崩溃
	st.trim(mb, DAY * 1440 + 460, 5)
	check(Store.track_b_miss_streak(mb) == 0, "S5-1 二次 trim 空 stamp 安全返回且不崩溃")
	# S5-2：CK3 rest_mult 仅紧跟命中后生效一次；空签后日常被拦截时下次不粘滞；plan_turn 命中不提前清 streak，void_pending 完整恢复
	var st_ck := fresh_store("s5_ck3")
	var b_ck := empty_bucket()
	var p_ck := {REIMU: person("hakurei_shrine", {"name": "灵梦"})}
	var ev_ck := events_for([sig("sig_ck", REIMU, {"locations": ["hakurei_shrine"]})], "S5-CK3")
	var opts_ck := base_opts()
	var s_ck0 := snap_at("hakurei_shrine", p_ck, DAY, 480, 1)
	rec(st_ck, b_ck, stamp_of(DAY, 480, "human_village", 1), make_pick({"id": "sig_prev", "cooldown_mins": 0}, MARISA, "signature", 0), 5)
	var p_rest := Rules.plan_turn(snap_at("hakurei_shrine", p_ck, DAY, 540, 2), b_ck, ev_ck, opts_ck, 5)
	check(is_equal_approx(float(p_rest.get("w_nothing", 0.0)), 240.0), "S5-2a 刚命中专属后第一回合 w_nothing=240.0(2.0x休整)")
	# 模拟落空后第三层被冷却拦截（records.back().track 仍为 signature，但 streak=1）
	b_ck["track_b_miss"] = {"streak": 1, "stamp": {"total_mins": DAY * 1440 + 540, "hist_len": 3}}
	var p_next := Rules.plan_turn(snap_at("hakurei_shrine", p_ck, DAY, 560, 4), b_ck, ev_ck, opts_ck, 5)
	check(float(p_next.get("w_nothing", 999.0)) < 120.0, "S5-2b 落空一次后即使无新日常记录也不粘滞于 2.0x 休整")
	# 事务安全：plan_turn 命中 signature 不提前清空 track_b_miss；Store.record() 才清空，void_pending() 完整恢复
	var b_tx := empty_bucket()
	b_tx["track_b_miss"] = {"streak": 5, "stamp": {"total_mins": DAY * 1440 + 400, "hist_len": 1}}
	var opts_force := base_opts()
	opts_force["track_b"] = (opts_force.get("track_b", {}) as Dictionary).merged({"nothing_weight": 0.0, "nothing_weight_floor": 0.0}, true)
	var p_hit := Rules.plan_turn(s_ck0, b_tx, ev_ck, opts_force, 5)
	check(str(p_hit.get("layer", "")) == "signature" and Store.track_b_miss_streak(b_tx) == 5, "S5-2c plan_turn 命中 signature 时不提前抹除 track_b_miss")
	var st_tx := fresh_store("s5_tx")
	var pick_tx: Dictionary = p_hit.pick
	rec(st_tx, b_tx, stamp_of(DAY, 480, "hakurei_shrine", 1), pick_tx, 5)
	check(Store.track_b_miss_streak(b_tx) == 0, "S5-2d Store.record 成功后才清零 track_b_miss")
	check(st_tx.void_pending(b_tx, REIMU), "S5-2e void_pending 撤回未出场访客")
	check(Store.track_b_miss_streak(b_tx) == 5, "S5-2e void_pending 完整恢复先前 track_b_miss=5")
	# S5-3：高好感(+80) + grudge_npcs + 空摘要外部 grudge 钩子 -> 不泄漏英文枚举且第一层放行，sick 仍拦，第二层仍拦 grudge
	var p_gr := {REIMU: person("hakurei_shrine", {"name": "灵梦", "affection": 80.0})}
	var ext_gr := [{"hook_id": "ext_grudge_empty", "char_id": REIMU, "type": "grudge", "summary": "", "source_day": DAY, "expires_day": 9}]
	var rxn_gr := amb("rxn_grudge_s5", {"ids": [REIMU], "hook_types": ["grudge"]}, {"base_weight": 30.0, "director_note": "{char_name}站在鸟居下，神色微冷。{hook_summary}"})
	var sig_gr := sig("sig_grudge_s5", REIMU, {"locations": ["hakurei_shrine"]})
	var ev_gr := events_for([rxn_gr, sig_gr], "S5-GRUDGE")
	var s_gr := snap_at("hakurei_shrine", p_gr, DAY, 480, 1, {"external_hooks": ext_gr, "ineligible": {REIMU: "grudge"}})
	var bus_gr := Rules.hook_bus(s_gr, empty_bucket(), base_opts())
	check(bus_gr.size() == 1 and str(bus_gr[0].get("summary", "X")) == "", "S5-3a 外部空摘要钩子保持空串不回退英文枚举")
	var plan_gr := Rules.plan_turn(s_gr, empty_bucket(), ev_gr, base_opts(), 5)
	check(str(plan_gr.get("layer", "")) == "reactive" and str(plan_gr.get("pick", {}).get("card", {}).get("id", "")) == "rxn_grudge_s5", "S5-3b 高好感+grudge_npcs 下第一层 grudge 钩子正常放行")
	check(not str(plan_gr.get("pick", {}).get("card", {}).get("director_note", "")).contains("grudge"), "S5-3c 注入卡面零英文枚举残留")
	check(Rules.signature_rows(s_gr, empty_bucket(), ev_gr, base_opts(), bus_gr).is_empty(), "S5-3d 第二层仍拦截 grudge_npcs 角色")
	var s_sick := snap_at("hakurei_shrine", p_gr, DAY, 480, 1, {"external_hooks": ext_gr, "ineligible": {REIMU: "sick"}})
	check(Rules.reactive_rows(s_sick, empty_bucket(), ev_gr, base_opts()).is_empty(), "S5-3e 非 grudge 不可用原因(sick)在第一层仍被拦截")
	var pack14: Variant = JSON.parse_string(_read_norm("res://packs/pack_14_reactive_hooks.json"))
	var grudge_card := {}
	if pack14 is Dictionary:
		for cv: Variant in pack14.get("cards", []):
			if cv is Dictionary and str(cv.get("id", "")) == "v14_react_fallback_grudge":
				grudge_card = cv
				break
	check(not grudge_card.is_empty(), "S5-3f pack_14 含 v14_react_fallback_grudge 兜底卡")
	var injected_grudge := Rules.inject_hook({"card": grudge_card}, "", base_opts())
	var grudge_note := str(injected_grudge.get("card", {}).get("director_note", ""))
	check(not grudge_note.contains("grudge") and not grudge_note.contains("由留下的") and not grudge_note.contains("{hook_summary}"), "S5-3g 空摘要占位符卡面零英文枚举且无残句")
	check(grudge_note.contains("此前之事") and grudge_note.contains("不快或芥蒂"), "S5-3h 空摘要占位符用中文泛指兜底并保持句意完整")
	# S5-4：负好感日常卡（max_affection=-1, long）不被第一层劫持，可在第三层触发并冷却后复出
	var amb_neg := amb("amb_neg_s5", {"ids": [REIMU], "max_affection": -1}, {"cooldown_mins": 120})
	var ev_neg := events_for([amb_neg], "S5-NEG")
	var p_neg := {REIMU: person("hakurei_shrine", {"name": "灵梦", "affection": -10.0})}
	var b_neg := empty_bucket()
	var st_neg := fresh_store("s5_neg")
	var s_neg1 := snap_at("hakurei_shrine", p_neg, DAY, 480, 1, {"external_hooks": ext_gr})
	check(Rules.reactive_rows(s_neg1, b_neg, ev_neg, base_opts()).is_empty(), "S5-4a 负好感日常卡不被第一层劫持")
	var pool_neg1 := Rules.build_pool(s_neg1, b_neg, ev_neg)
	check(pool_neg1.rows.size() == 1 and str(pool_neg1.rows[0].card.id) == "amb_neg_s5", "S5-4b 负好感日常卡在第三层正常进池")
	rec(st_neg, b_neg, stamp_of(DAY, 480, "hakurei_shrine", 1), pool_neg1.rows[0], 5)
	var s_neg2 := snap_at("hakurei_shrine", p_neg, DAY + 1, 480, 2)
	var pool_neg2 := Rules.build_pool(s_neg2, b_neg, ev_neg)
	check(pool_neg2.rows.size() == 1, "S5-4c 负好感日常卡过冷却后可再次出卡")
	# S5-5：Store.smart_truncate 中文标点边界与省略号
	var tr_punct := Store.smart_truncate("她把伞收在廊下，低声问起昨天的事，随后转身望向庭院。", 12)
	check(tr_punct == "她把伞收在廊下，……", "S5-5a 中文逗号边界截断并补中文省略号")
	var tr_plain := Store.smart_truncate("一二三四五六七八九十", 5)
	check(tr_plain == "一二三四五……", "S5-5b 无标点按字符上限截断并补中文省略号")
	# S5-6：连败 5 次 → T2 命中 signature 卡 → SL 回退到 T1/T2 之间，trim 恢复 prev_track_b_miss=5
	var st_trim_prev := fresh_store("s5_trim_prev_miss")
	var b_trim_prev := empty_bucket()
	b_trim_prev["track_b_miss"] = {"streak": 5, "stamp": {"total_mins": DAY * 1440 + 400, "hist_len": 1}}
	rec(st_trim_prev, b_trim_prev, stamp_of(DAY, 420, "hakurei_shrine", 1), make_pick({"id": "amb_trim_prev", "cooldown_mins": 0}, "", "ambient", 0), 5)
	rec(st_trim_prev, b_trim_prev, stamp_of(DAY, 480, "hakurei_shrine", 2), make_pick({"id": "sig_trim_prev", "cooldown_mins": 0}, REIMU, "signature", 0), 5)
	check(Store.track_b_miss_streak(b_trim_prev) == 0 and int((b_trim_prev.records.back() as Dictionary).get("prev_track_b_miss", {}).get("streak", 0)) == 5, "S5-6a signature 命中擦除连败并记录 prev_track_b_miss=5")
	st_trim_prev.trim(b_trim_prev, DAY * 1440 + 450, 1)
	check(b_trim_prev.records.size() == 1 and Store.track_b_miss_streak(b_trim_prev) == 5, "S5-6b trim 裁掉未来 signature 记录后恢复 track_b_miss_streak=5")
	check(int((b_trim_prev.get("track_b_miss", {}) as Dictionary).get("stamp", {}).get("total_mins", -1)) == DAY * 1440 + 400, "S5-6c 恢复的连败状态保留原时间戳")
	scene(failures == before_s5, "S5", "v1.4-r3-fix1 盲审 P0/P1 专项回归",
		"双trim+CK3休整与事务回滚+grudge放行与空摘要+负好感日常+中文标点截断",
		"w_rest=%.1f w_next=%.1f grudge_layer=%s trunc=%s" % [float(p_rest.get("w_nothing", 0.0)), float(p_next.get("w_nothing", 0.0)), str(plan_gr.get("layer", "")), tr_punct])
	# S6：PT-106 v1.4-r3 debug.log 可观测性字段补强（向后兼容、三层 excluded、reactive_cap、taste_bridge skipped_samples）
	var before_s6 := failures
	var st_obs := fresh_store("s6_obs")
	st_obs.log_turn("skip R7 moved", {})
	st_obs.log_turn("skip cooldown", {}, {"track": "ambient", "location": "hakurei_shrine", "hook_id": "-", "nothing_w": -1.0, "miss_streak": 2, "reactive_cap_reached": true})
	st_obs.log_turn("trigger sig_obs", {
		"rows": [], "total": 50.0, "early_bonus": 0.0, "remote_scale": 1.0, "scale": 1.0, "p_roll": 1.0, "floor": 0.0,
		"skipped": {"location": 3}, "scene": "public", "track": "signature", "location": "hakurei_shrine",
		"hook_id": "-", "nothing_w": 120.0, "miss_streak": 0, "reactive_cap_reached": false
	})
	var obs_lines := _read_norm(st_obs.directory.path_join(Store.LOGFILE)).split("\n", false)
	check(obs_lines.size() == 3, "S6-1 log_turn 写入 3 行调试日志")
	check(obs_lines[0].ends_with("skip R7 moved pool=not_evaluated top3=[]"), "S6-1a 空字典 log_turn 保持旧格式完全兼容")
	check(obs_lines[1].contains("pool=not_evaluated top3=[] track=ambient location=hakurei_shrine hook_id=- nothing_w=- miss_streak=2 reactive_cap=reached"),
		"S6-1b blocked/not_evaluated 日志附带 track/location/hook_id/nothing_w/miss_streak/reactive_cap")
	check(obs_lines[2].contains("excluded={\"location\":3}") and obs_lines[2].contains("track=signature location=hakurei_shrine hook_id=- nothing_w=120.000 miss_streak=0 reactive_cap=ok"),
		"S6-1c 触发日志含非空 excluded 与完整 1.4 观测字段")
	var b_rc := empty_bucket()
	b_rc["records"] = [{"day": DAY, "track": "reactive", "card": "rxn_done", "cid": REIMU}]
	var p_rc := {REIMU: person("hakurei_shrine", {"name": "灵梦"}), MARISA: person("forest_of_magic", {"name": "魔理沙"})}
	var s_rc := snap_at("hakurei_shrine", p_rc, DAY, 480, 5, {"hooks": ["答应帮灵梦打扫神社"]})
	var sig_loc := sig("sig_loc_miss", MARISA, {"locations": ["forest_of_magic"]})
	var sig_hit := sig("sig_loc_hit", REIMU, {"locations": ["hakurei_shrine"]})
	var ev_obs := events_for([amb("rxn_obs", {"ids": [REIMU], "hook_types": ["untracked_promise"]}), sig_loc, sig_hit], "S6-OBS")
	var opts_obs := base_opts()
	opts_obs["track_b"] = (opts_obs.get("track_b", {}) as Dictionary).merged({"nothing_weight": 0.0, "nothing_weight_floor": 0.0}, true)
	var plan_obs := Rules.plan_turn(s_rc, b_rc, ev_obs, opts_obs, 5)
	check(str(plan_obs.get("layer", "")) == "signature", "S6-2a reactive 满配额时让位 signature")
	check(plan_obs.get("reactive_cap_reached", false) == true, "S6-2b 有活跃钩子且 reactive 满配额时标记 reactive_cap_reached=true")
	check(int((plan_obs.get("skipped", {}) as Dictionary).get("location", 0)) >= 1, "S6-2c signature 层统计被地点过滤的 excluded 次数")
	check(int((plan_obs.get("layer_skipped", {}) as Dictionary).get("signature:location", 0)) >= 1, "S6-2d plan_turn 统一返回带层前缀的 layer_skipped")
	var TB := preload("res://mods/gensokyo_director/taste_bridge.gd")
	var samples: Array[String] = []
	for si in range(7):
		TB._append_skip_sample(samples, "unmatched", "role [%d],x" % si)
	check(samples.size() == 5 and samples[0] == "unmatched:role__0__x", "S6-3 taste_bridge skipped_samples 最多保留 5 条并清理分隔符")
	scene(failures == before_s6, "S6", "PT-106 v1.4-r3 debug.log 可观测性补强",
		"log_turn 兼容+新字段/reactive_cap/signature excluded/taste_bridge skipped_samples",
		"lines=%d cap=%s sig_loc_skip=%d samples=%d" % [obs_lines.size(), str(plan_obs.get("reactive_cap_reached", false)), int((plan_obs.get("skipped", {}) as Dictionary).get("location", 0)), samples.size()])
	group("S1-S6 v1.4-r3 根治项与可观测性回归验收")

func _s7() -> void:
	var before := failures
	# S7-1：signature 未命中回退 ambient，debug.log 的 excluded 保留 signature:location 且不覆盖 Track-A 计数
	var d1 := _host_fresh("sig_miss_ambient")
	_host_populate({
		REIMU: {"name": "博丽灵梦", "bind_node": "hakurei_shrine", "power_tier": "T0"},
		MARISA: {"name": "雾雨魔理沙", "bind_node": "forest_of_magic", "power_tier": "T1"},
	})
	_host_world.current_node = "hakurei_shrine"
	_host_config(d1, {"frequency": "medium", "track_b": {"nothing_weight": 100000.0, "nothing_weight_floor": 0.0, "rest_mult": 1.0, "pity_div": 1.0}})
	_host_events(d1, [
		sig("sig_loc_miss", MARISA, {"locations": ["forest_of_magic"]}),
		sig("sig_loc_hit", REIMU, {"locations": ["hakurei_shrine"]}),
		amb("amb_off_obs", {}, {"type": "offstage"}),
	])
	await _host_mount(d1)
	_host_pb()
	_host_gs()
	var line1 := _host_last_log(d1)
	check(line1.contains("track=ambient") and line1.contains("miss_streak=1"), "S7-1a signature 空签回退 ambient 记录观测字段")
	check(line1.contains("excluded=") and line1.contains("\"signature:location\":1"), "S7-1b signature 未命中回退 ambient 的 excluded 保留高层过滤计数")
	check(line1.contains("\"signature_track\":2"), "S7-1c 分层 excluded 不覆盖 build_pool 的 Track-A 计数")
	# S7-2：track_b_buffer 拦截路径的 debug.log 也保留高层过滤计数
	var d2 := _host_fresh("track_b_buffer_log")
	_host_populate({
		REIMU: {"name": "博丽灵梦", "bind_node": "hakurei_shrine", "power_tier": "T0"},
		MARISA: {"name": "雾雨魔理沙", "bind_node": "forest_of_magic", "power_tier": "T1"},
	})
	_host_world.current_node = "hakurei_shrine"
	_host_config(d2, {"frequency": "medium", "debug_force_next": true, "debug_card_id": "amb_off_obs"})
	_host_events(d2, [
		sig("sig_loc_miss", MARISA, {"locations": ["forest_of_magic"]}),
		sig("sig_loc_hit", REIMU, {"locations": ["hakurei_shrine"]}),
		amb("amb_off_obs", {}, {"type": "offstage"}),
	])
	await _host_mount(d2)
	_host_pb()
	_host_gs()
	var store2: Store = _host_director.get("_store")
	var key2: String = str(_host_director.get("_world_key"))
	check(store2.slot(key2).records.size() == 1 and str(store2.slot(key2).records[0].get("location", "")) == "hakurei_shrine", "S7-2a 首回合强制场外卡落在同地点")
	_host_pb()
	_host_gs()
	var line2 := _host_last_log(d2)
	check(line2.contains("skip track_b_buffer") and line2.contains("track=blocked"), "S7-2b 同地缓冲拦截日志记录 blocked")
	check(line2.contains("excluded=") and line2.contains("\"signature:location\":1"), "S7-2c track_b_buffer 拦截日志保留分层 excluded 计数")
	# S7-3：非零 track_b_miss 连败下走早退跳过日志，miss_streak 输出真实值
	var d3 := _host_fresh("early_skip_miss")
	_host_populate({REIMU: {"name": "博丽灵梦", "bind_node": "hakurei_shrine", "power_tier": "T0"}})
	_host_world.current_node = "human_village"
	_host_config(d3, {"frequency": "medium", "arrival_draw": false})
	_host_events(d3, [amb("amb_off_early", {}, {"type": "offstage"})])
	await _host_mount(d3)
	var store3: Store = _host_director.get("_store")
	var key3: String = str(_host_director.get("_world_key"))
	check(not key3.is_empty() and store3.worlds.has(key3), "S7-3a 挂载后世界桶已建立")
	store3.mark_track_b_miss(store3.slot(key3), 6, stamp_of(1, 480, "human_village", 1))
	check(store3.flush(), "S7-3b 写入连败 6 状态")
	_host_pb()
	_host_world.current_node = "hakurei_shrine"
	_host_gs()
	var line3 := _host_last_log(d3)
	check(line3.contains("skip R7 moved") and line3.contains("miss_streak=6"), "S7-3c 早退跳过日志输出真实 miss_streak=6")
	_host_cleanup()
	scene(failures == before, "S7", "PT-106 审查返工 debug.log 集成回归",
		"signature 未命中回退 ambient + track_b_buffer 拦截 + 早退跳过 miss_streak",
		"ambient_excluded=%s buffer_excluded=%s early=%s" % ["signature:location" if line1.contains("\"signature:location\":1") else "-", "signature:location" if line2.contains("\"signature:location\":1") else "-", "miss_streak=6" if line3.contains("miss_streak=6") else "-"])
	group("S7 PT-106 审查返工集成回归")

func run() -> void:
	suite_dir = "res://build/v1_4_r1_r6/%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	OS.add_logger(diagnostics)
	_r1()
	_r2()
	_r3()
	_r4()
	_r5()
	_b1()
	_r7()
	_r6()
	await _s7()
	check(diagnostics.errors == 0, "运行期零引擎/脚本错误")
	OS.remove_logger(diagnostics)
	print("v1.4 R1-R6: %d groups, %d checks, %d failures, scenes %d pass / %d fail / %d pending" % [groups, checks, failures, scenes_pass, scenes_fail, scenes_pending])
	quit(0 if failures == 0 else 1)
