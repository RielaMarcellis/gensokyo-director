extends RefCounted
## L1 外部信箱前置安检站：进入调度前对全部外部信箱钩子与原生记忆钩子做确定性治理。
## 仅可 preload L0（defaults/rhythm）；纯结构化 canonical_key，严禁任何中文文案前缀正则硬折。
## 职责：canonical_key 构造 → 双重销账过滤 → 同源跨人折叠 → 每角色并发上限=1 → 语义分流曲线。

const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const Rhythm = preload("res://mods/gensokyo_director/director_rhythm.gd")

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

## 归一化单条外部/原生钩子；非法项返回空字典（fail_open 由调用方计数）。
static func _normalize(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var entry: Dictionary = raw
	var hook_id := _s(entry.get("hook_id"))
	if hook_id.is_empty() or hook_id.length() > HOOK_ID_MAX:
		return {}
	var char_id := _s(entry.get("char_id"))
	if not _identifier(char_id):
		return {}
	var kind := _kind_of(entry)
	var summary := _s(entry.get("summary"))
	var out := {
		"hook_id": hook_id,
		"char_id": char_id,
		"kind": kind,
		"type": _s(entry.get("type")),
		"summary": summary,
		"origin_event_id": _origin_id(entry),
		"canonical_key": canonical_key_of(entry),
		"expires_day": -1,
		"has_expires": false,
		"source_day": 0,
	}
	var ed: Variant = entry.get("expires_day", entry.get("due_day"))
	if _num(ed):
		out["expires_day"] = int(ed)
		out["has_expires"] = true
	var sd: Variant = entry.get("source_day")
	if _num(sd):
		out["source_day"] = int(sd)
	# 透传可选字段：保障「治理→hook_bus→engine」全链路保真。
	for key: String in ["types", "is_promise", "source_total_mins", "hist_len", "overdue_days", "u_hook"]:
		if entry.has(key):
			out[key] = entry[key]
	var src := _s(entry.get("source"))
	if not src.is_empty():
		out["source"] = src
	return out

## 治理主入口：entries 为外部信箱 + 原生记忆钩子混合数组，ctx 携带 curr_day/people/consumed。
static func govern(entries: Variant, ctx: Dictionary) -> Dictionary:
	var curr_day: int = int(ctx.get("curr_day", 0))
	var people: Dictionary = _dict(ctx.get("people"))
	var consumed: Dictionary = _dict(ctx.get("consumed"))
	var cfg: Dictionary = ctx.get("rhythm_cfg") if ctx.get("rhythm_cfg") is Dictionary else Defaults.rhythm_context()
	var diagnostics := {"fail_open": 0, "folded_cross_char": 0, "suppressed_char_cap": 0}
	var normalized: Array = []
	var seen_ids := {}
	for raw: Variant in _list(entries):
		var e := _normalize(raw)
		if e.is_empty():
			diagnostics["fail_open"] += 1
			continue
		var hid: String = e.hook_id
		if seen_ids.has(hid):
			continue  # hook_id 精确去重
		seen_ids[hid] = true
		# 过滤已过期与未来钩子，避免过期条目霸占每角色并发上限=1坑位、确保过期后次优自动递补。
		if curr_day > 0:
			if bool(e.get("has_expires", false)) and int(e.get("expires_day", -1)) < curr_day:
				continue
			if int(e.get("source_day", 0)) > curr_day:
				continue
		# 双重销账：已消费的 hook_id 或非空 canonical_key 一律过滤（阻止换 ID 复读）。
		if consumed.has(hid):
			continue
		var ck: String = e.canonical_key
		if not ck.is_empty() and consumed.has(ck):
			continue
		normalized.append(e)
	# 同源跨人折叠（仅基于非空 canonical_key）
	var kept: Array = []
	var groups := {}
	for e: Dictionary in normalized:
		var ck: String = e.canonical_key
		if ck.is_empty():
			kept.append(e)
		else:
			if not groups.has(ck):
				groups[ck] = []
			(groups[ck] as Array).append(e)
	for ck: Variant in groups:
		var arr: Array = groups[ck]
		var chars := {}
		for e: Dictionary in arr:
			chars[e.char_id] = true
		if chars.size() <= 1:
			for e: Dictionary in arr:
				kept.append(e)
			continue
		var winner := _fold_winner(arr, people)
		kept.append(winner)
		for e: Dictionary in arr:
			if e != winner:
				diagnostics["folded_cross_char"] += 1
	# 每角色并发上限 = 1
	var by_char := {}
	for e: Dictionary in kept:
		var cid: String = e.char_id
		if not by_char.has(cid):
			by_char[cid] = []
		(by_char[cid] as Array).append(e)
	var active: Array = []
	var suppressed: Array = []
	for cid: Variant in by_char:
		var arr: Array = by_char[cid]
		var best: Dictionary = arr[0]
		for e: Dictionary in arr:
			if _better(e, best):
				best = e
		for e: Dictionary in arr:
			if e != best:
				suppressed.append(e)
				diagnostics["suppressed_char_cap"] += 1
		active.append(best)
	for e: Dictionary in active:
		e["u_hook"] = _u_hook(e, curr_day, cfg)
	active.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("hook_id", "")) < str(b.get("hook_id", "")))
	suppressed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("hook_id", "")) < str(b.get("hook_id", "")))
	return {"active": active, "suppressed": suppressed, "diagnostics": diagnostics}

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
