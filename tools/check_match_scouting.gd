extends "res://tools/check_transition_attacks.gd"

func run() -> void:
	seed(508)
	var page=load("res://scenes/block_defense_scenario.tscn").instantiate()
	var test_path := "user://scouting-check-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	page.roster_path=test_path+"-roster.cfg"
	root.add_child(page)
	page.set_process(false)
	await process_frame
	var game=page.game
	game.lab_incidents=false
	game.scouting.open(test_path+".cfg")
	var failures := check_adaptive_floor_defense(page)
	var hitter: int=game.feed_hitter
	var identity: String=game.scouting_id(hitter)
	var history: Dictionary=game.scouting.rows(identity)
	var reloaded=game.Scouting.new()
	reloaded.open(test_path+".cfg")
	if history.is_empty() or reloaded.rows(identity)!=history: failures+=1
	var entry: Vector3i=history.keys()[0] if not history.is_empty() else Vector3i.ZERO
	if entry.x!=2 or entry.y!=2 or history.is_empty(): failures+=1
	print("SCOUTING rows ",history," reload ",reloaded.rows(identity)==history)

	var cross_pass=game.Scouting.new()
	var deep_cross:=Vector3(4.35,.145,12.10)
	cross_pass.record(identity,2,2,deep_cross,0,1)
	if cross_pass.coverage_read(identity,3,2,1)!=Vector3.ZERO: failures+=1
	cross_pass.record(identity,3,2,deep_cross,0,1)
	var shared_read:Vector3=cross_pass.coverage_read(identity,3,2,1)
	if shared_read.distance_to(Vector3(4.35,.65,12.10))>.01: failures+=1
	if cross_pass.coverage_read(identity,3,2,2)!=Vector3.ZERO or cross_pass.coverage_read(identity,3,5,1)!=Vector3.ZERO: failures+=1
	print("CROSS-PASS coverage uses the same hitter, route and rotation: ",shared_read)

	game.start_attack_plan(3,1,{"right":2},true,true)
	var attack_side: int=game.team(hitter)
	var court: Node3D=game.frames[attack_side]
	var lane: Vector3=game.attack_lane_for(hitter)
	var contact:=court.to_global(Vector3(lane.x,3.8,lane.z))
	var wipe_target:=court.to_global(Vector3(-3.0,.145,10.2))
	game.phase=game.Phase.LIVE
	game.flight_kind="set"
	game.origin=court.to_global(Vector3(-1.4,2.1,3.10))
	game.expected_hitter=hitter
	game.attackers[attack_side].rally_set_target=lane
	game.launch(contact,(wipe_target-contact)/.7+Vector3.UP*.35*game.Flight.GRAVITY,"spike",hitter)
	var blocker: int=game.front_middle(1-attack_side)
	if not game.can_touch(blocker,true): failures+=1
	game.launch(contact,Vector3.RIGHT*4.+Vector3.UP,"block",blocker)
	game.award(attack_side,"Out")
	if game.scouting.wipes(identity,2,2)!=1: failures+=1

	game.reset_match()
	var server: int=game.server_index()
	var player_id: String=game.scouting_id(server)
	var receivers: Array[int]=[]
	var starts: Array[Vector3]=[]
	for i in game.slots_for(1-game.team(server)):
		receivers.append(i)
		starts.append(game.players[i].position)
	var target:=Vector3(-3.2,.145,11.8)
	game.scouting.record_serve(player_id,target,true)
	game.scouting.record_serve(player_id,target,true)
	game.begin_point()
	var changed := 0
	for i in receivers.size():
		var index:=receivers[i]
		var moved: float=starts[i].distance_to(game.players[index].position)
		if moved>.001: changed+=1
		if moved>.65: failures+=1
	if changed==0: failures+=1
	print("SIXES PASSERS SHADED ",changed)

	game.match_clock+=.20
	var server_ring: Vector3=game.action_stamina_state()
	if int(server_ring.x)!=server or server_ring.y<.95: failures+=1
	var contact_player:=receivers[0]
	game.phase=game.Phase.LIVE
	game.launch(game.players[contact_player].global_position+Vector3.UP,Vector3.UP*3.,"pass",contact_player)
	game.match_clock+=.25
	var held: Vector3=game.action_stamina_state()
	var replay: Dictionary=game.replay.capture(game)
	var surname: String=game.PlayerRing.surname(game.players[contact_player])
	if int(held.x)!=contact_player or held.y<.95 or replay.action_stamina!=held or replay.stamina_name!=surname: failures+=1
	game.match_clock+=1.10
	if game.action_stamina_state().y<.99: failures+=1
	game.match_clock+=.50
	var fading: float=game.action_stamina_state().y
	if fading<=0. or fading>=1.: failures+=1
	game.match_clock+=.35
	if game.action_stamina_state().y!=0.: failures+=1
	page.open_game_plan(hitter)
	if not page.game_plan.visible or page.game_plan.athlete.selected<=0 or not page.game_plan.summary.text.contains("swings"): failures+=1
	var diagram=page.game_plan.diagram
	if diagram.kills.size()!=2 or diagram.positions.size()!=6 or diagram.sets.size()!=1: failures+=1
	else:
		if diagram.kills[0].count!=2 or diagram.kills[0].to.x>-4.30: failures+=1
		if not diagram.positions.any(func(spot: Dictionary): return spot.base.distance_to(spot.target)>.15): failures+=1
	game.scouting.record_set(identity,1,2,2)
	game.scouting.record(identity,2,2,Vector3.INF,3,1)
	game.scouting.record(identity,2,2,Vector3(-2.5,.145,11.5),0,2)
	page.game_plan._process(0.)
	if diagram.sets[0].count!=1 or diagram.sets[0].total!=1 or diagram.rate(diagram.sets[0].count,diagram.sets[0].total)!="100%": failures+=1
	if diagram.kills[0].count!=2 or diagram.kills[0].total!=5 or diagram.rate(2,5)!="40%": failures+=1
	var separate: Dictionary=game.scouting.rows(identity,2)
	if separate.size()!=1 or game.scouting.rows(identity,1)==separate: failures+=1
	page.game_plan.counts_toggle.button_pressed=true
	if diagram.visible or not page.game_plan.table.is_visible_in_tree(): failures+=1
	print("ACTION STAMINA after pass ",held," faded ",game.action_stamina_state().y," chart ",page.game_plan.summary.text)
	game.start_attack_plan(3,1,{"right":1},true,true)
	for attempt in 3: game.scouting.record_set(identity,1,2,2)
	game.phase=game.Phase.LIVE
	game.receiving_team=attack_side
	game.possession_team=attack_side
	game.touches=1
	var passer: int=game.first_on(attack_side)
	game.launch(court.to_global(Vector3(-1.4,1.2,3.10)),Vector3.UP*7.,"pass",passer)
	var defense := 1-attack_side
	for i in game.slots_for(defense): game.players[i].position=game.formation_home(i,true)
	# Exercise a successful scouting read independently of the seeded IQ error roll.
	var forecast_pin_index:int=game.pin_coverage_roles(defense,game.frames[defense].to_local(court.to_global(lane)).x).x
	game.players[forecast_pin_index].attributes["Volleyball IQ"]=100
	for step in 55: game.position_defense(1./60.)
	var plan: Dictionary=game.scouting_coverage
	if not plan.get("predicted",false) or plan.get("hitter","")!=identity or plan.get("primary",-1)<0:
		failures+=1
	else:
		var pin_x: float=game.frames[defense].to_local(court.to_global(lane)).x
		var roles: Vector3i=game.pin_coverage_roles(defense,pin_x)
		for i in [roles.x,plan.primary]:
			var marker: Dictionary=plan.positions[i-game.first_on(defense)]
			var actual: Vector3=game.players[i].position
			if actual.distance_to(marker.target)>=actual.distance_to(marker.base): failures+=1
	if game.replay.capture(game).scouting_coverage!=plan: failures+=1
	print("PRE-SET SCOUTING forecast ",plan.get("predicted",false)," hitter ",plan.get("hitter","")," primary ",plan.get("primary",-1)," total failures ",failures)
	game.attack_options={"left":2,"right":2}
	var emergency_setter: int=game.feed_hitter
	var emergency_court: Node3D=game.frames[game.team(emergency_setter)]
	var meet := Vector3(0.,2.65,2.4)
	var outlet: int=game.available_pin_outlet(emergency_setter,meet)
	if outlet<0 or outlet==emergency_setter or game.can_set_to(emergency_setter,emergency_setter,meet): failures+=1
	if outlet>=0:
		game.recoveries[outlet]={}
		if game.can_set_to(emergency_setter,outlet,meet): failures+=1
		game.recoveries.erase(outlet)
		game.launch(emergency_court.to_global(meet),Vector3.UP*5.,"set",emergency_setter,0.,outlet,emergency_court.to_global(game.attack_lane_for(outlet)))
		var defender: int=game.front_middle(1-game.team(outlet))
		game.players[defender].position.z=3.42
		game.start_block(defender,.30)
		game.match_clock+=.2
		var action_rings: Dictionary=game.attack_block_stamina_state()
		if not action_rings.has(outlet) or not action_rings.has(defender) or game.replay.capture(game).attack_block_stamina!=action_rings: failures+=1
		game.launch(emergency_court.to_global(meet),Vector3.BACK*3.,"spike",outlet)
		game.cpu_dig_attempts[defender]=game.flight_number
		game.elapsed=1.
		if game.cpu_reception.cpu_dig(game,defender,.98) or game.backup_reception.cpu_dig(game,defender,.98): failures+=1
		var actor: Node3D=game.players[defender]
		var rig: Skeleton3D=actor.skeleton
		var limiter: SkeletonModifier3D
		for modifier in rig.get_children():
			if modifier.has_method("resume_from_current_pose"): limiter=modifier
		if not limiter: failures+=1
		else:
			limiter._process_modification()
			var arm := rig.find_bone("upperarm_r")
			var overhead := Quaternion(Vector3.RIGHT,1.10)*rig.get_bone_pose_rotation(arm)
			rig.set_bone_pose_rotation(arm,overhead)
			game.cpu_reception.mapper.player=actor
			game.cpu_reception.motion={"contact":20}
			game.recoveries.erase(defender)
			game.finish_mapped_receive_pose()
			var saved: Transform3D=game.recoveries[defender].pose[arm]
			var prior: Quaternion=limiter.previous[limiter.joints.find(arm)]
			if saved.basis.get_rotation_quaternion().angle_to(overhead)>.01 or prior.angle_to(overhead)>.01 or not game.cpu_reception.motion.is_empty(): failures+=1
			game.blocks.erase(defender)
			game.match_clock+=1./60.
			game.advance_recoveries(1./60.)
			if rig.get_bone_pose_rotation(arm).angle_to(overhead)>.01: failures+=1
	print("SET eligibility, simultaneous hitter/blocker ring, one dig and pose handoff check, total failures ",failures)
	failures+=check_grounded_dig_recovery(page)
	failures+=check_off_center_pin_return(game)
	game.scouting.flush()
	for file in [page.roster_path,test_path+".cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit(failures)

func check_grounded_dig_recovery(page: Node) -> int:
	var game=page.game
	game.start_attack_plan(3,1,{"right":2},true)
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=3
	var defender := 9
	var actor: Node3D=game.players[defender]
	actor.position=Vector3(-.70,.04,-2.)
	var rig: Skeleton3D=actor.skeleton
	var knee := rig.find_bone("calf_r")
	var point: Vector3=actor.global_position+Vector3.UP*.65
	game.launch(Vector3(.5,3.,2.),Vector3.BACK*8.,"spike",4)
	game.cpu_choice=defender
	game.cpu_reception.mapper.player=actor
	game.cpu_reception.motion={"contact":49,"kind":"stretch"}
	var bent := (rig.get_bone_pose_rotation(knee)*Quaternion(Vector3.RIGHT,.95)).normalized()
	rig.set_bone_pose_rotation(knee,bent)
	game.platforms[defender].touch_time=game.elapsed
	game.receive_contact(defender,point,Vector3.UP*6.,0)
	if not game.recoveries.has(defender): return 1
	var recovery: Dictionary=game.recoveries[defender]
	var was_held: bool=recovery.get("grounded_dig",false) and recovery.hold>=.18 and recovery.rise>=.56
	game.match_clock+=.15
	game.peel_cpu_off_net(defender,Vector3(-2.,.04,-3.),1./60.)
	game.advance_recoveries(1./60.)
	was_held=was_held and game.recoveries.has(defender) and rig.get_bone_pose_rotation(knee).angle_to(bent)<.02
	game.match_clock+=.22
	game.advance_recoveries(1./60.)
	var partial := rig.get_bone_pose_rotation(knee).angle_to(bent)
	game.match_clock+=.40
	game.advance_recoveries(1./60.)
	var finished: bool=not game.recoveries.has(defender)
	print("GROUNDED DIG hold ",was_held," progressive knee rise ",partial," recovery ended ",finished)
	return int(not (was_held and partial>.04 and partial<.60 and finished))

func check_off_center_pin_return(game: Node3D) -> int:
	# The actual #508 contact from 22:07:10, after normal swing transfer.
	var point := Vector3(-4.2637215,3.2004123,2.1880803)
	var measured := Vector3(1.0411378,.0517079,4.098952)
	var palm := {"part":0,"outward":Vector3(.2697756,.9546286,.1261159),"normal":Vector3(.6659552,.4819197,.5694358)}
	var gravity: float=game.Flight.spike_gravity(2.)
	var lift: Vector3=game.CpuShots.weak_palm_return(point,measured,palm,gravity)
	var saved: bool=not game.CpuShots.clears_tape(point,measured,gravity) and game.CpuShots.playable_drive(point,lift,gravity)
	var speed_kept := lift.length()<=measured.length()+.001
	palm.part=1
	var rejects_graze: bool=game.CpuShots.weak_palm_return(point,measured,palm,gravity).is_zero_approx()
	palm.merge({"part":0,"hand_velocity":Vector3(-.9068947,-.4822304,2.49351),
		"incoming":Vector3(-3.63599,-5.80067,1.298999),"reach":Vector3(.21142,.62905,.12696)},true)
	game.start_attack_plan(3,1,{"right":2},true)
	var away: Node3D=game.frames[1]
	var hitter: int=game.feed_hitter
	var actor: Node3D=game.players[hitter]
	var driver: Node3D=game.attackers[1]
	game.phase=game.Phase.LIVE
	game.possession_team=1
	game.touches=2
	game.launch(away.to_global(Vector3(.0570434,3.1289,.644436)),away.global_basis*Vector3(-3.635983,5.88912,1.299),
		"set",10,1.,hitter,away.to_global(Vector3(-4.262501,.065,2.187644)))
	driver.swing_aim=Vector3(4.58,.145,9.75)
	driver.shot_plan="Deep crosscourt"
	driver.strike_sample=palm
	driver.release_transfer=.0956072
	driver.intended_release_speed=37.45429
	game.on_spike(actor,away.to_global(point),away.global_basis*measured/actor.stamina.effectiveness(),2.)
	var released: bool=game.flight_kind=="spike" and game.CpuShots.playable_drive(point,away.global_basis.inverse()*Vector3(game.velocity),game.Flight.spike_gravity(game.spin))
	print("RECORDED #508 weak palm clears ",saved," production release ",released," speed ",lift.length()*3.6," km/h, rejects fingertip ",rejects_graze)
	return int(not (saved and released and speed_kept and rejects_graze))
