extends RefCounted
## v1.5 Wave 1B：#5 受控世界写回门禁（HostWritebackGate）。
## 尽最大努力后置写回：分级开关 + 写前校验 + 按接口独立三态熔断，失败只记状态不抛异常。

const TIER_A: Array[String] = ["spawn_rumor", "set_temp_mood"]
const TIER_B: Array[String] = ["add_commission", "tick_commissions", "create_rumor", "protect_intimate_stay"]
const HARD_DISABLED: Array[String] = ["apply_story_schedule_change"]
const REMOVED: Array[String] = ["modify_npc_schedule", "create_commission"]
const OPEN_THRESHOLD: int = 2
const CLOSED: String = "CLOSED"
const OPEN: String = "OPEN"
const DISABLED: String = "DISABLED"

var config: Dictionary = {}
var circuits: Dictionary = {}


func _init(overrides: Dictionary = {}) -> void:
	config = default_config()
	for method: Variant in overrides.keys():
		var name := str(method)
		if not config.has(name):
			continue
		var patch: Variant = overrides[method]
		if typeof(patch) == TYPE_DICTIONARY and (patch as Dictionary).has("enabled"):
			if typeof((patch as Dictionary)["enabled"]) == TYPE_BOOL:
				config[name]["enabled"] = (patch as Dictionary)["enabled"]
	circuits = {}


static func default_config() -> Dictionary:
	var out: Dictionary = {}
	for method: String in TIER_A:
		out[method] = { "tier": "A", "enabled": true }
	for method: String in TIER_B:
		out[method] = { "tier": "B", "enabled": false }
	for method: String in HARD_DISABLED:
		out[method] = { "tier": "disabled", "enabled": false }
	return out


func interface_config(method: String) -> Dictionary:
	if not config.has(method):
		return {}
	return (config[method] as Dictionary).duplicate(true)


func is_enabled(method: String) -> bool:
	if not config.has(method):
		return false
	return bool((config[method] as Dictionary).get("enabled", false))


func state_of(method: String) -> String:
	if not circuits.has(method):
		return CLOSED
	return str((circuits[method] as Dictionary).get("state", CLOSED))


func failures_of(method: String) -> int:
	if not circuits.has(method):
		return 0
	return int((circuits[method] as Dictionary).get("failures", 0))


func reset_circuit(method: String) -> void:
	circuits.erase(method)


func reset_session() -> void:
	circuits.clear()


func _set_state(method: String, state: String, failures: int) -> void:
	circuits[method] = { "state": state, "failures": failures }


func _disabled(method: String) -> Dictionary:
	_set_state(method, DISABLED, failures_of(method))
	return { "ok": false, "status": "disabled", "method": method, "reason": "structural" }


func _has_property(host: Object, name: String) -> bool:
	for prop: Dictionary in host.get_property_list():
		if String(prop.get("name", "")) == name:
			return true
	return false


func attempt(
	host: Object,
	method: String,
	args: Array = [],
	container_name: String = "",
	container_type: int = TYPE_DICTIONARY,
	arg_types: Array = [],
) -> Dictionary:
	if not config.has(method):
		return { "ok": false, "status": "refused", "method": method, "reason": "not_registered" }
	if HARD_DISABLED.has(method) or not is_enabled(method):
		return { "ok": false, "status": "refused", "method": method, "reason": "disabled_by_config" }
	var state := state_of(method)
	if state == DISABLED:
		return { "ok": false, "status": "disabled", "method": method, "reason": "structural" }
	if state == OPEN:
		return { "ok": false, "status": "open", "method": method, "reason": "circuit_open" }
	if host == null or not is_instance_valid(host):
		return { "ok": false, "status": "no_host", "method": method, "reason": "host_missing" }
	if not host.has_method(method):
		return _disabled(method)
	if container_name != "":
		if not _has_property(host, container_name):
			return _disabled(method)
		if typeof(host.get(container_name)) != container_type:
			return _disabled(method)
	if not arg_types.is_empty():
		if arg_types.size() != args.size():
			return { "ok": false, "status": "refused", "method": method, "reason": "invalid_args" }
		for index: int in arg_types.size():
			if typeof(args[index]) != int(arg_types[index]):
				return { "ok": false, "status": "refused", "method": method, "reason": "invalid_args" }
	var result: Variant = host.callv(method, args)
	var failed := false
	if typeof(result) == TYPE_BOOL:
		failed = not bool(result)
	elif typeof(result) == TYPE_DICTIONARY and (result as Dictionary).has("ok"):
		failed = not bool((result as Dictionary)["ok"])
	if failed:
		var failures := failures_of(method) + 1
		var next_state := OPEN if failures >= OPEN_THRESHOLD else CLOSED
		_set_state(method, next_state, failures)
		return {
			"ok": false,
			"status": "open" if next_state == OPEN else "failed",
			"method": method,
			"failures": failures,
			"reason": "host_returned_failure",
		}
	_set_state(method, CLOSED, 0)
	return { "ok": true, "status": "ok", "method": method, "result": result }


func spawn_rumor(host: Object, rumor: Dictionary) -> Dictionary:
	if rumor.is_empty():
		return { "ok": false, "status": "refused", "method": "spawn_rumor", "reason": "empty_arg" }
	return attempt(host, "spawn_rumor", [rumor], "active_rumors", TYPE_ARRAY, [TYPE_DICTIONARY])


func set_temp_mood(host: Object, cid: String, mood: String) -> Dictionary:
	if cid.strip_edges().is_empty() or mood.strip_edges().is_empty():
		return { "ok": false, "status": "refused", "method": "set_temp_mood", "reason": "empty_arg" }
	return attempt(host, "set_temp_mood", [cid, mood], "char_temp_moods", TYPE_DICTIONARY, [TYPE_STRING, TYPE_STRING])
