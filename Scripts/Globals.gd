extends Node2D

signal enemy_killed(location: Vector2)
signal player_died
signal lecture_taken(location: Vector2)
signal adrenaline_burst(location: Vector2)  # survived a hit, which costs the combo

enum WeaponType{
	NONE,
	PISTOL,
	ASSAULT,
	SHOTGUN,
	SMG,
	MELEE,
	REVOLVER
}
var _loading_screen_scene = preload("res://Scenes/loading_screen.tscn")
var is_dash_unlocked : bool = true
var training_done := false  # the tutorial restarts at its last fight

var player : CharacterBody2D = null
var shake_strength := 0.0

const LOOK_DISTANCE := Vector2(480, 240)  # how far the camera looks ahead
const LOOK_EDGE := 0.7  # starts this far from the middle of the screen to its edge
const LOOK_SPEED := 6.0
var look := Vector2.ZERO

## What the tutorial calls the controls, also used in its dialogues
var keys := {"move": "WASD", "shoot": "Left Click", "grab": "Right Click", "lock": "Scroll Wheel Click", "dash": "E"}
const TOUCH_KEYS := {"move": "left stick", "shoot": "Push the right stick to its edge", "grab": "GRAB", "lock": "LOCK", "dash": "DASH"}
var touch: CanvasLayer = null  # only on phones
var next_level := ""     # where the bus is going
var arrive_by_bus := true  # not when restarting, that has to be quick
var ride_results: Array[Dictionary] = []  # counted up during the ride
var ride_grade := ""

const LEVELS: Array[String] = ["res://Scenes/world.tscn", "res://Scenes/world_2.tscn", "res://Scenes/world_3.tscn", "res://Scenes/world_4.tscn"]  # in order, for the menu
const RANKS := "CBASP"  # worst to best, P is for S in everything
const GRADE_COLORS := {"P": Color(1, 0.85, 0.2), "S": Color(1, 0.15, 0.15), "A": Color(1, 0.5, 0.1), "B": Color(1, 0.9, 0.35), "C": Color(0.4, 0.85, 0.4)}
const PROGRESS_PATH := "user://progress.cfg"
var progress := ConfigFile.new()  # a section per cleared level: score, grade, time

const SOUNDS := ["clear", "click", "death", "empty", "hit", "hover", "kill", "pickup", "pistol", "revolver", "rifle", "swing",
	"bus_door", "bus_drive", "bus_ride", "bus_back", "dash", "stamp", "slam", "heartbeat", "adrenaline", "clang",
	"hurt", "pickup_gun", "step_floor", "step_grass1", "step_grass2", "step_grass3"]  # files in Assets/Sounds
var sounds := {}

## Beats: where the song really ends and loops, the files have silence after that. Volume: in dB, evens them out
const SONGS := {
	"menu": {"file": "861789__loudkevin__warmth-140bpmloop.mp3", "bpm": 140.0, "beats": 240, "volume": 3.0},
	"tutorial": {"file": "857237__loudkevin__home-140bpmloop.mp3", "bpm": 140.0, "beats": 192, "volume": -5.0},
	"level": {"file": "866845__loudkevin__oncoming-loop140bpm.wav", "bpm": 140.0, "beats": 160, "volume": -8.0},
	"level_2": {"file": "852688__loudkevin__beat-6.mp3", "bpm": 150.0, "beats": 128, "volume": 2.0},
	"level_3": {"file": "857237__loudkevin__home-140bpmloop.mp3", "bpm": 140.0, "beats": 192, "volume": -1.0},  # the tutorial song, as loud as the other levels
	"boss": {"file": "852291__loudkevin__pls_20-140bpmloop.mp3", "bpm": 140.0, "beats": 176, "volume": -6.0},
	"ending": {"file": "857030__loudkevin__vibing.mp3", "bpm": 90.0, "beats": 96, "volume": -2.0},
}
const SONG_FADE := 1.0
var song := ""
var music: AudioStreamPlayer = null

const SETTINGS_PATH := "user://settings.cfg"
const BASE_SIZE := Vector2i(1152, 648)  # the size every scene is designed for
var fullscreen := false
var resolution := BASE_SIZE
var flashing := true  # screen shake, flashes and pulsing, some players cannot stand them
var easy_professor := false
var volumes := {"Music": 0.8, "Effects": 0.8}  # per audio bus, 0 to 1

func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)

func _ready() -> void:
	if OS.has_feature("mobile"):
		touch = preload("res://Scripts/touch_controls.gd").new()
		add_child(touch)
		keys = TOUCH_KEYS
	# Scale the picture to any window; other aspect ratios get black bars
	var window := get_window()
	window.content_scale_size = BASE_SIZE
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP

	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		fullscreen = config.get_value("display", "fullscreen", fullscreen)
		resolution = config.get_value("display", "resolution", resolution)
		flashing = config.get_value("display", "flashing", flashing)
		easy_professor = config.get_value("game", "easy_professor", easy_professor)
		for bus in volumes:
			volumes[bus] = config.get_value("audio", bus, volumes[bus])
	apply_display()
	progress.load(PROGRESS_PATH)  # there is none before the first cleared level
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
	config.set_value("display", "flashing", flashing)
	config.set_value("game", "easy_professor", easy_professor)
	for bus in volumes:
		config.set_value("audio", bus, volumes[bus])
	config.save(SETTINGS_PATH)

func best(level: String, key: String, default: Variant) -> Variant:
	return progress.get_value(level.get_file().get_basename(), key, default)

func is_cleared(level: String) -> bool:
	return progress.has_section(level.get_file().get_basename())

func is_unlocked(level: String) -> bool:
	var index := LEVELS.find(level)
	return index == 0 or is_cleared(level) or is_cleared(LEVELS[index - 1])

## The best score, time and grade can come from different runs
func save_result(level: String, score: int, time: float, grade: String) -> void:
	var section := level.get_file().get_basename()
	if score > best(level, "score", 0):
		progress.set_value(section, "score", score)
	if RANKS.find(grade) > RANKS.find(best(level, "grade", "")):
		progress.set_value(section, "grade", grade)
	if time < best(level, "time", INF):
		progress.set_value(section, "time", time)
	progress.save(PROGRESS_PATH)

func format_time(seconds: float) -> String:
	return "%02d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60.0)]

## Plays a sound from SOUNDS. With a location it gets quieter with distance
func play(sound: String, location := Vector2.INF, pitch := 1.0) -> void:
	var speaker = AudioStreamPlayer.new() if location == Vector2.INF else AudioStreamPlayer2D.new()
	speaker.stream = sounds[sound]
	speaker.bus = &"Effects"
	speaker.pitch_scale = pitch
	if location != Vector2.INF:
		speaker.position = location
		speaker.max_distance = 1600.0
		speaker.pitch_scale = randf_range(0.93, 1.07)  # repeated shots and steps sound less alike
	else:
		speaker.process_mode = Node.PROCESS_MODE_ALWAYS  # menus also work while paused
	add_child(speaker)
	speaker.finished.connect(speaker.queue_free)
	speaker.play()

## Fades over to a song from SONGS. The one that is already playing just goes on, also through restarts
func play_song(new_song: String) -> void:
	if new_song == song:
		return
	song = new_song
	if music:
		var fade_out := music.create_tween()
		fade_out.tween_property(music, "volume_linear", 0.0, SONG_FADE)
		fade_out.tween_callback(music.queue_free)
	var info: Dictionary = SONGS[song]
	var stream: AudioStream = load("res://Assets/Sounds/freesounds/" + info.file)
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(info.beats * 60.0 / info.bpm * stream.mix_rate)
	else:
		stream.loop = true
		stream.bpm = info.bpm
		stream.beat_count = info.beats
	music = AudioStreamPlayer.new()
	music.stream = stream
	music.bus = &"Music"
	music.process_mode = Node.PROCESS_MODE_ALWAYS  # goes on in the pause menu
	music.volume_linear = 0.0
	add_child(music)
	music.play()
	music.create_tween().tween_property(music, "volume_linear", db_to_linear(info.volume), SONG_FADE)

## Gives every button in the game its sounds
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(play):
		node.pressed.connect(play.bind("click"))
		node.mouse_entered.connect(func(): if not node.disabled: play("hover"))

func apply_display() -> void:
	if Engine.is_embedded_in_editor() or touch:
		return  # the editor's Game tab or the phone controls the window there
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
	if camera == null:
		return
	look = look.lerp(look_target(camera), 1.0 - exp(-LOOK_SPEED * delta))
	if look.length() < 0.5:
		look = Vector2.ZERO
	shake_strength = move_toward(shake_strength, 0.0, 40.0 * delta)
	camera.offset = look + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_strength

## In the level: where the mouse is, or the stick on phones
func aim_position() -> Vector2:
	return touch.aim_point if touch else get_viewport().get_canvas_transform().affine_inverse() * get_viewport().get_mouse_position()

## With the cursor at the edge of the screen the camera looks further that way
func look_target(camera: Camera2D) -> Vector2:
	if player == null or not player.can_process() or not player.cursor.looking_at_mouse:
		return Vector2.ZERO
	var screen := get_viewport().get_visible_rect().size
	var mouse := (get_viewport().get_canvas_transform() * aim_position() / screen * 2.0 - Vector2.ONE).clampf(-1.0, 1.0)
	var target := Vector2(smoothstep(LOOK_EDGE, 1.0, absf(mouse.x)), smoothstep(LOOK_EDGE, 1.0, absf(mouse.y))) * mouse.sign() * LOOK_DISTANCE
	var ground := get_tree().get_first_node_in_group("navigation_source") as TileMapLayer
	if ground == null:
		return target
	# not past the end of the map
	var view := screen / camera.zoom
	var seen := Rect2(camera.get_screen_center_position() - camera.offset - view / 2, view)
	var map: Rect2 = ground.global_transform * (Transform2D().scaled(Vector2(ground.tile_set.tile_size)) * Rect2(ground.get_used_rect()))
	return target.clamp((map.position - seen.position).min(Vector2.ZERO), (map.end - seen.end).max(Vector2.ZERO))

func shake(strength: float) -> void:
	if flashing:
		shake_strength = maxf(shake_strength, strength)

## Lights up a full-screen rectangle that fades again
func flash(screen: ColorRect, strength: float) -> void:
	if flashing:
		screen.color.a = strength
		screen.create_tween().tween_property(screen, "color:a", 0.0, 0.5)

## Very short stop on a kill, or slow motion with other values
func freeze(speed := 0.05, time := 0.07) -> void:
	Engine.time_scale = speed
	await get_tree().create_timer(time, true, false, true).timeout
	Engine.time_scale = 1.0

func restart_level() -> void:
	await leave_level()
	arrive_by_bus = false
	get_tree().reload_current_scene()

func ride_to(level: String) -> void:
	next_level = level
	arrive_by_bus = true
	get_tree().change_scene_to_file("res://Scenes/bus_ride.tscn")

func go_to_main_menu() -> void:
	await leave_level()
	arrive_by_bus = true
	training_done = false
	get_tree().change_scene_to_file("res://Scenes/main_screen.tscn")

## The dialogue box lives outside the level, so it has to be closed before leaving
func leave_level() -> void:
	get_tree().paused = false
	if Dialogic.current_timeline != null:
		await Dialogic.end_timeline(true)
