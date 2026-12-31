class_name MeshBatch
extends RefCounted
## Accumulates vertex-colored low-poly geometry into a single ArrayMesh.
## Lets a whole building or prop cluster render in one draw call while keeping
## the unified comic-book palette and subtle per-face ink shading.

var _vertices: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()
var _indices: PackedInt32Array = PackedInt32Array()


func clear() -> void:
	_vertices.clear()
	_colors.clear()
	_indices.clear()


func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var base := _vertices.size()
	_vertices.append(a)
	_vertices.append(b)
	_vertices.append(c)
	_vertices.append(d)
	for _i in range(4):
		_colors.append(color)
	_indices.append(base)
	_indices.append(base + 1)
	_indices.append(base + 2)
	_indices.append(base)
	_indices.append(base + 2)
	_indices.append(base + 3)


func add_triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var base := _vertices.size()
	_vertices.append(a)
	_vertices.append(b)
	_vertices.append(c)
	for _i in range(3):
		_colors.append(color)
	_indices.append(base)
	_indices.append(base + 1)
	_indices.append(base + 2)


## Axis-aligned box with optional Y rotation and per-face shading.
func add_box(
	center: Vector3,
	size: Vector3,
	color: Color,
	rotation_y: float = 0.0,
	ink_shading: float = 0.38
) -> void:
	var h := size * 0.5
	var corners := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z),
		Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z),
		Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z),
	]
	var basis := Basis(Vector3.UP, rotation_y)
	for i in range(8):
		corners[i] = center + basis * corners[i]
	var faces := [
		[4, 5, 6, 7, 0.88],  # +Z
		[1, 0, 3, 2, 0.70],  # -Z
		[0, 4, 7, 3, 0.78],  # -X
		[5, 1, 2, 6, 0.84],  # +X
		[3, 7, 6, 2, 1.0],   # +Y
		[0, 1, 5, 4, 0.58],  # -Y
	]
	for face in faces:
		var shade: float = lerpf(1.0, float(face[4]), ink_shading)
		add_quad(
			corners[int(face[0])], corners[int(face[1])],
			corners[int(face[2])], corners[int(face[3])],
			Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		)


## Prism/diamond roof suitable for houses and village huts.
func add_gable_roof(
	center: Vector3,
	width: float,
	depth: float,
	ridge_height: float,
	color: Color,
	rotation_y: float = 0.0
) -> void:
	var basis := Basis(Vector3.UP, rotation_y)
	var hw := width * 0.5
	var hd := depth * 0.5
	var a := center + basis * Vector3(-hw, 0.0, -hd)
	var b := center + basis * Vector3(hw, 0.0, -hd)
	var c := center + basis * Vector3(hw, 0.0, hd)
	var d := center + basis * Vector3(-hw, 0.0, hd)
	var r1 := center + basis * Vector3(0.0, ridge_height, -hd)
	var r2 := center + basis * Vector3(0.0, ridge_height, hd)
	add_quad(a, d, r2, r1, color * 0.96)
	add_quad(c, b, r1, r2, color * 0.78)
	add_triangle(a, r1, b, color * 0.82)
	add_triangle(d, c, r2, color * 0.68)


## Flat cylinder (tree trunks, barrels, poles) with optional taper.
func add_cylinder(
	center: Vector3,
	radius_bottom: float,
	radius_top: float,
	height: float,
	color: Color,
	sides: int = 7
) -> void:
	var bottom_y := center.y - height * 0.5
	var top_y := center.y + height * 0.5
	for i in range(sides):
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var shade := 0.84 + 0.16 * cos(a0 - 0.6)
		var face_color := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		var p0 := Vector3(cos(a0) * radius_bottom, bottom_y, sin(a0) * radius_bottom) + Vector3(center.x, 0.0, center.z)
		var p1 := Vector3(cos(a1) * radius_bottom, bottom_y, sin(a1) * radius_bottom) + Vector3(center.x, 0.0, center.z)
		var p2 := Vector3(cos(a1) * radius_top, top_y, sin(a1) * radius_top) + Vector3(center.x, 0.0, center.z)
		var p3 := Vector3(cos(a0) * radius_top, top_y, sin(a0) * radius_top) + Vector3(center.x, 0.0, center.z)
		add_quad(p1, p0, p3, p2, face_color)
		add_triangle(
			Vector3(center.x, top_y, center.z), p2, p3,
			Color(color.r * 1.05, color.g * 1.05, color.b * 1.05, color.a)
		)


## Cone or layered foliage crown.
func add_cone(
	center: Vector3,
	radius: float,
	height: float,
	color: Color,
	sides: int = 7,
	rotation: float = 0.0
) -> void:
	var tip := center + Vector3(0.0, height * 0.5, 0.0)
	for i in range(sides):
		var a0 := TAU * float(i) / float(sides) + rotation
		var a1 := TAU * float(i + 1) / float(sides) + rotation
		var shade := 0.8 + 0.2 * cos(a0 - 0.5)
		var p0 := center + Vector3(cos(a0) * radius, -height * 0.5, sin(a0) * radius)
		var p1 := center + Vector3(cos(a1) * radius, -height * 0.5, sin(a1) * radius)
		add_triangle(p1, p0, tip, Color(color.r * shade, color.g * shade, color.b * shade, color.a))


func vertex_count() -> int:
	return _vertices.size()


func build() -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(_vertices.size())
	var counts := PackedInt32Array()
	counts.resize(_vertices.size())
	for i in range(_indices.size() / 3):
		var i0 := _indices[i * 3]
		var i1 := _indices[i * 3 + 1]
		var i2 := _indices[i * 3 + 2]
		var face_normal := (_vertices[i1] - _vertices[i0]).cross(
			_vertices[i2] - _vertices[i0]
		).normalized()
		for idx in [i0, i1, i2]:
			normals[idx] = normals[idx] + face_normal
			counts[idx] = counts[idx] + 1
	for i in range(normals.size()):
		if counts[i] > 0:
			normals[i] = (normals[i] / float(counts[i])).normalized()
		else:
			normals[i] = Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	if _vertices.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
