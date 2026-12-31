class_name NpcCharacter
extends CharacterActor
## Story companion / NPC with follow, wait, and conversation behaviors.
## The child follows the hero after the approved event and has no combat abilities.

@export var npc_id: StringName = &"friend"
@export var follow_distance: float = 2.4
@export var catchup_distance: float = 7.0
@export var follow_enabled: bool = false
@export var portrait_color: Color = Color(0.45, 0.38, 0.30)

var is_talking: bool = false


func _physics_process(delta: float) -> void:
	if is_dead or is_talking or not follow_enabled or GameState.is_cinematic or GameState.is_paused:
		stop_moving()
		return
	var target := GameState.player_node
	if target == null or not is_instance_valid(target):
		stop_moving()
		return
	var dist := global_position.distance_to(target.global_position)
	if dist > follow_distance:
		var speed := move_speed
		if dist > catchup_distance:
			speed = move_speed * 1.85
		var offset := (global_position - target.global_position).normalized() * follow_distance
		var destination := target.global_position + offset
		destination.y = IslandTerrain.height_at(destination.x, destination.z)
		move_towards(destination, delta, speed)
	else:
		stop_moving()


func set_following(enabled: bool) -> void:
	follow_enabled = enabled


func look_at_player() -> void:
	if GameState.player_node == null:
		return
	var direction := (GameState.player_node.global_position - global_position).normalized()
	face_direction(direction, 1.0)
