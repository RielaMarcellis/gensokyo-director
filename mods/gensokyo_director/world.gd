extends RefCounted
## GameState 只读适配。无角色槽位 API：身份键不含时刻；时刻和历史另作读档游标。

static func identity(gs: Node) -> Dictionary:
	if gs == null or not gs.get("character_created") is bool:
		return {}
	if not gs.get("character_created"):
		return {"key": "", "created": false}
	var parts: Array[String] = []
	for field: String in ["player_name", "played_canon_id", "character_bio"]:
		var v: Variant = gs.get(field)
		if not v is String or (field == "player_name" and v.strip_edges().is_empty()):
			return {}
		parts.append(v)
	# 稳定的本地分槽标识；不把名字、人物小传或对话正文写入账本和日志。
	return {"key": JSON.stringify(parts).md5_text(), "created": true}

static func sample(gs: Node) -> Dictionary:
	var s: Dictionary = identity(gs)
	if s.is_empty() or not s.created:
		return s
	var day: Variant = gs.get("day")
	var mins: Variant = gs.get("time_mins")
	var hist: Variant = gs.get("recent_history")
	var location: Variant = gs.get("current_node")
	var spot: Variant = gs.get("current_sub_spot")
	var cast_ids: Variant = gs.get("active_portraits")
	var companions: Variant = gs.get("companion_ids")
	if not day is int or day < 0 or not mins is int or mins < 0 or mins >= 1440 or not hist is Array:
		return {}
	if not location is String or location.strip_edges().is_empty() or not spot is String or not cast_ids is Dictionary or not companions is Array:
		return {}
	for cid: Variant in companions:
		if not cid is String:
			return {}
	var label: String = location
	if gs.has_method("get_location_display_name"):
		var display: Variant = gs.call("get_location_display_name", location)
		if not display is String:
			return {}
		label += " " + display
	s.merge({"day": day, "mins": mins, "total": day * 1440 + mins, "hist": hist.size(),
		"tail": str(hist.back()) if not hist.is_empty() else "", "history": hist,
		"location": location, "spot": spot, "label": (label + " " + spot).to_lower(),
		"played": gs.get("played_canon_id"), "companions": companions, "portraits": cast_ids})
	return s

static func history_discontinuity(prev: Dictionary, s: Dictionary) -> bool:
	# 仅用于未换区的观测；各地点的历史长度不能直接比较。
	if s.hist < prev.hist or s.day >= prev.day + 2:
		return true
	if prev.hist == 0:
		return false
	# 环形历史满后长度不再增长，上一条若仍在窗口中，仍是正常沿用。
	if str(s.history[int(prev.hist) - 1]) == prev.tail:
		return false
	for entry: Variant in s.history:
		if str(entry) == prev.tail:
			return false
	return true

static func private_scene(s: Dictionary) -> bool:
	for word: String in ["私室", "卧室", "寝室", "闺房", "寝殿", "bedroom", "private_room", "private room"]:
		if word in s.label:
			return true
	return false

static func move_signal(value: Variant) -> bool:
	if value is String:
		return not value.strip_edges().is_empty()
	return value != null and not is_same(value, false)

static func red_line(s: Dictionary, ai: Dictionary) -> String:
	var text: Variant = ai.get("narrative", "")
	if not text is String or text.strip_edges().is_empty():
		return "R2 narrative_empty"
	var lower: String = text.to_lower().replace("’", "'")
	for word: String in ["抱歉，我无法", "抱歉，我不能", "对不起，我不能", "我无法生成", "不能生成", "无法提供", "不能协助", "sorry, i can't", "i can't assist", "i'm sorry, but", "i cannot assist", "i can't help", "i cannot help", "as an ai"]:
		if word in lower:
			return "R2 refusal"
	if ai.get("trigger_danmaku") != null:
		return "R3 danmaku"
	var ending: Variant = ai.get("ending_and_special_triggers", {})
	if not ending is Dictionary:
		return "R4 ending_invalid"
	for k: String in ["is_game_over", "trigger_ending", "trigger_special_scene"]:
		if move_signal(ending.get(k)):
			return "R4 ending_or_special"
	var family: Variant = ai.get("family_updates", {})
	if not family is Dictionary or not is_same(family.get("reproductive_intimacy", false), false) or private_scene(s):
		return "R5 private"
	if s.portraits.size() >= 3:
		return "R6 crowded"
	return ""

# 只在有资格抽签时读人物卡，不把长备忘或人物侧写复制进每帧世界采样。
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const CANON_TAGS := {"char_cirno_th06": ["爱热闹"], "char_eirin_th08": ["忙碌"], "char_aya_th09": ["正事"]}

static func display_name(card: Dictionary, cid: String) -> String:
	var raw: Variant = card.get("name", "")
	if raw is String:
		var full: String = raw.strip_edges().get_slice(" ", 0).get_slice("（", 0).get_slice("(", 0).strip_edges()
		if not full.is_empty():
			return full
	return cid

static func social(gs: Node, db: Node, rules: Dictionary) -> Dictionary:
	if gs == null or db == null or not db.get("characters") is Dictionary:
		return {}
	var met: Variant = gs.get("met_characters")
	var first: Variant = gs.get("first_met_day")
	var affection: Variant = gs.get("affection")
	var memos: Variant = gs.get("char_episodic_memos")
	var deep: Variant = gs.get("char_deep_events")
	if not (met is Array or met is Dictionary) or not first is Dictionary or not affection is Dictionary or not memos is Dictionary or not deep is Dictionary:
		return {}
	var people := {}
	var cards: Dictionary = db.get("characters")
	for cid: Variant in cards:
		if not Content.identifier(cid) or not cards[cid] is Dictionary:
			continue
		var a: Variant = affection.get(cid, 0)
		var memories: Variant = memos.get(cid, [])
		var interactions: Variant = deep.get(cid, 0)
		if not Content.finite(a) or not memories is Array or (not interactions is Array and not Content.finite(interactions)):
			return {}
		var native: Variant = cards[cid].get("tags", [])
		var tags: Array = native.duplicate() if native is Array else []
		var ex: Dictionary = rules.characters.get(cid, {})
		for tag: String in CANON_TAGS.get(cid, []) + ex.get("tags", []):
			if tag not in tags:
				tags.append(tag)
		var trait_mult := 1.0
		for tag: Variant in tags:
			if rules.trait_multipliers.has(tag):
				trait_mult = rules.trait_multipliers[tag]
				break
		people[cid] = {"name": display_name(cards[cid], cid), "known": cid in met or first.has(cid),
			"affection": a, "memos": memories.size(), "deep": interactions.size() if interactions is Array else int(interactions > 0),
			"tags": tags, "trait_mult": ex.get("trait_stay_mult", trait_mult)}
	return {"people": people, "hooks": gs.get("memory_hooks")}
