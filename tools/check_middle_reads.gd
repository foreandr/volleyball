extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	current_scene.set_process(false)
	var g=current_scene.game
	g.pose_service_signal(1,0,.016)
	assert(g.service_signal_side==0)
	for receiver in g.slots_for(0):
		assert(g.players[receiver].skeleton.get_node("BallGaze").target==g.serve.ball)
	g.start_serve()
	assert(g.service_signal_side==-1)
	for zone in range(1,7):
		var z:float=[1.,1.4,2.7,1.,.8,2.5][zone-1]
		var x:float=[-1.4,-4.2,4.2,-1.4,-1.4,-1.4][zone-1]
		current_scene.swap_zone(zone)
		var libero_count:=0
		for i in g.slots_for(0):
			if g.active_identities.get(i,-1)==6:
				libero_count+=1
				assert(is_equal_approx(g.players[i].height_cm,190.))
				assert(is_equal_approx(g.players[i].scale.y,190./180.))
		assert(libero_count==1)
		g.phase=g.Phase.LIVE
		g.possession_team=0
		g.touches=1
		g.manual.lane=1
		g.manual.tempo_slot=1
		g.manual.route_steps[1]=-7
		g.manual.base_tempos[1]=0 if zone!=4 else 2
		g.human.position=Vector3(x,.04,z)
		var passer:int=1 if g.front_middle(0)!=1 else 2
		g.players[passer].position=Vector3(-3.,.04,-3.)
		g.launch(Vector3(x,1.2,z),Vector3.UP*6.9,"pass",passer)
		g.rally_setter=0
		g.cpu_choice=0
		var h:int=g.front_middle(0)
		g.players[h].position=Vector3(-.2,.04,.4)
		var start:Vector3=g.players[h].position
		for tick in 44:
			g.match_clock+=1./60.
			g.elapsed+=1./60.
			g.advance_set_jumps(1./60.)
			g.position_attack(1./60.)
		current_scene.setter_playbook.update_view(g,.016)
		var sample:Dictionary=g.replay.capture(g)
		assert(sample.middle_read==g.middle_phase and sample.middle_goal==g.middle_goal)
		var to:Vector3=g.players[h].position
		print("PASS? S",zone," ",start," -> ",to," ",current_scene.setter_playbook.title.text," ",current_scene.setter_playbook.middle.text," goal ",g.middle_goal)
		assert(g.middle_goal.is_finite() and g.middle_goal.is_equal_approx(current_scene.setter_playbook.paths[1].pin))
		assert(to.distance_to(g.middle_goal)<start.distance_to(g.middle_goal))
		assert(g.setter_can_run_middle[0]==(zone!=5))
	print("PASS approaches")
	for wing:float in [-1.,1.]:
		for distance:float in [.7,1.25,2.6]:
			current_scene.swap_zone(1)
			g.phase=g.Phase.LIVE
			g.flight_kind="set"
			g.flight_number+=1
			g.elapsed=.8
			g.expected_hitter=g.manual_play_hitter("left")
			var attack=g.attackers[0]
			attack.rally_set_target=Vector3(-wing*3.8,3.,3.25)
			attack.swing_drive_started=-INF
			var roles:Vector3i=g.pin_coverage_roles(1,wing*3.8)
			g.players[roles.x].position=Vector3(wing*3.8,.04,3.42)
			g.players[roles.y].position=Vector3(wing*(3.8-distance),.04,3.42)
			g.serve.moved_after_contact=true
			for tick in 14:
				g.match_clock+=1./60.
				attack.approach_expected_hit_at=attack.clock+.27-tick/60.-.045
				g.defend_pin_set(1,wing*3.8,attack,1./60.)
				if g.blocks.has(roles.y): break
			print("PASS? pin ",wing," distance ",distance," jump ",g.blocks.has(roles.y)," z ",g.players[roles.y].position.z)
			assert(g.blocks.has(roles.y)==(distance<2.))
			if distance>2.: assert(g.players[roles.y].position.z<3.38 and g.court_velocities[roles.y].z<-.3)
		var here:=Vector3(wing*2.3,.04,3.42)
		assert(not g.useful_pin_help(here,Vector3.ZERO,wing*3.8,wing*3.8,.25,10.))
		assert(g.useful_pin_help(here,Vector3.ZERO,wing*3.8,wing*3.8,.25,90.))
	print("PASS pin coverage")
	g.reset_match()
	for n in 8:
		current_scene.swap_zone(1)
		g.phase=g.Phase.LIVE
		g.possession_team=0
		g.touches=1
		g.launch(Vector3(-1.,1.2,2.8),Vector3.UP*6.9,"pass",1)
		g.rally_setter=0
		g.cpu_choice=0
		g.setter_can_run_middle[0]=true
		var mid:int=g.front_middle(0)
		var defender:int=g.front_middle(1)
		g.players[defender].attributes.Blocking=85
		g.players[defender].position=Vector3(0.,.04,3.42)
		g.players[mid].position=Vector3(.15,.04,2.65)
		g.next_touch_cue=g.arrival(2.4)
		g.elapsed=g.next_touch_cue-.11
		g.manual.lane=0 if n>=4 else 1
		g.match_clock+=1.
		g.position_defense(1./60.)
		print("CHECK heat ",g.middle_heat[0]," n ",n," commit ",g.blocks.has(defender))
		if n==0 or n==7: assert(not g.blocks.has(defender))
		if n==4: assert(g.blocks.has(defender) and g.blocks[defender].committed_to_hitter)
		var hitter:int=mid if n<4 else g.manual_play_hitter("left")
		var at:Vector3=g.frames[0].to_global(Vector3(.15 if n<4 else 4.,3.3,3.25))
		g.launch(at,Vector3(0.,-4.,13.),"spike",hitter)
		g.award(0,"Ball down")
	g.reset_match()
	assert(g.middle_heat[0]==0 and g.rotation_row(0,1).total==0)
	print("PASS adaptation and switch")
	quit()
