extends Node2D

# UI Elements
@onready var ui_container_1: HBoxContainer = $CanvasLayer/HBoxContainer
@onready var ui_container_2: HBoxContainer = $CanvasLayer/HBoxContainer2
@onready var ui_container_3: HBoxContainer = $CanvasLayer/HBoxContainer3
@onready var ammo_label: Label = $CanvasLayer/Label
@onready var ammo_status_label: Label = $"CanvasLayer/Ammo status"

# Barriers
@onready var barriers: Dictionary = {
	"up": $up,
	"right": $right,
	"down": $down,
	"left": $left
}

# Game Objects
@onready var control_timer: Timer = $controltimer
@onready var weapon_container: Node2D = $weaponcontainer
@onready var player: Player = $Player
@onready var mannequin_container: Node2D = $manquincontainer
@onready var enemies_container: Node = $enimiescntainer

# Areas and Triggers
@onready var pickup_area: Area2D = $Area2D
@onready var easter_location: Area2D = $easteregg/easterlocation

# Death/Respawn System
@onready var death_camera: Camera2D = $deathCamera2D
@onready var respawn_timer: Timer = $respawntimer

# Tutorial State Management
var tutorial_state: Dictionary = {
	"control_ended": false,
	"shooting_phase": false,
	"right_side_phase": false,
	"first_mannequin_check": true,
	"first_enemies_check": true
}

# Preloaded Scenes
var player_scene: PackedScene = preload("res://Scenes/player.tscn")
var pickup_scene: PackedScene = preload("res://Scenes/pick_up_pis.tscn")

# Constants
const RESPAWN_POSITION := Vector2(1196.0, 962.0)
const WEAPON_SPAWN_POSITION := Vector2(1280.0, 961.0)

func _ready() -> void:
	_initialize_game()
	_setup_ui()
	_connect_signals()

func _initialize_game() -> void:
	Dialogic.start("Level_1")
	Globals.is_dash_unlocked = false
	randomize()
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

func _setup_ui() -> void:
	ui_container_1.visible = false
	ui_container_2.visible = false
	ui_container_3.visible = false
	ammo_status_label.visible = false

func _connect_signals() -> void:
	Dialogic.signal_event.connect(_on_dialogic_signal)

func _on_dialogic_signal(signal_value: String) -> void:
	match signal_value:
		"controls":
			Dialogic.start("controls")
		
		"Shooting":
			tutorial_state.control_ended = true
			ui_container_1.visible = true
		
		"upside":
			tutorial_state.shooting_phase = true
			_remove_barrier("up")
		
		"upside_unded":
			Globals.dialogue_on = false
			tutorial_state.right_side_phase = true
			_remove_barrier("right")
		
		"pickupended":
			ui_container_2.visible = true
		
		"eastergg_end":
			_handle_easter_egg_death()
		
		"leftside_eded":
			ui_container_3.visible = true
			Globals.dialogue_on = false
		
		"rightside_ended", "leftside2_ended":
			Globals.dialogue_on = false

func _remove_barrier(barrier_name: String) -> void:
	if barriers.has(barrier_name) and is_instance_valid(barriers[barrier_name]):
		barriers[barrier_name].queue_free()

func _handle_easter_egg_death() -> void:
	death_camera.position = player.global_position
	respawn_timer.start()
	player.explode()
	Globals.dialogue_on = false

func _on_controltimer_timeout() -> void:
	Dialogic.start("Shooting")
	ui_container_1.visible = false

func _physics_process(_delta: float) -> void:
	_update_ammo_display()
	_handle_tutorial_progression()

func _update_ammo_display() -> void:
	if not player or not is_instance_valid(player.weapon):
		ammo_label.visible = false
		return
	
	ammo_label.visible = true
	ammo_label.text = "%d / %d" % [player.weapon.current_ammo, player.weapon.max_ammo]
	ammo_status_label.visible = (player.weapon.current_ammo == 0)

func _handle_tutorial_progression() -> void:
	# Control phase
	if tutorial_state.control_ended and _is_any_movement_input():
		control_timer.start()
		tutorial_state.control_ended = false
	
	# Shooting phase
	if tutorial_state.shooting_phase and _is_weapon_container_empty():
		ui_container_2.visible = false
		Dialogic.start("upside")
		tutorial_state.shooting_phase = false
		Globals.dialogue_on = true
	
	# Right side phase
	if tutorial_state.right_side_phase:
		Dialogic.start("rightside")
		tutorial_state.right_side_phase = false
		Globals.dialogue_on = true
	
	# Mannequin phase
	if _is_mannequin_container_empty() and tutorial_state.first_mannequin_check:
		Dialogic.start("leftside")
		tutorial_state.first_mannequin_check = false
		_remove_barrier("left")
		_remove_barrier("down")
		Globals.dialogue_on = true
	
	# Enemies phase
	if _is_enemies_container_empty() and tutorial_state.first_enemies_check:
		Dialogic.start("ending_tuto")
		tutorial_state.first_enemies_check = false
		ui_container_3.visible = false
		_transition_to_main_screen()

func _is_any_movement_input() -> bool:
	return (Input.is_action_pressed("Left") or 
			Input.is_action_pressed("Right") or 
			Input.is_action_pressed("Up") or 
			Input.is_action_pressed("Dash"))

func _is_weapon_container_empty() -> bool:
	return weapon_container.get_child_count() == 0

func _is_mannequin_container_empty() -> bool:
	return mannequin_container.get_child_count() == 0

func _is_enemies_container_empty() -> bool:
	return enemies_container.get_child_count() == 0

func _transition_to_main_screen() -> void:
	get_tree().change_scene_to_file("res://Scenes/main_screen.tscn")

func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

# Signal Handlers
func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Dialogic.start("pickup")
		pickup_area.queue_free()

func _on_easterlocation_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Dialogic.start("easteregg")
		easter_location.queue_free()
		Globals.dialogue_on = true

func _on_respawntimer_timeout() -> void:
	_respawn_player()
	_spawn_weapon()
	_start_post_respawn_dialogue()
	death_camera.queue_free()

func _respawn_player() -> void:
	var new_player = player_scene.instantiate()
	new_player.position = RESPAWN_POSITION
	get_tree().current_scene.add_child(new_player)

func _spawn_weapon() -> void:
	var weapon = pickup_scene.instantiate()
	weapon.position = WEAPON_SPAWN_POSITION
	get_tree().current_scene.add_child(weapon)

func _start_post_respawn_dialogue() -> void:
	Dialogic.start("leftside2")
	Globals.dialogue_on = true
