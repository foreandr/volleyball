extends "res://tools/check_career_pin_swings.gd"

func run():
	var page=await load_career_match("M1")
	var g=page.game
	g.external_point_reset=false
	g.set_spectator(false)
	g.service_team=1
	for zone in range(1,7):
		g.setter_zones[0]=zone
		g.begin_point()
		for edge in g.Formation.receive_edges(zone):
			assert(g.receive_marks[0][edge.x][edge.z]<=g.receive_marks[0][edge.y][edge.z]+.00001)
	g.setter_zones[0]=2
	g.begin_point()
	for index in 6:
		var role:int=g.lineup_role(index)
		var depth:float=4.-g.players[index].position.z
		assert(depth<2. if role in [0,2,3] else depth>5.)
		print("S2 ",role," ",g.players[index].position)
	assert(g.lineup_role(0)==2)
	var gym=page.crowd_court
	assert(gym.has_method("indoor_eye"))
	for reversed in [false,true]:
		page.set_court_ends(reversed)
		for yaw in range(0,360,15):
			for pitch in [6.,30.,70.]:
				page.camera_settings["Camera orbit"]=yaw
				page.camera_settings.Elevation=pitch
				page.camera_settings.Distance=45.
				var eye:Vector3=page.match_camera_transform().origin
				assert(gym.camera_interior.grow(.001).has_point(gym.to_local(page.world.to_global(eye))))
				assert(not gym.inside_stands(gym.to_local(page.world.to_global(eye))))
				page.camera_settings.Distance=6.
				var close_eye:Vector3=page.match_camera_transform().origin
				var target:=Vector3(0,.9,.4)
				assert(absf(close_eye.distance_to(target)-6.)<.001)
				assert(target.direction_to(eye).dot(target.direction_to(close_eye))>.999)
	var replay=g.replay
	g.match_clock=1.
	replay.service_whistle(g)
	g.match_clock=2.
	replay.record(g)
	g.start_serve()
	g.match_clock=3.
	var mid=replay.recent_through_now(g)
	assert(mid.front().time==1. and mid.back().time==3.)
	g.phase=g.Phase.DEAD
	g.match_clock=4.
	replay.record(g)
	g.match_clock=5.
	replay.record(g)
	replay.finish_point()
	g.phase=g.Phase.READY
	g.serve_pending=false
	var last=replay.recent_through_now(g)
	assert(last.front().time==1. and last.back().time==4.)
	g.match_clock=6.
	replay.service_whistle(g)
	g.match_clock=7.
	assert(replay.recent_through_now(g).front().time==6.)
	var Limits=load("res://scripts/practice_joint_limits.gd")
	for ms in range(-400,501,10):
		var t:=float(ms)/1000.
		var pull:=smoothstep(.14,1.,Limits.guide_phase(t))
		var original:=smoothstep(.14,1.,clampf((.39+t-Limits.GUIDE_DELAY)/.36,0.,1.))
		assert(is_equal_approx(pull,original))
	print("PASS rotations, S2, 288 camera views, whistle boundaries and arm clock")
	quit()
