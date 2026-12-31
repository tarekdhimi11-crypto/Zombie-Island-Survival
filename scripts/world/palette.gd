class_name Palette
extends RefCounted
## Unified muted, comic-inspired palette and shared materials for the entire
## world, characters, zombies, and props (ART_DIRECTION.md).

const WOOD_DARK := Color(0.19, 0.15, 0.12)
const WOOD_MID := Color(0.29, 0.22, 0.16)
const WOOD_WEATHERED := Color(0.36, 0.32, 0.26)
const PLASTER := Color(0.54, 0.49, 0.40)
const PLASTER_DIRTY := Color(0.41, 0.38, 0.32)
const BRICK := Color(0.46, 0.27, 0.21)
const ROOF_RUST := Color(0.28, 0.19, 0.15)
const ROOF_SLATE := Color(0.18, 0.20, 0.21)
const ASPHALT := Color(0.31, 0.30, 0.27)
const DIRT_ROAD := Color(0.46, 0.38, 0.27)
const METAL := Color(0.24, 0.26, 0.26)
const METAL_RUST := Color(0.32, 0.22, 0.16)
const GLASS_DARK := Color(0.08, 0.12, 0.13)
const FOLIAGE_PINE := Color(0.17, 0.30, 0.21)
const FOLIAGE_BROAD := Color(0.29, 0.41, 0.23)
const FOLIAGE_DRY := Color(0.42, 0.39, 0.23)
const TRUNK := Color(0.17, 0.13, 0.10)
const INK := Color(0.06, 0.07, 0.08)
const SKIN := Color(0.58, 0.43, 0.33)
const SKIN_PALE := Color(0.50, 0.51, 0.43)
const ZOMBIE_CLOTH := Color(0.24, 0.24, 0.21)
const PENDANT_GOLD := Color(0.78, 0.62, 0.28)
const MEDICAL_WHITE := Color(0.62, 0.62, 0.59)
const MEDICAL_TEAL := Color(0.18, 0.33, 0.33)

static var _terrain_material: StandardMaterial3D = null
static var _vertex_material: StandardMaterial3D = null
static var _outline_material: StandardMaterial3D = null


static func vertex_material() -> StandardMaterial3D:
	if _vertex_material == null:
		_vertex_material = StandardMaterial3D.new()
		_vertex_material.vertex_color_use_as_albedo = true
		_vertex_material.albedo_color = Color.WHITE
		_vertex_material.roughness = 0.94
		_vertex_material.metallic = 0.0
		_vertex_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_vertex_material.cull_mode = BaseMaterial3D.CULL_BACK
	return _vertex_material


## Terrain-only material: identical look, but renders both faces. The
## heightfield must never be invisible from the player's viewpoint (a
## winding/culling mismatch made the ground transparent from above,
## showing the colored sea/underside beneath it).
static func terrain_material() -> StandardMaterial3D:
	if _terrain_material == null:
		_terrain_material = StandardMaterial3D.new()
		_terrain_material.vertex_color_use_as_albedo = true
		_terrain_material.albedo_color = Color.WHITE
		_terrain_material.roughness = 0.94
		_terrain_material.metallic = 0.0
		_terrain_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_terrain_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _terrain_material


static func outline_material() -> StandardMaterial3D:
	if _outline_material == null:
		_outline_material = StandardMaterial3D.new()
		_outline_material.vertex_color_use_as_albedo = false
		_outline_material.albedo_color = INK
		_outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline_material.cull_mode = BaseMaterial3D.CULL_FRONT
	return _outline_material


static func make_batch_node(batch: MeshBatch, name: String, with_outline: bool = false) -> Node3D:
	var holder := Node3D.new()
	holder.name = name
	var mesh := batch.build()
	var visual := MeshInstance3D.new()
	visual.name = "Geometry"
	visual.mesh = mesh
	visual.material_override = vertex_material()
	holder.add_child(visual)
	if with_outline:
		var outline := MeshInstance3D.new()
		outline.name = "InkOutline"
		outline.mesh = mesh
		outline.material_override = outline_material()
		outline.scale = Vector3.ONE * 1.012
		holder.add_child(outline)
	return holder
