class_name IslandLayout
extends RefCounted
## Single source of truth for the island layout (see docs/ISLAND_DESIGN.md).
##
## Units: 1 unit = 1 meter. X east (+), Z south (+), Y up. North is -Z.
## The island is 2400 x 1800 m centered on the origin; sea level is Y = 0.
## Zone footprints are Rect2 in XZ space (Rect2.y maps to Z). No two zone
## rects overlap and every rect stays inside the island bounds.
## This data is read-only; terrain, road, and zone builders consume it.

const ISLAND_SIZE := Vector2(2400.0, 1800.0)
const SEA_LEVEL := 0.0
const MAX_ELEVATION := 180.0

const ZONE_RECTS := {
	&"zone_01_residential": Rect2(-1045.0, 330.0, 350.0, 300.0),
	&"zone_02_forest": Rect2(-685.0, -155.0, 650.0, 550.0),
	&"zone_03_town": Rect2(-35.0, 80.0, 450.0, 400.0),
	&"zone_04_medical": Rect2(130.0, -400.0, 180.0, 160.0),
	&"zone_05_bridge": Rect2(530.0, 90.0, 180.0, 120.0),
	&"zone_06_coastal_village": Rect2(785.0, 150.0, 350.0, 300.0),
	&"zone_07_harbor": Rect2(800.0, -405.0, 300.0, 250.0),
}

# Elevation range (min, max) in meters for each zone's terrain.
const ZONE_ELEVATIONS := {
	&"zone_01_residential": Vector2(10.0, 25.0),
	&"zone_02_forest": Vector2(20.0, 90.0),
	&"zone_03_town": Vector2(15.0, 35.0),
	&"zone_04_medical": Vector2(70.0, 110.0),
	&"zone_05_bridge": Vector2(5.0, 40.0),
	&"zone_06_coastal_village": Vector2(5.0, 25.0),
	&"zone_07_harbor": Vector2(2.0, 12.0),
}

# Road centerlines as XZ polylines (see docs/ISLAND_DESIGN.md section 4).
const ROAD_MAIN := [
	Vector2(-695.0, 480.0), Vector2(-600.0, 470.0), Vector2(-480.0, 430.0),
	Vector2(-350.0, 400.0), Vector2(-200.0, 380.0), Vector2(-100.0, 360.0),
	Vector2(-35.0, 340.0), Vector2(60.0, 330.0), Vector2(150.0, 320.0),
	Vector2(190.0, 300.0),
]
const ROAD_FOREST_TRAIL := [
	Vector2(-800.0, 330.0), Vector2(-700.0, 250.0), Vector2(-580.0, 180.0),
	Vector2(-450.0, 120.0), Vector2(-300.0, 60.0), Vector2(-150.0, 0.0),
	Vector2(0.0, -60.0), Vector2(130.0, -180.0), Vector2(180.0, -240.0),
]
const ROAD_MEDICAL := [
	Vector2(190.0, 80.0), Vector2(200.0, -20.0), Vector2(160.0, -90.0),
	Vector2(240.0, -150.0), Vector2(200.0, -200.0), Vector2(220.0, -240.0),
]
const ROAD_BRIDGE_WEST := [
	Vector2(415.0, 200.0), Vector2(480.0, 190.0), Vector2(530.0, 180.0),
	Vector2(575.0, 180.0),
]
const ROAD_BRIDGE_EAST := [
	Vector2(665.0, 180.0), Vector2(710.0, 180.0), Vector2(760.0, 200.0),
	Vector2(785.0, 220.0),
]
const ROAD_COASTAL := [
	Vector2(1000.0, 150.0), Vector2(1050.0, 60.0), Vector2(1030.0, -40.0),
	Vector2(1060.0, -120.0), Vector2(1000.0, -155.0), Vector2(980.0, -220.0),
	Vector2(950.0, -280.0),
]
const ROAD_RIDGE := [
	Vector2(310.0, -320.0), Vector2(420.0, -360.0), Vector2(540.0, -330.0),
	Vector2(660.0, -380.0), Vector2(780.0, -340.0), Vector2(800.0, -300.0),
]

# Local connectors complete the network between the regional roads above and
# the landmarks inside each zone. Widths are design values, not collision data:
# residential main 6 m, residential link 4 m, town main 8 m, town east 4 m,
# medical access/east 5 m, village main 4 m, village south 3 m, harbor final 5 m.
const ROAD_RESIDENTIAL_MAIN := [
	Vector2(-900.0, 520.0), Vector2(-840.0, 505.0),
	Vector2(-770.0, 490.0), Vector2(-695.0, 480.0),
]
const ROAD_RESIDENTIAL_LINK := [
	Vector2(-800.0, 330.0), Vector2(-825.0, 390.0),
	Vector2(-855.0, 450.0), Vector2(-900.0, 520.0),
]
const ROAD_TOWN_MAIN := [
	Vector2(190.0, 300.0), Vector2(190.0, 220.0), Vector2(190.0, 80.0),
]
const ROAD_TOWN_EAST := [
	Vector2(190.0, 300.0), Vector2(270.0, 265.0),
	Vector2(350.0, 230.0), Vector2(415.0, 200.0),
]
const ROAD_MEDICAL_ACCESS := [
	Vector2(180.0, -240.0), Vector2(220.0, -240.0),
	Vector2(220.0, -260.0), Vector2(220.0, -320.0),
]
const ROAD_MEDICAL_EAST := [
	Vector2(220.0, -320.0), Vector2(310.0, -320.0),
]
const ROAD_VILLAGE_MAIN := [
	Vector2(785.0, 220.0), Vector2(850.0, 235.0),
	Vector2(920.0, 250.0), Vector2(1000.0, 150.0),
]
const ROAD_VILLAGE_SOUTH := [
	Vector2(920.0, 250.0), Vector2(950.0, 280.0), Vector2(980.0, 320.0),
]
const ROAD_HARBOR_FINAL := [
	Vector2(800.0, -300.0), Vector2(850.0, -290.0), Vector2(950.0, -280.0),
	Vector2(1000.0, -280.0), Vector2(1050.0, -280.0),
]

# Bridge deck footprint (XZ) and heights. The deck crosses the gorge at Z=180.
const BRIDGE_DECK_RECT := Rect2(575.0, 176.0, 90.0, 8.0)
const BRIDGE_DECK_ELEVATION := 38.0
const GORGE_FLOOR_ELEVATION := 5.0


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
