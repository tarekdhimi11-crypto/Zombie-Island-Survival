extends CanvasLayer

signal gameplay_action_requested(action_name: StringName)

const SETTINGS_PATH := "user://touch_controls.cfg"
const HOLD_ACTIONS: Array[StringName] = [&"run", &"crouch", &"aim", &"fire"]
const TOUCH_SLIDER_SCRIPT := preload("res://scripts/ui/touch_slider.gd")

@export var visible_on_desktop: bool = true
@export_range(0.7, 1.4, 0.05) var controls_scale: float = 1.0
@export_range(0.35, 1.0, 0.05) var controls_opacity: float = 0.68
@export_range(-120.0, 120.0, 4.0) var move_x_offset: float = 0.0
@export_range(-120.0, 120.0, 4.0) var move_y_offset: float = 0.0
@export_range(-120.0, 120.0, 4.0) var actions_x_offset: float = 0.0
@export_range(-120.0, 120.0, 4.0) var actions_y_offset: float = 0.0
@export_range(0.001, 0.01, 0.0005) var camera_sensitivity: float = 0.004
@export_range(0.0005, 0.006, 0.00025) var aim_sensitivity: float = 0.00175

@onready var move_pad: Control = %MovePad
@onready var action_cluster: Control = %ActionCluster
@onready var joystick: Control = %VirtualJoystick
@onready var camera_area: Control = %CameraDragArea
@onready var settings_button: Button = %SettingsButton
@onready var controls_root: Control = %Controls

var _player: Node
var _settings_panel: PanelContainer
var _settings_sliders: Dictionary = {}


func _ready() -> void:
	visible = visible_on_desktop or OS.has_feature("mobile")
	_load_settings()
	_apply_layout()
	_apply_style()
	_connect_player.call_deferred()
	joystick.vector_changed.connect(_on_joystick_changed)
	camera_area.camera_dragged.connect(_on_camera_dragged)
	settings_button.pressed.connect(_toggle_settings)
	_bind_action_buttons()
	_build_settings_panel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_hold_actions()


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
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.pressed.connect(_on_action_tapped.bind(action_name))


func _on_action_down(action_name: StringName) -> void:
	Input.action_press(action_name)
	if HOLD_ACTIONS.has(action_name):
		gameplay_action_requested.emit(action_name)


func _on_action_up(action_name: StringName) -> void:
	Input.action_release(action_name)


func _on_action_tapped(action_name: StringName) -> void:
	if not HOLD_ACTIONS.has(action_name):
		gameplay_action_requested.emit(action_name)


func _on_joystick_changed(value: Vector2) -> void:
	if _player != null and _player.has_method("set_touch_move_vector"):
		_player.set_touch_move_vector(value)


func _on_camera_dragged(delta: Vector2) -> void:
	if _player != null and _player.has_method("rotate_camera_by_touch"):
		_player.rotate_camera_by_touch(delta)


func _release_hold_actions() -> void:
	for action_name in HOLD_ACTIONS:
		Input.action_release(action_name)


func _apply_layout() -> void:
	move_pad.scale = Vector2.ONE * controls_scale
	action_cluster.scale = Vector2.ONE * controls_scale
	move_pad.offset_left = 24.0 + move_x_offset
	move_pad.offset_right = 204.0 + move_x_offset
	move_pad.offset_top = -220.0 + move_y_offset
	move_pad.offset_bottom = -36.0 + move_y_offset
	action_cluster.offset_left = -270.0 + actions_x_offset
	action_cluster.offset_right = -12.0 + actions_x_offset
	action_cluster.offset_top = -354.0 + actions_y_offset
	action_cluster.offset_bottom = -12.0 + actions_y_offset


func _apply_style() -> void:
	controls_root.modulate.a = controls_opacity
	for button in controls_root.find_children("*", "Button", true, false):
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.09, 0.13, 0.14, 0.88)
		normal.border_color = Color(0.62, 0.66, 0.59, 0.8)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(40)
		normal.content_margin_left = 4.0
		normal.content_margin_right = 4.0
		normal.content_margin_top = 4.0
		normal.content_margin_bottom = 4.0

		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = Color(0.37, 0.25, 0.18, 0.96)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", normal)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_color_override("font_color", Color(0.91, 0.9, 0.82))
		button.add_theme_color_override("font_pressed_color", Color(1.0, 0.83, 0.58))
		button.add_theme_font_size_override("font_size", 13)
		button.custom_minimum_size = Vector2(76, 76)


func _build_settings_panel() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.name = "TouchSettingsPanel"
	_settings_panel.visible = false
	_settings_panel.position = Vector2(-350, 58)
	_settings_panel.size = Vector2(330, 500)
	_settings_panel.anchor_left = 1.0
	_settings_panel.anchor_right = 1.0
	_settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	controls_root.add_child(_settings_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.09, 0.1, 0.96)
	panel_style.border_color = Color(0.48, 0.51, 0.46, 0.9)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 14.0
	panel_style.content_margin_right = 14.0
	panel_style.content_margin_top = 12.0
	panel_style.content_margin_bottom = 12.0
	_settings_panel.add_theme_stylebox_override("panel", panel_style)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_panel.add_child(scroll)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(layout)

	var title := Label.new()
	title.text = "إعدادات التحكم باللمس"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(title)

	_add_slider(
		layout, "حجم الأزرار", "controls_scale", 0.7, 1.4, 0.05, controls_scale
	)
	_add_slider(
		layout, "شفافية الأزرار", "controls_opacity", 0.35, 1.0, 0.05, controls_opacity
	)
	_add_slider(
		layout,
		"حساسية الكاميرا",
		"camera_sensitivity",
		0.001,
		0.01,
		0.0005,
		camera_sensitivity
	)
	_add_slider(
		layout, "حساسية التصويب", "aim_sensitivity", 0.0005, 0.006, 0.00025, aim_sensitivity
	)
	_add_slider(
		layout, "تحريك العصا أفقياً", "move_x_offset", -120.0, 120.0, 4.0, move_x_offset
	)
	_add_slider(
		layout, "تحريك العصا عمودياً", "move_y_offset", -120.0, 120.0, 4.0, move_y_offset
	)
	_add_slider(
		layout, "تحريك الأزرار أفقياً", "actions_x_offset", -120.0, 120.0, 4.0, actions_x_offset
	)
	_add_slider(
		layout, "تحريك الأزرار عمودياً", "actions_y_offset", -120.0, 120.0, 4.0, actions_y_offset
	)


func _add_slider(
	parent: VBoxContainer,
	title: String,
	key: String,
	minimum: float,
	maximum: float,
	step: float,
	initial_value: float
) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)

	var label := Label.new()
	label.text = "%s: %s" % [title, _format_setting_value(key, initial_value)]
	row.add_child(label)

	var slider := HSlider.new()
	slider.set_script(TOUCH_SLIDER_SCRIPT)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = initial_value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	_settings_sliders[key] = {"slider": slider, "label": label, "title": title}
	slider.value_changed.connect(_on_setting_changed.bind(key))


func _on_setting_changed(value: float, key: String) -> void:
	match key:
		"controls_scale":
			controls_scale = value
		"controls_opacity":
			controls_opacity = value
		"camera_sensitivity":
			camera_sensitivity = value
		"aim_sensitivity":
			aim_sensitivity = value
		"move_x_offset":
			move_x_offset = value
		"move_y_offset":
			move_y_offset = value
		"actions_x_offset":
			actions_x_offset = value
		"actions_y_offset":
			actions_y_offset = value
	_apply_layout()
	_apply_style()
	if _player != null and _player.has_method("set_touch_sensitivities"):
		_player.set_touch_sensitivities(camera_sensitivity, aim_sensitivity)
	var slider_info: Dictionary = _settings_sliders[key]
	var label: Label = slider_info["label"]
	label.text = "%s: %s" % [slider_info["title"], _format_setting_value(key, value)]
	_save_settings()


func _toggle_settings() -> void:
	_settings_panel.visible = not _settings_panel.visible
	action_cluster.visible = not _settings_panel.visible
	if _settings_panel.visible:
		_release_hold_actions()


func _format_setting_value(key: String, value: float) -> String:
	if key.ends_with("_sensitivity"):
		return "%.4f" % value
	return "%.2f" % value


func _load_settings() -> void:
	var config := ConfigFile.new()
	var error := config.load(SETTINGS_PATH)
	if error == ERR_FILE_NOT_FOUND:
		return
	if error != OK:
		push_warning("Could not load touch control settings: %s" % error_string(error))
		return
	controls_scale = clampf(config.get_value("controls", "scale", controls_scale), 0.7, 1.4)
	controls_opacity = clampf(config.get_value("controls", "opacity", controls_opacity), 0.35, 1.0)
	camera_sensitivity = clampf(
		config.get_value("controls", "camera_sensitivity", camera_sensitivity), 0.001, 0.01
	)
	aim_sensitivity = clampf(
		config.get_value("controls", "aim_sensitivity", aim_sensitivity), 0.0005, 0.006
	)
	move_x_offset = clampf(config.get_value("controls", "move_x_offset", move_x_offset), -120, 120)
	move_y_offset = clampf(config.get_value("controls", "move_y_offset", move_y_offset), -120, 120)
	actions_x_offset = clampf(
		config.get_value("controls", "actions_x_offset", actions_x_offset), -120, 120
	)
	actions_y_offset = clampf(
		config.get_value("controls", "actions_y_offset", actions_y_offset), -120, 120
	)


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("controls", "scale", controls_scale)
	config.set_value("controls", "opacity", controls_opacity)
	config.set_value("controls", "camera_sensitivity", camera_sensitivity)
	config.set_value("controls", "aim_sensitivity", aim_sensitivity)
	config.set_value("controls", "move_x_offset", move_x_offset)
	config.set_value("controls", "move_y_offset", move_y_offset)
	config.set_value("controls", "actions_x_offset", actions_x_offset)
	config.set_value("controls", "actions_y_offset", actions_y_offset)
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_error("Could not save touch control settings: %s" % error_string(error))
