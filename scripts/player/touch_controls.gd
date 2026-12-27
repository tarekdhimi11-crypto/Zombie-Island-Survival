extends Control

@export var player_path: NodePath

const JOYSTICK_RADIUS_RATIO := 0.1
const BUTTON_RADIUS_RATIO := 0.075
const MIN_CONTROL_RADIUS := 30.0

var joystick_touch := -1
var sprint_touch := -1
var jump_touch := -1
var camera_touch := -1
var joystick_vector := Vector2.ZERO
var joystick_center := Vector2.ZERO
var joystick_radius := MIN_CONTROL_RADIUS
var button_radius := MIN_CONTROL_RADIUS
var sprint_center := Vector2.ZERO
var jump_center := Vector2.ZERO

@onready var player: Node = get_node(player_path)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_layout()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_layout()
		queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_touch(event.index, event.position)
		else:
			_end_touch(event.index)
	elif event is InputEventScreenDrag:
		_update_touch(event.index, event.position, event.relative)


func _begin_touch(index: int, position: Vector2) -> void:
	if joystick_touch == -1 and position.distance_to(joystick_center) <= joystick_radius * 1.6:
		joystick_touch = index
		_update_joystick(position)
	elif sprint_touch == -1 and position.distance_to(sprint_center) <= button_radius * 1.4:
		sprint_touch = index
		Input.action_press("sprint")
	elif jump_touch == -1 and position.distance_to(jump_center) <= button_radius * 1.4:
		jump_touch = index
		Input.action_press("jump")
	elif camera_touch == -1 and position.x >= size.x * 0.48:
		camera_touch = index
	queue_redraw()


func _update_touch(index: int, position: Vector2, relative: Vector2) -> void:
	if index == joystick_touch:
		_update_joystick(position)
	elif index == camera_touch:
		player.call("rotate_camera", relative)


func _end_touch(index: int) -> void:
	if index == joystick_touch:
		joystick_touch = -1
		joystick_vector = Vector2.ZERO
		_release_movement_actions()
	elif index == sprint_touch:
		sprint_touch = -1
		Input.action_release("sprint")
	elif index == jump_touch:
		jump_touch = -1
		Input.action_release("jump")
	elif index == camera_touch:
		camera_touch = -1
	queue_redraw()


func _update_joystick(position: Vector2) -> void:
	var offset := position - joystick_center
	joystick_vector = offset.limit_length(joystick_radius) / joystick_radius
	_set_movement_action("move_left", maxf(-joystick_vector.x, 0.0))
	_set_movement_action("move_right", maxf(joystick_vector.x, 0.0))
	_set_movement_action("move_forward", maxf(-joystick_vector.y, 0.0))
	_set_movement_action("move_back", maxf(joystick_vector.y, 0.0))
	queue_redraw()


func _set_movement_action(action: StringName, strength: float) -> void:
	if strength > 0.05:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _release_movement_actions() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")


func _update_layout() -> void:
	var short_side := minf(size.x, size.y)
	joystick_radius = maxf(MIN_CONTROL_RADIUS, short_side * JOYSTICK_RADIUS_RATIO)
	button_radius = maxf(MIN_CONTROL_RADIUS, short_side * BUTTON_RADIUS_RATIO)
	var edge_margin := maxf(joystick_radius * 0.65, short_side * 0.035)
	joystick_center = Vector2(edge_margin + joystick_radius, size.y - edge_margin - joystick_radius)
	var button_spacing := button_radius * 2.25
	var buttons_x := size.x - edge_margin - button_radius
	var buttons_y := size.y - edge_margin - button_radius
	jump_center = Vector2(buttons_x, buttons_y)
	sprint_center = Vector2(buttons_x - button_spacing, buttons_y)


func _draw() -> void:
	var base_color := Color(0.08, 0.12, 0.14, 0.38)
	var active_color := Color(0.3, 0.68, 0.72, 0.8)
	draw_circle(joystick_center, joystick_radius * 1.25, base_color)
	draw_circle(
		joystick_center + joystick_vector * joystick_radius,
		joystick_radius * 0.48,
		active_color if joystick_touch != -1 else Color(0.72, 0.82, 0.83, 0.58)
	)
	_draw_button(sprint_center, "RUN", sprint_touch != -1)
	_draw_button(jump_center, "JUMP", jump_touch != -1)


func _draw_button(center: Vector2, label: String, pressed: bool) -> void:
	draw_circle(
		center,
		button_radius,
		Color(0.3, 0.68, 0.72, 0.8) if pressed else Color(0.08, 0.12, 0.14, 0.48)
	)
	var font := ThemeDB.fallback_font
	var font_size := maxi(12, roundi(button_radius * 0.36))
	var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(
		font,
		center - Vector2(text_size.x * 0.5, -font_size * 0.35),
		label,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color.WHITE
	)
