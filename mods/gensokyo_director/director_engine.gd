extends RefCounted
## 只收快照、只返回值。无需节点、单例、文件或系统时钟；随机流属于本次调用。

const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
##
## v1.1 抽签管线（顺序即公式；gensokyo_director_card_tester.py 逐行复刻，改这里必须同步改那里）：
##   ① 硬排除（权重置 0）：卡停用 / time_slots / 卡冷却 / locations / 角色 enabled=false /
##      played·companions·active_portraits·departed / 不可到场 / 角色冷却 / 洗浴同性过滤 / when 条件
##   ② v1.0 社交权重：熟悉度 F、好感乘子、memory_hooks、weight_modifiers、平滑冷却恢复 × 0.65^k 连庄衰减
##   ③ roam_plan 顺路：snap.roaming_here 命中者 ×ROAM_MULT
##   ④ salience 显著度窗口（Δ = DELTA）
##   ⑤ 生面孔封顶：生面孔总权 ≤ (stranger_cap + 开局破冰加成) × max(熟人总权, W_floor)；加成仅 public 场景
##      （v1.1 修正：v1.0 在熟人全冷却时不封顶，会把生面孔整池放出；参照下限取空签权重后连续且不再失控）
##   ⑥ 场景 × 关系乘子；offstage 乘同一场景系数（同量纲对齐）
##   ⑦ CK3 外门：P_roll = clamp((1 - idle_share) × scene_quiet × GATE_MULT[frequency], 0, 1)（force 跳过）
##      v1.2 UX：频率档位乘外门系数，让 low / medium / high 在“被拦截多、冷却不是瓶颈”的真实游玩里也拉开差距
## 节奏口径（GensokyoDirector 负责，引擎只读 idle_turns）：v1.2 UX 起，赶路（R7 moved）与人多（R6 crowded）回合
## 虽不抽签，也计 1 个空闲回合；R2–R5、读档换代、导演访客在场回合仍不计。arrival_draw 打开时，到达新地点的回合照常抽签。
##   ⑧ 进池后加入固定底噪空签 W_floor（force 跳过）
##
## v1.2 Phase 1A 新增（参数全部由快照传入，常数的单一真相源在 store.gd OPTION_DEFAULTS）：
##   M4 ①' 亲密回合放行：snap.intimacy_partner_only == true 时只留 is_lover 的角色，场外动静与其余人一律剔除
##   M2 ②' 未探索偏远区角色 × m_explore（remote_info）；远客冷却中直接剔除
##   M2 ⑥' 远客池封顶：未探索偏远区角色合计权重 ≤ cap × 全部结果（含空签）
## v1.2 Phase 1B 新增（snap.world 由 GensokyoDirector._world_snapshot() 组装，常数来自 store.gd OPTION_DEFAULTS.world / taste）：
##   M1 硬排除：when.seasons 季节门控；is_character_eligible()（生病 / 刚离场 / 弹幕对手 / 积怨 / 正式赴约 / 异变黑幕）
##   M1 世界乘子 M_world = clamp(M_season × M_incident × M_rumor, m_min, m_max)，乘在 roam 之后
##   M3 饮食卡在异变高危期（stage ≥ suppress_stage）或负好感时 × suppress_mult（在 M_world 钳制之外）

const VERSION := "1.2-ux"
## 节奏/权重/提示参数唯一真源在 store.gd；这里只保留只读引用，严禁再写死副本。
## [退场后有效空闲回合, 每日上限]。空闲回合计数规则见 idle_next()。
## 真实五元组单一真源在 Store.PACE；此处不再保留空的兼容桩，避免调用方拿到空字典抛运行期索引错误。
## v1.2 UX：频率档位的外门系数（乘在 P_roll 上后钳到 1）。未知档位或旧调用方不传频率时按 1.0。
## medium = 1.0 是校准锚点（v1.1 的五场景单抽率、medium 日均 / 首次 / 二次回合全部按它标定，不动）；
## high 1.25：「理想化校准 high 日均 ≤ 2.95、退场→下一位 6~8 回合」两条既有硬指标下留 0.02 余量的取值（1.35 时日均 2.955 越线）。
## 注意：本字面量须保持 JSON 兼容，card_tester.py 会直接解析比对。
const GATE_MULT := {"low": 0.85, "medium": 1.0, "high": 1.25}
## 跨天重置后的空闲回合初值：中频(5)/高频(3)醒来即解封，低频(8)保留 3 回合早上缓冲避免唯一 1 次全挤在清晨。
const NEW_DAY_IDLE := Store.NEW_DAY_IDLE
const CHAR_COOLDOWN := Store.CHAR_COOLDOWN
const DELTA := 10.0
const STREAK_DECAY := 0.65
const ROAM_MULT := 2.0
## v1.4-r3：空摘要钩子命中含 {hook_summary} 占位符卡面时的中文泛指，避免替换为空串留下残句。
const HOOK_SUMMARY_FALLBACK := "此前之事"
## 固定底噪空签权重（拟合定稿值，允许区间 24 ~ 60；events.pool.w_floor 可覆写）。
const W_FLOOR := Store.W_FLOOR
## 开局破冰（仅公共区）：已相识人数少时放宽生面孔封顶系数，随熟人数线性衰减，≥ EARLY_KNOWN_THRESHOLD 人归零。
## 私室 / 自家主卧 / 浴池 / 私汤一律不加成，避免开局把陌生人送进卧室或私汤。
## 实际封顶 = stranger_cap + EARLY_STRANGER_BONUS × clamp(1 - 熟人数 / EARLY_KNOWN_THRESHOLD, 0, 1)
const EARLY_KNOWN_THRESHOLD := 12.0
const EARLY_STRANGER_BONUS := 1.2
const DEFAULT_GENDER := "female"
const TIME_SLOTS := Store.TIME_SLOTS
## 场景 × 关系乘子。quiet 为外门安静度；owner/circle 只在 other_private 判出，其余场景填同档熟人值占位。
## 拟合定稿：home_bedroom 普通熟人 0.6 → 0.4（late 档伴侣+高好感熟人须占主导；与 private_bath 熟人档同值）。
## 注意：本字面量须保持 JSON 兼容（键加引号、无尾逗号、无注释），card_tester.py 会直接解析比对。
const SCENES := {
	"public": {"quiet": 1.0, "owner": 1.0, "lover": 1.0, "circle": 1.0, "known": 1.0, "stranger": 1.0, "offstage": 1.0},
	"other_private": {"quiet": 0.5, "owner": 3.0, "lover": 1.5, "circle": 1.0, "known": 0.05, "stranger": 0.05, "offstage": 0.5},
	"home_bedroom": {"quiet": 0.5, "owner": 0.4, "lover": 1.5, "circle": 0.4, "known": 0.4, "stranger": 0.05, "offstage": 0.5},
	"public_bath": {"quiet": 0.6, "owner": 0.8, "lover": 1.0, "circle": 0.8, "known": 0.8, "stranger": 0.3, "offstage": 0.6},
	"private_bath": {"quiet": 0.3, "owner": 0.4, "lover": 1.5, "circle": 0.4, "known": 0.4, "stranger": 0.02, "offstage": 0.3}
}

static func seed_for(s: Dictionary) -> int:
	return hash("%s|%d|%d|%d" % [s.key, s.day, s.mins, s.hist])

# ---------------------------------------------------------------------------
# 全局节奏：退场后有效空闲回合计数（替代 v1.0 的分钟冷却）
# ---------------------------------------------------------------------------

static func pace_of(frequency: String) -> Dictionary:
	return Store.PACE.get(frequency, Store.PACE.medium)

## 双轴节拍：只控制有效空闲回合门槛，不再有每日硬上限。
static func pace_config(frequency: String, options: Dictionary = {}) -> Dictionary:
	var d: Dictionary = Store.PACE.get(frequency, Store.PACE.medium).duplicate(true)
	var raw: Variant = options.get("pace_presets")
	if raw is Dictionary and (raw as Dictionary).get(frequency) is Dictionary:
		var row: Dictionary = (raw as Dictionary)[frequency]
		for key: String in d:
			var v: Variant = row.get(key)
			if _num(v) and float(v) >= 0.0:
				d[key] = float(v) if d[key] is float else int(v)
	return d

static func rhythm_config(options: Dictionary = {}) -> Dictionary:
	var d: Dictionary = Store.RHYTHM.duplicate(true)
	var raw: Variant = options.get("rhythm")
	if raw is Dictionary:
		for key: String in ["relax_threshold", "relax_ambient_mult", "reactive_relax_mult", "nothing_boost_cap"]:
			var v: Variant = raw.get(key)
			if _num(v) and float(v) >= 0.0:
				d[key] = float(v)
		var inc: Variant = raw.get("tension_inc")
		if inc is Dictionary:
			for track: String in d.tension_inc:
				var v: Variant = inc.get(track)
				if _num(v) and float(v) >= 0.0:
					d.tension_inc[track] = float(v)
		var urg: Variant = raw.get("urgency")
		if urg is Dictionary:
			for key: String in d.urgency:
				var v: Variant = urg.get(key)
				if _num(v) and float(v) >= 0.0:
					d.urgency[key] = float(v)
	return d

static func private_relations(options: Dictionary = {}) -> Dictionary:
	var d: Dictionary = Store.PRIVATE_RELATIONS.duplicate(true)
	var raw: Variant = options.get("private_relations")
	if raw is Dictionary:
		for key: String in d:
			var v: Variant = raw.get(key)
			if _num(v) and float(v) >= 0.0:
				d[key] = float(v)
	return d

## idle_turns：自上一位导演访客告辞结算（或无访客的场外动静结算 / 跨天）之后累计的有效空闲回合。
static func pace_block(idle_turns: int, today: int, frequency: String) -> String:
	var pace := pace_of(frequency)
	if idle_turns < int(pace.get("min_idle_turns", 0)):
		return "cooldown"
	return ""

## 面板只读显示：全局剩余空闲回合。
static func idle_left(idle_turns: int, frequency: String) -> int:
	var pace := pace_of(frequency)
	return maxi(0, int(pace.get("min_idle_turns", 0)) - idle_turns)

# ---------------------------------------------------------------------------
# v1.4 统一节奏配置（数值真源在 store.gd OPTION_DEFAULTS；纯引擎调用缺键时回退 SPEC 初始值）
# ---------------------------------------------------------------------------

static func _reactive_cfg(options: Dictionary) -> Dictionary:
	var d: Dictionary = Store.OPTION_DEFAULTS.reactive.duplicate(true)
	var raw: Variant = options.get("reactive")
	if raw is Dictionary:
		# v1.5：reactive.daily_cap 已废除；老配置键平滑忽略，不再产生日限。
		for k: String in d:
			var v: Variant = raw.get(k)
			if _num(v) and float(v) == floor(float(v)) and float(v) >= 0.0:
				d[k] = int(v)
	return d

static func _track_b_cfg(options: Dictionary) -> Dictionary:
	var d: Dictionary = Store.OPTION_DEFAULTS.track_b.duplicate(true)
	var raw: Variant = options.get("track_b")
	if raw is Dictionary:
		for k: String in ["min_global_idle", "revisit_away_turns"]:
			var v: Variant = raw.get(k)
			if _num(v) and float(v) == floor(float(v)) and float(v) >= 0.0:
				d[k] = int(v)
		for k: String in ["nothing_weight", "nothing_weight_floor"]:
			var v: Variant = raw.get(k)
			if _num(v) and float(v) >= 0.0:
				d[k] = float(v)
		for k: String in ["rest_mult"]:
			var v: Variant = raw.get(k)
			if _num(v) and float(v) >= 1.0:
				d[k] = float(v)
		var rw: Variant = raw.get("rarity_weights")
		if rw is Dictionary:
			for tier: String in d.rarity_weights:
				var v: Variant = rw.get(tier)
				if _num(v) and float(v) >= 0.0:
					d.rarity_weights[tier] = float(v)
		var cc: Variant = raw.get("cadence_cooldown_mins")
		if cc is Dictionary:
			for tier: String in d.cadence_cooldown_mins:
				var v: Variant = cc.get(tier)
				if _num(v) and float(v) >= 0.0:
					d.cadence_cooldown_mins[tier] = int(v)
	return d

## 展开自定义节奏：custom_daily_cap（默认 0 无限制；>0 对全轨道当日总数生效；-1 亦为无限制）；
## custom_idle_turns（>0 覆盖五元组里的 min_idle_turns）。
static func pace_limits(frequency: String, options: Dictionary = {}) -> Dictionary:
	var pace := pace_config(frequency, options)
	var idle_req: int = int(pace.get("min_idle_turns", 0))
	var cap: int = 0
	var ci: Variant = options.get("custom_idle_turns", 0)
	if _num(ci) and float(ci) == floor(float(ci)) and int(ci) > 0:
		idle_req = int(ci)
	var cc: Variant = options.get("custom_daily_cap", 0)
	if _num(cc) and float(cc) == floor(float(cc)):
		var c := int(cc)
		if c > 0:
			cap = c
		elif c == -1:
			cap = -1
	return {"idle": idle_req, "cap": cap}

static func pace_block_cfg(idle_turns: int, today: int, frequency: String, options: Dictionary = {}) -> String:
	var lim := pace_limits(frequency, options)
	if idle_turns < int(lim.idle):
		return "cooldown"
	if int(lim.cap) > 0 and today >= int(lim.cap):
		return "daily_limit"
	return ""

static func idle_left_cfg(idle_turns: int, frequency: String, options: Dictionary = {}) -> int:
	return maxi(0, int(pace_limits(frequency, options).idle) - idle_turns)

## 每个 GS_TURN 结束时调用一次，返回新的空闲计数。
##   "idle"      ：无导演访客在场、未踩红线、本回合没有抽中任何事件 → +1
##   "triggered" ：本回合抽中访客或场外动静 → 归零（访客退场后才开始重新数；场外动静下回合起算）
##   "new_day"   ：游戏内 day 变更 → 设为 NEW_DAY_IDLE（中/高频醒来即解封，低频留 3 回合清晨缓冲）
##   "visitor"   ：导演访客在场，含告辞结算当回合 → 不变
##   "redline"   ：踩中「绝不打扰」红线被跳过 → 不变
##   其他未知值   ：保守不变
static func idle_next(idle_turns: int, kind: String) -> int:
	match kind:
		"idle":
			return idle_turns + 1
		"triggered":
			return 0
		"new_day":
			return NEW_DAY_IDLE
	return idle_turns

# ---------------------------------------------------------------------------
# v1.5 Wave 2B 双轴节奏：时间轴指数衰减张力 × 有效回合轴保底
# ---------------------------------------------------------------------------

## 纯函数：按 (total_mins, hist_len) 顺序从 s.records 确定性折叠重算张力与上次成功戳。
## 冷却 / 空闲 / 连空由 records / idle_ticks / track_b_miss 在 Store 侧同步恢复。
static func rebuild_rhythm(s: Dictionary, options: Dictionary = {}) -> void:
	var records: Array = _list(s.get("records")).duplicate()
	records.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ad: Dictionary = _dict(a)
		var bd: Dictionary = _dict(b)
		var at: int = int(ad.get("total_mins", 0))
		var bt: int = int(bd.get("total_mins", 0))
		return at < bt or (at == bt and int(ad.get("hist_len", 0)) < int(bd.get("hist_len", 0))))
	var cfg := pace_config(_s(options.get("frequency")), options)
	var rh := rhythm_config(options)
	var tau: float = maxf(float(cfg.get("tau_mins", 240.0)), 1.0)
	var tension := 0.0
	var prev_total := -1
	var prev_hist := -1
	var last_track := ""
	for rv: Variant in records:
		var r: Dictionary = _dict(rv)
		# v1.5 #2：多人 Saga 次成员记录不重复叠加张力，仅主记录代表本次事件触发。
		if r.get("group_member", false) == true:
			continue
		var total: int = int(r.get("total_mins", 0))
		var hist: int = int(r.get("hist_len", 0))
		if prev_total >= 0 and total > prev_total:
			tension *= exp(-float(total - prev_total) / tau)
		var track := _s(r.get("track"))
		if track.is_empty():
			track = "ambient"
		var inc: Variant = _dict(rh.get("tension_inc")).get(track, 1.0)
		tension += float(inc) if _num(inc) else 0.0
		prev_total = total
		prev_hist = hist
		last_track = track
	s["tension"] = maxf(tension, 0.0)
	s["tension_stamp"] = {"total_mins": prev_total, "hist_len": prev_hist}
	s["last_success_total"] = prev_total
	s["last_success_hist"] = prev_hist
	s["last_success_track"] = last_track
	var miss: Variant = s.get("track_b_miss")
	if not (miss is Dictionary and _num((miss as Dictionary).get("streak"))):
		s["track_b_miss"] = {"streak": 0, "stamp": {}}

## 当前时刻张力：只按时间轴指数衰减，跨夜睡眠跳时同样只衰减，不制造保底连击。
static func tension_at(s: Dictionary, b: Dictionary, total: int, options: Dictionary = {}) -> float:
	var cfg := pace_config(_s(s.get("frequency")), options)
	var tau: float = maxf(float(cfg.get("tau_mins", 240.0)), 1.0)
	var stamp: Dictionary = _dict(b.get("tension_stamp"))
	var base_total: Variant = stamp.get("total_mins", -1)
	if not _num(base_total) or int(base_total) < 0:
		return 0.0
	var base: float = float(b.get("tension", 0.0)) if _num(b.get("tension", 0.0)) else 0.0
	return maxf(0.0, base * exp(-float(maxi(0, total - int(base_total))) / tau))

## Relax 判定与空签放大倍率。
static func pace_state(s: Dictionary, b: Dictionary, options: Dictionary = {}) -> Dictionary:
	var cfg := pace_config(_s(s.get("frequency")), options)
	var rh := rhythm_config(options)
	var total: int = int(s.get("total", 0)) if _num(s.get("total", 0)) else 0
	var hist: int = int(s.get("hist", 0)) if _num(s.get("hist", 0)) else 0
	var tension := tension_at(s, b, total, options)
	var last: Variant = b.get("last_success_total", -1)
	var last_hist: Variant = b.get("last_success_hist", -1)
	var since: int = 1 << 30 if not _num(last) or int(last) < 0 else total - int(last)
	var since_turns: int = 1 << 30
	if _num(last) and int(last) >= 0:
		if total > int(last):
			since_turns = maxi(1, hist - int(last_hist)) if (_num(last_hist) and int(last_hist) >= 0 and hist > int(last_hist)) else 1
		elif _num(last_hist) and int(last_hist) >= 0:
			since_turns = maxi(0, hist - int(last_hist))
		else:
			since_turns = 0
	var threshold: float = maxf(float(rh.get("relax_threshold", 2.5)), 0.001)
	var relax: bool = tension >= threshold or (since < int(cfg.get("relax_min_mins", 0)))
	var ratio: float = clampf(tension / threshold, 0.0, 1.0)
	var boost_cap: float = maxf(float(rh.get("nothing_boost_cap", 3.0)), 1.0)
	var boost: float = clampf(1.0 + float(cfg.get("nothing_scale", 0.0)) * ratio, 1.0, boost_cap)
	return {"tension": tension, "relax": relax, "since_success": since, "since_success_turns": since_turns, "w_nothing_mult": boost}

## PT-104 紧急度：到期日越近权重越高；d_rem <= 0 触发临期旁路。
static func urgency_for(hook: Dictionary, day: int, options: Dictionary = {}) -> Dictionary:
	var rh := rhythm_config(options)
	var urg: Dictionary = _dict(rh.get("urgency"))
	var expires: Variant = hook.get("expires_day", hook.get("due_day"))
	if _num(expires):
		var d_rem: int = int(expires) - day
		var mult: float = float(urg.get("due", 2.5))
		if d_rem == 1:
			mult = float(urg.get("d1", 1.8))
		elif d_rem == 2:
			mult = float(urg.get("d2", 1.45))
		elif d_rem >= 3:
			mult = float(urg.get("d3", 1.25))
		return {"mult": mult, "d_rem": d_rem, "bypass": d_rem <= 0}
	var source := _s(hook.get("source"))
	var undated: float = 1.0
	if source == "memory" or source == "native":
		undated = float(urg.get("undated", 1.5))
	return {"mult": undated, "d_rem": 1 << 30, "bypass": false}

## PT-105：other_private 场景按房主关系分档。
static func private_owner_mult(relation: String, affection: float, options: Dictionary = {}) -> float:
	var cfg := private_relations(options)
	match relation:
		"owner":
			return float(cfg.get("owner", 1.0))
		"lover", "circle":
			return float(cfg.get("companion_close", 0.85))
		"known":
			return float(cfg.get("companion_close", 0.85)) if affection >= float(cfg.get("high_affection", 30.0)) else float(cfg.get("acquaintance", 0.60))
	return float(cfg.get("stranger", 0.25))

static func scene_relation_mult(scene: String, relation: String, affection: float, options: Dictionary = {}) -> float:
	if scene == "other_private":
		return private_owner_mult(relation, affection, options)
	var mults: Dictionary = SCENES.get(scene, SCENES.public)
	return float(mults.get(relation, 1.0))

# ---------------------------------------------------------------------------
# v1.0 已验证内核（未改动）
# ---------------------------------------------------------------------------

static func familiarity(count: int, half: float = 5.0) -> float:
	return float(count) / (count + half) if count > 0 and half > 0.0 else 0.0

static func tone(known: bool, affection: float, memos: int, deep: int) -> String:
	if not known:
		return "生面孔"
	return "一面之缘" if affection == 0.0 and memos == 0 and deep == 0 else "熟人"

static func stay_budget(base_value: float, trait_mult: float, relation: String) -> float:
	var mult := 1.3 if relation == "熟人" else 0.7 if relation == "生面孔" else 1.0
	return clampf(base_value * trait_mult * mult, Store.STAY_BUDGET["min"], Store.STAY_BUDGET["max"])

static func leave_probability(turns: int, budget: float) -> float:
	if turns <= 2:
		return 0.0
	return 1.0 if budget <= 2.0 else clampf((turns - 2.0) / (budget - 2.0), 0.0, 1.0)

static func should_leave(s: Dictionary, cid: String, turns: int, budget: float) -> bool:
	var p := leave_probability(turns, budget)
	if p <= 0.0 or p >= 1.0:
		return p >= 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(s)
	# 独立子流：角色遍历次序不消耗其他人的签，也不影响事件抽签。
	rng.state = rng.state ^ hash("farewell|" + cid)
	return rng.randf() < p

static func _id_char(ch: int) -> bool:
	return ch == 95 or (ch >= 48 and ch <= 57) or (ch >= 65 and ch <= 90) or (ch >= 97 and ch <= 122)

static func _bounded(text: String, id: String) -> bool:
	var pos := text.find(id)
	while pos >= 0:
		var end := pos + id.length()
		if (pos == 0 or not _id_char(text.unicode_at(pos - 1))) and (end == text.length() or not _id_char(text.unicode_at(end))):
			return true
		pos = text.find(id, end)
	return false

## v1.5 约定文本与记忆钩子 ID 的统一口径（_promise_entries / _expired_hooks / hook_bonuses 共用）。
## 归一化：小写、Tab→空格、折叠连续空格、剥离完成标记、去首尾括号与首尾空白。
const HOOK_DONE_MARKS: Array = ["[x]", "✅", "【完成】", "[完成]", "已完成", "已办结",
	"已履行", "已兑现", "已解决", "已取消", "已结束"]

static func normalize_promise_text(raw: Variant) -> Dictionary:
	var text: String = _s(raw).strip_edges().to_lower().replace("\t", " ")
	while text.contains("  "):
		text = text.replace("  ", " ")
	var done := false
	for mark: String in HOOK_DONE_MARKS:
		if mark in text:
			done = true
			text = text.replace(mark, "")
	text = text.strip_edges().lstrip("【】[]（）():： ").rstrip("【】[]（）() ")
	return {"text": text, "done": done}

## 记忆钩子 ID：归一化文本 + 归属角色 md5 前 24 位（保证 _promise_entries 与过期催办同源同 ID）。
static func memory_hook_id(normalized_text: String, cid: String) -> String:
	return "memory_" + (normalized_text + "|" + cid).md5_text().left(24)

static func hook_bonuses(hooks: Variant, people: Dictionary, window: int = -1) -> Dictionary:
	var scores := {}
	if not hooks is Array or hooks.is_empty():
		return scores
	var span: int = window if window > 0 else Store.HOOK_WINDOW_SIZE
	var unique := {}
	var closed := {}
	for raw: Variant in hooks.slice(maxi(0, hooks.size() - span)):
		if not raw is String:
			continue
		var normalized: Dictionary = normalize_promise_text(raw)
		var text: String = str(normalized.text)
		var done: bool = bool(normalized.done)
		if done:
			closed[text] = true
		elif not text.is_empty():
			unique[text] = true
	for item: String in unique:
		if closed.has(item):
			continue
		var split := item
		for punct: String in ["。", "！", "？", "；", ".", "!", "?", ";"]:
			split = split.replace(punct, "\n")
		var hits := {}
		for sentence: String in split.split("\n", false):
			var owner := ""
			for cid: String in people:
				var full: String = people[cid].name.to_lower()
				if not ((full.length() >= 2 and full != cid.to_lower() and full in sentence) or _bounded(sentence, cid.to_lower())):
					continue
				if not owner.is_empty():
					owner = ""  # 同句多人或重名：不能归到任何一人。
					break
				owner = cid
			if not owner.is_empty():
				hits[owner] = true
		for cid: String in hits:
			scores[cid] = mini(8, int(scores.get(cid, 0)) + 4)
	return scores

static func modified_weight(base_value: float, modifiers: Array, tags: Array, exempt_penalty_tags: Array = []) -> float:
	var w := base_value
	for m: Dictionary in modifiers:
		var tag: Variant = m.get("if_tag")
		if tag is String and not tag.is_empty() and tag not in tags:
			continue
		if tag is String and not tag.is_empty() and tag in exempt_penalty_tags:
			var op := _s(m.get("op"))
			var val := float(m.val) if _num(m.get("val")) else 0.0
			if (op == "add" and val < 0.0) or (op != "add" and val < 1.0):
				continue
		if m.op == "add":
			w += m.val
		elif m.val == 0:
			return 0.0
		else:
			w *= m.val
	return clampf(w, 0.0, 1000.0)

static func recovery(now: int, until: int) -> float:
	if until < 0:
		return 1.0
	return 0.0 if now < until else 1.0 - 0.75 * exp(-(now - until) / 180.0)

# ---------------------------------------------------------------------------
# v1.1 快照读取小工具（全部容错：缺键/类型不符一律按保守默认值处理，绝不报错）
# ---------------------------------------------------------------------------

static func _s(v: Variant) -> String:
	if v is String or v is StringName:
		return str(v)
	return ""

static func _num(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))

static func _dict(v: Variant) -> Dictionary:
	if v is Dictionary:
		return v
	return {}

static func _list(v: Variant) -> Array:
	if v is Array:
		return v
	if v is PackedStringArray:
		return Array(v)
	return []

static func gender_of(v: Variant) -> String:
	var g := _s(v).strip_edges().to_lower()
	return g if g == "female" or g == "male" else DEFAULT_GENDER

static func scene_of(s: Dictionary) -> String:
	var scene := _s(s.get("scene_type"))
	return scene if SCENES.has(scene) else "public"

## 只在 public 场景返回正值；熟人数只数 enabled 且 known 的角色。
static func early_bonus(people: Dictionary, scene: String) -> float:
	if scene != "public":
		return 0.0
	var n := 0
	for key: Variant in people:
		var p := _dict(people[key])
		if p.get("known", false) == true and p.get("enabled", true) == true:
			n += 1
	return EARLY_STRANGER_BONUS * clampf(1.0 - float(n) / EARLY_KNOWN_THRESHOLD, 0.0, 1.0)

static func gate_mult(frequency: String) -> float:
	var v: Variant = GATE_MULT.get(frequency, 1.0)
	return maxf(float(v), 0.0) if _num(v) else 1.0

static func roll_chance(idle_share: float, quiet: float, gate: float = 1.0) -> float:
	return clampf((1.0 - clampf(idle_share, 0.0, 1.0)) * clampf(quiet, 0.0, 1.0) * maxf(gate, 0.0), 0.0, 1.0)

static func floor_weight(options: Dictionary) -> float:
	var v: Variant = options.get("w_floor", W_FLOOR)
	return clampf(float(v), 0.0, 1000.0) if _num(v) else W_FLOOR

## 洗浴同性过滤生效时返回允许的性别集合；不生效（非洗浴 / 场上只有主角）返回空数组。
static func bath_genders(s: Dictionary) -> Array:
	var out: Array = []
	if s.get("bath_same_gender", false) != true:
		return out
	for g: Variant in _list(s.get("present_npc_genders")):
		var norm := gender_of(g)
		if norm not in out:
			out.append(norm)
	return out

## v1.3：地点档案缺省 = open / max_tier 5，保证第三方地图零误杀。
static func node_profile(s: Dictionary, node_id: String) -> Dictionary:
	var rows := _dict(s.get("nodes"))
	var raw := _dict(rows.get(node_id))
	# 未知第三方节点按 CATALOG_DEFAULT_OPEN 兜底；已知节点保留旧档案缺省，避免把未声明的
	# local_mult / traveler_cap 强行写成 1.0 / 0.25，破坏 immersion 的常规回退。
	var out: Dictionary = ({"access": "open", "max_tier": 5} if rows.has(node_id) else Store.CATALOG_DEFAULT_OPEN.duplicate(true))
	if _s(raw.get("access")) in ["open", "secluded"]:
		out.access = _s(raw.get("access"))
	if _num(raw.get("max_tier")):
		out.max_tier = clampi(int(raw.get("max_tier")), 0, 5)
	if raw.get("cluster") is String:
		out.cluster = raw.get("cluster")
	if raw.get("home_group") is String:
		out.home_group = raw.get("home_group")
	if raw.get("residents") is Array:
		out.residents = raw.get("residents")
	if _s(raw.get("visitor_mode")) in ["prob", "whitelist"]:
		out.visitor_mode = _s(raw.get("visitor_mode"))
	if raw.get("allowed_visitors") is Array:
		out.allowed_visitors = raw.get("allowed_visitors")
	if _num(raw.get("local_mult")):
		out.local_mult = clampf(float(raw.get("local_mult")), 1.0, 5.0)
	if _num(raw.get("invited_cap")):
		out.invited_cap = clampf(float(raw.get("invited_cap")), 0.0, 0.95)
	if _num(raw.get("traveler_cap")):
		out.traveler_cap = clampf(float(raw.get("traveler_cap")), 0.0, 0.95)
	return out

## 原生/覆写 power_tier 归一：整数或 `T{0..5}` 文本；缺失或非法返回 pending。
static func char_tier_of(p: Dictionary, s: Dictionary) -> int:
	var v: Variant = p.get("power_tier")
	if _num(v):
		return clampi(int(v), 0, 5)
	if v is String:
		var re := RegEx.create_from_string(r"^T\s*(\d{1,2})")
		var m := re.search(v)
		if m != null:
			return clampi(m.get_string(1).to_int(), 0, 5)
	var imm := _dict(s.get("immersion"))
	var pending: Variant = imm.get("pending_power_tier", 5)
	return clampi(int(pending), 0, 5) if _num(pending) else 5

## v1.3 浸入感总开关：缺省开启；显式 false 时旁路 presence 分级、夜间门禁与 encounter 门控。
static func immersion_on(s: Dictionary) -> bool:
	var imm := _dict(s.get("immersion"))
	return imm.get("enabled", true) == true

static func night_blocked(s: Dictionary, p: Dictionary, tier: int) -> bool:
	if not immersion_on(s):
		return false
	var slot := _s(s.get("time_slot"))
	var night: bool = slot == "night" or slot not in TIME_SLOTS
	if not night:
		return false
	var imm := _dict(s.get("immersion"))
	var curfew: Variant = imm.get("curfew_min_tier", 5)
	if not _num(curfew):
		curfew = 5
	var tag := _s(imm.get("nocturnal_tag"))
	if tag.is_empty():
		tag = "夜行"
	return tier >= int(curfew) and tag not in _list(p.get("tags"))

static func _mutual_close(a: String, b: String, people: Dictionary) -> bool:
	if a.is_empty() or b.is_empty() or a == b:
		return false
	var ap := _dict(people.get(a))
	var bp := _dict(people.get(b))
	return a in _list(bp.get("close_to")) and b in _list(ap.get("close_to"))

## 本节点的 local 常驻居民（用于非房主私室的 invited 锚点）；严格剔除同行者与路人立绘。
static func _local_residents(s: Dictionary, people: Dictionary) -> Dictionary:
	var out := {}
	var node := node_profile(s, _s(s.get("location")))
	for cid: Variant in _list(node.get("residents")):
		if Content.identifier(cid):
			out[str(cid)] = true
	for key: Variant in people:
		var cid := _s(key)
		var p := _dict(people[key])
		if cid.is_empty() or p.get("bind_node") != s.get("location"):
			continue
		if cid == s.get("played") or cid in _list(s.get("companions")) or _dict(s.get("portraits")).has(cid):
			continue
		out[cid] = true
	return out

## Stage 1 单次分流：unavailable / scheduled_elsewhere / local / invited / traveler / inaccessible。
## 命中即止；不可用与行程是物理铁律，special 也不可穿透。
static func presence_of(cid: String, p: Dictionary, s: Dictionary, bypass_grudge: bool = false) -> String:
	if cid.is_empty():
		return "offstage"
	if p.get("enabled", true) != true:
		return "unavailable"
	if cid == _s(s.get("played")) or cid in _list(s.get("companions")) or _dict(s.get("portraits")).has(cid) or cid in _list(s.get("departed")):
		return "unavailable"
	if s.has("can_arrive") and s.get("can_arrive") != true:
		return "unavailable"
	if _dict(s.get("reserved")).has(cid):
		return "unavailable"
	if s.total < int(_dict(s.get("char_until")).get(cid, -1)):
		return "unavailable"
	if s.get("bath_same_gender", false) == true:
		var allowed := bath_genders(s)
		if not allowed.is_empty() and gender_of(p.get("gender")) not in allowed:
			return "unavailable"
	var inelig := _s(_dict(s.get("ineligible")).get(cid))
	if not inelig.is_empty() and not (bypass_grudge and inelig == "grudge"):
		return "unavailable"
	var enabled := immersion_on(s)
	var elsewhere: bool = _dict(s.get("roaming_elsewhere")).has(cid)
	if enabled and _dict(s.get("resting_elsewhere")).has(cid):
		elsewhere = true
	if elsewhere:
		return "scheduled_elsewhere"
	if not enabled:
		# 总开关关闭：只保留 Step A 物理铁律；v1.3 的 local/invited/traveler 分级与夜间门禁不生效。
		return "local"
	var tier := char_tier_of(p, s)
	var night := night_blocked(s, p, tier)
	var node := node_profile(s, _s(s.get("location")))
	var local := false
	if _s(p.get("bind_node")) == _s(s.get("location")):
		local = true
	elif cid in _list(node.get("residents")):
		local = true
	elif _s(node.get("access")) == "open" and _s(node.get("home_group")) != "":
		var home := node_profile(s, _s(p.get("bind_node")))
		if _s(home.get("home_group")) == _s(node.get("home_group")):
			local = true
	if _dict(s.get("roaming_here")).has(cid) or cid == _s(s.get("room_owner_id")):
		local = true
	if local:
		return "local"
	var people := _dict(s.get("people"))
	var owner := _s(s.get("room_owner_id"))
	var invited: bool = p.get("is_lover", false) == true
	if not invited:
		if not owner.is_empty():
			invited = _mutual_close(cid, owner, people)
		else:
			for anchor: Variant in _local_residents(s, people).keys():
				if _mutual_close(cid, str(anchor), people):
					invited = true
					break
	if invited:
		return "inaccessible" if night and p.get("is_lover", false) != true else "invited"
	var lore: Variant = _dict(_dict(s.get("remote")).get("lore_mobility_floor")).get(cid, 0)
	if (tier > int(node.get("max_tier", 5)) and not (_num(lore) and float(lore) >= 1.0)) or night:
		return "inaccessible"
	if _s(node.get("visitor_mode")) == "whitelist" and cid not in _list(node.get("allowed_visitors")):
		return "inaccessible"
	return "traveler"

## 他人私室的房主社交圈：仅房主与角色的双向 close_to（不含单向、不含同 bind_node）。
static func owner_circle(s: Dictionary, scene: String) -> Dictionary:
	var out := {}
	if scene != "other_private":
		return out
	var owner := _s(s.get("room_owner_id"))
	if owner.is_empty():
		return out
	var people: Dictionary = _dict(s.get("people"))
	var op := _dict(people.get(owner))
	for key: Variant in people:
		var pid := _s(key)
		if pid.is_empty() or pid == owner:
			continue
		var p := _dict(people[key])
		if owner in _list(p.get("close_to")) and pid in _list(op.get("close_to")):
			out[pid] = true
	return out

## 关系档位优先级：owner > lover > circle > known / stranger；offstage 单列。
static func relation_of(cid: String, p: Dictionary, owner: String, circle: Dictionary) -> String:
	if cid.is_empty():
		return "offstage"
	if not owner.is_empty() and cid == owner:
		return "owner"
	if p.get("is_lover", false) == true:
		return "lover"
	if circle.has(cid):
		return "circle"
	return "known" if p.get("known", false) == true else "stranger"

## 供 world.gd 使用的可选纯函数：从 ScheduleManager.daily_roam_plan 提取「此刻顺路到当前节点」的角色。
## 只读每条记录的 node / start / end（读档 float 兼容转 int；start 含、end 不含），忽略其余键。
## 兼容两种形状：{cid: 记录 或 [记录...]}；[ {cid|char_id|id: ..., node, start, end}, ... ]。
static func roaming_here(plan: Variant, node: String, mins: int) -> Dictionary:
	var out := {}
	if node.is_empty():
		return out
	var pairs: Array = []
	if plan is Dictionary:
		var d: Dictionary = plan
		for key: Variant in d:
			var raw: Variant = d[key]
			if raw is Array:
				for r: Variant in raw:
					pairs.append([_s(key), r])
			else:
				pairs.append([_s(key), raw])
	elif plan is Array:
		for r: Variant in plan:
			var rd := _dict(r)
			pairs.append([_s(rd.get("cid", rd.get("char_id", rd.get("id")))), r])
	for pair: Array in pairs:
		var pid: String = pair[0]
		var rec := _dict(pair[1])
		if pid.is_empty() or _s(rec.get("node")) != node:
			continue
		var st: Variant = rec.get("start")
		var en: Variant = rec.get("end")
		if _num(st) and _num(en) and int(st) <= mins and mins < int(en):
			out[pid] = true
	return out

# ---------------------------------------------------------------------------
# 抽签池
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# v1.4 三层漏斗：Hook Bus / 双档同框 / reactive / signature / ambient 判定
# ---------------------------------------------------------------------------

static func _co_present_set(s: Dictionary) -> Dictionary:
	var out := {}
	if s.get("portraits") is Dictionary:
		for key: Variant in s.portraits:
			out[str(key)] = true
	if s.get("companions") is Array:
		for x: Variant in s.companions:
			if x is String:
				out[x] = true
	return out

static func _co_present_info(s: Dictionary, card: Dictionary) -> Dictionary:
	var required: Array = _list(card.get("required_co_present"))
	var optional: Array = _list(card.get("optional_co_present"))
	var valid_data: bool = s.get("portraits") is Dictionary and s.get("companions") is Array
	var present := _co_present_set(s)
	var present_opt: Array = []
	for cid: Variant in optional:
		if cid is String and present.has(cid):
			present_opt.append(cid)
	var missing: Array = []
	for cid: Variant in required:
		if not (cid is String) or not present.has(cid):
			missing.append(str(cid))
	return {"valid": valid_data, "optional_present": present_opt, "missing": missing, "co_present": not present_opt.is_empty()}

static func _stamp_future(stamp: Dictionary, total: int, hist: int) -> bool:
	var tm: int = int(stamp.get("total_mins", 0))
	return tm > total or (tm == total and int(stamp.get("hist_len", 0)) > hist)

static func _promise_entries(hooks: Variant, people: Dictionary, window: int = -1) -> Array:
	var out: Array = []
	if not hooks is Array or hooks.is_empty():
		return out
	var span: int = window if window > 0 else Store.HOOK_WINDOW_SIZE
	var unique := {}
	var closed := {}
	for raw: Variant in hooks.slice(maxi(0, hooks.size() - span)):
		if not raw is String:
			continue
		var normalized: Dictionary = normalize_promise_text(raw)
		var text: String = str(normalized.text)
		var done: bool = bool(normalized.done)
		if done:
			closed[text] = true
		elif not text.is_empty() and not unique.has(text):
			unique[text] = str(raw).strip_edges()
	for item: String in unique:
		if closed.has(item):
			continue
		var split := item
		for punct: String in ["。", "！", "？", "；", ".", "!", "?", ";"]:
			split = split.replace(punct, "\n")
		var hits := {}
		for sentence: String in split.split("\n", false):
			var owner := ""
			for key: Variant in people:
				var cid := _s(key)
				if cid.is_empty():
					continue
				var full: String = _s(_dict(people[key]).get("name")).to_lower()
				if not ((full.length() >= 2 and full != cid.to_lower() and full in sentence) or _bounded(sentence, cid.to_lower())):
					continue
				if not owner.is_empty():
					owner = ""
					break
				owner = cid
			if not owner.is_empty():
				hits[owner] = true
		for cid: String in hits:
			var summary: String = Store.smart_truncate(str(unique[item]), Store.PROMPT_LIMITS.hook_max)
			out.append({"hook_id": memory_hook_id(item, cid), "char_id": cid,
				"types": ["memory_hook", "promise"], "summary": summary, "source": "memory", "is_promise": true})
	return out

## 统一信号池：聚合 (a) 原生 memory_hooks 未履约 (b) 外部只读信箱。
## 好感度是持续状态而非瞬时事件，绝不进入本池（负好感交给 ambient 状态卡按冷却反复驱动）。
## consumed_hooks 损坏时整池返回空（fail-closed，所有钩子 pending 拦截）。
static func hook_bus(s: Dictionary, b: Dictionary, options: Dictionary = {}) -> Array:
	if b.get("consumed_hooks_corrupt", false) == true or s.get("consumed_hooks_corrupt", false) == true:
		return []
	var people: Dictionary = _dict(s.get("people"))
	var consumed: Dictionary = _dict(b.get("consumed_hooks"))
	var window: int = int(options.get("hook_window_size", 0)) if _num(options.get("hook_window_size", 0)) else -1
	var out: Array = []
	for entry: Variant in _promise_entries(s.get("hooks"), people, window):
		var ed := _dict(entry)
		if not consumed.has(_s(ed.get("hook_id"))):
			out.append(ed)
	var day: int = int(s.get("day", 0)) if _num(s.get("day", 0)) else 0
	var total: int = int(s.get("total", -1)) if _num(s.get("total", -1)) else -1
	for raw: Variant in _list(s.get("external_hooks")):
		var h := _dict(raw)
		var hook_id := _s(h.get("hook_id"))
		var char_id := _s(h.get("char_id"))
		if hook_id.is_empty() or not Content.identifier(char_id) or not people.has(char_id):
			continue
		if not _num(h.get("expires_day")) or not _num(h.get("source_day")):
			continue
		if int(h.expires_day) < day or int(h.source_day) > day:
			continue
		# v1.4-r3：只校全局世界时间；跨房间局部 hist_len 不再参与，避免 80 > 3 误杀。
		var src_total: Variant = h.get("source_total_mins")
		if _num(src_total) and int(src_total) >= 0 and total >= 0 and int(src_total) > total:
			continue
		if consumed.has(hook_id):
			continue
		var kind := _s(h.get("type"))
		if kind.is_empty():
			continue
		var summary := _s(h.get("summary"))
		out.append({"hook_id": hook_id, "char_id": char_id, "types": [kind], "summary": summary,
			"source": "external", "is_promise": kind == "untracked_promise",
			"expires_day": int(h.expires_day), "source_day": int(h.source_day)})
	# v1.5 Wave 2B #4：world_signals 双轨过期催办并入同一只读总线；同 hook_id 合并到期元数据而非跳过。
	var seen_idx := {}
	for i: int in out.size():
		var hid := _s(_dict(out[i]).get("hook_id"))
		if not hid.is_empty() and not seen_idx.has(hid):
			seen_idx[hid] = i
	for raw: Variant in _list(s.get("expired_hooks")):
		var e := _dict(raw)
		var eid := _s(e.get("hook_id"))
		if eid.is_empty() or consumed.has(eid):
			continue
		if not Content.identifier(_s(e.get("char_id"))):
			continue
		var etypes := _list(e.get("types"))
		if etypes.is_empty():
			continue
		var exp_day: int = int(e.get("expires_day", 0)) if _num(e.get("expires_day")) else 0
		var ov_days: int = int(e.get("overdue_days", 0)) if _num(e.get("overdue_days")) else 0
		if seen_idx.has(eid):
			var idx: int = int(seen_idx[eid])
			var existing := _dict(out[idx]).duplicate(true)
			var merged_types: Array = _list(existing.get("types")).duplicate()
			for t: Variant in etypes:
				if t not in merged_types:
					merged_types.append(t)
			existing["types"] = merged_types
			if exp_day > 0:
				existing["expires_day"] = exp_day
			if ov_days > 0:
				existing["overdue_days"] = ov_days
			existing["is_promise"] = existing.get("is_promise", false) == true or e.get("is_promise", true) == true
			out[idx] = existing
			continue
		seen_idx[eid] = out.size()
		out.append({"hook_id": eid, "char_id": _s(e.get("char_id")), "types": etypes, "summary": _s(e.get("summary")),
			"source": _s(e.get("source")), "is_promise": e.get("is_promise", true) == true,
			"expires_day": exp_day,
			"overdue_days": ov_days})
	return out

## 从钩子正文反推唯一归属角色；同句多人或重名返回空（保守不催办）。
static func hook_owner(text: String, people: Dictionary) -> String:
	var owner := ""
	for split_mark: String in ["。", "！", "？", "；", ".", "!", "?", ";"]:
		text = text.replace(split_mark, "\n")
	for sentence: String in text.split("\n", false):
		var hit := ""
		for key: Variant in people:
			var cid := _s(key)
			if cid.is_empty():
				continue
			var full := _s(_dict(people[key]).get("name")).to_lower()
			var low := sentence.to_lower()
			if not ((full.length() >= 2 and full != cid.to_lower() and full in low) or _bounded(low, cid.to_lower())):
				continue
			if not hit.is_empty():
				hit = ""
				break
			hit = cid
		if not hit.is_empty():
			if not owner.is_empty() and owner != hit:
				return ""
			owner = hit
	return owner

static func _hook_matches(card: Dictionary, hook: Dictionary, p: Dictionary) -> bool:
	var cond: Dictionary = _dict(card.get("when"))
	if cond.has("hook_types"):
		var types: Array = _list(hook.get("types"))
		var ok := false
		for t: Variant in _list(cond.get("hook_types")):
			if t in types:
				ok = true
				break
		if not ok:
			return false
	if cond.has("has_promise"):
		var want: bool = cond.has_promise == true
		if bool(hook.get("is_promise", false)) != want:
			return false
	var av: Variant = p.get("affection", 0.0)
	var aff: float = float(av) if _num(av) else 0.0
	if cond.has("max_affection") and aff > float(cond.max_affection):
		return false
	if cond.has("min_affection") and aff < float(cond.min_affection):
		return false
	return true

static func _last_record_location(b: Dictionary) -> String:
	var records: Array = _list(b.get("records"))
	if records.is_empty():
		return ""
	return _s(_dict(records.back()).get("location"))

static func _signature_daily_used(b: Dictionary, card_id: String, day: int) -> bool:
	for rv: Variant in _list(b.get("records")):
		var r := _dict(rv)
		if _s(r.get("card")) == card_id and int(r.get("day", -1)) == day:
			return true
	return false

static func _signature_residence_locked(s: Dictionary, b: Dictionary, options: Dictionary) -> bool:
	var cfg := _track_b_cfg(options)
	var loc := _s(s.get("location"))
	if loc.is_empty():
		return false
	var need_away: int = int(cfg.get("revisit_away_turns", 3))
	var records: Array = _list(b.get("records"))
	var lock_idx := -1
	for i: int in range(records.size() - 1, -1, -1):
		var r := _dict(records[i])
		if _s(r.get("track")) == "signature" and _s(r.get("location")) == loc:
			lock_idx = i
			break
	if lock_idx < 0:
		return false
	var lock_rec: Dictionary = _dict(records[lock_idx])
	var lock_total: int = int(lock_rec.get("total_mins", 0))
	var lock_hist: int = int(lock_rec.get("hist_len", 0))
	var away := 0
	for i: int in range(lock_idx + 1, records.size()):
		var rloc := _s(_dict(records[i]).get("location"))
		if not rloc.is_empty() and rloc != loc:
			away += 1
	for i: int in range(lock_idx, records.size()):
		for tv: Variant in _list(_dict(records[i]).get("idle_ticks")):
			var td := _dict(tv)
			var tloc := _s(td.get("location"))
			if not tloc.is_empty() and tloc != loc and _stamp_future(td, lock_total, lock_hist):
				away += 1
	var opening: Dictionary = _dict(b.get("opening_ticks"))
	for day_key: Variant in opening:
		for tv: Variant in _list(opening[day_key]):
			var td := _dict(tv)
			var tloc := _s(td.get("location"))
			if not tloc.is_empty() and tloc != loc and _stamp_future(td, lock_total, lock_hist):
				away += 1
	return away < need_away

static func _weighted_pick(rows: Array, s: Dictionary, stream: String) -> Dictionary:
	if rows.is_empty():
		return {}
	var sorted: Array = rows.duplicate()
	sorted.sort_custom(func(a: Dictionary, x: Dictionary) -> bool:
		var ka: String = _s(_dict(a.get("card")).get("id")) + "|" + _s(a.get("cid")) + "|" + _s(a.get("hook_id"))
		var kx: String = _s(_dict(x.get("card")).get("id")) + "|" + _s(x.get("cid")) + "|" + _s(x.get("hook_id"))
		return ka < kx)
	var largest := 0.0
	for r: Dictionary in sorted:
		largest = maxf(largest, maxf(float(r.get("weight", 0.0)), 0.0))
	if largest <= 0.0:
		return {}
	var weights := PackedFloat32Array()
	for r: Dictionary in sorted:
		weights.append(maxf(float(r.get("weight", 0.0)), 0.0) / largest)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(s)
	rng.state = rng.state ^ hash(stream)
	var idx := rng.rand_weighted(weights)
	if idx < 0 or idx >= sorted.size():
		idx = 0
	return sorted[idx]

static func _inject_hook(row: Dictionary, summary: String, options: Dictionary = {}) -> Dictionary:
	var out: Dictionary = row.duplicate()
	var card: Dictionary = _dict(row.get("card")).duplicate(true)
	var note: String = _s(card.get("director_note"))
	var limits := _dict(options.get("prompt_limits"))
	var hook_max: int = int(limits.get("hook_max", Store.PROMPT_LIMITS.hook_max)) if _num(limits.get("hook_max", Store.PROMPT_LIMITS.hook_max)) else Store.PROMPT_LIMITS.hook_max
	var label: String = _s(limits.get("hook_label"))
	var clean: String = Store.smart_truncate(_s(summary).replace("{", "").replace("}", ""), hook_max)
	# v1.4-r3：摘要为空时整行省略；显式占位符原位替换（空摘要用中文泛指兜底，不留残句），否则追加一句自然提示（不再输出元词汇前缀）。
	if note.contains("{hook_summary}"):
		note = note.replace("{hook_summary}", clean if not clean.is_empty() else HOOK_SUMMARY_FALLBACK)
	elif not clean.is_empty():
		var line: String = label + clean
		var last_ch: String = line.right(1)
		if last_ch not in ["。", "！", "？", "!", "?", "…", "."]:
			line += "。"
		if not note.is_empty() and not note.ends_with("\n"):
			note += "\n"
		note += line
	card["director_note"] = note
	out["card"] = card
	out["hook_summary"] = summary
	return out

static func _count_skip(skipped_out: Variant, why: String) -> void:
	if skipped_out is Dictionary:
		_skip(skipped_out as Dictionary, why)

static func _layer_row(s: Dictionary, b: Dictionary, card: Dictionary, cid: String, p: Dictionary, bus: Array,
		pool_options: Dictionary, base_w: float, bypass_affection: bool, cooldown_mins: int, bypass_grudge: bool = false,
		skipped_out: Variant = null, reactive: bool = false, game_options: Dictionary = {}) -> Dictionary:
	var why := _blocked(s, b, card, cid, p, bath_genders(s), bus, bypass_grudge, reactive)
	if not why.is_empty():
		_count_skip(skipped_out, why)
		return {}
	var presence := presence_of(cid, p, s, bypass_grudge)
	if presence in ["unavailable", "scheduled_elsewhere"]:
		_count_skip(skipped_out, presence)
		return {}
	var scene := scene_of(s)
	var mults: Dictionary = SCENES[scene]
	var node := node_profile(s, _s(s.get("location")))
	var immersion := _dict(s.get("immersion"))
	var immersive := immersion_on(s)
	var encounter := _s(card.get("encounter"))
	if encounter not in ["casual", "purposeful", "special"]:
		encounter = "purposeful"
	var outdoor_only: bool = _dict(card.get("when")).get("outdoor_only", false) == true
	if immersive and outdoor_only and _s(s.get("indoor_state")) != "outdoor":
		_count_skip(skipped_out, "outdoor_only")
		return {}
	if immersive and encounter == "casual":
		if _s(s.get("indoor_state")) != "outdoor":
			_count_skip(skipped_out, "casual_indoor")
			return {}
		if not cid.is_empty() and presence != "local" and _s(node.get("access")) != "open":
			_count_skip(skipped_out, "casual_secluded")
			return {}
		if presence == "inaccessible":
			_count_skip(skipped_out, "inaccessible")
			return {}
	elif immersive and presence == "inaccessible" and encounter != "special":
		_count_skip(skipped_out, "inaccessible")
		return {}
	var remote := _dict(s.get("remote"))
	var traveler_mult := 1.0
	if immersive and encounter == "purposeful" and presence == "traveler" and _s(node.get("access")) == "secluded":
		var lore: Variant = _dict(remote.get("lore_mobility_floor")).get(cid, 0)
		if p.get("known", false) != true and not (_num(lore) and float(lore) >= 1.0):
			_count_skip(skipped_out, "secluded_unknown")
			return {}
		var mv: Variant = immersion.get("secluded_traveler_mult", 0.25)
		traveler_mult = clampf(float(mv), 0.0, 1.0) if _num(mv) else 0.25
	var tier := char_tier_of(p, s)
	var night := night_blocked(s, p, tier)
	var far := remote_info(cid, p, remote)
	if immersive and presence == "local":
		far = {"remote": false, "mult": 1.0, "cluster": ""}
	if far.remote and s.total < int(b.get("remote_until", -1)):
		_count_skip(skipped_out, "remote_cooldown")
		return {}
	var memos_n := int(p.get("memos", 0)) if _num(p.get("memos", 0)) else 0
	var deep_n := int(p.get("deep", 0)) if _num(p.get("deep", 0)) else 0
	var half: float = 5.0
	if _num(pool_options.get("familiarity_half")):
		half = float(pool_options.familiarity_half)
	var ff := familiarity(memos_n, half)
	var a: float = float(p.get("affection", 0.0)) if _num(p.get("affection", 0.0)) else 0.0
	var met: bool = p.get("known", false) == true
	var group := "offstage" if cid.is_empty() else "known" if met else "stranger"
	var relation := tone(met, a, memos_n, deep_n)
	var k: int = _list(b.get("recent_cast")).count(cid)
	var recover := recovery(s.total, int(_dict(b.get("char_until")).get(cid, -1)))
	var decay := recover * pow(STREAK_DECAY, k)
	var w: float = base_w
	if not cid.is_empty():
		w *= lerpf(_f(pool_options.get("familiarity_floor"), 0.30), 1.0, ff)
		if not bypass_affection:
			w *= (1.0 + 0.5 * clampf(a / 100.0, -1.0, 1.0))
	var hooks_score: int = int(hook_bonuses(s.get("hooks"), _dict(s.get("people"))).get(cid, 0))
	if bypass_affection:
		hooks_score = 0
	var in_char_exempt: bool = _s(s.get("location")) in _list(p.get("exempt_nodes"))
	var exempt_tags: Array = []
	if immersive and (presence == "local" or in_char_exempt):
		var raw_exempt: Variant = immersion.get("local_exempt_penalty_tags", ["宅居"])
		exempt_tags = _list(raw_exempt) if raw_exempt is Array and not raw_exempt.is_empty() else ["宅居"]
	w = modified_weight(w + hooks_score, _list(card.get("weight_modifiers")), _list(p.get("tags")), exempt_tags) * decay
	var roaming: bool = not cid.is_empty() and _dict(s.get("roaming_here")).get(cid, false) == true
	if roaming:
		w *= ROAM_MULT
	var lm_v: Variant = node.get("local_mult", immersion.get("secluded_local_mult", 2.3))
	var local_mult := 1.0
	if immersive and _s(node.get("access")) == "secluded" and presence == "local" and _num(lm_v):
		local_mult = clampf(float(lm_v), 1.0, 5.0)
	w *= float(far.mult) * traveler_mult * local_mult
	var wm := world_mult(card, cid, _dict(s.get("world")))
	w *= wm
	if not bypass_affection:
		w *= taste_suppress(card, a, _dict(s.get("world")))
	if w <= 0.0:
		_count_skip(skipped_out, "zero_weight")
		return {}
	var owner := _s(s.get("room_owner_id")) if scene == "other_private" else ""
	var circle := owner_circle(s, scene)
	var rel := relation_of(cid, p, owner, circle)
	var co := _co_present_info(s, card)
	var scene_mult := scene_relation_mult(scene, rel, a, game_options)
	var row := {"card": card, "cid": cid, "name": p.get("name", ""), "group": group, "tone": relation,
		"negative": a < 0, "f": ff, "hooks": hooks_score, "k": k, "recovery": recover, "decay": decay,
		"roam": roaming, "relation": rel, "scene_mult": scene_mult,
		"presence": presence, "char_tier": tier, "night_blocked": night, "traveler_mult": traveler_mult,
		"remote": far.remote, "explore": far.mult, "cluster": far.cluster, "world_mult": wm,
		"budget": stay_budget(card.base_turns, p.get("trait_mult", 1.0), relation), "weight": w,
		"co_present": co.co_present, "co_present_ids": co.optional_present, "solo": not co.co_present}
	if cooldown_mins >= 0:
		row["cooldown_mins"] = cooldown_mins
	return row

static func reactive_rows(s: Dictionary, b: Dictionary, events: Dictionary, options: Dictionary, bus: Array = [], skipped_out: Variant = null) -> Array:
	var day: int = int(s.get("day", 0)) if _num(s.get("day", 0)) else 0
	var pace := pace_state(s, b, options)
	var rh := rhythm_config(options)
	var reactive_relax: float = float(rh.get("reactive_relax_mult", 1.0)) if pace.relax else 1.0
	var hooks: Array = bus if not bus.is_empty() else hook_bus(s, b, options)
	if hooks.is_empty():
		return []
	var people: Dictionary = _dict(s.get("people"))
	var pool_options: Dictionary = _dict(events.get("pool"))
	var tb := _track_b_cfg(options)
	var rows: Array = []
	for cv: Variant in _list(events.get("cards")):
		var card := _dict(cv)
		var cond: Dictionary = _dict(card.get("when"))
		if not (cond.has("hook_types") or cond.has("has_promise")):
			continue
		var ids: Array = _list(cond.get("ids"))
		var offstage: bool = _s(card.get("type")) == "offstage"
		var card_sig: bool = _s(card.get("track")) == "signature"
		var base_w := 0.0
		var cd := 0
		if card_sig:
			var rarity := _s(card.get("rarity_tier"))
			var rw: Variant = _dict(tb.get("rarity_weights")).get(rarity, 0.0)
			base_w = float(rw) if _num(rw) else 0.0
			var cadence := _s(card.get("cadence_tier"))
			var cc: Variant = _dict(tb.get("cadence_cooldown_mins")).get(cadence, 0)
			cd = int(cc) if _num(cc) else 0
		else:
			base_w = float(card.get("base_weight", 0.0)) if _num(card.get("base_weight", 0.0)) else 0.0
			cd = int(card.get("cooldown_mins", 0)) if _num(card.get("cooldown_mins", 0)) else 0
		if base_w <= 0.0:
			_count_skip(skipped_out, "zero_base_weight")
			continue
		for hv: Variant in hooks:
			var hook := _dict(hv)
			var hcid := _s(hook.get("char_id"))
			if not ids.is_empty() and hcid not in ids:
				_count_skip(skipped_out, "card_ids")
				continue
			if offstage:
				hcid = ""
			if not hcid.is_empty() and not people.has(hcid):
				_count_skip(skipped_out, "missing_person")
				continue
			var p := _dict(people.get(hcid)) if not hcid.is_empty() else {}
			if not _hook_matches(card, hook, p):
				_count_skip(skipped_out, "hook_mismatch")
				continue
			var allow_grudge: bool = "grudge" in _list(hook.get("types"))
			var row := _layer_row(s, b, card, hcid, p, hooks, pool_options, base_w, true, cd, allow_grudge, skipped_out, true, options)
			if row.is_empty():
				continue
			row["track"] = "reactive"
			row["hook_id"] = _s(hook.get("hook_id"))
			row["hook_summary"] = _s(hook.get("summary"))
			row["hook_source"] = _s(hook.get("source"))
			row["hook_types"] = _list(hook.get("types"))
			row["hook"] = hook
			var urgency := urgency_for(hook, day, options)
			# v1.5 PT-104：临期旁路须满足「距上次成功 >= 1 回合」硬门槛（按有效回合差判定，同分钟推进回合也放行）。
			var due_bypass: bool = bool(urgency.get("bypass", false)) and int(pace.get("since_success_turns", 0)) >= 1
			var mult: float = float(urgency.get("mult", 1.0))
			if not due_bypass and reactive_relax < 1.0:
				mult *= reactive_relax
			row["urgency"] = mult
			row["due_bypass"] = due_bypass
			row.weight = float(row.get("weight", 0.0)) * mult
			rows.append(row)
	return rows

static func signature_rows(s: Dictionary, b: Dictionary, events: Dictionary, options: Dictionary, bus: Array, skipped_out: Variant = null) -> Array:
	var cfg := _track_b_cfg(options)
	var pool_options: Dictionary = _dict(events.get("pool"))
	var people: Dictionary = _dict(s.get("people"))
	var day: int = int(s.get("day", 0)) if _num(s.get("day", 0)) else 0
	var rows: Array = []
	for cv: Variant in _list(events.get("cards")):
		var card := _dict(cv)
		if _s(card.get("track")) != "signature":
			continue
		var cond: Dictionary = _dict(card.get("when"))
		var ids: Array = _list(cond.get("ids"))
		if ids.size() != 1:
			_count_skip(skipped_out, "invalid_ids")
			continue
		var cid := _s(ids[0])
		if cid.is_empty() or not people.has(cid):
			_count_skip(skipped_out, "missing_person")
			continue
		if _signature_daily_used(b, _s(card.get("id")), day):
			_count_skip(skipped_out, "signature_daily_used")
			continue
		var p := _dict(people.get(cid))
		var rarity := _s(card.get("rarity_tier"))
		var rw: Variant = _dict(cfg.get("rarity_weights")).get(rarity, 0.0)
		var base_w: float = float(rw) if _num(rw) else 0.0
		if base_w <= 0.0:
			_count_skip(skipped_out, "zero_base_weight")
			continue
		var cadence := _s(card.get("cadence_tier"))
		var cc: Variant = _dict(cfg.get("cadence_cooldown_mins")).get(cadence, 0)
		var cd: int = int(cc) if _num(cc) else 0
		var row := _layer_row(s, b, card, cid, p, bus, pool_options, base_w, false, cd, false, skipped_out, false, options)
		if row.is_empty():
			continue
		row["track"] = "signature"
		rows.append(row)
	return rows

static func _prefixed_skips(prefix: String, src: Dictionary) -> Dictionary:
	var out := {}
	for k: Variant in src:
		out[prefix + ":" + str(k)] = src[k]
	return out

## 分层跳过统计统一口径：layer_skipped 始终带 reactive:/signature: 前缀；skipped 在选定单层时保留原键兼容既有日志，回退/拦截时与 layer_skipped 同值。
static func _layer_skipped(react: Dictionary, sig: Dictionary) -> Dictionary:
	var out := _prefixed_skips("reactive", react)
	out.merge(_prefixed_skips("signature", sig), true)
	return out

## 三层漏斗判定（纯函数）：返回 {"layer":"reactive|signature|blocked|ambient", ...}。
## ambient 分支交回 GensokyoDirector 走既有 build_pool/draw 管线以保持 v1.3 基准。
static func plan_turn(s: Dictionary, b: Dictionary, events: Dictionary, options: Dictionary, idle: int, forced: bool = false, requested: String = "") -> Dictionary:
	var cards: Array = _list(events.get("cards"))
	var req_card := {}
	if forced:
		if requested.is_empty():
			return {"layer": "ambient", "reactive_cap_reached": false, "skipped": {}, "layer_skipped": {}}
		for cv: Variant in cards:
			if _s(_dict(cv).get("id")) == requested:
				req_card = _dict(cv)
				break
		if req_card.is_empty():
			return {"layer": "ambient", "reactive_cap_reached": false, "skipped": {}, "layer_skipped": {}}
		var cond_req: Dictionary = _dict(req_card.get("when"))
		var is_react_req: bool = cond_req.has("hook_types") or cond_req.has("has_promise")
		if _s(req_card.get("track")) != "signature" and not is_react_req:
			return {"layer": "ambient", "reactive_cap_reached": false, "skipped": {}, "layer_skipped": {}}
	var bus: Array = hook_bus(s, b, options)
	# 第一层：因果追偿
	var react_skipped := {}
	var reactive: Array = reactive_rows(s, b, events, options, bus, react_skipped)
	var react_cap_reached: bool = react_skipped.has("reactive_cap") and not bus.is_empty()
	var layer_skipped := _layer_skipped(react_skipped, {})
	if forced and not reactive.is_empty():
		reactive = reactive.filter(func(r: Dictionary) -> bool: return _s(_dict(r.get("card")).get("id")) == requested)
	if not reactive.is_empty():
		var chosen := _weighted_pick(reactive, s, "reactive_draw")
		if not chosen.is_empty():
			var pick := _inject_hook(chosen, _s(chosen.get("hook_summary")), options)
			return {"layer": "reactive", "pick": pick, "rows": reactive, "skipped": react_skipped, "layer_skipped": layer_skipped, "reactive_cap_reached": react_cap_reached,
				"hook_id": _s(pick.get("hook_id")), "hook_summary": _s(pick.get("hook_summary")), "hook_source": _s(pick.get("hook_source"))}
	if forced and _s(req_card.get("track")) != "signature":
		return {"layer": "ambient", "reactive_cap_reached": react_cap_reached, "skipped": layer_skipped, "layer_skipped": layer_skipped}
	# 第二层：跑图专属
	if options.get("signature_enabled", true) == false:
		return {"layer": "ambient", "reactive_cap_reached": react_cap_reached, "skipped": layer_skipped, "layer_skipped": layer_skipped}
	var tb := _track_b_cfg(options)
	var loc := _s(s.get("location"))
	var last_loc := _last_record_location(b)
	var sig_skipped := {}
	var sig_rows: Array = signature_rows(s, b, events, options, bus, sig_skipped)
	layer_skipped = _layer_skipped(react_skipped, sig_skipped)
	if forced and not req_card.is_empty() and _s(req_card.get("track")) == "signature":
		sig_rows = sig_rows.filter(func(r: Dictionary) -> bool: return _s(_dict(r.get("card")).get("id")) == requested)
		if sig_rows.is_empty():
			return {"layer": "ambient", "reactive_cap_reached": react_cap_reached, "skipped": layer_skipped, "layer_skipped": layer_skipped}
		return {"layer": "signature", "pick": sig_rows[0], "rows": sig_rows, "skipped": sig_skipped, "layer_skipped": layer_skipped, "reactive_cap_reached": react_cap_reached}
	# 无专属候选时第二层无签可抽，直接交给第三层保持 Track A 基准与归因（cooldown / daily_limit）。
	if sig_rows.is_empty():
		return {"layer": "ambient", "reactive_cap_reached": react_cap_reached, "skipped": layer_skipped, "layer_skipped": layer_skipped}
	if not loc.is_empty() and not last_loc.is_empty() and loc == last_loc and idle + 1 < int(tb.get("min_global_idle", 2)):
		return {"layer": "blocked", "reason": "track_b_buffer", "skipped": layer_skipped, "layer_skipped": layer_skipped, "reactive_cap_reached": react_cap_reached}
	if _signature_residence_locked(s, b, options):
		_count_skip(sig_skipped, "residence_locked")
		layer_skipped = _layer_skipped(react_skipped, sig_skipped)
		return {"layer": "ambient", "reactive_cap_reached": react_cap_reached, "skipped": layer_skipped, "layer_skipped": layer_skipped}
	# v1.4-r3 CK3 标准单池空签槽：nothing 与全部合格 signature 同池加权一次性抽取。
	var sum_w := 0.0
	for row: Dictionary in sig_rows:
		sum_w += maxf(float(row.get("weight", 0.0)), 0.0)
	if sum_w <= 0.0:
		return {"layer": "ambient", "reactive_cap_reached": react_cap_reached, "skipped": layer_skipped, "layer_skipped": layer_skipped}
	var streak: int = Store.track_b_miss_streak(b)
	var records: Array = _list(b.get("records"))
	var just_hit: bool = streak == 0 and not records.is_empty() and _s(_dict(records.back()).get("track")) == "signature"
	var w0: float = float(tb.get("nothing_weight", 120.0))
	var pace := pace_config(_s(s.get("frequency")), options)
	var pity: float = maxf(float(pace.get("pity_div", 1.35)), 1.0001)
	var pstate := pace_state(s, b, options)
	var w_nothing: float = w0 * float(tb.get("rest_mult", 2.0)) if just_hit else maxf(
		float(tb.get("nothing_weight_floor", 10.0)), w0 / pow(pity, float(streak)))
	w_nothing *= float(pstate.get("w_nothing_mult", 1.0))
	var rows: Array = sig_rows.duplicate()
	rows.append({"card": {"id": "nothing"}, "cid": "", "hook_id": "", "weight": w_nothing, "nothing": true})
	var picked := _weighted_pick(rows, s, "track_b_draw")
	if picked.is_empty() or picked.get("nothing", false) == true:
		b["track_b_miss"] = {"streak": streak + 1, "stamp": _miss_stamp(s)}
		return {"layer": "ambient", "miss_streak": streak + 1, "w_nothing": w_nothing, "reactive_cap_reached": react_cap_reached, "skipped": layer_skipped, "layer_skipped": layer_skipped,
			"relax": pstate.relax, "tension": pstate.tension}
	return {"layer": "signature", "pick": picked, "rows": sig_rows, "w_nothing": w_nothing, "skipped": sig_skipped, "layer_skipped": layer_skipped, "reactive_cap_reached": react_cap_reached,
		"relax": pstate.relax, "tension": pstate.tension}

static func _miss_stamp(s: Dictionary) -> Dictionary:
	var out := {"total_mins": int(s.get("total", 0)) if _num(s.get("total", 0)) else 0,
		"hist_len": int(s.get("hist", 0)) if _num(s.get("hist", 0)) else 0}
	var loc := _s(s.get("location"))
	if not loc.is_empty():
		out["location"] = loc
	return out

static func pick_from_rows(rows: Array, s: Dictionary, stream: String) -> Dictionary:
	return _weighted_pick(rows, s, stream)

static func inject_hook(row: Dictionary, summary: String, options: Dictionary = {}) -> Dictionary:
	return _inject_hook(row, summary, options)

static func _blocked(s: Dictionary, b: Dictionary, card: Dictionary, cid: String, p: Dictionary, genders: Array,
		bus: Variant = null, bypass_grudge: bool = false, reactive: bool = false) -> String:
	var cond: Dictionary = card.when
	if not card.enabled:
		return "card_disabled"
	# M4：亲密回合放行时只留已认证伴侣（is_lover，由 world.gd 的 lover_id / lover_ids / spouse_id / spouse_ids 判定）。
	# 在场、同行、冷却、性别过滤等其余硬排除照常在下方生效。
	if s.get("intimacy_partner_only", false) == true and (cid.is_empty() or p.get("is_lover", false) != true):
		return "intimacy_partner_only"
	var seasons := _list(cond.get("seasons"))
	if not seasons.is_empty() and _s(_dict(s.get("world")).get("season")) not in seasons:
		return "season"  # 季节未知（pending）时季节限定卡也不放行
	var slot := _s(s.get("time_slot"))
	for slots: Array in [_list(card.get("time_slots")), _list(cond.get("time_slots"))]:
		if not slots.is_empty() and slot not in slots:
			return "time_slot"
	if s.total < int(_dict(b.get("card_until")).get(card.id, -1)):
		return "card_cooldown"
	if cond.has("locations") and s.location not in cond.locations:
		return "location"
	if not cid.is_empty():
		if p.get("enabled", true) != true:
			return "char_disabled"
		if cid == _s(s.get("played")) or cid in _list(s.get("companions")) or _dict(s.get("portraits")).has(cid) or cid in _list(s.get("departed")):
			return "cast_excluded"
		if s.get("can_arrive") != true or _dict(s.get("reserved")).has(cid):
			return "arrival_unavailable"
		if s.total < int(_dict(b.get("char_until")).get(cid, -1)):
			return "char_cooldown"
		if not genders.is_empty() and gender_of(p.get("gender")) not in genders:
			return "bath_gender"
		var eligible := is_character_eligible(cid, card, s, bypass_grudge)
		if not eligible.is_empty():
			return eligible
		# v1.5 Wave 1A Stage P1：宿主/MOD 硬锁（仅当上层显式注入 hard_locked 集合时生效，缺省不改变既有行为）。
		if _dict(s.get("hard_locked")).has(cid):
			return "hard_locked"
		# Stage P2：角色侧昼夜/空间黑名单（仅当角色显式声明 domain_tags 时生效；ignore_time_domain=true 时破例）。
		if card.get("ignore_time_domain", false) != true:
			var domain_why := _domain_reason(p, s)
			if not domain_why.is_empty():
				return domain_why
		# Stage P3：反应层跨区追访门控（缺省一律按 local_only；仅显式 pursue 放行跨区）。
		# pursue 仍先受上方 Stage P2 昼夜/空间硬红线约束（ignore_time_domain=true 时破例）。
		# 非反应层（ambient / signature）不在此处加缺省门控，避免误伤既有 presence_of / traveler_cap 机制。
		if reactive and _s(card.get("reach_mode")) != "pursue":
			if presence_of(cid, p, s, bypass_grudge) in ["traveler", "inaccessible"]:
				return "reach_local_only"
		# Stage P4 的「原生外部行程撞车」抽前剔除由 presence_of 的 scheduled_elsewhere 承担；
		# arrival_reject_cache 仅作会话级记录并在读档时清空，不在此处做跨回合永久拉黑（保持被拒角色下回合可再请求）。
	if cond.has("ids") and cid not in cond.ids:
		return "card_ids"
	if cond.get("need_met", false) and not p.get("known", false):
		return "need_met"
	var tags: Array = p.get("tags", [])
	if cond.has("any_tags") and not cond.any_tags.any(func(t: String) -> bool: return t in tags):
		return "card_tags"
	for t: String in cond.get("exclude_tags", []):
		if t in tags:
			return "card_tags"
	# v1.4 when 扩展门控
	if cond.has("min_affection"):
		var av: Variant = p.get("affection", 0.0)
		var aff: float = float(av) if _num(av) else 0.0
		if aff < float(cond.min_affection):
			return "min_affection"
	if cond.has("max_affection"):
		var av2: Variant = p.get("affection", 0.0)
		var aff2: float = float(av2) if _num(av2) else 0.0
		if aff2 > float(cond.max_affection):
			return "max_affection"
	if cond.has("has_promise"):
		var want: bool = cond.has_promise == true
		var hooks: Array = bus if bus is Array else hook_bus(s, b)
		var active_promise := false
		for hv: Variant in hooks:
			var hd := _dict(hv)
			# 无署名场外卡（cid == ""）由 reactive_rows 置空角色，钩子匹配只按信号池类型，不按归属人。
			if not cid.is_empty() and _s(hd.get("char_id")) != cid:
				continue
			if hd.get("is_promise", false) == true:
				active_promise = true
				break
		if active_promise != want:
			return "has_promise"
	if cond.has("hook_types"):
		var hooks2: Array = bus if bus is Array else hook_bus(s, b)
		var matched := false
		for hv: Variant in hooks2:
			var hd := _dict(hv)
			if not cid.is_empty() and _s(hd.get("char_id")) != cid:
				continue
			var htypes: Array = _list(hd.get("types"))
			for t: Variant in _list(cond.hook_types):
				if t in htypes:
					matched = true
					break
			if matched:
				break
		if not matched:
			return "hook_types"
	# v1.4 双档同框
	var required: Array = _list(card.get("required_co_present"))
	var optional: Array = _list(card.get("optional_co_present"))
	if not required.is_empty() or not optional.is_empty():
		var co := _co_present_info(s, card)
		if not required.is_empty():
			if not co.valid:
				return "co_present_pending"
			if not co.missing.is_empty():
				return "co_present_missing"
	# v1.4 永久限次
	var mt: Variant = card.get("max_triggers", 0)
	if _num(mt) and int(mt) > 0:
		if b.get("card_triggers_corrupt", false) == true:
			return "card_triggers_pending"
		var triggers: Variant = b.get("card_triggers", {})
		if not triggers is Dictionary:
			return "card_triggers_pending"
		var arr: Variant = triggers.get(card.id)
		var used: int = arr.size() if arr is Array else 0
		if used >= int(mt):
			return "max_triggers"
	return ""

# ---------------------------------------------------------------------------
# M2：未探索偏远区软压权
# ---------------------------------------------------------------------------

static func _f(v: Variant, fallback: float) -> float:
	return float(v) if _num(v) else fallback

## 标签自推导：命中的标签系数连乘后钳制；一个都没命中按 pending 规则回退中性 1.0。
static func tag_factor(tags: Array, remote: Dictionary) -> float:
	var table := _dict(remote.get("tag_factors"))
	var f := 1.0
	var hit := false
	for t: Variant in tags:
		if table.has(t) and _num(table[t]):
			f *= float(table[t])
			hit = true
	if not hit:
		return 1.0
	return clampf(f, _f(remote.get("f_tags_min"), 0.0), _f(remote.get("f_tags_max"), INF))

## remote 快照由 GensokyoDirector._remote_snapshot() 组装：store 配置 + visited_clusters + Phase 1B 异变上下文。
## 返回 {"remote": bool, "mult": float, "cluster": String}。remote == true 表示「未踏足且未相识的偏远区角色」，
## 只有这类角色参与远客封顶、远客冷却与来访理由。lore_mobility_floor >= 1 的设定特例（古明地恋）不算远客。
##   m_explore = max(lore_floor, clamp(b_base × f_tags × m_crisis, m_floor, 1.0))
##   m_crisis = crisis × (related_mult，仅异变中且所属区域在 related_clusters 内)
static func remote_info(cid: String, p: Dictionary, remote: Dictionary) -> Dictionary:
	var none := {"remote": false, "mult": 1.0, "cluster": ""}
	if cid.is_empty() or remote.is_empty():
		return none
	var cluster := _s(_dict(remote.get("regions")).get(_s(p.get("bind_node")), ""))
	if cluster.is_empty() or p.get("known", false) == true or _dict(remote.get("visited_clusters")).has(cluster):
		return none
	var lore := clampf(_f(_dict(remote.get("lore_mobility_floor")).get(cid), 0.0), 0.0, 1.0)
	if lore >= 1.0:
		return none
	var crisis := maxf(_f(remote.get("crisis"), 1.0), 0.0)
	if remote.get("incident_active", false) == true and cluster in _list(remote.get("related_clusters")):
		crisis *= maxf(_f(remote.get("related_mult"), 1.0), 0.0)
	var m := clampf(_f(remote.get("b_base"), 1.0) * tag_factor(_list(p.get("tags")), remote) * crisis,
		clampf(_f(remote.get("m_floor"), 0.0), 0.0, 1.0), 1.0)
	return {"remote": true, "mult": maxf(lore, m), "cluster": cluster}

## 远客池占比上限：平时 cap_normal，异变期 cap_incident；钳到 [0, 0.95]。
static func remote_cap(remote: Dictionary) -> float:
	var key := "cap_incident" if remote.get("incident_active", false) == true else "cap_normal"
	return clampf(_f(remote.get(key), 1.0), 0.0, 0.95)

# ---------------------------------------------------------------------------
# M1：统一可用性门控与世界状态软乘子
# ---------------------------------------------------------------------------

## 返回不可用原因，可用返回 ""。snap.ineligible 由 world.gd availability() 给出（只含探针已实锤的维度）；
## 异变黑幕在这里结合卡面判断：卡面 allow_culprit == true 时放行。
static func is_character_eligible(cid: String, card: Dictionary, s: Dictionary, bypass_grudge: bool = false) -> String:
	var why := _s(_dict(s.get("ineligible")).get(cid))
	if not why.is_empty() and not (bypass_grudge and why == "grudge"):
		return why
	var inc := _dict(_dict(s.get("world")).get("incident"))
	if inc.get("active", false) == true and cid == _s(inc.get("culprit_id")) and card.get("allow_culprit", false) != true:
		return "culprit"
	return ""

## 异变热度：age ≤ window 时为 boost；之后在 fade 天内线性回落到 1.0（fade = 0 则窗口一过即 1.0）。
static func incident_heat(age: float, w: Dictionary) -> float:
	var boost := _f(w.get("incident_boost"), 1.0)
	var window := _f(w.get("incident_window_days"), 0.0)
	var fade := _f(w.get("incident_fade_days"), 0.0)
	if age <= window:
		return boost
	if fade <= 0.0 or age >= window + fade:
		return 1.0
	return boost + (1.0 - boost) * (age - window) / fade

static func _incident_card(card: Dictionary, w: Dictionary) -> bool:
	var tags := _list(w.get("incident_card_tags"))
	for t: Variant in _list(_dict(card.get("when")).get("any_tags")):
		if t in tags:
			return true
	return false

## M_world = clamp(M_season × M_incident × M_rumor, m_min, m_max)。snap.world 为空（旧调用方）时恒 1.0。
##   M_season ：卡面 season_affinity 命中 ×season_match，不命中 ×season_off；无此字段或季节 pending 为 1.0
##   M_incident：异变活跃且卡面 when.any_tags 含 incident_card_tags 时 × incident_heat(age_days)
##   M_rumor  ：候选角色持有 / 议论过某条活跃流言时 × rumor_holder_mult
static func world_mult(card: Dictionary, cid: String, w: Dictionary) -> float:
	if w.is_empty():
		return 1.0
	var m := 1.0
	var affinity := _list(card.get("season_affinity"))
	var season := _s(w.get("season"))
	if not affinity.is_empty() and not season.is_empty():
		m *= _f(w.get("season_match"), 1.0) if season in affinity else _f(w.get("season_off"), 1.0)
	var inc := _dict(w.get("incident"))
	if inc.get("active", false) == true and _incident_card(card, w):
		m *= incident_heat(_f(inc.get("age_days"), 0.0), w)
	if not cid.is_empty() and _dict(w.get("rumor_holders")).has(cid):
		m *= _f(w.get("rumor_holder_mult"), 1.0)
	return clampf(m, _f(w.get("m_min"), 0.0), _f(w.get("m_max"), INF))

## M3 情绪 / 危机压制：只作用于 taste.card_ids 里的饮食卡。
static func taste_suppress(card: Dictionary, affection: float, w: Dictionary) -> float:
	var taste := _dict(w.get("taste"))
	if card.get("id", "") not in _list(taste.get("card_ids")):
		return 1.0
	var inc := _dict(w.get("incident"))
	var stage := int(_f(inc.get("stage"), 0.0)) if inc.get("active", false) == true else 0
	if affection < 0.0 or stage >= int(_f(taste.get("suppress_stage"), 99.0)):
		return clampf(_f(taste.get("suppress_mult"), 1.0), 0.0, 1.0)
	return 1.0

static func _skip(counts: Dictionary, why: String) -> void:
	counts[why] = 1 + int(counts.get(why, 0))

static func build_pool(s: Dictionary, b: Dictionary, events: Dictionary) -> Dictionary:
	var people: Dictionary = s.people
	var ids := people.keys()
	ids.sort()  # JSON 对象的键顺序不参与抽签。
	var hooks := hook_bonuses(s.get("hooks"), people)
	var options: Dictionary = events.pool
	var scene := scene_of(s)
	var mults: Dictionary = SCENES[scene]
	var game_options := _dict(s.get("options"))
	var rh := rhythm_config(game_options)
	var pstate := pace_state(s, b, game_options)
	var ambient_scale: float = float(rh.get("relax_ambient_mult", 1.0)) if pstate.relax else 1.0
	var roam := _dict(s.get("roaming_here"))
	var circle := owner_circle(s, scene)
	var owner := _s(s.get("room_owner_id")) if scene == "other_private" else ""
	var genders := bath_genders(s)
	var remote := _dict(s.get("remote"))
	var remote_until := int(b.get("remote_until", -1))
	var world := _dict(s.get("world"))
	var immersion := _dict(s.get("immersion"))
	var immersive := immersion_on(s)
	var node := node_profile(s, _s(s.get("location")))
	var candidates: Array[Dictionary] = []
	var skipped := {}
	var highest := -INF
	for card: Dictionary in events.cards:
		if _s(card.get("track")) == "signature":
			_skip(skipped, "signature_track")
			continue
		if _dict(card.get("when")).has("hook_types"):
			_skip(skipped, "hook_types_only")
			continue
		# 无署名场外动静只有一张签，不乘以全角色数，不占熟人或生面孔配额。
		var targets: Array = [""] if card.type == "offstage" else ids
		for cid_raw: Variant in targets:
			var cid := _s(cid_raw)
			var p: Dictionary = people.get(cid_raw, {}) if not cid.is_empty() else {}
			var why := _blocked(s, b, card, cid, p, genders)
			if not why.is_empty():
				_skip(skipped, why)
				continue
			var presence := presence_of(cid, p, s)
			if presence in ["unavailable", "scheduled_elsewhere"]:
				_skip(skipped, presence)
				continue
			# Stage P3：反应卡 reach_mode=local_only 时拒绝跨区（traveler/inaccessible）角色。
			if _s(card.get("reach_mode")) == "local_only" and presence in ["traveler", "inaccessible"]:
				_skip(skipped, "reach_local_only")
				continue
			var encounter := _s(card.get("encounter"))
			if encounter not in ["casual", "purposeful", "special"]:
				encounter = "purposeful"
			var outdoor_only: bool = _dict(card.get("when")).get("outdoor_only", false) == true
			if immersive and outdoor_only and _s(s.get("indoor_state")) != "outdoor":
				_skip(skipped, "outdoor_only")
				continue
			if immersive and encounter == "casual":
				if _s(s.get("indoor_state")) != "outdoor":
					_skip(skipped, "casual_indoor")
					continue
				if not cid.is_empty() and presence != "local" and _s(node.get("access")) != "open":
					_skip(skipped, "casual_secluded")
					continue
				if presence == "inaccessible":
					_skip(skipped, "inaccessible")
					continue
			elif immersive and presence == "inaccessible" and encounter != "special":
				_skip(skipped, "inaccessible")
				continue
			var traveler_mult := 1.0
			if immersive and encounter == "purposeful" and presence == "traveler" and _s(node.get("access")) == "secluded":
				var lore: Variant = _dict(remote.get("lore_mobility_floor")).get(cid, 0)
				if p.get("known", false) != true and not (_num(lore) and float(lore) >= 1.0):
					_skip(skipped, "secluded_unknown")
					continue
				var mv: Variant = immersion.get("secluded_traveler_mult", 0.25)
				traveler_mult = clampf(float(mv), 0.0, 1.0) if _num(mv) else 0.25
			var tier := char_tier_of(p, s)
			var night := night_blocked(s, p, tier)
			var far := remote_info(cid, p, remote)
			if immersive and presence == "local":
				far = {"remote": false, "mult": 1.0, "cluster": ""}
			if far.remote and s.total < remote_until:
				_skip(skipped, "remote_cooldown")
				continue
			var memos_n := int(p.get("memos", 0)) if _num(p.get("memos", 0)) else 0
			var deep_n := int(p.get("deep", 0)) if _num(p.get("deep", 0)) else 0
			var f := familiarity(memos_n, options.familiarity_half)
			var a: float = float(p.get("affection", 0.0)) if _num(p.get("affection", 0.0)) else 0.0
			var met: bool = p.get("known", false) == true
			var group := "offstage" if cid.is_empty() else "known" if met else "stranger"
			var relation := tone(met, a, memos_n, deep_n)
			var k: int = b.recent_cast.count(cid)
			var recover := recovery(s.total, int(b.char_until.get(cid, -1)))
			var decay := recover * pow(STREAK_DECAY, k)
			var w: float = card.base_weight
			if not cid.is_empty():
				w *= lerpf(options.familiarity_floor, 1.0, f) * (1.0 + 0.5 * clampf(a / 100.0, -1.0, 1.0))
			var in_char_exempt: bool = _s(s.get("location")) in _list(p.get("exempt_nodes"))
			var exempt_tags: Array = []
			if immersive and (presence == "local" or in_char_exempt):
				var raw_exempt: Variant = immersion.get("local_exempt_penalty_tags", ["宅居"])
				exempt_tags = _list(raw_exempt) if raw_exempt is Array and not raw_exempt.is_empty() else ["宅居"]
			w = modified_weight(w + hooks.get(cid, 0), card.weight_modifiers, p.get("tags", []), exempt_tags) * decay
			var roaming: bool = not cid.is_empty() and roam.get(cid, false) == true
			if roaming:
				w *= ROAM_MULT
			var lm_v: Variant = node.get("local_mult", immersion.get("secluded_local_mult", 2.3))
			var local_mult := 1.0
			if immersive and _s(node.get("access")) == "secluded" and presence == "local" and _num(lm_v):
				local_mult = clampf(float(lm_v), 1.0, 5.0)
			w *= float(far.mult) * traveler_mult * local_mult
			var wm := world_mult(card, cid, world)
			w *= wm * taste_suppress(card, a, world)
			w *= ambient_scale
			if w <= 0.0:
				_skip(skipped, "zero_weight")
				continue
			highest = maxf(highest, card.salience)
			var rel := relation_of(cid, p, owner, circle)
			var row := {"card": card, "cid": cid, "name": p.get("name", ""), "group": group, "tone": relation,
				"negative": a < 0, "f": f, "hooks": hooks.get(cid, 0), "k": k, "recovery": recover, "decay": decay,
				"roam": roaming, "relation": rel, "scene_mult": scene_relation_mult(scene, rel, a, game_options),
				"presence": presence, "char_tier": tier, "night_blocked": night, "traveler_mult": traveler_mult,
				"remote": far.remote, "explore": far.mult, "cluster": far.cluster, "world_mult": wm,
				"budget": stay_budget(card.base_turns, p.get("trait_mult", 1.0), relation), "weight": w}
			if card.has("optional_co_present") or card.has("required_co_present"):
				var co := _co_present_info(s, card)
				row["co_present"] = co.co_present
				row["co_present_ids"] = co.optional_present
				row["solo"] = not co.co_present
			candidates.append(row)
	var known := 0.0
	var strangers := 0.0
	var rows: Array[Dictionary] = []
	var secluded_on: bool = immersive and _s(node.get("access")) == "secluded"
	for row: Dictionary in candidates:
		if row.card.salience < highest - DELTA:
			_skip(skipped, "salience")
			continue
		rows.append(row)
		if row.group == "known":
			known += row.weight
		elif row.group == "stranger":
			if not (secluded_on and _s(row.get("presence")) == "local"):
				strangers += row.weight
	var floor_w := floor_weight(options)
	var bonus := early_bonus(people, scene)
	var cap := maxf(options.stranger_cap, 0.0) + bonus
	var reference := maxf(known, floor_w)
	var scale := minf(1.0, cap * reference / strangers) if strangers > 0.0 else 1.0
	var active := 0.0
	var offstage := 0.0
	for row: Dictionary in rows:
		if row.group == "stranger" and not (secluded_on and _s(row.get("presence")) == "local"):
			row.weight *= scale
		row["pre_scene"] = row.weight
		row.weight *= float(row.scene_mult)
		active += row.weight
		if row.group == "offstage":
			offstage += row.weight
	# M2 远客池封顶：在场景乘子之后按最终结果占比封顶，参照含空签，远客独占池时也连续且不失控。
	var remote_w := 0.0
	for row: Dictionary in rows:
		if row.remote:
			remote_w += row.weight
	var remote_scale := 1.0
	if remote_w > 0.0:
		var rcap := remote_cap(remote)
		remote_scale = minf(1.0, rcap * (active - remote_w + floor_w) / ((1.0 - rcap) * remote_w))
		if remote_scale < 1.0:
			active -= remote_w * (1.0 - remote_scale)
			for row: Dictionary in rows:
				if row.remote:
					row.weight *= remote_scale
	# v1.3-r4 闭塞节点分桶封顶：invited / traveler 相对 local 与空签封顶，防止人数稀释本地与熟人。
	if secluded_on:
		var ic_v: Variant = node.get("invited_cap", immersion.get("secluded_invited_cap", 0.30))
		var icap: float = clampf(float(ic_v), 0.0, 0.95) if _num(ic_v) else 0.30
		var local_w := 0.0
		var inv_w := 0.0
		for row: Dictionary in rows:
			if _s(row.get("cid")) == "":
				continue
			var pres := _s(row.get("presence"))
			if pres == "local":
				local_w += row.weight
			elif pres == "invited":
				inv_w += row.weight
		if local_w > 0.0 and inv_w > 0.0 and icap < 1.0:
			var max_inv_w: float = (icap / (1.0 - icap)) * local_w
			if inv_w > max_inv_w:
				var iscale: float = max_inv_w / inv_w
				active -= inv_w * (1.0 - iscale)
				for row: Dictionary in rows:
					if _s(row.get("cid")) != "" and _s(row.get("presence")) == "invited":
						row.weight *= iscale
		var tc_v: Variant = node.get("traveler_cap", immersion.get("secluded_traveler_cap", 0.20))
		var tcap: float = clampf(float(tc_v), 0.0, 0.95) if _num(tc_v) else 0.20
		var trav_w := 0.0
		var non_trav_w := 0.0
		for row: Dictionary in rows:
			if _s(row.get("cid")) == "":
				continue
			if _s(row.get("presence")) == "traveler":
				trav_w += row.weight
			else:
				non_trav_w += row.weight
		if trav_w > 0.0:
			var ref := maxf(non_trav_w, floor_w)
			var max_trav_w: float = ((tcap / (1.0 - tcap)) * ref) if tcap < 1.0 else trav_w
			if trav_w > max_trav_w:
				var tscale: float = max_trav_w / trav_w
				active -= trav_w * (1.0 - tscale)
				for row: Dictionary in rows:
					if _s(row.get("cid")) != "" and _s(row.get("presence")) == "traveler":
						row.weight *= tscale
	var gate: float = gate_mult(_s(s.get("frequency")))
	var p_roll: float = roll_chance(options.idle_share, mults.quiet, gate)
	# idle / idle_only 保留 v1.0 键名供日志与旧调用方读取；idle 现在等于固定空签 W_floor。
	return {"rows": rows, "known": known, "strangers": strangers, "scale": scale, "active": active,
		"offstage": offstage, "scene": scene, "quiet": mults.quiet, "early_bonus": bonus, "gate_mult": gate, "p_roll": p_roll, "floor": floor_w,
		"remote_weight": remote_w * remote_scale, "remote_scale": remote_scale,
		"relax": pstate.relax, "tension": pstate.tension, "ambient_scale": ambient_scale,
		"idle": floor_w, "idle_only": p_roll <= 0.0, "total": active + floor_w, "skipped": skipped}

## CK3 外门：独立子流，不消耗池内抽签的随机数。
static func passes_gate(p_roll: float, native_seed: int) -> bool:
	if p_roll >= 1.0:
		return true
	if p_roll <= 0.0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = native_seed
	rng.state = rng.state ^ hash("gate")
	return rng.randf() < p_roll

## 返回 {"pick": row} 或 {"reason": "idle_share" | "gate" | "empty_pool" | "requested_card_ineligible" | "floor"}。
## force 只供调试，跳过外门与空签；已进池的到场重试用 skip_gate，仍可能抽中空签。
static func draw(pool: Dictionary, native_seed: int, force: bool = false, requested: String = "", skip_gate: bool = false) -> Dictionary:
	if not force and not skip_gate:
		if pool.idle_only:
			return {"reason": "idle_share"}
		if not passes_gate(float(pool.p_roll), native_seed):
			return {"reason": "gate"}
	var values: Array[float] = []
	var choices: Array[Dictionary] = []
	for row: Dictionary in pool.rows:
		if row.weight > 0 and (not force or requested.is_empty() or row.card.id == requested):
			values.append(row.weight)
			choices.append(row)
	if choices.is_empty():
		return {"reason": "requested_card_ineligible" if force and not requested.is_empty() else "empty_pool"}
	var floor_w := float(pool.get("floor", 0.0))
	if not force and floor_w > 0.0:
		values.append(floor_w)
	# 先按最大值等比归一，再下转 float32；整池极小的正权也不归零。
	var largest: float = values.max()
	var weights := PackedFloat32Array()
	for w: float in values:
		weights.append(w / largest)
	var rng := RandomNumberGenerator.new()
	rng.seed = native_seed
	var i := rng.rand_weighted(weights)
	return {"reason": "floor"} if i < 0 or i >= choices.size() else {"pick": choices[i]}

## 排查日志用：按最终权重降序取前 n 个候选（不改动池内顺序）。
static func top_rows(pool: Dictionary, n: int = 3) -> Array:
	var rows: Array = []
	rows.assign(pool.get("rows", []))
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.weight > y.weight or (x.weight == y.weight and str(x.card.id) + "|" + str(x.cid) < str(y.card.id) + "|" + str(y.cid)))
	return rows.slice(0, maxi(0, n))

# ---------------------------------------------------------------------------
# v1.5 Wave 1A · Stage P1–P4 抽前准入与非漫游池负向缓存
# ---------------------------------------------------------------------------

## 纯内存会话级负向缓存：键 (cid, location, time_slot, day) -> true；SL 读档时由 clear_arrival_reject_cache() 清空。
static var arrival_reject_cache: Dictionary = {}

static func arrival_cache_key(cid: String, location: String, time_slot: String, day: int) -> String:
	return "%s|%s|%s|%d" % [cid, location, time_slot, day]

static func _day_of(s: Dictionary) -> int:
	return int(s.get("day", 0)) if _num(s.get("day", 0)) else 0

static func mark_arrival_rejected(cid: String, s: Dictionary) -> void:
	if cid.is_empty():
		return
	arrival_reject_cache[arrival_cache_key(cid, _s(s.get("location")), _s(s.get("time_slot")), _day_of(s))] = true

static func is_arrival_rejected(cid: String, s: Dictionary) -> bool:
	if cid.is_empty():
		return false
	return arrival_reject_cache.has(arrival_cache_key(cid, _s(s.get("location")), _s(s.get("time_slot")), _day_of(s)))

## 读档 / SL 时强制清空负向缓存（挂入现有读档清理路径）。
static func clear_arrival_reject_cache() -> void:
	arrival_reject_cache.clear()

## Stage P1 宿主/MOD 硬锁（纯函数）：显式 bind_node=="" 或宿主 get_npc_node 明确返回 "" 直接剔除。
## 缺 bind_node 键的普通角色不视为硬锁（缺省未知，不当成锁定而强行剔除）。
static func stage_p1_should_lock(card_entry: Variant, npc_node: Variant) -> bool:
	if card_entry is Dictionary and card_entry.has("bind_node") and _s(card_entry.get("bind_node")) == "":
		return true
	if npc_node is String and npc_node.strip_edges().is_empty():
		return true
	return false

## Stage P2 角色侧昼夜/空间硬红线（仅当角色显式声明 domain_tags 时生效，默认不改变既有行为）。
##   indoor_only：当前非室内 → 剔除；
##   nocturnal：白昼空投公开街头（public + outdoor）→ 剔除；
##   reclusive：在非归属公开街头（public + outdoor 且 location 不在 home_nodes）→ 剔除（室内子地点豁免）。
static func _domain_reason(p: Dictionary, s: Dictionary) -> String:
	var tags: Array = _list(p.get("domain_tags"))
	if tags.is_empty():
		return ""
	var public_street: bool = _s(s.get("scene_type")) == "public" and _s(s.get("indoor_state")) == "outdoor"
	if "indoor_only" in tags and _s(s.get("indoor_state")) != "indoor":
		return "domain_indoor"
	if "nocturnal" in tags and public_street and _s(s.get("time_slot")) != "night":
		return "domain_nocturnal"
	if "reclusive" in tags and public_street and _s(s.get("location")) not in _list(p.get("home_nodes")):
		return "domain_reclusive"
	return ""
