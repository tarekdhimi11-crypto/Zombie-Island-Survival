extends CanvasLayer
## Story presentation: comic-style dialogue box, synchronized Arabic subtitles,
## relationship choices, chapter cards, and non-interactive cinematic panels.

signal dialogue_finished
signal choice_selected(character: StringName, points: int)
signal cinematic_finished

const INK := Color(0.05, 0.06, 0.07, 0.92)
const PAPER := Color(0.86, 0.82, 0.72)
const ACCENT := Color(0.72, 0.56, 0.32)

var _root: Control
var _dialogue_box: PanelContainer
var _speaker_label: Label
var _english_label: Label
var _arabic_label: Label
var _hint_label: Label
var _choices_box: VBoxContainer
var _cinematic: Control
var _cinematic_caption_en: Label
var _cinematic_caption_ar: Label
var _toast: Label
var _chapter_card: Label
var _panel_art: ComicPanelArt

var _current_lines: Array = []
var _line_index: int = 0
var _current_cinematic: Array = []
var _cinematic_index: int = 0
var _cinematic_timer: float = 0.0
var _type_progress: int = 0
var _type_timer: float = 0.0
var _full_english: String = ""
var _waiting_for_choice: bool = false
var _toast_timer: float = 0.0
var _card_timer: float = 0.0
var _active: bool = false


func _ready() -> void:
	layer = 20
	add_to_group("story_ui")
	_build_ui()
	set_process(true)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Dialogue panel anchored to the lower portion of the screen.
	_dialogue_box = PanelContainer.new()
	_dialogue_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_box.offset_left = 48
	_dialogue_box.offset_right = -48
	_dialogue_box.offset_top = -240
	_dialogue_box.offset_bottom = -36
	_dialogue_box.visible = false
	_dialogue_box.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.08, 0.88)
	style.border_color = ACCENT
	style.set_border_width_all(2)
	style.set_content_margin_all(18)
	_dialogue_box.add_theme_stylebox_override("panel", style)
	_dialogue_box.gui_input.connect(_on_dialogue_gui_input)
	_root.add_child(_dialogue_box)

	var col := VBoxContainer.new()
	_dialogue_box.add_child(col)
	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 24)
	_speaker_label.add_theme_color_override("font_color", Color(0.86, 0.72, 0.46))
	col.add_child(_speaker_label)
	_english_label = Label.new()
	_english_label.add_theme_font_size_override("font_size", 22)
	_english_label.add_theme_color_override("font_color", PAPER)
	_english_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_english_label)
	_arabic_label = Label.new()
	_arabic_label.add_theme_font_size_override("font_size", 20)
	_arabic_label.add_theme_color_override("font_color", Color(0.78, 0.80, 0.75))
	_arabic_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arabic_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_arabic_label)
	_choices_box = VBoxContainer.new()
	col.add_child(_choices_box)
	_hint_label = Label.new()
	_hint_label.text = "Tap / Space to continue"
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color(0.62, 0.60, 0.55))
	col.add_child(_hint_label)

	# Non-interactive cinematic overlay (letterbox + illustrated panels).
	_cinematic = Control.new()
	_cinematic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic.visible = false
	_cinematic.mouse_filter = Control.MOUSE_FILTER_STOP
	_cinematic.gui_input.connect(_on_cinematic_gui_input)
	_root.add_child(_cinematic)
	_panel_art = ComicPanelArt.new()
	_panel_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cinematic.add_child(_panel_art)
	var top_bar := ColorRect.new()
	top_bar.color = Color(0.02, 0.02, 0.02)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 68
	_cinematic.add_child(top_bar)
	var bottom_bar := ColorRect.new()
	bottom_bar.color = Color(0.02, 0.02, 0.02)
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.offset_top = -190
	_cinematic.add_child(bottom_bar)
	_cinematic_caption_en = Label.new()
	_cinematic_caption_en.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cinematic_caption_en.offset_left = 90
	_cinematic_caption_en.offset_right = -90
	_cinematic_caption_en.offset_top = -170
	_cinematic_caption_en.offset_bottom = -100
	_cinematic_caption_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cinematic_caption_en.add_theme_font_size_override("font_size", 24)
	_cinematic_caption_en.add_theme_color_override("font_color", PAPER)
	_cinematic_caption_en.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cinematic.add_child(_cinematic_caption_en)
	_cinematic_caption_ar = Label.new()
	_cinematic_caption_ar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cinematic_caption_ar.offset_left = 90
	_cinematic_caption_ar.offset_right = -90
	_cinematic_caption_ar.offset_top = -95
	_cinematic_caption_ar.offset_bottom = -30
	_cinematic_caption_ar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cinematic_caption_ar.add_theme_font_size_override("font_size", 22)
	_cinematic_caption_ar.add_theme_color_override("font_color", Color(0.78, 0.80, 0.74))
	_cinematic_caption_ar.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cinematic.add_child(_cinematic_caption_ar)

	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 80
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_color", Color(0.92, 0.86, 0.70))
	_toast.visible = false
	_root.add_child(_toast)

	_chapter_card = Label.new()
	_chapter_card.set_anchors_preset(Control.PRESET_CENTER)
	_chapter_card.offset_left = -500
	_chapter_card.offset_right = 500
	_chapter_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chapter_card.add_theme_font_size_override("font_size", 42)
	_chapter_card.add_theme_color_override("font_color", PAPER)
	_chapter_card.visible = false
	_root.add_child(_chapter_card)


func show_chapter_card(title: String) -> void:
	_chapter_card.text = title
	_chapter_card.visible = true
	_card_timer = 3.2


func show_toast(text: String, seconds: float = 2.6) -> void:
	_toast.text = text
	_toast.visible = true
	_toast_timer = seconds


func start_dialogue(lines: Array[DialogueLine]) -> void:
	if lines.is_empty():
		return
	_current_lines = lines.duplicate()
	_line_index = 0
	_active = true
	GameState.is_cinematic = true
	_dialogue_box.visible = true
	_display_line()


func _display_line() -> void:
	if _line_index >= _current_lines.size():
		_finish_dialogue()
		return
	var entry: DialogueLine = _current_lines[_line_index]
	_speaker_label.text = entry.speaker
	_full_english = entry.english
	_type_progress = 0
	_type_timer = 0.0
	_english_label.text = ""
	_arabic_label.text = entry.arabic if SettingsManager.subtitles_arabic else ""
	AudioManager.stop_voice()
	if entry.voice_file_id != "":
		AudioManager.play_voice_line(StringName(entry.voice_file_id))
	for child in _choices_box.get_children():
		child.queue_free()
	_waiting_for_choice = not entry.choices.is_empty()
	for choice in entry.choices:
		var button := Button.new()
		button.text = "%s  /  %s" % [String(choice.get("text_en", "")), String(choice.get("text_ar", ""))]
		var character := StringName(choice.get("character", ""))
		var points := int(choice.get("points", 0))
		button.pressed.connect(func() -> void:
			choice_selected.emit(character, points)
			_waiting_for_choice = false
			_advance_dialogue()
		)
		_choices_box.add_child(button)
	_hint_label.visible = not _waiting_for_choice


func _finish_dialogue() -> void:
	_active = false
	_dialogue_box.visible = false
	GameState.is_cinematic = false
	AudioManager.stop_voice()
	dialogue_finished.emit()


func advance_dialogue() -> void:
	if not _active or _waiting_for_choice or _cinematic.visible:
		return
	if _type_progress < _full_english.length():
		_type_progress = _full_english.length()
		_english_label.text = _full_english
		return
	_advance_dialogue()


func _advance_dialogue() -> void:
	_line_index += 1
	_display_line()


func start_cinematic(panels: Array[Dictionary]) -> void:
	if panels.is_empty():
		return
	_current_cinematic = panels.duplicate()
	_cinematic_index = 0
	_panel_art.visible = true
	_cinematic.visible = true
	_active = true
	GameState.is_cinematic = true
	_show_cinematic_panel()


## Shows synchronized EN/AR captions over an externally playing video (the
## optional two-years opening film). No comic panel art or duplicate voice.
func start_video_captions(panels: Array[Dictionary]) -> void:
	if panels.is_empty():
		return
	_current_cinematic = panels.duplicate()
	_cinematic_index = 0
	_panel_art.visible = false
	_cinematic.visible = true
	_active = true
	GameState.is_cinematic = true
	_show_cinematic_panel()


func finish_cinematic_overlay() -> void:
	if not _active:
		return
	_active = false
	_cinematic.visible = false
	_panel_art.visible = true
	GameState.is_cinematic = false
	AudioManager.stop_voice()


func _show_cinematic_panel() -> void:
	if _cinematic_index >= _current_cinematic.size():
		_finish_cinematic()
		return
	var entry: Dictionary = _current_cinematic[_cinematic_index]
	_cinematic_timer = float(entry.get("duration", 5.0))
	_cinematic_caption_en.text = String(entry.get("caption_en", ""))
	_cinematic_caption_ar.text = String(entry.get("caption_ar", "")) if SettingsManager.subtitles_arabic else ""
	if _panel_art.visible:
		_panel_art.set_panel(String(entry.get("panel", "town")), entry.get("tint", Color(0.34, 0.36, 0.34)))
		var voice_id := String(entry.get("voice_file_id", ""))
		if voice_id != "":
			AudioManager.play_voice_line(StringName(voice_id))


func _finish_cinematic() -> void:
	finish_cinematic_overlay()
	cinematic_finished.emit()


func is_cinematic_active() -> bool:
	return _active


func skip_cinematic() -> void:
	if not _cinematic.visible:
		return
	if not _panel_art.visible:
		var director := get_node_or_null("/root/StoryDirector")
		if director != null and director.has_method("skip_two_years_video"):
			director.skip_two_years_video()
			return
	_finish_cinematic()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast.visible = false
	if _card_timer > 0.0:
		_card_timer -= delta
		if _card_timer <= 0.0:
			_chapter_card.visible = false
	if _active and _dialogue_box.visible and not _waiting_for_choice:
		if _type_progress < _full_english.length():
			_type_timer += delta
			if _type_timer >= 0.025:
				_type_timer = 0.0
				_type_progress = mini(_type_progress + 2, _full_english.length())
				_english_label.text = _full_english.substr(0, _type_progress)
	if _active and _cinematic.visible:
		_cinematic_timer -= delta
		if _cinematic_timer <= 0.0:
			_cinematic_index += 1
			_show_cinematic_panel()


func _on_dialogue_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		advance_dialogue()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance_dialogue()


func _on_cinematic_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		skip_cinematic()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip_cinematic()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if _cinematic.visible and event.is_action_pressed(&"ui_accept"):
		skip_cinematic()
		get_viewport().set_input_as_handled()
	elif _dialogue_box.visible and event.is_action_pressed(&"ui_accept"):
		advance_dialogue()
		get_viewport().set_input_as_handled()


## Procedural ink-and-wash comic panel art for the separate opening cinematic.
class ComicPanelArt extends Control:

	var panel_name: String = "town"
	var tint: Color = Color(0.34, 0.36, 0.34)

	func set_panel(name: String, color: Color) -> void:
		panel_name = name
		tint = color
		queue_redraw()

	func _draw() -> void:
		var r := get_rect()
		draw_rect(r, tint)
		var ink := Color(0.06, 0.07, 0.08, 0.85)
		var wash := Color(0.20, 0.22, 0.21, 0.7)
		var horizon := r.size.y * 0.66
		# Rain / ash streaks for the unified post-collapse wash.
		for i in range(28):
			var x := fposmod(float(i) * 97.0, r.size.x)
			var y := fposmod(float(i) * 53.0, r.size.y)
			draw_line(Vector2(x, y), Vector2(x - 12.0, y + 38.0), Color(0.75, 0.76, 0.70, 0.08), 1.0)
		match panel_name:
			"hospital":
				draw_rect(Rect2(r.size.x * 0.20, horizon - r.size.y * 0.38, r.size.x * 0.60, r.size.y * 0.38), wash)
				draw_rect(Rect2(r.size.x * 0.20, horizon - r.size.y * 0.38, r.size.x * 0.60, r.size.y * 0.38), ink, false, 3.0)
				for i in range(5):
					var wx := r.size.x * (0.25 + float(i) * 0.11)
					draw_rect(Rect2(wx, horizon - r.size.y * 0.28, r.size.x * 0.05, r.size.y * 0.10), ink)
				draw_line(Vector2(r.size.x * 0.48, horizon - r.size.y * 0.46), Vector2(r.size.x * 0.48, horizon - r.size.y * 0.32), ink, 3.0)
				draw_line(Vector2(r.size.x * 0.42, horizon - r.size.y * 0.39), Vector2(r.size.x * 0.54, horizon - r.size.y * 0.39), ink, 3.0)
			"town":
				for i in range(7):
					var bx := r.size.x * (0.06 + float(i) * 0.14)
					var bh := r.size.y * (0.18 + fmod(float(i) * 0.13, 0.24))
					draw_rect(Rect2(bx, horizon - bh, r.size.x * 0.12, bh), wash)
					draw_rect(Rect2(bx, horizon - bh, r.size.x * 0.12, bh), ink, false, 3.0)
				draw_line(Vector2(0, horizon), Vector2(r.size.x, horizon), ink, 4.0)
			"care":
				draw_rect(Rect2(r.size.x * 0.34, horizon - r.size.y * 0.14, r.size.x * 0.32, r.size.y * 0.14), wash)
				draw_rect(Rect2(r.size.x * 0.34, horizon - r.size.y * 0.14, r.size.x * 0.32, r.size.y * 0.14), ink, false, 3.0)
				draw_circle(Vector2(r.size.x * 0.50, horizon - r.size.y * 0.21), r.size.y * 0.055, ink)
				draw_rect(Rect2(r.size.x * 0.46, horizon - r.size.y * 0.18, r.size.x * 0.08, r.size.y * 0.06), ink)
			"bridge":
				draw_line(Vector2(0, horizon + 40), Vector2(r.size.x * 0.45, horizon - 10), ink, 8.0)
				draw_line(Vector2(r.size.x * 0.55, horizon - 10), Vector2(r.size.x, horizon + 40), ink, 8.0)
				for i in range(4):
					var px := r.size.x * (0.08 + float(i) * 0.12)
					draw_line(Vector2(px, horizon - 10), Vector2(px, horizon + 130), ink, 4.0)
			_:
				draw_line(Vector2(0, horizon), Vector2(r.size.x, horizon), ink, 4.0)
		draw_rect(Rect2(0, 0, r.size.x, r.size.y), ink, false, 6.0)
