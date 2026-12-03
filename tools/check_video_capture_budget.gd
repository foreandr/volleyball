extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var recorder = root.get_node("GameRecording")
	assert(recorder.allow_video_readback(100,60))
	assert(not recorder.allow_video_readback(200,20))
	assert(not recorder.allow_video_readback(1200,50))
	assert(not recorder.allow_video_readback(2699,60))
	assert(recorder.allow_video_readback(2700,60))
	assert(recorder.allow_video_readback(2800,55))
	assert(not recorder.allow_video_readback(2900,49))
	assert(recorder.save_incident_clip({}).is_empty())
	print("PASS video capture yields at low FPS and waits for a sustained recovery")
	quit()
