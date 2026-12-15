extends "res://tools/check_career_pin_swings.gd"

func run():
	seed(873)
	var page=await load_career_match()
	var g=page.game
	var failures:=0
	var touches:=0
	for side in 2:
		for mode in ["ready","closing","sprint","far","low","drifting","deep","off"]:
			if mode=="off" and side==0: continue
			g.service_team=1-side
			g.setter_zones[0]=1
			g.begin_point()
			g.phase=g.Phase.LIVE
			g.blocks.clear()
			g.recoveries.clear()
			g.pending_pin_exchange.clear()
			g.possession_team=1-side
			g.touches=1
			var h:=2.85 if mode=="low" else (4.8 if mode=="deep" else 3.15)
			var frame=g.frames[side]
			var point=frame.to_global(Vector3(0.,1.2,6. if mode=="drifting" else 5.0))
			var time=.65
			var v=(frame.to_global(Vector3(0.,h,4.))-point)/time+Vector3.UP*4.905*time
			g.launch(point,v,"free",g.first_on(1-side))
			g.overpass_flight=g.flight_number
			var hitter=g.front_middle(side)
			var defender=g.front_middle(1-side)
			for i in g.players.size():
				g.players[i].position=Vector3(4.,.04,-2.)
			g.players[hitter].position=Vector3(0.,.04,3.55)
			g.players[defender].position=Vector3(4. if mode=="far" else (1.15 if mode=="closing" else (1.95 if mode=="sprint" else 0.)),.04,3.42)
			if mode=="off": g.manual.block_call=g.manual.BlockCall.OFF
			var ran:=false
			var jumped:=false
			var hitter_jumped:=false
			var attacked:=false
			var drew_back:=false
			var finished:=false
			for tick in 85:
				var prev=g.elapsed
				g.elapsed+=1./60.
				g.ball.global_position=g.path_point(g.elapsed)
				g.animated.fill(false)
				g.match_clock+=1./60.
				g.position_defense(1./60.)
				if g.blocks.has(defender): jumped=true
				if g.blocks.has(hitter): hitter_jumped=true
				var actor=g.players[defender]
				if actor.animator.current_animation==actor.animation_slots["run"]: ran=true
				g.tick_blocks(1./60.,prev)
				if g.blocks.has(hitter) and g.blocks[hitter].overpass_swing:
					var swing=g.blocks[hitter]
					if swing.age>.26 and swing.age<.33 and swing.wrists[1].y>swing.elbows[1].y:
						drew_back=true
					if g.flight_kind=="spike" and not attacked:
						attacked=true
						if not drew_back or absf(swing.age-.53)>.06 or swing.hands[1].y<swing.shoulders[1].y+.45:
							failures+=1
					if attacked and swing.age>.75 and swing.hands[1].y<swing.shoulders[1].y:
						finished=true
				if g.flight_kind=="block" or g.elapsed>=g.flight_end(): break
			if mode=="far":
				# The ball may land before the arm finishes. Continue the same jump.
				if attacked and g.blocks.has(hitter):
					var swing=g.blocks[hitter]
					for k in 20:
						if not swing.step(1./60.,g.ball.global_position): break
						if swing.age>.75 and swing.hands[1].y<swing.shoulders[1].y:
							finished=true
							break
				if not attacked or not finished: failures+=1
			if attacked and g.flight_kind=="block": touches+=1
			print("WALL ",side," ",mode," hitter ",hitter," defender ",defender," run ",ran," jump ",jumped," spike ",attacked," result ",g.flight_kind)
			if mode in ["deep","drifting"] and hitter_jumped: failures+=1
			if mode=="sprint" and not ran: failures+=1
			if jumped!=(mode in ["ready","closing","sprint"]) or (mode in ["ready","closing","sprint"] and not attacked): failures+=1
	print("Failures ",failures," touches ",touches)
	quit(int(failures>0 or touches==0))
