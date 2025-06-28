extends Node2D

signal state_changed(new_state)

const SPEED = 150
const MIN_PATROL_DISTANCE = 150
const MAX_PATROL_DISTANCE = 200
const MAX_PATROL_ATTEMPTS = 8  # Maximum attempts to find valid patrol location
const PATROL_TIMEOUT = 5.0     # Max time to try reaching a patrol point

enum State {
	NONE,
	PATROL,
	ENGAGE,
	STUNNED,
	FOLLOW
}

@onready var player_detection_zone = $PlayerDetectionZone
@onready var patrol_timer = $PatrolTimer
@onready var animation_player = $"../AnimationPlayer"
@onready var return_timer = $ReturnTimer
@onready var follow_timer: Timer = $FollowTimer
@onready var navigation_agent_2d: NavigationAgent2D = $NavigationAgent2D
@onready var vision_ray: RayCast2D = $VisionRayCast2D
@onready var vision_timer: Timer = $VisionTimer
@onready var stunnedtimer: Timer = $Stunnedtimer
@onready var patrol_timeout_timer: Timer = Timer.new()  # New timer for patrol timeout

var target: CharacterBody2D = null
var weapon: Weapon = null
var actor = null
var team : int = -1
var follow : bool = false
var followzone_entered : bool = false
var new_velocity

var origin: Vector2 = Vector2.ZERO
var patrol_location: Vector2 = Vector2.ZERO
var patrol_location_reached = true
var is_returning: bool = false

var current_state = State.NONE : set = set_state

var current_agent_position : Vector2
var next_path_position : Vector2

var can_see_player : bool = false
var is_detected : bool = false
var player_in_detection_zone : bool = false  # Track if player is physically in zone

var is_stunned : bool = false

func _ready():
	# Setup patrol timeout timer
	add_child(patrol_timeout_timer)
	patrol_timeout_timer.wait_time = PATROL_TIMEOUT
	patrol_timeout_timer.one_shot = true
	patrol_timeout_timer.timeout.connect(_on_patrol_timeout)
	
	# Start vision timer for continuous vision checks
	vision_timer.start()
	set_state(State.PATROL)

func _physics_process(delta):
	# Don't process anything if stunned
	if is_stunned:
		handle_stunned_state()
		return
	
	# Always check vision if we have a target
	if target:
		check_vision()
		
		# Update detection status based on vision and zone presence
		update_detection_status()
	
	match current_state:
		State.PATROL:
			handle_patrol_state()
		State.ENGAGE:
			handle_engage_state()
		State.FOLLOW:
			handle_follow_state()
		State.STUNNED:
			handle_stunned_state()
		State.NONE:
			# In NONE state, just idle
			if animation_player:
				animation_player.play("Idle")
			if actor:
				actor.velocity = lerp(actor.velocity, Vector2.ZERO, 0.1)
		_:
			print("Error: State doesn't exist.")

func update_detection_status():
	if not target or is_stunned:  # Don't update detection if stunned
		return
	
	# Player is detected only if they're in the zone AND visible
	var should_be_detected = player_in_detection_zone and can_see_player
	
	# Handle detection state changes
	if should_be_detected and not is_detected:
		# Just detected player
		is_detected = true
		set_state(State.ENGAGE)
	elif not should_be_detected and is_detected:
		# Lost detection of player
		is_detected = false
		if current_state == State.ENGAGE:
			set_state(State.FOLLOW)

func handle_patrol_state():
	if not patrol_location_reached and is_instance_valid(navigation_agent_2d) and actor:
		if animation_player:
			animation_player.play("Walking")
		
		navigation_agent_2d.target_position = patrol_location
		current_agent_position = actor.global_position
		next_path_position = navigation_agent_2d.get_next_path_position()
		new_velocity = current_agent_position.direction_to(next_path_position) * SPEED
		
		if navigation_agent_2d.avoidance_enabled:
			navigation_agent_2d.set_velocity(new_velocity)
		else:
			_on_navigation_agent_2d_velocity_computed(new_velocity)
		
		actor.rotate_toward(patrol_location)
		actor.move_and_slide()
		
		if navigation_agent_2d.is_navigation_finished():
			if animation_player:
				animation_player.play("Idle")
			patrol_location_reached = true
			actor.velocity = lerp(actor.velocity, Vector2.ZERO, 0.1)
			navigation_agent_2d.set_velocity(Vector2.ZERO)
			patrol_timeout_timer.stop()  # Stop timeout timer when reached
			
			if is_returning:
				return_timer.start(2.0)
				is_returning = false
			else:
				patrol_timer.start()

func handle_engage_state():
	if target != null and weapon != null and not is_stunned and actor:
		if animation_player:
			animation_player.play("Idle")
		
		# Stop movement when engaging
		actor.velocity = lerp(actor.velocity, Vector2.ZERO, 0.1)
		navigation_agent_2d.set_velocity(Vector2.ZERO)
		actor.rotate_toward(target.global_position)
		
		if can_see_player:
			if abs(actor.rotation - (target.global_position - actor.global_position).angle()) < 0.1:
				var timer_timeout = timer_duration(weapon)
				actor.shoot_at_target(target, timer_timeout)
		else:
			# Lost sight of player, switch to follow
			set_state(State.FOLLOW)
	else:
		# Missing target or weapon, go to follow or patrol
		if target:
			set_state(State.FOLLOW)
		else:
			set_state(State.PATROL)

func handle_follow_state():
	if target != null and is_instance_valid(navigation_agent_2d) and actor:
		if animation_player:
			animation_player.play("Walking")
		
		navigation_agent_2d.target_position = target.global_position
		current_agent_position = actor.global_position
		next_path_position = navigation_agent_2d.get_next_path_position()
		new_velocity = current_agent_position.direction_to(next_path_position) * SPEED
		
		if navigation_agent_2d.avoidance_enabled:
			navigation_agent_2d.set_velocity(new_velocity)
		else:
			_on_navigation_agent_2d_velocity_computed(new_velocity)
		
		actor.rotate_toward(target.global_position)
		actor.move_and_slide()
		
		# If we can see the player while following, engage
		if can_see_player and is_detected:
			set_state(State.ENGAGE)
	else:
		# Lost target, return to patrol
		set_state(State.PATROL)

func handle_stunned_state():
	if actor and animation_player:
		animation_player.play("Idle")
		actor.apply_stun_effect()
		# Ensure the actor stays completely still
		actor.velocity = Vector2.ZERO
		if navigation_agent_2d:
			navigation_agent_2d.set_velocity(Vector2.ZERO)
		# Don't process any other actions while stunned
		return

func set_state(new_state: State):
	if new_state == current_state:
		return
	
	# Don't allow state changes while stunned (except to/from stunned)
	if is_stunned and new_state != State.STUNNED:
		return
	
	var old_state = current_state
	
	# Exit current state
	match old_state:
		State.ENGAGE:
			patrol_timer.stop()
		State.PATROL:
			patrol_timer.stop()
			patrol_timeout_timer.stop()  # Stop timeout when leaving patrol
		State.FOLLOW:
			pass # No cleanup needed
		State.STUNNED:
			stunnedtimer.stop()
	
	# Enter new state
	match new_state:
		State.PATROL:
			if origin == Vector2.ZERO:
				origin = global_position
			patrol_timer.start()
			patrol_location_reached = true
			is_stunned = false
		State.ENGAGE:
			is_stunned = false
		State.FOLLOW:
			is_stunned = false
		State.STUNNED:
			stunnedtimer.start()
			is_stunned = true
			# Stop all movement and actions when stunned
			if actor:
				actor.velocity = Vector2.ZERO
			if navigation_agent_2d:
				navigation_agent_2d.set_velocity(Vector2.ZERO)
			# Stop all timers when stunned
			patrol_timer.stop()
			patrol_timeout_timer.stop()
			follow_timer.stop()
		State.NONE:
			is_stunned = false
	
	current_state = new_state
	emit_signal("state_changed", current_state)
	print("State changed to: ", State.keys()[current_state])

func initialize(actor_node: CharacterBody2D, weapon_node: Weapon, team_id: int):
	self.actor = actor_node
	self.weapon = weapon_node
	self.team = team_id
	if weapon:
		weapon.out_of_ammo.connect(handle_reload)

func handle_reload():
	if weapon:
		weapon.reload()

# New function to validate patrol location using raycast
func is_patrol_location_valid(location: Vector2) -> bool:
	if not vision_ray:
		return true  # If no raycast, assume valid
	
	# Cast ray from current position to patrol location
	var original_target = vision_ray.target_position
	var original_enabled = vision_ray.enabled
	
	vision_ray.enabled = true
	vision_ray.target_position = to_local(location)
	vision_ray.force_raycast_update()
	
	var is_valid = not vision_ray.is_colliding()
	
	# Restore original raycast settings
	vision_ray.target_position = original_target
	vision_ray.enabled = original_enabled
	
	return is_valid

# Modified function to generate valid patrol location
func generate_valid_patrol_location() -> Vector2:
	var attempts = 0
	var valid_location = origin
	
	while attempts < MAX_PATROL_ATTEMPTS:
		var direction = Vector2.RIGHT.rotated(randf_range(0, TAU))
		var distance = randf_range(MIN_PATROL_DISTANCE, MAX_PATROL_DISTANCE)
		var potential_location = origin + direction * distance
		
		if is_patrol_location_valid(potential_location):
			valid_location = potential_location
			break
		
		attempts += 1
	
	# If no valid location found after max attempts, use a closer location
	if attempts >= MAX_PATROL_ATTEMPTS:
		print("Warning: Could not find valid patrol location, using closer fallback")
		var direction = Vector2.RIGHT.rotated(randf_range(0, TAU))
		var distance = MIN_PATROL_DISTANCE * 0.5  # Use half the minimum distance
		valid_location = origin + direction * distance
	
	return valid_location

func _on_patrol_timer_timeout():
	patrol_location = generate_valid_patrol_location()
	patrol_location_reached = false
	
	# Start timeout timer to prevent getting stuck
	patrol_timeout_timer.start()

# New function to handle patrol timeout
func _on_patrol_timeout():
	print("Patrol timeout - generating new patrol location")
	patrol_location_reached = true  # Force end current patrol
	patrol_timer.start(1.0)  # Start new patrol after short delay

# Modified detection zone functions to only track zone presence
func _on_detection_zone_body_entered(body):
	if body.has_method("get_team") and body.get_team() != team:
		player_in_detection_zone = true
		target = body
		follow = false
		# Don't immediately set state - let update_detection_status handle it based on vision

func _on_detection_zone_body_exited(body):
	if target and body == target:
		player_in_detection_zone = false
		# Don't immediately change states - let update_detection_status handle it
		follow_timer.start()

func _on_followzone_body_entered(body: Node2D) -> void:
	followzone_entered = true
	if body.has_method("get_team") and body.get_team() != team and follow:
		target = body
		set_state(State.FOLLOW)

func _on_followzone_body_exited(body: Node2D) -> void:
	followzone_entered = false
	if body.has_method("get_team") and body.get_team() != team and body == target and follow and !is_stunned:
		if current_state == State.FOLLOW:
			is_returning = true
			patrol_location = target.global_position
			patrol_location_reached = false
			set_state(State.PATROL)

func _on_return_timer_timeout():
	origin = global_position
	patrol_timer.start()

func _on_follow_timer_timeout() -> void:
	if followzone_entered:
		set_state(State.FOLLOW)
	elif not is_detected:
		# If not detected and follow timer expired, return to patrol
		set_state(State.PATROL)
	follow = true

func _on_navigation_agent_2d_velocity_computed(safe_velocity: Vector2) -> void:
	if actor:
		actor.velocity = safe_velocity

func timer_duration(weapon: Weapon) -> float:
	if weapon:
		match weapon.type:
			Globals.WeaponType.PISTOL:
				return 0.4
			Globals.WeaponType.ASSAULT:
				return 0.2
	return 0.0

func check_vision():
	if not target or not vision_ray:
		can_see_player = false
		return
	 
	vision_ray.target_position = to_local(target.global_position)
	vision_ray.force_raycast_update()
	
	can_see_player = (vision_ray.get_collider() == target)

func _on_vision_timer_timeout() -> void:
	# Vision timer provides regular vision checks
	if target:
		check_vision()

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.has_method("throw") and body.linear_velocity.length() > 100:
		print("stunned")
		set_state(State.STUNNED)

func _on_stunnedtimer_timeout() -> void:
	is_stunned = false
	print("Stun effect worn off")
	
	# Determine next state based on current situation
	if target and player_in_detection_zone and can_see_player:
		# Player is still visible and in range - engage immediately
		set_state(State.ENGAGE)
	elif target and (player_in_detection_zone or followzone_entered):
		# Player is nearby but not visible - follow
		set_state(State.FOLLOW)
	else:
		# No immediate threat - return to patrol
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			target = players[0]
			set_state(State.FOLLOW)
		else:
			set_state(State.PATROL)
