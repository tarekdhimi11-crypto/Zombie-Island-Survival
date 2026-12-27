extends CharacterBody3D

@export var move_speed: float = 5.0
@export var sprint_multiplier: float = 1.6
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.0025
@export var camera_smoothing: float = 12.0
@export var turn_smoothing: float = 12.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D

var camera_yaw: float = 0.0
var camera_pitch: float = -0.16


func _ready() -> void:
	camera_pivot.global_position = global_position + Vector3(0.0, 1.5, 0.0)
	camera_pivot.global_rotation.y = camera_yaw
	spring_arm.add_excluded_object(get_rid())
	spring_arm.rotation.x = camera_pitch


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_camera(event.relative)


func rotate_camera(relative: Vector2) -> void:
	camera_yaw -= relative.x * mouse_sensitivity
	camera_pitch = clampf(
		camera_pitch - relative.y * mouse_sensitivity,
		deg_to_rad(-35.0),
		deg_to_rad(20.0)
	)


func _physics_process(delta: float) -> void:
	var input_vector := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)
	var camera_basis := Basis(Vector3.UP, camera_yaw)
	var move_direction := camera_basis * Vector3(input_vector.x, 0.0, input_vector.y)
	move_direction = move_direction.normalized()
	var current_move_speed := move_speed
	if Input.is_action_pressed("sprint"):
		current_move_speed *= sprint_multiplier

	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity

	velocity.x = move_direction.x * current_move_speed
	velocity.z = move_direction.z * current_move_speed
	move_and_slide()

	if move_direction.length_squared() > 0.001:
		var target_yaw := atan2(move_direction.x, -move_direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, _blend(turn_smoothing, delta))

	camera_pivot.global_position = camera_pivot.global_position.lerp(
		global_position + Vector3(0.0, 1.5, 0.0),
		_blend(camera_smoothing, delta)
	)
	camera_pivot.global_rotation.y = camera_yaw
	spring_arm.rotation.x = lerp_angle(
		spring_arm.rotation.x,
		camera_pitch,
		_blend(camera_smoothing, delta)
	)


func _blend(speed: float, delta: float) -> float:
	return 1.0 - exp(-speed * delta)
