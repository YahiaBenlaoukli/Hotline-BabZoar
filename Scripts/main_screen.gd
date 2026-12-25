extends Control

@onready var menu: BoxContainer = $BoxContainer
@onready var options_menu: VBoxContainer = $OptionsMenu
@onready var levels_menu: Control = $LevelsMenu
@onready var title: Label = $Title
@onready var boss: Sprite2D = $Boss
@onready var bus: Sprite2D = $Bus

var next_level := ""  # the first one not cleared yet

func _ready() -> void:
	Globals.play_song("menu")
	for level in Globals.LEVELS:
		if not Globals.is_cleared(level):
			next_level = level
			break
	# nothing to continue before level 1 is cleared or after the last one
	$BoxContainer/VBoxContainer/Continue.visible = next_level not in ["", Globals.LEVELS[0]]
	animate()


func animate() -> void:
	title.pivot_offset = title.size / 2
	title.rotation = -0.025
	swing(title, "rotation", 0.015, 2.5)
	swing(boss, "position:y", boss.position.y + 8.0, 1.8)  # breathing, his cut-off edge stays below the screen
	swing(bus, "position:y", bus.position.y - 3.0, 0.09)
	swing(bus, "position:x", bus.position.x - 60.0, 4.0)


## Back and forth between the current value and this one
func swing(node: Node, property: String, to: float, time: float) -> void:
	var from: float = node.get_indexed(property)
	var tween := node.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(node, property, to, time)
	tween.tween_property(node, property, from, time)


## The title, the boss and the bus only belong to the first page
func show_page(page: Control) -> void:
	for other in [menu, options_menu, levels_menu]:
		other.visible = other == page
	title.visible = page == menu
	boss.visible = page == menu
	bus.visible = page == menu


func _on_continue_pressed() -> void:
	get_tree().change_scene_to_file(next_level)


func _on_start_game_pressed() -> void:
	get_tree().change_scene_to_file(Globals.LEVELS[0])


func _on_tutorial_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/level_1.tscn")


func _on_levels_pressed() -> void:
	show_page(levels_menu)


func _on_levels_menu_closed() -> void:
	show_page(menu)


func _on_options_pressed() -> void:
	show_page(options_menu)


func _on_options_menu_closed() -> void:
	show_page(menu)


func _on_credits_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/credits.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
