extends "res://tools/check_career_pin_swings.gd"

func run():
	var page=await load_career_match()
	var g=page.game
	g.spectator=true
	var failures:=0
	for side in 2:
		for dodge in [false,true]:
			g.service_team=1-side
			g.begin_point()
			g.phase=g.Phase.LIVE
			g.possession_team=1-side
			g.touches=0
			var frame=g.frames[side]
			var receiver:int=g.first_on(side)+g.lineup_roles[side].find(1)
			for i in g.slots_for(side):
				g.players[i].position=Vector3(4.,.04,-1.)
			var actor=g.players[receiver]
			actor.position=Vector3(0.,.04,-3.6)
			actor.rotation.y=0.
			actor.reset_ready_idle()
			actor.animator.seek(0.,true)
			var rig=actor.skeleton
			var chest:Vector3=frame.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("spine_02")).origin))
			var origin:=Vector3(chest.x,3.25,12.)
			var motion:Vector3=(chest-origin)/.8+Vector3.UP*4.905*.8
			g.launch(frame.to_global(origin),frame.global_basis*motion,"serve",g.server_index(),0.,-1,Vector3.ZERO,Vector3.DOWN*9.81,Vector3.INF,true)
			g.cpu_choice=receiver
			g.line_read_error=0.
			if not g.leaving_serve(): failures+=1
			for tick in 55:
				var previous:float=g.elapsed
				g.elapsed=minf(g.flight_end(),previous+1./60.)
				g.match_clock+=1./60.
				g.animated.fill(false)
				g.ball.global_position=g.path_point(g.elapsed)
				if dodge: g.tick_receive(1./60.,previous)
				g.deflect_defender_body(previous,true)
				if g.flight_kind!="serve" or g.elapsed>=g.flight_end(): break
			print("DODGE ",side," ",dodge," ",actor.position," ",g.flight_kind," ",g.stroke," ",g.touches)
			if dodge:
				if g.flight_kind!="serve" or absf(actor.position.x)<.4: failures+=1
			elif g.flight_kind!="pass" or g.last_player!=receiver or g.touches!=1: failures+=1
	print("Failures ",failures)
	quit(int(failures>0))
