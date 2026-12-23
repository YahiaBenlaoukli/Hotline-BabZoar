extends CharacterBody2D

@onready var health = $Health
@onready var ai = $Ai
@onready var weapon : Weapon = $Weapon
@onready var team = $Team
@onready var shoottimer: Timer = $shoottimer
@onready var sprite = $Sprite2D
var is_stunned: bool = false
var stun_material: ShaderMaterial
var original_material: Material


var pistol_pickup_scene = preload("res://Scenes/pick_up_pistol.tscn")
var assulat_pickup_scene = preload("res://Scenes/pick_up_assualt.tscn")
var crowbar_pickup_scene = preload("res://Scenes/pick_up_crowbar.tscn")
var stun_shader = preload("res://Assets/Shaders/sprite.gdshader")  # Adjust path
var blood_stain_scene = preload("res://Scenes/blood_stain.tscn")
var actor_death_scene = preload("res://Scenes/enemy_death.tscn")
var headless_scene = preload("res://Scenes/enemy_headless.tscn")
func _ready():
	ai.initialize(self,weapon,team.team)
	weapon.initialize(team.team,10)
	original_material = sprite.material  # Store original material only

func setup_stun_shader():
	# Only create shader material when needed
	if not stun_material:
		stun_material = ShaderMaterial.new()
		stun_material.shader = stun_shader
		
		# Set default shader parameters
		stun_material.set_shader_parameter("stun_intensity", 0.0)
		stun_material.set_shader_parameter("flash_speed", 6.0)
		stun_material.set_shader_parameter("stun_color", Color(1.0, 0.2, 0.1))
		stun_material.set_shader_parameter("wobble_strength", 0.008)

func shoot_at_target(target: CharacterBody2D,wait_time : float):
	if target && shoottimer.is_stopped() :
		weapon.shoot(target.global_position)
		shoottimer.wait_time =  wait_time
		shoottimer.start()
		
		
func get_team() -> int:
	return team.team

func _physics_process(_delta):
	move_and_slide()

func handle_hit(bullet_position : Vector2, by_crowbar := false):
	if is_queued_for_deletion():
		return  # two bullets in the same frame
	var blood_stain = blood_stain_scene.instantiate()
	blood_stain.global_position = global_position
	var actor_dead = (headless_scene if by_crowbar else actor_death_scene).instantiate()
	actor_dead.global_position = global_position
	
	# Calculate the direction from the actor to the bullet source
	var hit_direction: Vector2
	if Globals.player:
		hit_direction = -(global_position - Globals.player.global_position).normalized()
	else:
		hit_direction = -(global_position - bullet_position).normalized()
	
	# Set rotation based on hit direction (body falls away from impact)
	var rotation_angle = hit_direction.angle()
	blood_stain.rotation = rotation_angle
	actor_dead.rotation = rotation_angle
	actor_dead.global_position += wall_push(rotation_angle)
	
	get_tree().current_scene.add_child(blood_stain)
	get_tree().current_scene.add_child(actor_dead)
	actor_death()
	if by_crowbar:
		Globals.shake(16.0)
## Keeps the lying body off nearby walls. It reaches 72 px behind the enemy and 40 px to the sides
func wall_push(angle: float) -> Vector2:
	var push := Vector2.ZERO
	for reach in [Vector2(-72, 0), Vector2(0, -40), Vector2(0, 40)]:
		var end: Vector2 = global_position + reach.rotated(angle)
		var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, end, 1))
		if hit:
			push += hit.position - end
	return push

func actor_death() -> void:
	if weapon.type in [Globals.WeaponType.PISTOL, Globals.WeaponType.MELEE]:
		var pickup = (pistol_pickup_scene if weapon.type == Globals.WeaponType.PISTOL else crowbar_pickup_scene).instantiate()
		pickup.position = global_position
		get_tree().current_scene.add_child.call_deferred(pickup)
	queue_free()
	Globals.enemy_killed.emit(global_position)

func apply_stun_effect():
	# Only apply to this specific enemy instance
	if is_stunned:
		return  # Already stunned, don't stack effects
	
	is_stunned = true
	setup_stun_shader()  # Create shader material only when needed
	
	# Apply stun material to this enemy only
	sprite.material = stun_material
	sprite.material.set_shader_parameter("stun_intensity", 1.0)
	
	# Create a tween for smooth fade out
	var tween = create_tween()
	tween.tween_method(func(value): 
		if sprite.material and sprite.material == stun_material:
			sprite.material.set_shader_parameter("stun_intensity", value)
			, 1.0, 0.0, 0.7)
	tween.tween_callback(func(): 
		sprite.material = original_material
		is_stunned = false
	)
	await get_tree().create_timer(2.7).timeout
	sprite.material = original_material
