extends RefCounted

## 幻想乡动势（gensokyo-director）Phase 3 右侧栏极简前端 UI 模块
## 严格遵循 BACKEND_CONTRACT.md (v1.0) 与社区 00/02/04 UI 精修规范：
## - 根容器使用 Panel + clip_contents = true（禁用 PanelContainer 防止撑爆 RightPanel）
## - 全程纯程序化 StyleBoxFlat，零外部贴图 / 零 .tscn / 零 .remap
## - 支持暗色和风默认色板与绘卷宣纸浅色皮肤自动适配（明度差 >= 0.45）
## - 全量显式静态类型 + 纯 Tab 缩进，适配 Godot 4.7.2

const CARD_NODE_NAME: String = "GensokyoDirectorCard"
const FEEDBACK_DURATION_MS: int = 3600

const FREQ_ORDER: Array[String] = ["low", "medium", "high"]
const FREQ_LABELS: Dictionary = {
	"low": "低",
	"medium": "中",
	"high": "高",
}
const FREQ_TOOLTIPS: Dictionary = {
	"low": "低频：退场后基础空闲 8 回合 · 张力衰减慢（默认无每日硬上限）",
	"medium": "中频（默认）：退场后基础空闲 5 回合 · 张力衰减适中（默认无每日硬上限）",
	"high": "高频：退场后基础空闲 3 回合 · 张力衰减轻快（默认无每日硬上限）",
}

var _director: Node = null
var _mounted_rp: VBoxContainer = null

# UI 节点引用
var _root_panel: Panel = null
var _accent_bar: ColorRect = null
var _root_margin: MarginContainer = null
var _root_vbox: VBoxContainer = null
var _header_btn: Button = null
var _status_dot: Panel = null
var _title_lbl: Label = null
var _header_badge_lbl: Label = null
var _chevron_lbl: Label = null
var _divider: ColorRect = null
var _body_vbox: VBoxContainer = null
var _toggle_label: Label = null
var _master_btn: Button = null
var _freq_title_lbl: Label = null
var _freq_wrap: PanelContainer = null
var _freq_btns: Dictionary = {}
var _status_panel: PanelContainer = null
var _count_key_lbl: Label = null
var _count_val_lbl: Label = null
var _next_key_lbl: Label = null
var _next_val_lbl: Label = null
var _visitor_panel: PanelContainer = null
var _visitor_lbl: Label = null
var _clear_btn: Button = null
var _feedback_panel: PanelContainer = null
var _feedback_lbl: Label = null

# 状态与防闪烁 Diff 缓存
var _expanded: bool = true
var _hidden_by_framework: bool = false
var _f12_enabled: bool = true
var _last_snapshot: Dictionary = {}
var _last_sig: String = ""
var _last_palette_sig: String = ""
var _last_accent_kind: String = ""
var _last_width: float = -1.0
var _feedback_text: String = ""
var _feedback_is_err: bool = false
var _feedback_expire_ms: int = 0
var _pal: Dictionary = {}
var _label_colors: Dictionary[Label, Color] = {}


func attach(director: Node) -> void:
	_director = director


func sync_ui(scene: Node, snapshot: Dictionary) -> void:
	_last_snapshot = snapshot.duplicate(true)
	_hidden_by_framework = bool(snapshot.get("hidden_by_framework", false))
	_f12_enabled = bool(snapshot.get("f12_enabled", true))

	var rp: VBoxContainer = _find_right_panel(scene)
	if rp == null:
		return

	if not _ensure_mounted(rp):
		return

	var pal_sig: String = _detect_palette_signature()
	if pal_sig != _last_palette_sig:
		_last_palette_sig = pal_sig
		_pal = _resolve_palette()
		_apply_static_theme()
		_last_sig = ""
		_last_accent_kind = ""

	_expire_feedback_if_needed()
	_apply_visibility()
	# 绘卷会直接重涂侧栏标签；同快照也只补回改过的字色，不重建样式。
	for label: Label in _label_colors:
		if is_instance_valid(label) and label.get_theme_color("font_color") != _label_colors[label]:
			label.add_theme_color_override("font_color", _label_colors[label])

	var sig: String = _build_render_signature(snapshot)
	if sig == _last_sig:
		_sync_height_if_drifted()
		return
	_last_sig = sig
	_render_snapshot(snapshot)


func set_visible_override(hidden_by_framework: bool, f12_enabled: bool) -> void:
	_hidden_by_framework = hidden_by_framework
	_f12_enabled = f12_enabled
	_apply_visibility()


func cleanup() -> void:
	if is_instance_valid(_root_panel):
		if _root_panel.get_parent() != null:
			_root_panel.get_parent().remove_child(_root_panel)
		_root_panel.queue_free()
	_clear_node_refs()
	_mounted_rp = null
	_director = null
	_last_sig = ""
	_last_palette_sig = ""
	_last_accent_kind = ""
	_last_width = -1.0
	_feedback_text = ""
	_feedback_expire_ms = 0


# ==============================================================================
# 挂载与节点构建
# ==============================================================================

func _find_right_panel(scene: Node) -> VBoxContainer:
	if not is_instance_valid(scene):
		return null
	var rp_v: Variant = scene.get("right_panel")
	if (typeof(rp_v) == TYPE_OBJECT and is_instance_valid(rp_v) and rp_v is VBoxContainer
			and rp_v.is_inside_tree() and scene.is_ancestor_of(rp_v)):
		return rp_v as VBoxContainer
	var found: Node = scene.find_child("RightPanel", true, false)
	if is_instance_valid(found) and found is VBoxContainer and found.is_inside_tree():
		return found as VBoxContainer
	return null


func _ensure_mounted(rp: VBoxContainer) -> bool:
	if is_instance_valid(_root_panel) and _root_panel.get_parent() == rp:
		_mounted_rp = rp
		return true

	# 清理旧场景残留引用或同父节点重名旧节点
	if is_instance_valid(_root_panel):
		if _root_panel.get_parent() != null:
			_root_panel.get_parent().remove_child(_root_panel)
		_root_panel.queue_free()
	_clear_node_refs()

	var stale: Node = rp.get_node_or_null(CARD_NODE_NAME)
	if is_instance_valid(stale):
		rp.remove_child(stale)
		stale.queue_free()

	_pal = _resolve_palette()
	_last_palette_sig = _detect_palette_signature()
	_build_card_tree()
	rp.add_child(_root_panel)
	_mounted_rp = rp
	_last_sig = ""
	_last_accent_kind = ""
	_last_width = -1.0
	_apply_static_theme()
	_apply_visibility()
	_schedule_height_sync()
	return true


func _clear_node_refs() -> void:
	_label_colors.clear()
	_root_panel = null
	_accent_bar = null
	_root_margin = null
	_root_vbox = null
	_header_btn = null
	_status_dot = null
	_title_lbl = null
	_header_badge_lbl = null
	_chevron_lbl = null
	_divider = null
	_body_vbox = null
	_toggle_label = null
	_master_btn = null
	_freq_title_lbl = null
	_freq_wrap = null
	_freq_btns.clear()
	_status_panel = null
	_count_key_lbl = null
	_count_val_lbl = null
	_next_key_lbl = null
	_next_val_lbl = null
	_visitor_panel = null
	_visitor_lbl = null
	_clear_btn = null
	_feedback_panel = null
	_feedback_lbl = null


func _build_card_tree() -> void:
	# 根容器：严格使用 Panel + clip_contents = true（严禁 PanelContainer）
	_root_panel = Panel.new()
	_root_panel.name = CARD_NODE_NAME
	_root_panel.clip_contents = true
	_root_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_root_panel.custom_minimum_size = Vector2(0.0, 38.0)
	_root_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_root_panel.resized.connect(_on_root_resized)

	# 左侧语义状态强调条（3px 宽，随 clip_contents 自动贴合圆角）
	_accent_bar = ColorRect.new()
	_accent_bar.anchor_left = 0.0
	_accent_bar.anchor_top = 0.0
	_accent_bar.anchor_right = 0.0
	_accent_bar.anchor_bottom = 1.0
	_accent_bar.offset_left = 0.0
	_accent_bar.offset_right = 3.0
	_accent_bar.offset_top = 0.0
	_accent_bar.offset_bottom = 0.0
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_panel.add_child(_accent_bar)

	_root_margin = MarginContainer.new()
	_root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_root_margin.add_theme_constant_override("margin_left", 11)
	_root_margin.add_theme_constant_override("margin_right", 8)
	_root_margin.add_theme_constant_override("margin_top", 6)
	_root_margin.add_theme_constant_override("margin_bottom", 7)
	_root_panel.add_child(_root_margin)

	_root_vbox = VBoxContainer.new()
	_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_root_vbox.add_theme_constant_override("separation", 6)
	_root_margin.add_child(_root_vbox)

	# --- 顶部折叠/展开标题栏 ---
	_header_btn = Button.new()
	_header_btn.text = ""
	_header_btn.tooltip_text = "点击展开或收起幻想乡动势面板"
	_header_btn.custom_minimum_size = Vector2(0.0, 26.0)
	_header_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_btn.focus_mode = Control.FOCUS_NONE
	_header_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_header_btn.pressed.connect(_on_header_pressed)
	_root_vbox.add_child(_header_btn)

	var header_hb: HBoxContainer = HBoxContainer.new()
	header_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	header_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_hb.add_theme_constant_override("separation", 6)
	_header_btn.add_child(header_hb)

	_status_dot = Panel.new()
	_status_dot.custom_minimum_size = Vector2(8.0, 8.0)
	_status_dot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_hb.add_child(_status_dot)

	_title_lbl = Label.new()
	_title_lbl.text = "幻想乡动势"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.clip_text = true
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_size_override("font_size", 13)
	header_hb.add_child(_title_lbl)

	_header_badge_lbl = Label.new()
	_header_badge_lbl.text = ""
	_header_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_header_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_badge_lbl.add_theme_font_size_override("font_size", 11)
	header_hb.add_child(_header_badge_lbl)

	_chevron_lbl = Label.new()
	_chevron_lbl.text = "▾"
	_chevron_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chevron_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chevron_lbl.custom_minimum_size = Vector2(14.0, 0.0)
	_chevron_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chevron_lbl.add_theme_font_size_override("font_size", 12)
	header_hb.add_child(_chevron_lbl)

	# --- 分割线 ---
	_divider = ColorRect.new()
	_divider.custom_minimum_size = Vector2(0.0, 1.0)
	_divider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_vbox.add_child(_divider)

	# --- 展开内容区 ---
	_body_vbox = VBoxContainer.new()
	_body_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_body_vbox.add_theme_constant_override("separation", 7)
	_root_vbox.add_child(_body_vbox)

	# 控件 ①：总开关行
	var toggle_row: HBoxContainer = HBoxContainer.new()
	toggle_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle_row.mouse_filter = Control.MOUSE_FILTER_PASS
	toggle_row.add_theme_constant_override("separation", 6)
	_body_vbox.add_child(toggle_row)

	_toggle_label = Label.new()
	_toggle_label.text = "事件导演"
	_toggle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toggle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toggle_label.clip_text = true
	_toggle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toggle_label.add_theme_font_size_override("font_size", 12)
	toggle_row.add_child(_toggle_label)

	_master_btn = Button.new()
	_master_btn.text = "已启用"
	_master_btn.tooltip_text = "切换幻想乡动势总开关（暂停后仍保留面板便于重新开启）"
	_master_btn.custom_minimum_size = Vector2(72.0, 24.0)
	_master_btn.focus_mode = Control.FOCUS_NONE
	_master_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_master_btn.add_theme_font_size_override("font_size", 12)
	_master_btn.pressed.connect(_on_master_toggle_pressed)
	toggle_row.add_child(_master_btn)

	# 控件 ②：频率档位三段式切换
	var freq_box: VBoxContainer = VBoxContainer.new()
	freq_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	freq_box.mouse_filter = Control.MOUSE_FILTER_PASS
	freq_box.add_theme_constant_override("separation", 4)
	_body_vbox.add_child(freq_box)

	_freq_title_lbl = Label.new()
	_freq_title_lbl.text = "触发频率"
	_freq_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_freq_title_lbl.add_theme_font_size_override("font_size", 11)
	freq_box.add_child(_freq_title_lbl)

	_freq_wrap = PanelContainer.new()
	_freq_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_freq_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	freq_box.add_child(_freq_wrap)

	var freq_hb: HBoxContainer = HBoxContainer.new()
	freq_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	freq_hb.mouse_filter = Control.MOUSE_FILTER_PASS
	freq_hb.add_theme_constant_override("separation", 3)
	_freq_wrap.add_child(freq_hb)

	for preset: String in FREQ_ORDER:
		var fb: Button = Button.new()
		fb.text = str(FREQ_LABELS.get(preset, preset))
		fb.tooltip_text = str(FREQ_TOOLTIPS.get(preset, ""))
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(0.0, 24.0)
		fb.focus_mode = Control.FOCUS_NONE
		fb.clip_text = true
		fb.mouse_filter = Control.MOUSE_FILTER_PASS
		fb.add_theme_font_size_override("font_size", 12)
		var captured_preset: String = preset
		fb.pressed.connect(func() -> void:
			_on_frequency_pressed(captured_preset)
		)
		freq_hb.add_child(fb)
		_freq_btns[preset] = fb

	# 控件 ③：只读状态区
	_status_panel = PanelContainer.new()
	_status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	_body_vbox.add_child(_status_panel)

	var status_vb: VBoxContainer = VBoxContainer.new()
	status_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_vb.add_theme_constant_override("separation", 4)
	_status_panel.add_child(status_vb)

	var count_row: HBoxContainer = HBoxContainer.new()
	count_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_row.add_theme_constant_override("separation", 4)
	status_vb.add_child(count_row)

	_count_key_lbl = Label.new()
	_count_key_lbl.text = "今日次数"
	_count_key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_key_lbl.add_theme_font_size_override("font_size", 11)
	count_row.add_child(_count_key_lbl)

	_count_val_lbl = Label.new()
	_count_val_lbl.text = "0 / 2"
	_count_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_val_lbl.add_theme_font_size_override("font_size", 12)
	count_row.add_child(_count_val_lbl)

	var next_row: HBoxContainer = HBoxContainer.new()
	next_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_row.add_theme_constant_override("separation", 4)
	status_vb.add_child(next_row)

	_next_key_lbl = Label.new()
	_next_key_lbl.text = "来访间隔"
	_next_key_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_next_key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_key_lbl.add_theme_font_size_override("font_size", 11)
	next_row.add_child(_next_key_lbl)

	_next_val_lbl = Label.new()
	_next_val_lbl.text = "就绪"
	_next_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next_val_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next_val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_val_lbl.add_theme_font_size_override("font_size", 11)
	next_row.add_child(_next_val_lbl)

	# 临时来访者名牌（仅 has_active_visitors == true 时显示）
	_visitor_panel = PanelContainer.new()
	_visitor_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_visitor_panel.visible = false
	_visitor_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_vb.add_child(_visitor_panel)

	_visitor_lbl = Label.new()
	_visitor_lbl.text = ""
	_visitor_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_visitor_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_visitor_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visitor_lbl.add_theme_font_size_override("font_size", 11)
	_visitor_panel.add_child(_visitor_lbl)

	# 控件 ④：清空临时在场紧急按钮 + 非阻塞内联反馈条
	_clear_btn = Button.new()
	_clear_btn.text = "清空临时在场"
	_clear_btn.tooltip_text = "当前无导演拉入的临时来访者"
	_clear_btn.custom_minimum_size = Vector2(0.0, 28.0)
	_clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clear_btn.focus_mode = Control.FOCUS_NONE
	_clear_btn.clip_text = true
	_clear_btn.disabled = true
	_clear_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	_clear_btn.add_theme_font_size_override("font_size", 12)
	_clear_btn.pressed.connect(_on_clear_visitors_pressed)
	_body_vbox.add_child(_clear_btn)

	_feedback_panel = PanelContainer.new()
	_feedback_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_panel.visible = false
	_feedback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_vbox.add_child(_feedback_panel)

	_feedback_lbl = Label.new()
	_feedback_lbl.text = ""
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_lbl.add_theme_font_size_override("font_size", 11)
	_feedback_panel.add_child(_feedback_lbl)


# ==============================================================================
# 渲染与防闪烁 Diff 更新
# ==============================================================================

func _apply_visibility() -> void:
	if not is_instance_valid(_root_panel):
		return
	var want_vis: bool = _f12_enabled and (not _hidden_by_framework)
	if _root_panel.visible != want_vis:
		_root_panel.visible = want_vis


func _build_render_signature(snapshot: Dictionary) -> String:
	var visitors_names: PackedStringArray = _extract_visitor_names(snapshot)
	return "|".join(PackedStringArray([
		"exp=" + str(_expanded),
		"en=" + str(bool(snapshot.get("enabled", true))),
		"cc=" + str(bool(snapshot.get("character_created", false))),
		"fr=" + str(snapshot.get("frequency", "medium")),
		"tc=" + str(int(snapshot.get("today_count", 0))),
		"dc=" + str(int(snapshot.get("daily_cap", 0))),
		"cd=" + str(int(snapshot.get("cooldown_remaining_turns", 0))),
		"hv=" + str(bool(snapshot.get("has_active_visitors", false))),
		"ls=" + str(snapshot.get("last_skip", "")),
		"vn=" + ",".join(visitors_names),
		"fb=" + _feedback_text,
		"fbe=" + str(_feedback_is_err),
	]))


func _render_snapshot(snapshot: Dictionary) -> void:
	if not is_instance_valid(_root_panel):
		return

	var enabled: bool = bool(snapshot.get("enabled", true))
	var char_created: bool = bool(snapshot.get("character_created", false))
	var freq: String = str(snapshot.get("frequency", "medium"))
	var today_count: int = int(snapshot.get("today_count", 0))
	var daily_cap: int = int(snapshot.get("daily_cap", 0))
	var cooldown_rem: int = int(snapshot.get("cooldown_remaining_turns", 0))
	var visitor_names: PackedStringArray = _extract_visitor_names(snapshot)
	var has_visitors: bool = bool(snapshot.get("has_active_visitors", false)) or (not visitor_names.is_empty())

	# 1. 语义强调态判定（用于左侧强调边与指示圆点）
	var accent_kind: String = "ready"
	if not char_created or not enabled:
		accent_kind = "paused"
	elif has_visitors:
		accent_kind = "visitor"
	elif (daily_cap > 0 and today_count >= daily_cap) or cooldown_rem > 0:
		accent_kind = "cooldown"

	if accent_kind != _last_accent_kind:
		_last_accent_kind = accent_kind
		_apply_card_accent(accent_kind)

	# 2. 折叠/展开区显隐与标题栏摘要角标
	if _divider.visible != _expanded:
		_divider.visible = _expanded
	if _body_vbox.visible != _expanded:
		_body_vbox.visible = _expanded
	var want_chevron: String = "▾" if _expanded else "▸"
	if _chevron_lbl.text != want_chevron:
		_chevron_lbl.text = want_chevron

	var badge_txt: String = _format_header_badge(enabled, char_created, today_count, daily_cap, has_visitors, visitor_names)
	if _header_badge_lbl.text != badge_txt:
		_header_badge_lbl.text = badge_txt
	var badge_color: Color = _pal["fg_muted"] as Color
	if has_visitors:
		badge_color = _pal["warn_fg"] as Color
	elif enabled and char_created:
		badge_color = _pal["ok_fg"] as Color
	_set_label_color(_header_badge_lbl, badge_color)

	# 3. 控件 ①：总开关
	var master_txt: String = "已启用" if enabled else "已暂停"
	if _master_btn.text != master_txt:
		_master_btn.text = master_txt
	_apply_master_btn_style(enabled)

	# 4. 控件 ②：频率三段式切换
	for preset: String in FREQ_ORDER:
		var fb_v: Variant = _freq_btns.get(preset)
		if fb_v is Button and is_instance_valid(fb_v):
			var fb: Button = fb_v as Button
			var is_sel: bool = (preset == freq)
			_apply_freq_btn_style(fb, is_sel, enabled)

	# 5. 控件 ③：只读状态区
	var count_txt: String = "--"
	if char_created:
		count_txt = "%d / %d" % [today_count, daily_cap] if daily_cap > 0 else "%d 次" % today_count
	if _count_val_lbl.text != count_txt:
		_count_val_lbl.text = count_txt
	var count_color: Color = _pal["fg_main"] as Color
	if char_created and daily_cap > 0 and today_count >= daily_cap:
		count_color = _pal["info_fg"] as Color
	_set_label_color(_count_val_lbl, count_color)

	var next_txt: String = _format_next_status(char_created, enabled, today_count, daily_cap, has_visitors, cooldown_rem)
	next_txt += _skip_suffix(next_txt, str(snapshot.get("last_skip", "")))
	if _next_val_lbl.text != next_txt:
		_next_val_lbl.text = next_txt
	var next_color: Color = _pal["fg_muted"] as Color
	if not char_created or not enabled:
		next_color = _pal["fg_muted"] as Color
	elif daily_cap > 0 and today_count >= daily_cap:
		next_color = _pal["info_fg"] as Color
	elif has_visitors or cooldown_rem > 0:
		next_color = _pal["info_fg"] as Color
	else:
		next_color = _pal["ok_fg"] as Color
	_set_label_color(_next_val_lbl, next_color)

	# 临时来访者名牌
	if _visitor_panel.visible != has_visitors:
		_visitor_panel.visible = has_visitors
	if has_visitors:
		var v_txt: String = "临时来访：" + ("、".join(visitor_names) if not visitor_names.is_empty() else "进行中")
		if _visitor_lbl.text != v_txt:
			_visitor_lbl.text = v_txt

	# 6. 控件 ④：清空临时在场紧急按钮
	var want_disabled: bool = not has_visitors
	if _clear_btn.disabled != want_disabled:
		_clear_btn.disabled = want_disabled
	var clear_txt: String = "清空临时在场"
	if has_visitors and visitor_names.size() > 0:
		clear_txt = "清空临时在场（%d）" % visitor_names.size()
	if _clear_btn.text != clear_txt:
		_clear_btn.text = clear_txt
	var clear_tip: String = "仅请离本 MOD 临时拉入的来访者，不影响同行者与原版角色" if has_visitors else "当前无导演拉入的临时来访者"
	if _clear_btn.tooltip_text != clear_tip:
		_clear_btn.tooltip_text = clear_tip

	# 7. 内联非阻塞反馈条
	var has_fb: bool = not _feedback_text.is_empty()
	if _feedback_panel.visible != has_fb:
		_feedback_panel.visible = has_fb
	if has_fb:
		if _feedback_lbl.text != _feedback_text:
			_feedback_lbl.text = _feedback_text
		_apply_feedback_style(_feedback_is_err)

	_schedule_height_sync()


func _extract_visitor_names(snapshot: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var arr_v: Variant = snapshot.get("active_visitors", [])
	if arr_v is Array:
		for item: Variant in (arr_v as Array):
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				var nm: String = str(d.get("name", "")).strip_edges()
				if nm.is_empty():
					nm = str(d.get("cid", "")).strip_edges()
				if not nm.is_empty():
					out.append(nm)
			elif item is String:
				var s: String = (item as String).strip_edges()
				if not s.is_empty():
					out.append(s)
	return out


func _format_header_badge(
	enabled: bool,
	char_created: bool,
	today_count: int,
	daily_cap: int,
	has_visitors: bool,
	visitor_names: PackedStringArray
) -> String:
	if not char_created:
		return "待建档"
	if has_visitors:
		if visitor_names.size() == 1:
			return "访·" + visitor_names[0]
		if visitor_names.size() > 1:
			return "访·%d人" % visitor_names.size()
		return "来访中"
	if not enabled:
		return "已暂停"
	return "%d/%d" % [today_count, daily_cap] if daily_cap > 0 else "%d次" % today_count


func _format_next_status(created: bool, enabled: bool, today: int, cap: int, has_visitors: bool, turns: int) -> String:
	if not created:
		return "--"
	if has_visitors:
		return "访客在场"
	if not enabled:
		return "已暂停"
	if cap > 0 and today >= cap:
		return "今日已满"
	return "余 %d 回合" % turns if turns > 0 else "就绪"

## v1.2 UX（P1-4）：只给「余 N 回合 / 就绪」两种状态补一个轻量原因后缀；访客在场 / 已暂停 / 今日已满 / 未开局不加。
## 无法识别或空的原因不加后缀，旧文案逐字不变。
static func _skip_suffix(status: String, skip: String) -> String:
	if skip.is_empty() or not (status == "就绪" or status.begins_with("余 ")):
		return ""
	var why: String = ""
	if skip == "R7 moved":
		why = "赶路中"
	elif skip == "R6 crowded":
		why = "人多稍候"
	elif skip == "M1 player_date_window":
		why = "赴约保护中"
	elif skip.begins_with("R3") or skip.begins_with("R4") or skip.begins_with("R5"):
		why = "敏感场景"
	return "（%s）" % why if not why.is_empty() else ""


# ==============================================================================
# 交互回调（严格调用 BACKEND_CONTRACT.md 第 2 节后端方法）
# ==============================================================================

func _on_header_pressed() -> void:
	_expanded = not _expanded
	_last_sig = ""
	if not _last_snapshot.is_empty():
		_render_snapshot(_last_snapshot)
	else:
		if is_instance_valid(_divider):
			_divider.visible = _expanded
		if is_instance_valid(_body_vbox):
			_body_vbox.visible = _expanded
		if is_instance_valid(_chevron_lbl):
			_chevron_lbl.text = "▾" if _expanded else "▸"
		_schedule_height_sync()


func _on_master_toggle_pressed() -> void:
	if _director == null or not is_instance_valid(_director):
		return
	var cur_enabled: bool = bool(_last_snapshot.get("enabled", true))
	var next_val: bool = not cur_enabled
	if _director.has_method("set_director_enabled"):
		var ok: bool = bool(_director.call("set_director_enabled", next_val))
		if ok:
			_last_snapshot["enabled"] = next_val
			_refresh_after_action()


func _on_frequency_pressed(preset: String) -> void:
	if _director == null or not is_instance_valid(_director):
		return
	var cur_freq: String = str(_last_snapshot.get("frequency", "medium"))
	if preset == cur_freq:
		return
	if _director.has_method("set_frequency"):
		var ok: bool = bool(_director.call("set_frequency", preset))
		if ok:
			_refresh_after_action()


func _on_clear_visitors_pressed() -> void:
	if _director == null or not is_instance_valid(_director):
		return
	if not _director.has_method("emergency_clear_visitors"):
		return
	var res_v: Variant = _director.call("emergency_clear_visitors")
	if res_v is Dictionary:
		var res: Dictionary = res_v as Dictionary
		var ok: bool = bool(res.get("ok", false))
		var names_out: PackedStringArray = PackedStringArray()
		var names_v: Variant = res.get("cleared_names", [])
		if names_v is Array:
			for n_item: Variant in (names_v as Array):
				var ns: String = str(n_item).strip_edges()
				if not ns.is_empty():
					names_out.append(ns)
		if names_out.is_empty():
			var cids_v: Variant = res.get("cleared", [])
			if cids_v is Array:
				for c_item: Variant in (cids_v as Array):
					var cs: String = str(c_item).strip_edges()
					if not cs.is_empty():
						names_out.append(cs)

		if ok and not names_out.is_empty():
			_set_inline_feedback("已请离：" + "、".join(names_out), false)
		elif ok:
			_set_inline_feedback("已清空临时在场", false)
		else:
			_set_inline_feedback("当前无需清理或未完成", true)
	else:
		_set_inline_feedback("清理状态异常，请查看日志", true)
	_refresh_after_action()


func _set_inline_feedback(msg: String, is_err: bool) -> void:
	_feedback_text = msg
	_feedback_is_err = is_err
	_feedback_expire_ms = Time.get_ticks_msec() + FEEDBACK_DURATION_MS
	_last_sig = ""


func _expire_feedback_if_needed() -> void:
	if _feedback_text.is_empty():
		return
	if _feedback_expire_ms > 0 and Time.get_ticks_msec() >= _feedback_expire_ms:
		_feedback_text = ""
		_feedback_is_err = false
		_feedback_expire_ms = 0
		_last_sig = ""


func _refresh_after_action() -> void:
	if _director != null and is_instance_valid(_director) and _director.has_method("get_ui_snapshot"):
		var snap_v: Variant = _director.call("get_ui_snapshot")
		if snap_v is Dictionary:
			_last_snapshot = (snap_v as Dictionary).duplicate(true)
	_last_sig = ""
	if not _last_snapshot.is_empty():
		_render_snapshot(_last_snapshot)


# ==============================================================================
# 高度同步与窄宽自适应（Panel + clip_contents = true 防裁切 / 防撑爆）
# ==============================================================================

func _on_root_resized() -> void:
	if not is_instance_valid(_root_panel):
		return
	var cur_w: float = _root_panel.size.x
	if absf(cur_w - _last_width) > 1.0:
		_last_width = cur_w
		_schedule_height_sync()


func _schedule_height_sync() -> void:
	if not is_instance_valid(_root_panel):
		return
	_apply_height_sync()
	_root_panel.call_deferred("update_minimum_size")
	Callable(self, "_apply_height_sync").call_deferred()


func _sync_height_if_drifted() -> void:
	if not is_instance_valid(_root_panel) or not is_instance_valid(_root_margin):
		return
	if _root_panel.size.x < 40.0:
		return
	var min_sz: Vector2 = _root_margin.get_combined_minimum_size()
	var target_h: float = maxf(36.0, ceilf(min_sz.y) + 2.0)
	if absf(_root_panel.custom_minimum_size.y - target_h) > 1.0:
		_root_panel.custom_minimum_size = Vector2(0.0, target_h)


func _apply_height_sync() -> void:
	if not is_instance_valid(_root_panel) or not is_instance_valid(_root_margin):
		return
	# 容器尚未获得有效宽度前不计算折行高度，避免 0 宽折成 N 行把卡片撑出大片空白。
	if _root_panel.size.x < 40.0:
		return
	var min_sz: Vector2 = _root_margin.get_combined_minimum_size()
	var target_h: float = maxf(36.0, ceilf(min_sz.y) + 2.0)
	if absf(_root_panel.custom_minimum_size.y - target_h) > 0.5:
		_root_panel.custom_minimum_size = Vector2(0.0, target_h)


# ==============================================================================
# 和风高对比双色板与纯程序化 StyleBoxFlat 样式
# ==============================================================================

func _detect_palette_signature() -> String:
	var bridge: Node = _get_framework_bridge()
	if bridge != null:
		var sig_v: Variant = bridge.get("_ui_preset_sig")
		if sig_v != null:
			var sig_s: String = str(sig_v)
			if not sig_s.is_empty():
				return "fw:" + sig_s
		var paper: Variant = _framework_paper(bridge)
		if paper is Color:
			return "fw_lum:" + ("light" if paper.get_luminance() >= 0.45 else "dark")
	return "default_dark"


func _get_framework_bridge() -> Node:
	if _director == null or not is_instance_valid(_director) or not _director.is_inside_tree():
		return null
	var tree: SceneTree = _director.get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GensokyoFrameworkBridge")


func _framework_paper(bridge: Node) -> Variant:
	var preset: Variant = bridge.get("_ui_preset")
	var colors: Variant = preset.get("colors") if preset is Dictionary else null
	var paper: Variant = colors.get("paper_bg") if colors is Dictionary else null
	if paper is Color:
		return paper
	if paper is String:
		var hex: String = paper.strip_edges()
		if Color.html_is_valid(hex):
			return Color.html(hex)
	return null


func _resolve_palette() -> Dictionary:
	var bridge: Node = _get_framework_bridge()
	var paper: Variant = _framework_paper(bridge) if bridge != null else null
	if paper is Color and paper.get_luminance() >= 0.45:
		# 宣纸和风浅色适配（主字明度 < 0.20，与浅底明度差 > 0.70）
		return {
			"is_dark": false,
			"card_bg": Color("#F6EFE2F5"),
			"sub_bg": Color("#ECE2CE"),
			"seg_bg": Color("#E4D8C1"),
			"border": Color("#B89F7A"),
			"border_soft": Color("#CEBA9A"),
			"divider": Color("#D6C5A7"),
			"fg_main": Color("#1F1610"),
			"fg_muted": Color("#5B4A3A"),
			"header_hov": Color("#E9DEC8"),
			"ok_accent": Color("#2E8555"),
			"ok_bg": Color("#DFEFE4"),
			"ok_bg_hov": Color("#CDE6D5"),
			"ok_fg": Color("#14522E"),
			"info_accent": Color("#B87E1E"),
			"info_bg": Color("#F7EAD0"),
			"info_fg": Color("#6B4408"),
			"warn_accent": Color("#C23E47"),
			"warn_bg": Color("#F7E0E2"),
			"warn_bg_hov": Color("#F0CDD0"),
			"warn_bg_press": Color("#E4B6BA"),
			"warn_fg": Color("#781920"),
			"paused_accent": Color("#7A7065"),
			"btn_off_bg": Color("#DDD2BF"),
			"btn_off_hov": Color("#D0C2AA"),
			"btn_off_fg": Color("#46392D"),
			"seg_sel_bg": Color("#384B6E"),
			"seg_sel_fg": Color("#FAF6EE"),
			"seg_sel_bdr": Color("#283754"),
			"disabled_bg": Color("#E5DDD0"),
			"disabled_bdr": Color("#CFC3AE"),
			"disabled_fg": Color("#8B7E6F"),
		}

	# 暗夜和风默认色板（深墨靛底 + 宣纸白字，明度差 > 0.78）
	return {
		"is_dark": true,
		"card_bg": Color("#141926F5"),
		"sub_bg": Color("#1B2233"),
		"seg_bg": Color("#101521"),
		"border": Color("#364362"),
		"border_soft": Color("#28324A"),
		"divider": Color("#2A344D"),
		"fg_main": Color("#F2EFE9"),
		"fg_muted": Color("#9BA8C2"),
		"header_hov": Color("#1F283D"),
		"ok_accent": Color("#3CA978"),
		"ok_bg": Color("#143025"),
		"ok_bg_hov": Color("#1B4031"),
		"ok_fg": Color("#CFF7E2"),
		"info_accent": Color("#D9A03C"),
		"info_bg": Color("#2C2213"),
		"info_fg": Color("#FFE6B0"),
		"warn_accent": Color("#DF565C"),
		"warn_bg": Color("#36171D"),
		"warn_bg_hov": Color("#4A1F28"),
		"warn_bg_press": Color("#5C2632"),
		"warn_fg": Color("#FFD6D8"),
		"paused_accent": Color("#5D6B85"),
		"btn_off_bg": Color("#232B3D"),
		"btn_off_hov": Color("#2E384F"),
		"btn_off_fg": Color("#B6C2D9"),
		"seg_sel_bg": Color("#2E4369"),
		"seg_sel_fg": Color("#F7F9FC"),
		"seg_sel_bdr": Color("#6A8EC7"),
		"disabled_bg": Color("#181E2C"),
		"disabled_bdr": Color("#262F42"),
		"disabled_fg": Color("#66738D"),
	}


func _mk_sb(
	bg: Color,
	bdr: Color,
	bw: int = 1,
	radius: int = 6,
	pad_x: int = 8,
	pad_y: int = 4,
	left_bw: int = -1
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bdr
	sb.set_border_width_all(bw)
	if left_bw >= 0:
		sb.border_width_left = left_bw
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _set_label_color(label: Label, color: Color) -> void:
	_label_colors[label] = color
	label.add_theme_color_override("font_color", color)


func _apply_static_theme() -> void:
	if not is_instance_valid(_root_panel):
		return

	var fg_main: Color = _pal["fg_main"] as Color
	var fg_muted: Color = _pal["fg_muted"] as Color

	_set_label_color(_title_lbl, fg_main)
	_set_label_color(_chevron_lbl, fg_muted)
	_divider.color = _pal["divider"] as Color
	_set_label_color(_toggle_label, fg_main)
	_set_label_color(_freq_title_lbl, fg_muted)
	_set_label_color(_count_key_lbl, fg_muted)
	_set_label_color(_next_key_lbl, fg_muted)

	# 标题栏交互样式（平时透明融入卡片，悬停轻提亮）
	var hdr_norm: StyleBoxFlat = _mk_sb(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 5, 4, 2)
	var hdr_hov: StyleBoxFlat = _mk_sb(_pal["header_hov"] as Color, Color(0.0, 0.0, 0.0, 0.0), 0, 5, 4, 2)
	_header_btn.add_theme_stylebox_override("normal", hdr_norm)
	_header_btn.add_theme_stylebox_override("hover", hdr_hov)
	_header_btn.add_theme_stylebox_override("pressed", hdr_hov)
	_header_btn.add_theme_stylebox_override("focus", hdr_norm)

	# 频率三段式外框
	_freq_wrap.add_theme_stylebox_override(
		"panel",
		_mk_sb(_pal["seg_bg"] as Color, _pal["border_soft"] as Color, 1, 6, 3, 3)
	)

	# 状态信息子卡片
	_status_panel.add_theme_stylebox_override(
		"panel",
		_mk_sb(_pal["sub_bg"] as Color, _pal["border_soft"] as Color, 1, 6, 8, 6)
	)

	# 临时来访者名牌条（绯红左强调边）
	_visitor_panel.add_theme_stylebox_override(
		"panel",
		_mk_sb(_pal["warn_bg"] as Color, _pal["warn_accent"] as Color, 1, 5, 7, 4, 3)
	)
	_set_label_color(_visitor_lbl, _pal["warn_fg"] as Color)

	# 紧急清场按钮（4 态完整区分）
	var clr_norm: StyleBoxFlat = _mk_sb(_pal["warn_bg"] as Color, _pal["warn_accent"] as Color, 1, 6, 8, 4)
	var clr_hov: StyleBoxFlat = _mk_sb(_pal["warn_bg_hov"] as Color, _pal["warn_accent"] as Color, 1, 6, 8, 4)
	var clr_prs: StyleBoxFlat = _mk_sb(_pal["warn_bg_press"] as Color, _pal["warn_accent"] as Color, 1, 6, 8, 4)
	var clr_dis: StyleBoxFlat = _mk_sb(_pal["disabled_bg"] as Color, _pal["disabled_bdr"] as Color, 1, 6, 8, 4)
	_clear_btn.add_theme_stylebox_override("normal", clr_norm)
	_clear_btn.add_theme_stylebox_override("hover", clr_hov)
	_clear_btn.add_theme_stylebox_override("pressed", clr_prs)
	_clear_btn.add_theme_stylebox_override("disabled", clr_dis)
	_clear_btn.add_theme_stylebox_override("focus", clr_norm)
	_clear_btn.add_theme_color_override("font_color", _pal["warn_fg"] as Color)
	_clear_btn.add_theme_color_override("font_hover_color", _pal["warn_fg"] as Color)
	_clear_btn.add_theme_color_override("font_pressed_color", _pal["warn_fg"] as Color)
	_clear_btn.add_theme_color_override("font_disabled_color", _pal["disabled_fg"] as Color)


func _apply_card_accent(accent_kind: String) -> void:
	var accent_col: Color = _pal["ok_accent"] as Color
	if accent_kind == "visitor":
		accent_col = _pal["warn_accent"] as Color
	elif accent_kind == "cooldown":
		accent_col = _pal["info_accent"] as Color
	elif accent_kind == "paused":
		accent_col = _pal["paused_accent"] as Color

	var card_sb: StyleBoxFlat = StyleBoxFlat.new()
	card_sb.bg_color = _pal["card_bg"] as Color
	card_sb.border_color = accent_col if accent_kind == "visitor" else (_pal["border"] as Color)
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(7)
	_root_panel.add_theme_stylebox_override("panel", card_sb)

	if is_instance_valid(_accent_bar):
		_accent_bar.color = accent_col

	var dot_sb: StyleBoxFlat = StyleBoxFlat.new()
	dot_sb.bg_color = accent_col
	dot_sb.set_corner_radius_all(4)
	_status_dot.add_theme_stylebox_override("panel", dot_sb)


func _apply_master_btn_style(enabled: bool) -> void:
	if enabled:
		var sb_n: StyleBoxFlat = _mk_sb(_pal["ok_bg"] as Color, _pal["ok_accent"] as Color, 1, 5, 8, 2)
		var sb_h: StyleBoxFlat = _mk_sb(_pal["ok_bg_hov"] as Color, _pal["ok_accent"] as Color, 1, 5, 8, 2)
		_master_btn.add_theme_stylebox_override("normal", sb_n)
		_master_btn.add_theme_stylebox_override("hover", sb_h)
		_master_btn.add_theme_stylebox_override("pressed", sb_h)
		_master_btn.add_theme_stylebox_override("focus", sb_n)
		var fg: Color = _pal["ok_fg"] as Color
		_master_btn.add_theme_color_override("font_color", fg)
		_master_btn.add_theme_color_override("font_hover_color", fg)
		_master_btn.add_theme_color_override("font_pressed_color", fg)
	else:
		var sb_n: StyleBoxFlat = _mk_sb(_pal["btn_off_bg"] as Color, _pal["paused_accent"] as Color, 1, 5, 8, 2)
		var sb_h: StyleBoxFlat = _mk_sb(_pal["btn_off_hov"] as Color, _pal["border"] as Color, 1, 5, 8, 2)
		_master_btn.add_theme_stylebox_override("normal", sb_n)
		_master_btn.add_theme_stylebox_override("hover", sb_h)
		_master_btn.add_theme_stylebox_override("pressed", sb_h)
		_master_btn.add_theme_stylebox_override("focus", sb_n)
		var fg: Color = _pal["btn_off_fg"] as Color
		_master_btn.add_theme_color_override("font_color", fg)
		_master_btn.add_theme_color_override("font_hover_color", fg)
		_master_btn.add_theme_color_override("font_pressed_color", fg)


func _apply_freq_btn_style(btn: Button, selected: bool, director_enabled: bool) -> void:
	if selected:
		var bg: Color = (_pal["seg_sel_bg"] as Color) if director_enabled else (_pal["btn_off_hov"] as Color)
		var bdr: Color = (_pal["seg_sel_bdr"] as Color) if director_enabled else (_pal["paused_accent"] as Color)
		var fg: Color = (_pal["seg_sel_fg"] as Color) if director_enabled else (_pal["btn_off_fg"] as Color)
		var sb: StyleBoxFlat = _mk_sb(bg, bdr, 1, 4, 4, 2)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_stylebox_override("focus", sb)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", fg)
		btn.add_theme_color_override("font_pressed_color", fg)
	else:
		var sb_n: StyleBoxFlat = _mk_sb(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 4, 4, 2)
		var sb_h: StyleBoxFlat = _mk_sb(_pal["header_hov"] as Color, _pal["border_soft"] as Color, 1, 4, 4, 2)
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_h)
		btn.add_theme_stylebox_override("focus", sb_n)
		btn.add_theme_color_override("font_color", _pal["fg_muted"] as Color)
		btn.add_theme_color_override("font_hover_color", _pal["fg_main"] as Color)
		btn.add_theme_color_override("font_pressed_color", _pal["fg_main"] as Color)


func _apply_feedback_style(is_err: bool) -> void:
	if is_err:
		_feedback_panel.add_theme_stylebox_override(
			"panel",
			_mk_sb(_pal["info_bg"] as Color, _pal["info_accent"] as Color, 1, 5, 7, 4, 3)
		)
		_set_label_color(_feedback_lbl, _pal["info_fg"] as Color)
	else:
		_feedback_panel.add_theme_stylebox_override(
			"panel",
			_mk_sb(_pal["ok_bg"] as Color, _pal["ok_accent"] as Color, 1, 5, 7, 4, 3)
		)
		_set_label_color(_feedback_lbl, _pal["ok_fg"] as Color)
