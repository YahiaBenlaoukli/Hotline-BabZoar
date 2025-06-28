extends Control


func _on_start_game_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/world.tscn")


func _on_option_pressed() -> void:
	Globals.load_screen_to_scene("res://Scenes/level_1.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
