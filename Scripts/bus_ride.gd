extends Node2D
## The drive between two levels. The results of the last one are counted up and stamped with ranks

const STAY_TIME := 2.5  # after the final rank
const FONT := preload("res://Assets/Fonts/Minecraft.ttf")
const RANK_WORDS := {"P": "PERFECT", "S": "SAVAGE", "A": "BRUTAL", "B": "BLOODY", "C": "SLOPPY"}

@onready var bus: Sprite2D = $Bus
@onready var layer: CanvasLayer = $CanvasLayer
@onready var fade: ColorRect = $CanvasLayer/Fade
@onready var flash: ColorRect = $CanvasLayer/Flash
@onready var grade: Label = $CanvasLayer/Grade
@onready var word: Label = $CanvasLayer/Word

var arriving := false
var ranked := false  # the final rank is on the screen
var tally: Tween
var rows: Array[Dictionary] = []  # the labels of each result
var shake_strength := 0.0

func _ready() -> void:
	ResourceLoader.load_threaded_request(Globals.next_level)
	if Globals.next_level.ends_with("main_screen.tscn"):
		$CanvasLayer/Title.text = "GOING HOME..."
	elif Globals.next_level.ends_with("ending.tscn"):
		$CanvasLayer/Title.text = "THE NEXT MORNING..."
	Globals.play("bus_ride")
	var middle := bus.position.x
	bus.position.x = middle + 900.0
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(bus, "position:x", middle, 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var bumps := create_tween().set_loops()
	bumps.tween_property(bus, "position:y", bus.position.y - 3.0, 0.09)
	bumps.tween_property(bus, "position:y", bus.position.y, 0.09)
	start_tally()

func _process(delta: float) -> void:
	shake_strength = move_toward(shake_strength, 0.0, 60.0 * delta)
	position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_strength * float(Globals.flashing)
	layer.offset = position

func start_tally() -> void:
	tally = create_tween()
	tally.tween_interval(0.8)
	for i in Globals.ride_results.size():
		var result: Dictionary = Globals.ride_results[i]
		var y := 432.0 + i * 62.0
		var row := {
			"name": add_label(result.name, Rect2(110, y, 190, 60), 32),
			"value": add_label("", Rect2(300, y, 220, 60), 36),
			"grade": add_label(result.grade, Rect2(520, y - 4, 80, 64), 56, HORIZONTAL_ALIGNMENT_CENTER),
			"note": add_label(result.note, Rect2(620, y, 220, 60), 24),
		}
		row.grade.add_theme_color_override("font_color", Globals.GRADE_COLORS[result.grade])
		if result.note == "NEW BEST!":
			row.note.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
		rows.append(row)
		tally.tween_callback(row.name.show)
		tally.tween_callback(row.value.show)
		tally.tween_method(count.bind(i), 0.0, 1.0, 0.45)
		tally.tween_callback(stamp.bind(i))
		tally.tween_property(row.grade, "scale", Vector2.ONE, 0.12).from(Vector2.ONE * 3.0)
		tally.tween_interval(0.2)
	tally.tween_interval(0.35)
	tally.tween_callback(show_rank)

func add_label(text: String, area: Rect2, font_size: int, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.hide()
	label.text = text
	label.position = area.position
	label.size = area.size
	label.pivot_offset = area.size / 2
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	$CanvasLayer/Rows.add_child(label)
	return label

## Runs the number up from 0, ticking
func count(share: float, i: int) -> void:
	var result: Dictionary = Globals.ride_results[i]
	var text: String = Globals.format_time(result.value * share) if result.format == "time" else result.format % roundi(result.value * share)
	if text != rows[i].value.text and Engine.get_process_frames() % 3 == 0:
		Globals.play("hover", Vector2.INF, 0.8 + share * 0.8)
	rows[i].value.text = text

func stamp(i: int) -> void:
	rows[i].grade.show()
	rows[i].note.show()
	Globals.play("stamp", Vector2.INF, 0.9 + i * 0.12)  # rises to the final rank
	shake_strength = 7.0

func show_rank() -> void:
	ranked = true
	var perfect := Globals.ride_grade == "P"
	grade.text = Globals.ride_grade
	word.text = RANK_WORDS.get(grade.text, "")
	for label: Label in [grade, word]:
		label.add_theme_color_override("font_color", Globals.GRADE_COLORS.get(grade.text, Color.WHITE))
		label.pivot_offset = label.size / 2
		label.show()
	Globals.play("slam")
	shake_strength = 30.0 if perfect else 20.0
	Globals.flash(flash, 0.85 if perfect else 0.5)
	grade.create_tween().tween_property(grade, "scale", Vector2.ONE, 0.16).from(Vector2.ONE * 5.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	word.create_tween().tween_property(word, "scale", Vector2.ONE, 0.25).from(Vector2.ZERO).set_delay(0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if perfect:
		Globals.play("clear")
	if perfect and Globals.flashing:
		var glow := grade.create_tween().set_loops()
		glow.tween_property(grade, "modulate", Color(1.0, 0.7, 0.35), 0.25)
		glow.tween_property(grade, "modulate", Color.WHITE, 0.25)
	var stay := create_tween()
	stay.tween_interval(STAY_TIME)
	stay.tween_callback(arrive)

## The first click shows everything at once, the next one drives on
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("Shoot") and not event.is_action_pressed("ui_accept"):
		return
	if ranked:
		arrive()
		return
	tally.kill()
	for i in rows.size():
		count(1.0, i)
		rows[i].grade.scale = Vector2.ONE
		for label: Label in rows[i].values():
			label.show()
	show_rank()

func arrive() -> void:
	if arriving:
		return
	arriving = true
	var tween := create_tween()
	tween.tween_property(bus, "position:x", -500.0, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(fade, "modulate:a", 1.0, 0.4).set_delay(0.4)
	tween.tween_callback(func(): get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(Globals.next_level)))
