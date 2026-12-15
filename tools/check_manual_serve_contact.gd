extends "res://tools/check_career_serve_contact.gd"

func run() -> void:
	var page=await load_career_match()
	var g=page.game
	var successes:=0
	for style in [2,3]:
		for release in [true,false]:
			g.service_team=0
			g.server_slot[0]=0
			g.begin_point()
			g.server_slot[0]=0
			g.serve_style=style
			g.cpu_policy.current_jump_serve.clear()
			g.prepare_serve(style,Vector3(0,.04,-9.))
			var manual=g.manual.service
			manual.reset(g)
			manual.toss_height=1.8 if style==3 else 0.
			manual.station=Vector3(0,.04,-9.)
			manual.button(g,style,true)
			var initial_score:int=g.score[1]
			var released:=false
			for frame in 450:
				if release and not released and manual.airborne and manual.clock>=manual.contact_time-.075:
					manual.button(g,style,false)
					released=true
				g.tick_match_step(1./60.,page.ground,false)
				if g.phase==g.Phase.READY:
					assert(g.serve.ball.global_position.y<=6.52)
					continue
				var passed:bool=not release and g.score[1]==initial_score+1 and g.last_point.get("reason")=="Service fault"
				if g.phase==g.Phase.LIVE and release and g.flight_kind=="serve" and manual.launched:
					var gap:=hand_distance(g.human.skeleton,g.origin)-BALL_RADIUS
					print("Player jumps serve style=",style," gap=",gap," net=",g.net_hit)
					passed=gap<=.025 and g.net_hit.is_empty()
				if passed:successes+=1
				print("MANUAL style=",style," released=",release," passed=",passed," result=",g.last_point)
				break
	print("MANUAL_CONTACT ",successes,"/4")
	page.queue_free()
	await process_frame
	quit(int(successes!=4))
