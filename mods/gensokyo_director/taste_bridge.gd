extends RefCounted
## v1.2 Phase 1B · M3「幻想美食纪行」只读口味桥接。路径与字段以 research/v1_2_interface_probe.md §D 为准：
##   - 运行态唯一可用路径 res://mods/data/card_tastes.json，FileAccess.READ 只读；绝不写回外部 MOD 文件。
##   - chars 的键是中文显示名，不是 char_id：先查内置别名表，再查 CardDB 显示名。
##   - 只读 likes / dislikes / drinks 三列；dislikes_drink（74 条全空的旧缺陷列）与 likes_food 等旧兼容列一律不读。
## 四段：Probe → Parse & Validate（逐条宽容，坏一条只跳一条）→ Map & Merge（原型 ← 内置库 ← 外部有效项）→ 只读查询。

const World = preload("res://mods/gensokyo_director/world.gd")
const Fallback = preload("res://mods/gensokyo_director/taste_fallback_db.gd")
const EXTERNAL := "res://mods/data/card_tastes.json"
const MODE_CONNECTED := "connected"
const MODE_FALLBACK := "fallback_only"
const FIELDS := { "likes": "likes_food", "dislikes": "dislikes_food", "drinks": "likes_drinks" }  # 外部列 → 内置库列
const EVENING := ["evening", "night"]
## 夜雀食堂的玩法元标签，不是口味，挑开场引子时跳过（档案里照常保留）。
const META_TAGS := ["流行喜爱", "流行厌恶"]
## v1.2 UX（P2）：开场饮食引子只用「自然口味短语」白名单。键 = 夜雀食堂标签，值 = 注入给 AI 的大白话。
## 不在表里的标签（价格 / 份量 / 招牌 / 适合拍照 / 力量涌现 / 猎奇 / 毒 / 直饮 / 古典 等玩法或机制标签、外部库自造词）一律不拿来做引子。
## 两张表须保持 JSON 兼容（card_tester.py 会比对）。
const NATURAL_FOOD := {
	"甜": "甜口的点心",
	"家常": "家常小菜",
	"和风": "和风吃食",
	"小巧": "小巧的茶点",
	"肉": "肉菜",
	"清淡": "清淡的吃食",
	"高级": "精致的料理",
	"下酒": "下酒小菜",
	"西式": "西式点心",
	"凉爽": "清凉的吃食",
	"重油": "油香浓的吃食",
	"山珍": "山珍野味",
	"烧烤": "烤串烧物",
	"素": "素食",
	"水产": "河鲜",
	"果味": "带果香的点心",
	"特产": "当地特产",
	"咸": "咸口的吃食",
	"辣": "辣口的吃食",
	"中华": "中华料理",
	"鲜": "鲜味足的吃食",
	"汤羹": "热汤",
	"灼热": "热乎乎的吃食",
	"菌类": "山里的菌菇",
	"酸": "酸口的吃食",
}
const NATURAL_DRINK := {
	"无酒精": "不带酒的清饮",
	"低酒精": "淡酒",
	"中酒精": "不烈不淡的酒",
	"高酒精": "烈酒",
	"可加冰": "冰镇的饮子",
	"可加热": "温热的饮子",
	"烧酒": "烧酒",
	"清酒": "清酒",
	"鸡尾酒": "调酒",
	"西洋酒": "洋酒",
	"利口酒": "甜口的利口酒",
	"啤酒": "啤酒",
	"水果": "带果味的饮子",
	"甘": "甘甜口的饮子",
	"辛": "口感偏辛的饮子",
	"苦": "微苦的饮子",
	"气泡": "带气泡的饮子",
	"提神": "提神的饮子",
}

var mode: String = MODE_FALLBACK
var external_mapped: int = 0
var external_skipped: int = 0
## v1.2 UX：skipped 拆分。not_in_roster = 名字经别名表映射到了 ID，但本局 CardDB 没有此人；
## unmatched = 名字在别名表与显示名里都找不到（排查别名漏配看这个）；invalid = 找到了人但条目坏 / 三列全空。
var external_skipped_not_in_roster: int = 0
var external_skipped_unmatched: int = 0
var external_skipped_invalid: int = 0
var _profiles: Dictionary = {}  # cid -> {"likes", "dislikes", "drinks", "source"}
var _tags: Dictionary = {}      # cid -> Array，原型兜底用
var _loaded: bool = false


static func _strings(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for x: Variant in (v as Array):
			if x is String:
				var xs: String = (x as String).strip_edges()
				if not xs.is_empty() and xs not in out:
					out.append(xs)
	return out


static func _archetype(tags: Array) -> Dictionary:
	var table: Dictionary = Fallback.DB.archetype_defaults
	for t: Variant in tags:
		if t is String and table.has(t):
			return table[t]
	return table.get("default", {})


static func _from_layer(layer: Dictionary, source: String) -> Dictionary:
	var out := { "source": source }
	for field: String in FIELDS:
		out[field] = _strings(layer.get(FIELDS[field]))
	return out


## 只在载入时调用一次（或玩家换装 MOD 后由调用方再调）；logger 只收原因码与计数，不收正文。
## characters：CardDB.characters；rules：Store.content(CHARACTERS) 的结果，用来取标签做原型兜底。
func refresh(characters: Dictionary, rules: Dictionary, logger: Callable = Callable()) -> void:
	_profiles = {}
	_tags = {}
	var overrides: Dictionary = rules.get("characters", {}) if rules.get("characters") is Dictionary else {}
	for cid: Variant in characters:
		if not cid is String or not characters[cid] is Dictionary:
			continue
		var ex: Variant = overrides.get(cid)
		var exd: Dictionary = ex if ex is Dictionary else {}
		var tags: Variant = exd.get("tags") if exd.get("tags") is Array else (characters[cid] as Dictionary).get("tags", [])
		_tags[cid] = (tags as Array).duplicate() if tags is Array else []
	# 第 1、2 层：原型 ← 内置库（内置库列为空的字段保留原型值）。
	for cid: Variant in Fallback.DB.profiles:
		var merged := _from_layer(_archetype(_tags.get(cid, [])), "archetype")
		var own := _from_layer(Fallback.DB.profiles[cid], "fallback")
		for field: String in FIELDS:
			if not (own[field] as Array).is_empty():
				merged[field] = own[field]
		merged.source = "fallback"
		_profiles[cid] = merged
	# 第 3 层：外部 card_tastes.json 的有效项。
	mode = MODE_FALLBACK
	external_mapped = 0
	external_skipped = 0
	external_skipped_not_in_roster = 0
	external_skipped_unmatched = 0
	external_skipped_invalid = 0
	_last_skipped_samples = []
	var doc: Variant = null
	if FileAccess.file_exists(EXTERNAL):
		var f := FileAccess.open(EXTERNAL, FileAccess.READ)
		if f != null:
			var json := JSON.new()
			if json.parse(f.get_as_text()) == OK:
				doc = json.data
			f.close()
	var chars: Variant = (doc as Dictionary).get("chars") if doc is Dictionary else null
	if chars is Dictionary:
		var names := {}
		for cid: Variant in characters:
			if cid is String and characters[cid] is Dictionary:
				names[World.display_name(characters[cid], cid)] = cid
		var aliases: Dictionary = Fallback.DB.id_alias_map
		var skipped_samples: Array[String] = []
		for key: Variant in chars:
			var entry: Variant = chars[key]
			var cid: String = ""
			if key is String:
				cid = str(aliases.get(key, names.get(key, "")))
			if cid.is_empty():
				external_skipped += 1
				external_skipped_unmatched += 1
				_append_skip_sample(skipped_samples, "unmatched", str(key))
				continue
			if not characters.has(cid):
				external_skipped += 1
				external_skipped_not_in_roster += 1
				_append_skip_sample(skipped_samples, "not_in_roster", cid)
				continue
			if not entry is Dictionary:
				external_skipped += 1
				external_skipped_invalid += 1
				_append_skip_sample(skipped_samples, "invalid", cid)
				continue
			var base: Dictionary = _profiles.get(cid, _from_layer(_archetype(_tags.get(cid, [])), "archetype"))
			var used := false
			for field: String in FIELDS:
				var v := _strings((entry as Dictionary).get(field))
				if not v.is_empty():
					base[field] = v
					used = true
			if used:
				base.source = "external"
				_profiles[cid] = base
				external_mapped += 1
			else:
				external_skipped += 1
				external_skipped_invalid += 1
				_append_skip_sample(skipped_samples, "invalid", cid)
		if external_mapped > 0:
			mode = MODE_CONNECTED
		_last_skipped_samples = skipped_samples
	_loaded = true
	if logger.is_valid():
		var sample_suffix := "" if _last_skipped_samples.is_empty() else " skipped_samples=[%s]" % ",".join(_last_skipped_samples)
		logger.call("taste_bridge mode=%s mapped=%d skipped=%d skipped_not_in_roster=%d skipped_unmatched=%d skipped_invalid=%d fallback=%d%s" % [mode, external_mapped, external_skipped, external_skipped_not_in_roster, external_skipped_unmatched, external_skipped_invalid, (Fallback.DB.profiles as Dictionary).size(), sample_suffix])


var _last_skipped_samples: Array[String] = []


static func _append_skip_sample(samples: Array[String], reason: String, raw_key: String) -> void:
	if samples.size() >= 5:
		return
	var cleaned := raw_key.strip_edges().replace(" ", "_").replace(",", "_").replace("[", "_").replace("]", "_").replace("\n", "_")
	if cleaned.length() > 24:
		cleaned = cleaned.substr(0, 24)
	if cleaned.is_empty():
		cleaned = "-"
	samples.append("%s:%s" % [reason, cleaned])


func is_ready() -> bool:
	return _loaded


## 健康度：connected（外部库已连上且至少映射 1 人）/ fallback_only（只用内置库与原型）。
func health() -> String:
	return mode


## 只读副本；没有任何档案的角色按其标签给原型兜底。
func get_taste_profile(cid: String) -> Dictionary:
	if _profiles.has(cid):
		return (_profiles[cid] as Dictionary).duplicate(true)
	return _from_layer(_archetype(_tags.get(cid, [])), "archetype")


## 傍晚 / 夜里优先挑酒水，其余时段挑吃食；同一天同一人结果稳定，不读任何正文。
## 返回 {"kind": "drink" | "food", "tag": 原标签, "phrase": 自然短语}；两列都没有可用的自然口味时返回 {}。
static func natural_phrase(tag: String, drink: bool) -> String:
	var table: Dictionary = NATURAL_DRINK if drink else NATURAL_FOOD
	return str(table.get(tag, ""))


func pick_social_treat(cid: String, time_slot: String, season: String) -> Dictionary:
	var p := get_taste_profile(cid)
	var order: Array = ["drinks", "likes"] if time_slot in EVENING else ["likes", "drinks"]
	for field: String in order:
		var drink: bool = field == "drinks"
		var tags: Array = (p.get(
			field,
			[],
		) as Array).filter(func(t: String) -> bool: return t not in META_TAGS and not natural_phrase(t, drink).is_empty())
		if not tags.is_empty():
			var tag: String = tags[posmod(("%s|%s|%s" % [cid, time_slot, season]).hash(), tags.size())]
			return { "kind": "drink" if drink else "food", "tag": tag, "phrase": natural_phrase(tag, drink) }
	return {}


## 两人共同喜欢的口味与酒水标签（按 a 的顺序，跳过元标签）。
func find_shared_tastes(cid_a: String, cid_b: String) -> Array[String]:
	var a := get_taste_profile(cid_a)
	var b := get_taste_profile(cid_b)
	var out: Array[String] = []
	for field: String in ["likes", "drinks"]:
		for tag: String in a.get(field, []):
			if tag in b.get(field, []) and tag not in out and tag not in META_TAGS:
				out.append(tag)
	return out
