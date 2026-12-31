extends Node
## Smoke test for story script, save/load, weapons, zombies, and character rigs.
## Run with: godot --headless --path . res://tests/story_combat_smoke.tscn

func _ready() -> void:
	call_deferred("_run")


func _ensure_autoload(name: String, path: String) -> Node:
	var existing: Node = get_tree().root.get_node_or_null(NodePath(name))
	if existing != null:
		return existing
	var script := load(path) as Script
	var node := script.new() as Node
	node.name = name
	get_tree().root.add_child(node)
	return node


func _run() -> void:
	_ensure_autoload("GameState", "res://scripts/core/game_state.gd")
	_ensure_autoload("SettingsManager", "res://scripts/core/settings_manager.gd")
	_ensure_autoload("AudioManager", "res://scripts/core/audio_manager.gd")
	_ensure_autoload("PerformanceManager", "res://scripts/performance/performance_manager.gd")
	_ensure_autoload("SaveSystem", "res://scripts/core/save_system.gd")
	_ensure_autoload("StoryDirector", "res://scripts/story/story_director.gd")

	# Story data: English VO text, Arabic subtitles, and canonical chapters.
	var sequences := [
		StoryScript.balcony_dialogue(),
		StoryScript.bridge_dialogue(),
		StoryScript.rescue_dialogue(),
		StoryScript.meet_mother_child(),
		StoryScript.after_mother_loss(),
		StoryScript.reunion_dialogue(),
	]
	for seq in sequences:
		if not _check(seq.size() > 0, "Dialogue sequence should not be empty."):
			get_tree().quit(1)
			return
		for entry in seq:
			if not _check(entry.english != "" and entry.arabic != "", "Every line needs English and Arabic text."):
				get_tree().quit(1)
				return
	if not _check(StoryScript.two_years_cinematic().size() >= 3, "Two-years cinematic should have panels."):
		get_tree().quit(1)
		return
	if not _check(StoryScript.CHAPTER_TITLES.size() == 5, "Story should define 5 chapters."):
		get_tree().quit(1)
		return

	# Save/load roundtrip.
	GameState.set_chapter(&"ch04_the_child", "The Child")
	GameState.health = 72.0
	GameState.add_item(&"scrap", 3)
	GameState.set_flag(&"child_following", true)
	if not _check(SaveSystem.save_game(0), "Saving should succeed."):
		get_tree().quit(1)
		return
	GameState.health = 10.0
	GameState.set_flag(&"child_following", false)
	if not _check(SaveSystem.load_game(0), "Loading should succeed."):
		get_tree().quit(1)
		return
	if not _check(
		is_equal_approx(GameState.health, 72.0)
		and GameState.get_flag(&"child_following")
		and GameState.inventory.get(&"scrap", 0) == 3,
		"Save/load should restore state, flags, and inventory."
	):
		get_tree().quit(1)
		return
	SaveSystem.delete_save(0)

	# Character rig & appearance presets.
	var rig := CharacterRig.new()
	rig.appearance = CharacterAppearance.for_child()
	get_tree().root.add_child(rig)
	await get_tree().process_frame
	for anim in [&"idle", &"walk", &"run", &"attack", &"hit", &"die", &"scared"]:
		if not _check(rig.animation_player.has_animation(anim), "CharacterRig missing animation %s" % anim):
			get_tree().quit(1)
			return
	if not _check(rig.appearance.accessory == &"pendant", "Child should wear the distinctive pendant."):
		get_tree().quit(1)
		return

	# Weapon system: melee base, pistol unlock, ammo, reload.
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.add_to_group("player")
	get_tree().root.add_child(player)
	var weapons_script := load("res://scripts/combat/weapon_system.gd") as Script
	var weapons := weapons_script.new() as Node
	weapons.set("player_path", NodePath(".."))
	player.add_child(weapons)
	await get_tree().process_frame
	if not _check(weapons.current_weapon == &"crowbar", "Hero should start with only melee."):
		get_tree().quit(1)
		return
	weapons.unlock_weapon(&"pistol", 24)
	if not _check(weapons.current_weapon == &"pistol", "Pistol should equip when granted."):
		get_tree().quit(1)
		return
	if not _check(weapons.fire(), "Pistol should fire with ammo in magazine."):
		get_tree().quit(1)
		return
	if not _check(weapons.magazines[&"pistol"] == 11, "Firing should consume one round."):
		get_tree().quit(1)
		return
	if not _check(weapons.reload(), "Reload should start when magazine is not full."):
		get_tree().quit(1)
		return
	await get_tree().create_timer(1.3).timeout
	if not _check(weapons.magazines[&"pistol"] == 12, "Reload should refill the magazine from reserve."):
		get_tree().quit(1)
		return
	weapons.switch_to(&"crowbar")
	if not _check(weapons.melee_attack(), "Crowbar melee attack should work."):
		get_tree().quit(1)
		return

	# Zombie AI state transitions.
	var zombie_script := load("res://scripts/enemies/zombie.gd") as Script
	var zombie := zombie_script.new() as Zombie
	var zombie_rig := CharacterRig.new()
	zombie_rig.name = "RigRoot"
	zombie.add_child(zombie_rig)
	get_tree().root.add_child(zombie)
	await get_tree().process_frame
	zombie.setup(Vector3(10, 1, 10), 1)
	zombie.is_active = true
	zombie.hear_noise(Vector3(12, 1, 12), 40.0)
	if not _check(zombie.state == Zombie.State.INVESTIGATE, "Zombie should investigate heard noise."):
		get_tree().quit(1)
		return
	# Pistol ray must hit forwards: zombie 6 m in front of the player
	# (regression test for the backwards-shot bug).
	zombie.global_position = Vector3(10.0, 1.0, 10.0)
	player.global_position = Vector3(10.0, 1.0, 4.0)
	player.rotation.y = PI
	weapons.switch_to(&"pistol")
	await get_tree().create_timer(0.8).timeout
	var hp_before_shot: float = zombie.health
	if not _check(weapons.fire() and zombie.health < hp_before_shot, "Pistol shot should damage a zombie in front of the player."):
		get_tree().quit(1)
		return

	# Holster: fists punch + toggle back to the held weapon.
	weapons.toggle_holster()
	if not _check(weapons.current_weapon == &"fists", "toggle_holster should unequip to fists."):
		get_tree().quit(1)
		return
	zombie.global_position = player.global_position + Vector3(0.0, 0.0, 1.2)
	player.rotation.y = PI
	var hp_before_fist: float = zombie.health
	await get_tree().create_timer(0.6).timeout
	if not _check(weapons.melee_attack() and zombie.health < hp_before_fist, "Fists melee should damage at close range."):
		get_tree().quit(1)
		return
	weapons.toggle_holster()
	if not _check(weapons.current_weapon == &"pistol", "toggle_holster should redraw the last weapon."):
		get_tree().quit(1)
		return

	zombie.take_damage(500.0)
	if not _check(zombie.is_dead and zombie.state == Zombie.State.DEAD, "Lethal damage should kill the zombie."):
		get_tree().quit(1)
		return

	print("Story, save, combat, and AI smoke tests passed.")
	get_tree().quit()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
