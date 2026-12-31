extends Node
## Terrain grounding proof in the real game scene.
## Drops and walks/runs the player over residential streets, forest and
## mountain slopes, the gorge bridge approach, beach and the harbor pier,
## sampling every physics frame: the player must never sink below the
## analytic surface and must end each leg standing on the floor.
## Run with: godot --headless --path . res://tests/terrain_walk_smoke.tscn

var _player: CharacterBody3D
var _failed := false


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> bool:
	if condition:
		print("  ok: ", message)
	else:
		_failed = true
		printerr("  FAIL: ", message)
	return condition


func _place(x: float, z: float, drop: float) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(x, IslandTerrain.height_at(x, z) + drop, z)
	_player.sync_camera()


func _settle(max_seconds: float) -> bool:
	# Require sustained contact: a single stale is_on_floor() from before a
	# teleport must not end the wait while the player is still falling.
	var waited := 0.0
	var contact_frames := 0
	while waited < max_seconds:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
		if _player.is_on_floor() and absf(_player.velocity.y) < 0.5:
			contact_frames += 1
			if contact_frames >= 3:
				return true
		else:
			contact_frames = 0
	return _player.is_on_floor()


func _grounded_at(x: float, z: float, drop: float, label: String) -> void:
	_place(x, z, drop)
	var landed := await _settle(3.0)
	var analytic := IslandTerrain.height_at(_player.global_position.x, _player.global_position.z)
	var clearance := _player.global_position.y - analytic
	_check(landed, "%s: player lands on floor (clearance %.2f m)" % [label, clearance])
	_check(clearance > -2.5 and clearance < 3.0, "%s: feet rest on the surface (%.2f m)" % [label, clearance])


func _walk_leg(label: String, from: Vector2, direction: Vector2, seconds: float) -> void:
	_place(from.x, from.y, 1.5)
	await _settle(3.0)
	# move_forward maps to local +Z in the controller, so yaw=(sin,cos)=dir.
	_player.camera_yaw = atan2(direction.x, direction.y)
	_player.sync_camera()
	Input.action_press("move_forward")
	Input.action_press("run")
	var min_clearance := 999.0
	var start_pos := _player.global_position
	var waited := 0.0
	while waited < seconds:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
		var p := _player.global_position
		min_clearance = minf(min_clearance, p.y - IslandTerrain.height_at(p.x, p.z))
	Input.action_release("move_forward")
	Input.action_release("run")
	await _settle(2.0)
	var travelled := Vector2(
		_player.global_position.x - start_pos.x,
		_player.global_position.z - start_pos.z
	).length()
	_check(min_clearance > -2.5, "%s: never fell below the surface (min %.2f m)" % [label, min_clearance])
	_check(_player.is_on_floor(), "%s: still grounded after walking %.1f m" % [label, travelled])


func _run() -> void:
	var scene := load("res://scenes/game/game_root.tscn") as PackedScene
	if not _check(scene != null, "Game root scene should load."):
		get_tree().quit(1)
		return
	var game := scene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame
	_player = game.get_node("Player") as CharacterBody3D
	if not _check(_player != null, "Player should exist."):
		get_tree().quit(1)
		return

	await _grounded_at(-1150.0, 700.0, 6.0, "residential drop")
	await _grounded_at(-440.0, 160.0, 6.0, "forest hill drop")
	await _grounded_at(420.0, -640.0, 6.0, "mountain slope drop")
	await _grounded_at(-1050.0, -700.0, 6.0, "beach drop")

	await _walk_leg("residential street run", Vector2(-1100.0, 720.0), Vector2.RIGHT, 3.0)
	await _walk_leg("forest slope run", Vector2(-440.0, 120.0), Vector2(0.25, 1.0).normalized(), 4.0)
	await _walk_leg("mountain slope run", Vector2(420.0, -580.0), Vector2(0.0, -1.0), 4.0)
	await _walk_leg("town plateau run", Vector2(320.0, 360.0), Vector2.LEFT, 3.0)
	await _walk_leg("beach run", Vector2(-1000.0, -700.0), Vector2.LEFT, 3.0)
	await _walk_leg("bridge approach run", Vector2(650.0, 200.0), Vector2.RIGHT, 3.0)

	# Harbor pier: the deck is a walkable platform out over the water.
	var pier_deck_y := IslandTerrain.height_at(1380.0, -340.0) + 1.1
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(1400.0, pier_deck_y + 1.5, -340.0)
	_player.sync_camera()
	var landed := await _settle(3.0)
	_check(landed, "pier: player lands on the pier deck")
	_check(
		absf(_player.global_position.y - pier_deck_y) < 0.8,
		"pier: feet rest on deck height (y=%.2f deck=%.2f)" % [_player.global_position.y, pier_deck_y]
	)

	# Island-wide grounding sweep: coarse grid drops tracking minimum
	# clearance every physics frame — a fall-through hole shows as a deep
	# negative dip even if the fall rescue later lifts the player back.
	var sweep_failures := 0
	var sweep_checked := 0
	for gx in range(-1500, 1600, 200):
		for gz in range(-1100, 1200, 200):
			var analytic_at_drop := IslandTerrain.height_at(float(gx), float(gz))
			if analytic_at_drop < 1.0:
				continue  # open water
			_place(float(gx), float(gz), 3.0)
			var min_clearance := 99.0
			var sweep_waited := 0.0
			var sweep_landed := false
			while sweep_waited < 1.6:
				await get_tree().physics_frame
				sweep_waited += get_physics_process_delta_time()
				var clearance_now := _player.global_position.y - IslandTerrain.height_at(_player.global_position.x, _player.global_position.z)
				min_clearance = minf(min_clearance, clearance_now)
				if _player.is_on_floor() and absf(_player.velocity.y) < 0.5:
					sweep_landed = true
					break
			sweep_checked += 1
			if not sweep_landed or min_clearance < -3.5:
				sweep_failures += 1
				printerr("  SWEEP FAIL at (%d,%d): landed=%s min_clearance=%.2f y=%.2f analytic=%.2f" % [gx, gz, sweep_landed, min_clearance, _player.global_position.y, analytic_at_drop])
	_check(sweep_failures == 0, "island grounding sweep passed (%d drops, %d failures)" % [sweep_checked, sweep_failures])

	# Visual grounding: terrain must never be culled from the player's
	# viewpoint (the "transparent ground showing colors underneath" bug).
	# Visual winding must match the proven collision winding, and the
	# terrain material renders both sides as a guarantee.
	var streamer := get_tree().get_first_node_in_group("terrain_streamer")
	_check(streamer != null, "terrain streamer exists for visual checks")
	if streamer != null:
		var tiles: Dictionary = streamer.get("_tiles")
		var checked := false
		for key in tiles.keys():
			var entry: Dictionary = tiles[key]
			var visual := entry.get("visual") as MeshInstance3D
			var collision_mesh := entry.get("collision_mesh") as ArrayMesh
			if visual == null or collision_mesh == null:
				continue
			var mat := visual.material_override as BaseMaterial3D
			_check(mat != null and mat.cull_mode == BaseMaterial3D.CULL_DISABLED, "terrain material renders both sides (never invisible from above)")
			var visual_tool := MeshDataTool.new()
			var collision_tool := MeshDataTool.new()
			if visual_tool.create_from_surface(visual.mesh, 0) == OK and collision_tool.create_from_surface(collision_mesh, 0) == OK:
				if visual_tool.get_face_count() > 0 and collision_tool.get_face_count() > 0:
					var vv0 := visual_tool.get_vertex(visual_tool.get_face_vertex(0, 0))
					var vv1 := visual_tool.get_vertex(visual_tool.get_face_vertex(0, 1))
					var vv2 := visual_tool.get_vertex(visual_tool.get_face_vertex(0, 2))
					var cv0 := collision_tool.get_vertex(collision_tool.get_face_vertex(0, 0))
					var cv1 := collision_tool.get_vertex(collision_tool.get_face_vertex(0, 1))
					var cv2 := collision_tool.get_vertex(collision_tool.get_face_vertex(0, 2))
					var visual_cross := (vv1 - vv0).cross(vv2 - vv0)
					var collision_cross := (cv1 - cv0).cross(cv2 - cv0)
					_check(visual_cross.y != 0.0 and signf(visual_cross.y) == signf(collision_cross.y), "terrain visual winding matches collision winding (front-facing from player view)")
					checked = true
			break
		_check(checked, "a streamed terrain tile with collision mesh was checked")

	if _failed:
		printerr("Terrain walk smoke test FAILED.")
		get_tree().quit(1)
		return
	print("Terrain walk smoke test passed (drops, slopes, bridge, beach, pier).")
	get_tree().quit(0)
