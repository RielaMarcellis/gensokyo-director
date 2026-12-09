extends RefCounted
## 只给下一次 PB 的临时镜头衔接；不碰立绘、对话历史或游戏记忆。

const CONTEXT := "romance_and_memo_context"
const HEADER := "【幻想乡动势·仅本回合】"
const TONES := {"生面孔": "这是初次碰面。从一声招呼开始，不要虚构共同往事。", "一面之缘": "两人只打过照面，可以认得脸，不要写作相熟。", "熟人": "两人已有交集，可接续已有的话头，不凭空编旧事。"}
const AFTER := "继续写眼前的人正在做什么。桌边空下的位置可以留着，不用为离开的人再补对白。若玩家接着上句发问，先写当前在场者能给的反应，把寻找或追上去的决定留给玩家。"
const LINK := "把这件小事接到玩家眼下的动作上，用在场者能看见或听到的细节来写。有人迟疑，就让沉默留一会儿；不替玩家点头、回答，也不替不在场的人表态。让当事人自己决定要不要接着谈。保留原有的出场顺序，不用系统口吻播报，不显示事件名，不解释规则，不把这段镜头衔接写成长久记忆。"

static func _append_within(body: String, extra: String, limit: int) -> String:
	if JSON.stringify(body + extra).length() <= limit:
		return body + extra
	var lo := 0
	var hi := extra.length()
	while lo < hi:
		var mid := ceili((lo + hi) * 0.5)
		if JSON.stringify(body + extra.left(mid)).length() <= limit:
			lo = mid
		else:
			hi = mid - 1
	return body + extra.left(lo)

static func compose(payload: Dictionary, pick: Dictionary, departed: Array, due: Dictionary) -> Dictionary:
	var pass_through := {"payload": payload, "offered": []}
	var existing: Variant = payload.get(CONTEXT, [])
	if not existing is Array or (pick.is_empty() and departed.is_empty() and due.is_empty()):
		return pass_through
	# 未建立字段时连同键名、数组括号、对象分隔符一起计入增量。
	var overhead := int(not existing.is_empty()) if payload.has(CONTEXT) else JSON.stringify({CONTEXT: []}).length() - 2 + int(not payload.is_empty())
	var limit := 500 - overhead
	var body := HEADER
	if not departed.is_empty():
		var subject := "、".join(departed).strip_escapes()
		body += (subject if subject.length() <= 40 else "刚离场的来访者") + "刚刚已告辞离开当前地点，不再把她写成在场的人。"
	if not pick.is_empty():
		if pick.cid != "":
			body += "%s先开口，把全名和第一句对白放在一处，在 cast_sync_cast 中列出 %s。" % [pick.name.strip_escapes().left(28), pick.cid]
			body += TONES[pick.tone]
			if pick.negative:
				body += "关系有芥蒂，容许冷淡或保留，不写成亲昵。"
		else:
			body += "动静来自场外，不需要任何新角色进场，不替主角移动。"
		if pick.card.appointment:
			body += "若形成了具体约定，请在回复 JSON 的 state_and_memory_updates.add_memory_hooks 中记录一条；随口说说不算约定。"
	var offered: Array[String] = []
	for cid: String in due:
		var line := "让%s顺势告辞，写一个合乎当下的离开理由，不必再安排新话题。" % str(due[cid]).strip_escapes().left(28)
		if JSON.stringify(body + line).length() <= 380:
			body += line
			offered.append(cid)
	if not pick.is_empty():
		var cue: String = pick.card.director_note.replace("{char_name}", pick.name).strip_escapes().strip_edges().left(limit)
		body = _append_within(body, cue, limit)
	elif not departed.is_empty():
		body = _append_within(body, AFTER, limit)
	if body.length() < 200:
		body = _append_within(body, LINK, limit)
	if body.length() < 200:
		body = _append_within(body, AFTER, limit)
	var ctx: Array = existing.duplicate()
	if body not in ctx:
		ctx.append(body)
	return {"payload": payload.merged({CONTEXT: ctx}, true), "offered": offered}
