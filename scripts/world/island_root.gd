extends Node3D
## Connected island root: terrain streaming, road network, sea, persistent
## bridge, zone streaming, and AI zombies. One continuous world, no level loads.

@onready var terrain: Node3D = $TerrainTiles
@onready var zone_manager: Node3D = $ZoneManager
@onready var bridge: Node3D = $Bridge


func _ready() -> void:
	zone_manager.load_distance = 680.0
	zone_manager.unload_distance = 920.0
	# Ensure all ten zone scenes are wired even if the scene arrays were edited.
	var expected := IslandLayout.all_zone_ids()
	var scenes: Array[PackedScene] = []
	for zone_id in expected:
		var path := "res://scenes/world/zones/%s.tscn" % String(zone_id)
		scenes.append(load(path) as PackedScene)
	zone_manager.zone_scenes = scenes
	zone_manager.zone_ids = expected
	add_to_group("island_root")


func get_bridge() -> Node3D:
	return bridge
