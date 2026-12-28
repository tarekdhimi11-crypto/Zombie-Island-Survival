extends SceneTree
## Validates the island layout data (docs/ISLAND_DESIGN.md) and that every
## zone scene loads with the zone_id matching its IslandLayout key.
## Run with: godot --headless --path . --script res://tests/island_layout_smoke.gd

const ZONE_SCENES := {
	&"zone_01_residential": "res://scenes/world/zones/zone_01_residential.tscn",
	&"zone_02_forest": "res://scenes/world/zones/zone_02_forest.tscn",
	&"zone_03_town": "res://scenes/world/zones/zone_03_town.tscn",
	&"zone_04_medical": "res://scenes/world/zones/zone_04_medical.tscn",
	&"zone_05_bridge": "res://scenes/world/zones/zone_05_bridge.tscn",
	&"zone_06_coastal_village": "res://scenes/world/zones/zone_06_coastal_village.tscn",
	&"zone_07_harbor": "res://scenes/world/zones/zone_07_harbor.tscn",
}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not _check(
		IslandLayout.ISLAND_SIZE == Vector2(2400.0, 1800.0),
		"Island size should be 2400 x 1800 m."
	):
		quit(1)
		return
	if not _check(
		IslandLayout.ZONE_RECTS.size() == 7,
		"There should be exactly 7 zones."
	):
		quit(1)
		return

	var zone_ids: Array = IslandLayout.ZONE_RECTS.keys()
	for zone_id in zone_ids:
		var rect: Rect2 = IslandLayout.ZONE_RECTS[zone_id]
		if not _check(
			rect.position.x >= -1200.0 and rect.end.x <= 1200.0
			and rect.position.y >= -900.0 and rect.end.y <= 900.0,
			"Zone %s should stay inside the island bounds." % String(zone_id)
		):
			quit(1)
			return
		if not _check(
			IslandLayout.ZONE_ELEVATIONS.has(zone_id),
			"Zone %s should define an elevation range." % String(zone_id)
		):
			quit(1)
			return
		var elevation: Vector2 = IslandLayout.ZONE_ELEVATIONS[zone_id]
		if not _check(
			elevation.x >= 0.0 and elevation.y <= IslandLayout.MAX_ELEVATION
			and elevation.x <= elevation.y,
			"Zone %s elevation should be within 0-180 m." % String(zone_id)
		):
			quit(1)
			return
		if not _check(
			ZONE_SCENES.has(zone_id),
			"Zone %s should have a scene." % String(zone_id)
		):
			quit(1)
			return

	for i in range(zone_ids.size()):
		for j in range(i + 1, zone_ids.size()):
			var a: Rect2 = IslandLayout.ZONE_RECTS[zone_ids[i]]
			var b: Rect2 = IslandLayout.ZONE_RECTS[zone_ids[j]]
			if not _check(
				not a.intersects(b),
				"Zones %s and %s should not overlap." % [String(zone_ids[i]), String(zone_ids[j])]
			):
				quit(1)
				return

	var roads := [
		IslandLayout.ROAD_MAIN, IslandLayout.ROAD_FOREST_TRAIL,
		IslandLayout.ROAD_MEDICAL, IslandLayout.ROAD_BRIDGE_WEST,
		IslandLayout.ROAD_BRIDGE_EAST, IslandLayout.ROAD_COASTAL,
		IslandLayout.ROAD_RIDGE, IslandLayout.ROAD_RESIDENTIAL_MAIN,
		IslandLayout.ROAD_RESIDENTIAL_LINK, IslandLayout.ROAD_TOWN_MAIN,
		IslandLayout.ROAD_TOWN_EAST, IslandLayout.ROAD_MEDICAL_ACCESS,
		IslandLayout.ROAD_MEDICAL_EAST, IslandLayout.ROAD_VILLAGE_MAIN,
		IslandLayout.ROAD_VILLAGE_SOUTH,
		IslandLayout.ROAD_HARBOR_FINAL,
	]
	for road in roads:
		var road_points: Array = road
		if not _check(
			road_points.size() >= 2,
			"Every road should have at least 2 waypoints."
		):
			quit(1)
			return
		for point in road_points:
			if not _check(
				IslandLayout.is_inside_island(point),
				"Road waypoint %s should stay inside the island." % String(point)
			):
				quit(1)
				return

	if not _check(
		IslandLayout.BRIDGE_DECK_ELEVATION > IslandLayout.GORGE_FLOOR_ELEVATION,
		"The bridge deck should be above the gorge floor."
	):
		quit(1)
		return
	if not _check(
		IslandLayout.zone_at(Vector2(-900.0, 520.0)) == &"zone_01_residential",
		"The hero house start point should be inside the residential zone."
	):
		quit(1)
		return

	for zone_id in ZONE_SCENES:
		var scene := load(ZONE_SCENES[zone_id]) as PackedScene
		if not _check(scene != null, "Zone scene for %s should load." % String(zone_id)):
			quit(1)
			return
		var zone := scene.instantiate()
		root.add_child(zone)
		if not _check(
			zone.get("zone_id") == zone_id,
			"Zone scene for %s should carry its zone_id." % String(zone_id)
		):
			quit(1)
			return
		zone.queue_free()

	print("Island layout tests passed.")
	quit()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		return false
	return true
