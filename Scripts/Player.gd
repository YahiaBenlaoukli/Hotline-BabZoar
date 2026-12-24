extends CharacterBody2D
class_name Player

signal lock_on_request

const Effects = preload("res://Scripts/effects.gd")

const SPEED = 500
const DASHSPEED = 1000
const BLOOD_FULL = 100.0  # a dash or teleport kill uses all of it
const BLOOD_PER_KILL = 35.0
const BLOOD_PER_STAIN = 15.0  # for walking through the blood of a kill
const SOAK_REACH = 80.0
const STRIKE_GAP = 50.0  # where the teleport kill stops before the enemy
const DASH_REACH = 60.0  # how close it knocks enemies out
const DASH_COLOR = Color(0.06, 0.05, 0.1)
const STEP_LENGTH = 170.0
const PRINT_LENGTH = 55.0  # between bloody footprints
const BLOODY_STEPS = 12
const ADRENALINE_SPEED = 1.2  # times the normal speed
const DRIP_TIME = 0.15  # between drops of blood, slower when standing still
const BURST_TIME = 1.0  # safe after an adrenaline burst, or the next bullet kills anyway

var is_dashing : bool = false
var adrenaline := false  # the next hit does not kill, the HUD sets it from the combo
var burst_left := 0.0
var bleeding := false  # after an adrenaline burst, until the level is over
var drip_left := 0.0
var nearby_pickups: Array = []
var input: Vector2
var current_target: CharacterBody2D = null
var dash_duration = 0.25
var dash_timer = 0.0    
var blood_meter := 0.0
var dash_direction := Vector2.ZERO
var ghost_time := 0.0
var dash_hits: Array = []
var original_collision_layer
var original_collision_mask

@onready var sprite_2d = $Sprite2D
@onready var animation_player = $AnimationPlayer
@onready var health = $Health
@onready var team = $Team
@onready var cursor = $Cursor
@onready var weapon: Weapon = get_node_or_null("Weapon")
@onready var dash_smoke: CPUParticles2D = $DashSmoke

var new_weapon : Weapon = null
var step_distance := 0.0
var print_distance := 0.0
var bloody_steps := 0
var trigger_held := false  # pressed while no dialogue was open

var weapon_scene = preload("res://Scenes/weapon.tscn")
var assault_weapon = preload("res://Scenes/assault.tscn")
var revolver_weapon = preload("res://Scenes/revolver.tscn")
var melee_weapon = preload("res://Scenes/melee.tscn")
var pistol_pickup_scene = preload("res://Scenes/pick_up_pis.tscn")
var deathexplosion = preload("res://Scenes/characterexp.tscn")
var blood_stain_scene = preload("res://Scenes/blood_stain.tscn")
var player_death_scene = preload("res://Scenes/player_death.tscn")

func _ready():
	cursor.initialize(self, team.team)
	original_collision_layer = collision_layer
	original_collision_mask = collision_mask
	Globals.player = self
	Globals.enemy_killed.connect(func(_location): fill_blood(BLOOD_PER_KILL))
func get_input():
	input.x = Input.get_action_strength("Right") - Input.get_action_strength("Left")
	input.y = Input.get_action_strength("Down") - Input.get_action_strength("Up")
	return input.normalized()

func _physics_process(delta):
	var player_input = get_input()
	soak_blood()
	burst_left = maxf(burst_left - delta, 0.0)
	show_adrenaline()
	velocity = player_input * SPEED
	if adrenaline and not is_dashing:
		velocity *= ADRENALINE_SPEED
		ghost_time -= delta
		if ghost_time <= 0.0 and player_input != Vector2.ZERO:
			ghost_time = 0.06
			leave_ghosts(0.35)
	if bleeding:
		bleed(delta)
	if is_dashing:
		velocity = dash_direction * DASHSPEED
		dash_timer += delta
		ghost_time -= delta
		if ghost_time <= 0.0:
			ghost_time = 0.03
			leave_ghosts()
		knock_out_enemies()
		if dash_timer >= dash_duration:
			end_dash()
	
	if trigger_held and Input.is_action_pressed("Shoot") and can_shoot() and weapon.type == Globals.WeaponType.ASSAULT:
		var target_pos: Vector2
		if current_target and is_instance_valid(current_target):
			target_pos = current_target.global_position
		else:
			target_pos = get_global_mouse_position()
		weapon.shoot(target_pos)
	
	var target_angle: float
	if current_target and is_instance_valid(current_target):
		target_angle = (current_target.global_position - global_position).angle()
	else:
		target_angle = (get_global_mouse_position() - global_position).angle()
	rotation = lerp_angle(rotation, target_angle, 0.5)
	animation_update()
	move_and_slide()
	leave_footprints(get_real_velocity() * delta)
	step_distance += get_real_velocity().length() * delta
	if step_distance > STEP_LENGTH:
		step_distance = 0.0
		if is_dashing:
			return
		var ground = get_tree().get_first_node_in_group("navigation_source")
		var on_floor: bool = ground != null and ground.is_floor(global_position)
		Globals.play("step_floor" if on_floor else "step_grass%d" % randi_range(1, 3), global_position)
	
func _input(event):
	if event.is_action("Shoot"):
		trigger_held = event.is_pressed() and Dialogic.current_timeline == null
	if event.is_action_pressed("Shoot") and can_shoot() and weapon.type != Globals.WeaponType.ASSAULT:
		var target_pos: Vector2
		if current_target and is_instance_valid(current_target):
			target_pos = current_target.global_position
		else:
			target_pos = get_global_mouse_position()
		weapon.shoot(target_pos)
	
	if event.is_action_pressed("Shoot") and can_shoot() and weapon.current_ammo == 0 and weapon.type != Globals.WeaponType.MELEE:
		Globals.play("empty")
	
	if event.is_action_pressed("Lock_on"):
		lock_on_request.emit()
	
	if event.is_action_pressed("pick_up"):
		if is_instance_valid(weapon):
			var target_pos : Vector2
			if current_target and is_instance_valid(current_target):
				target_pos = current_target.global_position
			else:
				target_pos = get_global_mouse_position()
			var thrown = pistol_pickup_scene.instantiate()
			thrown.weapon_type = weapon.type
			thrown.weapon_ammo = weapon.current_ammo
			thrown.position = global_position
			get_tree().current_scene.add_child(thrown)
			thrown.throw(target_pos - global_position)
			weapon.queue_free()
		if nearby_pickups.size() > 0:
			print("in picking")
			pick_up_weapon()
	
	if event.is_action_pressed("Dash") and !is_dashing and blood_meter >= BLOOD_FULL and Globals.is_dash_unlocked:
		if can_strike():
			shadow_strike()
		else:
			start_dash()

## After walking through blood, fainter with every step
func leave_footprints(motion: Vector2) -> void:
	print_distance += motion.length()
	if bloody_steps == 0 or is_dashing or print_distance < PRINT_LENGTH:
		return
	print_distance = 0.0
	Effects.footprint(get_tree().current_scene, global_position, motion, 0.8 * bloody_steps / BLOODY_STEPS, bloody_steps % 2 == 0)
	bloody_steps -= 1

func fill_blood(amount: float) -> void:
	blood_meter = minf(blood_meter + amount, BLOOD_FULL)

## Each stain fills the meter once and turns pale. A full meter leaves it for later
func soak_blood() -> void:
	for stain in get_tree().get_nodes_in_group("blood"):
		if global_position.distance_to(stain.global_position) < SOAK_REACH:
			bloody_steps = BLOODY_STEPS
		if blood_meter < BLOOD_FULL and global_position.distance_to(stain.global_position) < SOAK_REACH:
			stain.remove_from_group("blood")
			stain.create_tween().tween_property(stain, "modulate:a", 0.3, 0.4)
			fill_blood(BLOOD_PER_STAIN)

## Needs a crowbar, a locked enemy and no wall in between
func can_strike() -> bool:
	if not can_shoot() or weapon.type != Globals.WeaponType.MELEE or not is_instance_valid(current_target):
		return false
	var wall_check := PhysicsRayQueryParameters2D.create(global_position, current_target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(wall_check).is_empty()

## Teleports to the locked enemy and kills it
func shadow_strike() -> void:
	var victim := current_target
	var path := victim.global_position - global_position
	var start := global_position
	rotation = path.angle()
	dash_smoke.restart()
	for step in range(0, int(path.length() - STRIKE_GAP), 45):
		global_position = start + path.normalized() * step
		leave_ghosts()
	global_position = start + path.normalized() * maxf(path.length() - STRIKE_GAP, 0.0)
	blood_meter = 0.0
	weapon.shoot(victim.global_position)  # the swing
	weapon.already_hit.append(victim)  # the teleport is the hit
	Globals.play("dash", global_position)
	Globals.play("hit", victim.global_position)
	victim.handle_hit(global_position, true)

## A short burst through enemies and bullets, but not through walls
func start_dash() -> void:
	is_dashing = true
	dash_timer = 0.0
	ghost_time = 0.0
	blood_meter = 0.0
	dash_hits.clear()
	dash_direction = get_input()
	if dash_direction == Vector2.ZERO:
		dash_direction = Vector2.from_angle(rotation)
	collision_layer = 0
	collision_mask = 1
	set_dash_color(DASH_COLOR)
	dash_smoke.restart()
	Globals.play("dash", global_position)
	Globals.shake(5.0)

func end_dash() -> void:
	is_dashing = false
	collision_layer = original_collision_layer
	collision_mask = original_collision_mask
	set_dash_color(Color.WHITE)
	dash_smoke.restart()

func set_dash_color(color: Color) -> void:
	sprite_2d.modulate = color
	if is_instance_valid(weapon):
		weapon.modulate = color

## Everyone the dash passes is stunned, once per dash and not through walls
func knock_out_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy in dash_hits or not enemy.has_node("Ai") or global_position.distance_to(enemy.global_position) > DASH_REACH:
			continue
		var wall_check := PhysicsRayQueryParameters2D.create(global_position, enemy.global_position, 1)
		if get_world_2d().direct_space_state.intersect_ray(wall_check):
			continue
		dash_hits.append(enemy)
		enemy.ai.stun()
		Globals.shake(10.0)

## Black copies of the player and the gun that stay behind and fade
func leave_ghosts(strength := 0.6) -> void:
	var sprites := [sprite_2d]
	if is_instance_valid(weapon) and weapon.sprite_2d.visible:
		sprites.append(weapon.sprite_2d)
	for sprite: Sprite2D in sprites:
		var ghost := Sprite2D.new()
		ghost.texture = sprite.texture
		ghost.hframes = sprite.hframes
		ghost.frame = sprite.frame
		ghost.modulate = Color(DASH_COLOR, strength)
		ghost.z_index = z_index - 1
		get_tree().current_scene.add_child(ghost)
		ghost.global_transform = sprite.global_transform
		var tween := ghost.create_tween()
		tween.tween_property(ghost, "modulate:a", 0.0, 0.35)
		tween.tween_callback(ghost.queue_free)

func can_shoot() -> bool:
	return is_instance_valid(weapon) and Dialogic.current_timeline == null

func register_pickup(pickup):
	if not pickup in nearby_pickups:
		print("weapon ready to be picked")
		nearby_pickups.append(pickup)
		print(pickup)

func unregister_pickup(pickup):
	if pickup in nearby_pickups:
		nearby_pickups.erase(pickup)


func get_team() -> int:
	return team.team

func handle_hit(bullet_position : Vector2, _by_crowbar := false):
	if is_queued_for_deletion():
		return  # two bullets in the same frame
	if burst_left > 0.0:
		return
	if adrenaline:
		survive_hit()
		return
	var blood_stain = blood_stain_scene.instantiate()
	blood_stain.global_position = global_position
	var player_dead = player_death_scene.instantiate()
	player_dead.global_position = global_position
	
	# Calculate the direction from the actor to the bullet source
	var hit_direction: Vector2

	hit_direction = -(global_position - bullet_position).normalized()
	
	# Set rotation based on hit direction (body falls away from impact)
	var rotation_angle = hit_direction.angle()
	blood_stain.rotation = rotation_angle
	player_dead.rotation = rotation_angle
	
	get_tree().current_scene.add_child(blood_stain)
	get_tree().current_scene.add_child(player_dead)
	queue_free()
	Globals.play("kill", global_position)
	Globals.play("hurt")
	Globals.shake(16.0)
	Globals.player_died.emit()

func survive_hit() -> void:
	adrenaline = false
	burst_left = BURST_TIME
	bleeding = true
	dash_smoke.restart()
	Globals.play("adrenaline")
	Globals.shake(18.0)
	Globals.freeze(0.25, 0.35)
	Globals.adrenaline_burst.emit(global_position)

func bleed(delta: float) -> void:
	drip_left -= delta * (1.0 if velocity else 0.3)
	if drip_left <= 0.0:
		drip_left = DRIP_TIME * randf_range(0.6, 1.4)
		Effects.drip(get_tree().current_scene, global_position)

## Glows while the next hit is survived, blinks while nothing hurts
func show_adrenaline() -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
	if burst_left > 0.0:
		sprite_2d.self_modulate = Color(1.0, 0.3, 0.3, 0.35 + 0.65 * pulse)
	elif adrenaline:
		sprite_2d.self_modulate = Color.WHITE.lerp(Color(1.0, 0.45, 0.1), pulse)
	else:
		sprite_2d.self_modulate = Color.WHITE

func equip_weapon(weapon_name: Globals.WeaponType, weapon_ammo: int):
	if weapon_name == Globals.WeaponType.PISTOL:
		new_weapon = weapon_scene.instantiate()
	elif weapon_name == Globals.WeaponType.ASSAULT:
		new_weapon = assault_weapon.instantiate()
	elif weapon_name == Globals.WeaponType.REVOLVER:
		new_weapon = revolver_weapon.instantiate()
	elif weapon_name == Globals.WeaponType.MELEE:
		new_weapon = melee_weapon.instantiate()
	new_weapon.initialize(team.team, weapon_ammo)
	new_weapon.type = weapon_name
	if weapon:
		remove_child(weapon)
		weapon.queue_free()
	add_child(new_weapon)
	weapon = new_weapon
	if weapon.type in [Globals.WeaponType.PISTOL, Globals.WeaponType.REVOLVER]:
		weapon.position = Vector2(16.333,5)  # Adjust position relative to player
	elif weapon.type == Globals.WeaponType.ASSAULT:
		weapon.position = Vector2(26.333, 3)
	weapon.sprite_2d.visible = true

func animation_update():
	if !weapon:
		animation_player.play("Idle" if velocity.length() == 0 else "Walking")
	if weapon:
		if weapon.type in [Globals.WeaponType.PISTOL, Globals.WeaponType.REVOLVER]:
			animation_player.play("Holding_one_hand" if velocity.length() == 0 else "Walking_one_hand")
		elif weapon.type == Globals.WeaponType.ASSAULT:
			animation_player.play("two_hand_idle" if velocity.length() == 0 else "two_hand_walking")
		elif weapon.type == Globals.WeaponType.MELEE:
			if weapon.is_swinging():
				animation_player.play("melee_attack")
			else:
				animation_player.play("melee_idle" if velocity.length() == 0 else "melee_walking")

func pick_up_weapon()->void:
	var closest_pickup = nearby_pickups[0]
	equip_weapon(closest_pickup.weapon_type, closest_pickup.weapon_ammo)
	closest_pickup.queue_free()
	nearby_pickups.erase(closest_pickup)
	Globals.play("pickup" if weapon.type == Globals.WeaponType.MELEE else "pickup_gun")

func throw_weapon() -> void:
	print("weapon thrownzd")

func explode() -> void:
	var _particle = deathexplosion.instantiate()
	_particle.position = global_position
	_particle.rotation = global_rotation
	_particle.emitting = true
	Globals.play("kill", global_position)
	get_tree().current_scene.add_child(_particle)
	Effects.leave_body(self, player_death_scene.instantiate(), global_rotation)
	
	queue_free()

func _exit_tree() -> void:
	Globals.player = null
