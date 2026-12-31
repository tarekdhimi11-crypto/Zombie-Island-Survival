extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	if not _check(player_scene != null, "The player scene should load."):
		quit(1)
		return
	var floor_body := StaticBody3D.new()
	var floor_collision := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(20, 1, 20)
	floor_collision.shape = floor_shape
	floor_body.position.y = -0.5
	floor_body.add_child(floor_collision)
	root.add_child(floor_body)
	var player := player_scene.instantiate()
	root.add_child(player)
	await process_frame
	await process_frame

	var character: PlayerCharacterPrototype = player.get_node("VisualRoot")
	var animation_player: AnimationPlayer = character.animation_player
	var required_animations: Array[StringName] = [
		&"idle", &"walk", &"run", &"jump", &"crouch",
		&"aim", &"idle_aim", &"walk_aim", &"run_aim", &"jump_aim", &"crouch_aim",
		&"sprint", &"sprint_aim",
		&"shoot", &"reload", &"melee_attack", &"weapon_switch", &"interact",
		&"pickup", &"land", &"hit", &"death", &"get_up",
	]
	for animation_name in required_animations:
		if not _check(
			animation_player.has_animation(animation_name),
			"Missing control animation: %s" % animation_name
		):
			quit(1)
			return

	if not _check(
		character.get_node("Rig/Torso/RightArm/Hand/Firearm") != null,
		"The firearm should attach to the right hand."
	):
		quit(1)
		return
	if not _check(
		character.get_node("Rig/Torso/RightArm/Hand/Firearm/SupportHandAttachment") != null,
		"The left support hand should remain attached to the rifle handguard."
	):
		quit(1)
		return
	var support_arm_hand: Node3D = character.get_node("Rig/Torso/LeftArm/Hand")
	var rifle_support_hand: Node3D = character.get_node(
		"Rig/Torso/RightArm/Hand/Firearm/SupportHandAttachment"
	)
	if not _check(
		support_arm_hand.global_position.distance_to(rifle_support_hand.global_position) < 0.03,
		"The support arm should meet the hand attachment at the handguard."
	):
		quit(1)
		return
	character.set_movement_state(&"idle", false)
	if not _check(animation_player.current_animation == &"idle", "Idle should be the default pose."):
		quit(1)
		return
	character.set_movement_state(&"walk", false)
	if not _check(animation_player.current_animation == &"walk", "Walking input should select Walk."):
		quit(1)
		return
	character.set_movement_state(&"run", false)
	if not _check(animation_player.current_animation == &"run", "Run input should select Run."):
		quit(1)
		return
	await process_frame
	if not _check(
		support_arm_hand.global_position.distance_to(rifle_support_hand.global_position) < 0.001,
		"The support hand should track the handguard during locomotion."
	):
		quit(1)
		return
	Input.action_press(&"aim")
	character.set_movement_state(&"idle", true)
	if not _check(animation_player.current_animation == &"idle_aim", "Aim should select a weapon-ready pose."):
		quit(1)
		return
	if not _check(character.play_action(&"reload"), "Reload should start its animation."):
		quit(1)
		return
	if not _check(not character.play_action(&"melee_attack"), "A second action must not interrupt reload."):
		quit(1)
		return
	if not _check(animation_player.current_animation == &"reload", "Reload should remain exclusive."):
		quit(1)
		return
	await create_timer(1.25).timeout
	if not _check(animation_player.current_animation == &"idle_aim", "The aim pose should resume after reload."):
		quit(1)
		return
	Input.action_release(&"aim")
	character.set_movement_state(&"idle", false)
	var action_mappings: Dictionary = {
		&"fire": &"shoot",
		&"reload": &"reload",
		&"melee": &"melee_attack",
		&"switch_weapon": &"weapon_switch",
		&"interact": &"interact",
	}
	for gameplay_action: StringName in action_mappings:
		var animation_name: StringName = action_mappings[gameplay_action]
		player.receive_mobile_action(gameplay_action)
		if not _check(
			animation_player.current_animation == animation_name,
			"Gameplay action should trigger %s." % animation_name
		):
			quit(1)
			return
		await create_timer(
			animation_player.get_animation(animation_name).length + 0.05
		).timeout

	print("Player prototype rig and animation tests passed.")
	quit()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
