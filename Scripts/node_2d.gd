extends Weapon

func _init() -> void:
	max_ammo = 30
	spread = deg_to_rad(5.0)
	shot_sound = "rifle"
