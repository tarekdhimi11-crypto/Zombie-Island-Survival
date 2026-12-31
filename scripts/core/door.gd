class_name Door
extends Interactable
## Hinged door that opens/closes with collision and creak audio.

@export var is_open: bool = false
@export var door_width: float = 1.3
@export var door_height: float = 2.3

var _hinge: Node3D = null
var _blocker: StaticBody3D = null
var _target_angle: float = 0.0


func _ready() -> void:
	super._ready()
	display_name = "Door"
	prompt_verb = "Open"
	max_distance = 3.0
	_hinge = Node3D.new()
	_hinge.name = "Hinge"
	add_child(_hinge)
	var batch := MeshBatch.new()
	batch.add_box(
		Vector3(door_width * 0.5, door_height * 0.5, 0.0),
		Vector3(door_width, door_height, 0.09),
		Palette.WOOD_MID
	)
	batch.add_box(
		Vector3(door_width - 0.18, door_height * 0.5, -0.07),
		Vector3(0.06, 0.06, 0.06),
		Palette.METAL
	)
	_hinge.add_child(Palette.make_batch_node(batch, "DoorPanel"))
	_blocker = StaticBody3D.new()
	_blocker.name = "DoorCollision"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(door_width, door_height, 0.2)
	shape.shape = box
	shape.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	_blocker.add_child(shape)
	_hinge.add_child(_blocker)
	_target_angle = -PI * 0.52 if is_open else 0.0
	_hinge.rotation.y = _target_angle
	_blocker.collision_layer = 0 if is_open else 1


func _process(delta: float) -> void:
	if _hinge != null:
		_hinge.rotation.y = lerp_angle(_hinge.rotation.y, _target_angle, 1.0 - exp(-9.0 * delta))


func interact(player: Node3D) -> bool:
	if not super.interact(player):
		return false
	is_open = not is_open
	_target_angle = -PI * 0.52 if is_open else 0.0
	_blocker.collision_layer = 0 if is_open else 1
	prompt_verb = "Close" if is_open else "Open"
	AudioManager.play_sfx(&"door")
	return true
