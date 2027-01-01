extends RefCounted
## 可编辑样本和读入边界。送进抽签器的卡都已继承 defaults；坏条件不能悄悄变成「无限制」。

const EVENTS := "gensokyo_director_events.json"
const CHARACTERS := "gensokyo_director_characters.json"
const PACKS_DIR := "user://mods/gensokyo_director_packs"
const OVERRIDES_FILE := "gensokyo_director_overrides.json"
const Persist = preload("res://mods/gensokyo_director/director_persist.gd")
const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const BUILTIN_PACKS_DIR := Defaults.BUILTIN_PACKS_DIR

static var _validation_warnings: Array[String] = []

const POOL := {
	"stranger_cap": 0.30,
	"w_floor": Defaults.W_FLOOR,
	"idle_share": 0.67,
	"familiarity_half": 5.0,
	"familiarity_floor": 0.30,
}
const CARD := {"type": "visitor_arrival", "enabled": true, "base_weight": 24.0, "salience": 10,
	"cooldown_mins": 90, "base_turns": 5.0, "when": {}, "weight_modifiers": [], "appointment": false,
	"encounter": "purposeful"}
const CARDS := [
	{"id": "aya_interview", "title": "风里的速记本", "base_turns": 3, "when": { "ids": ["char_aya_th09"] },
		"director_note": "{char_name}用扇骨压住翻飞的速记页，想把眼前的一件小事问清楚。让她先问一个主角确实能回答的问题。"},
	{"id": "market_bell", "title": "隔街收摊铃", "type": "offstage", "appointment": true,
		"director_note": "第一声铃清楚，第二声已经散在街声里。有人听见集市快收摊了；去不去、要不要改天再来，留给你。"},
	{ "id": "borrow_a_cup", "title": "借个杯子", "director_note": "{char_name}提着一小包茶叶，却少带了一个杯子。让她从借杯这件小事开口，不预设你一定愿意留她喝茶。" },
	{"id": "return_message", "title": "顺路带话", "base_turns": 2, "appointment": true,
		"weight_modifiers": [{ "if_tag": "正事", "op": "add", "val": 5 }],
		"director_note": "{char_name}路过时稍停一步，捎来一句与此地日常有关的口信。不虚构旧约，不替你答应新的差事。"},
]
const TRAITS := { "忙碌": 0.7, "正事": 0.7, "爱热闹": 1.5 }
const EXCEPTIONS := {
	"char_cirno_th06": { "tags": ["爱热闹"] },
	"char_eirin_th08": { "tags": ["忙碌"] },
	"char_aya_th09": { "tags": ["正事"] },
}


static func sample_events() -> Dictionary:
	var defaults := POOL.duplicate(true)
	defaults.merge(CARD.duplicate(true))
	return { "defaults": defaults, "cards": CARDS.duplicate(true) }


static func sample_characters() -> Dictionary:
	return { "trait_multipliers": TRAITS.duplicate(), "characters": EXCEPTIONS.duplicate(true) }


static func finite(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


static func identifier(v: Variant) -> bool:
	if not v is String:
		return false
	var s: String = v
	return s.length() <= 64 and s.is_valid_ascii_identifier()


static func _strings(v: Variant, ids: bool = false) -> bool:
	if not v is Array:
		return false
	for x: Variant in (v as Array):
		if not x is String or (x as String).strip_edges().is_empty() or (ids and not identifier(x)):
			return false
	return true


static func clear_validation_warnings() -> void:
	_validation_warnings.clear()


static func get_validation_warnings() -> Array[String]:
	return _validation_warnings.duplicate()


static func _warn(field: String, value: Variant) -> void:
	if OS.is_debug_build():
		var message := "内容校验 %s：未登记或非法值 %s" % [field, value]
		_validation_warnings.append(message)
		push_warning(message)


static func _only(d: Dictionary, key: String) -> bool:
	var allowed := Defaults.vocab_list(key)
	var valid := true
	for k: Variant in d:
		if k not in allowed:
			_warn(key, k)
			valid = false
	return valid


static func _word(value: Variant, key: String, declared: Dictionary = {}) -> bool:
	var well_formed := value is String and not (value as String).strip_edges().is_empty()
	if well_formed and (value in Defaults.vocab_list(key) or declared.has(value)):
		return true
	_warn(key, value)
	# 外部钩子和自定义特征按原词匹配：未登记要提示，但不能删掉筛选条件或整张卡。
	return well_formed and (key == "hook_types" or key == "trait_tags")


static func _words(values: Variant, key: String, allow_empty: bool = false, declared: Dictionary = {}) -> bool:
	if not values is Array or (not allow_empty and (values as Array).is_empty()):
		_warn(key, values)
		return false
	var valid := true
	for value: Variant in values:
		if not _word(value, key, declared):
			valid = false
	return valid


static func _valid_affinity(value: Variant) -> bool:
	# 旧卡使用季节数组；新版底本允许按季节声明有限倍率。
	if not value is Dictionary:
		return _words(value, "seasons")
	var valid := _only(value, "seasons")
	for season: Variant in value:
		if not finite(value[season]):
			_warn("season_affinity.%s" % season, value[season])
			valid = false
	return valid


const CARD_ENUMS := {
	"type": "card_types", "encounter": "encounters", "reach_mode": "reach_modes",
	"track": "tracks", "rarity_tier": "rarity_tiers", "cadence_tier": "cadence_tiers",
}


static func _valid_card(c: Dictionary) -> bool:
	var valid := true
	for field: String in CARD_ENUMS:
		if c.has(field) and not _word(c[field], CARD_ENUMS[field]):
			valid = false
	if (not valid
			or not identifier(c.get("id"))
			or not c.has("type")
			or not c.enabled is bool
			or not c.appointment is bool):
		return false
	var raw_note: Variant = c.get("director_note")
	if (not raw_note is String
			or (raw_note as String).strip_edges().is_empty()
			or not c.get("title", "") is String):
		return false
	var sig_no_cd: bool = c.get("track", "") == "signature" and not c.has("cooldown_mins")
	for k: String in ["base_weight", "salience", "cooldown_mins", "base_turns"]:
		if k == "cooldown_mins" and sig_no_cd:
			continue
		var v: Variant = c.get(k)
		if not finite(v) or absf(float(v)) > 1_000_000:
			return false
	var raw_when: Variant = c.get("when")
	if ((not sig_no_cd and (float(c.get("cooldown_mins", -1)) < 0 or float(c.get("cooldown_mins", -1)) != floor(float(c.get("cooldown_mins", -1)))))
			or float(c.get("base_turns", -1)) < 0
			or not raw_when is Dictionary):
		return false
	var when_d: Dictionary = raw_when
	if not _only(when_d, "when_keys") or not when_d.get("need_met", false) is bool:
		return false
	if not when_d.get("outdoor_only", false) is bool:
		return false
	if ((when_d.has("seasons") and not _words(when_d.seasons, "seasons"))
			or (c.has("season_affinity") and not _valid_affinity(c.season_affinity))):
		return false
	if not c.get("allow_culprit", false) is bool:
		return false
	# v1.5 Wave 1A：反应卡追踪语义与破例字段（均为可选）。
	if c.has("ignore_time_domain") and not c.ignore_time_domain is bool:
		return false
	if c.has("arrival_chars") and not _strings(c.arrival_chars, true):
		return false
	if ((c.has("time_slots") and not _words(c.time_slots, "time_slots"))
			or (when_d.has("time_slots") and not _words(when_d.time_slots, "time_slots"))):
		return false
	for field: String in ["any_tags", "exclude_tags"]:
		if when_d.has(field) and not _words(when_d[field], "trait_tags", true):
			return false
	for k: String in ["ids", "locations"]:
		if when_d.has(k) and not _strings(when_d[k], k == "ids"):
			return false
	for k: String in ["min_affection", "max_affection"]:
		if when_d.has(k) and (not finite(when_d[k]) or absf(float(when_d[k])) > 1_000_000.0):
			return false
	if when_d.has("has_promise") and not when_d.has_promise is bool:
		return false
	if when_d.has("hook_types") and not _words(when_d.hook_types, "hook_types"):
		return false
	# rarity_tier / cadence_tier 是 Track B 必填项，缺 track:"signature" 的卡按缺少必填项整卡拒收。
	if (c.has("rarity_tier") or c.has("cadence_tier")) and c.get("track", "") != "signature":
		return false
	if (c.has("max_triggers")
			and (not finite(c.max_triggers) or c.max_triggers < 0 or c.max_triggers != floor(c.max_triggers) or c.max_triggers > 1_000_000)):
		return false
	for k: String in ["required_co_present", "optional_co_present"]:
		if not c.has(k):
			continue
		if not c[k] is Array or not _strings(c[k], true):
			return false
		var own: Array = when_d.ids if when_d.get("ids") is Array else []
		for x: Variant in c[k]:
			if x in own:
				return false
	if not c.weight_modifiers is Array:
		return false
	for m: Variant in c.weight_modifiers:
		if not m is Dictionary:
			return false
		var md: Dictionary = m
		if not _only(md, "weight_modifier_keys") or not _word(md.get("op"), "weight_modifier_ops"):
			return false
		if md.has("if_tag"):
			_word(md.if_tag, "trait_tags")
		if not finite(md.get("val")) or absf(float(md.val)) > 1_000_000 or not md.get("if_tag", "") is String:
			return false
	if c.get("track", "") == "signature":
		if not c.has("rarity_tier") or not c.has("cadence_tier"):
			return false
		var raw_title: Variant = c.get("title")
		if (not raw_title is String
				or (raw_title as String).strip_edges().is_empty()
				or (raw_title as String).length() > 24):
			return false
		if not raw_note is String or (raw_note as String).length() > 260:
			return false
		var ids: Variant = when_d.get("ids")
		if not ids is Array or (ids as Array).size() != 1 or not identifier((ids as Array)[0]):
			return false
		if when_d.has("max_affection") and float(when_d.max_affection) < 0.0 and c.get("cadence_tier") != "long":
			return false
	return true


static func _valid_variants(c: Dictionary) -> bool:
	if not c.get("variants", []) is Array:
		return false
	var signature: bool = c.get("track", "") == "signature"
	for entry: Variant in c.get("variants", []):
		if not entry is Dictionary:
			return false
		var ed: Dictionary = entry
		if not _only(ed, "variant_keys") or not ed.get("when", {}) is Dictionary:
			return false
		var cond: Dictionary = ed.get("when", {})
		if not _only(
			cond,
			"variant_when_keys",
		) or (cond.has("time_slots") and not _words(cond.time_slots, "time_slots")):
			return false
		for flag: String in ["has_agenda", "has_memo", "indoor"]:
			if not cond.get(flag, false) is bool:
				return false
		var overrides: Dictionary = ed.duplicate()
		overrides.erase("when")  # 这是变体的条件，不是要替换的卡面门槛。
		if overrides.is_empty():
			return false
		if overrides.has("title"):
			var ot: Variant = overrides.title
			if not ot is String or (ot as String).strip_edges().is_empty() or (ot as String).length() > 24:
				return false
		if overrides.has("director_note"):
			var on: Variant = overrides.director_note
			if (not on is String
					or (on as String).strip_edges().is_empty()
					or (signature and (on as String).length() > 260)):
				return false
		if overrides.has("soft_move") and not overrides.soft_move is bool:
			return false
	return true


static func _parse_card(raw: Variant, defaults: Dictionary) -> Dictionary:
	if not raw is Dictionary:
		return { "error": "invalid_card" }
	var raw_d: Dictionary = raw
	if not _only(raw_d, "card_keys"):
		return { "error": "unknown_key" }
	var signature_card: bool = raw_d.get(
		"track",
		"",
	) == "signature" or (not raw_d.has("track") and defaults.get("track", "") == "signature")
	if not signature_card and (raw_d.has("rarity_tier") or raw_d.has("cadence_tier")):
		signature_card = true
	if signature_card and (raw_d.has("base_weight") or raw_d.has("cooldown_mins")):
		return { "error": "invalid_card" }
	var c := defaults.merged(raw_d, true)
	if raw_d.get("when") is Dictionary:
		c.when = (defaults.when as Dictionary).merged(raw_d.when, true)
	if c.has("max_triggers") and finite(c.max_triggers):
		c.max_triggers = int(c.max_triggers)
	if not _valid_card(c) or not _valid_variants(c):
		return { "error": "invalid_card" }
	# 云端写卡面时段，②读 when.time_slots；两处都指定时取交集。
	if c.has("time_slots"):
		var slots: Array = c.time_slots
		var cw: Dictionary = c.when
		if cw.has("time_slots"):
			slots = slots.filter(func(t: String) -> bool: return t in cw.time_slots)
			if slots.is_empty():
				return { "error": "invalid_card" }
		c.when = cw.merged({ "time_slots": slots }, true)
	# v1.6 Phase 2 Fix2：签名卡（或声明 cadence_tier 的卡）不继承默认继承链注入的 cooldown_mins，
	# 冷却一律由 cadence_tier（short/medium/long/once）经 opts.track_b.cadence_cooldown_mins 现算，
	# 避免默认 90 分钟污染卡面定义、误覆盖 once 等终身限次语义。
	if signature_card:
		c.erase("cooldown_mins")
	return c


# schema_version 是可选文档元数据；旧表没有版本键也可直接读。
static func events_report(doc: Variant) -> Dictionary:
	if not doc is Dictionary:
		return { "error": "document" }
	var doc_d: Dictionary = doc
	if not doc_d.get("cards") is Array or not doc_d.get("defaults", {}) is Dictionary:
		return { "error": "document" }
	var supplied: Dictionary = doc_d.get("defaults", {})
	_only(doc_d, "pack_keys")
	if doc_d.has("track"):
		_word(doc_d.track, "tracks")
	if not _only(supplied, "defaults_keys"):
		return { "error": "document" }
	var pool := POOL.duplicate()
	var defaults := CARD.duplicate(true)
	for k: String in supplied:
		if pool.has(k):
			if not finite(supplied[k]):
				return { "error": "document" }
			pool[k] = supplied[k]
		else:
			defaults[k] = supplied[k]
	if pool.familiarity_half <= 0 or pool.familiarity_floor < 0 or pool.familiarity_floor > 1 or pool.w_floor < 0:
		return { "error": "document" }
	var template := defaults.merged({ "id": "defaults", "director_note": "继承项" })
	var probe := template.duplicate(true)
	if probe.get("track", "") == "signature":
		probe.erase("track")
		probe.erase("rarity_tier")
		probe.erase("cadence_tier")
	if not _valid_card(probe) or not _valid_variants(probe):
		return { "error": "document" }
	var cards: Array[Dictionary] = []
	var rejected: Array[Dictionary] = []
	var ids := {}
	var doc_cards: Array = doc_d.cards
	for i: int in doc_cards.size():
		var raw: Variant = doc_cards[i]
		var c := _parse_card(raw, defaults)
		if not c.has("error") and not ids.has(c.id):
			ids[c.id] = true
			cards.append(c)
			continue
		var id: String = (raw as Dictionary).id if raw is Dictionary and identifier((raw as Dictionary).get("id")) else ""
		rejected.append({ "index": i, "id": id, "reason": c.get("error", "duplicate_id") })
	return { "pool": pool, "cards": cards, "rejected": rejected }


static func events(doc: Variant) -> Dictionary:
	var report := events_report(doc)
	# Store 只对文档级错误回退；零张好卡同样是有效的空池。
	return {} if report.has("error") else report


static func _merge_pack_dir(
	result: Dictionary,
	positions: Dictionary,
	dir_path: String,
	ordinal_state: Array[int],
	strict_open: bool,
	logger: Callable = Callable(),
) -> void:
	if dir_path.is_empty():
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		if strict_open and DirAccess.dir_exists_absolute(dir_path):
			(result.rejected as Array).append({ "pack": 0, "index": -1, "id": "", "reason": "directory" })
		return
	var names := dir.get_files()
	names.sort()
	var json := JSON.new()
	for name: String in names:
		if not name.ends_with(".json"):
			continue
		var file := FileAccess.open(dir_path.path_join(name), FileAccess.READ)
		var raw: Variant = json.data if file != null and json.parse(file.get_as_text()) == OK else null
		if raw is Dictionary:
			var document: Dictionary = raw
			if not document.has("cards") and (document.has("characters") or document.has("disabled_characters")):
				continue
		ordinal_state[0] += 1
		var ordinal: int = ordinal_state[0]
		var pack := events_report(raw)
		if pack.has("error"):
			(result.rejected as Array).append({ "pack": ordinal, "index": -1, "id": "", "reason": "document" })
			continue
		for row: Dictionary in pack.rejected:
			(result.rejected as Array).append(row.merged({ "pack": ordinal }))
		for card: Dictionary in pack.cards:
			if positions.has(card.id):
				result.cards[positions[card.id]] = card
				# Level 2 外挂包同名 card_id 覆写：记明确诊断日志（仅记录 ID 与文件名，不含正文）。
				if strict_open and logger.is_valid():
					logger.call("pack_override card=%s source=%s" % [card.id, name])
			else:
				positions[card.id] = (result.cards as Array).size()
				(result.cards as Array).append(card)


# 主文档控制全局池。包内 defaults 仅用于该包的卡；后加载的有效卡原位覆盖。
# 内置包先合并（缺失静默跳过），外置包后合并（同名卡覆盖内置包，仅外置目录打开失败报错）。
static func load_event_packs(
	doc: Variant,
	packs_dir: String = PACKS_DIR,
	builtin_dir: String = "",
	logger: Callable = Callable(),
) -> Dictionary:
	var result := events_report(doc)
	if result.has("error"):
		return result
	var positions := {}
	var res_cards: Array = result.cards
	for i: int in res_cards.size():
		positions[res_cards[i].id] = i
	var ordinal_state: Array[int] = [0]
	_merge_pack_dir(result, positions, builtin_dir, ordinal_state, false, logger)
	_merge_pack_dir(result, positions, packs_dir, ordinal_state, true, logger)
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
	if not doc is Dictionary:
		return {}
	var doc_d: Dictionary = doc
	if (not doc_d.get("characters") is Dictionary
			or not doc_d.get("trait_multipliers", {}) is Dictionary):
		return {}
	_only(doc_d, "characters_doc_keys")
	# 仅本表显式声明且通过倍率校验的特征有效，不把保底 TRAITS 扩散到其他表。
	var declared: Dictionary = doc_d.get("trait_multipliers", {})
	var traits := TRAITS.merged(declared, true)
	for tag: Variant in traits:
		if (not tag is String
				or (tag as String).is_empty()
				or not finite(traits[tag])
				or traits[tag] <= 0
				or traits[tag] > 1000):
			return {}
	var valid := {}
	var doc_chars: Dictionary = doc_d.characters
	for cid: Variant in doc_chars:
		var ex_v: Variant = doc_chars[cid]
		if not identifier(cid) or not ex_v is Dictionary:
			continue
		var ex: Dictionary = ex_v
		var tag_ok := _words(ex.get("tags", []), "trait_tags", true, declared)
		var domain_ok := _words(ex.get("domain_tags", []), "domain_tags", true)
		if not _only(ex, "character_entry_keys") or not tag_ok or not domain_ok:
			continue
		if not ex.get(
			"enabled",
			true,
		) is bool or ex.get(
			"gender",
			"female",
		) not in ["male", "female"] or not _strings(ex.get("close_to", []), true) or not _strings(ex.get("agenda", [])):
			continue
		if not _strings(ex.get("exempt_nodes", []), true):
			continue
		# v1.5 Wave 1A：可选 domain_tags（夜间/避世/仅室内）与 home_nodes（归属节点标识）。
		if not _strings(ex.get("home_nodes", []), true):
			continue
		if ex.has("power_tier") and not _valid_power_tier(ex.power_tier):
			continue
		if (ex.get("agenda", []) as Array).any(func(item: String) -> bool: return item.length() > 30):
			continue
		if (not finite(ex.get("trait_stay_mult", 1))
				or ex.get("trait_stay_mult", 1) <= 0
				or ex.get("trait_stay_mult", 1) > 1000):
			continue
		valid[cid] = ex
	var out := { "trait_multipliers": traits, "characters": valid }
	var dis: Array = _ids(doc_d.get("disabled_characters"))
	if not dis.is_empty():
		out["disabled_characters"] = dis
	return out


## Store 的角色表已叠过本地差量，不能用合并后的键集判定是否由底本登记。
## 来源只保存在运行期，不把适配页状态塞进角色 JSON 或 CharProfile。
class CharacterLayers extends RefCounted:
	var characters: Dictionary = {}
	var explicit_ids: Dictionary = {}
	var disabled_characters: Array = []
	var overrides: Dictionary = {}
	var trait_multipliers: Dictionary = {}


static var _override_text: String = ""
static var _override_doc: Dictionary = {}
static var _builtin_doc: Dictionary = {}
static var _builtin_packs: Array[Dictionary] = []
static var _external_texts: Dictionary = {}
static var _external_packs: Array[Dictionary] = []


static func invalidate_character_cache() -> void:
	_override_text = ""
	_override_doc = {}
	_builtin_doc = {}
	_builtin_packs = []
	_external_texts = {}
	_external_packs = []


## 每次按原文判变，避免覆盖玩家或其他工具刚写入的非角色字段。
## 不存在与损坏必须区分：损坏的原件不可当作空文档覆盖。
static func _read_override_doc(io: Persist) -> Variant:
	if not io.exists(OVERRIDES_FILE):
		return {}
	var source := io.read_text(OVERRIDES_FILE)
	if source.is_empty():
		return null
	if source != _override_text:
		var parsed: Variant = io.decode(source)
		if not parsed is Dictionary:
			return null
		_override_doc = parsed
		_override_text = source
	return _override_doc


static func _character_patches(doc: Variant) -> Dictionary:
	if doc is Dictionary:
		var root: Dictionary = doc
		var rows: Variant = root.get("characters", {})
		if rows is Dictionary:
			var table: Dictionary = rows
			return table.duplicate(true)
	push_warning("角色覆写读取失败，保留原文件")
	return {}


static func read_character_overrides() -> Dictionary:
	return _character_patches(_read_override_doc(Persist.new()))


static func is_adapter_id(cid: Variant) -> bool:
	return identifier(cid) and str(cid).begins_with("char_")


## 只接受已确认的适配差量。整批先验后写，[] 是显式清空；拒绝把错误输入解释成清空。
static func save_character_overrides(
	patches: Dictionary,
	valid_cids: Array,
	all_valid_cids: Array = [],
) -> Dictionary:
	if patches.is_empty():
		return { "ok": false, "error": "没有可保存的角色" }
	var clean: Dictionary = {}
	for cid: Variant in patches:
		if not is_adapter_id(cid) or cid not in valid_cids or not patches[cid] is Dictionary:
			return { "ok": false, "error": "角色无效或已卸载" }
		var patch: Dictionary = patches[cid]
		if patch.is_empty():
			return { "ok": false, "error": "角色缺少可保存字段" }
		var row: Dictionary = {}
		for field: Variant in patch:
			if not field is String or field not in ["tags", "domain_tags", "close_to", "agenda"] or not patch[field] is Array:
				return { "ok": false, "error": "仅可保存性格、出行限制、熟人关系和日常近况数组" }
			var values: Array = patch[field]
			if field == "tags" or field == "domain_tags":
				var allowed := Defaults.vocab_list("trait_tags" if field == "tags" else "domain_tags")
				var tags: Array[String] = []
				for tag: Variant in values:
					if not tag is String or tag not in allowed:
						return { "ok": false, "error": "标签不在词典中" }
					if tag not in tags:
						tags.append(tag)
				row[field] = tags
			elif field == "close_to":
				var close_ids: Array[String] = []
				for item: Variant in values:
					if not item is String:
						return { "ok": false, "error": "熟人关系包含非字符串 ID" }
					var target := (item as String).strip_edges()
					if (not identifier(target)
							or target == str(cid)
							or (not all_valid_cids.is_empty() and target not in all_valid_cids)):
						return { "ok": false, "error": "熟人关系包含无效或自身角色 ID" }
					if target not in close_ids:
						close_ids.append(target)
				row[field] = close_ids
			elif field == "agenda":
				var items: Array[String] = []
				for item: Variant in values:
					if not item is String:
						return { "ok": false, "error": "日常近况包含非字符串内容" }
					var clean_item := (item as String).strip_edges()
					if clean_item.is_empty():
						return { "ok": false, "error": "日常近况包含空内容" }
					if clean_item.length() > Defaults.ADAPTER_AGENDA_MAX_LEN:
						return { "ok": false, "error": "日常近况单条不能超过 %d 字" % Defaults.ADAPTER_AGENDA_MAX_LEN }
					if clean_item not in items:
						items.append(clean_item)
				if items.size() > Defaults.ADAPTER_AGENDA_MAX_ITEMS:
					return { "ok": false, "error": "日常近况最多保留 %d 条" % Defaults.ADAPTER_AGENDA_MAX_ITEMS }
				row[field] = items
		clean[cid] = row
	return _write_character_delta(clean, "")


static func clear_character_override(cid: String) -> Dictionary:
	if not is_adapter_id(cid):
		return { "ok": false, "error": "角色 ID 无效" }
	return _write_character_delta({}, cid)


static func _write_character_delta(patches: Dictionary, remove_id: String) -> Dictionary:
	var io := Persist.new()
	var source: Variant = _read_override_doc(io)
	var invalid := { "ok": false, "error": "覆写格式损坏，未覆盖原文件" }
	if not source is Dictionary:
		return invalid
	var doc: Dictionary = source
	var raw: Variant = doc.get("characters", {})
	if not raw is Dictionary:
		return invalid
	var original: Dictionary = raw
	var rows := original.duplicate()
	if not remove_id.is_empty():
		rows.erase(remove_id)
	for cid: String in patches:
		var current: Variant = original.get(cid, {})
		if not current is Dictionary or not patches[cid] is Dictionary:
			return invalid
		var row: Dictionary = current
		rows[cid] = row.merged(patches[cid], true)
	if rows == original:
		return { "ok": true }
	var updated := doc.duplicate()
	updated["characters"] = rows
	if not io.write(OVERRIDES_FILE, JSON.stringify(updated, "\t", true, true) + "\n"):
		return { "ok": false, "error": "写入角色覆写失败" }
	invalidate_character_cache()
	return { "ok": true }


## 角色包与事件包共用目录，分别按词典中各自的文档结构解析。同目录按文件名稳定覆盖。
static func _character_packs(texts: Dictionary, io: Persist) -> Array[Dictionary]:
	var packs: Array[Dictionary] = []
	var names := texts.keys()
	names.sort()
	for name: String in names:
		var text: Variant = texts[name]
		var parsed: Variant = io.decode(text) if text is String else null
		if not parsed is Dictionary:
			push_warning("扩展包不可读，已跳过")
			continue
		var doc: Dictionary = parsed
		if not doc.has("characters") and not doc.has("disabled_characters"):
			continue
		var pack := characters(doc.merged({ "characters": {} }))
		if pack.is_empty():
			push_warning("角色包格式无效，已跳过")
			continue
		# characters() 的兜底倍率不能覆盖前一层显式声明的倍率。
		pack["trait_multipliers"] = doc.get("trait_multipliers", {})
		packs.append(pack)
	return packs


static func _merge_character_pack(layers: CharacterLayers, pack: Dictionary, from_store: bool = false) -> void:
	var table: Variant = pack.get("characters")
	if table is Dictionary:
		var entries: Dictionary = table
		var builtin: Variant = _builtin_doc.get("characters")
		for cid: Variant in entries:
			if not identifier(cid) or not entries[cid] is Dictionary:
				continue
			var previous: Variant = layers.characters.get(cid, {})
			var row: Dictionary = previous if previous is Dictionary else {}
			layers.characters[cid] = row.merged(entries[cid], true)
			# Store 已叠过 L3。对有覆写的条目只核对底本登记身份，不回填其字段。
			if not from_store or not layers.overrides.has(cid) or (builtin is Dictionary and cid in builtin):
				layers.explicit_ids[cid] = true
	var traits: Variant = pack.get("trait_multipliers")
	if traits is Dictionary:
		layers.trait_multipliers.merge(traits, true)
	layers.disabled_characters.append_array(_ids(pack.get("disabled_characters")))


## rules 是 Store.content(CHARACTERS) 的兼容入口。先恢复底本登记来源，再叠加包与当前差量。
static func character_layers(rules: Dictionary) -> CharacterLayers:
	var io := Persist.new()
	var layers := CharacterLayers.new()
	if _builtin_doc.is_empty():
		var defaults := Persist.new(Defaults.DEFAULTS_DIR)
		_builtin_doc = characters(defaults.decode(defaults.read_text(CHARACTERS)))
		_builtin_packs = _character_packs(io.pack_texts(BUILTIN_PACKS_DIR), io)
	var texts := io.pack_texts(PACKS_DIR)
	if texts != _external_texts:
		_external_packs = _character_packs(texts, io)
		_external_texts = texts
	var raw: Variant = _read_override_doc(io)
	var doc: Dictionary = raw if raw is Dictionary else {}
	layers.overrides = _character_patches(raw)
	# Store 已选定本次底本（包括缺文件时的保底表）；仅未提供角色表的只读视图需要默认底本。
	if not rules.has("characters"):
		_merge_character_pack(layers, _builtin_doc)
	_merge_character_pack(layers, rules, true)
	for pack: Dictionary in _builtin_packs:
		_merge_character_pack(layers, pack)
	# 外挂合并使用新行，浅拷贝即可保留 null 还原所需的 L1 版本。
	var base_chars := layers.characters.duplicate()
	for pack: Dictionary in _external_packs:
		_merge_character_pack(layers, pack)
	_apply_character_overrides(layers.characters, layers.overrides, base_chars, true, Callable())
	layers.disabled_characters.append_array(_ids(doc.get("disabled_characters")))
	layers.disabled_characters = _ids(layers.disabled_characters)
	for cid: String in layers.disabled_characters:
		var value: Variant = layers.characters.get(cid)
		if value is Dictionary:
			var row: Dictionary = value
			row["enabled"] = false
	return layers


## 提取合法 identifier 字符串（去重保序）。
static func _ids(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for k: Variant in v:
			if identifier(k) and k not in out:
				out.append(k)
	return out


## 把 patch 的 time_slots / when.time_slots 单侧改动同步到另一侧，避免 _blocked 交集为空永久锁卡。
static func _sync_slots(c: Dictionary, patch: Dictionary, base_row: Variant, has_base: bool) -> void:
	var has_ts: bool = patch.has("time_slots")
	if has_ts and not patch.has("when") and c.get("when") is Dictionary and (patch["time_slots"] != null or has_base):
		var bw: Variant = (base_row as Dictionary).get("when") if base_row is Dictionary else null
		if patch["time_slots"] != null:
			c.when["time_slots"] = _deep(c.get("time_slots"))
		elif bw is Dictionary and (bw as Dictionary).has("time_slots"):
			c.when["time_slots"] = _deep(bw.time_slots)
		else:
			(c.when as Dictionary).erase("time_slots")
	elif patch.has("when") and not has_ts:
		if patch["when"] != null:
			c.erase("time_slots")
		elif has_base and base_row is Dictionary and (base_row as Dictionary).has("time_slots"):
			c["time_slots"] = _deep((base_row as Dictionary).time_slots)
		elif has_base:
			c.erase("time_slots")

# v1.6 Phase 2B · Level 3 轻量差量覆写：overrides.json 增删改（逐键 fail_open + null 还原底本）。
# disabled_cards / disabled_characters / disabled_nodes 显式剔除；坏字段跳过记 overrides_skip。


static func _deep(v: Variant) -> Variant:
	if v is Dictionary:
		return (v as Dictionary).duplicate(true)
	if v is Array:
		return (v as Array).duplicate(true)
	return v


## 单行诊断：仅在调用方提供 log_cb 时写 overrides_skip（不含正文，仅范围/ID/字段名）。
static func _log_skip(log_cb: Callable, scope: String, id: String, field: String) -> void:
	if log_cb.is_valid():
		log_cb.call("overrides_skip scope=%s id=%s field=%s" % [scope, id, field])


## null 还原：仅在提供底本时处理：底本含该字段取深拷贝、无该字段删除；
## 未提供底本则保留当前值。
static func _restore_null(row: Dictionary, base_row: Variant, has_base: bool, field: String) -> void:
	if not has_base:
		return
	if base_row is Dictionary and (base_row as Dictionary).has(field):
		row[field] = _deep((base_row as Dictionary)[field])
	else:
		row.erase(field)


## 事件卡单字段合法性：在卡副本上应用该字段后用现有 _valid_card 与 _valid_variants 校验。
static func _valid_card_field(row: Dictionary, field: String, value: Variant) -> bool:
	var candidate: Dictionary = row.duplicate(true)
	candidate[field] = value
	return _valid_card(candidate) and _valid_variants(candidate)


## 角色单字段合法性：复用 characters() 的字段类型/值域规则；未知字段一律拒收。
static func _valid_char_field(field: String, value: Variant) -> bool:
	match field:
		"tags":
			return _strings(value)  # 合并后由 characters() 按该表声明统一诊断。
		"trait_stay_mult":
			return finite(value) and float(value) > 0.0 and float(value) <= 1000.0
		"enabled":
			return value is bool
		"gender":
			return value is String and value in ["male", "female"]
		"close_to":
			return _strings(value, true)
		"agenda":
			if not _strings(value):
				return false
			return (value as Array).all(func(item: Variant) -> bool: return (item as String).length() <= 30)
		"power_tier":
			return _valid_power_tier(value)
		"exempt_nodes", "home_nodes":
			return _strings(value, true)
		"domain_tags":
			return _words(value, "domain_tags", true)
		_:
			return false


## 节点单字段合法性：仅校验已知字段类型/值域，未知扩展字段放行（无类型契约）。
static func _valid_node_field(field: String, value: Variant) -> bool:
	match field:
		"tags", "residents", "allowed_visitors", "home_nodes":
			return _strings(value)
		"scene_type", "region":
			return value is String and not (value as String).strip_edges().is_empty()
		"home_group", "cluster":
			return value is String
		"access":
			return value is String and value in ["open", "secluded"]
		"visitor_mode":
			return value is String and value in ["prob", "whitelist"]
		"max_tier":
			return finite(value) and float(value) >= 0.0 and float(value) <= 5.0 \
					and float(value) == floor(float(value))
		"local_mult", "traveler_cap", "invited_cap":
			return finite(value) and float(value) >= 0.0
		_:
			return true


static func _disable_rows(table: Dictionary, ids: Variant) -> void:
	if not ids is Array:
		return
	for key: Variant in ids:
		if key is String:
			table.erase(key)


static func _disable_cards(cards: Array, ids: Variant) -> void:
	if not ids is Array:
		return
	var blocked := {}
	for key: Variant in ids:
		if key is String:
			blocked[key] = true
	var kept: Array = cards.filter(func(c: Variant) -> bool: return not (c is Dictionary and blocked.has(str((c as Dictionary).get("id", "")))))
	cards.clear()
	cards.append_array(kept)


## events 整卡校验前置守卫：必填字段健全时才做整卡 _valid_card，避免精简 fixture 属性访问越界。
## 签名卡（track=="signature"）在 _parse_card 后不保留 cooldown_mins，此处允许缺省。
static func _card_ready(c: Dictionary) -> bool:
	var sig: bool = c.get("track", "") == "signature"
	for k: String in ["id", "type", "enabled", "appointment", "director_note", "title",
			"base_weight", "salience", "cooldown_mins", "base_turns", "when", "weight_modifiers"]:
		if k == "cooldown_mins" and sig:
			continue
		if not c.has(k):
			return false
	return true


## events 单卡覆写：先在副本上整体应用整份 patch（含 null 还原底本）并做整卡校验，
## 整单合法即直接采纳（消除键序依赖，支持 ambient→signature 等跨字段联动覆写）；
## 仅当整单不合法时才回退逐键校验，坏字段跳过记日志、null 还原底本，绝不连累整条卡。
static func _apply_event_overrides(cards: Array, partials: Variant, base_cards: Variant,
		has_base: bool, log_cb: Callable) -> void:
	if not partials is Dictionary:
		return
	var index := {}
	for i: int in cards.size():
		if cards[i] is Dictionary:
			index[str((cards[i] as Dictionary).get("id", ""))] = i
	var base_index := {}
	if has_base and base_cards is Array:
		for bc: Variant in base_cards:
			if bc is Dictionary:
				base_index[str((bc as Dictionary).get("id", ""))] = bc
	for card_id: Variant in partials:
		if not card_id is String or not index.has(card_id):
			continue
		var patch: Variant = (partials as Dictionary)[card_id]
		if not patch is Dictionary:
			continue
		var idx: int = int(index[card_id])
		var row: Dictionary = cards[idx]
		var base_row: Variant = base_index.get(card_id) if (has_base and base_index.has(card_id)) else null
		# 整单候选：先把本卡 patch 全部字符串键写入副本（null 经底本还原），再整卡校验。
		var candidate: Dictionary = row.duplicate(true)
		for field: Variant in (patch as Dictionary):
			if not field is String:
				continue
			var fname := str(field)
			var value: Variant = (patch as Dictionary)[field]
			if value == null:
				_restore_null(candidate, base_row, has_base, fname)
			else:
				candidate[fname] = value
		_sync_slots(candidate, patch, base_row, has_base)
		if _card_ready(candidate) and _valid_card(candidate) and _valid_variants(candidate):
			cards[idx] = candidate
			continue
		# 整单不合法：回退逐键校验，坏字段 fail_open 跳过并记单行日志、null 还原底本（禁把完整卡删残）。
		var row_ready: bool = _card_ready(row)
		for field2: Variant in (patch as Dictionary):
			if not field2 is String:
				continue
			var fname2 := str(field2)
			var value2: Variant = (patch as Dictionary)[field2]
			if value2 == null:
				if row_ready:
					var probe: Dictionary = row.duplicate(true)
					_restore_null(probe, base_row, has_base, fname2)
					_sync_slots(probe, { fname2: null }, base_row, has_base)
					if _card_ready(probe) and _valid_card(probe) and _valid_variants(probe):
						row.clear()
						row.merge(probe, true)
					else:
						_log_skip(log_cb, "events", card_id, fname2)
				else:
					_restore_null(row, base_row, has_base, fname2)
				continue
			if _valid_card_field(row, fname2, value2):
				row[fname2] = value2
				_sync_slots(row, { fname2: value2 }, base_row, has_base)
			else:
				_log_skip(log_cb, "events", card_id, fname2)


## characters 逐键覆写：支持非底本合法 ID（无有效字段不注空壳），坏字段跳过记日志、null 还原底本。
static func _apply_character_overrides(table: Dictionary, partials: Variant, base_chars: Variant,
		has_base: bool, log_cb: Callable) -> void:
	if not partials is Dictionary:
		return
	for cid: Variant in partials:
		if not identifier(cid):
			continue
		var patch: Variant = (partials as Dictionary)[cid]
		if not patch is Dictionary:
			continue
		var existed: bool = table.get(cid) is Dictionary
		var row: Dictionary = table[cid] if existed else {}
		var base_row: Variant = (base_chars as Dictionary)[cid] if (has_base and base_chars is Dictionary and (base_chars as Dictionary).get(cid) is Dictionary) else null
		for field: Variant in (patch as Dictionary):
			if not field is String: continue
			var fname := str(field)
			var value: Variant = (patch as Dictionary)[field]
			if value == null:
				_restore_null(row, base_row, has_base, fname)
			elif _valid_char_field(fname, value):
				row[fname] = value
			else:
				_log_skip(log_cb, "characters", cid, fname)
		if not existed and not row.is_empty():
			table[cid] = row


## 对底本 events/characters 文档应用 overrides（逐键校验 + null 还原底本，兼容 2 参数调用）。
static func apply_overrides(doc: Variant, overrides: Variant, base_doc: Variant = null,
		log_cb: Callable = Callable()) -> Variant:
	if not doc is Dictionary or not overrides is Dictionary:
		return doc
	var ov: Dictionary = overrides
	var d: Dictionary = (doc as Dictionary).duplicate(true)
	var has_base: bool = base_doc is Dictionary
	if d.get("characters") is Dictionary:
		var base_chars: Variant = (base_doc as Dictionary).get("characters") if has_base else null
		_apply_character_overrides(d.characters, ov.get("characters"), base_chars, has_base, log_cb)
		_disable_rows(d.characters, ov.get("disabled_characters"))
		var dis: Array = _ids(d.get("disabled_characters")) + _ids(ov.get("disabled_characters"))
		if not dis.is_empty():
			d["disabled_characters"] = _ids(dis)
	if d.get("cards") is Array:
		var base_cards: Variant = (base_doc as Dictionary).get("cards") if has_base else null
		_apply_event_overrides(d.cards, ov.get("events"), base_cards, has_base, log_cb)
		_disable_cards(d.cards, ov.get("disabled_cards"))
	return d


## 对节点目录应用 nodes / disabled_nodes 覆写（逐键校验 + null 还原底本）。
## 命中 nodes 中未出现的合法动态节点名时保留其已校验字段供后续目录合并；空壳不注入。
static func apply_node_overrides(nodes: Variant, overrides: Variant, base_nodes: Variant = null,
		log_cb: Callable = Callable()) -> Dictionary:
	if not nodes is Dictionary:
		return {}
	var d: Dictionary = (nodes as Dictionary).duplicate(true)
	if not overrides is Dictionary:
		return d
	var ov: Dictionary = overrides
	var has_base: bool = base_nodes is Dictionary
	var partials: Variant = ov.get("nodes")
	if partials is Dictionary:
		for node_id: Variant in partials:
			if not node_id is String or (node_id as String).strip_edges().is_empty():
				continue
			var patch: Variant = (partials as Dictionary)[node_id]
			if not patch is Dictionary:
				continue
			var existed: bool = d.get(node_id) is Dictionary
			if not existed:
				d[node_id] = {}
			var row: Dictionary = d[node_id]
			var base_row: Variant = null
			if has_base and (base_nodes as Dictionary).get(node_id) is Dictionary:
				base_row = (base_nodes as Dictionary)[node_id]
			for field: Variant in (patch as Dictionary):
				if not field is String:
					continue
				var fname := str(field)
				var value: Variant = (patch as Dictionary)[field]
				if value == null:
					_restore_null(row, base_row, has_base, fname)
					continue
				if _valid_node_field(fname, value):
					row[fname] = _deep(value)
				else:
					_log_skip(log_cb, "nodes", node_id, fname)
			if not existed and row.is_empty():
				d.erase(node_id)
	_disable_rows(d, ov.get("disabled_nodes"))
	return d
