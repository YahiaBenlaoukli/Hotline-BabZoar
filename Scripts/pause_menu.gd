extends CanvasLayer

@onready var buttons: VBoxContainer = $Buttons
@onready var options_menu: VBoxContainer = $OptionsMenu

var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if visible:
			resume()
		else:
			pause()

func pause() -> void:
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	show()

func resume() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = previous_mouse_mode

func _on_options_pressed() -> void:
	buttons.hide()
	options_menu.show()

func _on_options_menu_closed() -> void:
	options_menu.hide()
	buttons.show()

func _on_restart_pressed() -> void:
	Globals.restart_level()

func _on_main_menu_pressed() -> void:
	Globals.go_to_main_menu()

func _on_quit_pressed() -> void:
	get_tree().quit()
