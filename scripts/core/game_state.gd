extends Node
## Central, serializable gameplay state shared across systems (autoload: GameState).
## Story facts live here so every system reacts to the same continuity flags.

signal chapter_changed(chapter_id: StringName, title: String)
signal objective_changed(text: String)
signal stats_changed(health: float, stamina: float)
signal inventory_changed(inventory: Dictionary)
signal relationship_changed(character: StringName, points: int)
signal flag_changed(flag: StringName, value: bool)
signal notification_requested(text: String)
signal game_paused_requested(paused: bool)

const MAX_HEALTH := 100.0
const MAX_STAMINA := 100.0

var current_chapter: StringName = &"ch01_awakening"
var objective: String = ""
var health: float = MAX_HEALTH
var stamina: float = MAX_STAMINA
var inventory: Dictionary = {
	&"medkit": 1,
	&"scrap": 0,
	&"food": 1,
}
var ammo: Dictionary = {
	&"pistol": 24,
	&"rifle": 0,
}
var relationship: Dictionary = {
	&"friend": 0,
	&"child": 0,
}
var flags: Dictionary = {
	&"bridge_collapsed": false,
	&"cinematic_two_years_seen": false,
	&"friend_separated": false,
	&"weapon_gift_received": false,
	&"child_met": false,
	&"mother_deceased": false,
	&"child_following": false,
	&"friend_rescued": false,
	&"final_reunion": false,
	&"boat_departure": false,
}
var is_paused: bool = false
var is_cinematic: bool = false
var player_node: Node3D = null
# Set by SaveSystem when a save is loaded before the game scene exists
# (main-menu CONTINUE). game_root consumes and clears it on spawn.
var has_pending_position: bool = false
var pending_position: Vector3 = Vector3.ZERO
var pending_yaw: float = 0.0


## Resets all story/gameplay state for a NEW GAME from the main menu.
## Does not touch player settings. Autosave is cleared by the caller path
## (SaveSystem) before the game scene loads.
func reset_new_game() -> void:
	current_chapter = &"ch01_awakening"
	objective = ""
	health = MAX_HEALTH
	stamina = MAX_STAMINA
	inventory = {&"medkit": 1, &"scrap": 0, &"food": 1}
	ammo = {&"pistol": 24, &"rifle": 0}
	relationship = {&"friend": 0, &"child": 0}
	for key in flags.keys():
		flags[key] = false
	is_paused = false
	is_cinematic = false
	has_pending_position = false
	stats_changed.emit(health, stamina)
	inventory_changed.emit(inventory)


func set_chapter(chapter_id: StringName, title: String) -> void:
	current_chapter = chapter_id
	chapter_changed.emit(chapter_id, title)


func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)


func apply_damage(amount: float) -> void:
	health = clampf(health - amount, 0.0, MAX_HEALTH)
	stats_changed.emit(health, stamina)
	if health <= 0.0:
		notification_requested.emit("You have fallen. Reload the last save.")


func heal(amount: float) -> bool:
	if inventory.get(&"medkit", 0) <= 0 or health >= MAX_HEALTH:
		return false
	inventory[&"medkit"] = int(inventory[&"medkit"]) - 1
	health = clampf(health + amount, 0.0, MAX_HEALTH)
	inventory_changed.emit(inventory)
	stats_changed.emit(health, stamina)
	return true


func spend_stamina(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina = clampf(stamina - amount, 0.0, MAX_STAMINA)
	stats_changed.emit(health, stamina)
	return true


func regenerate_stamina(amount: float) -> void:
	var next_value := clampf(stamina + amount, 0.0, MAX_STAMINA)
	if not is_equal_approx(next_value, stamina):
		stamina = next_value
		stats_changed.emit(health, stamina)


func add_item(item_id: StringName, amount: int = 1) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + amount
	inventory_changed.emit(inventory)


func add_ammo(weapon_id: StringName, amount: int) -> void:
	ammo[weapon_id] = int(ammo.get(weapon_id, 0)) + amount
	inventory_changed.emit(inventory)


func has_item(item_id: StringName, amount: int = 1) -> bool:
	return int(inventory.get(item_id, 0)) >= amount


func consume_item(item_id: StringName, amount: int = 1) -> bool:
	if not has_item(item_id, amount):
		return false
	inventory[item_id] = int(inventory[item_id]) - amount
	inventory_changed.emit(inventory)
	return true


func adjust_relationship(character: StringName, delta: int) -> void:
	relationship[character] = int(relationship.get(character, 0)) + delta
	relationship_changed.emit(character, int(relationship[character]))


func get_flag(flag: StringName) -> bool:
	return bool(flags.get(flag, false))


func set_flag(flag: StringName, value: bool) -> void:
	if get_flag(flag) == value:
		return
	flags[flag] = value
	flag_changed.emit(flag, value)


func set_paused(paused: bool) -> void:
	is_paused = paused
	game_paused_requested.emit(paused)


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"chapter": String(current_chapter),
		"objective": objective,
		"health": health,
		"stamina": stamina,
		"inventory": _stringify_keys(inventory),
		"ammo": _stringify_keys(ammo),
		"relationship": _stringify_keys(relationship),
		"flags": _stringify_keys(flags),
		"player_position": (
			[player_node.global_position.x, player_node.global_position.y, player_node.global_position.z]
			if player_node != null and is_instance_valid(player_node) else []
		),
		"player_yaw": player_node.rotation.y if player_node != null and is_instance_valid(player_node) else 0.0,
	}


func from_dict(data: Dictionary) -> void:
	current_chapter = StringName(data.get("chapter", "ch01_awakening"))
	objective = String(data.get("objective", ""))
	health = clampf(float(data.get("health", MAX_HEALTH)), 0.0, MAX_HEALTH)
	stamina = clampf(float(data.get("stamina", MAX_STAMINA)), 0.0, MAX_STAMINA)
	inventory = _restore_keys(data.get("inventory", {}))
	ammo = _restore_keys(data.get("ammo", {}))
	relationship = _restore_keys(data.get("relationship", {}))
	flags = _restore_keys(data.get("flags", {}))
	stats_changed.emit(health, stamina)
	inventory_changed.emit(inventory)
	objective_changed.emit(objective)
	for flag in flags:
		flag_changed.emit(flag, bool(flags[flag]))


func _stringify_keys(source: Dictionary) -> Dictionary:
	var result := {}
	for key in source:
		result[String(key)] = source[key]
	return result


func _restore_keys(source: Dictionary) -> Dictionary:
	var result := {}
	for key in source:
		result[StringName(String(key))] = source[key]
	return result
