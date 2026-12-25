extends Control
## Rolls once, then goes back to the main menu. A click or Escape leaves early

const ROLL_TIME := 22.0
const FADE_TIME := 1.5

@onready var text: Label = $Text

func _ready() -> void:
	Globals.play_song("menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# comes out of the dark, the color the ending fades to
	var fade := create_tween().set_parallel()
	fade.tween_property($Background, "color", $Background.color, FADE_TIME).from(Color(0.03, 0.01, 0.06))
	fade.tween_property(text, "modulate:a", 1.0, FADE_TIME).from(0.0)
	var roll := create_tween()
	roll.tween_property(text, "position:y", -text.get_combined_minimum_size().y, ROLL_TIME).from(size.y * 0.35)
	roll.tween_callback(Globals.go_to_main_menu)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") or event.is_action_pressed("Shoot"):
		Globals.go_to_main_menu()
