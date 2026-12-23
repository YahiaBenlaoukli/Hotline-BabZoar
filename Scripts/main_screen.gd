extends Control

@onready var menu: BoxContainer = $BoxContainer
@onready var options_menu: VBoxContainer = $OptionsMenu


func _on_start_game_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/world.tscn")


func _on_tutorial_pressed() -> void:
	Globals.load_screen_to_scene("res://Scenes/level_1.tscn")


func _on_options_pressed() -> void:
	menu.hide()
	options_menu.show()


func _on_options_menu_closed() -> void:
	options_menu.hide()
	menu.show()


func _on_quit_pressed() -> void:
	get_tree().quit()
