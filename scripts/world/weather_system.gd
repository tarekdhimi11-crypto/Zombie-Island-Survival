extends Node3D
## Lightweight weather + sky clouds for the island (mobile-friendly).
## Cycles between CLEAR / OVERCAST / FOGGY / RAIN states; game_root reads
## the smoothed factors every frame and applies them to sun, fog and ambient
## light, so sky, fog and lighting always agree. The Settings "Effects"
## master switch forces CLEAR (no rain, no extra fog).
## Group: "weather_system".

enum WeatherState { CLEAR, OVERCAST, FOGGY, RAIN }

const STATE_FACTORS := {
	WeatherState.CLEAR: {"sun": 1.0, "fog": 1.0, "ambient": 1.0, "cloud_dark": 0.0},
	WeatherState.OVERCAST: {"sun": 0.55, "fog": 1.5, "ambient": 0.8, "cloud_dark": 0.45},
	WeatherState.FOGGY: {"sun": 0.7, "fog": 3.2, "ambient": 0.9, "cloud_dark": 0.25},
	WeatherState.RAIN: {"sun": 0.45, "fog": 2.0, "ambient": 0.75, "cloud_dark": 0.6},
}
const STATE_WEIGHTS := [0.45, 0.25, 0.15, 0.15]
const CLOUD_COUNT := 18
const ISLAND_HALF := Vector2(1500.0, 1100.0)

var current_state: int = WeatherState.CLEAR
var _sun_factor := 1.0
var _fog_factor := 1.0
var _ambient_factor := 1.0
var _cloud_dark := 0.0
var _state_timer := 90.0
var _clouds: Array[MeshInstance3D] = []
var _cloud_material: StandardMaterial3D = null
var _rain: GPUParticles3D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("weather_system")
	_rng.seed = 20261231
	_build_clouds()
	_build_rain()
	_pick_next_state()


func _process(delta: float) -> void:
	# State rotation timer.
	_state_timer -= delta
	if _state_timer <= 0.0:
		_pick_next_state()
	# Smooth factor transitions.
	var targets: Dictionary = _target_factors()
	var blend := 1.0 - exp(-0.6 * delta)
	_sun_factor = lerpf(_sun_factor, float(targets["sun"]), blend)
	_fog_factor = lerpf(_fog_factor, float(targets["fog"]), blend)
	_ambient_factor = lerpf(_ambient_factor, float(targets["ambient"]), blend)
	_cloud_dark = lerpf(_cloud_dark, float(targets["cloud_dark"]), blend)
	if _cloud_material != null:
		var shade := 1.0 - _cloud_dark * 0.55
		_cloud_material.albedo_color = Color(shade, shade, shade * 1.02, 0.62)
	# Clouds drift with the wind and wrap around the island.
	for cloud in _clouds:
		var p := cloud.global_position
		p.x += delta * 5.0
		p.z += delta * 1.6
		if p.x > ISLAND_HALF.x:
			p.x = -ISLAND_HALF.x
		if p.z > ISLAND_HALF.y:
			p.z = -ISLAND_HALF.y
		cloud.global_position = p
	# Rain follows the player so it only falls where it is seen.
	if _rain != null:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player != null:
			_rain.global_position = Vector3(player.global_position.x, player.global_position.y + 24.0, player.global_position.z)
		_rain.emitting = current_state == WeatherState.RAIN and _effects_enabled()


func _effects_enabled() -> bool:
	var sm := get_node_or_null("/root/SettingsManager")
	return sm == null or bool(sm.effects_enabled)


func _target_factors() -> Dictionary:
	if not _effects_enabled():
		return STATE_FACTORS[WeatherState.CLEAR]
	return STATE_FACTORS[current_state]


func _pick_next_state() -> void:
	var roll := _rng.randf()
	var acc := 0.0
	var next_state: int = WeatherState.CLEAR
	for i in range(STATE_WEIGHTS.size()):
		acc += STATE_WEIGHTS[i]
		if roll <= acc:
			next_state = i
			break
	if next_state == current_state:
		next_state = (next_state + 1) % 4
	current_state = next_state
	_state_timer = _rng.randf_range(75.0, 150.0)


## Immediate weather override (used by tests and future story moments).
func force_weather(state: int) -> void:
	current_state = clampi(state, 0, 3)
	_state_timer = 120.0


func get_sun_factor() -> float:
	return _sun_factor


func get_fog_factor() -> float:
	return _fog_factor


func get_ambient_factor() -> float:
	return _ambient_factor


func state_name() -> String:
	return ["CLEAR", "OVERCAST", "FOGGY", "RAIN"][current_state]


func _make_cloud_texture() -> ImageTexture:
	var width := 256
	var height := 128
	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for blob in range(110):
		var cx := width * rng.randf_range(0.28, 0.72)
		var cy := height * rng.randf_range(0.34, 0.66)
		var radius := rng.randf_range(10.0, 34.0)
		var stretch := rng.randf_range(1.4, 2.4)
		var peak := rng.randf_range(0.10, 0.30)
		var x0 := maxi(0, int(cx - radius * stretch))
		var x1 := mini(width - 1, int(cx + radius * stretch))
		var y0 := maxi(0, int(cy - radius))
		var y1 := mini(height - 1, int(cy + radius))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var dx := (float(x) - cx) / (radius * stretch)
				var dy := (float(y) - cy) / radius
				var d := dx * dx + dy * dy
				if d >= 1.0:
					continue
				var falloff := (1.0 - d) * (1.0 - d)
				var existing := img.get_pixel(x, y).a
				var alpha: float = clampf(existing + peak * falloff, 0.0, 0.85)
				img.set_pixel(x, y, Color(1, 1, 1, alpha))
	# One gentle box-blur pass for soft edges.
	var blurred := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		for x in range(width):
			var total := 0.0
			var count := 0.0
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var sx := clampi(x + ox, 0, width - 1)
					var sy := clampi(y + oy, 0, height - 1)
					total += img.get_pixel(sx, sy).a
					count += 1.0
			blurred.set_pixel(x, y, Color(1, 1, 1, total / count))
	return ImageTexture.create_from_image(blurred)


func _build_clouds() -> void:
	_cloud_material = StandardMaterial3D.new()
	_cloud_material.albedo_texture = _make_cloud_texture()
	_cloud_material.albedo_color = Color(1, 1, 1, 0.62)
	_cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cloud_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in range(CLOUD_COUNT):
		var cloud := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(rng.randf_range(160.0, 320.0), rng.randf_range(80.0, 150.0))
		cloud.mesh = quad
		cloud.material_override = _cloud_material
		cloud.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.position = Vector3(
			rng.randf_range(-ISLAND_HALF.x, ISLAND_HALF.x),
			rng.randf_range(175.0, 225.0),
			rng.randf_range(-ISLAND_HALF.y, ISLAND_HALF.y)
		)
		add_child(cloud)
		_clouds.append(cloud)


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 500 if OS.has_feature("mobile") else 900
	_rain.lifetime = 0.85
	_rain.preprocess = 0.85
	_rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(20, 1, 20)
	process.direction = Vector3(0.16, -1.0, 0.04)
	process.spread = 2.0
	process.initial_velocity_min = 17.0
	process.initial_velocity_max = 21.0
	process.gravity = Vector3.ZERO
	_rain.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.02, 0.42)
	var rain_material := StandardMaterial3D.new()
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.albedo_color = Color(0.75, 0.82, 0.88, 0.32)
	rain_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = rain_material
	_rain.draw_pass_1 = quad
	_rain.emitting = false
	add_child(_rain)
