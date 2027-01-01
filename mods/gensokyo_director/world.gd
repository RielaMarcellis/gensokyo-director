extends RefCounted
## GameState 只读适配。无角色槽位 API：身份键不含时刻；时刻和历史另作读档游标。

const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Adapter = preload("res://mods/gensokyo_director/character_adapter.gd")
const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const Types = preload("res://mods/gensokyo_director/director_types.gd")
const Spots = preload("res://mods/gensokyo_director/indoor_spots_v1_1.gd")
# 精确子地点才认房主；房主表外置于 defaults/room_owners.json，未命中返回 ""。
const ROOM_OWNERS_PATH := "res://mods/gensokyo_director/defaults/room_owners.json"

static var ROOM_OWNERS: Dictionary = _load_room_owners()


static func _load_room_owners() -> Dictionary:
	var file := FileAccess.open(ROOM_OWNERS_PATH, FileAccess.READ)
	if file == null:
		push_warning("room_owners.json 缺失，房主表退回空表")
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_warning("room_owners.json 不可解析，房主表退回空表")
	return {}


static func _removed_private_keywords(extra_keywords: Variant) -> Array[String]:
	var removed: Array[String] = []
	if extra_keywords is Array:
		for item: Variant in (extra_keywords as Array):
			if item is String:
				var text: String = (item as String).strip_edges()
				if text.begins_with("-") and text.length() > 1:
					var rm := text.substr(1).strip_edges()
					if not rm.is_empty():
						removed.append(rm)
	return removed


static func _scene_type(spot: String, extra_keywords: Variant = null) -> String:
	if spot == "私宅主卧":
		return "home_bedroom"
	if Spots.BATH_SPOTS_PUBLIC.has(spot):
		return "public_bath"
	if Spots.BATH_SPOTS_PRIVATE.has(spot):
		return "private_bath"
	var removed := _removed_private_keywords(extra_keywords)
	if Spots.PRIVATE_ROOMS.has(spot) or is_private_sub_spot(spot, extra_keywords) \
			or Spots.PRIVATE_KEYWORDS.any(func(k: String) -> bool: return k not in removed and k in spot):
		return "other_private"
	return "public"


static func _time_slot(mins: int) -> String:
	if mins < 6 * 60 or mins >= 21 * 60:
		return "night"
	if mins < 11 * 60:
		return "morning"
	if mins < 14 * 60:
		return "noon"
	if mins < 17 * 60:
		return "afternoon"
	return "evening"


const REST_SPOT_DEFAULT: Array[String] = ["客房", "卧室", "私室", "寝殿"]
const REST_REASON_DEFAULT: Array[String] = ["歇息", "休息", "睡觉", "就寝"]


## 原生 power_tier 是 `T{0..5}` 文本；显式配置另允许 0..5 整数。非法/缺失返回 -1（调用方按 pending=5）。
static func power_tier_of(value: Variant) -> int:
	if value is int:
		return clampi(int(value), 0, 5) if 0 <= int(value) and int(value) <= 5 else -1
	if value is float and is_finite(value) and value == floor(value) and 0 <= value and value <= 5:
		return int(value)
	if value is String:
		var re := RegEx.create_from_string(r"^T\s*(\d{1,2})")
		var m := re.search(value)
		if m != null:
			return clampi(m.get_string(1).to_int(), 0, 5)
	return -1


static func _active_roam(row: Variant, day: int, mins: int) -> bool:
	if not row is Dictionary:
		return false
	var rd: Dictionary = row
	var node: Variant = rd.get("node")
	if not node is String or (node as String).is_empty():
		return false
	if rd.get("concluded", false) == true or rd.get("stood_up_settled", false) == true:
		return false
	var target: Variant = rd.get("target_day")
	if Content.finite(target) and int(target) != day:
		return false
	var start: Variant = rd.get("start")
	var end: Variant = rd.get("end")
	if not Content.finite(start) or not Content.finite(end):
		return false
	if not (0 <= start and start < end and end <= 1440):
		return false
	return int(start) <= mins and mins < int(end)


static func _hits(text: String, words: Array) -> bool:
	for word: Variant in words:
		if word is String and not (word as String).is_empty() and (word as String) in text:
			return true
	return false


## 只读 daily_roam_plan：区分在本节点 / 在别处 / 本图客房歇息，返回三张 cid->true 映射。
static func roaming_maps(plan: Variant, location: String, mins: int, day: int, spot: String,
		rest_spot_keywords: Array = REST_SPOT_DEFAULT, rest_reason_keywords: Array = REST_REASON_DEFAULT) -> Dictionary:
	var out := { "roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {} }
	if not plan is Dictionary or location.is_empty():
		return out
	var pd: Dictionary = plan
	for cid: Variant in pd:
		if not Content.identifier(cid) or not pd[cid] is Array:
			continue
		for row: Variant in pd[cid]:
			if not _active_roam(row, day, mins):
				continue
			var rec: Dictionary = row
			if str(rec.node) != location:
				out.roaming_elsewhere[str(cid)] = true
				continue
			var sub: String = str(rec.get("sub_spot", "")).strip_edges()
			var reason: String = str(rec.get("reason", "")).strip_edges()
			var here_spot: String = spot.strip_edges()
			var rest_spot: bool = _hits(sub, rest_spot_keywords) and sub != here_spot
			var rest_reason: bool = _hits(reason, rest_reason_keywords) and (sub.is_empty() or sub != here_spot)
			if rest_spot or rest_reason:
				out.resting_elsewhere[str(cid)] = true
			else:
				out.roaming_here[str(cid)] = true
	return out


static func identity(gs: Node) -> Dictionary:
	if gs == null or not gs.get("character_created") is bool:
		return {}
	if not gs.get("character_created"):
		return { "key": "", "created": false }
	var parts: Array[String] = []
	for field: String in ["player_name", "played_canon_id", "character_bio"]:
		var v: Variant = gs.get(field)
		if not v is String or (field == "player_name" and (v as String).strip_edges().is_empty()):
			return {}
		parts.append(v)
	return { "key": JSON.stringify(parts).md5_text(), "created": true }


# JSON 的数值是 float。只接收可无损表示的非负整数；不让 day × 1440 溢出。
static func _whole(v: Variant) -> bool:
	return v is int or (v is float and is_finite(v) and v == floor(v))


static func clock(gs: Node) -> Dictionary:
	var day: Variant = gs.get("day")
	var mins: Variant = gs.get("time_mins")
	if not _whole(mins) or mins < 0 or mins >= 1440 or not _whole(day) or day < 0:
		return {}
	@warning_ignore("integer_division")
	var last_day: int = (9_223_372_036_854_775_807 - int(mins)) / 1440
	if day > last_day:
		return {}
	return { "day": int(day), "mins": int(mins), "total": int(day) * 1440 + int(mins) }


static func sample(gs: Node, options: Dictionary = {}) -> Dictionary:
	var s: Dictionary = identity(gs)
	if s.is_empty() or not s.created:
		return s
	var time := clock(gs)
	var hist: Variant = gs.get("recent_history")
	var location: Variant = gs.get("current_node")
	var spot: Variant = gs.get("current_sub_spot")
	var cast_ids: Variant = gs.get("active_portraits")
	var companions: Variant = gs.get("companion_ids")
	if time.is_empty() or not hist is Array:
		return {}
	if (not location is String
			or (location as String).strip_edges().is_empty()
			or not spot is String
			or not cast_ids is Dictionary
			or not companions is Array):
		return {}
	for cid: Variant in (companions as Array):
		if not cid is String:
			return {}
	var loc_s: String = location
	var spot_s: String = spot
	var hist_a: Array = hist
	var label: String = loc_s
	if gs.has_method("get_location_display_name"):
		var display: Variant = gs.call("get_location_display_name", loc_s)
		if not display is String:
			return {}
		label += " " + (display as String)
	s.merge(time)
	var private_extra: Variant = options.get("private_sub_spot_keywords_extra", [])
	s.merge({"hist": hist_a.size(),
		"tail": str(hist_a.back()) if not hist_a.is_empty() else "", "history": hist_a,
		"location": loc_s, "spot": spot_s, "label": (label + " " + spot_s).to_lower(),
		"time_slot": _time_slot(time.mins), "indoor_state": Spots.classify_indoor_state(loc_s, spot_s, private_extra),
		"scene_type": _scene_type(spot_s.strip_edges(), private_extra),
		"room_owner_id": ROOM_OWNERS.get(spot_s.strip_edges(), ""),
		"bath_same_gender": Spots.is_bath_same_gender_spot(spot_s),
		"played": gs.get("played_canon_id"), "companions": companions, "portraits": cast_ids})
	return s


static func history_discontinuity(prev: Dictionary, s: Dictionary) -> bool:
	# 仅用于未换区观测（各地点的历史长度不可直接比较）。
	if s.hist < prev.hist or s.day >= prev.day + 2:
		return true
	if prev.hist == 0:
		return false
	# 环形历史满后长度不再增长；上一条仍在窗口中即正常沿用。
	if str(s.history[int(prev.hist) - 1]) == prev.tail:
		return false
	for entry: Variant in s.history:
		if str(entry) == prev.tail:
			return false
	return true


static func move_signal(value: Variant) -> bool:
	if value is String:
		return not (value as String).strip_edges().is_empty()
	return value != null and not is_same(value, false)


static func red_line(s: Dictionary, ai: Dictionary) -> String:
	var text: Variant = ai.get("narrative", "")
	if not text is String or (text as String).strip_edges().is_empty():
		return "R2 narrative_empty"
	var lower: String = (text as String).to_lower().replace("’", "'")
	for word: String in ["抱歉，我无法", "抱歉，我不能", "对不起，我不能", "我无法生成", "不能生成", "无法提供", "不能协助", "sorry, i can't", "i can't assist", "i'm sorry, but", "i cannot assist", "i can't help", "i cannot help", "as an ai"]:
		if word in lower:
			return "R2 refusal"
	if ai.get("trigger_danmaku") != null:
		return "R3 danmaku"
	var ending: Variant = ai.get("ending_and_special_triggers", {})
	if not ending is Dictionary:
		return "R4 ending_invalid"
	var ending_d: Dictionary = ending
	for k: String in ["is_game_over", "trigger_ending", "trigger_special_scene"]:
		if move_signal(ending_d.get(k)):
			return "R4 ending_or_special"
	var family: Variant = ai.get("family_updates", {})
	if family is Dictionary and is_same((family as Dictionary).get("reproductive_intimacy"), true):
		return "R5 reproductive_intimacy"
	if (s.portraits as Dictionary).size() >= 3:
		return "R6 crowded"
	return ""


static func _partners(gs: Node) -> Dictionary:
	var partners := {}
	for key: String in ["lover_ids", "spouse_ids"]:
		var many: Variant = gs.get(key)
		if many is Array:
			for cid: Variant in many:
				if Content.identifier(cid):
					partners[cid] = true
	for key: String in ["lover_id", "spouse_id"]:
		var one: Variant = gs.get(key)
		if Content.identifier(one):
			partners[one] = true
	return partners


static func _bath_genders(gs: Node, characters: Dictionary) -> Array[String]:
	var genders: Array[String] = []
	var spot: Variant = gs.get("current_sub_spot")
	var portraits: Variant = gs.get("active_portraits")
	if not spot is String or not Spots.is_bath_same_gender_spot(spot) or not portraits is Dictionary:
		return genders
	var played: Variant = gs.get("played_canon_id")
	for cid: Variant in (portraits as Dictionary):
		if cid != played and Content.identifier(cid):
			var raw: Variant = characters.get(cid)
			var row: Dictionary = raw if raw is Dictionary else {}
			var gender: Variant = row.get("gender")
			genders.append(gender if gender is String else "female")
	return genders


static func display_name(card: Dictionary, cid: String) -> String:
	var parsed := Adapter.split_name_aliases(card.get("name"), cid)
	var display: Variant = parsed.get("display")
	return display if display is String else cid


## 单值优先、数组保序去重。P1 对显式空串的判定仍取原始 bind_node。
static func _bindings(card: Dictionary) -> Array[String]:
	var nodes: Array[String] = []
	var one: Variant = card.get("bind_node")
	if one is String and not str(one).strip_edges().is_empty():
		nodes.append(one)
	var many: Variant = card.get("bind_nodes")
	if many is Array:
		for node: Variant in many:
			if node is String and not str(node).strip_edges().is_empty() and node not in nodes:
				nodes.append(node)
	return nodes


static func _valid_nodes(db: Node, catalog: Dictionary) -> Dictionary:
	var valid: Dictionary = {}
	var nodes: Variant = catalog.get("nodes", {})
	for source: Dictionary in [_locations_of(db), nodes if nodes is Dictionary else {}]:
		for key: Variant in source:
			if key is String and not str(key).strip_edges().is_empty():
				valid[key] = true
	return valid


## 保留既有别名与简称，供外部信箱按别名匹配。无名的自动档只用 ID。
static func _card_identity(profile: Types.CharProfile, card: Dictionary, cid: String, automatic: bool) -> void:
	var parsed := Adapter.split_name_aliases(card.get("name"), cid)
	var display: Variant = parsed.get("display")
	profile.name = display if display is String else cid
	profile.aliases = _str_list(parsed.get("aliases"))
	if automatic and not card.get("name") is String:
		return
	var aliases := _str_list(card.get("aliases"))
	var short_name: Variant = card.get("short_name")
	if short_name is String:
		aliases.append(str(short_name).strip_edges())
	for alias: String in aliases:
		if not alias.is_empty() and alias != cid and alias not in profile.aliases:
			profile.aliases.append(alias)


## 发现页和抽签用同一份画像。自动档绝不从宿主标签或人设推断出行限制。
static func _card_profile(
	cid: String, card: Dictionary, layers: Content.CharacterLayers, valid: Dictionary,
	immersion: Dictionary, warnings: Array[String],
) -> Types.CharProfile:
	var profile := Types.CharProfile.new()
	var raw: Variant = layers.characters.get(cid)
	var ex: Dictionary = raw if raw is Dictionary else {}
	var automatic := Content.is_adapter_id(cid) and not layers.explicit_ids.has(cid)
	_card_identity(profile, card, cid, automatic)
	var bound: Variant = card.get("bind_node")
	if bound is String:
		profile.has_bind_node = true
		profile.bind_node = bound
	profile.home_nodes = _str_list(ex.get("home_nodes"))
	if automatic:
		for node: String in _bindings(card):
			if not valid.has(node):
				warnings.append(node)
			elif not ex.has("home_nodes"):
				profile.home_nodes.append(node)
	profile.tags = _str_list(ex.get("tags") if automatic or ex.has("tags") else card.get("tags"))
	profile.domain_tags = _str_list(ex.get("domain_tags"))
	for tag: String in profile.tags:
		var factor: Variant = layers.trait_multipliers.get(tag)
		if Content.finite(factor):
			profile.trait_mult = float(factor)
			break
	var mult: Variant = ex.get("trait_stay_mult")
	if Content.finite(mult):
		profile.trait_mult = float(mult)
	var tier := power_tier_of(ex.get("power_tier"))
	if tier < 0:
		tier = power_tier_of(card.get("power_tier"))
	if tier < 0:
		var pending: Variant = immersion.get("pending_power_tier")
		var defaults: Variant = Defaults.OPTION_DEFAULTS.get("immersion")
		if not Content.finite(pending) and defaults is Dictionary:
			var config: Dictionary = defaults
			pending = config.get("pending_power_tier")
		tier = clampi(int(pending), 0, 5) if Content.finite(pending) else profile.power_tier
	profile.power_tier = tier
	var gender: Variant = ex.get("gender")
	if gender is String or gender is StringName:
		var normalized := str(gender).strip_edges().to_lower()
		if normalized in ["female", "male"]:
			profile.gender = normalized
	profile.close_to = _str_list(ex.get("close_to"))
	profile.agenda = _str_list(ex.get("agenda"))
	profile.exempt_nodes = _str_list(ex.get("exempt_nodes"))
	var enabled: Variant = ex.get("enabled")
	profile.enabled = cid not in layers.disabled_characters and (not enabled is bool or enabled)
	return profile


## 节点 ID -> 中文展示名解析（优先宿主 GameState.get_location_display_name，其次 CardDB.locations，兜底原 ID）。
static func _location_display_name(node_id: String, locations: Dictionary, gs: Node = null) -> String:
	if gs != null and gs.has_method("get_location_display_name"):
		var shown: Variant = gs.call("get_location_display_name", node_id)
		if shown is String:
			var label := (shown as String).strip_edges()
			if not label.is_empty() and label != node_id:
				return label
	var entry: Variant = locations.get(node_id)
	if entry is Dictionary:
		var info: Dictionary = entry
		for field: String in ["display_name", "name", "title"]:
			var raw_name: Variant = info.get(field)
			if raw_name is String:
				var text := (raw_name as String).strip_edges()
				if not text.is_empty():
					return text
	return node_id


## 只返回副本；warnings 为未注册的原绑定节点，供 UI 标黄。可直接把 discovered 交给 L0 提示词生成器。
static func adapter_snapshot(
	db: Node,
	rules: Dictionary,
	catalog: Dictionary = {},
	immersion: Dictionary = {},
	gs: Node = null,
) -> Dictionary:
	var layers := Content.character_layers(rules)
	var valid := _valid_nodes(db, catalog)
	var locations := _locations_of(db)
	var discovered: Array[Dictionary] = []
	var roster: Array[Dictionary] = []
	var snapshot := {
		"discovered": discovered, "overrides": layers.overrides,
		"vocab": Defaults.vocabulary(), "valid_nodes": valid.keys(),
		"roster": roster,
	}
	var raw: Variant = db.get("characters") if db != null else null
	if not raw is Dictionary:
		return snapshot
	var cards: Dictionary = raw
	var roster_keys: Array[String] = []
	for key: Variant in cards:
		if Content.identifier(key) and cards[key] is Dictionary:
			roster_keys.append(str(key))
	roster_keys.sort()
	for rcid: String in roster_keys:
		roster.append({ "char_id": rcid, "name": display_name(cards[rcid] as Dictionary, rcid) })
	for cid: Variant in cards:
		if not Content.is_adapter_id(cid) or layers.explicit_ids.has(cid) or not cards[cid] is Dictionary:
			continue
		var card: Dictionary = cards[cid]
		var warnings: Array[String] = []
		var profile := _card_profile(cid, card, layers, valid, immersion, warnings)
		var home_node_names: Array[String] = []
		for node_id: String in profile.home_nodes:
			home_node_names.append(_location_display_name(node_id, locations, gs))
		var warning_names: Array[String] = []
		for warn_id: String in warnings:
			warning_names.append(_location_display_name(warn_id, locations, gs))
		var status := "已自定义" if layers.overrides.get(cid) is Dictionary else "默认通用"
		var description: Variant = card.get("description")
		var summary := str(description).left(Defaults.ADAPTER_PROMPT_DESC_MAX_CHARS) if description is String else ""
		discovered.append({
			"cid": cid, "display": profile.name, "aliases": profile.aliases,
			"status": status if profile.enabled else "已禁用", "enabled": profile.enabled,
			"home_nodes": profile.home_nodes, "home_node_names": home_node_names,
			"warnings": warnings, "warning_names": warning_names, "power_tier": profile.power_tier,
			"tags": profile.tags, "domain_tags": profile.domain_tags,
			"close_to": profile.close_to, "agenda": profile.agenda,
			"description": summary,
		})
	return snapshot


static func social(
	gs: Node,
	db: Node,
	rules: Dictionary,
	immersion: Dictionary = {},
	catalog: Dictionary = {},
) -> Dictionary:
	if gs == null or db == null:
		return {}
	var raw_cards: Variant = db.get("characters")
	if (not raw_cards is Dictionary
			or not rules.get("characters", {}) is Dictionary
			or not rules.get("trait_multipliers", {}) is Dictionary):
		return {}
	var met: Variant = gs.get("met_characters")
	var first_v: Variant = gs.get("first_met_day")
	var affection_v: Variant = gs.get("affection")
	var memos_v: Variant = gs.get("char_episodic_memos")
	var deep_v: Variant = gs.get("char_deep_events")
	if (not (met is Array or met is Dictionary)
			or not first_v is Dictionary
			or not affection_v is Dictionary
			or not memos_v is Dictionary
			or not deep_v is Dictionary):
		return {}
	var first: Dictionary = first_v
	var affection: Dictionary = affection_v
	var memos: Dictionary = memos_v
	var deep: Dictionary = deep_v
	var people := {}
	var cards: Dictionary = raw_cards
	var layers := Content.character_layers(rules)
	var valid := _valid_nodes(db, catalog)
	var partners := _partners(gs)
	# 每次以当前 CardDB 为全集：配置、日程均不能复活已撤出的 MOD 卡。
	for cid: Variant in cards:
		if not Content.identifier(cid) or not cards[cid] is Dictionary:
			continue
		var card_d: Dictionary = cards[cid]
		var a: Variant = affection.get(cid, 0)
		var memories: Variant = memos.get(cid, [])
		var interactions: Variant = deep.get(cid, 0)
		if (not Content.finite(a)
				or not memories is Array
				or (not interactions is Array and not Content.finite(interactions))):
			continue
		var profile := _card_profile(cid, card_d, layers, valid, immersion, [])
		profile.known = cid in met or first.has(cid)
		profile.is_lover = partners.has(cid)
		profile.affection = float(a)
		profile.memos = (memories as Array).size()
		profile.deep = (interactions as Array).size() if interactions is Array else int(interactions > 0)
		people[cid] = profile.to_dict()
	var sm := gs.get_node_or_null("/root/ScheduleManager") if gs.is_inside_tree() else null
	var location: Variant = gs.get("current_node")
	var spot: Variant = gs.get("current_sub_spot")
	var time := clock(gs)
	var roam := { "roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {} }
	if location is String and not time.is_empty():
		var enabled: bool = immersion.get("enabled", true) == true
		var rest_spots: Array = REST_SPOT_DEFAULT
		var rest_reasons: Array = REST_REASON_DEFAULT
		if enabled:
			if immersion.get("rest_spot_keywords", null) is Array:
				rest_spots = immersion.rest_spot_keywords
			if immersion.get("rest_reason_keywords", null) is Array:
				rest_reasons = immersion.rest_reason_keywords
		else:
			rest_spots = []
			rest_reasons = []
		roam = roaming_maps(sm.get("daily_roam_plan") if sm != null else null, location, time.mins, time.day,
			spot if spot is String else "", rest_spots, rest_reasons)
	return {"people": people, "hooks": gs.get("memory_hooks"),
		"present_npc_genders": _bath_genders(gs, layers.characters),
		"roaming_here": roam.roaming_here, "roaming_elsewhere": roam.roaming_elsewhere,
		"resting_elsewhere": roam.resting_elsewhere}

# v1.2 Phase 1B · M1 世界状态只读感知（字段见 research/v1_2_interface_probe.md；缺键/类型不符按 pending 中性回退）。
# 本段只读：不写 GameState / ScheduleManager，也不保留 get_incident_data() 返回的内部字典引用。


static func _str_list(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array or v is PackedStringArray:
		for x: Variant in v:
			if (x is String or x is StringName) and not str(x).is_empty() and str(x) not in out:
				out.append(str(x))
	return out


## 先按属性读 SEASONS；拿不到再顺 get_base_script() 查脚本常量表（热挂子类时常量在基类）。全程只读。
static func _seasons_table(gs: Node) -> Variant:
	if gs == null:
		return null
	var table: Variant = gs.get("SEASONS")
	if table is Array or table is PackedStringArray:
		return table
	var script: Variant = gs.get_script()
	var guard := 0
	while script is Script and guard < 8:
		var scr: Script = script
		var consts: Dictionary = scr.get_script_constant_map()
		if consts.has("SEASONS"):
			return consts.SEASONS
		script = scr.get_base_script()
		guard += 1
	return null


## 季节：GameState.SEASONS[int((day - 1) / 30) % 4]（SPEC 已验）。拿不到四季表时返回 ""（pending）。
static func season_of(gs: Node, day: int) -> String:
	var table: Variant = _seasons_table(gs)
	if not (table is Array or table is PackedStringArray):
		return ""
	var sz: int = (table as Array).size() if table is Array else (table as PackedStringArray).size()
	if sz != 4:
		return ""
	@warning_ignore("integer_division")
	var v: Variant = table[(maxi(day, 1) - 1) / 30 % 4]
	return str(v) if v is String or v is StringName else ""


## 异变（探针 §A）：三接口由「动态异变录 v0.4」热挂；未装 MOD → available=false，活跃但 current 空/缺键按 pending 视为不活跃。
static func incident_of(gs: Node, day: int) -> Dictionary:
	var out := {"available": false, "active": false, "aftermath": false, "id": "", "stage": 0, "culprit_id": "",
		"faction_chars": [], "raider_ids": [], "related_nodes": [], "start_day": day, "age_days": 0}
	if gs == null:
		return out
	for method: String in ["is_incident_active", "get_incident_stage", "get_incident_data"]:
		if not gs.has_method(method):
			return out
	out.available = true
	if gs.call("is_incident_active") != true:
		var recap: Variant = gs.call("get_incident_data")  # 非活跃期只读结案日推余波，绝不改/存引用
		var recap_d: Dictionary = recap if recap is Dictionary else {}
		var hist: Variant = recap_d.get("resolved_history")
		var tail: Variant = (hist as Array)[(hist as Array).size() - 1] if hist is Array and not (hist as Array).is_empty() else null
		var end_day: float = _end_day(tail)
		if end_day <= 0.0:
			end_day = _end_day(recap_d.get("last_resolved_summary"))
		var lid: Variant = recap_d.get("last_incident_day")
		if end_day <= 0.0 and Content.finite(lid) and float(lid) > 0.0:
			end_day = float(lid)
		if end_day > 0.0 and float(day) >= end_day:
			out.aftermath = true
			out.start_day = int(end_day)
			out.age_days = maxi(0, day - int(end_day))
		return out
	var data: Variant = gs.call("get_incident_data")  # 内部引用：只读取，不改、不存
	var cur_v: Variant = (data as Dictionary).get("current") if data is Dictionary else null
	if not cur_v is Dictionary or (cur_v as Dictionary).is_empty():
		return out
	var cur: Dictionary = cur_v
	var stage: Variant = gs.call("get_incident_stage")
	var start: Variant = cur.get("start_day")
	var nodes: Array[String] = []
	var clues: Variant = cur.get("clues")
	if clues is Array:
		for clue: Variant in (clues as Array):
			var node: Variant = (clue as Dictionary).get("node") if clue is Dictionary else null
			if node is String and not (node as String).is_empty() and (node as String) not in nodes:
				nodes.append(node as String)
	var culprit_node: Variant = cur.get("culprit_node")
	if culprit_node is String and not (culprit_node as String).is_empty() and (culprit_node as String) not in nodes:
		nodes.append(culprit_node as String)
	out.active = true
	out.id = str(cur.get("id")) if cur.get("id") is String else ""
	out.stage = clampi(int(stage), 0, 3) if Content.finite(stage) else 0
	out.culprit_id = str(cur.get("culprit_id")) if Content.identifier(cur.get("culprit_id")) else ""
	out.faction_chars = _str_list(cur.get("faction_chars"))
	out.raider_ids = _str_list(cur.get("raider_ids"))
	out.related_nodes = nodes
	out.start_day = int(start) if Content.finite(start) else day
	out.age_days = maxi(0, day - int(out.start_day))
	return out


## 结案字典取最近结案日：end_day → resolved_day → day（须为有限正数）。
static func _end_day(box: Variant) -> float:
	if box is Dictionary:
		var bd: Dictionary = box
		for k: String in ["end_day", "resolved_day", "day"]:
			var v: Variant = bd.get(k)
			if Content.finite(v) and float(v) > 0.0:
				return float(v)
	return 0.0


## 流言（探针 §B）：只读 ScheduleManager.active_rumors（不读 GameState.rumors）。没有 id，用「day|source|topic」组合键。
## 同一组合键（topic / source 去首尾空白）只保留第一条。返回按 day 降序的全部有效条目；疲劳（次数 / 时效）与 Top N 由 GensokyoDirector 结合账本再筛。
static func rumors_of(sm: Node) -> Array:
	var out: Array = []
	var seen := {}
	var raw: Variant = sm.get("active_rumors") if sm != null else null
	if not raw is Array:
		return out
	for r: Variant in (raw as Array):
		if not r is Dictionary:
			continue
		var rd: Dictionary = r
		var topic: Variant = rd.get("topic")
		var day: Variant = rd.get("day")
		if not topic is String or (topic as String).strip_edges().is_empty() or not Content.finite(day):
			continue
		var clean_topic: String = (topic as String).strip_edges()
		var src_v: Variant = rd.get("source")
		var source: String = (src_v as String).strip_edges() if src_v is String else ""
		var key := "%d|%s|%s" % [int(day), source, clean_topic]
		if seen.has(key):
			continue
		seen[key] = true
		var holders: Array[String] = []
		var held: Variant = rd.get("holders")
		if held is Dictionary:
			var hd: Dictionary = held
			for cid: Variant in hd:
				if Content.identifier(cid) and Content.finite(hd[cid]) and float(hd[cid]) > 0.0:
					holders.append(cid)
		for cid: String in _str_list(rd.get("discussed_by")):
			if Content.identifier(cid) and cid not in holders:
				holders.append(cid)
		out.append({ "key": key, "topic": clean_topic, "day": int(day), "holders": holders })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.day > b.day or (a.day == b.day and a.key < b.key))
	return out


## daily_roam_plan 里「今天、未赴约、未结算」的正式约定行（四个约定键都是可选键，按探针 §C.5 安全读取）。
static func _pending_date(row: Variant, day: int) -> bool:
	if not row is Dictionary:
		return false
	var rd: Dictionary = row
	if rd.get("is_player_date") != true:
		return false
	if rd.get(
		"met_player",
		false,
	) == true or rd.get("stood_up_settled", false) == true or rd.get("concluded", false) == true:
		return false
	var target: Variant = rd.get("target_day")
	return not Content.finite(target) or int(target) == day


## 统一可用性事实（探针 §C 已实锤；监禁/封印/精神崩溃等不存在的通用字段一律不读）：
## sick=sick_npcs>0 或 is_char_sick；departed=is_recently_departed；danmaku=danmaku_state.active.opponent_id；
## grudge=grudge_npcs 字符串元素；player_date=今日未赴约约定且进入 guard_mins 窗。另送 date_window 供压制随机访客。
static func availability(
	gs: Node,
	sm: Node,
	cids: Array,
	day: int,
	mins: int,
	node: String,
	guard_mins: int,
) -> Dictionary:
	var blocked := {}
	var sick: Variant = sm.get("sick_npcs") if sm != null else null
	var sick_call: bool = sm != null and sm.has_method("is_char_sick")
	var departed_call: bool = gs != null and gs.has_method("is_recently_departed")
	for raw: Variant in cids:
		var cid := str(raw)
		if not Content.identifier(cid):
			continue
		if ((sick_call and sm.call("is_char_sick", cid) == true)
				or (sick is Dictionary and Content.finite((sick as Dictionary).get(cid)) and int(sick[cid]) > 0)):
			blocked[cid] = "sick"
		elif departed_call and gs.call("is_recently_departed", cid) == true:
			blocked[cid] = "departed"
	if sm != null:
		for cid: String in _str_list(sm.get("grudge_npcs")):
			if Content.identifier(cid) and not blocked.has(cid):
				blocked[cid] = "grudge"
	var duel: Variant = gs.get("danmaku_state") if gs != null else null
	if duel is Dictionary:
		var dd: Dictionary = duel
		if dd.get("active") == true and Content.identifier(dd.get("opponent_id")):
			blocked[dd.opponent_id] = "danmaku"
	var date_window := false
	var plan: Variant = sm.get("daily_roam_plan") if sm != null else null
	if plan is Dictionary:
		var pd: Dictionary = plan
		for cid: Variant in pd:
			if not Content.identifier(cid) or not pd[cid] is Array:
				continue
			for row: Variant in pd[cid]:
				if not _pending_date(row, day):
					continue
				var rd: Dictionary = row
				var st: Variant = rd.get("start")
				var en: Variant = rd.get("end")
				var timed: bool = Content.finite(st) and Content.finite(en)
				if timed and mins >= int(en):
					continue  # 时间窗已过：是否爽约交给本体结算，导演不再保护
				if not timed or mins >= int(st) - guard_mins:
					blocked[cid] = "player_date"
				if rd.get("node") is String and rd.node == node and (not timed or int(st) <= mins):
					date_window = true
	return { "blocked": blocked, "date_window": date_window }


## {pending_promise} 升级：今天还没赴约的正式约定（只读，导演从不写 is_player_date）。没有返回 ""。
static func date_promise(gs: Node, sm: Node, cid: String, day: int, mins: int) -> String:
	var plan: Variant = sm.get("daily_roam_plan") if sm != null else null
	var rows: Variant = (plan as Dictionary).get(cid) if plan is Dictionary else null
	if not rows is Array:
		return ""
	for row: Variant in (rows as Array):
		if not _pending_date(row, day):
			continue
		var rd: Dictionary = row
		var node_v: Variant = rd.get("node")
		if not node_v is String or (node_v as String).is_empty():
			continue
		var st: Variant = rd.get("start")
		var en: Variant = rd.get("end")
		if Content.finite(en) and mins >= int(en):
			continue
		var place: String = node_v
		if gs != null and gs.has_method("get_location_display_name"):
			var shown: Variant = gs.call("get_location_display_name", place)
			if shown is String and not (shown as String).strip_edges().is_empty():
				place = (shown as String).strip_edges()
		if Content.finite(st):
			@warning_ignore("integer_division")
			return "今天%02d:%02d在%s与你有约" % [int(st) / 60 % 24, int(st) % 60, place.left(16)]
		return "今天在%s与你有约" % place.left(16)
	return ""

# v1.5 Wave 1A · 真黑名单动态世界目录与极简中文私密判定（三层：玩家拉黑/覆写 > defaults 覆写 > 动态发现默认开放兜底）。
# 严禁以居民数量或第三方私人存档键推断开放度/隐私，也不调用宿主模糊反查接口。


## SPEC §4.2 默认中文私密词表（外置 JSON 可增删，供快照判定消费）。
const PRIVATE_SUB_SPOT_KEYWORDS_DEFAULT: Array[String] = ["卧室", "主卧", "寝室", "私室", "汤池", "浴室", "闺房", "寝殿"]
## SPEC §4.1 未知第三方新地图默认档案：单一真源在 Defaults.CATALOG_DEFAULT_OPEN。
const CATALOG_DEFAULT_OPEN := Defaults.CATALOG_DEFAULT_OPEN


## 合并默认私密词与玩家额外词表（去重、去首尾空白、丢弃空串；支持 "-词" 移除默认词）。
static func private_sub_spot_keywords(extra: Variant = null) -> Array[String]:
	var removed: Array[String] = []
	var added: Array[String] = []
	if extra is Array:
		for item: Variant in (extra as Array):
			if item is String:
				var text: String = (item as String).strip_edges()
				if text.begins_with("-") and text.length() > 1:
					var rm := text.substr(1).strip_edges()
					if not rm.is_empty():
						removed.append(rm)
				elif not text.is_empty():
					added.append(text)
	var out: Array[String] = []
	for word: String in PRIVATE_SUB_SPOT_KEYWORDS_DEFAULT:
		if word not in removed:
			out.append(word)
	for text: String in added:
		if text not in out:
			out.append(text)
	return out


## 极简中文私密房间判定：基于 current_node + current_sub_spot 原始字符串（空串=大区域；非空匹配私密词表）。
## 不调用 find_owner_node_for_sub_spot / resolve_node_id，不依赖英文键翻译，不会把第三方房间误归属本体节点。
static func is_private_sub_spot(spot: Variant, extra_keywords: Variant = null) -> bool:
	if not spot is String:
		return false
	var text: String = (spot as String).strip_edges()
	if text.is_empty():
		return false
	return _hits(text, private_sub_spot_keywords(extra_keywords))


## 防御性读取 CardDB.locations（宿主可能没有该属性或类型不符）。
static func _locations_of(carddb: Node) -> Dictionary:
	if carddb == null:
		return {}
	var raw: Variant = carddb.get("locations")
	return raw if raw is Dictionary else {}


## 从已加载角色卡自动关联各节点 residents（仅读 bind_node / bind_nodes，绝不据此反推闭塞度）。
static func _residents_by_node(characters: Dictionary) -> Dictionary:
	var out := {}
	for cid: Variant in characters:
		if not Content.identifier(cid) or not characters[cid] is Dictionary:
			continue
		var card: Dictionary = characters[cid]
		for node: String in _bindings(card):
			var arr: Array = out.get_or_add(node, [])
			if cid not in arr:
				arr.append(cid)
	return out


## 三层解析合成节点目录：{nodes, disabled}。1) nodes_override 覆写优先；2) 动态发现的新地图按 CATALOG_DEFAULT_OPEN 兜底；
## 3) disabled_nodes 单独标记；residents 仅从角色卡 bind_node/bind_nodes 关联，覆写层显式 residents 为准。
static func build_catalog(nodes_override: Variant, disabled_nodes: Variant, carddb: Node) -> Dictionary:
	var nodes: Dictionary = (nodes_override as Dictionary).duplicate(true) if nodes_override is Dictionary else {}
	var characters: Dictionary = {}
	if carddb != null and carddb.get("characters") is Dictionary:
		characters = carddb.get("characters")
	var residents := _residents_by_node(characters)
	var locations := _locations_of(carddb)
	for node_id: Variant in locations:
		if not node_id is String or (node_id as String).strip_edges().is_empty():
			continue
		if not nodes.has(node_id):
			nodes[node_id] = CATALOG_DEFAULT_OPEN.duplicate(true)
	for node_id: Variant in nodes:
		if not nodes[node_id] is Dictionary:
			continue
		var row: Dictionary = nodes[node_id]
		# 局部覆写节点用 CATALOG_DEFAULT_OPEN 补齐缺键，保证黑名单默认开放语义完整。
		for k: String in CATALOG_DEFAULT_OPEN:
			if not row.has(k):
				row[k] = CATALOG_DEFAULT_OPEN[k]
		if not row.has("residents") and residents.has(node_id):
			row["residents"] = (residents[node_id] as Array).duplicate()
	var disabled := {}
	if disabled_nodes is Array:
		for node: Variant in (disabled_nodes as Array):
			if node is String and not (node as String).is_empty():
				disabled[node] = true
	return { "nodes": nodes, "disabled": disabled }


## Stage P4 原生日程撞车判定：目标角色已有原生外部行程（node≠current 且 start≤now<end 且未 concluded）→ 不得强拉。
## 只读 daily_roam_plan，不写宿主。
static func has_native_conflict(plan: Variant, cid: String, location: String, mins: int, day: int) -> bool:
	if not plan is Dictionary or cid.is_empty() or location.is_empty():
		return false
	var rows: Variant = (plan as Dictionary).get(cid)
	if not rows is Array:
		return false
	for row: Variant in (rows as Array):
		if not _active_roam(row, day, mins):
			continue
		if str((row as Dictionary).get("node", "")) != location:
			return true
	return false
