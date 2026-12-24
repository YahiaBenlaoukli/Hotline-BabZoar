extends RigidBody2D

@export var weapon_type: Globals.WeaponType = Globals.WeaponType.PISTOL
@export var weapon_ammo : int = 10
@export var throw_speed: float = 1200.0  # Increased base speed
@export var linear_damp_thrown: float = 2.0  # Slows down in flight
@export var min_stun_speed: float = 500.0
@export var linear_damp_ground: float = 0.5 # Higher damping for faster slowdown
@export var collision_speed_reduction: float = 0.2  # Keep only 20% of speed after collision
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var was_thrown: bool = false
var original_mask
var last_speed := 0.0  # before the latest collision

func _ready():
	linear_damp = linear_damp_ground
	angular_damp = 1.0
	original_mask = collision_mask
	contact_monitor = true
	max_contacts_reported = 4
	if weapon_type == Globals.WeaponType.PISTOL:
		$Sprite2D.texture = preload("res://Assets/Guns/M92.png")
	elif weapon_type == Globals.WeaponType.ASSAULT:
		$Sprite2D.texture = preload("res://Assets/Guns/M15.png")
	elif weapon_type == Globals.WeaponType.MELEE:
		$Sprite2D.texture = preload("res://Assets/Guns/Crowbar.png")
		$Sprite2D.scale = Vector2(3, 3)  # same pixel size as in the hands

## Call after adding it to the scene
func throw(direction: Vector2):
	animation_player.stop()
	Globals.play("swing", global_position)
	was_thrown = true
	linear_damp = linear_damp_thrown
	linear_velocity = direction.normalized() * throw_speed
	last_speed = throw_speed
	collision_mask = (1 << 0) | (1 << 2)

## Slow guns do not stun
func can_stun() -> bool:
	return was_thrown and last_speed >= min_stun_speed

func _physics_process(delta):
	last_speed = linear_velocity.length()
	if last_speed > 100:
		rotation += 10 * delta
	elif was_thrown:
		was_thrown = false
		linear_damp = linear_damp_ground
		angular_velocity = 0
		collision_mask = original_mask
		animation_player.play("Idle")

func _on_body_entered(_body):
	if was_thrown:
		# Dramatically reduce speed on collision
		linear_velocity *= collision_speed_reduction
		angular_velocity *= 0.7  # Slow rotation slightly on impact

# Existing pickup functions remain the same
func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		print("pickme")
		body.register_pickup(self)

func _on_area_2d_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		body.unregister_pickup(self)
