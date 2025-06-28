extends Weapon

var spread_angle_degrees := 5.0  

func initialize(weapon_team: int, initial_ammo: int):
	team = weapon_team
	current_ammo = initial_ammo

func shoot(target_position: Vector2):
	if current_ammo > 0 and attack_cooldown.is_stopped():
		var bullet = Bullet_scene.instantiate()
		var direction = (target_position - global_position).normalized()
		direction = direction.rotated(randf_range(-deg_to_rad(spread_angle_degrees), deg_to_rad(spread_angle_degrees)))
		bullet.dir = direction
		bullet.team = team
		bullet.global_position = global_position
		bullet.rotation = bullet.dir.angle()
		get_tree().current_scene.add_child(bullet)
		attack_cooldown.start()
		current_ammo -= 1
		if current_ammo == 0:
			emit_signal("out_of_ammo")

func reload():
	current_ammo = max_ammo  # Reset ammo after reload
