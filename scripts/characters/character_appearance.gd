class_name CharacterAppearance
extends Resource
## Reusable visual definition for story characters and zombies.
## Keeps every character on the same comic-art material and proportion system.

@export var display_name: String = "Character"
@export var height_scale: float = 1.0
@export var skin: Color = Palette.SKIN
@export var hair: Color = Color(0.12, 0.10, 0.09)
@export var jacket: Color = Color(0.22, 0.28, 0.26)
@export var jacket_accent: Color = Color(0.16, 0.20, 0.19)
@export var pants: Color = Color(0.14, 0.18, 0.18)
@export var boots: Color = Color(0.12, 0.10, 0.09)
@export var eye_color: Color = Color(0.10, 0.09, 0.08)
@export var hair_style: StringName = &"short"  # short, wavy, ponytail, long, ragged
@export var accessory: StringName = &"none"  # none, hood, backpack, pendant, surgical
@export var freckles: bool = false
@export var stubble: bool = false
@export var decayed: bool = false


static func for_friend() -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.display_name = "Friend"
	a.height_scale = 1.0
	a.skin = Color(0.63, 0.48, 0.37)
	a.hair = Color(0.68, 0.55, 0.32)  # wavy blond
	a.hair_style = &"wavy"
	a.jacket = Color(0.24, 0.29, 0.28)  # hooded jacket
	a.jacket_accent = Color(0.17, 0.21, 0.20)
	a.pants = Color(0.20, 0.20, 0.18)
	a.accessory = &"hood"
	return a


static func for_child() -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.display_name = "Child"
	a.height_scale = 0.56  # ~1.0 m tall, age 6-7
	a.skin = Color(0.62, 0.47, 0.36)
	a.hair = Color(0.20, 0.13, 0.09)  # long dark brown, tied back
	a.hair_style = &"ponytail"
	a.jacket = Color(0.32, 0.23, 0.16)  # brown jacket
	a.jacket_accent = Color(0.24, 0.17, 0.12)
	a.pants = Color(0.20, 0.22, 0.20)
	a.eye_color = Color(0.52, 0.34, 0.14)  # hazel
	a.freckles = true
	a.accessory = &"pendant"
	return a


static func for_mother() -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.display_name = "Mother"
	a.height_scale = 0.94
	a.skin = Color(0.60, 0.45, 0.35)
	a.hair = Color(0.23, 0.16, 0.11)
	a.hair_style = &"long"
	a.jacket = Color(0.31, 0.30, 0.26)
	a.jacket_accent = Color(0.23, 0.22, 0.19)
	a.pants = Color(0.17, 0.19, 0.19)
	return a


static func for_zombie(variant: int = 0) -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.display_name = "Infected"
	a.height_scale = 0.96 + float(variant % 3) * 0.04
	a.skin = Palette.SKIN_PALE.lerp(Color(0.36, 0.39, 0.31), 0.4 + float(variant % 3) * 0.15)
	a.hair = Palette.INK.lerp(Color(0.24, 0.21, 0.16), float(variant % 2) * 0.5)
	a.hair_style = &"ragged"
	a.jacket = Palette.ZOMBIE_CLOTH.lerp(Palette.MEDICAL_WHITE * 0.6, float(variant % 4) * 0.25)
	a.jacket_accent = Palette.INK
	a.pants = Color(0.16, 0.17, 0.16)
	a.eye_color = Color(0.62, 0.18, 0.14)
	a.decayed = true
	a.accessory = &"surgical" if variant % 5 == 0 else &"none"
	return a
