extends "res://tools/check_career_pin_swings.gd"

# Rojas, 0-1 against Namur. Replay 16:16:18 had a left-handed jump float
# fall past the hand before the match registered a service fault.
func run() -> void:
	var page=await load_career_match()
	var g=page.game
	var hits:=0
	var attempts:=0
	for style in [2,3]:
		for rate in [24,30,60,80,120]:
			for toss in [0,1,2]:
				g.service_team=0
				g.server_slot[0]=3
				g.begin_point()
				var server=g.players[g.server_index()]
				server.apply_profile({"name":"Rojas","handedness":"Left","height_cm":193.79524,"vertical_in":24.,"wingspan_in":77.32631,"reach_in":99.,"weight_lb":173.,"Serve jump":65,"Arm swing":72,"Jump float":62,"Spin serve":61,"Strength":58,"Athleticism":65,"Speed":66,"Stamina":60})
				server.set_animation_mirror(true)
				g.external_point_reset=false
				g.cpu_policy.current_jump_serve={"toss":toss,"spin_toss":int(style==3),"short":false,"long_toss":true,"flight":0 if style==3 else 3}
				g.prepare_serve(style,Vector3(-3.168,.04,g.SERVICE_START[style]))
				g.cpu_policy.current_jump_serve={}
				g.external_point_reset=true
				g.start_serve()
				attempts+=1
				for tick in rate*6:
					var s=g.serve
					var remaining:float=(s.contact_time()-s.swing_time)/s.serve_swing_rate(0.)
					var dt:=1./float(rate)
					# Force a slow frame straddling the hand strike.
					if remaining>0. and remaining<dt:dt=remaining+.038
					g.tick_match_step(dt,page.ground,false)
					if g.phase==g.Phase.READY:continue
					if g.phase==g.Phase.LIVE and g.flight_kind=="serve" and is_finite(g.serve.contact_clock) and not g.serve.previous_serve_hand.is_empty():
						hits+=1
					else:print("MISS ",style," ",rate," ",toss," ",g.last_point.get("reason",""))
					break
	print("ROJAS ",hits,"/",attempts)
	page.queue_free()
	await process_frame
	quit(int(hits!=attempts))
