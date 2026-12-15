extends Node

# Self-contained Motion JPEG capture of the game viewport, including its HUD.
const FOLDER := "user://recordings"
const FPS := 20
const CAPTURE_INTERVAL_MS := 1000/FPS
const MENU_CAPTURE_INTERVAL_MS := 150
const PRESSURE_CAPTURE_INTERVAL_MS := 100
const CAPTURE_RECOVERY_MS := 1500
const CAPTURE_RAMP_MS := 8000
const CAPTURE_GAP_MS := 750
const SCENE_CAPTURE_DELAY_MS := 750
const SIZE := Vector2i(960,540)
const SEGMENT := 30.0
const RETENTION := 1800
const NET_ALERT_FOLDER := "user://recordings/net-attack-alerts"
const NET_ALERT_FRAMES := FPS*10
var recent_frames: Array[PackedByteArray]=[]
var next_recent_frame := 0
var alert_jobs: Array[int]=[]
var clip: FileAccess
var index := PackedInt32Array()
var movi := 0
var frame_count_at := 0
var stream_length_at := 0
var next_frame := 0
var last_jpeg := PackedByteArray()
var live_frames: Array[PackedByteArray]=[]
var live_segment_started := -1
var last_capture_at := -1
var live_write := -1
var cleanup_at := 0
var plate_panel:PanelContainer
var fps_label: Label
var mute_button: Button
var net_alert_label: Label
var net_alert_fade: Tween
var clock_label: Button
var replay_report_button: Button
var replay_report_status_until := 0
var montage_save_button: Button
var montage_save_status_until := 0
var capture_available := true
var recordings_folder := FOLDER
var next_clock_update := 0

static var clock_second:=-1
static var clock_prefix:=""

static func local_clock() -> String:
	var tenths:=int(Time.get_unix_time_from_system()*10.)
	var second:=floori(tenths*.1)
	if second!=clock_second:
		clock_second=second
		clock_prefix=Time.get_time_string_from_system()
	return "%s.%d"%[clock_prefix,tenths%10]

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		set_process(false)
		return
	process_mode=Node.PROCESS_MODE_ALWAYS
	var overlay := CanvasLayer.new()
	overlay.layer=100
	add_child(overlay)
	clock_label=Button.new()
	clock_label.flat=true
	clock_label.focus_mode=Control.FOCUS_NONE
	plate_panel=PanelContainer.new()
	overlay.add_child(plate_panel)
	net_alert_label=Label.new()
	overlay.add_child(net_alert_label)
	net_alert_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	net_alert_label.offset_top=105.
	net_alert_label.grow_horizontal=Control.GROW_DIRECTION_BOTH
	net_alert_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	net_alert_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	net_alert_label.add_theme_font_size_override("font_size",24)
	net_alert_label.add_theme_constant_override("outline_size",5)
	net_alert_label.modulate=Color("ffd782")
	net_alert_label.hide()
	var row := HBoxContainer.new()
	plate_panel.add_child(row)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(clock_label)
	fps_label=Label.new()
	row.add_child(fps_label)
	fps_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fps_label.add_theme_font_size_override("font_size",19)
	mute_button=Button.new()
	mute_button.name="MasterMute"
	mute_button.flat=true
	mute_button.focus_mode=Control.FOCUS_NONE
	mute_button.toggle_mode=true
	mute_button.custom_minimum_size=Vector2(26,25)
	mute_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	mute_button.toggled.connect(StorySession.set_game_muted)
	StorySession.game_mute_changed.connect(update_mute_button)
	row.add_child(mute_button)
	update_mute_button(AudioServer.is_bus_mute(0))
	replay_report_button=Button.new()
	replay_report_button.text="Report replay"
	replay_report_button.tooltip_text="Send the latest replay to this chat"
	replay_report_button.focus_mode=Control.FOCUS_NONE
	replay_report_button.pressed.connect(report_latest_replay)
	row.add_child(replay_report_button)
	replay_report_button.hide()
	montage_save_button=Button.new()
	montage_save_button.text="Save for montage"
	montage_save_button.tooltip_text="Save the live rally or the replay you are viewing"
	montage_save_button.focus_mode=Control.FOCUS_NONE
	montage_save_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	montage_save_button.pressed.connect(save_montage_replay)
	row.add_child(montage_save_button)
	montage_save_button.hide()
	plate_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	plate_panel.position=Vector2(12,10)
	clock_label.mouse_filter=Control.MOUSE_FILTER_STOP
	clock_label.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	clock_label.tooltip_text="Copy timestamp"
	clock_label.pressed.connect(func(): DisplayServer.clipboard_set(clock_label.text))
	clock_label.add_theme_font_size_override("font_size",19)
	var plate := StyleBoxFlat.new()
	plate.bg_color=Color("10191fdb")
	plate.set_corner_radius_all(4)
	plate.content_margin_left=8
	plate.content_margin_right=8
	plate.content_margin_top=2
	plate.content_margin_bottom=2
	plate_panel.add_theme_stylebox_override("panel",plate)
	apply_display_options()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	prune()
	get_tree().scene_changed.connect(func():
		next_request=Time.get_ticks_msec()+SCENE_CAPTURE_DELAY_MS)

func apply_display_options() -> void:
	if not is_instance_valid(plate_panel): return
	clock_label.visible=StorySession.game_options.get_value("video","show_time",true)
	fps_label.visible=StorySession.game_options.get_value("video","show_fps",true)
	mute_button.visible=fps_label.visible or clock_label.visible
	update_plate_visibility()
	plate_panel.reset_size.call_deferred()

func update_mute_button(muted: bool) -> void:
	MenuPresentation.ActionIcons.apply(mute_button,"mic_muted" if muted else "mic")
	mute_button.set_pressed_no_signal(muted)
	mute_button.tooltip_text="Unmute game audio" if muted else "Mute game audio"
	mute_button.accessibility_name=mute_button.tooltip_text

func update_plate_visibility() -> void:
	plate_panel.visible=clock_label.visible or fps_label.visible or replay_report_button.visible or montage_save_button.visible

func report_latest_replay() -> void:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene) or not scene.has_method("queue_replay_report"): return
	var queued: bool = scene.queue_replay_report(local_clock())
	replay_report_button.text="Queued" if queued else "No replay yet"
	replay_report_status_until=Time.get_ticks_msec()+1800

func save_montage_replay() -> void:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene) or not scene.has_method("save_replay_for_montage"): return
	var path: String = scene.save_replay_for_montage()
	montage_save_button.text="Saved for montage" if not path.is_empty() else "Replay unavailable"
	montage_save_status_until=Time.get_ticks_msec()+1800

func prune() -> void:
	var now := int(Time.get_unix_time_from_system())
	for filename in DirAccess.get_files_at(recordings_folder):
		var path:=recordings_folder.path_join(filename)
		if filename.begins_with("tryout-capture-") and filename.ends_with(".avi") and FileAccess.get_modified_time(path)<now-RETENTION:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func tag(value: String) -> void:
	clip.store_buffer(value.to_ascii_buffer())

func words(values: Array) -> void:
	for value in values: clip.store_32(value)

func patch(offset: int,value: int) -> void:
	var end := clip.get_position()
	clip.seek(offset)
	clip.store_32(value)
	clip.seek(end)

func begin_clip(path: String) -> void:
	clip=FileAccess.open(path,FileAccess.WRITE)
	if not clip:
		push_error("Game recording folder is unwritable")
		capture_available=false
		return
	tag("RIFF")
	clip.store_32(0)
	tag("AVI ")
	tag("LIST")
	clip.store_32(192)
	tag("hdrl")
	tag("avih")
	words([56,1000000/FPS,0,0,16])
	frame_count_at=clip.get_position()
	words([0,0,1,0,SIZE.x,SIZE.y,0,0,0,0])
	tag("LIST")
	clip.store_32(116)
	tag("strl")
	tag("strh")
	clip.store_32(56)
	tag("vids")
	tag("MJPG")
	words([0,0,0,1,FPS,0])
	stream_length_at=clip.get_position()
	words([0,0,0xffffffff,0])
	for edge in [0,0,SIZE.x,SIZE.y]: clip.store_16(edge)
	tag("strf")
	words([40,40,SIZE.x,SIZE.y])
	clip.store_16(1)
	clip.store_16(24)
	tag("MJPG")
	words([SIZE.x*SIZE.y*3,0,0,0,0])
	tag("LIST")
	movi=clip.get_position()
	clip.store_32(0)
	tag("movi")

func append_frame(jpeg: PackedByteArray) -> void:
	index.append(clip.get_position()-movi-4)
	index.append(jpeg.size())
	tag("00dc")
	clip.store_32(jpeg.size())
	clip.store_buffer(jpeg)
	if jpeg.size()%2: clip.store_8(0)

func finish() -> void:
	if not clip: return
	patch(movi,clip.get_position()-movi-4)
	tag("idx1")
	clip.store_32(index.size()*8)
	for i in range(0,index.size(),2):
		tag("00dc")
		words([16,index[i],index[i+1]])
	patch(frame_count_at,index.size()/2)
	patch(stream_length_at,index.size()/2)
	patch(4,clip.get_position()-8)
	clip.close()
	clip=null
	index.clear()

# Keep readbacks and JPEG conversions ordered without blocking court simulation.
# Four slots cover the rendering device's buffered frames at the 20 Hz capture rate.
class Capture:
	var timestamp: int
	var worker := -1
	var jpeg := PackedByteArray()
	var unsupported := false

	func read_gpu(texture: RID) -> void:
		var rd := RenderingServer.get_rendering_device()
		var handle := RenderingServer.texture_get_rd_texture(texture)
		if not handle.is_valid():
			fallback.call_deferred()
			return
		var fmt := rd.texture_get_format(handle)
		if fmt.format not in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]:
			fallback.call_deferred()
			return
		if rd.texture_get_data_async(handle,0,receive.bind(fmt.width,fmt.height))!=OK:
			fallback.call_deferred()

	func fallback() -> void:
		unsupported=true

	func receive(data:PackedByteArray,width:int,height:int) -> void:
		if data.size()!=width*height*4:
			fallback.call_deferred()
			return
		start.call_deferred(Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,data))

	func start(image:Image) -> void:
		worker=WorkerThreadPool.add_task(encode.bind(image))

	func encode(image:Image) -> void:
		image.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_BILINEAR)
		jpeg=image.save_jpg_to_buffer(.77)

var jobs:Array[Capture]=[]
var fallback_read := false
var next_request := 0
var capture_pressure_until := 0
var capture_resume_at := 0

func allow_video_readback(now: int, fps: int, minimum:=55) -> bool:
	if fps<minimum: return false
	if fps<60 and capture_resume_at>0:
		capture_resume_at=now+CAPTURE_RECOVERY_MS
	if capture_resume_at>now: return false
	if capture_resume_at>0: capture_pressure_until=now+CAPTURE_RAMP_MS
	capture_resume_at=0
	return true

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if now>=next_clock_update:
		next_clock_update=now+100
		if clock_label.visible: clock_label.text=local_clock()
		var scene := get_tree().current_scene
		var show_tools: bool=is_instance_valid(scene) and (not scene.has_method("show_match_debug_controls") or scene.show_match_debug_controls())
		var report:=show_tools and scene.has_method("queue_replay_report")
		var montage:=show_tools and scene.has_method("save_replay_for_montage")
		if report!=replay_report_button.visible or montage!=montage_save_button.visible:
			replay_report_button.visible=report
			montage_save_button.visible=montage
			update_plate_visibility()
			plate_panel.reset_size.call_deferred()
		if replay_report_status_until>0 and now>=replay_report_status_until:
			replay_report_button.text="Report replay"
			replay_report_status_until=0
		if montage_save_status_until>0 and now>=montage_save_status_until:
			montage_save_button.text="Save for montage"
			montage_save_status_until=0
		var fps := InteractionTrace.display_fps
		fps_label.text="%d FPS"%fps
		fps_label.modulate=Color("72dc8b") if fps>55 else (Color("ffda61") if fps>=50 else Color("ff6565"))
	if live_write>=0 and WorkerThreadPool.is_task_completed(live_write):
		WorkerThreadPool.wait_for_task_completion(live_write)
		live_write=-1
	if not capture_available: return
	for i in range(alert_jobs.size()-1,-1,-1):
		if WorkerThreadPool.is_task_completed(alert_jobs[i]):
			WorkerThreadPool.wait_for_task_completion(alert_jobs[i])
			alert_jobs.remove_at(i)
	while not jobs.is_empty():
		var job := jobs[0]
		if job.unsupported:
			fallback_read=true
			jobs.pop_front()
			continue
		if job.worker<0 or not WorkerThreadPool.is_task_completed(job.worker): break
		WorkerThreadPool.wait_for_task_completion(job.worker)
		jobs.pop_front()
		if not job.jpeg.is_empty(): store_frame(job.jpeg,job.timestamp)
	if now>=cleanup_at:
		prune()
		cleanup_at=now+30000
	# Keep video readbacks off the court's frame budget until rendering recovers.
	# Editable match replays are recorded independently.
	var fps := InteractionTrace.display_fps
	# Give live play first claim on the frame budget. The editable replay
	# and input history are separate from this background MJPEG encoder.
	var active_scene:=get_tree().current_scene
	var live_budget := 80 if active_scene and active_scene.has_method("prioritize_live_match") and active_scene.prioritize_live_match() else 55
	if fps<live_budget or not get_window().has_focus():
		capture_resume_at=now+CAPTURE_RECOVERY_MS
	if not allow_video_readback(now,fps,live_budget):
		if live_write<0 and now-last_capture_at>CAPTURE_GAP_MS: queue_live_segment()
		return
	# Never queue several full-window GPU copies while an encoder is behind.
	if now<next_request or not jobs.is_empty(): return
	if live_write>=0 and (live_frames.size()>=SEGMENT*FPS or now-last_capture_at>CAPTURE_GAP_MS): return
	var frame:=Capture.new()
	frame.timestamp=now
	var texture:=get_viewport().get_texture()
	if fallback_read or not RenderingServer.get_rendering_device():
		var image:=texture.get_image()
		if not image or image.is_empty(): return
		frame.start(image)
	else:
		RenderingServer.call_on_render_thread(frame.read_gpu.bind(texture.get_rid()))
	jobs.append(frame)
	var interval:=CAPTURE_INTERVAL_MS
	var scene:=get_tree().current_scene
	if scene and scene.scene_file_path=="res://scenes/main.tscn": interval=MENU_CAPTURE_INTERVAL_MS
	if now<capture_pressure_until: interval=maxi(interval,PRESSURE_CAPTURE_INTERVAL_MS)
	next_request=now+interval

func store_frame(jpeg: PackedByteArray,now:int) -> void:
	var gap := last_capture_at>=0 and now-last_capture_at>CAPTURE_GAP_MS
	if not live_frames.is_empty() and (gap or now-live_segment_started>=SEGMENT*1000):
		if live_write>=0: return
		queue_live_segment()
	if gap:
		recent_frames.clear()
		next_recent_frame=0
	if live_frames.is_empty():
		live_segment_started=now
		next_frame=now
		last_jpeg=PackedByteArray()
	# Bridge ordinary skipped samples. A long stall starts a fresh clip.
	while next_frame+CAPTURE_INTERVAL_MS<=now and not last_jpeg.is_empty():
		append_live_frame(last_jpeg)
		next_frame+=CAPTURE_INTERVAL_MS
	append_live_frame(jpeg)
	last_jpeg=jpeg
	last_capture_at=now
	next_frame+=CAPTURE_INTERVAL_MS

func queue_live_segment() -> void:
	if live_frames.is_empty(): return
	var stamp := Time.get_datetime_string_from_system().replace(":","-")
	var path := recordings_folder.path_join("tryout-capture-%s-%d-%d.avi"%[stamp,OS.get_process_id(),live_segment_started])
	live_write=WorkerThreadPool.add_task(write_avi.bind(get_script(),path,live_frames))
	live_frames=[]

func append_live_frame(jpeg:PackedByteArray) -> void:
	live_frames.append(jpeg)
	if recent_frames.size()<NET_ALERT_FRAMES: recent_frames.append(jpeg)
	else: recent_frames[next_recent_frame]=jpeg
	next_recent_frame=(next_recent_frame+1)%NET_ALERT_FRAMES

func show_incident_alert(jersey:Variant,reason:String) -> void:
	if not is_instance_valid(net_alert_label): return
	if net_alert_fade: net_alert_fade.kill()
	net_alert_label.text="Replay alert · #%s · %s"%[jersey,reason]
	net_alert_label.modulate.a=0.
	net_alert_label.show()
	net_alert_fade=create_tween()
	net_alert_fade.tween_property(net_alert_label,"modulate:a",1.,.20)
	net_alert_fade.tween_interval(2.75)
	net_alert_fade.tween_property(net_alert_label,"modulate:a",0.,.65)
	net_alert_fade.tween_callback(net_alert_label.hide)

func capture_personal_highlight(id:String,scene:Node,action:String) -> void:
	if id.is_empty() or not capture_available: return
	if not scene or not scene.has_method("sample_montage_camera"): return
	var rally:int=scene.montage_rally
	var frames:Array[Image]=scene.montage_frames.duplicate()
	var last:Image=frames.back() if not frames.is_empty() else null
	await get_tree().create_timer(.65).timeout
	if is_instance_valid(scene) and get_tree().current_scene==scene and scene.montage_rally==rally:
		var tail:Array[Image]=scene.montage_frames
		var at:=tail.find(last) if last else -1
		if at>=0 or not last: frames.append_array(tail.slice(at+1))
	if frames.size()<5: return
	var tool:=MenuPresentation.highlights.converter()
	if tool.is_empty(): return
	var folder:=MenuPresentation.highlights.athlete_folder(id)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return
	var path:=folder.path_join("cinematic-%d-%d-%s"%[int(Time.get_unix_time_from_system()*1000000),OS.get_process_id(),action])
	alert_jobs.append(WorkerThreadPool.add_task(encode_courtside.bind(get_script(),ProjectSettings.globalize_path(path),frames,tool)))

static func encode_courtside(writer:Script,path:String,frames:Array[Image],tool:String) -> void:
	var encoded:Array[PackedByteArray]=[]
	for frame in frames:
		var scaled:=Image.create_from_data(frame.get_width(),frame.get_height(),false,frame.get_format(),frame.get_data())
		scaled.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_BILINEAR)
		var jpeg:=scaled.save_jpg_to_buffer(.82)
		encoded.append(jpeg)
		encoded.append(jpeg)
	encode_personal(writer,path,encoded,tool)

static func encode_personal(writer:Script,path:String,frames:Array[PackedByteArray],tool:String) -> void:
	if not write_avi(writer,path+".avi",frames): return
	var temp:=path+".part"
	var status:=OS.execute(tool,["-v","error","-y","-i",path+".avi","-an","-threads","1","-c:v","libtheora","-q:v","7","-f","ogg",temp])
	if status==0: DirAccess.rename_absolute(temp,path+".ogv")
	if FileAccess.file_exists(temp): DirAccess.remove_absolute(temp)
	DirAccess.remove_absolute(path+".avi")

func save_incident_clip(details:Dictionary) -> String:
	if recent_frames.size()<2 or Time.get_ticks_msec()-last_capture_at>CAPTURE_GAP_MS: return ""
	if DirAccess.make_dir_recursive_absolute(NET_ALERT_FOLDER)!=OK: return ""
	var id:="%d-%d"%[int(Time.get_unix_time_from_system()*1000000),OS.get_process_id()]
	var path:=NET_ALERT_FOLDER.path_join(id+".avi")
	var frames:Array[PackedByteArray]=[]
	for offset in recent_frames.size():
		var source:=(next_recent_frame+offset)%NET_ALERT_FRAMES if recent_frames.size()==NET_ALERT_FRAMES else offset
		frames.append(recent_frames[source])
	alert_jobs.append(WorkerThreadPool.add_task(write_attack_alert.bind(get_script(),path,frames,details.duplicate(true))))
	return path

static func write_avi(writer_script: Script,path: String,frames: Array[PackedByteArray]) -> bool:
	var writer=writer_script.new()
	writer.begin_clip(path+".tmp")
	var opened: bool = writer.clip!=null
	if opened:
		for jpeg in frames: writer.append_frame(jpeg)
		writer.finish()
	writer.free()
	return opened and DirAccess.rename_absolute(path+".tmp",path)==OK

static func write_attack_alert(writer_script:Script,path:String,frames:Array[PackedByteArray],details:Dictionary) -> void:
	if write_avi(writer_script,path,frames):
		details["clip"]=ProjectSettings.globalize_path(path)
		var entry:=FileAccess.open(path.get_basename()+".json",FileAccess.WRITE)
		if entry: entry.store_string(JSON.stringify(details,"\t"))

func _exit_tree() -> void:
	for alert in alert_jobs:
		WorkerThreadPool.wait_for_task_completion(alert)
	if live_write>=0:
		WorkerThreadPool.wait_for_task_completion(live_write)
		live_write=-1
	for job in jobs:
		if job.worker>=0:
			WorkerThreadPool.wait_for_task_completion(job.worker)
			if not job.jpeg.is_empty(): store_frame(job.jpeg,job.timestamp)
		if live_write>=0:
			WorkerThreadPool.wait_for_task_completion(live_write)
			live_write=-1
	queue_live_segment()
	if live_write>=0: WorkerThreadPool.wait_for_task_completion(live_write)
