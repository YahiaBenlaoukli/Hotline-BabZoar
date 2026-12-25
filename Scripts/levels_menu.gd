extends Control
## Gallery of the levels: the map fills the screen, left and right go to the next one.
## Each level needs a picture of its map in Assets/Levels with the same name as its scene

signal closed

const LOCKED_COLOR := Color(0.32, 0.28, 0.42)

@onready var strip: Control = $Strip
@onready var title: Label = $Title
@onready var grade: Label = $Grade
@onready var info: Label = $Info
@onready var play: Button = $Play
@onready var left: Button = $Left
@onready var right: Button = $Right

var current := 0
var slide: Tween

func _ready() -> void:
	for i in Globals.LEVELS.size():
		add_map(i)
	# opens on the first level that is not cleared yet
	for i in Globals.LEVELS.size():
		if not Globals.is_cleared(Globals.LEVELS[i]):
			current = i
			break
	strip.position.x = -current * size.x
	show_level()

func add_map(index: int) -> void:
	var level: String = Globals.LEVELS[index]
	var frame := Control.new()
	frame.clip_contents = true
	frame.size = size
	frame.position.x = index * size.x
	strip.add_child(frame)
	var map := TextureRect.new()
	map.texture = load("res://Assets/Levels/%s.png" % level.get_file().get_basename())
	map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.size = size
	map.pivot_offset = size / 2
	map.scale = Vector2.ONE * 1.08  # the tilt never shows its corners
	map.rotation = -0.02
	if not Globals.is_unlocked(level):
		map.modulate = LOCKED_COLOR
	frame.add_child(map)
	var tilt := map.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tilt.tween_property(map, "rotation", 0.02, 5.0)
	tilt.tween_property(map, "rotation", -0.02, 5.0)

func go(direction: int) -> void:
	var target := clampi(current + direction, 0, Globals.LEVELS.size() - 1)
	if target == current:
		return
	current = target
	Globals.play("swing")
	if slide:
		slide.kill()
	slide = create_tween()
	slide.tween_property(strip, "position:x", -current * size.x, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	show_level()

func show_level() -> void:
	var level: String = Globals.LEVELS[current]
	var unlocked := Globals.is_unlocked(level)
	title.text = "LEVEL %d" % (current + 1)
	grade.text = Globals.best(level, "grade", "")
	grade.add_theme_color_override("font_color", Globals.GRADE_COLORS.get(grade.text, Color.WHITE))
	if Globals.is_cleared(level):
		info.text = "Best score  %d\nBest time  %s" % [Globals.best(level, "score", 0), Globals.format_time(Globals.best(level, "time", 0.0))]
	else:
		info.text = "Not cleared yet" if unlocked else "LOCKED\nClear level %d first" % current
	play.disabled = not unlocked
	left.visible = current > 0
	right.visible = current < Globals.LEVELS.size() - 1

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
	elif event.is_action_pressed("Left") or event.is_action_pressed("ui_left"):
		go(-1)
	elif event.is_action_pressed("Right") or event.is_action_pressed("ui_right"):
		go(1)
	elif event.is_action_pressed("ui_accept") and not play.disabled:
		_on_play_pressed()
	else:
		return
	accept_event()

func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(Globals.LEVELS[current])

func _on_back_pressed() -> void:
	closed.emit()
