extends CanvasLayer

const KILL_SCORE := 100
const COMBO_TIME := 5.0
const MAX_MULTIPLIER := 10
const FONT = preload("res://Assets/Fonts/Minecraft.ttf")

## Off in the tutorial: no timer or score, and killing everyone does not end the level
@export var show_score := true

@onready var stats: Control = $Stats
@onready var time_label: Label = $Stats/Time
@onready var score_label: Label = $Stats/Score
@onready var combo_label: Label = $Stats/Combo
@onready var combo_bar: ColorRect = $Stats/ComboBar
@onready var end_screen: Control = $EndScreen
@onready var dim: ColorRect = $EndScreen/Dim
@onready var title: Label = $EndScreen/Box/Title
@onready var results: Label = $EndScreen/Box/Results
@onready var buttons: VBoxContainer = $EndScreen/Box/Buttons

var time := 0.0
var score := 0
var kills := 0
var combo := 0
var best_combo := 0
var combo_left := 0.0
var ended := false

func _ready() -> void:
	stats.visible = show_score
	Globals.enemy_killed.connect(_on_enemy_killed)
	Globals.player_died.connect(end_level.bind("YOU DIED", Color(0.85, 0.1, 0.1), "death"))

func _process(delta: float) -> void:
	if not ended:
		time += delta
		combo_left = maxf(combo_left - delta, 0.0)
		if combo_left == 0.0:
			combo = 0
	time_label.text = format_time(time)
	score_label.text = str(score)
	combo_label.visible = combo > 1
	combo_label.text = "%d KILLS  x%d" % [combo, multiplier()]
	combo_bar.visible = combo > 0
	combo_bar.scale.x = combo_left / COMBO_TIME

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("respawn") and (ended or show_score):
		Globals.restart_level()

func multiplier() -> int:
	return mini(combo, MAX_MULTIPLIER)

func format_time(seconds: float) -> String:
	return "%02d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60.0)]

func _on_enemy_killed(location: Vector2) -> void:
	Globals.play("kill", location)
	Globals.freeze()
	Globals.shake(10.0)
	if not show_score or ended:
		return
	kills += 1
	combo += 1
	combo_left = COMBO_TIME
	best_combo = maxi(best_combo, combo)
	score += KILL_SCORE * multiplier()
	show_popup(location)
	punch(score_label, 1.4)
	punch(combo_label, 1.6)
	if get_tree().get_nodes_in_group("enemies").all(func(enemy): return enemy.is_queued_for_deletion()):
		end_level("LEVEL CLEARED", Color(0.45, 0.85, 1.0), "clear")

## "+200" floating up from the body
func show_popup(location: Vector2) -> void:
	var popup := Label.new()
	popup.text = "+%d" % (KILL_SCORE * multiplier())
	popup.add_theme_font_override("font", FONT)
	popup.add_theme_font_size_override("font_size", mini(28 + combo * 4, 56))
	popup.add_theme_color_override("font_color", Color.YELLOW.lerp(Color.RED, float(multiplier() - 1) / (MAX_MULTIPLIER - 1)))
	popup.add_theme_color_override("font_outline_color", Color.BLACK)
	popup.add_theme_constant_override("outline_size", 8)
	popup.position = location + Vector2(-30, -60)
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
	title.text = text
	title.add_theme_color_override("font_color", color)
	results.visible = show_score
	results.text = "Score  %d\nTime  %s\nKills  %d\nBest combo  %d\n\nPress T to restart" % [score, format_time(time), kills, best_combo]

	var tween := create_tween()
	tween.tween_interval(0.9)
	tween.tween_callback(open_end_screen)
	tween.tween_callback(Globals.play.bind(sound))
	tween.tween_property(dim, "modulate:a", 1.0, 0.4)
	tween.parallel().tween_property(title, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(title, "scale", Vector2.ONE, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(results, "modulate:a", 1.0, 0.3)
	tween.tween_property(buttons, "modulate:a", 1.0, 0.3)

func open_end_screen() -> void:
	stats.hide()
	end_screen.show()
	for item in [dim, title, results, buttons]:
		item.modulate.a = 0.0
	title.pivot_offset = title.size / 2
	title.scale = Vector2.ONE * 3.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if Globals.player:
		Globals.player.process_mode = Node.PROCESS_MODE_DISABLED  # no shooting while clicking buttons

func _on_restart_pressed() -> void:
	Globals.restart_level()

func _on_main_menu_pressed() -> void:
	Globals.go_to_main_menu()
