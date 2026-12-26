extends RefCounted
## L0 节奏折叠纯函数（单一温度计/冷却/落空连击/空签保底数学），数学与 v1.5.1 完全等价。
## 零 preload、零向上依赖：全部配置字典（pace/rhythm/private_relations/option/new_day_idle）
## 经调用方以 `cfg` 字典显式注入具体数值配置，本模块零硬编码、零向上依赖，保持数值单一真源。


static func pace_of(frequency: String, cfg: Dictionary) -> Dictionary:
	var pace: Dictionary = cfg["pace"]
	return pace.get(frequency, pace.medium)


## 双轴节拍：只控制有效空闲回合门槛，不再有每日硬上限。
static func pace_config(frequency: String, options: Dictionary, cfg: Dictionary) -> Dictionary:
	var pace: Dictionary = cfg["pace"]
	var d: Dictionary = (pace.get(frequency, pace.medium) as Dictionary).duplicate(true)
	var raw: Variant = options.get("pace_presets")
	if raw is Dictionary and (raw as Dictionary).get(frequency) is Dictionary:
		var row: Dictionary = (raw as Dictionary)[frequency]
		for key: String in d:
			var v: Variant = row.get(key)
			if _num(v) and float(v) >= 0.0:
				d[key] = float(v) if d[key] is float else int(v)
	return d


static func rhythm_config(options: Dictionary, cfg: Dictionary) -> Dictionary:
	var d: Dictionary = (cfg["rhythm"] as Dictionary).duplicate(true)
	var raw: Variant = options.get("rhythm")
	if raw is Dictionary:
		var raw_d: Dictionary = raw
		var inc: Variant = raw_d.get("tension_inc")
		if inc is Dictionary:
			var inc_d: Dictionary = inc
			for track: String in d.tension_inc:
				var v: Variant = inc_d.get(track)
				if _num(v) and float(v) >= 0.0:
					d.tension_inc[track] = float(v)
		var urg: Variant = raw_d.get("urgency")
		if urg is Dictionary:
			var urg_d: Dictionary = urg
			for key: String in d.urgency:
				var v: Variant = urg_d.get(key)
				if _num(v) and float(v) >= 0.0:
					d.urgency[key] = float(v)
	return d


static func private_relations(options: Dictionary, cfg: Dictionary) -> Dictionary:
	var d: Dictionary = (cfg["private_relations"] as Dictionary).duplicate(true)
	var raw: Variant = options.get("private_relations")
	if raw is Dictionary:
		var raw_d: Dictionary = raw
		for key: String in d:
			var v: Variant = raw_d.get(key)
			if _num(v) and float(v) >= 0.0:
				d[key] = float(v)
	return d


## idle_turns：自上一位导演访客告辞结算（或无访客的场外动静结算 / 跨天）之后累计的有效空闲回合。
static func pace_block(idle_turns: int, today: int, frequency: String, cfg: Dictionary) -> String:
	var pace := pace_of(frequency, cfg)
	if idle_turns < int(pace.get("min_idle_turns", 0)):
		return "cooldown"
	return ""


## 面板只读显示：全局剩余空闲回合。
static func idle_left(idle_turns: int, frequency: String, cfg: Dictionary) -> int:
	var pace := pace_of(frequency, cfg)
	return maxi(0, int(pace.get("min_idle_turns", 0)) - idle_turns)

# ---------------------------------------------------------------------------
# v1.4 统一节奏配置（数值真源在 L0 defaults 的 OPTION_DEFAULTS；纯引擎调用缺键时回退 SPEC 初始值）
# ---------------------------------------------------------------------------


## v1.6 Phase 3：旧 _reactive_cfg（gate_prob / relax_mult 概率外门/Relax 缩放）死路径已彻底清除，
## 正交两步内核改由显式空签槽 W_nothing 承担，不再有概率外门。此处不再保留任何转发垫片。


static func _track_b_cfg(options: Dictionary, cfg: Dictionary) -> Dictionary:
	var d: Dictionary = ((cfg["option"] as Dictionary).track_b as Dictionary).duplicate(true)
	var raw: Variant = options.get("track_b")
	if raw is Dictionary:
		var raw_d: Dictionary = raw
		for k: String in ["min_global_idle", "revisit_away_turns"]:
			var v: Variant = raw_d.get(k)
			if _num(v) and float(v) == floor(float(v)) and float(v) >= 0.0:
				d[k] = int(v)
		for k: String in ["nothing_weight", "nothing_weight_floor"]:
			var v: Variant = raw_d.get(k)
			if _num(v) and float(v) >= 0.0:
				d[k] = float(v)
		for k: String in ["rest_mult"]:
			var v: Variant = raw_d.get(k)
			if _num(v) and float(v) >= 1.0:
				d[k] = float(v)
		var rw: Variant = raw_d.get("rarity_weights")
		if rw is Dictionary:
			var rw_d: Dictionary = rw
			for tier: String in d.rarity_weights:
				var v: Variant = rw_d.get(tier)
				if _num(v) and float(v) >= 0.0:
					d.rarity_weights[tier] = float(v)
		var cc: Variant = raw_d.get("cadence_cooldown_mins")
		if cc is Dictionary:
			var cc_d: Dictionary = cc
			for tier: String in d.cadence_cooldown_mins:
				var v: Variant = cc_d.get(tier)
				if _num(v) and float(v) >= 0.0:
					d.cadence_cooldown_mins[tier] = int(v)
	return d


## 展开自定义节奏：custom_daily_cap（默认 0 无限制；>0 对全轨道当日总数生效；-1 亦为无限制）；
## custom_idle_turns（>0 覆盖五元组里的 min_idle_turns）。
static func pace_limits(frequency: String, options: Dictionary, cfg: Dictionary) -> Dictionary:
	var pace := pace_config(frequency, options, cfg)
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
	return { "idle": idle_req, "cap": cap }


static func pace_block_cfg(
	idle_turns: int,
	today: int,
	frequency: String,
	options: Dictionary,
	cfg: Dictionary,
) -> String:
	var lim := pace_limits(frequency, options, cfg)
	if idle_turns < int(lim.idle):
		return "cooldown"
	if int(lim.cap) > 0 and today >= int(lim.cap):
		return "daily_limit"
	return ""


static func idle_left_cfg(idle_turns: int, frequency: String, options: Dictionary, cfg: Dictionary) -> int:
	return maxi(0, int(pace_limits(frequency, options, cfg).idle) - idle_turns)


## 每个 GS_TURN 结束时调用一次，返回新的空闲计数。
##   "idle"      ：无导演访客在场、未踩红线、本回合没有抽中任何事件 → +1
##   "triggered" ：本回合抽中访客或场外动静 → 归零（访客退场后才开始重新数；场外动静下回合起算）
##   "new_day"   ：游戏内 day 变更 → 设为 NEW_DAY_IDLE（中/高频醒来即解封，低频留 3 回合清晨缓冲）
##   "visitor"   ：导演访客在场，含告辞结算当回合 → 不变
##   "redline"   ：踩中「绝不打扰」红线被跳过 → 不变
##   其他未知值   ：保守不变
static func idle_next(idle_turns: int, kind: String, cfg: Dictionary) -> int:
	match kind:
		"idle":
			return idle_turns + 1
		"triggered":
			return 0
		"new_day":
			return int(cfg["new_day_idle"])
	return idle_turns

# ---------------------------------------------------------------------------
# v1.5 Wave 2B 双轴节奏：时间轴指数衰减张力 × 有效回合轴保底
# ---------------------------------------------------------------------------


## 纯函数：按 (total_mins, hist_len) 顺序从 s.records 确定性折叠重算张力与上次成功戳。
## 冷却 / 空闲 / 连空由 records / idle_ticks / track_b_miss 在 Store 侧同步恢复。
static func rebuild_rhythm(s: Dictionary, options: Dictionary, cfg: Dictionary) -> void:
	var records: Array = _list(s.get("records")).duplicate()
	records.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ad: Dictionary = _dict(a)
		var bd: Dictionary = _dict(b)
		var at: int = int(ad.get("total_mins", 0))
		var bt: int = int(bd.get("total_mins", 0))
		return at < bt or (at == bt and int(ad.get("hist_len", 0)) < int(bd.get("hist_len", 0))))
	var cfg_pace := pace_config(_s(options.get("frequency")), options, cfg)
	var rh := rhythm_config(options, cfg)
	var tau: float = maxf(float(cfg_pace.get("tau_mins", 240.0)), 1.0)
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
		var inc: Variant = _dict(_sched(cfg).get("delta_t")).get(track)
		if not _num(inc):
			inc = _dict(rh.get("tension_inc")).get(track, 1.0)
		tension += float(inc) if _num(inc) else 0.0
		prev_total = total
		prev_hist = hist
		last_track = track
	s["tension"] = maxf(tension, 0.0)
	s["tension_stamp"] = { "total_mins": prev_total, "hist_len": prev_hist }
	s["last_success_total"] = prev_total
	s["last_success_hist"] = prev_hist
	s["last_success_track"] = last_track
	var miss: Variant = s.get("track_b_miss")
	if not (miss is Dictionary and _num((miss as Dictionary).get("streak"))):
		s["track_b_miss"] = { "streak": 0, "stamp": {} }


## 当前时刻张力：只按时间轴指数衰减，跨夜睡眠跳时同样只衰减，不制造保底连击。
static func tension_at(s: Dictionary, b: Dictionary, total: int, options: Dictionary, cfg: Dictionary) -> float:
	var cfg_pace := pace_config(_s(s.get("frequency")), options, cfg)
	var tau: float = maxf(float(cfg_pace.get("tau_mins", 240.0)), 1.0)
	var stamp: Dictionary = _dict(b.get("tension_stamp"))
	var base_total: Variant = stamp.get("total_mins", -1)
	if not _num(base_total) or int(base_total) < 0:
		return 0.0
	var base: float = float(b.get("tension", 0.0)) if _num(b.get("tension", 0.0)) else 0.0
	return maxf(0.0, base * exp(-float(maxi(0, total - int(base_total))) / tau))


## 仅供冻结的 v1.5 E-1 读取旧窗口，调度与候选池不使用此接口。
static func pace_state(s: Dictionary, b: Dictionary, options: Dictionary, cfg: Dictionary) -> Dictionary:
	var last := int(b.get("last_success_total", -1))
	var pace := pace_config(_s(s.get("frequency")), options, cfg)
	return { "relax": last >= 0 and int(s.get("total", 0)) - last < int(pace.relax_min_mins) }


## PT-104 紧急度：到期日越近权重越高；d_rem <= 0 触发临期旁路。
static func urgency_for(hook: Dictionary, day: int, options: Dictionary, cfg: Dictionary) -> Dictionary:
	var rh := rhythm_config(options, cfg)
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
		return { "mult": mult, "d_rem": d_rem, "bypass": d_rem <= 0 }
	var source := _s(hook.get("source"))
	var undated: float = 1.0
	if source == "memory" or source == "native":
		undated = float(urg.get("undated", 1.5))
	return { "mult": undated, "d_rem": 1 << 30, "bypass": false }


## PT-105：other_private 场景按房主关系分档。
static func private_owner_mult(relation: String, affection: float, options: Dictionary, cfg: Dictionary) -> float:
	var cfg_rel := private_relations(options, cfg)
	match relation:
		"owner":
			return float(cfg_rel.get("owner", 1.0))
		"lover", "circle":
			return float(cfg_rel.get("companion_close", 0.85))
		"known":
			return float(cfg_rel.get("companion_close", 0.85)) if affection >= float(cfg_rel.get("high_affection", 30.0)) else float(cfg_rel.get("acquaintance", 0.60))
	return float(cfg_rel.get("stranger", 0.25))


static func _whole(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n >= 0 and n == floor(n)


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


static func track_b_miss_streak(s: Dictionary) -> int:
	var miss: Variant = s.get("track_b_miss")
	if miss is Dictionary:
		var md: Dictionary = miss
		return int(md.streak) if _whole(md.get("streak")) else 0
	return 0

# ---------------------------------------------------------------------------
# v1.6 Phase 3 · 单一温度计与钩子语义曲线（纯函数，配置经 cfg["scheduler"] 注入）
# ---------------------------------------------------------------------------


static func _sched(cfg: Dictionary) -> Dictionary:
	var sch: Variant = cfg.get("scheduler")
	return sch if sch is Dictionary else {}


## 事件温度 T_events = Σ Δt_track(i)·exp(-(t_now - t_i)/τ_freq)，跳过多人次成员防双倍计温。
static func temperature_events(records: Variant, now_total: int, frequency: String, cfg: Dictionary) -> float:
	var sch := _sched(cfg)
	var taus: Dictionary = _dict(sch.get("tau_mins"))
	var taus_f: Variant = taus.get(frequency, taus.get("medium", 240.0))
	var tau: float = maxf(float(taus_f) if _num(taus_f) else 240.0, 1.0)
	var deltas: Dictionary = _dict(sch.get("delta_t"))
	var total := 0.0
	for rv: Variant in _list(records):
		var r: Dictionary = _dict(rv)
		if r.get("group_member", false) == true:
			continue
		var ti: Variant = r.get("total_mins")
		if not _num(ti):
			continue
		var dt: int = maxi(0, now_total - int(ti))
		var track := _s(r.get("track"))
		if track.is_empty():
			track = "ambient"
		var inc: Variant = deltas.get(track, deltas.get("ambient", 1.0))
		total += (float(inc) if _num(inc) else 1.0) * exp(-float(dt) / tau)
	return maxf(total, 0.0)


## 世界余波温度 T_world：available=false 严格 0；仅 active 或显式 aftermath 标记且在 0<=age<fade 窗口内线性淡出，否则 0。
static func temperature_world(incident: Variant, cfg: Dictionary) -> float:
	var inc: Dictionary = _dict(incident)
	if inc.get("available", false) != true:
		return 0.0
	# 硬伤2：available=true 但既非 active 也无显式余波标记时严格 0。
	# incident_of 默认带 age_days=0，旧守卫被穿透会误加满窗余波，此处用 active/aftermath 双条件封死。
	var active: bool = inc.get("active", false) == true
	var aftermath: bool = inc.get("aftermath", false) == true or inc.get("in_aftermath", false) == true
	if not active and not aftermath:
		return 0.0
	var sch := _sched(cfg)
	var fade_v: Variant = sch.get("world_fade_days", 3.0)
	var fade: float = float(fade_v) if _num(fade_v) else 3.0
	if fade <= 0.0:
		return 0.0
	var age_v: Variant = inc.get("age_days", 0)
	var age: float = float(age_v) if _num(age_v) else 0.0
	if age < 0.0 or age >= fade:
		return 0.0
	var dt_v: Variant = _dict(sch.get("delta_t")).get("world_aftermath", 0.0)
	var dt: float = float(dt_v) if _num(dt_v) else 0.0
	return dt * maxf(0.0, 1.0 - age / fade)


## 总温度 T_now = T_events + T_world。
static func temperature_now(
	records: Variant,
	now_total: int,
	frequency: String,
	incident: Variant,
	cfg: Dictionary,
) -> float:
	return temperature_events(records, now_total, frequency, cfg) + temperature_world(incident, cfg)


## 真约定临期提权 U_promise(d_rem)：d_rem 越小越高，单调递增；d_rem<=0 取峰值 urgent_due_mult。
static func promise_urgency(d_rem: int, cfg: Dictionary) -> float:
	var sch := _sched(cfg)
	var peak_v: Variant = sch.get("urgent_due_mult", 3.8)
	var peak: float = float(peak_v) if _num(peak_v) else 3.8
	if d_rem <= 0:
		return peak
	var pu: Dictionary = _dict(sch.get("promise_urgency"))
	var base_v: Variant = pu.get("base", 0.60)
	var slope_v: Variant = pu.get("slope", 1.0)
	var cap_v: Variant = pu.get("cap", 1.6)
	var base: float = float(base_v) if _num(base_v) else 0.60
	var slope: float = float(slope_v) if _num(slope_v) else 1.0
	var cap: float = minf(float(cap_v) if _num(cap_v) else 1.6, peak)
	return clampf(base + slope / maxf(1.0, float(d_rem)), base, cap)


## 小摩擦淡忘 U_grudge(age)：随 age 单调递减，绝无到期提权。
static func grudge_freshness(age: int, cfg: Dictionary) -> float:
	var sch := _sched(cfg)
	var gf: Dictionary = _dict(sch.get("grudge_freshness"))
	var base_v: Variant = gf.get("base", 1.80)
	var hl_v: Variant = gf.get("half_life_days", 4.0)
	var floor_v: Variant = gf.get("floor", 0.25)
	var base: float = float(base_v) if _num(base_v) else 1.80
	var hl: float = maxf(float(hl_v) if _num(hl_v) else 4.0, 0.001)
	var flo: float = float(floor_v) if _num(floor_v) else 0.25
	var a: int = maxi(0, age)
	return maxf(flo, base * pow(0.5, float(a) / hl))


## 跨夜回血清零：按 total_mins 倒序折叠同轨道连续有效事件段。
static func track_streak(records: Variant, now_total: int, cfg: Dictionary) -> Dictionary:
	var sch := _sched(cfg)
	var ov_v: Variant = sch.get("overnight_threshold_mins", 200)
	var overnight: int = int(ov_v) if _num(ov_v) else 200
	var arr := _list(records)
	var last_track := ""
	var streak := 0
	var cur_t := 0
	var seen := false
	for i in range(arr.size() - 1, -1, -1):
		var r: Dictionary = _dict(arr[i])
		if r.get("group_member", false) == true:
			continue
		var tv: Variant = r.get("total_mins")
		if not _num(tv):
			continue
		var t: int = int(tv)
		var track := _s(r.get("track"))
		if track.is_empty():
			track = "ambient"
		if not seen:
			if (now_total - t >= overnight
					or (now_total > t and floori(float(now_total) / 1440.0) > floori(float(t) / 1440.0))):
				return { "track": "", "streak": 0 }
			last_track = track
			streak = 1
			cur_t = t
			seen = true
			continue
		if (cur_t - t >= overnight
				or (cur_t > t and floori(float(cur_t) / 1440.0) > floori(float(t) / 1440.0))
				or track != last_track):
			break
		streak += 1
		cur_t = t
	if not seen:
		return { "track": "", "streak": 0 }
	return { "track": last_track, "streak": streak }


## 同轨道连续段疲劳衰减倍率：decay^streak，跨轨或空段返回 1.0。
static func track_fatigue_mult(track: String, streak_info: Dictionary, cfg: Dictionary) -> float:
	if _s(streak_info.get("track")) != track:
		return 1.0
	var streak: int = int(streak_info.get("streak", 0))
	if streak <= 0:
		return 1.0
	var dec_v: Variant = _dict(_sched(cfg).get("track_fatigue_decay")).get(track, 1.0)
	var decay: float = float(dec_v) if _num(dec_v) else 1.0
	return pow(clampf(decay, 0.01, 1.0), float(streak))
