extends RefCounted
## v1.5 Wave 1B：#6 纯 Variant 公共寄存柜（Engine meta Schema v1）。
## 只允许内置纯 Variant；每次读写均深拷贝；监听器回调前校验存活并自动修剪。

const META_KEY: StringName = &"gensokyo_director_v1"
const LISTENER_GROUP: StringName = &"gensokyo_director_listeners"
const SCHEMA_VERSION: int = 1
const REQUIRED_KEYS: Array[String] = ["schema_version", "director_version", "owner_instance_id", "revision", "capabilities", "snapshot", "listeners"]


static func is_pure_variant(value: Variant) -> bool:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_STRING_NAME:
			return true
		TYPE_ARRAY:
			for item: Variant in value:
				if not is_pure_variant(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key: Variant in (value as Dictionary).keys():
				if typeof(key) != TYPE_STRING and typeof(key) != TYPE_STRING_NAME:
					return false
				if not is_pure_variant((value as Dictionary)[key]):
					return false
			return true
	return false


static func _default_capabilities() -> Dictionary:
	return { "readonly_snapshot": true, "weight_hooks": false }


static func _placeholder() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"director_version": "",
		"owner_instance_id": 0,
		"revision": 0,
		"capabilities": _default_capabilities(),
		"snapshot": {},
		"listeners": {},
	}


static func validate_schema(locker: Variant) -> Array[String]:
	var errors: Array[String] = []
	if typeof(locker) != TYPE_DICTIONARY:
		errors.append("locker:not_dictionary")
		return errors
	var data: Dictionary = locker
	for key: String in REQUIRED_KEYS:
		if not data.has(key):
			errors.append("missing:" + key)
	if errors.is_empty():
		if typeof(data["schema_version"]) != TYPE_INT or int(data["schema_version"]) != SCHEMA_VERSION:
			errors.append("schema_version:invalid")
		if typeof(data["director_version"]) != TYPE_STRING:
			errors.append("director_version:invalid")
		if typeof(data["owner_instance_id"]) != TYPE_INT:
			errors.append("owner_instance_id:invalid")
		if typeof(data["revision"]) != TYPE_INT or int(data["revision"]) < 0:
			errors.append("revision:invalid")
		if typeof(data["capabilities"]) != TYPE_DICTIONARY:
			errors.append("capabilities:invalid")
		else:
			for flag: String in ["readonly_snapshot", "weight_hooks"]:
				var caps: Dictionary = data["capabilities"]
				if not caps.has(flag) or typeof(caps[flag]) != TYPE_BOOL:
					errors.append("capabilities:" + flag)
		if typeof(data["snapshot"]) != TYPE_DICTIONARY:
			errors.append("snapshot:invalid")
		if typeof(data["listeners"]) != TYPE_DICTIONARY:
			errors.append("listeners:invalid")
		else:
			for mod_id: Variant in (data["listeners"] as Dictionary).keys():
				if typeof(mod_id) != TYPE_STRING and typeof(mod_id) != TYPE_STRING_NAME:
					errors.append("listeners:bad_key")
					continue
				var entry: Variant = (data["listeners"] as Dictionary)[mod_id]
				if typeof(entry) != TYPE_DICTIONARY:
					errors.append("listeners:bad_entry")
					continue
				var row: Dictionary = entry
				if typeof(row.get("target_id", null)) != TYPE_INT:
					errors.append("listeners:target_id")
				var method: Variant = row.get("method", null)
				if typeof(method) != TYPE_STRING_NAME and typeof(method) != TYPE_STRING:
					errors.append("listeners:method")
	if errors.is_empty() and not is_pure_variant(data):
		errors.append("locker:impure_variant")
	return errors


static func _read_locker() -> Dictionary:
	if not Engine.has_meta(META_KEY):
		return {}
	var value: Variant = Engine.get_meta(META_KEY, null)
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


static func _write_locker(locker: Dictionary) -> bool:
	if not validate_schema(locker).is_empty():
		return false
	Engine.set_meta(META_KEY, locker.duplicate(true))
	return true


static func _sanitize_listeners(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for mod_id: Variant in (raw as Dictionary).keys():
		if typeof(mod_id) != TYPE_STRING and typeof(mod_id) != TYPE_STRING_NAME:
			continue
		var entry: Variant = (raw as Dictionary)[mod_id]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = entry
		var target_id: Variant = row.get("target_id", null)
		var method: Variant = row.get("method", null)
		if typeof(target_id) != TYPE_INT:
			continue
		if typeof(method) != TYPE_STRING_NAME and typeof(method) != TYPE_STRING:
			continue
		out[mod_id] = { "target_id": int(target_id), "method": method }
	return out


static func _merge_listeners(target: Dictionary, extra: Dictionary) -> void:
	var clean := _sanitize_listeners(extra)
	for mod_id: Variant in clean.keys():
		target[mod_id] = (clean[mod_id] as Dictionary).duplicate(true)


static func publish(
	owner_instance_id: int,
	director_version: String,
	snapshot: Dictionary,
	listeners: Dictionary = {},
	revision: int = 1,
) -> Dictionary:
	var locker := _placeholder()
	locker["director_version"] = director_version
	locker["owner_instance_id"] = owner_instance_id
	locker["revision"] = revision
	locker["snapshot"] = snapshot.duplicate(true)
	var merged: Dictionary = {}
	_merge_listeners(merged, listeners)
	var existing := _read_locker()
	if not existing.is_empty() and typeof(existing.get("listeners", null)) == TYPE_DICTIONARY:
		_merge_listeners(merged, existing["listeners"])
	locker["listeners"] = merged
	var errors := validate_schema(locker)
	if not errors.is_empty():
		return { "ok": false, "errors": errors, "locker": {} }
	Engine.set_meta(META_KEY, locker.duplicate(true))
	return { "ok": true, "errors": [], "locker": locker.duplicate(true) }


static func initialize(
	owner_instance_id: int,
	director_version: String,
	snapshot: Dictionary,
	tree: SceneTree = null,
	listeners: Dictionary = {},
) -> Dictionary:
	var result := publish(owner_instance_id, director_version, snapshot, listeners, 1)
	if not bool(result.get("ok", false)):
		return result
	var notified := notify_listeners(tree)
	var broadcast := broadcast_ready(tree)
	result["notified"] = int(notified.get("notified", 0))
	result["broadcast"] = broadcast
	return result


static func read_locker() -> Dictionary:
	return _read_locker()


static func read_snapshot() -> Dictionary:
	var locker := _read_locker()
	if locker.is_empty() or typeof(locker.get("snapshot", null)) != TYPE_DICTIONARY:
		return {}
	return (locker["snapshot"] as Dictionary).duplicate(true)


static func register_listener(mod_id: String, target: Object, method: StringName) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var locker := _read_locker()
	if locker.is_empty() or not validate_schema(locker).is_empty():
		var clean_listeners := _sanitize_listeners(locker.get("listeners", {})) if not locker.is_empty() else {}
		var prev_rev: int = int(locker.get("revision", 0)) if typeof(locker.get("revision", null)) == TYPE_INT else 0
		var prev_owner: int = int(locker.get("owner_instance_id", 0)) if typeof(locker.get("owner_instance_id", null)) == TYPE_INT else 0
		var prev_ver: String = str(locker.get("director_version", "")) if typeof(locker.get("director_version", null)) == TYPE_STRING else ""
		locker = _placeholder()
		locker["owner_instance_id"] = prev_owner
		locker["director_version"] = prev_ver
		locker["revision"] = maxi(0, prev_rev)
		locker["listeners"] = clean_listeners
	var listeners: Dictionary = _sanitize_listeners(locker.get("listeners", {}))
	listeners[mod_id] = { "target_id": target.get_instance_id(), "method": method }
	locker["listeners"] = listeners
	return _write_locker(locker)


static func unregister_listener(mod_id: String) -> bool:
	var locker := _read_locker()
	if locker.is_empty():
		return false
	if not validate_schema(locker).is_empty():
		var clean_listeners := _sanitize_listeners(locker.get("listeners", {}))
		clean_listeners.erase(mod_id)
		var prev_rev: int = int(locker.get("revision", 0)) if typeof(locker.get("revision", null)) == TYPE_INT else 0
		var prev_owner: int = int(locker.get("owner_instance_id", 0)) if typeof(locker.get("owner_instance_id", null)) == TYPE_INT else 0
		var prev_ver: String = str(locker.get("director_version", "")) if typeof(locker.get("director_version", null)) == TYPE_STRING else ""
		var repaired := _placeholder()
		repaired["owner_instance_id"] = prev_owner
		repaired["director_version"] = prev_ver
		repaired["revision"] = maxi(0, prev_rev)
		repaired["listeners"] = clean_listeners
		return _write_locker(repaired)
	var listeners: Dictionary = _sanitize_listeners(locker.get("listeners", {}))
	if not listeners.has(mod_id):
		return true
	listeners.erase(mod_id)
	locker["listeners"] = listeners
	return _write_locker(locker)


static func notify_listeners(tree: SceneTree = null) -> Dictionary:
	var locker := _read_locker()
	if locker.is_empty() or typeof(locker.get("listeners", null)) != TYPE_DICTIONARY:
		return { "notified": 0, "pruned": 0, "errors": 0 }
	var listeners: Dictionary = (locker["listeners"] as Dictionary).duplicate(true)
	var snapshot := read_snapshot()
	var notified := 0
	var pruned_entries: Dictionary = {}
	for mod_id: Variant in listeners.keys():
		var entry: Variant = listeners[mod_id]
		if typeof(entry) != TYPE_DICTIONARY:
			pruned_entries[mod_id] = entry
			continue
		var row: Dictionary = entry
		var target_id: Variant = row.get("target_id", null)
		if typeof(target_id) != TYPE_INT:
			pruned_entries[mod_id] = entry
			continue
		var target: Object = instance_from_id(int(target_id))
		if target == null or not is_instance_valid(target):
			pruned_entries[mod_id] = entry
			continue
		var method: Variant = row.get("method", null)
		if method == null or not target.has_method(String(method)):
			pruned_entries[mod_id] = entry
			continue
		target.call(method, snapshot.duplicate(true))
		notified += 1
	if not pruned_entries.is_empty():
		# 回调结束后重读最新 locker，仅删仍等于旧失效条目的键，防误删回调重入同名重注册的新存活监听。
		var latest := _read_locker()
		if not latest.is_empty():
			var latest_listeners := _sanitize_listeners(latest.get("listeners", {}))
			for pk: Variant in pruned_entries.keys():
				if latest_listeners.has(pk) and latest_listeners[pk] == pruned_entries[pk]:
					latest_listeners.erase(pk)
			latest["listeners"] = latest_listeners
			_write_locker(latest)
	return { "notified": notified, "pruned": pruned_entries.size(), "errors": 0 }


static func broadcast_ready(tree: SceneTree) -> int:
	if tree == null:
		return 0
	var locker := _read_locker()
	if locker.is_empty():
		return 0
	var sent := 0
	for node: Node in tree.get_nodes_in_group(LISTENER_GROUP):
		if node.has_method("on_gensokyo_director_ready"):
			node.call("on_gensokyo_director_ready", locker.duplicate(true))
			sent += 1
	return sent


static func cleanup(owner_instance_id: int) -> bool:
	if not Engine.has_meta(META_KEY):
		return false
	var raw: Variant = Engine.get_meta(META_KEY, null)
	if typeof(raw) != TYPE_DICTIONARY or not validate_schema(raw).is_empty():
		Engine.remove_meta(META_KEY)
		return true
	var locker: Dictionary = raw
	if int(locker.get("owner_instance_id", -1)) != owner_instance_id:
		return false
	Engine.remove_meta(META_KEY)
	return true
