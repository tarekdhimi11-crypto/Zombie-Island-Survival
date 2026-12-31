extends Node
## Main menu + settings + sky/weather + HUD smoke test in the real project.
## Verifies: menu buttons exist and work (NEW GAME resets, CONTINUE loads a
## pending position, SETTINGS opens the shared 3-page panel), settings write
## through to SettingsManager/PerformanceManager/viewport, the game scene
## has a procedural sky with a weather system (rain emits, fog factor rises),
## touch buttons cover every required action, and the player rig exposes the
## full dedicated animation set.
## Run: godot --headless --path . res://tests/main_menu_smoke.tscn

var _failed := false


func _check(condition: bool, message: String) -> bool:
	if condition:
		print("  ok: ", message)
	else:
		_failed = true
		printerr("  FAIL: ", message)
	return condition


func _find_button(root: Node, node_name: String) -> Button:
	if root is Button and root.name == node_name:
		return root as Button
	for child in root.get_children():
		var found := _find_button(child, node_name)
		if found != null:
			return found
	return null


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(
		String(ProjectSettings.get_setting("application/run/main_scene")) == "res://scenes/ui/main_menu.tscn",
		"Project main scene should be the main menu."
	)

	# --- Main menu scene ---
	var menu_scene := load("res://scenes/ui/main_menu.tscn") as PackedScene
	if not _check(menu_scene != null, "Main menu scene should load."):
		get_tree().quit(1)
		return
	var menu := menu_scene.instantiate()
	get_tree().root.add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	menu.set("allow_scene_change", false)

	var new_game_btn := _find_button(menu, "NewGameButton")
	var continue_btn := _find_button(menu, "ContinueButton")
	var settings_btn := _find_button(menu, "SettingsButton")
	_check(new_game_btn != null, "NEW GAME button exists.")
	_check(continue_btn != null, "CONTINUE button exists.")
	_check(settings_btn != null, "SETTINGS button exists.")

	# --- Settings panel: three pages, live writes ---
	settings_btn.pressed.emit()
	await get_tree().process_frame
	var panel: PanelContainer = menu.get("_settings_panel")
	_check(panel != null and panel.visible, "Settings button opens the settings panel.")
	_check(int(panel.call("current_page")) == 0, "Settings opens on the GRAPHICS page.")

	panel.call("show_page", 1)
	_check(int(panel.call("current_page")) == 1, "SENSITIVITY page opens.")
	var aim_slider: HSlider = panel.get("_aim_slider")
	aim_slider.value = 0.003
	_check(
		is_equal_approx(SettingsManager.aim_sensitivity, 0.003),
		"Aim sensitivity slider writes to SettingsManager (%.5f)." % SettingsManager.aim_sensitivity
	)
	_check(
		is_equal_approx(SettingsManager.effective_aim_sensitivity(), 0.003 * SettingsManager.general_sensitivity),
		"Effective aim sensitivity applies the general multiplier."
	)

	panel.call("show_page", 2)
	_check(int(panel.call("current_page")) == 2, "CUSTOMIZE page opens.")
	var hud_scale: HSlider = panel.get("_hud_scale_slider")
	hud_scale.value = 1.2
	_check(
		is_equal_approx(SettingsManager.hud_global_scale, 1.2),
		"HUD size slider persists global scale (%.2f)." % SettingsManager.hud_global_scale
	)
	hud_scale.value = 1.0

	panel.call("show_page", 0)
	var msaa_option: OptionButton = panel.get("_msaa_option")
	msaa_option.select(2)
	msaa_option.item_selected.emit(2)
	await get_tree().process_frame
	_check(SettingsManager.msaa_level == 2, "MSAA option writes msaa_level.")
	_check(
		get_tree().root.get_viewport().msaa_3d == Viewport.MSAA_4X,
		"Viewport MSAA is actually applied (4x)."
	)
	msaa_option.select(0)
	msaa_option.item_selected.emit(0)

	var quality_option: OptionButton = panel.get("_quality_option")
	quality_option.select(0)
	quality_option.item_selected.emit(0)
	_check(PerformanceManager.quality == 0, "Quality preset applies to PerformanceManager (Low).")
	quality_option.select(1)
	quality_option.item_selected.emit(1)

	panel.call("hide_panel")

	# --- CONTINUE (if a save exists in this user profile) ---
	var best_slot: int = int(menu.call("_best_save_slot"))
	if best_slot >= 0:
		_check(not continue_btn.disabled, "CONTINUE enabled when a save exists.")
		continue_btn.pressed.emit()
		await get_tree().create_timer(0.7).timeout
		_check(String(menu.get("pending_action")) == "continue", "CONTINUE records pending continue.")
		_check(bool(GameState.has_pending_position), "CONTINUE stores a pending player position for game_root.")
		GameState.has_pending_position = false
	else:
		_check(continue_btn.disabled, "CONTINUE disabled without any save.")

	# --- NEW GAME ---
	GameState.set_flag(&"weapon_gift_received", true)
	new_game_btn.pressed.emit()
	await get_tree().create_timer(0.7).timeout
	_check(String(menu.get("pending_action")) == "new_game", "NEW GAME records pending new game.")
	_check(not bool(GameState.get_flag(&"weapon_gift_received")), "NEW GAME resets story flags.")
	_check(is_equal_approx(GameState.health, GameState.MAX_HEALTH), "NEW GAME restores full health.")
	menu.queue_free()
	await get_tree().process_frame

	# --- Game scene: sky, weather, HUD actions, animations ---
	var game_scene := load("res://scenes/game/game_root.tscn") as PackedScene
	var game := game_scene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame

	var env_node := game.get_node("WorldEnvironment") as WorldEnvironment
	_check(env_node != null and env_node.environment != null, "WorldEnvironment exists.")
	if env_node != null and env_node.environment != null:
		_check(env_node.environment.background_mode == Environment.BG_SKY, "Environment uses a Sky background.")
		_check(
			env_node.environment.sky != null and env_node.environment.sky.sky_material is ProceduralSkyMaterial,
			"Sky uses a ProceduralSkyMaterial."
		)

	var weather := get_tree().get_first_node_in_group("weather_system")
	_check(weather != null, "Weather system exists in the game scene.")
	if weather != null:
		weather.call("force_weather", 3)  # RAIN
		await get_tree().create_timer(1.2).timeout
		var rain: GPUParticles3D = weather.get("_rain")
		_check(rain != null and rain.emitting, "RAIN state emits rain particles.")
		_check(float(weather.call("get_fog_factor")) > 1.1, "RAIN raises the fog factor (%.2f)." % float(weather.call("get_fog_factor")))
		_check((weather.get("_clouds") as Array).size() >= 10, "Sky has drifting cloud layer.")
		weather.call("force_weather", 0)

	var required_actions := [&"run", &"crouch", &"aim", &"fire", &"reload", &"switch_weapon", &"interact", &"flashlight", &"jump", &"heal", &"melee"]
	var found_actions: Dictionary = {}
	_collect_button_actions(game.get_node("MobileControls"), found_actions)
	for action in required_actions:
		_check(found_actions.has(action), "Touch button exists for action: %s" % action)

	var player: Node3D = game.get_node("Player")
	var anim_player: AnimationPlayer = player.get_node("VisualRoot/AnimationPlayer")
	for clip in [&"sprint", &"land", &"hit", &"death", &"get_up", &"pickup"]:
		_check(anim_player.has_animation(clip), "Player animation exists: %s" % clip)

	# Loading overlay: persistent node with show/progress/hide API, so the
	# player sees progress (never an empty blue screen) while entering.
	var loading_script := load("res://scripts/ui/loading_screen.gd") as GDScript
	var loading := loading_script.new() as CanvasLayer
	get_tree().root.add_child(loading)
	_check(loading != null and loading.is_in_group("loading_screen"), "Loading screen joins the loading_screen group.")
	loading.call("show_loading", "جارٍ تحميل")
	_check(bool(loading.call("is_showing")), "Loading screen shows on entry request.")
	loading.call("set_progress", 0.5, "جارٍ تحميل")
	_check(is_equal_approx(float((loading.get("_bar") as ProgressBar).value), 50.0), "Loading progress updates the bar.")
	loading.call("hide_loading")
	await get_tree().create_timer(0.5).timeout
	_check(not bool(loading.call("is_showing")), "Loading screen hides after entry.")

	# Entry safety: the player camera must be active on entry, and the
	# fall rescue must recover a player pushed under the terrain (the
	# flat blue-screen failure seen on slow devices).
	var viewport_cam := get_viewport().get_camera_3d()
	_check(viewport_cam != null and viewport_cam == player.get_node("CameraPivot/SpringArm3D/Camera3D"), "Player camera is active on entry.")
	player.global_position = Vector3(player.global_position.x, IslandTerrain.height_at(player.global_position.x, player.global_position.z) - 30.0, player.global_position.z)
	await get_tree().create_timer(1.2).timeout
	_check(player.global_position.y > IslandTerrain.height_at(player.global_position.x, player.global_position.z) - 6.0, "Fall rescue recovers a player under the terrain.")

	# Adaptive frame rate: target follows the device refresh rate (never a
	# fixed cap), Engine cap matches it, and the adaptive 3D scale stays in
	# bounds so weak phones trade resolution instead of stuttering.
	var perf := get_node_or_null("/root/PerformanceManager")
	_check(perf != null and int(perf.call("get_target_fps")) > 0, "Frame-rate target follows the device display.")
	if perf != null:
		_check(Engine.max_fps == int(perf.call("get_target_fps")), "Engine fps cap matches the device target.")
		var adaptive := float(perf.call("get_adaptive_scale"))
		_check(adaptive > 0.0 and adaptive <= 1.0, "Adaptive resolution scale stays in bounds.")

	if _failed:
		printerr("Main menu/settings/sky smoke test FAILED.")
		get_tree().quit(1)
		return
	print("Main menu, settings, sky/weather, HUD and animation smoke test passed.")
	get_tree().quit(0)


func _collect_button_actions(node: Node, out: Dictionary) -> void:
	if node is Button and node.has_meta("action_name"):
		out[StringName(node.get_meta("action_name"))] = true
	for child in node.get_children():
		_collect_button_actions(child, out)
