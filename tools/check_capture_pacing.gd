extends SceneTree



func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var Recorder := load("res://scripts/game_recording.gd")
	DirAccess.make_dir_recursive_absolute(Recorder.FOLDER)
	var recorder: Node = Recorder.new()
	var image := Image.create_empty(Recorder.SIZE.x,Recorder.SIZE.y,false,Image.FORMAT_RGB8)
	image.fill(Color("345876"))
	var jpeg := image.save_jpg_to_buffer(.77)
	recorder.store_frame(jpeg,10000)
	recorder.store_frame(jpeg,10050)
	recorder.store_frame(jpeg,10200)
	if recorder.live_frames.size()!=5 or recorder.recent_frames.size()!=5:
		push_error("Ordinary skipped capture samples should preserve AVI timing")
		recorder.free()
		quit(1)
		return
	recorder.store_frame(jpeg,22000)
	if recorder.live_frames.size()!=1 or recorder.recent_frames.size()!=1 or recorder.live_write<0:
		push_error("Long gaps should start a fresh clip without catch-up writes")
		recorder.free()
		quit(1)
		return
	WorkerThreadPool.wait_for_task_completion(recorder.live_write)
	var suffix := "-%d-10000.avi"%OS.get_process_id()
	var written := false
	for filename in DirAccess.get_files_at(Recorder.FOLDER):
		if not filename.ends_with(suffix): continue
		var path: String = Recorder.FOLDER.path_join(filename)
		var avi := FileAccess.open(path,FileAccess.READ)
		if avi and avi.get_buffer(4).get_string_from_ascii()=="RIFF":
			avi.seek(48)
			written=avi.get_32()==5
		if avi: avi.close()
		DirAccess.remove_absolute(path)
	recorder.free()
	print("AVI recording preserves five sampled frames and splits an 11.8-second stall ",written)
	quit(0 if written else 1)
