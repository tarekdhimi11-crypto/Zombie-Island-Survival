class_name PropFactory
extends RefCounted
## Batched props in the shared comic-art palette: trees (8-18 m), rocks,
## abandoned cars, streetlights, barriers, quarantine signs, boats, debris.

static func add_pine(batch: MeshBatch, pos: Vector3, height: float, seed: float) -> void:
	var trunk_h := height * 0.36
	batch.add_cylinder(pos + Vector3(0, trunk_h * 0.5, 0), 0.24, 0.16, trunk_h, Palette.TRUNK, 6)
	var foliage := Palette.FOLIAGE_PINE.lerp(Palette.FOLIAGE_DRY, fmod(seed, 0.35))
	var tiers := 4
	for i in range(tiers):
		var t := float(i) / float(tiers)
		var cone_h := height * 0.34
		var radius := height * 0.20 * (1.0 - t * 0.55)
		batch.add_cone(
			pos + Vector3(0, trunk_h + height * 0.14 + t * height * 0.46, 0),
			radius, cone_h, foliage * (0.9 + 0.1 * t), 7, seed + float(i)
		)


static func add_broadleaf(batch: MeshBatch, pos: Vector3, height: float, seed: float) -> void:
	var trunk_h := height * 0.48
	batch.add_cylinder(pos + Vector3(0, trunk_h * 0.5, 0), 0.30, 0.20, trunk_h, Palette.TRUNK, 6)
	var foliage := Palette.FOLIAGE_BROAD.lerp(Palette.FOLIAGE_DRY, fmod(seed, 0.4))
	var crown_y := pos.y + trunk_h + height * 0.16
	for i in range(5):
		var angle := TAU * float(i) / 5.0 + seed
		var offset := Vector3(cos(angle) * height * 0.11, (float(i % 2) - 0.5) * 0.6, sin(angle) * height * 0.11)
		batch.add_cone(pos + Vector3(offset.x, crown_y - pos.y + offset.y, offset.z), height * 0.19, height * 0.30, foliage, 6, angle)
	batch.add_cone(pos + Vector3(0, crown_y - pos.y + height * 0.12, 0), height * 0.24, height * 0.34, foliage * 1.05, 7, seed)


static func add_rock(batch: MeshBatch, pos: Vector3, scale: float, seed: float) -> void:
	var tint := IslandTerrain.ROCK.lerp(IslandTerrain.ROCK_DARK, fmod(seed, 0.5))
	batch.add_cone(pos + Vector3(0, scale * 0.45, 0), scale * 0.9, scale * 0.9, tint, 6, seed)
	batch.add_box(pos + Vector3(scale * 0.25, scale * 0.22, -scale * 0.1), Vector3(scale * 0.8, scale * 0.44, scale * 0.7), tint * 0.85, seed)


static func add_bush(batch: MeshBatch, pos: Vector3, scale: float, seed: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed * 100000.0) + 17
	var tones := [Palette.FOLIAGE_PINE, Palette.FOLIAGE_DRY, Palette.FOLIAGE_BROAD]
	for i in range(4):
		var offset := Vector3(rng.randf_range(-0.5, 0.5) * scale, rng.randf_range(0.2, 0.55) * scale, rng.randf_range(-0.5, 0.5) * scale)
		var tone: Color = tones[i % tones.size()]
		batch.add_cone(pos + offset, rng.randf_range(0.55, 0.95) * scale, rng.randf_range(0.7, 1.15) * scale, tone.darkened(rng.randf_range(0.0, 0.25)), 7, rng.randf_range(0.0, 3.0))


static func add_dead_tree(batch: MeshBatch, pos: Vector3, height: float, seed: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed * 100000.0) + 91
	var trunk_h := height * 0.55
	batch.add_cylinder(pos + Vector3(0, trunk_h * 0.5, 0), 0.20, 0.13, trunk_h, Palette.TRUNK.darkened(0.25), 6)
	for i in range(5):
		var angle := rng.randf_range(0.0, TAU)
		var reach := rng.randf_range(0.8, 1.9)
		var base_y := trunk_h * rng.randf_range(0.55, 0.95)
		var tip := pos + Vector3(cos(angle) * reach, base_y + rng.randf_range(0.7, 1.6), sin(angle) * reach)
		batch.add_cylinder((pos + Vector3(0, base_y, 0) + tip) * 0.5, 0.05, 0.03, pos.distance_to(tip), Palette.TRUNK.darkened(0.3), 5)
	batch.add_cylinder(pos + Vector3(0, trunk_h + height * 0.1, 0), 0.035, 0.02, height * 0.28, Palette.TRUNK.darkened(0.3), 5)


static func add_abandoned_car(batch: MeshBatch, pos: Vector3, rotation: float, rust: float = 0.5) -> void:
	var body := Palette.METAL.lerp(Palette.METAL_RUST, rust)
	var glass := Palette.GLASS_DARK
	batch.add_box(pos + Vector3(0, 0.55, 0), Vector3(1.85, 0.72, 4.3), body, rotation)
	batch.add_box(pos + Vector3(0, 1.16, -0.15), Vector3(1.62, 0.58, 2.15), body * 0.88, rotation)
	batch.add_box(pos + Vector3(0, 1.18, -1.23), Vector3(1.45, 0.44, 0.06), glass, rotation)
	batch.add_box(pos + Vector3(0, 1.18, 0.95), Vector3(1.45, 0.44, 0.06), glass, rotation)
	var basis := Basis(Vector3.UP, rotation)
	for sx in [-0.9, 0.9]:
		for sz in [-1.35, 1.35]:
			var wheel_pos := pos + basis * Vector3(sx, 0.32, sz)
			batch.add_cylinder(wheel_pos, 0.32, 0.32, 0.22, Palette.INK, 8)


static func add_streetlight(batch: MeshBatch, pos: Vector3, tilt: float = 0.0) -> void:
	batch.add_cylinder(pos + Vector3(0, 3.5, 0), 0.11, 0.08, 7.0, Palette.METAL_RUST, 6)
	batch.add_box(pos + Vector3(0.45, 7.0, 0), Vector3(1.0, 0.12, 0.12), Palette.METAL_RUST, tilt)
	batch.add_box(pos + Vector3(0.9, 6.9, 0), Vector3(0.42, 0.18, 0.24), Palette.GLASS_DARK, tilt)


static func add_barrier(batch: MeshBatch, pos: Vector3, rotation: float) -> void:
	batch.add_box(pos + Vector3(0, 0.55, 0), Vector3(2.4, 0.85, 0.28), Palette.PLASTER_DIRTY, rotation)
	for i in range(3):
		batch.add_box(
			pos + Vector3(-0.7 + float(i) * 0.7, 0.55, 0.16),
			Vector3(0.24, 0.7, 0.05),
			Color(0.58, 0.36, 0.16), rotation
		)


static func add_sign(batch: MeshBatch, pos: Vector3, rotation: float, warning: bool = false) -> void:
	batch.add_cylinder(pos + Vector3(0, 1.3, 0), 0.06, 0.06, 2.6, Palette.METAL_RUST, 5)
	var col := Color(0.58, 0.40, 0.15) if warning else Palette.METAL
	batch.add_box(pos + Vector3(0, 2.45, 0), Vector3(1.2, 0.75, 0.08), col, rotation)


static func add_boat(batch: MeshBatch, pos: Vector3, rotation: float) -> void:
	batch.add_box(pos + Vector3(0, 0.45, 0), Vector3(2.2, 0.85, 6.2), Palette.WOOD_MID, rotation)
	batch.add_box(pos + Vector3(0, 0.95, 0.3), Vector3(1.7, 0.3, 3.4), Palette.WOOD_DARK, rotation)
	batch.add_box(pos + Vector3(0, 1.6, 0.8), Vector3(1.4, 1.0, 1.2), Palette.PLASTER_DIRTY, rotation)
	batch.add_cylinder(pos + Vector3(0, 2.4, 0.8), 0.06, 0.06, 1.2, Palette.WOOD_DARK, 5)


static func add_debris(batch: MeshBatch, pos: Vector3, seed: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed * 10000.0)
	for i in range(3):
		var offset := Vector3(rng.randf_range(-1.2, 1.2), 0.14, rng.randf_range(-1.2, 1.2))
		batch.add_box(
			pos + offset,
			Vector3(rng.randf_range(0.25, 0.9), rng.randf_range(0.12, 0.35), rng.randf_range(0.25, 0.8)),
			Palette.WOOD_WEATHERED if i % 2 == 0 else Palette.PLASTER_DIRTY,
			rng.randf_range(0.0, TAU)
		)


static func add_hospital_bed(batch: MeshBatch, pos: Vector3, rotation: float) -> void:
	batch.add_box(pos + Vector3(0, 0.45, 0), Vector3(1.1, 0.35, 2.1), Palette.METAL, rotation)
	batch.add_box(pos + Vector3(0, 0.72, 0), Vector3(1.0, 0.18, 1.95), Palette.MEDICAL_WHITE * 0.8, rotation)
	batch.add_box(pos + Vector3(0, 0.9, -0.85), Vector3(1.0, 0.18, 0.35), Palette.MEDICAL_WHITE, rotation)


static func add_pier(batch: MeshBatch, start: Vector3, direction: Vector2, length: float, width: float) -> void:
	var dir := direction.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var rotation := atan2(dir.x, dir.y)
	var planks := int(length / 1.2)
	for i in range(planks):
		var t := (float(i) + 0.5) * 1.2
		var p := start + Vector3(dir.x * t, 0.0, dir.y * t)
		batch.add_box(p, Vector3(width, 0.2, 1.08), Palette.WOOD_WEATHERED, rotation)
		if i % 6 == 0:
			for side in [-1.0, 1.0]:
				var post := p + Vector3(perp.x * width * 0.45 * side, -1.2, perp.y * width * 0.45 * side)
				batch.add_cylinder(post, 0.16, 0.14, 3.2, Palette.WOOD_DARK, 6)
