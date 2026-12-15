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
		fields["render_gpu_ms"]=gpu_sample
		fields["render_cpu_ms"]=render_sample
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
	if is_processing():
		process_priority=-1000000
		process_tail.process_priority=1000000
		add_child(process_tail)
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
		RenderingServer.frame_pre_draw.connect(mark_draw_start)
		RenderingServer.frame_post_draw.connect(mark_draw_end)
	if not is_processing(): process_tail.free()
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
	if node is Window and not node.window_input.is_connected(raw): node.window_input.connect(raw)
	if node is BaseButton and not node.has_meta("interaction_trace_connected"):
		node.set_meta("interaction_trace_connected",true)
		var initial_path:=str(node.get_path())
		node.pressed.connect(func(): record("ui_press",{"control":str(node.get_path()) if node.is_inside_tree() else initial_path}))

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
# Counts distinguish extra catch-up work from a slower cost per operation.
var live_ticks := 0
var match_ticks := 0
var cpu_moves := 0
var deferred_support_poses := 0

# A fixed amount of CPU work once per reporting interval. Wall time includes
# preemption, so compare several intervals when interpreting a slowdown.
func cpu_reference_us() -> int:
	var started:=Time.get_ticks_usec()
	var v:=Vector3(.3,.5,.7)
	for i in 256:
		v=v.cross(Vector3(.7,.4,.2))+Vector3(.6,.5,.1)
	return Time.get_ticks_usec()-started if v.is_finite() else -1

var work_us := {}
# Opt-in match totals survive the rolling log reset.
var benchmark_active := false
var benchmark_work := {}
var buckets: Array[Dictionary]=[]
var bucket_start := 0
var bucket_frames := 0
var gpu_sample := 0.
var render_sample := 0.
var next_render_sample := 0
var gpu_sum := 0.
var render_sum := 0.
var last_write := 0

var writer:=-1
var process_mark:=0
var draw_start:=0
var draw_end:=0
var before_draw_us:=0
var drawing_us:=0
var after_draw_us:=0
var phase_samples:=0

# Bracket normal node processing separately from engine work before drawing.
class ProcessTail extends Node:
	var marked_us:=0
	func _process(_delta:float) -> void:
		marked_us=Time.get_ticks_usec()

var process_tail:=ProcessTail.new()
var node_pass_us:=0
var tail_to_draw_us:=0
var tail_samples:=0
var worst_details:={}

func mark_draw_start() -> void:
	draw_start=Time.get_ticks_usec()

func mark_draw_end() -> void:
	draw_end=Time.get_ticks_usec()

func begin_work() -> void:
	starts.append(Time.get_ticks_usec())
	children_us.append(0)

func end_work(label: String) -> void:
	var used := Time.get_ticks_usec()-int(starts.pop_back())
	var exclusive:=used-int(children_us.pop_back())
	if benchmark_active: benchmark_work[label]=int(benchmark_work.get(label,0))+exclusive
	frame_work[label]=int(frame_work.get(label,0))+exclusive
	if not starts.is_empty(): children_us[-1]+=used

func profile_frame(now: int,elapsed:int) -> void:
	# Aggregate once per category per frame, outside the timed player loops.
	for label in frame_work:
		work_us[label]=int(work_us.get(label,0))+int(frame_work[label])
	if process_mark>0 and process_mark<=draw_start and draw_start<=draw_end and draw_end<=now:
		if process_mark<=process_tail.marked_us and process_tail.marked_us<=draw_start:
			node_pass_us+=process_tail.marked_us-process_mark
			tail_to_draw_us+=draw_start-process_tail.marked_us
			tail_samples+=1
		before_draw_us+=draw_start-process_mark
		drawing_us+=draw_end-draw_start
		after_draw_us+=now-draw_end
		phase_samples+=1
	frame_times.append(elapsed*.001)
	if elapsed>bucket_worst_us:
		bucket_worst_us=elapsed
		worst_frame_work=frame_work
		var named_us:=0
		for duration in frame_work.values(): named_us+=int(duration)
		worst_details={"end_ticks_us":now,"wall_us":elapsed,"named_us":named_us,"unattributed_us":elapsed-named_us}
		if process_mark>0 and process_mark<=process_tail.marked_us and process_tail.marked_us<=draw_start and draw_start<=draw_end and draw_end<=now:
			worst_details.merge({"node_process_pass_us":process_tail.marked_us-process_mark,"after_nodes_before_draw_us":draw_start-process_tail.marked_us,"drawing_us":draw_end-draw_start,"after_draw_us":now-draw_end})
	process_mark=now
	frame_work={}
	if bucket_start==0: bucket_start=now-elapsed
	bucket_frames+=1
	# Reading render timings can fence the rendering thread. Sample at 4 Hz
	# and hold each reading for the frame-weighted diagnostic estimate.
	if now>=next_render_sample:
		next_render_sample=now+250000
		var rid:=get_viewport().get_viewport_rid()
		gpu_sample=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		render_sample=RenderingServer.viewport_get_measured_render_time_cpu(rid)
	gpu_sum+=gpu_sample
	render_sum+=render_sample
	if now-bucket_start<1000000: return
	var scene:=get_tree().current_scene
	frame_times.sort()
	var record_ := {"unix_ms":roundi(Time.get_unix_time_from_system()*1000.),"pid":OS.get_process_id(),
		"cpu_reference_us":cpu_reference_us(),"match_ticks":match_ticks,"live_ticks":live_ticks,"cpu_moves":cpu_moves,"deferred_support_poses":deferred_support_poses,
		"worst_frame":worst_details,"node_process_pass_us":node_pass_us,"after_nodes_before_draw_us":tail_to_draw_us,"node_pass_samples":tail_samples,
		"frame_phase_samples":phase_samples,"process_to_pre_draw_us":before_draw_us,"pre_to_post_draw_us":drawing_us,"post_draw_to_process_us":after_draw_us,
		"worst_frame_exclusive_us":worst_frame_work,"p95_frame_ms":frame_times[ceili(frame_times.size()*.95)-1],"p99_frame_ms":frame_times[ceili(frame_times.size()*.99)-1],"max_frame_ms":frame_times[-1],
		"over_80fps_budget":frame_times.size()-frame_times.bsearch(12.5,false),"over_60fps_budget":frame_times.size()-frame_times.bsearch(1000./60.,false),"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"focused":get_window().has_focus(),"t":now,"scene":scene.scene_file_path if scene else "", "frames":bucket_frames,
		"elapsed_ms":(now-bucket_start)*.001,"exclusive_script_us":work_us,"render_sample_interval_ms":250,"gpu_ms_sum":gpu_sum,"render_cpu_ms_sum":render_sum,
		"engine_static_bytes":OS.get_static_memory_usage(),"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		"buffer_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)}
	frame_times.clear()
	node_pass_us=0
	tail_to_draw_us=0
	tail_samples=0
	before_draw_us=0
	drawing_us=0
	after_draw_us=0
	phase_samples=0
	bucket_worst_us=0
	worst_frame_work={}
	buckets.append(record_)
	while not buckets.is_empty() and now-int(buckets[0].t)>300000000: buckets.pop_front()
	bucket_start=now
	bucket_frames=0
	live_ticks=0
	match_ticks=0
	cpu_moves=0
	deferred_support_poses=0
	work_us={}
	gpu_sum=0.
	render_sum=0.
	if now-last_write<5000000: return
	if writer>=0:
		if not WorkerThreadPool.is_task_completed(writer): return
		WorkerThreadPool.wait_for_task_completion(writer)
	last_write=now
	writer=WorkerThreadPool.add_task(write_report.bind(buckets.duplicate(),record_),false,"Write rolling frame profile")

# Report slow windows separately so time spent in menus cannot dilute rally costs.
static func slow_rally_report(samples:Array) -> Dictionary:
	var frames:=0
	var ticks:=0
	var moves:=0
	var elapsed_ms:=0.
	var gpu_ms:=0.
	var reference:=PackedInt32Array()
	var work:={}
	for sample in samples:
		if sample.live_ticks<=0 or sample.elapsed_ms<=25.*sample.frames: continue
		frames+=int(sample.frames)
		ticks+=int(sample.live_ticks)
		moves+=int(sample.cpu_moves)
		elapsed_ms+=float(sample.elapsed_ms)
		gpu_ms+=float(sample.gpu_ms_sum)
		reference.append(sample.cpu_reference_us)
		for label in sample.exclusive_script_us:
			work[label]=int(work.get(label,0))+int(sample.exclusive_script_us[label])
	if frames==0: return {"frames":0}
	var per_move:={}
	for label:String in work:
		if moves>0 and label.begins_with("cpu_move_"):
			per_move[label]=snappedf(float(work[label])/moves,.1)
		work[label]=snappedf(float(work[label])/frames*.001,.001)
	reference.sort()
	return {"frames":frames,"windows":reference.size(),"fps":1000.*frames/elapsed_ms,
		"gpu_ms_per_frame":gpu_ms/frames,"live_ticks_per_frame":float(ticks)/frames,
		"median_cpu_reference_us":reference[reference.size()/2],"cpu_moves":moves,
		"exclusive_script_ms_per_frame":work,"movement_stage_us_per_cpu_move":per_move}

static func write_report(samples:Array,record_:Dictionary) -> void:
	var totals:={}
	var frame_count:=0
	var gpu:=0.
	var render_cpu:=0.
	var duration:=0.
	for sample in samples:
		frame_count+=int(sample.frames)
		duration+=float(sample.elapsed_ms)
		gpu+=float(sample.gpu_ms_sum)
		render_cpu+=float(sample.render_cpu_ms_sum)
		for label in sample.exclusive_script_us:
			totals[label]=float(totals.get(label,0.))+float(sample.exclusive_script_us[label])*.001
	for label in totals: totals[label]=snappedf(float(totals[label])/frame_count,.001)
	var path:="user://interaction_logs/performance_last_5_minutes.json"
	var tmp:=path+".%d.tmp"%OS.get_process_id()
	var report:=FileAccess.open(tmp,FileAccess.WRITE)
	if report:
		report.store_string(JSON.stringify({"updated":Time.get_datetime_string_from_system(),"seconds":duration/1000.,
			"slow_rally_windows_over_25ms":slow_rally_report(samples),
			"fps":frame_count*1000./duration,"exclusive_script_ms_per_frame":totals,"gpu_ms_per_frame":gpu/frame_count,
			"render_cpu_ms_per_frame":render_cpu/frame_count,"latest":record_,"samples":samples}))
		report.close()
		DirAccess.rename_absolute(tmp,path)

func _exit_tree() -> void:
	if writer >= 0:
		WorkerThreadPool.wait_for_task_completion(writer)
