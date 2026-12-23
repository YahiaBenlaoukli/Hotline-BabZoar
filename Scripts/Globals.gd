extends Node2D

signal enemy_killed(location: Vector2)
signal player_died

enum WeaponType{
	NONE,
	PISTOL,
	ASSAULT,
	SHOTGUN,
	SMG,
	MELEE
}
var _loading_screen_scene = preload("res://Scenes/loading_screen.tscn")
var is_dash_unlocked : bool = true

var player : CharacterBody2D = null
var shake_strength := 0.0

const SOUNDS := ["clear", "click", "death", "empty", "hit", "hover", "kill", "pickup", "pistol", "rifle", "swing",
	"hurt", "pickup_gun", "step_floor", "step_grass1", "step_grass2", "step_grass3"]  # files in Assets/Sounds
var sounds := {}

const SETTINGS_PATH := "user://settings.cfg"
const BASE_SIZE := Vector2i(1152, 648)  # the size every scene is designed for
var fullscreen := false
var resolution := BASE_SIZE
var volumes := {"Music": 0.8, "Effects": 0.8}  # per audio bus, 0 to 1

func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)

func _ready() -> void:
	# Scale the picture to any window; other aspect ratios get black bars
	var window := get_window()
	window.content_scale_size = BASE_SIZE
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP

	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		fullscreen = config.get_value("display", "fullscreen", fullscreen)
		resolution = config.get_value("display", "resolution", resolution)
		for bus in volumes:
			volumes[bus] = config.get_value("audio", bus, volumes[bus])
	apply_display()
	for bus in volumes:
		apply_volume(bus)
	for sound in SOUNDS:
		sounds[sound] = load("res://Assets/Sounds/%s.wav" % sound)

func set_display(new_fullscreen: bool, new_resolution: Vector2i) -> void:
	fullscreen = new_fullscreen
	resolution = new_resolution
	apply_display()
	save_settings()

func set_volume(bus: String, volume: float) -> void:
	volumes[bus] = volume
	apply_volume(bus)
	save_settings()

func apply_volume(bus: String) -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), volumes[bus])

func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "resolution", resolution)
	for bus in volumes:
		config.set_value("audio", bus, volumes[bus])
	config.save(SETTINGS_PATH)

## Plays a sound from SOUNDS. With a location it gets quieter with distance
func play(sound: String, location := Vector2.INF) -> void:
	var speaker = AudioStreamPlayer.new() if location == Vector2.INF else AudioStreamPlayer2D.new()
	speaker.stream = sounds[sound]
	speaker.bus = &"Effects"
	if location != Vector2.INF:
		speaker.position = location
		speaker.max_distance = 1600.0
		speaker.pitch_scale = randf_range(0.93, 1.07)  # repeated shots and steps sound less alike
	else:
		speaker.process_mode = Node.PROCESS_MODE_ALWAYS  # menus also work while paused
	add_child(speaker)
	speaker.finished.connect(speaker.queue_free)
	speaker.play()

## Gives every button in the game its sounds
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(play):
		node.pressed.connect(play.bind("click"))
		node.mouse_entered.connect(func(): if not node.disabled: play("hover"))

func apply_display() -> void:
	if Engine.is_embedded_in_editor():
		return  # the editor's Game tab controls the window there
	var window := get_window()
	window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if not fullscreen:
		window.size = resolution
		window.move_to_center()

func load_screen_to_scene(target : String) -> void:
	var loading_screen = _loading_screen_scene.instantiate()
	loading_screen.next_scene_to_load  = target
	get_tree().current_scene.add_child(loading_screen)

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null or (shake_strength == 0.0 and camera.offset == Vector2.ZERO):
		return
	shake_strength = move_toward(shake_strength, 0.0, 40.0 * delta)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_strength

func shake(strength: float) -> void:
	shake_strength = maxf(shake_strength, strength)

## Very short stop on a kill
func freeze() -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(0.07, true, false, true).timeout
	Engine.time_scale = 1.0

func restart_level() -> void:
	await leave_level()
	get_tree().reload_current_scene()

func go_to_main_menu() -> void:
	await leave_level()
	get_tree().change_scene_to_file("res://Scenes/main_screen.tscn")

## The dialogue box lives outside the level, so it has to be closed before leaving
func leave_level() -> void:
	get_tree().paused = false
	if Dialogic.current_timeline != null:
		await Dialogic.end_timeline(true)
