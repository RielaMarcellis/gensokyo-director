extends RefCounted

const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const Types = preload("res://mods/gensokyo_director/director_types.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Governor = preload("res://mods/gensokyo_director/external_hook_governor.gd")

## L3a Stage P1-P4 抽前准入、空间/昼夜硬红线与钩子总线。

const DEFAULT_GENDER := "female"


static func _id_char(ch: int) -> bool:
	return ch == 95 or (ch >= 48 and ch <= 57) or (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122)


static func _bounded(text: String, id: String) -> bool:
	var pos := text.find(id)
	while pos >= 0:
		var end := pos + id.length()
		if ((pos == 0 or not _id_char(text.unicode_at(pos - 1)))
				and (end == text.length() or not _id_char(text.unicode_at(end)))):
			return true
		pos = text.find(id, end)
	return false


## v1.5 约定文本与记忆钩子 ID 的统一口径（_promise_entries / _expired_hooks / hook_bonuses 共用）。
## 归一化：小写、Tab→空格、折叠连续空格、剥离完成标记、去首尾括号与首尾空白。
const HOOK_DONE_MARKS: Array = ["[x]", "✅", "【完成】", "[完成]", "已完成", "已办结", "已履行", "已兑现", "已解决", "已取消", "已结束"]


static func normalize_promise_text(raw: Variant) -> Dictionary:
	var text: String = _s(raw).strip_edges().to_lower().replace("\t", " ")
	while text.contains("  "):
		text = text.replace("  ", " ")
	var done := false
	for mark: String in HOOK_DONE_MARKS:
		if mark in text:
			done = true
			text = text.replace(mark, "")
	text = text.strip_edges().lstrip("【】[]（）():： ").rstrip("【】[]（）() ")
	return { "text": text, "done": done }


## 记忆钩子 ID：归一化文本 + 归属角色 md5 前 24 位（保证 _promise_entries 与过期催办同源同 ID）。
static func memory_hook_id(normalized_text: String, cid: String) -> String:
	return "memory_" + (normalized_text + "|" + cid).md5_text().left(24)


static func _person_matches(sentence: String, cid: String, p: Dictionary) -> bool:
	var cid_low := cid.to_lower()
	if cid_low.is_empty():
		return false
	var low := sentence.to_lower()
	for raw: Variant in [_s(p.get("name"))] + _list(p.get("aliases")):
		var cand := _s(raw).strip_edges().to_lower()
		if cand.length() >= 2 and cand != cid_low and cand in low:
			return true
	return _bounded(low, cid_low)


static func _promise_hits(item: String, people: Dictionary) -> Dictionary:
	var split := item
	for punct: String in ["。", "！", "？", "；", ".", "!", "?", ";"]:
		split = split.replace(punct, "\n")
	var hits := {}
	for sentence: String in split.split("\n", false):
		var owner := ""
		for key: Variant in people:
			var cid := _s(key)
			if cid.is_empty() or not _person_matches(sentence, cid, _dict(people[key])):
				continue
			if not owner.is_empty():
				owner = ""  # 同句多人或重名：不能归到任何一人。
				break
			owner = cid
		if not owner.is_empty():
			hits[owner] = true
	return hits


static func hook_bonuses(hooks: Variant, people: Dictionary, window: int = -1) -> Dictionary:
	var scores := {}
	if not hooks is Array:
		return scores
	var hooks_a: Array = hooks
	if hooks_a.is_empty():
		return scores
	var span: int = window if window > 0 else Defaults.HOOK_WINDOW_SIZE
	var unique := {}
	var closed := {}
	for raw: Variant in hooks_a.slice(maxi(0, hooks_a.size() - span)):
		if not raw is String:
			continue
		var normalized: Dictionary = normalize_promise_text(raw)
		var text: String = str(normalized.text)
		var done: bool = bool(normalized.done)
		if done:
			closed[text] = true
		elif not text.is_empty():
			unique[text] = true
	for item: String in unique:
		if closed.has(item):
			continue
		for cid: String in _promise_hits(item, people):
			scores[cid] = mini(8, int(scores.get(cid, 0)) + 4)
	return scores


static func gender_of(v: Variant) -> String:
	var g := _s(v).strip_edges().to_lower()
	return g if g == "female" or g == "male" else DEFAULT_GENDER


static func bath_genders(s: Dictionary) -> Array:
	var out: Array = []
	if s.get("bath_same_gender", false) != true:
		return out
	for g: Variant in _list(s.get("present_npc_genders")):
		var norm := gender_of(g)
		if norm not in out:
			out.append(norm)
	return out


## v1.3：地点档案缺省 = open / max_tier 5，保证第三方地图零误杀。
static func node_profile(s: Dictionary, node_id: String) -> Dictionary:
	var rows := _dict(s.get("nodes"))
	var raw := _dict(rows.get(node_id))
	# 未知第三方节点按 CATALOG_DEFAULT_OPEN 兜底；已知节点保留旧档案缺省，避免把未声明的
	# local_mult / traveler_cap 强行写成 1.0 / 0.25，破坏 immersion 的常规回退。
	var out: Dictionary = ({ "access": "open", "max_tier": 5 } if rows.has(node_id) else Defaults.CATALOG_DEFAULT_OPEN.duplicate(true))
	if _s(raw.get("access")) in ["open", "secluded"]:
		out.access = _s(raw.get("access"))
	if _num(raw.get("max_tier")):
		out.max_tier = clampi(int(raw.get("max_tier")), 0, 5)
	if raw.get("cluster") is String:
		out.cluster = raw.get("cluster")
	if raw.get("home_group") is String:
		out.home_group = raw.get("home_group")
	if raw.get("residents") is Array:
		out.residents = raw.get("residents")
	if _s(raw.get("visitor_mode")) in ["prob", "whitelist"]:
		out.visitor_mode = _s(raw.get("visitor_mode"))
	if raw.get("allowed_visitors") is Array:
		out.allowed_visitors = raw.get("allowed_visitors")
	if _num(raw.get("local_mult")):
		out.local_mult = clampf(float(raw.get("local_mult")), 1.0, 5.0)
	if _num(raw.get("invited_cap")):
		out.invited_cap = clampf(float(raw.get("invited_cap")), 0.0, 0.95)
	if _num(raw.get("traveler_cap")):
		out.traveler_cap = clampf(float(raw.get("traveler_cap")), 0.0, 0.95)
	return out


## 原生/覆写 power_tier 归一：整数或 `T{0..5}` 文本；缺失或非法返回 pending。
static func char_tier_of(p: Dictionary, s: Dictionary) -> int:
	var v: Variant = p.get("power_tier")
	if _num(v):
		return clampi(int(v), 0, 5)
	if v is String:
		var re := RegEx.create_from_string(r"^T\s*(\d{1,2})")
		var m := re.search(v)
		if m != null:
			return clampi(m.get_string(1).to_int(), 0, 5)
	var imm := _dict(s.get("immersion"))
	var pending: Variant = imm.get("pending_power_tier", 5)
	return clampi(int(pending), 0, 5) if _num(pending) else 5


## v1.3 浸入感总开关：缺省开启；显式 false 时旁路 presence 分级、夜间门禁与 encounter 门控。
static func immersion_on(s: Dictionary) -> bool:
	var imm := _dict(s.get("immersion"))
	return imm.get("enabled", true) == true


static func _is_nocturnal(p: Dictionary, cfg: Dictionary = {}) -> bool:
	var tag := _s(cfg.get("nocturnal_tag")).strip_edges()
	if tag.is_empty():
		tag = "夜行"
	return tag in _list(p.get("tags")) or "nocturnal" in _list(p.get("domain_tags"))


static func night_blocked(s: Dictionary, p: Dictionary, tier: int) -> bool:
	if not immersion_on(s):
		return false
	var slot := _s(s.get("time_slot"))
	var night: bool = slot == "night" or slot not in Defaults.TIME_SLOTS
	if not night:
		return false
	var imm := _dict(s.get("immersion"))
	var curfew: Variant = imm.get("curfew_min_tier", 5)
	if not _num(curfew):
		curfew = 5
	return tier >= int(curfew) and not _is_nocturnal(p, imm)


static func _mutual_close(a: String, b: String, people: Dictionary) -> bool:
	if a.is_empty() or b.is_empty() or a == b:
		return false
	var ap := _dict(people.get(a))
	var bp := _dict(people.get(b))
	return a in _list(bp.get("close_to")) and b in _list(ap.get("close_to"))


## 本节点的 local 常驻居民（用于非房主私室的 invited 锚点）；严格剔除同行者与路人立绘。
static func _local_residents(s: Dictionary, people: Dictionary) -> Dictionary:
	var out := {}
	var node := node_profile(s, _s(s.get("location")))
	for cid: Variant in _list(node.get("residents")):
		if Content.identifier(cid):
			out[str(cid)] = true
	for key: Variant in people:
		var cid := _s(key)
		var p := _dict(people[key])
		if cid.is_empty() or p.get("bind_node") != s.get("location"):
			continue
		if cid == s.get("played") or cid in _list(s.get("companions")) or _dict(s.get("portraits")).has(cid):
			continue
		out[cid] = true
	return out


## Stage 1 单次分流：unavailable / scheduled_elsewhere / local / invited / traveler / inaccessible。
## 命中即止；不可用与行程是物理铁律，special 也不可穿透。
static func presence_of(cid: String, p: Dictionary, s: Dictionary, bypass_grudge: bool = false) -> String:
	if cid.is_empty():
		return "offstage"
	if p.get("enabled", true) != true:
		return "unavailable"
	if (cid == _s(s.get("played"))
			or cid in _list(s.get("companions"))
			or _dict(s.get("portraits")).has(cid)
			or cid in _list(s.get("departed"))):
		return "unavailable"
	if s.has("can_arrive") and s.get("can_arrive") != true:
		return "unavailable"
	if _dict(s.get("reserved")).has(cid):
		return "unavailable"
	if s.total < int(_dict(s.get("char_until")).get(cid, -1)):
		return "unavailable"
	if s.get("bath_same_gender", false) == true:
		var allowed := bath_genders(s)
		if not allowed.is_empty() and gender_of(p.get("gender")) not in allowed:
			return "unavailable"
	var inelig := _s(_dict(s.get("ineligible")).get(cid))
	if not inelig.is_empty() and not (bypass_grudge and inelig == "grudge"):
		return "unavailable"
	var enabled := immersion_on(s)
	var elsewhere: bool = _dict(s.get("roaming_elsewhere")).has(cid)
	if enabled and _dict(s.get("resting_elsewhere")).has(cid):
		elsewhere = true
	if elsewhere:
		return "scheduled_elsewhere"
	if not enabled:
		# 总开关关闭：只保留 Step A 物理铁律；v1.3 的 local/invited/traveler 分级与夜间门禁不生效。
		return "local"
	var tier := char_tier_of(p, s)
	var night := night_blocked(s, p, tier)
	var node := node_profile(s, _s(s.get("location")))
	var local := false
	if _s(p.get("bind_node")) == _s(s.get("location")):
		local = true
	elif cid in _list(node.get("residents")):
		local = true
	elif _s(node.get("access")) == "open" and _s(node.get("home_group")) != "":
		var home := node_profile(s, _s(p.get("bind_node")))
		if _s(home.get("home_group")) == _s(node.get("home_group")):
			local = true
	if _dict(s.get("roaming_here")).has(cid) or cid == _s(s.get("room_owner_id")):
		local = true
	if local:
		return "local"
	var people := _dict(s.get("people"))
	var owner := _s(s.get("room_owner_id"))
	var invited: bool = p.get("is_lover", false) == true
	if not invited:
		if not owner.is_empty():
			invited = _mutual_close(cid, owner, people)
		else:
			for anchor: Variant in _local_residents(s, people).keys():
				if _mutual_close(cid, str(anchor), people):
					invited = true
					break
	if invited:
		return "inaccessible" if night and p.get("is_lover", false) != true else "invited"
	var lore: Variant = _dict(_dict(s.get("remote")).get("lore_mobility_floor")).get(cid, 0)
	if (tier > int(node.get("max_tier", 5)) and not (_num(lore) and float(lore) >= 1.0)) or night:
		return "inaccessible"
	if _s(node.get("visitor_mode")) == "whitelist" and cid not in _list(node.get("allowed_visitors")):
		return "inaccessible"
	return "traveler"


## 他人私室的房主社交圈：仅房主与角色的双向 close_to（不含单向、不含同 bind_node）。
static func _co_present_set(s: Dictionary) -> Dictionary:
	var out := {}
	if s.get("portraits") is Dictionary:
		for key: Variant in s.portraits:
			out[str(key)] = true
	if s.get("companions") is Array:
		for x: Variant in s.companions:
			if x is String:
				out[x] = true
	return out


static func _co_present_info(s: Dictionary, card: Dictionary) -> Dictionary:
	var required: Array = _list(card.get("required_co_present"))
	var optional: Array = _list(card.get("optional_co_present"))
	var valid_data: bool = s.get("portraits") is Dictionary and s.get("companions") is Array
	var present := _co_present_set(s)
	var present_opt: Array = []
	for cid: Variant in optional:
		if cid is String and present.has(cid):
			present_opt.append(cid)
	var missing: Array = []
	for cid: Variant in required:
		if not (cid is String) or not present.has(cid):
			missing.append(str(cid))
	return {
		"valid": valid_data,
		"optional_present": present_opt,
		"missing": missing,
		"co_present": not present_opt.is_empty(),
	}


static func _promise_entries(hooks: Variant, people: Dictionary, window: int = -1) -> Array:
	var out: Array = []
	if not hooks is Array:
		return out
	var hooks_a: Array = hooks
	if hooks_a.is_empty():
		return out
	var span: int = window if window > 0 else Defaults.HOOK_WINDOW_SIZE
	var unique := {}
	var closed := {}
	for raw: Variant in hooks_a.slice(maxi(0, hooks_a.size() - span)):
		if not raw is String:
			continue
		var normalized: Dictionary = normalize_promise_text(raw)
		var text: String = str(normalized.text)
		var done: bool = bool(normalized.done)
		if done:
			closed[text] = true
		elif not text.is_empty() and not unique.has(text):
			unique[text] = str(raw).strip_edges()
	for item: String in unique:
		if closed.has(item):
			continue
		for cid: String in _promise_hits(item, people):
			var summary: String = Defaults.smart_truncate(str(unique[item]), Defaults.PROMPT_LIMITS.hook_max)
			out.append({"hook_id": memory_hook_id(item, cid), "char_id": cid,
				"types": [
					"memory_hook",
					"promise",
					"untracked_promise",
				], "summary": summary, "source": "memory", "is_promise": true})
	return out


static func _bus_key(h: Dictionary) -> String:
	var key := _s(h.get("canonical_key"))
	if not key.is_empty():
		return key
	var types := _list(h.get("types"))
	return Governor.canonical_key_of(h if h.has("type") or types.is_empty() else h.merged({ "type": types[0] }))


## 已过期的约定取最近到期者；摩擦只看来源日，不因过期提权。
static func _expired_before(a: Dictionary, b: Dictionary) -> bool:
	if a.is_promise != b.is_promise:
		return a.is_promise
	if a.is_promise and a.expires_day != b.expires_day:
		return a.expires_day > b.expires_day
	return a.source_day > b.source_day if a.source_day != b.source_day else a.hook_id < b.hook_id


## 原生记忆、外部信箱与过期催办共用总线；持续好感状态不入池，销账账本损坏时整池挂起。
static func hook_bus(s: Dictionary, b: Dictionary, options: Dictionary = {}) -> Array:
	if b.get("consumed_hooks_corrupt", false) == true or s.get("consumed_hooks_corrupt", false) == true:
		return []
	var people: Dictionary = _dict(s.get("people"))
	var consumed: Dictionary = _dict(b.get("consumed_hooks"))
	var governed: bool = s.get("hooks_governed", false) == true
	var out := {}  # hook_id → 总线条目；同 ID 只补元数据。
	var active_keys := {}
	var occupied := {}
	if not governed:  # 治理后原生记忆已并入 external_hooks。
		var window: int = int(options.hook_window_size) if _num(options.get("hook_window_size")) else -1
		for entry: Dictionary in _promise_entries(s.get("hooks"), people, window):
			if not consumed.has(entry.hook_id):
				out[entry.hook_id] = entry
	var day := _day_of(s)
	var total: int = int(s.get("total", -1)) if _num(s.get("total", -1)) else -1
	for raw: Variant in _list(s.get("external_hooks")):
		var h := _dict(raw)
		var hi := Types.HookItem.from_dict(h)
		var hook_id: String = hi.hook_id
		var char_id: String = hi.char_id
		var kind: String = hi.type
		if hook_id.is_empty() or consumed.has(hook_id) or out.has(hook_id) or kind.is_empty():
			continue
		if not Content.identifier(char_id) or not people.has(char_id) or (governed and occupied.has(char_id)):
			continue
		# 有时效钩子才按到期日过滤；无到期日（-1，治理后 native 记忆钩子）不误杀。
		if hi.expires_day >= 0 and hi.expires_day < day:
			continue
		if not _num(h.get("source_day")) or hi.source_day > day:
			continue
		# v1.4-r3：只校全局世界时间；跨房间局部 hist_len 不再参与，避免 80 > 3 误杀。
		if hi.has_source_total_mins and hi.source_total_mins >= 0 and total >= 0 and hi.source_total_mins > total:
			continue
		var ck := _bus_key(h)
		if not ck.is_empty():
			if consumed.has(ck) or active_keys.has(ck):
				continue
			active_keys[ck] = hook_id
		var src: String = hi.source
		var hk: String = _s(h.get("kind"))
		var ext_types: Array = [kind] if not hi.has_types or hi.types.is_empty() else hi.types.duplicate()
		if (kind == "promise" or hk == "promise") and ext_types == ["promise"]:
			ext_types.append("untracked_promise")
		var ext_is_promise: bool = hi.is_promise if hi.has_is_promise else (kind in ["promise", "untracked_promise"] or hk == "promise")
		var ext_entry := {
			"hook_id": hook_id,
			"char_id": char_id,
			"kind": hk,
			"types": ext_types,
			"summary": hi.summary,
			"source": "external" if src.is_empty() else src,
			"is_promise": ext_is_promise,
			"canonical_key": ck,
			"expires_day": hi.expires_day,
			"source_day": hi.source_day,
		}
		if hi.has_u_hook:
			ext_entry["u_hook"] = hi.u_hook
		out[hook_id] = ext_entry
		occupied[char_id] = true
	# 先排除已销账和活钩子占用的名额，再跨人折叠，最后按角色选催办。
	var pending: Array = []
	var groups := {}
	var seen := {}
	for raw: Variant in _list(s.get("expired_hooks")):
		var e := _dict(raw)
		var ei := Types.HookItem.from_dict(e)
		var eid: String = ei.hook_id
		var cid: String = ei.char_id
		var etypes := _list(e.get("types"))
		if eid.is_empty() or consumed.has(eid) or not Content.identifier(cid) or etypes.is_empty():
			continue
		var ck := _bus_key(e)
		if not ck.is_empty() and (consumed.has(ck) or active_keys.get(ck, eid) != eid):
			continue
		var exp_day: int = ei.expires_day
		var ov_days: int = ei.overdue_days
		var promise: bool = e.get(
			"is_promise",
			true,
		) == true and "grudge" not in etypes and _s(e.get("kind")) != "grudge"
		if out.has(eid):
			var existing: Dictionary = out[eid]
			if existing.char_id != cid:
				continue
			for t: Variant in etypes:
				if t not in existing.types:
					(existing.types as Array).append(t)
			if exp_day >= 0 or ov_days > 0:
				existing.erase("u_hook")
				existing.expires_day = exp_day if exp_day >= 0 else existing.get("expires_day", -1)
				existing.overdue_days = ov_days if ov_days > 0 else existing.get("overdue_days", 0)
			existing.is_promise = (existing.is_promise or promise) and _s(existing.get("kind")) != "grudge"
			continue
		if seen.has(eid) or (governed and occupied.has(cid)):
			continue
		seen[eid] = true
		var row := {
			"hook_id": eid,
			"char_id": cid,
			"types": etypes,
			"summary": ei.summary,
			"source": ei.source,
			"kind": _s(e.get("kind")),
			"is_promise": promise,
			"canonical_key": ck,
			"source_day": ei.source_day,
			"expires_day": exp_day,
			"overdue_days": ov_days,
		}
		if ck.is_empty():
			pending.append(row)
		else:
			(groups.get_or_add(ck, []) as Array).append(row)
	for group: Array in groups.values():
		group.sort_custom(_expired_before)
		pending.append(Governor._fold_winner(group, people))
	if governed:
		pending.sort_custom(_expired_before)
	for row: Dictionary in pending:
		if not governed or not occupied.has(row.char_id):
			out[row.hook_id] = row
			occupied[row.char_id] = true
	return out.values()


## 从钩子正文反推唯一归属角色；同句多人或重名返回空（保守不催办）。
static func _blocked_by_card_env(
	s: Dictionary,
	b: Dictionary,
	card: Dictionary,
	cid: String,
	p: Dictionary,
) -> String:
	var cond: Dictionary = card.when
	if not card.enabled:
		return "card_disabled"
	# M4：亲密回合放行时只留已认证伴侣（is_lover，由 world.gd 的 lover_id / lover_ids / spouse_id / spouse_ids 判定）。
	# 在场、同行、冷却、性别过滤等其余硬排除照常在下方生效。
	if s.get("intimacy_partner_only", false) == true and (cid.is_empty() or p.get("is_lover", false) != true):
		return "intimacy_partner_only"
	var seasons := _list(cond.get("seasons"))
	if not seasons.is_empty() and _s(_dict(s.get("world")).get("season")) not in seasons:
		return "season"  # 季节未知（pending）时季节限定卡也不放行
	var slot := _s(s.get("time_slot"))
	for slots: Array in [_list(card.get("time_slots")), _list(cond.get("time_slots"))]:
		if not slots.is_empty() and slot not in slots:
			return "time_slot"
	if s.total < int(_dict(b.get("card_until")).get(card.id, -1)):
		return "card_cooldown"
	if cond.has("locations") and s.location not in cond.locations:
		return "location"
	return ""


static func _blocked_by_char_state(
	s: Dictionary,
	b: Dictionary,
	card: Dictionary,
	cid: String,
	p: Dictionary,
	genders: Array,
	bypass_grudge: bool = false,
	reactive: bool = false,
) -> String:
	if cid.is_empty():
		return ""
	if p.get("enabled", true) != true:
		return "char_disabled"
	if (cid == _s(s.get("played"))
			or cid in _list(s.get("companions"))
			or _dict(s.get("portraits")).has(cid)
			or cid in _list(s.get("departed"))):
		return "cast_excluded"
	if s.get("can_arrive") != true or _dict(s.get("reserved")).has(cid):
		return "arrival_unavailable"
	if s.total < int(_dict(b.get("char_until")).get(cid, -1)):
		return "char_cooldown"
	if not genders.is_empty() and gender_of(p.get("gender")) not in genders:
		return "bath_gender"
	var eligible := is_character_eligible(cid, card, s, bypass_grudge)
	if not eligible.is_empty():
		return eligible
	# v1.5 Wave 1A Stage P1：宿主/MOD 硬锁（仅当上层显式注入 hard_locked 集合时生效，缺省不改变既有行为）。
	if _dict(s.get("hard_locked")).has(cid):
		return "hard_locked"
	# Stage P2：角色侧昼夜/空间黑名单（仅当角色显式声明 domain_tags 时生效；ignore_time_domain=true 时破例）。
	if card.get("ignore_time_domain", false) != true:
		var domain_why := _domain_reason(p, s)
		if not domain_why.is_empty():
			return domain_why
	# Stage P3：反应层跨区追访门控（缺省一律按 local_only；仅显式 pursue 放行跨区）。
	# pursue 仍先受上方 Stage P2 昼夜/空间硬红线约束（ignore_time_domain=true 时破例）。
	# 非反应层（ambient / signature）不在此处加缺省门控，避免误伤既有 presence_of / traveler_cap 机制。
	if reactive and _s(card.get("reach_mode")) != "pursue":
		if presence_of(cid, p, s, bypass_grudge) in ["traveler", "inaccessible"]:
			return "reach_local_only"
	# Stage P4 的「原生外部行程撞车」抽前剔除由 presence_of 的 scheduled_elsewhere 承担；
	# arrival_reject_cache 仅作会话级记录并在读档时清空，不在此处做跨回合永久拉黑（保持被拒角色下回合可再请求）。
	return ""


static func _blocked_by_char_predicates(cond: Dictionary, cid: String, p: Dictionary) -> String:
	if cond.has("ids") and cid not in cond.ids:
		return "card_ids"
	if cond.get("need_met", false) and not p.get("known", false):
		return "need_met"
	var tags: Array = p.get("tags", [])
	if cond.has("any_tags") and not (cond.any_tags as Array).any(func(t: String) -> bool: return t in tags):
		return "card_tags"
	for t: String in cond.get("exclude_tags", []):
		if t in tags:
			return "card_tags"
	# v1.4 when 扩展门控
	if cond.has("min_affection"):
		var av: Variant = p.get("affection", 0.0)
		var aff: float = float(av) if _num(av) else 0.0
		if aff < float(cond.min_affection):
			return "min_affection"
	if cond.has("max_affection"):
		var av2: Variant = p.get("affection", 0.0)
		var aff2: float = float(av2) if _num(av2) else 0.0
		if aff2 > float(cond.max_affection):
			return "max_affection"
	return ""


static func _blocked_by_hooks(
	s: Dictionary,
	b: Dictionary,
	card: Dictionary,
	cid: String,
	bus: Variant = null,
) -> String:
	var cond: Dictionary = card.when
	var need_promise: bool = cond.has("has_promise")
	var need_types: bool = cond.has("hook_types")
	if need_promise or need_types:
		var hooks: Array = bus if bus is Array else hook_bus(s, b)
		if need_promise:
			var want: bool = cond.has_promise == true
			var active_promise := false
			for hv: Variant in hooks:
				var hd := _dict(hv)
				# 无署名场外卡（cid == ""）由 reactive_rows 置空角色，钩子匹配只按信号池类型，不按归属人。
				if not cid.is_empty() and _s(hd.get("char_id")) != cid:
					continue
				if hd.get("is_promise", false) == true:
					active_promise = true
					break
			if active_promise != want:
				return "has_promise"
		if need_types:
			var matched := false
			for hv: Variant in hooks:
				var hd := _dict(hv)
				if not cid.is_empty() and _s(hd.get("char_id")) != cid:
					continue
				var htypes: Array = _list(hd.get("types"))
				for t: Variant in _list(cond.hook_types):
					if t in htypes:
						matched = true
						break
				if matched:
					break
			if not matched:
				return "hook_types"
	# v1.4 双档同框
	var required: Array = _list(card.get("required_co_present"))
	var optional: Array = _list(card.get("optional_co_present"))
	if not required.is_empty() or not optional.is_empty():
		var co := _co_present_info(s, card)
		if not required.is_empty():
			if not co.valid:
				return "co_present_pending"
			if not (co.missing as Array).is_empty():
				return "co_present_missing"
	# v1.4 永久限次
	var mt: Variant = card.get("max_triggers", 0)
	if _num(mt) and int(mt) > 0:
		if b.get("card_triggers_corrupt", false) == true:
			return "card_triggers_pending"
		var triggers: Variant = b.get("card_triggers", {})
		if not triggers is Dictionary:
			return "card_triggers_pending"
		var arr: Variant = (triggers as Dictionary).get(card.id)
		var used: int = (arr as Array).size() if arr is Array else 0
		if used >= int(mt):
			return "max_triggers"
	return ""


static func _blocked(s: Dictionary, b: Dictionary, card: Dictionary, cid: String, p: Dictionary, genders: Array,
		bus: Variant = null, bypass_grudge: bool = false, reactive: bool = false) -> String:
	var why := _blocked_by_card_env(s, b, card, cid, p)
	if not why.is_empty():
		return why
	why = _blocked_by_char_state(s, b, card, cid, p, genders, bypass_grudge, reactive)
	if not why.is_empty():
		return why
	why = _blocked_by_char_predicates(card.when, cid, p)
	if not why.is_empty():
		return why
	return _blocked_by_hooks(s, b, card, cid, bus)

# ---------------------------------------------------------------------------
# M2：未探索偏远区软压权
# ---------------------------------------------------------------------------


static func is_character_eligible(cid: String, card: Dictionary, s: Dictionary, bypass_grudge: bool = false) -> String:
	var why := _s(_dict(s.get("ineligible")).get(cid))
	if not why.is_empty() and not (bypass_grudge and why == "grudge"):
		return why
	var inc := _dict(_dict(s.get("world")).get("incident"))
	if inc.get(
		"active",
		false,
	) == true and cid == _s(inc.get("culprit_id")) and card.get("allow_culprit", false) != true:
		return "culprit"
	return ""


## 异变热度：age ≤ window 时为 boost；之后在 fade 天内线性回落到 1.0（fade = 0 则窗口一过即 1.0）。
static var arrival_reject_cache: Dictionary = {}


static func arrival_cache_key(cid: String, location: String, time_slot: String, day: int) -> String:
	return "%s|%s|%s|%d" % [cid, location, time_slot, day]


static func _day_of(s: Dictionary) -> int:
	return int(s.get("day", 0)) if _num(s.get("day", 0)) else 0


static func mark_arrival_rejected(cid: String, s: Dictionary) -> void:
	if cid.is_empty():
		return
	arrival_reject_cache[arrival_cache_key(cid, _s(s.get("location")), _s(s.get("time_slot")), _day_of(s))] = true


static func is_arrival_rejected(cid: String, s: Dictionary) -> bool:
	if cid.is_empty():
		return false
	return arrival_reject_cache.has(arrival_cache_key(cid, _s(s.get("location")), _s(s.get("time_slot")), _day_of(s)))


## 读档 / SL 时强制清空负向缓存（挂入现有读档清理路径）。
static func clear_arrival_reject_cache() -> void:
	arrival_reject_cache.clear()


## Stage P1 宿主/MOD 硬锁（纯函数）：显式 bind_node=="" 或宿主 get_npc_node 明确返回 "" 直接剔除。
## 缺 bind_node 键的普通角色不视为硬锁（缺省未知，不当成锁定而强行剔除）。
static func stage_p1_should_lock(card_entry: Variant, npc_node: Variant) -> bool:
	if card_entry is Dictionary:
		var prof := Types.CharProfile.from_dict(card_entry)
		if prof.has_bind_node and prof.bind_node.is_empty():
			return true
	if npc_node is String and (npc_node as String).strip_edges().is_empty():
		return true
	return false


## Stage P2 角色侧昼夜/空间硬红线（夜行标签与 domain_tags 统一判定）。
##   nocturnal / 夜行：白昼空投公开街头（public + outdoor）→ 剔除；
##   indoor_only：当前非室内 → 剔除；
##   reclusive：在非归属公开街头（public + outdoor 且 location 不在 home_nodes）→ 剔除（室内子地点豁免）。
static func _domain_reason(p: Dictionary, s: Dictionary) -> String:
	var public_street: bool = _s(s.get("scene_type")) == "public" and _s(s.get("indoor_state")) == "outdoor"
	if _is_nocturnal(p, _dict(s.get("immersion"))) and public_street and _s(s.get("time_slot")) != "night":
		return "domain_nocturnal"
	var raw_tags: Variant = p.get("domain_tags")
	if not raw_tags is Array or (raw_tags as Array).is_empty():
		return ""
	var prof := Types.CharProfile.from_dict(p)
	if prof.domain_tags.is_empty():
		return ""
	if "indoor_only" in prof.domain_tags and _s(s.get("indoor_state")) != "indoor":
		return "domain_indoor"
	if "reclusive" in prof.domain_tags and public_street and _s(s.get("location")) not in prof.home_nodes:
		return "domain_reclusive"
	return ""


# ---------------------------------------------------------------------------
# 私有类型辅助（本模块自备实现，避免跨模块继承耦合）。
# ---------------------------------------------------------------------------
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
