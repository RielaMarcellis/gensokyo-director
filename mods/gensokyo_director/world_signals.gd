extends RefCounted
## v1.5 Wave 1B：#3 六组原生存档只读适配器 + #4 双轨过期约定催办 + #7 只读探测。
## 纯读取：任何缺失/异常字段一律降级 pending，绝不写回宿主，也不读取运行期不存在的 GameState.roam_plan。

const MOON_WEAVE_KEY: String = "__moon_weave_v1__"
const NATIVE_PROMISE_PATTERN: String = "(?:明日|明天)\\s*[（(]\\s*第\\s*(\\d+)\\s*天\\s*[）)]"
const GROUP_ORDER: Array[String] = ["bunbunmaru", "village_board", "banquets", "relationships", "personal", "environment"]
const QUEST_KEYS: Array[String] = ["accepted", "hook", "id", "reward", "title"]


static func _is_pure(value: Variant) -> bool:
	var t := typeof(value)
	match t:
		TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_STRING_NAME:
			return true
		TYPE_ARRAY:
			for item: Variant in value:
				if not _is_pure(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key: Variant in (value as Dictionary).keys():
				if typeof(key) != TYPE_STRING and typeof(key) != TYPE_STRING_NAME:
					return false
				if not _is_pure((value as Dictionary)[key]):
					return false
			return true
	return false


static func _read_field(source: Variant, key: String) -> Dictionary:
	if source == null:
		return { "status": "missing" }
	if typeof(source) == TYPE_DICTIONARY:
		var table: Dictionary = source
		if not table.has(key):
			return { "status": "missing" }
		return { "status": "ok", "value": table[key] }
	if source is Object:
		var obj: Object = source
		for prop: Dictionary in obj.get_property_list():
			if String(prop.get("name", "")) == key:
				return { "status": "ok", "value": obj.get(key) }
		return { "status": "missing" }
	return { "status": "missing" }


static func _resolve(gs: Variant, sm: Variant, key: String) -> Dictionary:
	var from_gs := _read_field(gs, key)
	if String(from_gs.get("status", "")) == "ok":
		return from_gs
	return _read_field(sm, key)


static func _group(group: String, data: Dictionary, pending: Array[String]) -> Dictionary:
	return {
		"group": group,
		"status": "ok" if pending.is_empty() else "pending",
		"pending": pending.duplicate(),
		"data": data,
	}


static func _has_quest_shape(entry: Variant) -> bool:
	if typeof(entry) != TYPE_DICTIONARY:
		return false
	var row: Dictionary = entry
	for key: String in QUEST_KEYS:
		if not row.has(key):
			return false
	if typeof(row["accepted"]) != TYPE_BOOL:
		return false
	for key: String in ["hook", "id", "reward", "title"]:
		var t := typeof(row[key])
		if t != TYPE_STRING and t != TYPE_STRING_NAME:
			return false
	return true


static func _collect_named_prefix(source: Variant, prefix: String, data: Dictionary, pending: Array[String]) -> int:
	var found := 0
	if typeof(source) == TYPE_DICTIONARY:
		var table: Dictionary = source
		for key: Variant in table.keys():
			var ks := str(key)
			if not ks.begins_with(prefix):
				continue
			found += 1
			if _is_pure(table[key]):
				data[ks] = table[key]
			else:
				pending.append(ks)
	elif source is Object:
		var obj: Object = source
		for prop: Dictionary in obj.get_property_list():
			var ks := String(prop.get("name", ""))
			if not ks.begins_with(prefix):
				continue
			found += 1
			var value: Variant = obj.get(ks)
			if _is_pure(value):
				data[ks] = value
			else:
				pending.append(ks)
	return found

# ---------------------------------------------------------------- #3 六组适配器


static func collect_bunbunmaru(gs: Variant, sm: Variant) -> Dictionary:
	var data: Dictionary = {}
	var pending: Array[String] = []
	var found := 0
	found += _collect_named_prefix(gs, "bunbunmaru_", data, pending)
	found += _collect_named_prefix(sm, "bunbunmaru_", data, pending)
	if found == 0:
		pending.append("bunbunmaru_*")
	return _group("bunbunmaru", data, pending)


static func collect_village_board(gs: Variant, sm: Variant) -> Dictionary:
	var data: Dictionary = {}
	var pending: Array[String] = []
	var skipped := 0
	var quests := _resolve(gs, sm, "village_board_quests")
	if String(quests.get("status", "")) != "ok":
		pending.append("village_board_quests")
	elif typeof(quests["value"]) != TYPE_ARRAY:
		pending.append("village_board_quests")
	else:
		var valid: Array = []
		for entry: Variant in (quests["value"] as Array):
			if _has_quest_shape(entry):
				valid.append(entry)
			else:
				skipped += 1
		data["village_board_quests"] = valid
	var commissions := _resolve(gs, sm, "commissions")
	if String(commissions.get("status", "")) != "ok":
		commissions = _resolve(gs, sm, "active_commissions")
	if String(commissions.get("status", "")) != "ok":
		pending.append("commissions")
	elif typeof(commissions["value"]) != TYPE_DICTIONARY:
		pending.append("commissions")
	else:
		var valid_commissions: Dictionary = {}
		for key: Variant in (commissions["value"] as Dictionary).keys():
			var entry: Variant = (commissions["value"] as Dictionary)[key]
			if typeof(entry) == TYPE_DICTIONARY:
				valid_commissions[key] = entry
			else:
				skipped += 1
		data["commissions"] = valid_commissions
	data["skipped"] = skipped
	return _group("village_board", data, pending)


static func collect_banquets(gs: Variant, sm: Variant) -> Dictionary:
	var data: Dictionary = {}
	var pending: Array[String] = []
	var count_fields := 0
	for source: Variant in [gs, sm]:
		if typeof(source) == TYPE_DICTIONARY:
			for key: Variant in (source as Dictionary).keys():
				var ks := str(key)
				if not (ks.begins_with("next_") and ks.ends_with("_banquet_day")):
					continue
				count_fields += 1
				var value: Variant = (source as Dictionary)[key]
				if typeof(value) == TYPE_INT:
					data[ks] = value
				else:
					pending.append(ks)
		elif source is Object:
			for prop: Dictionary in (source as Object).get_property_list():
				var ks := String(prop.get("name", ""))
				if not (ks.begins_with("next_") and ks.ends_with("_banquet_day")):
					continue
				count_fields += 1
				var value: Variant = (source as Object).get(ks)
				if typeof(value) == TYPE_INT:
					data[ks] = value
				else:
					pending.append(ks)
	if count_fields == 0:
		pending.append("next_*_banquet_day")
	for key: String in ["player_banquet", "spouse_banquet_notices"]:
		var field := _resolve(gs, sm, key)
		if String(field.get("status", "")) != "ok":
			continue
		if typeof(field["value"]) == TYPE_DICTIONARY:
			data[key] = field["value"]
		else:
			pending.append(key)
	return _group("banquets", data, pending)


static func collect_relationship_containers(gs: Variant, sm: Variant) -> Dictionary:
	var data: Dictionary = {}
	var pending: Array[String] = []
	for key: String in ["stood_up_records", "jealousy", "char_gifted_keepsakes"]:
		var field := _resolve(gs, sm, key)
		if String(field.get("status", "")) != "ok":
			pending.append(key)
			continue
		if typeof(field["value"]) != TYPE_DICTIONARY:
			pending.append(key)
			continue
		data[key] = { "entries": (field["value"] as Dictionary).size() }
	return _group("relationships", data, pending)


static func collect_personal(gs: Variant, sm: Variant) -> Dictionary:
	var data: Dictionary = {}
	var pending: Array[String] = []
	for key: String in ["pocket_items", "key_items"]:
		var field := _resolve(gs, sm, key)
		if String(field.get("status", "")) != "ok":
			pending.append(key)
			continue
		if typeof(field["value"]) != TYPE_DICTIONARY:
			pending.append(key)
			continue
		var counts: Dictionary = {}
		for item_key: Variant in (field["value"] as Dictionary).keys():
			var amount: Variant = (field["value"] as Dictionary)[item_key]
			if typeof(amount) == TYPE_INT or typeof(amount) == TYPE_FLOAT:
				counts[item_key] = amount
		data[key] = counts
	for key: String in ["drunk_level", "stamina"]:
		var field := _resolve(gs, sm, key)
		if String(field.get("status", "")) != "ok":
			pending.append(key)
			continue
		var t := typeof(field["value"])
		if t == TYPE_INT or t == TYPE_FLOAT:
			data[key] = field["value"]
		else:
			pending.append(key)
	return _group("personal", data, pending)


static func _valid_roam_rows(plan: Dictionary) -> Dictionary:
	var rows_by_char: Dictionary = {}
	var skipped := 0
	for cid: Variant in plan.keys():
		var rows: Variant = plan[cid]
		if typeof(rows) != TYPE_ARRAY:
			skipped += 1
			continue
		var valid: Array = []
		for row: Variant in (rows as Array):
			if typeof(row) != TYPE_DICTIONARY:
				skipped += 1
				continue
			valid.append(row)
		rows_by_char[cid] = valid
	return { "rows": rows_by_char, "characters": rows_by_char.size(), "skipped": skipped }


static func collect_environment(gs: Variant, sm: Variant) -> Dictionary:
	var data: Dictionary = {}
	var pending: Array[String] = []
	for key: String in ["current_weather", "current_node", "current_sub_spot"]:
		var field := _resolve(gs, sm, key)
		if String(field.get("status", "")) != "ok":
			pending.append(key)
			continue
		var t := typeof(field["value"])
		if t == TYPE_STRING or t == TYPE_STRING_NAME:
			data[key] = str(field["value"])
		else:
			pending.append(key)
	var visits := _resolve(gs, sm, "node_visit_counts")
	if String(visits.get("status", "")) != "ok":
		pending.append("node_visit_counts")
	elif typeof(visits["value"]) != TYPE_DICTIONARY:
		pending.append("node_visit_counts")
	else:
		var counts: Dictionary = {}
		for node_id: Variant in (visits["value"] as Dictionary).keys():
			var amount: Variant = (visits["value"] as Dictionary)[node_id]
			if typeof(amount) == TYPE_INT or typeof(amount) == TYPE_FLOAT:
				counts[node_id] = amount
		data["node_visit_counts"] = counts
	var daily := _read_field(sm, "daily_roam_plan")
	if String(daily.get("status", "")) != "ok":
		pending.append("daily_roam_plan")
	elif typeof(daily["value"]) != TYPE_DICTIONARY:
		pending.append("daily_roam_plan")
	else:
		var checked := _valid_roam_rows(daily["value"])
		data["daily_roam_plan"] = checked["rows"]
		data["daily_roam_characters"] = checked["characters"]
		data["daily_roam_skipped"] = checked["skipped"]
	var future := _read_field(sm, "future_roam_plans")
	if String(future.get("status", "")) != "ok":
		pending.append("future_roam_plans")
	elif typeof(future["value"]) != TYPE_DICTIONARY:
		pending.append("future_roam_plans")
	else:
		var future_counts: Dictionary = {}
		for day_key: Variant in (future["value"] as Dictionary).keys():
			var bucket: Variant = (future["value"] as Dictionary)[day_key]
			if typeof(bucket) == TYPE_DICTIONARY:
				future_counts[day_key] = (bucket as Dictionary).size()
			else:
				pending.append("future_roam_plans[%s]" % str(day_key))
		data["future_roam_plans"] = future_counts
	return _group("environment", data, pending)


static func collect_all(gs: Variant = null, sm: Variant = null) -> Dictionary:
	return {
		"bunbunmaru": collect_bunbunmaru(gs, sm),
		"village_board": collect_village_board(gs, sm),
		"banquets": collect_banquets(gs, sm),
		"relationships": collect_relationship_containers(gs, sm),
		"personal": collect_personal(gs, sm),
		"environment": collect_environment(gs, sm),
	}


static func query_relationship(gs: Variant, sm: Variant, cid: String) -> Dictionary:
	var out: Dictionary = {}
	for key: String in ["stood_up_records", "jealousy", "char_gifted_keepsakes"]:
		var field := _resolve(gs, sm, key)
		if String(field.get("status", "")) != "ok" or typeof(field["value"]) != TYPE_DICTIONARY:
			out[key] = { "status": "pending", "value": null }
			continue
		var table: Dictionary = field["value"]
		if table.has(cid):
			out[key] = { "status": "ok", "value": table[cid] }
		else:
			out[key] = { "status": "absent", "value": null }
	return out

# ---------------------------------------------------------------- #4 双轨催办


static func _hook_text(entry: Variant) -> String:
	if typeof(entry) == TYPE_STRING or typeof(entry) == TYPE_STRING_NAME:
		return str(entry)
	if typeof(entry) == TYPE_DICTIONARY:
		var row: Dictionary = entry
		for key: String in ["text", "note", "hook", "content"]:
			if row.has(key) and (typeof(row[key]) == TYPE_STRING or typeof(row[key]) == TYPE_STRING_NAME):
				return str(row[key])
	return ""


static func _native_id(text: String) -> String:
	return "native:" + text.sha256_text().substr(0, 16)


static func _scan_native(gs: Variant, curr_day: int, consumed: Dictionary) -> Dictionary:
	var hits: Array = []
	var skipped := 0
	var field := _read_field(gs, "memory_hooks")
	if String(field.get("status", "")) != "ok" or typeof(field["value"]) != TYPE_ARRAY:
		return { "hits": hits, "skipped": 1, "pending": "memory_hooks" }
	var regex := RegEx.create_from_string(NATIVE_PROMISE_PATTERN)
	var seen_ids := {}
	for entry: Variant in (field["value"] as Array):
		var text := _hook_text(entry)
		if text == "":
			skipped += 1
			continue
		var found := regex.search(text)
		if found == null:
			skipped += 1
			continue
		var due_day := int(found.get_string(1))
		if curr_day <= due_day:
			continue
		var hook_id := _native_id(text)
		if consumed.has(hook_id) or seen_ids.has(hook_id):
			skipped += 1
			continue
		seen_ids[hook_id] = true
		hits.append({
			"track": "native",
			"hook_id": hook_id,
			"due_day": due_day,
			"overdue_days": curr_day - due_day,
			"text": text,
		})
	return { "hits": hits, "skipped": skipped, "pending": "" }


static func _scan_external(external_hooks: Array, curr_day: int, consumed: Dictionary) -> Dictionary:
	var hits: Array = []
	var skipped := 0
	for index: int in external_hooks.size():
		var entry: Variant = external_hooks[index]
		if typeof(entry) != TYPE_DICTIONARY:
			skipped += 1
			continue
		var row: Dictionary = entry
		var due: Variant = row.get("due_day", null)
		if typeof(due) != TYPE_INT:
			skipped += 1
			continue
		var hook_id := str(row.get("id", "external:%d" % index))
		if curr_day <= int(due):
			continue
		if consumed.has(hook_id):
			skipped += 1
			continue
		hits.append({
			"track": "external",
			"hook_id": hook_id,
			"due_day": int(due),
			"overdue_days": curr_day - int(due),
			"text": _hook_text(row),
		})
		consumed[hook_id] = { "total_mins": curr_day * 1440, "hist_len": 0, "consumed_day": curr_day, "due_day": int(due) }
	return { "hits": hits, "skipped": skipped }


static func scan_expired(
	gs: Variant,
	curr_day: int,
	external_hooks: Array = [],
	consumed_hooks: Dictionary = {},
) -> Dictionary:
	var consumed: Dictionary = consumed_hooks.duplicate(true)
	var native := _scan_native(gs, curr_day, consumed)
	var external := _scan_external(external_hooks, curr_day, consumed)
	return {
		"native": native["hits"],
		"external": external["hits"],
		"native_pending": native["pending"],
		"skipped": int(native["skipped"]) + int(external["skipped"]),
		"consumed_hooks": consumed,
	}

# ---------------------------------------------------------------- #7 缘织只读探测


static func has_moon_weave(gs: Variant) -> bool:
	var field := _read_field(gs, "first_met_day")
	if String(field.get("status", "")) != "ok" or typeof(field["value"]) != TYPE_DICTIONARY:
		return false
	return (field["value"] as Dictionary).has(MOON_WEAVE_KEY)
