extends RefCounted
## 只收快照、只返回值。无需节点、单例、文件或系统时钟；随机流属于本次调用。

const PACE := {"low": [360, 1], "medium": [180, 2], "high": [90, 3]}
const CHAR_COOLDOWN := 180
const DELTA := 10.0

static func seed_for(s: Dictionary) -> int:
	return hash("%s|%d|%d|%d" % [s.key, s.day, s.mins, s.hist])

static func pace_block(s: Dictionary, next: int, today: int, frequency: String) -> String:
	if s.total < next:
		return "cooldown"
	return "daily_limit" if today >= PACE[frequency][1] else ""

static func familiarity(count: int, half: float = 5.0) -> float:
	return float(count) / (count + half) if count > 0 and half > 0.0 else 0.0

static func tone(known: bool, affection: float, memos: int, deep: int) -> String:
	if not known:
		return "生面孔"
	return "一面之缘" if affection == 0.0 and memos == 0 and deep == 0 else "熟人"

static func stay_budget(base_value: float, trait_mult: float, relation: String) -> float:
	var mult := 1.3 if relation == "熟人" else 0.7 if relation == "生面孔" else 1.0
	return clampf(base_value * trait_mult * mult, 2.0, 8.0)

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

static func _id_char(ch: int) -> bool:
	return ch == 95 or (ch >= 48 and ch <= 57) or (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122)

static func _bounded(text: String, id: String) -> bool:
	var pos := text.find(id)
	while pos >= 0:
		var end := pos + id.length()
		if (pos == 0 or not _id_char(text.unicode_at(pos - 1))) and (end == text.length() or not _id_char(text.unicode_at(end))):
			return true
		pos = text.find(id, end)
	return false

static func hook_bonuses(hooks: Variant, people: Dictionary) -> Dictionary:
	var scores := {}
	if not hooks is Array or hooks.is_empty():
		return scores
	var unique := {}
	var closed := {}
	for raw: Variant in hooks.slice(maxi(0, hooks.size() - 16)):
		if not raw is String:
			continue
		var text: String = raw.strip_edges().to_lower().replace("\t", " ")
		while text.contains("  "):
			text = text.replace("  ", " ")
		var done := false
		for mark: String in ["[x]", "✅", "【完成】", "[完成]", "已完成", "已办结", "已履行", "已兑现", "已解决", "已取消", "已结束"]:
			if mark in text:
				done = true
				text = text.replace(mark, "")
		text = text.strip_edges().lstrip("【】[]（）():： ").rstrip("【】[]（）() ")
		if done:
			closed[text] = true
		elif not text.is_empty():
			unique[text] = true
	for item: String in unique:
		if closed.has(item):
			continue
		var split := item
		for punct: String in ["。", "！", "？", "；", ".", "!", "?", ";"]:
			split = split.replace(punct, "\n")
		var hits := {}
		for sentence: String in split.split("\n", false):
			var owner := ""
			for cid: String in people:
				var full: String = people[cid].name.to_lower()
				if not ((full.length() >= 2 and full != cid.to_lower() and full in sentence) or _bounded(sentence, cid.to_lower())):
					continue
				if not owner.is_empty():
					owner = ""  # 同句多人或重名：不能归到任何一人。
					break
				owner = cid
			if not owner.is_empty():
				hits[owner] = true
		for cid: String in hits:
			scores[cid] = mini(8, int(scores.get(cid, 0)) + 4)
	return scores

static func modified_weight(base_value: float, modifiers: Array, tags: Array) -> float:
	var w := base_value
	for m: Dictionary in modifiers:
		if m.has("if_tag") and m.if_tag not in tags:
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

static func _blocked(s: Dictionary, b: Dictionary, card: Dictionary, cid: String, p: Dictionary) -> String:
	var cond: Dictionary = card.when
	if not card.enabled:
		return "card_disabled"
	if s.total < int(b.card_until.get(card.id, -1)):
		return "card_cooldown"
	if cond.has("locations") and s.location not in cond.locations:
		return "location"
	if not cid.is_empty():
		if cid == s.played or cid in s.companions or s.portraits.has(cid) or cid in s.departed:
			return "cast_excluded"
		if not s.can_arrive or s.reserved.has(cid):
			return "arrival_unavailable"
		if s.total < int(b.char_until.get(cid, -1)):
			return "char_cooldown"
	if cond.has("ids") and cid not in cond.ids:
		return "card_ids"
	if cond.get("need_met", false) and not p.get("known", false):
		return "need_met"
	var tags: Array = p.get("tags", [])
	if cond.has("any_tags") and not cond.any_tags.any(func(t: String) -> bool: return t in tags):
		return "card_tags"
	for t: String in cond.get("exclude_tags", []):
		if t in tags:
			return "card_tags"
	return ""

static func _skip(counts: Dictionary, why: String) -> void:
	counts[why] = 1 + int(counts.get(why, 0))

static func build_pool(s: Dictionary, b: Dictionary, events: Dictionary) -> Dictionary:
	var people: Dictionary = s.people
	var ids := people.keys()
	ids.sort()  # JSON 对象的键顺序不参与抽签。
	var hooks := hook_bonuses(s.get("hooks"), people)
	var options: Dictionary = events.pool
	var candidates: Array[Dictionary] = []
	var skipped := {}
	var highest := -INF
	for card: Dictionary in events.cards:
		# 无署名场外动静只有一张签，不乘以全角色数，不占熟人或生面孔配额。
		var targets: Array = [""] if card.type == "offstage" else ids
		for cid: String in targets:
			var p: Dictionary = people.get(cid, {})
			var why := _blocked(s, b, card, cid, p)
			if not why.is_empty():
				_skip(skipped, why)
				continue
			var f := familiarity(p.get("memos", 0), options.familiarity_half)
			var a: float = p.get("affection", 0.0)
			var met: bool = p.get("known", false)
			var group := "offstage" if cid.is_empty() else "known" if met else "stranger"
			var relation := tone(met, a, p.get("memos", 0), p.get("deep", 0))
			var k: int = b.recent_cast.count(cid)
			var recover := recovery(s.total, int(b.char_until.get(cid, -1)))
			var decay := recover * pow(0.65, k)
			var w: float = card.base_weight
			if not cid.is_empty():
				w *= lerpf(options.familiarity_floor, 1.0, f) * (1.0 + 0.5 * clampf(a / 100.0, -1.0, 1.0))
			w = modified_weight(w + hooks.get(cid, 0), card.weight_modifiers, p.get("tags", [])) * decay
			if w <= 0.0:
				_skip(skipped, "zero_weight")
				continue
			highest = maxf(highest, card.salience)
			candidates.append({"card": card, "cid": cid, "name": p.get("name", ""), "group": group, "tone": relation,
				"negative": a < 0, "f": f, "hooks": hooks.get(cid, 0), "k": k, "recovery": recover, "decay": decay,
				"budget": stay_budget(card.base_turns, p.get("trait_mult", 1.0), relation), "weight": w})
	var known := 0.0
	var strangers := 0.0
	var rows: Array[Dictionary] = []
	for row: Dictionary in candidates:
		if row.card.salience < highest - DELTA:
			_skip(skipped, "salience")
			continue
		rows.append(row)
		if row.group == "known":
			known += row.weight
		elif row.group == "stranger":
			strangers += row.weight
	var cap := maxf(options.stranger_cap, 0.0)
	var scale := minf(1.0, cap * known / strangers) if known > 0 and strangers > 0 else 1.0
	var active := 0.0
	for row: Dictionary in rows:
		if row.group == "stranger":
			row.weight *= scale
		active += row.weight
	var share := clampf(options.idle_share, 0.0, 1.0)
	# share=1 是直接判留白，不创造无穷大的权重。
	var idle := active * share / (1.0 - share) if share < 1.0 else 0.0
	return {"rows": rows, "known": known, "strangers": strangers, "scale": scale, "active": active,
		"idle": idle, "idle_only": share == 1.0, "total": active + idle, "skipped": skipped}

static func draw(pool: Dictionary, native_seed: int, force: bool = false, requested: String = "") -> Dictionary:
	if pool.idle_only:
		return {"reason": "idle_share"}
	var values: Array[float] = []
	var choices: Array[Dictionary] = []
	for row: Dictionary in pool.rows:
		if row.weight > 0 and (not force or requested.is_empty() or row.card.id == requested):
			values.append(row.weight)
			choices.append(row)
	if choices.is_empty():
		return {"reason": "requested_card_ineligible" if force and not requested.is_empty() else "empty_pool"}
	if not force and pool.idle > 0.0:
		values.append(pool.idle)
	# 先按最大值等比归一，再下转 float32；整池极小的正权也不归零。
	var largest: float = values.max()
	var weights := PackedFloat32Array()
	for w: float in values:
		weights.append(w / largest)
	var rng := RandomNumberGenerator.new()
	rng.seed = native_seed
	var i := rng.rand_weighted(weights)
	return {"reason": "idle"} if i < 0 or i >= choices.size() else {"pick": choices[i]}
