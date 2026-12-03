extends Node

var file: FileAccess
var axes := {}
var sequence := 0

const FPS_WINDOW_US := 250000
var display_fps := 60
var previous_frame_us := 0
var window_us := 0
var frames := 0
var worst_us := 0
var last_band := 0
var last_report_us := 0

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var elapsed := now-previous_frame_us
	previous_frame_us=now
	if elapsed<=0: return
	profile_frame(now,elapsed)
	frames+=1
	window_us+=elapsed
	worst_us=maxi(worst_us,elapsed)
	if window_us<FPS_WINDOW_US: return
	display_fps=roundi(1000000.*frames/window_us)
	var band := 2 if display_fps<50 else (1 if display_fps<=55 else 0)
	if (band!=last_band or (band>0 and now-last_report_us>=1000000)):
		var scene := get_tree().current_scene
		var fields := {"fps":display_fps,"worst_frame_ms":worst_us/1000.,
			"time":Time.get_time_string_from_system(),"focused":get_window().has_focus(),
			"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)}
		var viewport := get_viewport().get_viewport_rid()
		fields["render_gpu_ms"]=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		fields["render_cpu_ms"]=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		fields["physics_ms"]=Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.
		fields["process_ms"]=Performance.get_monitor(Performance.TIME_PROCESS)*1000.
		var recorder := get_node_or_null("/root/GameRecording")
		if recorder:
			fields["capture_jobs"]=recorder.jobs.size()
			fields["capture_suspended"]=recorder.capture_resume_at>0
		if scene and "phase" in scene: fields["phase"]=scene.get("phase")
		record(["fps_recovered","fps_warning","fps_critical"][band],fields)
		last_report_us=now
	last_band=band
	frames=0
	window_us=0
	worst_us=0

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(DisplayServer.get_name()!="headless")
	if is_processing(): RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	previous_frame_us=Time.get_ticks_usec()
	var dir := "user://interaction_logs"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("session_%s_%d.jsonl" % [Time.get_datetime_string_from_system().replace(":","-"),OS.get_process_id()])
	file = FileAccess.open(path,FileAccess.WRITE)
	record("session",{"controllers":Input.get_connected_joypads(),"build":Engine.get_version_info().string})
	get_tree().root.window_input.connect(raw)
	get_tree().node_added.connect(watch)
	get_tree().scene_changed.connect(func(): record("scene",{}))
	Input.joy_connection_changed.connect(func(id,connected): record("controller",{"device":id,"connected":connected}))

func watch(node: Node) -> void:
	if node is Window: node.window_input.connect(raw)
	if node is BaseButton:
		var path := str(node.get_path())
		node.pressed.connect(func(): record("ui_press",{"control":path}))

func raw(e: InputEvent) -> void:
	if e is InputEventJoypadButton:
		record("button",{"device":e.device,"id":e.button_index,"control":e.as_text(),"down":e.pressed})
	elif e is InputEventJoypadMotion:
		var key := "%d/%d" % [e.device,e.axis]
		var level := roundi(e.axis_value*8)
		if axes.get(key,0)!=level:
			axes[key]=level
			record("axis",{"device":e.device,"id":e.axis,"value":e.axis_value})
	elif e is InputEventMouseButton:
		record("mouse",{"button":e.button_index,"down":e.pressed,"position":str(e.position)})
	elif e is InputEventKey and not e.echo:
		var focus := get_viewport().gui_get_focus_owner()
		if not (focus is LineEdit or focus is TextEdit or get_tree().paused):
			record("key",{"code":e.physical_keycode,"down":e.pressed})

func record(kind: String, fields: Dictionary) -> void:
	if not file: return
	sequence += 1
	var scene := get_tree().current_scene
	var row := {"seq":sequence,"ms":Time.get_ticks_msec(),"kind":kind,"scene":scene.scene_file_path if scene else ""}
	row.merge(fields)
	file.store_line(JSON.stringify(row))
	if kind in ["session","scene","fps_critical","fps_warning","fps_recovered"]: file.flush()

# Exclusive main-thread times. Subtract nested instrumented calls from the parent.
var starts: Array[int]=[]
var children_us: Array[int]=[]
var frame_work:={}
var worst_frame_work:={}
var bucket_worst_us:=0
var frame_times:=PackedFloat64Array()
var work_us := {}
var buckets: Array[Dictionary]=[]
var bucket_start := 0
var bucket_frames := 0
var gpu_sum := 0.
var render_sum := 0.
var last_write := 0

func begin_work() -> void:
	starts.append(Time.get_ticks_usec())
	children_us.append(0)

func end_work(label: String) -> void:
	var used := Time.get_ticks_usec()-int(starts.pop_back())
	var exclusive:=used-int(children_us.pop_back())
	work_us[label]=int(work_us.get(label,0))+exclusive
	frame_work[label]=int(frame_work.get(label,0))+exclusive
	if not starts.is_empty(): children_us[-1]+=used

func profile_frame(now: int,elapsed:int) -> void:
	frame_times.append(elapsed*.001)
	if elapsed>bucket_worst_us:
		bucket_worst_us=elapsed
		worst_frame_work=frame_work
	frame_work={}
	if bucket_start==0: bucket_start=now
	bucket_frames+=1
	var rid:=get_viewport().get_viewport_rid()
	gpu_sum+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
	render_sum+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
	if now-bucket_start<1000000: return
	var scene:=get_tree().current_scene
	frame_times.sort()
	var record_ := {"unix_ms":roundi(Time.get_unix_time_from_system()*1000.),"pid":OS.get_process_id(),
		"worst_frame_exclusive_us":worst_frame_work,"p95_frame_ms":frame_times[ceili(frame_times.size()*.95)-1],"p99_frame_ms":frame_times[ceili(frame_times.size()*.99)-1],"max_frame_ms":frame_times[-1],
		"over_60fps_budget":frame_times.size()-frame_times.bsearch(1000./60.,false),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"focused":get_window().has_focus(),"t":now,"scene":scene.scene_file_path if scene else "", "frames":bucket_frames,
		"elapsed_ms":(now-bucket_start)*.001,"exclusive_script_us":work_us,"gpu_ms_sum":gpu_sum,"render_cpu_ms_sum":render_sum,
		"engine_static_bytes":OS.get_static_memory_usage(),"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		"buffer_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)}
	frame_times.clear()
	bucket_worst_us=0
	worst_frame_work={}
	buckets.append(record_)
	while not buckets.is_empty() and now-int(buckets[0].t)>300000000: buckets.pop_front()
	bucket_start=now
	bucket_frames=0
	work_us={}
	gpu_sum=0.
	render_sum=0.
	if now-last_write<5000000: return
	last_write=now
	var totals:={}
	var frame_count:=0
	var gpu:=0.
	var render_cpu:=0.
	var duration:=0.
	for sample in buckets:
		frame_count+=int(sample.frames)
		duration+=float(sample.elapsed_ms)
		gpu+=float(sample.gpu_ms_sum)
		render_cpu+=float(sample.render_cpu_ms_sum)
		for label in sample.exclusive_script_us:
			totals[label]=float(totals.get(label,0.))+float(sample.exclusive_script_us[label])*.001
	for label in totals: totals[label]=snappedf(float(totals[label])/frame_count,.001)
	var report:=FileAccess.open("user://interaction_logs/performance_last_5_minutes.json",FileAccess.WRITE)
	if report:
		report.store_string(JSON.stringify({"updated":Time.get_datetime_string_from_system(),"seconds":duration/1000.,
			"fps":frame_count*1000./duration,"exclusive_script_ms_per_frame":totals,"gpu_ms_per_frame":gpu/frame_count,
			"render_cpu_ms_per_frame":render_cpu/frame_count,"latest":record_,"samples":buckets}))
