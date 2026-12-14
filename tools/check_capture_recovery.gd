extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var recorder=root.get_node("GameRecording")
	recorder.capture_resume_at=2500
	assert(not recorder.allow_video_readback(2400,80))
	assert(not recorder.allow_video_readback(2490,59))
	assert(not recorder.allow_video_readback(3000,80))
	assert(recorder.allow_video_readback(4000,80))
	var ramp:int=recorder.capture_pressure_until
	assert(ramp==4000+recorder.CAPTURE_RAMP_MS)
	assert(recorder.allow_video_readback(5000,80))
	assert(recorder.capture_pressure_until==ramp)
	print("PASS video capture waits for recovery and resumes at reduced frequency")
	quit()
