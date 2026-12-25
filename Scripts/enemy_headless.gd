extends Sprite2D

const HEAD := Vector2(-18, 0)  # where the head was, in sprite pixels
const BLOOD := preload("res://Assets/Wrold/intanstance.png")
const BITS := preload("res://Assets/Enemies/Enemie1/head-bits.png")

func _ready() -> void:
	for i in 34:
		var blood := Sprite2D.new()
		blood.texture = BLOOD
		blood.scale = Vector2.ONE * randf_range(0.1, 0.7)
		blood.show_behind_parent = true
		fling(blood, randf_range(PI / 2, PI * 3 / 2) if i % 3 else randf() * TAU, randf_range(20.0, 110.0), 8.0 * blood.scale.x, 0.0)
	for i in 22:
		var bit := Sprite2D.new()
		bit.texture = BITS
		bit.hframes = 4
		bit.frame = i % 4
		fling(bit, PI + randf_range(-2.4, 2.4), randf_range(40.0, 190.0), 3.0, 0.5)

## Slides a piece away from the head. Walls stop it, or turn it back with part of the distance left
func fling(piece: Sprite2D, angle: float, distance: float, radius: float, bounce: float) -> void:
	add_child(piece)
	piece.position = HEAD
	var margin := radius * global_scale.x
	var from := piece.global_position
	var motion := Vector2.from_angle(global_rotation + angle) * distance
	var tween := piece.create_tween()
	var time := 0.12 if bounce == 0.0 else 0.45
	tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	var hit := cast(from, motion, margin)
	if hit.is_empty():
		tween.tween_property(piece, "global_position", from + motion, time)
	else:
		var left: Vector2 = (from + motion - hit.point).bounce(hit.normal) * bounce
		var second := cast(hit.point, left, margin)
		tween.tween_property(piece, "global_position", hit.point, time * 0.4).set_trans(Tween.TRANS_LINEAR)
		tween.tween_property(piece, "global_position", hit.point + left if second.is_empty() else second.point, time * 0.6)
	piece.create_tween().tween_property(piece, "rotation", randf_range(-8.0, 8.0), time).set_ease(Tween.EASE_OUT)

## Where a piece of this size touches a wall, empty if it does not
func cast(from: Vector2, motion: Vector2, margin: float) -> Dictionary:
	var shape := CircleShape2D.new()
	shape.radius = margin
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, from)
	query.motion = motion
	query.collision_mask = 1  # walls
	var space := get_world_2d().direct_space_state
	var free := space.cast_motion(query)
	if free[1] >= 1.0:
		# The check above misses walls that the piece already touches at the start
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + motion, 1))
		return {"point": hit.position + hit.normal * 2.0, "normal": hit.normal} if hit else {}
	query.transform.origin = from + motion * free[1]
	query.motion = Vector2.ZERO
	var rest := space.get_rest_info(query)
	return {"point": from + motion * free[0], "normal": rest.get("normal", -motion.normalized())}
