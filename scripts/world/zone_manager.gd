extends Node3D
## Streams island zone scenes around the player (load/unload by distance).
##
## Not wired into the main scene yet. It is intended for a separate
## island_root.tscn added alongside the existing prototype; this script does
## not modify main.tscn or replace the working island_map.tscn.
##
## zone_scenes and zone_ids are parallel arrays; each id must match a key in
## IslandLayout.ZONE_RECTS and the zone_id of the matching scene's root.
## Zone scenes use local coordinates; the manager places each root at its
## IslandLayout zone center. Set player_path to the player node when wiring
## the manager into island_root.tscn.

@export var player_path: NodePath
@export_range(50.0, 2000.0, 10.0) var load_distance: float = 450.0
@export_range(50.0, 3000.0, 10.0) var unload_distance: float = 650.0
@export var zone_scenes: Array[PackedScene] = []
@export var zone_ids: Array[StringName] = []

var _loaded_zones: Dictionary = {}  # zone_id -> Node3D
var _player: Node3D = null


func _ready() -> void:
	if zone_scenes.size() != zone_ids.size():
		push_warning("ZoneManager: zone_scenes and zone_ids must have the same size.")
	if player_path != NodePath(""):
		_player = get_node_or_null(player_path) as Node3D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D


func _process(_delta: float) -> void:
	_refresh_zones()


## Loads/unloads zones around the player right now (entry safety: GameRoot
## calls this after spawning so the hero house exists immediately).
func force_refresh() -> void:
	_refresh_zones(true)


func _refresh_zones(load_all: bool = false) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var player_xz := Vector2(_player.global_position.x, _player.global_position.z)
	var loaded_one := false
	var count := mini(zone_scenes.size(), zone_ids.size())
	for index in range(count):
		var scene := zone_scenes[index]
		var zone_id := zone_ids[index]
		if scene == null or zone_id == &"":
			continue
		var distance := player_xz.distance_to(IslandLayout.zone_center(zone_id))
		if _loaded_zones.has(zone_id):
			if distance > unload_distance:
				_unload_zone(zone_id)
		elif distance <= load_distance and (load_all or not loaded_one):
			# One zone build per frame while travelling: building every
			# in-range zone synchronously in one _process was the main
			# travel hitch. Entry still loads everything (force_refresh).
			loaded_one = true
			_load_zone(scene, zone_id)


func is_zone_loaded(zone_id: StringName) -> bool:
	return _loaded_zones.has(zone_id)


func _load_zone(scene: PackedScene, zone_id: StringName) -> void:
	var zone := scene.instantiate() as Node3D
	if zone == null:
		push_warning("ZoneManager: scene for %s did not instantiate a Node3D." % String(zone_id))
		return
	var center := IslandLayout.zone_center(zone_id)
	zone.position = Vector3(center.x, 0.0, center.y)
	add_child(zone)
	_loaded_zones[zone_id] = zone


func _unload_zone(zone_id: StringName) -> void:
	var zone := _loaded_zones[zone_id] as Node3D
	_loaded_zones.erase(zone_id)
	if is_instance_valid(zone):
		zone.queue_free()
