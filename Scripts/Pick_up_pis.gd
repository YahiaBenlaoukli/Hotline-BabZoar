extends RigidBody2D

var weapon_type = Globals.WeaponType.PISTOL
@export var weapon_ammo : int = 10
@export var throw_speed: float = 1200.0  # Increased base speed
@export var linear_damp_thrown: float = 8.0 
@export var linear_damp_ground: float = 0.5 # Higher damping for faster slowdown
@export var angular_velocity_multiplier: float = 15.0  # Controls rotation speed
@export var collision_speed_reduction: float = 0.2  # Keep only 20% of speed after collision
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var was_thrown: bool = false
var original_mask

func _ready():
	linear_damp = linear_damp_ground
	angular_damp = 1.0
	original_mask = collision_mask

func throw(direction: Vector2):
	if is_instance_valid(animation_player):
		animation_player.stop()
	was_thrown = true
	linear_damp = linear_damp_thrown
	apply_central_impulse(direction.normalized() * throw_speed)
	apply_torque_impulse(direction.x * throw_speed * angular_velocity_multiplier)
	collision_mask = (1 << 0) | (1 << 2)

func _physics_process(delta):
	if linear_velocity.length() > 100:
		rotation += 10 * delta
	if was_thrown and linear_velocity.length() < 100:
		was_thrown = false
		linear_damp = linear_damp_ground
		angular_velocity = 0
		collision_mask = original_mask
		if is_instance_valid(animation_player):
			animation_player.play("Idle")

func _on_body_entered(body):
	if was_thrown:
		# Dramatically reduce speed on collision
		linear_velocity *= collision_speed_reduction

		# Add bounce effect with rotation preservation
		angular_velocity *= 0.7  # Slow rotation slightly on impact
		if linear_velocity.length() > 200:
			var direction = -linear_velocity.normalized()
			apply_central_impulse(direction * linear_velocity.length() * 0.2)

# Existing pickup functions remain the same
func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		print("pickme")
		body.register_pickup(self)

func _on_area_2d_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		body.unregister_pickup(self)
