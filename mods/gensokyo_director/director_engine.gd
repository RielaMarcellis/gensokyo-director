extends RefCounted

const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const Types = preload("res://mods/gensokyo_director/director_types.gd")
const Rhythm = preload("res://mods/gensokyo_director/director_rhythm.gd")
const Admission = preload("res://mods/gensokyo_director/director_admission.gd")
const Governor = preload("res://mods/gensokyo_director/external_hook_governor.gd")
const VERSION := "1.7.0"
## 节奏/权重/提示参数唯一真源在 director_defaults.gd；这里只保留只读引用，严禁再写死副本。
## [退场后有效空闲回合, 每日上限]。空闲回合计数规则见 idle_next()。
## 真实五元组单一真源在 Defaults.PACE；此处不再保留空的兼容桩，避免调用方拿到空字典抛运行期索引错误。
## v1.2 UX：频率档位的外门系数（乘在 P_roll 上后钳到 1）。未知档位或旧调用方不传频率时按 1.0。
## medium = 1.0 是校准锚点（v1.1 的五场景单抽率、medium 日均 / 首次 / 二次回合全部按它标定，不动）；
## high 1.25：「理想化校准 high 日均 ≤ 2.95、退场→下一位 6~8 回合」两条既有硬指标下留 0.02 余量的取值（1.35 时日均 2.955 越线）。
## 注意：本字面量须保持 JSON 兼容，便于历史核对脚本解析比对。
const GATE_MULT := { "low": 0.85, "medium": 1.0, "high": 1.25 }
## 跨天重置后的空闲回合初值：中频(5)/高频(3)醒来即解封，低频(8)保留 3 回合早上缓冲避免唯一 1 次全挤在清晨。
const DELTA := 10.0
const STREAK_DECAY := 0.65
const ROAM_MULT := 2.0
## v1.4-r3：空摘要钩子命中含 {hook_summary} 占位符卡面时的中文泛指，避免替换为空串留下残句。
const HOOK_SUMMARY_FALLBACK := "此前之事"
## 固定底噪空签权重（拟合定稿值，允许区间 24 ~ 60；events.pool.w_floor 可覆写）。
const EARLY_KNOWN_THRESHOLD := 12.0
const EARLY_STRANGER_BONUS := 1.2
const SCENES := {
	"public": {
		"quiet": 1.0,
		"owner": 1.0,
		"lover": 1.0,
		"circle": 1.0,
		"known": 1.0,
		"stranger": 1.0,
		"offstage": 1.0,
	},
	"other_private": {
		"quiet": 0.5,
		"owner": 3.0,
		"lover": 1.5,
		"circle": 1.0,
		"known": 0.05,
		"stranger": 0.05,
		"offstage": 0.5,
	},
	"home_bedroom": {
		"quiet": 0.5,
		"owner": 0.4,
		"lover": 1.5,
		"circle": 0.4,
		"known": 0.4,
		"stranger": 0.05,
		"offstage": 0.5,
	},
	"public_bath": {
		"quiet": 0.6,
		"owner": 0.8,
		"lover": 1.0,
		"circle": 0.8,
		"known": 0.8,
		"stranger": 0.3,
		"offstage": 0.6,
	},
	"private_bath": {
		"quiet": 0.3,
		"owner": 0.4,
		"lover": 1.5,
		"circle": 0.4,
		"known": 0.4,
		"stranger": 0.02,
		"offstage": 0.3,
	},
}


static func seed_for(s: Dictionary) -> int:
	return hash("%s|%d|%d|%d" % [s.key, s.day, s.mins, s.hist])

# ---------------------------------------------------------------------------
# 全局节奏：退场后有效空闲回合计数（替代 v1.0 的分钟冷却）
# ---------------------------------------------------------------------------


static func scene_relation_mult(scene: String, relation: String, affection: float, options: Dictionary = {}) -> float:
	if scene == "other_private":
		return Rhythm.private_owner_mult(relation, affection, options, Defaults.rhythm_context())
	var mults: Dictionary = SCENES.get(scene, SCENES.public)
	return float(mults.get(relation, 1.0))

# ---------------------------------------------------------------------------
# v1.0 已验证内核（未改动）
# ---------------------------------------------------------------------------


static func familiarity(count: int, half: float = 5.0) -> float:
	return float(count) / (count + half) if count > 0 and half > 0.0 else 0.0


static func tone(known: bool, affection: float, memos: int, deep: int) -> String:
	if not known:
		return "生面孔"
	return "一面之缘" if affection == 0.0 and memos == 0 and deep == 0 else "熟人"


static func stay_budget(base_value: float, trait_mult: float, relation: String) -> float:
	var mult := 1.3 if relation == "熟人" else 0.7 if relation == "生面孔" else 1.0
	return clampf(base_value * trait_mult * mult, Defaults.STAY_BUDGET["min"], Defaults.STAY_BUDGET["max"])


static func leave_probability(turns: int, budget: float) -> float:
	if turns <= 2:
		return 0.0
	return 1.0 if budget <= 2.0 else clampf((turns - 2.0) / (budget - 2.0), 0.0, 1.0)


static func should_leave(s: Dictionary, cid: String, turns: int, budget: float) -> bool:
	var p := leave_probability(turns, budget)
	if p <= 0.0 or p >= 1.0:
		return p >= 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(s)
	# 独立子流：角色遍历次序不消耗其他人的签，也不影响事件抽签。
	rng.state = rng.state ^ hash("farewell|" + cid)
	return rng.randf() < p


static func modified_weight(base_value: float, modifiers: Array, tags: Array, exempt_penalty_tags: Array = []) -> float:
	var w := base_value
	for m: Dictionary in modifiers:
		var tag_v: Variant = m.get("if_tag")
		if tag_v is String:
			var tag: String = tag_v
			if not tag.is_empty() and tag not in tags:
				continue
			if not tag.is_empty() and tag in exempt_penalty_tags:
				var op := _s(m.get("op"))
				var val := float(m.val) if _num(m.get("val")) else 0.0
				if (op == "add" and val < 0.0) or (op != "add" and val < 1.0):
					continue
		if m.op == "add":
			w += m.val
		elif m.val == 0:
			return 0.0
		else:
			w *= m.val
	return clampf(w, 0.0, 1000.0)


static func recovery(now: int, until: int) -> float:
	if until < 0:
		return 1.0
	return 0.0 if now < until else 1.0 - 0.75 * exp(-(now - until) / 180.0)

# ---------------------------------------------------------------------------
# v1.1 快照读取小工具（全部容错：缺键/类型不符一律按保守默认值处理，绝不报错）
# ---------------------------------------------------------------------------


static func scene_of(s: Dictionary) -> String:
	var scene := _s(s.get("scene_type")).strip_edges().to_lower()
	return scene if SCENES.has(scene) else "public"


## 只在 public 场景返回正值；熟人数只数 enabled 且 known 的角色。
static func early_bonus(people: Dictionary, scene: String) -> float:
	if scene != "public":
		return 0.0
	var n := 0
	for key: Variant in people:
		var p := _dict(people[key])
		if p.get("known", false) == true and p.get("enabled", true) == true:
			n += 1
	return EARLY_STRANGER_BONUS * clampf(1.0 - float(n) / EARLY_KNOWN_THRESHOLD, 0.0, 1.0)


static func gate_mult(frequency: String) -> float:
	var v: Variant = GATE_MULT.get(frequency, 1.0)
	return maxf(float(v), 0.0) if _num(v) else 1.0


static func roll_chance(idle_share: float, quiet: float, gate: float = 1.0) -> float:
	return clampf((1.0 - clampf(idle_share, 0.0, 1.0)) * clampf(quiet, 0.0, 1.0) * maxf(gate, 0.0), 0.0, 1.0)


static func floor_weight(options: Dictionary) -> float:
	var v: Variant = options.get("w_floor", Defaults.W_FLOOR)
	return clampf(float(v), 0.0, 1000.0) if _num(v) else Defaults.W_FLOOR


## 洗浴同性过滤生效时返回允许的性别集合；不生效（非洗浴 / 场上只有主角）返回空数组。
static func owner_circle(s: Dictionary, scene: String) -> Dictionary:
	var out := {}
	if scene != "other_private":
		return out
	var owner := _s(s.get("room_owner_id"))
	if owner.is_empty():
		return out
	var people: Dictionary = _dict(s.get("people"))
	var op := _dict(people.get(owner))
	for key: Variant in people:
		var pid := _s(key)
		if pid.is_empty() or pid == owner:
			continue
		var p := _dict(people[key])
		if owner in _list(p.get("close_to")) and pid in _list(op.get("close_to")):
			out[pid] = true
	return out


## 关系档位优先级：owner > lover > circle > known / stranger；offstage 单列。
static func relation_of(cid: String, p: Dictionary, owner: String, circle: Dictionary) -> String:
	if cid.is_empty():
		return "offstage"
	if not owner.is_empty() and cid == owner:
		return "owner"
	if p.get("is_lover", false) == true:
		return "lover"
	if circle.has(cid):
		return "circle"
	return "known" if p.get("known", false) == true else "stranger"


## 供 world.gd 使用的可选纯函数：从 ScheduleManager.daily_roam_plan 提取「此刻顺路到当前节点」的角色。
## 只读每条记录的 node / start / end（读档 float 兼容转 int；start 含、end 不含），忽略其余键。
## 兼容两种形状：{cid: 记录 或 [记录...]}；[ {cid|char_id|id: ..., node, start, end}, ... ]。
static func roaming_here(plan: Variant, node: String, mins: int) -> Dictionary:
	var out := {}
	if node.is_empty():
		return out
	var pairs: Array = []
	if plan is Dictionary:
		var d: Dictionary = plan
		for key: Variant in d:
			var raw: Variant = d[key]
			if raw is Array:
				for r: Variant in raw:
					pairs.append([_s(key), r])
			else:
				pairs.append([_s(key), raw])
	elif plan is Array:
		for r: Variant in plan:
			var rd := _dict(r)
			pairs.append([_s(rd.get("cid", rd.get("char_id", rd.get("id")))), r])
	for pair: Array in pairs:
		var pid: String = pair[0]
		var rec := _dict(pair[1])
		if pid.is_empty() or _s(rec.get("node")) != node:
			continue
		var st: Variant = rec.get("start")
		var en: Variant = rec.get("end")
		if _num(st) and _num(en) and int(st) <= mins and mins < int(en):
			out[pid] = true
	return out

# ---------------------------------------------------------------------------
# 抽签池
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# v1.4 三层漏斗：Hook Bus / 双档同框 / reactive / signature / ambient 判定
# ---------------------------------------------------------------------------


static func _stamp_future(stamp: Dictionary, total: int, hist: int) -> bool:
	var tm: int = int(stamp.get("total_mins", 0))
	return tm > total or (tm == total and int(stamp.get("hist_len", 0)) > hist)


static func hook_owner(text: String, people: Dictionary) -> String:
	var owner := ""
	for split_mark: String in ["。", "！", "？", "；", ".", "!", "?", ";"]:
		text = text.replace(split_mark, "\n")
	for sentence: String in text.split("\n", false):
		var hit := ""
		for key: Variant in people:
			var cid := _s(key)
			if cid.is_empty() or not Admission._person_matches(sentence, cid, _dict(people[key])):
				continue
			if not hit.is_empty():
				hit = ""
				break
			hit = cid
		if not hit.is_empty():
			if not owner.is_empty() and owner != hit:
				return ""
			owner = hit
	return owner


static func _hook_matches(card: Dictionary, hook: Dictionary, p: Dictionary) -> bool:
	var cond: Dictionary = _dict(card.get("when"))
	if cond.has("hook_types"):
		var types: Array = _list(hook.get("types"))
		var ok := false
		for t: Variant in _list(cond.get("hook_types")):
			if t in types:
				ok = true
				break
		if not ok:
			return false
	if cond.has("has_promise"):
		var want: bool = cond.has_promise == true
		if bool(hook.get("is_promise", false)) != want:
			return false
	var av: Variant = p.get("affection", 0.0)
	var aff: float = float(av) if _num(av) else 0.0
	if cond.has("max_affection") and aff > float(cond.max_affection):
		return false
	if cond.has("min_affection") and aff < float(cond.min_affection):
		return false
	return true


static func _last_record_location(b: Dictionary) -> String:
	var records: Array = _list(b.get("records"))
	if records.is_empty():
		return ""
	return _s(_dict(records.back()).get("location"))


static func _rec_day(r: Dictionary) -> int:
	return int(r.day) if _num(r.get("day")) else (floori(float(r.total_mins) / 1440.0) if _num(r.get("total_mins")) else -1)


static func _signature_daily_used(b: Dictionary, card_id: String, day: int) -> bool:
	for rv: Variant in _list(b.get("records")):
		var r := _dict(rv)
		if _s(r.get("card")) == card_id and _rec_day(r) == day:
			return true
	return false


static func _weighted_pick(rows: Array, s: Dictionary, stream: String) -> Dictionary:
	if rows.is_empty():
		return {}
	var sorted: Array = rows.duplicate()
	sorted.sort_custom(func(a: Dictionary, x: Dictionary) -> bool:
		var ka: String = _s(_dict(a.get("card")).get("id")) + "|" + _s(a.get("cid")) + "|" + _s(a.get("hook_id"))
		var kx: String = _s(_dict(x.get("card")).get("id")) + "|" + _s(x.get("cid")) + "|" + _s(x.get("hook_id"))
		return ka < kx)
	var largest := 0.0
	for r: Dictionary in sorted:
		largest = maxf(largest, maxf(float(r.get("weight", 0.0)), 0.0))
	if largest <= 0.0:
		return {}
	var weights := PackedFloat32Array()
	for r: Dictionary in sorted:
		weights.append(maxf(float(r.get("weight", 0.0)), 0.0) / largest)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(s)
	rng.state = rng.state ^ hash(stream)
	var idx := rng.rand_weighted(weights)
	if idx < 0 or idx >= sorted.size():
		idx = 0
	return sorted[idx]


static func _inject_hook(row: Dictionary, summary: String, options: Dictionary = {}) -> Dictionary:
	var out: Dictionary = row.duplicate()
	var card: Dictionary = _dict(row.get("card")).duplicate(true)
	var note: String = _s(card.get("director_note"))
	var limits := _dict(options.get("prompt_limits"))
	var hook_max: int = int(limits.get("hook_max", Defaults.PROMPT_LIMITS.hook_max)) if _num(limits.get("hook_max", Defaults.PROMPT_LIMITS.hook_max)) else Defaults.PROMPT_LIMITS.hook_max
	var label: String = _s(limits.get("hook_label"))
	var clean: String = Defaults.smart_truncate(_s(summary).replace("{", "").replace("}", ""), hook_max)
	# v1.4-r3：摘要为空时整行省略；显式占位符原位替换（空摘要用中文泛指兜底，不留残句），否则追加一句自然提示（不再输出元词汇前缀）。
	if note.contains("{hook_summary}"):
		note = note.replace("{hook_summary}", clean if not clean.is_empty() else HOOK_SUMMARY_FALLBACK)
	elif not clean.is_empty():
		var line: String = label + clean
		var last_ch: String = line.right(1)
		if last_ch not in ["。", "！", "？", "!", "?", "…", "."]:
			line += "。"
		if not note.is_empty() and not note.ends_with("\n"):
			note += "\n"
		note += line
	card["director_note"] = note
	out["card"] = card
	out["hook_summary"] = summary
	return out


static func _count_skip(skipped_out: Variant, why: String) -> void:
	if skipped_out is Dictionary:
		_skip(skipped_out as Dictionary, why)


static func _encounter_of(card: Dictionary) -> String:
	var encounter := _s(card.get("encounter"))
	return encounter if encounter in Defaults.vocab_list("encounters") else "purposeful"


static func _check_encounter_access(
	cid: String,
	presence: String,
	encounter: String,
	outdoor_only: bool,
	indoor_state: String,
	node_access: String,
	scene_type: String,
	known: bool,
) -> String:
	if outdoor_only and indoor_state != "outdoor":
		return "outdoor_only"
	if encounter == "casual":
		if indoor_state != "outdoor" and not Defaults.allows_casual_indoor(scene_type, known):
			return "casual_indoor"
		if not cid.is_empty() and presence != "local" and node_access != "open":
			return "casual_secluded"
		if presence == "inaccessible":
			return "inaccessible"
	elif presence == "inaccessible" and encounter != "special":
		return "inaccessible"
	return ""


static func _evaluate_encounter_and_weight(
	s: Dictionary,
	b: Dictionary,
	card: Dictionary,
	cid: String,
	p: Dictionary,
	env: Dictionary,
) -> Dictionary:
	var presence: String = env.presence
	var immersive: bool = env.immersive
	var node: Dictionary = env.node
	var node_access: String = env.node_access
	var immersion: Dictionary = env.immersion
	var remote: Dictionary = env.remote
	var encounter: String = env.encounter
	var scene: String = env.scene
	var raw_scene_type: String = _s(s.get("scene_type")).strip_edges().to_lower()
	var met: bool = p.get("known", false) == true
	if immersive:
		var access_why := _check_encounter_access(
			cid,
			presence,
			encounter,
			bool(env.outdoor_only),
			str(env.indoor_state),
			node_access,
			raw_scene_type,
			met,
		)
		if not access_why.is_empty():
			return { "skip": access_why }
	var traveler_mult := 1.0
	if immersive and encounter == "purposeful" and presence == "traveler" and node_access == "secluded":
		var lore: Variant = _dict(remote.get("lore_mobility_floor")).get(cid, 0)
		if p.get("known", false) != true and not (_num(lore) and float(lore) >= 1.0):
			return { "skip": "secluded_unknown" }
		var mv: Variant = immersion.get("secluded_traveler_mult", 0.25)
		traveler_mult = clampf(float(mv), 0.0, 1.0) if _num(mv) else 0.25
	var tier := Admission.char_tier_of(p, s)
	var night := Admission.night_blocked(s, p, tier)
	var far := remote_info(cid, p, remote)
	if immersive and presence == "local":
		far = { "remote": false, "mult": 1.0, "cluster": "" }
	if far.remote and s.total < int(env.remote_until):
		return { "skip": "remote_cooldown" }
	var pool_options: Dictionary = env.pool_options
	var bypass_affection: bool = env.bypass_affection
	var memos_n := int(p.get("memos", 0)) if _num(p.get("memos", 0)) else 0
	var deep_n := int(p.get("deep", 0)) if _num(p.get("deep", 0)) else 0
	var half: float = float(pool_options.familiarity_half) if _num(pool_options.get("familiarity_half")) else 5.0
	var ff := familiarity(memos_n, half)
	var a: float = float(p.get("affection", 0.0)) if _num(p.get("affection", 0.0)) else 0.0
	var group := "offstage" if cid.is_empty() else "known" if met else "stranger"
	var relation := tone(met, a, memos_n, deep_n)
	var k: int = _list(b.get("recent_cast")).count(cid)
	var recover := recovery(s.total, int(_dict(b.get("char_until")).get(cid, -1)))
	var decay := recover * pow(STREAK_DECAY, k)
	var w: float = float(env.base_w)
	if not cid.is_empty():
		var game_options := _dict(env.get("game_options"))
		var bias: Variant = game_options.get("familiarity_bias", pool_options.get("familiarity_bias"))
		var base_floor := _f(pool_options.get("familiarity_floor"), Defaults.FAMILIARITY_BASE_FLOOR)
		var params := Defaults.resolve_familiarity_params(bias, base_floor)
		w *= lerpf(float(params["f_eff"]), 1.0, ff)
		if not bypass_affection:
			w *= Defaults.affection_mult(a, float(params["slope"]))
	var hooks_score: int = 0 if bypass_affection else int(_dict(env.hooks).get(cid, 0))
	var in_char_exempt: bool = str(env.location) in _list(p.get("exempt_nodes"))
	var exempt_tags: Array = []
	if immersive and (presence == "local" or in_char_exempt):
		var raw_exempt: Variant = immersion.get("local_exempt_penalty_tags", ["宅居"])
		exempt_tags = _list(raw_exempt) if raw_exempt is Array and not (raw_exempt as Array).is_empty() else ["宅居"]
	w = modified_weight(w + hooks_score, _list(card.get("weight_modifiers")), _list(p.get("tags")), exempt_tags) * decay
	var roaming: bool = not cid.is_empty() and _dict(env.roam).get(cid, false) == true
	if roaming:
		w *= ROAM_MULT
	var lm_v: Variant = node.get("local_mult", immersion.get("secluded_local_mult", 2.3))
	var local_mult := 1.0
	if immersive and node_access == "secluded" and presence == "local" and _num(lm_v):
		local_mult = clampf(float(lm_v), 1.0, 5.0)
	w *= float(far.mult) * traveler_mult * local_mult
	var world: Dictionary = env.world
	var wm := world_mult(card, cid, world)
	w *= wm
	if not bypass_affection:
		w *= taste_suppress(card, a, world)
	if w <= 0.0:
		return { "skip": "zero_weight" }
	var rel := relation_of(cid, p, str(env.owner), env.circle)
	var scene_mult := scene_relation_mult(scene, rel, a, env.game_options)
	if env.apply_scene_mult:
		# SPEC §3.2.2：R_scene（含 v1.5 私宅三档关系倍率）必须乘入单卡权重 w_j。
		w *= scene_mult
		if w <= 0.0:
			return { "skip": "zero_weight" }
	var row_obj := Types.CandidateRow.new()
	row_obj.card = card
	row_obj.cid = cid
	row_obj.name = _s(p.get("name"))
	row_obj.group = group
	row_obj.tone = relation
	row_obj.negative = a < 0.0
	row_obj.f = ff
	row_obj.hooks = hooks_score
	row_obj.k = k
	row_obj.recovery = recover
	row_obj.decay = decay
	row_obj.roam = roaming
	row_obj.relation = rel
	row_obj.scene_mult = scene_mult
	row_obj.presence = presence
	row_obj.char_tier = tier
	row_obj.night_blocked = night
	row_obj.traveler_mult = traveler_mult
	row_obj.remote = far.remote
	row_obj.explore = float(far.mult)
	row_obj.cluster = str(far.cluster)
	row_obj.world_mult = wm
	row_obj.budget = stay_budget(card.base_turns, p.get("trait_mult", 1.0), relation)
	row_obj.weight = w
	if env.attach_co_present:
		var co: Dictionary = env.co
		row_obj.has_co_present = true
		row_obj.co_present = co.co_present
		row_obj.has_co_present_ids = true
		row_obj.co_present_ids = co.optional_present
		row_obj.has_solo = true
		row_obj.solo = not co.co_present
	var cd: int = int(env.cooldown_mins)
	if cd >= 0:
		row_obj.cooldown_mins = cd
	return { "row": row_obj.to_dict() }


static func _layer_row(s: Dictionary, b: Dictionary, card: Dictionary, cid: String, p: Dictionary, bus: Array,
		pool_options: Dictionary, base_w: float, bypass_affection: bool, cooldown_mins: int, bypass_grudge: bool = false,
		skipped_out: Variant = null, reactive: bool = false, game_options: Dictionary = {}) -> Dictionary:
	var why := Admission._blocked(s, b, card, cid, p, Admission.bath_genders(s), bus, bypass_grudge, reactive)
	if not why.is_empty():
		_count_skip(skipped_out, why)
		return {}
	var presence := Admission.presence_of(cid, p, s, bypass_grudge)
	if presence in ["unavailable", "scheduled_elsewhere"]:
		_count_skip(skipped_out, presence)
		return {}
	var scene := scene_of(s)
	var location := _s(s.get("location"))
	var node := Admission.node_profile(s, location)
	var env := {
		"presence": presence,
		"immersive": Admission.immersion_on(s),
		"node": node,
		"node_access": _s(node.get("access")),
		"immersion": _dict(s.get("immersion")),
		"remote": _dict(s.get("remote")),
		"remote_until": int(b.get("remote_until", -1)),
		"encounter": _encounter_of(card),
		"outdoor_only": _dict(card.get("when")).get("outdoor_only", false) == true,
		"indoor_state": _s(s.get("indoor_state")),
		"pool_options": pool_options,
		"base_w": base_w,
		"bypass_affection": bypass_affection,
		"hooks": {} if bypass_affection else Admission.hook_bonuses(s.get("hooks"), _dict(s.get("people"))),
		"location": location,
		"roam": _dict(s.get("roaming_here")),
		"world": _dict(s.get("world")),
		"scene": scene,
		"owner": _s(s.get("room_owner_id")) if scene == "other_private" else "",
		"circle": owner_circle(s, scene),
		"game_options": game_options,
		"apply_scene_mult": true,
		"attach_co_present": true,
		"co": Admission._co_present_info(s, card),
		"cooldown_mins": cooldown_mins,
	}
	var res := _evaluate_encounter_and_weight(s, b, card, cid, p, env)
	if res.has("skip"):
		_count_skip(skipped_out, str(res.skip))
		return {}
	return res.row


static func reactive_rows(
	s: Dictionary,
	b: Dictionary,
	events: Dictionary,
	options: Dictionary,
	bus: Array = [],
	skipped_out: Variant = null,
) -> Array:
	var day: int = int(s.get("day", 0)) if _num(s.get("day", 0)) else 0
	var hooks: Array = bus if not bus.is_empty() else Admission.hook_bus(s, b, options)
	if hooks.is_empty():
		return []
	var people: Dictionary = _dict(s.get("people"))
	var pool_options: Dictionary = _dict(events.get("pool"))
	var tb := Rhythm._track_b_cfg(options, Defaults.rhythm_context())
	var rows: Array = []
	for cv: Variant in _list(events.get("cards")):
		var card := _dict(cv)
		var cond: Dictionary = _dict(card.get("when"))
		if not (cond.has("hook_types") or cond.has("has_promise")):
			continue
		var ids: Array = _list(cond.get("ids"))
		var offstage: bool = _s(card.get("type")) == "offstage"
		var card_sig: bool = _s(card.get("track")) == "signature"
		var base_w := 0.0
		var cd := 0
		if card_sig:
			var rarity := _s(card.get("rarity_tier"))
			var rw: Variant = _dict(tb.get("rarity_weights")).get(rarity, 0.0)
			base_w = float(rw) if _num(rw) else 0.0
			var cadence := _s(card.get("cadence_tier"))
			var cc: Variant = _dict(tb.get("cadence_cooldown_mins")).get(cadence, 0)
			cd = int(cc) if _num(cc) else 0
		else:
			base_w = float(card.get("base_weight", 0.0)) if _num(card.get("base_weight", 0.0)) else 0.0
			cd = int(card.get("cooldown_mins", 0)) if _num(card.get("cooldown_mins", 0)) else 0
		if base_w <= 0.0:
			_count_skip(skipped_out, "zero_base_weight")
			continue
		for hv: Variant in hooks:
			var hook := _dict(hv)
			var hcid := _s(hook.get("char_id"))
			if not ids.is_empty() and hcid not in ids:
				_count_skip(skipped_out, "card_ids")
				continue
			if offstage:
				hcid = ""
			if not hcid.is_empty() and not people.has(hcid):
				_count_skip(skipped_out, "missing_person")
				continue
			var p := _dict(people.get(hcid)) if not hcid.is_empty() else {}
			if not _hook_matches(card, hook, p):
				_count_skip(skipped_out, "hook_mismatch")
				continue
			var allow_grudge: bool = "grudge" in _list(hook.get("types")) or _s(hook.get("kind")) == "grudge"
			var row := _layer_row(
				s,
				b,
				card,
				hcid,
				p,
				hooks,
				pool_options,
				base_w,
				true,
				cd,
				allow_grudge,
				skipped_out,
				true,
				options,
			)
			if row.is_empty():
				continue
			row["track"] = "reactive"
			row["hook_id"] = _s(hook.get("hook_id"))
			row["hook_summary"] = _s(hook.get("summary"))
			row["hook_source"] = _s(hook.get("source"))
			row["hook_types"] = _list(hook.get("types"))
			row["hook"] = hook
			# 硬伤1：直接使用 Governor 计算好的 u_hook（缺省按语义曲线现场计算），彻底放弃旧 Rhythm.urgency_for。
			var mult: float = _hook_u_mult(hook, day)
			row["urgency"] = mult
			row["canonical_key"] = _s(hook.get("canonical_key"))
			row.weight = float(row.get("weight", 0.0)) * mult
			rows.append(row)
	return rows


## 钩子语义因子 U_hook：优先取 Governor 透传的 u_hook；缺省按 kind（promise 临期 / grudge 淡忘）现场计算。
static func _hook_u_mult(hook: Dictionary, day: int) -> float:
	var hi := Types.HookItem.from_dict(hook)
	if hi.has_u_hook:
		return maxf(hi.u_hook, 0.0)
	var ctx := Defaults.rhythm_context()
	var kind := _s(hook.get("kind"))
	if kind.is_empty():
		var types: Array = hi.types if hi.has_types else []
		if "grudge" in types:
			kind = "grudge"
		elif hi.is_promise or "promise" in types \
				or "untracked_promise" in types or "memory_hook" in types:
			kind = "promise"
	# P1-2：非约定非摩擦（如 unfinished_tease）的 other 类型不得冒充 promise 语义曲线。
	if kind == "grudge":
		var sd: Variant = hook.get("source_day", day)
		var age: int = maxi(0, day - (int(sd) if _num(sd) else day))
		return Rhythm.grudge_freshness(age, ctx)
	if kind == "promise" and hi.has_expires and hi.expires_day >= 0:
		return Rhythm.promise_urgency(hi.expires_day - day, ctx)
	return 1.0


## 硬伤3：native 记忆钩子 + external 信箱钩子合并送 Governor 统一清洗，返回每角色并发上限 1 的 active 列表。
## 完整透传 origin_event_id / canonical_id / affection，过滤未来时间戳钩子，交由 Governor 统一做过期递补、同源折叠与每角色并发上限 1。
static func govern_active_hooks(native_hooks: Variant, external_hooks: Variant, people: Dictionary,
		consumed: Variant, day: int, total: int) -> Array:
	var entries: Array = []
	for e: Variant in Admission._promise_entries(native_hooks, people):
		var ed := _dict(e)
		entries.append({"hook_id": _s(ed.get("hook_id")), "char_id": _s(ed.get("char_id")),
			"type": "promise", "kind": "promise", "summary": _s(ed.get("summary")),
			"source": "memory", "types": [
				"memory_hook",
				"promise",
				"untracked_promise",
			], "is_promise": true, "source_day": 0})
	for raw: Variant in _list(external_hooks):
		var h := _dict(raw)
		var hi := Types.HookItem.from_dict(h)
		var t: String = hi.type
		if t.is_empty():
			t = _s(h.get("kind"))
		if t.is_empty():
			continue
		if hi.has_source_total_mins and hi.source_total_mins >= 0 and total >= 0 and hi.source_total_mins > total:
			continue
		# P1-2：仅 promise 语义（显式 promise / is_promise / 约定类 type）归为 promise；
		# grudge 归为 grudge；其余（如 unfinished_tease）归为 other，绝不冒充 promise。
		var raw_kind := _s(h.get("kind"))
		var kind := "other"
		if raw_kind == "grudge" or t == "grudge":
			kind = "grudge"
		elif raw_kind == "promise" or hi.is_promise \
				or t in ["promise", "untracked_promise", "memory_hook"]:
			kind = "promise"
		var entry_types: Array = [t]
		if kind == "promise":
			for pt: String in ["promise", "untracked_promise"]:
				if pt not in entry_types:
					entry_types.append(pt)
		var entry := {
			"hook_id": hi.hook_id,
			"char_id": hi.char_id,
			"type": t,
			"kind": kind,
			"summary": hi.summary,
			"source": "external",
			"types": entry_types,
			"is_promise": (kind == "promise"),
			"source_day": hi.source_day,
		}
		if _num(h.get("expires_day")):
			entry["expires_day"] = int(h.get("expires_day"))
		elif _num(h.get("due_day")):
			entry["expires_day"] = int(h.get("due_day"))
		if hi.has_source_total_mins and _num(h.get("source_total_mins")):
			entry["source_total_mins"] = hi.source_total_mins
		for opt_key: String in ["origin_event_id", "canonical_id", "affection"]:
			if h.has(opt_key):
				entry[opt_key] = h[opt_key]
		entries.append(entry)
	var ctx := {"curr_day": day, "people": people, "consumed": (consumed if consumed is Dictionary else {}),
		"rhythm_cfg": Defaults.rhythm_context()}
	var gov: Dictionary = Governor.govern(entries, ctx)
	return gov.get("active", []) if gov.get("active") is Array else []


static func signature_rows(
	s: Dictionary,
	b: Dictionary,
	events: Dictionary,
	options: Dictionary,
	bus: Array,
	skipped_out: Variant = null,
) -> Array:
	var cfg := Rhythm._track_b_cfg(options, Defaults.rhythm_context())
	var pool_options: Dictionary = _dict(events.get("pool"))
	var people: Dictionary = _dict(s.get("people"))
	var day: int = int(s.get("day", 0)) if _num(s.get("day", 0)) else 0
	var rows: Array = []
	for cv: Variant in _list(events.get("cards")):
		var card := _dict(cv)
		if _s(card.get("track")) != "signature":
			continue
		var cond: Dictionary = _dict(card.get("when"))
		var ids: Array = _list(cond.get("ids"))
		if ids.size() != 1:
			_count_skip(skipped_out, "invalid_ids")
			continue
		var cid := _s(ids[0])
		if cid.is_empty() or not people.has(cid):
			_count_skip(skipped_out, "missing_person")
			continue
		if _signature_daily_used(b, _s(card.get("id")), day):
			_count_skip(skipped_out, "signature_daily_used")
			continue
		var p := _dict(people.get(cid))
		var rarity := _s(card.get("rarity_tier"))
		var rw: Variant = _dict(cfg.get("rarity_weights")).get(rarity, 0.0)
		var base_w: float = float(rw) if _num(rw) else 0.0
		if base_w <= 0.0:
			_count_skip(skipped_out, "zero_base_weight")
			continue
		var cadence := _s(card.get("cadence_tier"))
		var cc: Variant = _dict(cfg.get("cadence_cooldown_mins")).get(cadence, 0)
		var cd: int = int(cc) if _num(cc) else 0
		var row := _layer_row(
			s,
			b,
			card,
			cid,
			p,
			bus,
			pool_options,
			base_w,
			false,
			cd,
			false,
			skipped_out,
			false,
			options,
		)
		if row.is_empty():
			continue
		row["track"] = "signature"
		rows.append(row)
	return rows


static func _prefixed_skips(prefix: String, src: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in src:
		out[prefix + ":" + str(k)] = src[k]
	return out


## 分层跳过统计统一口径：layer_skipped 始终带 reactive:/signature: 前缀；skipped 在选定单层时保留原键兼容既有日志，回退/拦截时与 layer_skipped 同值。
static func _layer_skipped(react: Dictionary, sig: Dictionary) -> Dictionary:
	var out := _prefixed_skips("reactive", react)
	out.merge(_prefixed_skips("signature", sig), true)
	return out


## 与入口 R6 一致：总数含主角与同行，分档只数其他 NPC。Store 已解析旧档手写值。
static func crowded(s: Dictionary, options: Dictionary, intimate: bool = false) -> bool:
	var portraits := _dict(s.get("portraits"))
	if portraits.is_empty():
		return false
	var total := _f(options.get("crowd_limit_total"), Defaults.CROWD_LIMIT_DEFAULT)
	var bounds: Array = Defaults.INT_RANGES["crowd_limit_total"]
	if portraits.size() >= clampf(total, float(bounds[0]), float(bounds[1])):
		return true
	var private_scene := intimate or Defaults.is_scene_private_crowd(_s(s.get("scene_type", "public")))
	var key := "crowd_limit_private" if private_scene else "crowd_limit_public"
	var cap: Variant = options.get(key)
	if not _num(cap):
		cap = Defaults.resolve_crowd_limits(total)["private" if private_scene else "public"]
	var played := _s(s.get("played"))
	var companions := _list(s.get("companions"))
	var others := 0
	for cid: Variant in portraits:
		if cid != played and cid not in companions:
			others += 1
	return others >= int(cap)


## 无滑块的旧快照按频率选锚点。只替换本回合的温度表，不改共享的 SCHEDULER。
static func _pace_params(frequency: String, options: Dictionary) -> Dictionary:
	var anchor: Variant = Defaults.PACE_PRESET_MULTS.get(frequency, Defaults.PACE_ANCHOR_MEDIUM)
	return Defaults.resolve_pace_params(options.get("pace_mult", anchor))


## 正交两步统一调度内核（纯函数）：Step 1 四槽公平加权抽签；Step 2 轨内加权选卡。
## 返回 {"layer": "reactive|signature|ambient|blocked", "pick"?: row, "nothing"?: true, "w_nothing": float, ...}。
## 旧三层优先级短路、反应层无空签硬短路、旧外门/旁路/并发标记一律删除。
static func plan_turn(
	s: Dictionary,
	b: Dictionary,
	events: Dictionary,
	options: Dictionary,
	idle: int,
	forced: bool = false,
	requested: String = "",
) -> Dictionary:
	# 旧调用方可能只在快照中带玩家设置；显式参数优先，三个轨道使用同一份配置。
	var snapshot := _dict(s.get("options"))
	if not snapshot.is_empty() and not is_same(snapshot, options):
		options = snapshot.merged(options, true)
	# 与主入口 Store.day_total 同口径：三轨合计，结伴事件只计主记录，强制抽签也不例外。
	var cap_now := int(options.get("custom_daily_cap", 0))
	if cap_now > 0:
		var day := int(s.get("day", 0))
		var day_total := 0
		for raw: Variant in _list(b.get("records")):
			var rec := _dict(raw)
			if _rec_day(rec) == day and rec.get("group_member", false) != true:
				day_total += 1
				if day_total >= cap_now:
					return { "layer": "blocked", "reason": "daily_limit", "w_nothing": -1.0, "layer_skipped": {} }
	if crowded(s, options, s.get("intimacy_partner_only", false) == true):
		return { "layer": "blocked", "reason": "R6 crowded", "w_nothing": -1.0, "layer_skipped": {} }
	var ctx := Defaults.rhythm_context()
	var frequency := _s(options.get("frequency", s.get("frequency")))
	if frequency.is_empty():
		frequency = "medium"
	var pace := _pace_params(frequency, options)
	var bus: Array = Admission.hook_bus(s, b, options)
	# 收集三轨合法候选（均已过既有 Stage P1–P4 准入与避昼/避人硬红线）。
	var react_skipped := {}
	var reactive: Array = reactive_rows(s, b, events, options, bus, react_skipped)
	var sig_skipped := {}
	var signature: Array = [] if options.get("signature_enabled", true) == false else signature_rows(s, b, events, options, bus, sig_skipped)
	var pool := _build_pool(s, b, events, options, frequency, float(pace["tau"]))
	var ambient_rows: Array = _list(pool.get("rows")).filter(func(r: Dictionary) -> bool:
		var w: Dictionary = _dict(_dict(r.get("card")).get("when"))
		return not (w.has("hook_types") or w.has("has_promise")))
	if forced and not requested.is_empty():
		reactive = reactive.filter(func(r: Dictionary) -> bool: return _s(_dict(r.get("card")).get("id")) == requested)
		signature = signature.filter(func(r: Dictionary) -> bool: return _s(_dict(r.get("card")).get("id")) == requested)
		ambient_rows = ambient_rows.filter(func(r: Dictionary) -> bool: return _s(_dict(r.get("card")).get("id")) == requested)
	var day_now: int = int(s.get("day", 0)) if _num(s.get("day", 0)) else 0
	var due_rows: Array = []
	var normal_reactive: Array = []
	for rv: Variant in reactive:
		var rrow := _dict(rv)
		if _is_due_promise_row(rrow, day_now):
			due_rows.append(rrow)
		else:
			normal_reactive.append(rrow)
	var layer_skipped := _layer_skipped(react_skipped, sig_skipped)
	var t_now: float = pool.tension
	# 硬伤5：回合间隔与跨夜判定（同房/跨房兼容、跨夜消旧保底且不记 miss_event）。
	var timing: Dictionary = _turn_timing(s, b, ctx)
	var crossed_night: bool = bool(timing.get("crossed_night", false))
	var m_eff: int = 0 if crossed_night else int(timing.get("m_eff", 0))
	var w_nothing := _nothing_weight(frequency, t_now, m_eff, ctx, pace)
	# 唯一硬呼吸底线：elapsed_turns >= max(1, min_gap_turns)，所有轨道与当日到期真约定无例外。
	var min_gap: int = maxi(1, int(_dict(ctx.get("scheduler")).get("min_gap_turns", 1)))
	if int(timing.get("elapsed_turns", 1 << 30)) < min_gap:
		return {
			"layer": "blocked",
			"reason": "min_gap",
			"skipped": layer_skipped,
			"layer_skipped": layer_skipped,
			"w_nothing": w_nothing,
			"rows": [],
			"t_now": t_now,
		}
	# 指定日常卡由入口在原池重抽，也必须先过硬间隔。
	if forced and not requested.is_empty():
		var req_card := {}
		for cv: Variant in _list(events.get("cards")):
			if _s(_dict(cv).get("id")) == requested:
				req_card = _dict(cv)
				break
		var cond_req := _dict(req_card.get("when"))
		if (_s(req_card.get("track")) != "signature"
				and not cond_req.has("hook_types")
				and not cond_req.has("has_promise")):
			return { "layer": "ambient", "skipped": {}, "layer_skipped": {}, "w_nothing": 0.0, "rows": [] }
	var sch: Dictionary = _dict(ctx.get("scheduler"))
	# 层级 1（Due 履约层）：当日到期真约定独立成层，受温度计经 W_nothing 柔性顺延。
	if not due_rows.is_empty():
		var due_mult := _f(sch.get("due_layer_mult", 1.0), 1.0)
		var s_due := _track_strength(due_rows, { "due": due_mult }, "due")
		if s_due > 0.0:
			var due_slot := "DUE" if forced else _due_draw(s, s_due, w_nothing)
			if due_slot == "DUE":
				var chosen_due := _weighted_pick(due_rows, s, "track_due")
				if not chosen_due.is_empty():
					var pick_due := _inject_hook(chosen_due, _s(chosen_due.get("hook_summary")), options)
					pick_due["canonical_key"] = _s(chosen_due.get("canonical_key"))
					return {"layer": "reactive", "pick": pick_due, "rows": due_rows, "skipped": react_skipped, "layer_skipped": layer_skipped, "w_nothing": w_nothing,
						"hook_id": _s(pick_due.get("hook_id")), "hook_summary": _s(pick_due.get("hook_summary")), "hook_source": _s(pick_due.get("hook_source")), "t_now": t_now, "due_layer": true}
				return {
					"layer": "ambient",
					"nothing": true,
					"miss_streak": m_eff + 1,
					"w_nothing": w_nothing,
					"skipped": layer_skipped,
					"layer_skipped": layer_skipped,
					"rows": [],
					"t_now": t_now,
				}
			if crossed_night:
				return {
					"layer": "ambient",
					"nothing": true,
					"empty_pool": true,
					"w_nothing": w_nothing,
					"skipped": layer_skipped,
					"layer_skipped": layer_skipped,
					"rows": [],
					"t_now": t_now,
				}
			return {
				"layer": "ambient",
				"nothing": true,
				"miss_streak": m_eff + 1,
				"w_nothing": w_nothing,
				"skipped": layer_skipped,
				"layer_skipped": layer_skipped,
				"rows": [],
				"t_now": t_now,
			}
	# 层级 2（三轨正交随机池 + 原生轨道疲劳）：Step 1 轨道代表强度 S_L = track_mult_L · F_fatigue(L) · max_j w_j。
	var cur_total: int = int(s.get("total", 0)) if _num(s.get("total", 0)) else 0
	var streak_info := Rhythm.track_streak(b.get("records"), cur_total, ctx)
	var tm: Dictionary = _dict(sch.get("track_mult"))
	var s_react := _track_strength(
		normal_reactive,
		tm,
		"reactive",
	) * Rhythm.track_fatigue_mult("reactive", streak_info, ctx)
	var s_sig := _track_strength(signature, tm, "signature") * Rhythm.track_fatigue_mult("signature", streak_info, ctx)
	var s_amb := _track_strength(ambient_rows, tm, "ambient") * Rhythm.track_fatigue_mult("ambient", streak_info, ctx)
	var has_track: bool = s_react > 0.0 or s_sig > 0.0 or s_amb > 0.0
	if not has_track and w_nothing <= 0.0:
		return {
			"layer": "ambient",
			"skipped": layer_skipped,
			"layer_skipped": layer_skipped,
			"w_nothing": w_nothing,
			"rows": [],
			"t_now": t_now,
		}
	if not has_track:
		# 空池：不记 miss_event，坐实空过（调用方结算空闲）。
		return {
			"layer": "ambient",
			"nothing": true,
			"empty_pool": true,
			"skipped": layer_skipped,
			"layer_skipped": layer_skipped,
			"w_nothing": w_nothing,
			"rows": [],
			"t_now": t_now,
		}
	var slot := _slot_draw(s, s_react, s_sig, s_amb, 0.0 if forced else w_nothing)
	if slot == "NOTHING":
		# 跨夜睡眠跳的空签不记 miss_event（消误爆保底）；常规空签记 1 条（m_eff + 1）。
		if crossed_night:
			return {
				"layer": "ambient",
				"nothing": true,
				"empty_pool": true,
				"w_nothing": w_nothing,
				"skipped": layer_skipped,
				"layer_skipped": layer_skipped,
				"rows": [],
				"t_now": t_now,
			}
		return {
			"layer": "ambient",
			"nothing": true,
			"miss_streak": m_eff + 1,
			"w_nothing": w_nothing,
			"skipped": layer_skipped,
			"layer_skipped": layer_skipped,
			"rows": [],
			"t_now": t_now,
		}
	# Step 2：轨内加权抽卡。
	if slot == "reactive" and not normal_reactive.is_empty():
		var chosen := _weighted_pick(normal_reactive, s, "track_reactive")
		if not chosen.is_empty():
			var pick := _inject_hook(chosen, _s(chosen.get("hook_summary")), options)
			pick["canonical_key"] = _s(chosen.get("canonical_key"))
			return {"layer": "reactive", "pick": pick, "rows": normal_reactive, "skipped": react_skipped, "layer_skipped": layer_skipped, "w_nothing": w_nothing,
				"hook_id": _s(pick.get("hook_id")), "hook_summary": _s(pick.get("hook_summary")), "hook_source": _s(pick.get("hook_source")), "t_now": t_now}
	elif slot == "signature" and not signature.is_empty():
		var chosen_sig := _weighted_pick(signature, s, "track_signature")
		if not chosen_sig.is_empty():
			return {
				"layer": "signature",
				"pick": chosen_sig,
				"rows": signature,
				"skipped": sig_skipped,
				"layer_skipped": layer_skipped,
				"w_nothing": w_nothing,
				"t_now": t_now,
			}
	elif slot == "ambient" and not ambient_rows.is_empty():
		var chosen_amb := _weighted_pick(ambient_rows, s, "track_ambient")
		if not chosen_amb.is_empty():
			return {
				"layer": "ambient",
				"pick": chosen_amb,
				"rows": ambient_rows,
				"skipped": pool.get("skipped", {}),
				"layer_skipped": layer_skipped,
				"w_nothing": w_nothing,
				"t_now": t_now,
			}
	# 兜底：胜出轨抽空 → 视作空签落空。
	return {
		"layer": "ambient",
		"nothing": true,
		"miss_streak": m_eff + 1,
		"w_nothing": w_nothing,
		"skipped": layer_skipped,
		"layer_skipped": layer_skipped,
		"rows": [],
		"t_now": t_now,
	}


## 轨道代表强度：与轨内卡数无关（取最大单卡权重乘轨道倍率），免疫卡数稀释。
static func _track_strength(rows: Array, track_mult: Dictionary, track: String) -> float:
	var mv: Variant = track_mult.get(track, 1.0)
	var mult: float = float(mv) if _num(mv) else 1.0
	var best := 0.0
	for rv: Variant in rows:
		var w: float = _f(_dict(rv).get("weight", 0.0), 0.0)
		best = maxf(best, maxf(w, 0.0))
	return mult * best


## 显式空签槽：W_nothing = max(floor, nothing_base·(1+α·T)/(pity_div)^m_eff)。
static func _nothing_weight(frequency: String, t_now: float, m_eff: int, ctx: Dictionary, pace: Dictionary) -> float:
	var sch: Dictionary = _dict(ctx.get("scheduler"))
	var base := float(pace["nothing_base"])
	var alpha := float(pace["alpha"])
	var pd_v: Variant = _dict(sch.get("pity_div")).get(frequency, 1.35)
	var pity: float = maxf(float(pd_v) if _num(pd_v) else 1.35, 1.0001)
	var floor_v: Variant = sch.get("nothing_floor", 10.0)
	var flo: float = float(floor_v) if _num(floor_v) else 10.0
	var scaled: float = base * (1.0 + alpha * maxf(t_now, 0.0)) / pow(pity, float(maxi(0, m_eff)))
	return maxf(flo, scaled)


## 回合间隔、跨夜与有效保底连击判定（纯事实折叠，兼容同房推进与跨房 hist 重置）。
## 跨夜（换日或距上次活动 >= overnight_threshold）→ crossed_night=true（消旧保底 m_eff=0、空签不记 miss_event）。
static func _turn_timing(s: Dictionary, b: Dictionary, ctx: Dictionary) -> Dictionary:
	var cur_total: int = int(s.get("total", 0)) if _num(s.get("total", 0)) else 0
	var cur_hist: int = int(s.get("hist", 0)) if _num(s.get("hist", 0)) else 0
	var cur_loc := _s(s.get("location"))
	var cur_day_idx: int = cur_total / 1440
	var overnight: int = int(_dict(ctx.get("scheduler")).get("overnight_threshold_mins", 200))
	var last_total := -1
	var last_hist := -1
	var last_loc := ""
	var recs: Array = _list(b.get("records"))
	for i: int in range(recs.size() - 1, -1, -1):
		var r: Dictionary = _dict(recs[i])
		if r.get("group_member", false) == true:
			continue
		if _num(r.get("total_mins")):
			last_total = int(r.get("total_mins"))
			last_hist = int(r.get("hist_len", -1)) if _num(r.get("hist_len", -1)) else -1
			last_loc = _s(r.get("location"))
			break
	if last_total < 0 and _num(b.get("last_success_total", -1)):
		last_total = int(b.get("last_success_total", -1))
		last_hist = int(b.get("last_success_hist", -1)) if _num(b.get("last_success_hist", -1)) else -1
	# 统计晚于最近成功事件的 miss_events（同时追踪最近活动时间以识别跨夜睡眠跳）。
	var miss_after_success := 0
	var miss_same_day := 0
	var last_act_total: int = last_total
	var has_miss_ledger: bool = b.has("miss_events") and b.get("miss_events") is Array
	if has_miss_ledger:
		for ev_v: Variant in b.get("miss_events"):
			var ev: Dictionary = _dict(ev_v)
			if not _num(ev.get("total_mins")):
				continue
			var et: int = int(ev.get("total_mins"))
			var eh: int = int(ev.get("hist_len", 0)) if _num(ev.get("hist_len", 0)) else 0
			if et > last_act_total:
				last_act_total = et
			if last_total < 0 or et > last_total or (et == last_total and eh > last_hist):
				miss_after_success += 1
				if (et / 1440) == cur_day_idx and (cur_total - et) < overnight:
					miss_same_day += 1
	# P0-1：纯内存 runtime_gap_stamps 只读消费（零落盘）。统计严格晚于最近成功事件、
	# 且不等于当前 (cur_total, cur_hist, cur_loc) 的不同 gap 回合数；更大的 total_mins 并入
	# last_act_total 供跨夜识别，但绝不并入 m_eff（gap 不回填保底连击）。
	var gap_after_success := 0
	var gap_stamps: Array = _list(b.get("runtime_gap_stamps", []))
	if not gap_stamps.is_empty():
		var gap_seen := {}
		for gv: Variant in gap_stamps:
			var g := _dict(gv)
			if not _num(g.get("total_mins")):
				continue
			var gt: int = int(g.get("total_mins"))
			var gh: int = int(g.get("hist_len", 0)) if _num(g.get("hist_len", 0)) else 0
			var gl: String = _s(g.get("location"))
			if gt > last_act_total:
				last_act_total = gt
			if last_total < 0 or not (gt > last_total or (gt == last_total and gh > last_hist)):
				continue
			if gt == cur_total and gh == cur_hist and gl == cur_loc:
				continue
			var gkey: String = "%d|%d|%s" % [gt, gh, gl]
			if not gap_seen.has(gkey):
				gap_seen[gkey] = true
				gap_after_success += 1
	var crossed_night := false
	if last_act_total >= 0:
		var act_dt: int = cur_total - last_act_total
		if act_dt >= overnight or (act_dt > 0 and cur_day_idx > (last_act_total / 1440)):
			crossed_night = true
	var m_eff: int = 0 if crossed_night else (miss_same_day if has_miss_ledger else Rhythm.track_b_miss_streak(b))
	if last_total < 0:
		return { "elapsed_turns": 1 << 30, "crossed_night": crossed_night, "m_eff": m_eff }
	var dt: int = cur_total - last_total
	var same_loc: bool = last_loc.is_empty() or cur_loc.is_empty() or last_loc == cur_loc
	var dh: int = cur_hist - (last_hist if last_hist >= 0 else cur_hist)
	# P0-1：dt<=0（同分钟）仅在「同地点 + dh<=1 + 无 miss + 无 gap」时视为 0 回合；
	# 否则取 dh-1 与 miss/gap 的最大值，避免同分钟双死锁。
	if dt <= 0:
		if same_loc and dh <= 1 and miss_after_success == 0 and gap_after_success == 0:
			return { "elapsed_turns": 0, "crossed_night": false, "m_eff": m_eff }
		return {
			"elapsed_turns": maxi(maxi(0, dh - 1), maxi(miss_after_success, gap_after_success)),
			"crossed_night": false,
			"m_eff": m_eff,
		}
	if crossed_night or dt >= overnight:
		return { "elapsed_turns": 1 << 30, "crossed_night": true, "m_eff": 0 }
	if same_loc:
		var el_same: int = 0 if dh <= 0 else maxi(0, dh - 1)
		return {
			"elapsed_turns": maxi(el_same, maxi(miss_after_success, gap_after_success)),
			"crossed_night": false,
			"m_eff": m_eff,
		}
	# 跨地点时 cur_hist 为新房局部历史（不可与旧房 hist 相减，也不可误放刚触发完切房的相邻回合）：
	# el_cross 取 maxi(miss_after_success, gap_after_success)（不含 cur_hist-1），
	# 仅当刚跨房且这一切都为 0 时呼吸 1 回合：次回合 cur_hist>=2 或经历 1 次 gap 即解封，绝不卡死 90 分钟。
	var el_cross: int = maxi(miss_after_success, gap_after_success)
	if dt >= 90 and el_cross == 0:
		el_cross = 1
	return { "elapsed_turns": el_cross, "crossed_night": false, "m_eff": m_eff }


## 四槽公平加权抽签，独立随机子流（不消耗轨内抽卡随机数）。
static func _slot_draw(s: Dictionary, s_react: float, s_sig: float, s_amb: float, w_nothing: float) -> String:
	var names: Array[String] = ["reactive", "signature", "ambient", "NOTHING"]
	var raw: Array[float] = [maxf(s_react, 0.0), maxf(s_sig, 0.0), maxf(s_amb, 0.0), maxf(w_nothing, 0.0)]
	var largest := 0.0
	for w: float in raw:
		largest = maxf(largest, w)
	if largest <= 0.0:
		return "NOTHING"
	var weights := PackedFloat32Array()
	for w: float in raw:
		weights.append(w / largest)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(s)
	rng.state = rng.state ^ hash("slot_draw")
	var idx := rng.rand_weighted(weights)
	if idx < 0 or idx >= names.size():
		return "NOTHING"
	return names[idx]


## 当日到期真约定判定：排除 grudge，仅 promise 且 expires_day 非负且 <= day。
static func _is_due_promise_row(row: Dictionary, day: int) -> bool:
	var hook := _dict(row.get("hook"))
	if hook.is_empty():
		return false
	var hi := Types.HookItem.from_dict(hook)
	var types: Array = hi.types if hi.has_types else []
	if hi.kind == "grudge" or "grudge" in types:
		return false
	var is_promise: bool = hi.kind == "promise" or hi.is_promise \
		or "promise" in types or "untracked_promise" in types or "memory_hook" in types
	if not is_promise:
		return false
	return hi.has_expires and hi.expires_day >= 0 and hi.expires_day <= day


## Due 履约层二槽判定（独立子流）：DUE vs DEFER，受 W_nothing 温度计柔性顺延。
static func _due_draw(s: Dictionary, s_due: float, w_nothing: float) -> String:
	if s_due <= 0.0:
		return "DEFER"
	if w_nothing <= 0.0:
		return "DUE"
	var total := s_due + w_nothing
	if total <= 0.0:
		return "DUE"
	var weights := PackedFloat32Array([s_due / total, w_nothing / total])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(s)
	rng.state = rng.state ^ hash("due_draw")
	var idx := rng.rand_weighted(weights)
	return "DUE" if idx == 0 else "DEFER"


static func _miss_stamp(s: Dictionary) -> Dictionary:
	var out := {"total_mins": int(s.get("total", 0)) if _num(s.get("total", 0)) else 0,
		"hist_len": int(s.get("hist", 0)) if _num(s.get("hist", 0)) else 0}
	var loc := _s(s.get("location"))
	if not loc.is_empty():
		out["location"] = loc
	return out


static func pick_from_rows(rows: Array, s: Dictionary, stream: String) -> Dictionary:
	return _weighted_pick(rows, s, stream)


static func inject_hook(row: Dictionary, summary: String, options: Dictionary = {}) -> Dictionary:
	return _inject_hook(row, summary, options)


static func _f(v: Variant, fallback: float) -> float:
	return float(v) if _num(v) else fallback


## 标签自推导：命中的标签系数连乘后钳制；一个都没命中按 pending 规则回退中性 1.0。
static func tag_factor(tags: Array, remote: Dictionary) -> float:
	var table := _dict(remote.get("tag_factors"))
	var f := 1.0
	var hit := false
	for t: Variant in tags:
		if table.has(t) and _num(table[t]):
			f *= float(table[t])
			hit = true
	if not hit:
		return 1.0
	return clampf(f, _f(remote.get("f_tags_min"), 0.0), _f(remote.get("f_tags_max"), INF))


## remote 快照由 GensokyoDirector._remote_snapshot() 组装：store 配置 + visited_clusters + Phase 1B 异变上下文。
## 返回 {"remote": bool, "mult": float, "cluster": String}。remote == true 表示「未踏足且未相识的偏远区角色」，
## 只有这类角色参与远客封顶、远客冷却与来访理由。lore_mobility_floor >= 1 的设定特例（古明地恋）不算远客。
##   m_explore = max(lore_floor, clamp(b_base × f_tags × m_crisis, m_floor, 1.0))
##   m_crisis = crisis × (related_mult，仅异变中且所属区域在 related_clusters 内)
static func remote_info(cid: String, p: Dictionary, remote: Dictionary) -> Dictionary:
	var none := { "remote": false, "mult": 1.0, "cluster": "" }
	if cid.is_empty() or remote.is_empty():
		return none
	var cluster := _s(_dict(remote.get("regions")).get(_s(p.get("bind_node")), ""))
	if cluster.is_empty() or p.get("known", false) == true or _dict(remote.get("visited_clusters")).has(cluster):
		return none
	var lore := clampf(_f(_dict(remote.get("lore_mobility_floor")).get(cid), 0.0), 0.0, 1.0)
	if lore >= 1.0:
		return none
	var crisis := maxf(_f(remote.get("crisis"), 1.0), 0.0)
	if remote.get("incident_active", false) == true and cluster in _list(remote.get("related_clusters")):
		crisis *= maxf(_f(remote.get("related_mult"), 1.0), 0.0)
	var m := clampf(_f(remote.get("b_base"), 1.0) * tag_factor(_list(p.get("tags")), remote) * crisis,
		clampf(_f(remote.get("m_floor"), 0.0), 0.0, 1.0), 1.0)
	return { "remote": true, "mult": maxf(lore, m), "cluster": cluster }


## 远客池占比上限：平时 cap_normal，异变期 cap_incident；钳到 [0, 0.95]。
static func remote_cap(remote: Dictionary) -> float:
	var key := "cap_incident" if remote.get("incident_active", false) == true else "cap_normal"
	return clampf(_f(remote.get(key), 1.0), 0.0, 0.95)

# ---------------------------------------------------------------------------
# M1：统一可用性门控与世界状态软乘子
# ---------------------------------------------------------------------------


## 返回不可用原因，可用返回 ""。snap.ineligible 由 world.gd availability() 给出（只含探针已实锤的维度）；
## 异变黑幕在这里结合卡面判断：卡面 allow_culprit == true 时放行。
static func incident_heat(age: float, w: Dictionary) -> float:
	var boost := _f(w.get("incident_boost"), 1.0)
	var window := _f(w.get("incident_window_days"), 0.0)
	var fade := _f(w.get("incident_fade_days"), 0.0)
	if age <= window:
		return boost
	if fade <= 0.0 or age >= window + fade:
		return 1.0
	return boost + (1.0 - boost) * (age - window) / fade


static func _incident_card(card: Dictionary, w: Dictionary) -> bool:
	var tags := _list(w.get("incident_card_tags"))
	for t: Variant in _list(_dict(card.get("when")).get("any_tags")):
		if t in tags:
			return true
	return false


## M_world = clamp(M_season × M_incident × M_rumor, m_min, m_max)。snap.world 为空（旧调用方）时恒 1.0。
##   M_season ：卡面 season_affinity 命中 ×season_match，不命中 ×season_off；无此字段或季节 pending 为 1.0
##   M_incident：异变活跃且卡面 when.any_tags 含 incident_card_tags 时 × incident_heat(age_days)
##   M_rumor  ：候选角色持有 / 议论过某条活跃流言时 × rumor_holder_mult
static func world_mult(card: Dictionary, cid: String, w: Dictionary) -> float:
	if w.is_empty():
		return 1.0
	var m := 1.0
	var affinity := _list(card.get("season_affinity"))
	var season := _s(w.get("season"))
	if not affinity.is_empty() and not season.is_empty():
		m *= _f(w.get("season_match"), 1.0) if season in affinity else _f(w.get("season_off"), 1.0)
	var inc := _dict(w.get("incident"))
	if inc.get("active", false) == true and _incident_card(card, w):
		m *= incident_heat(_f(inc.get("age_days"), 0.0), w)
	if not cid.is_empty() and _dict(w.get("rumor_holders")).has(cid):
		m *= _f(w.get("rumor_holder_mult"), 1.0)
	return clampf(m, _f(w.get("m_min"), 0.0), _f(w.get("m_max"), INF))


## M3 情绪 / 危机压制：只作用于 taste.card_ids 里的饮食卡。
static func taste_suppress(card: Dictionary, affection: float, w: Dictionary) -> float:
	var taste := _dict(w.get("taste"))
	if card.get("id", "") not in _list(taste.get("card_ids")):
		return 1.0
	var inc := _dict(w.get("incident"))
	var stage := int(_f(inc.get("stage"), 0.0)) if inc.get("active", false) == true else 0
	if affection < 0.0 or stage >= int(_f(taste.get("suppress_stage"), 99.0)):
		return clampf(_f(taste.get("suppress_mult"), 1.0), 0.0, 1.0)
	return 1.0


static func _skip(counts: Dictionary, why: String) -> void:
	counts[why] = 1 + int(counts.get(why, 0))


static func _apply_stranger_cap(
	rows: Array[Dictionary],
	known: float,
	strangers: float,
	secluded_on: bool,
	cap: float,
	floor_w: float,
) -> Dictionary:
	var reference := maxf(known, floor_w)
	var scale := minf(1.0, cap * reference / strangers) if strangers > 0.0 else 1.0
	var active := 0.0
	var offstage := 0.0
	for row: Dictionary in rows:
		if row.group == "stranger" and not (secluded_on and _s(row.get("presence")) == "local"):
			row.weight *= scale
		row["pre_scene"] = row.weight
		row.weight *= float(row.scene_mult)
		active += row.weight
		if row.group == "offstage":
			offstage += row.weight
	return { "scale": scale, "active": active, "offstage": offstage }


static func _scale_presence_bucket(rows: Array[Dictionary], bucket: String, scale: float) -> void:
	for row: Dictionary in rows:
		if _s(row.get("cid")) != "" and _s(row.get("presence")) == bucket:
			row.weight *= scale


static func _apply_secluded_caps(
	rows: Array[Dictionary],
	node: Dictionary,
	immersion: Dictionary,
	floor_w: float,
	active: float,
) -> float:
	var ic_v: Variant = node.get("invited_cap", immersion.get("secluded_invited_cap", 0.30))
	var icap: float = clampf(float(ic_v), 0.0, 0.95) if _num(ic_v) else 0.30
	var local_w := 0.0
	var inv_w := 0.0
	var trav_w := 0.0
	var non_trav_w := 0.0
	for row: Dictionary in rows:
		if _s(row.get("cid")) == "":
			continue
		var pres := _s(row.get("presence"))
		if pres == "local":
			local_w += row.weight
		elif pres == "invited":
			inv_w += row.weight
		if pres == "traveler":
			trav_w += row.weight
		else:
			non_trav_w += row.weight
	if local_w > 0.0 and inv_w > 0.0 and icap < 1.0:
		var max_inv_w: float = (icap / (1.0 - icap)) * local_w
		if inv_w > max_inv_w:
			var iscale: float = max_inv_w / inv_w
			active -= inv_w * (1.0 - iscale)
			non_trav_w -= inv_w * (1.0 - iscale)
			_scale_presence_bucket(rows, "invited", iscale)
	var tc_v: Variant = node.get("traveler_cap", immersion.get("secluded_traveler_cap", 0.20))
	var tcap: float = clampf(float(tc_v), 0.0, 0.95) if _num(tc_v) else 0.20
	if trav_w > 0.0:
		var ref := maxf(non_trav_w, floor_w)
		var max_trav_w: float = ((tcap / (1.0 - tcap)) * ref) if tcap < 1.0 else trav_w
		if trav_w > max_trav_w:
			var tscale: float = max_trav_w / trav_w
			active -= trav_w * (1.0 - tscale)
			_scale_presence_bucket(rows, "traveler", tscale)
	return active


static func build_pool(s: Dictionary, b: Dictionary, events: Dictionary) -> Dictionary:
	var cfg := _dict(s.get("options"))
	var frequency := _s(cfg.get("frequency", s.get("frequency", "medium")))
	var pace := _pace_params(frequency, cfg)
	return _build_pool(s, b, events, cfg, frequency, float(pace["tau"]))


static func _build_pool(
	s: Dictionary,
	b: Dictionary,
	events: Dictionary,
	cfg: Dictionary,
	frequency: String,
	tau: float,
) -> Dictionary:
	var people: Dictionary = s.people
	var ids := people.keys()
	ids.sort()  # JSON 对象的键顺序不参与抽签。
	var options: Dictionary = events.pool
	var scene := scene_of(s)
	var mults: Dictionary = SCENES[scene]
	var remote := _dict(s.get("remote"))
	var world := _dict(s.get("world"))
	var ctx := Defaults.rhythm_context()
	var scheduler := Defaults.SCHEDULER.duplicate()
	scheduler["tau_mins"] = { frequency: tau }
	ctx["scheduler"] = scheduler
	var tension := Rhythm.temperature_now(
		b.get("records"),
		int(s.get("total", 0)),
		frequency,
		world.get("incident"),
		ctx,
	)
	var immersion := _dict(s.get("immersion"))
	var immersive := Admission.immersion_on(s)
	var location := _s(s.get("location"))
	var node := Admission.node_profile(s, location)
	var node_access := _s(node.get("access"))
	var genders := Admission.bath_genders(s)
	var env := {
		"presence": "",
		"immersive": immersive,
		"node": node,
		"node_access": node_access,
		"immersion": immersion,
		"remote": remote,
		"remote_until": int(b.get("remote_until", -1)),
		"encounter": "purposeful",
		"outdoor_only": false,
		"indoor_state": _s(s.get("indoor_state")),
		"pool_options": options,
		"base_w": 0.0,
		"bypass_affection": false,
		"hooks": Admission.hook_bonuses(s.get("hooks"), people),
		"location": location,
		"roam": _dict(s.get("roaming_here")),
		"world": world,
		"scene": scene,
		"owner": _s(s.get("room_owner_id")) if scene == "other_private" else "",
		"circle": owner_circle(s, scene),
		"game_options": cfg,
		"apply_scene_mult": false,
		"attach_co_present": false,
		"co": {},
		"cooldown_mins": -1,
	}
	var candidates: Array[Dictionary] = []
	var skipped := {}
	var highest := -INF
	for card: Dictionary in events.cards:
		if _s(card.get("track")) == "signature":
			_skip(skipped, "signature_track")
			continue
		var cond: Dictionary = _dict(card.get("when"))
		# P1-6：has_promise 约束卡同属钩子约束卡，不得混入 ambient 池挤占过滤名额。
		if cond.has("hook_types") or cond.has("has_promise"):
			_skip(skipped, "hook_types_only")
			continue
		# 卡级不变量提到外层求值一次。
		var reach_local: bool = _s(card.get("reach_mode")) == "local_only"
		env.encounter = _encounter_of(card)
		env.outdoor_only = cond.get("outdoor_only", false) == true
		env.base_w = float(card.base_weight)
		var has_co: bool = card.has("optional_co_present") or card.has("required_co_present")
		env.attach_co_present = has_co
		env.co = Admission._co_present_info(s, card) if has_co else {}
		# 无署名场外动静只有一张签，不乘以全角色数，不占熟人或生面孔配额。
		var targets: Array = [""] if card.type == "offstage" else ids
		for cid_raw: Variant in targets:
			var cid := _s(cid_raw)
			var p: Dictionary = people.get(cid_raw, {}) if not cid.is_empty() else {}
			var why := Admission._blocked(s, b, card, cid, p, genders)
			if not why.is_empty():
				_skip(skipped, why)
				continue
			var presence := Admission.presence_of(cid, p, s)
			if presence in ["unavailable", "scheduled_elsewhere"]:
				_skip(skipped, presence)
				continue
			# Stage P3：反应卡 reach_mode=local_only 时拒绝跨区（traveler/inaccessible）角色。
			if reach_local and presence in ["traveler", "inaccessible"]:
				_skip(skipped, "reach_local_only")
				continue
			env.presence = presence
			var res := _evaluate_encounter_and_weight(s, b, card, cid, p, env)
			if res.has("skip"):
				_skip(skipped, str(res.skip))
				continue
			highest = maxf(highest, card.salience)
			candidates.append(res.row)
	var known := 0.0
	var strangers := 0.0
	var rows: Array[Dictionary] = []
	var secluded_on: bool = immersive and node_access == "secluded"
	for row: Dictionary in candidates:
		if row.card.salience < highest - DELTA:
			_skip(skipped, "salience")
			continue
		rows.append(row)
		if row.group == "known":
			known += row.weight
		elif row.group == "stranger" and not (secluded_on and _s(row.get("presence")) == "local"):
			strangers += row.weight
	var floor_w := floor_weight(options)
	var bonus := early_bonus(people, scene)
	var cap_info := _apply_stranger_cap(
		rows,
		known,
		strangers,
		secluded_on,
		maxf(options.stranger_cap, 0.0) + bonus,
		floor_w,
	)
	var scale: float = cap_info.scale
	var active: float = cap_info.active
	var offstage: float = cap_info.offstage
	# M2 远客池封顶：在场景乘子之后按最终结果占比封顶，参照含空签，远客独占池时也连续且不失控。
	var remote_w := 0.0
	for row: Dictionary in rows:
		if row.remote:
			remote_w += row.weight
	var remote_scale := 1.0
	if remote_w > 0.0:
		var rcap := remote_cap(remote)
		remote_scale = minf(1.0, rcap * (active - remote_w + floor_w) / ((1.0 - rcap) * remote_w))
		if remote_scale < 1.0:
			active -= remote_w * (1.0 - remote_scale)
			for row: Dictionary in rows:
				if row.remote:
					row.weight *= remote_scale
	# v1.3-r4 闭塞节点分桶封顶：invited / traveler 相对 local 与空签封顶，防止人数稀释本地与熟人。
	if secluded_on:
		active = _apply_secluded_caps(rows, node, immersion, floor_w, active)
	var gate: float = gate_mult(frequency)
	var p_roll: float = roll_chance(options.idle_share, mults.quiet, gate)
	# idle / idle_only 保留 v1.0 键名供日志与旧调用方读取；idle 现在等于固定空签 W_floor。
	return {"rows": rows, "known": known, "strangers": strangers, "scale": scale, "active": active,
		"offstage": offstage, "scene": scene, "quiet": mults.quiet, "early_bonus": bonus, "gate_mult": gate, "p_roll": p_roll, "floor": floor_w,
		"remote_weight": remote_w * remote_scale, "remote_scale": remote_scale,
		"tension": tension,
		"idle": floor_w, "idle_only": p_roll <= 0.0, "total": active + floor_w, "skipped": skipped}


## CK3 外门：独立子流，不消耗池内抽签的随机数。
static func passes_gate(p_roll: float, native_seed: int) -> bool:
	if p_roll >= 1.0:
		return true
	if p_roll <= 0.0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = native_seed
	rng.state = rng.state ^ hash("gate")
	return rng.randf() < p_roll


## 返回 {"pick": row} 或 {"reason": "idle_share" | "gate" | "empty_pool" | "requested_card_ineligible" | "floor"}。
## force 只供调试，跳过外门与空签；已进池的到场重试用 skip_gate，仍可能抽中空签。
static func draw(
	pool: Dictionary,
	native_seed: int,
	force: bool = false,
	requested: String = "",
	skip_gate: bool = false,
) -> Dictionary:
	if not force and not skip_gate:
		if pool.idle_only:
			return { "reason": "idle_share" }
		if not passes_gate(float(pool.p_roll), native_seed):
			return { "reason": "gate" }
	var values: Array[float] = []
	var choices: Array[Dictionary] = []
	for row: Dictionary in pool.rows:
		if row.weight > 0 and (not force or requested.is_empty() or row.card.id == requested):
			values.append(row.weight)
			choices.append(row)
	if choices.is_empty():
		return { "reason": "requested_card_ineligible" if force and not requested.is_empty() else "empty_pool" }
	var floor_w := float(pool.get("floor", 0.0))
	if not force and floor_w > 0.0:
		values.append(floor_w)
	# 先按最大值等比归一，再下转 float32；整池极小的正权也不归零。
	var largest: float = values.max()
	var weights := PackedFloat32Array()
	for w: float in values:
		weights.append(w / largest)
	var rng := RandomNumberGenerator.new()
	rng.seed = native_seed
	var i := rng.rand_weighted(weights)
	return { "reason": "floor" } if i < 0 or i >= choices.size() else { "pick": choices[i] }


## 排查日志用：按最终权重降序取前 n 个候选（不改动池内顺序）。


# ---------------------------------------------------------------------------
# 私有类型辅助（本模块自备实现，避免跨模块继承耦合）。
# ---------------------------------------------------------------------------
static func _s(v: Variant) -> String:
	if v is String or v is StringName:
		return str(v)
	return ""


static func _num(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


static func _dict(v: Variant) -> Dictionary:
	if v is Dictionary:
		return v
	return {}


static func _list(v: Variant) -> Array:
	if v is Array:
		return v
	if v is PackedStringArray:
		return Array(v)
	return []
