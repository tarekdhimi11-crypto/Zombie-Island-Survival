extends Node
## Weapons, ammo, melee, reload and hit resolution (attached to the player).
## Uses the existing character prototype's control-driven combat animations.

signal weapon_changed(weapon_id: StringName)
signal ammo_changed(weapon_id: StringName, magazine: int, reserve: int)
signal shot_fired(source: Vector3, noise_radius: float)

const WEAPONS := {
	&"fists": {"label": "Fists", "damage": 14.0, "range": 1.9, "fire_rate": 0.45, "magazine": 0, "melee": true, "noise": 3.0},
	&"crowbar": {"label": "Crowbar", "damage": 32.0, "range": 2.4, "fire_rate": 0.65, "magazine": 0, "melee": true, "noise": 8.0},
	&"pistol": {"label": "Pistol", "damage": 28.0, "range": 75.0, "fire_rate": 0.32, "magazine": 12, "melee": false, "noise": 65.0},
	&"rifle": {"label": "Rifle", "damage": 40.0, "range": 110.0, "fire_rate": 0.14, "magazine": 24, "melee": false, "noise": 95.0},
}

@export var player_path: NodePath

var unlocked: Array[StringName] = [&"crowbar", &"fists"]
var _last_weapon: StringName = &"crowbar"
var current_weapon: StringName = &"crowbar"
var magazines: Dictionary = {&"pistol": 0, &"rifle": 0}
var _cooldown: float = 0.0
var _reloading: float = 0.0
var _player: Node3D = null
var _character: PlayerCharacterPrototype = null
var _camera: Camera3D = null


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	if _player == null:
		_player = get_owner() as Node3D
	_character = _player.get_node_or_null("VisualRoot") as PlayerCharacterPrototype if _player != null else null
	_camera = _player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D if _player != null else null
	GameState.flag_changed.connect(_on_flag_changed)
	weapon_changed.emit(current_weapon)
	_emit_ammo()


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _reloading > 0.0:
		_reloading -= delta
		if _reloading <= 0.0:
			_finish_reload()


func unlock_weapon(weapon_id: StringName, reserve_ammo: int = 24) -> void:
	if not WEAPONS.has(weapon_id):
		return
	if not unlocked.has(weapon_id):
		unlocked.append(weapon_id)
	magazines[weapon_id] = 0
	if not WEAPONS[weapon_id]["melee"]:
		var capacity := int(WEAPONS[weapon_id]["magazine"])
		var loaded := mini(capacity, reserve_ammo)
		magazines[weapon_id] = loaded
		GameState.add_ammo(weapon_id, reserve_ammo - loaded)
	switch_to(weapon_id)


func switch_to(weapon_id: StringName) -> void:
	if not unlocked.has(weapon_id) or _reloading > 0.0:
		return
	if weapon_id != &"fists":
		_last_weapon = weapon_id
	current_weapon = weapon_id
	if _character != null:
		_character.play_action(&"weapon_switch")
	AudioManager.play_sfx(&"reload", 1.4)
	weapon_changed.emit(current_weapon)
	_emit_ammo()


## Holster the weapon (bare fists) or draw the last held weapon again.
## PUBG-style: tapping the equipped slot / SWAP on a held weapon holsters it.
func toggle_holster() -> void:
	if current_weapon == &"fists":
		switch_to(_last_weapon)
	else:
		switch_to(&"fists")


func switch_next() -> void:
	if unlocked.size() < 2:
		return
	var index := unlocked.find(current_weapon)
	switch_to(unlocked[(index + 1) % unlocked.size()])


func fire() -> bool:
	if _cooldown > 0.0 or _reloading > 0.0 or GameState.is_paused or GameState.is_cinematic:
		return false
	var spec: Dictionary = WEAPONS[current_weapon]
	if spec["melee"]:
		return melee_attack()
	var mag := int(magazines.get(current_weapon, 0))
	if mag <= 0:
		reload()
		return false
	magazines[current_weapon] = mag - 1
	_cooldown = float(spec["fire_rate"])
	if _character != null:
		_character.play_action(&"shoot")
	AudioManager.play_sfx(&"gunshot" if current_weapon == &"pistol" else &"rifle_shot")
	_resolve_hits(float(spec["range"]), float(spec["damage"]))
	var noise := float(spec["noise"])
	shot_fired.emit(_player.global_position, noise)
	var director := get_tree().get_first_node_in_group("ai_director")
	if director != null and director.has_method("broadcast_noise"):
		director.broadcast_noise(_player.global_position, noise)
	_emit_ammo()
	return true


func reload() -> bool:
	var spec: Dictionary = WEAPONS[current_weapon]
	if spec["melee"] or _reloading > 0.0:
		return false
	var capacity := int(spec["magazine"])
	if int(magazines.get(current_weapon, 0)) >= capacity:
		return false
	if int(GameState.ammo.get(current_weapon, 0)) <= 0:
		return false
	_reloading = 1.15
	if _character != null:
		_character.play_action(&"reload")
	AudioManager.play_sfx(&"reload")
	return true


func melee_attack() -> bool:
	if _cooldown > 0.0:
		return false
	if not GameState.spend_stamina(12.0):
		return false
	var spec: Dictionary = WEAPONS[current_weapon]
	_cooldown = float(spec["fire_rate"])
	if _character != null:
		_character.play_action(&"melee_attack")
	AudioManager.play_sfx(&"melee", 0.8 if current_weapon == &"fists" else 1.0)
	_resolve_hits(float(spec["range"]), float(spec["damage"]), true)
	return true


func heal() -> bool:
	if GameState.heal(35.0):
		AudioManager.play_sfx(&"pickup")
		return true
	return false


func _finish_reload() -> void:
	var capacity := int(WEAPONS[current_weapon]["magazine"])
	var needed := capacity - int(magazines.get(current_weapon, 0))
	var available := int(GameState.ammo.get(current_weapon, 0))
	var taken := mini(needed, available)
	magazines[current_weapon] = int(magazines.get(current_weapon, 0)) + taken
	GameState.ammo[current_weapon] = available - taken
	_emit_ammo()


func _resolve_hits(range_m: float, damage: float, is_melee: bool = false) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var origin: Vector3
	var direction: Vector3
	if is_melee or _camera == null:
		origin = _player.global_position + Vector3(0, 1.3, 0)
		direction = -Vector3(sin(_player.rotation.y), 0, cos(_player.rotation.y))
	else:
		origin = _camera.global_position
		# Camera3D looks along its -Z axis; +basis.z would shoot backwards
		# (pistols/rifle never damaged anything in front of the player).
		direction = -_camera.global_transform.basis.z.normalized()
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + direction * range_m,
		0xFFFFFFFF, [_player.get_rid()]
	)
	query.collide_with_areas = false
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return
	var collider := hit.get("collider") as Node
	if collider == null:
		return
	var victim := _find_damageable(collider)
	if victim != null:
		victim.take_damage(damage, _player)


func _find_damageable(node: Node) -> Node:
	var current: Node = node
	for _i in range(4):
		if current == null:
			return null
		if current is Zombie or current.has_method("take_damage"):
			return current
		current = current.get_parent()
	return null


func _emit_ammo() -> void:
	var spec: Dictionary = WEAPONS[current_weapon]
	ammo_changed.emit(
		current_weapon,
		int(magazines.get(current_weapon, 0)),
		int(GameState.ammo.get(current_weapon, 0))
	)


func current_weapon_label() -> String:
	return String(WEAPONS[current_weapon]["label"])


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag == &"weapon_gift_received" and value:
		unlock_weapon(&"pistol", 36)
