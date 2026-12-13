extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	current_scene.set_process(false)
	var g=current_scene.game
	for side in [-1.,1.]:
		for x in [-4.9,0.,4.9]:
			for depth in [0.,2.9,3.,3.03,3.04,4.]:
				assert(g.manual.Playbook.in_system(Vector3(x,2.4,4.+side*depth))==(depth<=3.03))
	await check(g,.9,2)
	await check(g,1.,0)
	await check(g,2.5,0)
	quit()

func check(g,z:float,expected:int) -> void:
	g.service_team=1
	g.begin_point()
	g.phase=g.Phase.LIVE
	g.possession_team=0
	g.touches=1
	var p:=Vector3(-1.4,2.4,z)
	g.launch(Vector3(-1.4,1.2,z),Vector3.UP*6.9,"pass",1)
	g.rally_setter=0
	var r=g.replay
	r.current.clear()
	g.manual.lane=0
	r.record(g)
	g.match_clock+=.02
	g.manual.lane=1
	g.manual.route_steps[1]=-7
	g.manual.base_tempos[1]=0
	r.record(g)
	var h:int=g.manual_play_hitter("middle")
	assert(h>=0)
	g.release_manual_play(h,p,g.frames[0].to_global(p),true,Vector3.ZERO)
	var card=load("res://scripts/setter_playbook_card.gd").new()
	current_scene.add_child(card)
	card.update_view(g,.02)
	print("PASS HUD ",card.title.text)
	assert(card.title.text.begins_with("In system" if expected==0 else "Out of system"))
	card.queue_free()
	for j in 15:
		g.match_clock+=.02
		g.ball.global_position=g.path_point(j*.02)
		r.record(g)
	g.manual.route_steps[1]=3
	g.manual.base_tempos[1]=3
	var copy:Array[Dictionary]=bytes_to_var(var_to_bytes(r.current))
	r.toggle(g,true,copy)
	r.playing=false
	r.seek_frame(g,8)
	print("PASS ",r.lines.header," ",r.lines.detail," ",r.lines.sent)
	assert(copy[2].setter_call.tempo==expected)
	var target:Vector3=g.frames[0].to_local(copy[2].setter_call.pin)
	assert(is_equal_approx(target.x,1.35 if expected==0 else -.63))
	assert(copy[2].setter_call.in_system==(expected==0))
	assert("1.75 m left" in r.lines.header and "T0" in r.lines.header and r.lines.actual.size()==16)
	r.seek(g,.02)
	assert("Middle" in r.lines.header and r.lines.actual.is_empty())
	r.seek_frame(g,0)
	assert("Middle" not in r.lines.header)
	r.seek_frame(g,2)
	assert(r.lines.actual.size()==16)
	await process_frame
	var t:=Time.get_ticks_usec()
	for j in 1000: r.lines.display(copy,2+j%15)
	print("PASS cached display us ",(Time.get_ticks_usec()-t)/1000.)
	r.toggle(g,false)
	assert(not r.lines.visible)
	for row in copy: row.erase("setter_call")
	r.toggle(g,true,copy)
	r.seek_frame(g,5)
	assert("unavailable" in r.lines.detail and r.lines.planned.is_empty())
	print("PASS legacy, pause, seek and restore")
	r.toggle(g,false)
