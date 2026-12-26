extends RefCounted

## L0 user:// 文件读写、原子替换与日志滚动纯 IO（行为与 v1.5.1 完全一致）。
## 零 preload、零向上依赖：目录、日志文件名与日志上限全部经构造参数显式注入。
var directory: String = "user://mods"
var logfile: String = ""
var log_limit: int = 65_536


func _init(dir: String = "user://mods", log_name: String = "", limit: int = 65_536) -> void:
	directory = dir
	logfile = log_name
	log_limit = limit


func file_path(name: String) -> String:
	return directory.path_join(name)


func _open_dir() -> bool:
	var target: String = ProjectSettings.globalize_path(directory) if (directory.begins_with("user://") or directory.begins_with("res://")) else directory
	return DirAccess.dir_exists_absolute(target) or DirAccess.make_dir_recursive_absolute(target) == OK


func write(name: String, text: String) -> bool:
	if not _open_dir():
		return false
	var path: String = file_path(name)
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
	var path: String = file_path(logfile)
	var exists: bool = FileAccess.file_exists(path)
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	var line: String = "%s %s" % [Time.get_datetime_string_from_system(), code]
	if f.get_position() + line.to_utf8_buffer().size() + 1 > log_limit:
		f.close()
		if DirAccess.rename_absolute(path, path + ".1") != OK:
			return
		f = FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			return
	f.store_line(line)
	f.close()


## 原子重命名（同目录）：用于旧整表影子文件一次性备份。
func rename(old_name: String, new_name: String) -> bool:
	if not _open_dir():
		return false
	return DirAccess.rename_absolute(file_path(old_name), file_path(new_name)) == OK


func exists(name: String) -> bool:
	return FileAccess.file_exists(file_path(name))


func decode(text: String) -> Variant:
	var parser: JSON = JSON.new()
	return parser.data if parser.parse(text) == OK else null


func read_text(name: String) -> String:
	var f: FileAccess = FileAccess.open(file_path(name), FileAccess.READ)
	return f.get_as_text() if f != null else ""


func pack_texts(path: String) -> Dictionary:
	var texts := {}
	var dir := DirAccess.open(path)
	if dir != null:
		for file: String in dir.get_files():
			if file.ends_with(".json"):
				var f := FileAccess.open(path.path_join(file), FileAccess.READ)
				texts[file] = f.get_as_text() if f != null else null
	return texts
