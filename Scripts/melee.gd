extends Weapon

const REACH := 95.0
const HALF_ARC := deg_to_rad(75)
const SWING_TIME := 0.35
const HIT_START := 0.075  # after the wind-up frames
const HIT_END := 0.21  # the rest is recovery

@export var wind_up := 0.0  # warning before the swing, for enemies

var swing_time := SWING_TIME
var already_hit := []  # one hit per swing

func _ready():
	sprite_2d.hide()  # the crowbar is drawn in the holder animations

func is_swinging() -> bool:
	return swing_time < SWING_TIME

## Swings where the holder is facing. Makes no noise, unlike guns
func shoot(_target_position: Vector2):
	if attack_cooldown.is_stopped():
		attack_cooldown.start()
		swing_time = -wind_up
		already_hit.clear()

func cancel() -> void:
	swing_time = SWING_TIME

func _physics_process(delta):
	if not is_swinging():
		return
	if swing_time <= 0.0 and swing_time + delta > 0.0:
		Globals.play("swing", global_position)
	swing_time += delta
	if swing_time < HIT_START or swing_time > HIT_END:
		return
	for victim in get_tree().get_nodes_in_group("enemies" if get_parent() is Player else "player"):
		if victim not in already_hit and can_reach(victim):
			already_hit.append(victim)
			Globals.play("hit", victim.global_position)
			victim.handle_hit(global_position, true)

func can_reach(victim: Node2D) -> bool:
	if victim is Player and (victim.is_dashing or victim.burst_left > 0.0):
		return false  # dashing dodges bullets too
	var to_victim := victim.global_position - global_position
	if to_victim.length() > REACH or absf(angle_difference(global_rotation, to_victim.angle())) > HALF_ARC:
		return false
	var wall_check := PhysicsRayQueryParameters2D.create(global_position, victim.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(wall_check).is_empty()
