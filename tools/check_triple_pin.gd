extends "res://tools/check_career_pin_swings.gd"

func run():
	var page=await load_career_match()
	var g=page.game
	var success:=0
	for direction in [-1.,1.]:
		for trial in [[0.,27],[.64,27],[1.,27],[1.,48]]:
			var distance:float=trial[0]
			var ticks:int=trial[1]
			g.begin_point()
			g.phase=g.Phase.LIVE
			g.flight_number+=1
			g.blocks.clear()
			g.recoveries.clear()
			g.expected_hitter=0
			g.flight_kind="set"
			g.elapsed=.55
			g.receiving_team=0
			g.court_velocities.clear()
			g.pending_pin_exchange.clear()
			var driver=g.attackers[0]
			var pin:float=direction*3.5
			driver.rally_set_target=Vector3(-pin,3.,3.4)
			driver.approach_expected_hit_at=INF
			driver.swing_drive_started=INF
			driver.stage_start=0.
			driver.pin_arrival=ticks/60.
			driver.clock=0.
			g.defend_pin_set(1,pin,driver,1./60.)
			var plan:Dictionary=g.pin_defense_plans[1]
			var wall:=[plan.roles.x,plan.roles.y,plan.far]
			for i in 3:
				g.players[wall[i]].position=Vector3(plan.pin_x-direction*(.68*i+(distance if i==2 else 0.)),.04,3.42)
			for tick in ticks+1:
				driver.clock=tick/60.
				g.match_clock+=1./60.
				g.animated.fill(false)
				g.defend_pin_set(1,pin,driver,1./60.)
				for b in g.blocks.values(): b.step(1./60.,Vector3(0,3.,4.))
			var late:bool=distance==1. and ticks==27
			var ratios:=[]
			for idx in wall:
				var b=g.blocks.get(idx)
				var phase:float=(b.age-b.START)/b.AIR if b else 0.
				ratios.append(4.*phase*(1.-phase))
			print("WALL ",direction," gap ",distance," time ",ticks/60.," ",ratios)
			if ratios[0]>.90 and ratios[1]>.90 and (not g.blocks.has(wall[2]) if late else ratios[2]>.90): success+=1
	print("TRIPLES ",success,"/8")
	var replay_ok:=check_player_wall(g)
	quit(int(success!=8 or not replay_ok))

# 17:15:34, Riverside 3-2. The setter blocked inside the planned antenna spot.
func check_player_wall(g) -> bool:
	g.service_team=1
	g.setter_zones[0]=2
	g.begin_point()
	g.phase=g.Phase.LIVE
	g.flight_number+=1
	g.blocks.clear()
	g.recoveries.clear()
	g.expected_hitter=7
	g.flight_kind="set"
	g.elapsed=1.2
	g.receiving_team=1
	g.court_velocities.clear()
	g.pending_pin_exchange.clear()
	var driver=g.attackers[1]
	var pin:=-4.335402
	driver.rally_set_target=Vector3(-pin,3.,1.35)
	driver.approach_expected_hit_at=INF
	driver.swing_drive_started=INF
	driver.stage_start=0.
	driver.pin_arrival=.4
	var setter_slot:int=g.lineup_roles[0].find(0)
	g.lineup_roles[0][setter_slot]=g.lineup_roles[0][0]
	g.lineup_roles[0][0]=0
	var roles=g.pin_coverage_roles(0,pin)
	var far:int=-1
	for i in g.slots_for(0):
		if i not in [roles.x,roles.y] and g.Formation.zone(g.lineup_role(i),g.setter_zones[0]) in [2,3,4]:far=i
	if not g.is_human(roles.x) or far<0:
		print("REPLAY invalid roles ",roles," ",g.lineup_roles[0])
		return false
	g.players[roles.x].position=Vector3(-3.04,.04,3.42)
	g.players[roles.y].position=Vector3(-2.28,.04,3.42)
	g.players[far].position=Vector3(-1.30,.04,3.42)
	for tick in 25:
		driver.clock=tick/60.
		g.match_clock+=1./60.
		g.animated.fill(false)
		if tick==3:g.start_block(roles.x,.375)
		g.defend_pin_set(0,pin,driver,1./60.)
		for b in g.blocks.values(): b.step(1./60.,Vector3(pin,3.,4.))
	var heights:=[]
	for i in [roles.x,roles.y,far]: heights.append(g.players[i].position.y)
	print("REPLAY ",heights," ",g.blocks.keys())
	return heights.min()>.35
