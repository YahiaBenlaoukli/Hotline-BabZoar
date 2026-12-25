extends "res://Scripts/Actor.gd"
## The boss of the last level. Throws failed exams, calls assistants, and gives up after max_hits

signal exam_chosen(easy: bool)

const PAPER := preload("res://Scenes/exam_paper.tscn")
const LECTURE := preload("res://Scenes/lecture.tscn")
const GUARD := preload("res://Scenes/enemy.tscn")
const MELEE := preload("res://Scenes/enemy_melee.tscn")
const HEAVY := preload("res://Scenes/enemy_heavy.tscn")
const LOOKS := {"Idle": preload("res://Assets/Enemies/Professor-Idle.png"), "Walking": preload("res://Assets/Enemies/Professor-Walking.png")}

const HITS := 9
const EASY_HITS := 6
const ASSISTANTS := {6: [GUARD, MELEE], 3: [GUARD, MELEE, HEAVY]}  # by hits left, nothing hurts him while they live
const EASY_ASSISTANTS := {3: [GUARD]}
const EASY_PACE := 0.6  # times the paper speed, and he throws less often
const SAFE_TIME := 1.3  # after a hit
const RING_DELAY := 0.75  # time to step back, he staggers until then
const RING_SIZE := 12
const EASY_RING_SIZE := 7
const WARNING_TIME := 0.3  # he turns red before he throws
const PAPER_START := 60.0  # clear of his own body
const TAUNTS: Array[String] = ["lenin", "door", "lost", "attendance", "share"]  # labels in professor_win.dtl
const TAUNT_DELAY := 0.6  # the end screen waits for it, so it has to start before
const SHOUT_COLOR := Color(1, 0.72, 0.2)

@onready var bar: CanvasLayer = $BossBar
@onready var choice: CanvasLayer = $Choice
@onready var normal_button: Button = $Choice/Normal
@onready var easy_button: Button = $Choice/Easy
@onready var bar_fill: ColorRect = $BossBar/Back/Fill

static var wins := 0  # a new taunt after every death
static var asked := false  # for the difficulty, a restart keeps the last choice

var awake := false
var easy := false
var max_hits := HITS
var hits_left := HITS
var safe_left := 0.0
var assistants: Array = []

func _ready():
	super()
	Globals.player_died.connect(_on_player_died)
	weapon.hide()  # he throws paper
	ai.set_physics_process(false)
	var library: AnimationLibrary = $AnimationPlayer.get_animation_library("").duplicate(true)
	for look in LOOKS:
		var animation := library.get_animation(look)
		animation.track_set_key_value(animation.find_track("Sprite2D:texture", Animation.TYPE_VALUE), 0, LOOKS[look])
	$AnimationPlayer.remove_animation_library("")
	$AnimationPlayer.add_animation_library("", library)
	$AnimationPlayer.play("Idle")

func _physics_process(delta):
	if hits_left == 0:
		return
	super(delta)
	safe_left = maxf(safe_left - delta, 0.0)
	if not awake and ai.check_vision():
		wake.call_deferred()
	sprite.modulate = Color(0.45, 0.65, 1.0) if is_shielded() else Color(1, 1, 1, 0.5) if safe_left > 0.0 else Color.WHITE

func wake() -> void:
	if awake:
		return
	awake = true
	safe_left = SAFE_TIME
	await get_tree().current_scene.tell("professor")
	if Globals.arrive_by_bus or not asked:
		await choose_exam()
	easy = Globals.easy_professor
	max_hits = EASY_HITS if easy else HITS
	hits_left = max_hits
	bar.show()
	Globals.play_song("boss")
	ai.set_physics_process(true)

## Two big buttons before the fight, the player holds still until one is pressed
func choose_exam() -> void:
	asked = true
	var player := Globals.player
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	var mouse := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	choice.show()
	(easy_button if Globals.easy_professor else normal_button).grab_focus()
	Globals.easy_professor = await exam_chosen
	Globals.save_settings()
	choice.hide()
	Input.mouse_mode = mouse
	if is_instance_valid(player):
		player.process_mode = Node.PROCESS_MODE_INHERIT

func is_shielded() -> bool:
	return assistants.any(func(assistant): return is_instance_valid(assistant) and not assistant.is_queued_for_deletion())

func handle_hit(_bullet_position: Vector2, _by_crowbar := false):
	if not awake:
		wake.call_deferred()
		return
	if hits_left == 0 or safe_left > 0.0:
		return
	if is_shielded():
		Globals.play("clang", global_position)
		shout("ASK MY ASSISTANTS!")
		return
	hits_left -= 1
	safe_left = SAFE_TIME
	bar_fill.scale.x = float(hits_left) / max_hits
	if hits_left == 0:
		surrender.call_deferred()
		return
	ai.set_state(ai.State.STUNNED)
	Globals.enemy_killed.emit(global_position)  # every hit counts for the combo
	var helpers := EASY_ASSISTANTS if easy else ASSISTANTS
	if hits_left in helpers:
		call_assistants.call_deferred(helpers[hits_left])
	else:
		create_tween().tween_callback(throw_papers.bind(EASY_RING_SIZE if easy else RING_SIZE, TAU, 0.65)).set_delay(RING_DELAY)

## Called by the Ai while it sees the player
func shoot_at_target(_target: CharacterBody2D, _wait_time: float):
	if not shoottimer.is_stopped() or safe_left > 0.0:
		return
	shoottimer.start((0.8 + 0.06 * hits_left) / (EASY_PACE if easy else 1.0))
	sprite.self_modulate = Color(1, 0.35, 0.3)
	var throw := create_tween()
	throw.tween_interval(WARNING_TIME)
	throw.tween_callback(func():
		sprite.self_modulate = Color.WHITE
		if safe_left == 0.0:
			var papers := 3 if easy or hits_left > 6 else 5 if hits_left > 3 else 7
			throw_papers(papers, papers * 0.2))

## Spread evenly over an angle around the player
func throw_papers(amount: int, angle: float, speed_scale := 1.0) -> void:
	if hits_left == 0 or not is_instance_valid(Globals.player):
		return
	Globals.play("swing", global_position)
	var middle := global_position.angle_to_point(Globals.player.global_position)
	for i in amount:
		var paper := PAPER.instantiate()
		paper.dir = Vector2.from_angle(middle + angle * ((i + 0.5) / amount - 0.5))
		paper.team = get_team()
		paper.speed *= speed_scale * (EASY_PACE if easy else 1.0)
		paper.position = global_position + paper.dir * PAPER_START
		get_tree().current_scene.add_child(paper)
		paper.create_tween().set_loops().tween_property(paper, "rotation", TAU, 0.7).as_relative()

func call_assistants(scenes: Array) -> void:
	shout("SURPRISE QUIZ!")
	assistants.clear()
	var spots := get_tree().get_nodes_in_group("assistant_spots")
	for i in scenes.size():
		var assistant: Node2D = scenes[i].instantiate()
		assistant.position = spots[i].global_position
		get_tree().current_scene.add_child(assistant)
		assistants.append(assistant)
		if is_instance_valid(Globals.player):
			assistant.ai.last_known = Globals.player.global_position
			assistant.ai.set_state(assistant.ai.State.FOLLOW)

func _on_player_died() -> void:
	bar.hide()  # the dialogue goes there
	if awake and hits_left > 0:
		create_tween().tween_callback(Dialogic.start.bind("res://Dialgue/professor_win.dtl", TAUNTS[wins % TAUNTS.size()])).set_delay(TAUNT_DELAY)
		wins += 1

func shout(text: String) -> void:
	get_tree().current_scene.get_node("HUD").show_popup(global_position, text, 36, SHOUT_COLOR)

func surrender() -> void:
	ai.set_physics_process(false)
	collision_layer = 0
	remove_from_group("enemies")
	bar.hide()
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color.WHITE
	$AnimationPlayer.play("Idle")
	get_tree().call_group("papers", "queue_free")
	if is_instance_valid(Globals.player) and Globals.player.current_target == self:
		Globals.player.cursor.fixed_cursor()  # lets go of the lock
	var lecture := LECTURE.instantiate()
	lecture.position = global_position
	get_tree().current_scene.add_child(lecture)
	Globals.enemy_killed.emit(global_position)
	get_tree().current_scene.tell("professor_beaten")
