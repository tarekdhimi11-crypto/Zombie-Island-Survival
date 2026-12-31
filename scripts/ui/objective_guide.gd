extends Node3D
## Story route guidance: a golden light pillar + floating distance label at
## the current story objective, visible across the island (through walls),
## so the player always knows which way to go next.

var _pillar: MeshInstance3D
var _label: Label3D
var _timer := 0.0


func _ready() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.1
	mesh.bottom_radius = 1.6
	mesh.height = 70.0
	mesh.radial_segments = 12
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.80, 0.35, 0.26)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	_pillar = MeshInstance3D.new()
	_pillar.name = "ObjectivePillar"
	_pillar.mesh = mesh
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pillar)

	_label = Label3D.new()
	_label.name = "ObjectiveLabel"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.pixel_size = 0.02
	_label.font_size = 96
	_label.modulate = Color(1.0, 0.85, 0.45)
	_label.outline_size = 14
	_label.outline_modulate = Color(0.08, 0.06, 0.02, 0.9)
	add_child(_label)
	_refresh()


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= 0.25:
		_timer = 0.0
		_refresh()


func _current_target() -> Dictionary:
	if not GameState.get_flag(&"cinematic_two_years_seen"):
		return {"name": "الشرفة", "pos": IslandLayout.BALCONY_POS}
	if not GameState.get_flag(&"bridge_collapsed"):
		return {"name": "الجسر", "pos": IslandLayout.BRIDGE_CENTER}
	if not GameState.get_flag(&"weapon_gift_received"):
		return {"name": "طريق القرية", "pos": IslandLayout.BRIDGE_CENTER}
	if not GameState.get_flag(&"child_following"):
		return {"name": "الأم والطفل", "pos": IslandLayout.MOTHER_CHILD_HOUSE}
	if not GameState.get_flag(&"friend_rescued"):
		return {"name": "موقع الإنقاذ", "pos": IslandLayout.SUV_RESCUE_POS}
	if not GameState.get_flag(&"final_reunion"):
		return {"name": "الصديق", "pos": IslandLayout.SUV_RESCUE_POS}
	if not GameState.get_flag(&"boat_departure"):
		return {"name": "الميناء والقارب", "pos": IslandLayout.HARBOR_BOAT}
	return {}


func _refresh() -> void:
	if _pillar == null or _label == null:
		return
	var target := _current_target()
	if target.is_empty():
		_pillar.visible = false
		_label.visible = false
		return
	var pos2: Vector2 = target["pos"]
	var y := IslandTerrain.height_at(pos2.x, pos2.y)
	_pillar.visible = true
	_label.visible = true
	_pillar.position = Vector3(pos2.x, y + 35.0, pos2.y)
	_label.position = Vector3(pos2.x, y + 78.0, pos2.y)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var dist_text := ""
	if player != null:
		var d := Vector2(player.global_position.x - pos2.x, player.global_position.z - pos2.y).length()
		dist_text = "\n%d م" % int(round(d))
	_label.text = "%s%s" % [String(target["name"]), dist_text]
