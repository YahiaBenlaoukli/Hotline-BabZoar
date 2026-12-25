extends CanvasLayer
## Phones only. The left half of the screen moves, the right half aims and shoots at the edge of its stick

const MIDDLE := 576.0  # between the two halves
const STICK_SIZE := 85.0
const DEADZONE := 0.25
const FIRE_PULL := 0.8  # share of the stick size
const AIM_DISTANCE := 200.0
const ASSIST_DISTANCE := 700.0
const ASSIST_ANGLE := 0.22  # an enemy this close to the aim is hit exactly, thumbs are not a mouse
const BUTTON_SIZE := 42.0
const BUTTONS := {
	"pick_up": {"text": "GRAB", "place": Vector2(1075, 285)},
	"Lock_on": {"text": "LOCK", "place": Vector2(965, 300)},
	"Dash": {"text": "DASH", "place": Vector2(870, 375)},
	"ui_cancel": {"text": "II", "place": Vector2(576, 46)},
}
const FONT := preload("res://Assets/Fonts/Minecraft.ttf")

var aim_point := Vector2.ZERO  # in the level, takes the place of the mouse
var aim_direction := Vector2.RIGHT
var sticks := {
	"move": {"home": Vector2(150, 455), "origin": Vector2.ZERO, "finger": -1, "pull": Vector2.ZERO},
	"aim": {"home": Vector2(1010, 470), "origin": Vector2.ZERO, "finger": -1, "pull": Vector2.ZERO},
}
var pressed := {}  # button by finger
var fingers := {}  # everything on the screen
var firing := false
var pad := Control.new()

func _ready() -> void:
	layer = 60  # above the HUD
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(draw_pad)
	add_child(pad)
	hide()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		send("ui_cancel", true)
		send("ui_cancel", false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:  # those fingers are never lifted
		fingers.clear()
		let_go()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = true
			if visible:
				touch(event.index, event.position)
		else:
			fingers.erase(event.index)
			lift(event.index)
	elif event is InputEventScreenDrag:
		for stick in sticks.values():
			if stick.finger == event.index:
				stick.pull = ((event.position - stick.origin) / STICK_SIZE).limit_length()

func touch(finger: int, place: Vector2) -> void:
	for action in BUTTONS:
		if place.distance_to(BUTTONS[action].place) < BUTTON_SIZE + 8.0:
			pressed[finger] = action
			send(action, true)
			return
	var stick: Dictionary = sticks["move" if place.x < MIDDLE else "aim"]
	if stick.finger == -1:
		stick.finger = finger
		stick.origin = place
		stick.pull = Vector2.ZERO

func lift(finger: int) -> void:
	if finger in pressed:
		send(pressed[finger], false)
		pressed.erase(finger)
	for stick in sticks.values():
		if stick.finger == finger:
			stick.finger = -1
			stick.pull = Vector2.ZERO

func let_go() -> void:
	for finger in pressed.keys():
		lift(finger)
	for stick in sticks.values():
		lift(stick.finger)
	move(Vector2.ZERO)
	fire(false)

func send(action: String, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)

func _process(_delta: float) -> void:
	var player: Player = Globals.player
	var playing: bool = player != null and player.can_process() and player.is_visible_in_tree() and Dialogic.current_timeline == null
	if visible and not playing:
		hide()
		let_go()
	if fingers.is_empty():  # a finger that is down has to end the way it started
		Input.emulate_mouse_from_touch = not playing  # menus need the mouse, but here it would shoot
		visible = playing
	if not visible:
		return
	var walk: Vector2 = sticks.move.pull
	move(walk if walk.length() > DEADZONE else Vector2.ZERO)
	var aim: Vector2 = sticks.aim.pull
	if aim.length() > DEADZONE:
		aim_direction = aim.normalized()
	elif sticks.aim.finger == -1 and walk.length() > DEADZONE:
		aim_direction = walk.normalized()
	aim_point = assisted(player)
	fire(aim.length() > FIRE_PULL)
	pad.queue_redraw()

func move(direction: Vector2) -> void:
	var strengths := {"Left": -direction.x, "Right": direction.x, "Up": -direction.y, "Down": direction.y}
	for side in strengths:
		if strengths[side] > 0.0:
			Input.action_press(side, strengths[side])
		else:
			Input.action_release(side)

## Keeps pressing while the stick is at its edge. An empty gun only clicks once
func fire(wanted: bool) -> void:
	if wanted and firing:
		var weapon: Weapon = Globals.player.weapon if is_instance_valid(Globals.player.weapon) else null
		if weapon and weapon.attack_cooldown.is_stopped() and (weapon.current_ammo > 0 or weapon.type == Globals.WeaponType.MELEE):
			send("Shoot", true)
	elif wanted != firing:
		firing = wanted
		send("Shoot", wanted)

## The enemy closest to the aim if there is no wall in between, or a point in that direction
func assisted(player: Player) -> Vector2:
	var best := player.global_position + aim_direction * AIM_DISTANCE
	var best_angle := ASSIST_ANGLE
	for enemy: Node2D in get_tree().get_nodes_in_group("enemies"):
		var to_enemy := enemy.global_position - player.global_position
		var angle := absf(aim_direction.angle_to(to_enemy))
		if angle > best_angle or to_enemy.length() > ASSIST_DISTANCE:
			continue
		var wall_check := PhysicsRayQueryParameters2D.create(player.global_position, enemy.global_position, 1)
		if player.get_world_2d().direct_space_state.intersect_ray(wall_check).is_empty():
			best = enemy.global_position
			best_angle = angle
	return best

func draw_pad() -> void:
	for stick in sticks.values():
		var middle: Vector2 = stick.home if stick.finger == -1 else stick.origin
		var strength := 0.25 if stick.finger == -1 else 0.5
		pad.draw_circle(middle, STICK_SIZE, Color(0, 0, 0, strength * 0.6))
		pad.draw_arc(middle, STICK_SIZE, 0.0, TAU, 40, Color(1, 0.25, 0.2, 0.9) if stick == sticks.aim and firing else Color(1, 1, 1, strength), 4.0)
		pad.draw_circle(middle + stick.pull * STICK_SIZE, 34.0, Color(1, 1, 1, strength))
	for action in BUTTONS:
		var button: Dictionary = BUTTONS[action]
		var down: bool = action in pressed.values()
		pad.draw_circle(button.place, BUTTON_SIZE, Color(1, 0.25, 0.55, 0.7) if down else Color(0, 0, 0, 0.45))
		pad.draw_arc(button.place, BUTTON_SIZE, 0.0, TAU, 32, Color(1, 1, 1, 0.6), 3.0)
		pad.draw_string(FONT, button.place + Vector2(-BUTTON_SIZE, 7), button.text, HORIZONTAL_ALIGNMENT_CENTER, BUTTON_SIZE * 2.0, 20)
