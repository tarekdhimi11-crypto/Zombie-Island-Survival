extends Node3D
## Spawns and budgets zombies across the connected island.
## Sleeps distant opponents and limits active AI to the mobile performance cap.

const SPAWN_DENSITY := {
	&"zone_01_residential": 7,
	&"zone_02_forest": 10,
	&"zone_03_town": 14,
	&"zone_04_medical": 9,
	&"zone_05_bridge": 4,
	&"zone_06_coastal_village": 7,
	&"zone_07_harbor": 6,
	&"zone_08_mountain": 4,
	&"zone_09_beach": 3,
	&"zone_10_danger": 18,
}

@export var awake_distance: float = 115.0
@export var sleep_distance: float = 175.0

var _zombies: Array[Zombie] = []
var _active_cap: int = 14


func _ready() -> void:
	add_to_group("ai_director")
	PerformanceManager.quality_changed.connect(_on_quality_changed)
	_on_quality_changed(PerformanceManager.quality)
	_spawn_population()
	_activate_near_player()


func apply_quality(preset: Dictionary) -> void:
	_active_cap = int(preset.get("zombie_cap", 14))
	_activate_near_player()


func _on_quality_changed(_quality: int) -> void:
	_active_cap = int(PerformanceManager.get_setting("zombie_cap"))
	_activate_near_player()


func _spawn_population() -> void:
	for zone_id in IslandLayout.ZONE_RECTS:
		var rect: Rect2 = IslandLayout.ZONE_RECTS[zone_id]
		var count := int(SPAWN_DENSITY.get(zone_id, 3))
		var rng := RandomNumberGenerator.new()
		rng.seed = (int(zone_id.hash()) ^ 0x5A3C91) & 0x7FFFFFFF
		for i in range(count):
			var wx := rng.randf_range(rect.position.x + 14.0, rect.end.x - 14.0)
			var wz := rng.randf_range(rect.position.y + 14.0, rect.end.y - 14.0)
			var xz := Vector2(wx, wz)
			# Keep the opening house and the intact bridge deck clear.
			if xz.distance_to(IslandLayout.HERO_HOUSE) < 35.0:
				continue
			if IslandLayout.BRIDGE_DECK_RECT.has_point(xz):
				continue
			var road := IslandLayout.nearest_road(xz)
			# Most stay off the road surface, but many now shamble onto it —
			# an empty island reads as broken, not atmospheric.
			if float(road["distance"]) < float(road["width"]) * 0.5 + 1.5 and rng.randf() > 0.45:
				continue
			var y := IslandTerrain.height_at(wx, wz)
			if y < 0.8:
				continue
			var zombie := _create_zombie(Vector3(wx, y + 0.05, wz), i + count)
			_zombies.append(zombie)
	# Guaranteed early threat: two zombies ~55 m north of the hero house,
	# visible from the balcony and on the first walk north (the 35 m safe
	# ring above keeps the opening beat itself safe).
	for early_pos in [Vector2(-1235.0, 662.0), Vector2(-1162.0, 668.0), Vector2(-1200.0, 650.0)]:
		var ey := IslandTerrain.height_at(early_pos.x, early_pos.y)
		if ey > 0.8:
			_zombies.append(_create_zombie(Vector3(early_pos.x, ey + 0.05, early_pos.y), 77))


func _create_zombie(position: Vector3, variant: int) -> Zombie:
	var zombie := Zombie.new()
	zombie.name = "Zombie_%d" % _zombies.size()
	add_child(zombie)
	zombie.prepare(position, variant)
	zombie.is_active = false
	zombie.visible = false
	return zombie


func _process(delta: float) -> void:
	if GameState.player_node == null:
		return
	if int(round(delta * 60.0)) % 6 != 0:
		return
	_activate_near_player()


func _activate_near_player() -> void:
	if GameState.player_node == null or not is_instance_valid(GameState.player_node):
		return
	var player_pos := GameState.player_node.global_position
	var candidates: Array[Dictionary] = []
	for zombie in _zombies:
		if not is_instance_valid(zombie) or zombie.is_dead:
			continue
		var dist := zombie.global_position.distance_to(player_pos)
		if zombie.is_active:
			if dist > sleep_distance:
				zombie.is_active = false
				zombie.visible = false
				zombie.stop_moving()
			else:
				candidates.append({"distance": dist, "zombie": zombie})
		elif dist <= awake_distance:
			candidates.append({"distance": dist, "zombie": zombie})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["distance"]) < float(b["distance"])
	)
	var active_now := 0
	for entry in candidates:
		var zombie: Zombie = entry["zombie"]
		if not zombie.is_active and active_now < _active_cap:
			zombie.ensure_rig()
			zombie.is_active = true
			zombie.visible = true
		if zombie.is_active:
			active_now += 1


## Gunshots, sprinting, and collapsing structures alert nearby infected.
func broadcast_noise(source: Vector3, radius: float) -> void:
	for zombie in _zombies:
		if is_instance_valid(zombie) and zombie.is_active and not zombie.is_dead:
			zombie.hear_noise(source, radius)


func spawn_horde_around(center: Vector3, count: int, radius: float = 16.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(center.x + center.z * 3.0) & 0x7FFFFFFF
	for i in range(count):
		var angle := TAU * float(i) / float(count) + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(radius * 0.55, radius)
		var wx := center.x + cos(angle) * r
		var wz := center.z + sin(angle) * r
		var zombie := _create_zombie(Vector3(wx, IslandTerrain.height_at(wx, wz) + 0.05, wz), i + 20)
		zombie.ensure_rig()
		zombie.is_active = true
		zombie.visible = true
		_zombies.append(zombie)
		zombie.hear_noise(center, 100.0)


func active_count() -> int:
	var count := 0
	for zombie in _zombies:
		if is_instance_valid(zombie) and zombie.is_active and not zombie.is_dead:
			count += 1
	return count
