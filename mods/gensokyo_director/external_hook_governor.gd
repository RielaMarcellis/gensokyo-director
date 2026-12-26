extends RefCounted
## L1 外部信箱前置安检站：进入调度前对全部外部信箱钩子与原生记忆钩子做确定性治理。
## 仅可 preload L0（defaults/rhythm）；纯结构化 canonical_key，严禁任何中文文案前缀正则硬折。
## 职责：canonical_key 构造 → 双重销账过滤 → 同源跨人折叠 → 每角色并发上限=1 → 语义分流曲线。

const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const Rhythm = preload("res://mods/gensokyo_director/director_rhythm.gd")
const Types = preload("res://mods/gensokyo_director/director_types.gd")
const KIND_PROMISE := "promise"
const KIND_GRUDGE := "grudge"
const KIND_OTHER := "other"
const HOOK_ID_MAX := 128
const HOOK_TYPE_MAX := 64


## 纯结构化主题键：仅当显式携带非空 origin_event_id（或 canonical_id）时构造 type|origin；
## 缺失/超长时返回 ""，绝不靠文案正则猜测，也不构造会被账本丢弃的 canonical_key。
static func canonical_key_of(entry: Dictionary) -> String:
	var origin: String = _origin_id(entry)
	if origin.is_empty():
		return ""
	var kind := _s(entry.get("type")).strip_edges()
	if kind.is_empty():
		kind = _s(entry.get("kind")).strip_edges()
	if kind.is_empty() or kind.length() > HOOK_TYPE_MAX:
		return ""
	return kind + "|" + origin


## 结构化来源 ID：origin 优先、canonical_id 兜底；去空白后为空视为缺失（试下一键）。
## 超 HOOK_ID_MAX(128) 直接返回 ""（与 Schema.valid_consumed_key 对齐，不构造被丢弃的键）。
static func _origin_id(entry: Dictionary) -> String:
	for key: String in ["origin_event_id", "canonical_id"]:
		var v: Variant = entry.get(key)
		if v is String:
			var s: String = (v as String).strip_edges()
			if s.is_empty():
				continue
			return "" if s.length() > HOOK_ID_MAX else s
	return ""


## 语义分类：grudge / promise / other。type 缺省回退 kind。未显式声明约定的自由文本
## （如 unfinished_tease 等）归 other，绝不再冒充 promise 触发临期提权。
static func _kind_of(entry: Dictionary) -> String:
	var k := _s(entry.get("kind"))
	var t := _s(entry.get("type"))
	if k == KIND_GRUDGE or t == KIND_GRUDGE:
		return KIND_GRUDGE
	if k == KIND_PROMISE or entry.get("is_promise", false) == true \
			or t in ["promise", "untracked_promise", "memory_hook"]:
		return KIND_PROMISE
	return KIND_OTHER


## 归一化单条外部/原生钩子为定型 HookItem；非法项返回 null（fail_open 由调用方计数）。
static func _normalize_item(raw: Variant) -> Types.HookItem:
	if not raw is Dictionary:
		return null
	var entry: Dictionary = raw
	var hook_id := _s(entry.get("hook_id"))
	if hook_id.is_empty() or hook_id.length() > HOOK_ID_MAX:
		return null
	var char_id := _s(entry.get("char_id"))
	if not _identifier(char_id):
		return null
	var item := Types.HookItem.from_dict(entry)
	item.hook_id = hook_id
	item.char_id = char_id
	item.kind = _kind_of(entry)
	item.type = _s(entry.get("type"))
	item.summary = _s(entry.get("summary"))
	item.origin_event_id = _origin_id(entry)
	item.canonical_key = canonical_key_of(entry)
	return item


## 归一化单条外部/原生钩子；非法项返回空字典（fail_open 由调用方计数）。
static func _normalize(raw: Variant) -> Dictionary:
	var item := _normalize_item(raw)
	return {} if item == null else item.to_dict()


## 治理主入口：entries 为外部信箱 + 原生记忆钩子混合数组，ctx 携带 curr_day/people/consumed。
static func govern(entries: Variant, ctx: Dictionary) -> Dictionary:
	var curr_day: int = int(ctx.get("curr_day", 0))
	var people: Dictionary = _dict(ctx.get("people"))
	var consumed: Dictionary = _dict(ctx.get("consumed"))
	var cfg: Dictionary = ctx.get("rhythm_cfg") if ctx.get("rhythm_cfg") is Dictionary else Defaults.rhythm_context()
	var diagnostics := { "fail_open": 0, "folded_cross_char": 0, "suppressed_char_cap": 0 }
	var normalized: Array[Types.HookItem] = []
	var seen_ids := {}
	for raw: Variant in _list(entries):
		var item := _normalize_item(raw)
		if item == null:
			diagnostics["fail_open"] += 1
			continue
		var hid: String = item.hook_id
		if seen_ids.has(hid):
			continue  # hook_id 精确去重
		seen_ids[hid] = true
		# 过滤已过期与未来钩子，避免过期条目霸占每角色并发上限=1坑位、确保过期后次优自动递补。
		if curr_day > 0:
			if item.has_expires and item.expires_day < curr_day:
				continue
			if item.source_day > curr_day:
				continue
		# 双重销账：已消费的 hook_id 或非空 canonical_key 一律过滤（阻止换 ID 复读）。
		if consumed.has(hid):
			continue
		var ck: String = item.canonical_key
		if not ck.is_empty() and consumed.has(ck):
			continue
		normalized.append(item)
	# 同源跨人折叠（仅基于非空 canonical_key）
	var kept: Array[Types.HookItem] = []
	var groups := {}
	for item: Types.HookItem in normalized:
		var ck: String = item.canonical_key
		if ck.is_empty():
			kept.append(item)
		else:
			if not groups.has(ck):
				var bucket: Array[Types.HookItem] = []
				groups[ck] = bucket
			(groups[ck] as Array).append(item)
	for ck: Variant in groups:
		var arr: Array = groups[ck]
		var chars := {}
		for item: Types.HookItem in arr:
			chars[item.char_id] = true
		if chars.size() <= 1:
			for item: Types.HookItem in arr:
				kept.append(item)
			continue
		var winner := _fold_winner_item(arr, people)
		kept.append(winner)
		for item: Types.HookItem in arr:
			if item != winner:
				diagnostics["folded_cross_char"] += 1
	# 每角色并发上限 = 1
	var by_char := {}
	for item: Types.HookItem in kept:
		var cid: String = item.char_id
		if not by_char.has(cid):
			var bucket: Array[Types.HookItem] = []
			by_char[cid] = bucket
		(by_char[cid] as Array).append(item)
	var active_items: Array[Types.HookItem] = []
	var suppressed_items: Array[Types.HookItem] = []
	for cid: Variant in by_char:
		var arr: Array = by_char[cid]
		var best: Types.HookItem = arr[0]
		for item: Types.HookItem in arr:
			if _better_item(item, best):
				best = item
		for item: Types.HookItem in arr:
			if item != best:
				suppressed_items.append(item)
				diagnostics["suppressed_char_cap"] += 1
		active_items.append(best)
	for item: Types.HookItem in active_items:
		item.u_hook = _u_hook_item(item, curr_day, cfg)
		item.has_u_hook = true
	active_items.sort_custom(func(a: Types.HookItem, b: Types.HookItem) -> bool: return a.hook_id < b.hook_id)
	suppressed_items.sort_custom(func(a: Types.HookItem, b: Types.HookItem) -> bool: return a.hook_id < b.hook_id)
	var active: Array = []
	for item: Types.HookItem in active_items:
		active.append(item.to_dict())
	var suppressed: Array = []
	for item: Types.HookItem in suppressed_items:
		suppressed.append(item.to_dict())
	return { "active": active, "suppressed": suppressed, "diagnostics": diagnostics }


static func _fold_winner_item(arr: Array, people: Dictionary) -> Types.HookItem:
	var hits: Array = arr.filter(func(e: Types.HookItem) -> bool:
		return _summary_hits(e.summary, e.char_id, people))
	var cands: Array = hits if not hits.is_empty() else arr
	var best: Types.HookItem = cands[0]
	for item: Types.HookItem in cands:
		if _higher_affection_item(item, best, people):
			best = item
	return best


static func _higher_affection_item(a: Types.HookItem, b: Types.HookItem, people: Dictionary) -> bool:
	var aa: float = _affection_for_char(a.char_id, people)
	var ab: float = _affection_for_char(b.char_id, people)
	if not is_equal_approx(aa, ab):
		return aa > ab
	return a.char_id < b.char_id


static func _affection_for_char(char_id: String, people: Dictionary) -> float:
	var p: Dictionary = _dict(people.get(char_id))
	var av: Variant = p.get("affection", 0.0)
	return float(av) if _num(av) else 0.0


static func _better_item(a: Types.HookItem, b: Types.HookItem) -> bool:
	var ap: bool = a.kind == KIND_PROMISE
	var bp: bool = b.kind == KIND_PROMISE
	if ap != bp:
		return ap
	if a.kind == KIND_PROMISE:
		if a.has_expires and b.has_expires and a.expires_day != b.expires_day:
			return a.expires_day < b.expires_day
		if a.has_expires != b.has_expires:
			return a.has_expires
		if a.source_day != b.source_day:
			return a.source_day > b.source_day
		return a.hook_id < b.hook_id
	if a.source_day != b.source_day:
		return a.source_day > b.source_day
	return a.hook_id < b.hook_id


static func _u_hook_item(e: Types.HookItem, curr_day: int, cfg: Dictionary) -> float:
	if e.kind == KIND_PROMISE:
		if e.has_expires:
			var d_rem: int = e.expires_day - curr_day
			return Rhythm.promise_urgency(d_rem, cfg)
		return 1.0
	if e.kind == KIND_GRUDGE:
		var age: int = maxi(0, curr_day - e.source_day)
		return Rhythm.grudge_freshness(age, cfg)
	return 1.0


static func _fold_winner(arr: Array, people: Dictionary) -> Dictionary:
	var hits: Array = arr.filter(func(e: Dictionary) -> bool:
		return _summary_hits(str(e.get("summary", "")), str(e.get("char_id", "")), people))
	var cands: Array = hits if not hits.is_empty() else arr
	var best: Dictionary = cands[0]
	for e: Dictionary in cands:
		if _higher_affection(e, best, people):
			best = e
	return best


## 高好感优先，再按 char_id 字典序唯一决胜。
static func _higher_affection(a: Dictionary, b: Dictionary, people: Dictionary) -> bool:
	var aa: float = _affection(a, people)
	var ab: float = _affection(b, people)
	if not is_equal_approx(aa, ab):
		return aa > ab
	return str(a.get("char_id", "")) < str(b.get("char_id", ""))


## 摘要是否显式命中自身角色名或别名。
static func _summary_hits(summary: String, char_id: String, people: Dictionary) -> bool:
	var p: Dictionary = _dict(people.get(char_id))
	var names: Array = []
	var nm := _s(p.get("name"))
	if not nm.is_empty():
		names.append(nm)
	for alias: Variant in _list(p.get("aliases")):
		var a := _s(alias)
		if not a.is_empty():
			names.append(a)
	for cand: String in names:
		if summary.contains(cand):
			return true
	return false


static func _affection(e: Dictionary, people: Dictionary) -> float:
	var own: Variant = e.get("affection")
	if _num(own):
		return float(own)
	var p: Dictionary = _dict(people.get(str(e.get("char_id", ""))))
	var av: Variant = p.get("affection", 0.0)
	return float(av) if _num(av) else 0.0


## 每角色唯一最高优：promise 严格高于 grudge/other；
## promise 取 expires 最早→source 较新→hook_id 字典序；
## 非 promise（grudge/other）取 source 最新→hook_id 字典序。
static func _better(a: Dictionary, b: Dictionary) -> bool:
	var ap: bool = a.kind == KIND_PROMISE
	var bp: bool = b.kind == KIND_PROMISE
	if ap != bp:
		return ap
	if a.kind == KIND_PROMISE:
		var ah: bool = a.has_expires
		var bh: bool = b.has_expires
		if ah and bh and int(a.expires_day) != int(b.expires_day):
			return int(a.expires_day) < int(b.expires_day)
		if ah != bh:
			return ah
		if int(a.source_day) != int(b.source_day):
			return int(a.source_day) > int(b.source_day)
		return str(a.hook_id) < str(b.hook_id)
	if int(a.source_day) != int(b.source_day):
		return int(a.source_day) > int(b.source_day)
	return str(a.hook_id) < str(b.hook_id)


static func _u_hook(e: Dictionary, curr_day: int, cfg: Dictionary) -> float:
	if e.kind == KIND_PROMISE:
		if e.has_expires:
			var d_rem: int = int(e.expires_day) - curr_day
			return Rhythm.promise_urgency(d_rem, cfg)
		return 1.0
	if e.kind == KIND_GRUDGE:
		var age: int = maxi(0, curr_day - int(e.source_day))
		return Rhythm.grudge_freshness(age, cfg)
	return 1.0


# ---------------------------------------------------------------- 类型小工具
static func _identifier(v: String) -> bool:
	if v.is_empty() or v.length() > 64:
		return false
	for i: int in v.length():
		var c: int = v.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95):
			return false
	return true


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
