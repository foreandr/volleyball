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
	check_crossing_quick(page)
	check_lab_pass_and_quick_lane(g)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(page.roster_path))
	quit()

func check_lab_pass_and_quick_lane(game: Node) -> void:
	# The recorded #506 quick came from a dig off the net with a lateral run-in.
	var shoulder := Vector3(2.15,2.62,1.66)
	var lateral := Vector3(.94,0.,.34).normalized()
	var lead: Vector3 = game.quick_shoulder_target(shoulder,lateral,1.)-shoulder
	assert(lead.z>=.44 and lead.dot(lateral)>0.)
	assert(is_equal_approx(float(game.quick_shoulder_target(shoulder,lateral,0.).z-shoulder.z),.34))
	game.pass_random.seed=223042
	for in_system: bool in [true,false]:
		var min_x := INF
		var max_x := -INF
		for sample in 64:
			var target: Vector3 = game.scenario_pass_target(in_system,true)
			min_x=minf(min_x,target.x)
			max_x=maxf(max_x,target.x)
			assert(absf(target.x)<game.CourtDimensions.HALF_WIDTH)
			assert((target.z>game.Net.NET_Z-3.)==in_system)
		assert(min_x<-2.60 and max_x>.80)
	print("PASS forward quick target and both Lab pass bands from zone 2 toward 3.5")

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
