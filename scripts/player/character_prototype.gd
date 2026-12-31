extends Node3D
class_name PlayerCharacterPrototype
## Replaceable low-poly character graybox with control-driven procedural animations.

signal animation_state_changed(animation_name: StringName)

const SHIRT := Color(0.20, 0.28, 0.26)
const SHIRT_LIGHT := Color(0.30, 0.37, 0.34)
const SHIRT_DARK := Color(0.13, 0.19, 0.18)
const PANTS := Color(0.14, 0.18, 0.18)
const PANTS_LIGHT := Color(0.22, 0.24, 0.21)
const SKIN := Color(0.58, 0.42, 0.31)
const HAIR := Color(0.12, 0.10, 0.09)
const STUBBLE := Color(0.24, 0.20, 0.17)
const LEATHER := Color(0.22, 0.16, 0.12)
const METAL := Color(0.12, 0.14, 0.14)
const RIFLE_BODY := Color(0.17, 0.18, 0.16)
const EYE := Color(0.11, 0.10, 0.09)

@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _rig: Node3D
var _support_arm: Node3D
var _support_upper_arm: MeshInstance3D
var _support_elbow: MeshInstance3D
var _support_forearm: MeshInstance3D
var _support_hand: Node3D
var _weapon_support_attachment: Node3D
var _current_locomotion: StringName = &""
var _current_action: StringName = &""
var _aiming := false


func _ready() -> void:
	process_priority = 1
	_build_rig()
	_build_animations()
	animation_player.animation_finished.connect(_on_animation_finished)
	_set_locomotion(&"idle", false)


func _process(_delta: float) -> void:
	_update_support_arm_pose()


func set_movement_state(state: StringName, aiming: bool) -> void:
	_aiming = aiming
	_current_locomotion = state
	if _current_action == &"":
		_set_locomotion(state, aiming)


func play_action(action_name: StringName) -> bool:
	if _current_action != &"" or not animation_player.has_animation(action_name):
		return false
	_current_action = action_name
	animation_player.play(action_name, 0.08)
	animation_state_changed.emit(action_name)
	return true


func end_action() -> void:
	if _current_action == &"":
		return
	_current_action = &""
	_set_locomotion(&"idle", _aiming)


func is_dead_pose() -> bool:
	return _current_action == &"death"


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == &"death":
		return  # Hold the fallen pose until healed/revived via get_up.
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
	animation_player.play(animation_name, 0.2)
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
	_box(torso, "JacketFront", Vector3(0, 0.14, -0.15), Vector3(0.31, 0.55, 0.025), SHIRT_LIGHT)
	_box(torso, "JacketLeftPanel", Vector3(-0.2, 0.12, -0.105), Vector3(0.07, 0.52, 0.025), SHIRT_DARK)
	_box(torso, "JacketRightPanel", Vector3(0.2, 0.12, -0.105), Vector3(0.07, 0.52, 0.025), SHIRT_DARK)
	_box(torso, "LeftLap", Vector3(-0.08, 0.39, -0.17), Vector3(0.14, 0.22, 0.035), SHIRT)
	_box(torso, "RightLap", Vector3(0.08, 0.39, -0.17), Vector3(0.14, 0.22, 0.035), SHIRT)
	_box(torso, "Belt", Vector3(0, -0.24, -0.01), Vector3(0.48, 0.09, 0.3), LEATHER)
	_box(torso, "BeltBuckle", Vector3(0, -0.24, -0.17), Vector3(0.09, 0.07, 0.025), METAL)
	_box(torso, "LeftPocket", Vector3(-0.17, 0.04, -0.17), Vector3(0.15, 0.14, 0.035), SHIRT)
	_box(torso, "RightPocket", Vector3(0.17, 0.04, -0.17), Vector3(0.15, 0.14, 0.035), SHIRT)
	_box(torso, "LeftPocketFlap", Vector3(-0.17, 0.12, -0.192), Vector3(0.16, 0.045, 0.025), SHIRT_LIGHT)
	_box(torso, "RightPocketFlap", Vector3(0.17, 0.12, -0.192), Vector3(0.16, 0.045, 0.025), SHIRT_LIGHT)
	for button_index in range(4):
		_sphere(
			torso,
			"JacketButton%d" % button_index,
			Vector3(0, 0.31 - button_index * 0.13, -0.19),
			0.018,
			METAL
		)

	# Survivor backpack with flap, pocket and a rolled bedroll on top.
	_box(torso, "Backpack", Vector3(0, 0.14, 0.27), Vector3(0.42, 0.54, 0.22), LEATHER)
	_box(torso, "BackpackFlap", Vector3(0, 0.36, 0.28), Vector3(0.44, 0.16, 0.24), SHIRT_DARK)
	_box(torso, "BackpackPocket", Vector3(0, 0.02, 0.39), Vector3(0.26, 0.20, 0.03), SHIRT_DARK)
	_box(torso, "Bedroll", Vector3(0, 0.52, 0.26), Vector3(0.46, 0.13, 0.16), Color(0.36, 0.30, 0.22))

	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.55, 0)
	torso.add_child(head)
	_sphere(head, "Face", Vector3(0, 0.08, -0.015), 0.19, SKIN)
	_sphere(head, "Hair", Vector3(0, 0.2, 0.015), 0.195, HAIR)
	_box(head, "Hairline", Vector3(0, 0.115, -0.17), Vector3(0.3, 0.075, 0.07), HAIR)
	_sphere(head, "LeftEar", Vector3(-0.18, 0.055, -0.005), 0.055, SKIN)
	_sphere(head, "RightEar", Vector3(0.18, 0.055, -0.005), 0.055, SKIN)
	_box(head, "Nose", Vector3(0, 0.055, -0.194), Vector3(0.055, 0.075, 0.055), SKIN)
	_box(head, "LeftBrow", Vector3(-0.075, 0.13, -0.178), Vector3(0.07, 0.018, 0.025), STUBBLE)
	_box(head, "RightBrow", Vector3(0.075, 0.13, -0.178), Vector3(0.07, 0.018, 0.025), STUBBLE)
	_sphere(head, "LeftEyeWhite", Vector3(-0.07, 0.09, -0.188), 0.03, Color(0.92, 0.90, 0.84))
	_sphere(head, "RightEyeWhite", Vector3(0.07, 0.09, -0.188), 0.03, Color(0.92, 0.90, 0.84))
	_sphere(head, "LeftEye", Vector3(-0.07, 0.09, -0.2), 0.02, EYE)
	_sphere(head, "RightEye", Vector3(0.07, 0.09, -0.2), 0.02, EYE)
	_box(head, "Mouth", Vector3(0, -0.005, -0.18), Vector3(0.075, 0.016, 0.02), STUBBLE)
	_sphere(head, "ChinStubble", Vector3(0, -0.055, -0.13), 0.105, STUBBLE)
	_sphere(head, "LeftSideburn", Vector3(-0.145, 0.005, -0.065), 0.055, STUBBLE)
	_sphere(head, "RightSideburn", Vector3(0.145, 0.005, -0.065), 0.055, STUBBLE)
	for curl_index in range(5):
		var curl_x := -0.13 + curl_index * 0.065
		_sphere(head, "HairCurl%d" % curl_index, Vector3(curl_x, 0.27, -0.01), 0.075, HAIR)

	_make_arm(torso, "LeftArm", -1.0, false)
	_make_arm(torso, "RightArm", 1.0, true)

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
	var elbow := Vector3(-side * 0.09, -0.14, -0.12)
	var wrist := Vector3(-side * 0.18, -0.32, -0.4)
	if not carries_weapon:
		elbow = Vector3(0.11, -0.15, -0.18)
		wrist = Vector3(0.43, -0.26, -0.76)
	var upper_arm := _bone(shoulder, "UpperSleeve", Vector3.ZERO, elbow, 0.105, SHIRT)
	var elbow_joint := _sphere(shoulder, "Elbow", elbow, 0.085, SHIRT_DARK)
	var forearm := _bone(shoulder, "ForearmMesh", elbow, wrist, 0.075, LEATHER)
	var hand := Node3D.new()
	hand.name = "Hand"
	hand.position = wrist
	shoulder.add_child(hand)
	_sphere(hand, "Glove", Vector3.ZERO, 0.075, METAL)
	_box(hand, "Palm", Vector3(0, -0.005, -0.035), Vector3(0.105, 0.07, 0.12), LEATHER)

	if carries_weapon:
		_build_rifle(hand)
		for finger_index in range(3):
			_box(
				hand,
				"GripFinger%d" % finger_index,
				Vector3(-0.035 + finger_index * 0.035, -0.09, -0.035),
				Vector3(0.025, 0.055, 0.085),
				METAL
			)
	else:
		_support_arm = shoulder
		_support_upper_arm = upper_arm
		_support_elbow = elbow_joint
		_support_forearm = forearm
		_support_hand = hand
	return shoulder


func _build_rifle(parent: Node3D) -> void:
	var weapon := Node3D.new()
	weapon.name = "Firearm"
	weapon.position = Vector3(0, 0.115, 0)
	parent.add_child(weapon)
	_box(weapon, "Receiver", Vector3(0, 0, -0.14), Vector3(0.13, 0.14, 0.32), RIFLE_BODY)
	_box(weapon, "Stock", Vector3(0, 0.015, 0.14), Vector3(0.105, 0.12, 0.25), LEATHER)
	_box(weapon, "Barrel", Vector3(0, 0.015, -0.48), Vector3(0.045, 0.045, 0.36), METAL)
	_box(weapon, "Muzzle", Vector3(0, 0.015, -0.68), Vector3(0.065, 0.065, 0.06), METAL)
	_box(weapon, "HandGuard", Vector3(0, 0.005, -0.37), Vector3(0.105, 0.1, 0.28), RIFLE_BODY)
	_box(weapon, "Grip", Vector3(0, -0.12, 0.01), Vector3(0.065, 0.18, 0.085), LEATHER)
	_box(weapon, "Magazine", Vector3(0, -0.15, -0.18), Vector3(0.075, 0.2, 0.1), METAL)
	_box(weapon, "TriggerGuard", Vector3(0, -0.08, -0.07), Vector3(0.085, 0.025, 0.08), METAL)
	_box(weapon, "Sight", Vector3(0, 0.11, -0.22), Vector3(0.035, 0.06, 0.08), METAL)
	var support_hand := Node3D.new()
	support_hand.name = "SupportHandAttachment"
	support_hand.position = Vector3(-0.01, -0.055, -0.36)
	weapon.add_child(support_hand)
	_weapon_support_attachment = support_hand
	_sphere(support_hand, "SupportGlove", Vector3.ZERO, 0.07, METAL)
	_box(support_hand, "SupportPalm", Vector3(0, 0, 0.035), Vector3(0.1, 0.065, 0.11), LEATHER)


func _update_support_arm_pose() -> void:
	if (
		_current_action == &"hug"
		or _current_action == &"lean_balcony"
		or _support_arm == null
		or _support_upper_arm == null
		or _support_elbow == null
		or _support_forearm == null
		or _support_hand == null
		or _weapon_support_attachment == null
	):
		return
	var wrist := _support_arm.to_local(_weapon_support_attachment.global_position)
	var elbow := wrist * 0.46 + Vector3(-0.08, -0.055, 0.04)
	_pose_bone(_support_upper_arm, Vector3.ZERO, elbow, 0.105)
	_support_elbow.position = elbow
	_pose_bone(_support_forearm, elbow, wrist, 0.075)
	_support_hand.global_transform = _weapon_support_attachment.global_transform


func _make_leg(node_name: String, side: float) -> Node3D:
	var leg := Node3D.new()
	leg.name = node_name
	_capsule(leg, "TrouserLeg", Vector3(0, -0.24, 0), 0.12, 0.53, PANTS)
	_box(leg, "KneePatch", Vector3(0, -0.37, -0.105), Vector3(0.19, 0.14, 0.035), PANTS_LIGHT)
	var shin := Node3D.new()
	shin.name = "Shin"
	shin.position = Vector3(0, -0.48, 0)
	leg.add_child(shin)
	_capsule(shin, "LowerLeg", Vector3(0, -0.19, 0), 0.09, 0.43, PANTS)
	_box(shin, "Boot", Vector3(0, -0.39, -0.065), Vector3(0.19, 0.14, 0.31), LEATHER)
	for lace_index in range(3):
		_box(
			shin,
			"BootLace%d" % lace_index,
			Vector3(0, -0.34 - lace_index * 0.035, -0.224),
			Vector3(0.11, 0.012, 0.012),
			METAL
		)
	leg.position.x = side * 0.14
	return leg


func _build_animations() -> void:
	var library := AnimationLibrary.new()
	animation_player.root_node = NodePath("..")

	_add_locomotion(library, &"idle", 1.4, 0.015, 0.02, false, false)
	_add_locomotion(library, &"walk", 0.8, 0.025, 0.45, true, false)
	_add_locomotion(library, &"run", 0.55, 0.04, 0.78, true, false)
	_add_locomotion(library, &"sprint", 0.42, 0.055, 1.02, true, false)
	_add_locomotion(library, &"jump", 0.7, 0.03, 0.2, false, false, true)
	_add_locomotion(library, &"crouch", 0.8, 0.0, 0.13, true, true)
	_add_locomotion(library, &"aim", 1.4, 0.012, 0.015, false, false, false, true)
	_add_locomotion(library, &"idle_aim", 1.4, 0.012, 0.015, false, false, false, true)
	_add_locomotion(library, &"walk_aim", 0.8, 0.02, 0.38, true, false, false, true)
	_add_locomotion(library, &"run_aim", 0.55, 0.035, 0.65, true, false, false, true)
	_add_locomotion(library, &"sprint_aim", 0.42, 0.045, 0.88, true, false, false, true)
	_add_locomotion(library, &"jump_aim", 0.7, 0.025, 0.18, false, false, true, true)
	_add_locomotion(library, &"crouch_aim", 0.8, 0.0, 0.1, true, true, false, true)

	_add_action(library, &"shoot", 0.28, [
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.08, Vector3(-0.08, 0, 0)], [0.28, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.035, 0, -0.02)], [0.08, Vector3(-0.045, 0, -0.02)], [0.28, Vector3(0.035, 0, -0.02)]
		])
	])
	_add_action(library, &"reload", 1.15, [
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.04, 0, 0)],
			[0.3, Vector3(0.22, 0, 0.1)],
			[0.8, Vector3(0.16, 0, 0.08)],
			[1.15, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.035, 0, -0.02)],
			[0.3, Vector3(0.22, 0, -0.08)],
			[0.8, Vector3(0.18, 0, -0.06)],
			[1.15, Vector3(0.035, 0, -0.02)]
		])
	])
	_add_action(library, &"melee_attack", 0.62, [
		_track("Rig/Torso:rotation", [
			[0.0, Vector3(0, 0, 0)], [0.18, Vector3(0, 0.0, -0.5)], [0.38, Vector3(0, 0.0, 0.65)], [0.62, Vector3.ZERO]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.18, Vector3(-0.55, 0, 0.2)], [0.38, Vector3(0.5, 0, 0.1)], [0.62, Vector3(0.04, 0, 0)]
		])
	])
	_add_action(library, &"weapon_switch", 0.8, [
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.25, Vector3(0.2, 0, -0.08)], [0.55, Vector3(0.14, 0, 0.12)], [0.8, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.035, 0, -0.02)],
			[0.25, Vector3(0.2, 0, -0.12)],
			[0.55, Vector3(0.16, 0, -0.08)],
			[0.8, Vector3(0.035, 0, -0.02)]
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
			[0.0, Vector3(0.04, 0, 0)], [0.28, Vector3(0.16, 0, 0)], [0.5, Vector3(0.16, 0, 0)], [0.75, Vector3(0.04, 0, 0)]
		])
	])

	_add_action(library, &"land", 0.38, [
		_track("Rig/Torso:position", [
			[0.0, Vector3(0, 1.0, 0.02)], [0.14, Vector3(0, 0.9, 0.05)], [0.38, Vector3(0, 1.04, -0.04)]
		]),
		_track("Rig/Torso:rotation", [
			[0.0, Vector3(0.1, 0, 0)], [0.14, Vector3(0.22, 0, 0)], [0.38, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/LeftLeg:rotation", [
			[0.0, Vector3(-0.25, 0, 0.04)], [0.14, Vector3(0.42, 0, 0.06)], [0.38, Vector3(0.05, 0, -0.02)]
		]),
		_track("Rig/RightLeg:rotation", [
			[0.0, Vector3(0.22, 0, -0.04)], [0.14, Vector3(-0.38, 0, -0.06)], [0.38, Vector3(-0.05, 0, 0.02)]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.25, 0, -0.1)], [0.16, Vector3(0.45, 0, -0.22)], [0.38, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.25, 0, 0.1)], [0.16, Vector3(0.45, 0, 0.22)], [0.38, Vector3(0.035, 0, -0.02)]
		])
	])
	_add_action(library, &"hit", 0.32, [
		_track("Rig/Torso:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.09, Vector3(-0.2, 0.12, 0.05)], [0.32, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/Head:rotation", [
			[0.0, Vector3.ZERO], [0.09, Vector3(-0.3, 0.2, 0)], [0.32, Vector3.ZERO]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.1, Vector3(-0.55, 0, -0.5)], [0.32, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.035, 0, -0.02)], [0.1, Vector3(-0.5, 0, 0.45)], [0.32, Vector3(0.035, 0, -0.02)]
		])
	])
	_add_action(library, &"pickup", 0.72, [
		_track("Rig/Torso:position", [
			[0.0, Vector3(0, 1.04, -0.04)], [0.3, Vector3(0, 0.94, 0.1)], [0.5, Vector3(0, 0.94, 0.1)], [0.72, Vector3(0, 1.04, -0.04)]
		]),
		_track("Rig/Torso:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.3, Vector3(0.52, 0, 0)], [0.5, Vector3(0.52, 0, 0)], [0.72, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.3, Vector3(-0.95, 0, -0.08)], [0.5, Vector3(-0.95, 0, -0.08)], [0.72, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/Head:rotation", [
			[0.0, Vector3.ZERO], [0.3, Vector3(0.25, 0, 0)], [0.72, Vector3.ZERO]
		])
	])
	_add_action(library, &"death", 1.15, [
		_track("Rig/Torso:position", [
			[0.0, Vector3(0, 1.04, -0.04)], [0.45, Vector3(0, 0.72, 0.16)], [0.8, Vector3(0, 0.38, 0.3)], [1.15, Vector3(0, 0.36, 0.32)]
		]),
		_track("Rig/Torso:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.45, Vector3(-0.7, 0.15, 0.1)], [0.8, Vector3(-1.42, 0.2, 0.12)], [1.15, Vector3(-1.48, 0.2, 0.12)]
		]),
		_track("Rig/Torso/Head:rotation", [
			[0.0, Vector3.ZERO], [0.8, Vector3(-0.35, 0.3, 0)], [1.15, Vector3(-0.4, 0.35, 0)]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.7, Vector3(-0.4, 0, -1.1)], [1.15, Vector3(-0.45, 0, -1.2)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.035, 0, -0.02)], [0.7, Vector3(-0.35, 0, 1.05)], [1.15, Vector3(-0.4, 0, 1.15)]
		]),
		_track("Rig/LeftLeg:rotation", [
			[0.0, Vector3(0.05, 0, -0.02)], [0.8, Vector3(0.12, 0, 0.16)], [1.15, Vector3(0.14, 0, 0.18)]
		]),
		_track("Rig/RightLeg:rotation", [
			[0.0, Vector3(-0.05, 0, 0.02)], [0.8, Vector3(-0.1, 0, -0.14)], [1.15, Vector3(-0.12, 0, -0.16)]
		])
	])
	_add_action(library, &"get_up", 0.95, [
		_track("Rig/Torso:position", [
			[0.0, Vector3(0, 0.36, 0.32)], [0.4, Vector3(0, 0.62, 0.18)], [0.95, Vector3(0, 1.04, -0.04)]
		]),
		_track("Rig/Torso:rotation", [
			[0.0, Vector3(-1.48, 0.2, 0.12)], [0.4, Vector3(-0.55, 0.1, 0.05)], [0.95, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/Head:rotation", [
			[0.0, Vector3(-0.4, 0.35, 0)], [0.95, Vector3.ZERO]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(-0.45, 0, -1.2)], [0.5, Vector3(-0.7, 0, -0.3)], [0.95, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(-0.4, 0, 1.15)], [0.5, Vector3(-0.3, 0, 0.5)], [0.95, Vector3(0.035, 0, -0.02)]
		]),
		_track("Rig/LeftLeg:rotation", [
			[0.0, Vector3(0.14, 0, 0.18)], [0.45, Vector3(0.55, 0, 0.06)], [0.95, Vector3(0.05, 0, -0.02)]
		]),
		_track("Rig/RightLeg:rotation", [
			[0.0, Vector3(-0.12, 0, -0.16)], [0.45, Vector3(-0.3, 0, -0.05)], [0.95, Vector3(-0.05, 0, 0.02)]
		])
	])
	_add_action(library, &"hug", 0.95, [
		_track("Rig/Torso:position", [
			[0.0, Vector3(0, 1.06, 0)], [0.35, Vector3(0, 1.01, -0.09)], [0.7, Vector3(0, 1.03, -0.07)], [0.95, Vector3(0, 1.06, 0)]
		]),
		_track("Rig/Torso:rotation", [
			[0.0, Vector3.ZERO], [0.35, Vector3(0.18, 0, 0)], [0.7, Vector3(0.13, 0, 0)], [0.95, Vector3.ZERO]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(0.04, 0, 0)], [0.35, Vector3(-1.15, 0, -0.35)], [0.7, Vector3(-1.05, 0, -0.3)], [0.95, Vector3(0.04, 0, 0)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(0.035, 0, -0.02)], [0.35, Vector3(-1.15, 0, 0.35)], [0.7, Vector3(-1.05, 0, 0.3)], [0.95, Vector3(0.035, 0, -0.02)]
		])
	])
	_add_action(library, &"lean_balcony", 2.4, [
		_track("Rig/Torso:position", [
			[0.0, Vector3(0, 1.04, -0.04)], [1.2, Vector3(0, 1.035, -0.055)], [2.4, Vector3(0, 1.04, -0.04)]
		]),
		_track("Rig/Torso:rotation", [
			[0.0, Vector3(0.17, 0, 0)], [1.2, Vector3(0.2, 0, 0)], [2.4, Vector3(0.17, 0, 0)]
		]),
		_track("Rig/Torso/RightArm:rotation", [
			[0.0, Vector3(-0.84, 0, -0.06)], [1.2, Vector3(-0.87, 0, -0.06)], [2.4, Vector3(-0.84, 0, -0.06)]
		]),
		_track("Rig/Torso/LeftArm:rotation", [
			[0.0, Vector3(-0.84, 0, 0.06)], [1.2, Vector3(-0.87, 0, 0.06)], [2.4, Vector3(-0.84, 0, 0.06)]
		]),
		_track("Rig/Torso/Head:rotation", [
			[0.0, Vector3(-0.07, 0, 0)], [1.2, Vector3(-0.04, 0, 0)], [2.4, Vector3(-0.07, 0, 0)]
		])
	], true)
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
	var right_arm := 0.04 if aiming else 0.0
	var left_arm := 0.035 if aiming else 0.0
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
		[half, Vector3(right_arm + (0.035 if walking else 0.0), 0, 0)],
		[duration, Vector3(right_arm, 0, 0)]
	]))
	_add_track(animation, _track("Rig/Torso/LeftArm:rotation", [
		[0.0, Vector3(left_arm, 0, -0.02)],
		[half, Vector3(left_arm - (0.025 if walking else 0.0), 0, -0.025)],
		[duration, Vector3(left_arm, 0, -0.02)]
	]))
	library.add_animation(animation_name, animation)


func _add_action(
	library: AnimationLibrary,
	animation_name: StringName,
	duration: float,
	tracks: Array,
	loop: bool = false
) -> void:
	var animation := Animation.new()
	animation.length = duration
	animation.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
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


func _bone(
	parent: Node3D,
	node_name: String,
	start: Vector3,
	end: Vector3,
	radius: float,
	color: Color
) -> MeshInstance3D:
	var direction := end - start
	var bone := _capsule(
		parent,
		node_name,
		(start + end) * 0.5,
		radius,
		direction.length() + radius * 2.0,
		color
	)
	_pose_bone(bone, start, end, radius)
	return bone


func _pose_bone(bone: MeshInstance3D, start: Vector3, end: Vector3, radius: float) -> void:
	var direction := end - start
	bone.position = (start + end) * 0.5
	bone.quaternion = Quaternion(Vector3.UP, direction.normalized())
	var mesh := bone.mesh as CapsuleMesh
	bone.scale.y = (direction.length() + radius * 2.0) / mesh.height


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
