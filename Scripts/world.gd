extends Node2D

const ARRIVAL_TIME := 2.0  # until the bus has let the player out
static var told: Array[String] = []  # nobody wants to hear it again after dying

@export var story := ""  # timeline in Dialgue, told on arrival
@export var song := "level"  # from Globals.SONGS

@onready var label: Label = $CanvasLayer/Label
@onready var player: Player = $Player
@onready var ammo_status: Label = $"CanvasLayer/Ammo status"
@onready var death_camera: Camera2D = $death_camera


# Called when the node enters the scene tree for the first time.
func _ready():
	Globals.play_song(song)
	ammo_status.visible = false
	randomize()
	Input.set_mouse_mode(Input.MOUSE_MODE_CONFINED_HIDDEN)  # it has to stay in the window for aiming
	if story:
		create_tween().tween_callback(tell.bind(story)).set_delay(ARRIVAL_TIME if Globals.arrive_by_bus else 0.0)

## Plays a timeline once, the player holds still until it is over
func tell(timeline: String) -> void:
	if timeline in told or not is_instance_valid(player):
		return
	told.append(timeline)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	Dialogic.start("res://Dialgue/%s.dtl" % timeline)
	await Dialogic.timeline_ended
	if is_instance_valid(player):
		player.process_mode = Node.PROCESS_MODE_INHERIT

func _physics_process(delta: float) -> void:
	show_bullets()
	if player:
		death_camera.position = player.global_position

func _exit_tree():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func show_bullets() -> void:
	if player:
		if is_instance_valid(player.weapon) and player.weapon.type != Globals.WeaponType.MELEE:
			label.visible = true
			label.text = str(player.weapon.current_ammo) + " / " + str(player.weapon.max_ammo) 
			if player.weapon.current_ammo == 0:
				ammo_status.visible = true
			else:
				ammo_status.visible = false
		else:
			label.visible = false
			ammo_status.visible = false
