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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Honour the persisted quality (SettingsManager loads before us and picks
	# a phone-safe default on first launch).
	var settings := get_node_or_null("/root/SettingsManager")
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
	if _fps_label == null:
		return
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.5:
		_fps_label.text = "FPS %d | %s" % [int(round(float(_fps_frames) / _fps_accum)), String(current["name"])]
		_fps_accum = 0.0
		_fps_frames = 0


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
