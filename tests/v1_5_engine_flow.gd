extends SceneTree
## v1.5 Wave 2AB 黑盒验收：SPEC_v1_5_ENGINE_FLOW.md §5 E-1 / E-2 / E-3。
## 全部直接调用真实 Engine / Store 实现；逐场景输出人类可读明细。

const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")

const DAY := 5
const CID := "char_reimu_th06"
const OWNER := "char_owner_th06"
const CLOSE := "char_close_th06"
const KNOWN := "char_known_th06"
const STRANGER := "char_stranger_th06"
const PRES := "0123456789abcdef0123456789abcdef"

var checks: int = 0
var failures: int = 0
var group_before: int = 0
var groups: int = 0
var scenes_pass: int = 0
var scenes_fail: int = 0
var suite_dir: String = ""
var seq: int = 0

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

func group(label: String) -> void:
	var delta: int = failures - group_before
	groups += 1
	print("%s %s (checks=%d, failures=%d)" % ["PASS" if delta == 0 else "FAIL", label, checks, delta])
	group_before = failures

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

func base_opts(frequency: String = "medium") -> Dictionary:
	var o: Dictionary = Store.OPTION_DEFAULTS.duplicate(true)
	o.frequency = frequency
	return o

func person(name: String, bind_node: String = "", extra: Dictionary = {}) -> Dictionary:
	var p := {"name": name, "known": true, "enabled": true, "gender": "female", "close_to": [],
		"bind_node": bind_node, "is_lover": false, "agenda": [], "exempt_nodes": [], "affection": 0,
		"memos": 0, "deep": 0, "tags": [], "trait_mult": 1.0, "power_tier": 5, "domain_tags": [], "home_nodes": []}
	p.merge(extra, true)
	return p

func snap(location: String = "hakurei_shrine", people: Dictionary = {}, day: int = DAY, mins: int = 480,
		hist: int = 1, scene: String = "public", owner: String = "", opts: Dictionary = {}) -> Dictionary:
	var o: Dictionary = opts if not opts.is_empty() else base_opts()
	return {"key": "wave2ab", "day": day, "mins": mins, "total": day * 1440 + mins, "hist": hist,
		"location": location, "spot": "私宅主卧" if scene == "other_private" else "", "indoor_state": "indoor",
		"scene_type": scene, "room_owner_id": owner, "time_slot": slot_of(mins), "people": people,
		"nodes": o.nodes.duplicate(true), "immersion": o.immersion.duplicate(true), "roaming_here": {},
		"roaming_elsewhere": {}, "resting_elsewhere": {}, "played": "", "companions": [], "portraits": {},
		"departed": [], "can_arrive": true, "reserved": {}, "intimacy_partner_only": false,
		"frequency": str(o.get("frequency", "medium")), "hooks": [], "world": {}, "remote": {},
		"char_until": {}, "external_hooks": [], "ineligible": {}, "options": o, "signals": {}, "expired_hooks": []}

func bucket() -> Dictionary:
	return {"records": [], "visitors": {}, "card_triggers": {}, "consumed_hooks": {},
		"card_until": {}, "char_until": {}, "recent_cast": [], "remote_until": -1}

func add_record(b: Dictionary, total: int, hist: int, location: String, card: String, cid: String = "",
		track: String = "ambient", cooldown: int = 0, hook_id: String = "") -> Dictionary:
	var day: int = floori(float(total) / 1440.0)
	var r := {"total_mins": total, "hist_len": hist, "day": day, "card": card, "cid": cid,
		"track": track, "location": location, "idle_ticks": [], "card_until": total + cooldown}
	if not hook_id.is_empty():
		r["hook_id"] = hook_id
	if not cid.is_empty():
		r["char_until"] = total + Store.CHAR_COOLDOWN
		r["budget"] = 4.0
	b.records.append(r)
	Store._rebuild(b)
	return r

func events(cards: Array) -> Dictionary:
	return Content.events_report({"cards": cards})

func ambient_card(id: String, weight: float = 50.0) -> Dictionary:
	return {"id": id, "title": "测试日常卡", "type": "visitor_arrival", "enabled": true, "appointment": false,
		"base_weight": weight, "salience": 10, "base_turns": 3, "encounter": "purposeful",
		"cooldown_mins": 0, "director_note": "测试卡。", "when": {}}

func signature_card(id: String, cid: String, location: String) -> Dictionary:
	return {"id": id, "title": "测试专属卡", "type": "visitor_arrival", "enabled": true, "appointment": false,
		"salience": 10, "base_turns": 3,
		"track": "signature", "rarity_tier": "rare", "cadence_tier": "once",
		"director_note": "测试专属卡。", "when": {"ids": [cid], "locations": [location]}}

func reactive_card(id: String, cid: String) -> Dictionary:
	return {"id": id, "title": "测试反应卡", "type": "visitor_arrival", "enabled": true, "appointment": false,
		"base_weight": 50.0, "salience": 10, "base_turns": 3, "cooldown_mins": 0,
		"director_note": "测试反应卡。", "when": {"ids": [cid], "has_promise": true}}

# ---------------------------------------------------------------------------
# E-1：去硬上限 + 双轴张力/Relax + 空签放大
# ---------------------------------------------------------------------------
func e1() -> void:
	var before := failures
	var o := base_opts()
	var lim: Dictionary = Rules.pace_limits("medium", o)
	check(int(lim.cap) == 0, "E-1 默认 custom_daily_cap=0 → 无每日硬上限")
	check(Rules.pace_block_cfg(999, 999, "medium", o) == "", "E-1 默认不产生 daily_limit")
	var cap3: Dictionary = o.duplicate(true)
	cap3.custom_daily_cap = 3
	check(Rules.pace_block_cfg(999, 3, "medium", cap3) == "daily_limit", "E-1 custom_daily_cap=3 对全轨道总数生效")
	check(Rules.pace_block_cfg(999, 2, "medium", cap3) == "", "E-1 custom_daily_cap=3 未达上限放行")
	var bcap := bucket()
	add_record(bcap, DAY * 1440 + 400, 1, "hakurei_shrine", "a1", "", "ambient")
	add_record(bcap, DAY * 1440 + 410, 2, "hakurei_shrine", "r1", "", "reactive")
	add_record(bcap, DAY * 1440 + 420, 3, "hakurei_shrine", "s1", "", "signature")
	check(Store.today(bcap, DAY) == 1, "E-1 today 仍只数 ambient（兼容旧日志）")
	check(Store.day_total(bcap, DAY) == 3, "E-1 day_total 统计全轨道 3 条")
	check(int((Store.PACE.medium as Dictionary).get("min_idle_turns", -1)) == 5, "E-1 medium 五元组 min_idle_turns=5")
	for freq: String in ["low", "medium", "high"]:
		var row: Dictionary = Store.PACE[freq]
		for key: String in ["min_idle_turns", "tau_mins", "nothing_scale", "relax_min_mins", "pity_div"]:
			check(row.has(key), "E-1 %s 五元组含键 %s" % [freq, key])
	check(not Store.OPTION_DEFAULTS.reactive.has("daily_cap"), "E-1 reactive.daily_cap 已从默认配置移除")
	var s := snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")})
	var tb := bucket()
	add_record(tb, DAY * 1440 + 480, 1, "hakurei_shrine", "amb", "", "ambient")
	var tau: float = float((Store.PACE.medium as Dictionary).get("tau_mins", 240.0))
	var t0: float = Rules.tension_at(s, tb, DAY * 1440 + 480, o)
	var t1: float = Rules.tension_at(s, tb, DAY * 1440 + 480 + int(tau), o)
	check(is_equal_approx(t0, 1.0) or (t0 > 0.9 and t0 < 1.1), "E-1 单条 ambient 张力基准约 1.0")
	check(t1 > 0.35 and t1 < 0.4, "E-1 经过一个 tau 后张力衰减到约 1/e（实测 %.3f）" % t1)
	var recent := bucket()
	recent["tension"] = 0.5
	recent["tension_stamp"] = {"total_mins": DAY * 1440 + 480, "hist_len": 1}
	recent["last_success_total"] = DAY * 1440 + 480
	var st_recent: Dictionary = Rules.pace_state(s, recent, o)
	check(st_recent.relax == true, "E-1 距上次成功不足 relax_min_mins → Relax")
	var old := bucket()
	old["tension"] = 0.1
	old["tension_stamp"] = {"total_mins": DAY * 1440 + 100, "hist_len": 1}
	old["last_success_total"] = DAY * 1440 + 100
	var st_old: Dictionary = Rules.pace_state(s, old, o)
	check(st_old.relax == false, "E-1 张力低且距上次成功足够久 → 退出 Relax")
	var relax_s := snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")}, DAY, 480, 1)
	var ev_amb := events([ambient_card("amb_a", 60.0), ambient_card("amb_b", 40.0)])
	var normal := Rules.build_pool(relax_s, bucket(), ev_amb)
	var relaxed := Rules.build_pool(relax_s, recent, ev_amb)
	check(bool(relaxed.get("relax", false)) == true, "E-1 build_pool 识别 Relax")
	check(float(relaxed.get("total", 0.0)) < float(normal.get("total", 0.0)), "E-1 Relax 温和压制 ambient 池权重")
	var ev_sig := events([signature_card("sig_a", CID, "hakurei_shrine")])
	var sig_opts := o.duplicate(true)
	sig_opts.track_b.nothing_weight = 120.0
	sig_opts.track_b.nothing_weight_floor = 10.0
	sig_opts.track_b.rest_mult = 1.0
	var plain_plan := Rules.plan_turn(relax_s, bucket(), ev_sig, sig_opts, 99)
	var boost_plan := Rules.plan_turn(relax_s, recent, ev_sig, sig_opts, 99)
	check(float(boost_plan.get("w_nothing", 0.0)) > float(plain_plan.get("w_nothing", 0.0)),
		"E-1 张力放大 CK3 空签权重 W_nothing（%.2f > %.2f）" % [float(boost_plan.get("w_nothing", 0.0)), float(plain_plan.get("w_nothing", 0.0))])
	var sleep_b := bucket()
	add_record(sleep_b, DAY * 1440 + 1300, 1, "hakurei_shrine", "amb_sleep", "", "ambient")
	sleep_b["track_b_miss"] = {"streak": 4, "stamp": {"total_mins": DAY * 1440 + 1200, "hist_len": 1}}
	Store._rebuild(sleep_b)
	var sleep_s := snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")}, DAY + 1, 500, 2)
	var empty_s := snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")}, DAY + 1, 500, 2)
	var empty_ev := events([])
	Rules.plan_turn(sleep_s, sleep_b, empty_ev, o, 0)
	check(Store.track_b_miss_streak(sleep_b) == 4, "E-1 跨夜跳时/空候选池不凭空增加保底连击")
	# 第4项：PT-104 临期旁路 since_success >= 1 硬门槛
	var gate_s := snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")})
	var gate_ev := events([reactive_card("rxn_gate", CID)])
	var gate_hook := {"hook_id": "ext_gate", "char_id": CID, "types": ["promise"], "summary": "约定今日归还",
		"source": "external", "is_promise": true, "expires_day": DAY}
	var gate_b0 := bucket()
	gate_b0["tension"] = 9.0
	gate_b0["tension_stamp"] = {"total_mins": gate_s.total, "hist_len": 1}
	gate_b0["last_success_total"] = gate_s.total
	var gate_rows0: Array = Rules.reactive_rows(gate_s, gate_b0, gate_ev, o, [gate_hook])
	check(not gate_rows0.is_empty() and bool(gate_rows0[0].get("due_bypass", false)) == false, "E-1 since_success==0 临期钩子不触发 due_bypass")
	var gate_b1 := bucket()
	gate_b1["tension"] = 9.0
	gate_b1["tension_stamp"] = {"total_mins": gate_s.total, "hist_len": 1}
	gate_b1["last_success_total"] = gate_s.total - 5
	gate_b1["last_success_hist"] = 0
	var gate_rows1: Array = Rules.reactive_rows(gate_s, gate_b1, gate_ev, o, [gate_hook])
	check(not gate_rows1.is_empty() and bool(gate_rows1[0].get("due_bypass", false)) == true, "E-1 since_success>=1 临期钩子触发 due_bypass")
	# 同分钟推进有效回合（total 相等但 hist 增加 >= 1）也必须放行 due_bypass。
	var gate_b_same := bucket()
	gate_b_same["tension"] = 9.0
	gate_b_same["tension_stamp"] = {"total_mins": gate_s.total, "hist_len": 1}
	gate_b_same["last_success_total"] = gate_s.total
	gate_b_same["last_success_hist"] = 0
	var gate_s_next := snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")}, DAY, 480, 1)
	var gate_rows_same: Array = Rules.reactive_rows(gate_s_next, gate_b_same, gate_ev, o, [gate_hook])
	check(not gate_rows_same.is_empty() and bool(gate_rows_same[0].get("due_bypass", false)) == true, "E-1 同分钟推进 1 回合（hist 差>=1）触发 due_bypass")
	scene(failures == before, "E-1", "去每日硬上限与双轴张力/Relax/空签放大",
		"默认 cap=0；cap=3；tau 衰减；最近成功 Relax；空池跳夜",
		"cap=%d cap3=%s t0=%.3f t1=%.3f relax=%s/%s wN=%.2f/%.2f miss=%d" % [int(lim.cap), Rules.pace_block_cfg(999, 3, "medium", cap3), t0, t1, str(st_recent.relax), str(st_old.relax), float(boost_plan.get("w_nothing", 0.0)), float(plain_plan.get("w_nothing", 0.0)), Store.track_b_miss_streak(sleep_b)])
	group("E-1 双轴节奏与无硬上限")

# ---------------------------------------------------------------------------
# E-2：PT-202 读档纯重建（同分钟跨图 / 换地点非倒退 / 连续回档 3 次）
# ---------------------------------------------------------------------------
func state_view(b: Dictionary) -> String:
	var picked := {}
	for key: String in ["card_until", "char_until", "recent_cast", "remote_until", "tension", "tension_stamp", "last_success_total", "last_success_hist"]:
		picked[key] = b.get(key)
	return JSON.stringify(picked)

func e2() -> void:
	var before := failures
	var st := Store.new()
	seq += 1
	st.directory = suite_dir.path_join("e2_%d" % seq)
	st.options = base_opts()
	var b := bucket()
	add_record(b, DAY * 1440 + 480, 1, "hakurei_shrine", "past_a", "", "ambient", 0)
	add_record(b, DAY * 1440 + 480, 2, "human_village", "future_b", "", "signature", 0)
	var st2 := Store.new()
	st2.directory = st.directory
	st2.options = base_opts()
	st2.trim(b, DAY * 1440 + 480, 1, "hakurei_shrine")
	check(b.records.size() == 1 and str(b.records[0].card) == "past_a", "E-2 同分钟跨图 SL 精确裁掉未来地点记录")
	check(not b.records[0].has("idle_base"), "E-2 新记录不再持久化独立 idle_base")
	var reference := bucket()
	add_record(reference, DAY * 1440 + 480, 1, "hakurei_shrine", "past_a", "", "ambient", 0)
	check(state_view(b) == state_view(reference), "E-2 trim 后 _rebuild 字段与未发生未来事件时完全一致")
	var before_view := state_view(b)
	for i: int in range(3):
		add_record(b, DAY * 1440 + 480, 2 + i, "human_village", "future_%d" % i, "", "signature", 0)
		st2.trim(b, DAY * 1440 + 480, 1, "hakurei_shrine")
		check(state_view(b) == before_view, "E-2 第 %d 次连续回档状态逐字段回到基线" % (i + 1))
	var swap := bucket()
	add_record(swap, DAY * 1440 + 500, 2, "hakurei_shrine", "old_a", "", "ambient", 0)
	add_record(swap, DAY * 1440 + 700, 3, "hakurei_shrine", "future_a", "", "ambient", 0)
	st2.trim(swap, DAY * 1440 + 700, 2, "human_village")
	check(swap.records.size() == 1 and str(swap.records[0].card) == "old_a", "E-2 换地点且时刻前进（非倒退）SL 仍按未来裁剪")
	check(not swap.get("card_until", {}).has("future_a"), "E-2 未来卡冷却不残留")
	scene(failures == before, "E-2", "PT-202 纯事件溯源重建与同分钟跨图裁剪",
		"同分钟 A/B 记录；连续回档 3 次；换地点非倒退",
		"records=%d state_equal=%s future3=%s swap=%d" % [b.records.size(), str(state_view(b) == before_view), str(state_view(b) == before_view), swap.records.size()])
	group("E-2 读档纯重建")

# ---------------------------------------------------------------------------
# E-3：PT-104 钩子临期 / PT-105 私宅关系分档
# ---------------------------------------------------------------------------
func e3() -> void:
	var before := failures
	var o := base_opts()
	var due: Dictionary = Rules.urgency_for({"expires_day": DAY, "source": "external"}, DAY, o)
	var d3: Dictionary = Rules.urgency_for({"expires_day": DAY + 3, "source": "external"}, DAY, o)
	var undated: Dictionary = Rules.urgency_for({"source": "memory"}, DAY, o)
	check(due.bypass == true and float(due.mult) > float(d3.mult), "E-3 当日到期钩子获得临期旁路与更高紧急度")
	check(float(undated.mult) <= 1.5 and undated.bypass == false, "E-3 无到期日原生钩子温和提权上限 1.5x")
	var relax_b := bucket()
	relax_b["tension"] = 9.0
	relax_b["tension_stamp"] = {"total_mins": DAY * 1440 + 480, "hist_len": 1}
	# 距上次成功 10 分钟（>=1 有效回合），满足 PT-104 临期旁路的 since_success>=1 硬门槛。
	relax_b["last_success_total"] = DAY * 1440 + 470
	var s := snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")})
	var ev := events([reactive_card("rxn_due", CID)])
	var due_hook := {"hook_id": "ext_due", "char_id": CID, "types": ["promise"], "summary": "约定今日归还",
		"source": "external", "is_promise": true, "expires_day": DAY}
	var later_hook := {"hook_id": "ext_later", "char_id": CID, "types": ["promise"], "summary": "约定三日后归还",
		"source": "external", "is_promise": true, "expires_day": DAY + 3}
	var due_rows: Array = Rules.reactive_rows(s, relax_b, ev, o, [due_hook])
	var later_rows: Array = Rules.reactive_rows(s, relax_b, ev, o, [later_hook])
	check(not due_rows.is_empty() and bool(due_rows[0].get("due_bypass", false)) == true, "E-3 当日到期钩子穿透 Relax 进入第一层")
	check(not due_rows.is_empty() and not later_rows.is_empty() and float(due_rows[0].weight) > float(later_rows[0].weight),
		"E-3 到期钩子权重高于未到期钩子（%.2f > %.2f）" % [float(due_rows[0].weight), float(later_rows[0].weight)])
	var pos: Dictionary = Rules.private_relations(o)
	var owner_m: float = Rules.scene_relation_mult("other_private", "owner", 0.0, o)
	var lover_m: float = Rules.scene_relation_mult("other_private", "lover", 0.0, o)
	var circle_m: float = Rules.scene_relation_mult("other_private", "circle", 0.0, o)
	var acquaintance_m: float = Rules.scene_relation_mult("other_private", "known", 0.0, o)
	var close_m: float = Rules.scene_relation_mult("other_private", "known", 50.0, o)
	var stranger_m: float = Rules.scene_relation_mult("other_private", "stranger", 0.0, o)
	check(is_equal_approx(owner_m, 1.0), "E-3 房主本人反应卡豁免至 1.0")
	check(close_m > acquaintance_m and acquaintance_m > stranger_m, "E-3 私宅三档严格排序 companion/close > acquaintance > stranger")
	check(lover_m >= 0.85 and circle_m >= 0.85 and is_equal_approx(close_m, 0.85), "E-3 同行/高好感熟人 0.85")
	check(is_equal_approx(acquaintance_m, 0.60) and is_equal_approx(stranger_m, 0.25), "E-3 普通相识 0.60 / 陌生人 0.25")
	var people := {OWNER: person("房主", "hakurei_shrine", {"close_to": [CLOSE]}),
		CLOSE: person("熟人", "hakurei_shrine", {"close_to": [OWNER], "affection": 60}),
		KNOWN: person("相识", "hakurei_shrine", {"affection": 0}),
		STRANGER: person("生人", "hakurei_shrine", {"known": false})}
	var priv := snap("hakurei_shrine", people, DAY, 480, 1, "other_private", OWNER)
	priv.spot = "私宅主卧"
	var ev_priv := events([ambient_card("amb_priv", 100.0)])
	var pool_priv := Rules.build_pool(priv, bucket(), ev_priv)
	var by_cid := {}
	for row: Dictionary in pool_priv.get("rows", []):
		by_cid[str(row.cid)] = float(row.scene_mult)
	check(float(by_cid.get(OWNER, 0.0)) > float(by_cid.get(STRANGER, 9.0)), "E-3 build_pool 私宅 owner 乘子高于陌生人")
	check(float(by_cid.get(CLOSE, 0.0)) > float(by_cid.get(KNOWN, 9.0)) and float(by_cid.get(KNOWN, 0.0)) > float(by_cid.get(STRANGER, 9.0)), "E-3 build_pool 私宅关系档位逐级排序")
	scene(failures == before, "E-3", "PT-104 临期旁路与 PT-105 私宅关系分档",
		"relax 桶 + 当日/三日后钩子；owner/lover/close/known/stranger",
		"due=%.2f/%s later=%.2f owner=%.2f close=%.2f known=%.2f stranger=%.2f" % [float(due.mult), str(due.bypass), float(later_rows[0].weight), owner_m, close_m, acquaintance_m, stranger_m])
	group("E-3 临期钩子与私宅关系")

func make_director(tag: String) -> Object:
	seq += 1
	var script = load("res://mods/autoloads/GensokyoDirector.gd")
	var gd = script.new()
	gd._store.directory = suite_dir.path_join("%s_%d" % [tag, seq])
	gd._store.options = base_opts()
	return gd

# ---------------------------------------------------------------------------
# 第1项：store.gd migrate_clock / _valid_slot 同日读档往返
# ---------------------------------------------------------------------------
func e1b_roundtrip() -> void:
	var st := Store.new()
	seq += 1
	st.directory = suite_dir.path_join("roundtrip_%d" % seq)
	st.options = base_opts()
	var b: Dictionary = st.slot(PRES)
	var stamp := {"total": DAY * 1440 + 480, "hist": 1, "day": DAY, "location": "hakurei_shrine"}
	st.record(b, stamp, {"cid": "", "card": {"id": "roundtrip_card"}}, 0, {})
	b = st.slot(PRES)
	st.migrate_clock(b, stamp, "medium")
	st.flush()
	var st2 := Store.new()
	st2.directory = st.directory
	st2.options = base_opts()
	var loaded: bool = st2.load_state()
	check(loaded, "item1 同日 record→migrate_clock→flush→load_state 成功")
	check(st2.worlds.has(PRES), "item1 worlds 完整读回（无 state_rebuilt invalid 清空）")
	var recs: Array = st2.worlds.get(PRES, {}).get("records", [])
	check(recs.size() == 1, "item1 记录未被清空（records=%d）" % recs.size())
	check(recs.is_empty() or not (recs[0] as Dictionary).has("migration"), "item1 idle_ticks 事件溯源记录不写 migration")
	# 历史误标记兼容：手工给 idle_ticks 记录加合法 migration（无 next_eligible_total_mins）仍稳妥读回。
	if not recs.is_empty():
		(recs[0] as Dictionary)["migration"] = {"total_mins": DAY * 1440 + 480, "hist_len": 1}
		st2.dirty = true
		st2.flush()
		var st3 := Store.new()
		st3.directory = st.directory
		st3.options = base_opts()
		check(st3.load_state(), "item1 历史误标记 migration 的 idle_ticks 记录可稳妥读回")
	group("item1 migrate_clock/_valid_slot 同日读档往返")

# ---------------------------------------------------------------------------
# 第2项：_adopt_loaded 向 Store.trim 传 s.location，同分钟跨地点双向精确裁剪
# ---------------------------------------------------------------------------
func e2b_adopt_location() -> void:
	var gd = make_director("adoptloc")
	gd._world_key = PRES
	var t := DAY * 1440 + 480
	var b: Dictionary = gd._store.slot(PRES)
	b.records = [
		{"total_mins": t, "hist_len": 1, "day": DAY, "card": "atA", "cid": "", "track": "ambient", "location": "hakurei_shrine", "idle_ticks": [], "card_until": t},
		{"total_mins": t, "hist_len": 1, "day": DAY, "card": "atB", "cid": "", "track": "ambient", "location": "human_village", "idle_ticks": [], "card_until": t}
	]
	Store._rebuild(b, gd._store.options)
	var s_a: Dictionary = snap("hakurei_shrine", {}, DAY, 480, 1)
	s_a.created = true
	gd._adopt_loaded(s_a, {}, false)
	check(b.records.size() == 1 and str(b.records[0].card) == "atA", "item2 同分钟跨地点读档按 s.location 精确裁剪（正向 records=%d）" % b.records.size())
	b.records = [
		{"total_mins": t, "hist_len": 1, "day": DAY, "card": "atA", "cid": "", "track": "ambient", "location": "hakurei_shrine", "idle_ticks": [], "card_until": t},
		{"total_mins": t, "hist_len": 1, "day": DAY, "card": "atB", "cid": "", "track": "ambient", "location": "human_village", "idle_ticks": [], "card_until": t}
	]
	Store._rebuild(b, gd._store.options)
	var s_b: Dictionary = snap("human_village", {}, DAY, 480, 1)
	s_b.created = true
	gd._adopt_loaded(s_b, {}, false)
	check(b.records.size() == 1 and str(b.records[0].card) == "atB", "item2 同分钟跨地点读档按 s.location 精确裁剪（反向 records=%d）" % b.records.size())
	gd.free()
	group("item2 _adopt_loaded 传 s.location 双向裁剪")

# ---------------------------------------------------------------------------
# 第3项：_observe 换地点且 s.total >= _last.total、非 move_signal 进 _adopt_loaded
# ---------------------------------------------------------------------------
func e2c_observe_swap() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var gs := MockGS.new()
	gs.name = "GameState"
	gs.scene_presence_overrides = {"initial": {"node": "hakurei_shrine"}}
	tree.root.add_child(gs)
	var gd = make_director("observeswap")
	tree.root.add_child(gd)
	var s1: Dictionary = snap("hakurei_shrine", {}, DAY, 480, 5)
	s1.key = PRES
	s1.created = true
	s1["history"] = ["1", "2", "3", "4", "5"]
	s1["tail"] = "5"
	var r1: String = gd._observe(s1)
	# 模拟真实 load_from_slot() 重建替换 scene_presence_overrides（table_swap=true）的跨地点非倒退读档。
	gs.scene_presence_overrides = {}
	var s2: Dictionary = snap("human_village", {}, DAY, 520, 2)
	s2.key = PRES
	s2.created = true
	s2["history"] = ["1", "2"]
	s2["tail"] = "2"
	var r2: String = gd._observe(s2, false)
	check(r1 == "", "item3 首次观测正常接管（reason=%s）" % r1)
	check(r2 == "R7 reload", "item3 跨地点换表且时刻未倒退、非 move_signal 进入 _adopt_loaded（reason=%s）" % r2)
	check(gd._world_epoch >= 2, "item3 _adopt_loaded 触发换代（epoch=%d）" % gd._world_epoch)
	# 手动点地图换区（table_swap=false, move_signal=false, hist 缩短）必须走 R7 moved 不误判读档。
	var s_walk: Dictionary = snap("bridge", {}, DAY, 520, 1)
	s_walk.key = PRES
	s_walk.created = true
	s_walk["history"] = ["6"]
	s_walk["tail"] = "6"
	var walk_epoch: int = gd._world_epoch
	var r_walk: String = gd._observe(s_walk, false)
	check(r_walk == "R7 moved" and gd._world_epoch == walk_epoch, "item3 手动换区（未换表、hist 缩短）走 R7 moved 不换代（reason=%s）" % r_walk)
	# 正常同分钟带 move_signal=true 的换区不得误判为读档（应返回 R7 moved）。
	var s3: Dictionary = snap("hakurei_shrine", {}, DAY, 520, 1)
	s3.key = PRES
	s3.created = true
	s3["history"] = ["7"]
	s3["tail"] = "7"
	var epoch_before: int = gd._world_epoch
	var r3: String = gd._observe(s3, true)
	check(r3 == "R7 moved" and gd._world_epoch == epoch_before, "item3 同分钟带 move_signal 换区走 R7 moved 不误判读档（reason=%s）" % r3)
	tree.root.remove_child(gd)
	gd.free()
	tree.root.remove_child(gs)
	gs.free()
	group("item3 _observe 换地点读档识别")

# ---------------------------------------------------------------------------
# 第5项：备忘文本归一化与 hook_id 统一口径去重
# ---------------------------------------------------------------------------
func e5_promise() -> void:
	var o := base_opts()
	var s: Dictionary = snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")})
	s.hooks = ["约定\t今日  归还灵梦", "约定 今日 归还灵梦", "【约定 今日 归还灵梦】"]
	var bus: Array = Rules.hook_bus(s, bucket(), o)
	var cnt := 0
	for e: Variant in bus:
		if str((e as Dictionary).get("char_id", "")) == CID:
			cnt += 1
	check(cnt == 1, "item5 含 Tab/连续空格/前导【 的备忘归一化去重为 1 条（实测 %d）" % cnt)
	var na: Dictionary = Rules.normalize_promise_text("约定\t今日  归还灵梦")
	var nb: Dictionary = Rules.normalize_promise_text("【约定 今日 归还灵梦】")
	check(str(na.text) == str(nb.text), "item5 归一化口径一致（%s / %s）" % [str(na.text), str(nb.text)])
	check(Rules.memory_hook_id(str(na.text), CID) == Rules.memory_hook_id(str(nb.text), CID), "item5 同文本同 hook_id")
	# hook_bus 同 id 原生过期条目必须合并 types/expires_day/overdue_days，不得被 seen 吞掉。
	var due_text := "约定明天(第%d天)找灵梦喝茶" % DAY
	var due_norm: Dictionary = Rules.normalize_promise_text(due_text)
	var due_id: String = Rules.memory_hook_id(str(due_norm.text), CID)
	var s_exp: Dictionary = snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")}, DAY + 1, 480, 1)
	s_exp.hooks = [due_text]
	s_exp.expired_hooks = [{"hook_id": due_id, "char_id": CID, "types": ["memory_hook", "promise", "expired"],
		"summary": due_text, "source": "native", "is_promise": true, "expires_day": DAY, "overdue_days": 1}]
	var exp_bus: Array = Rules.hook_bus(s_exp, bucket(), o)
	var exp_match: Dictionary = {}
	for e: Variant in exp_bus:
		if str((e as Dictionary).get("hook_id", "")) == due_id:
			exp_match = e as Dictionary
	check(not exp_match.is_empty() and "expired" in (exp_match.get("types", []) as Array) and int(exp_match.get("expires_day", 0)) == DAY and int(exp_match.get("overdue_days", 0)) == 1,
		"item5 hook_bus 合并同 id 原生过期条目保留 expired 与 expires_day")
	# _expired_hooks 原生轨必须跳过已带完成标记的备忘（并实测命中未完成原生过期条）。
	var gd_exp = make_director("exphooks")
	var done_text := "[x] 约定明天(第%d天)找灵梦喝茶" % DAY
	var open_text := "约定明天(第%d天)找灵梦喝茶" % DAY
	var s_done: Dictionary = snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")}, DAY + 1, 480, 1)
	var expired_done: Array = gd_exp._expired_hooks(s_done, [], {CID: person("灵梦", "hakurei_shrine")}, {"memory_hooks": [done_text]})
	var expired_open: Array = gd_exp._expired_hooks(s_done, [], {CID: person("灵梦", "hakurei_shrine")}, {"memory_hooks": [open_text]})
	check(expired_done.is_empty(), "item5 _expired_hooks 跳过已完成标记 [x] 的备忘（实测 %d）" % expired_done.size())
	check(expired_open.size() == 1 and int(expired_open[0].get("expires_day", 0)) == DAY,
		"item5 _expired_hooks 未完成原生过期条正常产出（实测 %d）" % expired_open.size())
	gd_exp.free()
	group("item5 备忘归一化去重")

# ---------------------------------------------------------------------------
# 永久台账 stamp 含 location 时，同分钟跨地点 SL 精确裁剪 consumed_hooks / card_triggers
# ---------------------------------------------------------------------------
func e2d_ledger_location_trim() -> void:
	var st := Store.new()
	seq += 1
	st.directory = suite_dir.path_join("ledgerloc_%d" % seq)
	st.options = base_opts()
	var b: Dictionary = st.slot(PRES)
	var t := DAY * 1440 + 480
	var stamp_a := {"total": t, "hist": 1, "day": DAY, "location": "hakurei_shrine"}
	var stamp_b := {"total": t, "hist": 1, "day": DAY, "location": "human_village"}
	b["consumed_hooks"] = {"hook_a": Store._stamp_pair(stamp_a), "hook_b": Store._stamp_pair(stamp_b)}
	b["card_triggers"] = {"card_x": [Store._stamp_pair(stamp_a), Store._stamp_pair(stamp_b)]}
	st.trim(b, t, 1, "hakurei_shrine")
	check(b.consumed_hooks.has("hook_a") and not b.consumed_hooks.has("hook_b"), "ledger_loc consumed_hooks 同分钟跨地点精确裁剪")
	check((b.card_triggers.get("card_x", []) as Array).size() == 1 and str(b.card_triggers.card_x[0].get("location", "")) == "hakurei_shrine",
		"ledger_loc card_triggers 同分钟跨地点精确裁剪")
	check(Store._stamp_ok(Store._stamp_pair(stamp_a)), "ledger_loc _stamp_ok 接受可选 location 字段")
	group("ledger_loc 永久台账跨地点精确裁剪")

# ---------------------------------------------------------------------------
# 第7项：_rebuild 统一 options 后，low/high 下 void_pending 张力按对应 tau 折叠
# ---------------------------------------------------------------------------
func e7_void_tension() -> void:
	for pair: Array in [["low", 360.0], ["high", 150.0]]:
		var freq: String = str(pair[0])
		var tau: float = float(pair[1])
		var st := Store.new()
		seq += 1
		st.directory = suite_dir.path_join("e7_%s_%d" % [freq, seq])
		st.options = base_opts(freq)
		var b: Dictionary = st.slot(PRES)
		var t0 := DAY * 1440 + 480
		b.records = [
			{"total_mins": t0, "hist_len": 1, "day": DAY, "card": "a", "cid": "", "track": "ambient", "location": "hakurei_shrine", "idle_ticks": [], "card_until": t0},
			{"total_mins": t0 + 360, "hist_len": 2, "day": DAY, "card": "b", "cid": "", "track": "ambient", "location": "hakurei_shrine", "idle_ticks": [], "card_until": t0 + 360},
			{"total_mins": t0 + 400, "hist_len": 3, "day": DAY, "card": "c", "cid": "pending_x", "track": "ambient", "location": "hakurei_shrine", "idle_ticks": [], "card_until": t0 + 400, "pending": true}
		]
		var removed: bool = st.void_pending(b, "pending_x")
		var expected: float = 1.0 + exp(-360.0 / tau)
		check(removed, "item7 %s void_pending 撤下未出场记录" % freq)
		check(abs(float(b.get("tension", 0.0)) - expected) < 1e-4,
			"item7 %s void_pending 后 tension 按 tau=%.0f 折叠（实测 %.4f 期望 %.4f）" % [freq, tau, float(b.get("tension", 0.0)), expected])
	group("item7 _rebuild 统一 options 重算张力")

# ---------------------------------------------------------------------------
# E-4：#1 纯导演侧挽留宽限期 FSM
# ---------------------------------------------------------------------------
class MockDB extends Node:
	var characters: Dictionary = {}

class MockSM extends Node:
	var scene_presence_overrides: Dictionary = {}
	var daily_roam_plan: Dictionary = {}
	var npc_nodes: Dictionary = {}
	var reject_cids: Array[String] = []
	var sticky_cids: Array[String] = []
	var calls: Array = []
	var active_rumors: Array = []
	var fail_rumor_times: int = 0
	func get_npc_node(cid: String) -> String:
		return str(npc_nodes.get(cid, "hakurei_shrine"))
	func add_future_roam_trip(cid: String, _day: int, trip: Dictionary, append_mode: bool) -> void:
		if not append_mode:
			return
		var rows: Array = daily_roam_plan.get(cid, [])
		rows.append(trip.duplicate(true))
		daily_roam_plan[cid] = rows
	func try_sync_npc_arrival(arr: Array) -> bool:
		calls.append(arr.duplicate())
		if arr.size() != 1:
			return false
		var cid := str(arr[0])
		if cid in reject_cids:
			return false
		scene_presence_overrides[cid] = {"node": "hakurei_shrine", "source": "director_test"}
		return true
	func conclude_active_trip_on_departure(_cid: String) -> void:
		pass
	func spawn_rumor(rumor: Dictionary) -> bool:
		if fail_rumor_times > 0:
			fail_rumor_times -= 1
			return false
		active_rumors.append(rumor.duplicate(true))
		return true

class MockGS extends Node:
	var scene_presence_overrides: Dictionary = {}
	var active_portraits: Dictionary = {}
	var char_temp_moods: Dictionary = {}
	func set_temp_mood(cid: String, mood: String) -> bool:
		char_temp_moods[cid] = mood
		return true

func e4_stay_grace() -> void:
	var before := failures
	var gd = make_director("e4")
	var tree := Engine.get_main_loop() as SceneTree
	var db := MockDB.new()
	db.name = "CardDB"
	db.characters = {
		"char_reimu": {"name": "博丽灵梦", "short_name": "灵梦", "aliases": ["巫女"]},
		"char_marisa": {"name": "雾雨魔理沙", "short_name": "魔理沙", "aliases": ["黑白"]},
	}
	tree.root.add_child(db)
	tree.root.add_child(gd)
	# 单访客：隐式挽留最多 1 次 / 2 回合，offered==true 不可逆，告别词一票否决。
	gd._stays = {"char_reimu": {"turns": 3, "budget": 3, "due": true, "grace_used": 0, "offered": false, "last_engaged_turn": -1}}
	gd._turn_token = 10
	var ext1: Array[String] = gd.evaluate_stay_grace("灵梦今天带了什么茶叶呀？")
	check(ext1 == ["char_reimu"] and gd._stays.char_reimu.due == false and int(gd._stays.char_reimu.grace_used) == 2 and int(gd._stays.char_reimu.budget) == 5,
		"E-4 单访客隐式挽留续 2 回合")
	gd._stays.char_reimu.due = true
	gd._turn_token = 12
	var ext2: Array[String] = gd.evaluate_stay_grace("再多坐一会儿嘛")
	check(ext2.is_empty(), "E-4 达到 MAX_GRACE_TURNS 后禁止二次续期")
	gd._stays = {"char_reimu": {"turns": 3, "budget": 3, "due": true, "grace_used": 0, "offered": false, "last_engaged_turn": -1}}
	gd._turn_token = 13
	var ext_bye: Array[String] = gd.evaluate_stay_grace("那今天就再见了，慢走")
	check(ext_bye.is_empty() and gd._stays.char_reimu.due == true, "E-4 告别词一票否决绝不续期")
	gd._stays = {"char_reimu": {"turns": 3, "budget": 3, "due": true, "grace_used": 0, "offered": true, "last_engaged_turn": -1}}
	gd._turn_token = 14
	var ext_off: Array[String] = gd.evaluate_stay_grace("别走再聊聊")
	check(ext_off.is_empty() and gd._stays.char_reimu.due == true, "E-4 offered==true 后不可逆禁止续期")
	# 多访客：未点名泛聊保守不续；明确呼语点名唯一续期；提及两人保守不续。
	gd._stays = {
		"char_reimu": {"turns": 3, "budget": 3, "due": true, "grace_used": 0, "offered": false, "last_engaged_turn": -1},
		"char_marisa": {"turns": 3, "budget": 3, "due": true, "grace_used": 0, "offered": false, "last_engaged_turn": -1},
	}
	gd._last_engaged_cid = ""
	gd._turn_token = 20
	check(gd.evaluate_stay_grace("今天天气真不错呀").is_empty(), "E-4 多访客未点名泛聊保守不续期")
	check(gd.evaluate_stay_grace("灵梦和魔理沙你们觉得呢").is_empty(), "E-4 多访客同时提及两人保守不续期")
	var ext_named: Array[String] = gd.evaluate_stay_grace("魔理沙，你觉得这杯茶怎么样？")
	check(ext_named == ["char_marisa"] and gd._stays.char_marisa.due == false and gd._stays.char_reimu.due == true,
		"E-4 多访客明确点名仅续期被点名者")
	# 盲审回归 P1-3：「你认识灵梦吗？」不得误判为向灵梦直接呼语续期。
	gd._stays.char_reimu.due = true
	gd._stays.char_reimu.grace_used = 0
	gd._stays.char_reimu.grace_left = 0
	gd._stays.char_reimu.offered = false
	gd._last_engaged_cid = ""
	gd._turn_token = 21
	check(gd.evaluate_stay_grace("你认识灵梦吗？").is_empty() and gd._stays.char_reimu.due == true,
		"E-4 第三人称提及「你认识灵梦吗？」保守不续期")
	check(gd.evaluate_stay_grace("灵梦和你谁更强").is_empty() and gd._stays.char_reimu.due == true,
		"E-4 「灵梦和你谁更强」保守不续期")
	check(gd.evaluate_stay_grace("我刚和灵梦，她说明天来").is_empty() and gd._stays.char_reimu.due == true,
		"E-4 「我刚和灵梦，她说明天来」保守不续期")
	# 盲审回归 P1-2：端到端 grace_left 递减稳续满 2 回合，不提前弹告辞。
	gd._stays = {"char_reimu": {"turns": 3, "budget": 3, "due": true, "grace_used": 0, "grace_left": 0, "offered": false, "last_engaged_turn": -1}}
	gd._turn_token = 22
	gd.evaluate_stay_grace("灵梦再坐会儿吧")
	var st_r: Dictionary = gd._stays.char_reimu
	var gl1: int = int(st_r.get("grace_left", 0))
	st_r["grace_left"] = gl1 - 1
	st_r["due"] = (gl1 - 1) <= 0
	check(int(st_r.grace_left) == 1 and st_r.due == false, "E-4 挽留后第 1 宽限回合稳保持 due=false（不触发 66.7% 再告辞）")
	st_r["grace_left"] = int(st_r.grace_left) - 1
	st_r["due"] = int(st_r.grace_left) <= 0
	check(int(st_r.grace_left) == 0 and st_r.due == true, "E-4 挽留满 2 回合后准时触发 due=true")
	# 宿主 departed_chars 优先收口。
	gd._world_key = PRES
	gd._director_visitors = {"char_marisa": "sig"}
	gd._stays = {"char_marisa": {"turns": 3, "budget": 5, "due": false, "grace_used": 2, "offered": false, "last_engaged_turn": 20}}
	gd._release("char_marisa", "departed", {"total": DAY * 1440 + 480, "hist": 1, "day": DAY})
	check(not gd._director_visitors.has("char_marisa") and not gd._stays.has("char_marisa"), "E-4 宿主离场优先收口")
	tree.root.remove_child(gd)
	gd.free()
	tree.root.remove_child(db)
	db.free()
	scene(failures == before, "E-4", "#1 纯导演侧挽留宽限期 FSM", "单/多访客 + 告别词 + offered 不可逆 + 宿主离场", "checks=%d" % checks)
	group("E-4 #1 挽留宽限期 FSM")

# ---------------------------------------------------------------------------
# E-5：#2 多人原子 Saga + #6/#5 挂载端到端验证
# ---------------------------------------------------------------------------
func e5_saga_and_integration() -> void:
	var before := failures
	var tree := Engine.get_main_loop() as SceneTree
	var gd = make_director("e5")
	var sm := MockSM.new()
	sm.name = "ScheduleManager"
	var gs := MockGS.new()
	gs.name = "GameState"
	# 预置原住民 pre_existing 与 active_portraits 哨兵，验证零误删与零触碰。
	sm.scene_presence_overrides = {"native_npc": {"node": "hakurei_shrine", "source": "native"}}
	gs.scene_presence_overrides = sm.scene_presence_overrides
	gs.active_portraits = {"native_npc": {"emotion": "normal"}}
	sm.reject_cids = ["char_b"]
	tree.root.add_child(sm)
	tree.root.add_child(gs)
	tree.root.add_child(gd)
	gd._world_key = PRES
	gd._bound_tables = gd._presence_tables()
	var s := snap("hakurei_shrine", {}, DAY, 480, 1)
	var diags: Array[String] = []
	var targets_fail: Array[String] = ["char_a", "char_b"]
	var fail_res: Dictionary = gd._run_multi_arrival_saga(sm, targets_fail, s, 60, "duo_card", diags)
	check(bool(fail_res.get("ok", true)) == false and str(fail_res.get("failed_cid", "")) == "char_b",
		"E-5 双人卡第 2 人被拒时 Saga 返回失败并定位 char_b")
	check(not sm.scene_presence_overrides.has("char_a"), "E-5 第 1 人 char_a 已 100% 逆序撤回")
	check(sm.scene_presence_overrides.has("native_npc"), "E-5 pre_existing 原住民未被误删")
	check(gs.active_portraits.size() == 1 and gs.active_portraits.has("native_npc"), "E-5 全程 0 触碰 active_portraits")
	var all_solo := true
	for c: Variant in sm.calls:
		if not (c is Array and (c as Array).size() == 1):
			all_solo = false
	check(all_solo and sm.calls.size() == 2, "E-5 全程仅向 try_sync_npc_arrival 传单元素 [cid]")
	# 成功路径：双人全员到位，返回共享 group_id。
	sm.reject_cids = []
	var targets_ok: Array[String] = ["char_a", "char_c"]
	var ok_res: Dictionary = gd._run_multi_arrival_saga(sm, targets_ok, s, 60, "duo_ok", diags)
	check(bool(ok_res.get("ok", false)) == true and not str(ok_res.get("group_id", "")).is_empty()
		and sm.scene_presence_overrides.has("char_a") and sm.scene_presence_overrides.has("char_c"),
		"E-5 双人卡全员成功返回共享 group_id")
	# #6 公共寄存柜：_enter_tree 已发布纯 Variant 快照；_exit_tree 自动清理。
	check(Engine.has_meta(&"gensokyo_director_v1"), "E-5 #6 _enter_tree 自动发布公共寄存柜")
	var locker: Dictionary = Engine.get_meta(&"gensokyo_director_v1")
	check(gd.PublicLocker.validate_schema(locker).is_empty(), "E-5 #6 寄存柜通过 Schema v1 与纯 Variant 校验")
	# #5 写回门禁：Tier A 生效，Tier B 拒绝，连续失败 2 次自动 OPEN。
	var wb_pick := {"cid": "char_a", "card": {"id": "wb_card", "post_effects": [
		{"method": "spawn_rumor", "rumor": {"text": "神社新茶", "day": DAY}},
		{"method": "set_temp_mood", "cid": "char_a", "mood": "happy"},
		{"method": "add_commission"},
	]}}
	var wb_res: Array[Dictionary] = gd._apply_post_writeback(wb_pick, s)
	check(wb_res.size() == 3 and bool(wb_res[0].ok) and bool(wb_res[1].ok) and str(wb_res[2].status) == "refused",
		"E-5 #5 Tier A 放行 / Tier B 默认拒绝")
	check(sm.active_rumors.size() == 1 and str(gs.char_temp_moods.get("char_a", "")) == "happy", "E-5 #5 后置写回落地")
	sm.fail_rumor_times = 2
	gd._writeback.spawn_rumor(sm, {"text": "f1"})
	gd._writeback.spawn_rumor(sm, {"text": "f2"})
	check(gd._writeback.state_of("spawn_rumor") == "OPEN", "E-5 #5 连续失败 2 次自动熔断 OPEN")
	# Helium 盲审修复回归：脏 listeners 篡改后 publish 净化不崩、dirty owner cleanup 兜底删除 meta。
	var dirty_locker := locker.duplicate(true)
	dirty_locker["listeners"] = {"bad_mod": {"target_id": "not_int", "method": 123}}
	Engine.set_meta(&"gensokyo_director_v1", dirty_locker)
	var pub_ok: Dictionary = gd.PublicLocker.publish(gd.get_instance_id(), gd.DIRECTOR_VERSION, gd._build_locker_snapshot(), {}, 99)
	check(bool(pub_ok.get("ok", false)) == true, "E-5 #6 脏 listeners 被白名单净化后 publish 成功")
	var dirty_owner := (Engine.get_meta(&"gensokyo_director_v1") as Dictionary).duplicate(true)
	dirty_owner["owner_instance_id"] = "corrupt"
	Engine.set_meta(&"gensokyo_director_v1", dirty_owner)
	check(gd.PublicLocker.cleanup(gd.get_instance_id()) == true and not Engine.has_meta(&"gensokyo_director_v1"),
		"E-5 #6 owner_instance_id 类型损坏时 cleanup 兜底删 meta")
	# 恢复一次合法 meta 以继续测试正常 _exit_tree 清理。
	gd.PublicLocker.publish(gd.get_instance_id(), gd.DIRECTOR_VERSION, gd._build_locker_snapshot(), {}, 100)
	# Helium 盲审修复回归：仅含 due_day 缺 expires_day 的外部信箱条目放行并保留 due_day。
	var ext_path: String = gd._store._file(Store.EXTERNAL_HOOKS)
	DirAccess.make_dir_recursive_absolute(ext_path.get_base_dir())
	var f := FileAccess.open(ext_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"schema_version": 1, "hooks": [
			{"hook_id": "due_only", "char_id": "char_a", "type": "untracked_promise", "summary": "仅 due_day", "source_day": DAY, "due_day": DAY}
		]}))
		f.close()
	var parsed_ext: Array = gd._store.external_hooks()
	check(parsed_ext.size() == 1 and int(parsed_ext[0].get("due_day", -1)) == DAY and int(parsed_ext[0].get("expires_day", -1)) == DAY,
		"E-5 #4 仅含 due_day 的外部信箱条目放行并透传")
	# Helium 盲审修复回归：track_b_miss 同分钟跨地点 SL 精确裁剪。
	var mb: Dictionary = gd._store.slot(PRES)
	mb["track_b_miss"] = {"streak": 3, "stamp": Rules._miss_stamp({"total": DAY * 1440 + 480, "hist": 1, "location": "human_village"})}
	gd._store.trim(mb, DAY * 1440 + 480, 1, "hakurei_shrine")
	check(Store.track_b_miss_streak(mb) == 0, "E-5 PT-202 track_b_miss 同分钟跨地点 SL 精确清零")
	# Helium 盲审修复回归：多人 Saga record() 全员落盘且含 group_id。
	var g_pick := {"cid": "char_a", "card": {"id": "duo_rec"}, "budget": 3, "group_id": "saga_test",
		"group_members": [{"cid": "char_a", "sources": {"sm": "sa"}}, {"cid": "char_c", "sources": {"sm": "sc"}}]}
	mb.visitors["char_a"] = "sa"
	mb.visitors["char_c"] = "sc"
	var rec_ok: bool = gd._store.record(mb, {"total": DAY * 1440 + 500, "hist": 2, "day": DAY, "location": "hakurei_shrine"}, g_pick, 0, {"sm": "sa"})
	var found_c := false
	for r: Dictionary in mb.records:
		if str(r.get("cid", "")) == "char_c" and str(r.get("group_id", "")) == "saga_test":
			found_c = true
	check(rec_ok and found_c, "E-5 #2 record() 落盘 group_id 与次成员 char_c")
	# 盲审回归 P1-1：双人事件 day_total 与张力仅计 1 次（不双倍计费）。
	var duo_b := bucket()
	duo_b.visitors["char_a"] = "sa"
	duo_b.visitors["char_c"] = "sc"
	gd._store.record(duo_b, {"total": DAY * 1440 + 500, "hist": 2, "day": DAY, "location": "hakurei_shrine"}, g_pick, 0, {"sm": "sa"})
	check(Store.day_total(duo_b, DAY) == 1 and absf(float(duo_b.get("tension", 0.0)) - 1.0) < 1e-4,
		"E-5 #2 双人事件 day_total==1 且张力仅叠 1 倍（day_total=%d tension=%.2f）" % [Store.day_total(duo_b, DAY), float(duo_b.get("tension", 0.0))])
	# 盲审回归 P1-5：全部目标已在 pre_existing 时 Saga 返回 ok=true 且 all_pre_existing=true。
	sm.scene_presence_overrides = {"char_a": {"node": "hakurei_shrine", "source": "native"}, "char_c": {"node": "hakurei_shrine", "source": "native"}}
	gs.scene_presence_overrides = sm.scene_presence_overrides
	var targets_pre: Array[String] = ["char_a", "char_c"]
	var pre_res: Dictionary = gd._run_multi_arrival_saga(sm, targets_pre, s, 60, "duo_pre", diags)
	check(bool(pre_res.get("ok", false)) == true and bool(pre_res.get("all_pre_existing", false)) == true,
		"E-5 #2 全员已在 pre_existing 时返回 ok=true, all_pre_existing=true")
	# 盲审回归 P0：all_pre_existing 清空 pick["cid"] 后 record()→flush()→load_state() 不得坏档清盘。
	var pre_st := Store.new()
	seq += 1
	pre_st.directory = suite_dir.path_join("preexist_rt_%d" % seq)
	pre_st.options = base_opts()
	var pre_b: Dictionary = pre_st.slot(PRES)
	var pre_pick := {"cid": "", "card": {"id": "duo_pre_rt"}, "budget": 3, "group_id": str(pre_res.get("group_id", "saga_pre"))}
	var pre_rec_ok: bool = pre_st.record(pre_b, {"total": DAY * 1440 + 510, "hist": 3, "day": DAY, "location": "hakurei_shrine"}, pre_pick, 0, {})
	var pre_st2 := Store.new()
	pre_st2.directory = pre_st.directory
	pre_st2.options = base_opts()
	check(pre_rec_ok and pre_st2.load_state() and pre_st2.worlds.has(PRES) and (pre_st2.worlds[PRES].records as Array).size() == 1,
		"E-5 P0 all_pre_existing 清空 pick.cid 后 record→flush→load_state 完整读回无清盘")
	# 盲审回归 P1-7：_expired_hooks 原生轨尊重 consumed_hooks（用 memory_hook_id 去重）。
	var due_msg := "约定明天(第%d天)找灵梦喝茶" % DAY
	var due_norm: Dictionary = Rules.normalize_promise_text(due_msg)
	var mem_id: String = Rules.memory_hook_id(str(due_norm.text), CID)
	gd._store.worlds[PRES]["consumed_hooks"] = {mem_id: {"total_mins": DAY * 1440, "hist_len": 1}}
	var exp_dedup: Array = gd._expired_hooks(snap("hakurei_shrine", {CID: person("灵梦", "hakurei_shrine")}, DAY + 1, 480, 1), [], {CID: person("灵梦", "hakurei_shrine")}, {"memory_hooks": [due_msg]})
	check(exp_dedup.is_empty(), "E-5 #4 原生过期约定按 memory_hook_id 命中使用 consumed_hooks 去重")
	tree.root.remove_child(gd)
	check(not Engine.has_meta(&"gensokyo_director_v1"), "E-5 #6 _exit_tree 自动清理公共寄存柜")
	gd.free()
	tree.root.remove_child(sm)
	sm.free()
	tree.root.remove_child(gs)
	gs.free()
	scene(failures == before, "E-5", "#2 多人 Saga 与 #6/#5 集成", "部分失败撤回 + 原住民保护 + 寄存柜 + 写回熔断", "checks=%d" % checks)
	group("E-5 #2 多人 Saga 与 #6/#5 集成")

# ---------------------------------------------------------------------------
# E-6：max_arrival_retries=0 时多人 Saga 失败单人兜底 & 兜底封顶 1 次
# ---------------------------------------------------------------------------
class FallbackGS extends Node:
	var scene_presence_overrides: Dictionary = {}
	var active_portraits: Dictionary = {}
	var char_temp_moods: Dictionary = {}
	var met_characters: Array = ["char_a", "char_b", "char_c", "char_d"]
	var first_met_day: Dictionary = {}
	var affection: Dictionary = {}
	var char_episodic_memos: Dictionary = {}
	var char_deep_events: Dictionary = {}
	var memory_hooks: Array = []
	var current_node: String = "hakurei_shrine"
	var current_sub_spot: String = ""
	var day: int = DAY
	var time_mins: int = 480
	var SEASONS: Array = ["spring", "summer", "autumn", "winter"]
	func set_temp_mood(cid: String, mood: String) -> bool:
		char_temp_moods[cid] = mood
		return true

func _write_json_file(path: String, doc: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(doc, "\t"))
		f.close()

func _setup_fallback_case(tag: String, max_retries: int, reject_cids: Array[String], cards: Array, hook_cids: Array[String]) -> Dictionary:
	Rules.clear_arrival_reject_cache()
	var tree := Engine.get_main_loop() as SceneTree
	var gd = make_director(tag)
	var opts := base_opts("medium")
	opts["max_arrival_retries"] = max_retries
	opts["debug_force_next"] = false
	opts["debug_card_id"] = ""
	gd._store.options = opts
	gd._store.builtin_packs_dir = gd._store.directory.path_join("no_packs")
	var ev_doc := Content.sample_events()
	ev_doc["cards"] = cards
	_write_json_file(gd._store._file(Content.EVENTS), ev_doc)
	_write_json_file(gd._store._file(Content.CHARACTERS), Content.sample_characters())
	var hooks: Array = []
	for i: int in hook_cids.size():
		var hcid: String = hook_cids[i]
		hooks.append({
			"hook_id": "fb_hook_%d_%s" % [i, hcid],
			"char_id": hcid,
			"type": "untracked_promise",
			"summary": "兜底回归约定_%s" % hcid,
			"source_day": DAY - 2,
			"due_day": DAY - 1,
		})
	_write_json_file(gd._store._file(Store.EXTERNAL_HOOKS), {"schema_version": 1, "hooks": hooks})
	var db := MockDB.new()
	db.name = "CardDB"
	db.characters = {
		"char_a": {"name": "甲", "bind_node": "hakurei_shrine"},
		"char_b": {"name": "乙", "bind_node": "hakurei_shrine"},
		"char_c": {"name": "丙", "bind_node": "hakurei_shrine"},
		"char_d": {"name": "丁", "bind_node": "hakurei_shrine"},
	}
	var sm := MockSM.new()
	sm.name = "ScheduleManager"
	sm.reject_cids = reject_cids.duplicate()
	var gs := FallbackGS.new()
	gs.name = "GameState"
	gs.scene_presence_overrides = sm.scene_presence_overrides
	tree.root.add_child(db)
	tree.root.add_child(sm)
	tree.root.add_child(gs)
	tree.root.add_child(gd)
	gd._world_key = PRES
	gd._bound_tables = gd._presence_tables()
	return {"tree": tree, "gd": gd, "db": db, "sm": sm, "gs": gs}

func _teardown_fallback_case(ctx: Dictionary) -> void:
	var tree: SceneTree = ctx["tree"]
	for key: String in ["gd", "gs", "sm", "db"]:
		var node: Node = ctx[key]
		tree.root.remove_child(node)
		node.free()
	Rules.clear_arrival_reject_cache()

func e6_arrival_retries_fallback() -> void:
	var before := failures
	# Case 1：max_arrival_retries=0 时，多人卡 duo_fail（char_a 成功、char_b 拒收撤回）仍须兜底重抽 1 次单人卡 char_c。
	var cards_ok: Array = [
		{"id": "duo_fail", "title": "双人失败卡", "type": "visitor_arrival", "enabled": true, "appointment": false,
			"base_weight": 1000000.0, "salience": 10, "base_turns": 3, "cooldown_mins": 0,
			"director_note": "双人失败触发兜底。", "arrival_chars": ["char_a", "char_b"],
			"when": {"ids": ["char_a"], "has_promise": true}},
		{"id": "solo_ok", "title": "单人兜底卡", "type": "visitor_arrival", "enabled": true, "appointment": false,
			"base_weight": 0.001, "salience": 10, "base_turns": 3, "cooldown_mins": 0,
			"director_note": "单人兜底成功。",
			"when": {"ids": ["char_c"], "has_promise": true}},
	]
	var c1 := _setup_fallback_case("e6_zero", 0, ["char_b"], cards_ok, ["char_a", "char_c"])
	var gd1 = c1["gd"]
	var sm1: MockSM = c1["sm"]
	var s1 := snap("hakurei_shrine", {}, DAY, 480, 1)
	for k: String in ["people", "hooks", "roaming_here", "roaming_elsewhere", "resting_elsewhere"]:
		s1.erase(k)
	var trace1 := {}
	var r1: String = gd1._try_event(s1, [], trace1)
	check(r1 == "" and str(trace1.get("layer", "")) == "reactive",
		"E-6 max_arrival_retries=0 多人 Saga 失败后成功走单人兜底（ret=%s layer=%s）" % [r1, str(trace1.get("layer", ""))])
	check(sm1.scene_presence_overrides.has("char_c") and gd1._director_visitors.has("char_c"),
		"E-6 max_arrival_retries=0 兜底单人卡 char_c 成功到场")
	check(not sm1.scene_presence_overrides.has("char_a") and not sm1.scene_presence_overrides.has("char_b"),
		"E-6 max_arrival_retries=0 失败多人卡 char_a/char_b 已撤回不在场")
	_teardown_fallback_case(c1)
	# Case 2：max_arrival_retries=3 时，多人失败后单人兜底也失败，必须立即收手，不得继续重抽第 2 张单人卡 char_d。
	var cards_cap: Array = [
		{"id": "duo_fail", "title": "双人失败卡", "type": "visitor_arrival", "enabled": true, "appointment": false,
			"base_weight": 1000000.0, "salience": 10, "base_turns": 3, "cooldown_mins": 0,
			"director_note": "双人失败触发兜底。", "arrival_chars": ["char_a", "char_b"],
			"when": {"ids": ["char_a"], "has_promise": true}},
		{"id": "solo_fail", "title": "单人失败卡", "type": "visitor_arrival", "enabled": true, "appointment": false,
			"base_weight": 1.0, "salience": 10, "base_turns": 3, "cooldown_mins": 0,
			"director_note": "单人兜底失败。",
			"when": {"ids": ["char_c"], "has_promise": true}},
		{"id": "solo_d", "title": "超限单人卡", "type": "visitor_arrival", "enabled": true, "appointment": false,
			"base_weight": 0.000001, "salience": 10, "base_turns": 3, "cooldown_mins": 0,
			"director_note": "不得重试到此卡。",
			"when": {"ids": ["char_d"], "has_promise": true}},
	]
	var c2 := _setup_fallback_case("e6_cap", 3, ["char_b", "char_c"], cards_cap, ["char_a", "char_c", "char_d"])
	var gd2 = c2["gd"]
	var sm2: MockSM = c2["sm"]
	var s2 := snap("hakurei_shrine", {}, DAY, 480, 1)
	for k: String in ["people", "hooks", "roaming_here", "roaming_elsewhere", "resting_elsewhere"]:
		s2.erase(k)
	var trace2 := {}
	var r2: String = gd2._try_event(s2, [], trace2)
	check(r2 == "arrival_unconfirmed",
		"E-6 max_arrival_retries=3 多人失败后单人兜底再败即退出（ret=%s）" % r2)
	check(not sm2.scene_presence_overrides.has("char_d") and not gd2._director_visitors.has("char_d"),
		"E-6 saga_fallback_used 锁死最多 1 次，未重试到 char_d")
	check(not sm2.scene_presence_overrides.has("char_a") and not sm2.scene_presence_overrides.has("char_b") and not sm2.scene_presence_overrides.has("char_c"),
		"E-6 全部失败角色均不在场且未误写账本")
	check(sm2.calls.size() == 3,
		"E-6 实际仅调用 3 次 try_sync（char_a, char_b, char_c；实测 %d）" % sm2.calls.size())
	_teardown_fallback_case(c2)
	scene(failures == before, "E-6", "max_arrival_retries=0 多人兜底与 1 次封顶", "retries=0 兜底 char_c + retries=3 禁超抽 char_d", "checks=%d" % checks)
	group("E-6 max_arrival_retries 多人兜底与封顶")

func run() -> void:
	suite_dir = "user://wave2ab_engine_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	e1()
	e2()
	e3()
	e1b_roundtrip()
	e2b_adopt_location()
	e2c_observe_swap()
	e2d_ledger_location_trim()
	e5_promise()
	e7_void_tension()
	e4_stay_grace()
	e5_saga_and_integration()
	e6_arrival_retries_fallback()
	print("v1.5 Wave2AB engine_flow: %d groups, %d checks, %d failures, scenes %d pass / %d fail" % [groups, checks, failures, scenes_pass, scenes_fail])
	quit(0 if failures == 0 else 1)