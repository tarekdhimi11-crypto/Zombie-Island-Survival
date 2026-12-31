class_name IslandLayout
extends RefCounted
## Authoritative island layout for Zombie Island Survival.
##
## Units: 1 unit = 1 meter. X east (+), Z south (+), Y up, North = -Z.
## Island: 3200 x 2400 m centered on the origin, sea level Y = 0.
## Zone footprints are Rect2 in XZ space (Rect2.y maps to Z). No two zone
## rects overlap and every rect stays inside the island bounds.
## Read-only data consumed by terrain, road, zone, AI, and story builders.

const ISLAND_SIZE := Vector2(3200.0, 2400.0)
const SEA_LEVEL := 0.0
const MAX_ELEVATION := 180.0

# Ten contiguous regions of one connected island (spec section 3).
const ZONE_RECTS := {
	&"zone_01_residential": Rect2(-1310.0, 440.0, 420.0, 360.0),
	&"zone_02_forest": Rect2(-800.0, -150.0, 720.0, 620.0),
	&"zone_03_town": Rect2(-20.0, 130.0, 520.0, 460.0),
	&"zone_04_medical": Rect2(170.0, -495.0, 220.0, 190.0),
	&"zone_05_bridge": Rect2(650.0, 125.0, 220.0, 150.0),
	&"zone_06_coastal_village": Rect2(960.0, 210.0, 400.0, 340.0),
	&"zone_07_harbor": Rect2(980.0, -490.0, 360.0, 300.0),
	&"zone_08_mountain": Rect2(120.0, -950.0, 600.0, 380.0),
	&"zone_09_beach": Rect2(-1400.0, -870.0, 700.0, 340.0),
	&"zone_10_danger": Rect2(-200.0, 730.0, 520.0, 300.0),
}

const ZONE_NAMES := {
	&"zone_01_residential": "Residential District",
	&"zone_02_forest": "Dense Forest",
	&"zone_03_town": "Abandoned Town",
	&"zone_04_medical": "Medical Facility",
	&"zone_05_bridge": "Collapsed Bridge",
	&"zone_06_coastal_village": "Coastal Village",
	&"zone_07_harbor": "Harbor",
	&"zone_08_mountain": "Mountain Ridge",
	&"zone_09_beach": "Northwest Beach",
	&"zone_10_danger": "Quarantine Highway",
}

# Elevation range (min, max) in meters for each zone's terrain.
const ZONE_ELEVATIONS := {
	&"zone_01_residential": Vector2(10.0, 26.0),
	&"zone_02_forest": Vector2(20.0, 95.0),
	&"zone_03_town": Vector2(15.0, 38.0),
	&"zone_04_medical": Vector2(72.0, 115.0),
	&"zone_05_bridge": Vector2(5.0, 40.0),
	&"zone_06_coastal_village": Vector2(5.0, 25.0),
	&"zone_07_harbor": Vector2(2.0, 12.0),
	&"zone_08_mountain": Vector2(110.0, 180.0),
	&"zone_09_beach": Vector2(0.0, 8.0),
	&"zone_10_danger": Vector2(8.0, 28.0),
}

# Road centerlines as XZ polylines (main 6 m, secondary 3-4 m).
const ROAD_MAIN := [
	Vector2(-890.0, 620.0), Vector2(-700.0, 560.0), Vector2(-480.0, 470.0),
	Vector2(-250.0, 400.0), Vector2(-20.0, 360.0), Vector2(140.0, 345.0),
	Vector2(240.0, 360.0),
]
const ROAD_FOREST_TRAIL := [
	Vector2(-1050.0, 440.0), Vector2(-850.0, 300.0), Vector2(-620.0, 200.0),
	Vector2(-400.0, 100.0), Vector2(-180.0, -20.0), Vector2(60.0, -140.0),
	Vector2(200.0, -240.0), Vector2(280.0, -305.0),
]
const ROAD_MEDICAL := [
	Vector2(240.0, 130.0), Vector2(250.0, 20.0), Vector2(200.0, -80.0),
	Vector2(300.0, -180.0), Vector2(280.0, -260.0), Vector2(280.0, -305.0),
]
const ROAD_BRIDGE_WEST := [
	Vector2(240.0, 360.0), Vector2(400.0, 290.0), Vector2(550.0, 220.0),
	Vector2(650.0, 200.0), Vector2(710.0, 200.0),
]
const ROAD_BRIDGE_EAST := [
	Vector2(810.0, 200.0), Vector2(870.0, 200.0), Vector2(960.0, 240.0),
	Vector2(1160.0, 380.0),
]
const ROAD_VILLAGE_HARBOR := [
	Vector2(1160.0, 380.0), Vector2(1260.0, 260.0), Vector2(1280.0, 100.0),
	Vector2(1240.0, -60.0), Vector2(1180.0, -190.0), Vector2(1160.0, -340.0),
]
const ROAD_RIDGE := [
	Vector2(390.0, -400.0), Vector2(520.0, -520.0), Vector2(640.0, -640.0),
	Vector2(780.0, -600.0), Vector2(980.0, -480.0), Vector2(1100.0, -400.0),
	Vector2(1160.0, -340.0),
]
const ROAD_DANGER := [
	Vector2(-20.0, 360.0), Vector2(30.0, 560.0), Vector2(80.0, 760.0),
	Vector2(200.0, 890.0),
]
const ROAD_BEACH := [
	Vector2(-1000.0, 620.0), Vector2(-1080.0, 400.0), Vector2(-1120.0, 150.0),
	Vector2(-1100.0, -150.0), Vector2(-1080.0, -450.0), Vector2(-1050.0, -700.0),
]

# Local connectors and landmark access.
const ROAD_RESIDENTIAL_MAIN := [
	Vector2(-1200.0, 720.0), Vector2(-1050.0, 690.0), Vector2(-890.0, 620.0),
]
const ROAD_RESIDENTIAL_LINK := [
	Vector2(-1100.0, 440.0), Vector2(-1140.0, 520.0), Vector2(-1200.0, 720.0),
]
const ROAD_TOWN_MAIN := [Vector2(240.0, 360.0), Vector2(240.0, 130.0)]
const ROAD_TOWN_EAST := [Vector2(240.0, 360.0), Vector2(370.0, 320.0), Vector2(500.0, 280.0)]
const ROAD_MEDICAL_ACCESS := [Vector2(280.0, -305.0), Vector2(280.0, -400.0)]
const ROAD_VILLAGE_SOUTH := [Vector2(1160.0, 380.0), Vector2(1220.0, 400.0)]
const ROAD_HARBOR_FINAL := [
	Vector2(1160.0, -340.0), Vector2(1300.0, -320.0), Vector2(1380.0, -340.0),
]

# All roads with their design widths in meters (spec section 3).
const ROADS := [
	{"id": &"main", "points": ROAD_MAIN, "width": 6.0, "dirt": false},
	{"id": &"forest_trail", "points": ROAD_FOREST_TRAIL, "width": 3.5, "dirt": true},
	{"id": &"medical", "points": ROAD_MEDICAL, "width": 5.0, "dirt": false},
	{"id": &"bridge_west", "points": ROAD_BRIDGE_WEST, "width": 6.0, "dirt": false},
	{"id": &"bridge_east", "points": ROAD_BRIDGE_EAST, "width": 6.0, "dirt": false},
	{"id": &"village_harbor", "points": ROAD_VILLAGE_HARBOR, "width": 4.5, "dirt": false},
	{"id": &"ridge", "points": ROAD_RIDGE, "width": 4.0, "dirt": true},
	{"id": &"danger", "points": ROAD_DANGER, "width": 4.0, "dirt": false},
	{"id": &"beach", "points": ROAD_BEACH, "width": 3.5, "dirt": true},
	{"id": &"residential_main", "points": ROAD_RESIDENTIAL_MAIN, "width": 6.0, "dirt": false},
	{"id": &"residential_link", "points": ROAD_RESIDENTIAL_LINK, "width": 4.0, "dirt": false},
	{"id": &"town_main", "points": ROAD_TOWN_MAIN, "width": 8.0, "dirt": false},
	{"id": &"town_east", "points": ROAD_TOWN_EAST, "width": 4.0, "dirt": false},
	{"id": &"medical_access", "points": ROAD_MEDICAL_ACCESS, "width": 5.0, "dirt": false},
	{"id": &"village_south", "points": ROAD_VILLAGE_SOUTH, "width": 3.0, "dirt": false},
	{"id": &"harbor_final", "points": ROAD_HARBOR_FINAL, "width": 5.0, "dirt": false},
]

# Bridge deck footprint (XZ) and heights; the deck crosses the gorge at Z=200.
const BRIDGE_DECK_RECT := Rect2(710.0, 196.0, 100.0, 8.0)
const BRIDGE_DECK_ELEVATION := 38.0
const GORGE_FLOOR_ELEVATION := 5.0
const GORGE_CENTER_X := 760.0
const GORGE_HALF_WIDTH := 46.0

# Key story locations (all derived from the approved STORY.md and LANDMARKS.md).
const HERO_HOUSE := Vector2(-1200.0, 720.0)
const BALCONY_POS := Vector2(-1200.0, 714.0)
const BRIDGE_CENTER := Vector2(760.0, 200.0)
const MOTHER_CHILD_HOUSE := Vector2(1220.0, 400.0)
const SUV_RESCUE_POS := Vector2(680.0, -120.0)
const HARBOR_BOAT := Vector2(1380.0, -340.0)


static func zone_center(zone_id: StringName) -> Vector2:
	if not ZONE_RECTS.has(zone_id):
		return Vector2.ZERO
	var rect: Rect2 = ZONE_RECTS[zone_id]
	return rect.get_center()


static func zone_at(xz: Vector2) -> StringName:
	for zone_id in ZONE_RECTS:
		var rect: Rect2 = ZONE_RECTS[zone_id]
		if rect.has_point(xz):
			return zone_id
	return &""


static func is_inside_island(xz: Vector2) -> bool:
	var half := ISLAND_SIZE * 0.5
	return absf(xz.x) <= half.x and absf(xz.y) <= half.y


static func all_zone_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(ZONE_RECTS.keys())
	return ids


static var _road_segments: Array = []


static func _get_road_segments() -> Array:
	if _road_segments.is_empty():
		for road in ROADS:
			var points: Array = road["points"]
			var width := float(road["width"])
			for i in range(points.size() - 1):
				_road_segments.append([points[i], points[i + 1], width])
	return _road_segments


## Distance from a point to the nearest road centerline and its width.
static func nearest_road(xz: Vector2) -> Dictionary:
	var best_dist := INF
	var best_width := 6.0
	for segment_data in _get_road_segments():
		var a: Vector2 = segment_data[0]
		var b: Vector2 = segment_data[1]
		var delta := b - a
		var len_sq := delta.length_squared()
		var t := 0.0
		if len_sq > 0.0001:
			t = clampf((xz - a).dot(delta) / len_sq, 0.0, 1.0)
		var nearest := a + delta * t
		var dx := xz.x - nearest.x
		var dy := xz.y - nearest.y
		var d := sqrt(dx * dx + dy * dy)
		if d < best_dist:
			best_dist = d
			best_width = float(segment_data[2])
	return {"distance": best_dist, "width": best_width}
