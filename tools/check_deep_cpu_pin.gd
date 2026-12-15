extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	if OS.get_environment("PIPE_QA")!="isolated":
		quit(2)
		return
	root.get_node("CareerSession").play_season_match()
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var g=page.game
	# Recorded #5 wrist contact at 13:29:47, before the tactical shot selection.
	var drive=g.attackers[1]
	var palm=load("res://scripts/spike_palm_contact.gd")
	var wrist:={"part":palm.WRIST,"outward":Vector3(-.240266,.84698,-.474233),"incoming":Vector3(2.878475,-5.587406,3.443985),"hand_velocity":Vector3(.556684,-2.371673,1.996665)}
	var intended:=Vector3(4.962777,-5.277596,25.67523)
	drive.rally_shot="spike"
	drive.shot_plan="Avoid block"
	assert(palm.outgoing(wrist,intended).length()*3.6<10.)
	wrist.solid_player_drive=drive.drives_through_contact(palm.WRIST)
	assert(palm.outgoing(wrist,intended).is_equal_approx(intended))
	for soft in ["Tip","Roll shot"]:
		drive.shot_plan=soft
		assert(not drive.drives_through_contact(palm.WRIST))
	print("PASS wrist drive and soft shot exclusions")
	seed(3945)
	var passed:=0
	for trial in 10:
		g.between_sets=false
		g.setter_zones[1]=5
		g.service_team=0
		g.begin_point()
		g.opponent_pattern=g.CPU_PATTERNS[3]
		g.phase=g.Phase.LIVE
		g.serve_pending=false
		var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
		var frame:Node3D=g.frames[1]
		var point:=Vector3(-.53,2.98,.38-.12*trial)
		var route:="left" if trial%2==0 else "right"
		var h:=-1
		var passer:=-1
		for i:int in g.slots_for(1):
			if g.attack_route_for(i)==route: h=i
			elif i!=setter: passer=i
		g.launch(frame.to_global(point),Vector3.UP*4.,"pass",passer)
		g.possession_team=1
		g.touches=1
		g.rally_setter=setter
		g.rally_hitter=h
		g.cpu_choice=setter
		g.cpu_dump=false
		g.players[setter].position=Vector3(point.x,.04,point.z)
		g.players[h].position=Vector3(2.597 if route=="left" else -2.597,.04,1.17)
		for i:int in g.slots_for(1):
			if i!=h and i!=setter: g.interrupted_hitters[i]=true
		assert(g.delivery_lane(setter,h,Vector3(0,3,1.2))==g.attack_lane_for(h))
		g.receive_contact(setter,frame.to_global(point),Vector3.UP*5.,1)
		var driver=g.attackers[1]
		var pin:Vector3=driver.rally_set_target
		var duration:float=driver.pin_arrival
		print("SET ",route," ",g.flight_kind," ",g.set_decision," ",pin," ",duration)
		if g.flight_kind!="set" or g.expected_hitter!=h or g.actual_tempo!=2 or absf(pin.x)<3. or duration<1.: continue
		for tick in 150:
			g.tick_match(1./60.,page.ground)
			if g.flight_kind!="set": break
		print("RESULT ",g.flight_kind," ",g.attack_decision)
		if g.flight_kind=="spike" and g.last_player==h and g.net_hit.is_empty(): passed+=1
	print("PASS count ",passed)
	quit(0 if passed==10 else 1)
