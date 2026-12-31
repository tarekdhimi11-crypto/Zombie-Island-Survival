class_name ZoneBuilder
extends RefCounted
## Deterministic content generator for all ten island zones.
## Uses world coordinates from IslandLayout and converts them into the zone
## root's local space (ZoneManager positions each zone root at its center).

static func populate(zone_root: Node3D, zone_id: StringName) -> void:
	var center := IslandLayout.zone_center(zone_id)
	var offset := -center
	var rect: Rect2 = IslandLayout.ZONE_RECTS[zone_id]
	var batch := MeshBatch.new()
	var detail := MeshBatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(zone_id.hash()) & 0x7FFFFFFF

	var pos := func(wx: float, wz: float, y_off: float = 0.0) -> Vector3:
		return Vector3(
			wx + offset.x,
			IslandTerrain.height_at(wx, wz) + y_off,
			wz + offset.y
		)

	match zone_id:
		&"zone_01_residential":
			_build_residential(zone_root, pos, batch, detail, rng)
		&"zone_02_forest":
			_build_forest(zone_root, pos, batch, detail, rng, rect)
		&"zone_03_town":
			_build_town(zone_root, pos, batch, detail, rng)
		&"zone_04_medical":
			_build_medical(zone_root, pos, batch, detail, rng)
		&"zone_05_bridge":
			_build_bridge_area(zone_root, pos, batch, detail, rng)
		&"zone_06_coastal_village":
			_build_village(zone_root, pos, batch, detail, rng)
		&"zone_07_harbor":
			_build_harbor(zone_root, pos, batch, detail, rng)
		&"zone_08_mountain":
			_build_mountain(zone_root, pos, batch, detail, rng, rect)
		&"zone_09_beach":
			_build_beach(zone_root, pos, batch, detail, rng, rect)
		&"zone_10_danger":
			_build_danger_zone(zone_root, pos, batch, detail, rng, rect)

	if batch.vertex_count() > 0:
		zone_root.add_child(Palette.make_batch_node(batch, "ZoneGeometry"))
	if detail.vertex_count() > 0:
		var detail_node := Palette.make_batch_node(detail, "ZoneDetail")
		detail_node.add_to_group("scalable_foliage")
		detail_node.set_meta("detail_only", true)
		zone_root.add_child(detail_node)
	_apply_detail_visibility(zone_root)


static func _apply_detail_visibility(zone_root: Node3D) -> void:
	var show_detail := int(PerformanceManager.get_setting("foliage_density") * 10.0) >= 7
	for child in zone_root.get_children():
		if child.get_meta("detail_only", false):
			child.visible = show_detail


## Residential: hero house with balcony, neighbouring homes, streets and decay.
static func _build_residential(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator
) -> void:
	var hero := BuildingBuilder.build(
		root, pos.call(IslandLayout.HERO_HOUSE.x, IslandLayout.HERO_HOUSE.y),
		{
			"name": "HeroHouse", "width": 10.0, "depth": 8.0, "floors": 2,
			"wall_color": Palette.PLASTER_DIRTY, "roof_color": Palette.ROOF_SLATE,
			"enterable": true, "door_open": true, "porch": true, "porch_depth": 2.6, "interior_light": true,
			"loot_item": "medkit", "loot_amount": 1,
		}
	)
	# Bed inside the hero's room (opening beat).
	var bed_batch := MeshBatch.new()
	bed_batch.add_box(Vector3(-2.4, 0.45, 1.2), Vector3(1.3, 0.35, 2.1), Palette.WOOD_DARK)
	bed_batch.add_box(Vector3(-2.4, 0.72, 1.2), Vector3(1.2, 0.18, 1.95), Color(0.30, 0.29, 0.25))
	bed_batch.add_box(Vector3(-2.4, 0.80, 0.35), Vector3(1.1, 0.16, 0.35), Palette.PLASTER)
	(hero["root"] as Node3D).add_child(Palette.make_batch_node(bed_batch, "Bed"))
	# The hero's pistol on the floor by the bed: gunplay (and its sound)
	# must be available from the first minutes, not only at the late gift.
	_add_pickup(root, pos.call(-1201.6, 721.4), &"pistol", 1)

	var balcony_trigger := StoryTrigger.new()
	balcony_trigger.trigger_id = &"reach_balcony"
	balcony_trigger.radius = 2.2
	balcony_trigger.position = pos.call(IslandLayout.BALCONY_POS.x, IslandLayout.BALCONY_POS.y - 0.5)
	root.add_child(balcony_trigger)

	var neighbours := [
		[-1280.0, 570.0, 0.2], [-1130.0, 520.0, -0.3], [-980.0, 560.0, 0.1],
		[-1050.0, 740.0, 0.4], [-950.0, 700.0, -0.2], [-1240.0, 460.0, 0.0],
		[-1160.0, 780.0, 0.15],
	]
	for i in range(neighbours.size()):
		var n: Array = neighbours[i]
		BuildingBuilder.build(
			root, pos.call(float(n[0]), float(n[1])),
			{
				"name": "House%02d" % i, "rotation": float(n[2]), "width": rng.randf_range(7.0, 10.0),
				"depth": rng.randf_range(6.5, 9.0), "floors": 1 if i % 3 != 0 else 2,
				"wall_color": Palette.PLASTER.lerp(Palette.BRICK, rng.randf()),
				"enterable": i == 1 or i == 3, "porch": i % 2 == 0,
				"loot_item": "food" if i == 1 else "scrap",
				"loot_ammo": "ammo_pistol" if i == 3 else "",
				"loot_ammo_amount": 8 if i == 3 else 0,
			}
		)
	# Dense semi-collapsed city blocks: the hero wakes inside a ruined
	# neighbourhood, not an isolated house.
	var city_blocks := [
		[-1285.0, 470.0, 0.05, 2, false], [-1215.0, 505.0, PI, 2, true],
		[-1075.0, 500.0, -0.06, 3, false], [-1010.0, 470.0, 0.08, 2, true],
		[-935.0, 515.0, PI, 3, false], [-1280.0, 650.0, 0.1, 3, true],
		[-1135.0, 642.0, PI, 2, false], [-1015.0, 655.0, -0.05, 3, true],
		[-935.0, 738.0, 0.07, 2, false], [-1285.0, 762.0, PI, 2, true],
		[-1215.0, 788.0, 0.04, 1, false], [-1080.0, 788.0, -0.05, 2, true],
		[-1000.0, 782.0, PI, 3, false],
	]
	for j in range(city_blocks.size()):
		var c: Array = city_blocks[j]
		BuildingBuilder.build(
			root, pos.call(float(c[0]), float(c[1])),
			{
				"name": "CityHouse%02d" % j, "rotation": float(c[2]),
				"width": rng.randf_range(8.0, 11.0), "depth": rng.randf_range(7.0, 9.5),
				"floors": int(c[3]),
				"wall_color": Palette.PLASTER_DIRTY.lerp(Palette.BRICK, rng.randf_range(0.0, 0.65)),
				"roof_color": Palette.ROOF_SLATE if j % 2 == 0 else Palette.ROOF_RUST,
				"enterable": bool(c[4]), "porch": j % 3 == 0,
				"loot_item": "food" if j % 4 == 0 else "scrap", "loot_amount": 2,
			}
		)
	for rubble_pos in [Vector2(-1150.0, 600.0), Vector2(-1020.0, 600.0), Vector2(-1240.0, 690.0), Vector2(-1090.0, 762.0)]:
		PropFactory.add_debris(batch, pos.call(rubble_pos.x, rubble_pos.y), rng.randf())
	_add_pickup(root, pos.call(-990.0, 630.0), &"scrap", 2)
	_add_pickup(root, pos.call(-1090.0, 660.0), &"ammo_pistol", 10)

	# Paved streets through the hero neighbourhood (stepped slabs that
	# follow the slope, worn centre line) so the blocks read as a city
	# grid instead of houses scattered on grass.
	for street in [[-1100.0, 430.0, -1100.0, 830.0], [-1330.0, 625.0, -880.0, 625.0], [-1100.0, 830.0, -900.0, 830.0]]:
		var sa := Vector2(float(street[0]), float(street[1]))
		var sb := Vector2(float(street[2]), float(street[3]))
		var s_delta := sb - sa
		var s_len := s_delta.length()
		var s_steps := maxi(2, int(ceil(s_len / 16.0)))
		for si in range(s_steps):
			var sp: Vector2 = sa + s_delta * (float(si) / float(s_steps))
			var spos: Vector3 = pos.call(sp.x, sp.y)
			var along: float = s_len / float(s_steps)
			if absf(s_delta.x) > absf(s_delta.y):
				batch.add_box(spos + Vector3(0, 0.10, 0), Vector3(along + 0.6, 0.20, 7.0), Palette.ASPHALT, 0.0)
				batch.add_box(spos + Vector3(0, 0.22, 0), Vector3(along * 0.55, 0.06, 0.30), Color(0.62, 0.57, 0.42), 0.0)
			else:
				batch.add_box(spos + Vector3(0, 0.10, 0), Vector3(7.0, 0.20, along + 0.6), Palette.ASPHALT, 0.0)
				batch.add_box(spos + Vector3(0, 0.22, 0), Vector3(0.30, 0.06, along * 0.55), Color(0.62, 0.57, 0.42), 0.0)
	for i in range(5):
		var wx := -1270.0 + i * 85.0
		var wz := 635.0 + sin(float(i) * 1.7) * 40.0
		PropFactory.add_abandoned_car(batch, pos.call(wx, wz), rng.randf_range(-0.4, 0.4), rng.randf())
		PropFactory.add_streetlight(batch, pos.call(wx + 12.0, wz - 5.0), rng.randf_range(-0.12, 0.12))
	for i in range(18):
		var wx := rng.randf_range(-1280.0, -920.0)
		var wz := rng.randf_range(460.0, 780.0)
		if IslandLayout.nearest_road(Vector2(wx, wz))["distance"] < 5.0:
			continue
		PropFactory.add_pine(batch, pos.call(wx, wz), rng.randf_range(8.0, 14.0), rng.randf())
		PropFactory.add_debris(detail, pos.call(wx + 2.0, wz + 1.0), rng.randf())

	for i in range(10):
		var wx := rng.randf_range(-1280.0, -920.0)
		var wz := rng.randf_range(460.0, 780.0)
		if IslandLayout.nearest_road(Vector2(wx, wz))["distance"] < 6.0:
			continue
		PropFactory.add_broadleaf(batch, pos.call(wx, wz), rng.randf_range(8.0, 13.0), rng.randf())

## Dense forest: natural non-grid tree clusters, rocks and a winding trail.
static func _build_forest(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator,
	rect: Rect2
) -> void:
	var trees := 230
	for i in range(trees):
		var wx := rng.randf_range(rect.position.x + 8.0, rect.end.x - 8.0)
		var wz := rng.randf_range(rect.position.y + 8.0, rect.end.y - 8.0)
		var road := IslandLayout.nearest_road(Vector2(wx, wz))
		if float(road["distance"]) < float(road["width"]) * 0.5 + 3.5:
			continue
		var h := rng.randf_range(8.0, 18.0)
		var target: MeshBatch = batch
		if rng.randf() > 0.55:
			PropFactory.add_pine(target, pos.call(wx, wz), h, rng.randf())
		else:
			PropFactory.add_broadleaf(target, pos.call(wx, wz), h, rng.randf())
	for i in range(110):
		var wx := rng.randf_range(rect.position.x + 8.0, rect.end.x - 8.0)
		var wz := rng.randf_range(rect.position.y + 8.0, rect.end.y - 8.0)
		if float(IslandLayout.nearest_road(Vector2(wx, wz))["distance"]) < float(IslandLayout.nearest_road(Vector2(wx, wz))["width"]) * 0.5 + 2.0:
			continue
		PropFactory.add_bush(batch, pos.call(wx, wz), rng.randf_range(0.8, 1.9), rng.randf())
	for i in range(10):
		var wx := rng.randf_range(rect.position.x + 12.0, rect.end.x - 12.0)
		var wz := rng.randf_range(rect.position.y + 12.0, rect.end.y - 12.0)
		PropFactory.add_dead_tree(batch, pos.call(wx, wz), rng.randf_range(6.0, 10.0), rng.randf())
	for i in range(40):
		var wx := rng.randf_range(rect.position.x + 10.0, rect.end.x - 10.0)
		var wz := rng.randf_range(rect.position.y + 10.0, rect.end.y - 10.0)
		PropFactory.add_debris(detail, pos.call(wx, wz), rng.randf())
	for i in range(36):
		var wx := rng.randf_range(rect.position.x + 10.0, rect.end.x - 10.0)
		var wz := rng.randf_range(rect.position.y + 10.0, rect.end.y - 10.0)
		PropFactory.add_rock(batch, pos.call(wx, wz), rng.randf_range(0.7, 2.6), rng.randf())
	PropFactory.add_abandoned_car(batch, pos.call(-400.0, 100.0), 0.6, 0.85)
	PropFactory.add_barrier(batch, pos.call(-620.0, 200.0), 0.2)
	_add_pickup(root, pos.call(-400.0, 103.0), &"food", 1)
	_add_pickup(root, pos.call(-180.0, -16.0), &"ammo_pistol", 12)


## Abandoned town: shops, interiors, gas station, cars, street furniture.
static func _build_town(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator
) -> void:
	var shops := [
		[80.0, 240.0, "MARKET"], [160.0, 250.0, "PHARMACY"], [320.0, 240.0, "CLOTHING"],
		[400.0, 260.0, "DINER"], [80.0, 420.0, "HARDWARE"], [170.0, 450.0, "BANK"],
		[330.0, 430.0, "HOTEL"], [410.0, 470.0, "BAKERY"],
		[120.0, 170.0, ""], [300.0, 160.0, ""], [40.0, 340.0, ""], [380.0, 360.0, ""],
	]
	for i in range(shops.size()):
		var s: Array = shops[i]
		var enterable := i in [1, 2, 4, 6, 8]
		BuildingBuilder.build(
			root, pos.call(float(s[0]), float(s[1])),
			{
				"name": "Shop%02d" % i,
				"width": rng.randf_range(8.0, 12.0),
				"depth": rng.randf_range(7.0, 10.0),
				"floors": 1 if i % 3 != 0 else 2,
				"wall_color": Palette.PLASTER_DIRTY.lerp(Palette.BRICK, rng.randf_range(0.0, 0.6)),
				"roof_color": Palette.ROOF_SLATE if i % 2 == 0 else Palette.ROOF_RUST,
				"enterable": enterable,
				"sign": String(s[2]),
				"loot_item": "medkit" if i == 1 else ("food" if i % 2 == 0 else "scrap"),
				"loot_amount": 1 if i == 1 else 2,
				"loot_ammo": "ammo_pistol" if i in [0, 2, 6] else "",
				"loot_ammo_amount": 12 if i in [0, 2, 6] else 0,
			}
		)
	# Downtown towers: the town core rises 9-15 storeys above the shops.
	var towers := [
		[240.0, 318.0, 15.0, 14.0, 15], [118.0, 332.0, 13.0, 12.0, 11],
		[368.0, 322.0, 16.0, 13.0, 13], [238.0, 196.0, 14.0, 12.0, 9],
		[368.0, 452.0, 13.0, 12.0, 10],
	]
	for ti in range(towers.size()):
		var tw: Array = towers[ti]
		BuildingBuilder.build(
			root, pos.call(float(tw[0]), float(tw[1])),
			{
				"name": "DowntownTower%02d" % ti, "rotation": rng.randf_range(-0.06, 0.06),
				"width": float(tw[2]), "depth": float(tw[3]), "floors": int(tw[4]),
				"wall_color": Color(0.30, 0.35, 0.38).lerp(Palette.BRICK, rng.randf_range(0.0, 0.4)),
				"roof_color": Palette.ROOF_SLATE, "flat_roof": true,
				"enterable": ti == 0,
				"loot_item": "medkit" if ti == 0 else "scrap", "loot_amount": 2,
				"loot_ammo": "ammo_rifle" if ti == 2 else "", "loot_ammo_amount": 10 if ti == 2 else 0,
			}
		)
	# Abandoned gas station landmark (LANDMARKS.md).
	var gas_pos: Vector3 = pos.call(350.0, 400.0)
	batch.add_box(gas_pos + Vector3(0, 4.2, 0), Vector3(14.0, 0.6, 9.0), Palette.METAL_RUST)
	for sx in [-5.5, 5.5]:
		batch.add_cylinder(gas_pos + Vector3(sx, 2.1, 0), 0.22, 0.22, 4.2, Palette.METAL, 6)
	for px in [-2.5, 2.5]:
		batch.add_box(gas_pos + Vector3(px, 0.9, 0), Vector3(0.8, 1.8, 0.6), Palette.PLASTER)
	_add_pickup(root, pos.call(350.0, 395.0), &"scrap", 3)
	for i in range(9):
		var wx := 40.0 + float(i) * 46.0
		var wz := 330.0 + sin(float(i) * 2.1) * 70.0
		PropFactory.add_abandoned_car(batch, pos.call(wx, wz), rng.randf_range(-0.8, 0.8), rng.randf())
		PropFactory.add_streetlight(batch, pos.call(wx + 10.0, wz - 8.0), rng.randf_range(-0.2, 0.2))
	for i in range(10):
		PropFactory.add_barrier(batch, pos.call(rng.randf_range(30.0, 480.0), rng.randf_range(150.0, 560.0)), rng.randf_range(0.0, TAU))
		PropFactory.add_debris(detail, pos.call(rng.randf_range(30.0, 480.0), rng.randf_range(150.0, 560.0)), rng.randf())
	_add_pickup(root, pos.call(160.0, 245.0), &"ammo_pistol", 16)


## Medical facility on the northern hill: hospital, beds, quarantine signage.
static func _build_medical(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator
) -> void:
	BuildingBuilder.build(
		root, pos.call(280.0, -400.0),
		{
			"name": "MedicalFacility", "width": 26.0, "depth": 18.0, "floors": 2,
			"wall_color": Palette.MEDICAL_WHITE * 0.82,
			"roof_color": Palette.ROOF_SLATE,
			"enterable": true, "sign": "CLINIC",
			"loot_item": "medkit", "loot_amount": 2,
		}
	)
	for i in range(6):
		var bx := 200.0 + float(i % 3) * 14.0
		var bz := -290.0 + float(i / 3) * 8.0
		PropFactory.add_hospital_bed(batch, pos.call(bx, bz), rng.randf_range(-0.2, 0.2))
	PropFactory.add_sign(batch, pos.call(220.0, -320.0), 0.1, true)
	PropFactory.add_sign(batch, pos.call(330.0, -320.0), -0.2, true)
	PropFactory.add_abandoned_car(batch, pos.call(240.0, -270.0), 0.4, 0.7)
	PropFactory.add_abandoned_car(batch, pos.call(315.0, -270.0), -0.6, 0.5)
	_add_pickup(root, pos.call(280.0, -392.0), &"medkit", 1)
	_add_pickup(root, pos.call(245.0, -280.0), &"ammo_pistol", 14)
	for i in range(8):
		PropFactory.add_debris(detail, pos.call(rng.randf_range(180.0, 380.0), rng.randf_range(-480.0, -310.0)), rng.randf())


## Bridge area props; the bridge itself is a persistent world structure.
static func _build_bridge_area(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator
) -> void:
	PropFactory.add_barrier(batch, pos.call(690.0, 200.0), 0.05)
	PropFactory.add_sign(batch, pos.call(680.0, 195.0), 0.0, true)
	PropFactory.add_abandoned_car(batch, pos.call(660.0, 206.0), 0.1, 0.9)
	PropFactory.add_abandoned_car(batch, pos.call(845.0, 196.0), -0.2, 0.8)
	PropFactory.add_barrier(batch, pos.call(830.0, 200.0), 0.1)
	for i in range(12):
		var wx := rng.randf_range(660.0, 860.0)
		var wz := 200.0 + (1.0 if i % 2 == 0 else -1.0) * rng.randf_range(12.0, 45.0)
		if IslandLayout.nearest_road(Vector2(wx, wz))["distance"] < 6.0:
			continue
		PropFactory.add_rock(batch, pos.call(wx, wz), rng.randf_range(1.0, 3.0), rng.randf())
	_add_pickup(root, pos.call(660.0, 192.0), &"ammo_pistol", 12)


## Coastal village: cottages, boats and the mother & child house.
static func _build_village(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator
) -> void:
	BuildingBuilder.build(
		root, pos.call(IslandLayout.MOTHER_CHILD_HOUSE.x, IslandLayout.MOTHER_CHILD_HOUSE.y),
		{
			"name": "MotherChildHouse", "width": 8.0, "depth": 7.0, "floors": 1,
			"wall_color": Palette.PLASTER, "roof_color": Palette.ROOF_RUST,
			"enterable": true, "porch": true, "porch_depth": 1.8,
			"loot_item": "food", "loot_amount": 1,
		}
	)
	var meet_trigger := StoryTrigger.new()
	meet_trigger.trigger_id = &"meet_mother_child"
	meet_trigger.radius = 4.0
	meet_trigger.position = pos.call(1200.0, 390.0)
	root.add_child(meet_trigger)

	var cottages := [
		[1020.0, 260.0], [1090.0, 300.0], [1060.0, 420.0], [1140.0, 440.0],
		[1280.0, 280.0], [1310.0, 410.0], [1200.0, 500.0], [1010.0, 500.0],
	]
	for i in range(cottages.size()):
		var c: Array = cottages[i]
		BuildingBuilder.build(
			root, pos.call(float(c[0]), float(c[1])),
			{
				"name": "Cottage%02d" % i,
				"width": rng.randf_range(6.0, 8.0), "depth": rng.randf_range(5.5, 7.5),
				"wall_color": Palette.PLASTER_DIRTY.lerp(Palette.WOOD_WEATHERED, rng.randf_range(0.1, 0.5)),
				"roof_color": Palette.ROOF_RUST,
				"enterable": i in [0, 3, 5],
				"loot_item": "food" if i % 2 == 0 else "scrap",
			}
		)
	for i in range(4):
		PropFactory.add_boat(batch, pos.call(1340.0 + rng.randf_range(-20.0, 20.0), 280.0 + i * 55.0), rng.randf_range(-0.3, 0.3))
	PropFactory.add_abandoned_car(batch, pos.call(1160.0, 380.0), 0.5, 0.8)
	_add_pickup(root, pos.call(1230.0, 380.0), &"medkit", 1)
	_add_pickup(root, pos.call(1080.0, 360.0), &"ammo_pistol", 10)


## Harbor: warehouse, pier, containers and the escape boat.
static func _build_harbor(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator
) -> void:
	BuildingBuilder.build(
		root, pos.call(1080.0, -390.0),
		{
			"name": "HarborWarehouse", "width": 20.0, "depth": 12.0, "floors": 1,
			"wall_color": Palette.METAL_RUST, "roof_color": Palette.ROOF_SLATE,
			"enterable": true, "sign": "HARBOR",
			"loot_item": "scrap", "loot_amount": 3,
		}
	)
	for i in range(5):
		var cx := 1120.0 + float(i) * 22.0
		var cz := -440.0 + (i % 2) * 9.0
		batch.add_box(pos.call(cx, cz, 1.3), Vector3(6.0, 2.6, 2.5),
			Palette.METAL_RUST.lerp(Palette.MEDICAL_TEAL, rng.randf_range(0.0, 0.5)))
	var pier_start: Vector3 = pos.call(1380.0, -340.0)
	PropFactory.add_pier(batch, pier_start + Vector3(0, 1.0, 0), Vector2.RIGHT, 90.0, 6.0)
	# The pier deck is walkable out over the water, so it needs real collision
	# (the batch above is visual only). Deck top sits 0.1 m above pier_start.y.
	var pier_body := StaticBody3D.new()
	pier_body.name = "PierCollision"
	var pier_shape := CollisionShape3D.new()
	var pier_box := BoxShape3D.new()
	pier_box.size = Vector3(6.0, 0.3, 90.0)
	pier_shape.shape = pier_box
	pier_body.add_child(pier_shape)
	pier_body.rotation.y = atan2(-Vector2.RIGHT.x, -Vector2.RIGHT.y)
	pier_body.position = Vector3(pier_start.x + 45.0, pier_start.y + 1.0 - 0.05, pier_start.z)
	root.add_child(pier_body)
	var boat_batch := MeshBatch.new()
	PropFactory.add_boat(boat_batch, Vector3.ZERO, PI * 0.5)
	var escape_boat := Palette.make_batch_node(boat_batch, "EscapeBoat")
	escape_boat.position = Vector3(
		pier_start.x + 88.0,
		maxf(IslandLayout.SEA_LEVEL + 0.25, pier_start.y - 0.5),
		pier_start.z - 4.0
	)
	var boat_body := StaticBody3D.new()
	boat_body.name = "BoatDeckCollision"
	var boat_shape := CollisionShape3D.new()
	var boat_box := BoxShape3D.new()
	boat_box.size = Vector3(6.2, 0.3, 2.2)
	boat_shape.shape = boat_box
	boat_shape.position = Vector3(0, 0.95, 0)
	boat_body.add_child(boat_shape)
	escape_boat.add_child(boat_body)
	escape_boat.add_to_group("escape_boat")
	root.add_child(escape_boat)
	_add_pickup(root, pos.call(1180.0, -310.0), &"ammo_rifle", 20)
	var reunion := StoryTrigger.new()
	reunion.trigger_id = &"harbor_arrival"
	reunion.radius = 12.0
	reunion.position = pos.call(1160.0, -340.0)
	root.add_child(reunion)


## Mountain ridge: rocky pass, boulders and sparse alpine pines.
static func _build_mountain(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator,
	rect: Rect2
) -> void:
	for i in range(75):
		var wx := rng.randf_range(rect.position.x + 10.0, rect.end.x - 10.0)
		var wz := rng.randf_range(rect.position.y + 10.0, rect.end.y - 10.0)
		var road := IslandLayout.nearest_road(Vector2(wx, wz))
		if float(road["distance"]) < float(road["width"]) * 0.5 + 3.0:
			continue
		PropFactory.add_rock(batch, pos.call(wx, wz), rng.randf_range(1.5, 5.0), rng.randf())
	for i in range(35):
		var wx := rng.randf_range(rect.position.x + 10.0, rect.end.x - 10.0)
		var wz := rng.randf_range(rect.position.y + 10.0, rect.end.y - 10.0)
		if IslandLayout.nearest_road(Vector2(wx, wz))["distance"] < 6.0:
			continue
		PropFactory.add_pine(batch if i % 2 == 0 else detail, pos.call(wx, wz), rng.randf_range(8.0, 13.0), rng.randf())
	for i in range(16):
		var wx := rng.randf_range(rect.position.x + 12.0, rect.end.x - 12.0)
		var wz := rng.randf_range(rect.position.y + 12.0, rect.end.y - 12.0)
		PropFactory.add_dead_tree(batch, pos.call(wx, wz), rng.randf_range(5.0, 9.0), rng.randf())
		PropFactory.add_bush(batch, pos.call(wx + rng.randf_range(-3.0, 3.0), wz + rng.randf_range(-3.0, 3.0)), rng.randf_range(0.6, 1.2), rng.randf())
	PropFactory.add_abandoned_car(batch, pos.call(640.0, -640.0), 0.9, 0.9)
	_add_pickup(root, pos.call(640.0, -634.0), &"medkit", 1)


## Northwest beach: dunes, driftwood and washed-up cargo.
static func _build_beach(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator,
	rect: Rect2
) -> void:
	for i in range(42):
		var wx := rng.randf_range(rect.position.x + 10.0, rect.end.x - 10.0)
		var wz := rng.randf_range(rect.position.y + 10.0, rect.end.y - 10.0)
		if IslandTerrain.height_at(wx, wz) < 0.5:
			continue
		PropFactory.add_rock(batch, pos.call(wx, wz), rng.randf_range(0.6, 2.0), rng.randf())
	for i in range(20):
		var wx := rng.randf_range(rect.position.x + 20.0, rect.end.x - 20.0)
		var wz := rng.randf_range(rect.position.y + 20.0, rect.end.y - 20.0)
		PropFactory.add_debris(detail, pos.call(wx, wz), rng.randf())
	for i in range(9):
		var wx := rng.randf_range(rect.position.x + 20.0, rect.end.x - 20.0)
		var wz := rng.randf_range(rect.position.y + 20.0, rect.end.y - 20.0)
		if IslandTerrain.height_at(wx, wz) < 0.4:
			continue
		batch.add_box(pos.call(wx, wz, 0.18), Vector3(3.2, 0.3, 0.35), Palette.WOOD_WEATHERED, rng.randf_range(0.0, PI))
	PropFactory.add_boat(batch, pos.call(-1240.0, -740.0), 0.4)
	_add_pickup(root, pos.call(-1100.0, -700.0), &"food", 1)


## Quarantine highway: dense danger area with barricades and horde anchors.
static func _build_danger_zone(
	root: Node3D,
	pos: Callable,
	batch: MeshBatch,
	detail: MeshBatch,
	rng: RandomNumberGenerator,
	rect: Rect2
) -> void:
	for i in range(8):
		var wx := rng.randf_range(rect.position.x + 30.0, rect.end.x - 30.0)
		var wz := rng.randf_range(rect.position.y + 30.0, rect.end.y - 30.0)
		PropFactory.add_abandoned_car(batch, pos.call(wx, wz), rng.randf_range(0.0, TAU), 0.9)
		PropFactory.add_debris(detail, pos.call(wx + 3.0, wz + 2.0), rng.randf())
	for i in range(7):
		var wx := 20.0 + float(i) * 40.0
		PropFactory.add_barrier(batch, pos.call(wx, 880.0), rng.randf_range(-0.4, 0.4))
	PropFactory.add_sign(batch, pos.call(30.0, 760.0), 0.2, true)
	_add_pickup(root, pos.call(80.0, 780.0), &"ammo_pistol", 18)
	_add_pickup(root, pos.call(190.0, 900.0), &"medkit", 1)


static func _add_pickup(
	root: Node3D,
	world_pos: Vector3,
	item_id: StringName,
	amount: int
) -> void:
	var pickup := Pickup.new()
	pickup.name = "Pickup_%s" % String(item_id)
	pickup.position = world_pos
	pickup.item_id = item_id
	pickup.amount = amount
	pickup.is_ammo = item_id == &"ammo_pistol" or item_id == &"ammo_rifle"
	root.add_child(pickup)
