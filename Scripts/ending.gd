extends Control
## The exam after the last level, in the amphitheater seen from above. He fails it, which leads to the next part

const LETTER_TIME := 0.05
const PIXEL := 5.0  # one drawn pixel on screen, smaller steps look wrong

@onready var student: Sprite2D = $People/Student
@onready var question: Label = $Sheet/Question
@onready var answer: Label = $Sheet/Answer
@onready var mark: Label = $Sheet/Mark
@onready var flash: ColorRect = $Flash
@onready var card: ColorRect = $Card
@onready var rattrapage: Label = $Card/Rattrapage
@onready var continued: Label = $Card/Continued
@onready var student_place := student.position
@onready var drops := $Drops.get_children()
@onready var drop_places := drops.map(func(drop: Node2D) -> Vector2: return drop.position)

var time := 0.0
var letters := 0

func _ready() -> void:
	Globals.play_song("ending")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mark.hide()
	rattrapage.hide()
	card.show()  # may be hidden in the editor, it covers the room there
	question.visible_ratio = 0.0
	answer.visible_ratio = 0.0
	continued.modulate.a = 0.0
	card.create_tween().tween_property(card, "modulate:a", 0.0, 1.0)
	Dialogic.start("res://Dialgue/ending_exam.dtl")
	await Dialogic.timeline_ended
	take_exam()

func take_exam() -> void:
	var exam := create_tween()
	write(exam, question)
	exam.tween_callback(Globals.play.bind("heartbeat"))
	exam.tween_interval(1.0)
	exam.tween_callback(Globals.play.bind("heartbeat"))
	exam.tween_interval(1.0)
	write(exam, answer)
	exam.tween_interval(1.0)
	exam.tween_callback(slam.bind(mark))
	exam.tween_interval(1.5)
	exam.tween_callback(fail)

func write(tween: Tween, label: Label) -> void:
	tween.tween_method(show_letters.bind(label), 0.0, 1.0, label.text.length() * LETTER_TIME)

func show_letters(share: float, label: Label) -> void:
	label.visible_ratio = share
	if label.visible_characters / 2 != letters:
		letters = label.visible_characters / 2
		Globals.play("hover", Vector2.INF, randf_range(1.4, 1.8))  # the pen

func fail() -> void:
	Dialogic.start("res://Dialgue/ending_failed.dtl")
	await Dialogic.timeline_ended
	var next_part := create_tween()
	next_part.tween_property(card, "modulate:a", 1.0, 1.0)
	next_part.tween_callback(slam.bind(rattrapage))
	next_part.tween_property(continued, "modulate:a", 1.0, 0.8).set_delay(0.8)
	next_part.tween_interval(3.0)
	next_part.tween_property(rattrapage, "modulate:a", 0.0, 1.0)
	next_part.parallel().tween_property(continued, "modulate:a", 0.0, 1.0)
	next_part.tween_callback(get_tree().change_scene_to_file.bind("res://Scenes/credits.tscn"))

func slam(label: Label) -> void:
	label.show()
	label.create_tween().tween_property(label, "scale", Vector2.ONE, 0.14).from(Vector2.ONE * 4.0).set_ease(Tween.EASE_IN)
	Globals.play("slam")
	Globals.flash(flash, 0.4)

func _process(delta: float) -> void:
	time += delta
	for person: Sprite2D in $People.get_children():
		person.frame_coords.x = int(time * 5.0 + person.get_index() * 1.7) % 4
	student.position.x = student_place.x + (PIXEL if int(time * 14.0) % 9 == 0 else 0.0)  # shivers
	for i in drops.size():
		var flown := fmod(time * 0.8 + i * 0.5, 1.0)
		drops[i].position = drop_places[i] + Vector2(-1.0, i * 2.0 - 1.0) * snappedf(flown * 25.0, PIXEL)
		drops[i].visible = flown < 0.7

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Globals.go_to_main_menu()
