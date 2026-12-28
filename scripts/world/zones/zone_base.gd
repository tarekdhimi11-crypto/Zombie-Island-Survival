extends Node3D
## Base script for island zone scenes (scenes/world/zones/).
## Zone content (buildings, props, interiors) is added in later implementation
## phases; this script only carries the zone identity used by ZoneManager
## for streaming. Zone ids must match IslandLayout.ZONE_RECTS keys.

@export var zone_id: StringName = &""


func _ready() -> void:
	if zone_id == &"":
		push_warning("Zone scene %s has no zone_id assigned." % name)
	elif not IslandLayout.ZONE_RECTS.has(zone_id):
		push_warning("Zone id %s is not defined in IslandLayout." % String(zone_id))
