extends HSlider

var _active_touch_index := -1


func _ready() -> void:
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _active_touch_index == -1 and get_global_rect().has_point(event.position):
			_active_touch_index = event.index
			_set_value_from_position(event.position.x)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _active_touch_index:
			_active_touch_index = -1
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _active_touch_index:
		_set_value_from_position(event.position.x)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_active_touch_index = -1


func _set_value_from_position(screen_x: float) -> void:
	var bounds := get_global_rect()
	if bounds.size.x <= 0.0:
		return
	var ratio := clampf((screen_x - bounds.position.x) / bounds.size.x, 0.0, 1.0)
	value = lerpf(min_value, max_value, ratio)
