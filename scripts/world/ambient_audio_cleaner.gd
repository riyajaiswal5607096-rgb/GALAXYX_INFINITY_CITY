extends AudioStreamPlayer
## Stops and releases the ambient AudioStreamWAV cleanly when leaving a scene
## or exiting the application so no AudioStreamPlaybackWAV remains leaked.


func _exit_tree() -> void:
	stop()
	stream = null
