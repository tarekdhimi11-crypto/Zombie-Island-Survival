extends Node3D
class_name PlayerCharacterPrototype
## Replaceable low-poly character graybox with control-driven procedural animations.

signal animation_state_changed(animation_name: StringName)

const SHIRT := Color(0.20, 0.28, 0.26)
const PANTS := Color(0.14, 0.18, 0.18)
const SKIN := Color(0.58, 0.42, 0.31)
const HAIR := Color(0.12, 0.10, 0.09)
const LEATHER := Color(0.22, 0.16, 0.12)
const METAL := Color(0.12, 0.14, 0.14)
const RIFLE_BODY := Color(0.17, 0.18, 0.16)

@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _rig: Node3D
var _current_locomotion: StringName = &""
var _current_action: StringName = &""
var _aiming := false


func _ready() -> void:
	_build_rig()
	_build_animations()
	animation_player.animation_finished.connect(_on_animation_finished)
	_set_locomotion(&"idle", false)


func set_movement_state(state: StringName, aiming: bool) -> void:
	_aiming = aiming
	_current_locomotion = state
	if _current_action == &"":
		_set_locomotion(state, aiming)


func play_action(action_name: StringName) -> bool:
	if _current_action != &"" or not animation_player.has_animation(action_name):
		return false
	_current_action = action_name
	animation_player.play(action_name)
	animation_state_changed.emit(action_name)
	return true


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name != _current_action:
		return
	_current_action = &""
	_set_locomotion(_current_locomotion, _aiming)


func _set_locomotion(state: StringName, aiming: bool) -> void:
	var animation_name := state
	if aiming:
		animation_name = StringName("%s_aim" % state)
	if not animation_player.has_animation(animation_name):
		animation_name = &"idle"
	if animation_player.current_animation == animation_name and animation_player.is_playing():
		return
	animation_player.play(animation_name)
	animation_state_changed.emit(animation_name)


func _build_rig() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)

	var torso := Node3D.new()
	torso.name = "Torso"
	torso.position = Vector3(0, 1.06, 0)
	_rig.add_child(torso)
	_capsule(torso, "Jacket", Vector3(0, 0.16, 0), 0.29, 0.76, SHIRT)
	_box(torso, "Belt", Vector3(0, -0.24, -0.01), Vector3(0.48, 0.09, 0.3), LEATHER)

	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.55, 0)
	torso.add_child(head)
	_sphere(head, "Face", Vector3(0, 0.08, -0.015), 0.19, SKIN)
	_sphere(head, "Hair", Vector3(0, 0.2, 0.015), 0.195, HAIR)
	_box(head, "Hairline", Vector3(0, 0.105, -0.17), Vector3(0.3, 0.08, 0.07), HAIR)

	var left_shoulder := _make_arm(torso, "LeftArm", -1.0, false)
	var right_shoulder := _make_arm(torso, "RightArm", 1.0, true)
	right_shoulder.rotation.x = 0.78
	left_shoulder.rotation.x = 0.88
	left_shoulder.rotation.z = -0.08

	var left_leg := _make_leg("LeftLeg", -1.0)
	var right_leg := _make_leg("RightLeg", 1.0)
	left_leg.position = Vector3(-0.14, 0.83, 0)
	right_leg.position = Vector3(0.14, 0.83, 0)
	_rig.add_child(left_leg)
	_rig.add_child(right_leg)


func _make_arm(parent: Node3D, node_name: String, side: float, carries_weapon: bool) -> Node3D:
	var shoulder := Node3D.new()
	shoulder.name = node_name
	shoulder.position = Vector3(side * 0.31, 0.39, 0)
	parent.add_child(shoulder)
	_capsule(shoulder, "UpperSleeve", Vector3(0, -0.17, 0), 0.105, 0.42, SHIRT)

	var forearm := Node3D.new()
	forearm.name = "Forearm"
	forearm.position = Vector3(0, -0.34, -0.025)
	shoulder.add_child(forearm)
	_capsule(forearm, "ForearmMesh", Vector3(0, -0.13, -0.015), 0.078, 0.34, LEATHER)
	_sphere(forearm, "Glove", Vector3(0, -0.31, -0.035), 0.08, METAL)

	if carries_weapon:
		_build_rifle(forearm)
	else:
		# The support hand rests at the front grip in the default ready/aim pose.
		forearm.position += Vector3(0.16, -0.02, -0.25)
	return shoulder


func _build_rifle(parent: Node3D) -> void:
	var weapon := Node3D.new()
	weapon.name = "Firearm"
	weapon.position = Vector3(0, -0.34, -0.13)
	parent.add_child(weapon)
	_box(weapon, "Receiver", Vector3(0, 0, -0.16), Vector3(0.13, 0.15, 0.38), RIFLE_BODY)
	_box(weapon, "Stock", Vector3(0, 0.015, 0.16), Vector3(0.11, 0.12, 0.26), LEATHER)
	_box(weapon, "Barrel", Vector3(0, 0.025, -0.46), Vector3(0.055, 0.055, 0.31), METAL)
	_box(weapon, "HandGuard", Vector3(0, 0.005, -0.34), Vector3(0.1, 0.1, 0.24), RIFLE_BODY)
	_box(weapon, "Grip", Vector3(0, -0.13, -0.035), Vector3(0.065, 0.2, 0.09), LEATHER)
	_box(weapon, "Sight", Vector3(0, 0.11, -0.22), Vector3(0.035, 0.06, 0.08), METAL)


func _make_leg(node_name: String, side: float) -> Node3D:
	var leg := Node3D.new()
	leg.name = node_name
	_capsule(leg, "TrouserLeg", Vector3(0, -0.24, 0), 0.12, 0.53, PANTS)
	var shin := Node3D.new()
	shin.name = "Shin"
	shin.position = Vector3(0, -0.48, 0)
	leg.add_child(shin)
	_capsule(shin, "LowerLeg", Vector3(0, -0.19, 0), 0.09, 0.43, PANTS)
	_box(shin, "Boot", Vector3(0, -0.39, -0.065), Vector3(0.19, 0.14, 0.31), LEATHER)
	leg.position.x = side * 0.14
	return leg


func _build_animations() -> void:
	var library := AnimationLibrary.new()
	animation_player.root_node = NodePath("..")

	_add_locomotion(library, &"idle", 1.4, 0.015, 0.02, false, false)
	_add_locomotion(library, &"walk", 0.8, 0.025, 0.45, true, false)
	_add_locomotion(library, &"run", 0.55, 0.04, 0.78, true, false)
	_add_locomotion(library, &"jump", 0.7, 0.03, 0.2, false, false, true)
	_add_locomotion(library, &"crouch", 0.8, 0.0, 0.13, true, true)
	_add_locomotion(library, &"aim", 1.4, 0.012, 0.015, false, false, false, true)
	_add_locomotion(library, &"idle_aim", 1.4, 0.012, 0.015, false, false, false, true)
	_add_locomotion(library, &"walk_aim", 0.8, 0.02, 0.38, true, false, false, true)
	_add_locomotion(library, &"run_aim", 0.55, 0.035, 0.65, true, false, false, true)
	_add_locomotion(library, &"jump_aim", 0.7, 0.025, 0.18, false, false, true, true)
	_add_locomotion(library, &"crouch_aim", 0.8, 0.0, 0.1, true, true, false, true)

	_add_action(library, &"shoot", 0.28, [
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(1.18, 0, 0)], [0.08, Vector3(0.92, 0, 0)], [0.28, Vector3(1.18, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(1.0, 0, -0.08)], [0.08, Vector3(0.82, 0, -0.08)], [0.28, Vector3(1.0, 0, -0.08)]
		])
	])
	_add_action(library, &"reload", 1.15, [
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.5, 0, 0)],
			[0.3, Vector3(0.0, 0, 0.2)],
			[0.8, Vector3(0.1, 0, 0.2)],
			[1.15, Vector3(1.18, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.7, 0, -0.08)],
			[0.3, Vector3(0.1, 0, -0.1)],
			[0.8, Vector3(0.3, 0, -0.1)],
			[1.15, Vector3(1.0, 0, -0.08)]
		])
	])
	_add_action(library, &"melee_attack", 0.62, [
		_track("Rig/Torso:rotation", [
			[0.0, Vector3(0, 0, 0)], [0.18, Vector3(0, 0.0, -0.5)], [0.38, Vector3(0, 0.0, 0.65)], [0.62, Vector3.ZERO]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.3, 0, 0)], [0.18, Vector3(-0.35, 0, 0.2)], [0.38, Vector3(1.4, 0, 0.1)], [0.62, Vector3(0.78, 0, 0)]
		])
	])
	_add_action(library, &"weapon_switch", 0.8, [
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.78, 0, 0)], [0.25, Vector3(0.1, 0, -0.2)], [0.55, Vector3(0.2, 0, 0.3)], [0.8, Vector3(0.78, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.88, 0, -0.08)],
			[0.25, Vector3(0.0, 0, -0.2)],
			[0.55, Vector3(0.2, 0, -0.1)],
			[0.8, Vector3(0.88, 0, -0.08)]
		])
	])
	_add_action(library, &"interact", 0.75, [
		_track("Rig/Torso:position", [
			[0.0, Vector3(0, 1.06, 0)],
			[0.28, Vector3(0, 0.92, -0.12)],
			[0.5, Vector3(0, 0.94, -0.12)],
			[0.75, Vector3(0, 1.06, 0)]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.78, 0, 0)], [0.28, Vector3(0.1, 0, 0)], [0.5, Vector3(0.1, 0, 0)], [0.75, Vector3(0.78, 0, 0)]
		])
	])

	animation_player.add_animation_library(&"", library)


func _add_locomotion(
	library: AnimationLibrary,
	animation_name: StringName,
	duration: float,
	bob: float,
	swing: float,
	walking: bool,
	crouched: bool,
	jumping: bool = false,
	aiming: bool = false
) -> void:
	var animation := Animation.new()
	animation.length = duration
	animation.loop_mode = Animation.LOOP_LINEAR
	var half := duration * 0.5
	var torso_height := 0.78 if crouched else (1.16 if jumping else 1.06)
	var leg_angle := swing if walking else (0.45 if jumping else 0.08)
	var right_arm := 1.18 if aiming else 0.78
	var left_arm := 1.0 if aiming else 0.88
	_add_track(animation, _track("Rig/Torso:position", [
		[0.0, Vector3(0, torso_height, 0)],
		[half, Vector3(0, torso_height + bob, 0)],
		[duration, Vector3(0, torso_height, 0)]
	]))
	_add_track(animation, _track("Rig/LeftLeg:rotation", [
		[0.0, Vector3(leg_angle if jumping else -leg_angle, 0, 0)],
		[half, Vector3(leg_angle if walking else 0.0, 0, 0)],
		[duration, Vector3(leg_angle if jumping else -leg_angle, 0, 0)]
	]))
	_add_track(animation, _track("Rig/RightLeg:rotation", [
		[0.0, Vector3(leg_angle if walking else 0.0, 0, 0)],
		[half, Vector3(-leg_angle if walking else (0.3 if jumping else 0.0), 0, 0)],
		[duration, Vector3(leg_angle if walking else 0.0, 0, 0)]
	]))
	_add_track(animation, _track("Rig/Torso/RightArm:rotation", [
		[0.0, Vector3(right_arm, 0, 0)],
		[half, Vector3(right_arm + (0.05 if walking else 0.0), 0, 0)],
		[duration, Vector3(right_arm, 0, 0)]
	]))
	_add_track(animation, _track("Rig/Torso/LeftArm:rotation", [
		[0.0, Vector3(left_arm, 0, -0.08)],
		[half, Vector3(left_arm - (0.05 if walking else 0.0), 0, -0.08)],
		[duration, Vector3(left_arm, 0, -0.08)]
	]))
	library.add_animation(animation_name, animation)


func _add_action(
	library: AnimationLibrary,
	animation_name: StringName,
	duration: float,
	tracks: Array
) -> void:
	var animation := Animation.new()
	animation.length = duration
	for track_data in tracks:
		_add_track(animation, track_data)
	library.add_animation(animation_name, animation)


func _track(path: String, keys: Array) -> Dictionary:
	return {"path": path, "keys": keys}


func _add_track(animation: Animation, track_data: Dictionary) -> void:
	var track_index := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track_index, NodePath(track_data["path"]))
	animation.value_track_set_update_mode(track_index, Animation.UPDATE_CONTINUOUS)
	for key in track_data["keys"]:
		animation.track_insert_key(track_index, key[0], key[1])


func _box(parent: Node3D, node_name: String, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = _material(color)
	parent.add_child(instance)
	return instance


func _capsule(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	radius: float,
	height: float,
	color: Color
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 3
	instance.mesh = mesh
	instance.material_override = _material(color)
	parent.add_child(instance)
	return instance


func _sphere(parent: Node3D, node_name: String, position: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.position = position
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	instance.mesh = mesh
	instance.material_override = _material(color)
	parent.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material
