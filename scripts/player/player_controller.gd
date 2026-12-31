extends CharacterBody3D

signal gameplay_action_requested(action_name: StringName)

@export var move_speed: float = 5.0
@export_range(1.0, 2.5, 0.05) var run_speed_multiplier: float = 1.65
@export_range(0.25, 0.9, 0.05) var crouch_speed_multiplier: float = 0.55
@export_range(0.9, 1.6, 0.05) var crouched_height: float = 1.2
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.0025
@export var camera_smoothing: float = 22.0
@export var turn_smoothing: float = 18.0
@export_range(40.0, 70.0, 1.0) var aim_camera_fov: float = 52.0
@export_range(0.001, 0.01, 0.0005) var camera_sensitivity: float = 0.004
@export_range(0.0005, 0.006, 0.00025) var aim_sensitivity: float = 0.00175

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var character: PlayerCharacterPrototype = $VisualRoot
@onready var flashlight: SpotLight3D = $CameraPivot/SpringArm3D/Camera3D/Flashlight

var camera_yaw: float = 0.0
var camera_pitch: float = -0.16
var _touch_move_vector := Vector2.ZERO
var _was_airborne := false
var _air_time := 0.0
var _standing_height := 1.8
var _is_crouching := false
var _default_camera_fov := 70.0


func _ready() -> void:
	# Stick to the ground over crests and downhill slopes instead of going
	# airborne between coarse collision triangles.
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(55.0)
	safe_margin = 0.1
	camera_pivot.global_position = global_position + Vector3(0.0, 1.5, 0.0)
	camera_pivot.global_rotation.y = camera_yaw
	spring_arm.add_excluded_object(get_rid())
	spring_arm.rotation.x = camera_pitch
	add_to_group("player")
	camera.current = true
	_default_camera_fov = camera.fov
	gameplay_action_requested.connect(_on_gameplay_action_requested)
	GameState.stats_changed.connect(_on_stats_changed)
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule != null:
		collision_shape.shape = capsule.duplicate()
		_standing_height = capsule.height


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if not OS.has_feature("mobile"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_camera_delta(event.relative, mouse_sensitivity)


func set_touch_move_vector(value: Vector2) -> void:
	_touch_move_vector = value.limit_length(1.0)


func rotate_camera_by_touch(relative: Vector2) -> void:
	var sensitivity := aim_sensitivity if Input.is_action_pressed("aim") else camera_sensitivity
	_apply_camera_delta(relative, sensitivity)


func set_touch_sensitivities(camera_value: float, aim_value: float) -> void:
	camera_sensitivity = camera_value
	aim_sensitivity = aim_value


func receive_mobile_action(action_name: StringName) -> void:
	gameplay_action_requested.emit(action_name)


func _physics_process(delta: float) -> void:
	var keyboard_vector := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)
	var input_vector := (
		_touch_move_vector
		if _touch_move_vector.length_squared() > 0.001
		else keyboard_vector
	).limit_length(1.0)
	if GameState.is_cinematic or GameState.health <= 0.0:
		input_vector = Vector2.ZERO
	var move_direction := _get_move_direction(input_vector)

	_update_crouch()
	if not is_on_floor():
		velocity += get_gravity() * delta
		# Terminal velocity: bounds landing penetration per physics frame and
		# prevents unbounded gravity buildup if contact is ever missed.
		velocity.y = maxf(velocity.y, -18.0)
	elif Input.is_action_just_pressed("jump") and not GameState.is_cinematic:
		velocity.y = jump_velocity

	var current_speed := move_speed
	if _is_crouching:
		current_speed *= crouch_speed_multiplier
	elif Input.is_action_pressed("run"):
		current_speed *= run_speed_multiplier
	if not Input.is_action_pressed("run") and is_on_floor():
		GameState.regenerate_stamina(delta * 14.0)
	velocity.x = move_direction.x * current_speed
	velocity.z = move_direction.z * current_speed
	move_and_slide()
	# Landing reaction after a real fall (not a step down).
	if _was_airborne and is_on_floor():
		if _air_time > 0.22:
			character.play_action(&"land")
		_air_time = 0.0
	elif not is_on_floor():
		_air_time += delta
	_was_airborne = not is_on_floor()
	var movement_state: StringName = &"idle"
	if _is_crouching:
		movement_state = &"crouch"
	elif not is_on_floor():
		movement_state = &"jump"
	elif input_vector.length_squared() > 0.01:
		if Input.is_action_pressed("run"):
			movement_state = &"sprint"
		else:
			movement_state = &"walk"
	character.set_movement_state(movement_state, Input.is_action_pressed("aim"))

	if move_direction.length_squared() > 0.001:
		var target_yaw := _get_facing_yaw(move_direction)
		rotation.y = lerp_angle(rotation.y, target_yaw, _blend(turn_smoothing, delta))

	var pivot_target := global_position + Vector3(0.0, 1.5, 0.0)
	if camera_pivot.global_position.distance_to(pivot_target) > 2.5:
		camera_pivot.global_position = pivot_target
	else:
		camera_pivot.global_position = camera_pivot.global_position.lerp(
			pivot_target, _blend(camera_smoothing, delta)
		)
	camera_pivot.global_rotation.y = camera_yaw
	var target_fov := aim_camera_fov if Input.is_action_pressed("aim") else _default_camera_fov
	camera.fov = lerpf(camera.fov, target_fov, _blend(camera_smoothing, delta))
	if Input.is_action_just_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
	spring_arm.rotation.x = lerp_angle(
		spring_arm.rotation.x,
		camera_pitch,
		_blend(camera_smoothing, delta)
	)


func _update_crouch() -> void:
	var wants_crouch := Input.is_action_pressed("crouch")
	if wants_crouch == _is_crouching:
		return

	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule == null:
		return
	if not wants_crouch and test_move(
		global_transform,
		Vector3.UP * (_standing_height - crouched_height)
	):
		return

	_is_crouching = wants_crouch
	capsule.height = crouched_height if _is_crouching else _standing_height
	collision_shape.position.y = capsule.height * 0.5


func _on_gameplay_action_requested(action_name: StringName) -> void:
	match action_name:
		&"fire":
			character.play_action(&"shoot")
		&"reload":
			character.play_action(&"reload")
		&"melee":
			character.play_action(&"melee_attack")
		&"switch_weapon":
			character.play_action(&"weapon_switch")
		&"interact":
			character.play_action(&"interact")
		&"pickup":
			character.play_action(&"pickup")


func _apply_camera_delta(relative: Vector2, sensitivity: float) -> void:
	camera_yaw -= relative.x * sensitivity
	camera_pitch = clampf(
		camera_pitch - relative.y * sensitivity,
		deg_to_rad(-35.0),
		deg_to_rad(20.0)
	)


func _get_move_direction(input_vector: Vector2) -> Vector3:
	var camera_basis := Basis(Vector3.UP, camera_yaw)
	return camera_basis * Vector3(input_vector.x, 0.0, -input_vector.y)


func _get_facing_yaw(move_direction: Vector3) -> float:
	return atan2(-move_direction.x, -move_direction.z)


func sync_camera() -> void:
	camera_pivot.global_position = global_position + Vector3(0.0, 1.5, 0.0)
	camera_pivot.global_rotation.y = camera_yaw
	spring_arm.rotation.x = camera_pitch


func take_damage(amount: float, _from: Node3D = null) -> void:
	GameState.apply_damage(amount)
	AudioManager.play_sfx(&"hurt")
	if GameState.health > 0.0:
		character.play_action(&"hit")


func _on_stats_changed(new_health: float, _stamina: float) -> void:
	if new_health <= 0.0:
		if not character.is_dead_pose():
			character.end_action()
			character.play_action(&"death")
	elif character.is_dead_pose():
		character.end_action()
		character.play_action(&"get_up")


func _blend(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)
