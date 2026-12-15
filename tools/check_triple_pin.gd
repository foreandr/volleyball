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
	quit(int(success!=8))
