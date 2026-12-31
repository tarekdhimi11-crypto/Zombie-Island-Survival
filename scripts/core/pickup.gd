class_name Pickup
extends Interactable
## Collectible survival resource (medkit, ammo, scrap, food).

@export var item_id: StringName = &"scrap"
@export var amount: int = 1
@export var is_ammo: bool = false

var _visual: Node3D = null


func _ready() -> void:
	super._ready()
	one_shot = true
	var color := Palette.MEDICAL_WHITE
	match item_id:
		&"medkit":
			display_name = "First Aid Kit"
			color = Palette.MEDICAL_WHITE
		&"ammo_pistol":
			display_name = "Pistol Rounds"
			color = Color(0.62, 0.50, 0.26)
		&"ammo_rifle":
			display_name = "Rifle Rounds"
			color = Color(0.55, 0.44, 0.22)
		&"food":
			display_name = "Canned Food"
			color = Color(0.45, 0.38, 0.24)
		&"pistol":
			display_name = "Pistol"
			color = Color(0.16, 0.17, 0.19)
		&"scrap":
			display_name = "Scrap Metal"
			color = Palette.METAL_RUST
		_:
			display_name = String(item_id).capitalize()
	prompt_verb = "Pick Up"
	var batch := MeshBatch.new()
	batch.add_box(Vector3.ZERO, Vector3(0.42, 0.30, 0.26), color)
	if item_id == &"pistol":
		# Slide + grip so the pickup reads as a gun on the floor/table.
		batch.add_box(Vector3(0, 0.04, -0.05), Vector3(0.09, 0.10, 0.34), color)
		batch.add_box(Vector3(0, -0.08, 0.10), Vector3(0.09, 0.20, 0.12), Palette.WOOD_DARK)
	if item_id == &"medkit":
		batch.add_box(Vector3(0, 0, -0.14), Vector3(0.12, 0.28, 0.04), Color(0.62, 0.16, 0.15))
		batch.add_box(Vector3(0, 0, -0.14), Vector3(0.28, 0.12, 0.04), Color(0.62, 0.16, 0.15))
	_visual = Palette.make_batch_node(batch, "ItemVisual")
	add_child(_visual)
	global_position.y = IslandTerrain.height_at(global_position.x, global_position.z) + 0.35


func interact(player: Node3D) -> bool:
	if not super.interact(player):
		return false
	if item_id == &"pistol":
		var weapons := get_tree().get_first_node_in_group("weapon_system")
		if weapons != null and weapons.has_method("unlock_weapon"):
			weapons.call("unlock_weapon", &"pistol", 24)
	elif is_ammo:
		GameState.add_ammo(item_id, amount)
	else:
		GameState.add_item(item_id, amount)
	AudioManager.play_sfx(&"pickup")
	if _visual != null:
		_visual.visible = false
	monitoring = false
	return true
