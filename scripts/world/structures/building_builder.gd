class_name BuildingBuilder
extends RefCounted
## Procedural, story-consistent buildings (6-10 m residential, 3 m/floor)
## with enterable ground floors, hinged doors, wall collision, and weathered
## comic-book details. Everything is batched to keep draw calls low.

const FLOOR_HEIGHT := 3.0
const DOOR_WIDTH := 1.3
const DOOR_HEIGHT := 2.3


static func build(parent: Node3D, world_pos: Vector3, cfg: Dictionary) -> Dictionary:
	var width := float(cfg.get("width", 9.0))
	var depth := float(cfg.get("depth", 8.0))
	var floors := int(cfg.get("floors", 1))
	var rotation := float(cfg.get("rotation", 0.0))
	var wall_color: Color = cfg.get("wall_color", Palette.PLASTER_DIRTY)
	var roof_color: Color = cfg.get("roof_color", Palette.ROOF_SLATE)
	var enterable := bool(cfg.get("enterable", false))
	var name_prefix := String(cfg.get("name", "Building"))

	var root := Node3D.new()
	root.name = name_prefix
	root.position = world_pos
	root.rotation.y = rotation
	parent.add_child(root)

	var batch := MeshBatch.new()
	var collision := StaticBody3D.new()
	collision.name = "WallsCollision"
	root.add_child(collision)
	var total_height := FLOOR_HEIGHT * float(floors)

	# Foundation slab and floor.
	batch.add_box(Vector3(0, 0.12, 0), Vector3(width + 0.5, 0.24, depth + 0.5), Palette.PLASTER_DIRTY)
	_add_box_collision(collision, Vector3(0, 0.12, 0), Vector3(width + 0.5, 0.24, depth + 0.5))

	# Front wall (-Z) split for the doorway when enterable.
	var front_z := -depth * 0.5
	if enterable:
		var side_w := (width - DOOR_WIDTH) * 0.5
		for side in [-1.0, 1.0]:
			var cx: float = side * (DOOR_WIDTH * 0.5 + side_w * 0.5)
			batch.add_box(Vector3(cx, 0.2 + FLOOR_HEIGHT * 0.5, front_z), Vector3(side_w, FLOOR_HEIGHT, 0.28), wall_color)
			_add_box_collision(collision, Vector3(cx, 0.2 + FLOOR_HEIGHT * 0.5, front_z), Vector3(side_w, FLOOR_HEIGHT, 0.3))
		var lintel_h := FLOOR_HEIGHT - DOOR_HEIGHT
		batch.add_box(Vector3(0, 0.2 + DOOR_HEIGHT + lintel_h * 0.5, front_z), Vector3(DOOR_WIDTH, lintel_h, 0.28), wall_color)
		_add_box_collision(collision, Vector3(0, 0.2 + DOOR_HEIGHT + lintel_h * 0.5, front_z), Vector3(DOOR_WIDTH, lintel_h, 0.3))
	else:
		batch.add_box(Vector3(0, 0.2 + FLOOR_HEIGHT * 0.5, front_z), Vector3(width, FLOOR_HEIGHT, 0.28), wall_color)
		_add_box_collision(collision, Vector3(0, 0.2 + FLOOR_HEIGHT * 0.5, front_z), Vector3(width, FLOOR_HEIGHT, 0.3))

	# Back and side walls.
	batch.add_box(Vector3(0, 0.2 + FLOOR_HEIGHT * 0.5, depth * 0.5), Vector3(width, FLOOR_HEIGHT, 0.28), wall_color * 0.9)
	_add_box_collision(collision, Vector3(0, 0.2 + FLOOR_HEIGHT * 0.5, depth * 0.5), Vector3(width, FLOOR_HEIGHT, 0.3))
	for side in [-1.0, 1.0]:
		var sx: float = side * width * 0.5
		batch.add_box(Vector3(sx, 0.2 + FLOOR_HEIGHT * 0.5, 0), Vector3(0.28, FLOOR_HEIGHT, depth), wall_color * 0.94)
		_add_box_collision(collision, Vector3(sx, 0.2 + FLOOR_HEIGHT * 0.5, 0), Vector3(0.3, FLOOR_HEIGHT, depth))

	# Upper floors (decorative exterior volume with windows).
	for floor_index in range(1, floors):
		var fy := 0.2 + FLOOR_HEIGHT * float(floor_index) + FLOOR_HEIGHT * 0.5
		batch.add_box(Vector3(0, fy, front_z), Vector3(width, FLOOR_HEIGHT, 0.28), wall_color)
		batch.add_box(Vector3(0, fy, depth * 0.5), Vector3(width, FLOOR_HEIGHT, 0.28), wall_color * 0.9)
		for side in [-1.0, 1.0]:
			batch.add_box(Vector3(side * width * 0.5, fy, 0), Vector3(0.28, FLOOR_HEIGHT, depth), wall_color * 0.94)
		_add_box_collision(collision, Vector3(0, fy, front_z), Vector3(width, FLOOR_HEIGHT, 0.3))
		_add_box_collision(collision, Vector3(0, fy, depth * 0.5), Vector3(width, FLOOR_HEIGHT, 0.3))
		for side in [-1.0, 1.0]:
			_add_box_collision(collision, Vector3(side * width * 0.5, fy, 0), Vector3(0.3, FLOOR_HEIGHT, depth))
		_add_box_collision(collision, Vector3(0, 0.2 + FLOOR_HEIGHT * float(floor_index), 0), Vector3(width, 0.24, depth))
		_add_window_row(batch, width, fy + 0.3, front_z - 0.16, 3)
		_add_window_row(batch, width, fy + 0.3, depth * 0.5 + 0.16, 3)
	# Ground floor windows.
	_add_window_row(batch, width, 1.85, front_z - 0.16, 2, DOOR_WIDTH + 0.6)

	# Weathering and services: soot patches, drainpipe, AC unit, door canopy,
	# and a rooftop water tank on taller blocks.
	batch.add_box(Vector3(width * 0.28, total_height * 0.45, front_z - 0.15), Vector3(1.4, 2.0, 0.06), wall_color.darkened(0.45))
	batch.add_box(Vector3(-width * 0.3, 1.2, front_z - 0.15), Vector3(1.1, 1.4, 0.06), wall_color.darkened(0.35))
	batch.add_box(Vector3(width * 0.31, total_height * 0.7, depth * 0.5 + 0.15), Vector3(1.2, 1.6, 0.06), wall_color.darkened(0.4))
	batch.add_cylinder(Vector3(width * 0.5 - 0.2, total_height * 0.5, front_z - 0.24), 0.07, 0.07, total_height, Palette.METAL_RUST, 6)
	batch.add_box(Vector3(-width * 0.32, FLOOR_HEIGHT * 0.5 + 1.1, front_z - 0.32), Vector3(0.9, 0.6, 0.35), Palette.METAL)
	if enterable:
		batch.add_box(Vector3(0, DOOR_HEIGHT + 0.42, front_z - 0.55), Vector3(DOOR_WIDTH + 1.1, 0.09, 1.1), Palette.WOOD_DARK)
		batch.add_box(Vector3(-DOOR_WIDTH * 0.5 - 0.3, DOOR_HEIGHT + 0.2, front_z - 0.95), Vector3(0.09, 0.5, 0.09), Palette.WOOD_DARK)
		batch.add_box(Vector3(DOOR_WIDTH * 0.5 + 0.3, DOOR_HEIGHT + 0.2, front_z - 0.95), Vector3(0.09, 0.5, 0.09), Palette.WOOD_DARK)
	if floors >= 3:
		batch.add_cylinder(Vector3(width * 0.25, total_height + 1.05, 0.3), 0.85, 0.85, 1.7, Palette.METAL_RUST, 8)
		batch.add_cone(Vector3(width * 0.25, total_height + 2.25, 0.3), 1.05, 0.7, Palette.ROOF_SLATE, 8, 0.3)

	# Roof: flat parapet slab for towers, gable prism for houses.
	if bool(cfg.get("flat_roof", false)):
		batch.add_box(Vector3(0, 0.2 + total_height + 0.35, 0), Vector3(width + 0.6, 0.7, depth + 0.6), roof_color)
		batch.add_box(Vector3(width * 0.22, 0.2 + total_height + 1.1, depth * 0.18), Vector3(width * 0.34, 0.8, depth * 0.3), Palette.METAL)
		batch.add_cylinder(Vector3(-width * 0.28, 0.2 + total_height + 1.6, -depth * 0.2), 0.12, 0.12, 2.4, Palette.METAL_RUST, 6)
	else:
		batch.add_gable_roof(
			Vector3(0, 0.2 + total_height, 0),
			width + 0.9, depth + 0.9, 2.1,
			roof_color, 0.0
		)
	_add_box_collision(collision, Vector3(0, 0.2 + total_height + 0.2, 0), Vector3(width, 0.4, depth))

	# Weathered porch / balcony with railing (landmark in LANDMARKS.md).
	if bool(cfg.get("porch", false)):
		var porch_depth := float(cfg.get("porch_depth", 2.6))
		var pz := front_z - porch_depth * 0.5
		batch.add_box(Vector3(0, 0.32, pz), Vector3(width * 0.85, 0.26, porch_depth), Palette.WOOD_WEATHERED)
		_add_box_collision(collision, Vector3(0, 0.32, pz), Vector3(width * 0.85, 0.26, porch_depth))
		batch.add_box(Vector3(0, 0.45, front_z - porch_depth), Vector3(width * 0.85, 0.08, 0.12), Palette.WOOD_DARK)
		_add_box_collision(collision, Vector3(0, 0.45, front_z - porch_depth), Vector3(width * 0.85, 0.3, 0.14))
		for side in [-1.0, 1.0]:
			batch.add_box(Vector3(side * width * 0.42, 0.85, pz), Vector3(0.1, 0.9, porch_depth), Palette.WOOD_DARK)
			_add_box_collision(collision, Vector3(side * width * 0.42, 0.85, pz), Vector3(0.12, 0.9, porch_depth))
		var posts := 4
		for i in range(posts):
			var px := lerpf(-width * 0.4, width * 0.4, float(i) / float(posts - 1))
			batch.add_box(Vector3(px, 1.55, front_z - porch_depth), Vector3(0.14, 2.5, 0.14), Palette.WOOD_DARK)
		batch.add_box(Vector3(0, 2.75, front_z - porch_depth), Vector3(width * 0.85, 0.14, 0.9), roof_color)
		# Step for walking onto the porch.
		batch.add_box(Vector3(0, 0.08, front_z - porch_depth - 0.55), Vector3(2.2, 0.16, 0.8), Palette.WOOD_MID)
		_add_box_collision(collision, Vector3(0, 0.08, front_z - porch_depth - 0.55), Vector3(2.2, 0.16, 0.8))

	# Optional painted storefront sign.
	var sign := String(cfg.get("sign", ""))
	if sign != "":
		batch.add_box(Vector3(0, 0.2 + FLOOR_HEIGHT - 0.45, front_z - 0.2), Vector3(minf(width * 0.7, 5.0), 0.55, 0.12), Palette.METAL_RUST)
		var label := Label3D.new()
		label.name = "Sign"
		label.text = sign
		label.font_size = 64
		label.modulate = Color(0.80, 0.74, 0.60)
		label.position = Vector3(0, 0.2 + FLOOR_HEIGHT - 0.45, front_z - 0.28)
		label.rotation.y = PI
		label.pixel_size = 0.005
		root.add_child(label)

	if bool(cfg.get("interior_light", false)):
		var lamp := OmniLight3D.new()
		lamp.name = "InteriorLight"
		lamp.position = Vector3(0, 2.35, 0.35)
		lamp.light_color = Color(1.0, 0.82, 0.58)
		lamp.light_energy = float(cfg.get("interior_light_energy", 1.15))
		lamp.omni_range = 9.0
		lamp.omni_attenuation = 1.15
		lamp.shadow_enabled = false
		root.add_child(lamp)
		var bulb := MeshInstance3D.new()
		bulb.name = "LampBulb"
		var bulb_mesh := SphereMesh.new()
		bulb_mesh.radius = 0.09
		bulb_mesh.height = 0.18
		bulb_mesh.radial_segments = 10
		bulb_mesh.rings = 6
		bulb.mesh = bulb_mesh
		bulb.position = Vector3(0, 2.42, 0.35)
		var bulb_mat := StandardMaterial3D.new()
		bulb_mat.albedo_color = Color(1.0, 0.85, 0.62)
		bulb_mat.emission_enabled = true
		bulb_mat.emission = Color(1.0, 0.75, 0.42)
		bulb_mat.emission_energy_multiplier = 2.2
		bulb.material_override = bulb_mat
		root.add_child(bulb)

	root.add_child(Palette.make_batch_node(batch, "Architecture"))

	var door: Door = null
	if enterable:
		door = Door.new()
		door.name = "Door"
		door.is_open = bool(cfg.get("door_open", false))
		door.position = Vector3(-DOOR_WIDTH * 0.5, 0.22, front_z - 0.08)
		root.add_child(door)
		# Interior furnishings to search.
		var cabinet := SearchContainer.new()
		cabinet.name = "Cabinet"
		cabinet.position = Vector3(width * 0.25, 0.24, depth * 0.18)
		cabinet.rotation.y = PI
		cabinet.loot_item = StringName(cfg.get("loot_item", "scrap"))
		cabinet.loot_amount = int(cfg.get("loot_amount", 1))
		cabinet.loot_ammo = StringName(cfg.get("loot_ammo", ""))
		cabinet.loot_ammo_amount = int(cfg.get("loot_ammo_amount", 0))
		root.add_child(cabinet)
	return {"root": root, "collision": collision, "door": door}


static func _add_box_collision(parent: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center
	parent.add_child(shape)


static func _add_window_row(
	batch: MeshBatch,
	width: float,
	y: float,
	z: float,
	count: int,
	reserved_center_width: float = 0.0
) -> void:
	var usable := width - 1.2 - reserved_center_width
	if usable <= 0.8:
		return
	var spacing := usable / float(count)
	var start := -usable * 0.5 + spacing * 0.5
	for i in range(count):
		var x := start + spacing * float(i)
		if reserved_center_width > 0.0 and absf(x) < reserved_center_width * 0.5 + 0.45:
			continue
		batch.add_box(Vector3(x, y, z), Vector3(0.95, 1.05, 0.08), Palette.GLASS_DARK)
		# Timber frame + sill so windows read as openings, not decals.
		batch.add_box(Vector3(x, y + 0.58, z), Vector3(1.12, 0.1, 0.12), Palette.WOOD_DARK)
		batch.add_box(Vector3(x, y - 0.58, z), Vector3(1.12, 0.1, 0.14), Palette.WOOD_DARK)
		batch.add_box(Vector3(x - 0.53, y, z), Vector3(0.1, 1.24, 0.12), Palette.WOOD_DARK)
		batch.add_box(Vector3(x + 0.53, y, z), Vector3(0.1, 1.24, 0.12), Palette.WOOD_DARK)
		batch.add_box(Vector3(x, y, z), Vector3(0.07, 1.05, 0.1), Palette.WOOD_DARK)
		# Diagonal board across some panes (post-collapse barricading).
		if IslandTerrain.hash2(x * 1.7 + 5.0, z * 1.3) > 0.62:
			batch.add_box(Vector3(x, y, z + (0.07 if z < 0.0 else -0.07)), Vector3(1.15, 0.18, 0.05), Palette.WOOD_MID, 0.5)
		# Crooked boarded shutter for post-collapse wear.
		if IslandTerrain.hash2(x * 0.7, z) > 0.45:
			batch.add_box(Vector3(x, y, z + (0.06 if z < 0.0 else -0.06)), Vector3(1.05, 0.16, 0.05), Palette.WOOD_MID, 0.08)
