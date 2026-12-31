class_name CharacterActor
extends CharacterBody3D
## Base CharacterBody3D for story NPCs and zombies sharing the articulated rig.

@export var appearance: CharacterAppearance
@export var move_speed: float = 2.6
@export var max_health: float = 60.0
@export var collision_radius: float = 0.36
@export var collision_height: float = 1.75

var health: float = 60.0
var is_dead: bool = false
var is_staggered: bool = false

@onready var rig: CharacterRig = get_node_or_null("RigRoot") as CharacterRig


func _ready() -> void:
	health = max_health
	if rig != null:
		rig.appearance = appearance
		rig.scale = Vector3.ONE * (collision_height / 1.75)
	var capsule := CapsuleShape3D.new()
	capsule.radius = collision_radius
	capsule.height = collision_height
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = collision_height * 0.5
	add_child(shape)


func move_towards(target: Vector3, delta: float, speed: float = -1.0) -> float:
	if is_dead or is_staggered:
		return INF
	var to_target := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var distance := to_target.length()
	if distance < 0.05:
		if rig != null:
			rig.play_state(&"idle")
		return distance
	var actual_speed := move_speed if speed < 0.0 else speed
	var direction := to_target / distance
	var step := minf(distance, actual_speed * delta)
	velocity.x = direction.x * actual_speed
	velocity.z = direction.z * actual_speed
	if not is_on_floor():
		velocity.y += get_gravity().y * delta
	move_and_slide()
	face_direction(direction, delta)
	if rig != null:
		rig.play_state(&"run" if actual_speed > 4.2 else &"walk")
	return distance


func stop_moving() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if rig != null and not is_dead:
		rig.play_state(&"idle")


func face_direction(direction: Vector3, delta: float) -> void:
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-8.0 * delta))


func take_damage(amount: float, _from: Node3D = null) -> void:
	if is_dead:
		return
	health = maxf(health - amount, 0.0)
	AudioManager.play_sfx(&"zombie_hit")
	if health <= 0.0:
		die()
	else:
		is_staggered = true
		if rig != null:
			rig.play_once(&"hit")
		get_tree().create_timer(0.25).timeout.connect(func() -> void:
			is_staggered = false
		)


func die() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector3.ZERO
	if rig != null:
		rig.play_once(&"die")
	collision_layer = 0
	collision_mask = 1
