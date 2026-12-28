extends Button

var _active_touch_index := -1
var _touch_inside := false
var _normal_modulate := Color.WHITE


func _ready() -> void:
	_normal_modulate = modulate
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or disabled:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _active_touch_index == -1 and get_global_rect().has_point(event.position):
			_active_touch_index = event.index
			_touch_inside = true
			modulate = Color(1.0, 0.78, 0.56, _normal_modulate.a)
			button_down.emit()
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _active_touch_index:
			var was_inside := get_global_rect().has_point(event.position)
			_active_touch_index = -1
			_touch_inside = false
			modulate = _normal_modulate
			button_up.emit()
			if was_inside:
				pressed.emit()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _active_touch_index:
		_touch_inside = get_global_rect().has_point(event.position)
		modulate = (
			Color(1.0, 0.78, 0.56, _normal_modulate.a)
			if _touch_inside
			else _normal_modulate
		)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _active_touch_index != -1:
		_active_touch_index = -1
		_touch_inside = false
		modulate = _normal_modulate
		button_up.emit()
