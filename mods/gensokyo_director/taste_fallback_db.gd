extends RefCounted
## v1.2 M3 内置口味补充库：静态只读表已外置到 defaults/taste_fallback_db.json（v1.5 Wave 0 迁移）。
## 数据来源：夜雀食堂官方稀客 44 人 + 研究阶段补写 23 人（source = custom_supplement，属设定推测）。
## 加载契约：res:// 资源路径 + 单次惰性缓存；缺失/损坏只告警并安全降级为空表，绝不崩溃。
## 改数据请只改 JSON，本文件不再内嵌字面量。

const PATH := "res://mods/gensokyo_director/defaults/taste_fallback_db.json"

static var DB: Dictionary = _load_db()


static func _empty_db() -> Dictionary:
	return { "schema_version": "", "archetype_defaults": {}, "id_alias_map": {}, "profiles": {} }


static func _load_db() -> Dictionary:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		push_warning("taste_fallback_db.json 缺失，内置口味库退回空表")
		return _empty_db()
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		var pd: Dictionary = parsed
		# 顶层 schema 校验：缺键或容器类型不符时安全降级，避免 taste_bridge.gd 点号取值抛无效键访问异常。
		if not pd.get("schema_version") is String:
			push_warning("taste_fallback_db.json 顶层 schema_version 缺失或非字符串，内置口味库退回空表")
			return _empty_db()
		if not pd.get("archetype_defaults") is Dictionary:
			push_warning("taste_fallback_db.json 顶层 archetype_defaults 缺失或非字典，内置口味库退回空表")
			return _empty_db()
		if not pd.get("id_alias_map") is Dictionary:
			push_warning("taste_fallback_db.json 顶层 id_alias_map 缺失或非字典，内置口味库退回空表")
			return _empty_db()
		if not pd.get("profiles") is Dictionary:
			push_warning("taste_fallback_db.json 顶层 profiles 缺失或非字典，内置口味库退回空表")
			return _empty_db()
		return pd
	push_warning("taste_fallback_db.json 不可解析，内置口味库退回空表")
	return _empty_db()
