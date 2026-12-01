extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	seed(504)
	var page=load("res://scenes/block_defense_scenario.tscn").instantiate()
	page.roster_path="user://dig-and-block-test-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(page)
	page.set_process(false)
	await process_frame
	var game=page.game
	game.lab_incidents=false
	game.dig_incidents=false
	check_c_ball(page,2,Vector3(-4.15,.04,-1.12),0.,4.89,
		Vector3(-.01103,2.067273,1.007328),Vector3(-3.086381,7.443925,.594977),Vector3(-4.143083,.065,1.803885),false)
	# Lab replay at 15:28:13.7. Use the recorded set flight and #504's contact stats.
	check_c_ball(page,3,Vector3(-4.1117196,.04,-1.2358714),.55,6.60783186,
		Vector3(.1506581,2.112222,-.3162862),Vector3(-2.3328798,9.2296114,1.0883155),Vector3(-4.0134096,.065,1.6262996),true)

	game.start_attack_plan(3,1,{"left":3},true)
	game.phase=game.Phase.LIVE
	game.flight_kind="set"
	game.expected_hitter=game.first_on(1)
	game.receiving_team=1
	var hold=game.attackers[1]
	hold.pin_arrival=1.10
	hold.stage_start=hold.clock
	hold.approach_expected_hit_at=INF
	hold.swing_drive_started=-INF
	var front: Array[int]=[]
	for i in game.slots_for(0):
		if game.Formation.zone(game.lineup_role(i),game.setter_zones[0]) in [2,3,4]: front.append(i)
	var middle:int=game.front_middle(0)
	var wings:=front.duplicate()
	wings.erase(middle)
	var pin:int=wings[0] if game.formation_home(wings[0],true).x>game.formation_home(wings[1],true).x else wings[1]
	var far:int=wings[1] if pin==wings[0] else wings[0]
	game.players[pin].position=Vector3(3.,.04,3.42)
	game.players[middle].position=Vector3(2.32,.04,3.42)
	game.players[far].position=Vector3(1.64,.04,3.42)
	game.defend_pin_set(0,3.,hold,1./60.)
	assert(game.triple_block_flight[0]==game.flight_number)
	hold.pin_arrival=.29
	game.defend_pin_set(0,3.,hold,1./60.)
	assert(game.blocks.has(pin) and game.blocks.has(middle) and game.blocks.has(far))
	print("PASS three front-row players block a reachable high pin set")

	game.start_attack_plan(3,1,{"left":3},true)
	game.phase=game.Phase.LIVE
	game.possession_team=1
	game.touches=3
	game.serve.moved_after_contact=true
	for i in game.slots_for(0):
		game.players[i].position=Vector3(4.,.04,-3.)
		game.players[i].rotation.y=0.
	game.players[0].position=Vector3(-.8,.04,1.2)
	game.players[1].position=Vector3(.8,.04,1.05)
	game.launch(Vector3(0.,3.15,4.25),Vector3(0.,1.5,-3.2),"spike",game.first_on(1),1.)
	var flight:int=game.flight_number
	var two:=false
	var saved:=false
	for frame in 85:
		game.tick_match(1./60.,page.ground)
		if game.flight_number!=flight:
			saved=game.touches==1 and game.flight_kind=="pass" and game.backup_digger<0
			break
		two=two or game.backup_digger>=0 and game.backup_digger!=game.cpu_choice
		if game.phase==game.Phase.DEAD: break
	print("SHORT TIP backup pursued ",two," saved with one legal contact ",saved)
	assert(two and saved)
	check_second_ball_handoff(page)
	check_deep_cross_digs(page)
	check_shanked_pass_outlet(page)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(page.roster_path))
	quit()

func check_second_ball_handoff(page: Node) -> void:
	# Lab replay at 20:02:10. Recreate the high dig and Costa's momentum at the aborted jump-set plant.
	var game=page.game
	seed(507)
	game.start_attack_plan(3,1,{"right":2},true)
	var setter:int=game.lineup_roles[0].find(0)
	var actor:Node3D=game.players[setter]
	var profile:Dictionary=game.roster.profile(0,0).duplicate(true)
	profile.merge({"height_cm":81.*2.54,"reach_in":97.,"wingspan_in":76.,"vertical_in":37.,"handedness":"Left"},true)
	actor.apply_build(profile)
	game.serve.moved_after_contact=true
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=1
	var positions: Array[Vector3]=[
		Vector3(3.638,.04,3.158),Vector3(2.631,.04,-2.013),Vector3(-3.460,.04,-.401),
		Vector3(.146,.04,-2.932),Vector3(1.268,.04,3.419),Vector3(-.82,.04,1.57)]
	for index in positions.size(): game.players[index].position=positions[index]
	actor.rotation.y=1.88
	game.launch(Vector3(3.778,2.2597,3.4455),Vector3(-3.09357,6.3061957,-1.73585),"pass",0)
	game.elapsed=.70
	game.court_velocities[setter]=Vector3(3.9,0.,-1.2)
	game.movement_times[setter]=game.match_clock
	game.cpu_choice=setter
	game.cpu_technique=2
	game.cancel_cpu_jump_set(setter,"Plant still out of reach",.84)
	for frame in 75:
		game.tick_match(1./60.,page.ground)
		if game.flight_kind=="set" or game.phase==game.Phase.DEAD: break
	var released:bool=game.flight_kind=="set" and game.last_player==setter and game.touches==2
	print("COSTA SECOND BALL set released ",released," from ",game.origin)
	assert(released)

func check_deep_cross_digs(page: Node) -> void:
	# Recreate the two #508 launches from the 21:38 Lab replay.
	var game=page.game
	seed(508)
	for shot in 2:
		game.start_attack_plan(3,1,{"right":2},true)
		game.serve.moved_after_contact=true
		game.phase=game.Phase.LIVE
		game.possession_team=1
		game.touches=3
		var actor: Node3D=game.players[2]
		var profile: Dictionary=game.roster.profile(0,3).duplicate(true)
		profile.merge({"height_cm":157.48,"reach_in":88.5,"wingspan_in":93.,"weight_lb":199.,
			"Reflexes":100,"Athleticism":100,"Speed":100,"Hand defense":99,"handedness":"Right"},true)
		actor.apply_build(profile)
		var home: Array[Vector3]=[Vector3(4.05,.04,3.42),Vector3(4.65,.04,-3.10),
			Vector3(-3.46,.04,-.47 if shot==0 else -.42),Vector3(.145,.04,-2.95),Vector3(2.,.04,3.42),Vector3(-2.568,.04,2.10)]
		var yaw := [0.,-.06,.993,.49,0.,1.03]
		for index in home.size():
			game.players[index].position=home[index]
			game.players[index].rotation.y=yaw[index]
		var release := Vector3(-4.275408,2.963687,3.51572) if shot==0 else Vector3(-4.263099,2.977988,3.493572)
		var motion := Vector3(7.899168,4.174735,7.861502) if shot==0 else Vector3(8.213084,3.136970,8.206723)
		var away: Node3D=game.frames[1]
		var duration := (12.10-release.z)/motion.z
		var gravity := 2.*(release.y+motion.y*duration-.145)/pow(duration,2)
		game.players[6].global_position=Vector3(4.52,1.07,4.74)
		game.launch(away.to_global(release),away.global_basis*motion,"spike",6,
			(gravity-game.Flight.GRAVITY)/.52,-1,Vector3.ZERO,Vector3.INF,Vector3.INF,true)
		var overhead := false
		for tick in 84:
			game.tick_match(1./60.,page.ground)
			overhead=overhead or (game.cpu_reception.owns_pose(actor) and game.cpu_reception.motion.kind=="overhead")
			if game.flight_kind=="pass" or game.phase==game.Phase.DEAD: break
		var saved: bool=game.flight_kind=="pass" and game.last_player==2 and game.touches==1
		print("DEEP CROSS #504 overhead ",overhead," saved ",saved," shot ",shot+1)
		assert(overhead and saved)

func check_shanked_pass_outlet(page: Node) -> void:
	# The 21:48 Lab point left #511 setting from 3.5 m outside the sideline.
	var game=page.game
	seed(511)
	for force_far: bool in [false,true]:
		game.start_attack_plan(3,1,{"left":2,"right":2},true)
		game.feed_hitter=game.first_on(1)+game.lineup_roles[1].find(1)
		game.serve.moved_after_contact=true
		var away: Node3D=game.frames[1]
		var setter: int=game.first_on(1)+game.lineup_roles[1].find(4)
		var far: int=game.feed_hitter
		var near: int=game.first_on(1)+game.lineup_roles[1].find(3)
		var passer: int=game.first_on(1)+game.lineup_roles[1].find(5)
		var point := Vector3(8.51507,1.90494,-.55197)
		var profile: Dictionary=game.roster.profile(1,4).duplicate(true)
		profile["Strength"]=66 if force_far else 81
		game.players[setter].apply_build(profile)
		game.players[setter].position=Vector3(8.4206,.04,-.6176)
		game.players[far].position=Vector3(-5.8174,.04,1.541)
		game.players[far].rotation.y=-1.2756
		game.players[near].position=Vector3(5.90,.04,1.55)
		game.players[near].rotation.y=.55
		game.phase=game.Phase.LIVE
		game.possession_team=1
		game.touches=1
		game.launch(away.to_global(point),Vector3.UP*4.,"pass",passer)
		game.feed_number=game.flight_number
		game.rally_setter=setter
		game.cpu_choice=setter
		game.rally_hitter=far
		if force_far: game.interrupted_hitters[near]=true
		game.receive_contact(setter,away.to_global(point),Vector3.UP*5.,1)
		var hitter := far if force_far else near
		var driver: Node3D=game.attackers[1]
		assert(game.expected_hitter==hitter and game.flight_kind=="set")
		if force_far: assert(driver.controlled_outlet and absf(driver.rally_set_target.x)<2.5 and driver.pin_arrival>1.85)
		for tick in 175:
			game.tick_match(1./60.,page.ground)
			if game.flight_kind=="spike" or game.phase==game.Phase.DEAD: break
		var origin := away.to_local(game.origin)
		var motion := away.global_basis.inverse()*Vector3(game.velocity)
		var clears: bool=game.CpuShots.clears_tape(origin,motion,game.Flight.spike_gravity(game.spin))
		print("EMERGENCY PIN ",game.set_decision," · ",game.attack_decision," · clears ",clears)
		assert(game.flight_kind=="spike" and game.last_player==hitter and clears)

func check_c_ball(page: Node, tempo: int, runner: Vector3, yaw: float, apex: float,
		release: Vector3, motion: Vector3, target: Vector3, require_drive: bool) -> void:
	var game=page.game
	seed(504)
	game.start_attack_plan(3,1,{"right":tempo},true)
	var hitter:int=game.lineup_roles[0].find(3)
	var setter:int=game.lineup_roles[0].find(0)
	var actor:Node3D=game.players[hitter]
	var profile:Dictionary=game.roster.profile(0,3).duplicate(true)
	profile.height_cm=62.*2.54
	profile.vertical_in=40
	profile.wingspan_in=93
	profile.reach_in=88.5
	profile.handedness="Right"
	if require_drive:
		profile.merge({"Arm swing":100,"Athleticism":100,"Attack jump":100,"Speed":100,"Spike placement":100,"Strength":56},true)
	actor.apply_build(profile)
	actor.position=runner
	actor.rotation.y=yaw
	game.serve.moved_after_contact=true
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=2
	game.actual_tempo=tempo
	game.last_set_apex=apex
	game.launch(release,motion,"set",setter,0.,hitter,target)
	var driver=game.attackers[0]
	assert(driver.cpu_c_attack and driver.shot_plan=="")
	var legal:=true
	var air_read:=false
	var palm:=false
	var clears:=false
	for frame in 132:
		game.tick_match(1./60.,page.ground)
		if game.flight_kind=="set" and driver.jump.active:
			if driver.jump.elapsed<=driver.jump.load_duration():
				legal=legal and actor.position.z<game.Net.NET_Z-3. and driver.shot_plan==""
			else:
				air_read=air_read or not driver.shot_plan.is_empty()
		if game.flight_kind=="spike" and game.last_player==hitter:
			var launch_axis: Vector3=game.frames[0].global_basis.inverse()*game.velocity.normalized()
			assert(driver.swing_contact.direction_to(driver.swing_contact_aim).dot(launch_axis)>.9999)
			palm=driver.strike_sample.get("part",-1)==0
			clears=game.CpuShots.clears_tape(game.origin,game.velocity,game.Flight.spike_gravity(game.spin))
			break
		if game.phase==game.Phase.DEAD: break
	print("REPORTED #504 C BALL legal ",legal," airborne call ",air_read," palm ",palm," clears ",clears," shot ",game.attack_decision," root ",actor.position)
	assert(legal and air_read and palm and clears)
	if require_drive:
		assert(game.attack_plan_at_contact=="Deep crosscourt" and game.stroke=="Spike" and game.velocity.length()*3.6>=44.)
