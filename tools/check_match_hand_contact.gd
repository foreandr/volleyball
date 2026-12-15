extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	if OS.get_environment("PIPE_QA")!="isolated" or not "qa_pipe" in OS.get_user_data_dir():
		quit(2)
		return
	root.get_node("CareerSession").play_season_match()
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var g=page.game
	g.spectator=true
	g.between_sets=false
	g.win_score=99
	var failures:=0
	# Rebuild the two deep right-pin feeds from the career trace. Replay the
	# late tactical read while leaving jump, pose and collision to match code.
	# Third case came from a steep C ball during the unassisted rally run.
	for trial in 3:
		seed(3945)
		g.setter_zones[1]=[6,1,4][trial]
		g.service_team=0
		g.begin_point()
		g.phase=g.Phase.LIVE
		g.possession_team=1
		g.touches=2
		g.first_ball_source="serve"
		var h:=7 if trial==1 else 9
		var frame:Node3D=g.frames[1]
		var p:=Vector3(.196755,1.54999,.577447) if trial==0 else Vector3(.35129,1.66458,.5889)
		var target:=Vector3(-4.05,2.83828,2.88972) if trial==0 else Vector3(-4.05,2.825,1.88308)
		var duration:=1.38819 if trial==0 else 1.378605
		var actor=g.players[h]
		actor.position=Vector3(-3.11056,.04,1.931) if trial==0 else Vector3(-4.5408,.04,.87769)
		actor.rotation.y=-.46 if trial==0 else .5
		if trial==2:
			p=Vector3(-2.72167,2.895375,1.23156)
			target=Vector3(-3.92508,3.01348,1.52)
			duration=1.576146
			actor.position=Vector3(-4.07518,.04,-1.20658)
			actor.rotation.y=0.
		g.rally_setter=6 if trial==2 else 11
		g.rally_hitter=h
		g.actual_tempo=2
		g.launch(frame.to_global(p),frame.global_basis*((target-p)/duration+Vector3.UP*4.905*duration),"set",g.rally_setter,1.,h,frame.to_global(target))
		var drive=g.attackers[1]
		var switched:=false
		for tick in 130:
			g.tick_match(1./60.,page.ground)
			if g.flight_kind!="set": break
			if not switched and g.elapsed>=duration-.24:
				drive.swing_aim=Vector3(-4.2,.145,12.) if trial!=1 else Vector3(-3.,.145,10.)
				drive.align_attack_contact(drive.approach_intercept)
				drive.shot_plan="Open line" if trial!=1 else "Roll shot"
				drive.rally_shot="spike" if trial!=1 else "roll"
				g.final_pin_read=g.flight_number
				switched=true
		var ok:bool=switched and g.flight_kind=="spike" and g.last_player==h and not drive.strike_sample.is_empty() and g.net_hit.is_empty() and frame.to_local(g.path_point(g.flight_end())).z>g.Net.NET_Z
		if trial!=1: ok=ok and drive.release_transfer>=.99 and g.velocity.length()>15.
		else: ok=ok and drive.shot_plan=="Roll shot" and g.velocity.length()<=14.
		print("CASE ",trial," ",g.attack_route_for(h)," ",ok," ",g.flight_kind," ",drive.nearest_swing_palm," ",g.attack_decision)
		if not ok: failures+=1
	for n in int(OS.get_environment("CONTACT_RALLIES")):
		seed(421+n)
		g.setter_zones.assign([1+n%6,6-n%6])
		g.service_team=n%2
		g.begin_point()
		g.start_serve()
		var seen:int=g.flight_number
		var pending:=-1
		var log_events:=[]
		for tick in 5400:
			g.tick_match(1./60.,page.ground)
			if g.flight_number!=seen:
				if pending>=0 and g.flight_kind!="spike":
					print("CHECK set ",n," hitter ",pending," next ",g.flight_kind)
				pending=g.expected_hitter if g.flight_kind=="set" else -1
				seen=g.flight_number
				log_events.append(g.flight_kind+str(g.last_player))
				if g.flight_kind=="spike": print("SWING ",n," ",g.attack_decision.replace("\n"," "))
			if g.phase in [g.Phase.DEAD,g.Phase.FINISHED]: break
		if g.phase!=g.Phase.DEAD and g.phase!=g.Phase.FINISHED:
			print("TIMEOUT ",n)
			failures+=1
		if pending>=0:
			print("CHECK end on set ",n," hitter ",pending," ",g.last_point.get("reason",""))
		print("RALLY ",n," ",log_events," ",g.last_point.get("reason",""))
		if g.phase==g.Phase.FINISHED: break
	quit(int(failures>0))
