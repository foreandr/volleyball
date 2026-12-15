extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(2841)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	current_scene.set_process(false)
	var g=current_scene.game
	var m=g.manual
	var failures:=0
	var max_stats:="--max" in OS.get_cmdline_user_args()
	for slot in [0,2]:
		for trial in [[0,0],[0,15],[1,15],[3,15],[0,0,"Left"],[0,15,"Left"],[1,15,"Left"],[3,15,"Left"]] :
			var tempo:int=trial[0]
			current_scene.swap_zone(1)
			g.phase=g.Phase.LIVE
			g.possession_team=0
			g.touches=1
			var sign_:float=1. if slot==0 else -1.
			var p:=Vector3(-sign_*1.5,2.65,2.)
			g.human.position=Vector3(p.x,.04,p.z)
			var h:int=g.manual_play_hitter(m.Playbook.Routes[slot])
			if max_stats:
				g.exhibition=true
				g.roster_active=true
				for i in [0,h]:
					var actor=g.players[i]
					actor.attributes.vertical_in=48.
					for stat in g.Player.Profile.RATINGS: actor.attributes[stat]=133
			g.players[h].handedness=trial[2] if trial.size()==3 else "Right"
			g.players[h].set_animation_mirror(g.players[h].handedness=="Left")
			var mid:int=g.front_middle(0)
			var passer:int=g.manual_play_hitter("pipe")
			g.players[passer].position=Vector3(-3.,.04,-3.)
			g.launch(Vector3(p.x,1.2,p.z),Vector3.UP*6.9,"pass",passer)
			g.rally_setter=0
			g.cpu_choice=0
			m.lane=slot
			m.tempo_slot=slot
			m.base_tempos[slot]=tempo
			m.route_steps[slot]=int(trial[1]*sign_)
			m.route_steps[1]=-4 if slot==0 else 12
			m.base_tempos[1]=tempo
			g.players[h].position=Vector3(sign_*4.9,.04,1.)
			var early:Dictionary=g.manual_play_trajectory(h,p)
			for tick in 66:
				g.elapsed+=1./60.
				g.match_clock+=1./60.
				g.advance_set_jumps(1./60.)
				g.position_attack(1./60.)
			var plan:Dictionary=g.manual_play_trajectory(h,p)
			var other:Dictionary=g.manual_play_trajectory(mid,p)
			if trial[1]==15:
				assert(is_equal_approx(other.pin.x,plan.pin.x))
				var start:Vector3=g.players[h].position
				assert((start.x-plan.pin.x)*sign_>.75 and start.z<plan.pin.z-.75)
			g.release_manual_play(h,p,g.frames[0].to_global(p),true,Vector3.ZERO)
			var travel:Vector3=g.frames[0].global_basis.inverse()*g.velocity
			print("CHECK shoot speed %.2f pitch %.2f"%[travel.slide(Vector3.UP).length(),rad_to_deg(atan2(travel.y,travel.slide(Vector3.UP).length()))])
			assert(absf(g.last_set_apex-plan.apex)<.03)
			if tempo==0: assert(plan.time<(.9 if max_stats else .75))
			if tempo==3: assert(plan.apex>5.)
			print("CHECK ",slot," T",tempo," start %.2f end %.2f/%.2f sent %.2f/%.2f middle %.2f/%.2f"%[early.apex,plan.apex,plan.time,g.last_set_apex,g.attackers[0].pin_arrival,other.apex,other.time]," pin ",plan.pin," runner ",g.players[h].position)
			for tick in 275:
				var prev:float=g.elapsed
				g.elapsed+=1./120.
				g.match_clock+=1./120.
				g.ball.global_position=g.path_point(g.elapsed)
				g.advance_attackers(1./120.)
				if g.flight_kind!="set": break
				g.tick_receive(1./120.,prev)
				if g.flight_kind!="set" or not g.attackers[0].enabled: break
			print("CHECK finish ",g.flight_kind," elapsed ",g.elapsed," runner ",g.players[h].position)
			if g.flight_kind!="spike" or g.last_player!=h or g.attackers[0].strike_sample.is_empty() or not g.net_hit.is_empty():
				print("MISS ",slot," ",trial," ",g.net_hit.get("kind","")," gap ",g.attackers[0].nearest_swing_palm)
				failures+=1
	print("Inside failures ",failures)
	assert(failures==0)
	print("PASS inside")
	quit()
