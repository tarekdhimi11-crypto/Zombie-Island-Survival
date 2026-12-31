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
		# Pictogram-only circles were unidentifiable on phones (users could
		# not tell RUN from CROUCH); keep the icon, add a short label below.
		text = ACTION_LABELS[action_name]
		add_theme_font_size_override("font_size", 13)
		resized.connect(_update_font_size)
		call_deferred("_update_font_size")


func _update_font_size() -> void:
	add_theme_font_size_override("font_size", clampi(int(size.x * 0.17), 12, 22))


func _draw() -> void:
	var action_name := StringName(get_meta("action_name", ""))
	if not ACTION_LABELS.has(action_name):
		return
	var color := Color(0.9, 0.91, 0.83) if _active_touch_index == -1 else Color(1, 0.76, 0.48)
	var center := size * 0.5 + Vector2(0, -7)
	var scale_factor := minf(size.x, size.y) / 76.0
	var width := 2.6 * scale_factor
	match action_name:
		&"run":
			_draw_person(center, color, width, scale_factor, &"run")
		&"crouch":
			_draw_person(center, color, width, scale_factor, &"crouch")
		&"interact":
			_draw_hand(center, color, width, scale_factor)
		&"reload":
			_draw_magazine(center, color, width, scale_factor)
		&"melee":
			_draw_fist(center, color, width, scale_factor)
		&"switch_weapon":
			_draw_weapon(center + Vector2(-1, 0) * scale_factor, color, width, scale_factor, true)
			_draw_weapon(center + Vector2(2, 1) * scale_factor, color, width, scale_factor, false)
		&"flashlight":
			_draw_flashlight(center, color, width, scale_factor)
		&"heal":
			_draw_medkit(center, color, width, scale_factor)
		&"aim":
			draw_arc(center, 14 * scale_factor, 0, TAU, 36, color, width)
			draw_line(center + Vector2(-19, 0) * scale_factor, center + Vector2(-7, 0) * scale_factor, color, width)
			draw_line(center + Vector2(7, 0) * scale_factor, center + Vector2(19, 0) * scale_factor, color, width)
			draw_line(center + Vector2(0, -19) * scale_factor, center + Vector2(0, -7) * scale_factor, color, width)
			draw_line(center + Vector2(0, 7) * scale_factor, center + Vector2(0, 19) * scale_factor, color, width)
		&"fire":
			_draw_bullet(center, color, width, scale_factor)
		&"jump":
			_draw_person(center, color, width, scale_factor, &"jump")


func _draw_person(center: Vector2, color: Color, width: float, scale_factor: float, pose: StringName) -> void:
	var head_offset := Vector2.ZERO
	var torso_start := Vector2.ZERO
	var torso_end := Vector2.ZERO
	var arm_start := Vector2.ZERO
	var arm_end_a := Vector2.ZERO
	var arm_end_b := Vector2.ZERO
	var leg_start := Vector2.ZERO
	var leg_end_a := Vector2.ZERO
	var leg_end_b := Vector2.ZERO
	match pose:
		&"run":
			head_offset = Vector2(-1, -12)
			torso_start = Vector2(0, -7)
			torso_end = Vector2(2, 5)
			arm_start = Vector2(0, -4)
			arm_end_a = Vector2(-10, -9)
			arm_end_b = Vector2(9, -1)
			leg_start = torso_end
			leg_end_a = Vector2(-8, 13)
			leg_end_b = Vector2(12, 10)
		&"crouch":
			head_offset = Vector2(-5, -8)
			torso_start = Vector2(-1, -3)
			torso_end = Vector2(7, 4)
			arm_start = Vector2(1, -1)
			arm_end_a = Vector2(8, 8)
			arm_end_b = Vector2(-6, 4)
			leg_start = torso_end
			leg_end_a = Vector2(-8, 12)
			leg_end_b = Vector2(13, 11)
		&"jump":
			head_offset = Vector2(0, -13)
			torso_start = Vector2(0, -8)
			torso_end = Vector2(0, 5)
			arm_start = Vector2(0, -5)
			arm_end_a = Vector2(-12, -13)
			arm_end_b = Vector2(12, -13)
			leg_start = torso_end
			leg_end_a = Vector2(-11, 13)
			leg_end_b = Vector2(11, 13)
	draw_circle(center + head_offset * scale_factor, 4.2 * scale_factor, color)
	_scaled_line(center, torso_start, torso_end, color, width, scale_factor)
	_scaled_line(center, arm_start, arm_end_a, color, width, scale_factor)
	_scaled_line(center, arm_start, arm_end_b, color, width, scale_factor)
	_scaled_line(center, leg_start, leg_end_a, color, width, scale_factor)
	_scaled_line(center, leg_start, leg_end_b, color, width, scale_factor)


func _draw_hand(center: Vector2, color: Color, width: float, scale_factor: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-6, 13) * scale_factor,
		center + Vector2(-7, 1) * scale_factor,
		center + Vector2(-6, -9) * scale_factor,
		center + Vector2(-3, -11) * scale_factor,
		center + Vector2(-1, -2) * scale_factor,
		center + Vector2(0, -16) * scale_factor,
		center + Vector2(4, -16) * scale_factor,
		center + Vector2(5, -3) * scale_factor,
		center + Vector2(7, -14) * scale_factor,
		center + Vector2(11, -13) * scale_factor,
		center + Vector2(10, -1) * scale_factor,
		center + Vector2(13, -9) * scale_factor,
		center + Vector2(16, -6) * scale_factor,
		center + Vector2(12, 7) * scale_factor,
		center + Vector2(5, 15) * scale_factor,
	]), color)
	draw_line(center + Vector2(-6, 13) * scale_factor, center + Vector2(5, 15) * scale_factor, color, width)


func _draw_magazine(center: Vector2, color: Color, width: float, scale_factor: float) -> void:
	var magazine := PackedVector2Array([
		center + Vector2(-7, -13) * scale_factor,
		center + Vector2(7, -13) * scale_factor,
		center + Vector2(7, 11) * scale_factor,
		center + Vector2(3, 16) * scale_factor,
		center + Vector2(-7, 16) * scale_factor,
	])
	draw_colored_polygon(magazine, color)
	draw_line(center + Vector2(-3, -8) * scale_factor, center + Vector2(-3, 10) * scale_factor, Color(0.1, 0.13, 0.13), width)
	draw_line(center + Vector2(1, -8) * scale_factor, center + Vector2(1, 10) * scale_factor, Color(0.1, 0.13, 0.13), width)
	draw_line(center + Vector2(-10, -16) * scale_factor, center + Vector2(10, -16) * scale_factor, color, width)


func _draw_fist(center: Vector2, color: Color, width: float, scale_factor: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-14, -5) * scale_factor,
		center + Vector2(-12, -13) * scale_factor,
		center + Vector2(-7, -13) * scale_factor,
		center + Vector2(-6, -16) * scale_factor,
		center + Vector2(-1, -16) * scale_factor,
		center + Vector2(0, -13) * scale_factor,
		center + Vector2(5, -13) * scale_factor,
		center + Vector2(6, -10) * scale_factor,
		center + Vector2(11, -10) * scale_factor,
		center + Vector2(14, -5) * scale_factor,
		center + Vector2(11, 7) * scale_factor,
		center + Vector2(4, 12) * scale_factor,
		center + Vector2(-7, 10) * scale_factor,
		center + Vector2(-13, 4) * scale_factor,
	]), color)
	draw_line(center + Vector2(-7, -10) * scale_factor, center + Vector2(9, -7) * scale_factor, Color(0.12, 0.14, 0.14), width)
	draw_line(center + Vector2(-8, -4) * scale_factor, center + Vector2(10, -2) * scale_factor, Color(0.12, 0.14, 0.14), width)


func _draw_weapon(
	center: Vector2,
	color: Color,
	width: float,
	scale_factor: float,
	diagonal_up: bool
) -> void:
	var direction := Vector2(0.7, -0.7) if diagonal_up else Vector2(-0.7, -0.7)
	var perpendicular := Vector2(-direction.y, direction.x)
	var barrel_start := center - direction * 13.0 * scale_factor
	var barrel_end := center + direction * 6.0 * scale_factor
	draw_line(barrel_start, barrel_end, color, width * 1.4)
	draw_line(barrel_start - perpendicular * 2.0 * scale_factor, barrel_end - perpendicular * 2.0 * scale_factor, color, width)
	draw_line(barrel_start + perpendicular * 2.0 * scale_factor, barrel_end + perpendicular * 2.0 * scale_factor, color, width)
	draw_line(
		barrel_end,
		barrel_end + direction * 5.0 * scale_factor + perpendicular * 4.0 * scale_factor,
		color,
		width
	)
	draw_line(
		barrel_end,
		barrel_end + direction * 5.0 * scale_factor - perpendicular * 4.0 * scale_factor,
		color,
		width
	)


func _draw_flashlight(center: Vector2, color: Color, width: float, scale_factor: float) -> void:
	var axis := Vector2(0.7, -0.7)
	var side := Vector2(-axis.y, axis.x)
	var handle_start := center - axis * 10.0 * scale_factor
	var head_start := center + axis * 5.0 * scale_factor
	var head_end := center + axis * 13.0 * scale_factor
	draw_line(handle_start, head_start, color, width * 2.0)
	draw_line(head_start - side * 4.0 * scale_factor, head_end - side * 6.0 * scale_factor, color, width)
	draw_line(head_start + side * 4.0 * scale_factor, head_end + side * 6.0 * scale_factor, color, width)
	draw_line(head_end - side * 6.0 * scale_factor, head_end + side * 6.0 * scale_factor, color, width)
	draw_line(center - axis * 16.0 * scale_factor, handle_start, color, width)


func _draw_medkit(center: Vector2, color: Color, width: float, scale_factor: float) -> void:
	draw_rect(
		Rect2(center + Vector2(-15, -8) * scale_factor, Vector2(30, 21) * scale_factor),
		color,
		false,
		width
	)
	draw_arc(center + Vector2(0, -8) * scale_factor, 6 * scale_factor, PI, TAU, 16, color, width)
	draw_rect(Rect2(center + Vector2(-3, -4) * scale_factor, Vector2(6, 13) * scale_factor), color)
	draw_rect(Rect2(center + Vector2(-7, 0) * scale_factor, Vector2(14, 5) * scale_factor), color)


func _draw_bullet(center: Vector2, color: Color, width: float, scale_factor: float) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0, -17) * scale_factor,
		center + Vector2(6, -9) * scale_factor,
		center + Vector2(6, 8) * scale_factor,
		center + Vector2(4, 13) * scale_factor,
		center + Vector2(-4, 13) * scale_factor,
		center + Vector2(-6, 8) * scale_factor,
		center + Vector2(-6, -9) * scale_factor,
	]), color)
	draw_line(center + Vector2(-6, 7) * scale_factor, center + Vector2(6, 7) * scale_factor, Color(0.12, 0.14, 0.14), width)


func _scaled_line(
	center: Vector2,
	start: Vector2,
	end: Vector2,
	color: Color,
	width: float,
	scale_factor: float
) -> void:
	draw_line(center + start * scale_factor, center + end * scale_factor, color, width)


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
