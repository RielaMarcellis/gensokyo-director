extends RefCounted

## 侧栏只提供一个绘卷标准入口。弹窗由导演持有，所有运行期数据经 L4 快照与回调传递。
const Defaults = preload("res://mods/gensokyo_director/director_defaults.gd")
const LAYER_NAME := "GensokyoDirectorConsole"
const FEEDBACK_DURATION_MS: int = 3600
const FREQUENCIES: Array[String] = ["low", "medium", "high"]
const DOMAIN_TAG_LABELS: Dictionary = {
	"nocturnal": "仅夜间出没",
	"reclusive": "避开大街",
	"indoor_only": "仅限室内",
}


## v1.6.3 宣纸 / 夜墨。只在皮肤切换时创建，颜色保持强类型。
class Palette extends RefCounted:
	var paper: bool
	var card_bg: Color
	var sub_bg: Color
	var seg_bg: Color
	var border: Color
	var border_soft: Color
	var divider: Color
	var fg_main: Color
	var fg_muted: Color
	var header_hov: Color
	var ok_accent: Color
	var ok_bg: Color
	var ok_bg_hov: Color
	var ok_fg: Color
	var info_accent: Color
	var info_bg: Color
	var info_fg: Color
	var warn_accent: Color
	var warn_bg: Color
	var warn_bg_hov: Color
	var warn_bg_press: Color
	var warn_fg: Color
	var paused_accent: Color
	var btn_off_bg: Color
	var btn_off_hov: Color
	var btn_off_fg: Color
	var seg_sel_bg: Color
	var seg_sel_fg: Color
	var seg_sel_bdr: Color
	var disabled_bg: Color
	var disabled_bdr: Color
	var disabled_fg: Color
	var accent: Color
	var on_accent: Color

	func _init(light: bool) -> void:
		paper = light
		card_bg = Color("#F6EFE2F5") if light else Color("#141926F5")
		sub_bg = Color("#ECE2CE") if light else Color("#1B2233")
		seg_bg = Color("#E4D8C1") if light else Color("#101521")
		border = Color("#B89F7A") if light else Color("#364362")
		border_soft = Color("#CEBA9A") if light else Color("#28324A")
		divider = Color("#D6C5A7") if light else Color("#2A344D")
		fg_main = Color("#1F1610") if light else Color("#F2EFE9")
		fg_muted = Color("#5B4A3A") if light else Color("#9BA8C2")
		header_hov = Color("#E9DEC8") if light else Color("#1F283D")
		ok_accent = Color("#2E8555") if light else Color("#3CA978")
		ok_bg = Color("#DFEFE4") if light else Color("#143025")
		ok_bg_hov = Color("#CDE6D5") if light else Color("#1B4031")
		ok_fg = Color("#14522E") if light else Color("#CFF7E2")
		info_accent = Color("#B87E1E") if light else Color("#D9A03C")
		info_bg = Color("#F7EAD0") if light else Color("#2C2213")
		info_fg = Color("#6B4408") if light else Color("#FFE6B0")
		warn_accent = Color("#C23E47") if light else Color("#DF565C")
		warn_bg = Color("#F7E0E2") if light else Color("#36171D")
		warn_bg_hov = Color("#F0CDD0") if light else Color("#4A1F28")
		warn_bg_press = Color("#E4B6BA") if light else Color("#5C2632")
		warn_fg = Color("#781920") if light else Color("#FFD6D8")
		paused_accent = Color("#7A7065") if light else Color("#5D6B85")
		btn_off_bg = Color("#DDD2BF") if light else Color("#232B3D")
		btn_off_hov = Color("#D0C2AA") if light else Color("#2E384F")
		btn_off_fg = Color("#46392D") if light else Color("#B6C2D9")
		seg_sel_bg = Color("#384B6E") if light else Color("#2E4369")
		seg_sel_fg = Color("#FAF6EE") if light else Color("#F7F9FC")
		seg_sel_bdr = Color("#283754") if light else Color("#6A8EC7")
		disabled_bg = Color("#E5DDD0") if light else Color("#181E2C")
		disabled_bdr = Color("#CFC3AE") if light else Color("#262F42")
		disabled_fg = Color("#8B7E6F") if light else Color("#66738D")
		accent = Color("#87451F") if light else Color("#FFD293")
		on_accent = Color("#FFF9EB") if light else Color("#27202C")

	func stripe(state: String) -> Color:
		match state:
			"Visiting": return warn_accent
			"Paused": return paused_accent
		return ok_accent


class Modal extends CanvasLayer:
	signal input_received(event: InputEvent)

	func _input(event: InputEvent) -> void:
		if visible and (event is InputEventKey or event is InputEventMouseButton):
			input_received.emit(event)


class Character extends RefCounted:
	var cid: String
	var display: String
	var status: String
	var home: String
	var warning: String
	var tags: PackedStringArray
	var domains: PackedStringArray
	var close_to: PackedStringArray
	var agenda: PackedStringArray
	var button: Button


## 保存导入时只提交预览过的字段；缺项与显式 [] 含义不同。
class Patch extends RefCounted:
	var cid: String
	var has_tags: bool
	var has_domains: bool
	var has_close_to: bool
	var has_agenda: bool
	var tags: PackedStringArray
	var domains: PackedStringArray
	var close_to: PackedStringArray
	var agenda: PackedStringArray


var _director: Node
var _entry: Button
var _modal: Modal
var _shade: ColorRect
var _card: PanelContainer
var _general_tab: Button
var _adapter_tab: Button
var _general: ScrollContainer
var _adapter: VBoxContainer
var _footer: PanelContainer
var _feedback: Label
var _feedback_until: int
var _pal: Palette
var _live: PanelContainer
var _running: Label
var _entry_state: String
var _counts: Label
var _tools: PanelContainer
var _import_toggle: Button
var _import_panel: PanelContainer
var _import_scroll: ScrollContainer
var _areas: Array[ScrollContainer] = []
var _remainders: Dictionary[ScrollContainer, float] = {}
var _pending_wheels: Array[InputEventMouseButton] = []
var _restore_scroll: Dictionary[ScrollContainer, int] = {}
var _columns: HBoxContainer
var _epoch: int = -1
var _ui_reload_nonce: int = 0
var _opened_from_manager: bool = false
var _last_hidden_by_fw: bool = false
var _scene_id: int
var _snapshot: Dictionary
var _master: Button
var _visitors: Label
var _clear: Button
var _today: Label
var _status: Label
var _presets: Array[Button] = []
var _preset: String
var _badge: Label
var _pace: HSlider
var _familiarity: HSlider
var _crowd: HSlider
var _pace_value: Label
var _familiarity_value: Label
var _crowd_value: Label
var _limits: Label
var _sidebar: ScrollContainer
var _list: VBoxContainer
var _editor: ScrollContainer
var _empty: Label
var _name: Label
var _home: Label
var _warning: Label
var _traits: HFlowContainer
var _domains: HFlowContainer
var _close_empty: Label
var _close_chips: HFlowContainer
var _close_filter: LineEdit
var _close_picker: OptionButton
var _close_add_btn: Button
var _agenda_edit: TextEdit
var _all_roster: Array[Dictionary] = []
var _roster_names: Dictionary = {}
var _close_to_draft: Array[String] = []
var _roster: Array[Character] = []
var _selected: Character
var _source: TextEdit
var _report: Label
var _confirm: Button
var _preview: Array[Patch] = []
var _preview_text: String


func attach(director: Node) -> void:
	_director = director


func sync_ui(scene: Node, snapshot: Dictionary) -> void:
	var id := scene.get_instance_id() if is_instance_valid(scene) else 0
	var epoch: Variant = snapshot.get("world_epoch")
	var reload_nonce: Variant = snapshot.get("ui_reload_nonce")
	_snapshot = snapshot
	if (id != _scene_id
			or (epoch is int and epoch != _epoch)
			or (reload_nonce is int and reload_nonce != _ui_reload_nonce)):
		_close()
	if reload_nonce is int:
		_ui_reload_nonce = reload_nonce
	_scene_id = id
	if epoch is int:
		_epoch = epoch
	var rp := _find_right_panel(scene)
	if rp == null:
		if not _opened_from_manager:
			_close()
		_remove_entry()
	else:
		_ensure_mounted(rp)
	set_visible_override(
		is_same(snapshot.get("hidden_by_framework"), true),
		not is_same(snapshot.get("f12_enabled"), false),
	)
	if not is_instance_valid(_modal) or (rp == null and not _modal.visible):
		return
	_apply_theme()
	if _modal.visible:
		for label: Label in [_today, _status, _visitors]:
			if label.has_theme_color_override("font_color"):
				label.remove_theme_color_override("font_color")
		if _feedback_until > 0 and Time.get_ticks_msec() >= _feedback_until:
			_feedback.hide()
	_render_status()


func is_mod_modal_open() -> bool:
	return is_instance_valid(_shade) and _shade.is_visible_in_tree()


func is_point_in_mod_popup(pt: Vector2) -> bool:
	return is_mod_modal_open() and _shade.get_global_rect().has_point(pt)


func set_visible_override(hidden_by_framework: bool, f12_enabled: bool) -> void:
	var show := f12_enabled and not hidden_by_framework
	var newly_hidden := hidden_by_framework and not _last_hidden_by_fw
	_last_hidden_by_fw = hidden_by_framework
	if is_instance_valid(_entry):
		_entry.visible = show
	if not f12_enabled or (hidden_by_framework and (newly_hidden or not _opened_from_manager)):
		_close()


func _find_right_panel(scene: Node) -> VBoxContainer:
	if not is_instance_valid(scene) or scene.is_queued_for_deletion():
		return null
	var target: Variant = scene.get("right_panel")
	var panel := target as Container if typeof(target) == TYPE_OBJECT and is_instance_valid(target) else null
	if panel == null or not scene.is_ancestor_of(panel) or panel.is_queued_for_deletion():
		panel = scene.find_child("RightPanel", true, false) as Container
	if panel == null or not panel.is_inside_tree() or panel.is_queued_for_deletion():
		return null
	if panel is VBoxContainer:
		return panel
	# 只认包装层下唯一的内容列。列内已有的子布局不参与候选。
	var pending: Array[Container] = [panel]
	var content: VBoxContainer
	while not pending.is_empty():
		var wrapper: Container = pending.pop_back()
		for child: Node in wrapper.get_children():
			if child.is_queued_for_deletion() or not child.is_inside_tree():
				continue
			if child is VBoxContainer:
				if content != null:
					return null
				content = child
			elif child is Container:
				pending.append(child)
	return content


func _remove_entry() -> void:
	if is_instance_valid(_entry):
		_entry.pressed.disconnect(_open)
		_detach(_entry)
	_entry = null


func _detach(node: Node) -> void:
	if is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()


func cleanup() -> void:
	_close()
	_remove_entry()
	for link: Dictionary in get_incoming_connections():
		var source: Signal = link["signal"]
		var callback: Callable = link["callable"]
		if source.is_connected(callback):
			source.disconnect(callback)
	if is_instance_valid(_modal):
		_modal.queue_free()
	_director = null


func _ensure_mounted(rp: VBoxContainer) -> void:
	if not is_instance_valid(_entry) or _entry.get_parent() != rp:
		if not _opened_from_manager:
			_close()
		_remove_entry()
		var button := rp.get_node_or_null(Defaults.UI_BUTTON_NAME)
		if (button != null
				and button.has_meta("_fw_mod_id")
				and str(button.get_meta("_fw_mod_id")) == Defaults.UI_MOD_ID):
			_detach(button)
		var legacy := rp.get_node_or_null("GensokyoDirectorCard")
		if legacy != null and str(legacy.get_meta("_fw_mod_id", Defaults.UI_MOD_ID)) == Defaults.UI_MOD_ID:
			_detach(legacy)
		_entry = Button.new()
		_entry_state = ""
		_entry.name = Defaults.UI_BUTTON_NAME
		_entry.set_meta("_fw_mod_id", Defaults.UI_MOD_ID)
		_entry.clip_text = true
		_entry.custom_minimum_size.y = 38
		_entry.add_theme_font_size_override("font_size", 14)
		_entry.pressed.connect(_open)
		rp.add_child(_entry)
	_ensure_modal()


func _ensure_modal() -> void:
	if not is_instance_valid(_modal):
		_detach(_director.get_node_or_null(LAYER_NAME))
		_build_modal()


func _open() -> void:
	# 绘卷代理转发 pressed 时，原侧栏的父节点可能已隐藏。
	if not is_instance_valid(_entry) or _entry.is_queued_for_deletion():
		return
	if not _entry.visible or _entry.disabled or not is_instance_valid(_modal) or _modal.visible:
		return
	_opened_from_manager = false
	_show_modal()


func _open_from_manager() -> void:
	if is_same(_snapshot.get("f12_enabled"), false):
		return
	_ensure_modal()
	if _modal.visible:
		return
	_opened_from_manager = true
	_show_modal()


func _show_modal() -> void:
	_apply_theme()
	_render_status()
	_load_draft()
	_show_page(false)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.visible = true
	_modal.set_process_input(true)
	_fit()
	_general_tab.grab_focus()


func _close() -> void:
	_opened_from_manager = false
	if not is_instance_valid(_modal) or not _modal.visible:
		return
	_modal.set_process_input(false)
	_modal.visible = false
	_cancel_layout()
	_set_follow_focus(false)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_draft()
	_source.scroll_vertical = 0
	_source.clear()
	_reset_preview()
	_set_import_open(false)
	_selected = null
	_roster.clear()
	_all_roster.clear()
	_roster_names.clear()
	_close_to_draft.clear()
	_clear_children(_list)
	_clear_children(_traits)
	_clear_children(_domains)
	_clear_children(_close_chips)
	_close_filter.clear()
	_close_picker.clear()
	_agenda_edit.scroll_vertical = 0
	_agenda_edit.clear()
	_feedback.hide()


func _outside(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_shade.accept_event()
			_close()


func _fit() -> void:
	var room: Vector2 = _shade.size
	_card.size = (room - Vector2(32, 32)).min(Vector2(804, 566))
	_card.position = ((room - _card.size) * 0.5).round()


func _show_page(adapt: bool) -> void:
	_general_tab.set_pressed_no_signal(not adapt)
	_adapter_tab.set_pressed_no_signal(adapt)
	if _modal.visible and _adapter.visible == adapt:
		return
	_cancel_layout()
	_queue_layout()
	_general.visible = not adapt
	_footer.visible = not adapt
	_adapter.visible = adapt
	_feedback.hide()
	if adapt:
		if _roster.is_empty():
			refresh_adapter()
	else:
		_general.scroll_vertical = 0


func _panel(parent: Control, kind: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = kind
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(panel)
	return panel


func _row(parent: Control, gap: int = 10) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row


func _column(parent: Control, gap: int = 10) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column


func _scroll(parent: Control) -> ScrollContainer:
	var area := ScrollContainer.new()
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.mouse_filter = Control.MOUSE_FILTER_STOP
	_areas.append(area)
	parent.add_child(area)
	return area


func _label(parent: Control, text: String, kind: String = "", wrap: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = kind
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable, kind: String = "") -> Button:
	var button: Button = Button.new()
	button.text = text
	button.theme_type_variation = kind
	button.custom_minimum_size.y = 32
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


func _spacer(parent: Control) -> void:
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(spacer)


func _build_modal() -> void:
	_areas.clear()
	_modal = Modal.new()
	_modal.name = LAYER_NAME
	_modal.layer = Defaults.UI_MODAL_LAYER
	_modal.visible = false
	_modal.input_received.connect(_modal_input)
	_director.add_child(_modal)
	_modal.set_process_input(false)
	_shade = ColorRect.new()
	_shade.color = Color("101521ab")
	_shade.mouse_force_pass_scroll_events = false
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.gui_input.connect(_outside)
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.add_child(_card)
	var box: VBoxContainer = _column(_card, 9)
	var head: HBoxContainer = _row(box, 12)
	_label(head, "更真实的幻想乡", "Title")
	_spacer(head)
	var tabs: HBoxContainer = _row(_panel(head, "Track"), 3)
	_general_tab = _button(tabs, "常规调参", _show_page.bind(false), "Segment")
	_adapter_tab = _button(tabs, "新角色适配", _show_page.bind(true), "Segment")
	_general_tab.custom_minimum_size.x = 110
	_adapter_tab.custom_minimum_size.x = 110
	_general_tab.toggle_mode = true
	_adapter_tab.toggle_mode = true
	var close: Button = _button(head, "×", _close, "Quiet")
	close.add_theme_font_size_override("font_size", 22)
	close.tooltip_text = "取消并关闭  ·  Esc"
	box.add_child(HSeparator.new())
	_general = _scroll(box)
	_adapter = _column(box, 9)
	_adapter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_adapter.hide()
	_feedback = _label(box, "", "Success", true)
	_feedback.max_lines_visible = 2
	_feedback.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_feedback.hide()
	_footer = _panel(box, "ActionBar")
	_build_general(_column(_general, 8))
	_build_adapter()
	for child: Node in _card.find_children("*", "Container", true, false):
		if child is Container and not (child is ScrollContainer):
			var container: Container = child
			container.mouse_filter = Control.MOUSE_FILTER_PASS
	_shade.resized.connect(_fit)
	_pal = null
	_fit()


func _build_general(box: VBoxContainer) -> void:
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_live = _panel(box, "LiveOnline")
	var info: VBoxContainer = _column(_live, 5)
	var row: HBoxContainer = _row(info, 12)
	_running = _label(row, "", "Online")
	_today = _label(row, "")
	_status = _label(row, "", "Ready")
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_master = _button(row, "已启用", _toggle, "Power")
	_master.toggle_mode = true
	_master.tooltip_text = "保存后生效。暂停不会请离已在场的访客。"
	_clear = _button(row, "清空临时在场", _clear_visitors, "Caution")
	_clear.tooltip_text = "立即请离导演安排的临时访客，保留原版和其他模组的在场角色。"
	_visitors = _label(info, "", "", true)
	var presets: HBoxContainer = _row(box)
	_label(presets, "来访预设", "Heading")
	_badge = _label(presets, "", "Value")
	_spacer(presets)
	var segments: HBoxContainer = _row(_panel(presets, "Track"), 3)
	_presets.clear()
	for key: String in FREQUENCIES:
		var button: Button = _button(segments, _frequency_name(key).left(1), _choose.bind(key), "Segment")
		button.toggle_mode = true
		button.custom_minimum_size.x = 78
		button.tooltip_text = "%s · 热闹程度 %.2fx，熟人优先度与人数上限恢复标准值" % [
			_frequency_name(key), Defaults.PACE_PRESET_MULTS[key],
		]
		_presets.append(button)
	_pace_value = Label.new()
	_familiarity_value = Label.new()
	_crowd_value = Label.new()
	var pace_box: VBoxContainer = _slider_tile(box)
	_pace = _slider(pace_box, "热闹程度", Defaults.PACE_MULT_RANGE, Defaults.PACE_MULT_STEP, _pace_value)
	_label(pace_box, "调低让日常更清静，调高让偶遇更频繁。", "Note", true)
	var familiar_box: VBoxContainer = _slider_tile(box)
	_familiarity = _slider(
		familiar_box,
		"熟人优先度",
		Defaults.FAMILIARITY_BIAS_RANGE,
		Defaults.FAMILIARITY_BIAS_STEP,
		_familiarity_value,
	)
	_label(familiar_box, "0.0 = 全员平权  ·  1.0 = 标准  ·  2.0 = 强偏熟人", "Note", true)
	var crowd_box: VBoxContainer = _slider_tile(box)
	_crowd = _slider(crowd_box, "同场人数上限", Defaults.CROWD_LIMIT_UI_RANGE, Defaults.CROWD_LIMIT_UI_STEP, _crowd_value)
	_limits = _label(crowd_box, "", "Note", true)
	var actions: HBoxContainer = _row(_footer)
	_button(actions, "恢复默认", _reset, "Caution")
	_spacer(actions)
	_button(actions, "取消", _close).custom_minimum_size.x = 86
	_button(actions, "保存并关闭", _save, "Primary").custom_minimum_size.x = 132


func _slider_tile(parent: Control) -> VBoxContainer:
	var tile: PanelContainer = _panel(parent, "Tile")
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var content: VBoxContainer = _column(tile, 4)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	return content


func _slider(box: Control, caption: String, limits: Array, step: float, value: Label) -> HSlider:
	var row: HBoxContainer = _row(box, 18)
	_label(row, caption, "Heading").custom_minimum_size.x = 112
	var slider: HSlider = HSlider.new()
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	slider.step = step
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 28
	slider.value_changed.connect(_custom)
	row.add_child(slider)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.custom_minimum_size.x = 74
	value.theme_type_variation = "Value"
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value)
	return slider


func _frequency_name(key: String) -> String:
	match key:
		"low": return "低频"
		"medium": return "中频"
		"high": return "高频"
	return "自定义"


func _number(key: String, fallback: float = 0.0) -> float:
	var value: Variant = _snapshot.get(key)
	return float(value) if value is int or value is float else fallback


func _load_draft() -> void:
	_master.set_pressed_no_signal(not is_same(_snapshot.get("enabled"), false))
	_toggle()
	_preset = str(_snapshot.get("preset", "medium"))
	_pace.set_value_no_signal(_number("pace_mult", Defaults.PACE_ANCHOR_MEDIUM))
	_familiarity.set_value_no_signal(_number("familiarity_bias", Defaults.FAMILIARITY_BIAS_DEFAULT))
	_crowd.set_value_no_signal(_number("crowd_limit_total", Defaults.CROWD_LIMIT_DEFAULT))
	_readouts()


func _toggle() -> void:
	_master.text = "已启用" if _master.button_pressed else "已暂停"


func _choose(key: String) -> void:
	_preset = key
	_pace.set_value_no_signal(Defaults.PACE_PRESET_MULTS[key])
	_familiarity.set_value_no_signal(Defaults.FAMILIARITY_BIAS_DEFAULT)
	_crowd.set_value_no_signal(Defaults.CROWD_LIMIT_DEFAULT)
	_readouts()


func _custom(_value: float) -> void:
	_preset = "custom"
	_readouts()


func _readouts() -> void:
	for i: int in _presets.size():
		_presets[i].set_pressed_no_signal(_preset == FREQUENCIES[i])
	_badge.text = _frequency_name(_preset)
	_pace_value.text = "%.2fx" % _pace.value
	_familiarity_value.text = "%.1fx" % _familiarity.value
	_crowd_value.text = "%d 人" % int(_crowd.value)
	var limits := Defaults.resolve_crowd_limits(_crowd.value)
	_limits.text = "总上限 %d 人（公共 %d / 私密 %d） · 含主角与同行伙伴" % [
		limits["total"], limits["public"], limits["private"],
	]


func _reset() -> void:
	_master.set_pressed_no_signal(true)
	_toggle()
	_choose("medium")
	_notify("已恢复默认值，点击『保存并关闭』生效")


func _save() -> void:
	var result: Variant = _director.call("save_console_config", {
		"enabled": _master.button_pressed, "preset": _preset,
		"pace_mult": _pace.value, "familiarity_bias": _familiarity.value, "crowd_limit_total": int(_crowd.value),
	})
	if _success(result):
		_close()


func _success(result: Variant) -> bool:
	if result is Dictionary:
		var reply: Dictionary = result
		if is_same(reply.get("ok"), true):
			return true
		_notify(str(reply.get("error", "操作未完成，请检查写入权限。")), true)
	else:
		_notify("没有收到操作结果，请重试。", true)
	return false


func _notify(text: String, warning: bool = false) -> void:
	_feedback.text = text
	_feedback.tooltip_text = text
	_feedback.theme_type_variation = "Notice" if warning else "Success"
	_feedback_until = 0 if warning else Time.get_ticks_msec() + FEEDBACK_DURATION_MS
	_feedback.show()


func _clear_visitors() -> void:
	if _clear.disabled:
		return
	var result: Variant = _director.call("emergency_clear_visitors")
	if not result is Dictionary:
		_notify("未能确认清场结果。", true)
		return
	var reply: Dictionary = result
	var names := _strings(reply.get("cleared_names"))
	var text := "已请离：" + "、".join(names) if not names.is_empty() else "已清空临时在场"
	if not is_same(reply.get("ok"), true):
		_notify("清场结果未保存，请检查写入权限。", true)
	else:
		_notify(text)


func _render_status() -> void:
	var enabled := not is_same(_snapshot.get("enabled"), false)
	var created := is_same(_snapshot.get("character_created"), true)
	var visitors := _extract_visitor_names(_snapshot)
	var has_visitors := not visitors.is_empty() or is_same(_snapshot.get("has_active_visitors"), true)
	var turns := int(_number("cooldown_remaining_turns"))
	var status := "余 %d 回合" % turns if turns > 0 else "就绪"
	if not created:
		status = "--"
	elif has_visitors:
		status = "访客在场"
	elif not enabled:
		status = "已暂停"
	_status.text = status + _skip_suffix(status, str(_snapshot.get("last_skip", "")))
	_status.tooltip_text = _status.text
	_status.theme_type_variation = "Ready" if status == "就绪" else "Note"
	var state: String = "Online" if enabled else "Paused"
	if has_visitors and enabled:
		state = "Visiting"
	_running.text = "●  " + ("已暂停" if not enabled else ("来访中" if has_visitors else "运行中"))
	_running.theme_type_variation = state
	_live.theme_type_variation = "Live" + state
	_today.text = "今日 %d 次" % int(_number("today_count")) if created else "今日 --"
	_visitors.visible = not visitors.is_empty()
	_visitors.text = "临时来访：" + "、".join(visitors)
	_clear.disabled = not has_visitors
	_clear.text = "清空临时在场（%d）" % visitors.size() if has_visitors else "清空临时在场"
	_adapter_tab.tooltip_text = "已发现 %d 位扩展角色" % int(_number("discovered_count"))
	if not is_instance_valid(_entry):
		return
	_style_entry(state)
	var badge := _frequency_name(str(_snapshot.get("preset", "medium")))
	if not enabled:
		badge = "已暂停"
	elif has_visitors:
		badge = "来访中(%d)" % visitors.size()
	_entry.text = "🌸 更真实的幻想乡 · " + badge
	_entry.tooltip_text = "%s · %s\n%s\n点击打开控制台" % [
		badge, _today.text, _visitors.text if _visitors.visible else "当前无临时访客",
	]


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


func _build_adapter() -> void:
	_empty = _label(_adapter, "当前未检测到第三方扩展角色", "Note", true)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tools = _panel(_adapter, "Tile")
	_tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tools: VBoxContainer = _column(_tools, 6)
	_label(tools, "选中角色可直接勾选标签，也可复制提示词交给外部 AI，再点『粘贴导入 AI 回复』。", "Note", true)
	var copy: HFlowContainer = HFlowContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("h_separation", 7)
	copy.add_theme_constant_override("v_separation", 6)
	tools.add_child(copy)
	_counts = _label(copy, "", "Value")
	_button(copy, "一键复制 AI 适配提示词", _copy_prompt.bind(false)).tooltip_text = "仅当前角色"
	_button(copy, "复制全部未配置", _copy_prompt.bind(true))
	_import_toggle = _button(copy, "粘贴导入 AI 回复", _toggle_import, "Primary")
	_import_toggle.toggle_mode = true
	_import_toggle.tooltip_text = "原地展开或收起 AI 回复导入框"
	_import_panel = _panel(_adapter, "Tile")
	_import_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_import_panel.clip_contents = true
	_import_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var import_box: VBoxContainer = _column(_import_panel, 6)
	import_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var import_head: HFlowContainer = HFlowContainer.new()
	import_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_head.add_theme_constant_override("h_separation", 7)
	import_head.add_theme_constant_override("v_separation", 6)
	import_box.add_child(import_head)
	_label(import_head, "粘贴 AI 回复", "Heading")
	_button(import_head, "从剪贴板粘贴", _paste_clipboard)
	_button(import_head, "预览校验", _validate)
	_confirm = _button(import_head, "确认保存导入", _import_preview, "Primary")
	_button(import_head, "收起", _set_import_open.bind(false), "Quiet")
	_import_scroll = _scroll(import_box)
	var body := _column(_import_scroll, 6)
	_source = TextEdit.new()
	_source.placeholder_text = "在这里粘贴 AI 回复的 JSON…"
	_source.tooltip_text = "粘贴 AI 返回的 JSON 回复；预览只校验内容，确认保存后才会更新角色档案。"
	_source.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_source.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_source.custom_minimum_size.y = 92
	_source.text_changed.connect(_reset_preview)
	body.add_child(_source)
	_report = _label(body, "", "Note", true)
	_report.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_import_panel.hide()
	_columns = _row(_adapter, 12)
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.clip_contents = true
	_sidebar = _scroll(_columns)
	_sidebar.custom_minimum_size.x = 192
	_sidebar.size_flags_horizontal = Control.SIZE_FILL
	_list = _column(_sidebar, 7)
	var right_col: VBoxContainer = _column(_columns, 8)
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.clip_contents = true
	_editor = _scroll(right_col)
	_editor.custom_minimum_size.y = Defaults.UI_EDITOR_MIN_HEIGHT
	_editor.clip_contents = true
	var box: VBoxContainer = _column(_editor, 9)
	var details_panel: PanelContainer = _panel(box, "Tile")
	details_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_panel.clip_contents = true
	var details: VBoxContainer = _column(details_panel, 6)
	_name = _label(details, "", "Heading", true)
	_name.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_home = _label(details, "", "Note", true)
	_home.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_warning = _label(details, "", "Warning", true)
	_warning.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_label(details, "性格 / 兴趣", "Accent")
	_traits = HFlowContainer.new()
	_traits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(_traits)
	details.add_child(HSeparator.new())
	_label(details, "出行限制", "Accent")
	_label(details, "仅夜间出没 / 避开大街 / 仅限室内，勾选会限制出行时段或地点。", "Note", true)
	_domains = HFlowContainer.new()
	_domains.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(_domains)
	details.add_child(HSeparator.new())
	_label(details, "熟人关系", "Accent")
	_label(details, "双向互加后，更容易在彼此私室碰面，可不填。", "Note", true)
	_close_empty = _label(details, "暂未设置熟人", "Note", true)
	_close_chips = HFlowContainer.new()
	_close_chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(_close_chips)
	var add_row: HBoxContainer = _row(details, 6)
	add_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_filter = LineEdit.new()
	_close_filter.placeholder_text = "按中文名筛选…"
	_close_filter.clear_button_enabled = true
	_close_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_filter.custom_minimum_size.y = 32
	_close_filter.text_changed.connect(_on_close_filter_changed)
	add_row.add_child(_close_filter)
	_close_picker = OptionButton.new()
	_close_picker.clip_text = true
	_close_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_picker.custom_minimum_size.y = 32
	add_row.add_child(_close_picker)
	_close_add_btn = _button(add_row, "添加", _add_close_to)
	details.add_child(HSeparator.new())
	_label(details, "日常近况", "Accent")
	_label(details, "这是角色平时在忙的事，仅作聊天背景，不改事件卡，可不填。", "Note", true)
	_agenda_edit = TextEdit.new()
	_agenda_edit.placeholder_text = "每行一条（单条不超过 %d 字，最多 %d 条），例如：\n整理店里的旧书\n去雾之湖散步" % [
		Defaults.ADAPTER_AGENDA_MAX_LEN, Defaults.ADAPTER_AGENDA_MAX_ITEMS,
	]
	_agenda_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_agenda_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_agenda_edit.custom_minimum_size.y = Defaults.UI_EDITOR_MIN_HEIGHT
	details.add_child(_agenda_edit)
	var action_bar: PanelContainer = _panel(right_col, "ActionBar")
	action_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var actions: HBoxContainer = _row(action_bar)
	_button(actions, "还原默认", _restore_character, "Caution")
	_spacer(actions)
	_button(actions, "确认保存", _save_character, "Primary")
	_reset_preview()


func _toggle_import() -> void:
	_set_import_open(not _import_panel.visible)


func _set_import_open(open: bool) -> void:
	if _modal.visible and open != _import_panel.visible:
		_queue_layout()
		_restore_scroll.erase(_import_scroll)
		_remainders.erase(_import_scroll)
		_import_scroll.scroll_vertical = 0
	if is_instance_valid(_import_panel):
		_import_panel.visible = open
	if is_instance_valid(_import_toggle):
		_import_toggle.set_pressed_no_signal(open)
	if open and is_instance_valid(_source) and _import_panel.is_visible_in_tree():
		_source.grab_focus()


func _paste_clipboard() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_notify("当前环境不支持剪贴板。", true)
		return
	var text: String = DisplayServer.clipboard_get()
	if text.strip_edges().is_empty():
		_notify("剪贴板里没有可粘贴的文字。", true)
		return
	_source.text = text
	_reset_preview()
	_source.grab_focus()
	_notify("已从剪贴板粘贴，请点击『预览校验』。")


static func _strings(raw: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if raw is Array:
		for value: Variant in (raw as Array):
			if value is String:
				out.append(value)
	return out


func _clear_children(parent: Control) -> void:
	for node: Node in parent.get_children():
		_detach(node)


func refresh_adapter() -> void:
	if not is_instance_valid(_modal) or not _modal.visible:
		return
	var snapshot: Variant = _director.call("get_adapter_snapshot")
	if not snapshot is Dictionary:
		_notify("无法读取角色档案。", true)
		return
	var data: Dictionary = snapshot
	var previous := _selected.cid if _selected != null else ""
	_queue_layout()
	for area: ScrollContainer in [_editor, _sidebar]:
		if not _restore_scroll.has(area):
			_restore_scroll[area] = area.scroll_vertical
	_selected = null
	_roster.clear()
	_all_roster.clear()
	_roster_names.clear()
	var full_roster: Variant = data.get("roster")
	if full_roster is Array:
		for item: Variant in (full_roster as Array):
			if item is Dictionary:
				var entry: Dictionary = item
				var rcid := str(entry.get("char_id", "")).strip_edges()
				var rname := str(entry.get("name", rcid)).strip_edges()
				if rcid.is_empty():
					continue
				if rname.is_empty():
					rname = rcid
				_all_roster.append({ "char_id": rcid, "name": rname })
				_roster_names[rcid] = rname
	_clear_children(_list)
	_reset_preview()
	var rows: Variant = data.get("discovered")
	if rows is Array:
		for row: Variant in (rows as Array):
			if row is Dictionary:
				_add_character(row, previous)
	_empty.visible = _roster.is_empty()
	_tools.visible = not _empty.visible
	_columns.visible = not _empty.visible
	if _roster.is_empty():
		_restore_scroll.clear()
		_set_import_open(false)
		return
	var adapted: int = 0
	for person: Character in _roster:
		if person.status == "已自定义":
			adapted += 1
	_counts.text = "已发现 %d  ·  已适配 %d" % [_roster.size(), adapted]
	var raw: Variant = data.get("vocab")
	if raw is Dictionary:
		var vocab: Dictionary = raw
		_make_checks(_traits, _strings(vocab.get("trait_tags")))
		_make_checks(_domains, _strings(vocab.get("domain_tags")), DOMAIN_TAG_LABELS)
	var target: Character = _selected if _selected != null else _roster[0]
	var same_character: bool = not previous.is_empty() and target.cid == previous
	_select(target, not same_character)
	if not same_character:
		_sidebar.scroll_vertical = 0
		_restore_scroll.clear()


static func _domain_tag_label(tag: String) -> String:
	return str(DOMAIN_TAG_LABELS.get(tag, tag))


static func _domain_labels(tags: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for tag: String in tags:
		out.append(_domain_tag_label(tag))
	return out


func _add_character(row: Dictionary, previous: String) -> void:
	var who: Character = Character.new()
	who.cid = str(row.get("cid", ""))
	who.display = str(row.get("display", who.cid))
	who.status = str(row.get("status", ""))
	who.tags = _strings(row.get("tags"))
	who.domains = _strings(row.get("domain_tags"))
	who.close_to = _strings(row.get("close_to"))
	who.agenda = _strings(row.get("agenda"))
	var home_names := _strings(row.get("home_node_names"))
	if home_names.is_empty():
		home_names = _strings(row.get("home_nodes"))
	who.home = "、".join(home_names)
	who.home = "住处：" + (who.home if not who.home.is_empty() else "未指定")
	var warn_names := _strings(row.get("warning_names"))
	if warn_names.is_empty():
		warn_names = _strings(row.get("warnings"))
	who.warning = "、".join(warn_names)
	_roster.append(who)
	if who.cid == previous:
		_selected = who
	# 整行只保留一个点击目标。长名字与 ID 在右侧详情和悬停提示中完整显示。
	who.button = _button(_list, "", _select.bind(who), "Roster")
	who.button.tooltip_text = "%s（%s） · %s\n%s" % [who.display, who.cid, who.status, who.home]
	who.button.toggle_mode = true
	var body: VBoxContainer = _column(who.button, 4)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 11
	body.offset_right = -9
	body.offset_top = 8
	body.offset_bottom = -8
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title: HBoxContainer = _row(body, 4)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var display: Label = _label(title, who.display)
	display.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	display.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var kind: String = "Paused"
	if who.status == "已自定义":
		kind = "Online"
	elif who.status == "已禁用":
		kind = "Visiting"
	_label(title, who.status, kind)
	_label(body, who.cid, "Small").text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var home: Label = _label(body, who.home, "Note" if who.warning.is_empty() else "Warning")
	home.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.button.custom_minimum_size.y = body.get_combined_minimum_size().y + 16


func _make_checks(group: HFlowContainer, tags: PackedStringArray, labels: Dictionary = {}) -> void:
	_clear_children(group)
	for tag: String in tags:
		var check: CheckBox = CheckBox.new()
		check.set_meta("tag_key", tag)
		check.text = str(labels.get(tag, tag))
		group.add_child(check)


func _set_checks(group: HFlowContainer, tags: PackedStringArray) -> void:
	for node: Node in group.get_children():
		var check := node as CheckBox
		var key: String = str(check.get_meta("tag_key", check.text))
		check.set_pressed_no_signal(key in tags)


func _roster_display(cid: String) -> String:
	return str(_roster_names.get(cid, cid))


func _on_close_filter_changed(_text: String) -> void:
	_rebuild_close_picker()


func _render_close_to() -> void:
	_clear_children(_close_chips)
	_close_empty.visible = _close_to_draft.is_empty()
	_close_chips.visible = not _close_to_draft.is_empty()
	for cid: String in _close_to_draft:
		var label := _roster_display(cid)
		var chip: Button = _button(_close_chips, "%s ×" % label, _remove_close_to.bind(cid))
		chip.custom_minimum_size.y = 28
		chip.tooltip_text = "点击移除 %s（%s）" % [label, cid]
	_rebuild_close_picker()


func _rebuild_close_picker() -> void:
	_close_picker.clear()
	var filter_text := _close_filter.text.strip_edges().to_lower()
	var self_cid := _selected.cid if _selected != null else ""
	for entry: Dictionary in _all_roster:
		var cid := str(entry.get("char_id", ""))
		var cname := str(entry.get("name", cid))
		if cid.is_empty() or cid == self_cid or cid in _close_to_draft:
			continue
		if (not filter_text.is_empty()
				and not cname.to_lower().contains(filter_text)
				and not cid.to_lower().contains(filter_text)):
			continue
		var idx := _close_picker.item_count
		_close_picker.add_item(cname, idx)
		_close_picker.set_item_metadata(idx, cid)
	if _close_picker.item_count == 0:
		_close_picker.add_item("无可选角色")
		_close_picker.set_item_metadata(0, "")
		_close_picker.disabled = true
		_close_add_btn.disabled = true
	else:
		_close_picker.disabled = false
		_close_add_btn.disabled = false
		_close_picker.select(0)


func _add_close_to() -> void:
	if _selected == null or _close_picker.item_count == 0:
		return
	var cid := str(_close_picker.get_item_metadata(_close_picker.selected))
	if cid.is_empty() or cid == _selected.cid or cid in _close_to_draft:
		return
	_close_to_draft.append(cid)
	_render_close_to()


func _remove_close_to(cid: String) -> void:
	_close_to_draft.erase(cid)
	_render_close_to()


func _select(who: Character, reset_scroll: bool = true) -> void:
	if reset_scroll and who == _selected:
		who.button.set_pressed_no_signal(true)
		return
	if reset_scroll:
		_restore_scroll.erase(_editor)
		_remainders.erase(_editor)
		_queue_layout()
	_selected = who
	for item: Character in _roster:
		item.button.set_pressed_no_signal(item == who)
	_name.text = "%s（%s） · %s" % [who.display, who.cid, who.status]
	_home.text = who.home
	_warning.visible = not who.warning.is_empty()
	_warning.text = "未注册的住处节点：" + who.warning
	_set_checks(_traits, who.tags)
	_set_checks(_domains, who.domains)
	_close_to_draft.clear()
	for cid: String in who.close_to:
		if cid != who.cid and cid not in _close_to_draft:
			_close_to_draft.append(cid)
	_close_filter.text = ""
	_render_close_to()
	_agenda_edit.scroll_vertical = 0
	_agenda_edit.text = "\n".join(who.agenda)
	if reset_scroll:
		_editor.scroll_vertical = 0


func _set_follow_focus(enabled: bool) -> void:
	for area: ScrollContainer in _areas:
		area.follow_focus = enabled


# 只在重排期间暂存输入。下一帧 Container 排版完成后先恢复，再按新坐标分流。
func _queue_layout() -> void:
	var frame := _modal.get_tree().process_frame
	if not frame.is_connected(_finish_layout):
		frame.connect(_finish_layout, CONNECT_ONE_SHOT)


func _cancel_layout() -> void:
	if _modal.is_inside_tree():
		var frame := _modal.get_tree().process_frame
		if frame.is_connected(_finish_layout):
			frame.disconnect(_finish_layout)
	_pending_wheels.clear()
	_restore_scroll.clear()
	_remainders.clear()


func _finish_layout() -> void:
	for area: ScrollContainer in _restore_scroll:
		area.scroll_vertical = _restore_scroll[area]
	_restore_scroll.clear()
	for wheel: InputEventMouseButton in _pending_wheels:
		_route_wheel(wheel, true)
	_pending_wheels.clear()


func _modal_input(event: InputEvent) -> void:
	if not event.is_pressed() or _close_picker.get_popup().visible:
		return
	var viewport := _modal.get_viewport()
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.keycode == KEY_ESCAPE:
			viewport.set_input_as_handled()
			_close()
		elif key.keycode in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			_set_follow_focus(true)
		return
	var mb := event as InputEventMouseButton
	if not is_point_in_mod_popup(mb.position) or _covered_by_popup(mb.position):
		return
	_set_follow_focus(false)
	if mb.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	if _modal.get_tree().process_frame.is_connected(_finish_layout):
		_pending_wheels.append(mb.duplicate() as InputEventMouseButton)
	elif not _route_wheel(mb):
		return
	viewport.set_input_as_handled()


func _covered_by_popup(pt: Vector2) -> bool:
	var hover := _modal.get_viewport().gui_get_hovered_control()
	if hover == null or _modal.is_ancestor_of(hover) or not hover.get_global_rect().has_point(pt):
		return false
	var layer := hover.get_canvas_layer_node()
	return layer != null and layer.layer >= _modal.layer


# 按事件坐标而非焦点裁决。先命中可视外框，避免选到被裁切的文本或隐藏页。
func _route_wheel(mb: InputEventMouseButton, deferred: bool = false) -> bool:
	var down := mb.button_index == MOUSE_BUTTON_WHEEL_DOWN
	var delta := Defaults.UI_WHEEL_STEP * (mb.factor if mb.factor > 0 else 1.0) * (1 if down else -1)
	for area: ScrollContainer in _areas:
		var bounds := _import_panel if area == _import_scroll else area as Control
		if not area.is_visible_in_tree() or not bounds.get_global_rect().has_point(mb.position):
			continue
		for edit: TextEdit in [_agenda_edit, _source]:
			if not area.get_global_rect().has_point(mb.position) or not area.is_ancestor_of(edit):
				continue
			if not edit.get_global_rect().has_point(mb.position):
				continue
			var bar := edit.get_v_scroll_bar()
			var limit := bar.max_value - bar.page
			if bar.visible and (bar.value < limit if down else bar.value > bar.min_value):
				if not deferred and bool(_director.call("framework_passes_wheel", mb.position)):
					return false
				# 重排回放或护盾未命中：不让桥抢走滚轮，按文本框的行单位滚动。
				edit.scroll_vertical += delta / edit.get_line_height()
				return true
		var pixels: float = delta + _remainders.get(area, 0.0)
		_remainders[area] = pixels - int(pixels)
		area.scroll_vertical += int(pixels)
		break
	# 卡片空白、遮罩和最外层边界只阻挡后台，不移动其他栏。
	return true


func _checked(group: HFlowContainer) -> Array[String]:
	var tags: Array[String] = []
	for node: Node in group.get_children():
		var check := node as CheckBox
		if check.button_pressed:
			tags.append(str(check.get_meta("tag_key", check.text)))
	return tags


func _save_character() -> void:
	var agenda_lines: Array[String] = []
	var normalized := _agenda_edit.text.replace("\r\n", "\n").replace("\r", "\n")
	for raw_line: String in normalized.split("\n"):
		var line := raw_line.strip_edges()
		if line.is_empty():
			continue
		if line.length() > Defaults.ADAPTER_AGENDA_MAX_LEN:
			_notify("日常近况单条不能超过 %d 字（当前：%s…）" % [Defaults.ADAPTER_AGENDA_MAX_LEN, line.left(12)], true)
			return
		if line not in agenda_lines:
			agenda_lines.append(line)
	if agenda_lines.size() > Defaults.ADAPTER_AGENDA_MAX_ITEMS:
		_notify(
			"日常近况最多保留 %d 条（当前 %d 条），请删减后再保存。" % [
				Defaults.ADAPTER_AGENDA_MAX_ITEMS, agenda_lines.size(),
			],
			true,
		)
		return
	var patch := {
		"tags": _checked(_traits),
		"domain_tags": _checked(_domains),
		"close_to": _close_to_draft.duplicate(),
		"agenda": agenda_lines,
	}
	if _success(_director.call("save_character_overrides", { _selected.cid: patch })):
		_notify("已保存角色档案。")


func _restore_character() -> void:
	if _success(_director.call("clear_character_override", _selected.cid)):
		_notify("已还原该角色的默认档案。")


func _copy_prompt(all_pending: bool) -> void:
	var targets: Array = [] if all_pending else [_selected.cid]
	var prompt: Variant = _director.call("build_adapter_prompt", targets)
	if not prompt is String or str(prompt).is_empty():
		_notify("没有符合条件的角色。", true)
	elif not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_notify("当前环境不支持剪贴板。", true)
	else:
		DisplayServer.clipboard_set(prompt)
		_notify("已复制全部未配置角色的适配提示词。" if all_pending else "已复制当前角色的适配提示词。")


func _reset_preview() -> void:
	_restore_scroll.erase(_import_scroll)
	_preview.clear()
	_preview_text = ""
	_confirm.disabled = true
	_report.text = ""
	_report.hide()


func _validate() -> void:
	_reset_preview()
	var raw: Variant = _director.call("preview_adapter_import", _source.text)
	if not raw is Dictionary:
		_notify("未收到预览结果。", true)
		return
	var result: Dictionary = raw
	var messages := PackedStringArray()
	var rows: Variant = result.get("characters")
	if is_same(result.get("ok"), true) and rows is Dictionary:
		var patches: Dictionary = rows
		for cid: Variant in patches:
			if cid is String and patches[cid] is Dictionary:
				messages.append(_preview_line(cid, patches[cid]))
	else:
		messages.append(str(result.get("error", "无可导入的角色。")))
	var ids := _strings(result.get("dropped_cids"))
	var tags := _strings(result.get("dropped_tags"))
	if not ids.is_empty():
		messages.append("无效 ID：" + "、".join(ids))
	if not tags.is_empty():
		messages.append("已过滤标签：" + "、".join(tags))
	messages.append_array(_strings(result.get("warnings")))
	_report.text = "\n".join(messages)
	_report.theme_type_variation = "Notice" if messages.size() > _preview.size() else "Success"
	_report.show()
	if _import_panel.is_visible_in_tree():
		_queue_layout()
		_restore_scroll[_import_scroll] = int(_source.size.y)
	_confirm.disabled = _preview.is_empty()
	_preview_text = _source.text if not _confirm.disabled else ""


func _preview_line(cid: String, row: Dictionary) -> String:
	var patch := Patch.new()
	patch.cid = cid
	patch.has_tags = row.get("tags") is Array
	patch.has_domains = row.get("domain_tags") is Array
	patch.has_close_to = row.get("close_to") is Array
	patch.has_agenda = row.get("agenda") is Array
	patch.tags = _strings(row.get("tags"))
	patch.domains = _strings(row.get("domain_tags"))
	patch.close_to = _strings(row.get("close_to"))
	patch.agenda = _strings(row.get("agenda"))
	_preview.append(patch)
	var fields := PackedStringArray()
	if patch.has_tags:
		fields.append("性格：" + ("、".join(patch.tags) if not patch.tags.is_empty() else "清空"))
	if patch.has_domains:
		var shown := _domain_labels(patch.domains)
		fields.append("出行限制：" + ("、".join(shown) if not shown.is_empty() else "清空"))
	if patch.has_close_to:
		var close_names := PackedStringArray()
		for target_cid: String in patch.close_to:
			close_names.append(_roster_display(target_cid))
		fields.append("熟人：" + ("、".join(close_names) if not close_names.is_empty() else "清空"))
	if patch.has_agenda:
		fields.append("日常近况：" + (" / ".join(patch.agenda) if not patch.agenda.is_empty() else "清空"))
	var display := _roster_display(cid)
	var header := "%s（%s）" % [display, cid] if display != cid else cid
	return header + " · " + "；".join(fields)


func _import_preview() -> void:
	if _confirm.disabled or _preview.is_empty():
		return
	if _source.text != _preview_text:
		_reset_preview()
		_notify("内容已修改，请重新预览。", true)
		return
	var patches := {}
	for patch: Patch in _preview:
		var fields := {}
		if patch.has_tags:
			fields["tags"] = Array(patch.tags)
		if patch.has_domains:
			fields["domain_tags"] = Array(patch.domains)
		if patch.has_close_to:
			fields["close_to"] = Array(patch.close_to)
		if patch.has_agenda:
			fields["agenda"] = Array(patch.agenda)
		patches[patch.cid] = fields
	if _success(_director.call("save_character_overrides", patches)):
		_source.clear()
		_reset_preview()
		_notify("已导入 %d 位角色的档案。" % patches.size())


func _mk_sb(
	bg: Color, bdr: Color, bw: int = 1, radius: int = 6,
	pad_x: int = 8, pad_y: int = 4, left_bw: int = -1,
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


func _focus(radius: int = 6) -> StyleBoxFlat:
	# 焦点在控件内容上层绘制，只画一圈细金边，保留键盘导航提示。
	var outline: StyleBoxFlat = _mk_sb(Color.TRANSPARENT, _pal.info_accent, 1, radius, 0, 0)
	outline.draw_center = false
	return outline


func _chinese_font(host: Control) -> Font:
	var fonts: Array[Font] = [
		host.get_theme_font("font"), host.get_theme_font("font", "Label"),
		host.get_theme_default_font(), host.get_theme_font("font", "Button"),
	]
	for font: Font in fonts:
		if font != null and font != ThemeDB.fallback_font and font.has_char("幻".unicode_at(0)):
			return font
	return null


func _host_font() -> Font:
	# 弹窗和侧栏不在同一 Control 继承链。兼容仅给原生入口单独设置字体的宿主。
	if not is_instance_valid(_entry):
		return ThemeDB.fallback_font
	var panel: Node = _entry.get_parent()
	var node: Node = panel
	var font: Font
	while node != null:
		if node is Control:
			font = _chinese_font(node)
			if font != null:
				return font
		node = node.get_parent()
	for child: Node in panel.get_children():
		if child is Control and child != _entry:
			font = _chinese_font(child)
			if font != null:
				return font
	return ThemeDB.fallback_font


func _apply_theme() -> void:
	var paper: bool = is_same(_director.call("uses_paper_theme"), true)
	var font: Font = _host_font()
	if _pal != null and _pal.paper == paper and _card.theme.default_font == font:
		return
	_pal = Palette.new(paper)
	_entry_state = ""
	var theme: Theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 15
	_theme_surfaces(theme)
	_theme_buttons(theme)
	_theme_inputs(theme)
	_theme_slider(theme)
	_card.theme = theme


func _theme_surfaces(theme: Theme) -> void:
	var p: Palette = _pal
	var frame: StyleBoxFlat = _mk_sb(p.card_bg, p.border, 1, 14, 18, 14)
	frame.shadow_size = 14
	frame.shadow_offset = Vector2(0, 4)
	frame.shadow_color = Color("100D1F66")
	theme.set_stylebox("panel", "PanelContainer", frame)
	for kind: String in ["Tile", "Track", "ActionBar", "LiveOnline", "LivePaused", "LiveVisiting"]:
		theme.set_type_variation(kind, "PanelContainer")
	theme.set_stylebox("panel", "Tile", _mk_sb(p.sub_bg, p.border_soft, 1, 8, 14, 9))
	theme.set_stylebox("panel", "Track", _mk_sb(p.seg_bg, p.border_soft, 1, 9, 3, 3))
	theme.set_stylebox("panel", "ActionBar", _mk_sb(p.seg_bg, p.border_soft, 1, 9, 10, 7))
	for state: String in ["Online", "Paused", "Visiting"]:
		theme.set_stylebox("panel", "Live" + state, _mk_sb(p.sub_bg, p.stripe(state), 1, 8, 12, 9, 3))
	theme.set_stylebox("separator", "HSeparator", _mk_sb(p.divider, Color.TRANSPARENT, 0, 0, 0, 0))
	theme.set_constant("separation", "HSeparator", 1)
	theme.set_color("font_color", "Label", p.fg_main)
	_text_style(theme, "Title", p.fg_main, 23)
	_text_style(theme, "Heading", p.fg_main, 16)
	_text_style(theme, "Accent", p.accent, 15)
	_text_style(theme, "Note", p.fg_muted, 14)
	_text_style(theme, "Small", p.fg_muted, 13)
	_text_style(theme, "Ready", p.ok_fg, 15)
	_text_style(theme, "Warning", p.info_fg, 14, _mk_sb(p.info_bg, p.info_accent, 1, 5, 6, 3))
	_text_style(theme, "Value", p.accent, 15, _mk_sb(p.seg_bg, p.border_soft, 1, 13, 10, 3))
	_text_style(theme, "Online", p.ok_fg, 13, _mk_sb(p.ok_bg, p.ok_accent, 1, 12, 7, 3))
	_text_style(theme, "Paused", p.btn_off_fg, 13, _mk_sb(p.btn_off_bg, p.border, 1, 12, 7, 3))
	_text_style(theme, "Visiting", p.warn_fg, 13, _mk_sb(p.warn_bg, p.warn_accent, 1, 12, 7, 3))
	_text_style(theme, "Success", p.ok_fg, 14, _mk_sb(p.ok_bg, p.ok_accent, 1, 7, 12, 6, 3))
	_text_style(theme, "Notice", p.info_fg, 14, _mk_sb(p.info_bg, p.info_accent, 1, 7, 12, 6, 3))


func _text_style(theme: Theme, kind: String, ink: Color, size: int, bg: StyleBoxFlat = null) -> void:
	theme.set_type_variation(kind, "Label")
	theme.set_font_size("font_size", kind, size)
	theme.set_color("font_color", kind, ink)
	if bg != null:
		theme.set_stylebox("normal", kind, bg)


func _style_entry(state: String) -> void:
	if _entry_state == state:
		return
	_entry_state = state
	var p: Palette = _pal
	var edge: Color = p.stripe(state)
	var fill: Color = p.sub_bg.lerp(edge, 0.05)
	_entry.begin_bulk_theme_override()
	_entry.add_theme_stylebox_override("normal", _mk_sb(fill, edge, 1, 7, 7, 5, 3))
	_entry.add_theme_stylebox_override("hover", _mk_sb(fill.lerp(edge, 0.12), edge, 1, 7, 7, 5, 3))
	var down: StyleBoxFlat = _mk_sb(fill.lerp(edge, 0.24), edge, 1, 7, 7, 5, 3)
	_entry.add_theme_stylebox_override("pressed", down)
	_entry.add_theme_stylebox_override("hover_pressed", down)
	_entry.add_theme_stylebox_override("disabled", _mk_sb(p.disabled_bg, p.disabled_bdr, 1, 7, 7, 5, 3))
	_entry.add_theme_stylebox_override("focus", _focus(7))
	for key: String in [
		"font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color",
	]:
		_entry.add_theme_color_override(key, p.fg_main)
	_entry.add_theme_color_override("font_disabled_color", p.disabled_fg)
	if _card.theme.default_font != null:
		_entry.add_theme_font_override("font", _card.theme.default_font)
	_entry.end_bulk_theme_override()


func _theme_buttons(theme: Theme) -> void:
	var p: Palette = _pal
	var normal: StyleBoxFlat = _mk_sb(p.sub_bg, p.border, 1, 6, 12, 5)
	var hover: StyleBoxFlat = _mk_sb(p.btn_off_hov, p.seg_sel_bdr, 1, 6, 12, 5)
	var selected: StyleBoxFlat = _mk_sb(p.seg_sel_bg, p.seg_sel_bdr, 1, 6, 12, 5)
	var clear: StyleBoxFlat = _mk_sb(Color.TRANSPARENT, Color.TRANSPARENT, 0, 6, 12, 5)
	var hint: StyleBoxFlat = _mk_sb(p.header_hov, p.border_soft, 1, 6, 12, 5)
	for kind: String in ["Primary", "Quiet", "Caution", "Segment", "Power", "Roster"]:
		theme.set_type_variation(kind, "Button")
	for kind: String in ["Button", "OptionButton"]:
		_states(theme, kind, normal, hover, selected, p.fg_main, p.seg_sel_fg)
	for kind: String in ["Quiet", "Segment"]:
		_states(theme, kind, clear, hint, selected, p.fg_muted, p.seg_sel_fg)
		theme.set_color("font_hover_color", kind, p.fg_main)
	_states(theme, "Primary",
		_mk_sb(p.accent, p.accent, 1, 7, 16, 6),
		_mk_sb(p.accent.lerp(p.fg_main, 0.15), p.accent, 1, 7, 16, 6),
		_mk_sb(p.accent.lerp(p.on_accent, 0.14), p.accent, 1, 7, 16, 6), p.on_accent, p.on_accent)
	_states(theme, "Caution",
		_mk_sb(p.warn_bg, p.warn_accent, 1, 6, 10, 5),
		_mk_sb(p.warn_bg_hov, p.warn_accent, 1, 6, 10, 5),
		_mk_sb(p.warn_bg_press, p.warn_accent, 1, 6, 10, 5), p.warn_fg, p.warn_fg)
	_states(theme, "Power",
		_mk_sb(p.btn_off_bg, p.paused_accent), _mk_sb(p.btn_off_hov, p.border),
		_mk_sb(p.ok_bg, p.ok_accent), p.btn_off_fg, p.ok_fg)
	theme.set_stylebox("hover_pressed", "Power", _mk_sb(p.ok_bg_hov, p.ok_accent))
	_states(theme, "Roster",
		_mk_sb(p.sub_bg, p.border_soft, 1, 8), _mk_sb(p.header_hov, p.border, 1, 8),
		_mk_sb(p.sub_bg.lerp(p.seg_sel_bdr, 0.12), p.seg_sel_bdr, 1, 8, 8, 4, 3), p.fg_main, p.fg_main)
	_states(theme, "CheckBox",
		_mk_sb(p.seg_bg, p.border_soft, 1, 6, 7, 4), _mk_sb(p.header_hov, p.border, 1, 6, 7, 4),
		_mk_sb(p.seg_sel_bg, p.seg_sel_bdr, 1, 6, 7, 4), p.fg_main, p.seg_sel_fg)
	theme.set_font_size("font_size", "CheckBox", 14)
	theme.set_constant("h_separation", "CheckBox", 6)
	theme.set_constant("h_separation", "HFlowContainer", 6)
	theme.set_constant("v_separation", "HFlowContainer", 6)
	for kind: String in ["TabBar", "TabContainer"]:
		_states(theme, kind, clear, hint, selected, p.fg_muted, p.seg_sel_fg)
		theme.set_stylebox("tab_unselected", kind, clear)
		theme.set_stylebox("tab_hovered", kind, hint)
		theme.set_stylebox("tab_selected", kind, selected)
		theme.set_stylebox("tab_disabled", kind, theme.get_stylebox("disabled", kind))
		theme.set_stylebox("tab_focus", kind, _focus())
		theme.set_stylebox("panel", kind, normal)
		theme.set_color("font_unselected_color", kind, p.fg_muted)
		theme.set_color("font_hovered_color", kind, p.fg_main)
		theme.set_color("font_selected_color", kind, p.seg_sel_fg)


func _states(
	theme: Theme, kind: String, normal: StyleBoxFlat, hover: StyleBoxFlat,
	pressed: StyleBoxFlat, ink: Color, active: Color,
) -> void:
	var off: StyleBoxFlat = _mk_sb(_pal.disabled_bg, _pal.disabled_bdr, 1, normal.corner_radius_top_left,
		int(normal.content_margin_left), int(normal.content_margin_top))
	theme.set_stylebox("normal", kind, normal)
	theme.set_stylebox("hover", kind, hover)
	theme.set_stylebox("pressed", kind, pressed)
	theme.set_stylebox("hover_pressed", kind, pressed)
	theme.set_stylebox("disabled", kind, off)
	theme.set_stylebox("focus", kind, _focus(normal.corner_radius_top_left))
	theme.set_color("font_color", kind, ink)
	theme.set_color("font_hover_color", kind, ink)
	theme.set_color("font_focus_color", kind, ink)
	theme.set_color("font_pressed_color", kind, active)
	theme.set_color("font_hover_pressed_color", kind, active)
	theme.set_color("font_disabled_color", kind, _pal.disabled_fg)


func _theme_inputs(theme: Theme) -> void:
	var p: Palette = _pal
	var field: StyleBoxFlat = _mk_sb(p.seg_bg, p.border, 1, 7, 11, 9)
	var over: StyleBoxFlat = _mk_sb(p.seg_bg, p.info_accent, 1, 7, 11, 9)
	for kind: String in ["LineEdit", "TextEdit"]:
		_states(theme, kind, field, over, over, p.fg_main, p.fg_main)
		theme.set_stylebox("read_only", kind, theme.get_stylebox("disabled", kind))
		theme.set_color("font_readonly_color", kind, p.fg_muted)
		theme.set_color("font_placeholder_color", kind, p.fg_muted)
		theme.set_color("caret_color", kind, p.accent)
		theme.set_color("selection_color", kind, p.seg_sel_bg)
		theme.set_color("font_selected_color", kind, p.seg_sel_fg)
	for kind: String in ["VScrollBar", "HScrollBar"]:
		var track: StyleBoxFlat = _mk_sb(p.seg_bg, Color.TRANSPARENT, 0, 5, 5, 5)
		theme.set_stylebox("scroll", kind, track)
		theme.set_stylebox("scroll_focus", kind, track)
		theme.set_stylebox("grabber", kind, _mk_sb(p.border, Color.TRANSPARENT, 0, 5, 4, 4))
		theme.set_stylebox("grabber_highlight", kind, _mk_sb(p.fg_muted, Color.TRANSPARENT, 0, 5, 4, 4))
		theme.set_stylebox("grabber_pressed", kind, _mk_sb(p.accent, Color.TRANSPARENT, 0, 5, 4, 4))
	theme.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	theme.set_stylebox("panel", "TooltipPanel", _mk_sb(p.sub_bg, p.border, 1, 6, 9, 6))
	theme.set_color("font_color", "TooltipLabel", p.fg_main)
	theme.set_icon("unchecked", "CheckBox", _mark(p.seg_bg, p.fg_muted, false))
	theme.set_icon("checked", "CheckBox", _mark(p.seg_sel_fg, p.seg_sel_bg, true))
	theme.set_icon("unchecked_disabled", "CheckBox", _mark(p.disabled_bg, p.disabled_fg, false))
	theme.set_icon("checked_disabled", "CheckBox", _mark(p.disabled_bg, p.disabled_fg, true))


func _theme_slider(theme: Theme) -> void:
	var p: Palette = _pal
	var track: StyleBoxFlat = _mk_sb(p.border_soft, Color.TRANSPARENT, 0, 3, 0, 3)
	var fill: StyleBoxFlat = _mk_sb(p.accent, Color.TRANSPARENT, 0, 3, 0, 3)
	var over: StyleBoxFlat = _mk_sb(p.accent.lerp(p.fg_main, 0.2), Color.TRANSPARENT, 0, 3, 0, 3)
	_states(theme, "HSlider", track, over, fill, p.fg_main, p.accent)
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", over)
	theme.set_icon("grabber", "HSlider", _mark(p.accent, p.sub_bg, false, 8.0))
	theme.set_icon("grabber_highlight", "HSlider", _mark(p.accent, p.fg_main, false, 9.5))
	theme.set_icon("grabber_disabled", "HSlider", _mark(p.disabled_fg, p.disabled_bg, false, 8.0))


## 用像素中心到圆角矩形的距离做抗锯齿。只在换肤时生成，滑块三态保持相同画布尺寸。
func _mark(fill: Color, ink: Color, tick: bool, radius: float = 0.0) -> ImageTexture:
	var knob: bool = radius > 0.0
	var size: int = 22 if knob else 16
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = radius if knob else 7.5
	var corner: float = 6.0 if knob else 3.5
	for y: int in size:
		for x: int in size:
			var point: Vector2 = Vector2(x, y) - Vector2.ONE * (size - 1) * 0.5
			var q: Vector2 = point.abs() - Vector2.ONE * (half - corner)
			var d: float = q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - corner
			var color: Color = fill.lerp(ink, smoothstep(-2.0, -0.8, d))
			if tick:
				var a: Vector2 = Geometry2D.get_closest_point_to_segment(point, Vector2(-4, 0), Vector2(-1, 3))
				var b: Vector2 = Geometry2D.get_closest_point_to_segment(point, Vector2(-1, 3), Vector2(4, -3))
				color = fill.lerp(ink, 1.0 - smoothstep(0.5, 1.5, minf(point.distance_to(a), point.distance_to(b))))
			color.a = 1.0 - smoothstep(-0.5, 0.5, d)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)
