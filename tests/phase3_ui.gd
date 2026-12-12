extends "res://tests/phase3_backend.gd"
## 只替代宿主；点击、布局、样式与回写均运行生产脚本。

class SkinBridge extends Node:
	var _ui_preset: Dictionary = {"colors": {"paper_bg": "#F8F0DF", "text_main": "#2A1E16"}}
	var _ui_preset_sig: String = JSON.stringify(_ui_preset)

var card: Panel
var ui: RefCounted

func _run() -> void:
	OS.add_logger(diagnostics)
	var version := Engine.get_version_info()
	check([version.major, version.minor, version.patch] == [4, 7, 2] and version.status == "stable", "必须用稳定版 Godot 4.7.2")
	suite_dir = "res://build/phase3/ui-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.size = Vector2i(720, 540)
	main = Stage.new()
	root.add_child(main)
	current_scene = main
	main._portrait_row = HBoxContainer.new()
	main.add_child(main._portrait_row)
	right = VBoxContainer.new()
	right.name = "RightPanel"
	right.size = Vector2(210, 480)
	main.add_child(right)
	var native_button := Button.new()
	native_button.text = "原生侧栏入口"
	right.add_child(native_button)
	fresh()
	world.scene_presence_overrides = GS_OTHER.duplicate(true)
	schedule.write_gs = true
	world.active_portraits = GS_PORTRAITS.duplicate()
	main._last_portraits = STAGE_PORTRAITS.duplicate()
	force()
	await mount()
	card = right.get_node_or_null("GensokyoDirectorCard") as Panel
	check(card != null and card.get_class() == "Panel" and card.clip_contents and card.get_parent() == right, "剪裁根 Panel 只挂 RightPanel")
	ui = director.get("_ui") if card != null else null
	if ui != null:
		check(right.get_child_count() == 2 and right.get_child(0) == native_button, "保留原生入口与追加顺序")
		await process_frame
		controls()
		await visitor_and_visibility()
		await layout_and_lifecycle(native_button)
		await skin_and_sidebar_restyle()
		stale_right_panel_property()
	else:
		check(false, "生产 UI 没有挂载")
	check(seen_groups == 5, "所有 UI 测试组均执行到末尾")
	check(diagnostics.errors == 0, "运行期间无加载、解析或运行错误")
	OS.remove_logger(diagnostics)
	print("Phase 3 UI: %d groups, %d checks, %d failures" % [seen_groups, checks, failures])
	quit(0 if failures == 0 else 1)

func controls() -> void:
	var master: Button = ui.get("_master_btn")
	var buttons: Dictionary = ui.get("_freq_btns")
	var count: Label = ui.get("_count_val_lbl")
	var status: Label = ui.get("_next_val_lbl")
	var clear: Button = ui.get("_clear_btn")
	var real: Dictionary = director.get_ui_snapshot()
	for example: Array in [[false,false,2,true,3,"--"],[true,false,2,true,3,"访客在场"],
		[true,false,2,false,3,"已暂停"],[true,true,2,false,3,"今日已满"],
		[true,true,0,false,3,"余 3 回合"],[true,true,0,false,0,"就绪"]]:
		ui.sync_ui(main, real.merged({"character_created":example[0],"enabled":example[1],"today_count":example[2],
			"daily_cap":2,"has_active_visitors":example[3],"cooldown_remaining_turns":example[4]}, true))
		check(status.text == example[5], "可见状态及优先级：" + example[5])
	ui.sync_ui(main, real)
	check(card.is_visible_in_tree() and card.size.x == 210 and card.custom_minimum_size.x == 0.0, "210 像素侧栏不被面板撑宽")
	check(card.is_ancestor_of(count) and card.is_ancestor_of(status) and count.is_visible_in_tree() and status.is_visible_in_tree(), "次数与状态由面板内可见的只读 Label 显示")
	check(master.text == "已启用" and status.text == "就绪" and count.text == "0 / 2", "首挂显示真实就绪与默认额度")
	check(clear.disabled and clear.text == "清空临时在场", "空来访栏清场按钮置灰")
	var empty_state: String = FileAccess.get_file_as_string(filename("state.json"))
	emit_click(clear)
	var feedback: PanelContainer = ui.get("_feedback_panel")
	check(not feedback.visible and main.refreshes == 0 and FileAccess.get_file_as_string(filename("state.json")) == empty_state, "实际点击置灰按钮不会清场或反馈")
	for preset: Array in [["low", "低", 1], ["high", "高", 3], ["medium", "中", 2]]:
		var button: Button = buttons[preset[0]]
		check(button.text == preset[1] and button.tooltip_text.contains("每日上限 %d 次" % preset[2]), "频率控件保留标签与说明：" + preset[0])
		emit_click(button)
		check(config_options().frequency == preset[0] and root.get_meta("_gensokyo_director_cfg").frequency == preset[0] and director.call("get_ui_snapshot").frequency == preset[0], "点击频率写盘、更新 meta 和快照：" + preset[0])
		check(count.text == "0 / %d" % preset[2] and status.text == ("余 3 回合" if preset[0] == "low" else "就绪"), "切换频率立即反映新日门槛与额度：" + preset[0])
	group("右侧挂载、就绪、置灰按钮与低中高频率")

func visitor_and_visibility() -> void:
	var master: Button = ui.get("_master_btn")
	var clear: Button = ui.get("_clear_btn")
	var count: Label = ui.get("_count_val_lbl")
	var status: Label = ui.get("_next_val_lbl")
	var badge: Label = ui.get("_header_badge_lbl")
	var visitor: Label = ui.get("_visitor_lbl")
	var feedback: Label = ui.get("_feedback_lbl")
	turn()
	check(schedule.arrivals == [[CID]] and world.scene_presence_overrides.has(CID) and schedule.scene_presence_overrides.has(CID), "真实回合在两张覆盖表迎来导演来访者")
	check(visitor.is_visible_in_tree() and visitor.text == "临时来访：射命丸文" and badge.text == "访·射命丸文", "到场立即显示来访名牌及角标")
	check(not clear.disabled and clear.text == "清空临时在场（1）" and count.text == "1 / 2" and status.text == "访客在场", "到场立即解锁清场并显示访客在场和次数")
	world.time_mins += 1
	director.call("_monitor")
	check(status.text == "访客在场", "仅推进游戏分钟不改变回合制状态")
	check(director.call("set_frequency", "low") and count.text == "1 / 1" and status.text == "访客在场", "外部设置档位也立即刷新，日上限只由计数显示，不掩盖在场状态")
	check(director.call("set_frequency", "medium") and count.text == "1 / 2" and status.text == "访客在场", "恢复档位时额度和在场状态独立")
	# 模拟名单锁与主场景已经把来访者画上舞台。
	world.active_portraits[CID] = "正常"
	main._last_portraits[CID] = "惊讶"
	await process_frame
	emit_click(master)
	check(config_options().enabled == false and root.get_meta("_gensokyo_director_cfg").enabled == false, "实际点击总开关持久暂停并同步 meta")
	check(card.is_visible_in_tree() and master.text == "已暂停" and status.text == "访客在场" and not clear.disabled, "暂停只改变状态，不藏面板，也不锁清场")
	director.call("set_external_hide_ui", true)
	check(not card.is_visible_in_tree(), "外部隐藏同步生效，不等下一帧或轮询")
	director.call("set_external_hide_ui", false)
	check(card.is_visible_in_tree(), "取消外部隐藏后恢复暂停面板")
	bus.disabled = true
	director.call("_monitor")
	check(not card.is_visible_in_tree(), "仅框架禁用标记变化，轮询也能隐藏")
	bus.disabled = false
	director.call("_monitor")
	check(card.is_visible_in_tree(), "轮询恢复后不改变暂停状态")
	# 绘卷 F12 先停用 _process，再向 MOD 下发可见性。
	bus.disabled = true
	director.set_process(false)
	director.call("set_external_hide_ui", true)
	check(not card.is_visible_in_tree(), "F12 在停止 _process 后仍立即隐藏")
	director.call("set_external_hide_ui", false)
	check(not card.is_visible_in_tree() and not director.call("get_ui_snapshot").f12_enabled, "即使外部取消隐藏，F12 禁用仍优先")
	bus.disabled = false
	director.set_process(true)
	director.call("set_external_hide_ui", false)
	check(card.is_visible_in_tree() and not clear.disabled, "F12 恢复后保留暂停及待清来访")
	await process_frame
	emit_click(clear)
	check(world.scene_presence_overrides == GS_OTHER and schedule.scene_presence_overrides == SM_OTHER, "暂停时点击只移除两张表中的导演来访者")
	check(world.active_portraits == GS_PORTRAITS and main._last_portraits == STAGE_PORTRAITS, "只清导演立绘，保留非导演 NPC")
	check(main.refreshes == 1 and main.rendered_portraits == STAGE_PORTRAITS and main.active_at_refresh == GS_PORTRAITS, "清场后立即调用舞台刷新且只调用一次")
	check(slot().visitors.is_empty() and records()[0].has("left") and clear.disabled and not visitor.is_visible_in_tree() and status.text == "已暂停", "清场写盘，立即禁用按钮、隐藏名牌并恢复暂停态")
	check(feedback.is_visible_in_tree() and feedback.text == "已请离：射命丸文" and badge.text == "已暂停", "显示清场内联反馈并恢复暂停角标")
	# 前端按系统单调时钟过期，不使用受帧差钳制的 SceneTree 定时器。
	var deadline := Time.get_ticks_msec() + 3650
	while Time.get_ticks_msec() < deadline:
		await process_frame
	director.call("_monitor")
	check(not feedback.is_visible_in_tree(), "真实计时后自动收起清场反馈")
	emit_click(master)
	check(config_options().enabled == true and root.get_meta("_gensokyo_director_cfg").enabled == true and master.text == "已启用", "实际点击总开关恢复并持久化")
	group("来访、冷却、日上限、暂停、独立隐藏与精准清场")

func layout_and_lifecycle(native_button: Button) -> void:
	var header: Button = ui.get("_header_btn")
	var master: Button = ui.get("_master_btn")
	var clear: Button = ui.get("_clear_btn")
	var chevron: Label = ui.get("_chevron_lbl")
	var status: Label = ui.get("_next_val_lbl")
	var count: Label = ui.get("_count_val_lbl")
	await process_frame
	var expanded_height := card.size.y
	var limits := card.get_global_rect()
	for control: Control in [header, master, count, status, clear]:
		check(limits.encloses(control.get_global_rect()), "窄栏展开时可见控件在剪裁边界内")
	emit_click(header)
	await process_frame
	await process_frame
	check(card.size.y >= 36.0 and card.size.y <= 48.0 and card.size.y < expanded_height and chevron.text == "▸", "实际点击收起后卡片缩为一行")
	check(header.is_visible_in_tree() and not master.is_visible_in_tree() and not clear.is_visible_in_tree(), "收起保留标题，隐藏四控件区")
	emit_click(header)
	await process_frame
	await process_frame
	check(card.size.y == expanded_height and chevron.text == "▾" and master.is_visible_in_tree() and clear.is_visible_in_tree(), "展开恢复稳定高度和控件")
	director.call("_monitor")
	var descendants := card.find_children("*", "", true, false)
	var master_style := master.get_theme_stylebox("normal")
	var min_height := card.custom_minimum_size.y
	for tick: int in range(24):
		director.call("_monitor")
	await process_frame
	check(right.get_child(1) == card and card.find_children("*", "", true, false) == descendants, "连续 24 次同快照轮询不重建节点")
	check(master.get_theme_stylebox("normal") == master_style and card.custom_minimum_size.y == min_height, "Diff 守卫不重建样式或改变高度")
	var replacement := Control.new()
	root.add_child(replacement)
	var new_right := VBoxContainer.new()
	new_right.name = "RightPanel"
	new_right.size = Vector2(210, 480)
	replacement.add_child(new_right)
	current_scene = replacement
	director.call("_monitor")
	var new_card := new_right.get_node_or_null("GensokyoDirectorCard") as Panel
	check(new_card != null and new_card != card and right.get_children() == [native_button], "换场景重挂一份，旧侧栏只保留原生入口")
	await process_frame
	check(not is_instance_valid(card), "旧卡片随场景切换释放")
	var instance_ids: Array[int] = []
	if is_instance_valid(new_card):
		instance_ids.append(new_card.get_instance_id())
		for child: Node in new_card.find_children("*", "", true, false):
			instance_ids.append(child.get_instance_id())
	director.free()
	check(new_right.get_child_count() == 0 and bus.hooks.is_empty(), "退出立即撤下卡片并注销总线")
	await process_frame
	check(not instance_ids.is_empty() and instance_ids.all(func(id: int) -> bool: return not is_instance_id_valid(id)), "退出后卡片及所有后代均释放")
	group("窄栏、折叠、Diff 守卫、换场景与完整释放")

func label_color(label: Label) -> Color:
	return label.label_settings.font_color if label.label_settings != null else label.get_theme_color("font_color")

func panel_color(panel: Control) -> Color:
	return (panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color

func contrast(fg: Color, bg: Color) -> float:
	var a := fg.srgb_to_linear().get_luminance()
	var b := bg.srgb_to_linear().get_luminance()
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)

func skin_and_sidebar_restyle() -> void:
	current_scene = main
	var bridge := SkinBridge.new()
	bridge.name = "GensokyoFrameworkBridge"
	root.add_child(bridge)
	fresh()
	await mount()
	card = right.get_node("GensokyoDirectorCard")
	ui = director.get("_ui")
	var toggle: Label = ui.get("_toggle_label")
	var count: Label = ui.get("_count_val_lbl")
	var next: Label = ui.get("_next_val_lbl")
	var status_panel: PanelContainer = ui.get("_status_panel")
	check(panel_color(card) == Color("#F6EFE2F5") and panel_color(status_panel) == Color("#ECE2CE"), "默认日间 HTML 色串选中原有宣纸日间色板")
	check(label_color(toggle) == Color("#1F1610") and label_color(next) == Color("#14522E"), "日间沿用原有主文字及就绪语义色")
	var same_snapshot: Dictionary = director.call("get_ui_snapshot")
	var ink := Color.html(bridge._ui_preset.colors.text_main)
	var native_label := Label.new()
	right.add_child(native_label)
	# 绘卷遍历侧栏时直接覆盖 Label 的 font_color；不改变预设签名或导演快照。
	for label: Label in [native_label, toggle, count, next]:
		label.add_theme_color_override("font_color", ink)
	check(label_color(native_label) == ink and contrast(label_color(toggle), panel_color(card)) >= 4.5, "宿主覆盖已发生，导演标签仍有足够对比")
	director.call("_monitor")
	check(director.call("get_ui_snapshot") == same_snapshot and label_color(count) == Color("#1F1610") and label_color(next) == Color("#14522E") and contrast(label_color(next), panel_color(status_panel)) >= 4.5, "同快照轮询后状态标签保留原有清晰语义色")
	bridge._ui_preset.colors.paper_bg = "#171B24"
	bridge._ui_preset_sig = ""
	director.call("_monitor")
	check(panel_color(card) == Color("#141926F5") and label_color(toggle) == Color("#F2EFE9"), "无预设签名的夜间 HTML 色串选中原有夜间色板")
	bridge._ui_preset.colors.paper_bg = Color("#F8F0DF")
	director.call("_monitor")
	check(panel_color(card) == Color("#F6EFE2F5") and label_color(next) == Color("#14522E"), "无签名时也接受原生 Color 并切回日间")
	bridge._ui_preset.colors.paper_bg = "#not-hex"
	director.call("_monitor")
	check(panel_color(card) == Color("#141926F5") and label_color(next) == Color("#CFF7E2"), "非法色串安全回退原有夜间色板")
	bridge.free()
	group("日夜色板与宿主重涂后的标签对比")

func stale_right_panel_property() -> void:
	var stale := right
	main.right_panel = stale
	main.remove_child(stale)
	right = VBoxContainer.new()
	right.name = "RightPanel"
	main.add_child(right)
	director.call("_monitor")
	var mounted := right.get_node_or_null("GensokyoDirectorCard")
	check(is_instance_valid(mounted) and mounted.is_visible_in_tree() and not stale.has_node("GensokyoDirectorCard"), "同场景丢弃脱树属性并挂到新 RightPanel")
	root.add_child(stale)
	director.call("_monitor")
	check(is_instance_valid(mounted) and right.get_children() == [mounted] and not stale.has_node("GensokyoDirectorCard"), "同场景忽略位于其他树枝的旧属性")
	stale.free()
	right.free()
	right = VBoxContainer.new()
	right.name = "RightPanel"
	main.add_child(right)
	var errors_before := diagnostics.errors
	director.call("_monitor")
	var remounted := right.get_node_or_null("GensokyoDirectorCard")
	check(is_instance_valid(remounted) and remounted.is_visible_in_tree() and right.get_child_count() == 1 and diagnostics.errors == errors_before, "同场景属性已释放时无脚本错，回退到新 RightPanel")
	group("同场景 RightPanel 脱树、移走及释放后的重挂")
