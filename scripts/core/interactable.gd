class_name Interactable
extends Area3D
## Base class for everything the player can interact with (doors, pickups,
## searchable containers, story props). Emits a prompt for the HUD.

signal interacted(interactable: Interactable)

@export var display_name: String = "Object"
@export var prompt_verb: String = "Interact"
@export var max_distance: float = 3.0
@export var one_shot: bool = false

var consumed: bool = false
var enabled: bool = true


func _ready() -> void:
	add_to_group("interactables")
	monitoring = true
	monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 2.2, 1.6)
	shape.shape = box
	add_child(shape)


func can_interact(_player: Node3D) -> bool:
	return enabled and not consumed


func get_prompt() -> String:
	return "%s  [%s]" % [display_name, prompt_verb]


func interact(player: Node3D) -> bool:
	if not can_interact(player):
		return false
	interacted.emit(self)
	if one_shot:
		consumed = true
	return true
