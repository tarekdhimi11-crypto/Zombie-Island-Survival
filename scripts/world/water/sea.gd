extends Node3D
## Single large sea plane surrounding the island (sea level Y = 0).

func _ready() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(9000.0, 7500.0)
	var visual := MeshInstance3D.new()
	visual.name = "SeaSurface"
	visual.mesh = mesh
	visual.position.y = IslandLayout.SEA_LEVEL
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.09, 0.16, 0.19)
	material.roughness = 0.42
	material.metallic = 0.08
	visual.material_override = material
	add_child(visual)
