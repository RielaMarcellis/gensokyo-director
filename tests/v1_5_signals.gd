extends SceneTree
## v1.5 Wave 1B 黑盒验收：E-6（#3 六组只读适配器 + #4 双轨催办 + #7 只读探测）。
## 全部场景直接调用 world_signals.gd 真实实现，禁止伪造内部状态。

const Signals = preload("res://mods/gensokyo_director/world_signals.gd")

class ErrorCounter extends Logger:
	var errors := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors += 1

class ObjectGS extends RefCounted:
	var bunbunmaru_issue_num: int = 7
	var bunbunmaru_headline: String = "测试头条"
	var current_weather: String = "sunny"
	var current_node: String = "human_village"
	var current_sub_spot: String = ""
	var node_visit_counts: Dictionary = {"human_village": 3}
	var drunk_level: int = 0
	var stamina: float = 88.0
	var pocket_items: Dictionary = {"item_sake": 2}
	var key_items: Dictionary = {}
	var stood_up_records: Dictionary = {}
	var jealousy: Dictionary = {}
	var char_gifted_keepsakes: Dictionary = {}
	var first_met_day: Dictionary = {}
	var memory_hooks: Array = []

var checks: int = 0
var failures: int = 0
var group_before: int = 0
var groups: int = 0
var scenes_pass: int = 0
var scenes_fail: int = 0
var diagnostics := ErrorCounter.new()

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func scene(ok: bool, id: String, title: String, input_text: String, actual: String) -> void:
	if ok:
		scenes_pass += 1
		print("SCENE %s PASS | %s | 输入: %s | 实测: %s" % [id, title, input_text, actual])
	else:
		scenes_fail += 1
		print("SCENE %s FAIL | %s | 输入: %s | 实测: %s" % [id, title, input_text, actual])

func group(label: String) -> void:
	var delta: int = failures - group_before
	groups += 1
	print("%s %s (checks=%d, failures=%d)" % ["PASS" if delta == 0 else "FAIL", label, checks, delta])
	group_before = failures

func _full_gs() -> Dictionary:
	return {
		"bunbunmaru_issue_num": 9,
		"bunbunmaru_headline": "号外",
		"stood_up_records": {"char_reimu_th06": {"day": 3}},
		"jealousy": {},
		"char_gifted_keepsakes": {"char_marisa_th06": {"item": "dango"}},
		"pocket_items": {"item_sake": 2, "item_dango": 1},
		"key_items": {"key_shrine": 1},
		"drunk_level": 1,
		"stamina": 96.0,
		"current_weather": "rain",
		"current_node": "hakurei_shrine",
		"current_sub_spot": "神社偏院",
		"node_visit_counts": {"hakurei_shrine": 4},
		"memory_hooks": [],
		"first_met_day": {},
	}

func _full_sm() -> Dictionary:
	return {
		"village_board_quests": [
			{"accepted": true, "hook": "hook_a", "id": "q1", "reward": "coin", "title": "寻物"},
			{"accepted": false, "hook": "hook_b", "id": "q2", "reward": "tea", "title": "送信"},
		],
		"active_commissions": {"c1": {"title": "委托一", "status": "open"}},
		"next_sdm_banquet_day": 5,
		"next_shrine_banquet_day": 8,
		"player_banquet": {},
		"daily_roam_plan": {
			"char_reimu_th06": [
				{"start": 480, "end": 720, "node": "hakurei_shrine"},
				{"concluded": false, "end": 1080, "mvc_day": 7, "node": "human_village", "reason": "memo", "start": 900, "sub_spot": "", "suzu_day": 7},
			],
		},
		"future_roam_plans": {"7": {"char_marisa_th06": [{"start": 0, "end": 1439, "node": "magic_forest"}]}},
	}

func _run_e6() -> void:
	print("=== E-6 #3 六组原生存档只读适配器 ===")
	var gs := _full_gs()
	var sm := _full_sm()
	var all := Signals.collect_all(gs, sm)
	var ok_groups := 0
	for name: String in Signals.GROUP_ORDER:
		var entry: Dictionary = all[name]
		if String(entry.get("status", "")) == "ok":
			ok_groups += 1
	check(ok_groups == 6, "E6-1a 六组完整字段全部 ok")
	check(int(all["bunbunmaru"]["data"].get("bunbunmaru_issue_num", 0)) == 9, "E6-1b 文文新闻读到真实值")
	check((all["village_board"]["data"].get("village_board_quests", []) as Array).size() == 2, "E6-1c 告示栏两条合法任务")
	check((all["village_board"]["data"].get("commissions", {}) as Dictionary).size() == 1, "E6-1d 委托回落读取 active_commissions")
	check(int(all["banquets"]["data"].get("next_shrine_banquet_day", 0)) == 8, "E6-1e 宴会倒计时")
	check(int(all["relationships"]["data"].get("char_gifted_keepsakes", {}).get("entries", 0)) == 1, "E6-1f 信物容器计数")
	check(int(all["personal"]["data"].get("drunk_level", -1)) == 1, "E6-1g 醉酒/体力")
	var env: Dictionary = all["environment"]["data"]
	check(int(env.get("daily_roam_characters", 0)) == 1, "E6-1h 当日行程 3/8 键行均接受")
	check(int(env.get("daily_roam_skipped", -1)) == 0, "E6-1i 行程行零坏项")
	check(not env.has("roam_plan"), "E6-1j 绝不读取 GameState.roam_plan")
	scene(ok_groups == 6 and int(env.get("daily_roam_characters", 0)) == 1, "E6-1", "六组完整存档全量适配",
		"gs+sm 全字段完整，daily_roam_plan 混合 3 键/8 键行",
		"ok_groups=%d daily_chars=%d skipped=%d" % [ok_groups, int(env.get("daily_roam_characters", 0)), int(env.get("daily_roam_skipped", -1))])

	print("=== E-6 缺失与损坏字段降级 ===")
	var empty := Signals.collect_all({}, {})
	var pending_groups := 0
	for name: String in Signals.GROUP_ORDER:
		if String((empty[name] as Dictionary).get("status", "")) == "pending":
			pending_groups += 1
	check(pending_groups == 6, "E6-2a 全缺失六组统一 pending")
	var corrupt_gs := {"drunk_level": "high", "stamina": null, "current_node": 12, "node_visit_counts": []}
	var corrupt := Signals.collect_all(corrupt_gs, {})
	var personal: Dictionary = corrupt["personal"]
	var env2: Dictionary = corrupt["environment"]
	check(String(personal.get("status", "")) == "pending", "E6-2b 类型异常个人组 pending")
	check((personal.get("pending", []) as Array).has("drunk_level"), "E6-2c 醉酒非整型列入 pending")
	check((personal.get("pending", []) as Array).has("stamina"), "E6-2d 体力空值列入 pending")
	check((env2.get("pending", []) as Array).has("current_node"), "E6-2e 节点非字符串列入 pending")
	check((env2.get("pending", []) as Array).has("node_visit_counts"), "E6-2f 到访表非字典列入 pending")
	scene(pending_groups == 6 and String(personal.get("status", "")) == "pending", "E6-2", "缺失/损坏一律 pending 不抛错",
		"空源码 + 四类类型损坏",
		"pending_groups=%d personal_pending=%s" % [pending_groups, str(personal.get("pending", []))])

	print("=== E-6 坏任务项逐条跳过 ===")
	var board := Signals.collect_all({}, {"village_board_quests": [
		{"accepted": true, "hook": "h", "id": "good", "reward": "r", "title": "t"},
		{"id": "bad_missing_keys"},
		"not_a_dictionary",
	], "commissions": {"ok1": {"x": 1}, "bad1": "nope"}})
	var board_data: Dictionary = board["village_board"]["data"]
	check(String(board["village_board"].get("status", "")) == "ok", "E6-3a 坏项跳过但组仍 ok")
	check((board_data.get("village_board_quests", []) as Array).size() == 1, "E6-3b 仅保留 1 条合法任务")
	check((board_data.get("commissions", {}) as Dictionary).size() == 1, "E6-3c 委托坏项剔除")
	check(int(board_data.get("skipped", 0)) == 3, "E6-3d 累计跳过 3 个坏项")
	scene((board_data.get("village_board_quests", []) as Array).size() == 1, "E6-3", "告示栏 5 键校验与坏项跳过",
		"1 合法 + 1 缺键 + 1 非字典 + 1 坏委托", "valid=%d skipped=%d" % [(board_data.get("village_board_quests", []) as Array).size(), int(board_data.get("skipped", 0))])

	print("=== E-6 宴会字段类型校验 ===")
	var banquet := Signals.collect_all({"next_sdm_banquet_day": "5", "player_banquet": {}}, {})
	var bdata: Dictionary = banquet["banquets"]
	check(String(bdata.get("status", "")) == "pending", "E6-4a 宴会日非整型 pending")
	check((bdata.get("pending", []) as Array).has("next_sdm_banquet_day"), "E6-4b 非整型宴会日列入 pending")
	scene(String(bdata.get("status", "")) == "pending", "E6-4", "宴会倒计时非整型降级",
		"next_sdm_banquet_day=\"5\"", "pending=%s" % str(bdata.get("pending", [])))

	print("=== E-6 过期约定双轨扫描 ===")
	var hooks_gs := {"memory_hooks": [
		"明日(第6天)把伞还给灵梦",
		"明天（第 8 天）参加宴会",
		"第3天已经处理过的旧约定",
		"第5日旧记录",
		"明日（第7天）当天到期",
		{"text": "明天(第 2 天)去取药", "hook_id": "dict_hook"},
	]}
	var scan := Signals.scan_expired(hooks_gs, 7, [], {})
	var native_hits: Array = scan["native"]
	check(native_hits.size() == 2, "E6-5a 仅两条合法且超期原生约定命中")
	var overdue_days: Array[int] = []
	for hit: Dictionary in native_hits:
		overdue_days.append(int(hit.get("overdue_days", -1)))
	overdue_days.sort()
	check(overdue_days == [1, 5], "E6-5b 超期天数 1 与 5")
	scene(native_hits.size() == 2, "E6-5", "原生轨严格匹配明日/明天(第N天)",
		"明日第6天/明天第8天/裸第3天/第5日/明日第7天/字典第2天", "hits=%d overdue=%s" % [native_hits.size(), str(overdue_days)])

	print("=== E-6 伴生增强轨 due_day 与销账 ===")
	var external: Array = [
		{"id": "ext_a", "due_day": 5, "text": "外部约定甲"},
		{"id": "ext_b", "due_day": 7, "text": "当日到期"},
		{"id": "ext_bad", "due_day": "6", "text": "坏类型"},
		"junk",
	]
	var first := Signals.scan_expired({}, 7, external, {})
	var ext_hits: Array = first["external"]
	check(ext_hits.size() == 1, "E6-6a 仅 ext_a 超期命中")
	check(String((ext_hits[0] as Dictionary).get("hook_id", "")) == "ext_a", "E6-6b 命中条目标识正确")
	var consumed: Dictionary = first["consumed_hooks"]
	check(consumed.has("ext_a"), "E6-6c 命中后写入 consumed_hooks")
	var second := Signals.scan_expired({}, 7, external, consumed)
	check((second["external"] as Array).is_empty(), "E6-6d 已销账不重复催办")
	check(int(second.get("skipped", 0)) >= 3, "E6-6e 坏类型/非字典/已销账均跳过")
	var third := Signals.scan_expired({}, 8, external, consumed)
	check((third["external"] as Array).size() == 1 and String(((third["external"] as Array)[0] as Dictionary).get("hook_id", "")) == "ext_b", "E6-6f 次日到期条目正常新触发")
	scene((second["external"] as Array).is_empty() and consumed.has("ext_a"), "E6-6", "外部 due_day 超期与 consumed_hooks 销账",
		"due 5/7/坏类型/非字典，curr_day=7 重扫 7 后次日 8", "first=%d second=%d third=%d consumed=%s" % [ext_hits.size(), (second["external"] as Array).size(), (third["external"] as Array).size(), str(consumed.keys())])

	print("=== E-6 #7 缘织只读探测 ===")
	check(not Signals.has_moon_weave({"first_met_day": {}}), "E6-7a 无键返回 false")
	check(Signals.has_moon_weave({"first_met_day": {"__moon_weave_v1__": 1}}), "E6-7b 有键返回 true")
	check(not Signals.has_moon_weave({"first_met_day": "bad"}), "E6-7c 非字典返回 false")
	check(not Signals.has_moon_weave(null), "E6-7d 空宿主返回 false")
	scene(Signals.has_moon_weave({"first_met_day": {"__moon_weave_v1__": 0}}), "E6-7", "缘织键只读存在性探测",
		"未命中/命中/类型异常", "true_only_on_key=yes")

	print("=== E-6 对象型宿主只读兼容 ===")
	var obj := ObjectGS.new()
	var from_obj := Signals.collect_all(obj, {"daily_roam_plan": {}, "future_roam_plans": {}})
	check(String((from_obj["bunbunmaru"] as Dictionary).get("status", "")) == "ok", "E6-8a Object 宿主文文新闻可读")
	check(float((from_obj["personal"]["data"] as Dictionary).get("stamina", 0.0)) == 88.0, "E6-8b Object 宿主体力可读")
	check(String((from_obj["environment"] as Dictionary).get("status", "")) == "ok", "E6-8c Object 宿主环境组 ok")
	scene(String((from_obj["environment"] as Dictionary).get("status", "")) == "ok", "E6-8", "对象型宿主属性表只读",
		"RefCounted 显式字段对象", "groups_ok=%s" % str([(from_obj["bunbunmaru"] as Dictionary).get("status"), (from_obj["environment"] as Dictionary).get("status")]))

func run() -> void:
	OS.add_logger(diagnostics)
	_run_e6()
	group("E-6 #3 六组适配器与 #4 双轨催办")
	check(diagnostics.errors == 0, "运行期零引擎/脚本错误")
	OS.remove_logger(diagnostics)
	print("v1.5 E-6: %d groups, %d checks, %d failures, scenes %d pass / %d fail" % [groups, checks, failures, scenes_pass, scenes_fail])
	quit(0 if failures == 0 else 1)
