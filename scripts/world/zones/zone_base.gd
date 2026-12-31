extends Node3D
class_name ZoneBase
## Base script for island zone scenes (scenes/world/zones/).
## Populates deterministic geometry and interactables when streamed in by
## ZoneManager. Zone ids must match IslandLayout.ZONE_RECTS keys.

@export var zone_id: StringName = &""


func _ready() -> void:
	if zone_id == &"":
		push_warning("Zone scene %s has no zone_id assigned." % name)
		return
	if not IslandLayout.ZONE_RECTS.has(zone_id):
		push_warning("Zone id %s is not defined in IslandLayout." % String(zone_id))
		return
	ZoneBuilder.populate(self, zone_id)
	add_to_group("scalable_foliage")
	PerformanceManager.quality_changed.connect(_on_quality_changed)


func apply_quality(_preset: Dictionary) -> void:
	ZoneBuilder._apply_detail_visibility(self)


func _on_quality_changed(_quality: int) -> void:
	apply_quality(PerformanceManager.current)
