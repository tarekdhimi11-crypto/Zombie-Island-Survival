class_name StoryTrigger
extends Area3D
## Radius trigger that notifies StoryDirector when the player enters a beat.

@export var trigger_id: StringName = &""
@export var radius: float = 3.0
@export var once: bool = true

var _fired: bool = false


func _ready() -> void:
	add_to_group("story_triggers")
	monitoring = true
	monitorable = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	add_child(shape)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _fired or trigger_id == &"":
		return
	if body.is_in_group("player"):
		_fired = true
		var director := get_tree().get_first_node_in_group("story_director")
		if director != null and director.has_method("on_story_trigger"):
			director.on_story_trigger(trigger_id)
		if once:
			set_deferred("monitoring", false)
