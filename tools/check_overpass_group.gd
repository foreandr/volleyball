extends "res://tools/check_career_pin_swings.gd"

func run():
	var page=await load_career_match()
	var g=page.game
	var failures:=0
	for side in 2:
		for count in [1,2,3]:
			g.service_team=1
			g.setter_zones[0]=3
			g.begin_point()
			g.phase=g.Phase.LIVE
			g.blocks.clear()
			g.recoveries.clear()
			var setter=g.lineup_roles[0].find(0)
			g.lineup_roles[0][setter]=g.lineup_roles[0][0]
			g.lineup_roles[0][0]=0
			g.possession_team=1-side
			g.touches=1
			var frame=g.frames[side]
			var point=frame.to_global(Vector3(0,1.2,5.))
			var end=frame.to_global(Vector3(0,3.15,4.))
			g.launch(point,(end-point)/.65+Vector3.UP*4.905*.65,"free",1 if side else g.first_on(1))
			g.overpass_flight=g.flight_number
			for i in g.players.size(): g.players[i].position=Vector3(4.,.04,-2.)
			g.human.position=Vector3(0,.04,3.45)
			g.players[g.front_middle(1)].position=Vector3(0,.04,3.55)
			var helpers:=[]
			for i in g.slots_for(0):
				if i!=0 and g.Formation.zone(g.lineup_role(i),3) in [2,3,4]:
					helpers.append(i)
					if helpers.size()<count: g.players[i].position=Vector3(-.78 if helpers.size()==1 else .78,.04,3.40)
			var peak:=0
			for tick in 38:
				var prev=g.elapsed
				g.elapsed+=1./60.
				g.match_clock+=1./60.
				g.animated.fill(false)
				g.ball.global_position=g.path_point(g.elapsed)
				if tick==17: g.start_block(0,.39)
				g.position_defense(1./60.)
				if g.blocks.has(0):
					var active:=1
					for i in helpers:
						if g.blocks.has(i): active+=1
					peak=maxi(peak,active)
				g.tick_blocks(1./60.,prev)
				if g.flight_kind!="free": break
			print("Wall side ",side," requested ",count," peak ",peak)
			if peak!=count: failures+=1
	print("Group failures ",failures)
	quit(int(failures>0))
