extends CanvasLayer
## Pause menu with offline save/load slots and performance/control settings.

signal resume_requested
signal load_requested(slot: int)

var _panel: PanelContainer
var _status: Label
var _slots: VBoxContainer
var _quality: OptionButton
var _master: HSlider
var _fps: CheckButton
var _subtitles: CheckButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	visible = false
	_build()
	_refresh_slots()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		resume_requested.emit()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.03, 0.72)
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -260
	_panel.offset_right = 260
	_panel.offset_top = -300
	_panel.offset_bottom = 300
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.10, 0.96)
	style.border_color = Color(0.68, 0.54, 0.34)
	style.set_border_width_all(2)
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var scroll := ScrollContainer.new()
	_panel.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.90, 0.78, 0.55))
	col.add_child(title)

	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(func() -> void: resume_requested.emit())
	col.add_child(resume)

	var sep := HSeparator.new()
	col.add_child(sep)
	var save_title := Label.new()
	save_title.text = "Save / Load"
	save_title.add_theme_font_size_override("font_size", 18)
	col.add_child(save_title)
	_slots = VBoxContainer.new()
	col.add_child(_slots)
	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(0.82, 0.80, 0.70))
	col.add_child(_status)

	col.add_child(HSeparator.new())
	var settings_title := Label.new()
	settings_title.text = "Settings"
	settings_title.add_theme_font_size_override("font_size", 18)
	col.add_child(settings_title)

	var quality_row := HBoxContainer.new()
	var quality_label := Label.new()
	quality_label.text = "Graphics"
	_quality = OptionButton.new()
	for preset in PerformanceManager.PRESETS:
		_quality.add_item(String(preset["name"]))
	_quality.selected = SettingsManager.quality
	_quality.item_selected.connect(func(idx: int) -> void: SettingsManager.set_quality(idx))
	quality_row.add_child(quality_label)
	quality_row.add_child(_quality)
	col.add_child(quality_row)

	var volume_row := HBoxContainer.new()
	volume_row.add_child(Label.new())
	_master = HSlider.new()
	_master.min_value = 0.0
	_master.max_value = 1.0
	_master.step = 0.05
	_master.value = SettingsManager.master_volume
	_master.value_changed.connect(func(v: float) -> void:
		SettingsManager.master_volume = v
		SettingsManager.save_settings()
	)
	_master.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_row.add_child(_master)
	col.add_child(volume_row)

	_fps = CheckButton.new()
	_fps.text = "Show FPS"
	_fps.button_pressed = SettingsManager.show_fps
	_fps.toggled.connect(func(v: bool) -> void:
		SettingsManager.show_fps = v
		SettingsManager.save_settings()
	)
	col.add_child(_fps)
	_subtitles = CheckButton.new()
	_subtitles.text = "Arabic Subtitles"
	_subtitles.button_pressed = SettingsManager.subtitles_arabic
	_subtitles.toggled.connect(func(v: bool) -> void:
		SettingsManager.subtitles_arabic = v
		SettingsManager.save_settings()
	)
	col.add_child(_subtitles)

	var quit := Button.new()
	quit.text = "Quit Game"
	quit.pressed.connect(func() -> void: get_tree().quit())
	col.add_child(quit)


func _refresh_slots() -> void:
	for child in _slots.get_children():
		child.queue_free()
	for slot in range(SaveSystem.SLOT_COUNT):
		var row := HBoxContainer.new()
		var info := SaveSystem.get_save_metadata(slot)
		var label := Label.new()
		label.text = "Slot %d: %s" % [slot + 1, String(info.get("chapter_title", "Empty"))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var save_btn := Button.new()
		save_btn.text = "Save"
		save_btn.pressed.connect(func() -> void:
			if SaveSystem.save_game(slot):
				_status.text = "Saved to slot %d." % (slot + 1)
				_refresh_slots()
			else:
				_status.text = "Save failed."
		)
		row.add_child(save_btn)
		var load_btn := Button.new()
		load_btn.text = "Load"
		load_btn.disabled = not SaveSystem.has_save(slot)
		load_btn.pressed.connect(func() -> void:
			load_requested.emit(slot)
		)
		row.add_child(load_btn)
		_slots.add_child(row)


func show_menu() -> void:
	_refresh_slots()
	visible = true


func hide_menu() -> void:
	visible = false
