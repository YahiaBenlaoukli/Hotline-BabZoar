extends Sprite2D
## Child of a character's or gun's sprite: a dark copy of it on the floor

const FALL := Vector2(9, 10)  # away from the light, like the wall shadows

@onready var caster: Sprite2D = get_parent()

func _process(_delta: float) -> void:
	texture = caster.texture
	hframes = caster.hframes
	frame = caster.frame
	global_position = caster.global_position + FALL
