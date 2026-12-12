extends "res://tests/phase1.gd"
## 模块③：用生产 Store 读主文件；用隔离目录读卡包，不借用玩家的 user://。
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")

func event(id: String, extra: Dictionary = {}) -> Dictionary:
	return {"id": id, "director_note": "送一封信。"}.merged(extra, true)

func ids(cards_in: Array) -> Array:
	return cards_in.map(func(c: Dictionary) -> String: return c.id)

func main_file() -> void:
	var store := Store.new()
	store.directory = suite_dir
	var file := suite_dir.path_join(Content.EVENTS)
	var broken := event("bad_key", {"typo": "不应出现在报告中的正文"})
	var rows := [event("first"), broken, event("last")]
	put_file(file, JSON.stringify({"cards": rows}))
	var result := store.content(Content.EVENTS)
	check(ids(result.cards) == ["first", "last"], "主文件一张未知键坏卡不吞前后好卡、不退四样卡")
	check(result.get("rejected") == [{"index":1, "id":"bad_key", "reason":"unknown_key"}], "报告只给坏卡序号、ID、原因")
	put_file(file, JSON.stringify({"cards": [broken]}))
	check(store.content(Content.EVENTS).cards.is_empty(), "全坏也是逐卡拒收，不意外启用样卡")
	put_file(file, JSON.stringify({"cards": [event("repaired")]}))
	check(ids(store.content(Content.EVENTS).cards) == ["repaired"], "保存修正后主表恢复")
	group("主文件逐卡隔离和恢复")

func cloud(edition: String, dir: String, event_count: int, people_count: int) -> void:
	var stem := "gensokyo_director_%s_v1.1_" + edition + ".json"
	for kind: String in ["events", "characters"]:
		if not FileAccess.file_exists(dir.path_join(stem % kind)):
			check(false, edition + " 云端原件缺失：" + kind)
			return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(stem % "events")))
	var actors: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(stem % "characters")))
	if not raw is Dictionary or not raw.get("cards") is Array or not actors is Dictionary or not actors.get("characters") is Dictionary:
		check(false, edition + " 云端原件无法解析")
		return
	var parsed := Content.events(raw)
	var rules := Content.characters(actors)
	check(raw is Dictionary and raw.cards.size() == event_count and parsed.get("cards", []).size() == event_count, edition + " 原始事件数量全部保留")
	check(actors.characters.size() == people_count and rules.get("characters", {}) == actors.characters, edition + " 全体角色逐项保留、无回退")
	check(parsed.get("rejected", [null]).is_empty() and ids(parsed.get("cards", [])) == ids(raw.cards), edition + " 逐 ID、顺序、零误报")
	for i: int in parsed.get("cards", []).size():
		var c: Dictionary = parsed.cards[i]
		check(c.get("variants", []) == raw.cards[i].get("variants", []) and c.when.get("time_slots", []) == raw.cards[i].get("time_slots", []), edition + " 变体原样保留、卡面时段送入②的 when")
	group(edition + " 云端双表")

func boundaries() -> void:
	var good := event("valid", {"time_slots":["morning","noon"], "when":{"time_slots":["noon","night"]},
		"variants":[{"when":{"indoor":true,"has_agenda":true,"has_memo":false}, "title":"一封信"}]})
	var doc := {"schema_version":"1.1", "cards":[good, event("valid"), null, event("unsafe/id"),
		event("bad_slot", {"time_slots":["dawn"]}), event("bad_gate", {"when":{"time_slots":[]}}),
		event("bad_var", {"variants":[{"when":{"has_agenda":"yes"},"director_note":"不应生效"}]}),
		event("bad_override", {"variants":[{"when":{},"base_turns":-1}]}), event("after")]}
	var before := doc.duplicate(true)
	var r := Content.events_report(doc)
	check(ids(r.cards) == ["valid","after"] and r.cards[0].when.time_slots == ["noon"] and doc == before, "时段交集不放宽、校验不改输入")
	check(r.rejected.size() == 7 and r.rejected[0].reason == "duplicate_id" and r.rejected[2].id == "", "同文档重复与非法 ID 安全报告")
	for bad: Variant in [null, {"cards":3}, {"cards":[],"defaults":{"when":{"need_met":4}}}]:
		check(Content.events_report(bad).get("error") == "document" and Content.events(bad).is_empty(), "文档级失败与有效空池有别")
	for invalid: Dictionary in [{"enabled":1},{"gender":"?"},{"close_to":[2]},{"agenda":["字".repeat(31)]}]:
		var good_chars := {"before":{"gender":"male"}, "after":{"close_to":["before"],"agenda":["还书"]}}
		var parsed := Content.characters({"characters":{"before":good_chars.before,"bad":invalid,"after":good_chars.after}})
		check(parsed.get("characters") == good_chars, "只剔除坏角色，前后角色配置原样保留：" + str(invalid.keys()))
	check(Content.characters({"characters":[],"trait_multipliers":{}}).is_empty(), "整表结构损坏才文档级回退")
	for floor_w: float in [0.0, 40.0]:
		check(Content.events_report({"defaults":{"w_floor":floor_w},"cards":[]}).get("pool", {}).get("w_floor") == floor_w, "放行非负空签权")
	check(Content.events_report({"defaults":{"w_floor":-1},"cards":[]}).get("error") == "document", "负空签权拒收整表")
	check(Content.sample_events().defaults.idle_share == 0.67 and Content.sample_events().defaults.get("w_floor") == 40.0, "样包的两道门使用定稿默认值")
	var conflict := Content.events_report({"cards":[event("never", {"time_slots":["morning"],"when":{"time_slots":["night"]}}),event("ok")]})
	check(ids(conflict.cards) == ["ok"] and conflict.rejected == [{"id":"never","index":0,"reason":"invalid_card"}], "矛盾时段拒收而非清空限制")
	group("新字段、文档级错误与安全报告")

func overlays() -> void:
	var base := {"cards":[event("base"),event("shared")], "defaults":{"idle_share":0.6}}
	var packs := suite_dir.path_join("gensokyo_director_packs")
	check(ids(Content.load_event_packs(base, packs).cards) == ["base","shared"], "无目录只加载主文件")
	check(DirAccess.make_dir_recursive_absolute(packs) == OK, "建立隔离卡包目录")
	# 故意逆序创建。非法后包不能抹掉已有好卡；不按文件名或备注泄露来源。
	put_file(packs.path_join("20_last.json"), JSON.stringify({"defaults":{"base_turns":7,"idle_share":0.1}, "cards":[event("shared", {"title":"后包"}),event("late"),event("base", {"typo":true})]}))
	put_file(packs.path_join("10_first.json"), JSON.stringify({"cards":[event("shared", {"title":"先包"}), event("early")]}))
	put_file(packs.path_join("12_invalid.json"), "{bad")
	put_file(packs.path_join("ignored.txt"), JSON.stringify({"cards":[event("not_json")]}))
	var r := Content.load_event_packs(base, packs)
	check(ids(r.cards) == ["base","shared","early","late"], "按文件名排序、同 ID 原位替换、不重签")
	check(r.cards[1].title == "后包" and r.cards[1].base_turns == 7 and r.pool.idle_share == 0.6, "卡继承所属包 defaults，全局池属于主文件")
	check(r.rejected == [{"pack":2,"index":-1,"id":"","reason":"document"},{"pack":3,"index":2,"id":"base","reason":"unknown_key"}], "损坏文件与单卡分开隔离、只报排序号")
	check(DirAccess.rename_absolute(packs.path_join("20_last.json"), packs.path_join("20_last.disabled")) == OK, "停用隔离卡包")
	var after := Content.load_event_packs(base, packs)
	check(ids(after.cards) == ["base","shared","early"] and after.cards[1].title == "先包", "重新扫描后前一个同 ID 版本重新生效")
	group("真实目录排序、覆写、坏包隔离与移除")

func _run() -> void:
	OS.add_logger(diagnostics)
	suite_dir = "res://build/batch_a/content-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	check(DirAccess.make_dir_recursive_absolute(suite_dir) == OK, "隔离目录可写")
	main_file()
	boundaries()
	overlays()
	cloud("public", "res://research", 22, 37)
	if "--personal" in OS.get_cmdline_user_args():
		cloud("personal", "res://research/_local_v1_1", 27, 69)
	check(seen_groups == (5 if "--personal" in OS.get_cmdline_user_args() else 4) and diagnostics.errors == 0, "各组均执行到底、无脚本或引擎错误")
	OS.remove_logger(diagnostics)
	print("Batch A content: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)
