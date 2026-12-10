extends RefCounted
## 可编辑样本和读入边界。送进抽签器的卡都已继承 defaults；坏条件不能悄悄变成「无限制」。

const EVENTS := "gensokyo_director_events.json"
const CHARACTERS := "gensokyo_director_characters.json"
const POOL := {"stranger_cap": 0.30, "idle_share": 0.15, "familiarity_half": 5.0, "familiarity_floor": 0.30}
const CARD := {"type": "visitor_arrival", "enabled": true, "base_weight": 24.0, "salience": 10,
	"cooldown_mins": 90, "base_turns": 5.0, "when": {}, "weight_modifiers": [], "appointment": false}
const CARDS := [
	{"id": "aya_interview", "title": "风里的速记本", "base_turns": 3, "when": {"ids": ["char_aya_th09"]},
		"director_note": "{char_name}用扇骨压住翻飞的速记页，想把眼前的一件小事问清楚。让她先问一个主角确实能回答的问题。"},
	{"id": "market_bell", "title": "隔街收摊铃", "type": "offstage", "appointment": true,
		"director_note": "第一声铃清楚，第二声已经散在街声里。有人听见集市快收摊了；去不去、要不要改天再来，留给玩家。"},
	{"id": "borrow_a_cup", "title": "借个杯子", "director_note": "{char_name}提着一小包茶叶，却少带了一个杯子。让她从借杯这件小事开口，不预设玩家一定愿意留她喝茶。"},
	{"id": "return_message", "title": "顺路带话", "base_turns": 2, "appointment": true,
		"weight_modifiers": [{"if_tag": "正事", "op": "add", "val": 5}],
		"director_note": "{char_name}路过时稍停一步，捎来一句与此地日常有关的口信。不虚构旧约，不替玩家答应新的差事。"},
]
const TRAITS := {"忙碌": 0.7, "正事": 0.7, "爱热闹": 1.5}
const EXCEPTIONS := {
	"char_cirno_th06": {"tags": ["爱热闹"]},
	"char_eirin_th08": {"tags": ["忙碌"]},
	"char_aya_th09": {"tags": ["正事"]},
}

static func sample_events() -> Dictionary:
	var defaults := POOL.duplicate(true)
	defaults.merge(CARD.duplicate(true))
	return {"defaults": defaults, "cards": CARDS.duplicate(true)}

static func sample_characters() -> Dictionary:
	return {"trait_multipliers": TRAITS.duplicate(), "characters": EXCEPTIONS.duplicate(true)}

static func finite(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))

static func identifier(v: Variant) -> bool:
	return v is String and v.length() <= 64 and v.is_valid_ascii_identifier()

static func _strings(v: Variant, ids: bool = false) -> bool:
	if not v is Array:
		return false
	for x: Variant in v:
		if not x is String or x.strip_edges().is_empty() or (ids and not identifier(x)):
			return false
	return true

static func _only(d: Dictionary, allowed: Array) -> bool:
	for k: Variant in d:
		if k not in allowed:
			return false
	return true

static func _valid_card(c: Dictionary) -> bool:
	if not identifier(c.get("id")) or c.type not in ["visitor_arrival", "offstage"] or not c.enabled is bool or not c.appointment is bool:
		return false
	if not c.get("director_note") is String or c.director_note.strip_edges().is_empty() or not c.get("title", "") is String:
		return false
	for k: String in ["base_weight", "salience", "cooldown_mins", "base_turns"]:
		if not finite(c[k]) or absf(c[k]) > 1000000:
			return false
	if c.cooldown_mins < 0 or c.cooldown_mins != floor(c.cooldown_mins) or c.base_turns < 0 or not c.when is Dictionary:
		return false
	if not _only(c.when, ["need_met", "ids", "any_tags", "exclude_tags", "locations"]) or not c.when.get("need_met", false) is bool:
		return false
	for k: String in ["ids", "any_tags", "exclude_tags", "locations"]:
		if c.when.has(k) and not _strings(c.when[k], k == "ids"):
			return false
	if not c.weight_modifiers is Array:
		return false
	for m: Variant in c.weight_modifiers:
		if not m is Dictionary or not _only(m, ["op", "val", "if_tag"]) or m.get("op") not in ["add", "factor"]:
			return false
		if not finite(m.get("val")) or absf(m.val) > 1000000 or not m.get("if_tag", "") is String:
			return false
	return true

static func events(doc: Variant) -> Dictionary:
	if not doc is Dictionary or not doc.get("cards") is Array or not doc.get("defaults", {}) is Dictionary:
		return {}
	var supplied: Dictionary = doc.get("defaults", {})
	if not _only(supplied, POOL.keys() + CARD.keys()):
		return {}
	var pool := POOL.duplicate()
	var defaults := CARD.duplicate(true)
	for k: String in supplied:
		if pool.has(k):
			if not finite(supplied[k]):
				return {}
			pool[k] = supplied[k]
		else:
			defaults[k] = supplied[k]
	if pool.familiarity_half <= 0 or pool.familiarity_floor < 0 or pool.familiarity_floor > 1:
		return {}
	if not _valid_card(defaults.merged({"id": "defaults", "director_note": "继承项"})):
		return {}
	var cards: Array[Dictionary] = []
	var ids := {}
	for raw: Variant in doc.cards:
		if not raw is Dictionary or not _only(raw, CARD.keys() + ["id", "title", "director_note"]):
			return {}
		var c := defaults.merged(raw, true)
		if raw.get("when") is Dictionary:
			c.when = defaults.when.merged(raw.when, true)
		if not _valid_card(c) or ids.has(c.id):
			return {}
		ids[c.id] = true
		cards.append(c)
	# 空数组也是有效配置：玩家可以有意停用全部卡。
	return {"pool": pool, "cards": cards}

static func characters(doc: Variant) -> Dictionary:
	if not doc is Dictionary or not doc.get("characters") is Dictionary or not doc.get("trait_multipliers", {}) is Dictionary:
		return {}
	var traits := TRAITS.merged(doc.get("trait_multipliers", {}), true)
	for tag: Variant in traits:
		if not tag is String or tag.is_empty() or not finite(traits[tag]) or traits[tag] <= 0 or traits[tag] > 1000:
			return {}
	for cid: Variant in doc.characters:
		var ex: Variant = doc.characters[cid]
		if not identifier(cid) or not ex is Dictionary or not _only(ex, ["tags", "trait_stay_mult"]) or not _strings(ex.get("tags", [])):
			return {}
		if not finite(ex.get("trait_stay_mult", 1)) or ex.get("trait_stay_mult", 1) <= 0 or ex.get("trait_stay_mult", 1) > 1000:
			return {}
	return {"trait_multipliers": traits, "characters": doc.characters}
