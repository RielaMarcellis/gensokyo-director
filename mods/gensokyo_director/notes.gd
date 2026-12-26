extends RefCounted
## 只给下一次 PB 的临时镜头衔接；不碰立绘、对话历史或游戏记忆。

const CONTEXT := "romance_and_memo_context"
const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const Types = preload("res://mods/gensokyo_director/director_types.gd")
## v1.4-r3 Option B：叙事模板整段外置到只读资源，代码内不再写死整段文案。
## 加载失败或键缺失时退回「安全极简自然句」并记一条告警，绝不阻塞出话。
const TEMPLATES := "res://mods/gensokyo_director/defaults/narrative_templates.json"
const BUDGET := Defaults.PROMPT_LIMITS["budget"]
const HOOK_MAX := Defaults.PROMPT_LIMITS["hook_max"]
const ARRIVAL_MAX := Defaults.PROMPT_LIMITS["arrival_max"]
const Spots = preload("res://mods/gensokyo_director/indoor_spots_v1_1.gd")
const MIN_HEADER := "【本回合提示】"
const MIN_AFTER := "接着写眼前的人正在做什么。"
const MIN_ARRIVAL_LABEL := "这趟过来的由头："

static var HEADER: String = MIN_HEADER
static var TONES: Dictionary = {}
static var AFTER: String = MIN_AFTER
static var LINK: String = ""
static var SCENE_DETAIL: String = ""
static var SOFT_CAST: String = ""
static var SOFT_MOVES: Array = []
static var SOFT_TAIL: String = ""
static var ARRIVAL_LABEL: String = MIN_ARRIVAL_LABEL
static var LABELS: Dictionary = {
	"{agenda}": "手头的事：",
	"{last_memo}": "最近的备忘：",
	"{pending_promise}": "尚未了结的约定：",
	"{arrival_reason}": MIN_ARRIVAL_LABEL,
}
static var _loaded := false
static var _sentences := RegEx.create_from_string(r"(?s).+?(?:[。！？!?；;]+[”’」』）)]*|\.(?=\s|$)|\n+|$)")
static var _date := RegEx.create_from_string(r"(?:明日|明天)\s*[（(]\s*第\s*(\d+)\s*天\s*[）)]")
static var _done := RegEx.create_from_string(r"(?i)\[x\]|✅|【完成】|\[完成\]|已(?:完成|办结|履行|兑现|解决|取消|结束)")
static var _tokens := RegEx.create_from_string(r"\{(?:char_name|agenda|last_memo|pending_promise|arrival_reason)\}")


static func _pick_str(data: Dictionary, key: String, fallback: String) -> String:
	var v: Variant = data.get(key)
	return v if v is String and not str(v).strip_edges().is_empty() else fallback


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var data := {}
	var file := FileAccess.open(TEMPLATES, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text()) if file else null
	if parsed is Dictionary:
		data = parsed
	else:
		push_warning("narrative_templates.json 缺失或不可解析，叙事模板退回极简兜底")
	HEADER = _pick_str(data, "header", MIN_HEADER)
	AFTER = _pick_str(data, "after", MIN_AFTER)
	LINK = _pick_str(data, "link", "")
	SCENE_DETAIL = _pick_str(data, "scene_detail", "")
	SOFT_CAST = _pick_str(data, "soft_cast", "")
	SOFT_TAIL = _pick_str(data, "soft_tail", "")
	ARRIVAL_LABEL = _pick_str(data, "arrival_label", MIN_ARRIVAL_LABEL)
	if data.get("tones") is Dictionary:
		TONES = data.tones
	if data.get("labels") is Dictionary:
		var lbls: Dictionary = data.labels
		for key: String in LABELS.keys():
			if lbls.get(key) is String and not str(lbls[key]).strip_edges().is_empty():
				LABELS[key] = lbls[key]
	LABELS["{arrival_reason}"] = ARRIVAL_LABEL
	if data.get("soft_moves") is Array:
		SOFT_MOVES = (data.soft_moves as Array).filter(func(x: Variant) -> bool: return x is String and not str(x).strip_edges().is_empty())


static func _memo(raw: Variant) -> String:
	if raw is Array:
		var arr: Array = raw
		for i: int in range(arr.size() - 1, -1, -1):
			var elem: Variant = arr[i]
			var item: Variant = (elem as Dictionary).get("text") if elem is Dictionary else elem
			if item is String:
				var s: String = item
				if not s.strip_edges().is_empty():
					return s.strip_escapes().strip_edges().left(30)
	return ""


static func _agenda(ctx: Dictionary) -> String:
	for item: String in ctx.get("agenda", []):
		var text := item.strip_escapes().strip_edges().left(30)
		if not text.is_empty() and text.hash() not in ctx.get("recent_agenda", []):
			return text
	return ""


static func _promise(pick: Dictionary, ctx: Dictionary) -> String:
	# v1.2 M1：优先用今天还没赴约的正式约定（GensokyoDirector 已用 World.date_promise 只读算好），无命中再回退 v1.1 文本备忘。
	var pick_row := Types.CandidateRow.from_dict(pick)
	var dated: String = str(ctx.get("date_promise", "")).strip_escapes().strip_edges()
	if not dated.is_empty() and not pick_row.cid.is_empty():
		return dated.left(30)
	var plan: Variant = ctx.get("daily_roam_plan")
	var hooks: Variant = ctx.get("hooks")
	if pick_row.cid.is_empty() or not plan is Dictionary or not hooks is Array or not ctx.has("day"):
		return ""
	var entries: Variant = (plan as Dictionary).get(pick_row.cid, [])
	if not entries is Array:
		return ""
	# 活日程无 target_day 时属于今天；已有预约不再提示，别人的游荡不占约。
	var booked := {}
	for row: Variant in (entries as Array):
		if row is Dictionary:
			var rd: Dictionary = row
			if rd.get("node") is String and not (rd.node as String).is_empty():
				var d: Variant = rd.get("target_day", ctx.day)
				if d is int or d is float:
					booked[int(d)] = true
	var pending: Array[String] = []
	var closed := {}
	for raw: Variant in hooks:
		if not raw is String or _date.search(raw) == null:
			continue
		var key: String = _done.sub(raw, "", true).strip_edges().lstrip("【】[]：: ").rstrip("【】[] ")
		if _done.search(raw) != null:
			closed[key] = true
		else:
			pending.append(key)
	var id_match := RegEx.create_from_string("(?<![a-zA-Z0-9_])%s(?![a-zA-Z0-9_])" % pick.cid)
	pending.reverse()
	for item: String in pending:
		if closed.has(item):
			continue
		for part: RegExMatch in _sentences.search_all(item):
			var line := part.get_string().strip_edges()
			var date := _date.search(line)
			if date == null or date.get_string(1).to_int() < ctx.day or booked.has(date.get_string(1).to_int()):
				continue
			if ((str(pick.name).length() >= 2 and pick.name != pick.cid and str(pick.name) in line)
					or id_match.search(line) != null):
				return line.strip_escapes()
	return ""


static func _variant(card: Dictionary, ctx: Dictionary, agenda: String, memo: String) -> Dictionary:
	var best := -1
	var selected := card
	for entry: Dictionary in card.get("variants", []):
		var when: Dictionary = entry.get("when", {})
		if when.size() <= best or (when.has("time_slots") and ctx.get("time_slot", "") not in when.time_slots):
			continue
		if when.has("has_agenda") and when.has_agenda != (not agenda.is_empty()):
			continue
		if when.has("has_memo") and when.has_memo != (not memo.is_empty()):
			continue
		if when.has("indoor") and ctx.get("indoor_state", "unknown") != ("indoor" if when.indoor else "outdoor"):
			continue
		best = when.size()
		selected = card.merged(entry, true)
	return selected


static func _complete(line: String) -> String:
	return line if line.rstrip("”’」』）)").right(1) in "。！？!?；;.…" else line + "。"


# 先拆模板、后代入数据：独立标记逐项成句；写在一句里的缺项连整句省略。
static func _cue_lines(template: String, values: Dictionary) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for part: RegExMatch in _sentences.search_all(template):
		var line := part.get_string().strip_escapes().strip_edges()
		if line.is_empty():
			continue
		var marks := _tokens.search_all(line)
		if (not marks.is_empty()
				and "{char_name}" not in line
				and _tokens.sub(line, "", true).lstrip("。！？!?；;. （）()").is_empty()):
			for mark: RegExMatch in marks:
				var key := mark.get_string()
				if not str(values[key]).is_empty():
					lines.append({ "text": _complete(LABELS[key] + values[key]), "agenda": key == "{agenda}" })
			continue
		if marks.any(func(m: RegExMatch) -> bool: return LABELS.has(m.get_string()) and str(values[m.get_string()]).is_empty()):
			continue
		var has_agenda := "{agenda}" in line
		# 逆序按原位置替换，备忘中的花括号不能再次当成模板。
		marks.reverse()
		for mark: RegExMatch in marks:
			line = line.left(mark.get_start()) + values[mark.get_string()] + line.substr(mark.get_end())
		lines.append({ "text": _complete(line), "agenda": has_agenda })
	return lines


## key 只用于在 4 条模板里稳定选一条，不读任何正文。
static func soft_move_line(who: String, key: String) -> String:
	_ensure()
	if SOFT_MOVES.is_empty():
		return ""
	var line: String = SOFT_MOVES[posmod(key.hash(), SOFT_MOVES.size())]
	return line.replace("{name}", who) + SOFT_TAIL


static func compose(
	payload: Dictionary,
	pick: Dictionary,
	departed: Array,
	due: Dictionary,
	ctx: Dictionary = {},
) -> Dictionary:
	_ensure()
	var result := { "payload": payload, "offered": [] }
	var existing: Variant = payload.get(CONTEXT, [])
	if not existing is Array or (pick.is_empty() and departed.is_empty() and due.is_empty()):
		return result
	# 预算含 JSON 引号、转义、数组分隔符，以及新建字段时的键名。
	var existing_a: Array = existing
	var overhead := int(not existing_a.is_empty()) if payload.has(CONTEXT) else JSON.stringify({ CONTEXT: [] }).length() - 2 + int(not payload.is_empty())
	var limit := BUDGET - overhead
	var body := HEADER
	if not departed.is_empty():
		var subject := "、".join(departed).strip_escapes()
		body += (subject if subject.length() <= 40 else "刚离场的来访者") + "刚刚已告辞离开当前地点，不再把她写成在场的人。"
	var pick_row := Types.CandidateRow.from_dict(pick) if not pick.is_empty() else null
	var lines: Array[Dictionary] = []
	var agenda := ""
	var soft: bool = pick_row != null and pick_row.soft_move and not pick_row.cid.is_empty()
	if soft:
		# 不拼关系措辞、室内提示、预约提示、来访理由、卡面 director_note 与收尾句：亲密回合只给门外征兆。
		var who: String = pick_row.name.strip_escapes().left(28)
		body += SOFT_CAST % [who, pick_row.cid]
		body += soft_move_line(
			who,
			"%s|%s|%s" % [pick_row.cid, str(ctx.get("day", 0)), str(pick_row.card.get("id", ""))],
		)
	elif pick_row != null:
		if (not pick_row.cid.is_empty()
				and not (ctx.get("hide_nonlocal_agenda", false) == true and (pick_row.presence if not pick_row.presence.is_empty() else "local") != "local")):
			agenda = _agenda(ctx)
		var memo := _memo(ctx.get("memos")) if not pick_row.cid.is_empty() else ""
		var card := _variant(pick_row.card, ctx, agenda, memo)
		if not pick_row.cid.is_empty():
			body += "%s先开口，把全名和第一句对白放在一处，在 cast_sync_cast 中列出 %s。" % [
				pick_row.name.strip_escapes().left(28),
				pick_row.cid,
			]
			body += TONES.get(pick_row.tone, "")
			if pick_row.negative:
				body += "关系有芥蒂，容许冷淡或保留，不写成亲昵。"
			if pick_row.card.get(
				"type",
				"visitor_arrival",
			) == "visitor_arrival" and ctx.get("indoor_state") == "indoor":
				body += Spots.INDOOR_LIGHT_HINT
		else:
			body += "动静来自场外，不需要任何新角色进场，不替主角移动。"
		if card.appointment:
			body += "若形成了具体约定，请在回复 JSON 的 state_and_memory_updates.add_memory_hooks 中记录一条；随口说说不算约定。"
		var promise := _promise(pick, ctx) if "{pending_promise}" in card.director_note else ""
		var reason := pick_row.arrival_reason.strip_escapes().strip_edges() if not pick_row.cid.is_empty() else ""
		if reason.length() > ARRIVAL_MAX:
			reason = ""  # 超长理由整句省略，不截成残句。
		# 卡面没放 {arrival_reason} 时自动跟在开场指令后，保证远客一定带理由；放了就按卡面位置独立成句。
		if not reason.is_empty() and "{arrival_reason}" not in card.director_note:
			body += _complete(ARRIVAL_LABEL + reason)
		lines = _cue_lines(
			card.director_note,
			{
				"{char_name}": pick_row.name.strip_escapes(),
				"{agenda}": agenda,
				"{last_memo}": memo,
				"{pending_promise}": promise,
				"{arrival_reason}": reason,
			},
		)
	elif not departed.is_empty():
		lines = _cue_lines(AFTER, {})
	for cid: String in due:
		var line := "让%s顺势告辞，写一个合乎当下的离开理由，不必再安排新话题。" % str(due[cid]).strip_escapes().left(28)
		if JSON.stringify(body + line).length() <= limit:
			body += line
			(result.offered as Array).append(cid)
	for line: Dictionary in lines:
		if JSON.stringify(body + line.text).length() > limit:
			break
		body += line.text
		if line.agenda:
			result.agenda_tag = agenda.hash()
	if not soft and pick_row != null and not pick_row.cid.is_empty():
		var hook := _complete(str(ctx.get("world_hook", "")).strip_escapes().strip_edges())
		if hook.length() > 1 and hook.length() <= HOOK_MAX and JSON.stringify(body + hook).length() <= limit:
			body += hook
			if ctx.get("world_hook_tag") is int:
				result.rumor_tag = ctx.world_hook_tag
		var treat := _complete(str(ctx.get("taste_hook", "")).strip_escapes().strip_edges())
		if treat.length() > 1 and treat.length() <= HOOK_MAX and JSON.stringify(body + treat).length() <= limit:
			body += treat
			result.taste_used = true
	var extras := [] if soft else [LINK, AFTER if not departed.is_empty() else SCENE_DETAIL]
	for extra: String in extras:
		if body.length() < 200 and JSON.stringify(body + extra).length() <= limit:
			body += extra
	var notes: Array = existing_a.duplicate()
	if body not in notes:
		notes.append(body)
	result.payload = payload.merged({ CONTEXT: notes }, true)
	return result
