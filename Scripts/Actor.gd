extends CharacterBody2D

const Effects = preload("res://Scripts/effects.gd")

@export var heavy := false  # a helmet takes the first hit, and nothing stuns him
@export var dead_body: PackedScene = Effects.DEAD
@export var headless_body: PackedScene = Effects.HEADLESS

@onready var health = $Health
@onready var ai = $Ai
@onready var weapon : Weapon = $Weapon
@onready var team = $Team
@onready var shoottimer: Timer = $shoottimer
@onready var sprite = $Sprite2D
@onready var has_helmet := heavy
var is_stunned: bool = false
var stun_material: ShaderMaterial
var original_material: Material


var pistol_pickup_scene = preload("res://Scenes/pick_up_pistol.tscn")
var assulat_pickup_scene = preload("res://Scenes/pick_up_assualt.tscn")
var crowbar_pickup_scene = preload("res://Scenes/pick_up_crowbar.tscn")
var stun_shader = preload("res://Assets/Shaders/sprite.gdshader")  # Adjust path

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
	if has_helmet:
		lose_helmet(bullet_position)
		return
	var from: Vector2 = Globals.player.global_position if Globals.player else bullet_position
	Effects.leave_body(self, (headless_body if by_crowbar else dead_body).instantiate(), global_position.angle_to_point(from))
	actor_death()
	if by_crowbar:
		Globals.shake(16.0)

func lose_helmet(hit_from: Vector2) -> void:
	has_helmet = false
	var helmet: Sprite2D = sprite.get_node("Helmet")
	var away := hit_from.direction_to(global_position)
	Effects.toss(get_tree().current_scene, helmet.texture, helmet.global_position, away.rotated(randf_range(-0.6, 0.6)) * 130.0).scale = helmet.global_scale
	helmet.queue_free()
	Effects.sparks.call_deferred(get_tree().current_scene, global_position, -away)
	Globals.play("clang", global_position)
	Globals.shake(12.0)
	ai.set_state(ai.State.STUNNED)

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
