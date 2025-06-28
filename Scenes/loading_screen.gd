extends CanvasLayer

@export_file("*.tscn") var next_scene_to_load : String

func _ready() -> void:
	ResourceLoader.load_threaded_request(next_scene_to_load)
	
func _physics_process(delta: float) -> void:
	if ResourceLoader.load_threaded_get_status(next_scene_to_load) == ResourceLoader.THREAD_LOAD_LOADED:
		set_process(false)
		var new_scene : PackedScene = ResourceLoader.load_threaded_get(next_scene_to_load)
		get_tree().change_scene_to_packed(new_scene)
