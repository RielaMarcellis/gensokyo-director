extends RefCounted
## 只向本 MOD 的目录写入。事件记录是冷却、日额度与近期名单的唯一来源。

const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const STATE: String = "gensokyo_director_state.json"
const CONFIG: String = "gensokyo_director_config.json"
const LOGFILE: String = "gensokyo_director_debug.log"
const EXTERNAL_HOOKS: String = "gensokyo_director_external_hooks.json"
const DEFAULTS_DIR: String = "res://mods/gensokyo_director/defaults"
const LOG_LIMIT: int = 64 * 1024
# 只用来读 v1.0 的旧分钟账，不参与新抽签。
const LEGACY_SPANS := {360:8, 180:5, 90:3}

## v1.5-engine-r1 配置单一真源（SSOT）：以下调参/限幅常量只在本文件定义，其余脚本只引用不复制。
## PACE 双轴节拍五元组：min_idle_turns 有效空闲回合门槛 / tau_mins 指数衰减时间常数 /
## nothing_scale 张力放大空签系数 / relax_min_mins 成功后的温和 Relax 窗口 / pity_div 连空保底除数。
## 具体拟合值由 tests/v1_5_sim_300d.gd 三画像定标后写回本表；每日硬上限已废除。
static var PACE: Variant = {
	"low": {"min_idle_turns": 8, "tau_mins": 360.0, "nothing_scale": 2.4, "relax_min_mins": 90, "pity_div": 1.35},
	"medium": {"min_idle_turns": 5, "tau_mins": 240.0, "nothing_scale": 2.0, "relax_min_mins": 60, "pity_div": 1.35},
	"high": {"min_idle_turns": 3, "tau_mins": 150.0, "nothing_scale": 1.5, "relax_min_mins": 40, "pity_div": 1.35}
}
## 时间轴 Relax 阈值与轨道张力增量（轨道增量按轨道可配置）。
const RHYTHM := {
	"tension_inc": {"ambient": 1.0, "reactive": 1.8, "signature": 1.3},
	"relax_threshold": 2.5,
	"relax_ambient_mult": 0.35,
	"reactive_relax_mult": 0.8,
	"nothing_boost_cap": 3.0,
	"urgency": {"due": 2.5, "d1": 1.8, "d2": 1.45, "d3": 1.25, "undated": 1.5}
}
## PT-105：other_private 场景按房主关系分档（房主本人豁免至 1.0）。
const PRIVATE_RELATIONS := {"owner": 1.0, "companion_close": 0.85, "acquaintance": 0.60, "stranger": 0.25, "high_affection": 30.0}
## 未知第三方新地图默认档案（world.gd / _coerce_nodes / director_engine.node_profile 同读此真源）。
const CATALOG_DEFAULT_OPEN := {"access": "open", "visitor_mode": "prob", "max_tier": 5, "local_mult": 1.0, "traveler_cap": 0.25}
const NEW_DAY_IDLE := 5
const CHAR_COOLDOWN := 180
const W_FLOOR := 40.0
const TIME_SLOTS := ["morning", "noon", "afternoon", "evening", "night"]
const STAY_BUDGET := {"min": 2.0, "max": 8.0}
const HOOK_WINDOW_SIZE := 16
const PROMPT_LIMITS := {"budget": 650, "hook_max": 70, "arrival_max": 35}
const CLAUSE_MARKS := "。！？；，、,.!?;…"

## v1.2 UX：crowd_limit_total = 舞台总立绘硬上限（含主角与同行）；arrival_draw = 到达新地点的回合允许抽签（false 回退旧行为）。
## v1.2 Phase 1A 配置默认值（单一真相源）。只能在 gensokyo_director_config.json 的 options 里手写，面板不显示。
## 逐键安全回退：缺键、类型或范围不符只回退该键；导演从不把这些键写回玩家文件（见 save_options）。
## remote 下的常数都是待拟合的初始值，由 card_tester.py 蒙特卡洛校准；cooldown_mins 以游戏分钟计。
## 注意：本字面量须保持 JSON 兼容（键加引号、无尾逗号、无注释），card_tester.py --store 会直接解析比对。
## v1.5 Wave 0：48 节点静态表已外置到 defaults/node_overrides.json，运行时合成为 OPTION_DEFAULTS["nodes"]。
const NODE_OVERRIDES_PATH := DEFAULTS_DIR + "/node_overrides.json"
static var OPTION_DEFAULTS: Dictionary = _build_option_defaults()
const _OPTION_DEFAULTS_STATIC := {
	"crowd_limit_public": 5,
	"crowd_limit_private": 3,
	"crowd_limit_total": 6,
	"allow_intimacy_visitor": false,
	"arrival_draw": true,
	"max_arrival_retries": 3,
	"trip_window_mins": 60,
	"disabled_nodes": [],
	"private_sub_spot_keywords_extra": [],
	"signature_enabled": true,
	"custom_daily_cap": 0,
	"custom_idle_turns": 0,
	"time_slots": ["morning", "noon", "afternoon", "evening", "night"],
	"stay_budget": {
		"min": 2,
		"max": 8
	},
	"hook_window_size": 16,
	"scoring_curves": {
		"w_floor": 40.0
	},
	"prompt_limits": {
		"budget": 650,
		"hook_max": 70,
		"arrival_max": 35,
		"hook_label": ""
	},
	"reactive": {},
	"rhythm": RHYTHM,
	"private_relations": PRIVATE_RELATIONS,
	"track_b": {
		"min_global_idle": 2,
		"revisit_away_turns": 3,
		"nothing_weight": 120.0,
		"rest_mult": 2.0,
		"nothing_weight_floor": 10.0,
		"rarity_weights": {
			"common": 25.0,
			"uncommon": 40.0,
			"rare": 60.0,
			"landmark": 85.0
		},
		"cadence_cooldown_mins": {
			"short": 720,
			"medium": 1440,
			"long": 2880,
			"once": 0
		}
	},
	"immersion": {
		"enabled": true,
		"pending_power_tier": 5,
		"curfew_min_tier": 5,
		"nocturnal_tag": "夜行",
		"secluded_traveler_mult": 0.25,
		"secluded_local_mult": 2.3,
		"secluded_invited_cap": 0.30,
		"secluded_traveler_cap": 0.20,
		"local_exempt_penalty_tags": ["宅居"],
		"hide_nonlocal_agenda": true,
		"rest_spot_keywords": ["客房", "卧室", "私室", "寝殿"],
		"rest_reason_keywords": ["歇息", "休息", "睡觉", "就寝"]
	},
	"remote": {
		"regions": {
			"chireiden": "underworld",
			"old_hell_street": "underworld",
			"underground_cave": "underworld",
			"thwiki_chireipalace": "underworld",
			"thwiki_oldhell": "underworld",
			"thwiki_blowhole": "underworld",
			"thwiki_deep_road": "underworld",
			"thwiki_blazing_ruins": "underworld",
			"thwiki_reactor": "underworld",
			"th16_backdoor": "backdoor"
		},
		"lore_mobility_floor": {
			"char_koishi_th11": 1.0
		},
		"b_base": 0.35,
		"m_floor": 0.1,
		"tag_factors": {
			"爱热闹": 1.3,
			"爱搞事": 1.3,
			"猎奇": 1.2,
			"宅居": 0.6
		},
		"f_tags_min": 0.5,
		"f_tags_max": 1.6,
		"cap_normal": 0.06,
		"cap_incident": 0.15,
		"related_mult": 1.5,
		"cooldown_mins": 1440,
		"arrival_reasons": {
			"underworld": {
				"normal": [
					"难得上来地表采买几样稀罕物件，顺路过来透透气。",
					"正好到地表替人捎点东西，碰巧绕到这附近歇脚。",
					"在偏远地方待闷了，难得抽空上地表走动一圈。",
					"听说地表最近有新鲜玩意儿，特地上来看看顺便逛逛。",
					"上来地表置办些日用杂货，返程前顺道过来转转。"
				],
				"incident": [
					"最近幻想乡风声不太平，连偏远地方的人也上来打探动静。",
					"听说地表闹了异变，难得上来一趟顺便看看情况。",
					"外头动静传到了偏远地界，特意上来确认没波及自家。",
					"趁着异变闹腾上来打听些风声，顺路路过这里。"
				],
				"related": [
					"这场异变似乎牵连到了自家地界，特意上来查探线索。",
					"地界边缘出现了异变余波，不得不上来地表走一趟。",
					"察觉异变源头和这边有关联，特意赶上来打听近况。"
				]
			},
			"backdoor": {
				"normal": [
					"从后户那边绕出来办点小事，顺路过来看看。",
					"难得从后户之国出来走走，碰巧路过这附近。",
					"受托打听些人间的风声，顺道从后户出来转转。"
				],
				"incident": [
					"幻想乡最近不太平，特意从后户出来打探动静。",
					"外头闹得厉害，被派出来看看是什么情形。"
				],
				"related": [
					"这场异变和后户那边有些牵连，特意出来查探。"
				]
			},
			"_default": {
				"normal": [
					"难得出一趟远门，顺路过来歇歇脚。",
					"从偏远的地界过来办点事，碰巧路过这里。",
					"好久没出远门，趁空出来四处走走。"
				],
				"incident": [
					"最近风声不太平，从远处过来打探些消息。",
					"听说这边闹了异变，特意过来看看情况。"
				],
				"related": [
					"这场异变似乎牵连到自家地界，特意过来查探。"
				]
			}
		}
	},
	"world": {
		"m_min": 0.7,
		"m_max": 1.5,
		"season_match": 1.15,
		"season_off": 0.85,
		"incident_card_tags": [
			"正事",
			"猎奇",
			"调查"
		],
		"incident_boost": 1.3,
		"incident_window_days": 3,
		"incident_fade_days": 3,
		"crisis_by_stage": [
			1.0,
			1.3,
			1.6,
			2.0
		],
		"rumor_holder_mult": 1.15,
		"rumor_max_uses": 2,
		"rumor_max_age_days": 5,
		"rumor_top_n": 3,
		"date_guard_mins": 300,
		"hook_max": 70,
		"rumor_prefix": "若聊得顺，可顺口提起近来的传闻：",
		"incident_hooks": [
			"最近幻想乡不太平，路上不少人在小声议论异变的事。",
			"这几天风声有些紧，谈话间可以带出对异变的一两句担忧。",
			"近来人心有点浮动，异变的传闻在各处慢慢发酵。"
		]
	},
	"taste": {
		"card_ids": [
			"motive_drink",
			"motive_food",
			"mystia_stall"
		],
		"suppress_stage": 2,
		"suppress_mult": 0.5,
		"cooldown_visits": 2,
		"hook_max": 70
	}
}

static func _load_node_overrides() -> Dictionary:
	var file := FileAccess.open(NODE_OVERRIDES_PATH, FileAccess.READ)
	if file == null:
		push_warning("node_overrides.json 缺失，节点白名单退回空表")
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for node: Variant in parsed:
			var entry: Variant = parsed[node]
			if entry is Dictionary and entry.has("max_tier"):
				var tier: Variant = entry["max_tier"]
				if tier is int or tier is float:
					entry["max_tier"] = int(tier)
		return parsed
	push_warning("node_overrides.json 不可解析，节点白名单退回空表")
	return {}

static func _build_option_defaults() -> Dictionary:
	var d: Dictionary = _OPTION_DEFAULTS_STATIC.duplicate(true)
	d["pace_presets"] = PACE.duplicate(true)
	d["nodes"] = _load_node_overrides()
	return d

## 整数配置的取值范围（闭区间）。
const INT_RANGES := {"crowd_limit_public": [1, 20], "crowd_limit_private": [1, 20], "crowd_limit_total": [1, 20],
	"custom_daily_cap": [-1, 1000], "custom_idle_turns": [0, 1000],
	"max_arrival_retries": [0, 20], "trip_window_mins": [1, 1440]}
const PACE_NUMBERS := {"min_idle_turns": [0, 1000], "tau_mins": [1.0, 100000.0], "nothing_scale": [0.0, 100.0],
	"relax_min_mins": [0, 100000], "pity_div": [1.0, 100.0]}
const RHYTHM_NUMBERS := {"relax_threshold": [0.0, 100.0], "relax_ambient_mult": [0.0, 1.0], "reactive_relax_mult": [0.0, 1.0],
	"nothing_boost_cap": [1.0, 100.0]}
const URGENCY_NUMBERS := {"due": [0.0, 10.0], "d1": [0.0, 10.0], "d2": [0.0, 10.0], "d3": [0.0, 10.0], "undated": [1.0, 1.5]}
const TENSION_NUMBERS := {"ambient": [0.0, 100.0], "reactive": [0.0, 100.0], "signature": [0.0, 100.0]}
const PRIVATE_NUMBERS := {"owner": [0.0, 3.0], "companion_close": [0.0, 3.0], "acquaintance": [0.0, 3.0],
	"stranger": [0.0, 3.0], "high_affection": [0.0, 100.0]}
const REMOTE_NUMBERS := {"b_base": [0.0, 1.0], "m_floor": [0.0, 1.0], "f_tags_min": [0.0, 10.0], "f_tags_max": [0.0, 10.0],
	"cap_normal": [0.0, 0.95], "cap_incident": [0.0, 0.95], "related_mult": [0.0, 10.0]}
const REASON_POOLS := ["normal", "incident", "related"]
## Phase 1B 的 world / taste 数值范围（闭区间）；默认值为 int 的键只收整数值。
const WORLD_NUMBERS := {"m_min": [0.0, 1.0], "m_max": [1.0, 10.0], "season_match": [0.0, 10.0], "season_off": [0.0, 10.0],
	"incident_boost": [0.0, 10.0], "incident_window_days": [0, 365], "incident_fade_days": [0, 365],
	"rumor_holder_mult": [0.0, 10.0], "rumor_max_uses": [0, 100], "rumor_max_age_days": [0, 365], "rumor_top_n": [0, 20],
	"date_guard_mins": [0, 1440], "hook_max": [0, 70]}
const TASTE_NUMBERS := {"suppress_stage": [0, 4], "suppress_mult": [0.0, 1.0], "cooldown_visits": [0, 20], "hook_max": [0, 70]}
const REASON_MAX := 35

var directory: String = "user://mods"
var defaults_dir: String = DEFAULTS_DIR
var builtin_packs_dir: String = Content.BUILTIN_PACKS_DIR
var worlds: Dictionary = {}
var loaded: bool = false
var dirty: bool = false
var _config_text: String = ""
var _config_doc: Dictionary = {}
var options: Dictionary = {}
var _packs: Dictionary = {}

func _file(name: String) -> String:
	return directory.path_join(name)

func _open_dir() -> bool:
	var target: String = ProjectSettings.globalize_path(directory) if (directory.begins_with("user://") or directory.begins_with("res://")) else directory
	return DirAccess.dir_exists_absolute(target) or DirAccess.make_dir_recursive_absolute(target) == OK

func _write(name: String, text: String) -> bool:
	if not _open_dir():
		return false
	var path: String = _file(name)
	var f: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	var ok: bool = f.store_string(text)
	f.flush()
	ok = ok and f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK

func log_line(code: String) -> void:
	# 调用点只传原因码、受限 ID 或数值，不拼接正文、路径、显示名或约定原文。
	if not _open_dir():
		return
	var path: String = _file(LOGFILE)
	var exists: bool = FileAccess.file_exists(path)
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	var line: String = "%s %s" % [Time.get_datetime_string_from_system(), code]
	if f.get_position() + line.to_utf8_buffer().size() + 1 > LOG_LIMIT:
		f.close()
		if DirAccess.rename_absolute(path, path + ".1") != OK:
			return
		f = FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			return
	f.store_line(line)
	f.close()

func _decode(text: String) -> Variant:
	var parser: JSON = JSON.new()
	return parser.data if parser.parse(text) == OK else null

func _read_text(name: String) -> String:
	var f: FileAccess = FileAccess.open(_file(name), FileAccess.READ)
	return f.get_as_text() if f != null else ""

func _pack_texts(path: String) -> Dictionary:
	var texts := {}
	var dir := DirAccess.open(path)
	if dir != null:
		for file: String in dir.get_files():
			if file.ends_with(".json"):
				var f := FileAccess.open(path.path_join(file), FileAccess.READ)
				texts[file] = f.get_as_text() if f != null else null
	return texts

func content(name: String) -> Dictionary:
	var exists := FileAccess.file_exists(_file(name))
	var text := _read_text(name) if exists else ""
	var is_events := name == Content.EVENTS
	var packs_dir := _file(Content.PACKS_DIR.get_file())
	var packs := _pack_texts(packs_dir) if is_events else {}
	if exists and _packs.has(name) and _packs[name].exists and _packs[name].text == text and _packs[name].packs == packs:
		return _packs[name].parsed
	if not exists and (name == Content.EVENTS or name == Content.CHARACTERS):
		var default_path: String = defaults_dir.path_join(name)
		if FileAccess.file_exists(default_path):
			var default_file: FileAccess = FileAccess.open(default_path, FileAccess.READ)
			var src_text: String = default_file.get_as_text() if default_file != null else ""
			if not src_text.is_empty():
				if _packs.has(name) and not _packs[name].exists and _packs[name].text == src_text and _packs[name].packs == packs:
					return _packs[name].parsed
				if _write(name, src_text):
					exists = true
					text = src_text
					log_line("seed_default_pack file=" + name)
				else:
					push_warning("【更真实的幻想乡：主动社交生态】默认配置释放失败，将直接从内置只读模板加载：" + name)
					log_line("seed_default_pack_readonly file=" + name)
					text = src_text
	var doc: Variant = _decode(text) if (exists or not text.is_empty()) else null
	var parsed := Content.load_event_packs(doc, packs_dir, builtin_packs_dir) if is_events else Content.characters(doc)
	if parsed.is_empty() or parsed.has("error"):
		doc = Content.sample_events() if is_events else Content.sample_characters()
		parsed = Content.load_event_packs(doc, packs_dir, builtin_packs_dir) if is_events else Content.characters(doc)
		log_line("%s_fallback %s" % ["events" if is_events else "characters", "invalid" if exists else "missing"])
		if not exists:
			text = JSON.stringify(doc, "\t", false)
			exists = _write(name, text)
			if not exists:
				log_line("sample_write_failed")
				text = ""
	for row: Dictionary in parsed.get("rejected", []):
		log_line("events_card_reject pack=%d index=%d card=%s reason=%s" % [row.get("pack", 0), row.index, row.id if not row.id.is_empty() else "-", row.reason])
	_packs[name] = {"exists": exists, "text": text, "packs": packs, "parsed": parsed}
	return parsed

func read_options(schema: Array[Dictionary], create: bool) -> Dictionary:
	var exists: bool = FileAccess.file_exists(_file(CONFIG))
	var text: String = _read_text(CONFIG) if exists else ""
	if not options.is_empty() and text == _config_text:
		return options
	var doc: Variant = _decode(text) if exists else null
	var valid := _valid_options_doc(doc)
	_config_doc = doc if valid else {"options": {}}
	options = _options_from_doc(_config_doc, schema)
	_config_text = text
	if create and not valid:
		if exists:
			log_line("config_rebuilt")
		save_options()
	return options

func peek_options(schema: Array[Dictionary]) -> Dictionary:
	var doc: Variant = _decode(_read_text(CONFIG))
	return _options_from_doc(doc if _valid_options_doc(doc) else {}, schema)

static func _valid_options_doc(doc: Variant) -> bool:
	return doc is Dictionary and doc.get("options", {}) is Dictionary

static func _options_from_doc(doc: Dictionary, schema: Array[Dictionary]) -> Dictionary:
	var raw: Dictionary = doc.get("options", doc)
	var result := {}
	for item: Dictionary in schema:
		result[item.key] = coerce_option(item.key, item.default, raw.get(item.key), item.get("values", []))
	_merge_legacy_regions(result, raw)
	return result

## v1.3：旧 remote.regions 只在 nodes 未显式给 cluster 时补位；nodes 是新单一真源。
static func _merge_legacy_regions(options: Dictionary, raw: Dictionary) -> void:
	var nodes: Variant = options.get("nodes")
	var remote: Variant = raw.get("remote")
	if not nodes is Dictionary or not remote is Dictionary:
		return
	var regions: Variant = remote.get("regions")
	if not regions is Dictionary:
		return
	var user_nodes: Variant = raw.get("nodes")
	for node: Variant in regions:
		var cluster: Variant = regions[node]
		if not node is String or not nodes.has(node) or not cluster is String:
			continue
		var user_row: Variant = user_nodes.get(node) if user_nodes is Dictionary else null
		if user_row is Dictionary and user_row.has("cluster"):
			continue
		var row: Dictionary = nodes[node]
		if cluster.is_empty():
			row.erase("cluster")
		elif Content.identifier(cluster):
			row["cluster"] = cluster

## GensokyoDirector 把这些项追加到自己的 OPT_META 之后。
static func option_schema() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in OPTION_DEFAULTS:
		out.append({"key": key, "default": OPTION_DEFAULTS[key], "hidden": true})
	return out

static func _in(v: Variant, lo: float, hi: float) -> bool:
	return Content.finite(v) and float(v) >= lo and float(v) <= hi

## 逐键回退。v1.1 项与旧行为一致（同类型且在 values 内）；新增的整数项接受 JSON 读出的整数值浮点。
static func coerce_option(key: String, fallback: Variant, value: Variant, values: Array = []) -> Variant:
	if typeof(value) == TYPE_NIL:
		return fallback.duplicate(true) if fallback is Dictionary else fallback
	match typeof(fallback):
		TYPE_ARRAY:
			# v1.5 Wave 1A：节点黑名单按节点 ID 规则清洗（长 ID 合法），额外私密词仍只收短关键词。
			match key:
				"disabled_nodes":
					return _node_ids(value)
				"private_sub_spot_keywords_extra":
					return _keywords(value)
			return fallback.duplicate(true)
		TYPE_BOOL:
			return value if value is bool else fallback
		TYPE_INT:
			if not Content.finite(value) or float(value) != floor(float(value)):
				return fallback
			if INT_RANGES.has(key) and not _in(value, INT_RANGES[key][0], INT_RANGES[key][1]):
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
					return _coerce_block(value, OPTION_DEFAULTS.world, WORLD_NUMBERS, ["incident_card_tags"], ["incident_hooks"], ["rumor_prefix"])
				"taste":
					return _coerce_block(value, OPTION_DEFAULTS.taste, TASTE_NUMBERS, ["card_ids"], [], [])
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
			return fallback.duplicate(true)
	return fallback

## world / taste 通用逐项回退：数值按范围、列表只收非空字符串，整块换成玩家值前先确认非空。
static func _coerce_block(raw: Variant, base: Dictionary, numbers: Dictionary, id_lists: Array, text_lists: Array, texts: Array) -> Dictionary:
	var d: Dictionary = base.duplicate(true)
	if not raw is Dictionary:
		return d
	for k: String in numbers:
		var v: Variant = raw.get(k)
		if not _in(v, numbers[k][0], numbers[k][1]):
			continue
		if base[k] is int:
			if float(v) == floor(float(v)):
				d[k] = int(v)
		else:
			d[k] = float(v)
	for k: String in id_lists:
		var v: Variant = raw.get(k)
		if v is Array and not v.is_empty() and v.all(func(x: Variant) -> bool: return x is String and not x.strip_edges().is_empty()):
			d[k] = v.duplicate()
	for k: String in text_lists:
		var lines := _reason_lines(raw.get(k), 70)
		if not lines.is_empty():
			d[k] = lines
	for k: String in texts:
		var v: Variant = raw.get(k)
		if v is String and not v.strip_edges().is_empty() and v.length() <= 30 and not "{" in v:
			d[k] = v
	if d.has("crisis_by_stage"):
		var c: Variant = raw.get("crisis_by_stage")
		if c is Array and c.size() == 4 and c.all(func(x: Variant) -> bool: return _in(x, 0.0, 10.0)):
			d.crisis_by_stage = c.map(func(x: Variant) -> float: return float(x))
	if d.has("m_min") and float(d.m_min) > float(d.m_max):
		d.m_min = base.m_min
		d.m_max = base.m_max
	return d

static func _reason_lines(v: Variant, limit: int = REASON_MAX) -> Array:
	var out: Array = []
	if v is Array:
		for line: Variant in v:
			if line is String:
				var text: String = line.strip_edges()
				if not text.is_empty() and text.length() <= limit and not "{" in text and not "}" in text:
					out.append(text)
	return out

## remote 逐项回退。regions / lore_mobility_floor / tag_factors / arrival_reasons 是开放映射：
## 玩家条目覆盖或追加默认值；regions 里把值写成空字符串表示移除该默认节点。
static func _coerce_remote(raw: Variant) -> Dictionary:
	var d: Dictionary = OPTION_DEFAULTS.remote.duplicate(true)
	if not raw is Dictionary:
		return d
	for k: String in REMOTE_NUMBERS:
		if raw.has(k) and _in(raw[k], REMOTE_NUMBERS[k][0], REMOTE_NUMBERS[k][1]):
			d[k] = float(raw[k])
	if float(d.f_tags_min) > float(d.f_tags_max):
		d.f_tags_min = OPTION_DEFAULTS.remote.f_tags_min
		d.f_tags_max = OPTION_DEFAULTS.remote.f_tags_max
	var cd: Variant = raw.get("cooldown_mins")
	if _in(cd, 0.0, 100000.0) and float(cd) == floor(float(cd)):
		d.cooldown_mins = int(cd)
	var regions: Variant = raw.get("regions")
	if regions is Dictionary:
		for node: Variant in regions:
			var cluster: Variant = regions[node]
			if not Content.identifier(node) or not cluster is String:
				continue
			if cluster.is_empty():
				d.regions.erase(node)
			elif Content.identifier(cluster):
				d.regions[node] = cluster
	var lore: Variant = raw.get("lore_mobility_floor")
	if lore is Dictionary:
		for cid: Variant in lore:
			if Content.identifier(cid) and _in(lore[cid], 0.0, 1.0):
				d.lore_mobility_floor[cid] = float(lore[cid])
	var tags: Variant = raw.get("tag_factors")
	if tags is Dictionary:
		for tag: Variant in tags:
			if tag is String and not tag.strip_edges().is_empty() and _in(tags[tag], 0.01, 10.0):
				d.tag_factors[tag] = float(tags[tag])
	var reasons: Variant = raw.get("arrival_reasons")
	if reasons is Dictionary:
		for cluster: Variant in reasons:
			if not Content.identifier(cluster) or not reasons[cluster] is Dictionary:
				continue
			for pool: String in REASON_POOLS:
				var lines := _reason_lines(reasons[cluster].get(pool))
				if not lines.is_empty():
					var slot: Dictionary = d.arrival_reasons.get_or_add(cluster, {})
					slot[pool] = lines
	return d

## v1.3 节点单一表：逐节点合并默认档案；未知节点按 SPEC 默认 open / max_tier=5。
static func _coerce_nodes(raw: Variant) -> Dictionary:
	var d: Dictionary = OPTION_DEFAULTS.nodes.duplicate(true)
	if not raw is Dictionary:
		return d
	for node: Variant in raw:
		if not node is String or not Content.identifier(node):
			continue
		var value: Variant = raw[node]
		if not value is Dictionary:
			continue
		var base: Dictionary = d.get(node, CATALOG_DEFAULT_OPEN).duplicate(true)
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
			elif text is String and text.is_empty():
				base.erase(field)
		if value.has("residents"):
			var residents: Variant = value.residents
			if residents is Array and not residents.is_empty() and residents.all(func(x: Variant) -> bool: return x is String and Content.identifier(x)):
				base.residents = residents.duplicate()
		var mode: Variant = value.get("visitor_mode")
		if mode is String and mode in ["prob", "whitelist"]:
			base.visitor_mode = mode
		if value.has("allowed_visitors"):
			var visitors: Variant = value.allowed_visitors
			if visitors is Array and visitors.all(func(x: Variant) -> bool: return x is String and Content.identifier(x)):
				base.allowed_visitors = visitors.duplicate()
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
		for item: Variant in v:
			if item is String:
				var text: String = item.strip_edges()
				if not text.is_empty() and text.length() <= 20 and text not in out:
					out.append(text)
	return out

## 节点 ID 专用清洗：合法 ASCII 标识符即可，禁止复用 20 字短关键词上限
## （scarlet_devil_mansion_interior / thwiki_user_* 等长 ID 必须保留）。
const NODE_ID_MAX_CHARS := 128

static func _node_ids(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for item: Variant in v:
			if item is String:
				var text: String = item.strip_edges()
				if not text.is_empty() and text.length() <= NODE_ID_MAX_CHARS \
						and text.is_valid_ascii_identifier() and text not in out:
					out.append(text)
	return out

static func _coerce_immersion(raw: Variant) -> Dictionary:
	var d: Dictionary = OPTION_DEFAULTS.immersion.duplicate(true)
	if not raw is Dictionary:
		return d
	for key: String in ["enabled", "hide_nonlocal_agenda"]:
		if raw.get(key) is bool:
			d[key] = raw[key]
	for key: String in ["pending_power_tier", "curfew_min_tier"]:
		var v: Variant = raw.get(key)
		var hi: int = 5 if key == "pending_power_tier" else 6
		if Content.finite(v) and float(v) == floor(float(v)) and 0 <= float(v) and float(v) <= hi:
			d[key] = int(v)
	var tag: Variant = raw.get("nocturnal_tag")
	if tag is String and not tag.strip_edges().is_empty() and tag.length() <= 10:
		d.nocturnal_tag = tag.strip_edges()
	var mult: Variant = raw.get("secluded_traveler_mult")
	if _in(mult, 0.0, 1.0):
		d.secluded_traveler_mult = float(mult)
	var local_mult: Variant = raw.get("secluded_local_mult")
	if _in(local_mult, 1.0, 4.0):
		d.secluded_local_mult = float(local_mult)
	for cap_key: String in ["secluded_invited_cap", "secluded_traveler_cap"]:
		var cap: Variant = raw.get(cap_key)
		if _in(cap, 0.0, 0.6):
			d[cap_key] = float(cap)
	var exempt: Array = _keywords(raw.get("local_exempt_penalty_tags"))
	if not exempt.is_empty():
		d.local_exempt_penalty_tags = exempt
	for key: String in ["rest_spot_keywords", "rest_reason_keywords"]:
		var words: Array = _keywords(raw.get(key))
		if not words.is_empty():
			d[key] = words
	return d

static func _coerce_reactive(raw: Variant) -> Dictionary:
	var d: Dictionary = OPTION_DEFAULTS.reactive.duplicate(true)
	if not raw is Dictionary:
		return d
	# v1.5：reactive.daily_cap 已废除，老存档中的该键读取后平滑忽略。
	return d

static func _coerce_pace_presets(raw: Variant) -> Dictionary:
	var d: Dictionary = PACE.duplicate(true)
	if not raw is Dictionary:
		return d
	for freq: String in d:
		var row: Variant = (raw as Dictionary).get(freq)
		if not row is Dictionary:
			continue
		for key: String in d[freq]:
			var v: Variant = (row as Dictionary).get(key)
			if not _in(v, PACE_NUMBERS[key][0], PACE_NUMBERS[key][1]):
				continue
			if d[freq][key] is int:
				if float(v) == floor(float(v)):
					d[freq][key] = int(v)
			else:
				d[freq][key] = float(v)
	return d

static func _coerce_rhythm(raw: Variant) -> Dictionary:
	var d: Dictionary = RHYTHM.duplicate(true)
	if not raw is Dictionary:
		return d
	for key: String in RHYTHM_NUMBERS:
		var v: Variant = (raw as Dictionary).get(key)
		if _in(v, RHYTHM_NUMBERS[key][0], RHYTHM_NUMBERS[key][1]):
			d[key] = float(v)
	var inc: Variant = (raw as Dictionary).get("tension_inc")
	if inc is Dictionary:
		for track: String in TENSION_NUMBERS:
			var v: Variant = (inc as Dictionary).get(track)
			if _in(v, TENSION_NUMBERS[track][0], TENSION_NUMBERS[track][1]):
				d.tension_inc[track] = float(v)
	var urg: Variant = (raw as Dictionary).get("urgency")
	if urg is Dictionary:
		for key: String in URGENCY_NUMBERS:
			var v: Variant = (urg as Dictionary).get(key)
			if _in(v, URGENCY_NUMBERS[key][0], URGENCY_NUMBERS[key][1]):
				d.urgency[key] = float(v)
	return d

static func _coerce_private_relations(raw: Variant) -> Dictionary:
	var d: Dictionary = PRIVATE_RELATIONS.duplicate(true)
	if not raw is Dictionary:
		return d
	for key: String in PRIVATE_NUMBERS:
		var v: Variant = (raw as Dictionary).get(key)
		if _in(v, PRIVATE_NUMBERS[key][0], PRIVATE_NUMBERS[key][1]):
			d[key] = float(v)
	return d

static func _coerce_track_b(raw: Variant) -> Dictionary:
	var d: Dictionary = OPTION_DEFAULTS.track_b.duplicate(true)
	if not raw is Dictionary:
		return d
	for key: String in ["min_global_idle", "revisit_away_turns"]:
		var v: Variant = raw.get(key)
		if _in(v, 0.0, 100.0) and float(v) == floor(float(v)):
			d[key] = int(v)
	for key: String in ["nothing_weight", "nothing_weight_floor"]:
		var v: Variant = raw.get(key)
		if _in(v, 0.0, 100000.0):
			d[key] = float(v)
	for key: String in ["rest_mult", "pity_div"]:
		var v: Variant = raw.get(key)
		if _in(v, 1.0, 10.0):
			d[key] = float(v)
	var rarity: Variant = raw.get("rarity_weights")
	if rarity is Dictionary:
		for tier: String in d.rarity_weights:
			var v: Variant = rarity.get(tier)
			if _in(v, 0.0, 1000.0):
				d.rarity_weights[tier] = float(v)
	var cadence: Variant = raw.get("cadence_cooldown_mins")
	if cadence is Dictionary:
		for tier: String in d.cadence_cooldown_mins:
			var v: Variant = cadence.get(tier)
			if _in(v, 0.0, 1000000.0) and float(v) == floor(float(v)):
				d.cadence_cooldown_mins[tier] = int(v)
	return d

func save_options() -> bool:
	var doc := _config_doc.duplicate(true)
	var raw: Dictionary = doc.get("options", doc)
	for key: String in options:
		# v1.2 高级项只由玩家手写：不回写默认值，免得把待拟合常数冻结在玩家文件里；玩家写过的原样保留。
		if not OPTION_DEFAULTS.has(key):
			raw[key] = options[key]
	var text: String = JSON.stringify(doc, "\t")
	if not _write(CONFIG, text):
		log_line("config_write_failed")
		return false
	_config_doc = doc
	_config_text = text
	return true

static func _whole(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n >= 0 and n == floor(n)

static func _stamp_ok(v: Variant) -> bool:
	if not (v is Dictionary and _whole(v.get("total_mins")) and _whole(v.get("hist_len"))):
		return false
	return not v.has("location") or v.get("location") is String

static func _valid_ticks(ticks: Variant, day: int) -> bool:
	if not ticks is Array or ticks.size() > int(INT_RANGES["custom_idle_turns"][1]):
		return false
	return ticks.all(func(t: Variant) -> bool: return _stamp_ok(t) and floori(t.total_mins / 1440.0) == day)

static func _valid_slot(s: Variant) -> bool:
	if not s is Dictionary or not s.get("records") is Array or not s.get("visitors") is Dictionary:
		return false
	var opening: Variant = s.get("opening_ticks", {})
	if not opening is Dictionary:
		return false
	var visited: Variant = s.get("visited_nodes", {})
	if not visited is Dictionary:
		return false
	for node: Variant in visited:
		if not Content.identifier(node) or not _stamp_ok(visited[node]):
			return false
	for day: Variant in opening:
		if not day is String or not day.is_valid_int() or not _valid_ticks(opening[day], int(day)):
			return false
	for r: Variant in s.records:
		if not r is Dictionary or not Content.identifier(r.get("card")) or not r.get("cid") is String:
			return false
		for k: String in ["total_mins", "hist_len", "day"]:
			if not _whole(r.get(k)):
				return false
		if floori(float(r.total_mins) / 1440.0) != int(r.day):
			return false
		var has_clock: bool = r.has("idle_base") or r.has("idle_turns") or r.has("idle_ticks")
		if r.has("next_eligible_total_mins") or not has_clock:
			if not _whole(r.get("next_eligible_total_mins")) or r.next_eligible_total_mins < r.total_mins:
				return false
		if r.has("idle_ticks") and not _valid_ticks(r.get("idle_ticks"), int(r.day)):
			return false
		for field: String in ["idle_base", "idle_turns"]:
			if r.has(field) and (not _whole(r[field]) or r[field] > int(INT_RANGES["custom_idle_turns"][1])):
				return false
		if r.has("migration"):
			# v1.5：事件溯源记录以 idle_ticks 为迁移载体，不强制 next_eligible_total_mins；
			# 旧式迁移记录仍要求 next_eligible_total_mins + 时钟字段。兼容历史误标记稳妥读回。
			if not _stamp_ok(r.migration) or not has_clock:
				return false
			if not r.has("idle_ticks") and not _whole(r.get("next_eligible_total_mins")):
				return false
		if r.has("agenda_used") and (not _stamp_ok(r.agenda_used) or not _whole(r.agenda_used.get("tag"))):
			return false
		if r.has("rumor_used") and (not _stamp_ok(r.rumor_used) or not _whole(r.rumor_used.get("tag")) or r.cid.is_empty()):
			return false
		if r.has("taste_used") and (not _stamp_ok(r.taste_used) or r.cid.is_empty()):
			return false
		for k: String in ["card_until", "char_until", "remote_until"]:
			if r.has(k) and (not _whole(r[k]) or r[k] < r.total_mins):
				return false
		if r.has("remote") != r.has("remote_until") or (r.has("remote") and (r.remote != true or r.cid.is_empty())):
			return false
		if r.has("opened") and (not _stamp_ok(r.opened) or r.cid.is_empty() or r.has("pending")):
			return false
		if r.has("pending") and (not r.pending is bool or r.cid.is_empty()):
			return false
		if not r.cid.is_empty():
			if not Content.identifier(r.cid) or not _signature_valid(r.get("presence")):
				return false
			if r.has("presence_sources"):
				var sources: Variant = r.presence_sources
				if not sources is Dictionary or sources.get("sm", sources.get("gs")) != r.presence:
					return false
				for side: Variant in sources:
					if side not in ["sm", "gs"] or not _signature_valid(sources[side]):
						return false
			if not Content.finite(r.get("budget", 2)) or r.get("budget", 2) < 2 or r.get("budget", 2) > 8:
				return false
		elif r.has("presence") or r.has("presence_sources") or r.has("left") or r.has("char_until"):
			return false
		if r.has("left") and (not r.left is Dictionary or not _whole(r.left.get("total_mins")) or not _whole(r.left.get("hist_len"))):
			return false
	for cid: Variant in s.visitors:
		if not Content.identifier(cid) or not _signature_valid(s.visitors[cid]):
			return false
	return true

static func _signature_valid(v: Variant) -> bool:
	return v is String and v.length() == 32 and v.is_valid_hex_number(false)

func _read_worlds() -> Variant:
	var data: Variant = _decode(_read_text(STATE))
	if not (data is Dictionary and data.get("version") == 1 and data.get("worlds") is Dictionary):
		return null
	for key: Variant in data.worlds:
		if not key is String or key.length() != 32 or not _valid_slot(data.worlds[key]):
			return null
	return data.worlds

func peek_slot(key: String) -> Dictionary:
	if key.is_empty():
		return {}
	if loaded:
		return worlds.get(key, {})
	# 暂停状态下重挂时，读已有额度，不启动账本或自愈写盘。
	var stored: Variant = _read_worlds()
	if not stored is Dictionary or not stored.has(key):
		return {}
	var bucket: Dictionary = stored[key]
	_rebuild(bucket, options)
	return bucket

func load_state() -> bool:
	if loaded:
		return not dirty or flush()
	worlds = {}
	var exists: bool = FileAccess.file_exists(_file(STATE))
	var stored: Variant = _read_worlds() if exists else null
	loaded = true
	if stored is Dictionary:
		worlds = stored
		for s: Dictionary in worlds.values():
			if not s.has("card_until") or not s.has("char_until") or not s.has("card_triggers") or not s.has("consumed_hooks"):
				dirty = true
			_rebuild(s, options)
			if s.has("card_triggers_corrupt") or s.has("consumed_hooks_corrupt"):
				dirty = true
		return not dirty or flush()
	log_line("state_rebuilt " + ("invalid" if exists else "missing"))
	return flush()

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
		var prev: Variant = prev_worlds.get(key)
		if not (s is Dictionary and prev is Dictionary):
			continue
		for field: String in ["card_triggers", "consumed_hooks"]:
			if s.get(field + "_corrupt", false) == true and prev.has(field):
				s[field] = prev[field]
	return out

func flush() -> bool:
	var doc := {"version": 1, "worlds": _corrupt_safe_worlds() if _has_corrupt() else worlds}
	dirty = not _write(STATE, JSON.stringify(doc))
	if dirty:
		log_line("state_write_failed")
	return not dirty

func slot(key: String) -> Dictionary:
	if not worlds.has(key):
		worlds[key] = {"records": [], "visitors": {}, "card_triggers": {}, "consumed_hooks": {}}
		_rebuild(worlds[key], options)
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
		if not key is String or key.is_empty() or key.length() > 128:
			return false
		if not _stamp_ok(v[key]):
			return false
	return true

static func _stamp_pair(stamp: Dictionary) -> Dictionary:
	var tm: int = int(stamp.get("total_mins", stamp.get("total", 0)))
	var hl: int = int(stamp.get("hist_len", stamp.get("hist", 0)))
	var out := {"total_mins": tm, "hist_len": hl}
	var loc: String = str(stamp.get("location", ""))
	if not loc.is_empty():
		out["location"] = loc
	return out

static func _rebuild(s: Dictionary, options: Dictionary = {}) -> void:
	var recent: Array[String] = []
	var cards := {}
	var people := {}
	var remote_until := -1
	for r: Dictionary in s.records:
		if r.has("remote_until"):
			remote_until = maxi(remote_until, int(r.remote_until))
		# 旧记录只有全局冷却；不追溯加锁。新卡的冷却固定在其触发时刻。
		cards[r.card] = maxi(cards.get(r.card, 0), int(r.get("card_until", r.total_mins)))
		if r.cid != "":
			people[r.cid] = maxi(people.get(r.cid, 0), int(r.get("char_until", r.total_mins)))
			recent.append(r.cid)
			if recent.size() > 10:
				recent.pop_front()
	s.next_eligible_total_mins = int(s.records.back().get("next_eligible_total_mins", 0)) if not s.records.is_empty() else 0
	s.recent_cast = recent
	s.card_until = cards
	s.char_until = people
	s.remote_until = remote_until  # M2 远客冷却：由记录推出，读档裁剪后自动回滚。
	# v1.4 永久账本：老存档缺字段补空；字段存在但格式非法则保留损坏标记（fail-closed 拦截限次卡与外部钩子）。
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
	var miss: Variant = s.get("track_b_miss")
	if miss != null and not (miss is Dictionary and _whole(miss.get("streak")) and (miss.get("stamp", {}) is Dictionary)):
		s["track_b_miss"] = {"streak": 0, "stamp": {}}
	# v1.5：事件折叠与节奏重建统一由调用方传入真实 options，仅在此重算一次，避免 low/high 误按 medium 衰减。
	Rules.rebuild_rhythm(s, options)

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

## v1.4-r3：signature 连续落空（CK3 保底）状态，随记录一起落盘，trim() 按全局时间回退。
static func track_b_miss_streak(s: Dictionary) -> int:
	var miss: Variant = s.get("track_b_miss")
	return int(miss.streak) if miss is Dictionary and _whole(miss.get("streak")) else 0

func mark_track_b_miss(s: Dictionary, streak: int, stamp: Dictionary) -> void:
	s["track_b_miss"] = {"streak": maxi(0, streak), "stamp": _stamp_pair(stamp)}
	dirty = true

## 中文/英文标点边界智能截断：先回找最近标点，无标点才按字符上限截断，统一补中文省略号。
static func smart_truncate(text: String, limit: int) -> String:
	var clean: String = text.strip_edges()
	if limit <= 0 or clean.length() <= limit:
		return clean
	var cut := -1
	for i: int in range(mini(limit, clean.length()) - 1, -1, -1):
		if CLAUSE_MARKS.contains(clean[i]):
			cut = i
			break
	return (clean.left(limit) if cut < 0 else clean.left(cut + 1)) + "……"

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
		var kept: Array = opening[day].filter(func(t: Dictionary) -> bool: return not _future(t, total, hist, location))
		if kept.size() != opening[day].size():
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
			if prev_miss is Dictionary and _whole(prev_miss.get("streak")) and _stamp_ok(prev_miss.get("stamp")) and not _future(prev_miss.stamp, total, hist, location):
				var prev_key: Array = [int(prev_miss.stamp.total_mins), int(prev_miss.stamp.hist_len)]
				if restore_miss == null or prev_key[0] > restore_key[0] or (prev_key[0] == restore_key[0] and prev_key[1] > restore_key[1]):
					restore_miss = (prev_miss as Dictionary).duplicate(true)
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
		for card_id: String in triggers.keys():
			var arr: Variant = triggers[card_id]
			if not arr is Array:
				continue
			var kept: Array = arr.filter(func(t: Variant) -> bool: return _keep_ledger(t, total, hist, location))
			if kept.size() != arr.size():
				changed = true
				if kept.is_empty():
					triggers.erase(card_id)
				else:
					triggers[card_id] = kept
	var consumed: Variant = s.get("consumed_hooks")
	if consumed is Dictionary:
		for hook_id: String in consumed.keys():
			var stamp: Variant = consumed[hook_id]
			if stamp is Dictionary and _future(stamp, total, hist, location):
				consumed.erase(hook_id)
				changed = true
	# v1.4-r3 CK3 空签保底状态随 SL 回退：仅在本条连空戳之前读档才清零连击。
	# 被裁掉的未来 signature 记录带有命中前连败快照时，按时间戳校验后恢复最贴近切分点的有效状态（与 void_pending 对齐）。
	var miss: Variant = s.get("track_b_miss")
	var miss_future: bool = miss is Dictionary and miss.get("stamp") is Dictionary and (miss.stamp as Dictionary).has("total_mins") and _future(miss.stamp, total, hist, location)
	var miss_missing: bool = not (miss is Dictionary) or not (miss.get("stamp") is Dictionary) or (miss.get("stamp") as Dictionary).is_empty()
	if restore_miss != null and (miss_missing or miss_future):
		s["track_b_miss"] = restore_miss
		changed = true
	elif miss_future:
		s["track_b_miss"] = {"streak": 0, "stamp": {}}
		changed = true
	if changed:
		s.records = past
		_rebuild(s, options)
		log_line("trim_future")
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
	for i: int in range(s.records.size() - 1, -1, -1):
		var r: Dictionary = s.records[i]
		if r.cid == cid and not r.has("left"):
			return r.get("pending", false) == true and not r.has("opened")
	return false

## v1.2 UX（P0-2）：撤销未出场访客的整条记录（幽灵记账）。删除后由 _rebuild 从剩余记录重新推出
## 当日次数、空闲进度、角色 / 卡 / 远客冷却与连庄名单，等于这次抽签从未发生。已送达（opened）的记录不动。
func void_pending(s: Dictionary, cid: String) -> bool:
	for i: int in range(s.records.size() - 1, -1, -1):
		var r: Dictionary = s.records[i]
		if r.cid != cid or r.has("left"):
			continue
		if r.get("pending", false) != true or r.has("opened"):
			return false
		var removed: Dictionary = r
		s.records.remove_at(i)
		var visitors: Variant = s.get("visitors")
		if visitors is Dictionary:
			visitors.erase(cid)
		# v1.4 永久账本同步撤回：回退该记录写入的 card_triggers 与 consumed_hooks，驻留锁与当日次数由 records 自然恢复。
		var pair: Dictionary = _stamp_pair(removed)
		var triggers: Variant = s.get("card_triggers")
		if triggers is Dictionary and removed.get("card") is String:
			var card_id: String = removed.card
			var arr: Variant = triggers.get(card_id)
			if arr is Array:
				for j: int in range(arr.size() - 1, -1, -1):
					if arr[j] is Dictionary and int(arr[j].total_mins) == int(pair.total_mins) and int(arr[j].hist_len) == int(pair.hist_len):
						arr.remove_at(j)
						break
				if arr.is_empty():
					triggers.erase(card_id)
		var consumed: Variant = s.get("consumed_hooks")
		if consumed is Dictionary and removed.get("hook_id") is String and not str(removed.hook_id).is_empty():
			var hook_id: String = removed.hook_id
			var stamp: Variant = consumed.get(hook_id)
			if stamp is Dictionary and int(stamp.total_mins) == int(pair.total_mins) and int(stamp.hist_len) == int(pair.hist_len):
				consumed.erase(hook_id)
		if removed.get("prev_track_b_miss") is Dictionary:
			s["track_b_miss"] = (removed.prev_track_b_miss as Dictionary).duplicate(true)
		_rebuild(s, options)
		dirty = true
		return true
	return false

func close_visit(s: Dictionary, cid: String, stamp: Dictionary) -> void:
	for i: int in range(s.records.size() - 1, -1, -1):
		var r: Dictionary = s.records[i]
		if r.cid == cid and not r.has("left"):
			r.left = {"total_mins": stamp.total, "hist_len": stamp.hist}
			return

static func today(s: Dictionary, day: int) -> int:
	var count: int = 0
	for r: Dictionary in s.records:
		if int(r.day) == day and r.get("track", "ambient") == "ambient" and r.get("group_member", false) != true:
			count += 1
	return count

## custom_daily_cap 的口径：当日全轨道成功触发总数（ambient / reactive / signature 一并计入；多人次成员不重复计费）。
static func day_total(s: Dictionary, day: int) -> int:
	var count: int = 0
	for r: Dictionary in s.records:
		if int(r.day) == day and r.get("group_member", false) != true:
			count += 1
	return count

static func _ticks(r: Dictionary) -> Array:
	var t: Variant = r.get("idle_ticks", [])
	return t if t is Array else []

## 当天首签之前用新日基数；触发后用该记录的基数。两段各自留时间戳，撤回首签也能恢复日初进度。
static func idle_count(s: Dictionary, day: int, total: int, frequency: String) -> int:
	if s.get("records", []).is_empty() or int(s.records.back().day) != day:
		var base := Rules.idle_next(0, "new_day")
		if not s.get("records", []).is_empty():
			var left: Dictionary = s.records.back().get("left", {})
			@warning_ignore("integer_division")
			if not left.is_empty() and int(left.total_mins) / 1440 == day:
				base = 0
		return base + s.get("opening_ticks", {}).get(str(day), []).size()
	var r: Dictionary = s.records.back()
	var ticks: int = _ticks(r).size()
	if r.has("idle_base"):
		return int(r.idle_base) + ticks
	if not r.has("next_eligible_total_mins"):
		return ticks  # B 批的 idle_turns 是触发时的门槛，不是已走回合。
	var span := int(r.next_eligible_total_mins) - int(r.total_mins)
	if span <= 0:
		return int(PACE.low.min_idle_turns)
	var threshold := int(LEGACY_SPANS.get(span, Rules.pace_of(frequency).min_idle_turns))
	if r.has("idle_turns"):  # B 批已折算的旧分钟档：迁移时尚欠的回合数固定。
		return threshold - int(r.idle_turns) + ticks
	return threshold - ceili(threshold * clampf(float(r.next_eligible_total_mins - total) / span, 0.0, 1.0))

static func _stamp(s: Dictionary) -> Dictionary:
	var out := {"total_mins":s.total, "hist_len":s.hist}
	# v1.4 移动轨迹：带地点的时间戳用于判断“离开当前地点满 N 回合再回”的驻留锁解除。
	if s.get("location") is String and not str(s.location).is_empty():
		out["location"] = s.location
	return out

func migrate_clock(s: Dictionary, stamp: Dictionary, frequency: String) -> void:
	if s.records.is_empty():
		return
	var r: Dictionary = s.records.back()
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
	var cap: int = int(PACE.low.min_idle_turns)
	var ci: Variant = options.get("custom_idle_turns", 0)
	if (ci is int or ci is float) and is_finite(float(ci)) and int(ci) > cap:
		cap = int(ci)
	var full: bool = Rules.idle_next(idle, "idle") > cap
	if full and cap <= 0:
		return true
	var opening: bool = s.records.is_empty() or int(s.records.back().day) != stamp.day
	var ticks: Array
	if opening:
		var days: Dictionary = s.get_or_add("opening_ticks", {})
		ticks = days.get_or_add(str(stamp.day), [])
	else:
		var tick_v: Variant = s.records.back().get("idle_ticks")
		ticks = tick_v if tick_v is Array else []
		if not tick_v is Array:
			s.records.back()["idle_ticks"] = ticks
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
		s.opening_ticks.erase(str(stamp.day))
	return false

## M1 流言淡化：某条流言（组合键哈希）已被导演注入的次数。由记录推出，读档 trim 后自动回滚。
static func rumor_uses(s: Dictionary, tag: int) -> int:
	var n := 0
	for r: Dictionary in s.records:
		if r.has("rumor_used") and int(r.rumor_used.tag) == tag:
			n += 1
	return n

## M3 饮食主题冷却：此角色最近 visits 次来访里是否用过饮食引子。skip_last：PB 时末条是当前待注入的这次，不算。
static func taste_recent(s: Dictionary, cid: String, visits: int, skip_last: bool = true) -> bool:
	if visits <= 0:
		return false  # cooldown_visits = 0 表示关闭饮食冷却
	var seen := 0
	var last: int = s.records.size() - (2 if skip_last else 1)
	for i: int in range(last, -1, -1):
		var r: Dictionary = s.records[i]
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
	for i: int in range(s.records.size() - 2, -1, -1):
		var r: Dictionary = s.records[i]
		if r.cid == cid:
			if r.has("agenda_used"):
				tags.append(int(r.agenda_used.tag))
			visits += 1
			if visits == 2:
				break
	return tags

# PB 确认开场才解除静默恢复标记；与可选的事务签名一起落盘，失败保留 dirty 重试。
func presented(s: Dictionary, stamp: Dictionary, note: Dictionary) -> void:
	var record_: Dictionary = s.records.back()
	record_.erase("pending")
	record_.opened = _stamp(stamp)
	if note.has("agenda_tag"):
		record_.agenda_used = _stamp(stamp).merged({"tag":note.agenda_tag})
	# Phase 1B：只记组合键的哈希，不落盘流言正文；饮食引子只记是否用过。
	if note.has("rumor_tag"):
		record_.rumor_used = _stamp(stamp).merged({"tag":note.rumor_tag})
	if note.get("taste_used", false) == true:
		record_.taste_used = _stamp(stamp)
	dirty = true
	flush()

func record(s: Dictionary, stamp: Dictionary, pick: Dictionary, idle: int, sources: Dictionary) -> bool:
	var cid: String = pick.cid
	var card_id: String = str(pick.card.id)
	var track: String = "ambient"
	if pick.get("track") is String and not str(pick.track).is_empty():
		track = str(pick.track)
	var location: String = ""
	if stamp.get("location") is String:
		location = str(stamp.location)
	elif pick.get("location") is String:
		location = str(pick.location)
	var hook_id: String = ""
	if pick.get("hook_id") is String and not str(pick.hook_id).is_empty():
		hook_id = str(pick.hook_id)
	var cooldown_v: Variant = pick.get("cooldown_mins", pick.card.get("cooldown_mins", 0))
	var cooldown: int = 0
	if (cooldown_v is int or cooldown_v is float) and is_finite(float(cooldown_v)):
		cooldown = int(cooldown_v)
	var rec := {"total_mins": stamp.total, "hist_len": stamp.hist, "day": stamp.day,
		"card": card_id, "cid": cid, "track": track, "location": location,
		"idle_ticks": [],
		"card_until": int(stamp.total) + cooldown}
	if not hook_id.is_empty():
		rec["hook_id"] = hook_id
	var group_id: String = str(pick.get("group_id", ""))
	if not group_id.is_empty():
		rec["group_id"] = group_id
	var group_members: Variant = pick.get("group_members")
	var member_recs: Array[Dictionary] = []
	s.records.append(rec)
	if not cid.is_empty():
		s.records.back()["presence"] = s.visitors.get(cid, "")
		s.records.back()["pending"] = true
		s.records.back()["presence_sources"] = sources
		s.records.back()["budget"] = pick.budget
		s.records.back()["char_until"] = stamp.total + Rules.CHAR_COOLDOWN
		if pick.get("remote", false) == true:
			s.records.back()["remote"] = true
			s.records.back()["remote_until"] = stamp.total + maxi(0, int(pick.get("remote_cooldown_mins", 0)))
	# v1.5 #2：多人 Saga 全员落盘，确保读档重挂与单角冷却不漏次成员。
	if group_members is Array:
		for mraw: Variant in (group_members as Array):
			if not mraw is Dictionary:
				continue
			var mcid := str((mraw as Dictionary).get("cid", ""))
			if mcid.is_empty() or mcid == cid:
				continue
			var msources: Dictionary = (mraw as Dictionary).get("sources", {})
			var mrec := {"total_mins": stamp.total, "hist_len": stamp.hist, "day": stamp.day,
				"card": card_id, "cid": mcid, "track": track, "location": location,
				"idle_ticks": [], "card_until": int(stamp.total) + cooldown,
				"presence": s.visitors.get(mcid, ""), "pending": true,
				"presence_sources": msources, "budget": pick.budget,
				"char_until": stamp.total + Rules.CHAR_COOLDOWN,
				"group_member": true}
			if not group_id.is_empty():
				mrec["group_id"] = group_id
			s.records.append(mrec)
			member_recs.append(mrec)
	# v1.4 永久账本：card_triggers 永不被长度窗口裁剪；consumed_hooks 记录已消费钩子（含外部信箱与单次钩子）。
	var pair: Dictionary = _stamp_pair(stamp)
	var triggers: Dictionary = s.get("card_triggers") if s.get("card_triggers") is Dictionary else {}
	s["card_triggers"] = triggers
	var had_triggers: bool = triggers.has(card_id)
	var old_triggers: Variant = triggers.get(card_id)
	var appended: bool = false
	if had_triggers and old_triggers is Array:
		old_triggers.append(pair)
		appended = true
	else:
		triggers[card_id] = [pair]
	var consumed: Dictionary = s.get("consumed_hooks") if s.get("consumed_hooks") is Dictionary else {}
	s["consumed_hooks"] = consumed
	var had_hook: bool = false
	var old_hook: Variant = null
	if not hook_id.is_empty():
		had_hook = consumed.has(hook_id)
		old_hook = consumed.get(hook_id)
		consumed[hook_id] = pair
	var had_miss: bool = false
	var old_miss: Variant = null
	if track == "signature" and s.has("track_b_miss"):
		had_miss = true
		var cur_miss: Variant = s.get("track_b_miss")
		old_miss = (cur_miss as Dictionary).duplicate(true) if cur_miss is Dictionary else cur_miss
		if old_miss is Dictionary:
			rec["prev_track_b_miss"] = old_miss
		s.erase("track_b_miss")
	_rebuild(s, options)
	if flush():
		return true
	for _mr: Dictionary in member_recs:
		s.records.pop_back()
	s.records.pop_back()
	if appended:
		old_triggers.pop_back()
	elif had_triggers:
		triggers[card_id] = old_triggers
	else:
		triggers.erase(card_id)
	if not hook_id.is_empty():
		if had_hook:
			consumed[hook_id] = old_hook
		else:
			consumed.erase(hook_id)
	if had_miss:
		s["track_b_miss"] = old_miss
	_rebuild(s, options)
	return false

## v1.4 外部信箱只读解析：缺文件/JSON 损坏/schema_version != 1/结构非法一律静默跳过（返回空数组），绝不崩溃。
func external_hooks() -> Array:
	var path: String = _file(EXTERNAL_HOOKS)
	if not FileAccess.file_exists(path):
		return []
	var doc: Variant = _decode(_read_text(EXTERNAL_HOOKS))
	if not doc is Dictionary:
		return []
	var version: Variant = doc.get("schema_version")
	if not ((version is int or version is float) and is_finite(float(version)) and float(version) == 1.0):
		return []
	var hooks: Variant = doc.get("hooks")
	if not hooks is Array:
		return []
	var out: Array = []
	for raw: Variant in hooks:
		if not raw is Dictionary:
			continue
		var hook_id: Variant = raw.get("hook_id")
		if not hook_id is String or str(hook_id).strip_edges().is_empty() or str(hook_id).length() > 128:
			continue
		var char_id: Variant = raw.get("char_id")
		if not Content.identifier(char_id):
			continue
		var kind: Variant = raw.get("type")
		if not kind is String or str(kind).strip_edges().is_empty() or str(kind).length() > 64:
			continue
		var summary: Variant = raw.get("summary")
		if not summary is String:
			continue
		var nums := {}
		var ok := true
		for k: String in ["source_day", "expires_day"]:
			var v: Variant = raw.get(k)
			if k == "expires_day" and v == null and _whole(raw.get("due_day")):
				v = raw.get("due_day")
			if not _whole(v):
				ok = false
				break
			nums[k] = int(v)
		if not ok:
			continue
		var total: Variant = raw.get("source_total_mins")
		var hist: Variant = raw.get("hist_len")
		var source_total: int = int(total) if _whole(total) else -1
		var hist_len: int = int(hist) if _whole(hist) else 0
		var entry := {"hook_id": hook_id, "char_id": char_id, "type": kind, "summary": summary,
			"source_day": nums.source_day, "expires_day": nums.expires_day,
			"source_total_mins": source_total, "hist_len": hist_len}
		if _whole(raw.get("due_day")):
			entry["due_day"] = int(raw.get("due_day"))
		out.append(entry)
	return out

static func _obs_suffix(pool: Dictionary, obs: Dictionary = {}) -> String:
	var src: Dictionary = pool if obs.is_empty() else (obs if pool.is_empty() else pool.merged(obs, true))
	var has_obs := false
	for k: String in ["track", "location", "hook_id", "nothing_w", "miss_streak", "reactive_cap_reached"]:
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
	var rcap := "reached" if src.get("reactive_cap_reached", false) == true else "ok"
	return " track=%s location=%s hook_id=%s nothing_w=%s miss_streak=%d reactive_cap=%s" % [trk, loc, hid, nw, streak, rcap]

func log_turn(outcome: String, pool: Dictionary, obs: Dictionary = {}) -> void:
	var obs_str := _obs_suffix(pool, obs)
	if pool.is_empty() or not pool.has("total"):
		var skipped_v: Variant = pool.get("skipped", {})
		var excl := " excluded=" + JSON.stringify(skipped_v) if skipped_v is Dictionary and not (skipped_v as Dictionary).is_empty() else ""
		log_line(outcome + " pool=not_evaluated top3=[]" + obs_str + excl)
		return
	var top: Array[String] = []
	for r: Dictionary in Rules.top_rows(pool):
		top.append("%s/%s:w=%.3f,F=%.3f,hook=%d,recovery=%.3f,k=%d,decay=%.3f,relation=%s,scene_mult=%.3f,roam=%s,remote=%s,explore=%.3f" % [r.card.id, r.cid, r.weight, r.f, r.hooks, r.recovery, r.k, r.decay, r.relation, r.scene_mult, r.roam, r.get("remote", false), float(r.get("explore", 1.0))])
	var arrival: String = pool.get("arrival", "")
	log_line("%s pool=%.3f early_bonus=%.3f remote_scale=%.4f stranger_scale=%.6f p_roll=%.4f floor=%.3f top3=[%s] excluded=%s scene=%s" % [outcome, pool.total, pool.early_bonus, float(pool.get("remote_scale", 1.0)), pool.scale, pool.p_roll, pool.floor, ";".join(top), JSON.stringify(pool.skipped), pool.scene] + obs_str + (" " + arrival if not arrival.is_empty() else ""))
