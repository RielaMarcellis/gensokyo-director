extends "res://tests/phase1.gd"
## 只用合成台词；断言比较实际送进 PB 的字符串，不打印备忘原文。
const Notes = preload("res://mods/gensokyo_director/notes.gd")
const HINT := "此刻在室内，按她的性格与能力自然进场，不要无交代直接站在屋里。"

func visitor(cue: String) -> Dictionary:
	return {"cid":"char_guest", "name":"访客甲", "tone":"熟人", "negative":false,
		"card":{"type":"visitor_arrival", "director_note":cue, "appointment":false}}

func render(p: Dictionary, ctx: Dictionary, base: Dictionary = BASE) -> Dictionary:
	return Notes.compose(base, p, [], {}, ctx)

func body(p: Dictionary, ctx: Dictionary) -> String:
	return note(render(p, ctx).payload)

func budget_edges() -> void:
	for base: Dictionary in [BASE, {}, {"other":"原样保留"}]:
		var lead := "桥边。".repeat(80)
		var p := visitor(lead)
		var result: Dictionary = render(p, {}, base).payload
		var extra := JSON.stringify(result).length() - JSON.stringify(base).length()
		p.card.director_note += "🌸".repeat(649 - extra) + "。"
		result = render(p, {}, base).payload
		check(JSON.stringify(result).length() - JSON.stringify(base).length() == 650, "含键名、转义及四字节字符，恰好 650 不丢最后一句")
		p.card.director_note += "再问一句。"
		var over: Dictionary = render(p, {}, base).payload
		check(over == result and str(over[Notes.CONTEXT][-1]).ends_with("🌸。"), "超界舍整句，保留完整码点与句号")
	var quoted := body(visitor("先递信。" + '带着"铃声"'.repeat(200) + "。"), {})
	check("先递信。" in quoted and not "铃声" in quoted and quoted.ends_with("。"), "长且含转义的单句不被截成半句")
	check(Notes.compose(BASE, {}, [], {}).payload == BASE, "空备注保持原 payload")
	var short_sound := visitor("铃".repeat(19) + "。")
	short_sound.cid = ""
	short_sound.card.type = "offstage"
	var sound_note := body(short_sound, {})
	check(short_sound.card.director_note in sound_note and Notes.AFTER not in sound_note, "二十字场外卡不凭空描写有人离开")
	check(sound_note.length() >= 200, "短卡保留原有提示下限，但不能用退场词填充")
	group("650 字符的实际 PB 增量与整句边界")

func variants_and_hints() -> void:
	var p := visitor("基础卡面。")
	var ctx := {"time_slot":"night", "indoor_state":"indoor", "agenda":["送信"], "memos":["见过灯笼"]}
	for pair: Array in [[{"time_slots":["night"]}, "time_slot", "morning"], [{"has_agenda":true}, "agenda", []], [{"has_memo":true}, "memos", []], [{"indoor":true}, "indoor_state", "unknown"]]:
		p.card.variants = [{"when":pair[0], "director_note":"变体卡面。", "appointment":true}]
		var hit := body(p, ctx)
		check("变体卡面。" in hit and not "基础卡面" in hit and "add_memory_hooks" in hit, "符合条件覆写备注和预约：" + pair[1])
		hit = body(p, ctx.merged({pair[1]:pair[2]}, true))
		check("基础卡面。" in hit and not "变体卡面" in hit and not "add_memory_hooks" in hit, "未命中不污染基础卡：" + pair[1])
	p.card.variants = [{"when":{"indoor":true},"director_note":"普通室内。"}, {"when":{"indoor":true,"has_memo":true},"director_note":"带着回信。"}]
	check("带着回信。" in body(p, ctx), "多个变体命中时用更具体者")
	p.card.appointment = true
	for kind: String in ["visitor_arrival", "offstage"]:
		p.card.type = kind
		p.cid = "char_guest" if kind == "visitor_arrival" else ""
		for state_name: String in ["indoor", "outdoor", "unknown"]:
			var text := body(p, ctx.merged({"indoor_state":state_name}, true))
			check((HINT in text) == (kind == "visitor_arrival" and state_name == "indoor"), kind + " / " + state_name)
			if HINT in text:
				check(text.find("cast_sync_cast") < text.find("两人已有交集") and text.find("两人已有交集") < text.find(HINT) and text.find(HINT) < text.find("add_memory_hooks") and text.find("add_memory_hooks") < text.find("带着回信。"), "指名、关系、室内、预约、卡面的顺序")
	group("四类变体及三态室内提示")

func optional_sentences() -> void:
	var p := visitor("先递信。事务是（{agenda}）。回忆起{last_memo}！还有约定：{pending_promise}。再道别。")
	var text := body(p, {})
	check("先递信。再道别。" in text and not "事务是" in text and not "回忆起" in text and not "还有约定" in text and not "{" in text, "各空值连同所在句与括号删除")
	p.card.director_note = "先递信。{agenda}{last_memo}{pending_promise}"
	var ctx := {"agenda":["补伞", "找图纸"], "recent_agenda":["补伞".hash()], "memos":["旧备忘", "🌸".repeat(30) + "尾"], "day":4, "daily_roam_plan":{}, "hooks":["访客甲明日 （ 第 5 天 ） 送印章"]}
	text = body(p, ctx)
	check("找图纸" in text and not "补伞" in text and "🌸".repeat(30) in text and not "尾" in text and not "旧备忘" in text and "送印章" in text, "云端相邻独立占位：非近期事务、最新备忘前30字、未完成窄日期约定")
	check(not "{" in text and not "（）" in text, "实际送入 PB 没有模板或孤括号")
	check("送印章" in body(p, ctx.merged({"agenda":[], "memos":[]}, true)), "其余两项空不能吞掉已有约定")
	check("找图纸" in body(p, ctx.merged({"memos":[], "hooks":[]}, true)), "只有事务时仍成句")
	for hooks: Array in [["访客甲第5天送印章"], ["访客甲明日(第5日)送印章"], ["访客甲明天(第3天)送印章"], ["别人明天(第5天)送印章"], ["char_guest2明天(第5天)送印章"], [ctx.hooks[0], "【已完成】" + ctx.hooks[0]], [null, 7]]:
		check(not "送印章" in body(p, ctx.merged({"hooks":hooks}, true)), "忽略过去、裸日期、他人、已闭环及坏记录")
	var row := {"node":"bridge", "start":480.0,"end":520.0}
	ctx.hooks = ["char_guest明天(第4天)送印章"]
	check(not "送印章" in body(p, ctx.merged({"daily_roam_plan":{"char_guest":[row]}}, true)), "到期当天同角色已有日程，不重提约定")
	check("送印章" in body(p, ctx.merged({"daily_roam_plan":{"another":[row]}}, true)), "他人日程不吞约定")
	check(Notes.compose({Notes.CONTEXT:null}, p, [], {}).payload == {Notes.CONTEXT:null}, "无法注入时透传")
	group("分句省略、独立防复读、约定与日程去重")

func _run() -> void:
	OS.add_logger(diagnostics)
	budget_edges()
	variants_and_hints()
	optional_sentences()
	check(seen_groups == 3 and diagnostics.errors == 0, "三组结束且无运行错误")
	OS.remove_logger(diagnostics)
	print("Batch B notes: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))
