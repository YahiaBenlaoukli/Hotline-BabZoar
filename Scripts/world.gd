extends Node2D
@onready var label: Label = $CanvasLayer/Label
@onready var player: Player = $Player
@onready var ammo_status: Label = $"CanvasLayer/Ammo status"
@onready var death_camera: Camera2D = $death_camera


# Called when the node enters the scene tree for the first time.
func _ready():
	ammo_status.visible = false
	randomize()
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	


func _physics_process(delta: float) -> void:
	show_bullets()
	if Input.is_action_just_pressed("respawn"):
		get_tree().change_scene_to_file("res://Scenes/world.tscn")
	if player:
		death_camera.position = player.global_position

func _exit_tree():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func show_bullets() -> void:
	if player:
		if is_instance_valid(player.weapon):
			label.visible = true
			label.text = str(player.weapon.current_ammo) + " / " + str(player.weapon.max_ammo) 
			if player.weapon.current_ammo == 0:
				ammo_status.visible = true
			else:
				ammo_status.visible = false
		else:
			label.visible = false
