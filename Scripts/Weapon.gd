extends Node2D
class_name Weapon

signal out_of_ammo

@onready var attack_cooldown = $AttackCooldown
@onready var animation_player = $AnimationPlayer
@onready var sprite_2d: Sprite2D = $Sprite2D

@export var type: Globals.WeaponType = Globals.WeaponType.NONE
var Bullet_scene = preload("res://Scenes/bullet.tscn")
var team: int = -1
var max_ammo: int = 10
var current_ammo: int = max_ammo

func initialize(weapon_team: int, initial_ammo: int):
	team = weapon_team
	current_ammo = initial_ammo  # Use pickup's ammo value

func shoot(target_position: Vector2):
	if current_ammo > 0 and attack_cooldown.is_stopped():
		var bullet = Bullet_scene.instantiate()
		bullet.dir = (target_position - global_position).normalized()
		bullet.team = team
		bullet.global_position = global_position
		bullet.rotation = bullet.dir.angle()
		get_tree().current_scene.add_child(bullet)
		attack_cooldown.start()
		animation_player.play("Shoot")
		current_ammo -= 1
		if current_ammo == 0:
			emit_signal("out_of_ammo")

func reload():
	animation_player.play("Reload")
	await animation_player.animation_finished
	current_ammo = max_ammo  # Reset ammo after reload
