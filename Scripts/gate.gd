extends StaticBody2D
## Only the bus gets through: it always blocks everyone else, even while it is open

@onready var leaves: Array[Node2D] = [$Top, $Bottom]

func swing(open: bool, time := 0.45) -> void:
	var tween := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		tween.tween_property(leaves[i], "rotation", side * PI / 2 if open else 0.0, time)
