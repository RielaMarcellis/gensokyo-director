extends RefCounted
## GameState 只读适配。无角色槽位 API：身份键不含时刻；时刻和历史另作读档游标。

const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const Spots = preload("res://mods/gensokyo_director/indoor_spots_v1_1.gd")
# 精确子地点才认房主；自家主卧和只命中关键词的扩展房间均不猜人。
# v1.5 Wave 0：17 项静态表已外置到 defaults/room_owners.json；未命中仍缺省返回 ""。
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
		for item: Variant in extra_keywords:
			if item is String:
				var text: String = item.strip_edges()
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
	if Spots.PRIVATE_ROOMS.has(spot) or Spots.PRIVATE_KEYWORDS.any(func(k: String) -> bool: return k not in removed and k in spot):
		return "other_private"
	# v1.5 Wave 1A W-3：玩家额外私密词经生产快照进入同一判定；仅在既有分类未命中时兜底，不改既有档位。
	if is_private_sub_spot(spot, extra_keywords):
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
	if not row is Dictionary or not row.get("node") is String or row.node.is_empty():
		return false
	if row.get("concluded", false) == true or row.get("stood_up_settled", false) == true:
		return false
	var target: Variant = row.get("target_day")
	if Content.finite(target) and int(target) != day:
		return false
	var start: Variant = row.get("start")
	var end: Variant = row.get("end")
	if not Content.finite(start) or not Content.finite(end):
		return false
	if not (0 <= start and start < end and end <= 1440):
		return false
	return int(start) <= mins and mins < int(end)

static func _hits(text: String, words: Array) -> bool:
	for word: Variant in words:
		if word is String and not word.is_empty() and word in text:
			return true
	return false

## 只读 daily_roam_plan：区分「在本节点」与「在别处/本图客房歇息」。
## 返回 {roaming_here, roaming_elsewhere, resting_elsewhere}，均为 cid -> true。
static func roaming_maps(plan: Variant, location: String, mins: int, day: int, spot: String,
		rest_spot_keywords: Array = REST_SPOT_DEFAULT, rest_reason_keywords: Array = REST_REASON_DEFAULT) -> Dictionary:
	var out := {"roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {}}
	if not plan is Dictionary or location.is_empty():
		return out
	for cid: Variant in plan:
		if not Content.identifier(cid) or not plan[cid] is Array:
			continue
		for row: Variant in plan[cid]:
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

static func _roaming_here(sm: Node, node_id: String, mins: int) -> Dictionary:
	var plan: Variant = sm.get("daily_roam_plan") if sm != null else null
	var day := 0
	if sm != null and sm.get("day") != null and Content.finite(sm.get("day")):
		day = int(sm.get("day"))
	var maps := roaming_maps(plan, node_id, mins, day, "")
	return maps.roaming_here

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

# JSON 的数值是 float。只接收可无损表示的非负整数；不让 day × 1440 溢出。
static func _whole(v: Variant) -> bool:
	return v is int or (v is float and is_finite(v) and v == floor(v))

static func clock(gs: Node) -> Dictionary:
	var day: Variant = gs.get("day")
	var mins: Variant = gs.get("time_mins")
	if not _whole(mins) or mins < 0 or mins >= 1440 or not _whole(day) or day < 0:
		return {}
	@warning_ignore("integer_division")
	var last_day: int = (9223372036854775807 - int(mins)) / 1440
	if day > last_day:
		return {}
	return {"day":int(day), "mins":int(mins), "total":int(day) * 1440 + int(mins)}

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
	s.merge(time)
	var private_extra: Variant = options.get("private_sub_spot_keywords_extra", [])
	s.merge({"hist": hist.size(),
		"tail": str(hist.back()) if not hist.is_empty() else "", "history": hist,
		"location": location, "spot": spot, "label": (label + " " + spot).to_lower(),
		"time_slot": _time_slot(time.mins), "indoor_state": Spots.classify_indoor_state(location, spot, private_extra),
		"scene_type": _scene_type(spot.strip_edges(), private_extra),
		"room_owner_id": ROOM_OWNERS.get(spot.strip_edges(), ""),
		"bath_same_gender": Spots.is_bath_same_gender_spot(spot),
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
	if family is Dictionary and is_same(family.get("reproductive_intimacy"), true):
		return "R5 reproductive_intimacy"
	if s.portraits.size() >= 3:
		return "R6 crowded"
	return ""

# 与人物卡一起按抽签回合读取，不在每帧采样中扫描日程。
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
	for cid: Variant in portraits:
		if cid != played and Content.identifier(cid):
			genders.append(characters.get(cid, {}).get("gender", "female"))
	return genders

static func display_name(card: Dictionary, cid: String) -> String:
	var raw: Variant = card.get("name", "")
	if raw is String:
		var full: String = raw.strip_edges().get_slice(" ", 0).get_slice("（", 0).get_slice("(", 0).strip_edges()
		if not full.is_empty():
			return full
	return cid

static func social(gs: Node, db: Node, rules: Dictionary, immersion: Dictionary = {}) -> Dictionary:
	if gs == null or db == null or not db.get("characters") is Dictionary:
		return {}
	var exceptions: Variant = rules.get("characters", {})
	var traits: Variant = rules.get("trait_multipliers", {})
	if not exceptions is Dictionary or not traits is Dictionary:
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
	var partners := _partners(gs)
	# 每次以当前 CardDB 为全集：配置、日程均不能复活已撤出的 MOD 卡。
	for cid: Variant in cards:
		if not Content.identifier(cid) or not cards[cid] is Dictionary:
			continue
		var a: Variant = affection.get(cid, 0)
		var memories: Variant = memos.get(cid, [])
		var interactions: Variant = deep.get(cid, 0)
		if not Content.finite(a) or not memories is Array or (not interactions is Array and not Content.finite(interactions)):
			continue
		var native: Variant = cards[cid].get("tags", [])
		var tags: Array = native.duplicate() if native is Array else []
		var ex: Dictionary = exceptions.get(cid, {})
		if ex.has("tags"):
			tags = ex.tags.duplicate()
		var trait_mult := 1.0
		for tag: Variant in tags:
			if traits.has(tag):
				trait_mult = traits[tag]
				break
		var has_bind_node: bool = cards[cid].has("bind_node")
		var bind_node: Variant = cards[cid].get("bind_node")
		var tier := power_tier_of(ex.get("power_tier"))
		if tier < 0:
			tier = power_tier_of(cards[cid].get("power_tier"))
		if tier < 0:
			var pending: Variant = immersion.get("pending_power_tier", 5)
			tier = clampi(int(pending), 0, 5) if Content.finite(pending) else 5
		var p_entry := {"name": display_name(cards[cid], cid), "known": cid in met or first.has(cid),
			"enabled": ex.get("enabled", true), "gender": ex.get("gender", "female"), "close_to": ex.get("close_to", []).duplicate(),
			"is_lover": partners.has(cid), "agenda": ex.get("agenda", []).duplicate(),
			"exempt_nodes": ex.get("exempt_nodes", []).duplicate() if ex.get("exempt_nodes", []) is Array else [],
			"affection": a, "memos": memories.size(), "deep": interactions.size() if interactions is Array else int(interactions > 0),
			"tags": tags, "trait_mult": ex.get("trait_stay_mult", trait_mult), "power_tier": tier,
			"domain_tags": ex.get("domain_tags", []).duplicate() if ex.get("domain_tags", []) is Array else [],
			"home_nodes": ex.get("home_nodes", []).duplicate() if ex.get("home_nodes", []) is Array else []}
		# v1.5 Stage P1：未声明 bind_node 键的角色不写入 ""，严格区分「无绑定键」与「MOD 显式置空硬锁」。
		if has_bind_node and bind_node is String:
			p_entry["bind_node"] = bind_node
		people[cid] = p_entry
	var sm := gs.get_node_or_null("/root/ScheduleManager") if gs.is_inside_tree() else null
	var location: Variant = gs.get("current_node")
	var spot: Variant = gs.get("current_sub_spot")
	var time := clock(gs)
	var roam := {"roaming_here": {}, "roaming_elsewhere": {}, "resting_elsewhere": {}}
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
	return {"people": people, "hooks": gs.get("memory_hooks"), "present_npc_genders": _bath_genders(gs, exceptions),
		"roaming_here": roam.roaming_here, "roaming_elsewhere": roam.roaming_elsewhere,
		"resting_elsewhere": roam.resting_elsewhere}

# ---------------------------------------------------------------------------
# v1.2 Phase 1B · M1 世界状态只读感知
# 字段与宿主一律以 research/v1_2_interface_probe.md 为准；缺键或类型不符按 pending 处理（中性回退、不报错）。
# 本段只读：不写 GameState / ScheduleManager，也不保留 get_incident_data() 返回的内部字典引用。
# ---------------------------------------------------------------------------

static func _str_list(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array or v is PackedStringArray:
		for x: Variant in v:
			if (x is String or x is StringName) and not str(x).is_empty() and str(x) not in out:
				out.append(str(x))
	return out

## 先按属性读 SEASONS；拿不到再查脚本常量表。GameState 可能被「动态异变录」热挂成子类脚本，
## 常量定义在本体基类上，所以顺着 get_base_script() 往上找。全程只读。
static func _seasons_table(gs: Node) -> Variant:
	if gs == null:
		return null
	var table: Variant = gs.get("SEASONS")
	if table is Array or table is PackedStringArray:
		return table
	var script: Variant = gs.get_script()
	var guard := 0
	while script is Script and guard < 8:
		var consts: Dictionary = script.get_script_constant_map()
		if consts.has("SEASONS"):
			return consts.SEASONS
		script = script.get_base_script()
		guard += 1
	return null

## 季节：GameState.SEASONS[int((day - 1) / 30) % 4]（SPEC 已验）。拿不到四季表时返回 ""（pending）。
static func season_of(gs: Node, day: int) -> String:
	var table: Variant = _seasons_table(gs)
	if not (table is Array or table is PackedStringArray) or table.size() != 4:
		return ""
	@warning_ignore("integer_division")
	var v: Variant = table[(maxi(day, 1) - 1) / 30 % 4]
	return str(v) if v is String or v is StringName else ""

## 异变（探针 §A）：三接口由「动态异变录 v0.4」热挂到 GameState，纯本体没有。
## 未装该 MOD → available = false；活跃但 current 为空或缺键 → 按 pending 视为不活跃。
static func incident_of(gs: Node, day: int) -> Dictionary:
	var out := {"available": false, "active": false, "id": "", "stage": 0, "culprit_id": "",
		"faction_chars": [], "raider_ids": [], "related_nodes": [], "start_day": day, "age_days": 0}
	if gs == null:
		return out
	for method: String in ["is_incident_active", "get_incident_stage", "get_incident_data"]:
		if not gs.has_method(method):
			return out
	out.available = true
	if gs.call("is_incident_active") != true:
		return out
	var data: Variant = gs.call("get_incident_data")  # 内部引用：只读取，不改、不存
	var cur: Variant = data.get("current") if data is Dictionary else null
	if not cur is Dictionary or cur.is_empty():
		return out
	var stage: Variant = gs.call("get_incident_stage")
	var start: Variant = cur.get("start_day")
	var nodes: Array[String] = []
	var clues: Variant = cur.get("clues")
	if clues is Array:
		for clue: Variant in clues:
			var node: Variant = clue.get("node") if clue is Dictionary else null
			if node is String and not node.is_empty() and node not in nodes:
				nodes.append(node)
	var culprit_node: Variant = cur.get("culprit_node")
	if culprit_node is String and not culprit_node.is_empty() and culprit_node not in nodes:
		nodes.append(culprit_node)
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

## 流言（探针 §B）：只读 ScheduleManager.active_rumors（不读 GameState.rumors）。没有 id，用「day|source|topic」组合键。
## 同一组合键（topic / source 去首尾空白）只保留第一条。返回按 day 降序的全部有效条目；疲劳（次数 / 时效）与 Top N 由 GensokyoDirector 结合账本再筛。
static func rumors_of(sm: Node) -> Array:
	var out: Array = []
	var seen := {}
	var raw: Variant = sm.get("active_rumors") if sm != null else null
	if not raw is Array:
		return out
	for r: Variant in raw:
		if not r is Dictionary:
			continue
		var topic: Variant = r.get("topic")
		var day: Variant = r.get("day")
		if not topic is String or topic.strip_edges().is_empty() or not Content.finite(day):
			continue
		var clean_topic: String = topic.strip_edges()
		var source: String = r.source.strip_edges() if r.get("source") is String else ""
		var key := "%d|%s|%s" % [int(day), source, clean_topic]
		if seen.has(key):
			continue
		seen[key] = true
		var holders: Array[String] = []
		var held: Variant = r.get("holders")
		if held is Dictionary:
			for cid: Variant in held:
				if Content.identifier(cid) and Content.finite(held[cid]) and float(held[cid]) > 0.0:
					holders.append(cid)
		for cid: String in _str_list(r.get("discussed_by")):
			if Content.identifier(cid) and cid not in holders:
				holders.append(cid)
		out.append({"key": key, "topic": clean_topic, "day": int(day), "holders": holders})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.day > b.day or (a.day == b.day and a.key < b.key))
	return out

## daily_roam_plan 里「今天、未赴约、未结算」的正式约定行（四个约定键都是可选键，按探针 §C.5 安全读取）。
static func _pending_date(row: Variant, day: int) -> bool:
	if not row is Dictionary or row.get("is_player_date") != true:
		return false
	if row.get("met_player", false) == true or row.get("stood_up_settled", false) == true or row.get("concluded", false) == true:
		return false
	var target: Variant = row.get("target_day")
	return not Content.finite(target) or int(target) == day

## 统一可用性事实（探针 §C 已实锤的维度；监禁 / 封印 / 精神崩溃等不存在的通用字段一律不读）：
##   sick       ScheduleManager.is_char_sick(cid) 或 sick_npcs[cid] > 0
##   departed   GameState.is_recently_departed(cid)
##   danmaku    GameState.danmaku_state.active 时的 opponent_id
##   grudge     ScheduleManager.grudge_npcs 中的字符串元素（元素类型未验，非字符串跳过）
##   player_date  今日挂着未赴约正式约定、且已进入约定前 guard_mins 保护窗的角色
## 异变黑幕由 director_engine.is_character_eligible() 结合卡面 allow_culprit 判断。
## 另返回 date_window：玩家此刻就在某个未完成约定的地点与时间窗内（GensokyoDirector 据此压制随机访客）。
static func availability(gs: Node, sm: Node, cids: Array, day: int, mins: int, node: String, guard_mins: int) -> Dictionary:
	var blocked := {}
	var sick: Variant = sm.get("sick_npcs") if sm != null else null
	var sick_call: bool = sm != null and sm.has_method("is_char_sick")
	var departed_call: bool = gs != null and gs.has_method("is_recently_departed")
	for raw: Variant in cids:
		var cid := str(raw)
		if not Content.identifier(cid):
			continue
		if (sick_call and sm.call("is_char_sick", cid) == true) or (sick is Dictionary and Content.finite(sick.get(cid)) and int(sick[cid]) > 0):
			blocked[cid] = "sick"
		elif departed_call and gs.call("is_recently_departed", cid) == true:
			blocked[cid] = "departed"
	if sm != null:
		for cid: String in _str_list(sm.get("grudge_npcs")):
			if Content.identifier(cid) and not blocked.has(cid):
				blocked[cid] = "grudge"
	var duel: Variant = gs.get("danmaku_state") if gs != null else null
	if duel is Dictionary and duel.get("active") == true and Content.identifier(duel.get("opponent_id")):
		blocked[duel.opponent_id] = "danmaku"
	var date_window := false
	var plan: Variant = sm.get("daily_roam_plan") if sm != null else null
	if plan is Dictionary:
		for cid: Variant in plan:
			if not Content.identifier(cid) or not plan[cid] is Array:
				continue
			for row: Variant in plan[cid]:
				if not _pending_date(row, day):
					continue
				var st: Variant = row.get("start")
				var en: Variant = row.get("end")
				var timed: bool = Content.finite(st) and Content.finite(en)
				if timed and mins >= int(en):
					continue  # 时间窗已过：是否爽约交给本体结算，导演不再保护
				if not timed or mins >= int(st) - guard_mins:
					blocked[cid] = "player_date"
				if row.get("node") is String and row.node == node and (not timed or int(st) <= mins):
					date_window = true
	return {"blocked": blocked, "date_window": date_window}

## {pending_promise} 升级：今天还没赴约的正式约定（只读，导演从不写 is_player_date）。没有返回 ""。
static func date_promise(gs: Node, sm: Node, cid: String, day: int, mins: int) -> String:
	var plan: Variant = sm.get("daily_roam_plan") if sm != null else null
	var rows: Variant = plan.get(cid) if plan is Dictionary else null
	if not rows is Array:
		return ""
	for row: Variant in rows:
		if not _pending_date(row, day) or not row.get("node") is String or row.node.is_empty():
			continue
		var st: Variant = row.get("start")
		var en: Variant = row.get("end")
		if Content.finite(en) and mins >= int(en):
			continue
		var place: String = row.node
		if gs != null and gs.has_method("get_location_display_name"):
			var shown: Variant = gs.call("get_location_display_name", row.node)
			if shown is String and not shown.strip_edges().is_empty():
				place = shown.strip_edges()
		if Content.finite(st):
			@warning_ignore("integer_division")
			return "今天%02d:%02d在%s与你有约" % [int(st) / 60 % 24, int(st) % 60, place.left(16)]
		return "今天在%s与你有约" % place.left(16)
	return ""

# ---------------------------------------------------------------------------
# v1.5 Wave 1A · 真黑名单动态世界目录（WorldCatalog）与极简中文私密判定
# 三层解析优先级（高→低）：玩家拉黑/覆写 > defaults 已知覆写层 > 运行时动态发现默认开放兜底。
# 严禁以居民数量或第三方私人存档键推断开放度/隐私，也不调用宿主模糊反查接口。
# ---------------------------------------------------------------------------

## SPEC §4.2 默认中文私密词表（外置 JSON 可增删，见 store OPTION_DEFAULTS.private_sub_spot_keywords_extra）。
const PRIVATE_SUB_SPOT_KEYWORDS_DEFAULT: Array[String] = ["卧室", "主卧", "寝室", "私室", "汤池", "浴室", "闺房", "寝殿"]
## SPEC §4.1 未知第三方新地图默认档案：单一真源在 Store.CATALOG_DEFAULT_OPEN。
const CATALOG_DEFAULT_OPEN := Store.CATALOG_DEFAULT_OPEN

## 合并默认私密词与玩家额外词表（去重、去首尾空白、丢弃空串；支持 "-词" 移除默认词）。
static func private_sub_spot_keywords(extra: Variant = null) -> Array[String]:
	var removed: Array[String] = []
	var added: Array[String] = []
	if extra is Array:
		for item: Variant in extra:
			if item is String:
				var text: String = item.strip_edges()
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

## 极简中文私密房间判定：严格基于 current_node + current_sub_spot 原始字符串。
## current_sub_spot == "" 视为大地图主区域（非私密室内）；非空时直接匹配中文私密词表。
## 不调用 find_owner_node_for_sub_spot / resolve_node_id，不依赖英文键翻译，故不会把第三方房间误归属本体节点。
static func is_private_sub_spot(spot: Variant, extra_keywords: Variant = null) -> bool:
	if not spot is String:
		return false
	var text: String = spot.strip_edges()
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
		var nodes: Array = []
		var one: Variant = card.get("bind_node")
		if one is String and not one.strip_edges().is_empty():
			nodes.append(one)
		var many: Variant = card.get("bind_nodes")
		if many is Array:
			for n: Variant in many:
				if n is String and not n.strip_edges().is_empty() and n not in nodes:
					nodes.append(n)
		for node: String in nodes:
			var arr: Array = out.get_or_add(node, [])
			if cid not in arr:
				arr.append(cid)
	return out

## 三层解析合成节点目录。返回 {"nodes": {node_id: profile}, "disabled": {node_id: true}}。
## 1) 已知地点覆写（nodes_override，即 OPTION_DEFAULTS.nodes）优先；
## 2) 运行时动态发现 CardDB.locations 中未覆写的新地图，一律按 CATALOG_DEFAULT_OPEN 兜底；
## 3) 玩家拉黑 disabled_nodes 单独标记（不删条目，交由上层整点禁用）。
## residents 仅从角色卡 bind_node / bind_nodes 关联；覆写层已显式给出 residents 时以显式为准。
static func build_catalog(nodes_override: Variant, disabled_nodes: Variant, carddb: Node) -> Dictionary:
	var nodes: Dictionary = (nodes_override as Dictionary).duplicate(true) if nodes_override is Dictionary else {}
	var characters: Dictionary = {}
	if carddb != null and carddb.get("characters") is Dictionary:
		characters = carddb.get("characters")
	var residents := _residents_by_node(characters)
	var locations := _locations_of(carddb)
	for node_id: Variant in locations:
		if not node_id is String or node_id.strip_edges().is_empty():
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
		for node: Variant in disabled_nodes:
			if node is String and not node.is_empty():
				disabled[node] = true
	return {"nodes": nodes, "disabled": disabled}

## Stage P4 原生日程撞车判定：目标角色在当前时刻已有「原生外部行程」
## （node != current_node 且 start <= now < end 且未 concluded）→ 视为撞车，导演不得强拉。
## 只读 daily_roam_plan，不写宿主。
static func has_native_conflict(plan: Variant, cid: String, location: String, mins: int, day: int) -> bool:
	if not plan is Dictionary or cid.is_empty() or location.is_empty():
		return false
	var rows: Variant = plan.get(cid)
	if not rows is Array:
		return false
	for row: Variant in rows:
		if not _active_roam(row, day, mins):
			continue
		if str((row as Dictionary).get("node", "")) != location:
			return true
	return false
