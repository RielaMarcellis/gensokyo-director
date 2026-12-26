extends RefCounted
## L0 Schema v2 纯函数库：白名单净化、v1→v2 无损迁移、时间坐标比较与 SL 回档裁剪辅助。
## 零 preload、零 extends "res://..."、零向上依赖；数值上限（records/miss_events 滑窗）经 opts 字典显式注入，
## 数值真源唯一收口在 director_defaults.gd（调用方传入），本模块不含任何业务数值常量。

## world 层允许持久化的容器键（records/miss_events 单独按滑窗处理）。
const WORLD_CONTAINER_KEYS := ["stays", "visitors", "visited_nodes", "opening_ticks"]


static func _whole(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n >= 0 and n == floor(n)


static func _s(v: Variant) -> String:
	if v is String or v is StringName:
		return str(v)
	return ""


static func _opt_int(opts: Dictionary, key: String, fallback: int) -> int:
	var v: Variant = opts.get(key, fallback) if opts is Dictionary else fallback
	return int(v) if _whole(v) else fallback


## 保留数组尾部最近 n 条（确定性滑窗）；n<=0 表示不裁剪。
static func _window(arr: Array, n: int) -> Array:
	if n > 0 and arr.size() > n:
		return arr.slice(arr.size() - n)
	return arr


## 清洗一个时间戳：仅保留 total_mins/hist_len(必填) 与可选 location / tag（agenda_used 用）。
static func _clean_stamp(v: Variant, keep_tag: bool = false) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		return out
	var vd: Dictionary = v
	if not (_whole(vd.get("total_mins")) and _whole(vd.get("hist_len"))):
		return out
	out["total_mins"] = int(vd.total_mins)
	out["hist_len"] = int(vd.hist_len)
	if vd.has("location") and vd.get("location") is String:
		out["location"] = str(vd.location)
	if keep_tag and _whole(vd.get("tag")):
		out["tag"] = int(vd.tag)
	return out


## 单条 records[*] 白名单净化：剥离 card_until/char_until/idle_*/prev_track_b_miss/migration 等衍生/遗留键。
static func sanitize_record(rec: Variant) -> Dictionary:
	var out := {}
	if not rec is Dictionary:
		return out
	var rd: Dictionary = rec
	if not (_whole(rd.get("total_mins")) and _whole(rd.get("hist_len"))):
		return out
	var card := _s(rd.get("card"))
	if card.is_empty():
		return out
	out["total_mins"] = int(rd.total_mins)
	out["hist_len"] = int(rd.hist_len)
	out["card"] = card
	out["cid"] = _s(rd.get("cid"))
	var track := _s(rd.get("track"))
	out["track"] = track if not track.is_empty() else "ambient"
	if rd.has("location"):
		out["location"] = _s(rd.get("location"))
	for k: String in ["hook_id", "canonical_key", "group_id"]:
		var text := _s(rd.get(k))
		if not text.is_empty():
			out[k] = text
	if rd.get("group_member", false) == true:
		out["group_member"] = true
	var presence := _s(rd.get("presence"))
	if not presence.is_empty():
		out["presence"] = presence
	var ps: Variant = rd.get("presence_sources")
	if ps is Dictionary and not (ps as Dictionary).is_empty():
		out["presence_sources"] = (ps as Dictionary).duplicate(true)
	for k: String in ["opened", "left"]:
		if rd.has(k):
			var st := _clean_stamp(rd[k])
			if not st.is_empty():
				out[k] = st
	if rd.has("agenda_used"):
		var ag := _clean_stamp(rd.agenda_used, true)
		if not ag.is_empty():
			out["agenda_used"] = ag
	# P0-3：保留客观事实字段 pending / remote（仅保留布尔事实，严禁保留衍生 remote_until）。
	if rd.get("pending", false) == true:
		out["pending"] = true
	if rd.get("remote", false) == true:
		out["remote"] = true
	# P0-3：保留 rumor_used（带 tag 的流言使用事实）与 taste_used（饮食引子使用事实），读档后统计不丢失。
	if rd.has("rumor_used"):
		var ru := _clean_stamp(rd.rumor_used, true)
		if not ru.is_empty():
			out["rumor_used"] = ru
	if rd.has("taste_used"):
		var tu := _clean_stamp(rd.taste_used)
		if not tu.is_empty():
			out["taste_used"] = tu
	return out


## 单条 miss_events 白名单净化：{total_mins, hist_len, location}。
static func sanitize_miss_event(ev: Variant) -> Dictionary:
	var out := {}
	if not ev is Dictionary:
		return out
	var ed: Dictionary = ev
	if not (_whole(ed.get("total_mins")) and _whole(ed.get("hist_len"))):
		return out
	out["total_mins"] = int(ed.total_mins)
	out["hist_len"] = int(ed.hist_len)
	if ed.has("location") and ed.get("location") is String:
		out["location"] = str(ed.location)
	return out


## 卡片永久账本单条清洗：仅保留客观事实 {total_mins,hist_len,location} 及可选 cid/track。
## 严禁固化衍生冷却分钟数（cooldown 一律剥离，重建时按当前卡面/track 现场纯函数重算）。
static func _sanitize_ledger_entry(v: Variant) -> Dictionary:
	var st := _clean_stamp(v)
	if st.is_empty():
		return st
	for k: String in ["cid", "track"]:
		var text := _s((v as Dictionary).get(k))
		if not text.is_empty():
			st[k] = text
	# 客观事实字段 group_cids：多人到场成员 ID 去重数组（仅非空写入，严禁固化任何衍生冷却数值）。
	var gc: Variant = (v as Dictionary).get("group_cids")
	if gc is Array:
		var ids: Array[String] = []
		for x: Variant in (gc as Array):
			var cid := _s(x)
			if not cid.strip_edges().is_empty() and not ids.has(cid):
				ids.append(cid)
		if not ids.is_empty():
			st["group_cids"] = ids
	return st


## card_triggers: {card_id -> [entry...]}，逐条白名单清洗，空数组丢弃。
static func sanitize_ledger_lists(map: Variant) -> Dictionary:
	var out := {}
	if not map is Dictionary:
		return out
	for key: Variant in map:
		if not key is String or str(key).is_empty():
			continue
		var arr: Variant = (map as Dictionary)[key]
		if not arr is Array:
			continue
		var kept: Array = []
		for e: Variant in arr:
			var se := _sanitize_ledger_entry(e)
			if not se.is_empty():
				kept.append(se)
		if not kept.is_empty():
			out[key] = kept
	return out


## 信箱原始 ID 与类型各自限长；账本沿用同一边界，不能把类型前缀算进来源 ID。
static func valid_hook_id(value: Variant) -> bool:
	if not value is String:
		return false
	var s: String = value
	return not s.is_empty() and s.length() <= 128


static func valid_hook_type(value: Variant) -> bool:
	if not value is String:
		return false
	var s: String = value
	return s.length() <= 64 and not s.strip_edges().is_empty()


static func valid_consumed_key(key: Variant) -> bool:
	if valid_hook_id(key):
		return true  # 兼容旧账本的所有短键。
	if not key is String:
		return false
	var ks: String = key
	var sep: int = ks.find("|")
	if sep <= 0 or not valid_hook_type(ks.left(sep)):
		return false
	var origin: String = ks.substr(sep + 1)
	return valid_hook_id(origin) and origin == origin.strip_edges()


## consumed_hooks: {hook_id|canonical_key -> stamp}，键长受限、戳必须合法。
static func sanitize_ledger_map(map: Variant) -> Dictionary:
	var out := {}
	if not map is Dictionary:
		return out
	for key: Variant in map:
		if not valid_consumed_key(key):
			continue
		var st := _clean_stamp((map as Dictionary)[key])
		if not st.is_empty():
			out[key] = st
	return out


## 单个 world 白名单净化：records/miss_events 滑窗 + 永久账本 + 会话存活态容器。
static func sanitize_world(world: Variant, opts: Dictionary = {}) -> Dictionary:
	var out := {}
	if not world is Dictionary:
		return out
	var wd: Dictionary = world
	var max_rec := _opt_int(opts, "max_records_keep", 200)
	var max_miss := _opt_int(opts, "max_miss_events_keep", 64)
	var recs: Array = []
	if wd.get("records") is Array:
		for r: Variant in wd.records:
			var sr := sanitize_record(r)
			if not sr.is_empty():
				recs.append(sr)
	out["records"] = _window(recs, max_rec)
	var miss: Array = []
	if wd.get("miss_events") is Array:
		for m: Variant in wd.miss_events:
			var sm := sanitize_miss_event(m)
			if not sm.is_empty():
				miss.append(sm)
	out["miss_events"] = _window(miss, max_miss)
	out["card_triggers"] = sanitize_ledger_lists(wd.get("card_triggers", {}))
	out["consumed_hooks"] = sanitize_ledger_map(wd.get("consumed_hooks", {}))
	for k: String in WORLD_CONTAINER_KEYS:
		var v: Variant = wd.get(k)
		if v is Dictionary:
			out[k] = (v as Dictionary).duplicate(true)
	# P1-4：损坏账本标记属必须跨读档存活的粘性事实，须原样透传落盘（严禁把 runtime_gap_stamps 写入持久化输出）。
	if wd.get("card_triggers_corrupt", false) == true:
		out["card_triggers_corrupt"] = true
	if wd.get("consumed_hooks_corrupt", false) == true:
		out["consumed_hooks_corrupt"] = true
	return out


## 整档落盘净化：顶层必带 schema_version: 2，worlds 全部白名单化。
static func sanitize_state_for_persist(state: Variant, opts: Dictionary = {}) -> Dictionary:
	var out := { "schema_version": 2, "worlds": {} }
	if not state is Dictionary:
		return out
	var sd: Dictionary = state
	if not sd.get("worlds") is Dictionary:
		return out
	var worlds: Dictionary = sd.worlds
	for wid: Variant in worlds:
		if not wid is String:
			continue
		out.worlds[wid] = sanitize_world(worlds[wid], opts)
	return out


## 单个 world 的 v1→v2 无损迁移：剥离衍生/遗留键、track_b_misses 折算迁入 miss_events、保留历史账本与会话态。
static func _migrate_world(world: Variant, opts: Dictionary) -> Dictionary:
	var nw := {}
	var max_rec := _opt_int(opts, "max_records_keep", 200)
	var max_miss := _opt_int(opts, "max_miss_events_keep", 64)
	var recs: Array = []
	# records 索引：为卡片永久账本补齐缺失的 track/cid 客观事实（key=card|total|hist；主 cid 取非 group_member 记录）。
	var idx := {}
	# 多人组聚合：同键（同 card + 同 total_mins + 同 hist_len）下所有到场成员 cid，供 group_cids 回填。
	var members := {}
	var wd: Dictionary = world if world is Dictionary else {}
	if wd.get("records") is Array:
		for r: Variant in wd.records:
			var sr := sanitize_record(r)
			if sr.is_empty():
				continue
			recs.append(sr)
			var key := "%s|%d|%d" % [sr.card, int(sr.total_mins), int(sr.hist_len)]
			var slot: Dictionary = idx.get(key, {})
			if not slot.has("track") and sr.get("track") is String:
				slot["track"] = str(sr.track)
			if (not slot.has("cid")
					and sr.get("cid") is String
					and not str(sr.cid).is_empty()
					and sr.get("group_member", false) != true):
				slot["cid"] = str(sr.cid)
			idx[key] = slot
			var scid := str(sr.get("cid", ""))
			if not scid.is_empty():
				var cs: Array = members.get(key, [])
				if not cs.has(scid):
					cs.append(scid)
				members[key] = cs
	nw["records"] = _window(recs, max_rec)
	var miss: Array = []
	# 幂等：已迁移档若已有 miss_events 一并保留。
	if wd.get("miss_events") is Array:
		for m: Variant in wd.miss_events:
			var sm := sanitize_miss_event(m)
			if not sm.is_empty():
				miss.append(sm)
	# 旧档合法时间戳的 track_b_misses 折算迁入 miss_events。
	if wd.get("track_b_misses") is Array:
		for m: Variant in wd.track_b_misses:
			var sm := sanitize_miss_event(m)
			if not sm.is_empty():
				miss.append(sm)
	nw["miss_events"] = _window(miss, max_miss)
	# card_triggers：逐条按 records 索引补齐缺省的 track/cid 客观事实，确保迁移后按当前卡面/track 精确重算冷却。
	var trig: Dictionary = {}
	var raw_trig: Variant = wd.get("card_triggers", {})
	if raw_trig is Dictionary:
		for card_id: Variant in raw_trig:
			if not card_id is String or str(card_id).is_empty():
				continue
			var arr: Variant = (raw_trig as Dictionary)[card_id]
			if not arr is Array:
				continue
			var kept: Array = []
			for e: Variant in arr:
				var se := _sanitize_ledger_entry(e)
				if se.is_empty():
					continue
				var key := "%s|%d|%d" % [str(card_id), int(se.total_mins), int(se.hist_len)]
				var info: Variant = idx.get(key)
				if info is Dictionary:
					var id_info: Dictionary = info
					if not se.has("track") and id_info.get("track") is String:
						se["track"] = str(id_info.track)
					if not se.has("cid") and id_info.get("cid") is String:
						se["cid"] = str(id_info.cid)
				# v1.6 Phase 2 Fix2：历史同组（同 card + 同时间戳坐标）多人成员 cid 汇总回填 group_cids。
				var mcs: Variant = members.get(key)
				if not se.has("group_cids") and mcs is Array and (mcs as Array).size() > 1:
					se["group_cids"] = (mcs as Array).duplicate()
				kept.append(se)
			if not kept.is_empty():
				trig[str(card_id)] = kept
	nw["card_triggers"] = trig
	nw["consumed_hooks"] = sanitize_ledger_map(wd.get("consumed_hooks", {}))
	for k: String in WORLD_CONTAINER_KEYS:
		if wd.get(k) is Dictionary:
			nw[k] = (wd[k] as Dictionary).duplicate(true)
	return nw


## v1→v2 一次性无损迁移：入参为原始 v1 文档 {version:1, worlds:{...}}；幂等。
static func migrate_v1_to_v2(raw_state: Variant, opts: Dictionary = {}) -> Dictionary:
	var out := { "schema_version": 2, "worlds": {} }
	if not raw_state is Dictionary:
		return out
	var rs: Dictionary = raw_state
	var raw_version: Variant = rs.get("schema_version", null)
	var already_v2 := _whole(raw_version) and int(raw_version) == 2
	if already_v2:
		return sanitize_state_for_persist({ "worlds": rs.get("worlds", {}) }, opts)
	if not rs.get("worlds") is Dictionary:
		return out
	var worlds: Dictionary = rs.worlds
	for wid: Variant in worlds:
		if not wid is String:
			continue
		out.worlds[wid] = _migrate_world(worlds[wid], opts)
	return out


## 时间坐标比较：stamp 是否严格晚于 (total, hist, location)。同一分钟跨地点按「非本地点即未来」保守裁剪。
static func is_future(stamp: Variant, total: int, hist: int, location: String = "") -> bool:
	if not (stamp is Dictionary and (stamp as Dictionary).has("total_mins") and (stamp as Dictionary).has("hist_len")):
		return false
	var tm := int((stamp as Dictionary).total_mins)
	var hl := int((stamp as Dictionary).hist_len)
	if tm > total:
		return true
	if tm < total:
		return false
	var sloc := _s((stamp as Dictionary).get("location"))
	if not location.is_empty() and not sloc.is_empty() and sloc != location:
		return true
	return hl > hist


## 通用裁剪辅助：过滤掉严格晚于目标坐标的时间戳数组。
static func trim_stamp_list(arr: Array, total: int, hist: int, location: String = "") -> Array:
	return arr.filter(func(t: Variant) -> bool: return not is_future(t, total, hist, location))
