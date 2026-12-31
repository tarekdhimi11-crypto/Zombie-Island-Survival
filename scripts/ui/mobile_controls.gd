extends CanvasLayer

signal gameplay_action_requested(action_name: StringName)

const SETTINGS_PATH := "user://touch_controls.cfg"
const HOLD_ACTIONS: Array[StringName] = [&"run", &"crouch", &"aim", &"fire"]
const TOUCH_SLIDER_SCRIPT := preload("res://scripts/ui/touch_slider.gd")
const TOUCH_BUTTON_SCRIPT := preload("res://scripts/ui/touch_action_button.gd")
const ITEM_NAMES := {
	&"move": "عصا الحركة",
	&"run": "الركض",
	&"crouch": "الانحناء",
	&"interact": "التفاعل",
	&"reload": "إعادة التلقيم",
	&"melee": "الهجوم اليدوي",
	&"switch_weapon": "تبديل السلاح",
	&"flashlight": "المصباح",
	&"heal": "الإسعافات",
	&"aim": "التصويب",
	&"fire": "إطلاق النار",
	&"jump": "القفز",
}

@export var visible_on_desktop: bool = true
@export_range(0.001, 0.01, 0.0005) var camera_sensitivity: float = 0.004
@export_range(0.0005, 0.006, 0.00025) var aim_sensitivity: float = 0.00175

@onready var action_cluster: Control = %ActionCluster
@onready var move_pad: Control = %MovePad
@onready var joystick: Control = %VirtualJoystick
@onready var camera_area: Control = %CameraDragArea
@onready var customize_button: Button = %SettingsButton
@onready var controls_root: Control = %Controls

var _player: Node
var _settings_panel: PanelContainer
var _settings_list: VBoxContainer
var _position_x_slider: HSlider
var _position_y_slider: HSlider
var _size_slider: HSlider
var _opacity_slider: HSlider
var _selected_label: Label
var _custom_controls: Dictionary = {}
var _selected_id: StringName = &"move"
var _drag_id: StringName = &""
var _drag_finger := -1
var _drag_offset := Vector2.ZERO
var _mouse_dragging := false
var _applying_sliders := false
var _last_viewport_size := Vector2.ZERO
var _global_scale := 1.0
var _global_opacity := 1.0

var is_customizing: bool = false


func _ready() -> void:
	add_to_group("touch_controls")
	visible = visible_on_desktop or OS.has_feature("mobile")
	await get_tree().process_frame
	_register_controls()
	_last_viewport_size = controls_root.size
	_load_settings()
	# Global HUD multipliers from the Settings CUSTOMIZE page (persisted in
	# SettingsManager, so they also apply before this scene exists). Saved
	# per-button sizes were stored with the old global factor applied, so
	# normalize them back to base sizes first, then apply the current factor.
	var sm := get_node_or_null("/root/SettingsManager")
	if sm != null:
		var gs := float(sm.hud_global_scale)
		var go := float(sm.hud_global_opacity)
		for item_id in _custom_controls.keys():
			var entry: Dictionary = _custom_controls[item_id]
			var control: Control = entry["control"]
			if gs > 0.01:
				control.size = control.size / gs
			if go > 0.01:
				control.modulate.a = clampf(control.modulate.a / go, 0.05, 1.0)
			entry["_gs"] = gs
			entry["_go"] = go
		apply_global_hud(gs, go)
	_connect_player.call_deferred()
	joystick.vector_changed.connect(_on_joystick_changed)
	camera_area.camera_dragged.connect(_on_camera_dragged)
	customize_button.pressed.connect(_toggle_customize)
	_bind_action_buttons()
	_style_action_buttons()
	_build_customize_panel()
	_select_control(_selected_id)
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if not is_customizing:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _drag_id == &"":
			_begin_drag(event.position, event.index)
		elif not event.pressed and event.index == _drag_finger:
			_end_drag()
	elif event is InputEventScreenDrag and event.index == _drag_finger:
		_update_drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_drag(event.position, -2)
			_mouse_dragging = _drag_id != &""
		elif _mouse_dragging:
			_mouse_dragging = false
			_end_drag()
	elif event is InputEventMouseMotion and _mouse_dragging:
		_update_drag(event.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_hold_actions()
		_end_drag()
	elif what == NOTIFICATION_WM_SIZE_CHANGED and is_node_ready():
		_apply_all_positions()


func _register_controls() -> void:
	var viewport_size := controls_root.size
	var move_position := move_pad.get_global_rect().position
	move_pad.reparent(controls_root, false)
	_prepare_control(move_pad, move_position)
	_register_control(&"move", move_pad, Vector2(184, 184), true)
	move_pad.size = Vector2(184, 184)
	joystick.joystick_radius = 88.0

	var buttons := action_cluster.get_children()
	for button in buttons:
		if not button is Button:
			continue
		var action_id := StringName(button.get_meta("action_name", ""))
		if action_id == &"":
			continue
		var button_position := (button as Control).get_global_rect().position
		(button as Control).reparent(controls_root, false)
		_prepare_control(button, button_position)
		var button_size := (button as Control).size
		if button_size.x < 1.0 or button_size.y < 1.0:
			button_size = Vector2(76, 76)
		_register_control(action_id, button, button_size, true)
	action_cluster.visible = false
	# Ensure the starter layout is anchored to the current screen size.
	if viewport_size.x > 0.0:
		for item_id in _custom_controls:
			var entry: Dictionary = _custom_controls[item_id]
			var position: Vector2 = entry["control"].position
			entry["default_position"] = Vector2(
				position.x / viewport_size.x,
				position.y / viewport_size.y
			)


func _prepare_control(control: Control, position: Vector2) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.position = position
	control.mouse_filter = Control.MOUSE_FILTER_STOP


func _register_control(
	item_id: StringName,
	control: Control,
	default_size: Vector2,
	default_visible: bool
) -> void:
	if control.has_method("set_touch_opacity"):
		control.set_touch_opacity(0.82)
	else:
		control.modulate.a = 0.82
	_custom_controls[item_id] = {
		"control": control,
		"default_position": Vector2(
			control.position.x / maxf(controls_root.size.x, 1.0),
			control.position.y / maxf(controls_root.size.y, 1.0)
		),
		"default_size": default_size,
		"default_opacity": 0.82,
		"default_visible": default_visible,
		"visible": default_visible,
		"_gs": 1.0,
		"_go": 1.0,
	}


func _connect_player() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		push_warning("Mobile controls could not find a node in the 'player' group.")
		return
	if _player.has_method("set_touch_sensitivities"):
		_player.set_touch_sensitivities(camera_sensitivity, aim_sensitivity)
	if _player.has_method("receive_mobile_action"):
		gameplay_action_requested.connect(_player.receive_mobile_action)


func _bind_action_buttons() -> void:
	for button in controls_root.find_children("*", "Button", true, false):
		var action_name := StringName(button.get_meta("action_name", ""))
		if action_name == &"":
			continue
		button.button_down.connect(_on_action_down.bind(action_name))
		button.button_up.connect(_on_action_up.bind(action_name))
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_action_tapped.bind(action_name))


func _style_action_buttons() -> void:
	for entry in _custom_controls.values():
		var button: Control = entry["control"]
		if not button is Button or button.get_meta("action_name", "") == "":
			continue
		var circle := StyleBoxFlat.new()
		circle.bg_color = Color(0.09, 0.13, 0.14, 0.86)
		circle.border_color = Color(0.67, 0.69, 0.62, 0.8)
		circle.set_border_width_all(2)
		circle.set_corner_radius_all(100)
		circle.content_margin_left = 2.0
		circle.content_margin_right = 2.0
		circle.content_margin_top = 2.0
		circle.content_margin_bottom = 2.0
		var pressed := circle.duplicate() as StyleBoxFlat
		pressed.bg_color = Color(0.32, 0.23, 0.17, 0.96)
		pressed.border_color = Color(0.95, 0.73, 0.43, 1.0)
		button.add_theme_stylebox_override("normal", circle)
		button.add_theme_stylebox_override("hover", circle)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_color_override("font_color", Color(0.91, 0.91, 0.84))
		button.add_theme_color_override("font_pressed_color", Color(1, 0.8, 0.53))
		button.custom_minimum_size = Vector2(48, 48)


var _run_button_held := false
var _joystick_sprint := false


func _refresh_run_action() -> void:
	if _run_button_held or _joystick_sprint:
		Input.action_press(&"run")
	else:
		Input.action_release(&"run")


func _on_action_down(action_name: StringName) -> void:
	if action_name == &"run":
		_run_button_held = true
		_refresh_run_action()
		return
	Input.action_press(action_name)
	if HOLD_ACTIONS.has(action_name):
		gameplay_action_requested.emit(action_name)


func _on_action_up(action_name: StringName) -> void:
	if action_name == &"run":
		_run_button_held = false
		_refresh_run_action()
		return
	Input.action_release(action_name)


func _on_action_tapped(action_name: StringName) -> void:
	if not HOLD_ACTIONS.has(action_name):
		gameplay_action_requested.emit(action_name)


func _on_joystick_changed(value: Vector2) -> void:
	if _player != null and _player.has_method("set_touch_move_vector"):
		_player.set_touch_move_vector(value)
	# PUBG-style: pushing the stick to its rim sprints automatically.
	var sprint_now := value.length() >= 0.92
	if sprint_now != _joystick_sprint:
		_joystick_sprint = sprint_now
		_refresh_run_action()


func _on_camera_dragged(delta: Vector2) -> void:
	if _player != null and _player.has_method("rotate_camera_by_touch"):
		_player.rotate_camera_by_touch(delta)


func _release_hold_actions() -> void:
	_run_button_held = false
	_joystick_sprint = false
	for action_name in HOLD_ACTIONS:
		Input.action_release(action_name)
	if _player != null and _player.has_method("set_touch_move_vector"):
		_player.set_touch_move_vector(Vector2.ZERO)


func _build_customize_panel() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.name = "CustomizeControlsPanel"
	_settings_panel.visible = false
	_settings_panel.anchor_left = 0.5
	_settings_panel.anchor_top = 0.5
	_settings_panel.anchor_right = 0.5
	_settings_panel.anchor_bottom = 0.5
	var panel_width := minf(470.0, maxf(controls_root.size.x - 24.0, 280.0))
	var panel_height := minf(580.0, maxf(controls_root.size.y - 24.0, 300.0))
	_settings_panel.offset_left = -panel_width * 0.5
	_settings_panel.offset_top = -panel_height * 0.5
	_settings_panel.offset_right = panel_width * 0.5
	_settings_panel.offset_bottom = panel_height * 0.5
	_settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	controls_root.add_child(_settings_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.09, 0.1, 0.97)
	panel_style.border_color = Color(0.48, 0.51, 0.46, 0.9)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 12.0
	panel_style.content_margin_right = 12.0
	panel_style.content_margin_top = 10.0
	panel_style.content_margin_bottom = 10.0
	_settings_panel.add_theme_stylebox_override("panel", panel_style)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	_settings_panel.add_child(body)

	var title := Label.new()
	title.text = "Customize Controls"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	_selected_label = Label.new()
	_selected_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_selected_label)

	var preview_hint := Label.new()
	preview_hint.text = "اختر عنصراً أو اسحبه مباشرة لمعاينة موضعه"
	preview_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(preview_hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_settings_list = VBoxContainer.new()
	_settings_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_settings_list)
	_build_control_rows()

	_position_x_slider = _add_customize_slider(body, "الموضع الأفقي", 0.0, 1.0, 0.01)
	_position_y_slider = _add_customize_slider(body, "الموضع العمودي", 0.0, 1.0, 0.01)
	_size_slider = _add_customize_slider(body, "الحجم", 48.0, 140.0, 2.0)
	_opacity_slider = _add_customize_slider(body, "الشفافية", 0.15, 1.0, 0.05)
	_position_x_slider.value_changed.connect(_on_selected_setting_changed.bind("x"))
	_position_y_slider.value_changed.connect(_on_selected_setting_changed.bind("y"))
	_size_slider.value_changed.connect(_on_selected_setting_changed.bind("size"))
	_opacity_slider.value_changed.connect(_on_selected_setting_changed.bind("opacity"))

	var buttons := HBoxContainer.new()
	body.add_child(buttons)
	var reset_one := Button.new()
	reset_one.set_script(TOUCH_BUTTON_SCRIPT)
	reset_one.text = "إعادة ضبط العنصر"
	reset_one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_one.pressed.connect(_reset_selected_control)
	buttons.add_child(reset_one)
	var reset_all := Button.new()
	reset_all.set_script(TOUCH_BUTTON_SCRIPT)
	reset_all.text = "استعادة التخطيط الافتراضي"
	reset_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_all.pressed.connect(_reset_all_controls)
	buttons.add_child(reset_all)
	var close := Button.new()
	close.set_script(TOUCH_BUTTON_SCRIPT)
	close.text = "تم"
	close.pressed.connect(_toggle_customize)
	body.add_child(close)


func _build_control_rows() -> void:
	for child in _settings_list.get_children():
		child.queue_free()
	for item_id in _custom_controls:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		_settings_list.add_child(row)

		var select := Button.new()
		select.set_script(TOUCH_BUTTON_SCRIPT)
		select.text = String(ITEM_NAMES[item_id])
		select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		select.pressed.connect(_select_control.bind(item_id))
		row.add_child(select)

		var visibility := CheckButton.new()
		visibility.set_script(TOUCH_BUTTON_SCRIPT)
		visibility.text = "ظاهر"
		visibility.button_pressed = _custom_controls[item_id].get("visible", _custom_controls[item_id]["default_visible"])
		visibility.toggled.connect(_set_control_visibility.bind(item_id))
		row.add_child(visibility)

		var reset := Button.new()
		reset.set_script(TOUCH_BUTTON_SCRIPT)
		reset.text = "↺"
		reset.tooltip_text = "إعادة ضبط هذا العنصر"
		reset.pressed.connect(_reset_control.bind(item_id))
		row.add_child(reset)


func _add_customize_slider(
	parent: VBoxContainer,
	title_text: String,
	minimum: float,
	maximum: float,
	step: float
) -> HSlider:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	parent.add_child(row)
	var label := Label.new()
	label.text = title_text
	row.add_child(label)
	var slider := HSlider.new()
	slider.set_script(TOUCH_SLIDER_SCRIPT)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	return slider


func _select_control(item_id: StringName) -> void:
	if not _custom_controls.has(item_id):
		return
	if _selected_label == null or _position_x_slider == null:
		return  # Customize panel not built yet (early apply_global_hud call).
	_selected_id = item_id
	var entry: Dictionary = _custom_controls[item_id]
	var control: Control = entry["control"]
	_applying_sliders = true
	_selected_label.text = "العنصر المحدد: %s" % ITEM_NAMES[item_id]
	_position_y_slider.value = _position_ratio(
		control.position.y,
		maxf(controls_root.size.y - control.size.y, 1.0)
	)
	_position_x_slider.value = _position_ratio(
		control.position.x,
		maxf(controls_root.size.x - control.size.x, 1.0)
	)
	_size_slider.value = control.size.x
	_opacity_slider.value = control.modulate.a
	_applying_sliders = false


func _on_selected_setting_changed(value: float, setting: String) -> void:
	if _applying_sliders or not _custom_controls.has(_selected_id):
		return
	var entry: Dictionary = _custom_controls[_selected_id]
	var control: Control = entry["control"]
	var position := control.position
	match setting:
		"x":
			position.x = value * maxf(controls_root.size.x - control.size.x, 0.0)
		"y":
			position.y = value * maxf(controls_root.size.y - control.size.y, 0.0)
		"size":
			control.size = Vector2(value, value)
			if _selected_id == &"move":
				joystick.joystick_radius = value * 0.48
			else:
				_style_action_buttons()
		"opacity":
			if control.has_method("set_touch_opacity"):
				control.set_touch_opacity(value)
			else:
				control.modulate.a = value
	control.position = _clamp_position(position, control.size)
	_update_selected_sliders()
	_save_settings()


func _begin_drag(position: Vector2, finger_index: int) -> void:
	if _settings_panel.get_global_rect().has_point(position):
		return
	var panel_close := _get_global_rect(customize_button)
	if panel_close.has_point(position):
		return
	var item_ids: Array = _custom_controls.keys()
	item_ids.reverse()
	for item_id in item_ids:
		var control: Control = _custom_controls[item_id]["control"]
		if control.visible and control.get_global_rect().has_point(position):
			_drag_id = item_id
			_drag_finger = finger_index
			_drag_offset = position - control.global_position
			_select_control(item_id)
			get_viewport().set_input_as_handled()
			return


func _update_drag(position: Vector2) -> void:
	if _drag_id == &"" or not _custom_controls.has(_drag_id):
		return
	var control: Control = _custom_controls[_drag_id]["control"]
	control.position = _clamp_position(position - _drag_offset, control.size)
	_update_selected_sliders()
	get_viewport().set_input_as_handled()


func _end_drag() -> void:
	if _drag_id != &"":
		_save_settings()
	_drag_id = &""
	_drag_finger = -1


func _get_global_rect(control: Control) -> Rect2:
	return control.get_global_rect()


func _clamp_position(position: Vector2, control_size: Vector2) -> Vector2:
	return Vector2(
		clampf(position.x, 0.0, maxf(controls_root.size.x - control_size.x, 0.0)),
		clampf(position.y, 0.0, maxf(controls_root.size.y - control_size.y, 0.0))
	)


func _position_ratio(position: float, viewport_extent: float) -> float:
	return clampf(position / maxf(viewport_extent, 1.0), 0.0, 1.0)


func _set_control_visibility(visible_value: bool, item_id: StringName) -> void:
	if not _custom_controls.has(item_id):
		return
	_custom_controls[item_id]["visible"] = visible_value
	_custom_controls[item_id]["control"].visible = visible_value
	_save_settings()


## Applies the Settings CUSTOMIZE page multipliers to every registered
## touch control (size relative to its default, opacity relative to 0.82).
## Safe to call before ready: values are stored and applied in _ready.
func apply_global_hud(scale_factor: float, opacity_factor: float) -> void:
	_global_scale = clampf(scale_factor, 0.6, 1.5)
	_global_opacity = clampf(opacity_factor, 0.2, 1.0)
	if not is_node_ready() or controls_root == null:
		return
	for item_id in _custom_controls.keys():
		var entry: Dictionary = _custom_controls[item_id]
		var control: Control = entry["control"]
		# Ratio-based: adjust from the factor previously applied to this
		# control, so per-button editor sizes/opacities are preserved.
		var prev_scale := clampf(float(entry.get("_gs", 1.0)), 0.1, 3.0)
		var prev_opacity := clampf(float(entry.get("_go", 1.0)), 0.05, 2.0)
		control.size = control.size * (_global_scale / prev_scale)
		var target_alpha := clampf(control.modulate.a * (_global_opacity / prev_opacity), 0.05, 1.0)
		if control.has_method("set_touch_opacity"):
			control.set_touch_opacity(target_alpha)
		else:
			control.modulate.a = target_alpha
		entry["_gs"] = _global_scale
		entry["_go"] = _global_opacity
		if item_id == &"move":
			joystick.joystick_radius = control.size.x * 0.48
	_apply_all_positions()
	if _custom_controls.has(_selected_id):
		_select_control(_selected_id)


## Opens/closes the per-button HUD layout editor (used by Settings).
func toggle_hud_editor() -> void:
	_toggle_customize()


## Restores the default HUD layout and clears global multipliers.
func reset_all_layout() -> void:
	_reset_all_controls()
	apply_global_hud(1.0, 1.0)


## True when the touch controls exist in the current scene (gameplay).
func is_active_in_scene() -> bool:
	return is_node_ready() and visible


func _reset_selected_control() -> void:
	_reset_control(_selected_id)


func _reset_control(item_id: StringName) -> void:
	if not _custom_controls.has(item_id):
		return
	var entry: Dictionary = _custom_controls[item_id]
	var control: Control = entry["control"]
	control.position = Vector2(entry["default_position"]) * controls_root.size
	control.size = entry["default_size"]
	control.visible = entry["default_visible"]
	_style_action_buttons()
	if control.has_method("set_touch_opacity"):
		control.set_touch_opacity(entry["default_opacity"])
	else:
		control.modulate.a = entry["default_opacity"]
	if item_id == &"move":
		joystick.joystick_radius = control.size.x * 0.48
	entry["_gs"] = 1.0
	entry["_go"] = 1.0
	_load_settings_visibility(item_id)
	_select_control(item_id)
	_update_row_visibility(item_id)
	_save_settings()


func _load_settings_visibility(item_id: StringName) -> void:
	_custom_controls[item_id]["visible"] = _custom_controls[item_id]["default_visible"]
	_custom_controls[item_id]["control"].visible = _custom_controls[item_id]["default_visible"]


func _reset_all_controls() -> void:
	for item_id in _custom_controls:
		var entry: Dictionary = _custom_controls[item_id]
		var control: Control = entry["control"]
		control.position = Vector2(entry["default_position"]) * controls_root.size
		control.size = entry["default_size"]
		control.visible = entry["default_visible"]
		if control.has_method("set_touch_opacity"):
			control.set_touch_opacity(entry["default_opacity"])
		else:
			control.modulate.a = entry["default_opacity"]
		_custom_controls[item_id]["visible"] = entry["default_visible"]
		if item_id == &"move":
			joystick.joystick_radius = control.size.x * 0.48
		entry["_gs"] = 1.0
		entry["_go"] = 1.0
	_style_action_buttons()
	_update_row_visibility_all()
	_select_control(_selected_id)
	_save_settings()


func _update_row_visibility(item_id: StringName) -> void:
	var index := _custom_controls.keys().find(item_id)
	if index < 0 or index >= _settings_list.get_child_count():
		return
	var row: HBoxContainer = _settings_list.get_child(index)
	var visibility: CheckButton = row.get_child(1)
	visibility.set_pressed_no_signal(_custom_controls[item_id].get("visible", _custom_controls[item_id]["default_visible"]))


func _update_row_visibility_all() -> void:
	for item_id in _custom_controls:
		_update_row_visibility(item_id)


func _update_selected_sliders() -> void:
	if not _custom_controls.has(_selected_id):
		return
	var control: Control = _custom_controls[_selected_id]["control"]
	_applying_sliders = true
	_position_x_slider.value = _position_ratio(
		control.position.x,
		maxf(controls_root.size.x - control.size.x, 1.0)
	)
	_position_y_slider.value = _position_ratio(
		control.position.y,
		maxf(controls_root.size.y - control.size.y, 1.0)
	)
	_size_slider.value = control.size.x
	_opacity_slider.value = control.modulate.a
	_applying_sliders = false


func _apply_all_positions() -> void:
	if _last_viewport_size.x <= 0.0 or _last_viewport_size.y <= 0.0:
		_last_viewport_size = controls_root.size
		return
	for entry in _custom_controls.values():
		var control: Control = entry["control"]
		var x_ratio := _position_ratio(
			control.position.x,
			maxf(_last_viewport_size.x - control.size.x, 1.0)
		)
		var y_ratio := _position_ratio(
			control.position.y,
			maxf(_last_viewport_size.y - control.size.y, 1.0)
		)
		control.position = _clamp_position(
			Vector2(
				x_ratio * maxf(controls_root.size.x - control.size.x, 0.0),
				y_ratio * maxf(controls_root.size.y - control.size.y, 0.0)
			),
			control.size
		)
	_last_viewport_size = controls_root.size


func _toggle_customize() -> void:
	is_customizing = not is_customizing
	_settings_panel.visible = is_customizing
	customize_button.text = "إغلاق التخصيص" if is_customizing else "Customize Controls"
	if is_customizing:
		_release_hold_actions()
	else:
		_end_drag()


func _load_settings() -> void:
	var config := ConfigFile.new()
	var error := config.load(SETTINGS_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_warning("Could not load touch control settings: %s" % error_string(error))
		return
	camera_sensitivity = clampf(
		config.get_value("controls", "camera_sensitivity", camera_sensitivity), 0.001, 0.01
	)
	aim_sensitivity = clampf(
		config.get_value("controls", "aim_sensitivity", aim_sensitivity), 0.0005, 0.006
	)
	for item_id in _custom_controls:
		var section := "element:%s" % String(item_id)
		var entry: Dictionary = _custom_controls[item_id]
		var control: Control = entry["control"]
		var default_position: Vector2 = entry["default_position"]
		var normalized_position := Vector2(
			config.get_value(section, "x", default_position.x),
			config.get_value(section, "y", default_position.y)
		)
		control.position = _clamp_position(
			normalized_position * controls_root.size,
			control.size
		)
		var element_size: float = clampf(
			config.get_value(section, "size", control.size.x), 48.0, 140.0
		)
		control.size = Vector2(element_size, element_size)
		if item_id != &"move":
			_style_action_buttons()
		var opacity: float = clampf(
			config.get_value(section, "opacity", entry["default_opacity"]), 0.15, 1.0
		)
		if control.has_method("set_touch_opacity"):
			control.set_touch_opacity(opacity)
		else:
			control.modulate.a = opacity
		var element_visible: bool = config.get_value(
			section, "visible", entry["default_visible"]
		)
		entry["visible"] = element_visible
		control.visible = element_visible
		if item_id == &"move":
			joystick.joystick_radius = element_size * 0.48
	if _player != null and _player.has_method("set_touch_sensitivities"):
		_player.set_touch_sensitivities(camera_sensitivity, aim_sensitivity)


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("controls", "camera_sensitivity", camera_sensitivity)
	config.set_value("controls", "aim_sensitivity", aim_sensitivity)
	for item_id in _custom_controls:
		var section := "element:%s" % String(item_id)
		var entry: Dictionary = _custom_controls[item_id]
		var control: Control = entry["control"]
		config.set_value(
			section,
			"x",
			_position_ratio(control.position.x, maxf(controls_root.size.x - control.size.x, 1.0))
		)
		config.set_value(
			section,
			"y",
			_position_ratio(control.position.y, maxf(controls_root.size.y - control.size.y, 1.0))
		)
		config.set_value(section, "size", control.size.x)
		config.set_value(section, "opacity", control.modulate.a)
		config.set_value(section, "visible", control.visible)
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_error("Could not save touch control settings: %s" % error_string(error))
