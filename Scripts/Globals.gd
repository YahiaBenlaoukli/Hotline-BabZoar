extends Node2D

enum WeaponType{
	NONE,
	PISTOL,
	ASSAULT,
	SHOTGUN,
	SMG
}
var _loading_screen_scene = preload("res://Scenes/loading_screen.tscn")
var is_dash_unlocked : bool = true
var dialogue_on : bool = false

var player : CharacterBody2D = null

func load_screen_to_scene(target : String) -> void:
	var loading_screen = _loading_screen_scene.instantiate()
	loading_screen.next_scene_to_load  = target
	get_tree().current_scene.add_child(loading_screen)
