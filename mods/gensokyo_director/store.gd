extends RefCounted

const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const Types = preload("res://mods/gensokyo_director/director_types.gd")
const Persist = preload("res://mods/gensokyo_director/director_persist.gd")
const Rhythm = preload("res://mods/gensokyo_director/director_rhythm.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Schema = preload("res://mods/gensokyo_director/director_schema.gd")
## Level 3 轻量差量覆写文件名（缺文件静默跳过）。
const OVERRIDES_FILE := "gensokyo_director_overrides.json"

## L2 账本状态容器：显式组合 L0 persist/rhythm/defaults + L1 content，不再跨脚本继承。
var _persist: Persist = Persist.new("user://mods", Defaults.LOGFILE, Defaults.LOG_LIMIT)

var directory: String:
	get:
		return _persist.directory
	set(value):
		_persist.directory = value

var defaults_dir: String = Defaults.DEFAULTS_DIR
var builtin_packs_dir: String = Content.BUILTIN_PACKS_DIR
var worlds: Dictionary = {}
var loaded: bool = false
var dirty: bool = false
var _config_text: String = ""
var _config_doc: Dictionary = {}
var options: Dictionary = {}
var _packs: Dictionary = {}
## 当前卡池 id→card_def 缓存：供 `_rebuild` 按当前卡面纯函数重算卡片冷却（卡面即真源）。
var _card_defs: Dictionary = {}
## overrides.json 解析缓存（文本不变复用），供 content 与节点消费共用。
var _ov_cache_text: String = ""
var _ov_cache: Dictionary = {}
## 旧整表影子文件一次性迁移只做一次（正式运行目录 user://mods）。
var _shadows_checked: bool = false


## Schema v2 滑窗上限参数（数值真源收口 Defaults，经参数注入纯函数库）。
func _schema_opts() -> Dictionary:
	return { "max_records_keep": Defaults.MAX_RECORDS_KEEP, "max_miss_events_keep": Defaults.MAX_MISS_EVENTS_KEEP }


## v1.6 Phase 2 §2.2：3 级确定性内容加载（L1 底本 + L2 外挂包 + L3 overrides），彻底废除首次复制释放。
## 严格 L1<L2<L3 顺序：先合并 L1 内置 + L2 外挂得到完整卡池，最后统一应用 L3 覆写，外置卡包绝不反压 L3。
func content(name: String) -> Dictionary:
	_maybe_migrate_shadows()
	var is_events := name == Content.EVENTS
	var is_chars := name == Content.CHARACTERS
	var packs_dir := _persist.file_path(Content.PACKS_DIR.get_file())
	var packs := _persist.pack_texts(packs_dir) if is_events else {}
	var exists := FileAccess.file_exists(_persist.file_path(name))
	var text := _persist.read_text(name) if exists else ""
	var overrides_text := _persist.read_text(OVERRIDES_FILE)
	var sig := { "exists": exists, "text": text, "packs": packs, "ov": overrides_text, "dd": defaults_dir }
	if _packs.has(name) and _packs[name].sig == sig:
		return _packs[name].parsed
	var doc: Variant = _persist.decode(text) if exists else null
	if doc == null and (is_events or is_chars):
		# Level 1（只读官方底本）：从 .pck 内 defaults/*.json 读取，绝不复制写回 user://。
		var default_path: String = defaults_dir.path_join(name)
		if FileAccess.file_exists(default_path):
			var default_file: FileAccess = FileAccess.open(default_path, FileAccess.READ)
			var src_text: String = default_file.get_as_text() if default_file != null else ""
			if not src_text.is_empty():
				doc = _persist.decode(src_text)
	var overrides := _load_overrides(overrides_text)
	var parsed: Dictionary = _assemble_content(is_events, doc, packs_dir, overrides)
	if parsed.is_empty() or parsed.has("error"):
		doc = Content.sample_events() if is_events else Content.sample_characters()
		parsed = _assemble_content(is_events, doc, packs_dir, overrides)
		_persist.log_line("%s_fallback %s" % ["events" if is_events else "characters", "invalid" if exists else "missing"])
	for row: Dictionary in parsed.get("rejected", []):
		var rid := str(row.get("id", ""))
		_persist.log_line("events_card_reject pack=%d index=%d card=%s reason=%s" % [row.get("pack", 0), row.index, rid if not rid.is_empty() else "-", row.reason])
	if is_events:
		_cache_card_defs(parsed)
		if loaded:
			# 卡面冷却变更后，已加载世界须按新卡面重算（_rebuild 纯内存，不置 dirty）。
			for w: Variant in worlds.values():
				if w is Dictionary:
					_rebuild(w, options, _card_defs)
	_packs[name] = { "sig": sig, "parsed": parsed }
	return parsed


## 按 L1→L2→L3 顺序组装：先 load_event_packs 得完整卡池或先解析 characters，最后统一应用 L3 events/disabled_*。
func _assemble_content(is_events: bool, doc: Variant, packs_dir: String, overrides: Dictionary) -> Dictionary:
	if is_events:
		var merged: Dictionary = Content.load_event_packs(
			doc,
			packs_dir,
			builtin_packs_dir,
			Callable(_persist, "log_line"),
		)
		if merged.has("cards"):
			var ev_ov := {}
			if overrides.get("events") != null:
				ev_ov["events"] = overrides.get("events")
			if overrides.get("disabled_cards") != null:
				ev_ov["disabled_cards"] = overrides.get("disabled_cards")
			if not ev_ov.is_empty():
				var resolved_l1: Dictionary = Content.load_event_packs(doc, "", builtin_packs_dir)
				var base_doc: Variant = resolved_l1 if resolved_l1.has("cards") else doc
				merged = Content.apply_overrides(merged, ev_ov, base_doc, Callable(_persist, "log_line"))
		return merged
	var ch_ov := {}
	if overrides.get("characters") != null:
		ch_ov["characters"] = overrides.get("characters")
	if overrides.get("disabled_characters") != null:
		ch_ov["disabled_characters"] = overrides.get("disabled_characters")
	var d: Variant = Content.apply_overrides(
		doc,
		ch_ov,
		doc,
		Callable(_persist, "log_line"),
	) if not ch_ov.is_empty() else doc
	return Content.characters(d)


## 缓存当前卡池 id→card_def，供 _rebuild 按当前卡面纯函数重算卡片冷却（SSOT：卡面即真源）。
func _cache_card_defs(parsed: Dictionary) -> void:
	_card_defs.clear()
	for c: Variant in parsed.get("cards", []):
		if c is Dictionary and str((c as Dictionary).get("id", "")) != "":
			_card_defs[str((c as Dictionary).id)] = c


## overrides.json 解析缓存（文本不变复用），供 content 与节点消费共用。
func _overrides_cached() -> Dictionary:
	var text := _persist.read_text(OVERRIDES_FILE)
	if text == _ov_cache_text:
		return _ov_cache
	_ov_cache_text = text
	_ov_cache = _load_overrides(text)
	return _ov_cache


## L3 overrides.json 的 nodes 字段级合并（显式 null 保留底本默认），供 L4 `_nodes_cfg()`→`World.build_catalog()` 生产链路消费。
func resolved_nodes() -> Dictionary:
	var base: Variant = options.get("nodes")
	var nodes: Dictionary = ((base if base is Dictionary else Defaults.OPTION_DEFAULTS.nodes) as Dictionary).duplicate(true)
	var patch: Variant = _overrides_cached().get("nodes")
	return Content.apply_node_overrides(nodes, { "nodes": patch }, nodes, Callable(_persist, "log_line"))


## 合并 options 黑名单 disabled_nodes 与 L3 overrides.json 的 disabled_nodes（去重），供 build_catalog 整点禁用标记。
func resolved_disabled_nodes() -> Array:
	var out: Array = []
	var base: Variant = options.get("disabled_nodes")
	if base is Array:
		for x: Variant in base:
			if x is String and not x in out:
				out.append(x)
	var extra: Variant = _overrides_cached().get("disabled_nodes")
	if extra is Array:
		for x: Variant in extra:
			if x is String and not x in out:
				out.append(x)
	return out


## Level 3 overrides.json 解析（逐键 fail_open：坏 JSON 整档跳过；单键类型非法仅跳过该键并记日志）。
func _load_overrides(text: String) -> Dictionary:
	if text.strip_edges().is_empty():
		return {}
	var doc: Variant = _persist.decode(text)
	if not doc is Dictionary:
		_persist.log_line("overrides_bad_json")
		return {}
	var doc_d: Dictionary = doc
	var clean := {}
	for key: String in ["characters", "nodes", "events"]:
		var v: Variant = doc_d.get(key)
		if v == null:
			continue
		if v is Dictionary:
			clean[key] = v
		else:
			_persist.log_line("overrides_skip key=" + key)
	for key: String in ["disabled_cards", "disabled_characters", "disabled_nodes"]:
		var v: Variant = doc_d.get(key)
		if v == null:
			continue
		if v is Array:
			clean[key] = v
		else:
			_persist.log_line("overrides_skip key=" + key)
	return clean


## 仅正式运行目录 user://mods 做一次性旧整表影子迁移；测试隔离目录保留注入内容可读。
func _maybe_migrate_shadows() -> void:
	if _shadows_checked:
		return
	_shadows_checked = true
	if directory != "user://mods":
		return
	migrate_legacy_shadows()


## 旧整表影子文件原子改名为 .bak-pre-v16（已存在则追加 _YYYYMMDD_HHMMSS，绝不删除），切回 .pck 底本。
func migrate_legacy_shadows() -> void:
	for fname: String in [Content.EVENTS, Content.CHARACTERS]:
		if not _persist.exists(fname):
			continue
		var bak_name: String = fname + ".bak-pre-v16"
		if _persist.exists(bak_name):
			var ts := Time.get_datetime_dict_from_system()
			bak_name = "%s.bak-pre-v16_%04d%02d%02d_%02d%02d%02d" % [
				fname,
				int(ts.year),
				int(ts.month),
				int(ts.day),
				int(ts.hour),
				int(ts.minute),
				int(ts.second),
			]
		if _persist.rename(fname, bak_name):
			_persist.log_line("migrated_legacy_shadow file=%s backup=%s hint=use_overrides_json" % [fname, bak_name])


func read_options(schema: Array[Dictionary], create: bool) -> Dictionary:
	var exists: bool = FileAccess.file_exists(_persist.file_path(Defaults.CONFIG))
	var text: String = _persist.read_text(Defaults.CONFIG) if exists else ""
	if not options.is_empty() and text == _config_text and (not create or not _config_doc.is_empty()):
		return options
	var doc: Variant = _persist.decode(text) if exists else null
	var valid := _valid_options_doc(doc)
	_config_doc = doc if valid else {}
	options = _options_from_doc(_config_doc, schema, _persist)
	_config_text = text
	if create and not valid:
		if exists:
			_persist.log_line("config_rebuilt")
		save_options()
	return options


func peek_options(schema: Array[Dictionary]) -> Dictionary:
	var doc: Variant = _persist.decode(_persist.read_text(Defaults.CONFIG))
	return _options_from_doc(doc if _valid_options_doc(doc) else {}, schema)


static func _valid_options_doc(doc: Variant) -> bool:
	return doc is Dictionary and (doc as Dictionary).get("options", {}) is Dictionary


static func _options_from_doc(doc: Dictionary, schema: Array[Dictionary], logger: Persist = null) -> Dictionary:
	var raw: Dictionary = doc.get("options", doc)
	var result := {}
	for item: Dictionary in schema:
		if item.key in Defaults.UI_PERSISTED_KEYS or item.key in ["crowd_limit_public", "crowd_limit_private"]:
			continue
		result[item.key] = coerce_option(item.key, item.default, raw.get(item.key), item.get("values", []))
	_read_console(raw, result, logger)
	_merge_legacy_regions(result, raw)
	return result


## 缺键是旧档，不记异常。只有实际加载和提交记录纠正原因，peek 保持只读。
static func _setting(raw: Dictionary, key: String, fallback: Variant, logger: Persist, slider: bool = false) -> Variant:
	if not raw.has(key):
		return fallback
	var value: Variant = raw[key]
	var clean: Variant = coerce_option(key, fallback, value)
	if slider:
		clean = clampi(int(clean), Defaults.CROWD_LIMIT_UI_RANGE[0], Defaults.CROWD_LIMIT_UI_RANGE[1])
	if logger != null:
		if (Content.finite(value)
				and Content.finite(clean)
				and (not fallback is int or float(value) == floorf(float(value)))):
			if float(value) != float(clean):
				logger.log_line("config_clamped key=" + key)
		elif not is_same(value, clean):
			logger.log_line("config_coerce_fallback key=" + key)
	return clean


static func _has_crowd_slider(raw: Dictionary) -> bool:
	var preset: Variant = raw.get("preset")
	return raw.has("crowd_limit_total") and preset is String and (preset == "custom" or Defaults.PACE_PRESET_MULTS.has(preset))


static func _read_console(raw: Dictionary, result: Dictionary, logger: Persist) -> void:
	var legacy: String = _setting(raw, "frequency", "medium", logger)
	var preset: String = _setting(raw, "preset", legacy, logger)
	var frequency := "medium" if preset == "custom" else preset
	result["enabled"] = _setting(raw, "enabled", true, logger)
	result["preset"] = preset
	result["frequency"] = frequency
	result["pace_mult"] = _setting(raw, "pace_mult", Defaults.PACE_ANCHOR_MEDIUM, logger) if raw.has("pace_mult") else Defaults.PACE_PRESET_MULTS[frequency]
	result["familiarity_bias"] = _setting(raw, "familiarity_bias", Defaults.FAMILIARITY_BIAS_DEFAULT, logger)
	# 旧档也可以手写 total，不能只看这一键就覆盖原有的公共/私密上限。
	var slider := _has_crowd_slider(raw)
	var total: int = _setting(raw, "crowd_limit_total", Defaults.CROWD_LIMIT_DEFAULT, logger, slider)
	result["crowd_limit_total"] = total
	if slider:
		var limits := Defaults.resolve_crowd_limits(total)
		result["crowd_limit_public"] = limits["public"]
		result["crowd_limit_private"] = limits["private"]
	else:
		for key: String in ["crowd_limit_public", "crowd_limit_private"]:
			result[key] = _setting(raw, key, Defaults.OPTION_DEFAULTS[key], logger)


## v1.3：旧 remote.regions 只在 nodes 未显式给 cluster 时补位；nodes 是新单一真源。
static func _merge_legacy_regions(options: Dictionary, raw: Dictionary) -> void:
	var nodes_v: Variant = options.get("nodes")
	var remote_v: Variant = raw.get("remote")
	if not nodes_v is Dictionary or not remote_v is Dictionary:
		return
	var nodes: Dictionary = nodes_v
	var remote: Dictionary = remote_v
	var regions_v: Variant = remote.get("regions")
	if not regions_v is Dictionary:
		return
	var regions: Dictionary = regions_v
	var user_nodes: Variant = raw.get("nodes")
	for node: Variant in regions:
		var cluster: Variant = regions[node]
		if not node is String or not nodes.has(node) or not cluster is String:
			continue
		var user_row: Variant = (user_nodes as Dictionary).get(node) if user_nodes is Dictionary else null
		if user_row is Dictionary and (user_row as Dictionary).has("cluster"):
			continue
		var row: Dictionary = nodes[node]
		if (cluster as String).is_empty():
			row.erase("cluster")
		elif Content.identifier(cluster):
			row["cluster"] = cluster


## GensokyoDirector 把这些项追加到自己的 OPT_META 之后。
static func option_schema() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in Defaults.OPTION_DEFAULTS:
		out.append({ "key": key, "default": Defaults.OPTION_DEFAULTS[key], "hidden": true })
	return out


static func _in(v: Variant, lo: float, hi: float) -> bool:
	return Content.finite(v) and float(v) >= lo and float(v) <= hi


## 逐键回退。v1.1 项与旧行为一致（同类型且在 values 内）；新增的整数项接受 JSON 读出的整数值浮点。
static func coerce_option(key: String, fallback: Variant, value: Variant, values: Array = []) -> Variant:
	if typeof(value) == TYPE_NIL:
		return (fallback as Dictionary).duplicate(true) if fallback is Dictionary else fallback
	match key:
		"frequency", "preset":
			if key == "preset" and value is String and value == "custom":
				return value
			return value if value is String and Defaults.PACE_PRESET_MULTS.has(value) else fallback
		"pace_mult", "familiarity_bias":
			var bounds := Defaults.PACE_MULT_RANGE if key == "pace_mult" else Defaults.FAMILIARITY_BIAS_RANGE
			return clampf(float(value), bounds[0], bounds[1]) if Content.finite(value) else fallback
		"crowd_limit_total", "crowd_limit_public", "crowd_limit_private":
			if not Content.finite(value) or float(value) != floorf(float(value)):
				return fallback
			var bounds: Array = Defaults.INT_RANGES[key]
			return int(clampf(float(value), float(bounds[0]), float(bounds[1])))
	match typeof(fallback):
		TYPE_ARRAY:
			# v1.5 Wave 1A：节点黑名单按节点 ID 规则清洗（长 ID 合法），额外私密词仍只收短关键词。
			match key:
				"disabled_nodes":
					return _node_ids(value)
				"private_sub_spot_keywords_extra":
					return _keywords(value)
			return (fallback as Array).duplicate(true)
		TYPE_BOOL:
			return value if value is bool else fallback
		TYPE_INT:
			if not Content.finite(value) or float(value) != floor(float(value)):
				return fallback
			if (Defaults.INT_RANGES.has(key)
					and not _in(value, Defaults.INT_RANGES[key][0], Defaults.INT_RANGES[key][1])):
				return fallback
			return int(value)
		TYPE_FLOAT:
			return float(value) if Content.finite(value) else fallback
		TYPE_STRING:
			return value if value is String and (values.is_empty() or value in values) else fallback
		TYPE_DICTIONARY:
			match key:
				"remote":
					return _coerce_remote(value)
				"nodes":
					return _coerce_nodes(value)
				"immersion":
					return _coerce_immersion(value)
				"world":
					return _coerce_block(
						value,
						Defaults.OPTION_DEFAULTS.world,
						Defaults.WORLD_NUMBERS,
						["incident_card_tags"],
						["incident_hooks"],
						["rumor_prefix"],
					)
				"taste":
					return _coerce_block(
						value,
						Defaults.OPTION_DEFAULTS.taste,
						Defaults.TASTE_NUMBERS,
						["card_ids"],
						[],
						[],
					)
				"pace_presets":
					return _coerce_pace_presets(value)
				"rhythm":
					return _coerce_rhythm(value)
				"private_relations":
					return _coerce_private_relations(value)
				"reactive":
					return _coerce_reactive(value)
				"track_b":
					return _coerce_track_b(value)
			return (fallback as Dictionary).duplicate(true)
	return fallback


## world / taste 通用逐项回退：数值按范围、列表只收非空字符串，整块换成玩家值前先确认非空。
static func _coerce_block(
	raw: Variant,
	base: Dictionary,
	numbers: Dictionary,
	id_lists: Array,
	text_lists: Array,
	texts: Array,
) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	if not raw is Dictionary:
		return d
	var raw_d: Dictionary = raw
	for k: String in numbers:
		var v: Variant = raw_d.get(k)
		if not _in(v, numbers[k][0], numbers[k][1]):
			continue
		if base[k] is int:
			if float(v) == floor(float(v)):
				d[k] = int(v)
		else:
			d[k] = float(v)
	for k: String in id_lists:
		var v: Variant = raw_d.get(k)
		if v is Array:
			var va: Array = v
			if (not va.is_empty()
					and va.all(func(x: Variant) -> bool: return x is String and not (x as String).strip_edges().is_empty())):
				d[k] = va.duplicate()
	for k: String in text_lists:
		var lines := _reason_lines(raw_d.get(k), 70)
		if not lines.is_empty():
			d[k] = lines
	for k: String in texts:
		var v: Variant = raw_d.get(k)
		if (v is String
				and not (v as String).strip_edges().is_empty()
				and (v as String).length() <= 30
				and not "{" in (v as String)):
			d[k] = v
	if d.has("crisis_by_stage"):
		var c: Variant = raw_d.get("crisis_by_stage")
		if c is Array:
			var ca: Array = c
			if ca.size() == 4 and ca.all(func(x: Variant) -> bool: return _in(x, 0.0, 10.0)):
				d.crisis_by_stage = ca.map(func(x: Variant) -> float: return float(x))
	if d.has("m_min") and float(d.m_min) > float(d.m_max):
		d.m_min = base.m_min
		d.m_max = base.m_max
	return d


static func _reason_lines(v: Variant, limit: int = Defaults.REASON_MAX) -> Array:
	var out: Array = []
	if v is Array:
		for line: Variant in (v as Array):
			if line is String:
				var text: String = (line as String).strip_edges()
				if not text.is_empty() and text.length() <= limit and not "{" in text and not "}" in text:
					out.append(text)
	return out


## remote 逐项回退。regions / lore_mobility_floor / tag_factors / arrival_reasons 是开放映射：
## 玩家条目覆盖或追加默认值；regions 里把值写成空字符串表示移除该默认节点。
static func _coerce_remote(raw: Variant) -> Dictionary:
	var d: Dictionary = (Defaults.OPTION_DEFAULTS.remote as Dictionary).duplicate(true)
	if not raw is Dictionary:
		return d
	var raw_d: Dictionary = raw
	for k: String in Defaults.REMOTE_NUMBERS:
		if raw_d.has(k) and _in(raw_d[k], Defaults.REMOTE_NUMBERS[k][0], Defaults.REMOTE_NUMBERS[k][1]):
			d[k] = float(raw_d[k])
	if float(d.f_tags_min) > float(d.f_tags_max):
		d.f_tags_min = Defaults.OPTION_DEFAULTS.remote.f_tags_min
		d.f_tags_max = Defaults.OPTION_DEFAULTS.remote.f_tags_max
	var cd: Variant = raw_d.get("cooldown_mins")
	if _in(cd, 0.0, 100_000.0) and float(cd) == floor(float(cd)):
		d.cooldown_mins = int(cd)
	var regions: Variant = raw_d.get("regions")
	if regions is Dictionary:
		var reg_d: Dictionary = regions
		for node: Variant in reg_d:
			var cluster: Variant = reg_d[node]
			if not Content.identifier(node) or not cluster is String:
				continue
			if (cluster as String).is_empty():
				(d.regions as Dictionary).erase(node)
			elif Content.identifier(cluster):
				d.regions[node] = cluster
	var lore: Variant = raw_d.get("lore_mobility_floor")
	if lore is Dictionary:
		var lore_d: Dictionary = lore
		for cid: Variant in lore_d:
			if Content.identifier(cid) and _in(lore_d[cid], 0.0, 1.0):
				d.lore_mobility_floor[cid] = float(lore_d[cid])
	var tags: Variant = raw_d.get("tag_factors")
	if tags is Dictionary:
		var tags_d: Dictionary = tags
		for tag: Variant in tags_d:
			if tag is String and not (tag as String).strip_edges().is_empty() and _in(tags_d[tag], 0.01, 10.0):
				d.tag_factors[tag] = float(tags_d[tag])
	var reasons: Variant = raw_d.get("arrival_reasons")
	if reasons is Dictionary:
		var reas_d: Dictionary = reasons
		for cluster: Variant in reas_d:
			if not Content.identifier(cluster) or not reas_d[cluster] is Dictionary:
				continue
			var cl_d: Dictionary = reas_d[cluster]
			for pool: String in Defaults.REASON_POOLS:
				var lines := _reason_lines(cl_d.get(pool))
				if not lines.is_empty():
					var slot: Dictionary = (d.arrival_reasons as Dictionary).get_or_add(cluster, {})
					slot[pool] = lines
	return d


## v1.3 节点单一表：逐节点合并默认档案；未知节点按 SPEC 默认 open / max_tier=5。
static func _coerce_nodes(raw: Variant) -> Dictionary:
	var d: Dictionary = (Defaults.OPTION_DEFAULTS.nodes as Dictionary).duplicate(true)
	if not raw is Dictionary:
		return d
	var raw_d: Dictionary = raw
	for node: Variant in raw_d:
		if not node is String or not Content.identifier(node):
			continue
		var value_v: Variant = raw_d[node]
		if not value_v is Dictionary:
			continue
		var value: Dictionary = value_v
		var base: Dictionary = (d.get(node, Defaults.CATALOG_DEFAULT_OPEN) as Dictionary).duplicate(true)
		var access: Variant = value.get("access")
		if access is String and access in ["open", "secluded"]:
			base.access = access
		var tier: Variant = value.get("max_tier")
		if Content.finite(tier) and float(tier) == floor(float(tier)) and 0 <= float(tier) and float(tier) <= 5:
			base.max_tier = int(tier)
		for field: String in ["cluster", "home_group"]:
			if not value.has(field):
				continue
			var text: Variant = value[field]
			if text is String and Content.identifier(text):
				base[field] = text
			elif text is String and (text as String).is_empty():
				base.erase(field)
		if value.has("residents"):
			var residents: Variant = value.residents
			if residents is Array:
				var ra: Array = residents
				if (not ra.is_empty()
						and ra.all(func(x: Variant) -> bool: return x is String and Content.identifier(x))):
					base.residents = ra.duplicate()
		var mode: Variant = value.get("visitor_mode")
		if mode is String and mode in ["prob", "whitelist"]:
			base.visitor_mode = mode
		if value.has("allowed_visitors"):
			var visitors: Variant = value.allowed_visitors
			if visitors is Array:
				var va: Array = visitors
				if va.all(func(x: Variant) -> bool: return x is String and Content.identifier(x)):
					base.allowed_visitors = va.duplicate()
		var local_mult: Variant = value.get("local_mult")
		if Content.finite(local_mult) and float(local_mult) >= 1.0 and float(local_mult) <= 5.0:
			base.local_mult = float(local_mult)
		for cap_key: String in ["invited_cap", "traveler_cap"]:
			var cap: Variant = value.get(cap_key)
			if Content.finite(cap) and float(cap) >= 0.0 and float(cap) <= 0.95:
				base[cap_key] = float(cap)
		d[node] = base
	return d


static func _keywords(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for item: Variant in (v as Array):
			if item is String:
				var text: String = (item as String).strip_edges()
				if not text.is_empty() and text.length() <= 20 and text not in out:
					out.append(text)
	return out


## 节点 ID 专用清洗：合法 ASCII 标识符即可，禁止复用 20 字短关键词上限
## （scarlet_devil_mansion_interior / thwiki_user_* 等长 ID 必须保留）。
static func _node_ids(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for item: Variant in (v as Array):
			if item is String:
				var text: String = (item as String).strip_edges()
				if not text.is_empty() and text.length() <= Defaults.NODE_ID_MAX_CHARS \
						and text.is_valid_ascii_identifier() and text not in out:
					out.append(text)
	return out


static func _coerce_immersion(raw: Variant) -> Dictionary:
	var d: Dictionary = (Defaults.OPTION_DEFAULTS.immersion as Dictionary).duplicate(true)
	if not raw is Dictionary:
		return d
	var raw_d: Dictionary = raw
	for key: String in ["enabled", "hide_nonlocal_agenda"]:
		if raw_d.get(key) is bool:
			d[key] = raw_d[key]
	for key: String in ["pending_power_tier", "curfew_min_tier"]:
		var v: Variant = raw_d.get(key)
		var hi: int = 5 if key == "pending_power_tier" else 6
		if Content.finite(v) and float(v) == floor(float(v)) and 0 <= float(v) and float(v) <= hi:
			d[key] = int(v)
	var tag: Variant = raw_d.get("nocturnal_tag")
	if tag is String and not (tag as String).strip_edges().is_empty() and (tag as String).length() <= 10:
		d.nocturnal_tag = (tag as String).strip_edges()
	var mult: Variant = raw_d.get("secluded_traveler_mult")
	if _in(mult, 0.0, 1.0):
		d.secluded_traveler_mult = float(mult)
	var local_mult: Variant = raw_d.get("secluded_local_mult")
	if _in(local_mult, 1.0, 4.0):
		d.secluded_local_mult = float(local_mult)
	for cap_key: String in ["secluded_invited_cap", "secluded_traveler_cap"]:
		var cap: Variant = raw_d.get(cap_key)
		if _in(cap, 0.0, 0.6):
			d[cap_key] = float(cap)
	var exempt: Array = _keywords(raw_d.get("local_exempt_penalty_tags"))
	if not exempt.is_empty():
		d.local_exempt_penalty_tags = exempt
	for key: String in ["rest_spot_keywords", "rest_reason_keywords"]:
		var words: Array = _keywords(raw_d.get(key))
		if not words.is_empty():
			d[key] = words
	return d


static func _coerce_reactive(_raw: Variant) -> Dictionary:
	# v1.6 Phase 3：旧 reactive.gate_prob / relax_mult 概率外门/Relax 缩放死路径已彻底清除。
	# 仅返回空结构以兼容旧存档读取，旧配置键一律平滑忽略，不再产生任何日限或概率外门。
	return (Defaults.OPTION_DEFAULTS.reactive as Dictionary).duplicate(true)


static func _coerce_pace_presets(raw: Variant) -> Dictionary:
	var d: Dictionary = (Defaults.PACE as Dictionary).duplicate(true)
	if not raw is Dictionary:
		return d
	for freq: String in d:
		var row: Variant = (raw as Dictionary).get(freq)
		if not row is Dictionary:
			continue
		for key: String in d[freq]:
			var v: Variant = (row as Dictionary).get(key)
			if not _in(v, Defaults.PACE_NUMBERS[key][0], Defaults.PACE_NUMBERS[key][1]):
				continue
			if d[freq][key] is int:
				if float(v) == floor(float(v)):
					d[freq][key] = int(v)
			else:
				d[freq][key] = float(v)
	return d


static func _coerce_rhythm(raw: Variant) -> Dictionary:
	var d: Dictionary = Defaults.RHYTHM.duplicate(true)
	if not raw is Dictionary:
		return d
	for key: String in Defaults.RHYTHM_NUMBERS:
		var v: Variant = (raw as Dictionary).get(key)
		if _in(v, Defaults.RHYTHM_NUMBERS[key][0], Defaults.RHYTHM_NUMBERS[key][1]):
			d[key] = float(v)
	var inc: Variant = (raw as Dictionary).get("tension_inc")
	if inc is Dictionary:
		for track: String in Defaults.TENSION_NUMBERS:
			var v: Variant = (inc as Dictionary).get(track)
			if _in(v, Defaults.TENSION_NUMBERS[track][0], Defaults.TENSION_NUMBERS[track][1]):
				d.tension_inc[track] = float(v)
	var urg: Variant = (raw as Dictionary).get("urgency")
	if urg is Dictionary:
		for key: String in Defaults.URGENCY_NUMBERS:
			var v: Variant = (urg as Dictionary).get(key)
			if _in(v, Defaults.URGENCY_NUMBERS[key][0], Defaults.URGENCY_NUMBERS[key][1]):
				d.urgency[key] = float(v)
	return d


static func _coerce_private_relations(raw: Variant) -> Dictionary:
	var d: Dictionary = Defaults.PRIVATE_RELATIONS.duplicate(true)
	if not raw is Dictionary:
		return d
	for key: String in Defaults.PRIVATE_NUMBERS:
		var v: Variant = (raw as Dictionary).get(key)
		if _in(v, Defaults.PRIVATE_NUMBERS[key][0], Defaults.PRIVATE_NUMBERS[key][1]):
			d[key] = float(v)
	return d


static func _coerce_track_b(raw: Variant) -> Dictionary:
	var d: Dictionary = (Defaults.OPTION_DEFAULTS.track_b as Dictionary).duplicate(true)
	if not raw is Dictionary:
		return d
	var raw_d: Dictionary = raw
	for key: String in ["min_global_idle", "revisit_away_turns"]:
		var v: Variant = raw_d.get(key)
		if _in(v, 0.0, 100.0) and float(v) == floor(float(v)):
			d[key] = int(v)
	for key: String in ["nothing_weight", "nothing_weight_floor"]:
		var v: Variant = raw_d.get(key)
		if _in(v, 0.0, 100_000.0):
			d[key] = float(v)
	for key: String in ["rest_mult", "pity_div"]:
		var v: Variant = raw_d.get(key)
		if _in(v, 1.0, 10.0):
			d[key] = float(v)
	var rarity: Variant = raw_d.get("rarity_weights")
	if rarity is Dictionary:
		var r_d: Dictionary = rarity
		for tier: String in d.rarity_weights:
			var v: Variant = r_d.get(tier)
			if _in(v, 0.0, 1000.0):
				d.rarity_weights[tier] = float(v)
	var cadence: Variant = raw_d.get("cadence_cooldown_mins")
	if cadence is Dictionary:
		var c_d: Dictionary = cadence
		for tier: String in d.cadence_cooldown_mins:
			var v: Variant = c_d.get(tier)
			if _in(v, 0.0, 1_000_000.0) and float(v) == floor(float(v)):
				d.cadence_cooldown_mins[tier] = int(v)
	return d


static func _opt_eq(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return float(a) == float(b)
	return typeof(a) == typeof(b) and a == b


## 控制台直接传草稿，落盘成功后才更新调用方持有的 options。旧单键调用仍可不传参数。
func save_options(console_payload: Dictionary = {}) -> bool:
	var doc := _config_doc.duplicate(true)
	if not doc.has("options") and (doc.is_empty() or not console_payload.is_empty()):
		doc = { "options": doc }
	var raw: Dictionary = doc.get("options", doc)
	var previous := {}
	_read_console(raw, previous, null)
	# 暂停、调试开关自复位等旧入口不能把手写分档误升级为滑块配置。
	var keep_legacy := (
		not _has_crowd_slider(raw)
		and (raw.has("crowd_limit_public") or raw.has("crowd_limit_private") or raw.has("crowd_limit_total"))
		and not console_payload.has("crowd_limit_total")
	)
	for key: String in ["preset", "pace_mult", "familiarity_bias", "crowd_limit_total"]:
		if options.has(key) and not _opt_eq(options[key], previous[key]):
			keep_legacy = false
	var draft := raw.duplicate()
	for key: String in Defaults.UI_PERSISTED_KEYS:
		if keep_legacy and key not in ["enabled", "frequency"]:
			continue
		draft[key] = console_payload.get(key, options.get(key, previous[key]))
	# set_frequency 只改 frequency；显式控制台草稿则以 preset 为准。
	if (not console_payload.has("preset")
			and not _opt_eq(draft["frequency"], previous["frequency"])
			and _opt_eq(draft.get("preset", previous["preset"]), previous["preset"])):
		if not keep_legacy or raw.has("preset"):
			draft["preset"] = draft["frequency"]
		draft.erase("pace_mult")
	var normalized := {}
	_read_console(draft, normalized, _persist)
	for key: String in Defaults.UI_PERSISTED_KEYS:
		if not keep_legacy or key in ["enabled", "frequency"] or raw.has(key):
			raw[key] = normalized[key]
	for key: String in options:
		# v1.2 高级项只由玩家手写：不回写默认值，免得把待拟合常数冻结在玩家文件里；玩家写过的原样保留。
		if key not in Defaults.UI_PERSISTED_KEYS and not Defaults.OPTION_DEFAULTS.has(key):
			raw[key] = options[key]
	var text: String = JSON.stringify(doc, "\t")
	if not _persist.write(Defaults.CONFIG, text):
		_persist.log_line("config_write_failed")
		return false
	_config_doc = doc
	_config_text = text
	options.merge(normalized, true)
	return true


static func _whole(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n >= 0 and n == floor(n)


static func _stamp_ok(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	var vd: Dictionary = v
	if not (_whole(vd.get("total_mins")) and _whole(vd.get("hist_len"))):
		return false
	return not vd.has("location") or vd.get("location") is String


static func _valid_ticks(ticks: Variant, day: int) -> bool:
	if not ticks is Array:
		return false
	var ta: Array = ticks
	if ta.size() > int(Defaults.INT_RANGES["custom_idle_turns"][1]):
		return false
	return ta.all(func(t: Variant) -> bool: return _stamp_ok(t) and floori((t as Dictionary).total_mins / 1440.0) == day)


static func _signature_valid(v: Variant) -> bool:
	if not v is String:
		return false
	var s: String = v
	return s.length() == 32 and s.is_valid_hex_number(false)


func _read_worlds() -> Variant:
	var doc: Variant = _persist.decode(_persist.read_text(Defaults.STATE))
	if not doc is Dictionary:
		return null
	var dd: Dictionary = doc
	if not dd.get("worlds") is Dictionary:
		return null
	return dd.worlds


func peek_slot(key: String) -> Dictionary:
	if key.is_empty():
		return {}
	if loaded:
		return worlds.get(key, {})
	# 暂停状态下重挂时，读已有额度，不启动账本或自愈写盘。
	var stored: Variant = _read_worlds()
	if not stored is Dictionary or not (stored as Dictionary).has(key):
		return {}
	var bucket: Dictionary = stored[key]
	_rebuild(bucket, options, _card_defs)
	return bucket


func load_state() -> bool:
	if loaded:
		return not dirty or flush()
	worlds = {}
	var exists: bool = FileAccess.file_exists(_persist.file_path(Defaults.STATE))
	loaded = true
	if not exists:
		_persist.log_line("state_rebuilt missing")
		return flush()
	var doc: Variant = _persist.decode(_persist.read_text(Defaults.STATE))
	if not doc is Dictionary or not (doc as Dictionary).get("worlds") is Dictionary:
		_persist.log_line("state_rebuilt invalid")
		return flush()
	var doc_d: Dictionary = doc
	var sv: Variant = doc_d.get("schema_version", null)
	var is_v2: bool = (sv is int or sv is float) and is_finite(float(sv)) and int(sv) == 2
	# P1-4：迁移前先扫描原始坏账本（原值非法却缺损坏标记），防 migrate_v1_to_v2 把坏账本静默洗白成空字典。
	var corrupt_map := _scan_corrupt_worlds(doc_d.get("worlds"))
	if is_v2:
		worlds = Schema.migrate_v1_to_v2(doc, _schema_opts()).worlds
	else:
		# v1 / 无版本：一次性原样备份（.bak-pre-v16，已存在不覆盖）→ 无损迁移 v2 → 落盘。
		_backup_pre_v16()
		worlds = Schema.migrate_v1_to_v2(doc, _schema_opts()).worlds
		dirty = true
	# 迁移后把损坏标记粘性写回并清空坏账本内存镜像，再交由下方 _rebuild 重算。
	for key: Variant in corrupt_map:
		if not worlds.has(key):
			continue
		var flags: Dictionary = corrupt_map[key]
		var w: Dictionary = worlds[key]
		if flags.get("card_triggers", false) == true:
			w["card_triggers_corrupt"] = true
			w["card_triggers"] = {}
		if flags.get("consumed_hooks", false) == true:
			w["consumed_hooks_corrupt"] = true
			w["consumed_hooks"] = {}
	for s: Dictionary in worlds.values():
		_rebuild(s, options, _card_defs)
		if s.get("card_triggers_corrupt", false) == true or s.get("consumed_hooks_corrupt", false) == true:
			dirty = true
	return not dirty or flush()


## 首次 v1→v2 迁移前原样备份（.bak-pre-v16 已存在则绝不覆盖）。
func _backup_pre_v16() -> void:
	var bak_name: String = Defaults.STATE + ".bak-pre-v16"
	if _persist.exists(bak_name):
		return
	var raw: String = _persist.read_text(Defaults.STATE)
	if raw.is_empty():
		return
	if _persist.write(bak_name, raw):
		_persist.log_line("backup_pre_v16 state")


## P1-4：扫描原始 worlds，返回 {key -> {card_triggers:bool, consumed_hooks:bool}} 坏账本集合。
## 判据：已标 corrupt，或键存在但其值非法（缺字段的旧档不误标损坏）。
static func _scan_corrupt_worlds(raw_worlds: Variant) -> Dictionary:
	var out := {}
	if not raw_worlds is Dictionary:
		return out
	for key: Variant in (raw_worlds as Dictionary):
		if not key is String:
			continue
		var raw_w: Variant = (raw_worlds as Dictionary)[key]
		if not raw_w is Dictionary:
			continue
		var ct_bad: bool = (raw_w as Dictionary).get("card_triggers_corrupt", false) == true \
			or ((raw_w as Dictionary).has("card_triggers") and not _triggers_valid((raw_w as Dictionary).get("card_triggers")))
		var ch_bad: bool = (raw_w as Dictionary).get("consumed_hooks_corrupt", false) == true \
			or ((raw_w as Dictionary).has("consumed_hooks") and not _consumed_valid((raw_w as Dictionary).get("consumed_hooks")))
		if ct_bad or ch_bad:
			out[key] = { "card_triggers": ct_bad, "consumed_hooks": ch_bad }
	return out


func _has_corrupt() -> bool:
	for s: Dictionary in worlds.values():
		if s.get("card_triggers_corrupt", false) == true or s.get("consumed_hooks_corrupt", false) == true:
			return true
	return false


## v1.4 P1：损坏账本的原始现场保留在磁盘，日常 flush（含 tick_idle）不把内存中清空后的空账本写回去；
## 损坏标记照常落盘，R5 的粘性 pending 拦截不变。
func _corrupt_safe_worlds() -> Dictionary:
	var out: Dictionary = worlds.duplicate(true)
	var prev_worlds: Variant = _read_worlds()
	if not prev_worlds is Dictionary:
		return out
	for key: Variant in out.keys():
		var s: Variant = out[key]
		var prev: Variant = (prev_worlds as Dictionary).get(key)
		if not (s is Dictionary and prev is Dictionary):
			continue
		var sd: Dictionary = s
		var pd: Dictionary = prev
		for field: String in ["card_triggers", "consumed_hooks"]:
			if sd.get(field + "_corrupt", false) == true and pd.has(field):
				sd[field] = pd[field]
	return out


func flush() -> bool:
	var corrupt: bool = _has_corrupt()
	var persist_doc: Dictionary = Schema.sanitize_state_for_persist({ "worlds": worlds }, _schema_opts())
	if corrupt:
		# P1-4：sanitize 会清洗坏账本，须在 sanitize 之后从磁盘原始坏字段回填，保全原始坏现场 + 粘性守卫跨重读。
		var safe: Dictionary = _corrupt_safe_worlds()
		var pd_worlds: Dictionary = persist_doc.get("worlds", {})
		for key: Variant in pd_worlds:
			var s: Variant = pd_worlds[key]
			var raw: Variant = safe.get(key)
			if not (s is Dictionary and raw is Dictionary):
				continue
			var sd: Dictionary = s
			var rd: Dictionary = raw
			for field: String in ["card_triggers", "consumed_hooks"]:
				if sd.get(field + "_corrupt", false) == true and rd.has(field):
					var val: Variant = rd.get(field)
					sd[field] = (val as Dictionary).duplicate(true) if val is Dictionary else ((val as Array).duplicate(true) if val is Array else val)
	dirty = not _persist.write(Defaults.STATE, JSON.stringify(persist_doc))
	if dirty:
		_persist.log_line("state_write_failed")
	return not dirty


func slot(key: String) -> Dictionary:
	if not worlds.has(key):
		worlds[key] = { "records": [], "visitors": {}, "card_triggers": {}, "consumed_hooks": {} }
		_rebuild(worlds[key], options, _card_defs)
		dirty = true
	return worlds[key]


static func _triggers_valid(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	for key: Variant in v:
		if not Content.identifier(key):
			return false
		var arr: Variant = v[key]
		if not arr is Array:
			return false
		for st: Variant in arr:
			if not _stamp_ok(st):
				return false
	return true


static func _consumed_valid(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	for key: Variant in v:
		if not Schema.valid_consumed_key(key) or not _stamp_ok(v[key]):
			return false
	return true


static func _stamp_pair(stamp: Dictionary) -> Dictionary:
	var tm: int = int(stamp.get("total_mins", stamp.get("total", 0)))
	var hl: int = int(stamp.get("hist_len", stamp.get("hist", 0)))
	var out := { "total_mins": tm, "hist_len": hl }
	var loc: String = str(stamp.get("location", ""))
	if not loc.is_empty():
		out["location"] = loc
	return out


static func _rebuild(s: Dictionary, options: Dictionary = {}, card_defs: Dictionary = {}) -> void:
	var recent: Array[String] = []
	var cards := {}
	var people := {}
	var remote_until := -1
	for r: Dictionary in s.get("records", []):
		# v2 持久化不落 day；内存态按 total_mins 确定性还原，供引擎按日判定。
		if not r.has("day") and _whole(r.get("total_mins")):
			r["day"] = floori(float(r.total_mins) / 1440.0)
		if r.has("remote_until"):
			remote_until = maxi(remote_until, int(r.remote_until))
		elif r.get("remote", false) == true:
			# P0-3：v2 落盘已剥离 remote_until，仅存 remote 布尔事实；按 options.remote.cooldown_mins 纯函数重算冷却终点。
			var rem_cd: int = int(Defaults.OPTION_DEFAULTS.remote.cooldown_mins)
			var ropt: Variant = options.get("remote")
			if ropt is Dictionary and (ropt as Dictionary).has("cooldown_mins"):
				rem_cd = int((ropt as Dictionary).cooldown_mins)
			remote_until = maxi(remote_until, int(r.total_mins) + maxi(0, rem_cd))
		var rt: String = str(r.get("track", "ambient"))
		# cards 先以 records 旧内存 card_until 兜底（v2 落盘已无此键，正式重建由下方永久账本覆盖）。
		cards[r.card] = maxi(cards.get(r.card, 0), int(r.get("card_until", 0)))
		if r.cid != "":
			# 角色冷却：最近一次该角色实际到场时间戳 + 当前轨道 char_cooldown_mins（绝不回退 total_mins 立即过期）。
			people[r.cid] = maxi(people.get(r.cid, 0), int(r.total_mins) + Defaults.char_cooldown_mins(rt))
			recent.append(r.cid)
			if recent.size() > 10:
				recent.pop_front()
	# 永久账本重建：卡片冷却锚定 card_triggers 最近一次合法触发 + 当前卡面/track 纯函数重算，
	# 即使 records 滑窗裁掉早期触发也精确；账本覆盖 records 兜底值，改卡面配置即随重建变化、绝不读固化 cooldown。
	var triggers: Variant = s.get("card_triggers")
	if triggers is Dictionary:
		for card_id: Variant in triggers:
			var arr: Variant = (triggers as Dictionary)[card_id]
			if not arr is Array or (arr as Array).is_empty():
				continue
			var last := {}
			var last_t := -1
			var last_h := -1
			for e: Variant in arr:
				if not e is Dictionary or not _whole((e as Dictionary).get("total_mins")):
					continue
				var et := int((e as Dictionary).total_mins)
				var eh := int((e as Dictionary).get("hist_len", 0))
				if et > last_t or (et == last_t and eh >= last_h):
					last_t = et
					last_h = eh
					last = e
			if last.is_empty():
				continue
			var track_s: String = str((last as Dictionary).get("track", ""))
			var card_def: Variant = card_defs.get(card_id) if card_defs is Dictionary else null
			var last_total: int = int((last as Dictionary).total_mins)
			if card_def is Dictionary or not track_s.is_empty():
				cards[card_id] = last_total + Defaults.card_cooldown_mins(card_def, track_s, options)
			elif _whole((last as Dictionary).get("cooldown")):
				cards[card_id] = last_total + int((last as Dictionary).cooldown)
			var member_cd: int = Defaults.char_cooldown_mins(track_s)
			var ecid: String = str((last as Dictionary).get("cid", ""))
			if not ecid.is_empty():
				people[ecid] = maxi(people.get(ecid, 0), last_total + member_cd)
			# v1.6 Phase 2 Fix2：多人组全部到场成员（group_cids 客观事实）同样重算角色冷却，
			# 确保组员 records 经 200 条滑窗裁剪后永久账本仍 100% 精确恢复。
			var gcids: Variant = (last as Dictionary).get("group_cids")
			if gcids is Array:
				for gcid_v: Variant in (gcids as Array):
					var gcid: String = str(gcid_v)
					if not gcid.is_empty():
						people[gcid] = maxi(people.get(gcid, 0), last_total + member_cd)
	var s_recs: Array = s.get("records", [])
	s.next_eligible_total_mins = int((s_recs.back() as Dictionary).get("next_eligible_total_mins", 0)) if not s_recs.is_empty() else 0
	s.recent_cast = recent
	s.card_until = cards
	s.char_until = people
	s.remote_until = remote_until  # M2 远客冷却：由记录推出，读档裁剪后自动回滚。
	if not s.has("card_triggers"):
		s["card_triggers"] = {}
	elif not _triggers_valid(s.card_triggers):
		s["card_triggers_corrupt"] = true
		s["card_triggers"] = {}
	if not s.has("consumed_hooks"):
		s["consumed_hooks"] = {}
	elif not _consumed_valid(s.consumed_hooks):
		s["consumed_hooks_corrupt"] = true
		s["consumed_hooks"] = {}
	# v2：存在 miss_events 事实账时，m_eff 严格从账本重算（严格晚于最近一次成功提交的落空条数）。
	if s.has("miss_events"):
		var ls_total: int = -1
		var ls_hist: int = -1
		var recs: Array = s.get("records", [])
		if not recs.is_empty():
			var lr: Variant = recs.back()
			if lr is Dictionary:
				var lrd: Dictionary = lr
				if _whole(lrd.get("total_mins")) and _whole(lrd.get("hist_len")):
					ls_total = int(lrd.total_mins)
					ls_hist = int(lrd.hist_len)
		var m: int = 0
		var last_stamp := {}
		for ev: Variant in (s.get("miss_events") if s.get("miss_events") is Array else []):
			if not ev is Dictionary:
				continue
			var evd: Dictionary = ev
			if not _whole(evd.get("total_mins")) or not _whole(evd.get("hist_len")):
				continue
			var et: int = int(evd.total_mins)
			var eh: int = int(evd.hist_len)
			if et > ls_total or (et == ls_total and eh > ls_hist):
				m += 1
				last_stamp = { "total_mins": et, "hist_len": eh }
				if evd.get("location") is String:
					last_stamp["location"] = evd.location
		s["track_b_miss"] = { "streak": m, "stamp": last_stamp }
	else:
		var miss: Variant = s.get("track_b_miss")
		if miss != null:
			var miss_ok: bool = false
			if miss is Dictionary:
				var md: Dictionary = miss
				miss_ok = _whole(md.get("streak")) and (md.get("stamp", {}) is Dictionary)
			if not miss_ok:
				s["track_b_miss"] = { "streak": 0, "stamp": {} }
	# v1.5：事件折叠与节奏重建统一由调用方传入真实 options，仅在此重算一次，避免 low/high 误按 medium 衰减。
	Rhythm.rebuild_rhythm(s, options, Defaults.rhythm_context())


static func _future(stamp: Dictionary, total: int, hist: int, location: String = "") -> bool:
	if not (stamp.has("total_mins") and stamp.has("hist_len")):
		return false
	# 同一分钟跨地点：局部历史长度不可比；当前快照所在地点以外的记录一律视为未来，防止漏裁。
	# 同地点才按 hist_len 精确判未来，防止把本地点更早的记录误裁。
	if int(stamp.total_mins) > total:
		return true
	if int(stamp.total_mins) < total:
		return false
	var stamp_loc: String = str(stamp.get("location", ""))
	if not location.is_empty() and not stamp_loc.is_empty() and stamp_loc != location:
		return true
	return int(stamp.hist_len) > hist


static func _keep_ledger(st: Variant, total: int, hist: int, location: String = "") -> bool:
	return st is Dictionary and not _future(st, total, hist, location)


## v1.4-r3：signature 连续落空（CK3 保底）状态；v2 起同步落一条纯事实 miss_event 供重载重算。
func mark_track_b_miss(s: Dictionary, streak: int, stamp: Dictionary) -> void:
	s["track_b_miss"] = { "streak": maxi(0, streak), "stamp": _stamp_pair(stamp) }
	_append_miss_event(s, stamp)
	dirty = true


## 追加一条有效落空事实（滑窗 MAX_MISS_EVENTS_KEEP）；按 (total_mins,hist_len,location) 去重，防同戳重复追加。
func _append_miss_event(s: Dictionary, stamp: Dictionary) -> void:
	var evs: Array = s.get("miss_events") if s.get("miss_events") is Array else []
	var se: Dictionary = Schema.sanitize_miss_event(_stamp_pair(stamp))
	if not se.is_empty():
		var dup := false
		for e: Variant in evs:
			if e == se:
				dup = true
				break
		if not dup:
			evs.append(se)
	var keep: int = int(Defaults.MAX_MISS_EVENTS_KEEP)
	if keep > 0 and evs.size() > keep:
		evs = evs.slice(evs.size() - keep)
	s["miss_events"] = evs


## 按 (total_mins,hist_len,location) 撤回最后一条匹配的落空事实（同日同戳唯一），用于回滚幽灵连败。
func _remove_miss_event(s: Dictionary, pair: Dictionary) -> void:
	var evs: Variant = s.get("miss_events")
	if not evs is Array:
		return
	var want := Schema.sanitize_miss_event(pair)
	if want.is_empty():
		return
	for i: int in range((evs as Array).size() - 1, -1, -1):
		if (evs as Array)[i] == want:
			(evs as Array).remove_at(i)
			return


## 回滚本次 mark_track_b_miss：恢复 track_b_miss 内存态，并按同一时间戳撤回刚追加的 miss_event（防读档复活幽灵连败）。
func restore_track_b_miss(s: Dictionary, previous: Variant, had: bool, stamp: Dictionary, miss_marked: bool) -> void:
	if had:
		s["track_b_miss"] = (previous as Dictionary).duplicate(true) if previous is Dictionary else previous
	else:
		s.erase("track_b_miss")
	if miss_marked:
		_remove_miss_event(s, _stamp_pair(stamp))
	dirty = true


## 追加一条有效落空事实并纯函数重算派生视图（供 Phase 3 正交调度与新契约测试使用）。
func record_miss(s: Dictionary, stamp: Dictionary) -> void:
	_append_miss_event(s, stamp)
	_rebuild(s, options, _card_defs)
	dirty = true


## 中文/英文标点边界智能截断：先回找最近标点，无标点才按字符上限截断，统一补中文省略号。
func trim(s: Dictionary, total: int, hist: int, location: String = "") -> void:
	var past: Array = []
	var changed := false
	var visited: Dictionary = s.get("visited_nodes", {})
	for node: String in visited.keys():
		if _future(visited[node], total, hist, location):
			visited.erase(node)
			changed = true
	var opening: Dictionary = s.get("opening_ticks", {})
	for day: String in opening.keys():
		var day_arr: Array = opening[day]
		var kept: Array = day_arr.filter(func(t: Dictionary) -> bool: return not _future(t, total, hist, location))
		if kept.size() != day_arr.size():
			changed = true
			if kept.is_empty():
				opening.erase(day)
			else:
				opening[day] = kept
	var restore_miss: Variant = null
	var restore_key: Array = [-1, -1]
	for r: Dictionary in s.records:
		if _future(r, total, hist, location):
			changed = true
			var prev_miss: Variant = r.get("prev_track_b_miss")
			if prev_miss is Dictionary:
				var pm_d: Dictionary = prev_miss
				if (_whole(pm_d.get("streak"))
						and _stamp_ok(pm_d.get("stamp"))
						and not _future(pm_d.stamp, total, hist, location)):
					var prev_key: Array = [int(pm_d.stamp.total_mins), int(pm_d.stamp.hist_len)]
					if (restore_miss == null
							or prev_key[0] > restore_key[0]
							or (prev_key[0] == restore_key[0] and prev_key[1] > restore_key[1])):
						restore_miss = pm_d.duplicate(true)
						restore_key = prev_key
			continue
		past.append(r)
		for k: String in ["left", "opened", "agenda_used", "rumor_used", "taste_used", "migration"]:
			if r.has(k) and _future(r[k], total, hist, location):
				r.erase(k)
				if k == "opened":
					r.pending = true  # 回到到场与首次 PB 之间；本分支从未见到该访客。
				if k == "migration":
					r.erase("idle_turns")
					r.erase("idle_base")
					# v1.5 PT-202：idle_ticks 是事件溯源真源，不随迁移戳回滚一起清空。
				changed = true
		if r.get("idle_ticks") is Array:
			var kept: Array = (r.idle_ticks as Array).filter(func(t: Dictionary) -> bool: return not _future(t, total, hist, location))
			if kept.size() != (r.idle_ticks as Array).size():
				r.idle_ticks = kept
				changed = true
	# v1.4 永久账本同步 SL 回退：删除满足 _future 的时间戳，不留未来记录。
	var triggers: Variant = s.get("card_triggers")
	if triggers is Dictionary:
		var trig_d: Dictionary = triggers
		for card_id: String in trig_d.keys():
			var arr: Variant = trig_d[card_id]
			if not arr is Array:
				continue
			var arr_a: Array = arr
			var kept: Array = arr_a.filter(func(t: Variant) -> bool: return _keep_ledger(t, total, hist, location))
			if kept.size() != arr_a.size():
				changed = true
				if kept.is_empty():
					trig_d.erase(card_id)
				else:
					trig_d[card_id] = kept
	var consumed: Variant = s.get("consumed_hooks")
	if consumed is Dictionary:
		var cons_d: Dictionary = consumed
		for hook_id: String in cons_d.keys():
			var stamp: Variant = cons_d[hook_id]
			if stamp is Dictionary and _future(stamp, total, hist, location):
				cons_d.erase(hook_id)
				changed = true
	# v2：有效落空事实账随 SL 回档同步裁剪，保证 m_eff 100% 精确回退。
	var mev: Variant = s.get("miss_events")
	if mev is Array:
		var kept_m: Array = (mev as Array).filter(func(t: Variant) -> bool: return not _future(t, total, hist, location))
		if kept_m.size() != (mev as Array).size():
			s["miss_events"] = kept_m
			changed = true
	# P0-1：纯内存空签间隙戳随 SL 回档同步裁剪，防未来条目残留（不落盘）。
	var gaps: Variant = s.get("runtime_gap_stamps")
	if gaps is Array:
		var kept_g: Array = (gaps as Array).filter(func(t: Variant) -> bool: return not _future(t, total, hist, location))
		if kept_g.size() != (gaps as Array).size():
			s["runtime_gap_stamps"] = kept_g
			changed = true
	# v1.4-r3 CK3 空签保底状态随 SL 回退：仅在本条连空戳之前读档才清零连击。
	# 被裁掉的未来 signature 记录带有命中前连败快照时，按时间戳校验后恢复最贴近切分点的有效状态（与 void_pending 对齐）。
	var miss: Variant = s.get("track_b_miss")
	var miss_future := false
	var miss_missing := true
	if miss is Dictionary:
		var miss_d: Dictionary = miss
		var ms: Variant = miss_d.get("stamp")
		if ms is Dictionary:
			var msd: Dictionary = ms
			miss_missing = msd.is_empty()
			miss_future = msd.has("total_mins") and _future(msd, total, hist, location)
	if restore_miss != null and (miss_missing or miss_future):
		s["track_b_miss"] = restore_miss
		changed = true
	elif miss_future:
		s["track_b_miss"] = { "streak": 0, "stamp": {} }
		changed = true
	if changed:
		s.records = past
		_rebuild(s, options, _card_defs)
		_persist.log_line("trim_future")
		dirty = true


## M2：玩家首次到达偏远区节点时记一次时间戳（只记 regions 里的节点，账本保持很小）。
## 「已踏足某区域」= 该区域任一节点有记录；读档回到首到之前会被 trim 回滚。
func mark_visited(s: Dictionary, stamp: Dictionary, regions: Dictionary) -> void:
	var node: String = stamp.get("location", "")
	if node.is_empty() or not regions.has(node):
		return
	var visited: Dictionary = s.get_or_add("visited_nodes", {})
	if not visited.has(node):
		visited[node] = _stamp(stamp)
		dirty = true


## v1.2 UX（P0-2）：此人最近一条未离场记录是否仍是「已拉进场、但从未在 PB 送达玩家」。
static func pending_unseen(s: Dictionary, cid: String) -> bool:
	var recs: Array = s.records
	for i: int in range(recs.size() - 1, -1, -1):
		var r: Dictionary = recs[i]
		if r.cid == cid and not r.has("left"):
			return r.get("pending", false) == true and not r.has("opened")
	return false


## 待送达 pick 的全部成员 cid：次成员在前、主成员在后（主成员释放会清空 pending_pick，须先取完名单）。
static func pick_cids(pick: Dictionary) -> Array[String]:
	var row := Types.CandidateRow.from_dict(pick)
	var out: Array[String] = []
	var main: String = row.cid
	var raw_members: Variant = pick.get("group_members")
	for m: Variant in (raw_members if raw_members is Array else row.group_members):
		var mcid: String = str((m as Dictionary).get("cid", "")) if m is Dictionary else str(m)
		if not mcid.is_empty() and mcid != main and not out.has(mcid):
			out.append(mcid)
	if not main.is_empty():
		out.append(main)
	return out


## v1.2 UX（P0-2）：撤销未出场访客的整条记录（幽灵记账）。删除后由 _rebuild 从剩余记录重新推出
## 当日次数、空闲进度、角色 / 卡 / 远客冷却与连庄名单，等于这次抽签从未发生。已送达（opened）的记录不动。
func void_pending(s: Dictionary, cid: String) -> bool:
	var recs: Array = s.records
	for i: int in range(recs.size() - 1, -1, -1):
		var r: Dictionary = recs[i]
		if r.cid != cid or r.has("left"):
			continue
		if r.get("pending", false) != true or r.has("opened"):
			return false
		var removed: Dictionary = r
		recs.remove_at(i)
		var visitors: Variant = s.get("visitors")
		if visitors is Dictionary:
			(visitors as Dictionary).erase(cid)
		# v1.4 永久账本同步撤回：回退该记录写入的 card_triggers 与 consumed_hooks，驻留锁与当日次数由 records 自然恢复。
		var pair: Dictionary = _stamp_pair(removed)
		var triggers: Variant = s.get("card_triggers")
		if triggers is Dictionary and removed.get("card") is String and removed.get("group_member", false) != true:
			var trig_d: Dictionary = triggers
			var card_id: String = removed.card
			var arr: Variant = trig_d.get(card_id)
			if arr is Array:
				var arr_a: Array = arr
				for j: int in range(arr_a.size() - 1, -1, -1):
					if (arr_a[j] is Dictionary
							and int(arr_a[j].total_mins) == int(pair.total_mins)
							and int(arr_a[j].hist_len) == int(pair.hist_len)):
						arr_a.remove_at(j)
						break
				if arr_a.is_empty():
					trig_d.erase(card_id)
		# v2：撤销 pending 时按同一时间戳同步回滚 hook_id 与非空 canonical_key 双键（去重，不误删更早合法记录）。
		var consumed: Variant = s.get("consumed_hooks")
		if consumed is Dictionary:
			var cons_d: Dictionary = consumed
			var keys: Array = []
			var hook_key: String = str(removed.get("hook_id", ""))
			if not hook_key.is_empty():
				keys.append(hook_key)
			var canon_key: String = str(removed.get("canonical_key", ""))
			if not canon_key.is_empty() and not canon_key in keys:
				keys.append(canon_key)
			for ck: String in keys:
				var stamp: Variant = cons_d.get(ck)
				if (stamp is Dictionary
						and int(stamp.total_mins) == int(pair.total_mins)
						and int(stamp.hist_len) == int(pair.hist_len)):
					cons_d.erase(ck)
		if removed.get("prev_track_b_miss") is Dictionary:
			s["track_b_miss"] = (removed.prev_track_b_miss as Dictionary).duplicate(true)
		_rebuild(s, options, _card_defs)
		dirty = true
		return true
	return false


func close_visit(s: Dictionary, cid: String, stamp: Dictionary) -> void:
	var recs: Array = s.records
	for i: int in range(recs.size() - 1, -1, -1):
		var r: Dictionary = recs[i]
		if r.cid == cid and not r.has("left"):
			r.left = { "total_mins": stamp.total, "hist_len": stamp.hist }
			return


static func _rec_day(r: Dictionary) -> int:
	return int(r.day) if Content.finite(r.get("day")) else (floori(float(r.total_mins) / 1440.0) if Content.finite(r.get("total_mins")) else -1)


static func today(s: Dictionary, day: int) -> int:
	var count: int = 0
	for r: Dictionary in s.records:
		if _rec_day(r) == day and r.get("track", "ambient") == "ambient" and r.get("group_member", false) != true:
			count += 1
	return count


## custom_daily_cap 的口径：当日全轨道成功触发总数（ambient / reactive / signature 一并计入；多人次成员不重复计费）。
static func day_total(s: Dictionary, day: int) -> int:
	var count: int = 0
	for r: Dictionary in s.records:
		if _rec_day(r) == day and r.get("group_member", false) != true:
			count += 1
	return count


static func _ticks(r: Dictionary) -> Array:
	var t: Variant = r.get("idle_ticks", [])
	return t if t is Array else []


## 当天首签之前用新日基数；触发后用该记录的基数。两段各自留时间戳，撤回首签也能恢复日初进度。
static func idle_count(s: Dictionary, day: int, total: int, frequency: String) -> int:
	var recs: Array = s.get("records", [])
	if recs.is_empty() or int((recs.back() as Dictionary).day) != day:
		var base := Rhythm.idle_next(0, "new_day", Defaults.rhythm_context())
		if not recs.is_empty():
			var left: Dictionary = (recs.back() as Dictionary).get("left", {})
			@warning_ignore("integer_division")
			if not left.is_empty() and int(left.total_mins) / 1440 == day:
				base = 0
		var opening: Dictionary = s.get("opening_ticks", {})
		var day_ticks: Array = opening.get(str(day), [])
		return base + day_ticks.size()
	var r: Dictionary = recs.back()
	var ticks: int = _ticks(r).size()
	if r.has("idle_base"):
		return int(r.idle_base) + ticks
	if not r.has("next_eligible_total_mins"):
		return ticks  # B 批的 idle_turns 是触发时的门槛，不是已走回合。
	var span := int(r.next_eligible_total_mins) - int(r.total_mins)
	if span <= 0:
		return int(Defaults.PACE.low.min_idle_turns)
	var threshold := int(Defaults.LEGACY_SPANS.get(span, Rhythm.pace_of(frequency, Defaults.rhythm_context()).min_idle_turns))
	if r.has("idle_turns"):  # B 批已折算的旧分钟档：迁移时尚欠的回合数固定。
		return threshold - int(r.idle_turns) + ticks
	return threshold - ceili(threshold * clampf(float(r.next_eligible_total_mins - total) / span, 0.0, 1.0))


static func _stamp(s: Dictionary) -> Dictionary:
	var out := { "total_mins": s.total, "hist_len": s.hist }
	# v1.4 移动轨迹：带地点的时间戳用于判断“离开当前地点满 N 回合再回”的驻留锁解除。
	if s.get("location") is String and not str(s.location).is_empty():
		out["location"] = s.location
	return out


## P0-1：纯内存记录空签/呼吸间隙时间戳（绝不落盘、绝不置 dirty/绝不 flush）；读档即失效。
## 按 (total_mins, hist_len, location) 去重并保留最近 8 条，供引擎 _turn_timing() 读取。
func record_gap_turn(s: Dictionary, stamp: Dictionary) -> void:
	if not (stamp.has("total") and stamp.has("hist")):
		return
	var st: Dictionary = _stamp(stamp)
	if st.is_empty():
		return
	var key := "%d|%d|%s" % [int(st.get("total_mins", 0)), int(st.get("hist_len", 0)), str(st.get("location", ""))]
	var kept: Array = []
	var prev: Variant = s.get("runtime_gap_stamps")
	if prev is Array:
		for it: Variant in (prev as Array):
			if not it is Dictionary:
				continue
			var itd: Dictionary = it
			var ik := "%d|%d|%s" % [
				int(itd.get("total_mins", 0)),
				int(itd.get("hist_len", 0)),
				str(itd.get("location", "")),
			]
			if ik != key:
				kept.append(itd)
	kept.append(st)
	s["runtime_gap_stamps"] = kept.slice(maxi(0, kept.size() - 8))


func migrate_clock(s: Dictionary, stamp: Dictionary, frequency: String) -> void:
	var recs: Array = s.records
	if recs.is_empty():
		return
	var r: Dictionary = recs.back()
	if int(r.day) != stamp.day or r.has("migration"):
		return
	# v1.5 PT-202：仅对仍以 next_eligible_total_mins / idle_base / idle_turns 形式存在的旧记录执行迁移并写入 migration；
	# 使用 idle_ticks 的事件溯源记录已无需迁移，跳过写入以避免与 _valid_slot 的迁移校验冲突。
	var legacy: bool = r.has("next_eligible_total_mins") or r.has("idle_base") or r.has("idle_turns")
	if not legacy:
		return
	r.migration = _stamp(stamp)
	dirty = true


func tick_idle(s: Dictionary, stamp: Dictionary, idle: int) -> bool:
	# 达到最长门槛后，空闲计数不再递增，任何档位的门控都不受影响；自定义空闲间隔可高于预设上限。
	var cap: int = int(Defaults.PACE.low.min_idle_turns)
	var ci: Variant = options.get("custom_idle_turns", 0)
	if (ci is int or ci is float) and is_finite(float(ci)) and int(ci) > cap:
		cap = int(ci)
	var full: bool = Rhythm.idle_next(idle, "idle", Defaults.rhythm_context()) > cap
	if full and cap <= 0:
		return true
	var recs: Array = s.records
	var opening: bool = recs.is_empty() or int((recs.back() as Dictionary).day) != stamp.day
	var ticks: Array
	if opening:
		var days: Dictionary = s.get_or_add("opening_ticks", {})
		ticks = days.get_or_add(str(stamp.day), [])
	else:
		var last_rec: Dictionary = recs.back()
		var tick_v: Variant = last_rec.get("idle_ticks")
		ticks = tick_v if tick_v is Array else []
		if not tick_v is Array:
			last_rec["idle_ticks"] = ticks
	# v1.4 P0：满额不再增加条数，但改为滚动替换最旧一条，保留近期地点滑窗；
	# 否则离开原地后 _signature_residence_locked() 永远统计不到 away >= revisit_away_turns。
	var backup: Array = ticks.duplicate() if full else []
	if full:
		while ticks.size() >= cap:
			ticks.pop_front()
	ticks.append(_stamp(stamp))
	if flush():
		return true
	ticks.clear()
	ticks.append_array(backup)
	if opening and ticks.is_empty():
		(s.opening_ticks as Dictionary).erase(str(stamp.day))
	return false


## M1 流言淡化：某条流言（组合键哈希）已被导演注入的次数。由记录推出，读档 trim 后自动回滚。
static func rumor_uses(s: Dictionary, tag: int) -> int:
	var n := 0
	for r: Dictionary in s.records:
		if (r.get("rumor_used") is Dictionary
				and (r.rumor_used as Dictionary).has("tag")
				and int((r.rumor_used as Dictionary).tag) == tag):
			n += 1
	return n


## M3 饮食主题冷却：此角色最近 visits 次来访里是否用过饮食引子。skip_last：PB 时末条是当前待注入的这次，不算。
static func taste_recent(s: Dictionary, cid: String, visits: int, skip_last: bool = true) -> bool:
	if visits <= 0:
		return false  # cooldown_visits = 0 表示关闭饮食冷却
	var seen := 0
	var recs: Array = s.records
	var last: int = recs.size() - (2 if skip_last else 1)
	for i: int in range(last, -1, -1):
		var r: Dictionary = recs[i]
		if r.cid == cid:
			if r.has("taste_used"):
				return true
			seen += 1
			if seen >= visits:
				break
	return false


static func recent_agenda(s: Dictionary, cid: String) -> Array:
	# 当前待注入卡是末条；按此角色的前两次来访取窗口，无事务的来访也让旧事务自然过期。
	var tags := []
	var visits := 0
	var recs: Array = s.records
	for i: int in range(recs.size() - 2, -1, -1):
		var r: Dictionary = recs[i]
		if r.cid == cid:
			if r.get("agenda_used") is Dictionary and (r.agenda_used as Dictionary).has("tag"):
				tags.append(int((r.agenda_used as Dictionary).tag))
			visits += 1
			if visits == 2:
				break
	return tags


# PB 确认开场才解除静默恢复标记；与可选的事务签名一起落盘，失败保留 dirty 重试。
func presented(s: Dictionary, stamp: Dictionary, note: Dictionary) -> void:
	var recs: Array = s.records
	if recs.is_empty():
		return
	var record_: Dictionary = recs.back()
	var gid: String = str(record_.get("group_id", ""))
	if not gid.is_empty():
		# 多人 Saga：同组全部未离场成员统一确认送达；事务签名只记在主记录上。
		var primary: Dictionary = {}
		for i: int in range(recs.size() - 1, -1, -1):
			var gr: Dictionary = recs[i]
			if str(gr.get("group_id", "")) != gid or gr.has("left"):
				continue
			if gr.get("pending", false) == true and not gr.has("opened"):
				gr.erase("pending")
				gr.opened = _stamp(stamp)
			if gr.get("group_member", false) != true and primary.is_empty():
				primary = gr
		record_ = primary if not primary.is_empty() else record_
	else:
		record_.erase("pending")
		record_.opened = _stamp(stamp)
	if note.has("agenda_tag"):
		record_.agenda_used = _stamp(stamp).merged({ "tag": note.agenda_tag })
	# Phase 1B：只记组合键的哈希，不落盘流言正文；饮食引子只记是否用过。
	if note.has("rumor_tag"):
		record_.rumor_used = _stamp(stamp).merged({ "tag": note.rumor_tag })
	if note.get("taste_used", false) == true:
		record_.taste_used = _stamp(stamp)
	dirty = true
	flush()


func _build_primary_record(
	s: Dictionary,
	stamp: Dictionary,
	row: Types.CandidateRow,
	location: String,
	cooldown: int,
	sources: Dictionary,
) -> Dictionary:
	var cid: String = row.cid
	var card_id: String = str(row.card.get("id", ""))
	var track: String = row.track if not row.track.is_empty() else "ambient"
	var rec := {
		"total_mins": stamp.total,
		"hist_len": stamp.hist,
		"day": stamp.day,
		"card": card_id,
		"cid": cid,
		"track": track,
		"location": location,
		"idle_ticks": [],
		"card_until": int(stamp.total) + cooldown,
	}
	if not row.hook_id.is_empty():
		rec["hook_id"] = row.hook_id
	if not row.canonical_key.is_empty():
		rec["canonical_key"] = row.canonical_key
	if not row.group_id.is_empty():
		rec["group_id"] = row.group_id
	if not cid.is_empty():
		rec["presence"] = (s.visitors as Dictionary).get(cid, "")
		rec["pending"] = true
		rec["presence_sources"] = sources
		rec["budget"] = row.budget
		rec["char_until"] = stamp.total + Defaults.CHAR_COOLDOWN
		if row.remote:
			rec["remote"] = true
			rec["remote_until"] = stamp.total + maxi(0, row.remote_cooldown_mins)
	return rec


func _append_group_member_records(
	s: Dictionary,
	stamp: Dictionary,
	row: Types.CandidateRow,
	location: String,
	cooldown: int,
) -> Array[Dictionary]:
	var member_recs: Array[Dictionary] = []
	if not row.has_group_members:
		return member_recs
	var cid: String = row.cid
	var card_id: String = str(row.card.get("id", ""))
	var track: String = row.track if not row.track.is_empty() else "ambient"
	for mraw: Variant in row.group_members:
		if not mraw is Dictionary:
			continue
		var mcid := str((mraw as Dictionary).get("cid", ""))
		if mcid.is_empty() or mcid == cid:
			continue
		var msources: Dictionary = (mraw as Dictionary).get("sources", {})
		var mrec := {
			"total_mins": stamp.total,
			"hist_len": stamp.hist,
			"day": stamp.day,
			"card": card_id,
			"cid": mcid,
			"track": track,
			"location": location,
			"idle_ticks": [],
			"card_until": int(stamp.total) + cooldown,
			"presence": (s.visitors as Dictionary).get(mcid, ""),
			"pending": true,
			"presence_sources": msources,
			"budget": row.budget,
			"char_until": stamp.total + Defaults.CHAR_COOLDOWN,
			"group_member": true,
		}
		if not row.group_id.is_empty():
			mrec["group_id"] = row.group_id
		(s.records as Array).append(mrec)
		member_recs.append(mrec)
	return member_recs


func _build_trigger_entry(
	pair: Dictionary,
	track: String,
	cid: String,
	member_recs: Array[Dictionary],
	pick: Dictionary,
) -> Dictionary:
	# v2：永久账本每条仅附 track/cid 客观事实（严禁固化衍生 cooldown），供卡片/角色冷却脱离 records 滑窗按当前卡面精确重算。
	var trig_entry: Dictionary = pair.duplicate(true)
	trig_entry["track"] = track
	if not cid.is_empty():
		trig_entry["cid"] = cid
	# v1.6 Phase 2 Fix2：多人到场成员（同组提交 / arrival_chars / 同组次成员记录）汇总为客观事实 group_cids，
	# 仅多成员时写入；使组员角色冷却脱离 records 滑窗仍精确重建，绝不固化任何衍生冷却数值。
	var group_cids: Array[String] = []
	if not cid.is_empty():
		group_cids.append(cid)
	for mr: Dictionary in member_recs:
		var mcid: String = str(mr.get("cid", ""))
		if not mcid.is_empty() and not group_cids.has(mcid):
			group_cids.append(mcid)
	var arrival_lists: Array = [pick.get("arrival_chars")]
	if pick.get("card") is Dictionary:
		arrival_lists.append((pick.get("card") as Dictionary).get("arrival_chars"))
	for arr: Variant in arrival_lists:
		if arr is Array:
			for a: Variant in (arr as Array):
				if a is String and not (a as String).is_empty() and not group_cids.has(a):
					group_cids.append(a)
	if group_cids.size() > 1:
		trig_entry["group_cids"] = group_cids
	return trig_entry


func _rollback_record(
	s: Dictionary,
	card_id: String,
	member_recs: Array[Dictionary],
	undo: Dictionary,
) -> void:
	var recs: Array = s.records
	for _mr: Dictionary in member_recs:
		recs.pop_back()
	recs.pop_back()
	var triggers: Dictionary = undo.triggers
	if bool(undo.appended):
		(undo.old_triggers as Array).pop_back()
	elif bool(undo.had_triggers):
		triggers[card_id] = undo.old_triggers
	else:
		triggers.erase(card_id)
	var consumed: Dictionary = undo.consumed
	var old_consumed: Dictionary = undo.old_consumed
	for ck: String in undo.consumed_keys:
		if old_consumed.get(ck) == null:
			consumed.erase(ck)
		else:
			consumed[ck] = old_consumed[ck]
	if bool(undo.had_miss):
		s["track_b_miss"] = undo.old_miss
	_rebuild(s, options, _card_defs)


func record(s: Dictionary, stamp: Dictionary, pick: Dictionary, idle: int, sources: Dictionary) -> bool:
	var row := Types.CandidateRow.from_dict(pick)
	var cid: String = row.cid
	var card_id: String = str(row.card.get("id", ""))
	var track: String = row.track if not row.track.is_empty() else "ambient"
	var location: String = ""
	if stamp.get("location") is String:
		location = str(stamp.location)
	elif pick.get("location") is String:
		location = str(pick.location)
	var cooldown: int = row.cooldown_mins
	if cooldown < 0:
		var card_cd: Variant = row.card.get("cooldown_mins", 0)
		cooldown = int(card_cd) if (card_cd is int or card_cd is float) and is_finite(float(card_cd)) else 0
	var rec := _build_primary_record(s, stamp, row, location, cooldown, sources)
	(s.records as Array).append(rec)
	# v1.5 #2：多人 Saga 全员落盘，确保读档重挂与单角冷却不漏次成员。
	var member_recs := _append_group_member_records(s, stamp, row, location, cooldown)
	# v1.4 永久账本：card_triggers 永不被长度窗口裁剪；consumed_hooks 记录已消费钩子（含外部信箱与单次钩子）。
	var pair: Dictionary = _stamp_pair(stamp)
	var trig_entry := _build_trigger_entry(pair, track, cid, member_recs, pick)
	var triggers: Dictionary = s.get("card_triggers") if s.get("card_triggers") is Dictionary else {}
	s["card_triggers"] = triggers
	var had_triggers: bool = triggers.has(card_id)
	var old_triggers: Variant = triggers.get(card_id)
	var appended: bool = false
	if had_triggers and old_triggers is Array:
		(old_triggers as Array).append(trig_entry)
		appended = true
	else:
		triggers[card_id] = [trig_entry]
	var consumed: Dictionary = s.get("consumed_hooks") if s.get("consumed_hooks") is Dictionary else {}
	s["consumed_hooks"] = consumed
	# v2：consumed_hooks 同时索引 hook_id 与非空 canonical_key（纯事实销账双键）。
	var consumed_keys: Array = []
	if not row.hook_id.is_empty():
		consumed_keys.append(row.hook_id)
	if not row.canonical_key.is_empty() and row.canonical_key != row.hook_id:
		consumed_keys.append(row.canonical_key)
	var old_consumed := {}
	for ck: String in consumed_keys:
		old_consumed[ck] = consumed.get(ck) if consumed.has(ck) else null
		consumed[ck] = pair
	var had_miss: bool = false
	var old_miss: Variant = null
	if track == "signature" and s.has("track_b_miss"):
		had_miss = true
		var cur_miss: Variant = s.get("track_b_miss")
		old_miss = (cur_miss as Dictionary).duplicate(true) if cur_miss is Dictionary else cur_miss
		if old_miss is Dictionary:
			rec["prev_track_b_miss"] = old_miss
		s.erase("track_b_miss")
	_rebuild(s, options, _card_defs)
	if flush():
		s.erase("runtime_gap_stamps")
		return true
	_rollback_record(s, card_id, member_recs, {
		"triggers": triggers,
		"had_triggers": had_triggers,
		"old_triggers": old_triggers,
		"appended": appended,
		"consumed": consumed,
		"consumed_keys": consumed_keys,
		"old_consumed": old_consumed,
		"had_miss": had_miss,
		"old_miss": old_miss,
	})
	return false


## v1.4 外部信箱只读解析：缺文件/JSON 损坏/schema_version != 1/结构非法一律静默跳过（返回空数组），绝不崩溃。
func external_hooks() -> Array:
	var path: String = _persist.file_path(Defaults.EXTERNAL_HOOKS)
	if not FileAccess.file_exists(path):
		return []
	var doc: Variant = _persist.decode(_persist.read_text(Defaults.EXTERNAL_HOOKS))
	if not doc is Dictionary:
		_persist.log_line("external_hooks_skip reason=bad_json")
		return []
	var doc_d: Dictionary = doc
	var version: Variant = doc_d.get("schema_version")
	if not ((version is int or version is float) and is_finite(float(version)) and float(version) == 1.0):
		_persist.log_line("external_hooks_skip reason=bad_version")
		return []
	var hooks: Variant = doc_d.get("hooks")
	if not hooks is Array:
		_persist.log_line("external_hooks_skip reason=hooks_not_array")
		return []
	var out: Array = []
	for raw_v: Variant in (hooks as Array):
		if not raw_v is Dictionary:
			_persist.log_line("external_hooks_skip reason=entry_not_dict")
			continue
		var raw: Dictionary = raw_v
		var hook_id: Variant = raw.get("hook_id")
		if not Schema.valid_hook_id(hook_id) or (hook_id as String).strip_edges().is_empty():
			_persist.log_line("external_hooks_skip reason=bad_hook_id")
			continue
		var char_id: Variant = raw.get("char_id")
		if not Content.identifier(char_id):
			_persist.log_line("external_hooks_skip reason=bad_char_id")
			continue
		var kind: Variant = raw.get("type")
		if not Schema.valid_hook_type(kind):
			_persist.log_line("external_hooks_skip reason=bad_type")
			continue
		var summary: Variant = raw.get("summary")
		if not summary is String:
			_persist.log_line("external_hooks_skip reason=bad_summary")
			continue
		var is_grudge: bool = str(kind) == "grudge" or str(raw.get("kind", "")) == "grudge"
		var nums := {}
		var ok := true
		var days: Array = ["source_day"]
		if not is_grudge:
			days.append("expires_day")
		for k: String in days:
			var v: Variant = raw.get(k)
			if k == "expires_day" and v == null and _whole(raw.get("due_day")):
				v = raw.get("due_day")
			if not _whole(v):
				ok = false
				break
			nums[k] = int(v)
		if not ok:
			_persist.log_line("external_hooks_skip reason=bad_day")
			continue
		var total: Variant = raw.get("source_total_mins")
		var hist: Variant = raw.get("hist_len")
		var source_total: int = int(total) if _whole(total) else -1
		var hist_len: int = int(hist) if _whole(hist) else 0
		var entry := {"hook_id": hook_id, "char_id": char_id, "type": kind, "summary": summary,
			"source_day": nums.source_day,
			"source_total_mins": source_total, "hist_len": hist_len}
		if is_grudge:
			# P1-2：grudge 允许不携带 expires_day；若原档确实提供合法 expires_day/due_day 也照常透传。
			var ed: Variant = raw.get("expires_day")
			if ed == null:
				ed = raw.get("due_day")
			if _whole(ed):
				entry["expires_day"] = int(ed)
		else:
			entry["expires_day"] = nums.expires_day
		if _whole(raw.get("due_day")):
			entry["due_day"] = int(raw.get("due_day"))
		# P1-2：合法非空 kind 原样透传（如小摩擦 grudge 语义），供下游 governor 分流。
		if raw.get("kind") is String and not str(raw.get("kind")).strip_edges().is_empty():
			entry["kind"] = str(raw.kind).strip_edges()
		for field: String in ["origin_event_id", "canonical_id"]:
			if raw.get(field) is String:
				var origin: String = (raw[field] as String).strip_edges()
				if Schema.valid_hook_id(origin):
					entry[field] = origin
		out.append(entry)
	return out


static func _obs_suffix(pool: Dictionary, obs: Dictionary = {}) -> String:
	var src: Dictionary = pool if obs.is_empty() else (obs if pool.is_empty() else pool.merged(obs, true))
	var has_obs := false
	for k: String in ["track", "location", "hook_id", "nothing_w", "miss_streak"]:
		if src.has(k):
			has_obs = true
			break
	if not has_obs:
		return ""
	var trk := str(src.get("track", "-"))
	if trk.is_empty():
		trk = "-"
	var loc := str(src.get("location", "-"))
	if loc.is_empty():
		loc = "-"
	var hid := str(src.get("hook_id", "-"))
	if hid.is_empty():
		hid = "-"
	var nw_val: float = float(src.get("nothing_w", -1.0)) if src.has("nothing_w") else -1.0
	var nw := "-" if nw_val < 0.0 else ("%.3f" % nw_val)
	var streak := int(src.get("miss_streak", 0))
	return " track=%s location=%s hook_id=%s nothing_w=%s miss_streak=%d" % [trk, loc, hid, nw, streak]


func log_turn(outcome: String, pool: Dictionary, obs: Dictionary = {}) -> void:
	var obs_str := _obs_suffix(pool, obs)
	if pool.is_empty() or not pool.has("total"):
		var skipped_v: Variant = pool.get("skipped", {})
		var excl := " excluded=" + JSON.stringify(skipped_v) if skipped_v is Dictionary and not (skipped_v as Dictionary).is_empty() else ""
		_persist.log_line(outcome + " pool=not_evaluated top3=[]" + obs_str + excl)
		return
	var top: Array[String] = []
	for r: Dictionary in Defaults.top_rows(pool):
		top.append("%s/%s:w=%.3f,F=%.3f,hook=%d,recovery=%.3f,k=%d,decay=%.3f,relation=%s,scene_mult=%.3f,roam=%s,remote=%s,explore=%.3f" % [r.card.id, r.cid, r.weight, r.f, r.hooks, r.recovery, r.k, r.decay, r.relation, r.scene_mult, r.roam, r.get("remote", false), float(r.get("explore", 1.0))])
	var arrival: String = pool.get("arrival", "")
	_persist.log_line("%s pool=%.3f early_bonus=%.3f remote_scale=%.4f stranger_scale=%.6f p_roll=%.4f floor=%.3f top3=[%s] excluded=%s scene=%s" % [outcome, pool.total, pool.early_bonus, float(pool.get("remote_scale", 1.0)), pool.scale, pool.p_roll, pool.floor, ";".join(top), JSON.stringify(pool.skipped), pool.scene] + obs_str + (" " + arrival if not arrival.is_empty() else ""))
