extends "res://tools/check_career_pin_swings.gd"

func run() -> void:
	seed(130)
	var page=await load_career_match()
	var g=page.game
	g.begin_point()
	g.phase=g.Phase.LIVE
	g.flight_kind="pass"
	var failures:=0
	for side in 2:
		g.receiving_team=side
		g.possession_team=side
		g.ball.global_position=g.frames[side].to_global(Vector3(0.,3.,2.))
		var i: int=-1
		for index in g.slots_for(side):
			if not g.is_human(index) and g.attack_route_for(index) in ["left","right"] and g.players[index]!=g.serve.player:
				i=index
				break
		if i<0:
			quit(1)
			return
		var actor=g.players[i]
		for sign_x in [-1.,1.]:
			actor.position=Vector3(0.,.04,1.)
			actor.rotation.y=0.
			actor.play_action("run",0.)
			actor.animator.advance(.12)
			g.court_velocities[i]=Vector3.ZERO
			for tick in 24:
				g.animated[i]=false
				g.live_step_index+=1
				g.match_clock+=1./60.
				g.move_cpu_to_approach(i,Vector3(sign_x*3.,.04,1.8),1./60.,5.8)
			var ready:bool=absf(actor.rotation.y)<.6 and g.footwork[i].weight>.6 and actor.position.x*sign_x>.12
			print("READY ",side," ",sign_x," ",actor.position," yaw ",actor.rotation.y," weight ",g.footwork[i].weight)
			if not ready: failures+=1
		actor.position=Vector3(0.,.04,2.)
		actor.rotation.y=0.
		g.court_velocities[i]=Vector3.ZERO
		for tick in 24:
			g.animated[i]=false
			g.live_step_index+=1
			g.match_clock+=1./60.
			g.peel_cpu_off_net(i,Vector3(.8,.04,-.5),1./60.)
		if actor.position.z>=1.85 or g.footwork[i].weight<.6 or actor.animator.current_animation!=actor.animation_slots["idle"]: failures+=1
		print("READY retreat ",actor.position," ",actor.animator.current_animation)
		var driver=g.attackers[side]
		driver.cpu_pin_attack=true
		driver.approach_jump_queued=true
		actor.play_action("run",0.)
		actor.animator.advance(.12)
		var start:Vector3=actor.position
		for tick in 7:
			g.animated[i]=false
			g.prepare_cpu_approach(i,driver,1./60.)
		if actor.position!=start or actor.animator.current_animation!=actor.animation_slots["idle"] or not driver.approach_jump_queued: failures+=1
		print("READY queued ",actor.animator.current_animation)
	print("READY failures ",failures)
	page.queue_free()
	await process_frame
	quit(int(failures>0))
