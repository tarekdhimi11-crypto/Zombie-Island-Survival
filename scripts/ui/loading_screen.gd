extends CanvasLayer
## Persistent entry loading overlay: shown from the main menu (NEW GAME /
## CONTINUE) while the game scene loads and the island builds, and hidden
## by GameRoot once the player is inside. It is added directly under the
## SceneTree root (not under the menu), so it survives the scene change.
## The player therefore always sees progress instead of an empty screen —
## even when a low-end phone freezes for a few seconds inside synchronous
## world building, the last presented frame is this overlay, and its
## animated status dots resume as soon as the main thread frees up.
## Group: "loading_screen".

var _root: Control
var _bar: ProgressBar
var _status_label: Label
var _status_text: String = ""
var _anim_time: float = 0.0
var _dot_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	name = "LoadingScreen"
	add_to_group("loading_screen")
	_build()
	visible = false


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.06, 0.08, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -240
	center.offset_right = 240
	center.offset_top = -150
	center.offset_bottom = 150
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	_root.add_child(center)

	var title := Label.new()
	title.text = "ZOMBIE ISLAND SURVIVAL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.92, 0.80, 0.56))
	center.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "النجاة في جزيرة الزومبي"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.78, 0.78, 0.72))
	center.add_child(subtitle)

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(440, 18)
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.10, 0.13, 0.15, 1.0)
	bar_bg.set_corner_radius_all(6)
	bar_bg.border_color = Color(0.68, 0.54, 0.34, 1.0)
	bar_bg.set_border_width_all(2)
	_bar.add_theme_stylebox_override("background", bar_bg)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.85, 0.65, 0.35, 1.0)
	bar_fill.set_corner_radius_all(6)
	_bar.add_theme_stylebox_override("fill", bar_fill)
	center.add_child(_bar)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.add_theme_color_override("font_color", Color(0.86, 0.84, 0.75))
	center.add_child(_status_label)

	var hint := Label.new()
	hint.text = "قد يستغرق التحميل قليلاً على الهواتف الضعيفة — لا تغلق اللعبة"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.62, 0.62, 0.58))
	center.add_child(hint)


func show_loading(status: String = "جارٍ تحميل الجزيرة") -> void:
	visible = true
	_root.modulate = Color(1, 1, 1, 1)
	set_progress(0.0, status)


func set_progress(fraction: float, status: String = "") -> void:
	if _bar != null:
		_bar.value = clampf(fraction, 0.0, 1.0) * 100.0
	if status != "":
		_status_text = status
		_update_status_text()


func is_showing() -> bool:
	return visible


func hide_loading() -> void:
	if not visible:
		return
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 0.0, 0.3)
	tween.tween_callback(func() -> void: visible = false)


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	if _anim_time >= 0.4:
		_anim_time = 0.0
		_dot_count = (_dot_count + 1) % 4
		_update_status_text()


func _update_status_text() -> void:
	if _status_label != null:
		_status_label.text = _status_text + ".".repeat(_dot_count)
