@tool
extends "res://addons/dialogic/Modules/Character/default_portrait.gd"
## The mouth moves while the text is being written

const FLAP_TIME := 90  # milliseconds per mouth position

## A picture with the mouth the other way (open or closed), only its mouth is used
@export_file var other_mouth := ""

@onready var mouth: Sprite2D = $Portrait/Mouth

func _ready() -> void:
	mouth.texture = load(other_mouth) if other_mouth else null

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		mouth.visible = Dialogic.current_state == Dialogic.States.REVEALING_TEXT and Time.get_ticks_msec() / FLAP_TIME % 2 == 0
