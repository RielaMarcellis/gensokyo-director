extends RefCounted
## gensokyo-director v1.1 三态室内地点精确白名单（严格对齐 SPEC.md §3.2）
## v1.5 Wave 0：9 张静态表与 INDOOR_LIGHT_HINT 已外置到 defaults/indoor_spots.json。
## 加载契约：res:// 资源路径 + 单次惰性缓存；缺失/损坏只告警并安全降级为空表，绝不崩溃。

const PATH := "res://mods/gensokyo_director/defaults/indoor_spots.json"

static var _LOADED: bool = false
static var _CACHE: Dictionary = {}
static var INDOOR_NODES: Dictionary = _table("INDOOR_NODES")
static var PRIVATE_ROOMS: Dictionary = _table("PRIVATE_ROOMS")
static var PRIVATE_KEYWORDS: Array[String] = _strings("PRIVATE_KEYWORDS")
static var BATH_SPOTS_PUBLIC: Dictionary = _table("BATH_SPOTS_PUBLIC")
static var BATH_SPOTS_PRIVATE: Dictionary = _table("BATH_SPOTS_PRIVATE")
static var BATH_SPOTS_INDOOR: Dictionary = _table("BATH_SPOTS_INDOOR")
static var LODGING_INDOOR_SPOTS: Dictionary = _table("LODGING_INDOOR_SPOTS")
static var PUBLIC_INDOOR_SPOTS: Dictionary = _table("PUBLIC_INDOOR_SPOTS")
static var OUTDOOR_EXPLICIT_SPOTS: Dictionary = _table("OUTDOOR_EXPLICIT_SPOTS")
static var INDOOR_LIGHT_HINT: String = _hint()


static func _data() -> Dictionary:
	if not _LOADED:
		_LOADED = true
		var file := FileAccess.open(PATH, FileAccess.READ)
		if file == null:
			push_warning("indoor_spots.json 缺失，室内地点白名单退回空表")
		else:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if parsed is Dictionary:
				_CACHE = parsed
			else:
				push_warning("indoor_spots.json 不可解析，室内地点白名单退回空表")
	return _CACHE


static func _table(key: String) -> Dictionary:
	var v: Variant = _data().get(key, {})
	return v if v is Dictionary else {}


static func _strings(key: String) -> Array[String]:
	var out: Array[String] = []
	var v: Variant = _data().get(key, [])
	if v is Array:
		for item: Variant in v:
			if item is String:
				out.append(item)
	return out


static func _hint() -> String:
	var v: Variant = _data().get("INDOOR_LIGHT_HINT", "")
	return v if v is String else ""


static func is_bath_same_gender_spot(sub_spot: String) -> bool:
	var s := sub_spot.strip_edges()
	return BATH_SPOTS_PUBLIC.has(s) or BATH_SPOTS_PRIVATE.has(s)


static func classify_indoor_state(node_id: String, sub_spot: String, extra_private: Variant = null) -> String:
	var s := sub_spot.strip_edges()
	if s == "" or s == "主区域":
		return "indoor" if INDOOR_NODES.has(node_id) else "outdoor"
	if OUTDOOR_EXPLICIT_SPOTS.has(s):
		return "outdoor"
	if PRIVATE_ROOMS.has(s) or BATH_SPOTS_INDOOR.has(s) or LODGING_INDOOR_SPOTS.has(s) or PUBLIC_INDOOR_SPOTS.has(s):
		return "indoor"
	var removed: Array[String] = []
	var added: Array[String] = []
	if extra_private is Array:
		for item: Variant in (extra_private as Array):
			if item is String:
				var text := (item as String).strip_edges()
				if text.begins_with("-") and text.length() > 1:
					var rm := text.substr(1).strip_edges()
					if not rm.is_empty():
						removed.append(rm)
				elif not text.is_empty():
					added.append(text)
	for kw: String in PRIVATE_KEYWORDS:
		if kw not in removed and s.find(kw) != -1:
			return "indoor"
	for kw: String in added:
		if s.find(kw) != -1:
			return "indoor"
	return "unknown"
