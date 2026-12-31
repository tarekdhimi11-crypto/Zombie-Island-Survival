extends Node3D
## 8 m wide, 100 m bridge over the gorge at Z=200, Y=38.
## The center span collapses during the approved separation event (STORY.md).

signal collapsed

var is_collapsed: bool = false
var _center_span: Node3D = null
var _center_body: StaticBody3D = null


func _ready() -> void:
	add_to_group("bridge_structure")
	_build_bridge()


func _build_bridge() -> void:
	var rect := IslandLayout.BRIDGE_DECK_RECT
	var x0 := rect.position.x
	var z_center := rect.position.y + rect.size.y * 0.5
	var y := IslandLayout.BRIDGE_DECK_ELEVATION
	var width := rect.size.y
	var total := rect.size.x
	var batch := MeshBatch.new()

	# Approach ramps aligning with terrain embankments.
	for side in [-1.0, 1.0]:
		var edge_x := x0 if side < 0.0 else x0 + total
		var ramp := MeshBatch.new()
		for step in range(6):
			var t := float(step) / 6.0
			var rx: float = edge_x + side * (t * 24.0)
			var ground := IslandTerrain.height_at(rx, z_center)
			var ry := lerpf(y, ground, t)
			ramp.add_box(Vector3(rx, ry - 0.35, z_center), Vector3(4.2, 0.7, width), Palette.ASPHALT)
		add_child(Palette.make_batch_node(ramp, "Ramp_%s" % ("West" if side < 0.0 else "East")))

	# West / east fixed spans and their collision.
	for side in [-1.0, 1.0]:
		var span_len := 34.0
		var span_x := x0 + span_len * 0.5 if side < 0.0 else x0 + total - span_len * 0.5
		_make_span("Span_%s" % ("West" if side < 0.0 else "East"), span_x, y, z_center, span_len, width, batch)

	# Collapsible center span (32 m) kept as an independent node.
	var center_len := 32.0
	var center_x := x0 + total * 0.5
	var center_batch := MeshBatch.new()
	_add_deck_geometry(center_batch, center_x, y, z_center, center_len, width)
	_center_span = Palette.make_batch_node(center_batch, "CenterSpan")
	add_child(_center_span)
	_center_body = StaticBody3D.new()
	_center_body.name = "CenterSpanCollision"
	var center_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(center_len, 0.8, width)
	center_shape.shape = box
	_center_body.add_child(center_shape)
	_center_body.position = Vector3(center_x, y - 0.4, z_center)
	add_child(_center_body)

	# Support pillars down to the gorge floor at both deck edges.
	var pillar_height := y - IslandLayout.GORGE_FLOOR_ELEVATION
	for px in [x0 + 4.0, x0 + total - 4.0]:
		for pz in [z_center - 2.6, z_center + 2.6]:
			batch.add_box(
				Vector3(px, IslandLayout.GORGE_FLOOR_ELEVATION + pillar_height * 0.5, pz),
				Vector3(1.4, pillar_height, 1.4),
				Palette.PLASTER_DIRTY
			)
	# Steel trusses under the deck.
	for tx in [x0 + 16.0, x0 + total - 16.0]:
		batch.add_box(Vector3(tx, y - 1.4, z_center - 3.4), Vector3(30.0, 0.3, 0.3), Palette.METAL_RUST)
		batch.add_box(Vector3(tx, y - 1.4, z_center + 3.4), Vector3(30.0, 0.3, 0.3), Palette.METAL_RUST)
	add_child(Palette.make_batch_node(batch, "BridgeStructure"))


func _make_span(
	name: String,
	center_x: float,
	y: float,
	z_center: float,
	length: float,
	width: float,
	_batch: MeshBatch
) -> void:
	var span_batch := MeshBatch.new()
	_add_deck_geometry(span_batch, center_x, y, z_center, length, width)
	add_child(Palette.make_batch_node(span_batch, name))
	var body := StaticBody3D.new()
	body.name = name + "Collision"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length, 0.8, width)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(center_x, y - 0.4, z_center)
	add_child(body)


func _add_deck_geometry(batch: MeshBatch, center_x: float, y: float, z_center: float, length: float, width: float) -> void:
	batch.add_box(Vector3(center_x, y - 0.35, z_center), Vector3(length, 0.7, width), Palette.ASPHALT)
	for side in [-1.0, 1.0]:
		var rz: float = z_center + side * (width * 0.5 - 0.18)
		batch.add_box(Vector3(center_x, y + 0.45, rz), Vector3(length, 0.22, 0.32), Palette.PLASTER_DIRTY)
		var posts := int(length / 5.0)
		for i in range(posts):
			var px := center_x - length * 0.5 + (float(i) + 0.5) * (length / float(posts))
			batch.add_box(Vector3(px, y + 0.2, rz), Vector3(0.24, 0.9, 0.24), Palette.METAL_RUST)


## Triggered by StoryDirector at the separation beat.
func trigger_collapse() -> void:
	if is_collapsed:
		return
	is_collapsed = true
	if is_instance_valid(_center_span):
		_center_span.visible = false
	if is_instance_valid(_center_body):
		_center_body.collision_layer = 0
	# Scattered broken concrete on the gorge floor below.
	var debris := MeshBatch.new()
	var x0 := IslandLayout.BRIDGE_DECK_RECT.position.x
	var floor_y := IslandLayout.GORGE_FLOOR_ELEVATION
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	for i in range(14):
		var px := x0 + rng.randf_range(30.0, 70.0)
		var pz := 200.0 + rng.randf_range(-10.0, 10.0)
		debris.add_box(
			Vector3(px, floor_y + 0.4, pz),
			Vector3(rng.randf_range(0.8, 2.6), rng.randf_range(0.5, 1.4), rng.randf_range(0.8, 2.0)),
			Palette.PLASTER_DIRTY,
			rng.randf_range(0.0, TAU)
		)
	add_child(Palette.make_batch_node(debris, "BridgeDebris"))
	AudioManager.play_sfx(&"bridge_collapse")
	collapsed.emit()
