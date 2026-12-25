extends VBoxContainer

signal closed

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)
]

@onready var window_mode: OptionButton = $WindowMode/OptionButton
@onready var resolution: OptionButton = $Resolution/OptionButton
@onready var flashing: Button = $Flashing/Button

func _ready() -> void:
	$WindowMode.visible = Globals.touch == null
	$Resolution.visible = Globals.touch == null
	window_mode.add_item("Windowed")
	window_mode.add_item("Fullscreen")
	window_mode.select(1 if Globals.fullscreen else 0)
	for button in [window_mode, resolution]:
		button.get_popup().add_theme_font_override("font", button.get_theme_font("font"))
		button.get_popup().add_theme_font_size_override("font_size", 24)
	update_resolutions()
	show_flashing()
	for bus in Globals.volumes:
		var slider: HSlider = get_node(bus + "/Slider")
		slider.value = Globals.volumes[bus]
		slider.value_changed.connect(_on_volume_changed.bind(bus))

## Fullscreen always uses the monitor's resolution, so the choice only applies to windows
func update_resolutions() -> void:
	resolution.clear()
	resolution.disabled = Globals.fullscreen
	if Globals.fullscreen:
		add_resolution(DisplayServer.screen_get_size())
		return
	var available := DisplayServer.screen_get_usable_rect().size
	for option in RESOLUTIONS:
		if option == Globals.resolution or (option.x <= available.x and option.y <= available.y):
			add_resolution(option)
			if option == Globals.resolution:
				resolution.select(resolution.item_count - 1)

func add_resolution(option: Vector2i) -> void:
	resolution.add_item("%d x %d" % [option.x, option.y])
	resolution.set_item_metadata(resolution.item_count - 1, option)

func _on_window_mode_selected(index: int) -> void:
	Globals.set_display(index == 1, Globals.resolution)
	update_resolutions()

func _on_resolution_selected(index: int) -> void:
	Globals.set_display(false, resolution.get_item_metadata(index))

func show_flashing() -> void:
	flashing.text = "On" if Globals.flashing else "Off"

func _on_flashing_pressed() -> void:
	Globals.flashing = not Globals.flashing
	Globals.save_settings()
	show_flashing()

func _on_volume_changed(volume: float, bus: String) -> void:
	Globals.set_volume(bus, volume)
	if bus == "Effects":
		Globals.play("click")  # hear the new volume

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		closed.emit()

func _on_back_pressed() -> void:
	closed.emit()
