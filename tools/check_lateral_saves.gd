extends "res://tools/check_career_pin_swings.gd"

func run():
	seed(781)
	var page=await load_career_match()
	var g=page.game
	var successes:=0
	var trials:=0
	for idx in [0,2,8]:
		var team:int=g.team(idx)
		for side in [-1.,1.]:
			for gap in [.65,.95,1.2]:
				g.begin_point()
				g.phase=g.Phase.LIVE
				g.manual.reception.stop_pose()
				g.cpu_reception.stop_pose()
				var actor=g.players[idx]
				actor.position=Vector3(0,.04,0)
				actor.rotation.y=0.
				var start:=Vector3(0.,3.15,5.)
				var target:=Vector3(side*gap,.91,.48)
				var dt:=.42
				var v:Vector3=(target-start)/dt+Vector3.UP*4.905*dt
				g.launch(g.frames[team].to_global(start),g.frames[team].global_basis*v,"spike",g.front_middle(1-team),0.,-1,Vector3.ZERO,Vector3.INF,Vector3.INF,true)
				g.receiving_team=team
				g.cpu_choice=idx
				var receiver=g.manual.reception if idx==0 else g.cpu_reception
				if idx==0: receiver.button(true,g)
				var number:int=g.flight_number
				var chest:=0.
				var platform:=0.
				var clip:=-1
				var closest:=INF
				for tick in 48:
					var prev:float=g.elapsed
					g.elapsed+=1./60.
					g.match_clock+=1./60.
					g.ball.global_position=g.path_point(g.elapsed)
					if idx==0: receiver.step(g,prev,1./60.,page.ground)
					else: receiver.cpu_dig(g,idx,prev)
					if not receiver.motion.is_empty():
						clip=receiver.motion.id
						assert(receiver.motion.kind!="overhead")
						var center:Vector3=receiver.mapper.platform_center(receiver.motion)
						var d:float=center.distance_to(g.ball.global_position)
						if d<closest:
							closest=d
							platform=side*g.frames[team].to_local(center).x
							chest=side*g.frames[team].to_local(receiver.mapper.Contact.joint(actor,"spine_03")).x
					if number!=g.flight_number or g.elapsed>=g.flight_end(): break
				var touch:bool=number!=g.flight_number and g.last_player==idx
				var good:bool=touch and actor.global_basis.determinant()>0. and g.flight_kind=="pass" and g.velocity.y>0. and g.receiving_team==team
				trials+=1
				if good and chest>0 and platform>0: successes+=1
				print("SIDE ",idx," ",side*gap," clip ",clip," chest %.2f arms %.2f gap %.2f "%[chest,platform,closest],touch," ",g.flight_kind," ",good)
	print("LATERAL ",successes,"/",trials)
	quit(int(successes!=trials))
