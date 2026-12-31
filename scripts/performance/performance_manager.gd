extends Node
## Mobile performance presets and runtime budgets (autoload: PerformanceManager).
## Keeps the unified muted comic-art identity in every quality level; only
## distances, shadow resolution, foliage density, and entity caps change.

signal quality_changed(quality: int)

const PRESETS := [
	{
		"name": "Low", "terrain_radius": 260.0, "terrain_step": 16.0,
		"shadow_distance": 40.0, "fog_density": 0.0045, "foliage_density": 0.45,
		"zombie_cap": 8, "tree_visibility": 110.0, "resolution_scale": 0.8,
	},
	{
		"name": "Medium", "terrain_radius": 360.0, "terrain_step": 12.0,
		"shadow_distance": 65.0, "fog_density": 0.0032, "foliage_density": 0.7,
		"zombie_cap": 14, "tree_visibility": 160.0, "resolution_scale": 0.9,
	},
	{
		"name": "High", "terrain_radius": 460.0, "terrain_step": 8.0,
		"shadow_distance": 95.0, "fog_density": 0.0024, "foliage_density": 1.0,
		"zombie_cap": 20, "tree_visibility": 210.0, "resolution_scale": 1.0,
	},
]

var quality: int = 1
var current: Dictionary = PRESETS[1]
var _fps_label: Label = null
var _fps_accum := 0.0
var _fps_frames := 0
## Frame-rate target follows the device display refresh (60/90/120 Hz…)
## rather than a fixed cap, and adaptive resolution holds that rate on
## weaker GPUs by trading 3D resolution instead of stuttering.
var target_fps: int = 60
var _base_scale: float = 1.0
var _adaptive_scale: float = 1.0
var _window_time: float = 0.0
var _window_frames: int = 0
var _good_windows: int = 0
const MIN_ADAPTIVE_SCALE := 0.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Honour the persisted quality (SettingsManager loads before us and picks
	# a phone-safe default on first launch).
	var settings := get_node_or_null("/root/SettingsManager")
	var refresh := DisplayServer.screen_get_refresh_rate()
	target_fps = clampi(int(round(refresh)), 24, 120) if refresh > 0.0 else 60
	Engine.max_fps = target_fps
	set_quality(int(settings.quality) if settings != null else 1)


func set_quality(value: int) -> void:
	quality = clampi(value, 0, 2)
	current = PRESETS[quality]
	var sm := get_node_or_null("/root/SettingsManager")
	var world_env := get_tree().get_first_node_in_group("world_environment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_density = float(current["fog_density"])
		# Effects master switch disables fog entirely (weather system also
		# reads effects_enabled for rain/clouds).
		world_env.environment.fog_enabled = sm == null or bool(sm.effects_enabled)
	var sun := get_tree().get_first_node_in_group("sun_light") as DirectionalLight3D
	if sun != null:
		sun.directional_shadow_max_distance = float(current["shadow_distance"])
		sun.shadow_enabled = sm == null or bool(sm.shadows_enabled)
	var viewport := get_tree().root.get_viewport()
	if viewport != null:
		var scale := float(current["resolution_scale"])
		if sm != null and float(sm.resolution_scale) > 0.05:
			scale = float(sm.resolution_scale)
		_base_scale = scale
		_adaptive_scale = scale
		_good_windows = 0
		_window_time = 0.0
		_window_frames = 0
		viewport.scaling_3d_scale = scale
		var msaa_levels := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
		viewport.msaa_3d = msaa_levels[clampi(int(sm.msaa_level) if sm != null else 0, 0, 3)]
	quality_changed.emit(quality)
	_refresh_scalable_nodes()


func get_setting(key: String) -> Variant:
	return current.get(key, null)


func enable_fps_counter(enabled: bool) -> void:
	if enabled and _fps_label == null:
		_fps_label = Label.new()
		_fps_label.name = "FpsCounter"
		_fps_label.position = Vector2(12, 8)
		_fps_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
		_fps_label.add_theme_font_size_override("font_size", 14)
		var layer := get_tree().get_first_node_in_group("hud_layer") as CanvasLayer
		if layer == null:
			layer = CanvasLayer.new()
			layer.add_to_group("hud_layer")
			add_child(layer)
		layer.add_child(_fps_label)
	elif not enabled and _fps_label != null:
		_fps_label.queue_free()
		_fps_label = null


func _process(delta: float) -> void:
	_window_time += delta
	_window_frames += 1
	if _window_time >= 1.5:
		var avg_fps := float(_window_frames) / maxf(_window_time, 0.001)
		_adapt_scale(avg_fps)
		_window_time = 0.0
		_window_frames = 0
	if _fps_label == null:
		return
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.5:
		_fps_label.text = "FPS %d | %s | %dHz" % [int(round(float(_fps_frames) / _fps_accum)), String(current["name"]), target_fps]
		_fps_accum = 0.0
		_fps_frames = 0


## Holds the device frame-rate target: if the measured rate sags below
## 85% of target, step the 3D resolution down (floor 50%); when the rate
## is comfortably at target for two windows, step back up toward the
## preset/manual scale. Never exceeds the configured base scale.
func _adapt_scale(avg_fps: float) -> void:
	if target_fps <= 0 or _base_scale <= 0.0:
		return
	var viewport := get_tree().root.get_viewport()
	if viewport == null:
		return
	var min_scale := minf(MIN_ADAPTIVE_SCALE, _base_scale)
	if avg_fps < float(target_fps) * 0.85:
		_good_windows = 0
		if _adaptive_scale > min_scale:
			_adaptive_scale = maxf(min_scale, _adaptive_scale - 0.08)
			viewport.scaling_3d_scale = _adaptive_scale
	elif avg_fps > float(target_fps) * 0.98:
		if _adaptive_scale < _base_scale:
			_good_windows += 1
			if _good_windows >= 2:
				_good_windows = 0
				_adaptive_scale = minf(_base_scale, _adaptive_scale + 0.05)
				viewport.scaling_3d_scale = _adaptive_scale
	else:
		_good_windows = 0


func get_target_fps() -> int:
	return target_fps


func get_adaptive_scale() -> float:
	return _adaptive_scale


func _refresh_scalable_nodes() -> void:
	for node in get_tree().get_nodes_in_group("scalable_foliage"):
		if node.has_method("apply_quality"):
			node.apply_quality(current)
	for node in get_tree().get_nodes_in_group("ai_director"):
		if node.has_method("apply_quality"):
			node.apply_quality(current)
	var settings := get_node_or_null("/root/SettingsManager")
	if settings != null:
		enable_fps_counter(bool(settings.show_fps))
