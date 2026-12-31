extends Node
## Finds and activates the closest Interactable in front of the player.

signal prompt_changed(text: String)

@export var player_path: NodePath
@export var search_radius: float = 3.6

var _player: Node3D = null
var _current: Interactable = null
var _footstep_timer: float = 0.0


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D


func _physics_process(delta: float) -> void:
	if _player == null or GameState.is_cinematic or GameState.is_paused:
		_set_current(null)
		return
	_find_interactable()
	_update_footsteps(delta)


func _find_interactable() -> void:
	var best: Interactable = null
	var best_score := INF
	var forward := -Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
	for area in get_tree().get_nodes_in_group("interactables"):
		var item := area as Interactable
		if item == null or not item.can_interact(_player):
			continue
		var to_item := item.global_position - _player.global_position
		to_item.y = 0.0
		var distance := to_item.length()
		if distance > minf(search_radius, item.max_distance):
			continue
		var facing := 1.0
		if distance > 0.6:
			facing = forward.dot(to_item.normalized())
			if facing < 0.15:
				continue
		var score := distance - facing * 0.8
		if score < best_score:
			best_score = score
			best = item
	_set_current(best)


func _set_current(value: Interactable) -> void:
	if value == _current:
		return
	_current = value
	prompt_changed.emit(_current.get_prompt() if _current != null else "")


func interact() -> bool:
	if _current == null:
		return false
	var target := _current
	var ok := target.interact(_player)
	if ok and target is Pickup and _player != null and _player.has_signal("gameplay_action_requested"):
		_player.emit_signal("gameplay_action_requested", &"pickup")
	if ok:
		_set_current(null)
	return ok


func current_prompt() -> String:
	return _current.get_prompt() if _current != null else ""


func _update_footsteps(delta: float) -> void:
	var velocity := Vector2(_player.velocity.x, _player.velocity.z)
	if velocity.length() < 1.2 or not _player.is_on_floor():
		return
	_footstep_timer -= delta
	if _footstep_timer <= 0.0:
		_footstep_timer = 0.42 if velocity.length() > 6.0 else 0.58
		AudioManager.play_sfx(&"footstep", randf_range(0.9, 1.15))
		if velocity.length() > 6.0:
			var director := get_tree().get_first_node_in_group("ai_director")
			if director != null and director.has_method("broadcast_noise"):
				director.broadcast_noise(_player.global_position, 12.0)
