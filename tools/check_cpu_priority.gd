extends "res://tools/check_career_pin_swings.gd"
func run():
	seed(873)
	var page=await load_career_match()
	var g=page.game
	for zone in range(1,7):
		g.setter_zones[0]=zone
		g.service_team=1
		g.begin_point()
		var setter=g.lineup_roles[0].find(0)
		g.lineup_roles[0][setter]=g.lineup_roles[0][0]
		g.lineup_roles[0][0]=0
		g.phase=g.Phase.LIVE
		g.receiving_team=0
		g.possession_team=1
		g.last_was_block=false
		g.flight_kind="serve"
		g.last_player=g.first_on(1)
		g.human.position=g.frames[0].to_local(g.path_point(g.arrival(1.10)))
		g.select_receiver()
		print("SERVE ",zone," choice ",g.cpu_choice," roles ",g.lineup_roles[0]," skip ",g.setter_skips_serve_receive(0))
		assert(g.cpu_choice>0 and g.setter_skips_serve_receive(0))
		g.possession_team=0
		g.touches=1
		g.launch(Vector3(0,1,-2),Vector3(0,6,4),"pass",1)
		g.rally_setter=2
		g.cpu_choice=2
		g.human.position=Vector3(.6,.04,g.path_point(g.arrival(2.4)).z)
		g.assign_emergency_setter()
		print("SET ",zone," ",g.rally_setter," ",g.cpu_choice)
		assert(g.rally_setter==0 and g.cpu_choice==0)
		g.human.position=Vector3(4.8,.04,-4.5)
		assert(not g.player_has_set_window())
	for h in [2.85,3.15,4.8]:
		g.begin_point()
		var setter=g.lineup_roles[0].find(0)
		g.lineup_roles[0][setter]=g.lineup_roles[0][0]
		g.lineup_roles[0][0]=0
		g.phase=g.Phase.LIVE
		g.blocks.clear()
		g.possession_team=1
		g.touches=1
		var point=Vector3(0.,1.2,5.0)
		var time=.65
		var v=(Vector3(0.,h,4.)-point)/time+Vector3.UP*4.905*time
		g.launch(point,v,"free",g.first_on(1))
		g.overpass_flight=g.flight_number
		var i=g.front_middle(0)
		g.players[i].position=Vector3(0.,.04,3.55)
		var jumped=false
		for tick in 115:
			var prev=g.elapsed
			g.elapsed+=1./60.
			g.ball.global_position=g.path_point(g.elapsed)
			g.position_overpass(1./60.)
			g.animated.fill(false)
			g.match_clock+=1./60.
			if g.blocks.has(i): jumped=true
			g.tick_blocks(1./60.,prev)
			if g.flight_kind=="free": g.tick_receive(1./60.,prev)
			if g.flight_kind!="free" or g.elapsed>=g.flight_end(): break
		print("NET ",h," choice ",g.overpass_action," actor ",g.overpass_player," jump ",jumped," result ",g.flight_kind)
		var expected="block" if h<3. else ("spike" if h<4. else "pass")
		assert(g.overpass_action==expected and jumped==(expected!="pass"))
		assert(g.flight_kind==expected)
		if expected=="spike":
			var landing:Vector3=g.frames[0].to_local(g.path_point(g.flight_end()))
			assert(g.net_hit.is_empty() and landing.z>g.Net.NET_Z and landing.z<g.Net.NET_Z+3.)
			print("PASS overpass bounce depth ",landing.z-g.Net.NET_Z)
	print("PASS priority and overpasses")
	quit()
