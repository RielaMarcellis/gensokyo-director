extends RefCounted
## 只向本 MOD 的目录写入。事件记录是冷却、日额度与近期名单的唯一来源。

const Content = preload("res://mods/gensokyo_director/director_content.gd")
const Rules = preload("res://mods/gensokyo_director/director_engine.gd")
const STATE: String = "gensokyo_director_state.json"
const CONFIG: String = "gensokyo_director_config.json"
const LOGFILE: String = "gensokyo_director_debug.log"
const LOG_LIMIT: int = 64 * 1024

var directory: String = "user://mods"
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
	return DirAccess.dir_exists_absolute(directory) or DirAccess.make_dir_recursive_absolute(directory) == OK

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

func content(name: String) -> Dictionary:
	var exists := FileAccess.file_exists(_file(name))
	var text := _read_text(name) if exists else ""
	if exists and _packs.has(name) and _packs[name].exists and _packs[name].text == text:
		return _packs[name].parsed
	var is_events := name == Content.EVENTS
	var doc: Variant = _decode(text) if exists else null
	var parsed := Content.events(doc) if is_events else Content.characters(doc)
	if parsed.is_empty():
		doc = Content.sample_events() if is_events else Content.sample_characters()
		parsed = Content.events(doc) if is_events else Content.characters(doc)
		log_line("%s_fallback %s" % ["events" if is_events else "characters", "invalid" if exists else "missing"])
		if not exists:
			text = JSON.stringify(doc, "\t", false)
			exists = _write(name, text)
			if not exists:
				log_line("sample_write_failed")
				text = ""
	_packs[name] = {"exists": exists, "text": text, "parsed": parsed}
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
		var value: Variant = raw.get(item.key, item.default)
		result[item.key] = value if typeof(value) == typeof(item.default) and (not item.has("values") or value in item["values"]) else item.default
	return result

func save_options() -> bool:
	var doc := _config_doc.duplicate(true)
	var raw: Dictionary = doc.get("options", doc)
	raw.merge(options, true)
	var text: String = JSON.stringify(doc, "\t")
	if not _write(CONFIG, text):
		log_line("config_write_failed")
		return false
	_config_doc = doc
	_config_text = text
	return true

static func _whole(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n >= 0 and n == floor(n)

static func _valid_slot(s: Variant) -> bool:
	if not s is Dictionary or not s.get("records") is Array or not s.get("visitors") is Dictionary:
		return false
	for r: Variant in s.records:
		if not r is Dictionary or not Content.identifier(r.get("card")) or not r.get("cid") is String:
			return false
		for k: String in ["total_mins", "hist_len", "day", "next_eligible_total_mins"]:
			if not _whole(r.get(k)):
				return false
		if floori(float(r.total_mins) / 1440.0) != int(r.day) or r.next_eligible_total_mins < r.total_mins:
			return false
		for k: String in ["card_until", "char_until"]:
			if r.has(k) and (not _whole(r[k]) or r[k] < r.total_mins):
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
	_rebuild(bucket)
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
			if not s.has("card_until") or not s.has("char_until"):
				dirty = true
			_rebuild(s)
		return not dirty or flush()
	log_line("state_rebuilt " + ("invalid" if exists else "missing"))
	return flush()

func flush() -> bool:
	dirty = not _write(STATE, JSON.stringify({"version": 1, "worlds": worlds}))
	if dirty:
		log_line("state_write_failed")
	return not dirty

func slot(key: String) -> Dictionary:
	if not worlds.has(key):
		worlds[key] = {"records": [], "visitors": {}}
		_rebuild(worlds[key])
		dirty = true
	return worlds[key]

static func _rebuild(s: Dictionary) -> void:
	var next: int = 0
	var recent: Array[String] = []
	var cards := {}
	var people := {}
	for r: Dictionary in s.records:
		next = maxi(next, int(r.next_eligible_total_mins))
		# 旧记录只有全局冷却；不追溯加锁。新卡的冷却固定在其触发时刻。
		cards[r.card] = maxi(cards.get(r.card, 0), int(r.get("card_until", r.total_mins)))
		if r.cid != "":
			people[r.cid] = maxi(people.get(r.cid, 0), int(r.get("char_until", r.total_mins)))
			recent.append(r.cid)
			if recent.size() > 10:
				recent.pop_front()
	s.next_eligible_total_mins = next
	s.recent_cast = recent
	s.card_until = cards
	s.char_until = people

func trim(s: Dictionary, total: int, hist: int) -> void:
	var past: Array = []
	for r: Dictionary in s.records:
		if r.total_mins <= total and r.hist_len <= hist:
			if r.has("left") and (r.left.total_mins > total or r.left.hist_len > hist):
				r.erase("left")
				dirty = true
			past.append(r)
	if past.size() != s.records.size():
		s.records = past
		_rebuild(s)
		log_line("trim_future")
		dirty = true

func close_visit(s: Dictionary, cid: String, stamp: Dictionary) -> void:
	for i: int in range(s.records.size() - 1, -1, -1):
		var r: Dictionary = s.records[i]
		if r.cid == cid and not r.has("left"):
			r.left = {"total_mins": stamp.total, "hist_len": stamp.hist}
			return

static func today(s: Dictionary, day: int) -> int:
	var count: int = 0
	for r: Dictionary in s.records:
		if int(r.day) == day:
			count += 1
	return count

func record(s: Dictionary, stamp: Dictionary, pick: Dictionary, cooldown: int, sources: Dictionary) -> bool:
	var cid: String = pick.cid
	s.records.append({"total_mins": stamp.total, "hist_len": stamp.hist, "day": stamp.day,
		"card": pick.card.id, "cid": cid, "next_eligible_total_mins": stamp.total + cooldown,
		"card_until": stamp.total + int(pick.card.cooldown_mins)})
	if not cid.is_empty():
		s.records.back()["presence"] = s.visitors[cid]
		s.records.back()["presence_sources"] = sources
		s.records.back()["budget"] = pick.budget
		s.records.back()["char_until"] = stamp.total + Rules.CHAR_COOLDOWN
	_rebuild(s)
	if flush():
		return true
	s.records.pop_back()
	_rebuild(s)
	return false

func log_turn(outcome: String, pool: Dictionary) -> void:
	if pool.is_empty():
		log_line(outcome + " pool=not_evaluated stranger_scale=- idle_weight=- top3=[]")
		return
	var ranked: Array = pool.rows.duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.weight > b.weight)
	var top: Array[String] = []
	for r: Dictionary in ranked.slice(0, 3):
		top.append("%s/%s:w=%.3f,F=%.3f,hook=%d,recovery=%.3f,k=%d,decay=%.3f" % [r.card.id, r.cid, r.weight, r.f, r.hooks, r.recovery, r.k, r.decay])
	var arrival: String = pool.get("arrival", "")
	log_line("%s pool=%.3f stranger_scale=%.6f idle_weight=%.3f idle_only=%s top3=[%s] excluded=%s" % [outcome, pool.total, pool.scale, pool.idle, pool.idle_only, ";".join(top), JSON.stringify(pool.skipped)] + (" " + arrival if not arrival.is_empty() else ""))
