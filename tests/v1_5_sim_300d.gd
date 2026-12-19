extends SceneTree
## v1.5 Wave 2AB 300 游戏日三画像无头模拟：蹲点 / 跑图 / 高频 SL。
## 直接调用真实 Engine / Store 纯函数；输出人类可读明细并验证 custom_daily_cap 生效。

const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const Store = preload("res://mods/gensokyo_director/store.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")

const DAYS := 300
const PRES := "0123456789abcdef0123456789abcdef"
const LOCATIONS := ["hakurei_shrine", "human_village", "forest_of_magic", "hakugyokurou"]
const PEOPLE_ORDER := ["char_reimu_th06", "char_marisa_th06", "char_youmu_th06", "char_sakuya_th06"]

var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func slot_of(mins: int) -> String:
	if mins >= 1260 or mins < 360:
		return "night"
	if mins < 660:
		return "morning"
	if mins < 840:
		return "noon"
	if mins < 1020:
		return "afternoon"
	return "evening"

func base_opts(frequency: String) -> Dictionary:
	var o: Dictionary = Store.OPTION_DEFAULTS.duplicate(true)
	o.frequency = frequency
	return o

func people_map() -> Dictionary:
	var out := {}
	for i: int in PEOPLE_ORDER.size():
		var cid: String = PEOPLE_ORDER[i]
		out[cid] = {"name": "角色%d" % i, "known": true, "enabled": true, "gender": "female",
			"close_to": [], "bind_node": LOCATIONS[i], "is_lover": false, "agenda": [], "exempt_nodes": [],
			"affection": 20 + i * 10, "memos": 1 + i, "deep": 0, "tags": [], "trait_mult": 1.0,
			"power_tier": 5, "domain_tags": [], "home_nodes": []}
	return out

func events() -> Dictionary:
	var cards: Array = []
	var colors := ["common", "uncommon", "rare", "landmark"]
	var cadence := ["short", "medium", "long", "short"]
	for i: int in LOCATIONS.size():
		cards.append({"id": "sig_%d" % i, "title": "专属%d" % i, "type": "visitor_arrival", "enabled": true,
			"appointment": false, "salience": 10, "base_turns": 3, "track": "signature",
			"rarity_tier": colors[i], "cadence_tier": cadence[i], "director_note": "专属测试卡。",
			"when": {"ids": [PEOPLE_ORDER[i]], "locations": [LOCATIONS[i]]}})
	for i: int in 5:
		cards.append({"id": "amb_%d" % i, "title": "日常%d" % i, "type": "visitor_arrival", "enabled": true,
			"appointment": false, "base_weight": 30.0 + i * 8.0, "salience": 10, "base_turns": 3,
			"encounter": "purposeful", "cooldown_mins": 0, "director_note": "日常测试卡。", "when": {}})
	cards.append({"id": "rxn_due", "title": "催办卡", "type": "offstage", "enabled": true, "appointment": false,
		"base_weight": 80.0, "salience": 10, "base_turns": 3, "cooldown_mins": 0,
		"director_note": "催办测试卡。", "when": {"has_promise": true}})
	var rep: Dictionary = Content.events_report({"cards": cards})
	return rep

func bucket() -> Dictionary:
	return {"records": [], "visitors": {}, "card_triggers": {}, "consumed_hooks": {},
		"card_until": {}, "char_until": {}, "recent_cast": [], "remote_until": -1}

func make_snap(profile: String, salt: int, day: int, mins: int, hist: int, location: String,
		b: Dictionary, opts: Dictionary, ext: Array) -> Dictionary:
	return {"key": "sim_%s_%d_%d_%d_%d" % [profile, salt, day, mins, hist], "day": day, "mins": mins,
		"total": day * 1440 + mins, "hist": hist, "location": location, "spot": "", "indoor_state": "outdoor",
		"scene_type": "public", "room_owner_id": "", "time_slot": slot_of(mins), "people": people_map(),
		"nodes": opts.nodes.duplicate(true), "immersion": opts.immersion.duplicate(true), "roaming_here": {},
		"roaming_elsewhere": {}, "resting_elsewhere": {}, "played": "", "companions": [], "portraits": {},
		"departed": [], "can_arrive": true, "reserved": {}, "intimacy_partner_only": false,
		"frequency": str(opts.get("frequency", "medium")), "hooks": [], "world": {}, "remote": {},
		"char_until": b.get("char_until", {}), "external_hooks": ext, "expired_hooks": [], "ineligible": {},
		"options": opts, "signals": {}}

func append_pick(b: Dictionary, s: Dictionary, pick: Dictionary, opts: Dictionary) -> void:
	var cid: String = str(pick.get("cid", ""))
	var card: Dictionary = pick.get("card", {})
	var card_id: String = str(card.get("id", ""))
	var track: String = str(pick.get("track", "ambient"))
	if track.is_empty():
		track = "ambient"
	var cd_v: Variant = pick.get("cooldown_mins", card.get("cooldown_mins", 0))
	var cooldown: int = int(cd_v) if (cd_v is int or cd_v is float) and is_finite(float(cd_v)) else 0
	var rec := {"total_mins": s.total, "hist_len": s.hist, "day": s.day, "card": card_id,
		"cid": cid, "track": track, "location": s.location, "idle_ticks": [],
		"card_until": int(s.total) + cooldown}
	var hook_id: String = str(pick.get("hook_id", ""))
	if not hook_id.is_empty():
		rec["hook_id"] = hook_id
	if not cid.is_empty():
		rec["char_until"] = int(s.total) + Rules.CHAR_COOLDOWN
		rec["budget"] = pick.get("budget", 4.0)
		rec["presence"] = PRES
		rec["pending"] = true
		var visitors: Dictionary = b.get("visitors", {})
		visitors[cid] = PRES
		b["visitors"] = visitors
	b.records.append(rec)
	var pair := {"total_mins": int(s.total), "hist_len": int(s.hist)}
	var triggers: Dictionary = b.get("card_triggers", {})
	var arr: Array = triggers.get(card_id, [])
	arr.append(pair)
	triggers[card_id] = arr
	b["card_triggers"] = triggers
	if not hook_id.is_empty():
		var consumed: Dictionary = b.get("consumed_hooks", {})
		consumed[hook_id] = pair
		b["consumed_hooks"] = consumed
	if track == "signature":
		b.erase("track_b_miss")
	Store._rebuild(b)
	Rules.rebuild_rhythm(b, opts)

func tick_idle(b: Dictionary, s: Dictionary, opts: Dictionary) -> void:
	var cap: int = int((Store.PACE.low as Dictionary).get("min_idle_turns", 8))
	var ci: Variant = opts.get("custom_idle_turns", 0)
	if (ci is int or ci is float) and int(ci) > cap:
		cap = int(ci)
	if cap <= 0:
		return
	var idle: int = Store.idle_count(b, s.day, s.total, str(opts.get("frequency", "medium")))
	if idle + 1 <= cap and b.records.is_empty():
		var opening: Dictionary = b.get_or_add("opening_ticks", {})
		var ticks: Array = opening.get_or_add(str(s.day), [])
		ticks.append({"total_mins": s.total, "hist_len": s.hist, "location": s.location})
		return
	var opening_day: bool = b.records.is_empty() or int(b.records.back().day) != s.day
	var ticks2: Array
	if opening_day:
		var days: Dictionary = b.get_or_add("opening_ticks", {})
		ticks2 = days.get_or_add(str(s.day), [])
	else:
		ticks2 = b.records.back().idle_ticks
	if idle + 1 > cap:
		while ticks2.size() >= cap:
			ticks2.pop_front()
	ticks2.append({"total_mins": s.total, "hist_len": s.hist, "location": s.location})

## 返回 {"triggered": bool, "track": String, "layer": String}。
func run_turn(profile: String, salt: int, day: int, mins: int, hist: int, location: String,
		b: Dictionary, ev: Dictionary, opts: Dictionary, ext: Array) -> Dictionary:
	var s := make_snap(profile, salt, day, mins, hist, location, b, opts, ext)
	var cap: int = int(opts.get("custom_daily_cap", 0))
	if cap > 0 and Store.day_total(b, day) >= cap:
		tick_idle(b, s, opts)
		return {"triggered": false, "track": "", "layer": "daily_limit"}
	var idle: int = Store.idle_count(b, day, s.total, str(opts.get("frequency", "medium")))
	var decision: Dictionary = Rules.plan_turn(s, b, ev, opts, idle)
	if decision.has("miss_streak"):
		b["track_b_miss"] = {"streak": int(decision.miss_streak), "stamp": {"total_mins": s.total, "hist_len": s.hist}}
	var layer: String = str(decision.get("layer", "ambient"))
	var pick := {}
	if layer == "reactive" or layer == "signature":
		pick = decision.get("pick", {})
	elif layer == "ambient":
		var blocked: String = Rules.pace_block_cfg(idle, Store.day_total(b, day), str(opts.get("frequency", "medium")), opts)
		if blocked.is_empty():
			var pool: Dictionary = Rules.build_pool(s, b, ev)
			var result: Dictionary = Rules.draw(pool, Rules.seed_for(s))
			if result.has("pick"):
				pick = result.pick
	if not pick.is_empty():
		var track: String = layer
		if layer == "ambient":
			track = "ambient"
		append_pick(b, s, pick, opts)
		return {"triggered": true, "track": str(pick.get("track", track)), "layer": layer}
	tick_idle(b, s, opts)
	return {"triggered": false, "track": "", "layer": layer}

func run_profile(profile: String, frequency: String, turns_per_day: int, rewind: bool) -> Dictionary:
	var opts := base_opts(frequency)
	var ev := events()
	var b := bucket()
	var st := Store.new()
	st.options = opts
	st.directory = "user://wave2ab_sim_%s_%d" % [profile, OS.get_process_id()]
	var day_counts := {}
	var track_counts := {"ambient": 0, "reactive": 0, "signature": 0}
	var logged: Array = []
	var first_hit: Dictionary = {}
	var total_triggers := 0
	var salt := 0
	var saved_snap: Dictionary = {}
	for day: int in range(1, DAYS + 1):
		var ext: Array = []
		var first_mins: int = 7 * 60 + 15
		var hook_total: int = day * 1440 + first_mins
		ext.append({"hook_id": "ext_%s_%d" % [profile, day], "char_id": PEOPLE_ORDER[day % PEOPLE_ORDER.size()],
			"type": "untracked_promise", "summary": "约定今日归还", "source_day": day,
			"expires_day": day, "source_total_mins": hook_total, "hist_len": 1})
		var pending: Array = []
		var saved: Dictionary = {}
		for turn: int in range(turns_per_day):
			var mins: int = first_mins + turn * 45
			var loc: String = LOCATIONS[(day + turn / 3) % LOCATIONS.size()] if profile != "camp" else LOCATIONS[0]
			var hist: int = turn + 1
			if rewind and turn % 4 == 0:
				saved = b.duplicate(true)
				saved_snap = {"total": day * 1440 + mins, "hist": turn, "location": loc}
			var result: Dictionary = run_turn(profile, salt, day, mins, hist, loc, b, ev, opts, ext)
			pending.append({"result": result, "turn": turn})
			if not rewind:
				_commit_pending(pending, day, day_counts, track_counts, first_hit)
				for entry: Dictionary in pending:
					if bool(entry.result.triggered):
						total_triggers += 1
						logged.append(true)
					else:
						logged.append(false)
				pending.clear()
			elif turn % 4 == 3:
				# 高频 SL：一半区块回档丢弃，另一半保留；回档即截断未来记录。
				if (day + turn) % 2 == 0 and not saved.is_empty():
					# 真实回档序列：按快照 (total, hist, location) 用 Store.trim 截断未来记录，
					# 再 Rules.rebuild_rhythm 重建节奏、清空会话级到场拒绝缓存，而非直接替换桶。
					st.trim(b, int(saved_snap.total), int(saved_snap.hist), str(saved_snap.location))
					Rules.rebuild_rhythm(b, opts)
					Rules.clear_arrival_reject_cache()
					for entry: Dictionary in pending:
						logged.append(false)
				else:
					_commit_pending(pending, day, day_counts, track_counts, first_hit)
					for entry: Dictionary in pending:
						if bool(entry.result.triggered):
							total_triggers += 1
							logged.append(true)
						else:
							logged.append(false)
				pending.clear()
				salt += 1
		if not pending.is_empty():
			_commit_pending(pending, day, day_counts, track_counts, first_hit)
			for entry: Dictionary in pending:
				if bool(entry.result.triggered):
					total_triggers += 1
					logged.append(true)
				else:
					logged.append(false)
			pending.clear()
	var max_daily := 0
	for d: Variant in day_counts:
		max_daily = maxi(max_daily, int(day_counts[d]))
	var max_empty := 0
	var empty_run := 0
	var max_hit := 0
	var hit_run := 0
	for hit: Variant in logged:
		if bool(hit):
			empty_run = 0
			hit_run += 1
			max_hit = maxi(max_hit, hit_run)
		else:
			empty_run += 1
			hit_run = 0
			max_empty = maxi(max_empty, empty_run)
	var avg: float = float(total_triggers) / float(DAYS)
	var share := {}
	for k: String in track_counts:
		share[k] = float(track_counts[k]) / maxf(float(total_triggers), 1.0)
	var max_first := 0
	var total_first := 0
	for d: Variant in first_hit:
		max_first = maxi(max_first, int(first_hit[d]))
		total_first += int(first_hit[d])
	return {"profile": profile, "frequency": frequency, "avg": avg, "total": total_triggers,
		"max_daily": max_daily, "max_empty": max_empty, "max_hit": max_hit,
		"first_hits": first_hit.size(), "max_first": max_first, "total_first": total_first,
		"track": track_counts, "share": share, "turns_per_day": turns_per_day}

func _commit_pending(pending: Array, day: int, day_counts: Dictionary, track_counts: Dictionary, first_hit: Dictionary) -> void:
	for entry: Dictionary in pending:
		var result: Dictionary = entry.result
		if bool(result.triggered):
			day_counts[day] = int(day_counts.get(day, 0)) + 1
			var track: String = str(result.track)
			if track_counts.has(track):
				track_counts[track] = int(track_counts[track]) + 1
			else:
				track_counts["ambient"] = int(track_counts["ambient"]) + 1
			if int(entry.turn) == 0 and track != "reactive":
				first_hit[day] = int(first_hit.get(day, 0)) + 1

func run_cap(frequency: String, cap: int, days: int) -> Dictionary:
	var opts := base_opts(frequency)
	opts.custom_daily_cap = cap
	var ev := events()
	var b := bucket()
	var max_daily := 0
	var total_days := 0
	var hit_days := 0
	for day: int in range(1, days + 1):
		var count := 0
		var ext: Array = [{"hook_id": "cap_%d" % day, "char_id": PEOPLE_ORDER[day % PEOPLE_ORDER.size()],
			"type": "untracked_promise", "summary": "约定今日归还", "source_day": day,
			"expires_day": day, "source_total_mins": day * 1440 + 435, "hist_len": 1}]
		for turn: int in 16:
			var mins: int = 7 * 60 + 15 + turn * 45
			var loc: String = LOCATIONS[(day + turn / 3) % LOCATIONS.size()]
			var result := run_turn("cap", turn, day, mins, turn + 1, loc, b, ev, opts, ext)
			if result.triggered:
				count += 1
				total_days += 1
		max_daily = maxi(max_daily, count)
		if count >= cap:
			hit_days += 1
	return {"max_daily": max_daily, "hit_days": hit_days, "total": total_days}

func dump_report(r: Dictionary) -> void:
	print("PROFILE %s | frequency=%s | turns/day=%d | 总触发=%d | 日均=%.2f | 单日最高=%d | 最长连空=%d | 最长连触=%d | 日初非催办天数=%d | 日初单日最高=%d | 日初非催办总数=%d | 轨道占比 ambient=%.1f%% reactive=%.1f%% signature=%.1f%%" % [
		r.profile, r.frequency, r.turns_per_day, r.total, r.avg, r.max_daily, r.max_empty, r.max_hit, r.first_hits, r.max_first, r.total_first,
		float(r.share.ambient) * 100.0, float(r.share.reactive) * 100.0, float(r.share.signature) * 100.0])

func run() -> void:
	print("=== v1.5 Wave2AB 300 游戏日三画像模拟 ===")
	print("PACE SSOT: %s" % JSON.stringify(Store.PACE))
	print("RHYTHM SSOT: %s" % JSON.stringify(Store.RHYTHM))
	var camp := run_profile("蹲点", "low", 14, false)
	var roam := run_profile("跑图", "medium", 16, false)
	var sl := run_profile("高频SL", "high", 16, true)
	dump_report(camp)
	dump_report(roam)
	dump_report(sl)
	check(camp.avg > 0.0 and camp.avg < 14.0, "蹲点 low 日均触发落在 (0,14)")
	check(roam.avg > 0.0 and roam.avg < 16.0, "跑图 medium 日均触发落在 (0,16)")
	check(sl.avg > 0.0 and sl.avg < 16.0, "高频SL high 日均触发落在 (0,16)")
	check(roam.avg >= camp.avg, "跑图 medium 日均触发不低于蹲点 low（%.2f >= %.2f）" % [roam.avg, camp.avg])
	var low_idle: int = int((Store.PACE.low as Dictionary).min_idle_turns)
	var mid_idle: int = int((Store.PACE.medium as Dictionary).min_idle_turns)
	var high_idle: int = int((Store.PACE.high as Dictionary).min_idle_turns)
	check(low_idle >= mid_idle and mid_idle >= high_idle, "五元组 min_idle_turns 保持 low >= medium >= high")
	check(float((Store.PACE.low as Dictionary).tau_mins) >= float((Store.PACE.medium as Dictionary).tau_mins)
		and float((Store.PACE.medium as Dictionary).tau_mins) >= float((Store.PACE.high as Dictionary).tau_mins), "五元组 tau_mins 保持 low >= medium >= high")
	check(camp.max_empty <= 14 * 3 and roam.max_empty <= 16 * 3 and sl.max_empty <= 16 * 3, "最长连空严格阈值：不超过 3 天回合量级（无跨日死锁刷屏）")
	check(camp.max_hit <= 3 and roam.max_hit <= 3 and sl.max_hit <= 3, "无连环刷屏（最长连触 <= 3）")
	# 检验非催办轨道日初零误爆（所有画像 turn==0 非催办总数为 0，防止跨夜睡眠误造保底连击）。
	check(int(camp.total_first) == 0 and int(roam.total_first) == 0 and int(sl.total_first) == 0,
		"跨夜后 turn==0 非催办触发总数为 0（camp=%d roam=%d sl=%d）" % [int(camp.total_first), int(roam.total_first), int(sl.total_first)])
	var cap2 := run_cap("high", 2, 30)
	print("CUSTOM CAP | frequency=high | custom_daily_cap=2 | 30日单日最高=%d | 触顶天数=%d | 总触发=%d" % [cap2.max_daily, cap2.hit_days, cap2.total])
	check(int(cap2.max_daily) <= 2, "custom_daily_cap=2 严格生效")
	check(int(cap2.hit_days) > 0, "custom_daily_cap=2 至少一天触顶")
	print("v1.5 Wave2AB sim_300d: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)