extends CharacterBody2D

@onready var health = $Health
@onready var weapon : Weapon = get_node_or_null("Weapon")
@onready var team = $Team
@onready var shoottimer: Timer = $shoottimer
@onready var sprite = $Sprite2D
var is_stunned: bool = false
var stun_material: ShaderMaterial
var original_material: Material


var pistol_pickup_scene = preload("res://Scenes/pick_up_pistol.tscn")
var assulat_pickup_scene = preload("res://Scenes/pick_up_assualt.tscn")
var stun_shader = preload("res://Assets/Shaders/sprite.gdshader")  # Adjust path

func _ready():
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

func _process(delta):
	move_and_slide()
func handle_hit(_bullet_position : Vector2, _by_crowbar := false):
	if is_queued_for_deletion():
		return  # two bullets in the same frame
	actor_death()
func rotate_toward(location : Vector2):
	rotation = lerp(rotation,global_position.direction_to(location).angle(),0.1)
	
func actor_death() -> void:
	if weapon:
		if weapon.type == Globals.WeaponType.PISTOL:
			var pickup = pistol_pickup_scene.instantiate()
			pickup.position = global_position
			get_tree().current_scene.add_child.call_deferred(pickup)
	queue_free()
	Globals.enemy_killed.emit(global_position)
