class_name CharacterRig
extends Node3D
## Articulated, low-poly comic-style character rig built from an appearance.
## Shared by story NPCs and zombies so the visual identity stays unified.

@export var appearance: CharacterAppearance

var animation_player: AnimationPlayer
var _rig: Node3D
var _torso: Node3D
var _head: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_eye: MeshInstance3D = null
var _right_eye: MeshInstance3D = null
var locked_pose: StringName = &""


func _ready() -> void:
	if appearance == null:
		appearance = CharacterAppearance.new()
	_build_rig()
	_build_animations()
	if animation_player.has_animation(&"idle"):
		animation_player.play(&"idle")


func set_appearance(value: CharacterAppearance) -> void:
	appearance = value
	if is_node_ready():
		for child in get_children():
			remove_child(child)
			child.free()
		animation_player = null
		_build_rig()
		_build_animations()


func play_state(state: StringName, force: bool = false) -> void:
	if locked_pose != &"" and not force and state != locked_pose:
		return
	if animation_player == null or not animation_player.has_animation(state):
		return
	if animation_player.current_animation != state or not animation_player.is_playing():
		animation_player.play(state, 0.18)


func play_once(state: StringName) -> void:
	if locked_pose != &"":
		return
	if animation_player != null and animation_player.has_animation(state):
		animation_player.play(state, 0.05)


func set_locked_pose(state: StringName) -> void:
	locked_pose = state
	play_state(state, true)


func clear_locked_pose() -> void:
	locked_pose = &""
	play_state(&"idle", true)


func _part(parent: Node3D, part_name: String, draw: Callable) -> MeshInstance3D:
	var batch := MeshBatch.new()
	draw.call(batch)
	var node := Palette.make_batch_node(batch, part_name)
	parent.add_child(node)
	return node.get_node("Geometry") as MeshInstance3D


func _build_rig() -> void:
	var a := appearance
	_rig = Node3D.new()
	_rig.name = "Rig"
	_rig.scale = Vector3.ONE * a.height_scale
	add_child(_rig)

	_torso = Node3D.new()
	_torso.name = "Torso"
	_torso.position = Vector3(0, 1.04, 0)
	_rig.add_child(_torso)
	_part(_torso, "BodyMesh", func(b: MeshBatch) -> void:
		b.add_box(Vector3(0, 0.14, 0), Vector3(0.50, 0.72, 0.28), a.jacket)
		b.add_box(Vector3(0, 0.16, -0.15), Vector3(0.34, 0.58, 0.03), a.jacket_accent)
		if a.hair_style == &"ragged":
			# Torn clothing and old wound stains for the infected.
			b.add_box(Vector3(-0.14, 0.18, -0.17), Vector3(0.16, 0.22, 0.02), Color(0.16, 0.10, 0.08))
			b.add_box(Vector3(0.17, 0.02, -0.17), Vector3(0.12, 0.30, 0.02), Color(0.22, 0.09, 0.08))
			b.add_box(Vector3(0.05, -0.12, -0.17), Vector3(0.20, 0.10, 0.02), Color(0.13, 0.11, 0.09))
			b.add_box(Vector3(-0.28, 0.30, -0.05), Vector3(0.05, 0.26, 0.18), Color(0.15, 0.11, 0.09))
		b.add_box(Vector3(0, -0.24, 0), Vector3(0.48, 0.10, 0.28), Palette.WOOD_DARK)
		b.add_box(Vector3(0, 0.46, -0.10), Vector3(0.30, 0.10, 0.10), a.jacket_accent)
		b.add_box(Vector3(-0.16, 0.30, -0.155), Vector3(0.13, 0.14, 0.02), a.jacket_accent)
		b.add_box(Vector3(-0.28, 0.44, 0), Vector3(0.14, 0.10, 0.30), a.jacket_accent)
		b.add_box(Vector3(0.28, 0.44, 0), Vector3(0.14, 0.10, 0.30), a.jacket_accent)
		if a.accessory == &"backpack":
			b.add_box(Vector3(0, 0.14, 0.21), Vector3(0.38, 0.50, 0.18), Palette.WOOD_MID)
		if a.accessory == &"hood":
			b.add_box(Vector3(0, 0.44, 0.10), Vector3(0.42, 0.22, 0.24), a.jacket_accent)
	)

	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 0.56, 0)
	_torso.add_child(_head)
	_part(_head, "HeadMesh", func(b: MeshBatch) -> void:
		b.add_box(Vector3(0, 0.08, 0), Vector3(0.29, 0.32, 0.27), a.skin)
		b.add_box(Vector3(0, 0.24, 0.02), Vector3(0.31, 0.11, 0.29), a.hair)
		b.add_box(Vector3(0, -0.05, -0.16), Vector3(0.06, 0.07, 0.05), a.skin)
		b.add_box(Vector3(0, -0.115, -0.06), Vector3(0.25, 0.09, 0.24), a.skin.darkened(0.06))
		if a.stubble:
			b.add_box(Vector3(0, -0.09, -0.155), Vector3(0.24, 0.06, 0.02), a.hair)
		if a.freckles:
			for fx in [-0.07, -0.02, 0.04, 0.08]:
				b.add_box(Vector3(fx, 0.02, -0.156), Vector3(0.015, 0.015, 0.01), Color(0.45, 0.28, 0.20))
		match a.hair_style:
			&"wavy":
				b.add_box(Vector3(0, 0.30, -0.09), Vector3(0.36, 0.09, 0.16), a.hair)
				b.add_box(Vector3(-0.16, 0.14, 0.02), Vector3(0.08, 0.26, 0.20), a.hair)
				b.add_box(Vector3(0.16, 0.14, 0.02), Vector3(0.08, 0.26, 0.20), a.hair)
			&"ponytail":
				b.add_box(Vector3(0, 0.22, 0.20), Vector3(0.12, 0.36, 0.12), a.hair)
				b.add_box(Vector3(0, 0.03, 0.19), Vector3(0.10, 0.08, 0.10), Palette.PENDANT_GOLD)
			&"long":
				b.add_box(Vector3(-0.15, -0.06, 0.08), Vector3(0.09, 0.42, 0.16), a.hair)
				b.add_box(Vector3(0.15, -0.06, 0.08), Vector3(0.09, 0.42, 0.16), a.hair)
			&"ragged":
				b.add_box(Vector3(0, 0.30, -0.05), Vector3(0.30, 0.06, 0.22), a.hair)
				b.add_box(Vector3(0.13, 0.20, 0.06), Vector3(0.13, 0.10, 0.16), Color(0.30, 0.12, 0.10))
		if a.accessory == &"pendant":
			# Distinctive gold necklace worn by the child (continuity anchor).
			b.add_box(Vector3(0, -0.11, -0.16), Vector3(0.04, 0.06, 0.02), Palette.PENDANT_GOLD)
		if a.accessory == &"surgical":
			b.add_box(Vector3(0, 0.0, -0.17), Vector3(0.26, 0.12, 0.03), Palette.MEDICAL_WHITE * 0.8)
	)
	_left_eye = _part(_head, "LeftEye", func(b: MeshBatch) -> void:
		b.add_box(Vector3.ZERO, Vector3(0.062, 0.052, 0.014), Color(0.92, 0.90, 0.84))
		b.add_box(Vector3(0, 0, -0.006), Vector3(0.045, 0.038, 0.02), a.eye_color)
	)
	_left_eye.position = Vector3(-0.075, 0.10, -0.158)
	_right_eye = _part(_head, "RightEye", func(b: MeshBatch) -> void:
		b.add_box(Vector3.ZERO, Vector3(0.062, 0.052, 0.014), Color(0.92, 0.90, 0.84))
		b.add_box(Vector3(0, 0, -0.006), Vector3(0.045, 0.038, 0.02), a.eye_color)
	)
	_right_eye.position = Vector3(0.075, 0.10, -0.158)
	_part(_head, "LeftBrow", func(b: MeshBatch) -> void:
		b.add_box(Vector3.ZERO, Vector3(0.075, 0.022, 0.02), a.hair.darkened(0.35))
	)
	_part(_head, "RightBrow", func(b: MeshBatch) -> void:
		b.add_box(Vector3.ZERO, Vector3(0.075, 0.022, 0.02), a.hair.darkened(0.35))
	)
	var left_brow := _head.get_node("LeftBrow") as Node3D
	if left_brow != null:
		left_brow.position = Vector3(-0.075, 0.165, -0.152)
	var right_brow := _head.get_node("RightBrow") as Node3D
	if right_brow != null:
		right_brow.position = Vector3(0.075, 0.165, -0.152)
	_part(_head, "Mouth", func(b: MeshBatch) -> void:
		b.add_box(Vector3.ZERO, Vector3(0.085, 0.02, 0.018), Color(0.16, 0.10, 0.09))
	)
	var mouth := _head.get_node("Mouth") as Node3D
	if mouth != null:
		mouth.position = Vector3(0, -0.045, -0.158)
	_part(_head, "Ears", func(b: MeshBatch) -> void:
		b.add_box(Vector3(-0.165, 0.02, 0.0), Vector3(0.035, 0.08, 0.06), a.skin)
		b.add_box(Vector3(0.165, 0.02, 0.0), Vector3(0.035, 0.08, 0.06), a.skin)
	)

	_left_arm = _make_limb(_torso, "LeftArm", -0.31, 0.38, a.jacket, a.skin)
	_right_arm = _make_limb(_torso, "RightArm", 0.31, 0.38, a.jacket, a.skin)
	_left_leg = _make_limb(_rig, "LeftLeg", -0.13, 0.78, a.pants, a.boots)
	_right_leg = _make_limb(_rig, "RightLeg", 0.13, 0.78, a.pants, a.boots)

	if a.decayed:
		# Asymmetric infected silhouette: one arm hangs longer and the head
		# cocks to one side. Applied to mesh holders so the animation
		# tracks on the pivots are unaffected.
		var left_arm_mesh := _left_arm.get_node_or_null("LimbMesh") as Node3D
		if left_arm_mesh != null:
			left_arm_mesh.scale.y = 1.08
		var right_arm_mesh := _right_arm.get_node_or_null("LimbMesh") as Node3D
		if right_arm_mesh != null:
			right_arm_mesh.scale.y = 0.94
		var head_mesh := _head.get_node_or_null("HeadMesh") as Node3D
		if head_mesh != null:
			head_mesh.rotation.z = 0.15

	animation_player = AnimationPlayer.new()
	animation_player.name = "AnimationPlayer"
	animation_player.root_node = NodePath("../Rig")
	var library := AnimationLibrary.new()
	animation_player.add_animation_library(&"", library)
	add_child(animation_player)


func _make_limb(parent: Node3D, limb_name: String, x: float, y: float, cloth: Color, end_color: Color) -> Node3D:
	var node := Node3D.new()
	node.name = limb_name
	node.position = Vector3(x, y, 0)
	parent.add_child(node)
	_part(node, "LimbMesh", func(b: MeshBatch) -> void:
		b.add_box(Vector3(0, -0.23, 0), Vector3(0.125, 0.46, 0.125), cloth)
		b.add_box(Vector3(0, -0.49, -0.04), Vector3(0.115, 0.13, 0.19), end_color)
	)
	return node


func _build_animations() -> void:
	_create_anim(&"idle", 2.0, true, {
		"Torso:position:y": [1.04, 1.055, 1.04],
		"LeftArm:rotation:x": [0.05, -0.04, 0.05],
		"RightArm:rotation:x": [-0.04, 0.05, -0.04],
	})
	_create_anim(&"walk", 0.9, true, {
		"LeftLeg:rotation:x": [0.55, 0.0, -0.55, 0.0, 0.55],
		"RightLeg:rotation:x": [-0.55, 0.0, 0.55, 0.0, -0.55],
		"LeftArm:rotation:x": [-0.45, 0.0, 0.45, 0.0, -0.45],
		"RightArm:rotation:x": [0.45, 0.0, -0.45, 0.0, 0.45],
		"Torso:position:y": [1.04, 1.08, 1.04, 1.08, 1.04],
	})
	_create_anim(&"run", 0.62, true, {
		"LeftLeg:rotation:x": [0.85, 0.0, -0.85, 0.0, 0.85],
		"RightLeg:rotation:x": [-0.85, 0.0, 0.85, 0.0, -0.85],
		"LeftArm:rotation:x": [-0.8, 0.0, 0.8, 0.0, -0.8],
		"RightArm:rotation:x": [0.8, 0.0, -0.8, 0.0, 0.8],
		"Torso:position:y": [1.04, 1.12, 1.04, 1.12, 1.04],
		"Torso:rotation:x": [0.12, 0.12, 0.12, 0.12, 0.12],
	})
	_create_anim(&"scared", 1.0, true, {
		"LeftArm:rotation:x": [-0.9, -0.85, -0.9],
		"RightArm:rotation:x": [-0.9, -0.85, -0.9],
		"Torso:rotation:x": [0.18, 0.22, 0.18],
	})
	_create_anim(&"attack", 0.55, false, {
		"RightArm:rotation:x": [0.0, -1.5, 0.5, 0.0],
		"Torso:rotation:x": [0.0, 0.2, -0.1, 0.0],
	})
	_create_anim(&"hit", 0.35, false, {
		"Torso:rotation:x": [0.0, -0.35, 0.0],
	})
	_create_anim(&"die", 0.9, false, {
		"Torso:rotation:x": [0.0, -0.8, -1.5],
		"Torso:position:y": [1.04, 0.65, 0.35],
		"LeftArm:rotation:x": [0.0, 0.6, 1.1],
		"RightArm:rotation:x": [0.0, 0.5, 1.0],
	})


	_create_anim(&"hug", 0.95, false, {
		"Torso:position:y": [1.04, 1.0, 1.02, 1.04],
		"Torso:rotation:x": [0.0, 0.18, 0.12, 0.0],
		"LeftArm:rotation:x": [0.05, -1.2, -1.05, 0.05],
		"RightArm:rotation:x": [-0.04, -1.2, -1.05, -0.04],
		"LeftArm:rotation:z": [0.0, 0.35, 0.3, 0.0],
		"RightArm:rotation:z": [0.0, -0.35, -0.3, 0.0],
	})
	_create_anim(&"lean_rail", 2.4, true, {
		"Torso:position:y": [1.0, 0.995, 1.0],
		"Torso:position:z": [-0.04, -0.05, -0.04],
		"Torso:rotation:x": [0.2, 0.23, 0.2],
		"LeftArm:rotation:x": [-0.9, -0.94, -0.9],
		"RightArm:rotation:x": [-0.9, -0.94, -0.9],
		"Torso/Head:rotation:x": [-0.08, -0.05, -0.08],
	})

func _create_anim(anim_name: StringName, length: float, loop: bool, tracks: Dictionary) -> void:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for path in tracks:
		var values: Array = tracks[path]
		var track := anim.add_track(Animation.TYPE_VALUE)
		var track_path := String(path)
		if track_path.begins_with("LeftArm:") or track_path.begins_with("RightArm:"):
			track_path = "Torso/" + track_path
		anim.track_set_path(track, NodePath(track_path))
		for i in range(values.size()):
			var key_time := length * float(i) / float(maxi(values.size() - 1, 1))
			anim.track_insert_key(track, key_time, values[i])
	var library: AnimationLibrary = animation_player.get_animation_library(&"")
	library.add_animation(anim_name, anim)
