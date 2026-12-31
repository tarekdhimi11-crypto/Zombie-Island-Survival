extends Node3D
## Streams 200 x 200 m terrain tiles around the player.
## Only nearby tiles get trimesh collision; distant tiles are visual only.

const TILE_SIZE := 200.0
const GRID_X := 16  # 3200 / 200
const GRID_Z := 12  # 2400 / 200
const COLLISION_MARGIN := 80.0
## Fixed fine resolution for collision meshes, independent of visual quality,
## so slopes sampled by the analytic height function stay walkable. The
## analytic detail term is damped to wavelengths this step can represent.
const COLLISION_STEP := 4.0
## Tiles within this Chebyshev distance of the player's tile ALWAYS collide.
const GUARANTEE_TILES := 1
## Visual meshes within this Chebyshev tile radius build immediately;
## outer tiles queue and build a few per frame (see _process).
const VISUAL_IMMEDIATE_RADIUS := 2

@export var player_path: NodePath

var _player: Node3D = null
var _tiles: Dictionary = {}  # Vector2i(tile_x, tile_z) -> Dictionary{visual, body, collision_step}
var _quality_step: float = 12.0
var _collision_radius: float = 360.0
var _last_player_tile := Vector2i(999, 999)
var _check_timer := 0.0
var _pending_visual: Array[Vector2i] = []


func _ready() -> void:
	add_to_group("terrain_streamer")
	_player = get_node_or_null(player_path) as Node3D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null and get_parent() != null and get_parent().get_parent() != null:
		# IslandRoot readies before the Player sibling registers in the
		# group; find it by tree position so first tiles build around the
		# spawn instead of the origin.
		_player = get_parent().get_parent().get_node_or_null("Player") as Node3D
	PerformanceManager.quality_changed.connect(_on_quality_changed)
	_on_quality_changed(PerformanceManager.quality)
	_update_tiles(true)


func _on_quality_changed(_quality: int) -> void:
	var new_step := float(PerformanceManager.get_setting("terrain_step"))
	var new_radius := float(PerformanceManager.get_setting("terrain_radius"))
	if not _tiles.is_empty() and is_equal_approx(new_step, _quality_step) and is_equal_approx(new_radius, _collision_radius):
		# Same resolution as the built tiles (GameRoot re-applies the
		# persisted quality on entry): rebuilding would double the entry
		# hitch on slow phones for zero visual gain.
		return
	_quality_step = new_step
	_collision_radius = new_radius
	# Rebuild tiles at the new mesh resolution.
	for key in _tiles.keys():
		var entry: Dictionary = _tiles[key]
		if is_instance_valid(entry["visual"]):
			entry["visual"].queue_free()
		if is_instance_valid(entry["body"]):
			entry["body"].queue_free()
	_tiles.clear()
	_pending_visual.clear()
	_last_player_tile = Vector2i(999, 999)
	if is_node_ready():
		_update_tiles(true)


## Rebuilds streamed tiles around the player immediately (entry safety:
## GameRoot calls this right after spawning so ground collision exists
## under the player before physics settles).
func force_update_tiles() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		return
	_update_tiles(true)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	# Synchronous rebuild the moment the player enters a new tile (including
	# story teleports): nearby ground collision must exist before the next
	# physics step, never up to a quarter second later.
	var tile := _tile_of(_player.global_position.x, _player.global_position.z)
	if tile != _last_player_tile:
		_check_timer = 0.0
		_update_tiles(true)
		return
	_check_timer += delta
	if _check_timer >= 0.25:
		_check_timer = 0.0
		_update_tiles(false)
	# Deferred outer visuals: a few queued tiles per frame, so neither
	# entry nor fast travel hitches on a full ring of heightfield sampling.
	var budget := 3
	while budget > 0 and not _pending_visual.is_empty():
		budget -= 1
		var key: Vector2i = _pending_visual.pop_back()
		if not _tiles.has(key):
			continue
		var pending_entry: Dictionary = _tiles[key]
		if pending_entry.get("visual") == null:
			var pending_origin: Vector2 = pending_entry["origin"]
			_build_visual_for(pending_entry, key.x, key.y, pending_origin.x, pending_origin.y)


func _tile_of(px: float, pz: float) -> Vector2i:
	return Vector2i(
		clampi(int(floor((px + IslandLayout.ISLAND_SIZE.x * 0.5) / TILE_SIZE)), 0, GRID_X - 1),
		clampi(int(floor((pz + IslandLayout.ISLAND_SIZE.y * 0.5) / TILE_SIZE)), 0, GRID_Z - 1)
	)

func _update_tiles(_force: bool) -> void:
	var px := _player.global_position.x if _player != null and is_instance_valid(_player) else 0.0
	var pz := _player.global_position.z if _player != null and is_instance_valid(_player) else 0.0
	var center_tile := _tile_of(px, pz)
	_last_player_tile = center_tile
	var tile_radius := int(ceil((_collision_radius + COLLISION_MARGIN) / TILE_SIZE)) + 1
	for tx in range(GRID_X):
		for tz in range(GRID_Z):
			var key := Vector2i(tx, tz)
			var origin_x := -IslandLayout.ISLAND_SIZE.x * 0.5 + float(tx) * TILE_SIZE
			var origin_z := -IslandLayout.ISLAND_SIZE.y * 0.5 + float(tz) * TILE_SIZE
			var should_exist := absi(tx - center_tile.x) <= tile_radius and absi(tz - center_tile.y) <= tile_radius
			if should_exist and not _tiles.has(key):
				var entry: Dictionary = _build_tile(tx, tz, origin_x, origin_z)
				_tiles[key] = entry
				if maxi(absi(tx - center_tile.x), absi(tz - center_tile.y)) <= VISUAL_IMMEDIATE_RADIUS:
					_build_visual_for(entry, tx, tz, origin_x, origin_z)
				elif not _pending_visual.has(key):
					_pending_visual.append(key)
			elif not should_exist and _tiles.has(key):
				_destroy_tile(key)
	# Collision state: the player's tile and its 8 neighbours always collide;
	# the outer streamed ring follows the quality radius.
	for key in _tiles.keys():
		var entry: Dictionary = _tiles[key]
		var chebyshev := maxi(absi(key.x - center_tile.x), absi(key.y - center_tile.y))
		var origin: Vector2 = entry["origin"]
		var distance := Vector2(px - (origin.x + TILE_SIZE * 0.5), pz - (origin.y + TILE_SIZE * 0.5)).length()
		var needs_collision := chebyshev <= GUARANTEE_TILES or distance <= _collision_radius + TILE_SIZE * 0.7
		_set_collision(entry, needs_collision)


func _set_collision(entry: Dictionary, enabled: bool) -> void:
	var body: StaticBody3D = entry["body"]
	if not is_instance_valid(body):
		return
	if enabled:
		var shape := body.get_node_or_null("TileShape") as CollisionShape3D
		if shape != null and shape.shape == null:
			var collision_mesh: ArrayMesh = entry["collision_mesh"]
			if collision_mesh == null:
				var origin: Vector2 = entry["origin"]
				collision_mesh = _build_collision_mesh(origin.x, origin.y)
				entry["collision_mesh"] = collision_mesh
			var trimesh := collision_mesh.create_trimesh_shape()
			if "backface_collision" in trimesh:
				trimesh.set("backface_collision", true)
			shape.shape = trimesh
		body.collision_layer = 1
	elif body.collision_layer != 0:
		body.collision_layer = 0


## Fine trimesh (fixed 5 m step) used only for collision, so the walkable
## surface matches the analytic terrain on slopes at every quality level.
func _build_collision_mesh(origin_x: float, origin_z: float) -> ArrayMesh:
	var segments := int(round(TILE_SIZE / COLLISION_STEP))
	var step := TILE_SIZE / float(segments)
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for iz in range(segments + 1):
		for ix in range(segments + 1):
			var x := origin_x + float(ix) * step
			var z := origin_z + float(iz) * step
			vertices.append(Vector3(x, IslandTerrain.height_at(x, z), z))
	for iz in range(segments):
		for ix in range(segments):
			var a := iz * (segments + 1) + ix
			var b := a + 1
			var c := a + segments + 2
			var d := a + segments + 1
	# Winding intentionally opposite to the visual mesh: Godot physics treats
	# this order as front-facing from above; the visual order collides only
	# from below, which caused fall-through-ground. See _set_collision.
			indices.append(a)
			indices.append(c)
			indices.append(d)
			indices.append(a)
			indices.append(b)
			indices.append(c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Builds (or rebuilds) the visual heightfield mesh for one tile entry.
## Split from _build_tile so outer-ring visuals can be deferred a few
## tiles per frame instead of hitching entry and fast travel on a full
## ring of heightfield sampling; collision is never deferred (see
## _set_collision / GUARANTEE_TILES).
func _build_visual_for(entry: Dictionary, tx: int, tz: int, origin_x: float, origin_z: float) -> void:
	var segments := maxi(4, int(round(TILE_SIZE / _quality_step)))
	var step := TILE_SIZE / float(segments)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for iz in range(segments + 1):
		for ix in range(segments + 1):
			var x := origin_x + float(ix) * step
			var z := origin_z + float(iz) * step
			var y := IslandTerrain.height_at(x, z)
			vertices.append(Vector3(x, y, z))
			var eps := 1.5
			var dx := IslandTerrain.height_at(x + eps, z) - IslandTerrain.height_at(x - eps, z)
			var dz := IslandTerrain.height_at(x, z + eps) - IslandTerrain.height_at(x, z - eps)
			normals.append(Vector3(-dx, 2.0 * eps, -dz).normalized())
			colors.append(IslandTerrain.color_at(x, z, y))
	for iz in range(segments):
		for ix in range(segments):
			var a := iz * (segments + 1) + ix
			var b := a + 1
			var c := a + segments + 2
			var d := a + segments + 1
			# Same winding as the collision mesh: front-facing from above.
			indices.append(a)
			indices.append(c)
			indices.append(d)
			indices.append(a)
			indices.append(b)
			indices.append(c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var visual := MeshInstance3D.new()
	visual.name = "Tile_%d_%d" % [tx, tz]
	visual.mesh = mesh
	visual.material_override = Palette.terrain_material()
	add_child(visual)
	entry["visual"] = visual

	# Grass tufts scattered deterministically per tile (identical when the
	# tile streams out and back in), kept off roads and steep faces.
	var grass_batch := MeshBatch.new()
	var grass_rng := RandomNumberGenerator.new()
	grass_rng.seed = ((tx * 73856093) ^ (tz * 19349663)) & 0x7FFFFFFF
	var tufts := 0
	for gi in range(56):
		var gx := origin_x + grass_rng.randf_range(0.5, TILE_SIZE - 0.5)
		var gz := origin_z + grass_rng.randf_range(0.5, TILE_SIZE - 0.5)
		var gy := IslandTerrain.height_at(gx, gz)
		if gy < 1.6 or gy > 80.0:
			continue
		var road_info := IslandLayout.nearest_road(Vector2(gx, gz))
		if float(road_info["distance"]) < float(road_info["width"]) * 0.5 + 0.7:
			continue
		if absf(IslandTerrain.height_at(gx + 0.8, gz) - gy) > 0.45:
			continue
		var shade_v := grass_rng.randf_range(0.85, 1.15)
		var gcol := Color(0.31 * shade_v, 0.48 * shade_v, 0.23 * shade_v)
		var gh := grass_rng.randf_range(0.35, 0.62)
		var base := Vector3(gx, gy + gh * 0.5 - 0.03, gz)
		var grot := grass_rng.randf_range(0.0, PI)
		grass_batch.add_box(base, Vector3(0.5, gh, 0.05), gcol, grot)
		grass_batch.add_box(base, Vector3(0.5, gh * 0.82, 0.05), gcol.darkened(0.12), grot + PI * 0.5)
		tufts += 1
	if tufts > 0:
		visual.add_child(Palette.make_batch_node(grass_batch, "Grass"))


func _build_tile(tx: int, tz: int, origin_x: float, origin_z: float) -> Dictionary:
	var body := StaticBody3D.new()
	body.name = "TileCollision_%d_%d" % [tx, tz]
	body.collision_layer = 0
	var shape := CollisionShape3D.new()
	shape.name = "TileShape"
	body.add_child(shape)
	add_child(body)
	return {
		"visual": null,
		"body": body,
		"origin": Vector2(origin_x, origin_z),
		"collision_mesh": null,
	}


func _destroy_tile(key: Vector2i) -> void:
	var entry: Dictionary = _tiles[key]
	_tiles.erase(key)
	_pending_visual.erase(key)
	if is_instance_valid(entry["visual"]):
		(entry["visual"] as MeshInstance3D).queue_free()
	if is_instance_valid(entry["body"]):
		(entry["body"] as StaticBody3D).queue_free()


func ground_height_at(x: float, z: float) -> float:
	return IslandTerrain.height_at(x, z)
