extends RefCounted
## 可编辑样本和读入边界。送进抽签器的卡都已继承 defaults；坏条件不能悄悄变成「无限制」。

const EVENTS := "gensokyo_director_events.json"
const CHARACTERS := "gensokyo_director_characters.json"
const PACKS_DIR := "user://mods/gensokyo_director_packs"
const BUILTIN_PACKS_DIR := "res://mods/gensokyo_director/defaults/event_packs"
const Store = preload("res://mods/gensokyo_director/store.gd")
const TIME_SLOTS := Store.TIME_SLOTS
## v1.2 M1：GameState.SEASONS 的四季名（SPEC 已验）。when.seasons 为硬门控；卡面 season_affinity 为软偏好。
const SEASONS := ["盛夏", "深秋", "寒冬", "早春"]
## v1.4：when 白名单与 Track B 专属卡字段/档位枚举。
const WHEN_KEYS := ["need_met", "ids", "any_tags", "exclude_tags", "locations", "time_slots", "seasons", "outdoor_only",
	"min_affection", "max_affection", "has_promise", "hook_types"]
const RARITY_TIERS := ["common", "uncommon", "rare", "landmark"]
const CADENCE_TIERS := ["short", "medium", "long", "once"]
const EXTRA_FIELDS := ["track", "rarity_tier", "cadence_tier", "max_triggers", "required_co_present", "optional_co_present",
	"reach_mode", "ignore_time_domain", "arrival_chars"]
## v1.5 Wave 1A：角色侧可选黑名单标签（夜间/避世/仅室内）与归属节点。
const DOMAIN_TAGS := ["nocturnal", "reclusive", "indoor_only"]
const POOL := {"stranger_cap": 0.30, "w_floor": Store.W_FLOOR, "idle_share": 0.67, "familiarity_half": 5.0, "familiarity_floor": 0.30}
const CARD := {"type": "visitor_arrival", "enabled": true, "base_weight": 24.0, "salience": 10,
	"cooldown_mins": 90, "base_turns": 5.0, "when": {}, "weight_modifiers": [], "appointment": false,
	"encounter": "purposeful"}
const CARDS := [
	{"id": "aya_interview", "title": "风里的速记本", "base_turns": 3, "when": {"ids": ["char_aya_th09"]},
		"director_note": "{char_name}用扇骨压住翻飞的速记页，想把眼前的一件小事问清楚。让她先问一个主角确实能回答的问题。"},
	{"id": "market_bell", "title": "隔街收摊铃", "type": "offstage", "appointment": true,
		"director_note": "第一声铃清楚，第二声已经散在街声里。有人听见集市快收摊了；去不去、要不要改天再来，留给你。"},
	{"id": "borrow_a_cup", "title": "借个杯子", "director_note": "{char_name}提着一小包茶叶，却少带了一个杯子。让她从借杯这件小事开口，不预设你一定愿意留她喝茶。"},
	{"id": "return_message", "title": "顺路带话", "base_turns": 2, "appointment": true,
		"weight_modifiers": [{"if_tag": "正事", "op": "add", "val": 5}],
		"director_note": "{char_name}路过时稍停一步，捎来一句与此地日常有关的口信。不虚构旧约，不替你答应新的差事。"},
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

static func _slots(v: Variant) -> bool:
	return v is Array and not v.is_empty() and v.all(func(t: Variant) -> bool: return t in TIME_SLOTS)

static func _seasons(v: Variant) -> bool:
	return v is Array and not v.is_empty() and v.all(func(t: Variant) -> bool: return t in SEASONS)

static func _valid_card(c: Dictionary) -> bool:
	if not identifier(c.get("id")) or c.type not in ["visitor_arrival", "offstage"] or not c.enabled is bool or not c.appointment is bool:
		return false
	if c.get("encounter", "purposeful") not in ["casual", "purposeful", "special"]:
		return false
	if not c.get("director_note") is String or c.director_note.strip_edges().is_empty() or not c.get("title", "") is String:
		return false
	for k: String in ["base_weight", "salience", "cooldown_mins", "base_turns"]:
		if not finite(c[k]) or absf(c[k]) > 1000000:
			return false
	if c.cooldown_mins < 0 or c.cooldown_mins != floor(c.cooldown_mins) or c.base_turns < 0 or not c.when is Dictionary:
		return false
	if not _only(c.when, WHEN_KEYS) or not c.when.get("need_met", false) is bool:
		return false
	if not c.when.get("outdoor_only", false) is bool:
		return false
	if (c.when.has("seasons") and not _seasons(c.when.seasons)) or (c.has("season_affinity") and not _seasons(c.season_affinity)):
		return false
	if not c.get("allow_culprit", false) is bool:
		return false
	# v1.5 Wave 1A：反应卡追踪语义与破例字段（均为可选）。
	if c.has("reach_mode") and c.reach_mode not in ["local_only", "pursue"]:
		return false
	if c.has("ignore_time_domain") and not c.ignore_time_domain is bool:
		return false
	if c.has("arrival_chars") and not _strings(c.arrival_chars, true):
		return false
	if (c.has("time_slots") and not _slots(c.time_slots)) or (c.when.has("time_slots") and not _slots(c.when.time_slots)):
		return false
	for k: String in ["ids", "any_tags", "exclude_tags", "locations"]:
		if c.when.has(k) and not _strings(c.when[k], k == "ids"):
			return false
	for k: String in ["min_affection", "max_affection"]:
		if c.when.has(k) and (not finite(c.when[k]) or absf(float(c.when[k])) > 1000000.0):
			return false
	if c.when.has("has_promise") and not c.when.has_promise is bool:
		return false
	if c.when.has("hook_types") and (not c.when.hook_types is Array or c.when.hook_types.is_empty() or not _strings(c.when.hook_types)):
		return false
	if c.has("track") and c.track not in ["ambient", "signature"]:
		return false
	# rarity_tier / cadence_tier 是 Track B 必填项，缺 track:"signature" 的卡按缺少必填项整卡拒收。
	if (c.has("rarity_tier") or c.has("cadence_tier")) and c.get("track", "") != "signature":
		return false
	if c.has("rarity_tier") and c.rarity_tier not in RARITY_TIERS:
		return false
	if c.has("cadence_tier") and c.cadence_tier not in CADENCE_TIERS:
		return false
	if c.has("max_triggers") and (not finite(c.max_triggers) or c.max_triggers < 0 or c.max_triggers != floor(c.max_triggers) or c.max_triggers > 1000000):
		return false
	for k: String in ["required_co_present", "optional_co_present"]:
		if not c.has(k):
			continue
		if not c[k] is Array or not _strings(c[k], true):
			return false
		var own: Array = c.when.ids if c.when.get("ids") is Array else []
		for x: Variant in c[k]:
			if x in own:
				return false
	if not c.weight_modifiers is Array:
		return false
	for m: Variant in c.weight_modifiers:
		if not m is Dictionary or not _only(m, ["op", "val", "if_tag"]) or m.get("op") not in ["add", "factor"]:
			return false
		if not finite(m.get("val")) or absf(m.val) > 1000000 or not m.get("if_tag", "") is String:
			return false
	if c.get("track", "") == "signature":
		if not c.get("rarity_tier") in RARITY_TIERS or not c.get("cadence_tier") in CADENCE_TIERS:
			return false
		if not c.get("title") is String or c.title.strip_edges().is_empty() or c.title.length() > 24:
			return false
		if not c.get("director_note") is String or c.director_note.length() > 260:
			return false
		var ids: Variant = c.when.get("ids")
		if not ids is Array or ids.size() != 1 or not identifier(ids[0]):
			return false
		if c.when.has("max_affection") and float(c.when.max_affection) < 0.0 and c.get("cadence_tier") != "long":
			return false
	return true

static func _valid_variants(c: Dictionary) -> bool:
	if not c.get("variants", []) is Array:
		return false
	var signature: bool = c.get("track", "") == "signature"
	for entry: Variant in c.get("variants", []):
		if not entry is Dictionary or not entry.get("when", {}) is Dictionary:
			return false
		var cond: Dictionary = entry.get("when", {})
		if not _only(cond, ["time_slots", "has_agenda", "has_memo", "indoor"]) or (cond.has("time_slots") and not _slots(cond.time_slots)):
			return false
		for flag: String in ["has_agenda", "has_memo", "indoor"]:
			if not cond.get(flag, false) is bool:
				return false
		var overrides: Dictionary = entry.duplicate()
		overrides.erase("when")  # 这是变体的条件，不是要替换的卡面门槛。
		if overrides.is_empty() or not _only(overrides, ["title", "director_note", "soft_move"]):
			return false
		if overrides.has("title") and (not overrides.title is String or overrides.title.strip_edges().is_empty() or overrides.title.length() > 24):
			return false
		if overrides.has("director_note") and (not overrides.director_note is String or overrides.director_note.strip_edges().is_empty() or (signature and overrides.director_note.length() > 260)):
			return false
		if overrides.has("soft_move") and not overrides.soft_move is bool:
			return false
	return true

static func _parse_card(raw: Variant, defaults: Dictionary, allowed: Array) -> Dictionary:
	if not raw is Dictionary:
		return {"error":"invalid_card"}
	if not _only(raw, allowed):
		return {"error":"unknown_key"}
	var signature_card: bool = raw.get("track", "") == "signature" or (not raw.has("track") and defaults.get("track", "") == "signature")
	if not signature_card and (raw.has("rarity_tier") or raw.has("cadence_tier")):
		signature_card = true
	if signature_card and (raw.has("base_weight") or raw.has("cooldown_mins")):
		return {"error":"invalid_card"}
	var c := defaults.merged(raw, true)
	if raw.get("when") is Dictionary:
		c.when = defaults.when.merged(raw.when, true)
	if c.has("max_triggers") and finite(c.max_triggers):
		c.max_triggers = int(c.max_triggers)
	if not _valid_card(c) or not _valid_variants(c):
		return {"error":"invalid_card"}
	# 云端写卡面时段，②读 when.time_slots；两处都指定时取交集。
	if c.has("time_slots"):
		var slots: Array = c.time_slots
		if c.when.has("time_slots"):
			slots = slots.filter(func(t: String) -> bool: return t in c.when.time_slots)
			if slots.is_empty():
				return {"error":"invalid_card"}
		c.when = c.when.merged({"time_slots":slots}, true)
	return c

# schema_version 是可选文档元数据；旧表没有版本键也可直接读。
static func events_report(doc: Variant) -> Dictionary:
	if not doc is Dictionary or not doc.get("cards") is Array or not doc.get("defaults", {}) is Dictionary:
		return {"error": "document"}
	var supplied: Dictionary = doc.get("defaults", {})
	var fields := CARD.keys() + ["time_slots", "variants", "season_affinity", "allow_culprit"] + EXTRA_FIELDS
	if not _only(supplied, POOL.keys() + fields):
		return {"error": "document"}
	var pool := POOL.duplicate()
	var defaults := CARD.duplicate(true)
	for k: String in supplied:
		if pool.has(k):
			if not finite(supplied[k]):
				return {"error": "document"}
			pool[k] = supplied[k]
		else:
			defaults[k] = supplied[k]
	if pool.familiarity_half <= 0 or pool.familiarity_floor < 0 or pool.familiarity_floor > 1 or pool.w_floor < 0:
		return {"error": "document"}
	var template := defaults.merged({"id": "defaults", "director_note": "继承项"})
	var probe := template.duplicate(true)
	if probe.get("track", "") == "signature":
		probe.erase("track")
		probe.erase("rarity_tier")
		probe.erase("cadence_tier")
	if not _valid_card(probe) or not _valid_variants(probe):
		return {"error": "document"}
	var cards: Array[Dictionary] = []
	var rejected: Array[Dictionary] = []
	var ids := {}
	var allowed := fields + ["id", "title", "director_note"]
	for i: int in doc.cards.size():
		var raw: Variant = doc.cards[i]
		var c := _parse_card(raw, defaults, allowed)
		if not c.has("error") and not ids.has(c.id):
			ids[c.id] = true
			cards.append(c)
			continue
		var id: String = raw.id if raw is Dictionary and identifier(raw.get("id")) else ""
		rejected.append({"index":i, "id":id, "reason":c.get("error", "duplicate_id")})
	return {"pool": pool, "cards": cards, "rejected": rejected}

static func events(doc: Variant) -> Dictionary:
	var report := events_report(doc)
	# Store 只对文档级错误回退；零张好卡同样是有效的空池。
	return {} if report.has("error") else report

static func _merge_pack_dir(result: Dictionary, positions: Dictionary, dir_path: String, ordinal_state: Array[int], strict_open: bool) -> void:
	if dir_path.is_empty():
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		if strict_open and DirAccess.dir_exists_absolute(dir_path):
			result.rejected.append({"pack":0, "index":-1, "id":"", "reason":"directory"})
		return
	var names := dir.get_files()
	names.sort()
	for name: String in names:
		if not name.ends_with(".json"):
			continue
		ordinal_state[0] += 1
		var ordinal: int = ordinal_state[0]
		var file := FileAccess.open(dir_path.path_join(name), FileAccess.READ)
		var json := JSON.new()
		var pack := events_report(json.data) if file != null and json.parse(file.get_as_text()) == OK else {"error":"document"}
		if pack.has("error"):
			result.rejected.append({"pack":ordinal, "index":-1, "id":"", "reason":"document"})
			continue
		for row: Dictionary in pack.rejected:
			result.rejected.append(row.merged({"pack":ordinal}))
		for card: Dictionary in pack.cards:
			if positions.has(card.id):
				result.cards[positions[card.id]] = card
			else:
				positions[card.id] = result.cards.size()
				result.cards.append(card)

# 主文档控制全局池。包内 defaults 仅用于该包的卡；后加载的有效卡原位覆盖。
# 内置包先合并（缺失静默跳过），外置包后合并（同名卡覆盖内置包，仅外置目录打开失败报错）。
static func load_event_packs(doc: Variant, packs_dir: String = PACKS_DIR, builtin_dir: String = "") -> Dictionary:
	var result := events_report(doc)
	if result.has("error"):
		return result
	var positions := {}
	for i: int in result.cards.size():
		positions[result.cards[i].id] = i
	var ordinal_state: Array[int] = [0]
	_merge_pack_dir(result, positions, builtin_dir, ordinal_state, false)
	_merge_pack_dir(result, positions, packs_dir, ordinal_state, true)
	return result

static func _valid_power_tier(v: Variant) -> bool:
	if v is int:
		return 0 <= int(v) and int(v) <= 5
	if v is float:
		return is_finite(v) and v == floor(v) and 0 <= v and v <= 5
	if v is String:
		var re := RegEx.create_from_string(r"^T\s*(\d{1,2})")
		var m := re.search(v)
		return m != null and 0 <= m.get_string(1).to_int() and m.get_string(1).to_int() <= 5
	return false

static func characters(doc: Variant) -> Dictionary:
	if not doc is Dictionary or not doc.get("characters") is Dictionary or not doc.get("trait_multipliers", {}) is Dictionary:
		return {}
	var traits := TRAITS.merged(doc.get("trait_multipliers", {}), true)
	for tag: Variant in traits:
		if not tag is String or tag.is_empty() or not finite(traits[tag]) or traits[tag] <= 0 or traits[tag] > 1000:
			return {}
	var valid := {}
	for cid: Variant in doc.characters:
		var ex: Variant = doc.characters[cid]
		if not identifier(cid) or not ex is Dictionary or not _only(ex, ["tags", "trait_stay_mult", "enabled", "gender", "close_to", "agenda", "power_tier", "exempt_nodes", "domain_tags", "home_nodes"]) or not _strings(ex.get("tags", [])):
			continue
		if not ex.get("enabled", true) is bool or ex.get("gender", "female") not in ["male", "female"] or not _strings(ex.get("close_to", []), true) or not _strings(ex.get("agenda", [])):
			continue
		if not _strings(ex.get("exempt_nodes", []), true):
			continue
		# v1.5 Wave 1A：可选 domain_tags（夜间/避世/仅室内）与 home_nodes（归属节点标识）。
		var domain: Variant = ex.get("domain_tags", [])
		if not _strings(domain) or (domain as Array).any(func(t: Variant) -> bool: return t not in DOMAIN_TAGS):
			continue
		if not _strings(ex.get("home_nodes", []), true):
			continue
		if ex.has("power_tier") and not _valid_power_tier(ex.power_tier):
			continue
		if ex.get("agenda", []).any(func(item: String) -> bool: return item.length() > 30):
			continue
		if not finite(ex.get("trait_stay_mult", 1)) or ex.get("trait_stay_mult", 1) <= 0 or ex.get("trait_stay_mult", 1) > 1000:
			continue
		valid[cid] = ex
	return {"trait_multipliers": traits, "characters": valid}
