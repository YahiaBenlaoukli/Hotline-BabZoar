extends Node2D

# UI Elements
@onready var ui_container_1: HBoxContainer = $CanvasLayer/HBoxContainer
@onready var ui_container_2: HBoxContainer = $CanvasLayer/HBoxContainer2
@onready var ui_container_3: HBoxContainer = $CanvasLayer/HBoxContainer3
@onready var ammo_label: Label = $CanvasLayer/Label
@onready var hint: Label = $CanvasLayer/Hint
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
	"first_enemies_check": false
}

# Preloaded Scenes
var player_scene: PackedScene = preload("res://Scenes/player.tscn")
var pickup_scene: PackedScene = preload("res://Scenes/pick_up_pistol.tscn")

# Lessons in the right room after the first dummy: Boss talks, then the goal starts
const TRAINING: Array[Dictionary] = [
	{"dialogue": "crowbar", "weapon": Globals.WeaponType.MELEE, "pickup": preload("res://Scenes/pick_up_crowbar.tscn"),
		"hint": "{grab}: take the crowbar\n{shoot}: swing it at the dummy"},
	{"dialogue": "revolver", "weapon": Globals.WeaponType.REVOLVER, "pickup": preload("res://Scenes/pick_up_pis.tscn"),
		"hint": "{grab} on the revolver to swap weapons\nThen shoot the dummy"},
	{"dialogue": "dash", "hint": "Press {dash} while moving to dash"},
	{"dialogue": "strike", "weapon": Globals.WeaponType.MELEE, "pickup": preload("res://Scenes/pick_up_crowbar.tscn"),
		"hint": "Hold the crowbar and aim at the dummy\n{lock}: lock on, then press {dash}"},
	{"dialogue": "adrenaline", "weapon": Globals.WeaponType.MELEE, "pickup": preload("res://Scenes/pick_up_crowbar.tscn"),
		"targets": [Vector2(1960, 800), Vector2(2100, 900), Vector2(1960, 1000)],
		"hint": "Kill all 3 dummies quickly, one after the other\nThen let the gun on the wall hit you"},
	{"dialogue": "heavy", "weapon": Globals.WeaponType.MELEE, "pickup": preload("res://Scenes/pick_up_crowbar.tscn"),
		"hint": "Hit him twice: first the helmet, then the head"},
]
const GUARD_SCENE := preload("res://Scenes/enemy.tscn")
const HEAVY_SCENE := preload("res://Scenes/enemy_heavy.tscn")
## They come in through the front door once the lessons are over
const INTRUDERS := [[GUARD_SCENE, Vector2(598, 854)], [GUARD_SCENE, Vector2(314, 1120)], [HEAVY_SCENE, Vector2(250, 850)]]
const GUN_SCENE := preload("res://Scenes/assault.tscn")
const GUN_POSITION := Vector2(2235, 960)
const GUN_DELAY := 1.2  # time to notice the glow first
const ARRIVAL_TIME := 2.0  # until the bus has let the player out
const DUMMY_SCENE := preload("res://Scenes/manquin.tscn")
const ITEM_POSITION := Vector2(1760, 850)
const DUMMY_POSITION := Vector2(2140, 850)

const DUMMY_DELAY := 1.0  # longer than a swing, or the same swing kills the new dummy too

var wall_gun: Weapon = null  # shoots the player in the adrenaline lesson
var gun_wait := 0.0
var dummy_wait := 0.0
var step := -1  # in TRAINING, -1 is the first dummy
var step_active := false
var step_passed := false

# Constants
const RESPAWN_POSITION := Vector2(1196.0, 962.0)
const WEAPON_SPAWN_POSITION := Vector2(1280.0, 961.0)

func _ready() -> void:
	Globals.play_song("tutorial")
	_initialize_game()
	_setup_ui()
	_connect_signals()

func _initialize_game() -> void:
	if Globals.training_done:
		_start_at_checkpoint()
	else:
		Globals.is_dash_unlocked = false
		_start_intro()
	randomize()
	Input.set_mouse_mode(Input.MOUSE_MODE_CONFINED_HIDDEN)  # it has to stay in the window for aiming

func _start_intro() -> void:
	if Globals.arrive_by_bus:
		await get_tree().create_timer(ARRIVAL_TIME, false).timeout
	Dialogic.start("Level_1")

func _setup_ui() -> void:
	ui_container_1.visible = false
	ui_container_2.visible = false
	ui_container_3.visible = false
	ammo_status_label.visible = false
	if Globals.touch:
		for container in [ui_container_1, ui_container_2, ui_container_3]:
			for picture in container.find_children("*", "Sprite2D"):
				picture.hide()
		ui_container_1.get_node("Label").text = "Use the left stick"
		ui_container_2.get_node("Label").text += " GRAB"
		ui_container_3.get_node("Label").text = "Aim at someone and press LOCK"

func _connect_signals() -> void:
	Dialogic.signal_event.connect(_on_dialogic_signal)
	Globals.enemy_killed.connect(_on_enemy_killed)
	Globals.player_died.connect(_on_player_died)
	Globals.adrenaline_burst.connect(_on_adrenaline_burst)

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
			_remove_barrier("left")  # the way in from the yard
		
		"upside_unded":
			tutorial_state.right_side_phase = true
			_remove_barrier("right")
		
		"pickupended":
			ui_container_2.visible = true
		
		"eastergg_end":
			_handle_easter_egg_death()
		
		"leftside_eded":
			ui_container_3.visible = true
		
		"lesson":
			_start_step()
		
		"tuto_ended":
			Globals.go_to_main_menu()

func _remove_barrier(barrier_name: String) -> void:
	if barriers.has(barrier_name) and is_instance_valid(barriers[barrier_name]):
		barriers[barrier_name].queue_free()

func _handle_easter_egg_death() -> void:
	respawn_timer.start()
	player.explode()

func _on_controltimer_timeout() -> void:
	Dialogic.start("Shooting")
	ui_container_1.visible = false

func _physics_process(_delta: float) -> void:
	_update_ammo_display()
	if is_instance_valid(player):
		# takes over exactly where the view was when the player dies
		var camera: Camera2D = player.get_node("Camera2D")
		death_camera.position = camera.get_screen_center_position() - camera.offset
	_handle_tutorial_progression()

func _update_ammo_display() -> void:
	if not player or not is_instance_valid(player.weapon) or player.weapon.type == Globals.WeaponType.MELEE:
		ammo_label.visible = false
		ammo_status_label.visible = false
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
	
	# Right side phase
	if tutorial_state.right_side_phase:
		Dialogic.start("rightside")
		tutorial_state.right_side_phase = false
	
	# Mannequin phase
	if step < TRAINING.size():
		_handle_training()
	
	# Enemies phase
	if _is_enemies_container_empty() and tutorial_state.first_enemies_check and is_instance_valid(player):
		Dialogic.start("ending_tuto")
		tutorial_state.first_enemies_check = false
		ui_container_3.visible = false
		if is_instance_valid(easter_location):
			easter_location.queue_free()  # it would replace the ending

func _handle_training() -> void:
	if not is_instance_valid(player):
		return
	# Nobody gets stuck here without bullets
	if is_instance_valid(player.weapon) and player.weapon.type != Globals.WeaponType.MELEE and player.weapon.current_ammo == 0:
		player.weapon.current_ammo = player.weapon.max_ammo
	if step == -1:
		if _is_mannequin_container_empty():
			_next_step()
	elif step_active:
		if Globals.is_dash_unlocked and not player.is_dashing:
			player.blood_meter = player.BLOOD_FULL
		if not TRAINING[step].has("weapon"):
			step_passed = player.is_dashing
		if is_instance_valid(wall_gun):
			_aim_wall_gun()
		if step_passed:
			_next_step()
		elif TRAINING[step].has("weapon") and _is_mannequin_container_empty() and not player.adrenaline:
			dummy_wait -= get_physics_process_delta_time()
			if dummy_wait <= 0.0:
				_spawn_targets()  # killed some other way, try again

func _next_step() -> void:
	step += 1
	step_active = false
	step_passed = false
	hint.hide()
	if step < TRAINING.size():
		Dialogic.start("res://Dialgue/%s.dtl" % TRAINING[step].dialogue)
		return
	Globals.training_done = true
	_let_intruders_in()
	Dialogic.start("leftside")
	_remove_barrier("down")

func _start_step() -> void:
	var lesson := TRAINING[step]
	step_active = true
	hint.text = lesson.hint.format(Globals.keys)
	hint.show()
	if not lesson.has("weapon"):
		Globals.is_dash_unlocked = true
		$HUD.show_blood_only()
		return
	_spawn_targets()
	if lesson.dialogue == "adrenaline":
		$HUD.practice = true
		_hang_wall_gun()
	if not is_instance_valid(player.weapon) or player.weapon.type != lesson.weapon:
		var pickup = lesson.pickup.instantiate()
		pickup.position = ITEM_POSITION
		add_child(pickup)

## Clears the last dummy's body, so they never pile up
func _spawn_targets() -> void:
	dummy_wait = DUMMY_DELAY
	get_tree().call_group("remains", "queue_free")
	var is_heavy: bool = TRAINING[step].dialogue == "heavy"
	for location in TRAINING[step].get("targets", [DUMMY_POSITION]):
		var target := (HEAVY_SCENE if is_heavy else DUMMY_SCENE).instantiate()
		target.position = location
		target.rotation = PI if is_heavy else 0.0
		mannequin_container.add_child(target)
		if is_heavy:
			target.ai.set_physics_process(false)  # holds still for the lesson

func _hang_wall_gun() -> void:
	wall_gun = GUN_SCENE.instantiate()
	wall_gun.position = GUN_POSITION
	wall_gun.scale = Vector2(1.8, 1.8)  # same pixel size as in the hands
	add_child(wall_gun)
	wall_gun.sprite_2d.flip_v = true  # it always points to the left

## Never fires unless the hit is survived for sure
func _aim_wall_gun() -> void:
	wall_gun.look_at(player.global_position)
	if not player.adrenaline or $HUD.combo_left < 1.0:
		gun_wait = GUN_DELAY
		return
	gun_wait -= get_physics_process_delta_time()
	if gun_wait <= 0.0:
		gun_wait = GUN_DELAY
		wall_gun.initialize(1, wall_gun.max_ammo)
		wall_gun.shoot(player.global_position)

func _on_adrenaline_burst(_location: Vector2) -> void:
	if not is_instance_valid(wall_gun):
		return
	wall_gun.queue_free()
	step_active = false  # no new dummies while the effect plays
	await get_tree().create_timer(1.5, false).timeout
	_next_step()

func _let_intruders_in() -> void:
	for intruder in INTRUDERS:
		var enemy: Node2D = intruder[0].instantiate()
		enemy.position = intruder[1]
		enemies_container.add_child(enemy)
	tutorial_state.first_enemies_check = true

## Only counts with the weapon of the lesson. The last one needs the teleport kill, which empties the meter
func _on_enemy_killed(_location: Vector2) -> void:
	if step_active and TRAINING[step].dialogue == "heavy":
		step_passed = true
		return
	if not step_active or TRAINING[step].dialogue == "adrenaline" or not is_instance_valid(player) or not is_instance_valid(player.weapon):
		return
	var teleported: bool = player.blood_meter < player.BLOOD_FULL and not player.is_dashing
	step_passed = player.weapon.type == TRAINING[step].get("weapon") and (TRAINING[step].dialogue != "strike" or teleported)

## After dying in the last fight: straight back to it, without the lessons
func _start_at_checkpoint() -> void:
	step = TRAINING.size()
	for barrier in barriers:
		_remove_barrier(barrier)
	pickup_area.queue_free()
	for dummy in mannequin_container.get_children():
		dummy.queue_free()
	$HUD.show_blood_only()
	$HUD.practice = true
	player.position = RESPAWN_POSITION
	_let_intruders_in()
	_spawn_weapon()
	_start_post_respawn_dialogue()

func _is_any_movement_input() -> bool:
	return (Input.is_action_pressed("Left") or 
			Input.is_action_pressed("Right") or 
			Input.is_action_pressed("Up") or 
			Input.is_action_pressed("Down") or 
			Input.is_action_pressed("Dash"))

func _is_weapon_container_empty() -> bool:
	return weapon_container.get_child_count() == 0

func _is_mannequin_container_empty() -> bool:
	return mannequin_container.get_child_count() == 0

func _is_enemies_container_empty() -> bool:
	return enemies_container.get_child_count() == 0

func _on_player_died() -> void:
	if Dialogic.current_timeline != null:
		Dialogic.end_timeline(true)

func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	Globals.is_dash_unlocked = true

# Signal Handlers
func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Dialogic.start("pickup")
		pickup_area.queue_free()

func _on_easterlocation_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		Dialogic.start("easteregg")
		easter_location.queue_free()

func _on_respawntimer_timeout() -> void:
	_respawn_player()
	_spawn_weapon()
	_start_post_respawn_dialogue()

func _respawn_player() -> void:
	var new_player = player_scene.instantiate()
	new_player.position = RESPAWN_POSITION
	get_tree().current_scene.add_child(new_player)
	new_player.get_node("Camera2D").make_current()
	player = new_player

func _spawn_weapon() -> void:
	var weapon = pickup_scene.instantiate()
	weapon.position = WEAPON_SPAWN_POSITION
	add_child(weapon)

func _start_post_respawn_dialogue() -> void:
	Dialogic.start("leftside2")
