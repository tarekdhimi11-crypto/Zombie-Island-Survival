extends Node
## Offline save/load system using human-readable JSON files in user://saves/.
## Autoload: SaveSystem. Three slots plus a quick autosave slot.

const SAVE_DIR := "user://saves"
const SLOT_COUNT := 3
const AUTOSAVE_SLOT := 3

var _game_state: Node = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	_game_state = get_node_or_null("/root/GameState")


func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, clampi(slot, 0, AUTOSAVE_SLOT)]


func has_save(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


func save_game(slot: int) -> bool:
	if _game_state == null:
		push_error("SaveSystem: GameState autoload is missing.")
		return false
	var state_data: Dictionary = _game_state.to_dict()
	state_data["saved_at_unix"] = Time.get_unix_time_from_system()
	state_data["chapter_title"] = String(StoryDirector.get_chapter_title(_game_state.current_chapter)) if has_node("/root/StoryDirector") else ""
	var file := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: cannot write %s" % slot_path(slot))
		return false
	file.store_string(JSON.stringify(state_data, "\t"))
	file.close()
	return true


func load_game(slot: int) -> bool:
	if not has_save(slot):
		return false
	var file := FileAccess.open(slot_path(slot), FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_error("SaveSystem: corrupted save in slot %d." % slot)
		return false
	if _game_state == null:
		return false
	_game_state.from_dict(parsed)
	var pos_data: Array = parsed.get("player_position", [])
	var yaw := float(parsed.get("player_yaw", 0.0))
	if pos_data.size() == 3:
		var saved_pos := Vector3(float(pos_data[0]), float(pos_data[1]), float(pos_data[2]))
		if _game_state.player_node != null:
			_game_state.player_node.global_position = saved_pos
			if _game_state.player_node.has_method("sync_camera"):
				_game_state.player_node.sync_camera()
			_game_state.player_node.rotation.y = yaw
		else:
			# Loaded from the main menu before the game scene exists: hand the
			# position to game_root, which applies it on spawn.
			_game_state.pending_position = saved_pos
			_game_state.pending_yaw = yaw
			_game_state.has_pending_position = true
	return true


func get_save_metadata(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var file := FileAccess.open(slot_path(slot), FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return {}
	return {
		"chapter": String(parsed.get("chapter", "")),
		"chapter_title": String(parsed.get("chapter_title", "")),
		"saved_at_unix": float(parsed.get("saved_at_unix", 0.0)),
	}


func delete_save(slot: int) -> void:
	if has_save(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot_path(slot)))


func autosave() -> bool:
	return save_game(AUTOSAVE_SLOT)
