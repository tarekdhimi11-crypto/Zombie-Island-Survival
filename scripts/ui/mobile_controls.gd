extends CanvasLayer

@export var visible_on_desktop: bool = true

@onready var move_forward: Button = %MoveForward
@onready var move_back: Button = %MoveBack
@onready var move_left: Button = %MoveLeft
@onready var move_right: Button = %MoveRight
@onready var jump: Button = %Jump


func _ready() -> void:
	visible = visible_on_desktop or OS.has_feature("mobile")
	_bind_action(move_forward, "move_forward")
	_bind_action(move_back, "move_back")
	_bind_action(move_left, "move_left")
	_bind_action(move_right, "move_right")
	_bind_action(jump, "jump")


func _bind_action(button: Button, action_name: StringName) -> void:
	button.button_down.connect(func() -> void: Input.action_press(action_name))
	button.button_up.connect(func() -> void: Input.action_release(action_name))
	button.set_meta("action_name", action_name)
	button.focus_mode = Control.FOCUS_NONE
