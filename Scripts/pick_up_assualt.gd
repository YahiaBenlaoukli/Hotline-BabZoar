extends Area2D

var weapon_type = Globals.WeaponType.ASSAULT
@export var weapon_ammo : int = 30


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		body.register_pickup(self)
		


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		body.unregister_pickup(self)
