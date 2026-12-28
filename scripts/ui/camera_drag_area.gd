extends Control

signal camera_dragged(delta: Vector2)

var _touch_index := -1
var _mouse_held := false


func _gui_input(event: InputEvent) -> void:
	var controls := get_tree().get_first_node_in_group("touch_controls")
	if controls != null and controls.is_customizing:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			accept_event()
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		camera_dragged.emit(event.relative)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_mouse_held = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and _mouse_held:
		camera_dragged.emit(event.relative)
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_touch_index = -1
		_mouse_held = false
