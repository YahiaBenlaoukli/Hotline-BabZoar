extends CanvasLayer

const KILL_SCORE := 100
const COMBO_TIME := 5.0
const MAX_MULTIPLIER := 10
const ADRENALINE_COMBO := 3  # from here on a hit costs the combo instead of your life
## The share of the best possible score or combo that each grade needs
const GRADES := {"S": 0.8, "A": 0.55, "B": 0.4, "C": 0.0}
const TIME_GRADES := {"S": 5.0, "A": 8.0, "B": 12.0, "C": INF}  # seconds per kill
const MADNESS_COMBO := 10  # the blood at the edges of the screen is at its worst
const FONT = preload("res://Assets/Fonts/Minecraft.ttf")

## Off in the tutorial: no timer or score, and killing everyone does not end the level
@export var show_score := true
var practice := false  # the tutorial counts combos too once it has taught them

@onready var stats: Control = $Stats
@onready var time_label: Label = $Stats/Time
@onready var score_label: Label = $Stats/Score
@onready var combo_label: Label = $Stats/Combo
@onready var combo_bar: ColorRect = $Stats/ComboBar
@onready var blood_fill: ColorRect = $Stats/BloodBar/Fill
@onready var blood_label: Label = $Stats/BloodBar/Label
@onready var adrenaline_label: Label = $Stats/Adrenaline
@onready var flash: ColorRect = $Flash
@onready var madness_effect: ColorRect = $Madness
@onready var goal: Label = $Goal
@onready var arrow: Polygon2D = $Arrow
@onready var end_screen: Control = $EndScreen
@onready var dim: ColorRect = $EndScreen/Dim
@onready var title: Label = $EndScreen/Box/Title
@onready var results: Label = $EndScreen/Box/Results
@onready var buttons: VBoxContainer = $EndScreen/Box/Buttons
@onready var other_exam: Button = $EndScreen/Box/Buttons/OtherExam

var time := 0.0
var score := 0
var kills := 0
var combo := 0
var best_combo := 0
var combo_left := 0.0
var madness := 0.0  # follows the combo
var kick := 0.0
var heart := 0.0
var ended := false
var grade := ""  # once the level is cleared
var new_best_score := false
var new_best_time := false
var bus: Node2D = null  # set once the level is cleared and it is waiting
var lecture: Node2D = null  # still to be taken after the last kill

func _ready() -> void:
	stats.visible = show_score
	Globals.enemy_killed.connect(_on_enemy_killed)
	Globals.adrenaline_burst.connect(_on_adrenaline_burst)
	Globals.lecture_taken.connect(_on_lecture_taken)
	Globals.player_died.connect(end_level.bind("YOU DIED", Color(0.85, 0.1, 0.1), "death"))

func _process(delta: float) -> void:
	if bus:
		point_to_bus()
	elif not ended and Globals.player and Globals.player.visible:  # not while still on the bus
		if Globals.player.can_process():  # he holds still while people talk
			time += delta
		combo_left = maxf(combo_left - delta, 0.0)
		if combo_left == 0.0:
			combo = 0
	if is_instance_valid(lecture):
		point_to(lecture.global_position, "TAKE THE LECTURE")
	time_label.text = Globals.format_time(time)
	score_label.text = str(score)
	combo_label.visible = combo > 1
	combo_label.text = "%d KILLS  x%d" % [combo, multiplier()]
	combo_bar.visible = combo > 0
	combo_bar.scale.x = combo_left / COMBO_TIME
	show_madness(delta)
	var ready_to_burst := combo >= ADRENALINE_COMBO
	adrenaline_label.visible = ready_to_burst
	combo_bar.color = Color(1, 0.2, 0.15) if ready_to_burst else Color(1, 0.75, 0.1)
	if Globals.player:
		Globals.player.adrenaline = ready_to_burst
		show_blood(Globals.player.blood_meter / Globals.player.BLOOD_FULL)

## Every kill of a combo drives the player madder, it calms down once the combo or the level is over
func show_madness(delta: float) -> void:
	var target := 0.0 if ended or bus else clampf((combo - 1.0) / (MADNESS_COMBO - 1.0), 0.0, 1.0)
	madness = move_toward(madness, target, delta * (1.5 if target > madness else 0.8))
	kick = move_toward(kick, 0.0, delta * 3.0)
	heart = fmod(heart + delta * (1.0 + madness), 1.0)  # beats faster and faster
	madness_effect.visible = madness > 0.0 or kick > 0.0
	var look: ShaderMaterial = madness_effect.material
	look.set_shader_parameter("madness", madness)
	# without flashing the blood still creeps in, but holds still
	look.set_shader_parameter("kick", kick if Globals.flashing else 0.0)
	look.set_shader_parameter("beat", exp(-heart * 5.0) if Globals.flashing else 0.0)
	look.set_shader_parameter("twitches", 6.0 if Globals.flashing else 0.0)

## For the tutorial
func show_blood_only() -> void:
	stats.show()
	time_label.hide()
	score_label.hide()

## Blinks once the dash is ready
func show_blood(filled: float) -> void:
	blood_fill.scale.x = move_toward(blood_fill.scale.x, filled, 0.04)
	var ready_to_dash := filled >= 1.0
	blood_label.text = "DASH READY  [%s]" % Globals.keys.dash if ready_to_dash else "BLOOD"
	var bright := ready_to_dash and Time.get_ticks_msec() % 500 < 250
	blood_fill.color = Color(1, 0.25, 0.2) if bright else Color(0.7, 0.05, 0.08)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("respawn") and (ended or show_score):
		Globals.restart_level()

func multiplier() -> int:
	return mini(combo, MAX_MULTIPLIER)

func _on_enemy_killed(location: Vector2) -> void:
	Globals.play("kill", location)
	Globals.freeze()
	Globals.shake(10.0)
	if ended or not (show_score or practice):
		return
	kills += 1
	combo += 1
	combo_left = COMBO_TIME
	kick = 1.0
	if combo > 1:
		Globals.play("stamp", Vector2.INF, 0.7 + 0.08 * mini(combo, MADNESS_COMBO))  # higher with every kill
	best_combo = maxi(best_combo, combo)
	score += KILL_SCORE * multiplier()
	show_popup(location, "+%d" % (KILL_SCORE * multiplier()), mini(28 + combo * 4, 56), Color.YELLOW.lerp(Color.RED, float(multiplier() - 1) / (MAX_MULTIPLIER - 1)))
	if combo == ADRENALINE_COMBO:
		Globals.play("heartbeat")
		punch(adrenaline_label, 1.8)
	punch(score_label, 1.4)
	punch(combo_label, 1.6)
	check_cleared()

func _on_lecture_taken(location: Vector2) -> void:
	show_popup(location, "LECTURE %d / %d" % [Globals.LEVELS.find(get_tree().current_scene.scene_file_path) + 1, Globals.LEVELS.size()], 44, Color(1, 0.85, 0.2))
	check_cleared()

## Everyone is dead and the lecture is taken, in any order
func check_cleared() -> void:
	if ended or not show_score or not get_tree().get_nodes_in_group("enemies").all(func(enemy): return enemy.is_queued_for_deletion()):
		return
	lecture = get_tree().get_first_node_in_group("lectures")
	if lecture:
		return
	save_result()
	for parked in get_tree().get_nodes_in_group("bus"):
		if parked.next_level:
			send_to_bus(parked)
			return
	end_level("LEVEL CLEARED", Color(0.45, 0.85, 1.0), "clear")

func _on_adrenaline_burst(location: Vector2) -> void:
	combo = 0
	combo_left = 0.0
	show_popup(location, "ADRENALINE BURST!", 44, Color(1, 0.25, 0.15))
	Globals.flash(flash, 0.35)

func save_result() -> void:
	var level := get_tree().current_scene.scene_file_path
	grade = get_grade([time_grade(), score_grade(), share_grade(float(best_combo) / kills)])
	new_best_score = score > Globals.best(level, "score", 0)
	new_best_time = time < Globals.best(level, "time", INF)
	Globals.save_result(level, score, time, grade)

## The average of the three, or P if all of them are S
func get_grade(grades: Array[String]) -> String:
	if grades.count("S") == 3:
		return "P"
	var total := 0
	for letter in grades:
		total += Globals.RANKS.find(letter)
	return Globals.RANKS[roundi(total / 3.0)]

func time_grade() -> String:
	for letter in TIME_GRADES:
		if time <= kills * TIME_GRADES[letter]:
			return letter
	return "C"

## The best possible score is every kill in one combo
func score_grade() -> String:
	var possible := 0
	for kill in range(1, kills + 1):
		possible += KILL_SCORE * mini(kill, MAX_MULTIPLIER)
	return share_grade(float(score) / possible)

func share_grade(share: float) -> String:
	for letter in GRADES:
		if share >= GRADES[letter]:
			return letter
	return "C"

func send_to_bus(waiting_bus: Node2D) -> void:
	bus = waiting_bus
	bus.come_back()
	Globals.ride_results = [
		{"name": "TIME", "value": time, "format": "time", "grade": time_grade(), "note": time_note()},
		{"name": "SCORE", "value": score, "format": "%d", "grade": score_grade(), "note": score_note()},
		{"name": "COMBO", "value": best_combo, "format": "%%d / %d" % kills, "grade": share_grade(float(best_combo) / kills), "note": ""},
	]
	Globals.ride_grade = grade
	Globals.play("clear")

func point_to_bus() -> void:
	point_to(bus.door_position(), "GET ON THE BUS" if bus.waiting else "LEVEL CLEARED! HERE COMES THE BUS")

## The arrow circles the middle of the screen until the target is close
func point_to(target: Vector2, text: String) -> void:
	var middle := get_viewport().get_visible_rect().size / 2
	var to_target: Vector2 = get_viewport().get_canvas_transform() * target - middle
	goal.visible = not ended and Globals.player and Globals.player.visible
	goal.text = text
	arrow.visible = goal.visible and to_target.length() > 260.0
	arrow.position = middle + to_target.normalized() * 220.0
	arrow.rotation = to_target.angle()

func score_note() -> String:
	var best: int = Globals.best(get_tree().current_scene.scene_file_path, "score", 0)
	return "NEW BEST!" if new_best_score else "best %d" % best if best else ""

func time_note() -> String:
	var best: float = Globals.best(get_tree().current_scene.scene_file_path, "time", 0.0)
	return "NEW BEST!" if new_best_time else "best " + Globals.format_time(best) if best else ""

func result_text() -> String:
	return "Score  %d   %s\nTime  %s   %s\nKills  %d\nBest combo  %d" % [score, score_note(), Globals.format_time(time), time_note(), kills, best_combo]

## Text floating up, like "+200" from a body
func show_popup(location: Vector2, text: String, font_size: int, color: Color) -> void:
	var popup := Label.new()
	popup.text = text
	popup.add_theme_font_override("font", FONT)
	popup.add_theme_font_size_override("font_size", font_size)
	popup.add_theme_color_override("font_color", color)
	popup.add_theme_color_override("font_outline_color", Color.BLACK)
	popup.add_theme_constant_override("outline_size", 8)
	popup.position = location + Vector2(-FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0, -60)
	popup.z_index = 50
	get_tree().current_scene.add_child(popup)
	var tween := popup.create_tween()
	tween.tween_property(popup, "position:y", popup.position.y - 70.0, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(popup, "modulate:a", 0.0, 0.3).set_delay(0.5)
	tween.tween_callback(popup.queue_free)

func punch(label: Label, amount: float) -> void:
	label.pivot_offset = Vector2(label.size.x, label.size.y / 2)
	label.scale = Vector2.ONE * amount
	label.create_tween().tween_property(label, "scale", Vector2.ONE, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func end_level(text: String, color: Color, sound: String) -> void:
	if ended:
		return
	ended = true
	goal.hide()
	title.text = text
	title.add_theme_color_override("font_color", color)
	results.visible = show_score
	results.text = ("Grade  %s\n" % grade if grade else "") + result_text() + ("" if Globals.touch else "\n\nPress T to restart")

	var tween := create_tween()
	tween.tween_interval(0.9)
	tween.tween_callback(wait_for_talk.bind(tween))
	tween.tween_callback(open_end_screen)
	tween.tween_callback(Globals.play.bind(sound))
	tween.tween_property(dim, "modulate:a", 1.0, 0.4)
	tween.parallel().tween_property(title, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(title, "scale", Vector2.ONE, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(results, "modulate:a", 1.0, 0.3)
	tween.tween_property(buttons, "modulate:a", 1.0, 0.3)

## The professor has the last word before the end screen
func wait_for_talk(tween: Tween) -> void:
	if Dialogic.current_timeline != null:
		tween.pause()
		Dialogic.timeline_ended.connect(tween.play, CONNECT_ONE_SHOT)

func open_end_screen() -> void:
	stats.hide()
	other_exam.visible = get_tree().get_first_node_in_group("professor") != null
	other_exam.text = "Try the normal exam" if Globals.easy_professor else "Try the EASY exam"
	end_screen.show()
	for item in [dim, title, results, buttons]:
		item.modulate.a = 0.0
	title.pivot_offset = title.size / 2
	title.scale = Vector2.ONE * 3.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Globals.player:
		Globals.player.process_mode = Node.PROCESS_MODE_DISABLED  # no shooting while clicking buttons

## Only in the level of the professor: restarts with the other difficulty
func _on_other_exam_pressed() -> void:
	Globals.easy_professor = not Globals.easy_professor
	Globals.save_settings()
	Globals.restart_level()

func _on_restart_pressed() -> void:
	Globals.restart_level()

func _on_main_menu_pressed() -> void:
	Globals.go_to_main_menu()
