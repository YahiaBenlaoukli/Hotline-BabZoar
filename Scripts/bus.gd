extends StaticBody2D
## Drops the player off, leaves, and comes back once every enemy is dead.
## It is drawn driving to the left, so rotate it to use a gate on another side

const ROAD := 1300.0  # how far it drives to be out of sight

@export_file("*.tscn") var next_level := ""
## Where it picks the player up, turned like the bus. Empty: where it dropped them off
@export var pickup_spot: Marker2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var door: Area2D = $Door
@onready var shape: CollisionShape2D = $CollisionShape2D
@onready var smoke: CPUParticles2D = $Smoke
@onready var fade: ColorRect = $CanvasLayer/Fade
@onready var spot := global_transform  # where it stops

var waiting := false
var moves: Tween

func _ready() -> void:
	if Globals.arrive_by_bus and Globals.player:
		drop_off(Globals.player)
	else:
		leave_sight()

func drop_off(player: Node2D) -> void:
	var start := player.global_position
	player.hide()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	global_position = away(260.0)
	gate().swing(true, 0.0)
	restart_moves()
	moves.tween_property(self, "global_position", spot.origin, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	moves.tween_callback(set_doors.bind(true))
	moves.tween_interval(0.25)
	moves.tween_callback(func():
		player.global_position = door_position()
		player.show())
	moves.tween_property(player, "global_position", start, 0.3)
	moves.tween_callback(func(): player.process_mode = Node.PROCESS_MODE_INHERIT)
	moves.tween_interval(0.3)
	moves.tween_callback(set_doors.bind(false))
	moves.tween_interval(0.3)
	drive_off()
	moves.tween_callback(func():
		gate().swing(false)
		leave_sight())

func come_back() -> void:
	if pickup_spot:
		spot = pickup_spot.global_transform
	global_transform = Transform2D(spot.get_rotation(), away(ROAD))
	show()
	shape.set_deferred("disabled", false)
	gate().swing(true)
	restart_moves()
	moves.tween_interval(0.5)
	moves.tween_callback(Globals.play.bind("bus_back"))
	moves.tween_property(self, "global_position", spot.origin, 2.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	moves.tween_callback(set_doors.bind(true))
	moves.tween_callback(set.bind("waiting", true))

func _physics_process(_delta: float) -> void:
	if waiting:
		for body in door.get_overlapping_bodies():
			if body.is_in_group("player"):
				board(body)
				return

func board(player: Node2D) -> void:
	waiting = false
	player.hide()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	set_doors(false)
	restart_moves()
	moves.tween_interval(0.6)
	drive_off()
	moves.parallel().tween_property(fade, "modulate:a", 1.0, 0.6).set_delay(1.6)
	moves.tween_callback(Globals.ride_to.bind(next_level))

## Adds the drive out of the gate to the current moves
func drive_off() -> void:
	moves.tween_callback(Globals.play.bind("bus_drive"))
	moves.tween_callback(smoke.set_emitting.bind(true))
	for i in 10:  # the engine shakes it before it pulls away
		moves.tween_property(sprite, "position:y", 1.5 if i % 2 else -1.5, 0.05)
	moves.tween_property(self, "global_position", away(ROAD), 2.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)

func leave_sight() -> void:
	hide()
	smoke.emitting = false
	shape.set_deferred("disabled", true)

func restart_moves() -> void:
	if moves:
		moves.kill()
	moves = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

func set_doors(open: bool) -> void:
	sprite.frame = 1 if open else 0
	Globals.play("bus_door")

## A point on the road, this far out of the gate
func away(distance: float) -> Vector2:
	return spot.origin + Vector2.LEFT.rotated(spot.get_rotation()) * distance

## Where its door is, or will be once it has stopped
func door_position() -> Vector2:
	return spot * door.position

func gate() -> Node2D:
	var gates := get_tree().get_nodes_in_group("gate")
	gates.sort_custom(func(a, b): return a.global_position.distance_to(spot.origin) < b.global_position.distance_to(spot.origin))
	return gates[0]
