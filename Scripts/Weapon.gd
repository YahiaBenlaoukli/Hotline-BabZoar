extends Node2D
class_name Weapon

signal out_of_ammo

const Effects = preload("res://Scripts/effects.gd")

@onready var attack_cooldown = $AttackCooldown
@onready var animation_player = get_node_or_null("AnimationPlayer")
@onready var sprite_2d: Sprite2D = $Sprite2D

@export var type: Globals.WeaponType = Globals.WeaponType.NONE
var Bullet_scene = preload("res://Scenes/bullet.tscn")
var muzzle_flash_scene = preload("res://Scenes/muzzle_flash.tscn")
var spread := 0.0
var piercing := false  # bullets go on through enemies
var shot_sound := "pistol"
var kick := 4.0  # screen shake per shot
var team: int = -1
var max_ammo: int = 10
var current_ammo: int = max_ammo

func initialize(weapon_team: int, initial_ammo: int):
	team = weapon_team
	current_ammo = initial_ammo  # Use pickup's ammo value

func shoot(target_position: Vector2):
	if current_ammo > 0 and attack_cooldown.is_stopped():
		var bullet = Bullet_scene.instantiate()
		bullet.dir = (target_position - global_position).normalized().rotated(randf_range(-spread, spread))
		bullet.team = team
		bullet.piercing = piercing
		bullet.global_position = global_position
		bullet.rotation = bullet.dir.angle()
		get_tree().current_scene.add_child(bullet)
		attack_cooldown.start()
		Globals.play(shot_sound, global_position)
		show_muzzle_flash(bullet.dir)
		if type != Globals.WeaponType.REVOLVER:  # it keeps its casings
			Effects.casing(get_tree().current_scene, global_position, bullet.dir)
		get_tree().call_group("hearing", "hear_noise", global_position, team)
		if animation_player:
			animation_player.stop()  # restart the kick on every shot
			animation_player.play("Shoot")
		current_ammo -= 1
		if current_ammo == 0:
			emit_signal("out_of_ammo")

func show_muzzle_flash(direction: Vector2) -> void:
	var flash = muzzle_flash_scene.instantiate()
	flash.global_position = global_position + direction * 16.0
	flash.rotation = direction.angle()
	flash.frame = randi() % flash.hframes
	get_tree().current_scene.add_child(flash)
	var tween = flash.create_tween()
	tween.tween_property(flash, "scale", flash.scale * 0.4, 0.07)
	tween.tween_callback(flash.queue_free)
	if get_parent() is Player:
		Globals.shake(kick)

# Only enemies reload, the player has to find another gun
func reload():
	animation_player.play("Reload")
	await animation_player.animation_finished
	current_ammo = max_ammo  # Reset ammo after reload
