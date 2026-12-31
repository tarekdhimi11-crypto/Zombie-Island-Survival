extends CanvasLayer
## Minimal, legible survival HUD: health, stamina, resources, weapon/ammo,
## interaction prompt, objective, zone/compass, and pause button.

signal pause_requested

var _health_bar: ProgressBar
var _stamina_bar: ProgressBar
var _stats_label: Label
var _weapon_label: Label
var _ammo_label: Label
var _objective_label: Label
var _zone_label: Label
var _prompt_label: Label
var _pause_button: Button
var _weapon_buttons: Dictionary = {}
var _chapter_label: Label


func _ready() -> void:
	layer = 10
	add_to_group("hud_layer")
	_build()
	GameState.stats_changed.connect(_on_stats)
	GameState.inventory_changed.connect(_on_inventory)
	GameState.objective_changed.connect(_on_objective)
	GameState.chapter_changed.connect(_on_chapter)
	var weapons := get_tree().get_first_node_in_group("weapon_system")
	if weapons != null:
		weapons.weapon_changed.connect(_on_weapon_changed)
		weapons.ammo_changed.connect(_on_ammo_changed)
	var interaction := get_tree().get_first_node_in_group("interaction_system")
	if interaction != null:
		interaction.prompt_changed.connect(_on_prompt_changed)
	_on_stats(GameState.health, GameState.stamina)
	_on_inventory(GameState.inventory)
	_on_objective(GameState.objective)


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left survival meters.
	var top_left := VBoxContainer.new()
	top_left.position = Vector2(16, 14)
	top_left.custom_minimum_size = Vector2(230, 0)
	root.add_child(top_left)
	_chapter_label = Label.new()
	_chapter_label.add_theme_font_size_override("font_size", 15)
	_chapter_label.add_theme_color_override("font_color", Color(0.84, 0.74, 0.55))
	top_left.add_child(_chapter_label)
	_health_bar = _make_bar(top_left, Color(0.58, 0.17, 0.15), 100.0)
	_stamina_bar = _make_bar(top_left, Color(0.48, 0.45, 0.27), 100.0)
	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 14)
	_stats_label.add_theme_color_override("font_color", Color(0.86, 0.84, 0.75))
	top_left.add_child(_stats_label)

	# Top-right objective and location.
	var top_right := VBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -360
	top_right.offset_top = 14
	top_right.offset_right = -16
	top_right.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(top_right)
	_zone_label = Label.new()
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_zone_label.add_theme_font_size_override("font_size", 15)
	_zone_label.add_theme_color_override("font_color", Color(0.72, 0.76, 0.72))
	top_right.add_child(_zone_label)
	_objective_label = Label.new()
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.custom_minimum_size = Vector2(330, 0)
	_objective_label.add_theme_font_size_override("font_size", 18)
	_objective_label.add_theme_color_override("font_color", Color(0.92, 0.85, 0.68))
	top_right.add_child(_objective_label)

	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_button.offset_left = -56
	_pause_button.offset_top = 76
	_pause_button.offset_right = -16
	_pause_button.offset_bottom = 116
	_pause_button.custom_minimum_size = Vector2(40, 40)
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	root.add_child(_pause_button)

	# Bottom-center prompt and weapon readout.
	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_top = -130
	_prompt_label.offset_bottom = -90
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.62))
	root.add_child(_prompt_label)

	_weapon_label = Label.new()
	_weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_weapon_label.offset_left = 18
	_weapon_label.offset_top = -60
	_weapon_label.add_theme_font_size_override("font_size", 17)
	_weapon_label.add_theme_color_override("font_color", Color(0.86, 0.84, 0.75))
	root.add_child(_weapon_label)
	_ammo_label = Label.new()
	_ammo_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ammo_label.offset_right = -18
	_ammo_label.offset_top = -60
	_ammo_label.add_theme_font_size_override("font_size", 24)
	_ammo_label.add_theme_color_override("font_color", Color(0.93, 0.84, 0.62))
	root.add_child(_ammo_label)

	# PUBG-style weapon slots: vertical stack under the pause button.
	# Tap a slot to equip it; tap the equipped slot to holster (fists).
	var slots := VBoxContainer.new()
	slots.name = "WeaponSlots"
	slots.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	slots.offset_left = -84
	slots.offset_top = 124
	slots.offset_right = -14
	slots.offset_bottom = 330
	slots.add_theme_constant_override("separation", 8)
	root.add_child(slots)
	var slot_labels := {&"fists": "قبضة", &"crowbar": "قضيب", &"pistol": "مسدس", &"rifle": "بندقية"}
	for weapon_id in [&"fists", &"crowbar", &"pistol", &"rifle"]:
		var slot := Button.new()
		slot.text = slot_labels[weapon_id]
		slot.custom_minimum_size = Vector2(70, 44)
		slot.focus_mode = Control.FOCUS_NONE
		slot.add_theme_font_size_override("font_size", 16)
		slot.pressed.connect(_on_weapon_slot_pressed.bind(weapon_id))
		slots.add_child(slot)
		_weapon_buttons[weapon_id] = slot


func _make_bar(parent: Control, color: Color, max_value: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = max_value
	bar.value = max_value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(210, 13)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.06, 0.8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.border_color = Color(0.10, 0.10, 0.10)
	fill.set_border_width_all(1)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar


func _process(_delta: float) -> void:
	if GameState.player_node == null or not is_instance_valid(GameState.player_node):
		return
	var p := GameState.player_node.global_position
	var zone := IslandLayout.zone_at(Vector2(p.x, p.z))
	_zone_label.text = "%s  |  %s" % [
		String(IslandLayout.ZONE_NAMES.get(zone, "Open Island")),
		_compass_direction(GameState.player_node.rotation.y)
	]


func _compass_direction(yaw: float) -> String:
	var degrees := rad_to_deg(wrapf(yaw, -PI, PI))
	if degrees < -135.0 or degrees >= 135.0:
		return "S"
	elif degrees < -45.0:
		return "E"
	elif degrees < 45.0:
		return "N"
	return "W"


func _on_stats(health: float, stamina: float) -> void:
	_health_bar.value = health
	_stamina_bar.value = stamina


func _on_inventory(inventory: Dictionary) -> void:
	_stats_label.text = "Medkits %d   Food %d   Scrap %d" % [
		int(inventory.get(&"medkit", 0)),
		int(inventory.get(&"food", 0)),
		int(inventory.get(&"scrap", 0))
	]


func _on_objective(text: String) -> void:
	_objective_label.text = "OBJECTIVE: " + text


func _on_chapter(_id: StringName, title: String) -> void:
	_chapter_label.text = title.to_upper()


func _on_prompt_changed(text: String) -> void:
	_prompt_label.text = text


func _on_weapon_changed(weapon_id: StringName) -> void:
	var weapons := get_tree().get_first_node_in_group("weapon_system")
	_weapon_label.text = "WEAPON: " + (weapons.current_weapon_label() if weapons != null else String(weapon_id))
	for wid in _weapon_buttons:
		var slot := _weapon_buttons[wid] as Button
		var is_unlocked: bool = weapons != null and wid in weapons.get("unlocked")
		var is_current: bool = wid == weapon_id
		slot.disabled = not is_unlocked
		var bg := StyleBoxFlat.new()
		bg.set_corner_radius_all(10)
		bg.set_border_width_all(2)
		if is_current:
			bg.bg_color = Color(0.45, 0.33, 0.15, 0.92)
			bg.border_color = Color(1.0, 0.78, 0.42, 1.0)
		elif is_unlocked:
			bg.bg_color = Color(0.08, 0.11, 0.12, 0.82)
			bg.border_color = Color(0.55, 0.58, 0.55, 0.8)
		else:
			bg.bg_color = Color(0.05, 0.06, 0.07, 0.55)
			bg.border_color = Color(0.35, 0.37, 0.37, 0.5)
		slot.add_theme_stylebox_override("normal", bg)
		slot.add_theme_stylebox_override("hover", bg)
		slot.add_theme_stylebox_override("pressed", bg)
		slot.add_theme_stylebox_override("disabled", bg)
		slot.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55) if is_current else Color(0.85, 0.86, 0.80))
		slot.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.47, 0.7))


func _on_weapon_slot_pressed(weapon_id: StringName) -> void:
	var weapons := get_tree().get_first_node_in_group("weapon_system")
	if weapons == null:
		return
	if weapons.get("current_weapon") == weapon_id:
		weapons.call("toggle_holster")
	elif weapon_id in weapons.get("unlocked"):
		weapons.call("switch_to", weapon_id)


func _on_ammo_changed(_weapon_id: StringName, magazine: int, reserve: int) -> void:
	_ammo_label.text = "—" if magazine < 0 else "%d / %d" % [magazine, reserve]
