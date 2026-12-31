extends PanelContainer
## Shared settings panel with three dedicated, working pages:
## GRAPHICS, SENSITIVITY and CUSTOMIZE (touch HUD layout).
## Every control writes to SettingsManager and saves immediately; graphics
## and sensitivity changes apply live through PerformanceManager/authorities.
## Used by both the pause menu and the main menu.

signal closed
signal hud_editor_requested

const PAGE_GRAPHICS := 0
const PAGE_SENSITIVITY := 1
const PAGE_CUSTOMIZE := 2

const RESOLUTION_OPTIONS := [0.0, 1.0, 0.9, 0.8, 0.7, 0.6, 0.5]
const RESOLUTION_LABELS := ["Auto (preset)", "100%", "90%", "80%", "70%", "60%", "50%"]
const MSAA_LABELS := ["Off", "2x", "4x", "8x"]

var _pages: Array[Control] = []
var _tab_buttons: Array[Button] = []
var _refreshing := false

var _quality_option: OptionButton
var _resolution_option: OptionButton
var _shadows_check: CheckButton
var _effects_check: CheckButton
var _msaa_option: OptionButton
var _fps_check: CheckButton
var _subtitles_check: CheckButton
var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _voice_slider: HSlider

var _camera_slider: HSlider
var _aim_slider: HSlider
var _general_slider: HSlider

var _hud_scale_slider: HSlider
var _hud_opacity_slider: HSlider


func _ready() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.09, 0.97)
	style.border_color = Color(0.68, 0.54, 0.34)
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	add_theme_stylebox_override("panel", style)
	custom_minimum_size = Vector2(600, 540)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.90, 0.78, 0.55))
	root.add_child(title)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	root.add_child(tabs)
	var group := ButtonGroup.new()
	for i in range(3):
		var tab := Button.new()
		tab.text = ["GRAPHICS", "SENSITIVITY", "CUSTOMIZE"][i]
		tab.toggle_mode = true
		tab.button_group = group
		tab.custom_minimum_size = Vector2(170, 44)
		tab.pressed.connect(func() -> void: show_page(i))
		tabs.add_child(tab)
		_tab_buttons.append(tab)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	var pages_root := VBoxContainer.new()
	pages_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages_root.add_theme_constant_override("separation", 12)
	scroll.add_child(pages_root)

	_pages = [_build_graphics_page(), _build_sensitivity_page(), _build_customize_page()]
	for page in _pages:
		pages_root.add_child(page)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(0, 44)
	close_btn.pressed.connect(func() -> void:
		hide_panel()
		closed.emit()
	)
	root.add_child(close_btn)

	refresh_from_settings()
	show_page(PAGE_GRAPHICS)


func _section(parent: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(0.82, 0.70, 0.48))
	parent.add_child(label)


func _check_row(parent: Container, text: String) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	check.custom_minimum_size = Vector2(0, 40)
	parent.add_child(check)
	return check


func _option_row(parent: Container, text: String) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(220, 40)
	row.add_child(label)
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.custom_minimum_size = Vector2(0, 40)
	row.add_child(option)
	parent.add_child(row)
	return option


func _slider_row(parent: Container, text: String, min_v: float, max_v: float, step: float) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(220, 40)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 40)
	row.add_child(slider)
	parent.add_child(row)
	return slider


func _build_graphics_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	_section(page, "Graphics")

	_quality_option = _option_row(page, "Quality preset")
	for preset in PerformanceManager.PRESETS:
		_quality_option.add_item(String(preset["name"]))
	_quality_option.item_selected.connect(func(idx: int) -> void:
		if _refreshing:
			return
		SettingsManager.set_quality(idx)
	)

	_resolution_option = _option_row(page, "Resolution scaling")
	for i in range(RESOLUTION_LABELS.size()):
		_resolution_option.add_item(RESOLUTION_LABELS[i])
	_resolution_option.item_selected.connect(func(idx: int) -> void:
		if _refreshing:
			return
		SettingsManager.resolution_scale = RESOLUTION_OPTIONS[idx]
		SettingsManager.save_settings()
	)

	_msaa_option = _option_row(page, "Anti-aliasing (MSAA)")
	for label in MSAA_LABELS:
		_msaa_option.add_item(label)
	_msaa_option.item_selected.connect(func(idx: int) -> void:
		if _refreshing:
			return
		SettingsManager.msaa_level = idx
		SettingsManager.save_settings()
	)

	_shadows_check = _check_row(page, "Shadows")
	_shadows_check.toggled.connect(func(v: bool) -> void:
		if _refreshing:
			return
		SettingsManager.shadows_enabled = v
		SettingsManager.save_settings()
	)

	_effects_check = _check_row(page, "Effects (fog and weather)")
	_effects_check.toggled.connect(func(v: bool) -> void:
		if _refreshing:
			return
		SettingsManager.effects_enabled = v
		SettingsManager.save_settings()
	)

	_fps_check = _check_row(page, "Show FPS counter")
	_fps_check.toggled.connect(func(v: bool) -> void:
		if _refreshing:
			return
		SettingsManager.show_fps = v
		SettingsManager.save_settings()
	)

	_subtitles_check = _check_row(page, "Arabic subtitles")
	_subtitles_check.toggled.connect(func(v: bool) -> void:
		if _refreshing:
			return
		SettingsManager.subtitles_arabic = v
		SettingsManager.save_settings()
	)

	_section(page, "Audio")
	_master_slider = _slider_row(page, "Master volume", 0.0, 1.0, 0.05)
	_master_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.master_volume = v
		SettingsManager.save_settings()
	)
	_music_slider = _slider_row(page, "Music volume", 0.0, 1.0, 0.05)
	_music_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.music_volume = v
		SettingsManager.save_settings()
	)
	_sfx_slider = _slider_row(page, "Effects volume", 0.0, 1.0, 0.05)
	_sfx_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.sfx_volume = v
		SettingsManager.save_settings()
	)
	_voice_slider = _slider_row(page, "Voice volume", 0.0, 1.0, 0.05)
	_voice_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.voice_volume = v
		SettingsManager.save_settings()
	)
	return page


func _build_sensitivity_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	_section(page, "Touch / camera sensitivity")

	_camera_slider = _slider_row(page, "Camera sensitivity", 0.001, 0.01, 0.0005)
	_camera_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.camera_sensitivity = v
		SettingsManager.save_settings()
	)
	_aim_slider = _slider_row(page, "Aim sensitivity", 0.0005, 0.006, 0.00025)
	_aim_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.aim_sensitivity = v
		SettingsManager.save_settings()
	)
	_general_slider = _slider_row(page, "General sensitivity", 0.3, 2.5, 0.05)
	_general_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.general_sensitivity = v
		SettingsManager.save_settings()
	)

	var reset_btn := Button.new()
	reset_btn.text = "Reset sensitivities"
	reset_btn.custom_minimum_size = Vector2(0, 44)
	reset_btn.pressed.connect(func() -> void:
		SettingsManager.camera_sensitivity = 0.004
		SettingsManager.aim_sensitivity = 0.00175
		SettingsManager.general_sensitivity = 1.0
		SettingsManager.save_settings()
		refresh_from_settings()
	)
	page.add_child(reset_btn)

	var note := Label.new()
	note.text = "General sensitivity multiplies both camera and aim speed."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color(0.75, 0.75, 0.70))
	page.add_child(note)
	return page


func _build_customize_page() -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	_section(page, "Touch controls layout")

	_hud_scale_slider = _slider_row(page, "Button size (all)", 0.6, 1.5, 0.05)
	_hud_scale_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.hud_global_scale = v
		SettingsManager.save_settings()
		_apply_hud_globals()
	)
	_hud_opacity_slider = _slider_row(page, "Button transparency (all)", 0.2, 1.0, 0.05)
	_hud_opacity_slider.value_changed.connect(func(v: float) -> void:
		if _refreshing:
			return
		SettingsManager.hud_global_opacity = v
		SettingsManager.save_settings()
		_apply_hud_globals()
	)

	var editor_btn := Button.new()
	editor_btn.text = "Open HUD layout editor (move buttons individually)"
	editor_btn.custom_minimum_size = Vector2(0, 44)
	editor_btn.pressed.connect(func() -> void: hud_editor_requested.emit())
	page.add_child(editor_btn)

	var reset_btn := Button.new()
	reset_btn.text = "Restore default layout"
	reset_btn.custom_minimum_size = Vector2(0, 44)
	reset_btn.pressed.connect(func() -> void:
		SettingsManager.hud_global_scale = 1.0
		SettingsManager.hud_global_opacity = 1.0
		SettingsManager.save_settings()
		var controls := get_tree().get_first_node_in_group("touch_controls")
		if controls != null and controls.has_method("reset_all_layout"):
			controls.reset_all_layout()
		_apply_hud_globals()
		refresh_from_settings()
	)
	page.add_child(reset_btn)

	var note := Label.new()
	note.text = "In the HUD editor you can drag each button, resize it and set its own transparency per button; layouts save automatically."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color(0.75, 0.75, 0.70))
	page.add_child(note)
	return page


func _apply_hud_globals() -> void:
	var controls := get_tree().get_first_node_in_group("touch_controls")
	if controls != null and controls.has_method("apply_global_hud"):
		controls.apply_global_hud(SettingsManager.hud_global_scale, SettingsManager.hud_global_opacity)


func refresh_from_settings() -> void:
	_refreshing = true
	_quality_option.selected = SettingsManager.quality
	var res_idx := 0
	var best := 1e9
	for i in range(RESOLUTION_OPTIONS.size()):
		var diff := absf(RESOLUTION_OPTIONS[i] - SettingsManager.resolution_scale)
		if diff < best:
			best = diff
			res_idx = i
	_resolution_option.selected = res_idx
	_msaa_option.selected = SettingsManager.msaa_level
	_shadows_check.set_pressed_no_signal(SettingsManager.shadows_enabled)
	_effects_check.set_pressed_no_signal(SettingsManager.effects_enabled)
	_fps_check.set_pressed_no_signal(SettingsManager.show_fps)
	_subtitles_check.set_pressed_no_signal(SettingsManager.subtitles_arabic)
	_master_slider.value = SettingsManager.master_volume
	_music_slider.value = SettingsManager.music_volume
	_sfx_slider.value = SettingsManager.sfx_volume
	_voice_slider.value = SettingsManager.voice_volume
	_camera_slider.value = SettingsManager.camera_sensitivity
	_aim_slider.value = SettingsManager.aim_sensitivity
	_general_slider.value = SettingsManager.general_sensitivity
	_hud_scale_slider.value = SettingsManager.hud_global_scale
	_hud_opacity_slider.value = SettingsManager.hud_global_opacity
	_refreshing = false


func show_page(page_index: int) -> void:
	var idx := clampi(page_index, 0, _pages.size() - 1)
	for i in range(_pages.size()):
		_pages[i].visible = i == idx
	_tab_buttons[idx].set_pressed_no_signal(true)


func current_page() -> int:
	for i in range(_pages.size()):
		if _pages[i].visible:
			return i
	return PAGE_GRAPHICS


func show_panel(page_index: int = PAGE_GRAPHICS) -> void:
	refresh_from_settings()
	show_page(page_index)
	visible = true


func hide_panel() -> void:
	visible = false
