class_name DialogueLine
extends Resource
## One synchronized dialogue beat: English voice text + Arabic subtitle.

@export var speaker: String = ""
@export var speaker_id: StringName = &"hero"
@export var english: String = ""
@export var arabic: String = ""
@export var voice_file_id: String = ""  # res://audio/voice/<id>.ogg when present
@export var duration: float = 4.0
@export var emotion: String = "neutral"
@export var camera_shot: String = "medium"  # wide, medium, close
@export var choices: Array[Dictionary] = []  # {"text_en", "text_ar", "character", "points"}
