extends Node
## Full-story integration smoke test in the real game scene.
## Walks the approved continuity from awakening to the boat departure.
## Run with: godot --headless --path . res://tests/story_flow_smoke.tscn

var _game: Node3D
var _ui: Node


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := load("res://scenes/game/game_root.tscn") as PackedScene
	if not _check(scene != null, "Game root scene should load."):
		get_tree().quit(1)
		return
	_game = scene.instantiate()
	get_tree().root.add_child(_game)
	await get_tree().process_frame
	await get_tree().process_frame
	_ui = _game.get_node("StoryUI")
	var player: Node3D = _game.get_node("Player")

	if not _check(GameState.player_node == player, "GameState should point to the player."):
		get_tree().quit(1)
		return
	if not _check(_game.get_node("IslandRoot/ZoneManager").is_zone_loaded(&"zone_01_residential"),
		"The residential zone should stream in at the starting position."):
		get_tree().quit(1)
		return
	if not _check(_game.get_node("IslandRoot/ZombieDirector").get_child_count() > 20,
		"Zombie population should be spawned."):
		get_tree().quit(1)
		return

	# Chapter 1: wake up, reach the balcony, hear about the two years.
	player.global_position = Vector3(
		IslandLayout.BALCONY_POS.x,
		IslandTerrain.height_at(IslandLayout.BALCONY_POS.x, IslandLayout.BALCONY_POS.y),
		IslandLayout.BALCONY_POS.y
	)
	StoryDirector.on_story_trigger(&"reach_balcony")
	var balcony_waited := 0.0
	while not bool(StoryDirector.get("_balcony_dialogue_started")) and balcony_waited < 8.0:
		await get_tree().create_timer(0.1).timeout
		balcony_waited += 0.1
	if not _check(bool(StoryDirector.get("_balcony_dialogue_started")) and _ui.is_cinematic_active(), "Balcony hug/lean dialogue should start after staging."):
		get_tree().quit(1)
		return
	_advance_all_lines()
	if not _check(_ui.is_cinematic_active(), "Separate two-years cinematic should follow the dialogue."):
		get_tree().quit(1)
		return
	if not _check(StoryDirector.get("_video_layer") != null, "Two-years opening video should be playing."):
		get_tree().quit(1)
		return
	_ui.skip_cinematic()
	await get_tree().process_frame
	if not _check(StoryDirector.get("_video_layer") == null, "Skipping the video should free the video layer."):
		get_tree().quit(1)
		return
	await get_tree().process_frame
	if not _check(
		GameState.get_flag(&"cinematic_two_years_seen") and GameState.current_chapter == &"ch02_the_journey",
		"Opening should finish and advance to Chapter 2."
	):
		get_tree().quit(1)
		return

	# Chapter 2-3: crossing the bridge collapses it and separates the friends.
	player.global_position = Vector3(760.0, IslandLayout.BRIDGE_DECK_ELEVATION + 0.2, 200.0)
	await get_tree().create_timer(0.6).timeout
	if not _check(
		GameState.get_flag(&"bridge_collapsed") and GameState.get_flag(&"friend_separated"),
		"Bridge center should collapse and separate the two paths."
	):
		get_tree().quit(1)
		return
	var bridge: Node = _game.get_node("IslandRoot/Bridge")
	var center_body: StaticBody3D = bridge.get_node("CenterSpanCollision")
	if not _check(center_body.collision_layer == 0, "Collapsed span should have no collision."):
		get_tree().quit(1)
		return

	# Chapter 3-4: ambush and SUV rescue with weapon gift.
	player.global_position = Vector3(1120.0, IslandTerrain.height_at(1120.0, 340.0), 340.0)
	await get_tree().create_timer(6.4).timeout  # ambush delay + SUV drive-in
	if not _ui.is_cinematic_active():
		push_error("Rescue dialogue should be active after the SUV arrives.")
		get_tree().quit(1)
		return
	_advance_all_lines()
	if not _check(
		GameState.get_flag(&"friend_rescued") and GameState.get_flag(&"weapon_gift_received"),
		"Rescue should grant the pistol."
	):
		get_tree().quit(1)
		return
	var weapons: Node = _game.get_node("Player/WeaponSystem")
	if not _check(weapons.current_weapon == &"pistol", "Hero should equip the gifted pistol."):
		get_tree().quit(1)
		return

	# Chapter 4: meet mother and child, then protect the child.
	StoryDirector.on_story_trigger(&"meet_mother_child")
	await get_tree().process_frame
	_advance_all_lines()
	await get_tree().create_timer(3.0).timeout
	if not _ui.is_cinematic_active():
		push_error("Post-tragedy dialogue should start.")
		get_tree().quit(1)
		return
	_advance_all_lines()
	if not _check(
		GameState.get_flag(&"mother_deceased") and GameState.get_flag(&"child_following"),
		"Mother's death should lead to the child accompanying the hero."
	):
		get_tree().quit(1)
		return
	var child: Node = StoryDirector.get("_child")
	if not _check(child.visible and child.follow_enabled, "Child should be visible and following."):
		get_tree().quit(1)
		return

	# Chapter 5: reunion with friend and departure by boat.
	StoryDirector.on_story_trigger(&"harbor_arrival")
	await get_tree().process_frame
	_advance_all_lines()
	if not _check(GameState.get_flag(&"final_reunion"), "Final chapter should reunite the friend."):
		get_tree().quit(1)
		return
	player.global_position = Vector3(1420.0, 1.0, -340.0)
	await get_tree().create_timer(0.6).timeout
	if not _check(GameState.get_flag(&"boat_departure"), "Boat departure should trigger the main ending."):
		get_tree().quit(1)
		return
	_ui.skip_cinematic()
	print("Full story flow smoke test passed (awakening -> boat ending).")
	get_tree().quit()


func _advance_all_lines() -> void:
	var choices_box: Node = _ui.get("_choices_box")
	for _i in range(16):
		if not _ui.is_cinematic_active() or not _ui.get("_dialogue_box").visible:
			return
		var choice_buttons: Array = choices_box.get_children()
		if not choice_buttons.is_empty():
			(choice_buttons[0] as Button).pressed.emit()
			continue
		_ui.advance_dialogue()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
