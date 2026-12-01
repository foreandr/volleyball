extends SceneTree

const Palm=preload("res://scripts/spike_palm_contact.gd")

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	seed(509)
	var page=load("res://scenes/block_defense_scenario.tscn").instantiate()
	page.roster_path="user://quick-approach-test-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(page)
	page.set_process(false)
	await process_frame
	var g=page.game
	var side:=1
	var actor:Node3D=g.players[g.front_middle(side)]
	var rig:Skeleton3D=actor.skeleton
	var limiter:SkeletonModifier3D
	for modifier in rig.get_children():
		if modifier.has_method("mark_spike_contact"): limiter=modifier
	assert(limiter!=null)
	limiter._process_modification()
	var upper:=rig.find_bone("upperarm_r")
	var elbow:=rig.find_bone("lowerarm_r")
	var prior: Array[Quaternion]=limiter.previous.duplicate()
	var sample:=Palm.sample(rig,actor)
	var hand:Vector3=sample.points[Palm.PALM]
	var surface:=actor.to_global(hand)+actor.global_basis.z.normalized()*.23+Vector3.UP*.30
	limiter.mark_spike_contact(actor.get_pose_author(),surface+Vector3.UP*(Palm.BALL_RADIUS+float(Palm.PAD_RADII[Palm.PALM])),Vector3.UP,Palm.PALM)
	limiter.finish_contact_pose(rig,prior,1./60.)
	var upper_step:=rad_to_deg(prior[limiter.joints.find(upper)].angle_to(rig.get_bone_pose_rotation(upper)))
	var elbow_step:=rad_to_deg(prior[limiter.joints.find(elbow)].angle_to(rig.get_bone_pose_rotation(elbow)))
	assert(upper_step<=16.01 and elbow_step<=18.01)
	assert(maxf(upper_step,elbow_step)>2.)
	print("PASS contact solve shoulder %.1f°, elbow %.1f°" % [upper_step,elbow_step])

	var driver=g.attackers[side]
	var depth: Array[float]=[]
	var saved:Transform3D=actor.transform
	for extra:float in [0.,driver.ATTACK_PLANT_DEPTH]:
		var jump=preload("res://scripts/setter_jump.gd").new()
		actor.transform=saved
		actor.play_action("idle",0.)
		actor.animator.seek(0.,true)
		jump.begin(actor,Vector2(0.,1.),actor.position+Vector3.BACK,.18,1.1,2)
		jump.attack_plant_depth=extra
		jump.release()
		for frame in 6: jump.step(actor,1./60.,Vector2.ZERO)
		var hip:=rig.find_bone("pelvis")
		depth.append(rig.to_global(rig.get_bone_global_pose(hip).origin).y)
	assert(depth[0]-depth[1]>.015)
	print("PASS plant hips lower by %.1f cm at peak load" % ((depth[0]-depth[1])*100.))
	check_middle_ground_facing(page)
	check_crossing_quick(page)
	check_middle_from_dig(page)
	check_lab_pass_and_quick_lane(g)
	check_lab_pass_flights(page)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(page.roster_path))
	quit()

func check_lab_pass_and_quick_lane(game: Node) -> void:
	game.pass_random.seed=223042
	for in_system: bool in [true,false]:
		var min_x := INF
		var max_x := -INF
		var min_apex := INF
		var max_apex := -INF
		for sample in 256:
			var target: Vector3 = game.scenario_pass_target(in_system,true)
			var apex: float = game.scenario_pass_apex(in_system)
			min_x=minf(min_x,target.x)
			max_x=maxf(max_x,target.x)
			min_apex=minf(min_apex,apex)
			max_apex=maxf(max_apex,apex)
			assert(absf(target.x)<game.CourtDimensions.HALF_WIDTH)
			assert((target.z>game.Net.NET_Z-3.)==in_system)
		assert(min_x<-4. and max_x>4.)
		assert(max_apex-min_apex>(2.9 if in_system else 4.0))
	print("PASS both Lab pass bands reach both pins with varied apex heights")

func check_lab_pass_flights(page: Node) -> void:
	var game=page.game
	game.pass_random.seed=185
	for in_system: bool in [true,false]:
		game.start_feed(3,1,1,in_system,2,{},true)
		for tick in 260:
			game.step_match(1./60.,page.ground)
			if game.scripted_pass() or game.phase==game.Phase.DEAD: break
		assert(game.scripted_pass())
		var flight_apex:float=game.origin.y+pow(game.velocity.y,2)/(2.*game.Flight.GRAVITY)
		var point:Vector3=game.frames[1].to_local(game.flight_point(game.arrival(game.PLAYER_GROUND_Y+1.9)))
		assert(is_equal_approx(flight_apex,game.pass_apex))
		assert(Vector2(point.x,point.z).distance_to(Vector2(game.pass_target.x,game.pass_target.z))<.01)
		assert(game.setter_can_run_middle[1]==in_system)
	print("PASS repeated live feeds reach the chosen width, depth and apex")

func check_middle_ground_facing(page: Node) -> void:
	var game=page.game
	for side: int in [0,1]:
		game.start_attack_plan(3,1,{"middle":0},true)
		var hitter: int=game.front_middle(side)
		var runner: Node3D=game.players[hitter]
		var driver=game.attackers[side]
		runner.position=Vector3(0.,.04,2.7)
		runner.rotation.y=0.
		game.serve.moved_after_contact=true
		var runway:=Vector3(1.4,.04,.9)
		for tick in 20:
			game.move_cpu_to_approach(hitter,runway,1./60.,5.)
			assert(absf(runner.rotation.y)<.61)
		assert(runner.position.z<2.5)
		var start:=runner.position
		driver.setter=runner
		driver.cpu_middle_attack=true
		driver.pin_arrival=1.50
		driver.stage_start=0.
		driver.clock=0.
		driver.rally_set_target=Vector3(0.,.04,.25)
		driver.pass_origin=Vector3(0.,2.75,.25)
		driver.pass_motion=Vector3.UP*(1.5*game.Flight.GRAVITY*.5)
		for tick in 20:
			driver.chase_committed_set(1./60.)
			driver.clock+=1./60.
			assert(absf(runner.rotation.y)<.61)
		assert(runner.position.z<start.z-.12)
	print("PASS CPU middles on both halves backpedal toward staging and rear sets while facing the net")

func check_crossing_quick(page: Node) -> void:
	var game=page.game
	game.lab_incidents=false
	game.dig_incidents=false
	seed(1822)
	game.start_attack_plan(3,1,{"middle":0},true)
	var hitter: int=game.front_middle(1)
	var driver=game.attackers[1]
	var set_velocity := Vector3.ZERO
	for tick in 380:
		game.tick_match(1./60.,page.ground)
		if game.flight_kind=="set" and game.expected_hitter==hitter: set_velocity=driver.pass_motion
		if game.flight_kind=="spike" or game.phase==game.Phase.DEAD: break
	assert(game.flight_kind=="spike" and game.last_player==hitter)
	var set_pace := set_velocity.slide(Vector3.UP).length()
	print("Crossing set %.2f m/s across the court, %.2f m/s horizontal" % [absf(set_velocity.x),set_pace])
	assert(driver.inherited_quick_jump and absf(set_velocity.x)>3.0 and set_pace<=5.30)
	assert(driver.strike_sample.get("part",-1)==Palm.PALM)
	var start: Vector3=game.frames[1].to_local(game.origin)
	var motion: Vector3=game.frames[1].global_basis.inverse()*game.velocity
	assert(game.CpuShots.clears_tape(start,motion,game.Flight.spike_gravity(game.spin)))
	assert(motion.length()*3.6>=45.)
	print("PASS crossing tempo-zero quick, palm drive at %.1f km/h" % (motion.length()*3.6))

func check_middle_from_dig(page: Node) -> void:
	var game=page.game
	for mirror: bool in [false,true]:
		seed(506)
		game.start_attack_plan(3,1,{"right":1},true)
		var hitter: int=game.front_middle(0)
		var setter: int=game.lineup_roles[0].find(0)
		var runner: Node3D=game.players[hitter]
		var sign_x := -1. if mirror else 1.
		runner.position=Vector3(sign_x*1.895,.04,1.210)
		runner.rotation.y = -sign_x*.0375
		runner.handedness="Left" if mirror else "Right"
		runner.set_animation_mirror(mirror)
		game.phase=game.Phase.LIVE
		game.possession_team=0
		game.receiving_team=0
		game.serve.moved_after_contact=true
		game.touches=1
		game.last_player=2
		game.flight_kind="pass"
		game.first_ball_source="spike"
		game.rally_setter=setter
		game.setter_can_run_middle[0]=true
		var jump=game.set_jumps[hitter]
		jump.front_limit=2.304
		jump.attack_arm_lift=true
		var lane := Vector3(sign_x*1.62,.065,2.154)
		var height := .80 # Approximate the recorded effective takeoff.
		jump.begin(runner,Vector2(sign_x*.268,.964),lane,.21,height,2,false,.80,false,.38)
		jump.attack_plant_depth=game.attackers[0].ATTACK_PLANT_DEPTH
		jump.release()
		game.quick_actor[0]=hitter
		game.quick_lanes[0]=lane
		game.quick_flight[0]=game.flight_number
		for tick in 24: game.advance_set_jumps(1./60.)
		var from := Vector3(-sign_x*.555,3.13,1.244)
		var legal: Dictionary=game.airborne_quick_feed(hitter,from,0)
		assert(not legal.is_empty())
		assert(game.airborne_quick_feed(hitter,runner.position+Vector3.UP*2.,0).is_empty())
		assert(not game.rate_set_options(setter,runner.position+Vector3.UP*2.).options.has("middle"))
		assert(game.airborne_quick_feed(hitter,from+Vector3.LEFT*sign_x*1.9,0).is_empty())
		game.receive_contact(setter,from,Vector3.ZERO,2)
		assert(game.expected_hitter==hitter)
		var driver=game.attackers[0]
		driver.swing_aim=Vector3(-sign_x*4.58,.145,12.35)
		var rig: Skeleton3D=runner.skeleton
		var shoulder := rig.find_bone("upperarm_r")
		var minimum_chamber := INF
		for tick in 45:
			game.tick_match(1./60.,page.ground)
			if game.flight_kind!="set": break
			if tick<5: continue
			var hand: Dictionary=Palm.sample(rig,driver)
			var pad: Vector3=hand.points[Palm.PALM]
			var upper: Vector3=driver.to_local(rig.to_global(rig.get_bone_global_pose(shoulder).origin))
			minimum_chamber=minf(minimum_chamber,pad.y-upper.y)
		assert(game.flight_kind=="spike" and game.last_player==hitter)
		assert(driver.strike_sample.get("part",-1)==Palm.PALM)
		assert(minimum_chamber>.12)
		assert(game.CpuShots.clears_tape(game.origin,game.velocity,game.Flight.spike_gravity(game.spin)))
		print("PASS #506 transition ",runner.handedness," palm, chamber clearance ",snappedf(minimum_chamber,.01)," m")
