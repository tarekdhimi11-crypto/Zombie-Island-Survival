extends Node3D
## Streams 200 x 200 m terrain tiles around the player.
## Only nearby tiles get trimesh collision; distant tiles are visual only.

const TILE_SIZE := 200.0
const GRID_X := 16  # 3200 / 200
const GRID_Z := 12  # 2400 / 200
const COLLISION_MARGIN := 80.0

@export var player_path: NodePath

var _player: Node3D = null
var _tiles: Dictionary = {}  # Vector2i(tile_x, tile_z) -> Dictionary{visual, body, collision_step}
var _quality_step: float = 12.0
var _collision_radius: float = 360.0
var _last_player_tile := Vector2i(999, 999)
var _check_timer := 0.0


func _ready() -> void:
	add_to_group("terrain_streamer")
	_player = get_node_or_null(player_path) as Node3D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	PerformanceManager.quality_changed.connect(_on_quality_changed)
	_on_quality_changed(PerformanceManager.quality)
	_update_tiles(true)


func _on_quality_changed(_quality: int) -> void:
	_quality_step = float(PerformanceManager.get_setting("terrain_step"))
	_collision_radius = float(PerformanceManager.get_setting("terrain_radius"))
	# Rebuild tiles at the new mesh resolution.
	for key in _tiles.keys():
		var entry: Dictionary = _tiles[key]
		if is_instance_valid(entry["visual"]):
			entry["visual"].queue_free()
		if is_instance_valid(entry["body"]):
			entry["body"].queue_free()
	_tiles.clear()
	_last_player_tile = Vector2i(999, 999)
	if is_node_ready():
		_update_tiles(true)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	_check_timer += delta
	if _check_timer < 0.25:
		return
	_check_timer = 0.0
	_update_tiles(false)


func _update_tiles(force: bool) -> void:
	var px := _player.global_position.x if _player != null and is_instance_valid(_player) else 0.0
	var pz := _player.global_position.z if _player != null and is_instance_valid(_player) else 0.0
	var center_tile := Vector2i(
		clampi(int(floor((px + IslandLayout.ISLAND_SIZE.x * 0.5) / TILE_SIZE)), 0, GRID_X - 1),
		clampi(int(floor((pz + IslandLayout.ISLAND_SIZE.y * 0.5) / TILE_SIZE)), 0, GRID_Z - 1)
	)
	if not force and center_tile == _last_player_tile:
		return
	_last_player_tile = center_tile
	var tile_radius := int(ceil((_collision_radius + COLLISION_MARGIN) / TILE_SIZE)) + 1
	for tx in range(GRID_X):
		for tz in range(GRID_Z):
			var key := Vector2i(tx, tz)
			var origin_x := -IslandLayout.ISLAND_SIZE.x * 0.5 + float(tx) * TILE_SIZE
			var origin_z := -IslandLayout.ISLAND_SIZE.y * 0.5 + float(tz) * TILE_SIZE
			var center_x := origin_x + TILE_SIZE * 0.5
			var center_z := origin_z + TILE_SIZE * 0.5
			var distance := Vector2(px - center_x, pz - center_z).length()
			var should_exist := absi(tx - center_tile.x) <= tile_radius and absi(tz - center_tile.y) <= tile_radius
			if should_exist and not _tiles.has(key):
				_tiles[key] = _build_tile(tx, tz, origin_x, origin_z)
			elif not should_exist and _tiles.has(key):
				_destroy_tile(key)
			elif _tiles.has(key):
				var entry: Dictionary = _tiles[key]
				var needs_collision := distance <= _collision_radius + TILE_SIZE * 0.7
				var body: StaticBody3D = entry["body"]
				var shape := body.get_node_or_null("TileShape") as CollisionShape3D
				if needs_collision:
					if shape != null and shape.shape == null:
						shape.shape = (entry["visual"] as MeshInstance3D).mesh.create_trimesh_shape()
					body.collision_layer = 1
				elif body.collision_layer != 0:
					body.collision_layer = 0


func _build_tile(tx: int, tz: int, origin_x: float, origin_z: float) -> Dictionary:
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
			indices.append(a)
			indices.append(d)
			indices.append(c)
			indices.append(a)
			indices.append(c)
			indices.append(b)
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
	visual.material_override = Palette.vertex_material()
	add_child(visual)

	var body := StaticBody3D.new()
	body.name = "TileCollision_%d_%d" % [tx, tz]
	var tile_center := Vector2(origin_x + TILE_SIZE * 0.5, origin_z + TILE_SIZE * 0.5)
	var player_xz := Vector2(_player.global_position.x, _player.global_position.z) if _player != null else tile_center
	body.collision_layer = 1 if player_xz.distance_to(tile_center) <= _collision_radius + TILE_SIZE * 0.7 else 0
	var shape := CollisionShape3D.new()
	shape.name = "TileShape"
	if body.collision_layer != 0:
		shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	return {"visual": visual, "body": body}


func _destroy_tile(key: Vector2i) -> void:
	var entry: Dictionary = _tiles[key]
	_tiles.erase(key)
	if is_instance_valid(entry["visual"]):
		(entry["visual"] as MeshInstance3D).queue_free()
	if is_instance_valid(entry["body"]):
		(entry["body"] as StaticBody3D).queue_free()


func ground_height_at(x: float, z: float) -> float:
	return IslandTerrain.height_at(x, z)
