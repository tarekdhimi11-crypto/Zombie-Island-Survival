class_name Zombie
extends CharacterActor
## Contextual zombie AI: wander, react to sound, chase by sight, attack,
## search after losing the player, and return to its territory.

enum State { WANDER, INVESTIGATE, CHASE, ATTACK, SEARCH, RETURN, DEAD }

@export var sight_range: float = 28.0
@export var sight_dot: float = 0.25
@export var hearing_range: float = 42.0
@export var attack_range: float = 1.65
@export var attack_damage: float = 10.0
@export var chase_speed: float = 3.2
@export var wander_speed: float = 1.1
@export var variant: int = 0

var state: State = State.WANDER
var home_position: Vector3 = Vector3.ZERO
var last_known_position: Vector3 = Vector3.ZERO
var is_active: bool = true

var _target_point: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _lost_sight_timer: float = 0.0
var _groan_timer: float = 0.0
var _rng := RandomNumberGenerator.new()


## Prepares AI state without building 3D geometry (rig is created on demand).
func prepare(spawn_pos: Vector3, zombie_variant: int) -> void:
	appearance = CharacterAppearance.for_zombie(zombie_variant)
	variant = zombie_variant
	global_position = spawn_pos
	home_position = spawn_pos
	_rng.seed = int(spawn_pos.x * 31.0 + spawn_pos.z * 17.0) & 0x7FFFFFFF
	state = State.WANDER
	_pick_wander_point()


func ensure_rig() -> void:
	if get_node_or_null("RigRoot") == null:
		var zombie_rig := CharacterRig.new()
		zombie_rig.name = "RigRoot"
		zombie_rig.appearance = appearance
		add_child(zombie_rig)
	rig = get_node_or_null("RigRoot") as CharacterRig
	if rig != null:
		rig.play_state(&"walk" if state == State.WANDER else &"run")


func setup(spawn_pos: Vector3, zombie_variant: int) -> void:
	prepare(spawn_pos, zombie_variant)
	ensure_rig()


func _physics_process(delta: float) -> void:
	if not is_active or is_dead or GameState.is_paused or GameState.is_cinematic:
		return
	if GameState.player_node == null or not is_instance_valid(GameState.player_node):
		return
	var player: Node3D = GameState.player_node
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	var can_see := _can_see_player(to_player, distance)

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_groan_timer -= delta
	if _groan_timer <= 0.0 and distance < 24.0:
		_groan_timer = _rng.randf_range(5.0, 12.0)
		AudioManager.play_sfx(&"zombie_groan", _rng.randf_range(0.85, 1.15))

	match state:
		State.WANDER:
			_process_wander(delta, can_see, to_player, distance)
		State.INVESTIGATE:
			_process_investigate(delta, can_see, to_player, distance)
		State.CHASE:
			_process_chase(delta, can_see, player, to_player, distance)
		State.ATTACK:
			_process_attack(delta, player, to_player, distance)
		State.SEARCH:
			_process_search(delta, can_see, to_player, distance)
		State.RETURN:
			_process_return(delta, can_see, to_player, distance)
		State.DEAD:
			stop_moving()


func hear_noise(source: Vector3, radius: float) -> void:
	if is_dead or not is_active:
		return
	var dist := global_position.distance_to(source)
	if dist > mini(radius, hearing_range):
		return
	if state in [State.CHASE, State.ATTACK]:
		last_known_position = source
		return
	last_known_position = source
	_target_point = source
	_state_timer = 7.0
	state = State.INVESTIGATE
	if rig != null:
		rig.play_state(&"walk")


func _can_see_player(to_player: Vector3, distance: float) -> bool:
	if distance > sight_range:
		return false
	if distance < 3.0:
		return true
	var forward := -Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	return forward.dot(to_player.normalized()) >= sight_dot


func _process_wander(delta: float, can_see: bool, to_player: Vector3, distance: float) -> void:
	if can_see:
		_enter_chase()
		return
	_state_timer -= delta
	var remaining := move_towards(Vector3(_target_point.x, global_position.y, _target_point.z), delta, wander_speed)
	if remaining < 1.5 or _state_timer <= 0.0:
		_pick_wander_point()


func _process_investigate(delta: float, can_see: bool, to_player: Vector3, distance: float) -> void:
	if can_see:
		_enter_chase()
		return
	_state_timer -= delta
	var remaining := move_towards(Vector3(_target_point.x, global_position.y, _target_point.z), delta, chase_speed * 0.7)
	if remaining < 1.5 or _state_timer <= 0.0:
		state = State.SEARCH
		_state_timer = 6.0


func _process_chase(delta: float, can_see: bool, player: Node3D, to_player: Vector3, distance: float) -> void:
	if distance <= attack_range and can_see:
		state = State.ATTACK
		if rig != null:
			rig.play_once(&"attack")
		return
	if can_see:
		last_known_position = player.global_position
		_lost_sight_timer = 0.0
		move_towards(player.global_position, delta, chase_speed)
	else:
		_lost_sight_timer += delta
		if _lost_sight_timer > 2.5:
			state = State.SEARCH
			_state_timer = 7.0
			_target_point = last_known_position
		else:
			move_towards(last_known_position, delta, chase_speed)


func _process_attack(delta: float, player: Node3D, to_player: Vector3, distance: float) -> void:
	face_direction(to_player, delta)
	stop_moving()
	if _attack_cooldown <= 0.0 and distance <= attack_range + 0.35:
		_attack_cooldown = 1.35
		if rig != null:
			rig.play_once(&"attack")
		AudioManager.play_sfx(&"zombie_groan")
		if player.has_method("take_damage"):
			player.take_damage(attack_damage, self)
		elif GameState.player_node == player:
			GameState.apply_damage(attack_damage)
	if distance > attack_range + 0.6:
		state = State.CHASE


func _process_search(delta: float, can_see: bool, to_player: Vector3, distance: float) -> void:
	if can_see:
		_enter_chase()
		return
	_state_timer -= delta
	var remaining := move_towards(Vector3(_target_point.x, global_position.y, _target_point.z), delta, wander_speed * 1.3)
	if remaining < 1.5:
		# Look around the last known position before giving up.
		rotation.y += sin(_state_timer * 2.0) * delta * 1.5
	if _state_timer <= 0.0:
		state = State.RETURN


func _process_return(delta: float, can_see: bool, to_player: Vector3, distance: float) -> void:
	if can_see:
		_enter_chase()
		return
	var remaining := move_towards(Vector3(home_position.x, global_position.y, home_position.z), delta, wander_speed)
	if remaining < 2.0:
		state = State.WANDER
		_pick_wander_point()


func _enter_chase() -> void:
	state = State.CHASE
	_lost_sight_timer = 0.0
	if rig != null:
		rig.play_state(&"run")


func _pick_wander_point() -> void:
	_state_timer = _rng.randf_range(5.0, 11.0)
	var angle := _rng.randf_range(0.0, TAU)
	var radius := _rng.randf_range(4.0, 18.0)
	var wx := home_position.x + cos(angle) * radius
	var wz := home_position.z + sin(angle) * radius
	_target_point = Vector3(wx, IslandTerrain.height_at(wx, wz), wz)


func take_damage(amount: float, from: Node3D = null) -> void:
	if is_dead:
		return
	super.take_damage(amount, from)
	if is_dead:
		state = State.DEAD
		collision_layer = 0
		collision_mask = 1
		set_physics_process(false)
	elif state != State.CHASE and state != State.ATTACK:
		if from != null:
			last_known_position = from.global_position
			_target_point = from.global_position
			state = State.INVESTIGATE
			_state_timer = 8.0
