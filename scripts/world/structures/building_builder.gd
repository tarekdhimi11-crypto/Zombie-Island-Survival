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
		_add_window_row(batch, width, fy + 0.3, front_z - 0.16, 3)
		_add_window_row(batch, width, fy + 0.3, depth * 0.5 + 0.16, 3)
	# Ground floor windows.
	_add_window_row(batch, width, 1.85, front_z - 0.16, 2, DOOR_WIDTH + 0.6)

	# Gable roof and charred trim.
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
		batch.add_box(Vector3(0, 0.45, front_z - porch_depth), Vector3(width * 0.85, 0.08, 0.12), Palette.WOOD_DARK)
		for side in [-1.0, 1.0]:
			batch.add_box(Vector3(side * width * 0.42, 0.85, pz), Vector3(0.1, 0.9, porch_depth), Palette.WOOD_DARK)
		var posts := 4
		for i in range(posts):
			var px := lerpf(-width * 0.4, width * 0.4, float(i) / float(posts - 1))
			batch.add_box(Vector3(px, 1.55, front_z - porch_depth), Vector3(0.14, 2.5, 0.14), Palette.WOOD_DARK)
		batch.add_box(Vector3(0, 2.75, front_z - porch_depth), Vector3(width * 0.85, 0.14, 0.9), roof_color)
		# Step for walking onto the porch.
		batch.add_box(Vector3(0, 0.08, front_z - porch_depth - 0.55), Vector3(2.2, 0.16, 0.8), Palette.WOOD_MID)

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

	root.add_child(Palette.make_batch_node(batch, "Architecture"))

	var door: Door = null
	if enterable:
		door = Door.new()
		door.name = "Door"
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
		# Crooked boarded shutter for post-collapse wear.
		if IslandTerrain.hash2(x * 0.7, z) > 0.45:
			batch.add_box(Vector3(x, y, z + (0.06 if z < 0.0 else -0.06)), Vector3(1.05, 0.16, 0.05), Palette.WOOD_MID, 0.08)
