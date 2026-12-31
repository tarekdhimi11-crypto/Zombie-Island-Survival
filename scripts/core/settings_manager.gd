extends Node
## Persistent player settings (quality, audio, camera sensitivity, subtitles).
## Autoload: SettingsManager. Touch layout settings live in MobileControls.

signal settings_changed

const SETTINGS_PATH := "user://settings.cfg"
const QUALITY_NAMES := ["Low", "Medium", "High"]

var quality: int = 1  # 0 low, 1 medium, 2 high
var master_volume: float = 0.85
var music_volume: float = 0.45
var sfx_volume: float = 0.8
var voice_volume: float = 1.0
var camera_sensitivity: float = 0.004
var aim_sensitivity: float = 0.00175
var general_sensitivity: float = 1.0  # multiplies both camera and aim input
var subtitles_arabic: bool = true
var show_fps: bool = false
# Graphics page (all functional; resolution_scale 0 = follow quality preset).
var resolution_scale: float = 0.0
var shadows_enabled: bool = true
var effects_enabled: bool = true  # fog + weather effects master switch
var msaa_level: int = 0  # 0 off, 1 = 2x, 2 = 4x, 3 = 8x (where supported)
# Customize page: global touch-HUD multipliers (per-button layout lives in
# MobileControls and its own persisted editor).
var hud_global_scale: float = 1.0
var hud_global_opacity: float = 1.0


func _ready() -> void:
	load_settings()
	apply_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		# First launch defaults: light preset on phones, medium on desktop.
		quality = 0 if OS.has_feature("mobile") else 1
		return
	quality = clampi(int(config.get_value("graphics", "quality", quality)), 0, 2)
	show_fps = bool(config.get_value("graphics", "show_fps", show_fps))
	master_volume = clampf(float(config.get_value("audio", "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(config.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	voice_volume = clampf(float(config.get_value("audio", "voice", voice_volume)), 0.0, 1.0)
	camera_sensitivity = clampf(float(config.get_value("controls", "camera_sensitivity", camera_sensitivity)), 0.001, 0.01)
	aim_sensitivity = clampf(float(config.get_value("controls", "aim_sensitivity", aim_sensitivity)), 0.0005, 0.006)
	subtitles_arabic = bool(config.get_value("accessibility", "subtitles_arabic", subtitles_arabic))
	resolution_scale = clampf(float(config.get_value("graphics", "resolution_scale", resolution_scale)), 0.0, 1.0)
	shadows_enabled = bool(config.get_value("graphics", "shadows_enabled", shadows_enabled))
	effects_enabled = bool(config.get_value("graphics", "effects_enabled", effects_enabled))
	msaa_level = clampi(int(config.get_value("graphics", "msaa_level", msaa_level)), 0, 3)
	general_sensitivity = clampf(float(config.get_value("controls", "general_sensitivity", general_sensitivity)), 0.3, 2.5)
	hud_global_scale = clampf(float(config.get_value("customize", "hud_global_scale", hud_global_scale)), 0.6, 1.5)
	hud_global_opacity = clampf(float(config.get_value("customize", "hud_global_opacity", hud_global_opacity)), 0.2, 1.0)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("graphics", "quality", quality)
	config.set_value("graphics", "show_fps", show_fps)
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("audio", "voice", voice_volume)
	config.set_value("controls", "camera_sensitivity", camera_sensitivity)
	config.set_value("controls", "aim_sensitivity", aim_sensitivity)
	config.set_value("accessibility", "subtitles_arabic", subtitles_arabic)
	config.set_value("graphics", "resolution_scale", resolution_scale)
	config.set_value("graphics", "shadows_enabled", shadows_enabled)
	config.set_value("graphics", "effects_enabled", effects_enabled)
	config.set_value("graphics", "msaa_level", msaa_level)
	config.set_value("controls", "general_sensitivity", general_sensitivity)
	config.set_value("customize", "hud_global_scale", hud_global_scale)
	config.set_value("customize", "hud_global_opacity", hud_global_opacity)
	config.save(SETTINGS_PATH)
	apply_settings()
	settings_changed.emit()


func apply_settings() -> void:
	var performance := get_node_or_null("/root/PerformanceManager")
	if performance != null and performance.has_method("set_quality"):
		performance.set_quality(quality)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("apply_settings"):
		audio.apply_settings()
	var controls := get_tree().get_first_node_in_group("touch_controls")
	if controls != null and controls.has_method("set_touch_sensitivities"):
		controls.set_touch_sensitivities(effective_camera_sensitivity(), effective_aim_sensitivity())
	if controls != null and controls.has_method("apply_global_hud"):
		controls.apply_global_hud(hud_global_scale, hud_global_opacity)


## Camera + aim sensitivities after the general multiplier.
func effective_camera_sensitivity() -> float:
	return clampf(camera_sensitivity * general_sensitivity, 0.0005, 0.02)


func effective_aim_sensitivity() -> float:
	return clampf(aim_sensitivity * general_sensitivity, 0.0003, 0.012)


func set_quality(value: int) -> void:
	quality = clampi(value, 0, 2)
	save_settings()


func quality_name() -> String:
	return QUALITY_NAMES[clampi(quality, 0, 2)]
