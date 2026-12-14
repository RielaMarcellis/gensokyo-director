extends RefCounted
## 只给下一次 PB 的临时镜头衔接；不碰立绘、对话历史或游戏记忆。

const CONTEXT := "romance_and_memo_context"
const HEADER := "【幻想乡动势·仅本回合】"
const TONES := {"生面孔": "这是初次碰面。从一声招呼开始，不要虚构共同往事。", "一面之缘": "两人只打过照面，可以认得脸，不要写作相熟。", "熟人": "两人已有交集，可接续已有的话头，不凭空编旧事。"}
const AFTER := "继续写眼前的人正在做什么。桌边空下的位置可以留着，不用为离开的人再补对白。若玩家接着上句发问，先写当前在场者能给的反应，把寻找或追上去的决定留给玩家。"
const LINK := "把这件小事接到玩家眼下的动作上，用在场者能看见或听到的细节来写。有人迟疑，就让沉默留一会儿；不替玩家点头、回答，也不替不在场的人表态。让当事人自己决定要不要接着谈。保留原有的出场顺序，不用系统口吻播报，不显示事件名，不解释规则，不把这段镜头衔接写成长久记忆。"

const SCENE_DETAIL := "沿用上一段的叙述视角；没人亲眼见到的事，只写能听到的动静，不替旁人说出心里话。"
## M4 Soft Move：亲密回合命中伴侣时替换整张卡面，只给门外可婉拒的征兆。
## 不用人称代词（伴侣可能是男性）；每条模板连同 SOFT_TAIL 渲染后 58–70 字（单字名～十字名）。
const SOFT_CAST := "%s此刻在门外，还没进屋；在 cast_sync_cast 中列出 %s，但先只写门外的动静，进不进屋等玩家回应。"
const SOFT_MOVES := [
	"门外传来{name}熟悉的脚步声，在门前停住，指节轻轻叩了两下，没有推门。",
	"隔着门，{name}压低声音唤了一句，问现在方不方便，说完便安静地等着。",
	"走廊那头的脚步声停在门边，{name}轻咳了一声，迟疑着没有伸手推门。",
	"门外有衣料轻擦的声响，{name}在门口停了停，像在犹豫要不要出声。",
]
const SOFT_TAIL := "应不应门、如何回应都留给玩家；不推门闯入，不替玩家写反应。"
## M2：未探索偏远区来客的远行理由（由 GensokyoDirector 从配置理由池选好放进 pick.arrival_reason）。
const ARRIVAL_LABEL := "这趟过来的由头："
const ARRIVAL_MAX := 35
## M1 {world_hook} / M3 饮食引子：各至多 1 行、各 ≤ 70 字，放在卡面句之后、收尾句之前；预算不够就整行省略，不截断。
const HOOK_MAX := 70

const BUDGET := 650
const Spots = preload("res://mods/gensokyo_director/indoor_spots_v1_1.gd")
const LABELS := {"{agenda}":"手头的事：", "{last_memo}":"最近的备忘：", "{pending_promise}":"尚未了结的约定：", "{arrival_reason}":ARRIVAL_LABEL}
static var _sentences := RegEx.create_from_string(r"(?s).+?(?:[。！？!?；;]+[”’」』）)]*|\.(?=\s|$)|\n+|$)")
static var _date := RegEx.create_from_string(r"(?:明日|明天)\s*[（(]\s*第\s*(\d+)\s*天\s*[）)]")
static var _done := RegEx.create_from_string(r"(?i)\[x\]|✅|【完成】|\[完成\]|已(?:完成|办结|履行|兑现|解决|取消|结束)")
static var _tokens := RegEx.create_from_string(r"\{(?:char_name|agenda|last_memo|pending_promise|arrival_reason)\}")

static func _memo(raw: Variant) -> String:
	if raw is Array:
		for i: int in range(raw.size() - 1, -1, -1):
			var item: Variant = raw[i].get("text") if raw[i] is Dictionary else raw[i]
			if item is String and not item.strip_edges().is_empty():
				return item.strip_escapes().strip_edges().left(30)
	return ""

static func _agenda(ctx: Dictionary) -> String:
	for item: String in ctx.get("agenda", []):
		var text := item.strip_escapes().strip_edges().left(30)
		if not text.is_empty() and text.hash() not in ctx.get("recent_agenda", []):
			return text
	return ""

static func _promise(pick: Dictionary, ctx: Dictionary) -> String:
	# v1.2 M1：优先用今天还没赴约的正式约定（GensokyoDirector 已用 World.date_promise 只读算好），无命中再回退 v1.1 文本备忘。
	var dated: String = str(ctx.get("date_promise", "")).strip_escapes().strip_edges()
	if not dated.is_empty() and pick.get("cid", "") != "":
		return dated.left(30)
	var plan: Variant = ctx.get("daily_roam_plan")
	var hooks: Variant = ctx.get("hooks")
	if pick.cid == "" or not plan is Dictionary or not hooks is Array or not ctx.has("day"):
		return ""
	var entries: Variant = plan.get(pick.cid, [])
	if not entries is Array:
		return ""
	# 活日程无 target_day 时属于今天；已有预约不再提示，别人的游荡不占约。
	var booked := {}
	for row: Variant in entries:
		if row is Dictionary and row.get("node") is String and not row.node.is_empty():
			var d: Variant = row.get("target_day", ctx.day)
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
			if (pick.name.length() >= 2 and pick.name != pick.cid and pick.name in line) or id_match.search(line) != null:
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
		if not marks.is_empty() and "{char_name}" not in line and _tokens.sub(line, "", true).lstrip("。！？!?；;. （）()").is_empty():
			for mark: RegExMatch in marks:
				var key := mark.get_string()
				if not values[key].is_empty():
					lines.append({"text":_complete(LABELS[key] + values[key]), "agenda":key == "{agenda}"})
			continue
		if marks.any(func(m: RegExMatch) -> bool: return LABELS.has(m.get_string()) and values[m.get_string()].is_empty()):
			continue
		var has_agenda := "{agenda}" in line
		# 逆序按原位置替换，备忘中的花括号不能再次当成模板。
		marks.reverse()
		for mark: RegExMatch in marks:
			line = line.left(mark.get_start()) + values[mark.get_string()] + line.substr(mark.get_end())
		lines.append({"text":_complete(line), "agenda":has_agenda})
	return lines

## key 只用于在 4 条模板里稳定选一条，不读任何正文。
static func soft_move_line(who: String, key: String) -> String:
	var line: String = SOFT_MOVES[posmod(key.hash(), SOFT_MOVES.size())]
	return line.replace("{name}", who) + SOFT_TAIL

static func compose(payload: Dictionary, pick: Dictionary, departed: Array, due: Dictionary, ctx: Dictionary = {}) -> Dictionary:
	var result := {"payload":payload, "offered":[]}
	var existing: Variant = payload.get(CONTEXT, [])
	if not existing is Array or (pick.is_empty() and departed.is_empty() and due.is_empty()):
		return result
	# 预算含 JSON 引号、转义、数组分隔符，以及新建字段时的键名。
	var overhead := int(not existing.is_empty()) if payload.has(CONTEXT) else JSON.stringify({CONTEXT: []}).length() - 2 + int(not payload.is_empty())
	var limit := BUDGET - overhead
	var body := HEADER
	if not departed.is_empty():
		var subject := "、".join(departed).strip_escapes()
		body += (subject if subject.length() <= 40 else "刚离场的来访者") + "刚刚已告辞离开当前地点，不再把她写成在场的人。"
	var lines: Array[Dictionary] = []
	var agenda := ""
	var soft: bool = not pick.is_empty() and pick.get("soft_move", false) == true and pick.get("cid", "") != ""
	if soft:
		# 不拼关系措辞、室内提示、预约提示、来访理由、卡面 director_note 与收尾句：亲密回合只给门外征兆。
		var who: String = pick.name.strip_escapes().left(28)
		body += SOFT_CAST % [who, pick.cid]
		body += soft_move_line(who, "%s|%s|%s" % [pick.cid, str(ctx.get("day", 0)), str(pick.card.get("id", ""))])
	elif not pick.is_empty():
		if pick.cid != "" and not (ctx.get("hide_nonlocal_agenda", false) == true and str(pick.get("presence", "local")) != "local"):
			agenda = _agenda(ctx)
		var memo := _memo(ctx.get("memos")) if pick.cid != "" else ""
		var card := _variant(pick.card, ctx, agenda, memo)
		if pick.cid != "":
			body += "%s先开口，把全名和第一句对白放在一处，在 cast_sync_cast 中列出 %s。" % [pick.name.strip_escapes().left(28), pick.cid]
			body += TONES[pick.tone]
			if pick.negative:
				body += "关系有芥蒂，容许冷淡或保留，不写成亲昵。"
			if pick.card.get("type", "visitor_arrival") == "visitor_arrival" and ctx.get("indoor_state") == "indoor":
				body += Spots.INDOOR_LIGHT_HINT
		else:
			body += "动静来自场外，不需要任何新角色进场，不替主角移动。"
		if card.appointment:
			body += "若形成了具体约定，请在回复 JSON 的 state_and_memory_updates.add_memory_hooks 中记录一条；随口说说不算约定。"
		var promise := _promise(pick, ctx) if "{pending_promise}" in card.director_note else ""
		var reason := str(pick.get("arrival_reason", "")).strip_escapes().strip_edges() if pick.cid != "" else ""
		if reason.length() > ARRIVAL_MAX:
			reason = ""  # 超长理由整句省略，不截成残句。
		# 卡面没放 {arrival_reason} 时自动跟在开场指令后，保证远客一定带理由；放了就按卡面位置独立成句。
		if not reason.is_empty() and "{arrival_reason}" not in card.director_note:
			body += _complete(ARRIVAL_LABEL + reason)
		lines = _cue_lines(card.director_note, {"{char_name}":pick.name.strip_escapes(), "{agenda}":agenda, "{last_memo}":memo, "{pending_promise}":promise, "{arrival_reason}":reason})
	elif not departed.is_empty():
		lines = _cue_lines(AFTER, {})
	for cid: String in due:
		var line := "让%s顺势告辞，写一个合乎当下的离开理由，不必再安排新话题。" % str(due[cid]).strip_escapes().left(28)
		if JSON.stringify(body + line).length() <= limit:
			body += line
			result.offered.append(cid)
	for line: Dictionary in lines:
		if JSON.stringify(body + line.text).length() > limit:
			break
		body += line.text
		if line.agenda:
			result.agenda_tag = agenda.hash()
	if not soft and pick.get("cid", "") != "":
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
	var notes: Array = existing.duplicate()
	if body not in notes:
		notes.append(body)
	result.payload = payload.merged({CONTEXT:notes}, true)
	return result
