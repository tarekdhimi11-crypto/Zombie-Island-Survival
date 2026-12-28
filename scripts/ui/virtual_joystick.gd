extends Control

signal vector_changed(value: Vector2)

@export_range(40.0, 160.0, 1.0) var joystick_radius: float = 88.0
@export_range(0.0, 0.5, 0.01) var deadzone: float = 0.12
@export var base_color := Color(0.12, 0.16, 0.17, 0.72)
@export var knob_color := Color(0.75, 0.79, 0.72, 0.88)

var _touch_index := -1
var _mouse_held := false
var _value := Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if _is_customizing():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_update_value(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_set_value(Vector2.ZERO)
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_value(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_held = event.pressed
		if _mouse_held:
			_update_value(event.position)
		else:
			_set_value(Vector2.ZERO)
		accept_event()
	elif event is InputEventMouseMotion and _mouse_held:
		_update_value(event.position)
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touch_index = -1
		_mouse_held = false
		_set_value(Vector2.ZERO)


func _is_customizing() -> bool:
	var controls := get_tree().get_first_node_in_group("touch_controls")
	return controls != null and controls.is_customizing


func _update_value(pointer_position: Vector2) -> void:
	var center := size * 0.5
	var radius := minf(joystick_radius, minf(size.x, size.y) * 0.5)
	var offset := (pointer_position - center).limit_length(radius)
	var value := Vector2(offset.x / radius, -offset.y / radius)
	if value.length() < deadzone:
		value = Vector2.ZERO
	elif value.length() > 1.0:
		value = value.normalized()
	_set_value(value)


func _set_value(value: Vector2) -> void:
	if _value.is_equal_approx(value):
		return
	_value = value
	vector_changed.emit(_value)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(joystick_radius, minf(size.x, size.y) * 0.5)
	draw_circle(center, radius, base_color)
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.82, 0.84, 0.78, 0.34), 2.0)
	draw_circle(center + Vector2(_value.x, -_value.y) * radius * 0.58, radius * 0.36, knob_color)
