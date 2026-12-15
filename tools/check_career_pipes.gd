extends SceneTree

func _initialize():
	run.call_deferred()

func soles(actor)->Vector2:
	var rig:Skeleton3D=actor.skeleton
	var limits=rig.get_node("PracticeJointLimits")
	var pose:Array[Transform3D]=[]
	for i in rig.get_bone_count(): pose.append(rig.get_bone_pose(i))
	# Apply the same last-stage constraints that populate the rendered replay bones.
	limits.measured_joint_constraints()
	var gaps:=Vector2.ZERO
	for i in 2:
		var side:="l" if i==0 else "r"
		assert(rig.has_meta("sole_"+side))
		var ankle:=rig.global_transform*rig.get_bone_global_pose(rig.find_bone("foot_"+side))
		gaps[i]=limits.sole_floor_gap(rig,side,ankle)
	for i in pose.size(): rig.set_bone_pose(i,pose[i])
	return gaps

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
	var passed:=0
	var inside:=0
	var hz:=float(OS.get_environment("PIPE_HZ")) if OS.has_environment("PIPE_HZ") else 120.
	for trial in 10:
		g.setter_zones[0]=4+trial%3
		g.service_team=1
		g.begin_point()
		g.phase=g.Phase.LIVE
		g.possession_team=0
		g.touches=1
		var h:int=g.manual_play_hitter("pipe")
		assert(h>=0)
		var actor=g.players[h]
		if trial==0:
			for i in [0,h]:
				var a=g.players[i]
				print("ROSTER ",i," ",a.attributes.get("name")," role ",g.lineup_role(i)," vert ",a.attributes.vertical_in," arm ",a.effective_rating("Arm swing")," setting ",a.effective_rating("Hand setting"))
			print("ROUTES ",m.base_tempos," ",m.route_steps)
		var p:=Vector3([-1.25,-.6,0.,.6,1.25][trial%5],2.68,2.85 if trial<5 else 1.55)
		g.human.position=Vector3(p.x,.04,p.z)
		var passer:int=g.manual_play_hitter("left")
		g.launch(Vector3(p.x,1.2,p.z),Vector3.UP*6.9,"pass",passer)
		g.rally_setter=0
		g.cpu_choice=0
		m.lane=3
		m.tempo_slot=3
		for tick in 66:
			g.elapsed+=1./60.
			g.match_clock+=1./60.
			g.advance_set_jumps(1./60.)
			g.position_attack(1./60.)
		var plan:Dictionary=g.manual_play_trajectory(h,p)
		var start:Vector3=actor.position
		g.release_manual_play(h,p,g.frames[0].to_global(p),true,Vector3.ZERO)
		var driver=g.attackers[0]
		var peak:=-INF
		var last:=Vector2.INF
		var root_y:=INF
		var plant:=Vector3.INF
		for tick in int(2.25*hz):
			var prev:float=g.elapsed
			g.elapsed+=1./hz
			g.match_clock+=1./hz
			g.ball.global_position=g.path_point(g.elapsed)
			g.advance_attackers(1./hz)
			if driver.jump.active and driver.jump.elapsed<=driver.jump.load_duration():
				last=soles(actor)
				root_y=actor.position.y
				peak=maxf(peak,minf(last.x,last.y))
				plant=actor.position
			if g.flight_kind!="set": break
			g.tick_receive(1./hz,prev)
			if g.flight_kind!="set" or not driver.enabled: break
		var strike:bool=g.flight_kind=="spike" and g.last_player==h and not driver.strike_sample.is_empty()
		var crossed:bool=strike and g.net_hit.is_empty() and g.frames[0].to_local(g.path_point(g.flight_end())).z>g.Net.NET_Z
		if crossed and g.CourtDimensions.contains(g.path_point(g.flight_end())): inside+=1
		if crossed and absf(minf(last.x,last.y))<.01 and absf(root_y-.04)<.01 and plant.z<1.: passed+=1
		print("PIPE ",trial," T",plan.tempo," ",start," -> ",plan.pin," plant ",plant," feet ",last," max %.3f root %.3f gap %.3f "%[peak,root_y,driver.nearest_swing_palm],g.flight_kind," struck ",strike," crossed ",crossed)
	print("PIPES ",passed,"/10 in bounds ",inside)
	quit(int(passed!=10))
