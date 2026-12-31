class_name IslandTerrain
extends RefCounted
## Analytic terrain height and biome color for the 3200 x 2400 m island.
## All systems query height_at(x, z) so props, roads, characters, and AI agree
## on ground level without expensive raycasts.

const SEA := Color(0.10, 0.16, 0.19)
const SAND := Color(0.46, 0.42, 0.33)
const GRASS_DARK := Color(0.17, 0.22, 0.17)
const GRASS_MOSS := Color(0.22, 0.27, 0.19)
const FOREST_FLOOR := Color(0.14, 0.18, 0.14)
const DIRT := Color(0.29, 0.25, 0.19)
const ROCK := Color(0.29, 0.30, 0.29)
const ROCK_DARK := Color(0.18, 0.19, 0.19)
const SNOW_DUST := Color(0.44, 0.45, 0.43)


static func hash2(x: float, y: float) -> float:
	var n := sin(x * 127.1 + y * 311.7) * 43758.5453123
	return n - floor(n)


static func value_noise(x: float, y: float) -> float:
	var ix := floorf(x)
	var iy := floorf(y)
	var fx := x - ix
	var fy := y - iy
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var a := hash2(ix, iy)
	var b := hash2(ix + 1.0, iy)
	var c := hash2(ix, iy + 1.0)
	var d := hash2(ix + 1.0, iy + 1.0)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)


static func fbm(x: float, y: float) -> float:
	var value := 0.0
	var amplitude := 0.5
	var frequency := 1.0
	for _i in range(4):
		value += amplitude * value_noise(x * frequency, y * frequency)
		frequency *= 2.03
		amplitude *= 0.5
	return value


static func smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _gaussian_bump(x: float, z: float, cx: float, cz: float, radius: float, height: float) -> float:
	var dx := (x - cx) / radius
	var dz := (z - cz) / radius
	return height * exp(-(dx * dx + dz * dz) * 1.6)


## Height in meters at world XZ. Deterministic and continuous.
static func height_at(x: float, z: float) -> float:
	# Elliptical coastline with a ragged, natural shoreline.
	var nx := x / 1540.0
	var nz := z / 1130.0
	var coast_noise := (fbm(x * 0.0035 + 11.0, z * 0.0035 - 7.0) - 0.5) * 0.22
	var radial := sqrt(nx * nx + nz * nz) + coast_noise
	var land_mask := 1.0 - smoothstep(0.82, 1.02, radial)
	if land_mask <= 0.001:
		return -2.5 * smoothstep(1.0, 1.18, radial)

	# Low-frequency rolling base plus zone landmarks.
	var rolling := 12.0 + 15.0 * fbm(x * 0.0018, z * 0.0018)
	var features := 0.0
	features += _gaussian_bump(x, z, -1100.0, 620.0, 320.0, 6.0)    # residential plateau
	features += _gaussian_bump(x, z, -440.0, 160.0, 420.0, 34.0)    # forest hills
	features += _gaussian_bump(x, z, 240.0, 360.0, 340.0, 10.0)     # town plateau
	features += _gaussian_bump(x, z, 280.0, -400.0, 210.0, 62.0)    # medical hill
	features += _gaussian_bump(x, z, 420.0, -760.0, 350.0, 128.0)   # northern peak
	features += _gaussian_bump(x, z, 1160.0, 380.0, 260.0, -4.0)    # coastal village
	features += _gaussian_bump(x, z, 1160.0, -340.0, 240.0, -10.0)  # harbor lowland
	features += _gaussian_bump(x, z, -1050.0, -700.0, 380.0, -12.0) # beach flats
	features += _gaussian_bump(x, z, 60.0, 880.0, 280.0, 2.0)       # danger highway

	var base := (rolling + features) * land_mask

	# Fine rolling detail, damped along roads for comfortable traversal.
	# NOTE: this term must stay representable by the 4 m-step collision mesh in
	# TerrainTiles (wavelengths >= ~30 m). Higher octaves sagged up to ~0.4 m
	# below the analytic surface between mesh vertices, letting the capsule
	# embed into the ground on landing and stick/fall through.
	var road_info := IslandLayout.nearest_road(Vector2(x, z))
	var road_dist: float = road_info["distance"]
	var road_width: float = road_info["width"]
	var road_blend := 1.0 - smoothstep(road_width * 0.5, road_width * 0.5 + 14.0, road_dist)
	var detail := (value_noise(x * 0.016 + 4.3, z * 0.016 - 2.1) - 0.5) * 5.0
	base += detail * (1.0 - 0.8 * road_blend) * land_mask

	# Gorge carved north-south near X=760, with bridge embankments at Z=200.
	var gorge_z_mask := smoothstep(-140.0, 40.0, z) * (1.0 - smoothstep(420.0, 560.0, z))
	var gorge_x := absf(x - IslandLayout.GORGE_CENTER_X)
	var gorge_profile := 1.0 - smoothstep(16.0, IslandLayout.GORGE_HALF_WIDTH + 24.0, gorge_x)
	var gorge_depth := (base - IslandLayout.GORGE_FLOOR_ELEVATION) * gorge_profile * gorge_z_mask
	base -= maxf(gorge_depth, 0.0)
	# Approach embankments raise both sides to meet the 38 m bridge deck.
	var bridge_z := exp(-pow((z - 200.0) / 34.0, 2.0))
	var approach_west := exp(-pow((x - 702.0) / 52.0, 2.0)) * bridge_z
	var approach_east := exp(-pow((x - 818.0) / 52.0, 2.0)) * bridge_z
	var embankment := maxf(approach_west, approach_east) * IslandLayout.BRIDGE_DECK_ELEVATION
	if embankment > base:
		base = lerpf(base, embankment, clampf(maxf(approach_west, approach_east), 0.0, 1.0))

	# Beach transition near sea level.
	return maxf(base, -3.0)


## Unified muted, post-apocalyptic comic palette for terrain vertex colors.
static func color_at(x: float, z: float, y: float) -> Color:
	if y < 1.2:
		return SAND
	var zone := IslandLayout.zone_at(Vector2(x, z))
	var noise := fbm(x * 0.02 + 31.0, z * 0.02 - 17.0)
	var color := GRASS_DARK.lerp(GRASS_MOSS, noise)
	match zone:
		&"zone_02_forest":
			color = FOREST_FLOOR.lerp(GRASS_DARK, noise)
		&"zone_03_town", &"zone_01_residential", &"zone_10_danger":
			color = GRASS_MOSS.lerp(DIRT, noise * 0.55)
		&"zone_09_beach", &"zone_06_coastal_village", &"zone_07_harbor":
			color = SAND.lerp(GRASS_DARK, smoothstep(2.0, 8.0, y) * 0.7)
		&"zone_08_mountain", &"zone_04_medical":
			color = ROCK.lerp(GRASS_DARK, (1.0 - smoothstep(80.0, 150.0, y)) * 0.6)
	if y > 135.0:
		color = color.lerp(SNOW_DUST, smoothstep(135.0, 170.0, y) * 0.65)
	elif y > 85.0:
		color = color.lerp(ROCK_DARK, smoothstep(85.0, 130.0, y) * 0.4)
	# Darken steep slopes (cliff faces) for readable comic-book forms.
	var slope := absf(height_at(x + 3.0, z) - y) + absf(height_at(x, z + 3.0) - y)
	color = color.lerp(ROCK_DARK, smoothstep(5.0, 20.0, slope) * 0.55)
	return color
