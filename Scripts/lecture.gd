extends Area2D
## One lecture of the exam. The bus only comes once it is taken

func _ready() -> void:
	var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property($Sprite2D, "position:y", -6.0, 0.6)
	bob.tween_property($Sprite2D, "position:y", 6.0, 0.6)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and not is_queued_for_deletion():
		remove_from_group("lectures")
		queue_free()
		Globals.play("clear")
		Globals.lecture_taken.emit(global_position)
