extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	change_scene_to_file("res://scenes/coach_toss_from_one.tscn")
	await scene_changed
	var g=current_scene
	assert(not g.automatic_setter() and g.rotation_drill.roster.size()==1)
	assert(g.setter.position.is_equal_approx(g.GroundControls.BACK_RIGHT))
	g.rotation_drill.random.seed=873
	var feeds:=0
	var last: String=""
	var previous:=Vector3.INF
	var cpu_contact:=false
	for frame in 1550:
		await process_frame
		if g.phase==last: continue
		last=g.phase
		print(frame," ",last," ",g.rep," ",g.setter.position," ",g.feedback)
		if last=="cart":
			assert(g.setter.position.distance_to(g.GroundControls.BACK_RIGHT)<.05)
			if feeds==2 and not g.cpu_setting: g.switch_camp_control()
		if last=="pass":
			feeds+=1
			var center_t:float=g.forehead_arrival*(g.source.z-4.)/(g.source.z-g.forehead_target.z)
			var crossing:Vector3=g.toss_at(center_t)
			var peak:Vector3=g.toss_at(g.forehead_arrival*.5)
			print("TOSS ",g.source," ",g.forehead_target," net ",crossing.y," peak ",peak," screen ",g.camera.unproject_position(peak))
			assert(g.source.z>4. and crossing.y>2.6 and peak.y>6. and peak.y<11.3)
			assert(g.forehead_target.distance_to(previous)>1.)
			assert(g.camera.is_position_in_frustum(peak) and g.camera.is_position_in_frustum(g.setter.position))
			previous=g.forehead_target
			if feeds<=2: assert(not g.cpu_setting)
			if feeds==3: g.set_cpu_timing_mode(1)
		if last=="set" and g.cpu_setting: cpu_contact=true
		if feeds>=4 and cpu_contact:
			print("ZONE ONE CHECK PASSED")
			quit()
			return
	push_error("Loop did not complete")
	quit(1)
