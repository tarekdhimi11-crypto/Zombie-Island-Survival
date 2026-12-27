extends Node3D
## Graybox island layout built from lightweight primitives for early traversal tests.

const GRASS := Color(0.20, 0.32, 0.19)
const DARK_GRASS := Color(0.15, 0.25, 0.17)
const SAND := Color(0.56, 0.48, 0.33)
const ROAD := Color(0.25, 0.26, 0.24)
const CONCRETE := Color(0.39, 0.39, 0.36)
const WOOD := Color(0.30, 0.21, 0.14)
const LEAF := Color(0.13, 0.23, 0.15)
const ROCK := Color(0.32, 0.32, 0.30)
const WATER := Color(0.12, 0.25, 0.29)

var _story_gates: Dictionary = {}


func _ready() -> void:
	_build_island_ground()
	_build_roads_and_stream()
	_build_city()
	_build_bridge()
	_build_forest()
	_build_village()
	_build_mountain_pass()
	_build_coast()
	_build_story_gates()


func unlock_story_gate(gate_id: StringName) -> bool:
	if not _story_gates.has(gate_id):
		return false

	var gate: StaticBody3D = _story_gates[gate_id]
	var gate_mesh := gate.get_node("Mesh") as MeshInstance3D
	var gate_collision := gate.get_node("Collision") as CollisionShape3D
	gate_mesh.visible = false
	gate_collision.set_deferred("disabled", true)
	return true


func _build_island_ground() -> void:
	_add_box(self, "CityGround", Vector3(0, -0.5, 21), Vector3(52, 1, 34), GRASS, true)
	_add_box(self, "BridgeSouthGround", Vector3(0, -0.5, 1.75), Vector3(60, 1, 12.5), GRASS, true)
	_add_box(self, "BridgeNorthGround", Vector3(0, -0.5, -14.75), Vector3(60, 1, 10.5), GRASS, true)
	_add_box(self, "ForestGround", Vector3(-22, -0.5, -32.25), Vector3(40, 1, 45.5), DARK_GRASS, true)
	_add_box(self, "VillageGround", Vector3(22, -0.5, -32.25), Vector3(40, 1, 45.5), GRASS, true)
	_add_box(self, "MountainGround", Vector3(0, -0.5, -62), Vector3(48, 1, 40), DARK_GRASS, true)
	_add_box(self, "CoastGround", Vector3(0, -0.5, -83), Vector3(38, 1, 18), GRASS, true)
	_add_box(self, "CoastalBeach", Vector3(0, 0.015, -88), Vector3(33, 0.05, 10), SAND)
	_add_box(self, "Sea", Vector3(0, -1.35, -30), Vector3(150, 0.1, 150), WATER)


func _build_roads_and_stream() -> void:
	_add_box(self, "CityStreetNorth", Vector3(0, 0.065, 12), Vector3(7, 0.12, 23), ROAD)
	_add_box(self, "CityStreetCross", Vector3(-10, 0.07, 18), Vector3(24, 0.12, 5), ROAD)
	_add_box(self, "CityStreetEast", Vector3(15, 0.07, 22), Vector3(5, 0.12, 15), ROAD)
	_add_box(self, "NorthBridgeApproach", Vector3(0, 0.065, -16.5), Vector3(5, 0.12, 11), ROAD)
	_add_box(self, "Stream", Vector3(0, -0.02, -7), Vector3(76, 0.08, 5), WATER)
	_add_box(self, "StreamBed", Vector3(0, -0.9, -7), Vector3(76, 0.2, 5), ROCK, true)
	_add_box(self, "ForestTrailSouth", Vector3(-10, 0.07, -22), Vector3(23, 0.12, 4), SAND)
	_add_box(self, "ForestTrailNorth", Vector3(-21, 0.07, -43), Vector3(4, 0.12, 40), SAND)
	_add_box(self, "VillageTrailSouth", Vector3(10, 0.07, -22), Vector3(23, 0.12, 4), SAND)
	_add_box(self, "VillageTrailNorth", Vector3(21, 0.07, -43), Vector3(4, 0.12, 40), SAND)
	_add_box(self, "MountainTrail", Vector3(0, 0.07, -62), Vector3(5, 0.12, 26), SAND)
	_add_box(self, "CoastTrail", Vector3(0, 0.07, -79), Vector3(5, 0.12, 13), SAND)


func _build_city() -> void:
	# The house and porch mark the starting area without adding a new story scene.
	_add_box(self, "HeroHouse", Vector3(-7, 1.55, 24), Vector3(9, 3, 8), CONCRETE, true)
	_add_box(self, "HouseRoof", Vector3(-7, 3.25, 24), Vector3(10, 0.45, 9), WOOD)
	_add_box(self, "HousePorch", Vector3(-7, 0.35, 29), Vector3(7, 0.25, 3), WOOD, true)
	_add_box(self, "HouseBalcony", Vector3(-7, 2.5, 28.2), Vector3(5, 0.18, 1.5), WOOD)
	_add_box(self, "HouseBalconyRail", Vector3(-7, 3.0, 28.8), Vector3(5, 0.8, 0.12), WOOD)

	_add_building("CityBlockWest", Vector3(-20, 1.8, 10), Vector3(8, 3.5, 9))
	_add_building("CityBlockEast", Vector3(20, 1.8, 7), Vector3(8, 3.5, 9))
	_add_building("CityBlockNorthWest", Vector3(-18, 1.4, -1), Vector3(7, 2.8, 8))
	_add_building("CityBlockNorthEast", Vector3(18, 1.4, -1), Vector3(7, 2.8, 8))

	_add_box(self, "AbandonedGasStation", Vector3(14, 1.6, 20), Vector3(9, 3.2, 8), CONCRETE, true)
	_add_box(self, "GasStationCanopy", Vector3(14, 3.45, 14), Vector3(12, 0.35, 5), SAND)
	for pump_index in range(2):
		var pump_x := 11.5 + float(pump_index) * 5.0
		_add_box(self, "FuelPump%d" % pump_index, Vector3(pump_x, 0.8, 14), Vector3(0.8, 1.5, 0.8), ROCK, true)


func _build_bridge() -> void:
	# A small gap marks the bridge landmark while leaving its span jumpable.
	for plank_index in range(8):
		if plank_index == 4:
			continue
		var plank_z := -12.0 + float(plank_index) * 1.55
		_add_box(
			self,
			"BridgePlank%d" % plank_index,
			Vector3(0, 0.42, plank_z),
			Vector3(4.8, 0.28, 1.35),
			WOOD,
			true
		)

	for side in [-1.0, 1.0]:
		_add_box(self, "BridgeBeam%d" % int(side), Vector3(side * 2.0, 0.2, -6.5), Vector3(0.3, 0.35, 13), WOOD)
		for post_index in range(4):
			var post_z := -11.0 + float(post_index) * 3.0
			_add_box(self, "BridgePost%d_%d" % [int(side), post_index], Vector3(side * 2.1, 1.05, post_z), Vector3(0.22, 1.4, 0.22), WOOD, true)

	_add_box(self, "StreamBankWest", Vector3(-30, 0.2, -7), Vector3(12, 0.4, 7), SAND)
	_add_box(self, "StreamBankEast", Vector3(30, 0.2, -7), Vector3(12, 0.4, 7), SAND)


func _build_forest() -> void:
	for tree_index in range(24):
		var x := -38.0 + float((tree_index * 7) % 29)
		var z := -15.0 - float((tree_index * 11) % 38)
		if absf(x + 21.0) < 5.0 or absf(z + 43.0) < 4.0:
			continue
		_add_tree("ForestTree%d" % tree_index, Vector3(x, 0, z), 1.0 + float(tree_index % 3) * 0.18)

	_add_box(self, "ForestClearing", Vector3(-22, 0.04, -31), Vector3(11, 0.05, 10), SAND)


func _build_village() -> void:
	_add_building("VillageHouseWest", Vector3(11, 1.35, -29), Vector3(7, 2.6, 7))
	_add_building("VillageHouseNorth", Vector3(30, 1.4, -39), Vector3(8, 2.8, 7))
	_add_building("VillageHouseEast", Vector3(31, 1.3, -20), Vector3(7, 2.5, 8))
	_add_building("VillageStore", Vector3(12, 1.5, -45), Vector3(9, 3, 8))
	_add_box(self, "VillageSquare", Vector3(22, 0.06, -32), Vector3(12, 0.12, 9), CONCRETE)


func _build_mountain_pass() -> void:
	for rock_index in range(8):
		var z := -72.0 + float(rock_index) * 2.8
		var height := 3.5 + float(rock_index % 3)
		_add_box(self, "PassRockWest%d" % rock_index, Vector3(-10.5, height * 0.5, z), Vector3(4.5, height, 4), ROCK, true)
		_add_box(self, "PassRockEast%d" % rock_index, Vector3(10.5, height * 0.5, z), Vector3(4.5, height, 4), ROCK, true)

	for tree_index in range(7):
		var x := -17.0 + float(tree_index % 4) * 11.0
		var z := -53.0 - floori(float(tree_index) / 4.0) * 7.0
		_add_tree("MountainTree%d" % tree_index, Vector3(x, 0, z), 0.85)


func _build_coast() -> void:
	for rock_index in range(10):
		var x := -16.0 + float(rock_index) * 3.5
		var z := -83.0 - float(rock_index % 3) * 2.3
		_add_box(self, "CoastRock%d" % rock_index, Vector3(x, 0.55, z), Vector3(1.8, 1.1, 1.7), ROCK, true)

	# Placeholder geometry marks the boat location; it is not a finished asset.
	_add_box(self, "BoatHull", Vector3(0, 0.25, -91), Vector3(3.2, 0.5, 6.5), WOOD)
	_add_box(self, "BoatSeat", Vector3(0, 0.75, -91), Vector3(2, 0.35, 0.6), CONCRETE)


func _build_story_gates() -> void:
	_add_story_gate(&"forest_route", Vector3(-21, 1.0, -38), Vector3(5.2, 2, 0.45))
	_add_story_gate(&"village_route", Vector3(21, 1.0, -38), Vector3(5.2, 2, 0.45))


func _add_story_gate(gate_id: StringName, position: Vector3, size: Vector3) -> void:
	var gate := StaticBody3D.new()
	gate.name = "%s_gate" % String(gate_id)
	gate.position = position
	gate.add_to_group("story_gates")
	add_child(gate)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _material(ROCK)
	gate.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	gate.add_child(collision)
	_story_gates[gate_id] = gate


func _add_building(node_name: String, position: Vector3, size: Vector3) -> void:
	_add_box(self, node_name, position, size, CONCRETE, true)
	_add_box(
		self,
		"%s_Roof" % node_name,
		position + Vector3(0, size.y * 0.55, 0),
		Vector3(size.x + 0.5, 0.35, size.z + 0.5),
		WOOD
	)


func _add_tree(node_name: String, position: Vector3, scale_factor: float) -> void:
	_add_box(
		self,
		"%s_Trunk" % node_name,
		position + Vector3(0, 1.2 * scale_factor, 0),
		Vector3(0.65 * scale_factor, 2.4 * scale_factor, 0.65 * scale_factor),
		WOOD,
		true
	)

	var crown := MeshInstance3D.new()
	crown.name = "%s_Crown" % node_name
	crown.position = position + Vector3(0, 3.0 * scale_factor, 0)
	crown.scale = Vector3.ONE * (1.8 * scale_factor)
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.0
	crown_mesh.height = 2.0
	crown.mesh = crown_mesh
	crown.material_override = _material(LEAF)
	add_child(crown)


func _add_box(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	size: Vector3,
	color: Color,
	solid: bool = false
) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := _material(color)

	if solid:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = position
		parent.add_child(body)

		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "Mesh"
		mesh_instance.mesh = mesh
		mesh_instance.material_override = material
		body.add_child(mesh_instance)

		var collision := CollisionShape3D.new()
		collision.name = "Collision"
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		return body

	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material
