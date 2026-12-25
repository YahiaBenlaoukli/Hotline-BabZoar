extends Area2D

const Effects = preload("res://Scripts/effects.gd")
@export var speed := 2000.0
var dir : Vector2
var team : int = -1
var piercing := false

func _physics_process(delta):
	position += speed * dir * delta


func _on_kill_timer_timeout():
	queue_free()


func _on_body_entered(body):
	if body.has_method("handle_hit"):
		if body.has_method("get_team") and body.get_team() != team :
			body.handle_hit(self.global_position)
			if piercing:
				return
	else:
		hit_wall()
	queue_free()

## The bullet is already inside the wall, so this looks back for the surface
func hit_wall() -> void:
	var query := PhysicsRayQueryParameters2D.create(global_position - dir * 80.0, global_position + dir * 20.0, 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		Effects.sparks.call_deferred(get_tree().current_scene, hit.position, hit.normal)
