extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	if not _check(main_scene != null, "The main scene must load."):
		quit(1)
		return
	var main := main_scene.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var player := main.get_node("Player")
	var character: PlayerCharacterPrototype = player.get_node("VisualRoot")
	var controls := main.get_node("MobileControls")
	var joystick: Control = controls.get_node("Controls/MovePad/VirtualJoystick")
	var controls_root: Control = controls.get_node("Controls")
	var run_button: Button = controls_root.get_node("Run")
	var aim_button: Button = controls_root.get_node("Aim")
	var fire_button: Button = controls_root.get_node("Fire")
	var run_style := run_button.get_theme_stylebox("normal") as StyleBoxFlat

	if not _check(controls.visible, "Touch controls should be visible in the test build."):
		quit(1)
		return
	if not _check(
		controls._custom_controls.size() == 12,
		"Every gameplay control should be independently customizable."
	):
		quit(1)
		return
	if not _check(
		run_button.text == "الركض" and run_style.corner_radius_top_left >= 48,
		"Gameplay controls should use labelled circular buttons (icon + Arabic label)."
	):
		quit(1)
		return
	for item_id in controls._custom_controls:
		var control: Control = controls._custom_controls[item_id]["control"]
		var action_name := StringName(control.get_meta("action_name", ""))
		if action_name != &"" and not _check(
			InputMap.has_action(action_name),
			"Missing input action: %s" % action_name
		):
			quit(1)
			return
	controls._reset_all_controls()

	var emitted_actions: Array[StringName] = []
	controls.gameplay_action_requested.connect(
		func(action_name: StringName) -> void: emitted_actions.append(action_name)
	)
	_send_button_touch(
		controls_root.get_node("Interact"),
		1,
		true,
		controls_root.get_node("Interact").get_global_rect().get_center()
	)
	_send_button_touch(
		controls_root.get_node("Interact"),
		1,
		false,
		controls_root.get_node("Interact").get_global_rect().get_center()
	)
	if not _check(emitted_actions.has(&"interact"), "Interact should emit its gameplay command."):
		quit(1)
		return
	await create_timer(1.0).timeout

	_send_button_touch(run_button, 4, true, run_button.get_global_rect().get_center())
	_send_button_touch(aim_button, 2, true, aim_button.get_global_rect().get_center())
	_send_button_touch(fire_button, 3, true, fire_button.get_global_rect().get_center())
	joystick._gui_input(_touch_event(1, true, joystick.size * 0.5))
	joystick._gui_input(
		_drag_event(
			1,
			joystick.size * 0.5 + Vector2(joystick.joystick_radius, 0),
			Vector2(joystick.joystick_radius, 0)
		)
	)
	if not _check(Input.is_action_pressed("run"), "Run should be held while its button is down."):
		quit(1)
		return
	if not _check(Input.is_action_pressed("aim"), "Aim should work with run."):
		quit(1)
		return
	if not _check(Input.is_action_pressed("fire"), "Fire should work with aim and movement."):
		quit(1)
		return
	if not _check(
		character.animation_player.current_animation == &"shoot",
		"Firing should trigger the shoot animation."
	):
		quit(1)
		return
	if not _check(player._touch_move_vector.x > 0.9, "The joystick should produce analog movement."):
		quit(1)
		return
	await create_timer(0.2).timeout
	if not _check(player.camera.fov < player._default_camera_fov, "Aim should narrow the camera FOV."):
		quit(1)
		return
	if not _check(player.velocity.length() > player.move_speed, "Run should increase movement speed."):
		quit(1)
		return
	if not _check(emitted_actions.has(&"fire"), "Fire should emit its gameplay command."):
		quit(1)
		return

	_send_button_touch(fire_button, 3, false, fire_button.get_global_rect().get_center())
	_send_button_touch(aim_button, 2, false, aim_button.get_global_rect().get_center())
	_send_button_touch(run_button, 4, false, run_button.get_global_rect().get_center())
	joystick._gui_input(_touch_event(1, false, joystick.size * 0.5))

	var camera_yaw_before: float = player.camera_yaw
	var camera_area: Control = controls.get_node("Controls/CameraDragArea")
	camera_area._gui_input(_touch_event(5, true, Vector2(200, 100)))
	camera_area._gui_input(_drag_event(5, Vector2(220, 100), Vector2(20, 0)))
	camera_area._gui_input(_touch_event(5, false, Vector2(220, 100)))
	if not _check(
		player.camera_yaw < camera_yaw_before,
		"Right-side drag should rotate the camera."
	):
		quit(1)
		return

	# Wait until the player is actually grounded (spawn drop varies with terrain).
	var grounded_wait := 0.0
	while not player.is_on_floor() and grounded_wait < 3.0:
		await create_timer(0.05).timeout
		grounded_wait += 0.05
	var jump_button: Button = controls_root.get_node("Jump")
	_send_button_touch(jump_button, 8, true, jump_button.get_global_rect().get_center())
	await create_timer(0.05).timeout
	if not _check(player.velocity.y > 0.0, "Jump should move the player upward."):
		quit(1)
		return
	_send_button_touch(jump_button, 8, false, jump_button.get_global_rect().get_center())

	var crouch_button: Button = controls_root.get_node("Crouch")
	_send_button_touch(crouch_button, 9, true, crouch_button.get_global_rect().get_center())
	await create_timer(0.2).timeout
	if not _check(
		is_equal_approx(player.get_node("CollisionShape3D").shape.height, player.crouched_height),
		"Crouch should resize the collider."
	):
		quit(1)
		return
	_send_button_touch(crouch_button, 9, false, crouch_button.get_global_rect().get_center())
	var flashlight_button: Button = controls_root.get_node("Flashlight")
	_send_button_touch(flashlight_button, 6, true, flashlight_button.get_global_rect().get_center())
	_send_button_touch(flashlight_button, 6, false, flashlight_button.get_global_rect().get_center())
	await create_timer(0.05).timeout
	if not _check(
		player.get_node("CameraPivot/SpringArm3D/Camera3D/Flashlight").visible,
		"Flashlight should toggle on."
	):
		quit(1)
		return

	controls._toggle_customize()
	if not _check(controls.is_customizing, "Customize Controls should open."):
		quit(1)
		return
	var original_run_position: Vector2 = run_button.position
	var original_run_size: Vector2 = run_button.size
	var original_run_opacity: float = run_button.modulate.a
	var original_aim_size: Vector2 = aim_button.size
	var drag_start := run_button.get_global_rect().get_center()
	controls._input(_touch_event(10, true, drag_start))
	controls._input(_drag_event(10, drag_start + Vector2(24, 12), Vector2(24, 12)))
	controls._input(_touch_event(10, false, drag_start + Vector2(24, 12)))
	if not _check(
		not run_button.position.is_equal_approx(original_run_position),
		"Controls should be draggable in the live preview."
	):
		quit(1)
		return
	controls._select_control(&"run")
	controls._on_selected_setting_changed(0.8, "x")
	controls._on_selected_setting_changed(0.75, "y")
	controls._on_selected_setting_changed(112.0, "size")
	controls._on_selected_setting_changed(0.45, "opacity")
	if not _check(
		run_button.position != original_run_position
		and is_equal_approx(run_button.size.x, 112.0)
		and is_equal_approx(run_button.modulate.a, 0.45),
		"Position, size, and opacity should update live."
	):
		quit(1)
		return
	if not _check(
		is_equal_approx(aim_button.size.x, original_aim_size.x),
		"Changing one control must not affect another."
	):
		quit(1)
		return
	var saved_config := ConfigFile.new()
	if not _check(
		saved_config.load(controls.SETTINGS_PATH) == OK
		and is_equal_approx(saved_config.get_value("element:run", "size", 0.0), 112.0)
		and is_equal_approx(saved_config.get_value("element:run", "opacity", 0.0), 0.45),
		"Each control's settings should persist independently."
	):
		quit(1)
		return
	var controls_scene := load("res://scenes/ui/mobile_controls.tscn") as PackedScene
	var restored_controls := controls_scene.instantiate()
	root.add_child(restored_controls)
	await process_frame
	await process_frame
	var restored_run: Control = restored_controls.get_node("Controls/Run")
	if not _check(
		is_equal_approx(restored_run.size.x, 112.0)
		and is_equal_approx(restored_run.modulate.a, 0.45),
		"Saved control settings should load when the UI is recreated."
	):
		quit(1)
		return
	restored_controls.queue_free()
	controls._reset_control(&"run")
	var run_default_position: Vector2 = (
		Vector2(controls._custom_controls[&"run"]["default_position"]) * controls_root.size
	)
	if not _check(
		run_button.position.is_equal_approx(run_default_position)
		and run_button.size.is_equal_approx(original_run_size)
		and is_equal_approx(run_button.modulate.a, original_run_opacity),
		"Reset should restore a single control's defaults."
	):
		quit(1)
		return
	controls._set_control_visibility(false, &"heal")
	if not _check(not controls_root.get_node("Heal").visible, "Optional controls should be hideable."):
		quit(1)
		return
	controls._reset_control(&"heal")
	if not _check(controls_root.get_node("Heal").visible, "Reset should restore visibility."):
		quit(1)
		return
	controls._reset_all_controls()
	if not _check(
		run_button.position.is_equal_approx(run_default_position),
		"Reset all should restore the default layout."
	):
		quit(1)
		return
	controls._toggle_customize()
	if not _check(not controls.is_customizing, "Customize Controls should close."):
		quit(1)
		return

	player.camera_yaw = 0.0
	var directions: Array[Vector2] = [
		Vector2.UP,
		Vector2.DOWN,
		Vector2.LEFT,
		Vector2.RIGHT,
		Vector2(-1, 1).normalized(),
		Vector2(1, 1).normalized(),
		Vector2(-1, -1).normalized(),
		Vector2(1, -1).normalized(),
	]
	for input_direction in directions:
		var movement: Vector3 = player._get_move_direction(input_direction)
		var expected := Vector3(input_direction.x, 0.0, -input_direction.y)
		if not _check(
			movement.is_equal_approx(expected),
			"Movement should preserve all eight joystick directions."
		):
			quit(1)
			return
		var facing_yaw: float = player._get_facing_yaw(movement)
		var facing_direction: Vector3 = Basis(Vector3.UP, facing_yaw) * Vector3.FORWARD
		if not _check(
			facing_direction.normalized().dot(movement.normalized()) > 0.999,
			"Character should face the movement direction, including diagonals."
		):
			quit(1)
			return

	player.camera_yaw = 0.73
	for input_direction in directions:
		var movement: Vector3 = player._get_move_direction(input_direction)
		var facing_yaw: float = player._get_facing_yaw(movement)
		var facing_direction: Vector3 = Basis(Vector3.UP, facing_yaw) * Vector3.FORWARD
		if not _check(
			facing_direction.normalized().dot(movement.normalized()) > 0.999,
			"Facing should follow movement after rotating the camera."
		):
			quit(1)
			return

	print("Touch controls and eight-direction facing tests passed.")
	quit()


func _touch_event(index: int, pressed: bool, position: Vector2) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = position
	return event


func _drag_event(index: int, position: Vector2, relative: Vector2) -> InputEventScreenDrag:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	return event


func _send_button_touch(button: Control, index: int, pressed: bool, position: Vector2) -> void:
	button._input(_touch_event(index, pressed, position))


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
