extends Button

var _active_touch_index := -1
var _touch_inside := false
var _normal_modulate := Color.WHITE
const ACTION_LABELS := {
	&"run": "الركض",
	&"crouch": "انحناء",
	&"interact": "تفاعل",
	&"reload": "تلقيم",
	&"melee": "هجوم",
	&"switch_weapon": "سلاح",
	&"flashlight": "ضوء",
	&"heal": "علاج",
	&"aim": "تصويب",
	&"fire": "إطلاق",
	&"jump": "قفز",
}


func _ready() -> void:
	_normal_modulate = modulate
	set_process_input(true)
	var action_name := StringName(get_meta("action_name", ""))
	if ACTION_LABELS.has(action_name):
		tooltip_text = ACTION_LABELS[action_name]
		set_meta("accessibility_label", ACTION_LABELS[action_name])
		text = ""


func _draw() -> void:
	var action_name := StringName(get_meta("action_name", ""))
	if not ACTION_LABELS.has(action_name):
		return
	var color := Color(0.9, 0.91, 0.83) if _active_touch_index == -1 else Color(1, 0.76, 0.48)
	var center := size * 0.5
	var scale_factor := minf(size.x, size.y) / 76.0
	var width := 2.6 * scale_factor
	match action_name:
		&"run":
			_draw_chevron(center + Vector2(-7, -5) * scale_factor, color, width, scale_factor)
			_draw_chevron(center + Vector2(5, -5) * scale_factor, color, width, scale_factor)
			draw_line(center + Vector2(-11, 9) * scale_factor, center + Vector2(11, 9) * scale_factor, color, width)
		&"crouch":
			draw_circle(center + Vector2(0, -12) * scale_factor, 5 * scale_factor, color)
			draw_line(center + Vector2(0, -6) * scale_factor, center + Vector2(7, 5) * scale_factor, color, width)
			draw_line(center + Vector2(7, 5) * scale_factor, center + Vector2(-7, 7) * scale_factor, color, width)
			draw_line(center + Vector2(-7, 7) * scale_factor, center + Vector2(-14, 13) * scale_factor, color, width)
			draw_line(center + Vector2(7, 5) * scale_factor, center + Vector2(15, 13) * scale_factor, color, width)
		&"interact":
			draw_rect(Rect2(center + Vector2(-12, -17) * scale_factor, Vector2(23, 34) * scale_factor), color, false, width)
			draw_circle(center + Vector2(6, 1) * scale_factor, 2 * scale_factor, color)
		&"reload":
			draw_arc(center, 13 * scale_factor, deg_to_rad(35), deg_to_rad(325), 28, color, width)
			_draw_arrow_head(
				center + Vector2(11, -8) * scale_factor,
				Vector2(1, -1),
				color,
				width,
				scale_factor
			)
		&"melee":
			draw_line(center + Vector2(-13, -13) * scale_factor, center + Vector2(13, 13) * scale_factor, color, width)
			draw_line(center + Vector2(13, -13) * scale_factor, center + Vector2(-13, 13) * scale_factor, color, width)
			draw_line(center + Vector2(-17, -17) * scale_factor, center + Vector2(-9, -17) * scale_factor, color, width)
		&"switch_weapon":
			draw_line(center + Vector2(-15, -7) * scale_factor, center + Vector2(12, -7) * scale_factor, color, width)
			_draw_arrow_head(
				center + Vector2(13, -7) * scale_factor,
				Vector2(1, 0),
				color,
				width,
				scale_factor
			)
			draw_line(center + Vector2(15, 8) * scale_factor, center + Vector2(-12, 8) * scale_factor, color, width)
			_draw_arrow_head(
				center + Vector2(-13, 8) * scale_factor,
				Vector2(-1, 0),
				color,
				width,
				scale_factor
			)
		&"flashlight":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-5, -12) * scale_factor,
				center + Vector2(5, -12) * scale_factor,
				center + Vector2(8, 7) * scale_factor,
				center + Vector2(-8, 7) * scale_factor
			]), color)
			draw_line(center + Vector2(-6, 13) * scale_factor, center + Vector2(6, 13) * scale_factor, color, width)
			draw_line(center + Vector2(-15, -11) * scale_factor, center + Vector2(-20, -16) * scale_factor, color, width)
			draw_line(center + Vector2(15, -11) * scale_factor, center + Vector2(20, -16) * scale_factor, color, width)
		&"heal":
			draw_rect(Rect2(center + Vector2(-4, -15) * scale_factor, Vector2(8, 30) * scale_factor), color)
			draw_rect(Rect2(center + Vector2(-15, -4) * scale_factor, Vector2(30, 8) * scale_factor), color)
		&"aim":
			draw_arc(center, 14 * scale_factor, 0, TAU, 36, color, width)
			draw_line(center + Vector2(-19, 0) * scale_factor, center + Vector2(-7, 0) * scale_factor, color, width)
			draw_line(center + Vector2(7, 0) * scale_factor, center + Vector2(19, 0) * scale_factor, color, width)
			draw_line(center + Vector2(0, -19) * scale_factor, center + Vector2(0, -7) * scale_factor, color, width)
			draw_line(center + Vector2(0, 7) * scale_factor, center + Vector2(0, 19) * scale_factor, color, width)
		&"fire":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -17) * scale_factor,
				center + Vector2(4, -5) * scale_factor,
				center + Vector2(16, -10) * scale_factor,
				center + Vector2(8, 0) * scale_factor,
				center + Vector2(18, 7) * scale_factor,
				center + Vector2(5, 7) * scale_factor,
				center + Vector2(0, 18) * scale_factor,
				center + Vector2(-5, 7) * scale_factor,
				center + Vector2(-18, 7) * scale_factor,
				center + Vector2(-8, 0) * scale_factor,
				center + Vector2(-16, -10) * scale_factor,
				center + Vector2(-4, -5) * scale_factor,
			]), color)
		&"jump":
			_draw_chevron(center + Vector2(0, -7) * scale_factor, color, width, scale_factor)
			draw_line(center + Vector2(0, -7) * scale_factor, center + Vector2(0, 13) * scale_factor, color, width)
			draw_circle(center + Vector2(0, -16) * scale_factor, 4 * scale_factor, color)


func _draw_chevron(origin: Vector2, color: Color, width: float, scale_factor: float) -> void:
	draw_line(
		origin + Vector2(-6, 5) * scale_factor,
		origin + Vector2(0, -3) * scale_factor,
		color,
		width
	)
	draw_line(
		origin + Vector2(0, -3) * scale_factor,
		origin + Vector2(6, 5) * scale_factor,
		color,
		width
	)


func _draw_arrow_head(
	tip: Vector2,
	direction: Vector2,
	color: Color,
	width: float,
	scale_factor: float
) -> void:
	var perpendicular := Vector2(-direction.y, direction.x)
	draw_line(
		tip,
		tip - direction * 8.0 * scale_factor + perpendicular * 5.0 * scale_factor,
		color,
		width
	)
	draw_line(
		tip,
		tip - direction * 8.0 * scale_factor - perpendicular * 5.0 * scale_factor,
		color,
		width
	)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or disabled or _is_customizing():
		return
	if event is InputEventScreenTouch:
		if event.pressed and _active_touch_index == -1 and get_global_rect().has_point(event.position):
			_active_touch_index = event.index
			_touch_inside = true
			modulate = Color(1.0, 0.78, 0.56, _normal_modulate.a)
			queue_redraw()
			button_down.emit()
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _active_touch_index:
			var was_inside := get_global_rect().has_point(event.position)
			_active_touch_index = -1
			_touch_inside = false
			modulate = _normal_modulate
			queue_redraw()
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
		queue_redraw()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _active_touch_index != -1:
		_active_touch_index = -1
		_touch_inside = false
		modulate = _normal_modulate
		queue_redraw()
		button_up.emit()


func set_touch_opacity(value: float) -> void:
	_normal_modulate.a = value
	modulate.a = value


func _is_customizing() -> bool:
	var current: Node = self
	while current != null:
		if current.name == "CustomizeControlsPanel":
			return false
		current = current.get_parent()
	var controls := get_tree().get_first_node_in_group("touch_controls")
	return controls != null and controls.is_customizing
