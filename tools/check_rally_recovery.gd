extends "res://tools/check_career_pin_swings.gd"

func run():
	seed(904)
	var page=await load_career_match()
	var g=page.game
	g.external_point_reset=false
	g.service_team=0
	g.begin_point()
	g.score=[7,9]
	var zones=g.setter_zones.duplicate()
	g.phase=g.Phase.DEAD
	g.last_point={"reason":"Block out","winner":0,"time":g.match_clock}
	page.authorized=false
	page.replay_event_point=g.rallies
	g.wall_rebound_until=200.
	for i in 255:
		page.step_match_view(1./60.)
		if g.phase==g.Phase.READY: break
	assert(g.phase==g.Phase.READY)
	g.phase=g.Phase.DEAD
	g.wall_rebound_until=200.
	page.authorized=false
	page.take_timeout()
	if not page.timeout_formation.is_empty(): page.reset_after_timeout()
	assert(g.phase==g.Phase.READY and not g.serve_pending and g.wall_rebound_until==0.)
	assert(g.score==[7,9] and g.service_team==0 and g.setter_zones==zones)
	assert(page.signaled_rally==-1 and not page.authorized)
	assert(root.get_node("GameRecording").in_match())
	print("PASS stalled point and timeout at 7-9, rotation retained, capture disabled")
	page.apply_match_camera()
	var normal:float=page.camera.fov
	g.serve_style=3
	for rate in [30,60,120]:
		for widening in [true,false]:
			g.serve_pending=widening
			var last:float=page.camera.fov
			for i in range(rate*2):
				page.follow_home_toss(1./rate)
				var change:float=page.camera.fov-last
				assert(absf(change)*rate<6.4 and change*(1 if widening else -1)>=-.0001)
				last=page.camera.fov
			assert(is_equal_approx(last,normal+(4. if widening else 0.)))
	print("PASS smooth toss zoom and return")
	for side in [0,1]:
		for idx in g.slots_for(side):
			if g.lineup_role(idx)!=0: continue
			assert(g.dig_target(idx).is_equal_approx(Vector3(0,g.PLAYER_GROUND_Y,.55)))
			for teammate in g.slots_for(side):
				if g.active_identities.get(teammate,-1)==6: assert(g.choose_setter(side,idx)==teammate)
	print("PASS setter dig outlet")
	g.phase=g.Phase.LIVE
	g.ball.show()
	var start:float=g.match_clock
	var clip:Array[Dictionary]=[]
	g.replay.current.clear()
	for i in 121:
		var t:=i/60.
		g.match_clock=start+t
		g.ball.global_position=Vector3(1.,3.4,3.5)+Vector3(.2,-3.,10.)*(t-1.)
		g.replay.record(g)
	clip.assign(g.replay.current)
	g.phase=g.Phase.DEAD
	assert(page.start_cinematic(clip,"Clean kill",start+1.6,0))
	var cuts:=0
	var old:int=page.cinematic_angle
	for i in 420:
		var clock:float=g.replay.clock
		page.step_cinematic_replay(1./60.)
		if not page.cinematic_replay: break
		assert(g.replay.clock>=clock)
		if old!=page.cinematic_angle:
			assert(page.camera.global_position.distance_to(page.first_eye)>1.)
			cuts+=1
			old=page.cinematic_angle
	assert(not page.cinematic_replay and cuts==1)
	print("PASS continuous replay, one cut without rewind")
	quit()
