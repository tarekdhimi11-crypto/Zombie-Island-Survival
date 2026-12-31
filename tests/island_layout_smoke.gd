extends Node
## Validates the 3200 x 2400 m island layout (10 zones, roads, bridge, scenes).
## Run with: godot --headless --path . res://tests/island_layout_smoke.tscn

const ZONE_SCENES := {
	&"zone_01_residential": "res://scenes/world/zones/zone_01_residential.tscn",
	&"zone_02_forest": "res://scenes/world/zones/zone_02_forest.tscn",
	&"zone_03_town": "res://scenes/world/zones/zone_03_town.tscn",
	&"zone_04_medical": "res://scenes/world/zones/zone_04_medical.tscn",
	&"zone_05_bridge": "res://scenes/world/zones/zone_05_bridge.tscn",
	&"zone_06_coastal_village": "res://scenes/world/zones/zone_06_coastal_village.tscn",
	&"zone_07_harbor": "res://scenes/world/zones/zone_07_harbor.tscn",
	&"zone_08_mountain": "res://scenes/world/zones/zone_08_mountain.tscn",
	&"zone_09_beach": "res://scenes/world/zones/zone_09_beach.tscn",
	&"zone_10_danger": "res://scenes/world/zones/zone_10_danger.tscn",
}


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _check(
		IslandLayout.ISLAND_SIZE == Vector2(3200.0, 2400.0),
		"Island size should be 3200 x 2400 m."
	):
		get_tree().quit(1)
		return
	if not _check(
		IslandLayout.ZONE_RECTS.size() == 10,
		"There should be exactly 10 island regions."
	):
		get_tree().quit(1)
		return

	var zone_ids: Array = IslandLayout.ZONE_RECTS.keys()
	for zone_id in zone_ids:
		var rect: Rect2 = IslandLayout.ZONE_RECTS[zone_id]
		if not _check(
			rect.position.x >= -1600.0 and rect.end.x <= 1600.0
			and rect.position.y >= -1200.0 and rect.end.y <= 1200.0,
			"Zone %s should stay inside the island bounds." % String(zone_id)
		):
			get_tree().quit(1)
			return
		if not _check(
			IslandLayout.ZONE_ELEVATIONS.has(zone_id) and IslandLayout.ZONE_NAMES.has(zone_id),
			"Zone %s should define elevation range and display name." % String(zone_id)
		):
			get_tree().quit(1)
			return
		var elevation: Vector2 = IslandLayout.ZONE_ELEVATIONS[zone_id]
		if not _check(
			elevation.x >= 0.0 and elevation.y <= IslandLayout.MAX_ELEVATION
			and elevation.x <= elevation.y,
			"Zone %s elevation should be within 0-180 m." % String(zone_id)
		):
			get_tree().quit(1)
			return
		if not _check(ZONE_SCENES.has(zone_id), "Zone %s should have a scene." % String(zone_id)):
			get_tree().quit(1)
			return

	for i in range(zone_ids.size()):
		for j in range(i + 1, zone_ids.size()):
			var a: Rect2 = IslandLayout.ZONE_RECTS[zone_ids[i]]
			var b: Rect2 = IslandLayout.ZONE_RECTS[zone_ids[j]]
			if not _check(not a.intersects(b), "Zones %s and %s should not overlap." % [String(zone_ids[i]), String(zone_ids[j])]):
				get_tree().quit(1)
				return

	for road in IslandLayout.ROADS:
		var points: Array = road["points"]
		if not _check(points.size() >= 2, "Road %s should have at least 2 waypoints." % String(road["id"])):
			get_tree().quit(1)
			return
		for point in points:
			if not _check(IslandLayout.is_inside_island(point), "Road waypoint %s should stay inside the island." % str(point)):
				get_tree().quit(1)
				return
		if not _check(float(road["width"]) >= 3.0, "Road width should be at least 3 m."):
			get_tree().quit(1)
			return

	if not _check(
		IslandLayout.BRIDGE_DECK_ELEVATION > IslandLayout.GORGE_FLOOR_ELEVATION,
		"The bridge deck should be above the gorge floor."
	):
		get_tree().quit(1)
		return
	if not _check(IslandLayout.BRIDGE_DECK_RECT.size.y == 8.0, "Bridge should be 8 m wide."):
		get_tree().quit(1)
		return
	if not _check(
		IslandLayout.zone_at(IslandLayout.HERO_HOUSE) == &"zone_01_residential",
		"The hero house should be inside the residential zone."
	):
		get_tree().quit(1)
		return
	if not _check(
		IslandLayout.zone_at(IslandLayout.MOTHER_CHILD_HOUSE) == &"zone_06_coastal_village",
		"The mother and child house should be inside the coastal village."
	):
		get_tree().quit(1)
		return

	for zone_id in ZONE_SCENES:
		var scene := load(ZONE_SCENES[zone_id]) as PackedScene
		if not _check(scene != null, "Zone scene for %s should load." % String(zone_id)):
			get_tree().quit(1)
			return
		var zone := scene.instantiate()
		get_tree().root.add_child(zone)
		if not _check(zone.get("zone_id") == zone_id, "Zone scene for %s should carry its zone_id." % String(zone_id)):
			get_tree().quit(1)
			return
		zone.queue_free()

	print("Island layout tests passed (3200x2400 m, 10 zones, %d roads)." % IslandLayout.ROADS.size())
	get_tree().quit()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
