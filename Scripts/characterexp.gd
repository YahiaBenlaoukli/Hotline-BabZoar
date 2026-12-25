extends GPUParticles2D

@onready var timecreated = Time.get_ticks_msec()

func _physics_process(delta: float) -> void:
	if Time.get_ticks_msec() - timecreated > 10000:
		queue_free()
