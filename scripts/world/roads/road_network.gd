extends Node3D
## Builds the connected road network (main 6 m, secondary 3-4 m) from
## IslandLayout as a single vertex-colored mesh for minimal draw calls.

func _ready() -> void:
	_build_roads()


func _build_roads() -> void:
	var batch := MeshBatch.new()
	for road in IslandLayout.ROADS:
		var points: Array = road["points"]
		var width := float(road["width"]) * 0.5
		var dirt := bool(road["dirt"])
		var base_color: Color = Palette.DIRT_ROAD if dirt else Palette.ASPHALT
		for i in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			var delta := b - a
			var length := delta.length()
			if length < 0.01:
				continue
			var dir := delta / length
			var perp := Vector2(-dir.y, dir.x)
			var steps := maxi(2, int(ceil(length / 8.0)))
			for s in range(steps):
				var t0 := float(s) / float(steps)
				var t1 := float(s + 1) / float(steps)
				var p0 := a + delta * t0
				var p1 := a + delta * t1
				var l0 := p0 + perp * width
				var r0 := p0 - perp * width
				var l1 := p1 + perp * width
				var r1 := p1 - perp * width
				var shade := 0.90 + 0.10 * IslandTerrain.value_noise(p0.x * 0.05, p0.y * 0.05)
				var col := Color(base_color.r * shade, base_color.g * shade, base_color.b * shade)
				var y_l0 := IslandTerrain.height_at(l0.x, l0.y) + 0.08
				var y_r0 := IslandTerrain.height_at(r0.x, r0.y) + 0.08
				var y_l1 := IslandTerrain.height_at(l1.x, l1.y) + 0.08
				var y_r1 := IslandTerrain.height_at(r1.x, r1.y) + 0.08
				batch.add_quad(
					Vector3(l0.x, y_l0, l0.y),
					Vector3(l1.x, y_l1, l1.y),
					Vector3(r1.x, y_r1, r1.y),
					Vector3(r0.x, y_r0, r0.y),
					col
				)
				# Weathered shoulder strips.
				var shoulder := 0.45
				for side in [-1.0, 1.0]:
					var e0: Vector2 = p0 + perp * width * side
					var e1: Vector2 = p1 + perp * width * side
					var o0: Vector2 = p0 + perp * (width + shoulder) * side
					var o1: Vector2 = p1 + perp * (width + shoulder) * side
					var sc := Color(col.r * 0.82, col.g * 0.78, col.b * 0.70)
					var pts := [
						Vector3(e0.x, IslandTerrain.height_at(e0.x, e0.y) + 0.06, e0.y),
						Vector3(e1.x, IslandTerrain.height_at(e1.x, e1.y) + 0.06, e1.y),
						Vector3(o1.x, IslandTerrain.height_at(o1.x, o1.y) + 0.04, o1.y),
						Vector3(o0.x, IslandTerrain.height_at(o0.x, o0.y) + 0.04, o0.y),
					]
					if side > 0.0:
						batch.add_quad(pts[0], pts[1], pts[2], pts[3], sc)
					else:
						batch.add_quad(pts[3], pts[2], pts[1], pts[0], sc)
	add_child(Palette.make_batch_node(batch, "RoadSurfaces"))
