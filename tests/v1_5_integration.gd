extends SceneTree
## v1.5 Wave 1B 黑盒验收：I-1 公共寄存柜纯 Variant 与退出清理、I-2 双向握手与死对象修剪、I-3 写回门禁分级与三态熔断。
## 直接调用 public_locker.gd / writeback_gate.gd 真实实现。

const Locker = preload("res://mods/gensokyo_director/public_locker.gd")
const Gate = preload("res://mods/gensokyo_director/writeback_gate.gd")

class ErrorCounter extends Logger:
	var errors := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors += 1

class Listener extends RefCounted:
	var hits: int = 0
	var last: Dictionary = {}
	func on_snapshot(payload: Dictionary) -> void:
		hits += 1
		last = payload

class ReadyNode extends Node:
	var ready_hits: int = 0
	func on_gensokyo_director_ready(_locker: Dictionary) -> void:
		ready_hits += 1

class MockHost extends RefCounted:
	var active_rumors: Array = []
	var char_temp_moods: Dictionary = {}
	var calls: Array[String] = []
	var fail_count_remaining: int = 0
	func spawn_rumor(rumor: Dictionary) -> bool:
		calls.append("spawn_rumor")
		if fail_count_remaining > 0:
			fail_count_remaining -= 1
			return false
		active_rumors.append(rumor)
		return true
	func set_temp_mood(cid: String, mood: String) -> bool:
		calls.append("set_temp_mood")
		char_temp_moods[cid] = mood
		return true
	func add_commission(_payload: Dictionary) -> bool:
		calls.append("add_commission")
		return true

class BareHost extends RefCounted:
	var marker: int = 1

class WrongContainerHost extends RefCounted:
	var active_rumors: Dictionary = {}
	var calls: int = 0
	func spawn_rumor(_rumor: Dictionary) -> bool:
		calls += 1
		return true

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

func _impure_count(value: Variant) -> int:
	var count := 0
	match typeof(value):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL:
			return 1
		TYPE_ARRAY:
			for item: Variant in value:
				count += _impure_count(item)
		TYPE_DICTIONARY:
			for key: Variant in (value as Dictionary).keys():
				count += _impure_count(key)
				count += _impure_count((value as Dictionary)[key])
	return count

func _clear_meta() -> void:
	if Engine.has_meta(Locker.META_KEY):
		Engine.remove_meta(Locker.META_KEY)

func _run_i1() -> void:
	print("=== I-1 公共寄存柜纯 Variant 与退出清理 ===")
	_clear_meta()
	var owner_id := 424242
	var snapshot := {
		"visitors": [{"cid": "char_reimu_th06", "node": "hakurei_shrine"}],
		"current_node": "hakurei_shrine",
		"nested": {"flags": [1, 2.5, true, "s"], "label": &"tick"},
	}
	var init := Locker.initialize(owner_id, "1.5", snapshot)
	check(bool(init.get("ok", false)), "I1-1a 初始化发布成功")
	check(Engine.has_meta(Locker.META_KEY), "I1-1b Engine meta 已写入")
	var raw: Variant = Engine.get_meta(Locker.META_KEY, null)
	var impure := _impure_count(raw)
	check(impure == 0, "I1-1c 递归零 Object/Callable/Signal")
	check(Locker.validate_schema(raw).is_empty(), "I1-1d Schema v1 校验通过")
	check(int((raw as Dictionary).get("owner_instance_id", 0)) == owner_id, "I1-1e owner_instance_id 正确")
	check(bool((raw as Dictionary).get("capabilities", {}).get("weight_hooks", true)) == false, "I1-1f weight_hooks 锁定 false")
	var external := Locker.read_snapshot()
	(external["visitors"] as Array)[0]["node"] = "tampered"
	(external["nested"]["flags"] as Array).append(9)
	external["current_node"] = "tampered"
	var internal := Locker.read_snapshot()
	check(String((internal["visitors"] as Array)[0]["node"]) == "hakurei_shrine", "I1-2a 外部篡改不影响内部访客")
	check((internal["nested"]["flags"] as Array).size() == 4, "I1-2b 外部篡改不影响内部嵌套数组")
	check(String(internal.get("current_node", "")) == "hakurei_shrine", "I1-2c 外部篡改不影响内部节点")
	var wrong_owner := Locker.cleanup(owner_id + 1)
	check(not wrong_owner, "I1-3a 非属主清理被拒绝")
	check(Engine.has_meta(Locker.META_KEY), "I1-3b 非属主清理后 meta 保留")
	var removed := Locker.cleanup(owner_id)
	check(removed, "I1-3c 属主清理成功")
	check(not Engine.has_meta(Locker.META_KEY), "I1-3d 清理后 Engine.has_meta == false")
	scene(impure == 0 and removed and not Engine.has_meta(Locker.META_KEY), "I-1", "纯 Variant 快照与退出清理",
		"owner=424242，深拷贝快照，属主/非属主清理", "impure=%d wrong_owner=%s removed=%s has_meta=%s" % [impure, str(wrong_owner), str(removed), str(Engine.has_meta(Locker.META_KEY))])

func _run_i2() -> void:
	print("=== I-2 双向握手与死对象修剪 ===")
	_clear_meta()
	var early := Listener.new()
	check(Locker.register_listener("mod_early", early, &"on_snapshot"), "I2-1a 先注册监听成功")
	check(Engine.has_meta(Locker.META_KEY), "I2-1b 预注册建立占位寄存柜")
	var init := Locker.initialize(500, "1.5", {"phase": "early"}, self)
	check(bool(init.get("ok", false)), "I2-1c 后挂导演初始化成功")
	check(early.hits == 1, "I2-1d 先注册监听收到通知")
	check(int(init.get("notified", 0)) == 1, "I2-1e 初始化合并保留预注册监听")
	check(String(early.last.get("phase", "")) == "early", "I2-1f 通知载荷为快照深拷贝")

	var late := Listener.new()
	check(Locker.register_listener("mod_late", late, &"on_snapshot"), "I2-2a 后注册监听成功")
	var notify := Locker.notify_listeners()
	check(late.hits == 1, "I2-2b 先挂导演再注册监听收到通知")
	check(int(notify.get("notified", 0)) == 2, "I2-2c 两个存活监听均收到通知")
	check(int(notify.get("errors", -1)) == 0, "I2-2d 通知零报错")

	var dead := Listener.new()
	check(Locker.register_listener("mod_dead", dead, &"on_snapshot"), "I2-3a 注册临时监听")
	dead = null
	var pruned := Locker.notify_listeners()
	check(int(pruned.get("pruned", 0)) >= 1, "I2-3b 死对象自动修剪")
	check(int(pruned.get("notified", 0)) == 2, "I2-3c 存活监听不受影响")
	var after_prune := Locker.read_locker()
	check(not (after_prune.get("listeners", {}) as Dictionary).has("mod_dead"), "I2-3d 失效条目已从 meta 移除")

	var bare := Node.new()
	check(Locker.register_listener("mod_nomethod", bare, &"missing_method"), "I2-4a 注册缺方法监听")
	var pruned2 := Locker.notify_listeners()
	check(int(pruned2.get("pruned", 0)) >= 1, "I2-4b 缺方法监听被修剪")
	check(int(pruned2.get("errors", -1)) == 0, "I2-4c 缺方法场景零报错")
	bare.free()

	var ready := ReadyNode.new()
	root.add_child(ready)
	ready.add_to_group(Locker.LISTENER_GROUP)
	Locker.cleanup(500)
	var init2 := Locker.initialize(501, "1.5", {"phase": "group"}, self)
	check(int(init2.get("broadcast", 0)) == 1, "I2-5a 节点组就绪通知发出")
	check(ready.ready_hits == 1, "I2-5b 节点组监听收到就绪通知")
	root.remove_child(ready)
	ready.free()

	Locker.cleanup(501)
	var empty_init := Locker.initialize(502, "1.5", {})
	check(bool(empty_init.get("ok", false)), "I2-6a 无监听初始化成功")
	var empty_notify := Locker.notify_listeners()
	check(int(empty_notify.get("notified", 0)) == 0 and int(empty_notify.get("errors", -1)) == 0, "I2-6b 无任何监听时 0 报错")
	var empty_broadcast := Locker.broadcast_ready(self)
	check(empty_broadcast == 0, "I2-6c 无节点组监听时 0 报错")
	Locker.cleanup(502)
	scene(early.hits >= 1 and late.hits >= 1 and int(pruned2.get("errors", -1)) == 0, "I-2", "双向握手与死对象修剪",
		"先注册/后注册/释放对象/缺方法/节点组/无监听", "early=%d late=%d pruned=%d errors=%d broadcast=%d" % [early.hits, late.hits, int(pruned2.get("pruned", 0)), int(pruned2.get("errors", -1)), int(init2.get("broadcast", 0))])

func _run_i3() -> void:
	print("=== I-3 写回门禁分级与三态熔断 ===")
	var cfg := Gate.default_config()
	check(cfg.size() == 7, "I3-1a 配置矩阵共 7 项")
	check(bool(cfg["spawn_rumor"]["enabled"]) and bool(cfg["set_temp_mood"]["enabled"]), "I3-1b Tier A 默认开启")
	var tier_b_off := 0
	for name: String in Gate.TIER_B:
		if cfg.has(name) and not bool(cfg[name]["enabled"]):
			tier_b_off += 1
	check(tier_b_off == 4, "I3-1c Tier B 四项默认关闭")
	check(cfg.has("apply_story_schedule_change") and not bool(cfg["apply_story_schedule_change"]["enabled"]), "I3-1d 剧情日程硬禁用")
	check(not cfg.has("modify_npc_schedule") and not cfg.has("create_commission"), "I3-1e 不存在接口彻底移除")

	var gate := Gate.new()
	var host := MockHost.new()
	var rumor := {"text": "神社传出新传闻", "node": "hakurei_shrine"}
	var spawn := gate.spawn_rumor(host, rumor)
	check(bool(spawn.get("ok", false)), "I3-2a spawn_rumor 正常生效")
	check(host.active_rumors.size() == 1, "I3-2b 传闻写入 active_rumors")
	var mood := gate.set_temp_mood(host, "char_reimu_th06", "happy")
	check(bool(mood.get("ok", false)), "I3-2c set_temp_mood 正常生效")
	check(String(host.char_temp_moods.get("char_reimu_th06", "")) == "happy", "I3-2d 临时心情写入 char_temp_moods")

	var tier_b := gate.attempt(host, "add_commission", [{"title": "x"}])
	check(String(tier_b.get("status", "")) == "refused", "I3-3a Tier B 默认拒绝执行")
	check(not host.calls.has("add_commission"), "I3-3b Tier B 宿主方法零调用")
	var hard := gate.attempt(host, "apply_story_schedule_change", [{}])
	check(String(hard.get("status", "")) == "refused", "I3-3c 剧情日程硬禁用")
	var removed_a := gate.attempt(host, "modify_npc_schedule", [])
	var removed_b := gate.attempt(host, "create_commission", [])
	check(String(removed_a.get("status", "")) == "refused" and String(removed_a.get("reason", "")) == "not_registered", "I3-3d modify_npc_schedule 未注册")
	check(String(removed_b.get("status", "")) == "refused" and String(removed_b.get("reason", "")) == "not_registered", "I3-3e create_commission 未注册")

	var fail_gate := Gate.new()
	var fail_host := MockHost.new()
	fail_host.active_rumors.append({"text": "已提交旧事件"})
	fail_host.fail_count_remaining = 2
	var before_size := fail_host.active_rumors.size()
	var fail1 := fail_gate.spawn_rumor(fail_host, {"text": "失败一"})
	var fail2 := fail_gate.spawn_rumor(fail_host, {"text": "失败二"})
	check(String(fail1.get("status", "")) == "failed", "I3-4a 首次失败保持 CLOSED")
	check(String(fail2.get("status", "")) == "open", "I3-4b 连续第二次失败切 OPEN")
	check(fail_gate.state_of("spawn_rumor") == Gate.OPEN, "I3-4c 熔断状态为 OPEN")
	var calls_after_open := fail_host.calls.size()
	var fail3 := fail_gate.spawn_rumor(fail_host, {"text": "失败三"})
	check(String(fail3.get("status", "")) == "open", "I3-4d OPEN 后静默跳过")
	check(fail_host.calls.size() == calls_after_open, "I3-4e OPEN 后不再调用宿主")
	check(fail_host.active_rumors.size() == before_size, "I3-4f 已提交事件未回滚")

	var missing_gate := Gate.new()
	var bare := BareHost.new()
	var missing := missing_gate.attempt(bare, "spawn_rumor", [{}])
	check(String(missing.get("status", "")) == "disabled", "I3-5a 方法缺失直接 DISABLED")
	check(missing_gate.state_of("spawn_rumor") == Gate.DISABLED, "I3-5b 结构熔断状态 DISABLED")
	var missing_again := missing_gate.attempt(bare, "spawn_rumor", [{}])
	check(String(missing_again.get("status", "")) == "disabled", "I3-5c DISABLED 本会话不再重试")

	var container_gate := Gate.new()
	var wrong_container := WrongContainerHost.new()
	var container := container_gate.spawn_rumor(wrong_container, {"text": "x"})
	check(String(container.get("status", "")) == "disabled", "I3-6a 容器类型不匹配 DISABLED")
	check(wrong_container.calls == 0, "I3-6b 容器不匹配零调用")
	var arg_gate := Gate.new()
	var arg_host := MockHost.new()
	var bad_arg := arg_gate.attempt(arg_host, "spawn_rumor", ["not_dictionary"], "active_rumors", TYPE_ARRAY, [TYPE_DICTIONARY])
	check(String(bad_arg.get("status", "")) == "refused" and String(bad_arg.get("reason", "")) == "invalid_args" and arg_gate.state_of("spawn_rumor") == Gate.CLOSED, "I3-6c 单次传参类型不匹配拒绝且不永久 DISABLED")
	check(arg_host.active_rumors.is_empty(), "I3-6d 入参不匹配零写入")
	var empty_rumor := arg_gate.spawn_rumor(arg_host, {})
	var empty_mood := arg_gate.set_temp_mood(arg_host, "", "happy")
	check(String(empty_rumor.get("reason", "")) == "empty_arg" and String(empty_mood.get("reason", "")) == "empty_arg", "I3-6e 空入参被门禁拒绝不穿透宿主")
	# 盲审回归：损坏 meta 下 register_listener / unregister_listener 自愈重建。
	Engine.set_meta(Locker.META_KEY, {"corrupt": "yes"})
	var heal_node := Node.new()
	check(Locker.register_listener("mod_heal", heal_node, &"on_snapshot") and Locker.validate_schema(Locker.read_locker()).is_empty(), "I1-heal 损坏 meta 下 register_listener 自愈")
	check(Locker.unregister_listener("mod_heal"), "I1-heal unregister_listener 正常清理")
	heal_node.free()
	Engine.remove_meta(Locker.META_KEY)
	# 盲审回归 P2-4：回调重入同名重注册新对象时不得被末尾清理误删。
	Locker.initialize(600, "1.5", {"v": 1})
	var dead_re := Node.new()
	var fresh_re := Node.new()
	var re_script := GDScript.new()
	re_script.source_code = "extends Node\nvar replacement: Node\nvar locker_ref\nfunc on_snap(_s):\n\tlocker_ref.register_listener(\"mod_stale\", replacement, &\"on_snap\")\n"
	re_script.reload()
	var caller_re: Node = re_script.new()
	caller_re.replacement = fresh_re
	caller_re.locker_ref = Locker
	Locker.register_listener("mod_caller", caller_re, &"on_snap")
	Locker.register_listener("mod_stale", dead_re, &"missing_fn")
	Locker.notify_listeners()
	var post_re: Dictionary = Locker.read_locker().get("listeners", {})
	check(post_re.has("mod_stale") and int((post_re["mod_stale"] as Dictionary).get("target_id", -1)) == fresh_re.get_instance_id(),
		"I2-reentry 回调重入同名重注册新存活对象不被误删")
	dead_re.free()
	fresh_re.free()
	caller_re.free()
	Locker.cleanup(600)

	var null_gate := Gate.new()
	var no_host := null_gate.attempt(null, "spawn_rumor", [{}])
	check(String(no_host.get("status", "")) == "no_host" and int(no_host.get("errors", 0)) == 0, "I3-7a 空宿主短路不抛错")
	var bad = null_gate.attempt(arg_host, "spawn_rumor", [{}])
	check(String(bad.get("status", "")) == "ok", "I3-7b 无类型约束时合法入参正常放行")

	scene(fail_gate.state_of("spawn_rumor") == Gate.OPEN and missing_gate.state_of("spawn_rumor") == Gate.DISABLED and fail_host.active_rumors.size() == before_size, "I-3", "分级开关与三态熔断",
		"TierA 放行 / TierB 拒绝 / 连续失败 2 次 OPEN / 缺方法 DISABLED", "tierB=%s hard=%s fail2=%s calls=%d open_after=%s disabled=%s kept_events=%d" % [String(tier_b.get("status", "")), String(hard.get("status", "")), String(fail2.get("status", "")), calls_after_open, String(fail3.get("status", "")), String(missing.get("status", "")), fail_host.active_rumors.size()])

func run() -> void:
	OS.add_logger(diagnostics)
	_run_i1()
	group("I-1 公共寄存柜纯 Variant 与退出清理")
	_run_i2()
	group("I-2 双向握手与死对象修剪")
	_run_i3()
	group("I-3 写回门禁分级与三态熔断")
	check(diagnostics.errors == 0, "运行期零引擎/脚本错误")
	OS.remove_logger(diagnostics)
	print("v1.5 I-1~I-3: %d groups, %d checks, %d failures, scenes %d pass / %d fail" % [groups, checks, failures, scenes_pass, scenes_fail])
	quit(0 if failures == 0 else 1)
