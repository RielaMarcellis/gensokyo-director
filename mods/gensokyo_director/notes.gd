extends RefCounted
## 两张施工样卡。只给下一次 PB 的临时上下文，不向游戏状态写提示或记忆。

const VISIT: String = "aya_interview"
const SOUND: String = "market_bell"
const CID: String = "char_aya_th09"
const HEADER: String = "【幻想乡动势·仅本回合】"
const VISIT_NOTE: String = (
	"射命丸文合上扇子，把被风吹翻的速记本压在手心。让她先开口，问一句跟眼前情景有关、主角确实能回答的小问题；"
	+ "她来取材，不是来宣布异变。把她的全名和第一句问话放在同一小段，在 cast_sync_cast 中列出 char_aya_th09，由名单锁处理立绘。"
	+ "主角愿意说，她就认真听；若对方不愿接受采访，让她收住话头。别替主角点头，也别凭空补一段旧交情。"
	+ "顺着玩家眼下的动作接回原来的对话，不要报幕，不显示事件名，不写规则说明。这里不预设后续邀约。")
const SOUND_NOTE: String = (
	"一阵风把集市收摊的铃声带到这里。第一声清楚，第二声已经散在别的声音里；让在场的人按自己的性子听见，或者只是停一停手里的事。"
	+ "铃声来自场外，不需要店家、信使或任何新角色进场，也不必把主角移到集市。有人愿意约明天再逛，就把时间和地点留给双方自己商量。"
	+ "若形成了具体约定，请在回复 JSON 的 state_and_memory_updates.add_memory_hooks 中记录一条；只听到铃声或随口说说不算约定。"
	+ "用一两句融入眼前的叙事即可，不弹通知，不替玩家答应，不把这段提示当作新闻。")
const DEPARTED: String = "射命丸文刚刚已告辞离开当前地点，不再把她写成在场的人。"
const AFTER_NOTE: String = (
	"继续写眼前的人正在做什么。桌边空下的位置可以留着，不用为离开的人再补一段对白，也不需要有人转述她的心事。"
	+ "若玩家接着上句问她，先写当前在场者能看见或听见的反应，把寻找或追上去的决定留给玩家。名单只列此刻确实在场的人，"
	+ "别让上一段对话里的姓名自动变成这回合的发言者。保留原有动作和出场顺序，不借退场插入新角色、安排追逐或推动时间。"
	+ "这只是当前镜头的衔接，不必在正文解释规则，也不要把此次离场写成约定、长期记忆或新的待办。")

static func inject(payload: Dictionary, card: String, departed: bool) -> Dictionary:
	if card.is_empty() and not departed:
		return payload
	var existing: Variant = payload.get("romance_and_memo_context", [])
	if not existing is Array:
		return payload
	var body: String = VISIT_NOTE if card == VISIT else SOUND_NOTE if card == SOUND else AFTER_NOTE
	var note: String = HEADER + (DEPARTED if departed else "") + body
	var ctx: Array = existing.duplicate()
	if note not in ctx:
		ctx.append(note)
	var out: Dictionary = payload.duplicate()
	out["romance_and_memo_context"] = ctx
	return out
