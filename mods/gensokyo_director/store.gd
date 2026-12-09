extends RefCounted
## 只向本 MOD 的目录写入。事件记录是冷却、日额度与近期名单的唯一来源。

const Cards = preload("res://mods/gensokyo_director/notes.gd")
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
	# 调用点只传固定原因码、内置卡 ID 或数量，不拼接正文、路径或角色档案。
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

func read_options(schema: Array[Dictionary], create: bool) -> Dictionary:
	var exists: bool = FileAccess.file_exists(_file(CONFIG))
	var text: String = _read_text(CONFIG) if exists else ""
	if not options.is_empty() and text == _config_text:
		return options
	var doc: Variant = _decode(text) if exists else {}
	var valid: bool = doc is Dictionary and doc.get("options", {}) is Dictionary
	_config_doc = doc if valid else {}
	var raw: Dictionary = _config_doc.get("options", _config_doc)
	options = {}
	for item: Dictionary in schema:
		var value: Variant = raw.get(item.key, item.default)
		options[item.key] = value if typeof(value) == typeof(item.default) and (not item.has("values") or value in item["values"]) else item.default
	_config_text = text
	if create and (not exists or not valid):
		if exists:
			log_line("config_rebuilt")
		_config_doc = {"options": {}}
		save_options()
	return options

func save_options() -> bool:
	var raw: Dictionary = _config_doc.get("options", _config_doc)
	raw.merge(options, true)
	var text: String = JSON.stringify(_config_doc, "\t")
	if not _write(CONFIG, text):
		log_line("config_write_failed")
		return false
	_config_text = text
	return true

static func _whole(n: Variant) -> bool:
	return (n is int or n is float) and is_finite(float(n)) and n >= 0 and n == floor(n)

static func _valid_slot(s: Variant) -> bool:
	if not s is Dictionary or not s.get("records") is Array or not s.get("visitors") is Dictionary:
		return false
	for r: Variant in s.records:
		if not r is Dictionary or not r.get("card") is String or not r.get("cid") is String:
			return false
		for k: String in ["total_mins", "hist_len", "day", "next_eligible_total_mins"]:
			if not _whole(r.get(k)):
				return false
		if floori(float(r.total_mins) / 1440.0) != int(r.day) or r.next_eligible_total_mins < r.total_mins:
			return false
		if r.card == Cards.VISIT:
			if r.cid != Cards.CID or not r.get("presence") is String or r.presence.length() != 32:
				return false
		elif r.card != Cards.SOUND or r.cid != "" or r.has("presence") or r.has("left"):
			return false
		if r.has("left") and (not r.left is Dictionary or not _whole(r.left.get("total_mins")) or not _whole(r.left.get("hist_len"))):
			return false
	for cid: Variant in s.visitors:
		# Phase 1 只可能拥有一张固定来访卡；拒绝把外来键当成清理授权。
		if cid != Cards.CID or not s.visitors[cid] is String or s.visitors[cid].length() != 32:
			return false
	return true

func load_state() -> bool:
	if loaded:
		return not dirty or flush()
	worlds = {}
	var exists: bool = FileAccess.file_exists(_file(STATE))
	var data: Variant = _decode(_read_text(STATE)) if exists else null
	var valid: bool = data is Dictionary and data.get("version") == 1 and data.get("worlds") is Dictionary
	if valid:
		for key: Variant in data.worlds:
			if not key is String or key.length() != 32 or not _valid_slot(data.worlds[key]):
				valid = false
				break
	loaded = true
	if valid:
		worlds = data.worlds
		for s: Dictionary in worlds.values():
			_rebuild(s)
		return true
	log_line("state_rebuilt " + ("invalid" if exists else "missing"))
	return flush()

func flush() -> bool:
	dirty = not _write(STATE, JSON.stringify({"version": 1, "worlds": worlds}))
	if dirty:
		log_line("state_write_failed")
	return not dirty

func slot(key: String) -> Dictionary:
	if not worlds.has(key):
		worlds[key] = {"records": [], "visitors": {}, "recent_cast": [], "next_eligible_total_mins": 0}
		dirty = true
	return worlds[key]

static func _rebuild(s: Dictionary) -> void:
	var next: int = 0
	var recent: Array[String] = []
	for r: Dictionary in s.records:
		next = maxi(next, int(r.next_eligible_total_mins))
		if r.cid != "":
			recent.append(r.cid)
			if recent.size() > 10:
				recent.pop_front()
	s.next_eligible_total_mins = next
	s.recent_cast = recent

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

func record(s: Dictionary, stamp: Dictionary, card: String, cid: String, cooldown: int) -> bool:
	s.records.append({"total_mins": stamp.total, "hist_len": stamp.hist, "day": stamp.day,
		"card": card, "cid": cid, "next_eligible_total_mins": stamp.total + cooldown})
	if not cid.is_empty():
		s.records.back()["presence"] = s.visitors[cid]
	_rebuild(s)
	if flush():
		return true
	s.records.pop_back()
	_rebuild(s)
	return false
