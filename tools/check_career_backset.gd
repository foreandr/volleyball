extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	assert(OS.get_environment("PIPE_QA")=="isolated")
	var career=root.get_node("CareerSession")
	print("loading career")
	career.play_season_match()
	print("fixture ",not career.season_fixture.is_empty())
	if career.season_fixture.is_empty():
		quit(1)
		return
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var g=page.game
	var m=g.manual
	seed(3945)
	var force_line:=not OS.has_environment("FREE_SHOT")
	var passed:=0
	var inside:=0
	var hz:=float(OS.get_environment("PIPE_HZ")) if OS.has_environment("PIPE_HZ") else 120.
	const route:="right"
	var slot:int=m.Playbook.Routes.find(route)
	for trial in 10:
		var recorded:=trial==0
		g.between_sets=false
		g.setter_zones[0]=2+trial%3
		g.service_team=1
		g.begin_point()
		g.phase=g.Phase.LIVE
		g.possession_team=0
		g.touches=1
		var h:int=g.manual_play_hitter(route)
		assert(h>=0)
		var actor=g.players[h]
		assert(g.is_back_row_opposite(h))
		m.route_steps[slot]=0
		m.base_tempos[slot]=1
		if trial==0:
			for i in [0,h]:
				var a=g.players[i]
				print("ROSTER ",i," ",a.attributes.get("name")," role ",g.lineup_role(i)," vert ",a.attributes.vertical_in," arm ",a.effective_rating("Arm swing")," setting ",a.effective_rating("Hand setting"))
			print("ROUTES ",m.base_tempos," ",m.route_steps)
		var p:=Vector3([-1.25,-.6,0.,.6,1.95][trial%5],2.68,2.85 if trial<5 else 1.55)
		if recorded: p=Vector3(1.914932,2.839,2.0143)
		g.human.position=Vector3(p.x,.04,p.z)
		var passer:int=g.manual_play_hitter("left")
		g.launch(Vector3(p.x,1.2,p.z),Vector3.UP*6.9,"pass",passer)
		g.rally_setter=0
		g.cpu_choice=0
		m.lane=slot
		m.tempo_slot=slot
		for tick in 66:
			g.elapsed+=1./60.
			g.match_clock+=1./60.
			g.advance_set_jumps(1./60.)
			g.position_attack(1./60.)
		if recorded:
			# Approximate the 13:39:59 T1 backset from the logged release and runner positions.
			g.court_velocities[h]=Vector3(0.,0.,1.2)
			actor.position=Vector3(-4.15,.04,-1.19)
			actor.rotation.y=.35
		var plan:Dictionary=g.manual_play_trajectory(h,p)
		var start:Vector3=actor.position
		if recorded:
			var target:=Vector3(-4.15,2.983857,1.820083)
			var time:=1.3413283
			g.actual_tempo=1
			g.launch(p,(target-p)/time+Vector3.UP*4.905*time,"set",0,1.,h,target,Vector3.INF,Vector3.INF,false,false,time)
		else:
			g.release_manual_play(h,p,g.frames[0].to_global(p),true,Vector3.ZERO)
		var driver=g.attackers[0]
		var last_read:float=-INF
		for tick in int(2.25*hz):
			g.tick_match(1./hz,page.ground)
			if force_line and g.attack_aim_read_at!=last_read and g.flight_kind=="set" and driver.jump.active and driver.jump.elapsed>driver.jump.load_duration():
				last_read=g.attack_aim_read_at
				driver.swing_aim=Vector3(-4.2,.145,12.)
				driver.align_attack_contact(driver.approach_intercept)
				driver.shot_plan="Open line"
			if g.flight_kind!="set" or not driver.enabled: break
		var strike:bool=g.flight_kind=="spike" and g.last_player==h and not driver.strike_sample.is_empty()
		var crossed:bool=strike and g.net_hit.is_empty() and g.frames[0].to_local(g.path_point(g.flight_end())).z>g.Net.NET_Z
		if crossed and g.CourtDimensions.contains(g.path_point(g.flight_end())): inside+=1
		if crossed: passed+=1
		print(route," ",trial," T",plan.tempo," ",start," -> ",driver.rally_set_target," struck ",strike," crossed ",crossed)
		if recorded and strike:
			# Follow the actual arm through release, including the frames that used to chase the miss.
			var wrist:Vector3=driver.sample_striking_hand().points[2]
			var speed:=0.
			for tick in ceili(.18*hz):
				g.tick_match(1./hz,page.ground)
				var next:Vector3=driver.sample_striking_hand().points[2]
				speed=maxf(speed,wrist.distance_to(next)*hz)
				wrist=next
			print("FOLLOW peak wrist m/s ",speed)
		if recorded:
			var frames:Array[Dictionary]=[]
			for i in 3:
				var sample:Dictionary=g.replay.capture(g)
				sample.time=g.match_clock+i/30.
				frames.append(sample)
			g.replay.toggle(g,true,frames)
			var pads:=Input.get_connected_joypads()
			for button in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_LEFT]:
				var event:=InputEventJoypadButton.new()
				event.device=pads[0] if not pads.is_empty() else 0
				event.button_index=button
				event.pressed=true
				page._input(event)
				event.pressed=false
				page._input(event)
				assert(not g.replay.playing and g.replay.index==(1 if button==JOY_BUTTON_DPAD_RIGHT else 0))
			g.replay.toggle(g,false)
			print("PAD step and pause passed")
	print("RESULT ",route," ",passed,"/10 in bounds ",inside)
	quit(int(passed!=10 or inside!=10))
