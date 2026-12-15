extends "res://tools/check_career_pin_swings.gd"

func run():
	seed(781)
	var page=await load_career_match()
	var g=page.game
	for idx in [0,2]:
		var saves:=0
		for chase in [false,true]:
			for gap:float in [.2,.55,.9,1.35,1.65,2.]:
				g.begin_point()
				g.phase=g.Phase.LIVE
				g.manual.reception.stop_pose()
				g.cpu_reception.stop_pose()
				var actor=g.players[idx]
				var dir:=Vector3.FORWARD if chase else Vector3.BACK
				actor.position=Vector3(0,.04,0)
				actor.rotation.y=PI if chase else 0.
				var start:=Vector3(0.,1.15,-.35) if chase else Vector3(0.,3.05,3.8)
				var target:=dir*gap+Vector3.UP*(.4 if chase else 2.14)
				var dt:=.36 if chase else .72
				var v:Vector3=(target-start)/dt+Vector3.UP*4.905*dt
				g.launch(start,v,"block",g.first_on(1))
				g.receiving_team=0
				g.last_was_block=true
				g.cpu_choice=idx
				var receiver=g.manual.reception if idx==0 else g.cpu_reception
				if idx==0: receiver.button(true,g)
				var kind:=""
				var number:int=g.flight_number
				for tick in 72:
					var prev:float=g.elapsed
					g.elapsed+=1./60.
					g.match_clock+=1./60.
					g.ball.global_position=g.path_point(g.elapsed)
					if idx==0: receiver.step(g,prev,1./60.,page.ground)
					else: receiver.cpu_dig(g,idx,prev)
					if not receiver.motion.is_empty(): kind=receiver.motion.kind
					if number!=g.flight_number or g.elapsed>=g.flight_end(): break
				var saved:bool=g.flight_number!=number and g.last_player==idx
				if saved: saves+=1
				print("SAVE ",idx," chase ",chase," gap ",gap," clip ",kind," contact ",saved)
		# A low deflection already past the shoulder must trigger the same
		# forward dive when facing away from the net on either input path.
		g.begin_point()
		g.phase=g.Phase.LIVE
		var actor=g.players[idx]
		actor.position=Vector3(0,.04,0)
		actor.rotation.y=PI
		g.launch(Vector3(0,.78,-1.35),Vector3(0.,-.919,-3.25),"block",g.first_on(1))
		g.receiving_team=0
		g.last_was_block=true
		g.cpu_choice=idx
		var receiver=g.manual.reception if idx==0 else g.cpu_reception
		receiver.stop_pose()
		if idx==0: receiver.button(true,g)
		var number:int=g.flight_number
		var dive:=false
		for tick in 16:
			var prev:float=g.elapsed
			g.elapsed+=1./60.
			g.match_clock+=1./60.
			g.ball.global_position=g.path_point(g.elapsed)
			if idx==0: receiver.step(g,prev,1./60.,page.ground)
			else: receiver.cpu_dig(g,idx,prev)
			dive=dive or receiver.dive_goal.is_finite()
			if number!=g.flight_number: break
		print("DIVE ",idx," started ",dive," contact ",number!=g.flight_number and g.last_player==idx)
		print("TOTAL saves ",idx," ",saves)
		assert(dive and number!=g.flight_number and g.last_player==idx)
		assert(saves>=10)
	quit()
