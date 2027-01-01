extends RefCounted
## L0 唯一参数/常量/枚举/路径/静态默认表真源（SSOT）。零 preload，禁止触碰场景树/Autoload。
## 由 Phase 1 从原 store.gd 搬入；其余模块经 Defaults. 引用本层常量，严禁在别处复制数值。

const STATE: String = "gensokyo_director_state.json"
const CONFIG: String = "gensokyo_director_config.json"
const LOGFILE: String = "gensokyo_director_debug.log"
const EXTERNAL_HOOKS: String = "gensokyo_director_external_hooks.json"
const DEFAULTS_DIR: String = "res://mods/gensokyo_director/defaults"
const VOCABULARY_PATH: String = DEFAULTS_DIR + "/vocabulary.json"
const LOG_LIMIT: int = 64 * 1024
# 只用来读 v1.0 的旧分钟账，不参与新抽签。
const LEGACY_SPANS := { 360: 8, 180: 5, 90: 3 }

## v1.5-engine-r1 配置单一真源（SSOT）：以下调参/限幅常量只在本文件定义，其余脚本只引用不复制。
## PACE 双轴节拍五元组：min_idle_turns 有效空闲回合门槛 / tau_mins 指数衰减时间常数 /
## nothing_scale 张力放大空签系数 / relax_min_mins 成功后的温和 Relax 窗口 / pity_div 连空保底除数。
## 具体拟合值由 tests/v1_5_sim_300d.gd 三画像定标后写回本表；每日硬上限已废除。
static var PACE: Variant = {
	"low": { "min_idle_turns": 8, "tau_mins": 360.0, "nothing_scale": 2.4, "relax_min_mins": 90, "pity_div": 1.35 },
	"medium": { "min_idle_turns": 5, "tau_mins": 240.0, "nothing_scale": 2.0, "relax_min_mins": 60, "pity_div": 1.35 },
	"high": { "min_idle_turns": 3, "tau_mins": 150.0, "nothing_scale": 1.5, "relax_min_mins": 40, "pity_div": 1.35 },
}

## 时间轴 Relax 阈值与轨道张力增量（轨道增量按轨道可配置）。
const RHYTHM := {
	"tension_inc": { "ambient": 1.0, "reactive": 1.8, "signature": 1.3 },
	"relax_threshold": 2.5,
	"relax_ambient_mult": 0.35,
	"reactive_relax_mult": 0.8,
	"nothing_boost_cap": 3.0,
	"urgency": { "due": 2.5, "d1": 1.8, "d2": 1.45, "d3": 1.25, "undated": 1.5 },
}
## PT-105：other_private 场景按房主关系分档（房主本人豁免至 1.0）。
const PRIVATE_RELATIONS := {
	"owner": 1.0,
	"companion_close": 0.85,
	"acquaintance": 0.60,
	"stranger": 0.25,
	"high_affection": 30.0,
}
## L0 场景策略单一真源（SSOT）：统一定义 5 类场景的拥挤度分档与室内 casual 准入边界。
## crowd_private=true 使用 crowd_limit_private；casual_indoor 取 "allow" / "known_only" / "deny"。
const SCENE_POLICY := {
	"public": { "crowd_private": false, "casual_indoor": "allow" },
	"other_private": { "crowd_private": true, "casual_indoor": "known_only" },
	"home_bedroom": { "crowd_private": true, "casual_indoor": "known_only" },
	"public_bath": { "crowd_private": true, "casual_indoor": "deny" },
	"private_bath": { "crowd_private": true, "casual_indoor": "deny" },
}


static func scene_policy(scene_type: String) -> Dictionary:
	var key := scene_type.strip_edges().to_lower()
	if SCENE_POLICY.has(key):
		return SCENE_POLICY[key]
	return {}


static func is_scene_private_crowd(scene_type: String) -> bool:
	var pol := scene_policy(scene_type)
	return bool(pol.get("crowd_private", true))


static func allows_casual_indoor(scene_type: String, known: bool) -> bool:
	var rule := str(scene_policy(scene_type).get("casual_indoor", "deny"))
	if rule == "allow":
		return true
	if rule == "known_only":
		return known
	return false


## 未知第三方新地图默认档案（world.gd / _coerce_nodes / director_engine.node_profile 同读此真源）。
const CATALOG_DEFAULT_OPEN := {
	"access": "open",
	"visitor_mode": "prob",
	"max_tier": 5,
	"local_mult": 1.0,
	"traveler_cap": 0.25,
}
const NEW_DAY_IDLE := 5
const CHAR_COOLDOWN := 180
const W_FLOOR := 40.0
## v1.6 Phase 2：Schema v2 确定性滑窗上限与卡片默认冷却（[待 Phase 3 模拟定标] 之外的初值）。
const MAX_RECORDS_KEEP := 200
const MAX_MISS_EVENTS_KEEP := 64
const CARD_DEFAULT_COOLDOWN := 90


## 角色冷却分钟数（按轨道；当前统一 CHAR_COOLDOWN，唯一收口本层）。
static func char_cooldown_mins(_track: String) -> int:
	return CHAR_COOLDOWN


## 当前 cadence 冷却配置表：优先调用方注入的 opts.track_b.cadence_cooldown_mins（缺省/坏值回退本层静态 SSOT 表）。
static func _cadence_table(opts: Dictionary = {}) -> Dictionary:
	if opts is Dictionary:
		var tb: Variant = opts.get("track_b")
		if tb is Dictionary and (tb as Dictionary).get("cadence_cooldown_mins") is Dictionary:
			return (tb as Dictionary).cadence_cooldown_mins
	return _OPTION_DEFAULTS_STATIC["track_b"]["cadence_cooldown_mins"]


## 卡片冷却分钟数（永久账本重建用）：签名卡/声明 cadence_tier 的卡严格按 cadence_tier 现算
## （short/medium/long/once；once=0 由 max_triggers 拦截，绝不伪造默认 90），其余卡优先卡面显式
## cooldown_mins、否则按轨道默认冷却。参数顺序对齐 SPEC §2.1.3：`card_cooldown_mins(card_def, track, opts)`。
static func card_cooldown_mins(card_def: Variant, track: String = "", opts: Dictionary = {}) -> int:
	var cadence := ""
	if card_def is Dictionary:
		cadence = str((card_def as Dictionary).get("cadence_tier", ""))
	if track == "signature" or not cadence.is_empty():
		var table := _cadence_table(opts)
		if not cadence.is_empty() and table.has(cadence):
			return int(table[cadence])
	if card_def is Dictionary:
		var cv: Variant = (card_def as Dictionary).get("cooldown_mins")
		# JSON 读出的整数值是 float，须接受 int/整值 float 两种（负值视为未定义，回退轨道默认）。
		if (cv is int or cv is float) and is_finite(float(cv)) and float(cv) >= 0 and float(cv) == floor(float(cv)):
			return int(cv)
	if track == "signature":
		return CHAR_COOLDOWN
	return CARD_DEFAULT_COOLDOWN


const TIME_SLOTS := ["morning", "noon", "afternoon", "evening", "night"]

static var _vocabulary: Dictionary = _load_vocabulary()


## 只解析一次。各组按文件顺序转为只读强类型数组，抽卡时无需反复复制整份词典。
static func _load_vocabulary() -> Dictionary:
	var file := FileAccess.open(VOCABULARY_PATH, FileAccess.READ)
	var json := JSON.new()
	if file == null or json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		if OS.is_debug_build():
			push_warning("vocabulary.json 读取或解析失败，词典校验回退为空表")
		return {}
	var doc: Dictionary = json.data
	var result := { "schema_version": doc.get("schema_version", "") }
	for key: String in doc:
		if key == "schema_version":
			continue
		var raw: Variant = doc[key]
		var words: Array[String] = []
		if raw is Array:
			for word: Variant in raw:
				if word is String and word != "" and word not in words:
					words.append(word)
		if not raw is Array or words.is_empty() or words.size() != (raw as Array).size():
			if OS.is_debug_build():
				push_warning("vocabulary.json 词组无效：" + key)
			continue
		words.make_read_only()
		result[key] = words
	return result


static func vocabulary() -> Dictionary:
	return _vocabulary.duplicate(true)


static func vocab_list(key: String) -> Array[String]:
	var words: Variant = _vocabulary.get(key)
	if words is Array:
		return words
	return []


const STAY_BUDGET := { "min": 2.0, "max": 8.0 }
const HOOK_WINDOW_SIZE := 16
const PROMPT_LIMITS := { "budget": 650, "hook_max": 70, "arrival_max": 35 }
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
	"time_slots": TIME_SLOTS,
	"stay_budget": {
		"min": 2,
		"max": 8,
	},
	"hook_window_size": 16,
	"scoring_curves": {
		"w_floor": 40.0,
	},
	"prompt_limits": {
		"budget": 650,
		"hook_max": 70,
		"arrival_max": 35,
		"hook_label": "",
	},
	# v1.6 Phase 3：旧 reactive.gate_prob / relax_mult 死配置路径已清除（正交两步内核不再用概率外门/Relax 缩放）。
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
			"landmark": 85.0,
		},
		"cadence_cooldown_mins": {
			"short": 720,
			"medium": 1440,
			"long": 2880,
			"once": 0,
		},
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
		"rest_reason_keywords": ["歇息", "休息", "睡觉", "就寝"],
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
			"th16_backdoor": "backdoor",
		},
		"lore_mobility_floor": {
			"char_koishi_th11": 1.0,
		},
		"b_base": 0.35,
		"m_floor": 0.1,
		"tag_factors": {
			"爱热闹": 1.3,
			"爱搞事": 1.3,
			"猎奇": 1.2,
			"宅居": 0.6,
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
					"上来地表置办些日用杂货，返程前顺道过来转转。",
				],
				"incident": [
					"最近幻想乡风声不太平，连偏远地方的人也上来打探动静。",
					"听说地表闹了异变，难得上来一趟顺便看看情况。",
					"外头动静传到了偏远地界，特意上来确认没波及自家。",
					"趁着异变闹腾上来打听些风声，顺路路过这里。",
				],
				"related": [
					"这场异变似乎牵连到了自家地界，特意上来查探线索。",
					"地界边缘出现了异变余波，不得不上来地表走一趟。",
					"察觉异变源头和这边有关联，特意赶上来打听近况。",
				],
			},
			"backdoor": {
				"normal": [
					"从后户那边绕出来办点小事，顺路过来看看。",
					"难得从后户之国出来走走，碰巧路过这附近。",
					"受托打听些人间的风声，顺道从后户出来转转。",
				],
				"incident": [
					"幻想乡最近不太平，特意从后户出来打探动静。",
					"外头闹得厉害，被派出来看看是什么情形。",
				],
				"related": [
					"这场异变和后户那边有些牵连，特意出来查探。",
				],
			},
			"_default": {
				"normal": [
					"难得出一趟远门，顺路过来歇歇脚。",
					"从偏远的地界过来办点事，碰巧路过这里。",
					"好久没出远门，趁空出来四处走走。",
				],
				"incident": [
					"最近风声不太平，从远处过来打探些消息。",
					"听说这边闹了异变，特意过来看看情况。",
				],
				"related": [
					"这场异变似乎牵连到自家地界，特意过来查探。",
				],
			},
		},
	},
	"world": {
		"m_min": 0.7,
		"m_max": 1.5,
		"season_match": 1.15,
		"season_off": 0.85,
		"incident_card_tags": [
			"正事",
			"猎奇",
			"调查",
		],
		"incident_boost": 1.3,
		"incident_window_days": 3,
		"incident_fade_days": 3,
		"crisis_by_stage": [
			1.0,
			1.3,
			1.6,
			2.0,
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
			"近来人心有点浮动，异变的传闻在各处慢慢发酵。",
		],
	},
	"taste": {
		"card_ids": [
			"motive_drink",
			"motive_food",
			"mystia_stall",
		],
		"suppress_stage": 2,
		"suppress_mult": 0.5,
		"cooldown_visits": 2,
		"hook_max": 70,
	},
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
			if entry is Dictionary and (entry as Dictionary).has("max_tier"):
				var tier: Variant = (entry as Dictionary)["max_tier"]
				if tier is int or tier is float:
					(entry as Dictionary)["max_tier"] = int(tier)
		return parsed
	push_warning("node_overrides.json 不可解析，节点白名单退回空表")
	return {}


static func _build_option_defaults() -> Dictionary:
	var d: Dictionary = _OPTION_DEFAULTS_STATIC.duplicate(true)
	d["pace_presets"] = (PACE as Dictionary).duplicate(true)
	d["nodes"] = _load_node_overrides()
	return d


## 整数配置的取值范围（闭区间）。
const INT_RANGES := {"crowd_limit_public": [1, 20], "crowd_limit_private": [1, 20], "crowd_limit_total": [1, 20],
	"custom_daily_cap": [-1, 1000], "custom_idle_turns": [0, 1000],
	"max_arrival_retries": [0, 20], "trip_window_mins": [1, 1440]}
const PACE_NUMBERS := {"min_idle_turns": [0, 1000], "tau_mins": [1.0, 100_000.0], "nothing_scale": [0.0, 100.0],
	"relax_min_mins": [0, 100_000], "pity_div": [1.0, 100.0]}
const RHYTHM_NUMBERS := {"relax_threshold": [0.0, 100.0], "relax_ambient_mult": [0.0, 1.0], "reactive_relax_mult": [0.0, 1.0],
	"nothing_boost_cap": [1.0, 100.0]}
const URGENCY_NUMBERS := {
	"due": [0.0, 10.0],
	"d1": [0.0, 10.0],
	"d2": [0.0, 10.0],
	"d3": [0.0, 10.0],
	"undated": [1.0, 1.5],
}
const TENSION_NUMBERS := { "ambient": [0.0, 100.0], "reactive": [0.0, 100.0], "signature": [0.0, 100.0] }
const PRIVATE_NUMBERS := {"owner": [0.0, 3.0], "companion_close": [0.0, 3.0], "acquaintance": [0.0, 3.0],
	"stranger": [0.0, 3.0], "high_affection": [0.0, 100.0]}
const REMOTE_NUMBERS := {"b_base": [0.0, 1.0], "m_floor": [0.0, 1.0], "f_tags_min": [0.0, 10.0], "f_tags_max": [0.0, 10.0],
	"cap_normal": [0.0, 0.95], "cap_incident": [0.0, 0.95], "related_mult": [0.0, 10.0]}
const REASON_POOLS := ["normal", "incident", "related"]
## Phase 1B 的 world / taste 数值范围（闭区间）；默认值为 int 的键只收整数值。
const WORLD_NUMBERS := {"m_min": [0.0, 1.0], "m_max": [1.0, 10.0], "season_match": [0.0, 10.0], "season_off": [0.0, 10.0],
	"incident_boost": [0.0, 10.0], "incident_window_days": [0, 365], "incident_fade_days": [0, 365],
	"rumor_holder_mult": [
		0.0,
		10.0,
	], "rumor_max_uses": [0, 100], "rumor_max_age_days": [0, 365], "rumor_top_n": [0, 20],
	"date_guard_mins": [0, 1440], "hook_max": [0, 70]}
const TASTE_NUMBERS := {
	"suppress_stage": [0, 4],
	"suppress_mult": [0.0, 1.0],
	"cooldown_visits": [0, 20],
	"hook_max": [0, 70],
}
const REASON_MAX := 35
const NODE_ID_MAX_CHARS := 128
## v1.7 控制台。旧档仍按 INT_RANGES 读取，只有滑块使用较窄的人数范围。
const UI_BUTTON_NAME: String = "ModGensokyoDirectorBtn"
const UI_MOD_ID: String = "gensokyo_director"
const UI_MODAL_LAYER: int = 120
const UI_WHEEL_STEP: float = 54.0
const UI_EDITOR_MIN_HEIGHT: int = 84
const UI_PERSISTED_KEYS: Array[String] = [
	"enabled", "frequency", "preset", "pace_mult", "familiarity_bias", "crowd_limit_total",
]
const PACE_MULT_RANGE: Array[float] = [0.01, 2.00]
const PACE_MULT_STEP: float = 0.01
const PACE_ANCHOR_LOW: float = 0.70
const PACE_ANCHOR_MEDIUM: float = 1.00
const PACE_ANCHOR_HIGH: float = 1.45
const PACE_PRESET_MULTS: Dictionary = {
	"low": PACE_ANCHOR_LOW, "medium": PACE_ANCHOR_MEDIUM, "high": PACE_ANCHOR_HIGH,
}
const FAMILIARITY_BIAS_RANGE: Array[float] = [0.0, 2.0]
const FAMILIARITY_BIAS_STEP: float = 0.1
const FAMILIARITY_BIAS_DEFAULT: float = 1.0
const FAMILIARITY_BASE_FLOOR: float = 0.30
const FAMILIARITY_HIGH_FLOOR: float = 0.05
const AFFECTION_MIN_MULT: float = 0.10
const CROWD_LIMIT_UI_RANGE: Array[int] = [2, 12]
const CROWD_LIMIT_UI_STEP: int = 1
const CROWD_LIMIT_DEFAULT: int = _OPTION_DEFAULTS_STATIC["crowd_limit_total"]
const ADAPTER_IMPORT_MAX_BYTES: int = 65_536
const ADAPTER_IMPORT_MAX_CHARS: int = 64
const ADAPTER_TAG_MAX_LEN: int = 16
const ADAPTER_PROMPT_DESC_MAX_CHARS: int = 240
const ADAPTER_AGENDA_MAX_ITEMS: int = 8
const ADAPTER_AGENDA_MAX_LEN: int = 30


## L4 将此字典传给适配器，不在两个 L0 模块之间建立依赖。
static func adapter_limits() -> Dictionary:
	return {
		"max_bytes": ADAPTER_IMPORT_MAX_BYTES,
		"max_chars": ADAPTER_IMPORT_MAX_CHARS,
		"tag_max_len": ADAPTER_TAG_MAX_LEN,
		"prompt_desc_max_chars": ADAPTER_PROMPT_DESC_MAX_CHARS,
		"agenda_max_items": ADAPTER_AGENDA_MAX_ITEMS,
		"agenda_max_len": ADAPTER_AGENDA_MAX_LEN,
	}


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


static func top_rows(pool: Dictionary, n: int = 3) -> Array:
	var rows: Array = []
	rows.assign(pool.get("rows", []))
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.weight > y.weight or (x.weight == y.weight and str(x.card.id) + "|" + str(x.cid) < str(y.card.id) + "|" + str(y.cid)))
	return rows.slice(0, maxi(0, n))

# ---------------------------------------------------------------------------
# v1.5 Wave 1A · Stage P1–P4 抽前准入与非漫游池负向缓存
# ---------------------------------------------------------------------------


## 纯内存会话级负向缓存：键 (cid, location, time_slot, day) -> true；SL 读档时由 clear_arrival_reject_cache() 清空。
const DIRECTOR_UI_SCRIPT_PATH: String = "res://mods/gensokyo_director/director_ui.gd"
const BUILTIN_PACKS_DIR: String = "res://mods/gensokyo_director/defaults/event_packs"

# ---------------------------------------------------------------------------
# v1.6 Phase 3 · 正交两步统一调度内核参数（[模拟定标参数] 单一真源，经本人最终核验后锁定）
# 全部数值唯一收口本处；director_rhythm / director_engine 只读引用，严禁复制副本。
# ---------------------------------------------------------------------------
static var SCHEDULER: Dictionary = {
	# 单一温度计：事件时间常数 τ_freq（分钟），轨道张力增量 Δt，世界余波线性淡出天数。
	"tau_mins": { "low": 360.0, "medium": 240.0, "high": 150.0 },
	"delta_t": { "ambient": 1.0, "signature": 1.3, "reactive": 2.4, "world_aftermath": 2.4 },
	"world_fade_days": 3.0,
	# 空签槽随温度放大系数 α_freq；唯一硬呼吸底线 min_gap_turns（硬下限 1）。
	"alpha": { "low": 0.65, "medium": 0.55, "high": 0.45 },
	"min_gap_turns": 1,
	# 跨夜睡眠判定：相邻两回合 total_mins 差 >= 该阈值即视为跨夜跳（消保底、不记 miss_event）。
	"overnight_threshold_mins": 200,
	# 显式空签基准/地板/连空保底除数（按频率，300 日模拟黄金中枢定标）。
	"nothing_base": { "low": 88.0, "medium": 92.0, "high": 66.0 },
	"nothing_floor": 10.0,
	"pity_div": { "low": 1.35, "medium": 1.35, "high": 1.35 },
	# 轨道代表倍率（与轨内卡数无关，免疫卡数稀释）。
	"track_mult": { "reactive": 0.40, "signature": 0.80, "ambient": 1.10 },
	# 当日到期真约定 Due 履约层代表强度倍率（受温度计柔性顺延）。
	"due_layer_mult": 1.8,
	# 原生轨道疲劳底数（跨夜回血清零）。
	"track_fatigue_decay": { "reactive": 0.06, "signature": 0.60, "ambient": 0.75 },
	# 钩子语义曲线：真约定临期提权（cap < urgent_due_mult 保证 d_rem<=0 严格为峰值）/ 小摩擦自然淡忘（严禁到期提权）。
	"promise_urgency": { "base": 0.60, "slope": 1.0, "cap": 1.6 },
	"urgent_due_mult": 3.8,
	# 小摩擦淡忘：age=0 最高 1.80，随 half_life=4 天持续衰减至 floor=0.25（<1.0，绝不到期提权）。
	"grudge_freshness": { "base": 1.80, "half_life_days": 4.0, "floor": 0.25 },
}


## 供 L0 rhythm 等零引用本模块的纯函数库注入配置：调用方以参数形式传入，保持数值 SSOT 单一真源。
static func rhythm_context() -> Dictionary:
	return {
		"pace": PACE,
		"rhythm": RHYTHM,
		"private_relations": PRIVATE_RELATIONS,
		"option": OPTION_DEFAULTS,
		"new_day_idle": NEW_DAY_IDLE,
		"scheduler": SCHEDULER,
	}


static func _finite_or(value: Variant, fallback: float) -> float:
	if (value is int or value is float) and is_finite(float(value)):
		return float(value)
	return fallback


static func _pace_at(tier: String) -> Dictionary:
	return {
		"tau": SCHEDULER["tau_mins"][tier],
		"alpha": SCHEDULER["alpha"][tier],
		"nothing_base": SCHEDULER["nothing_base"][tier],
	}


## 锚点直接取旧定标值，避免插值终点的舍入误差。两端只缩放空签。
static func resolve_pace_params(pace_mult: Variant) -> Dictionary:
	var p := clampf(_finite_or(pace_mult, PACE_ANCHOR_MEDIUM), PACE_MULT_RANGE[0], PACE_MULT_RANGE[1])
	for tier: String in PACE_PRESET_MULTS:
		if p == PACE_PRESET_MULTS[tier]:
			return _pace_at(tier)
	if p < PACE_ANCHOR_LOW or p > PACE_ANCHOR_HIGH:
		var edge := "low" if p < PACE_ANCHOR_LOW else "high"
		var params := _pace_at(edge)
		params["nothing_base"] = float(params["nothing_base"]) * (float(PACE_PRESET_MULTS[edge]) / p)
		return params
	var left := "low" if p < PACE_ANCHOR_MEDIUM else "medium"
	var right := "medium" if p < PACE_ANCHOR_MEDIUM else "high"
	var t := inverse_lerp(float(PACE_PRESET_MULTS[left]), float(PACE_PRESET_MULTS[right]), p)
	var start := _pace_at(left)
	var end := _pace_at(right)
	for key: String in start:
		start[key] = lerpf(float(start[key]), float(end[key]), t)
	return start


## 调用方可传入卡池自己的 familiarity_floor；标准档原样返回地板值。
static func resolve_familiarity_params(bias: Variant, base_floor: float = FAMILIARITY_BASE_FLOOR) -> Dictionary:
	var b := clampf(_finite_or(bias, FAMILIARITY_BIAS_DEFAULT), FAMILIARITY_BIAS_RANGE[0], FAMILIARITY_BIAS_RANGE[1])
	var f0 := _finite_or(base_floor, FAMILIARITY_BASE_FLOOR)
	var f_eff := f0
	if b < FAMILIARITY_BIAS_DEFAULT:
		f_eff = lerpf(1.0, f0, b)
	elif b == FAMILIARITY_BIAS_RANGE[1]:
		f_eff = FAMILIARITY_HIGH_FLOOR
	elif b > FAMILIARITY_BIAS_DEFAULT:
		f_eff = lerpf(f0, FAMILIARITY_HIGH_FLOOR, b - FAMILIARITY_BIAS_DEFAULT)
	return { "f_eff": f_eff, "slope": 0.5 * b }


## 仅在非 bypass_affection 时使用，传入 resolve_familiarity_params 的 slope。
static func affection_mult(affection: Variant, slope: float) -> float:
	var a := clampf(_finite_or(affection, 0.0) / 100.0, -1.0, 1.0)
	return maxf(AFFECTION_MIN_MULT, 1.0 + slope * a)


static func resolve_crowd_limits(crowd_limit_total: Variant) -> Dictionary:
	var raw := _finite_or(crowd_limit_total, CROWD_LIMIT_DEFAULT)
	var total := roundi(clampf(raw, CROWD_LIMIT_UI_RANGE[0], CROWD_LIMIT_UI_RANGE[1]))
	var public_limit := maxi(1, total - 1)
	return {
		"total": total,
		"public": public_limit,
		"private": clampi(roundi(float(total) * 0.5), 1, public_limit),
	}
