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
	var controls := main.get_node("MobileControls")
	var joystick := controls.get_node("Controls/MovePad/VirtualJoystick")
	var action_cluster := controls.get_node("Controls/ActionCluster")
	if not _check(controls.visible, "Touch controls should be visible in the test build."):
		quit(1)
		return
	if not _check(
		action_cluster.get_child_count() == 11,
		"All requested gameplay buttons must be present."
	):
		quit(1)
		return
	if not _check(
		controls._settings_sliders.size() == 8,
		"All touch customization settings must be available."
	):
		quit(1)
		return
	for button in action_cluster.get_children():
		var action_name := StringName(button.get_meta("action_name", ""))
		if not _check(InputMap.has_action(action_name), "Missing input action: %s" % action_name):
			quit(1)
			return

	var emitted_actions: Array[StringName] = []
	controls.gameplay_action_requested.connect(
		func(action_name: StringName) -> void: emitted_actions.append(action_name)
	)
	var interact: Button = action_cluster.get_node("Interact")
	interact.button_down.emit()
	interact.button_up.emit()
	interact.pressed.emit()
	if not _check(emitted_actions.has(&"interact"), "Interact should emit its gameplay command."):
		quit(1)
		return

	var aim_button: Button = action_cluster.get_node("Aim")
	var aim_position: Vector2 = aim_button.get_global_rect().get_center()
	var run_position: Vector2 = action_cluster.get_node("Run").get_global_rect().get_center()
	_send_button_touch(action_cluster.get_node("Run"), 4, true, run_position)
	_send_button_touch(aim_button, 2, true, aim_position)
	var fire_button: Button = action_cluster.get_node("Fire")
	_send_button_touch(fire_button, 3, true, fire_button.get_global_rect().get_center())
	joystick._gui_input(_touch_event(1, true, joystick.size * 0.5))
	joystick._gui_input(
		_drag_event(1, joystick.size * 0.5 + Vector2(joystick.joystick_radius, 0),
			Vector2(joystick.joystick_radius, 0))
	)
	if not _check(Input.is_action_pressed("run"), "Run should be held while its button is down."):
		quit(1)
		return
	if not _check(Input.is_action_pressed("aim"), "Aim should work simultaneously with run."):
		quit(1)
		return
	if not _check(
		Input.is_action_pressed("fire"),
		"Fire should work simultaneously with aim and movement."
	):
		quit(1)
		return
	if not _check(emitted_actions.has(&"fire"), "The fire button should emit a gameplay command."):
		quit(1)
		return
	if not _check(player._touch_move_vector.x > 0.9, "Touch drag should move the virtual joystick."):
		quit(1)
		return
	await create_timer(0.2).timeout
	if not _check(player.camera.fov < player._default_camera_fov, "Aim should narrow the camera FOV."):
		quit(1)
		return
	if not _check(player.velocity.length() > player.move_speed, "Run should increase movement speed."):
		quit(1)
		return
	_send_button_touch(fire_button, 3, false, fire_button.get_global_rect().get_center())
	_send_button_touch(aim_button, 2, false, aim_position)
	_send_button_touch(action_cluster.get_node("Run"), 4, false, run_position)
	joystick._gui_input(
		_touch_event(1, false, joystick.size * 0.5 + Vector2(joystick.joystick_radius, 0))
	)
	var previous_yaw: float = player.camera_yaw
	var camera_area: Control = controls.get_node("Controls/CameraDragArea")
	camera_area._gui_input(_touch_event(5, true, Vector2(200, 100)))
	camera_area._gui_input(_drag_event(5, Vector2(220, 100), Vector2(20, 0)))
	camera_area._gui_input(_touch_event(5, false, Vector2(220, 100)))
	if not _check(player.camera_yaw < 0.0, "Right-side camera drag should rotate the camera."):
		quit(1)
		return
	if not _check(
		player.camera_yaw < previous_yaw,
		"Touch camera movement should update the camera yaw."
	):
		quit(1)
		return

	var jump_button: Button = action_cluster.get_node("Jump")
	var jump_position: Vector2 = jump_button.get_global_rect().get_center()
	_send_button_touch(jump_button, 8, true, jump_position)
	await create_timer(0.05).timeout
	if not _check(player.velocity.y > 0.0, "The jump button should make the player jump."):
		quit(1)
		return
	_send_button_touch(jump_button, 8, false, jump_position)

	var crouch_button: Button = action_cluster.get_node("Crouch")
	var crouch_position: Vector2 = crouch_button.get_global_rect().get_center()
	_send_button_touch(crouch_button, 9, true, crouch_position)
	await create_timer(0.2).timeout
	var collider := player.get_node("CollisionShape3D")
	if not _check(
		is_equal_approx(collider.shape.height, player.crouched_height),
		"Crouch should resize the collider."
	):
		quit(1)
		return
	_send_button_touch(crouch_button, 9, false, crouch_position)
	var flashlight_button: Button = action_cluster.get_node("Flashlight")
	var flashlight_position: Vector2 = flashlight_button.get_global_rect().get_center()
	_send_button_touch(flashlight_button, 6, true, flashlight_position)
	_send_button_touch(flashlight_button, 6, false, flashlight_position)
	await create_timer(0.2).timeout
	if not _check(
		player.get_node("CameraPivot/SpringArm3D/Camera3D/Flashlight").visible,
		"Flashlight should toggle on."
	):
		quit(1)
		return

	controls.settings_button.pressed.emit()
	await process_frame
	if not _check(controls._settings_panel.visible, "The control settings panel should open."):
		quit(1)
		return
	if not _check(
		not action_cluster.visible,
		"Gameplay buttons should not overlap the settings panel."
	):
		quit(1)
		return
	var sensitivity_slider: HSlider = controls._settings_sliders["camera_sensitivity"]["slider"]
	var original_sensitivity: float = controls.camera_sensitivity
	var slider_bounds := sensitivity_slider.get_global_rect()
	var slider_ratio := 0.98 if original_sensitivity < 0.0055 else 0.02
	sensitivity_slider._input(
		_touch_event(
			7,
			true,
			Vector2(
				slider_bounds.position.x + slider_bounds.size.x * slider_ratio,
				slider_bounds.get_center().y
			)
		)
	)
	sensitivity_slider._input(
		_touch_event(
			7,
			false,
			Vector2(
				slider_bounds.position.x + slider_bounds.size.x * slider_ratio,
				slider_bounds.get_center().y
			)
		)
	)
	if not _check(
		not is_equal_approx(controls.camera_sensitivity, original_sensitivity),
		"Touch sliders should update control sensitivity."
	):
		quit(1)
		return
	sensitivity_slider.value = original_sensitivity
	controls.settings_button.pressed.emit()
	if not _check(action_cluster.visible, "Gameplay buttons should return when settings close."):
		quit(1)
		return

	print("Touch controls smoke test passed.")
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
