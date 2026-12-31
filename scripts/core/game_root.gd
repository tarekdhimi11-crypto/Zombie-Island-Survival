extends Node3D
## Main playable game root. Connects the connected island, player, combat,
## interactions, HUD, mobile controls, story director, audio and save system.

@export var start_at_saved_position: bool = false

var _player: Node3D
var _weapons: Node
var _interaction: Node
var _hud: CanvasLayer
var _story_ui: CanvasLayer
var _pause_menu: CanvasLayer
var _mobile_controls: CanvasLayer
var _sun: DirectionalLight3D
var _day_time: float = 0.0
var _rescue_timer: float = 0.0
var _env: Environment = null
var _sky_material: ProceduralSkyMaterial = null

const SKY_DAY_TOP := Color(0.35, 0.52, 0.72)
const SKY_DAY_HORIZON := Color(0.80, 0.75, 0.64)
const SKY_DUSK_TOP := Color(0.13, 0.17, 0.26)
const SKY_DUSK_HORIZON := Color(0.72, 0.48, 0.32)


func _ready() -> void:
	_player = $Player
	_weapons = $Player/WeaponSystem
	_interaction = $Player/InteractionSystem
	_hud = $HUD
	_story_ui = $StoryUI
	_pause_menu = $PauseMenu
	_mobile_controls = $MobileControls
	_sun = $Sun
	_env = $WorldEnvironment.environment as Environment
	if _env != null and _env.sky != null:
		_sky_material = _env.sky.sky_material as ProceduralSkyMaterial
	_weapons.add_to_group("weapon_system")
	_interaction.add_to_group("interaction_system")
	_mobile_controls.add_to_group("touch_controls")
	var guide := preload("res://scripts/ui/objective_guide.gd").new() as Node3D
	guide.name = "ObjectiveGuide"
	add_child(guide)

	_player.gameplay_action_requested.connect(_on_gameplay_action)
	_hud.pause_requested.connect(toggle_pause)
	_pause_menu.resume_requested.connect(toggle_pause)
	_pause_menu.load_requested.connect(_on_load_requested)
	GameState.game_paused_requested.connect(_on_pause_state_changed)
	SettingsManager.settings_changed.connect(_apply_settings)

	# Place the player at the hero's bed inside the residential house (or at
	# the saved position when loading a session).
	if GameState.has_pending_position:
		# Main-menu CONTINUE loaded a save before this scene existed.
		_player.global_position = GameState.pending_position
		_player.rotation.y = GameState.pending_yaw
		GameState.has_pending_position = false
		if _player.has_method("sync_camera"):
			_player.sync_camera()
	elif start_at_saved_position and SaveSystem.has_save(SaveSystem.AUTOSAVE_SLOT):
		SaveSystem.load_game(SaveSystem.AUTOSAVE_SLOT)
	else:
		var start := IslandLayout.HERO_HOUSE
		_player.global_position = Vector3(
			start.x,
			IslandTerrain.height_at(start.x, start.y + 1.5) + 0.5,
			start.y + 1.5
		)
		_player.rotation.y = 0.0  # facing north, toward the balcony doorway
		if _player.has_method("sync_camera"):
			_player.sync_camera()

	# Entry safety: the player camera must be active and terrain/zones
	# around the spawn must exist immediately, so a slow first load can
	# never leave the player stranded under the island staring at empty
	# sky (the flat blue clear-color screen).
	var cam3d := _player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if cam3d != null:
		cam3d.current = true
	var loading_screen := get_tree().get_first_node_in_group("loading_screen")
	if loading_screen != null and loading_screen.has_method("set_progress"):
		loading_screen.call("set_progress", 0.96, "بناء الجزيرة")
	var streamer := get_tree().get_first_node_in_group("terrain_streamer")
	if streamer != null and streamer.has_method("force_update_tiles"):
		streamer.call("force_update_tiles")
	var zones := $IslandRoot.get_node_or_null("ZoneManager") as Node
	if zones != null and zones.has_method("force_refresh"):
		zones.call("force_refresh")

	StoryDirector.bind_world(
		_player, _story_ui,
		$IslandRoot/Bridge,
		$IslandRoot/ZombieDirector
	)
	_apply_settings()
	GameState.set_paused(false)
	if loading_screen != null and loading_screen.has_method("set_progress"):
		loading_screen.call("set_progress", 1.0, "الدخول إلى الجزيرة")
	if loading_screen != null and loading_screen.has_method("hide_loading"):
		loading_screen.call_deferred("hide_loading")


func _process(delta: float) -> void:
	if GameState.is_paused:
		return
	# Slow, lightweight day/night lighting cycle without extra dynamic lights.
	# Sky colors, fog and sun follow the same cycle; the Weather system scales
	# sun/fog/ambient through its smoothed factors.
	_day_time = wrapf(_day_time + delta * 0.0018, 0.0, TAU)
	var elevation := -0.45 - sin(_day_time) * 0.55
	_sun.rotation = Vector3(elevation, -0.55 + cos(_day_time) * 0.2, 0.0)
	var dusk := clampf(-sin(_day_time), 0.0, 1.0)
	var dayness := clampf(0.5 + 0.5 * sin(_day_time), 0.0, 1.0)
	var weather := get_tree().get_first_node_in_group("weather_system")
	var sun_factor := 1.0
	var fog_factor := 1.0
	var ambient_factor := 1.0
	if weather != null:
		sun_factor = float(weather.call("get_sun_factor")) if weather.has_method("get_sun_factor") else 1.0
		fog_factor = float(weather.call("get_fog_factor")) if weather.has_method("get_fog_factor") else 1.0
		ambient_factor = float(weather.call("get_ambient_factor")) if weather.has_method("get_ambient_factor") else 1.0
	_sun.light_energy = lerpf(1.1, 0.45, dusk) * sun_factor
	if _env != null:
		_env.ambient_light_energy = lerpf(0.78, 0.38, dusk) * ambient_factor
		var base_fog := float(PerformanceManager.get_setting("fog_density"))
		_env.fog_density = base_fog * fog_factor
		var fog_col := SKY_DUSK_HORIZON.lerp(SKY_DAY_HORIZON, dayness)
		_env.fog_light_color = fog_col
	if _sky_material != null:
		_sky_material.sky_top_color = SKY_DUSK_TOP.lerp(SKY_DAY_TOP, dayness)
		_sky_material.sky_horizon_color = SKY_DUSK_HORIZON.lerp(SKY_DAY_HORIZON, dayness)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or GameState.is_paused:
		return
	_rescue_timer += delta
	if _rescue_timer < 0.25:
		return
	_rescue_timer = 0.0
	var pos := _player.global_position
	if pos.y < -30.0:
		var start := IslandLayout.HERO_HOUSE
		_player.global_position = Vector3(start.x, IslandTerrain.height_at(start.x, start.y) + 2.0, start.y)
	elif pos.y < IslandTerrain.height_at(pos.x, pos.z) - 6.0:
		var surface := IslandTerrain.height_at(pos.x, pos.z)
		_player.global_position = Vector3(pos.x, maxf(surface + 1.5, 2.0), pos.z)
	else:
		return
	var body3d := _player as CharacterBody3D
	if body3d != null:
		body3d.velocity = Vector3.ZERO
	if _player.has_method("sync_camera"):
		_player.sync_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		if not _story_ui.is_cinematic_active():
			toggle_pause()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"heal") and not GameState.is_paused:
		if _weapons.heal():
			_story_ui.show_toast("Used a first aid kit.")
	elif event.is_action_pressed(&"switch_weapon") and not GameState.is_paused:
		_weapons.switch_next()


func _on_gameplay_action(action: StringName) -> void:
	if GameState.is_paused or GameState.is_cinematic:
		return
	match action:
		&"fire":
			_weapons.fire()
		&"reload":
			_weapons.reload()
		&"melee":
			_weapons.melee_attack()
		&"switch_weapon":
			_weapons.switch_next()
		&"interact":
			if not _interaction.interact():
				_story_ui.show_toast("Nothing to interact with here.", 1.2)
		&"heal":
			if _weapons.heal():
				_story_ui.show_toast("Used a first aid kit.")
		&"flashlight":
			pass  # handled by PlayerController
		_:
			pass


func toggle_pause() -> void:
	GameState.set_paused(not GameState.is_paused)


func _on_pause_state_changed(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		_pause_menu.show_menu()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_pause_menu.hide_menu()


func _on_load_requested(slot: int) -> void:
	if SaveSystem.load_game(slot):
		var player_pos: Vector3 = _player.global_position
		_player.global_position = player_pos
		if _player.has_method("sync_camera"):
			_player.sync_camera()
		GameState.set_paused(false)
		_story_ui.show_toast("Game loaded.")
		StoryDirector.refresh_state()
	else:
		GameState.set_paused(false)
		_story_ui.show_toast("Could not load that slot.")


func _apply_settings() -> void:
	var controls := _mobile_controls as Node
	if controls != null and controls.has_method("set_touch_sensitivities"):
		controls.set_touch_sensitivities(
			SettingsManager.effective_camera_sensitivity(),
			SettingsManager.effective_aim_sensitivity()
		)
	var player_ctrl := _player as Node
	if player_ctrl != null and player_ctrl.has_method("set_touch_sensitivities"):
		player_ctrl.set_touch_sensitivities(
			SettingsManager.effective_camera_sensitivity(),
			SettingsManager.effective_aim_sensitivity()
		)
	# Re-apply graphics toggles (shadows/MSAA/resolution/effects) to the live
	# sun, environment and viewport now that the world exists.
	PerformanceManager.set_quality(SettingsManager.quality)
