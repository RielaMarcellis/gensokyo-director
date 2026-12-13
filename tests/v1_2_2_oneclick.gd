extends SceneTree
## gensokyo-director v1.2.2 单包自释放与边界保护 · 无头单测（Godot 4.7.2）

const Store = preload("res://mods/gensokyo_director/store.gd")
const Content = preload("res://mods/gensokyo_director/director_content.gd")

const PUBLIC_CHARS := "res://research/gensokyo_director_characters_v1.1_public.json"
const PUBLIC_EVENTS := "res://research/gensokyo_director_events_v1.1_public.json"

class ErrorCounter extends Logger:
	var errors := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != Logger.ERROR_TYPE_WARNING:
			errors += 1

var diagnostics := ErrorCounter.new()
var failures := 0
var checks := 0
var root_dir := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func _write_text(path: String, text: String) -> bool:
	var parent := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent):
		DirAccess.make_dir_recursive_absolute(parent)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true

func _prepare_defaults(name: String) -> String:
	var defaults_path := root_dir.path_join(name + "_defaults")
	var chars_text := FileAccess.get_file_as_string(PUBLIC_CHARS)
	var events_text := FileAccess.get_file_as_string(PUBLIC_EVENTS)
	check(not chars_text.is_empty() and not events_text.is_empty(), name + " 读取公开双表夹具")
	_write_text(defaults_path.path_join(Content.CHARACTERS), chars_text)
	_write_text(defaults_path.path_join(Content.EVENTS), events_text)
	return defaults_path

func test_a_first_run_seed() -> void:
	var defaults_path := _prepare_defaults("test_a")
	var fresh_mods := root_dir.path_join("test_a_nested/nonexistent/mods")
	check(not DirAccess.dir_exists_absolute(fresh_mods), "[Test A] 初始目标目录不存在")
	var st := Store.new()
	st.directory = fresh_mods
	st.defaults_dir = defaults_path
	var chars := st.content(Content.CHARACTERS)
	var events := st.content(Content.EVENTS)
	check(DirAccess.dir_exists_absolute(fresh_mods), "[Test A] 自动创建嵌套目标目录")
	check(FileAccess.file_exists(fresh_mods.path_join(Content.CHARACTERS)), "[Test A] 自动释放角色表到目标目录")
	check(FileAccess.file_exists(fresh_mods.path_join(Content.EVENTS)), "[Test A] 自动释放事件表到目标目录")
	check(chars.get("characters", {}).size() == 37, "[Test A] 成功加载 37 名公开角色")
	check(events.get("cards", []).size() == 22, "[Test A] 成功加载 22 张公开事件卡")
	var log_text := FileAccess.get_file_as_string(fresh_mods.path_join(Store.LOGFILE))
	check(("seed_default_pack file=" + Content.CHARACTERS) in log_text, "[Test A] 记录角色表释放日志")
	check(("seed_default_pack file=" + Content.EVENTS) in log_text, "[Test A] 记录事件表释放日志")
	check(not ("_fallback " in log_text), "[Test A] 未触发 sample 保底回退")

func test_b_never_overwrite_custom() -> void:
	var defaults_path := _prepare_defaults("test_b")
	var custom_mods := root_dir.path_join("test_b_custom")
	var custom_chars := "{\n\t\"trait_multipliers\": {\"测试标签\": 1.2},\n\t\"characters\": {\"char_reimu_th06\": {\"tags\": [\"测试标签\"]}}\n}\n"
	var custom_events := "{\n\t\"defaults\": {\"stranger_cap\": 0.30, \"w_floor\": 40.0, \"idle_share\": 0.67, \"familiarity_half\": 5.0, \"familiarity_floor\": 0.30, \"type\": \"visitor_arrival\", \"enabled\": true, \"base_weight\": 24.0, \"salience\": 10, \"cooldown_mins\": 90, \"base_turns\": 5.0, \"when\": {}, \"weight_modifiers\": [], \"appointment\": false},\n\t\"cards\": [{\"id\": \"custom_marker_card\", \"title\": \"玩家自定义标记卡\", \"director_note\": \"{char_name}按玩家自定义配置来访。\"}]\n}\n"
	check(_write_text(custom_mods.path_join(Content.CHARACTERS), custom_chars), "[Test B] 写入自定义角色表")
	check(_write_text(custom_mods.path_join(Content.EVENTS), custom_events), "[Test B] 写入自定义事件表")
	var st := Store.new()
	st.directory = custom_mods
	st.defaults_dir = defaults_path
	var chars := st.content(Content.CHARACTERS)
	var events := st.content(Content.EVENTS)
	check(FileAccess.get_file_as_string(custom_mods.path_join(Content.CHARACTERS)) == custom_chars, "[Test B] 玩家角色表逐字节保留")
	check(FileAccess.get_file_as_string(custom_mods.path_join(Content.EVENTS)) == custom_events, "[Test B] 玩家事件表逐字节保留")
	check(chars.get("characters", {}).keys() == ["char_reimu_th06"], "[Test B] 内存加载玩家自定义角色")
	check(events.get("cards", []).size() == 1 and events.cards[0].id == "custom_marker_card", "[Test B] 内存加载玩家自定义卡")
	var log_text := FileAccess.get_file_as_string(custom_mods.path_join(Store.LOGFILE))
	check(not ("seed_default_pack" in log_text), "[Test B] 未触发任何默认包释放")

func test_c_lite_without_defaults() -> void:
	var lite_mods := root_dir.path_join("test_c_lite")
	var missing_defaults := root_dir.path_join("test_c_no_defaults")
	var st := Store.new()
	st.directory = lite_mods
	st.defaults_dir = missing_defaults
	var chars := st.content(Content.CHARACTERS)
	var events := st.content(Content.EVENTS)
	check(chars.get("characters", {}).size() == 3, "[Test C] 纯净版加载 3 条内置例外角色")
	check(events.get("cards", []).size() == 4, "[Test C] 纯净版加载 4 张保底日常卡")
	var written_events: Variant = JSON.parse_string(FileAccess.get_file_as_string(lite_mods.path_join(Content.EVENTS)))
	check(written_events is Dictionary and written_events.get("cards", []).size() == 4, "[Test C] 纯净版只落盘 4 张保底卡")
	var log_text := FileAccess.get_file_as_string(lite_mods.path_join(Store.LOGFILE))
	check(not ("seed_default_pack" in log_text) and "events_fallback missing" in log_text, "[Test C] 安静跳过默认包释放")

func test_d_readonly_fallback() -> void:
	var defaults_path := _prepare_defaults("test_d")
	# 用同名普通文件占住目录路径，使 _open_dir() / _write() 确定性失败。
	var blocking_file := root_dir.path_join("test_d_readonly_blocker")
	check(_write_text(blocking_file, "readonly-blocker"), "[Test D] 创建写盘阻塞文件")
	var st := Store.new()
	st.directory = blocking_file
	st.defaults_dir = defaults_path
	var chars := st.content(Content.CHARACTERS)
	var events := st.content(Content.EVENTS)
	check(chars.get("characters", {}).size() == 37, "[Test D] 写盘失败时从内置模板只读加载 37 角色")
	check(events.get("cards", []).size() == 22, "[Test D] 写盘失败时从内置模板只读加载 22 事件卡")
	var events_cached := st.content(Content.EVENTS)
	check(events_cached.get("cards", []).size() == 22, "[Test D] 只读兜底二次读取命中缓存")

func run() -> void:
	OS.add_logger(diagnostics)
	root_dir = ProjectSettings.globalize_path("res://build/v1_2_2_oneclick-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	test_a_first_run_seed()
	test_b_never_overwrite_custom()
	test_c_lite_without_defaults()
	test_d_readonly_fallback()
	check(diagnostics.errors == 0, "测试期间无引擎或脚本错误")
	OS.remove_logger(diagnostics)
	print("v1.2.2 OneClick: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
