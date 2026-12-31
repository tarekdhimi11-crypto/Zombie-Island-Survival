extends Node
## Smoke test for terrain, batched geometry, buildings, zones, and bridge.
## Run with: godot --headless --path . res://tests/world_systems_smoke.tscn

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

	# Terrain: continuity, sea, and key landmark elevations.
	var h0 := IslandTerrain.height_at(IslandLayout.HERO_HOUSE.x, IslandLayout.HERO_HOUSE.y)
	var h1 := IslandTerrain.height_at(IslandLayout.HERO_HOUSE.x + 1.0, IslandLayout.HERO_HOUSE.y)
	if not _check(absf(h1 - h0) < 2.0, "Terrain should be continuous at 1 m step."):
		get_tree().quit(1)
		return
	if not _check(IslandTerrain.height_at(1900.0, 0.0) < 0.0, "Water outside island should be below sea level."):
		get_tree().quit(1)
		return
	if not _check(
		IslandTerrain.height_at(IslandLayout.GORGE_CENTER_X, 200.0) < IslandLayout.BRIDGE_DECK_ELEVATION - 20.0,
		"Gorge center should be far below the bridge deck."
	):
		get_tree().quit(1)
		return
	if not _check(
		IslandTerrain.height_at(420.0, -760.0) > 130.0, "Mountain peak should rise above 130 m."
	):
		get_tree().quit(1)
		return

	# Batched geometry: normals, indices, vertex colors.
	var batch := MeshBatch.new()
	batch.add_box(Vector3.ZERO, Vector3(2, 2, 2), Color(0.5, 0.4, 0.3))
	batch.add_gable_roof(Vector3(0, 1, 0), 3.0, 3.0, 1.0, Color(0.2, 0.2, 0.2))
	batch.add_cone(Vector3(0, 4, 0), 1.0, 3.0, Color(0.1, 0.2, 0.1))
	var mesh := batch.build()
	if not _check(mesh.get_surface_count() == 1, "MeshBatch should build one surface."):
		get_tree().quit(1)
		return
	if not _check(batch.vertex_count() > 40, "MeshBatch should emit geometry."):
		get_tree().quit(1)
		return
	var surface_arrays: Array = mesh.surface_get_arrays(0)
	if not _check((surface_arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == batch.vertex_count(), "Normals should match vertices."):
		get_tree().quit(1)
		return

	# Building with enterable doorway, door, and collision.
	var structure_root := Node3D.new()
	get_tree().root.add_child(structure_root)
	var built := BuildingBuilder.build(structure_root, Vector3(0, 0, 0), {
		"name": "TestHouse", "width": 9.0, "depth": 8.0, "enterable": true, "porch": true
	})
	var door := built["door"] as Door
	var wall_body := built["collision"] as StaticBody3D
	if not _check(door != null, "Enterable building should have a door."):
		get_tree().quit(1)
		return
	if not _check(wall_body != null and wall_body.get_child_count() >= 5, "Building should have wall collisions."):
		get_tree().quit(1)
		return
	door.interact(structure_root)
	if not _check(door.is_open, "Door should open on interaction."):
		get_tree().quit(1)
		return

	# Zone population: verify geometry, pickups, and story trigger in residential.
	var zone_scene := load("res://scenes/world/zones/zone_01_residential.tscn") as PackedScene
	var zone := zone_scene.instantiate()
	get_tree().root.add_child(zone)
	await get_tree().process_frame
	var mesh_count := zone.find_children("*", "MeshInstance3D", true, false).size()
	var interactable_count := zone.find_children("*", "Interactable", true, false).size()
	var story_triggers := zone.find_children("*", "StoryTrigger", true, false).size()
	if not _check(mesh_count >= 5, "Residential zone should contain buildings and props."):
		get_tree().quit(1)
		return
	if not _check(interactable_count >= 4, "Residential zone should contain pickups and containers."):
		get_tree().quit(1)
		return
	if not _check(story_triggers >= 1, "Residential zone should contain the balcony story trigger."):
		get_tree().quit(1)
		return

	# Bridge collapse event.
	var bridge_script := load("res://scripts/world/structures/bridge_structure.gd") as Script
	var bridge := bridge_script.new() as Node3D
	get_tree().root.add_child(bridge)
	await get_tree().process_frame
	var center_body := bridge.get_node_or_null("CenterSpanCollision") as StaticBody3D
	if not _check(center_body != null and center_body.collision_layer != 0, "Bridge center should start intact."):
		get_tree().quit(1)
		return
	bridge.trigger_collapse()
	if not _check(bridge.is_collapsed and center_body.collision_layer == 0, "Bridge collapse should disable the center span."):
		get_tree().quit(1)
		return

	# Audio loops must wrap seamlessly: a discontinuity at the loop point
	# clicks/zaps every cycle (every 2 s for ambience on mobile).
	var audio_manager := get_node_or_null("/root/AudioManager")
	if not _check(audio_manager != null, "AudioManager autoload exists."):
		get_tree().quit(1)
		return
	for sound_id in [&"wind_ambience", &"cinematic_drone"]:
		var stream := audio_manager.call("_get_stream", sound_id) as AudioStreamWAV
		if not _check(stream != null and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s loops." % sound_id):
			get_tree().quit(1)
			return
		var frames := stream.data.size() / 2
		# Regression: samples once encoded through a copy-on-write temporary
		# were silently lost (all-zero stream); the wrap check passed vacuously.
		var peak := 0
		for frame_index in range(frames):
			peak = maxi(peak, absi(stream.data.decode_s16(frame_index * 2)))
		if not _check(peak > 500, "%s is not silent (peak %d)." % [sound_id, peak]):
			get_tree().quit(1)
			return
		var first_sample := stream.data.decode_s16(0)
		var last_sample := stream.data.decode_s16((frames - 1) * 2)
		if not _check(
			absi(last_sample - first_sample) < 4000,
			"%s wraps seamlessly (loop jump %d)." % [sound_id, absi(last_sample - first_sample)]
		):
			get_tree().quit(1)
			return

	print("World systems smoke tests passed.")
	get_tree().quit()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
