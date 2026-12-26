extends RefCounted
## L0 领域数据模型层：定义 HookItem / CandidateRow / CharProfile 三个定型内部类。
## 严格零依赖（无任何外部脚本引用、无全局符号声明、不触碰场景树/Autoload）。
## 外部 JSON / 宿主 API / 既有 Dictionary 边界通过 from_dict() 与 to_dict() 无损往返。


class HookItem extends RefCounted:
	var hook_id: String = ""
	var char_id: String = ""
	var kind: String = "other"
	var type: String = ""
	var summary: String = ""
	var origin_event_id: String = ""
	var canonical_key: String = ""
	var expires_day: int = -1
	var has_expires: bool = false
	var source_day: int = 0
	var types: Array[String] = []
	var has_types: bool = false
	var is_promise: bool = false
	var has_is_promise: bool = false
	var source_total_mins: int = -1
	var has_source_total_mins: bool = false
	var hist_len: int = 0
	var has_hist_len: bool = false
	var overdue_days: int = 0
	var has_overdue_days: bool = false
	var u_hook: float = 0.0
	var has_u_hook: bool = false
	var source: String = ""

	static func from_dict(d: Dictionary) -> HookItem:
		var item := HookItem.new()
		item.hook_id = _str(d.get("hook_id"))
		item.char_id = _str(d.get("char_id"))
		var raw_kind := _str(d.get("kind"))
		item.kind = raw_kind if not raw_kind.is_empty() else "other"
		item.type = _str(d.get("type"))
		item.summary = _str(d.get("summary"))
		item.origin_event_id = _str(d.get("origin_event_id"))
		item.canonical_key = _str(d.get("canonical_key"))
		var ed: Variant = d.get("expires_day")
		if not _num(ed):
			ed = d.get("due_day")
		if _num(ed):
			item.expires_day = int(ed)
			var he: Variant = d.get("has_expires")
			item.has_expires = he if he is bool else (item.expires_day >= 0)
		else:
			item.expires_day = -1
			item.has_expires = false
		item.source_day = _int(d.get("source_day"), 0)
		if d.has("types"):
			item.has_types = true
			item.types = _str_arr(d.get("types"))
		if d.has("is_promise"):
			item.has_is_promise = true
			item.is_promise = _bool(d.get("is_promise"), false)
		if d.has("source_total_mins"):
			item.has_source_total_mins = true
			item.source_total_mins = _int(d.get("source_total_mins"), -1)
		if d.has("hist_len"):
			item.has_hist_len = true
			item.hist_len = _int(d.get("hist_len"), 0)
		if d.has("overdue_days"):
			item.has_overdue_days = true
			item.overdue_days = _int(d.get("overdue_days"), 0)
		var uh: Variant = d.get("u_hook")
		if _num(uh):
			item.has_u_hook = true
			item.u_hook = float(uh)
		item.source = _str(d.get("source"))
		return item

	func to_dict() -> Dictionary:
		var out := {
			"hook_id": hook_id,
			"char_id": char_id,
			"kind": kind,
			"type": type,
			"summary": summary,
			"origin_event_id": origin_event_id,
			"canonical_key": canonical_key,
			"expires_day": expires_day,
			"has_expires": has_expires,
			"source_day": source_day,
		}
		if has_types:
			out["types"] = types.duplicate()
		if has_is_promise:
			out["is_promise"] = is_promise
		if has_source_total_mins:
			out["source_total_mins"] = source_total_mins
		if has_hist_len:
			out["hist_len"] = hist_len
		if has_overdue_days:
			out["overdue_days"] = overdue_days
		if has_u_hook:
			out["u_hook"] = u_hook
		if not source.is_empty():
			out["source"] = source
		return out

	static func _str(v: Variant, fallback: String = "") -> String:
		return str(v) if (v is String or v is StringName) else fallback

	static func _bool(v: Variant, fallback: bool = false) -> bool:
		return v if v is bool else fallback

	static func _num(v: Variant) -> bool:
		return (v is int or v is float) and is_finite(float(v))

	static func _int(v: Variant, fallback: int = 0) -> int:
		if v is int:
			return v
		if v is float and is_finite(v):
			return int(v)
		return fallback

	static func _str_arr(v: Variant) -> Array[String]:
		var out: Array[String] = []
		if v is Array or v is PackedStringArray:
			for x: Variant in v:
				if x is String or x is StringName:
					out.append(str(x))
		return out


class CandidateRow extends RefCounted:
	var card: Dictionary = {}
	var cid: String = ""
	var name: String = ""
	var group: String = ""
	var tone: String = ""
	var negative: bool = false
	var f: float = 0.0
	var hooks: int = 0
	var k: int = 0
	var recovery: float = 1.0
	var decay: float = 1.0
	var roam: bool = false
	var relation: String = ""
	var scene_mult: float = 1.0
	var presence: String = ""
	var char_tier: int = 5
	var night_blocked: bool = false
	var traveler_mult: float = 1.0
	var remote: bool = false
	var explore: float = 1.0
	var cluster: String = ""
	var world_mult: float = 1.0
	var budget: float = 0.0
	var weight: float = 0.0
	var pre_scene: float = 0.0
	var has_pre_scene: bool = false
	var co_present: bool = false
	var has_co_present: bool = false
	var co_present_ids: Array = []
	var has_co_present_ids: bool = false
	var solo: bool = false
	var has_solo: bool = false
	var group_id: String = ""
	var has_group_id: bool = false
	var group_members: Array = []
	var has_group_members: bool = false
	var track: String = ""
	var has_track: bool = false
	var hook_id: String = ""
	var has_hook_id: bool = false
	var hook_summary: String = ""
	var has_hook_summary: bool = false
	var hook_source: String = ""
	var has_hook_source: bool = false
	var hook_types: Array = []
	var has_hook_types: bool = false
	var hook: Dictionary = {}
	var has_hook: bool = false
	var urgency: float = 1.0
	var has_urgency: bool = false
	var canonical_key: String = ""
	var has_canonical_key: bool = false
	var soft_move: bool = false
	var has_soft_move: bool = false
	var remote_cooldown_mins: int = 0
	var has_remote_cooldown_mins: bool = false
	var arrival_reason: String = ""
	var has_arrival_reason: bool = false
	var cooldown_mins: int = -1

	static func from_dict(d: Dictionary) -> CandidateRow:
		var r := CandidateRow.new()
		r.card = d.get("card") as Dictionary if d.get("card") is Dictionary else {}
		r.cid = _str(d.get("cid"))
		r.name = _str(d.get("name"))
		r.group = _str(d.get("group"))
		r.tone = _str(d.get("tone"))
		r.negative = _bool(d.get("negative"), false)
		r.f = _flt(d.get("f"), 0.0)
		r.hooks = _int(d.get("hooks"), 0)
		r.k = _int(d.get("k"), 0)
		r.recovery = _flt(d.get("recovery"), 1.0)
		r.decay = _flt(d.get("decay"), 1.0)
		r.roam = _bool(d.get("roam"), false)
		r.relation = _str(d.get("relation"))
		r.scene_mult = _flt(d.get("scene_mult"), 1.0)
		r.presence = _str(d.get("presence"))
		r.char_tier = _int(d.get("char_tier"), 5)
		r.night_blocked = _bool(d.get("night_blocked"), false)
		r.traveler_mult = _flt(d.get("traveler_mult"), 1.0)
		r.remote = _bool(d.get("remote"), false)
		r.explore = _flt(d.get("explore"), 1.0)
		r.cluster = _str(d.get("cluster"))
		r.world_mult = _flt(d.get("world_mult"), 1.0)
		r.budget = _flt(d.get("budget"), 0.0)
		r.weight = _flt(d.get("weight"), 0.0)
		if d.has("pre_scene"):
			r.has_pre_scene = true
			r.pre_scene = _flt(d.get("pre_scene"), 0.0)
		if d.has("co_present"):
			r.has_co_present = true
			r.co_present = _bool(d.get("co_present"), false)
		if d.has("co_present_ids"):
			r.has_co_present_ids = true
			r.co_present_ids = _arr(d.get("co_present_ids"))
		if d.has("solo"):
			r.has_solo = true
			r.solo = _bool(d.get("solo"), false)
		if d.has("group_id"):
			r.has_group_id = true
			r.group_id = _str(d.get("group_id"))
		if d.has("group_members"):
			r.has_group_members = true
			r.group_members = _arr(d.get("group_members"))
		if d.has("track"):
			r.has_track = true
			r.track = _str(d.get("track"))
		if d.has("hook_id"):
			r.has_hook_id = true
			r.hook_id = _str(d.get("hook_id"))
		if d.has("hook_summary"):
			r.has_hook_summary = true
			r.hook_summary = _str(d.get("hook_summary"))
		if d.has("hook_source"):
			r.has_hook_source = true
			r.hook_source = _str(d.get("hook_source"))
		if d.has("hook_types"):
			r.has_hook_types = true
			r.hook_types = _arr(d.get("hook_types"))
		if d.has("hook"):
			r.has_hook = true
			r.hook = d.get("hook") as Dictionary if d.get("hook") is Dictionary else {}
		if d.has("urgency"):
			r.has_urgency = true
			r.urgency = _flt(d.get("urgency"), 1.0)
		if d.has("canonical_key"):
			r.has_canonical_key = true
			r.canonical_key = _str(d.get("canonical_key"))
		if d.has("soft_move"):
			r.has_soft_move = true
			r.soft_move = _bool(d.get("soft_move"), false)
		if d.has("remote_cooldown_mins"):
			r.has_remote_cooldown_mins = true
			r.remote_cooldown_mins = _int(d.get("remote_cooldown_mins"), 0)
		if d.has("arrival_reason"):
			r.has_arrival_reason = true
			r.arrival_reason = _str(d.get("arrival_reason"))
		var cd := _int(d.get("cooldown_mins"), -1)
		r.cooldown_mins = cd if cd >= 0 else -1
		return r

	func to_dict() -> Dictionary:
		var out := {
			"card": card,
			"cid": cid,
			"name": name,
			"group": group,
			"tone": tone,
			"negative": negative,
			"f": f,
			"hooks": hooks,
			"k": k,
			"recovery": recovery,
			"decay": decay,
			"roam": roam,
			"relation": relation,
			"scene_mult": scene_mult,
			"presence": presence,
			"char_tier": char_tier,
			"night_blocked": night_blocked,
			"traveler_mult": traveler_mult,
			"remote": remote,
			"explore": explore,
			"cluster": cluster,
			"world_mult": world_mult,
			"budget": budget,
			"weight": weight,
		}
		if has_pre_scene:
			out["pre_scene"] = pre_scene
		if has_co_present:
			out["co_present"] = co_present
		if has_co_present_ids:
			out["co_present_ids"] = co_present_ids.duplicate()
		if has_solo:
			out["solo"] = solo
		if has_group_id:
			out["group_id"] = group_id
		if has_group_members:
			out["group_members"] = group_members.duplicate()
		if has_track:
			out["track"] = track
		if has_hook_id:
			out["hook_id"] = hook_id
		if has_hook_summary:
			out["hook_summary"] = hook_summary
		if has_hook_source:
			out["hook_source"] = hook_source
		if has_hook_types:
			out["hook_types"] = hook_types.duplicate()
		if has_hook:
			out["hook"] = hook
		if has_urgency:
			out["urgency"] = urgency
		if has_canonical_key:
			out["canonical_key"] = canonical_key
		if has_soft_move:
			out["soft_move"] = soft_move
		if has_remote_cooldown_mins:
			out["remote_cooldown_mins"] = remote_cooldown_mins
		if has_arrival_reason:
			out["arrival_reason"] = arrival_reason
		if cooldown_mins >= 0:
			out["cooldown_mins"] = cooldown_mins
		return out

	static func _str(v: Variant, fallback: String = "") -> String:
		return str(v) if (v is String or v is StringName) else fallback

	static func _bool(v: Variant, fallback: bool = false) -> bool:
		return v if v is bool else fallback

	static func _int(v: Variant, fallback: int = 0) -> int:
		if v is int:
			return v
		if v is float and is_finite(v):
			return int(v)
		return fallback

	static func _flt(v: Variant, fallback: float = 0.0) -> float:
		if (v is int or v is float) and is_finite(float(v)):
			return float(v)
		return fallback

	static func _arr(v: Variant) -> Array:
		if v is Array:
			return (v as Array).duplicate()
		if v is PackedStringArray:
			return Array(v)
		return []


class CharProfile extends RefCounted:
	var name: String = ""
	var known: bool = false
	var enabled: bool = true
	var gender: String = "female"
	var close_to: Array[String] = []
	var is_lover: bool = false
	var agenda: Array[String] = []
	var exempt_nodes: Array[String] = []
	var affection: float = 0.0
	var memos: int = 0
	var deep: int = 0
	var tags: Array[String] = []
	var trait_mult: float = 1.0
	var power_tier: int = 5
	var domain_tags: Array[String] = []
	var home_nodes: Array[String] = []
	var aliases: Array[String] = []
	var has_bind_node: bool = false
	var bind_node: String = ""

	static func from_dict(d: Dictionary) -> CharProfile:
		var p := CharProfile.new()
		p.name = _str(d.get("name"))
		p.known = _bool(d.get("known"), false)
		p.enabled = _bool(d.get("enabled"), true)
		var g := _str(d.get("gender"), "female").strip_edges().to_lower()
		p.gender = g if (g == "female" or g == "male") else "female"
		p.close_to = _str_arr(d.get("close_to"))
		p.is_lover = _bool(d.get("is_lover"), false)
		p.agenda = _str_arr(d.get("agenda"))
		p.exempt_nodes = _str_arr(d.get("exempt_nodes"))
		p.affection = _flt(d.get("affection"), 0.0)
		p.memos = maxi(0, _int(d.get("memos"), 0))
		p.deep = maxi(0, _int(d.get("deep"), 0))
		p.tags = _str_arr(d.get("tags"))
		p.trait_mult = _flt(d.get("trait_mult"), 1.0)
		var tv := _int(d.get("power_tier"), 5)
		p.power_tier = tv if (tv >= 0 and tv <= 5) else 5
		p.domain_tags = _str_arr(d.get("domain_tags"))
		p.home_nodes = _str_arr(d.get("home_nodes"))
		p.aliases = _str_arr(d.get("aliases"))
		if d.has("bind_node") and d.get("bind_node") is String:
			p.has_bind_node = true
			p.bind_node = d.get("bind_node")
		else:
			p.has_bind_node = false
			p.bind_node = ""
		return p

	func to_dict() -> Dictionary:
		var out := {
			"name": name,
			"known": known,
			"enabled": enabled,
			"gender": gender,
			"close_to": close_to.duplicate(),
			"is_lover": is_lover,
			"agenda": agenda.duplicate(),
			"exempt_nodes": exempt_nodes.duplicate(),
			"affection": affection,
			"memos": memos,
			"deep": deep,
			"tags": tags.duplicate(),
			"trait_mult": trait_mult,
			"power_tier": power_tier,
			"domain_tags": domain_tags.duplicate(),
			"home_nodes": home_nodes.duplicate(),
			"aliases": aliases.duplicate(),
		}
		if has_bind_node:
			out["bind_node"] = bind_node
		return out

	static func _str(v: Variant, fallback: String = "") -> String:
		return str(v) if (v is String or v is StringName) else fallback

	static func _bool(v: Variant, fallback: bool = false) -> bool:
		return v if v is bool else fallback

	static func _int(v: Variant, fallback: int = 0) -> int:
		if v is int:
			return v
		if v is float and is_finite(v):
			return int(v)
		return fallback

	static func _flt(v: Variant, fallback: float = 0.0) -> float:
		if (v is int or v is float) and is_finite(float(v)):
			return float(v)
		return fallback

	static func _str_arr(v: Variant) -> Array[String]:
		var out: Array[String] = []
		if v is Array or v is PackedStringArray:
			for x: Variant in v:
				if x is String or x is StringName:
					out.append(str(x))
		return out
