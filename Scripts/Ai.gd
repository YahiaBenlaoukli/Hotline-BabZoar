extends Node2D

enum State { PATROL, ENGAGE, FOLLOW, SEARCH, STUNNED, TRACK }

# Movement
const PATROL_SPEED := 130.0
const CHASE_SPEED := 230.0
const TRACK_SPEED := 200.0  # following blood
const RUSH_SPEED := 290.0  # chase speed of melee enemies
const STRAFE_SPEED := 110.0
const ACCELERATION := 900.0
const TURN_SPEED := 9.0
# Senses
const VIEW_HALF_ANGLE := deg_to_rad(80)  # only limits calm enemies
const CLOSE_RANGE := 130.0               # noticed from any direction
const HEARING_RANGE := 600.0
const BLOOD_RANGE := 200.0               # sees the drops of a bleeding player
const BLOOD_CHECK_TIME := 0.25
# Combat
const REACTION_TIME := 0.3
const LOSE_SIGHT_DELAY := 0.5
const MIN_RANGE := 150.0
const MAX_RANGE := 300.0
const SWING_RANGE := 75.0
# Durations
const SEARCH_TIME := 7.0
const STUN_TIME := 3.0
const STAGGER_TIME := 0.7  # a heavy who loses his helmet
const STUCK_TIME := 0.8

@onready var animation_player = $"../AnimationPlayer"
@onready var navigation_agent_2d: NavigationAgent2D = $NavigationAgent2D
@onready var vision_ray: RayCast2D = $VisionRayCast2D

var target: CharacterBody2D = null
var weapon: Weapon = null
var actor: CharacterBody2D = null
var team : int = -1
var chase_speed := CHASE_SPEED

var current_state := State.PATROL
var state_time := 0.0
var in_detection_zone := false
var in_follow_zone := false
var can_see_player := false
var unseen_time := 0.0
var last_known := Vector2.ZERO
var followed_blood := 0  # when the last drop he went to fell
var blood_check := randf() * BLOOD_CHECK_TIME  # not all guards in the same frame

var origin := Vector2.ZERO
var destination := Vector2.INF
var wait_time := 1.0      # pause before walking to the next point
var look_angle := 0.0     # direction to look around while pausing
var strafe_side := 1.0
var strafe_time := 0.0
var stuck_time := 0.0
var stuck_position := Vector2.ZERO

func _ready():
	add_to_group("hearing")

func initialize(actor_node: CharacterBody2D, weapon_node: Weapon, team_id: int):
	actor = actor_node
	weapon = weapon_node
	team = team_id
	origin = actor.global_position
	look_angle = actor.rotation
	if weapon.type == Globals.WeaponType.MELEE:
		chase_speed = RUSH_SPEED
	navigation_agent_2d.max_speed = chase_speed
	weapon.out_of_ammo.connect(weapon.reload)

func _physics_process(delta):
	state_time += delta
	can_see_player = check_vision()
	if can_see_player:
		unseen_time = 0.0
		last_known = target.global_position
	else:
		unseen_time += delta
		# Still guesses where the player went for a moment after losing sight
		if is_instance_valid(target) and unseen_time < LOSE_SIGHT_DELAY and current_state in [State.ENGAGE, State.FOLLOW]:
			last_known = target.global_position

	if can_see_player and current_state not in [State.ENGAGE, State.STUNNED]:
		set_state(State.ENGAGE)
	if current_state in [State.PATROL, State.SEARCH, State.TRACK]:
		look_for_blood(delta)

	var desired := Vector2.ZERO
	match current_state:
		State.PATROL: desired = patrol(delta)
		State.ENGAGE: desired = engage(delta)
		State.FOLLOW: desired = follow(delta)
		State.SEARCH: desired = search(delta)
		State.STUNNED: stunned()
		State.TRACK: desired = track(delta)

	var swinging: bool = weapon.type == Globals.WeaponType.MELEE and weapon.is_swinging()
	if swinging:
		desired = Vector2.ZERO

	update_stuck(desired, delta)
	if swinging:
		animation_player.play("Attack")
	else:
		animation_player.play("Idle" if desired == Vector2.ZERO else "Walking")
	var velocity := actor.velocity.move_toward(desired, ACCELERATION * delta)
	if navigation_agent_2d.is_navigation_finished():
		actor.velocity = velocity  # the agent only handles velocities while it has a path
	else:
		navigation_agent_2d.set_velocity(velocity)  # answers in velocity_computed, avoiding other enemies

func set_state(new_state: State):
	if new_state == current_state:
		return
	current_state = new_state
	state_time = 0.0
	stuck_time = 0.0
	wait_time = 0.0
	destination = Vector2.INF
	look_angle = actor.rotation

#region States: each returns the velocity the enemy wants
func patrol(delta) -> Vector2:
	return wander(origin, 100.0, 200.0, PATROL_SPEED, delta)

func search(delta) -> Vector2:
	if state_time > SEARCH_TIME:
		set_state(State.PATROL)
		return Vector2.ZERO
	return wander(last_known, 60.0, 220.0, PATROL_SPEED * 1.3, delta)

func follow(delta) -> Vector2:
	var velocity := walk_to(last_known, chase_speed, delta)
	if velocity == Vector2.ZERO:
		set_state(State.SEARCH)
		wait_time = 1.0
	return velocity

## From drop to drop, look_for_blood() moves last_known on to newer ones
func track(delta) -> Vector2:
	var velocity := walk_to(last_known, TRACK_SPEED, delta)
	if velocity == Vector2.ZERO:
		set_state(State.SEARCH)
	return velocity

func engage(delta) -> Vector2:
	if unseen_time > LOSE_SIGHT_DELAY or not is_instance_valid(target):
		set_state(State.FOLLOW)
		return Vector2.ZERO

	var to_target := last_known - actor.global_position
	var distance := to_target.length()
	if weapon.type == Globals.WeaponType.MELEE:
		return rush(to_target, delta)
	if can_see_player and state_time > REACTION_TIME and absf(angle_difference(actor.rotation, to_target.angle())) < 0.12:
		actor.shoot_at_target(target, timer_duration(weapon))

	if not can_see_player or distance > MAX_RANGE:
		var velocity := walk_to(last_known, CHASE_SPEED, delta, false)
		face(to_target.angle(), delta)
		return velocity
	face(to_target.angle(), delta)
	if distance < MIN_RANGE or weapon.current_ammo == 0:
		return -to_target.normalized() * CHASE_SPEED

	strafe_time -= delta
	if strafe_time <= 0.0:
		strafe_time = randf_range(0.7, 1.6)
		strafe_side = -strafe_side
	return to_target.normalized().orthogonal() * strafe_side * STRAFE_SPEED

func rush(to_target: Vector2, delta) -> Vector2:
	face(to_target.angle(), delta)
	if not can_see_player or to_target.length() > SWING_RANGE:
		return walk_to(last_known, chase_speed, delta, false)
	if state_time > REACTION_TIME and absf(angle_difference(actor.rotation, to_target.angle())) < 0.4:
		actor.shoot_at_target(target, timer_duration(weapon))
	return Vector2.ZERO

func stunned() -> void:
	if weapon.type == Globals.WeaponType.MELEE:
		weapon.cancel()
	actor.velocity = Vector2.ZERO
	actor.apply_stun_effect()
	if state_time < (STAGGER_TIME if actor.heavy else STUN_TIME):
		return
	var player = get_tree().get_first_node_in_group("player")
	if player:
		last_known = player.global_position
		set_state(State.FOLLOW)
	else:
		set_state(State.PATROL)
#endregion

#region Movement
## Walks between random reachable points around center, pausing to look around
func wander(center: Vector2, min_distance: float, max_distance: float, speed: float, delta) -> Vector2:
	if wait_time > 0.0:
		wait_time -= delta
		face(look_angle + sin(state_time * 1.8) * 0.9, delta)
		return Vector2.ZERO
	if destination == Vector2.INF:
		destination = random_reachable_point(center, min_distance, max_distance)
	var velocity := walk_to(destination, speed, delta)
	if velocity == Vector2.ZERO:
		pause()
	return velocity

func pause() -> void:
	destination = Vector2.INF
	wait_time = randf_range(1.0, 2.5)
	look_angle = actor.rotation

## Returns zero once arrived (or as close as the navigation mesh allows)
func walk_to(location: Vector2, speed: float, delta, turn := true) -> Vector2:
	if navigation_agent_2d.target_position.distance_to(location) > 16.0:
		navigation_agent_2d.target_position = location
	if navigation_agent_2d.is_navigation_finished():
		return Vector2.ZERO
	var direction := actor.global_position.direction_to(navigation_agent_2d.get_next_path_position())
	if turn:
		face(direction.angle(), delta)
	return direction * speed

func random_reachable_point(center: Vector2, min_distance: float, max_distance: float) -> Vector2:
	var map := navigation_agent_2d.get_navigation_map()
	for i in 8:
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(min_distance, max_distance)
		var point := NavigationServer2D.map_get_closest_point(map, center + offset)
		var path := NavigationServer2D.map_get_path(map, center, point, true)
		var length := 0.0
		for j in range(1, path.size()):
			length += path[j - 1].distance_to(path[j])
		# Reject points on the far side of a wall
		if path.size() > 1 and path[-1].distance_to(point) < 10.0 and length < max_distance * 1.5:
			return point
	return center

func face(angle: float, delta) -> void:
	actor.rotation = lerp_angle(actor.rotation, angle, 1.0 - exp(-TURN_SPEED * delta))

func update_stuck(desired: Vector2, delta) -> void:
	if desired == Vector2.ZERO or actor.global_position.distance_to(stuck_position) > 20.0:
		stuck_position = actor.global_position
		stuck_time = 0.0
		return
	stuck_time += delta
	if stuck_time < STUCK_TIME:
		return
	stuck_time = 0.0
	match current_state:
		State.PATROL, State.SEARCH: pause()
		State.FOLLOW, State.TRACK: set_state(State.SEARCH)
		State.ENGAGE: strafe_time = 0.0

func _on_navigation_agent_2d_velocity_computed(safe_velocity: Vector2) -> void:
	# Also emitted (as zero) while there is no path
	if current_state != State.STUNNED and not navigation_agent_2d.is_navigation_finished():
		actor.velocity = safe_velocity
#endregion

#region Senses
func check_vision() -> bool:
	if not is_instance_valid(target):
		return false
	var calm := current_state == State.PATROL
	if not in_detection_zone and (calm or not in_follow_zone):
		return false
	var to_target := target.global_position - actor.global_position
	if calm and to_target.length() > CLOSE_RANGE and absf(angle_difference(actor.rotation, to_target.angle())) > VIEW_HALF_ANGLE:
		return false
	vision_ray.target_position = vision_ray.to_local(target.global_position)
	vision_ray.force_raycast_update()
	return vision_ray.get_collider() == target

## Goes for the newest drop in sight, never back to older ones
func look_for_blood(delta) -> void:
	blood_check -= delta
	if blood_check > 0.0:
		return
	blood_check = BLOOD_CHECK_TIME
	var drops := get_tree().get_nodes_in_group("drips")
	drops.reverse()  # newest first
	for drop: Node2D in drops:
		if drop.get_meta("time") <= followed_blood:
			return
		if actor.global_position.distance_to(drop.global_position) > BLOOD_RANGE:
			continue
		var wall_check := PhysicsRayQueryParameters2D.create(actor.global_position, drop.global_position, 1)
		if get_world_2d().direct_space_state.intersect_ray(wall_check).is_empty():
			followed_blood = drop.get_meta("time")
			last_known = drop.global_position
			set_state(State.TRACK)
			return

## By a dash or a thrown gun. A heavy only gets angry
func stun() -> void:
	if not actor.heavy:
		Globals.play("hit", actor.global_position)
		set_state(State.STUNNED)
		return
	Globals.play("clang", actor.global_position)
	if is_instance_valid(Globals.player):
		hear_noise(Globals.player.global_position, Globals.player.get_team())

## Called on the "hearing" group whenever a gun is fired
func hear_noise(location: Vector2, noise_team: int) -> void:
	if noise_team == team or current_state in [State.ENGAGE, State.STUNNED]:
		return
	if actor.global_position.distance_to(location) < HEARING_RANGE:
		last_known = location
		set_state(State.FOLLOW)

func is_opponent(body: Node2D) -> bool:
	return body.has_method("get_team") and body.get_team() != team

func _on_detection_zone_body_entered(body: Node2D) -> void:
	if is_opponent(body):
		target = body
		in_detection_zone = true

func _on_detection_zone_body_exited(body: Node2D) -> void:
	if body == target:
		in_detection_zone = false

func _on_followzone_body_entered(body: Node2D) -> void:
	if is_opponent(body):
		target = body
		in_follow_zone = true

func _on_followzone_body_exited(body: Node2D) -> void:
	if body == target:
		in_follow_zone = false

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.has_method("can_stun") and body.can_stun():
		if body.weapon_type == Globals.WeaponType.MELEE:
			Globals.play("hit", actor.global_position)
			body.linear_velocity *= body.collision_speed_reduction  # one kill per throw
			actor.handle_hit(body.global_position, true)
		else:
			stun()
#endregion

func timer_duration(gun: Weapon) -> float:
	match gun.type:
		Globals.WeaponType.ASSAULT:
			return 0.2
		Globals.WeaponType.MELEE:
			return 0.9
	return 0.4
