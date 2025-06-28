extends CharacterBody2D
class_name Player

signal lock_on_request

const SPEED = 500
const DASHSPEED = 1000

var is_dashing : bool = false
var nearby_pickups: Array = []
var input: Vector2
var current_target: CharacterBody2D = null
var dash_duration = 1
var dash_timer = 0.0    
var original_collision_layer
var original_collision_mask

@onready var sprite_2d = $Sprite2D
@onready var animation_player = $AnimationPlayer
@onready var health = $Health
@onready var team = $Team
@onready var cursor = $Cursor
@onready var weapon: Weapon = $Weapon  
@onready var dash_particles: GPUParticles2D = $DashParticles
@onready var label: Label = $Control/Label

var new_weapon : Weapon = null

var weapon_scene = preload("res://Scenes/weapon.tscn")
var assault_weapon = preload("res://Scenes/assault.tscn")
var pistol_pickup_scene = preload("res://Scenes/pick_up_pis.tscn")
var deathexplosion = preload("res://Scenes/characterexp.tscn")
var blood_stain_scene = preload("res://Scenes/blood_stain.tscn")
var player_death_scene = preload("res://Scenes/player_death.tscn")

func _ready():
	dash_particles.emitting = false
	cursor.initialize(self, team.team)
	original_collision_layer = collision_layer
	original_collision_mask = collision_mask
	Globals.player = self
func get_input():
	input.x = Input.get_action_strength("Right") - Input.get_action_strength("Left")
	input.y = Input.get_action_strength("Down") - Input.get_action_strength("Up")
	return input.normalized()

func _physics_process(delta):
	var player_input = get_input()
	if is_dashing:
		dash_timer += delta
	
	if dash_timer >= dash_duration:
		is_dashing = false
		dash_particles.emitting = false
		collision_layer = original_collision_layer
		collision_mask = original_collision_mask
		velocity = player_input * SPEED
	else:
		velocity = player_input * SPEED
	
	if Input.is_action_pressed("Shoot") && weapon && weapon.type != Globals.WeaponType.PISTOL:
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
	
func _input(event):
	if event.is_action_pressed("Shoot") && weapon && weapon.type == Globals.WeaponType.PISTOL && not Globals.dialogue_on:
		var target_pos: Vector2
		if current_target and is_instance_valid(current_target):
			target_pos = current_target.global_position
		else:
			target_pos = get_global_mouse_position()
		if weapon:
			weapon.shoot(target_pos)
	
	if event.is_action_pressed("Lock_on"):
		lock_on_request.emit()
	
	if event.is_action_pressed("pick_up"):
		if is_instance_valid(weapon):
			var target_pos : Vector2
			if current_target and is_instance_valid(current_target):
				target_pos = current_target.global_position
			else:
				target_pos = get_global_mouse_position()
			var pickup_pis = pistol_pickup_scene.instantiate()
			var direction =  (target_pos - global_position).normalized()
			pickup_pis.position = global_position
			pickup_pis.throw(direction)
			get_tree().current_scene.add_child(pickup_pis)
			weapon.queue_free()
		if nearby_pickups.size() > 0:
			print("in picking")
			pick_up_weapon()
	
	if event.is_action_pressed("Dash") and !is_dashing and Globals.is_dash_unlocked:
		is_dashing = true
		var dash_input = get_input()
		velocity = dash_input * DASHSPEED
		dash_particles.emitting = true
		animation_player.pause()
		animation_player.play("Walking")
		dash_particles.scale.x = -1 if dash_input.x > 0 else 1
		collision_layer = 0
		collision_mask = 1
		dash_timer = 0.0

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

func handle_hit(bullet_position : Vector2):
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

func equip_weapon(weapon_name: Globals.WeaponType, weapon_ammo: int):
	if weapon_name == Globals.WeaponType.PISTOL:
		new_weapon = weapon_scene.instantiate()
	elif weapon_name == Globals.WeaponType.ASSAULT:
		new_weapon = assault_weapon.instantiate()
	new_weapon.initialize(team.team, weapon_ammo)
	new_weapon.type = weapon_name
	if weapon:
		remove_child(weapon)
		weapon.queue_free()
	add_child(new_weapon)
	weapon = new_weapon
	if weapon.type == Globals.WeaponType.PISTOL:
		weapon.position = Vector2(16.333,5)  # Adjust position relative to player
	elif weapon.type == Globals.WeaponType.ASSAULT:
		weapon.position = Vector2(26.333, 0)
	weapon.sprite_2d.visible = true

func animation_update():
	if !weapon:
		animation_player.play("Idle" if velocity.length() == 0 else "Walking")
	if weapon:
		if weapon.type == Globals.WeaponType.PISTOL:
			animation_player.play("Holding_one_hand" if velocity.length() == 0 else "Walking_one_hand")
		elif weapon.type == Globals.WeaponType.ASSAULT:
			animation_player.play("two_hand_idle" if velocity.length() == 0 else "two_hand_walking")

func show_bullets(weapon : Weapon) -> void:
	label.text = str(weapon.current_ammo) + " / " + str(weapon.max_ammo) 

func pick_up_weapon()->void:
	var closest_pickup = nearby_pickups[0]
	equip_weapon(closest_pickup.weapon_type, closest_pickup.weapon_ammo)
	closest_pickup.queue_free()
	nearby_pickups.erase(closest_pickup)

func throw_weapon() -> void:
	print("weapon thrownzd")

func explode() -> void:
	var _particle = deathexplosion.instantiate()
	_particle.position = global_position
	_particle.rotation = global_rotation
	_particle.emitting = true
	get_tree().current_scene.add_child(_particle)
	
	queue_free()

func _exit_tree() -> void:
	Globals.player = null
