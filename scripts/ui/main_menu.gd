extends CanvasLayer
## Professional main menu: NEW GAME / CONTINUE / SETTINGS over an animated
## cinematic backdrop of the island. All buttons functional; settings open
## the shared three-page SettingsPanel used by the pause menu.

const GAME_SCENE := "res://scenes/game/game_root.tscn"
## Preloaded so the game scene (and everything it references) is always
## packed into exports and ready instantly; a string path alone is not
## guaranteed to be included by every export preset.
const GAME_SCENE_RES: PackedScene = preload("res://scenes/game/game_root.tscn")
const BackdropScript := preload("res://scripts/ui/menu_backdrop.gd")
const SettingsPanelScript := preload("res://scripts/ui/settings_panel.gd")

var allow_scene_change := true
var pending_action: StringName = &""
var pending_slot: int = -1
var busy := false

var _continue_button: Button
var _settings_panel: PanelContainer
var _fade: ColorRect
var _hint: Label


func _ready() -> void:
	layer = 40
	var backdrop := Control.new()
	backdrop.set_script(BackdropScript)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.offset_left = -260
	center.offset_right = 260
	center.offset_top = -280
	center.offset_bottom = 280
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 16)
	add_child(center)

	var title := Label.new()
	title.text = "ZOMBIE ISLAND SURVIVAL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(0.92, 0.80, 0.56))
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	center.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "النجاة في جزيرة الزومبي"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", Color(0.78, 0.78, 0.72))
	center.add_child(subtitle)

	center.add_child(_spacer(18))

	var new_game := _menu_button("NEW GAME", "NewGameButton")
	new_game.pressed.connect(_on_new_game_pressed)
	center.add_child(new_game)

	_continue_button = _menu_button("CONTINUE", "ContinueButton")
	_continue_button.pressed.connect(_on_continue_pressed)
	center.add_child(_continue_button)

	var settings := _menu_button("SETTINGS", "SettingsButton")
	settings.pressed.connect(func() -> void: _settings_panel.show_panel())
	center.add_child(settings)

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color(0.70, 0.72, 0.68))
	_hint.text = "ابدأ قصة جديدة، أو تابع من آخر حفظ"
	center.add_child(_hint)

	center.add_child(_spacer(10))
	var footer := Label.new()
	footer.text = "Offline single-player story  •  Godot 4.4 – 4.8  •  English voices with Arabic subtitles"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 13)
	footer.add_theme_color_override("font_color", Color(0.55, 0.57, 0.55))
	center.add_child(footer)

	_settings_panel = SettingsPanelScript.new() as PanelContainer
	_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_settings_panel.offset_left = -330
	_settings_panel.offset_right = 330
	_settings_panel.offset_top = -300
	_settings_panel.offset_bottom = 300
	_settings_panel.visible = false
	_settings_panel.hud_editor_requested.connect(func() -> void:
		_settings_panel.hide_panel()
		_hint.text = "محرر تخطيط الأزرار متاح داخل اللعبة من قائمة الإيقاف ← الإعدادات ← تخصيص"
	)
	add_child(_settings_panel)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

	_refresh_continue()
	AudioManager.play_ambience()


func _spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer


func _menu_button(text: String, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(340, 60)
	button.add_theme_font_size_override("font_size", 26)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.09, 0.10, 0.85)
	normal.border_color = Color(0.68, 0.54, 0.34)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.22, 0.18, 0.12, 0.95)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.35, 0.26, 0.16, 0.98)
	button.add_theme_stylebox_override("pressed", pressed)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.06, 0.06, 0.07, 0.55)
	disabled.border_color = Color(0.35, 0.35, 0.34)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.45, 0.44))
	return button


func _best_save_slot() -> int:
	var best_slot := -1
	var best_time := -1.0
	for slot in range(SaveSystem.SLOT_COUNT + 1):
		if not SaveSystem.has_save(slot):
			continue
		var meta := SaveSystem.get_save_metadata(slot)
		var when := float(meta.get("saved_at_unix", 0.0))
		if when > best_time:
			best_time = when
			best_slot = slot
	return best_slot


func _refresh_continue() -> void:
	var slot := _best_save_slot()
	_continue_button.disabled = slot < 0
	if slot >= 0:
		var meta := SaveSystem.get_save_metadata(slot)
		var chapter := String(meta.get("chapter_title", ""))
		_continue_button.text = "CONTINUE" if chapter == "" else "CONTINUE — %s" % chapter


func _on_new_game_pressed() -> void:
	if busy:
		return
	busy = true
	pending_action = &"new_game"
	pending_slot = -1
	await _fade_out()
	GameState.reset_new_game()
	SaveSystem.delete_save(SaveSystem.AUTOSAVE_SLOT)
	if allow_scene_change:
		_try_change_to_game()
	else:
		busy = false


func _on_continue_pressed() -> void:
	if busy:
		return
	var slot := _best_save_slot()
	if slot < 0:
		return
	busy = true
	pending_action = &"continue"
	pending_slot = slot
	await _fade_out()
	# No player node exists yet: SaveSystem stores the position as pending
	# and game_root applies it on spawn.
	if not SaveSystem.load_game(slot):
		busy = false
		_refresh_continue()
		_hint.text = "تعذّر تحميل الحفظ. جرّبslot آخر من قائمة الإيقاف."
		return
	if allow_scene_change:
		_try_change_to_game()
	else:
		busy = false


func _fade_out() -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.35)
	await tween.finished


func _try_change_to_game() -> void:
	var err := get_tree().change_scene_to_packed(GAME_SCENE_RES)
	if err != OK:
		busy = false
		_refresh_continue()
		_hint.text = "تعذّر فتح مشهد اللعبة. أعد استخراج النسخة الحديثة من الملف المضغوط وحاول مجدداً."
		var tween := create_tween()
		tween.tween_property(_fade, "color:a", 0.0, 0.3)
