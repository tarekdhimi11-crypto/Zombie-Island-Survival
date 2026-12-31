class_name SearchContainer
extends Interactable
## Searchable interior furniture (cabinets, shelves, crates, lockers).

@export var loot_item: StringName = &"scrap"
@export var loot_amount: int = 2
@export var loot_ammo: StringName = &""
@export var loot_ammo_amount: int = 0

var _lid: Node3D = null


func _ready() -> void:
	super._ready()
	one_shot = true
	display_name = "Cabinet"
	prompt_verb = "Search"
	var batch := MeshBatch.new()
	batch.add_box(Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 0.55), Palette.WOOD_DARK)
	batch.add_box(Vector3(0, 0.55, -0.29), Vector3(0.9, 0.95, 0.04), Palette.WOOD_WEATHERED)
	add_child(Palette.make_batch_node(batch, "ContainerBody"))
	_lid = Node3D.new()
	_lid.position = Vector3(0, 1.1, 0.26)
	add_child(_lid)
	var lid_batch := MeshBatch.new()
	lid_batch.add_box(Vector3(0, 0.0, -0.26), Vector3(1.02, 0.08, 0.56), Palette.WOOD_MID)
	_lid.add_child(Palette.make_batch_node(lid_batch, "Lid"))


func interact(player: Node3D) -> bool:
	if not super.interact(player):
		return false
	if loot_ammo != &"" and loot_ammo_amount > 0:
		GameState.add_ammo(loot_ammo, loot_ammo_amount)
	if loot_item != &"" and loot_amount > 0:
		GameState.add_item(loot_item, loot_amount)
	AudioManager.play_sfx(&"door")
	if _lid != null:
		_lid.rotation.x = -1.1
	return true
