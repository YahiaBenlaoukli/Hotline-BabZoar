extends Object
## Small one-off effects, used through preload()

const CASING := preload("res://Assets/Guns/Casing.png")
const FOOTPRINT := preload("res://Assets/Wrold/Footprint.png")
const BLOOD := preload("res://Assets/Wrold/intanstance.png")
const BLOOD_STAIN := preload("res://Scenes/blood_stain.tscn")
const DEAD := preload("res://Scenes/enemy_death.tscn")
const HEADLESS := preload("res://Scenes/enemy_headless.tscn")
const MAX_CASINGS := 150  # the oldest ones disappear
const MAX_DRIPS := 400

## Sparks where a bullet meets a wall
static func sparks(scene: Node, at: Vector2, normal: Vector2) -> void:
	var burst := CPUParticles2D.new()
	burst.z_index = 11
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 12
	burst.lifetime = 0.25
	burst.direction = normal
	burst.spread = 55.0
	burst.gravity = Vector2.ZERO
	burst.initial_velocity_min = 80.0
	burst.initial_velocity_max = 420.0
	burst.damping_min = 600.0
	burst.damping_max = 900.0
	burst.scale_amount_min = 2.0
	burst.scale_amount_max = 5.0
	burst.color_initial_ramp = Gradient.new()
	burst.color_initial_ramp.colors = [Color(1, 0.95, 0.6), Color(1, 0.55, 0.1)]
	scene.add_child(burst)
	burst.global_position = at
	burst.finished.connect(burst.queue_free)

## An empty casing that flies out of the right side of the gun and stays on the floor
static func casing(scene: Node2D, at: Vector2, shot: Vector2) -> void:
	var motion := shot.rotated(PI / 2 + randf_range(-0.5, 0.5)) * randf_range(30.0, 70.0)
	add_limited(toss(scene, CASING, at, motion), "casings", MAX_CASINGS)

## Something that flies off spinning and stays on the floor. Walls stop it
static func toss(scene: Node2D, texture: Texture2D, at: Vector2, motion: Vector2) -> Sprite2D:
	var hit := scene.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(at, at + motion, 1))
	if hit:
		motion = (hit.position - at) * 0.7
	var thing := decal(scene, texture, at, randf() * TAU)
	var tween := thing.create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(thing, "global_position", at + motion, 0.35)
	tween.tween_property(thing, "rotation", thing.rotation + randf_range(-9.0, 9.0), 0.35)
	return thing

## A drop of the bleeding player. Not in the "blood" group, so it does not fill the meter
static func drip(scene: Node2D, at: Vector2) -> void:
	var drop := decal(scene, BLOOD, at + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 14.0), randf() * TAU)
	drop.scale = Vector2.ONE * randf_range(0.5, 1.4)
	drop.set_meta("time", Time.get_ticks_usec())  # guards follow it from old to new
	add_limited(drop, "drips", MAX_DRIPS)

static func add_limited(sprite: Sprite2D, group: String, most: int) -> void:
	sprite.add_to_group(group)
	var all := sprite.get_tree().get_nodes_in_group(group)
	if all.size() > most:
		all[0].remove_from_group(group)
		all[0].queue_free()

static func footprint(scene: Node2D, at: Vector2, walking: Vector2, strength: float, left: bool) -> void:
	var side := walking.normalized().orthogonal() * (9.0 if left else -9.0)
	decal(scene, FOOTPRINT, at + side, walking.angle()).modulate.a = strength

## The body and its blood. The angle points to whoever did it, the body falls the other way
static func leave_body(victim: Node2D, body: Node2D, angle: float) -> void:
	var scene := victim.get_tree().current_scene
	var stain := BLOOD_STAIN.instantiate()
	stain.global_position = victim.global_position
	stain.rotation = angle
	body.global_position = victim.global_position + wall_push(victim, angle)
	body.rotation = angle
	stain.add_to_group("remains")
	body.add_to_group("remains")
	scene.add_child(stain)
	scene.add_child(body)

## Keeps the lying body off nearby walls. It reaches 72 px behind the enemy and 40 px to the sides
static func wall_push(victim: Node2D, angle: float) -> Vector2:
	var push := Vector2.ZERO
	for reach in [Vector2(-72, 0), Vector2(0, -40), Vector2(0, 40)]:
		var end: Vector2 = victim.global_position + reach.rotated(angle)
		var hit := victim.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(victim.global_position, end, 1))
		if hit:
			push += hit.position - end
	return push

## Lies on the floor, under the characters
static func decal(scene: Node2D, texture: Texture2D, at: Vector2, angle: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.scale = Vector2(3, 3)
	sprite.z_index = -1
	scene.add_child(sprite)
	sprite.global_position = at
	sprite.rotation = angle
	return sprite
