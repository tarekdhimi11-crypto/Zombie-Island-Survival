extends Node
## Orchestrates the approved main story (STORY.md / OPENING.md).
## Autoload: StoryDirector. World entities are resolved via scene groups so
## this autoload survives zone streaming and save/load.

signal story_event(event_id: StringName)

var _friend: NpcCharacter = null
var _child: NpcCharacter = null
var _mother: NpcCharacter = null
var _suv: Node3D = null
var _suv_door: Node3D = null
var _awakening_played := false
var _ui: Node = null
var _bridge: Node3D = null
var _director: Node3D = null
var _player: Node3D = null
var _rescue_in_progress: bool = false
var _ambush_in_progress: bool = false
var _check_timer: float = 0.0
var _ending_shown: bool = false
var _dialogue_context: StringName = &""
var _video_layer: CanvasLayer = null
var _video_player: VideoStreamPlayer = null
var _video_panels: Array = []
var _video_watchdog_pos: float = -1.0
var _video_finished: bool = false
var _balcony_sequence_started: bool = false
var _balcony_dialogue_started: bool = false


func _ready() -> void:
	add_to_group("story_director")
	GameState.flag_changed.connect(_on_story_flag_changed)


func _on_story_flag_changed(_flag: StringName, _value: bool) -> void:
	refresh_state()


static func get_chapter_title(chapter: StringName) -> String:
	return StoryScript.title_for(chapter)


## Called by GameRoot once the player and world structures exist.
func bind_world(player: Node3D, ui: Node, bridge: Node3D, ai_director: Node3D) -> void:
	_player = player
	_ui = ui
	_bridge = bridge
	_director = ai_director
	GameState.player_node = player
	_spawn_cast()
	if _ui != null:
		_ui.dialogue_finished.connect(_on_dialogue_finished)
		_ui.cinematic_finished.connect(_on_cinematic_finished)
		_ui.choice_selected.connect(_on_choice_selected)
	GameState.set_chapter(GameState.current_chapter, get_chapter_title(GameState.current_chapter))
	_configure_for_current_state()


func _spawn_cast() -> void:
	if _friend != null and is_instance_valid(_friend):
		return
	var world := get_tree().current_scene
	if world == null:
		return
	_friend = _make_npc(world, "FriendNPC", CharacterAppearance.for_friend(),
		Vector3(IslandLayout.BALCONY_POS.x, IslandTerrain.height_at(IslandLayout.BALCONY_POS.x, IslandLayout.BALCONY_POS.y) + 0.5, IslandLayout.BALCONY_POS.y))
	_friend.global_position.y = IslandTerrain.height_at(IslandLayout.HERO_HOUSE.x, IslandLayout.HERO_HOUSE.y) + 0.45
	_child = _make_npc(world, "ChildNPC", CharacterAppearance.for_child(),
		Vector3(IslandLayout.MOTHER_CHILD_HOUSE.x + 4.0, 0.0, IslandLayout.MOTHER_CHILD_HOUSE.y - 3.0))
	_mother = _make_npc(world, "MotherNPC", CharacterAppearance.for_mother(),
		Vector3(IslandLayout.MOTHER_CHILD_HOUSE.x + 3.0, 0.0, IslandLayout.MOTHER_CHILD_HOUSE.y - 2.0))
	_child.visible = false
	_mother.visible = false
	_suv = _make_suv(world)
	_suv.visible = false
	if _friend != null:
		_friend.appearance = CharacterAppearance.for_friend()
		_friend.look_at_player()


func _make_npc(world: Node, npc_name: String, appearance: CharacterAppearance, pos: Vector3) -> NpcCharacter:
	var npc := NpcCharacter.new()
	npc.name = npc_name
	npc.appearance = appearance
	var rig := CharacterRig.new()
	rig.name = "RigRoot"
	npc.add_child(rig)
	world.add_child(npc)
	npc.global_position = Vector3(pos.x, IslandTerrain.height_at(pos.x, pos.z), pos.z)
	npc.look_at_player()
	return npc


func refresh_state() -> void:
	_configure_for_current_state(false)


func _configure_for_current_state(show_card: bool = true) -> void:
	if not _awakening_played and GameState.current_chapter == &"ch01_awakening" and not GameState.get_flag(&"cinematic_two_years_seen"):
		_awakening_played = true
		var hero_visual := _hero_visual()
		if hero_visual != null:
			# He wakes standing by the bed: rise from the floor to his feet.
			hero_visual.play_action(&"get_up")
	if _friend != null:
		_friend.visible = not GameState.get_flag(&"friend_separated") or GameState.get_flag(&"final_reunion")
		_friend.set_following(GameState.get_flag(&"cinematic_two_years_seen") and not GameState.get_flag(&"friend_separated"))
	if _mother != null:
		_mother.visible = GameState.get_flag(&"child_met") and not GameState.get_flag(&"mother_deceased")
		if GameState.get_flag(&"mother_deceased"):
			_mother.is_dead = true
	if _child != null:
		_child.visible = GameState.get_flag(&"child_met") and not GameState.get_flag(&"boat_departure")
		_child.set_following(GameState.get_flag(&"child_following"))
	if _bridge != null and _bridge.has_method("trigger_collapse") and GameState.get_flag(&"bridge_collapsed"):
		_bridge.trigger_collapse()
	if GameState.get_flag(&"weapon_gift_received"):
		var weapons := get_tree().get_first_node_in_group("weapon_system")
		if weapons != null and weapons.has_method("unlock_weapon"):
			weapons.unlock_weapon(&"pistol", 24)
	if not GameState.get_flag(&"cinematic_two_years_seen"):
		GameState.set_objective("Speak with your friend on the balcony.")
	elif not GameState.get_flag(&"bridge_collapsed"):
		GameState.set_objective("Follow your friend toward the bridge.")
	elif not GameState.get_flag(&"weapon_gift_received"):
		GameState.set_objective("Survive the village road and reach shelter.")
	elif not GameState.get_flag(&"child_following"):
		GameState.set_objective("Find the mother and child in the coastal village.")
	elif not GameState.get_flag(&"final_reunion"):
		GameState.set_objective("Travel north with the child to the harbor.")
	elif not GameState.get_flag(&"boat_departure"):
		GameState.set_objective("Board the boat at the end of the pier.")
	if _ui != null and show_card:
		_ui.show_chapter_card("%s  —  %s" % [
			String(GameState.current_chapter).replace("ch", "Chapter ").replace("_", " "),
			get_chapter_title(GameState.current_chapter)
		])


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or GameState.is_paused:
		return
	_check_timer += delta
	if _check_timer < 0.3:
		return
	_check_timer = 0.0
	var pos := _player.global_position
	# Bridge midpoint collapse beat.
	if not GameState.get_flag(&"bridge_collapsed") and GameState.get_flag(&"cinematic_two_years_seen"):
		if absf(pos.x - 760.0) < 8.0 and absf(pos.z - 200.0) < 6.0:
			_trigger_bridge_collapse()
	# Ambush in the village outskirts after separation.
	if not GameState.get_flag(&"weapon_gift_received") and not _ambush_in_progress:
		if Vector2(pos.x - 1120.0, pos.z - 340.0).length() < 22.0:
			_trigger_ambush()
	# Final boat departure.
	if GameState.get_flag(&"final_reunion") and not GameState.get_flag(&"boat_departure"):
		if pos.x > 1410.0 and absf(pos.z + 340.0) < 14.0:
			_trigger_ending()


func on_story_trigger(trigger_id: StringName) -> void:
	match trigger_id:
		&"reach_balcony":
			if GameState.current_chapter == &"ch01_awakening" and not GameState.get_flag(&"cinematic_two_years_seen"):
				_play_balcony_beat()
		&"meet_mother_child":
			if GameState.current_chapter == &"ch04_the_child" or (
				GameState.get_flag(&"weapon_gift_received") and not GameState.get_flag(&"child_met")
			):
				_play_meet_mother_child()
		&"harbor_arrival":
			if GameState.get_flag(&"child_following") and not GameState.get_flag(&"final_reunion"):
				_play_reunion()


func _play_balcony_beat() -> void:
	if _balcony_sequence_started:
		return
	_balcony_sequence_started = true
	_run_balcony_sequence()


func _run_balcony_sequence() -> void:
	if _player == null or _ui == null:
		_start_balcony_dialogue()
		return
	if GameState.get_flag(&"cinematic_two_years_seen"):
		return
	GameState.is_cinematic = true
	var visual := _hero_visual()
	var deck_y := _balcony_deck_y()
	if _friend != null and is_instance_valid(_friend):
		_friend.is_talking = true
		_friend.global_position.y = deck_y
		_friend.look_at_player()
	if visual != null:
		visual.set_movement_state(&"walk", false)
	var start_pos := _player.global_position
	var hug_pos := start_pos
	if _friend != null and is_instance_valid(_friend):
		hug_pos = Vector3(_friend.global_position.x, deck_y, _friend.global_position.z + 0.82)
	var face_yaw := _player.rotation.y
	if _friend != null and is_instance_valid(_friend):
		var to_friend := _friend.global_position - start_pos
		to_friend.y = 0.0
		if to_friend.length() > 0.05:
			face_yaw = atan2(-to_friend.x, -to_friend.z)
	var approach_duration := clampf(start_pos.distance_to(hug_pos) / 2.4, 0.7, 1.8)
	var approach := create_tween()
	approach.set_parallel(true)
	approach.tween_property(_player, "global_position", hug_pos, approach_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	approach.tween_property(_player, "rotation:y", face_yaw, approach_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await approach.finished
	if not _balcony_still_valid():
		_abort_balcony_sequence()
		return
	if visual != null:
		visual.play_action(&"hug")
	if _friend != null and _friend.rig != null:
		_friend.rig.play_once(&"hug")
	await get_tree().create_timer(1.05).timeout
	if not _balcony_still_valid():
		_abort_balcony_sequence()
		return
	var rail_pos := hug_pos
	if _friend != null and is_instance_valid(_friend):
		rail_pos = Vector3(_friend.global_position.x - 1.05, deck_y, _friend.global_position.z + 0.14)
	var to_rail := create_tween()
	to_rail.set_parallel(true)
	to_rail.tween_property(_player, "global_position", rail_pos, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	to_rail.tween_property(_player, "rotation:y", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _friend != null and is_instance_valid(_friend):
		to_rail.tween_property(_friend, "rotation:y", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await to_rail.finished
	if not _balcony_still_valid():
		_abort_balcony_sequence()
		return
	if visual != null:
		visual.end_action()
		visual.play_action(&"lean_balcony")
	if _friend != null and _friend.rig != null:
		_friend.rig.set_locked_pose(&"lean_rail")
	await get_tree().create_timer(0.55).timeout
	if not _balcony_still_valid():
		_abort_balcony_sequence()
		return
	_start_balcony_dialogue()


func _start_balcony_dialogue() -> void:
	_balcony_dialogue_started = true
	if _friend != null and is_instance_valid(_friend):
		_friend.is_talking = true
	_dialogue_context = &"balcony"
	_ui.start_dialogue(StoryScript.balcony_dialogue())


func _end_balcony_poses() -> void:
	if _friend != null and is_instance_valid(_friend):
		_friend.is_talking = false
		if _friend.rig != null:
			_friend.rig.clear_locked_pose()
	var visual := _hero_visual()
	if visual != null:
		visual.end_action()
		visual.set_movement_state(&"idle", false)


func _abort_balcony_sequence() -> void:
	_end_balcony_poses()
	GameState.is_cinematic = false


func _balcony_still_valid() -> bool:
	return _player != null and is_instance_valid(_player) and _ui != null and not GameState.get_flag(&"cinematic_two_years_seen") and GameState.current_chapter == &"ch01_awakening"


func _hero_visual() -> PlayerCharacterPrototype:
	if _player == null or not is_instance_valid(_player):
		return null
	return _player.get_node_or_null("VisualRoot") as PlayerCharacterPrototype


func _balcony_deck_y() -> float:
	return IslandTerrain.height_at(IslandLayout.HERO_HOUSE.x, IslandLayout.HERO_HOUSE.y) + 0.45



func _on_dialogue_finished() -> void:
	if _friend != null:
		_friend.is_talking = false
	match _dialogue_context:
		&"balcony":
			_end_balcony_poses()
			_play_two_years_cinematic()
		&"rescue":
			_finish_rescue()
		&"meet":
			_on_mother_dialogue_finished()
		&"loss":
			GameState.set_flag(&"child_following", true)
			GameState.set_chapter(&"ch05_harbor", get_chapter_title(&"ch05_harbor"))
			GameState.set_objective("Travel north with the child to the harbor.")
			_ui.show_chapter_card("Together")
			SaveSystem.autosave()
		&"reunion":
			GameState.set_objective("Board the boat at the end of the pier.")
			_ui.show_toast("The boat is waiting at the end of the pier.")
			SaveSystem.autosave()
		_:
			pass
	_dialogue_context = &""


## Separate non-interactive cinematic for the two years (OPENING.md).
## An AI-generated video placed at res://audio/opening_two_years.ogv (or .mp4)
## plays here automatically; otherwise the built-in illustrated comic sequence
## runs so the story is complete offline without external assets.
func _play_two_years_cinematic() -> void:
	var video_path := ""
	# Ogg Theora (.ogv) is built into Godot 4.4-4.8 on every platform. Only try
	# H.264 .mp4 on builds that actually ship an FFmpeg video decoder.
	var candidates := ["res://audio/opening_two_years.ogv"]
	if ClassDB.class_exists("VideoStreamFFmpeg"):
		candidates.push_front("res://audio/opening_two_years.mp4")
	for candidate in candidates:
		if ResourceLoader.exists(candidate):
			video_path = candidate
			break
	var panels := StoryScript.two_years_cinematic()
	if video_path == "":
		_ui.start_cinematic(panels)
		return
	var stream := load(video_path) as VideoStream
	if stream == null:
		_ui.start_cinematic(panels)
		return
	GameState.is_cinematic = true
	_video_finished = false
	var layer := CanvasLayer.new()
	layer.layer = 25
	_video_layer = layer
	var player := VideoStreamPlayer.new()
	player.stream = stream
	player.expand = true
	player.set_anchors_preset(Control.PRESET_FULL_RECT)
	player.finished.connect(_finish_two_years_video)
	layer.add_child(player)
	var skip := Button.new()
	skip.text = "SKIP  /  تخطي"
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -210
	skip.offset_right = -24
	skip.offset_top = 24
	skip.offset_bottom = 72
	skip.mouse_filter = Control.MOUSE_FILTER_STOP
	skip.add_theme_font_size_override("font_size", 20)
	skip.pressed.connect(skip_two_years_video)
	layer.add_child(skip)
	add_child(layer)
	_ui.start_video_captions(panels)
	_video_player = player
	_video_panels = panels
	player.play()
	_start_video_watchdog()


func skip_two_years_video() -> void:
	_finish_two_years_video()


## Playback fail-safe: some mobile decoders never start or never emit
## `finished`, which would strand the full-screen video layer (with its
## captions) over the game forever. Fall back to the illustrated panels,
## and ultimately to ending the beat outright.
func _start_video_watchdog() -> void:
	get_tree().create_timer(1.5).timeout.connect(_on_video_watchdog.bind(1))
	get_tree().create_timer(5.5).timeout.connect(_on_video_watchdog.bind(3))
	# VideoStreamTheora has no get_length() in 4.4; the opening film is
	# 20.5 s, so a fixed ceiling safely above it bounds the beat.
	get_tree().create_timer(40.0).timeout.connect(_on_video_watchdog.bind(2))


func _on_video_watchdog(stage: int) -> void:
	if _video_finished or _video_player == null or not is_instance_valid(_video_player):
		return
	if stage == 1:
		_video_watchdog_pos = _video_player.stream_position
		if not _video_player.is_playing():
			_fallback_to_comic_panels(_video_panels)
	elif stage == 3:
		# Playing but position frozen (stalled decoder): fall back too.
		if _video_player.stream_position < _video_watchdog_pos + 0.5:
			_fallback_to_comic_panels(_video_panels)
	elif stage == 2:
		_finish_two_years_video()


func _fallback_to_comic_panels(panels: Array) -> void:
	if _video_layer != null and is_instance_valid(_video_layer):
		_video_layer.queue_free()
	_video_layer = null
	_video_player = null
	_video_finished = true
	if _ui != null:
		_ui.start_cinematic(panels)


func _finish_two_years_video() -> void:
	if _video_finished:
		return
	_video_finished = true
	if _video_layer != null and is_instance_valid(_video_layer):
		_video_layer.queue_free()
	_video_layer = null
	_video_player = null
	if _ui != null:
		_ui.finish_cinematic_overlay()
	_on_cinematic_finished()


func _on_cinematic_finished() -> void:
	# Never strand the video layer over the game (see watchdog above).
	if _video_layer != null and is_instance_valid(_video_layer):
		_video_layer.queue_free()
		_video_layer = null
	_video_player = null
	_video_finished = true
	if not GameState.get_flag(&"cinematic_two_years_seen"):
		GameState.set_flag(&"cinematic_two_years_seen", true)
		GameState.set_chapter(&"ch02_the_journey", get_chapter_title(&"ch02_the_journey"))
		if _friend != null:
			_friend.set_following(true)
		GameState.set_objective("Follow your friend toward the bridge.")
		_ui.show_chapter_card("The Journey Begins")
		SaveSystem.autosave()
	elif GameState.get_flag(&"boat_departure") and not _ending_shown:
		_ui.show_chapter_card("The End — You left the island together.")


func _on_choice_selected(character: StringName, points: int) -> void:
	if character != &"" and points != 0:
		GameState.adjust_relationship(character, points)
		_ui.show_toast("Bond with %s +%d" % [String(character).capitalize(), points], 2.0)


func _trigger_bridge_collapse() -> void:
	GameState.set_flag(&"bridge_collapsed", true)
	GameState.set_flag(&"friend_separated", true)
	if _bridge != null and _bridge.has_method("trigger_collapse"):
		_bridge.trigger_collapse()
	# Ensure hero and friend end up on opposite sides of the broken span.
	_player.global_position = Vector3(838.0, IslandLayout.BRIDGE_DECK_ELEVATION + 0.2, 200.0)
	if _friend != null:
		_friend.set_following(false)
		_friend.visible = false
		_friend.global_position = Vector3(690.0, IslandLayout.BRIDGE_DECK_ELEVATION, 200.0)
	var hero_visual := _hero_visual()
	if hero_visual != null:
		hero_visual.play_action(&"hit")
	var to_gap := Vector3(690.0, 0, 200.0) - _player.global_position
	to_gap.y = 0.0
	if to_gap.length() > 0.1:
		_player.rotation.y = atan2(-to_gap.x, -to_gap.z)
	_ui.show_chapter_card("Separated")
	_ui.show_toast("The bridge gave way. Find another way to the other side.", 4.0)
	GameState.set_chapter(&"ch03_alone", get_chapter_title(&"ch03_alone"))
	GameState.set_objective("Cross the coastal village road and survive.")
	story_event.emit(&"bridge_collapsed")
	SaveSystem.autosave()


func _trigger_ambush() -> void:
	_ambush_in_progress = true
	_ui.show_toast("They're closing in!", 3.0)
	if _director != null and _director.has_method("spawn_horde_around"):
		_director.spawn_horde_around(_player.global_position, 9, 15.0)
	get_tree().create_timer(2.8).timeout.connect(_play_rescue_cinematic)


func _play_rescue_cinematic() -> void:
	GameState.is_cinematic = true
	_rescue_in_progress = true
	if _suv == null:
		_dialogue_context = &"rescue"
		_ui.start_dialogue(StoryScript.rescue_dialogue())
		return
	_suv.visible = true
	if _suv_door != null:
		_suv_door.rotation.y = 0.0
	var start := Vector3(960.0, 0.0, 250.0)
	var end := Vector3(_player.global_position.x + 4.0, 0.0, _player.global_position.z - 2.0)
	_suv.global_position = Vector3(start.x, IslandTerrain.height_at(start.x, start.z), start.z)
	_suv.look_at(Vector3(end.x, _suv.global_position.y, end.z))
	if _friend != null:
		_friend.visible = false
		_friend.global_position = _suv.global_transform * Vector3(-0.45, 0.4, 0.3)
	AudioManager.play_sfx(&"suv_engine")
	var drive := create_tween()
	drive.tween_property(
		_suv, "global_position",
		Vector3(end.x, IslandTerrain.height_at(end.x, end.z), end.z), 1.6
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await drive.finished
	if not is_instance_valid(_suv) or _friend == null:
		return
	# The hero turns toward the SUV as it brakes beside him.
	var to_suv := _suv.global_position - _player.global_position
	to_suv.y = 0.0
	if to_suv.length() > 0.1:
		var target_yaw := atan2(-to_suv.x, -to_suv.z)
		var current_yaw := _player.rotation.y
		target_yaw += TAU * round((current_yaw - target_yaw) / TAU)
		var turn := create_tween()
		turn.tween_property(_player, "rotation:y", target_yaw, 0.5)
	# Door swings open; the friend steps out and faces the hero.
	if _suv_door != null:
		var door_tw := create_tween()
		door_tw.tween_property(_suv_door, "rotation:y", -1.85, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_friend.visible = true
	_friend.is_talking = true
	var doorway := _suv.global_transform * Vector3(-1.0, 0.0, 0.3)
	_friend.global_position = Vector3(doorway.x, IslandTerrain.height_at(doorway.x, doorway.z), doorway.z)
	var exit_point := _suv.global_transform * Vector3(-1.9, 0.0, 0.3)
	exit_point.y = IslandTerrain.height_at(exit_point.x, exit_point.z)
	_friend.rig.play_state(&"walk")
	var exit_tw := create_tween()
	exit_tw.tween_property(_friend, "global_position", exit_point, 0.75)
	await exit_tw.finished
	if not is_instance_valid(_friend):
		return
	_friend.rig.play_state(&"idle")
	_friend.look_at_player()
	_dialogue_context = &"rescue"
	_ui.start_dialogue(StoryScript.rescue_dialogue())


func _finish_rescue() -> void:
	_rescue_in_progress = false
	GameState.set_flag(&"friend_rescued", true)
	GameState.set_flag(&"weapon_gift_received", true)
	GameState.set_chapter(&"ch04_the_child", get_chapter_title(&"ch04_the_child"))
	GameState.set_objective("Find the mother and child near the coastal village.")
	# Clear the immediate horde so the rescue is decisive.
	if _director != null:
		for zombie in _director.get_children():
			if zombie is Zombie and zombie.is_active and zombie.global_position.distance_to(_player.global_position) < 28.0:
				zombie.take_damage(500.0, _player)
	if _friend != null:
		_friend.is_talking = false
		_friend.visible = false
		_friend.set_following(false)
	if _suv != null:
		_suv.visible = false
	_ui.show_chapter_card("A Second Chance")
	SaveSystem.autosave()


func _play_meet_mother_child() -> void:
	GameState.set_flag(&"child_met", true)
	if _mother != null:
		_mother.visible = true
		_mother.is_talking = true
		_mother.look_at_player()
	if _child != null:
		_child.visible = true
		_child.is_talking = true
		_child.look_at_player()
	if _child != null and _player != null and is_instance_valid(_child):
		var to_hero := _player.global_position - _child.global_position
		to_hero.y = 0.0
		if to_hero.length() > 1.6:
			var child_target := _player.global_position - to_hero.normalized() * 1.5
			child_target.y = IslandTerrain.height_at(child_target.x, child_target.z)
			var child_tw := create_tween()
			child_tw.tween_property(_child, "global_position", child_target, 1.1)
	_dialogue_context = &"meet"
	_ui.start_dialogue(StoryScript.meet_mother_child())
	story_event.emit(&"child_met")


func _on_mother_dialogue_finished() -> void:
	if _mother != null:
		_mother.is_talking = false
	if _child != null:
		_child.is_talking = false
	# The tragedy itself is intentionally not detailed (STORY.md continuity rule).
	AudioManager.play_sfx(&"zombie_groan")
	AudioManager.play_sfx(&"gunshot")
	if _mother != null:
		_mother.die()
	if _child != null:
		_child.rig.play_state(&"scared")
	_ui.show_toast("Everything happened at once...", 2.5)
	get_tree().create_timer(2.4).timeout.connect(func() -> void:
		GameState.set_flag(&"mother_deceased", true)
		_dialogue_context = &"loss"
		_ui.start_dialogue(StoryScript.after_mother_loss())
	)


func _play_reunion() -> void:
	GameState.set_flag(&"final_reunion", true)
	GameState.set_chapter(&"ch05_harbor", get_chapter_title(&"ch05_harbor"))
	if _friend != null:
		_friend.visible = true
		_friend.set_following(false)
		_friend.global_position = Vector3(1180.0, IslandTerrain.height_at(1180.0, -340.0), -340.0)
		_friend.look_at_player()
		_friend.is_talking = true
	_dialogue_context = &"reunion"
	_ui.start_dialogue(StoryScript.reunion_dialogue())
	story_event.emit(&"final_reunion")


func _trigger_ending() -> void:
	if _ending_shown:
		return
	_ending_shown = true
	GameState.set_flag(&"boat_departure", true)
	GameState.is_cinematic = true
	_play_boat_departure()


func _ending_panels() -> Array[Dictionary]:
	return [{
		"caption_en": "The three of them pushed off from the shore, leaving the island behind.",
		"caption_ar": "دفع الثلاثة القارب بعيداً عن الشاطئ، تاركين الجزيرة خلفهم.",
		"voice_file_id": "",
		"duration": 6.5,
		"tint": Color(0.30, 0.36, 0.38),
		"panel": "bridge",
	}]


## Final staging: the three survivors gather at the pier end, board the
## escape boat, and depart out to sea before the closing panels play.
func _play_boat_departure() -> void:
	var boat := get_tree().get_first_node_in_group("escape_boat") as Node3D
	if boat == null or not is_instance_valid(boat):
		_ui.start_cinematic(_ending_panels())
		return
	if _child != null:
		_child.set_following(false)
	if _friend != null:
		_friend.set_following(false)
		_friend.visible = true
	var pier_deck_y := IslandTerrain.height_at(1380.0, -340.0) + 1.1
	var boat_deck_y := boat.global_position.y + 1.15
	var gather := create_tween()
	gather.set_parallel(true)
	if _friend != null and is_instance_valid(_friend):
		gather.tween_property(_friend, "global_position", Vector3(1460.0, pier_deck_y, -341.6), 2.2)
	if _child != null and is_instance_valid(_child):
		_child.visible = true
		gather.tween_property(_child, "global_position", Vector3(1460.0, pier_deck_y, -338.6), 2.4).set_delay(0.35)
	gather.tween_property(_player, "global_position", Vector3(1461.0, pier_deck_y, -340.2), 2.6).set_delay(0.7)
	await gather.finished
	if not is_instance_valid(boat):
		return
	var board := create_tween()
	board.set_parallel(true)
	board.tween_property(_player, "global_position", Vector3(boat.global_position.x + 0.6, boat_deck_y, boat.global_position.z), 1.1).set_delay(0.5)
	if _friend != null and is_instance_valid(_friend):
		board.tween_property(_friend, "global_position", Vector3(boat.global_position.x - 1.9, boat_deck_y, boat.global_position.z - 0.4), 1.1)
	if _child != null and is_instance_valid(_child):
		board.tween_property(_child, "global_position", Vector3(boat.global_position.x + 2.3, boat_deck_y, boat.global_position.z + 0.3), 1.1).set_delay(0.25)
	await board.finished
	if not is_instance_valid(boat):
		return
	var sail := create_tween()
	sail.set_parallel(true)
	sail.tween_property(boat, "global_position:x", boat.global_position.x + 75.0, 7.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var riders: Array[Node3D] = [_player]
	if _friend != null and is_instance_valid(_friend):
		riders.append(_friend)
	if _child != null and is_instance_valid(_child):
		riders.append(_child)
	for rider in riders:
		sail.tween_property(rider, "global_position:x", rider.global_position.x + 75.0, 7.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await sail.finished
	_ui.start_cinematic(_ending_panels())


func _make_suv(world: Node) -> Node3D:
	var vehicle := Node3D.new()
	vehicle.name = "FriendSUV"
	var batch := MeshBatch.new()
	PropFactory.add_abandoned_car(batch, Vector3.ZERO, 0.0, 0.15)
	batch.add_box(Vector3(0, 1.35, -0.3), Vector3(1.8, 0.95, 2.6), Palette.METAL_RUST)
	var body := Palette.make_batch_node(batch, "SUVGeometry")
	vehicle.add_child(body)
	_suv_door = Node3D.new()
	_suv_door.name = "SUVDoorPivot"
	_suv_door.position = Vector3(-0.94, 0.55, -0.55)
	var door_batch := MeshBatch.new()
	door_batch.add_box(Vector3(0, 0.38, 0.48), Vector3(0.07, 0.9, 0.95), Palette.METAL_RUST.darkened(0.08))
	door_batch.add_box(Vector3(-0.02, 0.64, 0.48), Vector3(0.05, 0.34, 0.7), Palette.GLASS_DARK)
	door_batch.add_box(Vector3(-0.05, 0.25, 0.85), Vector3(0.06, 0.06, 0.18), Palette.METAL)
	_suv_door.add_child(Palette.make_batch_node(door_batch, "SUVDoor"))
	vehicle.add_child(_suv_door)
	var collision := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.8, 4.4)
	shape.shape = box
	shape.position.y = 0.9
	collision.add_child(shape)
	vehicle.add_child(collision)
	world.add_child(vehicle)
	return vehicle
