extends SceneTree

func check_authored_plant(game: Node3D) -> int:
	var actor: Node3D = game.players[0]
	var driver: Node3D = game.attackers[0]
	var rig: Skeleton3D = actor.skeleton
	var original_mirror: bool = actor.mirror_animation
	var approach := preload("res://scripts/setter_jump.gd").new()
	approach.approach_plant = true
	var shoulder := rig.find_bone("upperarm_r")
	var hand := rig.find_bone("hand_r")
	var deepest_draw := 0.
	var failures := 0
	for frame in range(4,21):
		var phase := frame/20.
		actor.set_animation_mirror(false)
		approach.assisted_load_time = .48
		approach.elapsed = phase*approach.load_duration()
		driver.play_authored_plant(actor,approach)
		var standard := rig.get_bone_pose_rotation(shoulder)
		var right := actor.to_local(rig.to_global(rig.get_bone_global_pose(hand).origin))
		var shoulder_position := actor.to_local(rig.to_global(rig.get_bone_global_pose(shoulder).origin))
		deepest_draw = maxf(deepest_draw,shoulder_position.z-right.z)
		actor.set_animation_mirror(true)
		approach.assisted_load_time = .48
		approach.elapsed = phase*approach.load_duration()
		driver.play_authored_plant(actor,approach)
		var left := actor.to_local(rig.to_global(rig.get_bone_global_pose(hand).origin))
		if standard.angle_to(rig.get_bone_pose_rotation(shoulder)) > .002: failures += 1
		if not left.is_equal_approx(Vector3(-right.x,right.y,right.z)): failures += 1
	var draws: Array[int] = []
	for left_handed in [false,true]:
		actor.set_animation_mirror(left_handed)
		approach.assisted_load_time = .115
		var rearward_frames := 0
		for frame in range(1,7):
			approach.elapsed = frame/60.
			driver.play_authored_plant(actor,approach)
			var suffix := "l" if left_handed else "r"
			var wrist := actor.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("hand_"+suffix)).origin))
			var upper_arm := actor.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("upperarm_"+suffix)).origin))
			if upper_arm.z-wrist.z >= .16: rearward_frames += 1
		draws.append(rearward_frames)
		if rearward_frames < 2: failures += 1
	print("RUSHED AUTHORED BACKSWING right/left at 60 Hz ",draws)
	actor.set_animation_mirror(original_mirror)
	if deepest_draw < .25: failures += 1
	print("AUTHORED PLANT failures ",failures," rearward travel ",snappedf(deepest_draw,.01)," m")
	return failures

func check_pin_carry(game: Node3D) -> int:
	var actor: Node3D = game.players[0]
	var saved := actor.transform
	var failures := 0
	for side: float in [-1.,1.]:
		var start := Vector3(side*2.95,.04,.30)
		var target := Vector3(side*3.60,.04,.72)
		var heading := (target-start).normalized()
		var overshoot: Array[float] = []
		for limited: bool in [false,true]:
			actor.position = start
			actor.rotation.y = atan2(heading.x,heading.z)
			actor.play_action("idle",0.)
			actor.animator.seek(0.,true)
			var jump := preload("res://scripts/setter_jump.gd").new()
			jump.front_limit = 3.42
			jump.begin(actor,Vector2(-heading.x,heading.z),target,.21,.95,2,false,1.,false,.27,.36)
			jump.carry_run_into_plant(heading*5.,target if limited else Vector3.INF)
			if limited: jump.fit_spike_carry(target,.36)
			for frame in 63: jump.step(actor,.01,Vector2.ZERO)
			overshoot.append((actor.position-target).dot(heading))
		if overshoot[0]<=.10 or overshoot[1]>.10 or overshoot[1]<-.18: failures+=1
		print("PIN CARRY ",side," before and after overshoot metres ",overshoot)
	actor.transform = saved
	return failures

func check_slide_carry(game:Node3D) -> int:
	var actor:Node3D=game.players[0]
	var original:=actor.transform
	actor.position=Vector3(-.8,.04,.2)
	var jump:=preload("res://scripts/setter_jump.gd").new()
	jump.begin(actor,Vector2(-.85,.52),Vector3(.7,.04,2.),.18,.9,2,false,1.,false,.25,.6)
	jump.approach_lunge=Vector3(.52,0.,.24)
	jump.air_glide_duration=.55
	jump.carry_velocity=Vector3(.65,0.,.25)
	jump.release()
	var step:=1./120.
	while jump.elapsed<jump.load_duration()+.09: jump.step(actor,step,Vector2.ZERO)
	var start:=actor.position
	var predicted:=jump.projected_air_carry(24*step)
	for n in 24: jump.step(actor,step,Vector2.ZERO)
	var actual:Vector3=(actor.position-start).slide(Vector3.UP)
	actor.transform=original
	var error:=predicted.distance_to(actual)
	print("SLIDE CARRY predicted ",predicted," actual ",actual," error ",error)
	return int(error>.01 or absf(actual.x)<.12)

func check_setter_dump(game: Node3D) -> int:
	game.start_feed(1,3,1,true)
	game.phase = game.Phase.LIVE
	game.flight_kind = "pass"
	game.possession_team = 1
	var middle: int = game.front_middle(0)
	game.players[middle].position.z = game.Net.NET_Z-.55
	game.start_block(middle)
	if not game.blocks.has(middle): return 1
	var block: RefCounted = game.blocks[middle]
	var setter: int = game.first_on(1)+game.lineup_roles[1].find(0)
	var actor: Node3D = game.players[setter]
	actor.position = Vector3(0.,game.PLAYER_GROUND_Y,game.Net.NET_Z-.70)
	game.recoveries[setter] = {}
	game.touches = 2
	game.dump_looks[1] = 10
	var cooldown_before: bool = game.dump_cooldown_allows(1,.75)
	for defender in game.slots_for(0): game.players[defender].position = Vector3(4.,game.PLAYER_GROUND_Y,-4.)
	actor.position.y += .52
	var point := actor.position+Vector3(0.,float(actor.height_cm)*.0105,.30)
	var plan: Dictionary = game.dump_plan(setter,point)
	var world: Vector3 = game.frames[1].to_global(point)
	var tipped: bool = game.try_left_hand_dump(setter,point,world)
	block.age = game.Block.START+.03
	var skips_block: bool = not game.can_touch(middle,true) and not game.can_touch(middle)
	var keeps_possession: bool = game.possession_team==1 and game.touches==2
	game.select_receiver()
	var cover_reassigned: bool = game.cpu_choice>=0 and game.cpu_choice!=middle
	block.age = game.Block.START+game.Block.AIR+.01
	var can_play_after_landing: bool = not game.committed_middle_on_dump(middle)
	game.last_ordinary_dump[1] = 10
	var cooldown_after: bool = not game.dump_cooldown_allows(1,.75) and game.dump_cooldown_allows(1,.99)
	var low_arc: bool = not plan.is_empty() and plan.apex <= maxf(point.y+.24,game.Net.NET_TOP+.53)
	var failures := int(not (tipped and skips_block and keeps_possession and cover_reassigned and can_play_after_landing and low_arc and cooldown_before and cooldown_after))
	print("SETTER DUMP failures ",failures," left tip ",tipped," commit ignored ",skips_block)
	return failures

func check_diving_set_and_block_landing(game: Node3D) -> int:
	var failures := 0
	for diving in [false,true]:
		game.start_attack_plan(3,1,{"middle":1},true)
		const SIDE := 1
		var middle: int = game.front_middle(SIDE)
		var setter: int = game.first_on(SIDE)+game.lineup_roles[SIDE].find(0)
		var passer: int = game.first_on(SIDE)+game.lineup_roles[SIDE].find(3)
		var frame: Node3D = game.frames[SIDE]
		var point := Vector3(.55,.54 if diving else 2.06,2.15)
		game.phase = game.Phase.LIVE
		game.possession_team = SIDE
		game.touches = 1
		game.launch(frame.to_global(point),Vector3.UP*2.,"pass",passer)
		game.rally_hitter = middle
		game.platforms[setter].low_save.active = diving
		game.receive_contact(setter,frame.to_global(point),Vector3.UP*3.,0 if diving else 1)
		var hitter: int = game.expected_hitter
		var route: String = game.Formation.attack_route(game.lineup_role(hitter),game.setter_zones[SIDE]) if hitter>=0 else "none"
		if game.flight_kind!="set" or (diving and (route not in ["left","right"] or game.actual_tempo<2)) or (not diving and hitter!=middle): failures+=1
		print("SECOND BALL diving ",diving," route ",route," tempo ",game.actual_tempo)
	game.launch(Vector3(1.,2.,2.),Vector3(2.,-3.,-.5),"block",1)
	game.begin_ball_bounce()
	var block_played: bool = game.floor_audio.playing
	game.set_ball_sound(false)
	game.begin_ball_bounce()
	var mute_respected: bool = not game.floor_audio.playing
	game.set_ball_sound(true)
	if not block_played or not mute_respected: failures+=1
	print("BLOCK LANDING cue ",block_played," mute respected ",mute_respected)
	return failures

func check_second_ball_takeover(game:Node3D) -> int:
	game.start_attack_plan(3,3,{"middle":1},true)
	var side := 1
	var setter: int = game.first_on(side)+game.lineup_roles[side].find(0)
	var middle: int = game.front_middle(side)
	var passer: int = game.first_on(side)+game.lineup_roles[side].find(3)
	var frame: Node3D = game.frames[side]
	game.players[setter].position=Vector3(-1.7,.04,1.8)
	game.players[middle].position=Vector3(-.5,.04,1.8)
	game.phase=game.Phase.LIVE
	game.possession_team=side
	game.touches=1
	game.launch(frame.to_global(Vector3(.25,2.1,1.8)),Vector3.DOWN,"pass",passer)
	game.rally_setter=setter
	game.next_setter_read=0.
	game.assign_emergency_setter()
	var assigned: bool = game.rally_setter==middle and game.middle_set_takeover==middle
	game.receive_contact(middle,frame.to_global(Vector3(.25,1.92,1.8)),Vector3.UP*5.,1)
	var lane: String = game.Formation.attack_route(game.lineup_role(game.expected_hitter),game.setter_zones[side]) if game.expected_hitter>=0 else ""
	print("MIDDLE TAKEOVER ",assigned," release ",lane," tempo ",game.actual_tempo)
	return int(not assigned or lane not in ["left","right"] or game.actual_tempo<2)

func check_middle_glance(game:Node3D) -> int:
	var failures:=0
	var spin:=.4
	for sample in [
		[1,Vector3(.86648,3.370491,3.35432),Vector3(-5.034104,4.132274,5.948197)],
		[2,Vector3(.986766,3.168203,3.663561),Vector3(6.113312,-.333327,3.139422)],
	]:
		game.start_attack_plan(3,1,{"middle":1},true)
		var hitter:int=game.front_middle(1)
		var frame:Node3D=game.frames[1]
		var contact:Vector3=sample[1]
		var motion:Vector3=sample[2]
		var gravity:float=game.Flight.spike_gravity(spin)
		var original:Vector3=game.CpuShots.path(contact,motion,gravity,game.Flight.landing_time(contact,motion,gravity))
		game.phase=game.Phase.LIVE
		game.possession_team=1
		game.receiving_team=1
		game.touches=2
		game.last_player=game.first_on(1)+game.lineup_roles[1].find(0)
		game.flight_kind="set"
		game.expected_hitter=hitter
		var driver:Node3D=game.attackers[1]
		driver.cpu_middle_attack=true
		driver.shot_plan="Hard driven"
		driver.strike_sample={"part":sample[0]}
		game.on_spike(game.players[hitter],frame.to_global(contact),frame.global_basis*motion,spin)
		var land:Vector3=frame.to_local(game.path_point(game.flight_end()))
		var launched:Vector3=frame.global_basis.inverse()*game.velocity
		var controlled:bool=game.stroke=="Controlled touch" and game.net_hit.is_empty() and absf(land.x)<4.5
		var speed_kept:=launched.length()<=motion.length() and is_equal_approx(launched.y,motion.y) and is_equal_approx(launched.z,motion.z)
		if absf(original.x)<=4.53 or not controlled or not speed_kept: failures+=1
		print("MIDDLE GLANCE ",sample[0]," from ",original," to ",land," controlled ",controlled," launch no faster ",speed_kept)
	var contact:=Vector3(0.,3.2,3.4)
	for motion:Vector3 in [Vector3(2.,0.,6.),Vector3(12.,0.,3.),Vector3(2.,0.,20.),Vector3(4.,0.,-3.)]:
		if not game.CpuShots.settle_middle_glance(contact,motion,game.Flight.GRAVITY).is_equal_approx(motion):
			failures+=1
	return failures

func check_pin_line_cover(game:Node3D) -> int:
	var failures:=0
	for side:float in [-1.,1.]:
		var shallow:Vector3=game.pin_line_cover(Vector3(1.4*side,.04,-.6),3.62*side)
		var deep:Vector3=game.pin_line_cover(Vector3(3.9*side,.04,-3.),2.7*side)
		if shallow.x*side<4. or not is_equal_approx(shallow.z,-3.55): failures+=1
		if not is_equal_approx(deep.x,3.9*side) or not is_equal_approx(deep.z,-4.94): failures+=1
		print("PIN LINE COVER ",side," narrow base ",shallow," wide base ",deep)
	return failures

func check_libero_cover_after_set(game:Node3D) -> int:
	var failures:=0
	var step:=1./60.
	for sample in [["left",1,2],["middle",2,1],["pipe",4,1],["right",3,2]]:
		var route:String=sample[0]
		var tempo:int=sample[2]
		game.start_attack_plan(3,sample[1],{route:tempo},true)
		var hitter:int=game.feed_hitter
		var setter:int=game.first_on(1)+game.lineup_roles[1].find(0)
		var libero:int=game.choose_setter(1,setter)
		var actor:Node3D=game.players[libero]
		var frame:Node3D=game.frames[1]
		var initial:Vector3=game.formation_home(libero,true)
		var lane:Vector3=game.attack_lane_for(hitter)
		actor.position=initial
		game.phase=game.Phase.LIVE
		game.serve.moved_after_contact=true
		game.receiving_team=1
		game.possession_team=1
		game.touches=1
		game.flight_kind="pass"
		game.cpu_choice=setter
		game.rally_setter=setter
		game.expected_hitter=hitter
		game.attackers[1].rally_set_target=lane
		game.animated.fill(false)
		game.position_attack(step)
		var held_base:=actor.position.is_equal_approx(initial)
		var release:=Vector3(-1.4,2.7,2.8)
		var target:=Vector3(lane.x,3.4,lane.z)
		game.actual_tempo=tempo
		var set_by_libero:=route=="left"
		var second_contact:=libero if set_by_libero else setter
		game.launch(frame.to_global(release),frame.global_basis*((target-release)*2.+Vector3.UP*2.4),"set",second_contact,0.,hitter,frame.to_global(target))
		var finished_set_first:=true
		if set_by_libero:
			game.set_jumps[libero].active=true
			game.animated.fill(false)
			game.position_attack(step)
			finished_set_first=actor.position.is_equal_approx(initial)
			game.set_jumps[libero].active=false
		var pocket:Vector3=game.open_cover_spot(libero,game.libero_cover_pocket(libero,target))
		var used_run:=false
		for tick in 30:
			game.match_clock+=step
			game.animated.fill(false)
			game.position_attack(step)
			used_run=used_run or actor.animator.current_animation==actor.animation_slots["run"]
		var moved:Vector3=actor.position-initial
		var advanced:bool=initial.distance_to(pocket)-actor.position.distance_to(pocket)>.25
		game.launch(frame.to_global(target),frame.global_basis*Vector3(0.,-3.,16.),"spike",hitter)
		game.match_clock+=step
		game.animated.fill(false)
		game.position_attack(step)
		var continued:bool=game.animated[libero]
		var needs_run:=route in ["left","right"]
		if not (held_base and finished_set_first and (used_run or not needs_run) and advanced and continued): failures+=1
		print("LIBERO COVER ",route," base before release ",held_base," respected set pose ",finished_set_first," run clip ",used_run," closed distance ",advanced," movement ",moved," through swing ",continued)
	return failures

func check_seam_choices() -> int:
	var shots := preload("res://scripts/cpu_attack_shots.gd")
	var blockers: Array[Vector3] = []
	var contact := Vector3(-3.60,3.62,1.85)
	var side_defenders: Array[Vector3] = [Vector3(-3.60,0,7.8),Vector3(-3.70,0,11.2),Vector3(2.8,0,7.8),Vector3(3.25,0,11.2)]
	var seam := shots.plan(contact,Vector3.ZERO,26.,8.,side_defenders,blockers,Vector3.ZERO,true,0.,0.,true,true)
	var center_defenders: Array[Vector3] = [Vector3(-.1,0,7.2),Vector3(-.1,0,11.7),Vector3(3.8,0,7.5),Vector3(3.8,0,11.5)]
	var line := shots.plan(contact,Vector3(-3.6,0,11.8),26.,8.,center_defenders,blockers,Vector3.ZERO,true,0.,0.,true,true)
	var safer := shots.plan(contact,Vector3(-3.6,0,11.8),26.,8.,center_defenders,blockers,Vector3.ZERO,true,0.,0.,true,true,true,false,-1.)
	print("ATTACK LANES seam ",seam," line ",line," after wide miss ",safer)
	return int(not str(seam.get("type","")).contains("seam") or str(line.get("type","")) not in ["C ball line","High line"] or Vector3(safer.get("target",Vector3(-4.,0,0))).x<=Vector3(line.target).x+.4)

func check_gym_wall_rebound(game:Node3D) -> int:
	game.start_attack_plan(3,1,{"right":2},true)
	game.phase=game.Phase.LIVE
	game.last_player=game.first_on(0)
	var hit:bool=game.check_gym_wall(Vector3(0.,1.7,19.05),Vector3(0.,1.6,20.20),.05)
	var inside:bool=game.ball.global_position.z<19.65
	var reversed:bool=game.wall_rebound_velocity.z<0.
	var scored:bool=game.last_point.get("reason")=="Out"
	var sound:bool=game.wall_audio.playing
	print("GYM WALL hit ",hit," inside ",inside," reversed ",reversed," scored ",scored," sound ",sound)
	return int(not (hit and inside and reversed and scored and sound))

func check_highlight_replay(page:Control) -> int:
	var game=page.game
	game.start_attack_plan(3,1,{"right":2},true)
	game.last_player=game.first_on(1)
	game.previous_attacker=game.first_on(0)
	game.flight_kind="block"
	game.last_was_block=true
	game.velocity=Vector3.DOWN*10.
	game.bounce_origin.z=game.Net.NET_Z+.20
	var stuff:bool=game.highlight_kind(1,"Ball down")=="Stuff block"
	game.velocity=Vector3.UP*4.
	var soft:bool=game.highlight_kind(1,"Ball down").is_empty()
	var wipe:bool=game.highlight_kind(0,"Block out")=="Block out"
	game.flight_kind="spike"
	game.last_was_block=false
	game.net_hit.clear()
	var kill:bool=game.highlight_kind(1,"Ball down")=="Clean kill"
	game.replay.record(game)
	game.match_clock+=.1
	game.replay.record(game)
	var record:Dictionary=game.review.replay_record(game,{"drill":"Match","highlight":"Clean kill","speed":.25},game.replay.current.duplicate())
	var path:String=game.review.store_replay(record,"res://work/highlight-test")
	page.open_highlight(path)
	var opened:bool=game.replay.active and is_equal_approx(game.replay.speed,.25)
	if opened: page.toggle_match_replay()
	print("HIGHLIGHT REPLAY stuff ",stuff," wipe ",wipe," kill ",kill," editable ",opened)
	return int(not (stuff and soft and wipe and kill and opened and not game.replay.active))

func check_tall_hitter_set(game: Node3D) -> int:
	game.start_attack_plan(3,3,{"right":3},false)
	var hitter: int = game.feed_hitter
	var player: Node3D = game.players[hitter]
	var saved: Dictionary = player.attributes.duplicate(true)
	var profile: Dictionary = saved.duplicate(true)
	var driver: Node3D = game.attackers[1]
	profile.height_cm=185.42
	profile.wingspan_in=73.
	profile.reach_in=95.
	profile.vertical_in=36.
	profile["Attack jump"]=100
	player.apply_build(profile)
	game.size_attack_jump(driver,hitter)
	var base:float=driver.set_contact_height()
	var base_touch:float=game.Player.Profile.spike_touch(profile)
	profile.height_cm=213.36
	profile.wingspan_in=88.
	profile.vertical_in=60.
	player.apply_build(profile)
	game.size_attack_jump(driver,hitter)
	var tall:float=driver.set_contact_height()
	var tall_touch:float=game.Player.Profile.spike_touch(profile)
	var setter: int = game.first_on(1)+game.lineup_roles[1].find(0)
	var passer: int = game.front_middle(1)
	var frame: Node3D = game.frames[1]
	var point := Vector3(-1.,1.85,.30)
	game.phase=game.Phase.LIVE
	game.possession_team=1
	game.touches=1
	game.launch(frame.to_global(point),Vector3.UP*3.,"pass",passer)
	game.rally_setter=setter
	game.rally_hitter=hitter
	game.receive_contact(setter,frame.to_global(point),Vector3.UP,1)
	var contact:Vector3=driver.flight_point(driver.pass_origin,driver.pass_motion,driver.pin_arrival)
	var reaches:bool=game.expected_hitter==hitter and absf(contact.y-tall)<.03 and game.last_set_apex>tall+.3
	driver.planned_jump_effectiveness=.65
	var tired:float=driver.set_contact_height()
	player.apply_build(saved)
	game.size_attack_jump(driver,hitter)
	print("SPIKE TOUCH base ",base_touch," tall ",tall_touch," contact ",base," -> ",tall," actual ",contact.y," tired ",tired)
	return int(not reaches or tall-base<.5 or tall_touch-base_touch<.9 or tired>=tall)

func check_pin_depth_reads() -> int:
	var read := preload("res://scripts/pin_set_depth.gd").new()
	for sample in 6:
		read.remember(1,"same build",.36,0.)
		read.remember(1,"same build",-.40,1.)
	seed(84)
	var strong := read.suggest(3,"same build",-.75,.75,100.)
	var regular := read.suggest(4,"same build",-.30,.30,50.)
	var unrelated := read.suggest(5,"other build",-.75,.75,100.)
	print("PIN DEPTH similar hitter ",strong," regular range ",regular," fresh build ",unrelated," max span ",read.range_width(100.))
	return int(strong>=-.25 or regular>=0. or regular<-.30 or unrelated!=0. or not is_equal_approx(read.range_width(100.),1.50))

func check_pin_entry_angles(game:Node3D) -> int:
	var failures := 0
	for settings in [[1,"left","Right"],[1,"right","Left"],[3,"right","Left"]]:
		game.start_attack_plan(3,settings[0],{settings[1]:2},true)
		var hitter:int=game.feed_hitter
		var athlete:Node3D=game.players[hitter]
		var old_hand:String=athlete.handedness
		athlete.handedness=settings[2]
		var lane:Vector3=game.attack_lane_for(hitter)
		var stage:Vector3=game.pin_staging(hitter,lane)
		var fast:Vector3=game.pin_staging(hitter,lane,true)
		if absf(fast.x)<=4.5 or absf((lane.x-fast.x)+(lane.z-fast.z)*signf(lane.x))>.01: failures+=1
		var entry:Vector3=lane-stage
		var angle:=rad_to_deg(atan2(absf(entry.x),entry.z))
		var side:int=game.team(hitter)
		game.transition_possession[side]=true
		var transition:Vector3=game.pin_staging(hitter,lane)
		var transition_entry:=lane-transition
		if game.is_back_row_opposite(hitter):
			if transition!=stage: failures+=1
		elif absf(transition.x)<=4.5 or absf(transition.x)>5.5 or absf(transition_entry.x+transition_entry.z*signf(lane.x))>.01 or transition_entry.length()>=entry.length()-.9:
			failures+=1
		game.transition_possession[side]=false
		var shot:Vector3=game.choose_shot(hitter)
		if absf(stage.x)<=4.5 or absf(angle-45.)>.5 or shot.x*lane.x>=0. or shot.z<11.5: failures+=1
		var frame:Node3D=game.frames[side]
		var setter:int=game.first_on(side)+game.lineup_roles[side].find(0)
		game.phase=game.Phase.LIVE
		game.launch(frame.to_global(Vector3(0.,2.75,3.1)),Vector3.UP*4.,"set",setter,0.,hitter,frame.to_global(lane+Vector3.UP*3.))
		var driver:Node3D=game.attackers[side]
		athlete.position=transition
		game.recoveries.erase(hitter)
		var start:=athlete.position
		var toward:Vector3=(driver.spike_body_target(driver.rally_set_target)-start).slide(Vector3.UP).normalized()
		for tick in 18: game.prepare_pin_approach(hitter,driver,2.,.4,1./60.)
		var traveled:Vector3=(athlete.position-start).slide(Vector3.UP)
		var direct:=traveled.length()>.05 and traveled.normalized().dot(toward)>.98
		if not direct: failures+=1
		athlete.handedness=old_hand
		print("PIN RUNWAY ",settings," angle ",angle," start ",stage," default ",shot," direct ground path ",direct," displacement ",traveled," expected ",toward)
	return failures

func check_block_fingers(game:Node3D) -> int:
	var actor:Node3D=game.players[0]
	var author:RefCounted=actor.get_pose_author()
	var rig:Skeleton3D=actor.skeleton
	var pose:Array[Transform3D]=[]
	for bone in rig.get_bone_count(): pose.append(rig.get_bone_rest(bone))
	var before:Vector3=author.point(pose,"index_03_r")-author.point(pose,"pinky_03_r")
	game.Block.spread_block_fingers(pose,rig,author,"r",1.)
	var after:Vector3=author.point(pose,"index_03_r")-author.point(pose,"pinky_03_r")
	print("BLOCK FINGERS span ratio ",after.length()/before.length())
	return int(after.length()<before.length()*1.1)

func check_set_arrival(game: Node3D) -> int:
	var driver: Node3D = game.attackers[0]
	driver.planned_jump_effectiveness = 1.
	var rested: float = driver.approach_reach_height()
	driver.planned_jump_effectiveness = .45
	var tired: float = driver.approach_reach_height()
	driver.planned_jump_effectiveness = 1.
	var failures := int(rested<=tired)
	print("SET ARRIVAL failures ",failures," rested reach ",rested," tired reach ",tired)
	return failures

func check_lab_controls(page: Control) -> int:
	page.setup = {"defense":1,"offense":3,"attacks":{"left":2},"in_system":true}
	page.running = true
	page.show_settings(false)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	page._input(escape)
	var opened: bool = page.settings.visible
	page._input(escape)
	var closed: bool = not page.settings.visible
	var start := InputEventJoypadButton.new()
	start.button_index = page.Xbox.physical(JOY_BUTTON_START)
	start.pressed = true
	page._input(start)
	var controller_pauses: bool = page.settings.visible
	page._input(start)
	for actor in page.game.players: actor.stamina.spend(actor.stamina.capacity()+10.)
	page.reset_scenario()
	var restored := true
	for actor in page.game.players:
		restored = restored and is_equal_approx(actor.stamina.fraction(),1.) and actor.stamina.spent_total==0.
	page.game.tick_match(1./60.,page.ground)
	page._input(escape)
	page.paused_replay_button.pressed.emit()
	var paused_replay: bool = page.game.replay.active and not page.game.replay.playing and not page.settings.visible and is_equal_approx(page.game.replay.clock,page.game.replay.duration())
	page._input(escape)
	var returned_to_pause: bool = not page.game.replay.active and page.settings.visible
	page._input(escape)
	var failures := int(not (opened and closed and controller_pauses and restored and paused_replay and returned_to_pause))
	print("LAB CONTROLS failures ",failures," escape ",opened and closed," fresh stamina ",restored," paused replay ",paused_replay and returned_to_pause)
	return failures

func check_tool_read(game: Node3D) -> int:
	game.start_feed(1,3,1,true)
	var blocker := -1
	var outside := -INF
	for index: int in game.slots_for(0):
		var role: int = game.lineup_role(index)
		var zone: int = game.Formation.zone(role,game.setter_zones[0])
		if zone not in [2,3,4] or index==game.front_middle(0): continue
		var x: float = game.formation_home(index,true).x
		if x>outside:
			blocker = index
			outside = x
	if blocker<0: return 1
	var hitter: int = game.first_on(1)
	var contact: Vector3 = game.frames[0].to_global(Vector3(3.8,2.8,3.8))
	var saved_iq: int=game.players[blocker].attributes["Volleyball IQ"]
	game.players[blocker].attributes["Volleyball IQ"]=100
	var first := 0.
	for rep in 5:
		game.start_feed(1,3,1,true,2,{},true)
		game.phase = game.Phase.LIVE
		game.last_was_block = true
		game.last_player = game.front_middle(0) if rep==1 else blocker
		game.previous_attacker = hitter
		game.origin = contact
		game.award(1,"Out")
		if game.last_point.reason!="Block out": return 1
		if rep==0: first = game.pin_tool_adjustment(blocker,hitter,1.)
	var adapted: float = game.pin_tool_adjustment(blocker,hitter,1.)
	var elsewhere: float = game.pin_tool_adjustment(blocker,hitter,-1.)
	game.players[blocker].attributes["Volleyball IQ"]=0
	var lower_iq: float = game.pin_tool_adjustment(blocker,hitter,1.)
	game.players[blocker].attributes["Volleyball IQ"]=100
	game.start_feed(1,3,1,true,2,{},true)
	var remembered: bool = game.pin_tool_adjustment(blocker,hitter,1.)==adapted
	game.expected_hitter = hitter
	game.players[blocker].position = Vector3(3.8,game.PLAYER_GROUND_Y,3.42)
	var drive: Node3D = game.attackers[1]
	drive.pin_arrival = .22
	drive.stage_start = drive.clock
	drive.approach_expected_hit_at = INF
	drive.swing_drive_started = -INF
	game.defend_pin_set(0,3.8,drive,1./60.)
	var adjusted_press: bool = game.blocks.has(blocker) and game.blocks[blocker].square_block and game.blocks[blocker].seal_angle<deg_to_rad(-33.)
	game.start_feed(1,3,1,true)
	var cleared: bool = game.pin_tool_adjustment(blocker,hitter,1.)==0.
	game.players[blocker].attributes["Volleyball IQ"]=saved_iq
	var failures := int(not (first>1. and adapted>first and lower_iq<adapted*.30 and elsewhere==0. and remembered and adjusted_press and cleared))
	print("TOOL READ failures ",failures," adaptation ",adapted," adjusted press ",adjusted_press)
	return failures

func check_defense_reflexes(game:Node3D) -> int:
	game.start_feed(1,1,1,true)
	var attacker:int=game.first_on(1)
	var defender:int=game.first_on(0)+4
	var frame:Node3D=game.frames[0]
	var actor:Node3D=game.players[defender]
	actor.position=Vector3(0.,game.PLAYER_GROUND_Y,1.9)
	var saved:int=actor.attributes.Reflexes
	game.phase=game.Phase.LIVE
	game.launch(frame.to_global(Vector3(0.,2.6,3.84)),frame.global_basis*Vector3(0.,-6.55,-8.),"spike",attacker,5.,-1,Vector3.ZERO,Vector3.INF,Vector3.INF,true)
	actor.attributes.Reflexes=100
	var fast_read:float=game.defense_read_time(defender)
	var early:float=game.dig_intercept(defender)
	actor.attributes.Reflexes=15
	var slow_read:float=game.defense_read_time(defender)
	var late:float=game.dig_intercept(defender)
	game.elapsed=.1
	var blocked_early:bool=not game.cpu_reception.cpu_dig(game,defender,.08) and game.cpu_reception.motion.is_empty()
	actor.attributes.Reflexes=saved
	var failures:=int(not (fast_read<early and early<slow_read and late>=slow_read and late<game.flight_end()-.025 and blocked_early))
	print("DEFENSE REFLEXES failures ",failures," read ",fast_read," / ",slow_read," intercept ",early," / ",late," floor ",game.flight_end())
	return failures

func check_contact_pose_limits(game: Node3D) -> int:
	var swing:Script=load("res://scripts/camp_spike_pose.gd")
	var budget := deg_to_rad(13.)
	var upper_axis := Vector3.RIGHT
	var elevation := Quaternion(Vector3.UP,deg_to_rad(35.))
	var target := elevation*Quaternion(upper_axis,deg_to_rad(115.))
	var limited:Quaternion=swing.limit_shoulder_twist(Quaternion.IDENTITY,target,upper_axis,budget)
	var keeps_elbow_path := (limited*upper_axis).is_equal_approx(target*upper_axis)
	var short_turn: bool = game.dig_needs_turn(Vector3(-1.4,0.,-1.2),.22)
	var long_turn: bool = game.dig_needs_turn(Vector3(-1.8,0.,-2.2),.65)
	var receiver: GDScript = game.cpu_reception.get_script()
	var dive_frames := [receiver.cpu_dig_frame(42.,0.,.16,0.),receiver.cpu_dig_frame(42.,.08,.16,0.),receiver.cpu_dig_frame(42.,.16,.16,0.),receiver.cpu_dig_frame(42.,.26,.16,0.)]
	var compressed_dive := is_equal_approx(dive_frames[0],5.) and is_equal_approx(dive_frames[1],23.5) and is_equal_approx(dive_frames[2],42.) and is_equal_approx(dive_frames[3],48.)
	print("CONTACT POSE shoulder step ",rad_to_deg(limited.angle_to(elevation))," elbow path ",keeps_elbow_path," short chase ",short_turn," long chase ",long_turn," dive frames ",dive_frames)
	return int(absf(limited.angle_to(elevation)-budget)>.001 or not keeps_elbow_path or short_turn or not long_turn or not compressed_dive)

func check_high_backset_shots() -> int:
	var shots:=preload("res://scripts/cpu_attack_shots.gd")
	var contact:=Vector3(-3.55,3.28,2.70)
	var line:=Vector3(-3.65,.14,11.8)
	var walls:Array[Vector3]=[Vector3(-3.6,3.02,4.2)]
	var defenders:Array[Vector3]=[Vector3(-3.65,0,10.),Vector3(.0,0,8.),Vector3(3.5,0,6.4)]
	var deep:=shots.plan(contact,line,25.,8.,defenders,walls,Vector3.ZERO,true)
	defenders[2]=Vector3(3.65,0,11.5)
	var sharp:=shots.plan(contact,line,25.,8.,defenders,walls,Vector3.ZERO,true)
	var failures:=int(deep.get("type")!="Deep crosscourt")+int(sharp.get("type")!="Sharp crosscourt")
	print("HIGH BACKSET failures ",failures," deep ",deep," sharp ",sharp)
	return failures

func check_single_block_crosscourt() -> int:
	var shots:=preload("res://scripts/cpu_attack_shots.gd")
	var failures := 0
	for pin:float in [-1.,1.]:
		var contact:=Vector3(pin*3.55,3.57,2.76)
		var line:=Vector3(pin*3.60,.145,11.8)
		var wall:Array[Vector3]=[Vector3(pin*3.74,3.05,4.16)]
		var defenders:Array[Vector3]=[Vector3(pin*3.65,0.,10.),Vector3(pin*.50,0.,8.0)]
		var plan:=shots.plan(contact,line,27.,8.,defenders,wall)
		if plan.is_empty() or plan.target.x*pin>=-2. or plan.motion.length()<27.*.77 or not shots.clears_tape(contact,plan.motion,shots.Flight.spike_gravity(8.)): failures+=1
		print("SINGLE BLOCK ",pin," ",plan)
	return failures

func check_block_takeoff_squat(game:Node3D) -> int:
	var actor:Node3D=game.players[0]
	var saved := actor.transform
	var footwork:RefCounted=game.footwork[0]
	var rig:Skeleton3D=actor.skeleton
	var pelvis:=rig.find_bone("pelvis")
	actor.play_action("idle",0.)
	actor.animator.seek(0.,true)
	var before := rig.get_bone_pose_position(pelvis)
	for frame in 24: footwork.step(Vector3.ZERO,1./60.,1.,true,true,true)
	var waiting_drop := before.distance_to(rig.get_bone_pose_position(pelvis))
	var block: RefCounted = game.Block.new()
	block.begin(actor)
	block.step(game.Block.START*.5,Vector3(0.,3.,4.))
	var depth := saved.origin.y-actor.position.y
	block.step(game.Block.START*.5+.02,Vector3(0.,3.,4.))
	var up := actor.position.y>saved.origin.y
	block.step(game.Block.AIR*.26-.02,Vector3(0.,3.,4.))
	var bend := 0.
	for arm in 2:
		var upper: Vector3 = block.elbows[arm]-block.shoulders[arm]
		var lower: Vector3 = block.wrists[arm]-block.elbows[arm]
		bend=maxf(bend,rad_to_deg(upper.angle_to(lower)))
	actor.transform=saved
	footwork.weight=0.
	print("BLOCK LOAD waiting drop ",waiting_drop," peak depth ",depth," then airborne ",up," early elbow bend ",bend)
	return int(waiting_drop>.001 or absf(depth-.30)>.001 or not up or bend>23.)

func check_emergency_setter(game:Node3D) -> int:
	var failures := 0
	for libero_available in [true,false]:
		game.start_attack_plan(3,1,{"left":2},true)
		var roles:PackedInt32Array=game.lineup_roles[0]
		var passer:=roles.find(3)
		var setter:=roles.find(0)
		var helper:=roles.find(4)
		var libero: int = game.choose_setter(0,setter)
		var point:=Vector3(3.55,.04,.50)
		for athlete: int in game.slots_for(0): game.players[athlete].position=Vector3(-4.2,.04,-3.)
		game.players[libero].position=point if libero_available else Vector3(-4.2,.04,-3.)
		game.players[helper].position=point-Vector3.BACK*.30
		# Start the synthetic second ball after service recovery.
		game.serve.moved_after_contact=true
		game.phase=game.Phase.LIVE
		game.possession_team=0
		game.touches=1
		game.launch(game.frames[0].to_global(point+Vector3.UP*2.36),Vector3.DOWN*2.,"pass",passer)
		game.assign_emergency_setter()
		var expected:=libero if libero_available else helper
		if game.cpu_choice!=expected or game.setter_for_pass(passer)!=expected: failures+=1
	print("EMERGENCY SET failures ",failures)
	return failures

func check_backup_set_contacts(page: Control) -> int:
	var game = page.game
	var completed := 0
	for side in 2:
		for situation: String in ["libero", "recovering teammate", "low ball", "missed jump"]:
			game.start_attack_plan(3,3,{"left":2},true)
			var first: int = game.first_on(side)
			var roles: PackedInt32Array = game.lineup_roles[side]
			var setter := first+roles.find(0)
			var libero: int = game.choose_setter(side,setter)
			var helper := first+roles.find(3)
			var receiver := helper if situation in ["recovering teammate","missed jump"] else libero
			var base := Vector3(-2.55,.04,-1.78)
			for i: int in game.slots_for(side): game.players[i].position=Vector3(3.5,.04,2.45)
			game.players[receiver].position=base
			game.players[receiver].rotation.y=0.
			game.serve.moved_after_contact=true
			if situation=="recovering teammate":
				game.begin_recovery(helper)
				game.recoveries[helper]["hold"]=.24
				game.recoveries[helper]["rise"]=.32
			var start := base+Vector3(.13,1.36,.3)
			var motion := Vector3.UP*.50
			if situation=="low ball":
				start.y=.88
				motion=Vector3.DOWN*1.5
			var frame: Node3D = game.frames[side]
			game.phase=game.Phase.LIVE
			game.possession_team=side
			game.touches=1
			game.launch(frame.to_global(start),frame.global_basis*motion,"pass",setter)
			if situation=="missed jump":
				game.select_receiver()
				game.next_touch_cue=.02
				game.set_jumps[libero].begin_set_jump(game.players[libero],.055,.56)
			var flight: int = game.flight_number
			for tick in 90:
				game.tick_match(1./60.,page.ground)
				if game.flight_number!=flight or game.phase==game.Phase.DEAD: break
			var was_set: bool = game.flight_kind=="set" and game.last_player==receiver and game.touches==2
			completed+=int(was_set)
			print("BACKUP SET side ",side," ",situation," delivered ",was_set)
	return 8-completed

func check_c_passer_retreat(page: Control) -> int:
	var game = page.game
	game.start_attack_plan(3,1,{"left":1},true)
	var roles: PackedInt32Array = game.lineup_roles[0]
	var opposite := roles.find(3)
	var setter := roles.find(0)
	var hitter: Node3D = game.players[opposite]
	var start := Vector3(-3.65,.04,.68)
	hitter.position=start
	game.players[setter].position=Vector3(-1.4,.04,2.35)
	game.serve.moved_after_contact=true
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=1
	game.first_ball_source="spike"
	game.transition_possession[0]=true
	var frame: Node3D = game.frames[0]
	var release := start+Vector3.UP*1.10
	var target := Vector3(-1.4,2.7,2.58)
	var seconds := 1.48
	var motion: Vector3 = (target-release)/seconds+Vector3.UP*.5*game.Flight.GRAVITY*seconds
	game.launch(frame.to_global(release),frame.global_basis*motion,"pass",opposite)
	game.rally_hitter=opposite
	var backpedal_frames := 0
	for tick in 100:
		game.tick_match(1./60.,page.ground)
		if game.flight_kind!="pass": break
		if hitter.animator.current_animation in ["base/Walk","volleyball/slow_jog"]: backpedal_frames+=1
	var retreat := start.z-hitter.position.z
	print("C BALL after first pass retreated ",retreat," m in ",backpedal_frames," backpedal frames")
	return int(retreat<1.5 or backpedal_frames<20)

func check_first_touch_facing(page: Control) -> int:
	var game = page.game
	var failures := 0
	for side in 2:
		for situation: String in ["front","side","late rear","deep straight","long chase"]:
			seed(937)
			game.start_attack_plan(3,3,{"right":3},false)
			var frame: Node3D = game.frames[side]
			var defender: int = game.choose_setter(side,game.first_on(side)+game.lineup_roles[side].find(0))
			var rear_ball := situation in ["late rear","deep straight","long chase"]
			var base := Vector3(0. if situation=="long chase" else 2.6,.04,.2 if rear_ball else -2.1)
			for i: int in game.slots_for(side):
				game.players[i].position=Vector3(-3.75,.04,-4.6)
			var actor: Node3D = game.players[defender]
			actor.transform=Transform3D(Basis.from_scale(actor.basis.get_scale().abs()),base)
			actor.last_live_yaw=INF
			actor._process(1./60.)
			game.serve.moved_after_contact=true
			game.phase=game.Phase.LIVE
			game.possession_team=1-side
			game.touches=3
			var start := Vector3(2.,3.32,5.8) if situation=="front" else Vector3(-2.9,1.8,-.4)
			var point := base+Vector3(0.,1.04,.40)
			var flight_time := .60
			if rear_ball:
				start=Vector3(base.x-.1,3.8,-.6)
				point.z=-3.2
				flight_time=.63 if situation=="late rear" else (1.23 if situation=="long chase" else .98)
				if situation=="long chase": point.x+=2.65
			var velocity: Vector3 = (point-start)/flight_time+Vector3.UP*.50*game.Flight.GRAVITY*flight_time
			game.launch(frame.to_global(start),frame.global_basis*velocity,"spike",game.first_on(1-side),0.,-1,Vector3.ZERO,Vector3.DOWN*game.Flight.GRAVITY)
			var previous := actor.global_basis.z.normalized()
			var previous_position := actor.global_position
			var largest_step := 0.
			var largest_turn := 0.
			var furthest_from_net := 0.
			var chased := false
			var backpedaled := false
			var received := false
			var mapped := false
			for tick in 130:
				var flight: int = game.flight_number
				game.tick_match(1./60.,page.ground)
				actor._process(1./60.)
				var facing := actor.global_basis.z.normalized()
				largest_turn=maxf(largest_turn,previous.angle_to(facing))
				furthest_from_net=maxf(furthest_from_net,facing.angle_to(frame.global_basis.z.normalized()))
				previous=facing
				largest_step=maxf(largest_step,(actor.global_position-previous_position).slide(Vector3.UP).length())
				previous_position=actor.global_position
				chased=chased or game.rear_chaser==defender
				backpedaled=backpedaled or actor.animator.get_playing_speed()<0.
				mapped=mapped or not game.cpu_reception.motion.is_empty()
				if game.flight_number!=flight or game.phase==game.Phase.DEAD:
					received=game.flight_kind=="pass" and game.last_player==defender
					break
			print("FIRST TOUCH ",side," ",situation," turn degrees ",rad_to_deg(largest_turn)," travel m ",largest_step," mapped ",mapped," contact ",received," chase ",chased," backpedal ",backpedaled," furthest from net ",rad_to_deg(furthest_from_net))
			if largest_turn>deg_to_rad(4.) or largest_step>game.FIRST_TOUCH_SPEED_LIMIT/60.+.001: failures+=1
			if situation=="long chase" and not chased: failures+=1
			if situation in ["late rear","deep straight"] and (chased or not backpedaled or furthest_from_net>.80): failures+=1
			if furthest_from_net>deg_to_rad(106.): failures+=1
			if not rear_ball:
				var recovery:Dictionary=game.recoveries.get(defender,{})
				if not received or not mapped or recovery.get("hold",0.)<.18 or not recovery.has("dig_heading"): failures+=1
				var contact_heading:=actor.basis.z.normalized()
				var recovery_turn:=0.
				for tick in 10:
					game.tick_match(1./60.,page.ground)
					actor._process(1./60.)
					if not game.recoveries.has(defender): break
					recovery_turn=maxf(recovery_turn,actor.basis.z.normalized().angle_to(contact_heading))
				if recovery_turn>deg_to_rad(4.): failures+=1
				print("DIG RECOVERY ",side," ",situation," heading captured ",recovery.has("dig_heading")," hold ",recovery.get("hold",0.)," turn ",rad_to_deg(recovery_turn))
	var square := Transform3D(Basis.IDENTITY,Vector3.ZERO)
	var mirrored := Transform3D(Basis.from_scale(Vector3(-1.,1.,1.)),Vector3.RIGHT)
	var midpoint: Transform3D = game.replay.interpolate_actor_root(square,mirrored,.5)
	var return_midpoint: Transform3D = game.replay.interpolate_actor_root(mirrored,square,.5)
	if not midpoint.basis.is_equal_approx(square.basis) or not return_midpoint.basis.is_equal_approx(mirrored.basis): failures+=1
	var reflected_turn := Transform3D(Basis(Vector3.UP,.35)*mirrored.basis,Vector3.ZERO)
	var reflected_blend: Transform3D = game.replay.interpolate_actor_root(mirrored,reflected_turn,.5)
	if reflected_blend.basis.determinant()>=0. or absf(reflected_blend.basis.z.angle_to(Vector3.BACK)-.175)>.001: failures+=1
	game.start_attack_plan(3,3,{"right":3},false)
	var actor:Node3D=game.players[2]
	actor.transform=square
	game.cpu_choice=2
	actor.transform=Transform3D(Basis(Vector3.UP,PI)*mirrored.basis,Vector3(2.,0.,0.))
	game.limit_defender_roots({2:square},1./60.)
	var yaw_step := actor.basis.z.angle_to(Vector3.BACK)
	var root_step := actor.position.length()
	print("FINAL DEFENSE STEP yaw ",rad_to_deg(yaw_step)," degrees, travel ",root_step," metres")
	if yaw_step>game.GymPaths.TURN_RATE/60.+.001 or root_step>game.FIRST_TOUCH_SPEED_LIMIT/60.+.001: failures+=1
	actor.transform=square
	actor.last_live_yaw=INF
	actor._process(1./60.)
	actor.transform=reflected_turn
	actor._process(1./60.)
	var after_mirror := actor.basis.z.normalized()
	if actor.basis.determinant()>=0. or absf(after_mirror.angle_to(Vector3.BACK)-actor.MAX_LIVE_TURN/60.)>.001: failures+=1
	actor.transform=Transform3D(Basis(Vector3.UP,atan2(after_mirror.x,after_mirror.z)),Vector3.ZERO)
	actor._process(1./60.)
	if actor.basis.determinant()<=0. or actor.basis.z.angle_to(after_mirror)>.001: failures+=1
	print("LIVE TURN LIMIT mirror entry degrees ",rad_to_deg(after_mirror.angle_to(Vector3.BACK))," exit delta ",rad_to_deg(actor.basis.z.angle_to(after_mirror)))
	return failures

func check_transition_movement(page: Control) -> int:
	var game = page.game
	var failures := 0
	game.start_attack_plan(3,1,{"left":2},true)
	var pin: int = game.feed_hitter
	var actor: Node3D = game.players[pin]
	var lane: Vector3 = game.attack_lane_for(pin)
	var staging: Vector3 = game.pin_staging(pin,lane)
	actor.position=lane
	actor.rotation.y=0.
	var back_steps := 0
	for tick in 30:
		game.match_clock+=1./60.
		game.peel_cpu_off_net(pin,staging,1./60.)
		if actor.animator.current_animation in ["base/Walk","volleyball/slow_jog"]: back_steps+=1
	var retreat := lane.z-actor.position.z
	if back_steps<8 or retreat<.7: failures+=1
	var sprints := 0
	for side in 2:
		game.start_attack_plan(3,1,{"left":2},true)
		var slots: PackedInt32Array = game.lineup_roles[side]
		var passer: int = game.first_on(side)+slots.find(3)
		var setter: int = game.first_on(side)+slots.find(0)
		var runner: Node3D = game.players[setter]
		runner.position=Vector3(-2.,.04,-2.)
		runner.rotation.y=atan2(3.,1.8)
		var frame: Node3D = game.frames[side]
		game.phase=game.Phase.LIVE
		game.possession_team=side
		game.touches=1
		game.launch(frame.to_global(Vector3(1.,3.,-.2)),Vector3.UP*4.,"pass",passer)
		var saw_run := false
		for tick in 25:
			game.tick_match(1./60.,page.ground)
			if runner.animator.current_animation==runner.animation_slots["run"]: saw_run=true
		sprints+=int(saw_run)
	if sprints!=2: failures+=1
	var block = preload("res://scripts/match_block.gd").new()
	var incoming:=Vector3(3.,-7.,-25.)
	var touch: Dictionary = block.block_rebound({"arm":false,"normal":Vector3.FORWARD,"point":Vector3(0,2.7,game.Net.NET_Z)},incoming,-1.)
	var expert: Vector3 = game.Block.block_exit_velocity(Vector3.UP,incoming,100.)
	var firm: Vector3 = game.Block.block_exit_velocity(Vector3.DOWN,incoming,0.)
	if not is_equal_approx(Vector3(touch.velocity).length(),incoming.length()*.15) or not is_equal_approx(expert.length(),incoming.length()*.10) or not is_equal_approx(firm.length(),incoming.length()*.50): failures+=1
	var idle_yaw: float = game.defensive_ready_yaw(Vector3(.01,1.,-.02),.27)
	if not is_equal_approx(idle_yaw,.27) or absf(game.defensive_ready_yaw(Vector3(1.,1.,-2.),0.))>.62: failures+=1
	print("TRANSITION MOVEMENT failures ",failures," backpedal frames ",back_steps," retreat metres ",retreat," setters sprinting ",sprints," block speed ratio ",Vector3(touch.velocity).length()/incoming.length())
	return failures

func check_long_zone_four_outlet(page: Control) -> int:
	var game = page.game
	var failures := 0
	for variant in 3:
		seed(1820)
		game.start_attack_plan(3,3,{"right":3},false)
		var hitter := 0
		var setter: int = game.lineup_roles[0].find(0)
		var runner: Node3D = game.players[hitter]
		runner.position=Vector3(5.4,.04,.35) if variant==1 else Vector3(5.22,.04,.65)
		runner.rotation.y=0.
		game.serve.moved_after_contact=true
		game.court_velocities[hitter]=Vector3(.6,0.,-1.10)
		game.movement_times[hitter]=game.match_clock
		game.phase=game.Phase.LIVE
		game.possession_team=0
		game.touches=2
		var driver: Node3D = game.attackers[0]
		game.size_attack_jump(driver,hitter)
		game.last_set_apex=5.6648
		game.actual_tempo=3
		var point := Vector3(1.469,1.65,-.128)
		var pin := Vector3(3.45 if variant==2 else 3.7469,.065,3.1891)
		var motion: Vector3 = driver.set_toward_pin(point,pin,game.last_set_apex,driver.set_contact_height(game.last_set_apex))
		game.launch(point,motion,"set",setter,0.,hitter,pin)
		var first_forward := INF
		var struck := false
		var clear := false
		for tick in 150:
			var depth := runner.position.z
			var flight: int = game.flight_number
			game.tick_match(1./60.,page.ground)
			if runner.position.z-depth>.030 and not is_finite(first_forward): first_forward=game.elapsed
			if game.flight_number!=flight and game.flight_kind=="spike" and game.last_player==hitter:
				struck=driver.strike_sample.get("part",-1)==0
				clear=game.net_hit.is_empty() and game.velocity.z>0.
				break
			if game.phase==game.Phase.DEAD: break
		print("ZONE FOUR OUTLET ",variant," forward at ",first_forward," palm ",struck," clear ",clear)
		if first_forward>.50 or not struck or not clear: failures+=1
	return failures

func check_grounded_middle_cross_body(page: Control) -> int:
	var g = page.game
	g.lab_incidents=false
	seed(509)
	g.start_attack_plan(3,1,{"middle":1},false)
	var hitter: int = g.feed_hitter
	var side := 1
	var setter: int = g.first_on(side)+g.lineup_roles[side].find(0)
	var runner: Node3D=g.players[hitter]
	var frame: Node3D=g.frames[side]
	runner.position=Vector3(1.235971,.04,.925156)
	runner.rotation.y = -.965765
	runner.set_animation_mirror(false)
	runner.stamina.value = runner.stamina.capacity()*.976792
	g.serve.moved_after_contact=true
	g.phase=g.Phase.LIVE
	g.possession_team=side
	g.touches=2
	g.last_set_apex=3.784594
	g.actual_tempo=1
	var driver: Node3D=g.attackers[side]
	g.size_attack_jump(driver,hitter)
	var point := Vector3(-.692842,2.892026,.135825)
	var pin := Vector3(1.614398,.065,1.631703)
	var motion:=Vector3(3.108759,sqrt(2.*9.81*(g.last_set_apex-point.y)),2.015533)
	g.launch(frame.to_global(point),frame.global_basis*motion,"set",setter,0.,hitter,frame.to_global(pin))
	driver.swing_aim=Vector3(-4.58,.145,12.35)
	driver.shot_plan="Hard driven"
	for tick in 150:
		g.tick_match(1./60.,page.ground)
		if g.flight_kind=="spike" and g.last_player==hitter:
			var palm: bool = driver.strike_sample.get("part",-1)==0
			var clears: bool = g.CpuShots.clears_tape(frame.to_local(g.origin),frame.global_basis.inverse()*g.velocity,g.Flight.spike_gravity(g.spin))
			print("REPORTED MIDDLE ",g.attack_decision.replace("\n"," | ")," root ",runner.position," plant ",driver.planned_attack_plant," ball ",frame.to_local(g.origin)," hand ",driver.strike_sample.part," palm ",palm," clears ",clears)
			return int(not (palm and clears))
		if g.phase==g.Phase.DEAD: break
	print("REPORTED MIDDLE missed")
	return 1

func check_deep_right_outlet(page: Control) -> int:
	var game = page.game
	seed(504)
	game.start_attack_plan(3,1,{"middle":1},false)
	var hitter: int = game.lineup_roles[0].find(3)
	var setter: int = game.lineup_roles[0].find(0)
	var runner: Node3D = game.players[hitter]
	runner.handedness = "Right"
	runner.set_animation_mirror(false)
	# Replay #504: right-side transition set from a dig off the net.
	runner.position = Vector3(-4.15485,.04,-1.15430)
	runner.rotation.y = 0.
	game.serve.moved_after_contact = true
	game.phase = game.Phase.LIVE
	game.possession_team = 0
	game.touches = 2
	game.actual_tempo = 3
	game.last_set_apex = 5.451176
	var driver: Node3D = game.attackers[0]
	game.size_attack_jump(driver,hitter)
	var release := Vector3(-3.426666,2.183058,-.248142)
	var pin := Vector3(-4.251016,.065,1.827647)
	var motion: Vector3 = driver.set_toward_pin(release,pin,game.last_set_apex,driver.set_contact_height(game.last_set_apex))
	game.launch(release,motion,"set",setter,0.,hitter,pin)
	for tick in 124:
		game.tick_match(1./60.,page.ground)
		if game.flight_kind == "spike" and game.last_player == hitter:
			var palm: bool = driver.strike_sample.get("part",-1) == 0
			var clears: bool = game.CpuShots.clears_tape(game.origin,game.velocity,game.Flight.spike_gravity(game.spin))
			print("DEEP RIGHT OUTLET palm ",palm," clears ",clears)
			return int(not (palm and clears))
		if game.phase == game.Phase.DEAD: break
	print("DEEP RIGHT OUTLET missed")
	return 1

func check_diving_outlet_flight(page: Control) -> int:
	var game = page.game
	var failures := 0
	for variant in 2:
		seed(1845+variant)
		game.start_attack_plan(3,3,{"left":2},false)
		var hitter := 0
		var setter: int = game.lineup_roles[0].find(0)
		var runner: Node3D = game.players[hitter]
		runner.position=Vector3(5.12,.04,.55)
		runner.rotation.y=0.
		game.serve.moved_after_contact=true
		game.phase=game.Phase.LIVE
		game.possession_team=0
		game.touches=2
		var driver: Node3D = game.attackers[0]
		game.size_attack_jump(driver,hitter)
		game.last_set_apex=5.35
		game.actual_tempo=2
		var point := Vector3(1.42,.54,-.12) if variant==0 else Vector3(.55,.60,2.15)
		var pin := Vector3(3.80,.065,game.Net.NET_Z-.85)
		var motion: Vector3 = driver.set_toward_pin(point,pin,game.last_set_apex,driver.set_contact_height(game.last_set_apex))
		game.launch(point,motion,"set",setter,0.,hitter,pin,Vector3.INF,Vector3.INF,false,true)
		var cleared := false
		var palm := false
		var speed := 0.
		for tick in 170:
			var flight: int = game.flight_number
			game.tick_match(1./60.,page.ground)
			if game.flight_number!=flight and game.flight_kind=="spike" and game.last_player==hitter:
				palm=driver.strike_sample.get("part",-1)==0
				speed=game.velocity.length()*3.6
				cleared=game.CpuShots.clears_tape(game.origin,game.velocity,game.Flight.spike_gravity(game.spin))
				break
			if game.phase==game.Phase.DEAD: break
		print("DIVING OUTLET ",variant," roll ",driver.shot_plan," palm ",palm," speed ",speed," clears ",cleared," contact ",game.attack_decision.replace("\n"," "))
		if not palm or not cleared or driver.shot_plan!="Roll shot": failures+=1
	return failures

func check_opposite_runway(game:Node3D) -> int:
	var failures := 0
	for rotation in [1,3,5]:
		var route := "left" if rotation==1 else "right"
		game.start_attack_plan(3,rotation,{route:2},true)
		var hitter: int = game.feed_hitter
		if game.lineup_role(hitter)!=3:
			failures+=1
			continue
		var old_hand: String = game.players[hitter].handedness
		for hand in ["Left","Right"]:
			game.players[hitter].handedness=hand
			var lane: Vector3 = game.attack_lane_for(hitter)
			for fast in [false,true]:
				var stage: Vector3 = game.pin_staging(hitter,lane,fast)
				var entry := lane-stage
				var runway := entry.slide(Vector3.UP).length()
				if runway<2.4 or runway>3.001: failures+=1
				if rotation==3 and stage.z>=game.Net.NET_Z-3.: failures+=1
				if game.diagonal_pin_entry(hitter,lane):
					if absf(absf(entry.x)-entry.z)>.001: failures+=1
					if absf(stage.x)<=game.CourtDimensions.HALF_WIDTH: failures+=1
				print("OPPOSITE ",rotation," ",hand," fast ",fast," runway ",runway)
		game.players[hitter].handedness=old_hand
	return failures

func check_cpu_c_ball(page:Control) -> int:
	var game = page.game
	var failures := 0
	for tempo in [2,3]:
		seed(1820)
		game.start_attack_plan(3,3,{"right":tempo},tempo==2)
		var hitter: int = game.feed_hitter
		var frame: Node3D = game.frames[1]
		var driver: Node3D = game.attackers[1]
		var contact := false
		var forward_metres := 0.
		var plant_z := -INF
		var legal_plant := true
		for sample in 580:
			var flight: int = game.flight_number
			game.tick_match(1./60.,page.ground)
			if game.flight_kind=="set" and driver.jump.active and driver.jump.elapsed<=driver.jump.load_duration():
				plant_z=game.players[hitter].position.z
				legal_plant=legal_plant and plant_z<game.Net.NET_Z-3.
				if driver.jump.load_duration()-driver.jump.elapsed<1./60.:
					var rig:Skeleton3D=game.players[hitter].skeleton
					for foot in ["ball_l","ball_r"]:
						var toe:=frame.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone(foot)).origin))
						legal_plant=legal_plant and toe.z<game.Net.NET_Z-3.
			if flight!=game.flight_number and game.flight_kind=="spike" and game.last_player==hitter:
				var landing:Vector3=frame.to_local(game.path_point(game.duration))
				contact=driver.strike_sample.get("part",-1)==0 and game.net_hit.is_empty() and absf(landing.x)<4.5 and landing.z>game.Net.NET_Z and landing.z<13.
				print("C BALL landing ",landing," shot ",driver.shot_plan," contact part ",driver.strike_sample.get("part",-1))
				forward_metres=game.players[hitter].position.z-plant_z
				var saved:Dictionary=game.replay.current.back()
				game.replay.toggle(game,true,[saved,saved] as Array[Dictionary])
				page.spike_hand_toggle.set_pressed_no_signal(true)
				page.update_spike_hand_hitboxes()
				if page.spike_hand_meshes.size()!=3 or not page.spike_hand_meshes[0].visible: failures+=1
				page.spike_hand_toggle.set_pressed_no_signal(false)
				page.update_spike_hand_hitboxes()
				game.replay.toggle(game,false)
				break
			if game.phase==game.Phase.DEAD: break
		if not (contact and legal_plant and forward_metres>=1.): failures+=1
		print("C BALL tempo ",tempo," deep palm ",contact," legal plant ",legal_plant," forward metres ",forward_metres)
	return failures

func _initialize() -> void:
	run.call_deferred()

func check_adaptive_floor_defense(page: Control) -> int:
	var game = page.game
	game.start_attack_plan(3,1,{"right":2},true)
	var hitter: int = game.feed_hitter
	var attack_side: int = game.team(hitter)
	var side := 1-attack_side
	var frame: Node3D = game.frames[side]
	var lane: Vector3 = game.attack_lane_for(hitter)
	var world_lane: Vector3 = game.frames[attack_side].to_global(lane)
	var attack_x := frame.to_local(world_lane).x
	# Repeated untouched crosscourt winner in the saved Lab session.
	var landing := Vector3(-4.35,.145,-4.10)
	var driver: Node3D = game.attackers[attack_side]
	var set_origin: Vector3 = game.frames[attack_side].to_global(Vector3(-1.4,2.1,3.10))
	var shifts: Array[Vector3] = []
	var saved_iq := {}
	for i in game.slots_for(side): saved_iq[i]=game.players[i].attributes["Volleyball IQ"]
	var block_shifts: Array[float] = []
	var support_samples: Array[Dictionary] = []
	var primary := -1
	var failures := 0
	for sample in 3:
		game.start_attack_plan(3,1,{"right":2},true,true)
		game.phase=game.Phase.LIVE
		game.expected_hitter=hitter
		game.flight_kind="set"
		game.origin=set_origin
		driver.rally_set_target=lane
		var start: Vector3 = game.frames[attack_side].to_global(Vector3(lane.x,3.8,lane.z))
		var goal := frame.to_global(landing if sample<2 else Vector3(3.2,.145,-3.85))
		var motion: Vector3 = (goal-start)/.7+Vector3.UP*.35*game.Flight.GRAVITY
		game.launch(start,motion,"spike",hitter,0.,-1,Vector3.ZERO,Vector3.DOWN*game.Flight.GRAVITY,Vector3.INF,true)
		game.elapsed=game.flight_end()
		game.check_floor(0.)
		# Read the same rotation even if the winning attack earned a side-out.
		game.setter_zones[attack_side]=1
		game.flight_kind="set"
		game.origin=set_origin
		var read: Vector3 = game.repeat_shot_read(side,hitter,attack_x)
		print("BACKCOURT LEARN sample ",sample," landing ",frame.to_local(game.bounce_origin)," read ",read," key ",game.released_coverage_key)
		if sample==0 and read!=Vector3.ZERO: failures+=1
		if sample>=1 and Vector2(read.x,read.z).distance_to(Vector2(landing.x,landing.z))>.04: failures+=1
		if sample>=1 and not is_equal_approx(read.y,.65): failures+=1
	var read: Vector3 = game.repeat_shot_read(side,hitter,attack_x)
	primary=game.back_row_cover_player(side,read)
	if primary<0: return failures+1
	var primary_home: Vector3 = game.formation_home(primary,true)
	var adjacent := primary_home+Vector3.LEFT*2.3
	var nearby: Vector3 = game.shift_backcourt_cover(-1,adjacent,read,primary)
	var radius: float = game.DEFENSE_ADJUSTMENT_RADIUS
	var weak := Vector3(read.x,.30,read.z)
	var weak_shift: Vector3 = game.shift_backcourt_cover(primary,primary_home,weak,primary)
	var full_shift: Vector3 = game.shift_backcourt_cover(primary,primary_home,read,primary)
	if full_shift.distance_to(primary_home)>radius+.001 or weak_shift.distance_to(primary_home)>=full_shift.distance_to(primary_home): failures+=1
	var far := primary_home+Vector3.LEFT*5.
	if nearby==adjacent or nearby.distance_to(adjacent)>radius+.001 or game.shift_backcourt_cover(-1,far,read,primary)!=far: failures+=1
	for iq in [-1,0,100]:
		game.start_attack_plan(3,1,{"right":2},true,true)
		game.phase=game.Phase.LIVE
		game.flight_kind="set"
		game.origin=set_origin
		game.receiving_team=attack_side
		game.expected_hitter=hitter
		driver.rally_set_target=lane
		driver.pin_arrival=3.
		var history: Dictionary = game.scouting.players
		var rotation_history: Dictionary = game.scouting.rotations
		if iq<0:
			game.scouting.players={}
			game.scouting.rotations={}
			game.scouting.coverage_cache.clear()
		for i in game.slots_for(side):
			game.players[i].attributes["Volleyball IQ"]=maxi(0,iq)
			game.players[i].position=game.formation_home(i,true)
		for step in 70: game.position_defense(1./60.)
		shifts.append(game.players[primary].position)
		var support_positions := {}
		for i in game.slots_for(side):
			if i!=primary and game.Formation.zone(game.lineup_role(i),game.setter_zones[side]) in [1,5,6]:
				support_positions[i]=game.players[i].position
		support_samples.append(support_positions)
		block_shifts.append(game.players[game.defender_assignment[side]].position.x)
		game.scouting.players=history
		game.scouting.rotations=rotation_history
		game.scouting.coverage_cache.clear()
	var change := shifts[0].distance_to(shifts[2])
	var low_change := shifts[0].distance_to(shifts[1])
	if change<.76 or change>radius+.02 or low_change>=change*.7 or shifts[2].distance_to(landing)>=shifts[0].distance_to(landing): failures+=1
	var cross_shade := signf(attack_x)*(block_shifts[0]-block_shifts[2])
	var low_shade := signf(attack_x)*(block_shifts[0]-block_shifts[1])
	var support_change := 0.
	for i in support_samples[0]:
		support_change=maxf(support_change,support_samples[0][i].distance_to(support_samples[2][i]))
	if cross_shade<.38 or low_shade>=cross_shade*.7 or support_change<.50 or support_change>radius+.02: failures+=1
	var old_sets: Dictionary=game.scouting.set_counts.duplicate(true)
	game.scouting.record_set(game.scouting_id(hitter),1,2,2)
	game.scouting.record_set(game.scouting_id(hitter),1,2,2)
	game.flight_number+=1
	var pre_read: bool=not game.forecast_pin(side,2).is_empty()
	var roles: Vector3i=game.pin_coverage_roles(side,attack_x)
	game.players[roles.x].attributes["Volleyball IQ"]=0
	game.flight_number+=1
	if not pre_read or not game.forecast_pin(side,2).is_empty(): failures+=1
	game.scouting.set_counts=old_sets
	for i in saved_iq: game.players[i].attributes["Volleyball IQ"]=saved_iq[i]
	var other: int = game.first_on(attack_side)+game.lineup_roles[attack_side].find(0)
	if game.repeat_shot_read(side,other,attack_x)!=Vector3.ZERO: failures+=1
	if game.repeat_shot_read(side,hitter,-attack_x)!=Vector3.ZERO: failures+=1
	game.reset_match()
	game.flight_kind="set"
	game.origin=set_origin
	if game.repeat_shot_read(side,hitter,attack_x)!=read: failures+=1
	game.origin=game.frames[attack_side].to_global(Vector3(0.,2.1,3.10))
	var nearby_read: Vector3=game.repeat_shot_read(side,hitter,attack_x)
	if nearby_read.y<=0. or nearby_read.y>=read.y or nearby_read.x!=read.x: failures+=1
	print("BACKCOURT ADJUSTMENT defender ",primary," floor IQ 0 / 100 ",low_change," / ",change,
		" m, support ",support_change," m, block IQ 0 / 100 ",low_shade," / ",cross_shade," m, early read ",pre_read," failures ",failures)
	return failures

func check_palm_following_set(game: Node3D) -> int:
	# The right-pin graze at 18:05:39 looked on time while the fitted pad moved with the set.
	var driver: Node3D=game.attackers[0]
	var restore: Array=[driver.personalized_contact,driver.clock,driver.pin_arrival,driver.stage_start,driver.swing_aim]
	driver.personalized_contact=true
	driver.clock=.24
	driver.pin_arrival=.20
	driver.stage_start=0.
	driver.swing_aim=Vector3(4.58,.145,6.35)
	var falling := Vector3(-.86,-5.03,1.54)
	var face := Vector3(.82,.48,.30).normalized()
	var sample := {
		"part":0,"point":Vector3(-4.07,2.69,3.18),"incoming":falling,
		"hand_velocity":falling+Vector3(.005,.012,-.003),"outward":face,"normal":face,
		"reach":Vector3(.4,.34,.3),
	}
	var held: bool=driver.accepts_swing_contact(sample)
	sample.hand_velocity=falling+face*4.
	var moved: bool=driver.accepts_swing_contact(sample)
	driver.personalized_contact=restore[0]
	driver.clock=restore[1]
	driver.pin_arrival=restore[2]
	driver.stage_start=restore[3]
	driver.swing_aim=restore[4]
	if held or not moved:
		printerr("Palm sweep must distinguish tracking the set from closing into it")
		return 1
	print("PASS matched palm and ball velocities reject a graze while closing impact still counts")
	return 0

func check_pin_exchange(game: Node3D) -> int:
	game.start_feed(1,1,1,true)
	var serving_p1:int=game.lineup_roles[0].find(1)
	var serving_opposite:int=game.lineup_roles[0].find(3)
	var receiving_p1:int=game.first_on(1)+game.lineup_roles[1].find(1)
	var receiving_opposite:int=game.first_on(1)+game.lineup_roles[1].find(3)
	game.phase=game.Phase.LIVE
	game.flight_kind="serve"
	game.receiving_team=1
	var original: Vector3=game.players[serving_opposite].position
	if not game.block_pin_switch_target(serving_opposite).is_finite(): return 1
	game.players[serving_opposite].position=game.formation_home(serving_opposite,true)
	if game.block_pin_switch_target(serving_opposite).is_finite(): return 1
	game.players[serving_opposite].position=original
	game.flight_kind="pass"
	if game.block_pin_switch_target(serving_opposite).is_finite(): return 1
	game.possession_team=0
	game.touches=0
	game.receiving_team=0
	if not game.can_touch(game.first_on(0)+game.lineup_roles[0].find(0)): return 1
	if not game.pending_pin_exchange.is_empty(): return 1
	for attacker:int in [serving_p1,serving_opposite,receiving_p1,receiving_opposite]:
		var lane:Vector3=game.attack_lane_for(attacker)
		var block:Vector3=game.formation_home(attacker,true)
		if signf(lane.x)!=signf(block.x): return 1
		var expected: String="left" if block.x>0. else "right"
		if game.attack_route_for(attacker)!=expected: return 1
	if game.attack_route_for(serving_p1)!="left" or game.attack_route_for(receiving_p1)!="right": return 1
	for watching in [false,true]:
		game.spectator=watching
		for server in 2:
			game.service_team=server
			game.setter_zones.assign([1,1])
			game.begin_point()
			for side in 2:
				for role in [1,3]:
					var index:int=game.first_on(side)+game.lineup_roles[side].find(role)
					var served:bool=side==server
					var left_pin:bool=(role==1)==served
					if game.pending_pin_exchange.has(index)!=served:
						print("Wrong opening exchange: ",[watching,server,side,role])
						return 1
					if (game.formation_home(index,true).x>0.)!=left_pin:
						print("Wrong block base: ",[watching,server,side,role])
						return 1
					game.phase=game.Phase.LIVE
					for possession in [1-server,server,1-server]:
						game.receiving_team=possession
						for flight in ["pass","set","attack"]:
							game.flight_kind=flight
							if game.attack_route_for(index)!=("left" if left_pin else "right") or (game.attack_lane_for(index).x>0.)!=left_pin:
								print("Wrong attack lane: ",[watching,server,side,role,flight])
								return 1
							if not served and game.block_pin_switch_target(index).is_finite(): return 1
	print("PASS setter-one pins keep the opening assignments through transition")
	return 0

func run() -> void:
	change_scene_to_file("res://scenes/block_defense_scenario.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	await physics_frame
	await process_frame
	var g=page.game
	if "--pin-exchange" in OS.get_cmdline_user_args():
		quit(check_pin_exchange(g))
		return
	if "--palm-drive" in OS.get_cmdline_user_args():
		quit(check_palm_following_set(g))
		return
	if "--pin-iq" in OS.get_cmdline_user_args():
		quit(check_tool_read(g))
		return
	if "--grounded-middle-contact" in OS.get_cmdline_user_args():
		quit(check_grounded_middle_cross_body(page))
		return
	if "--deep-c-outlet" in OS.get_cmdline_user_args():
		g.lab_incidents = false
		quit(check_deep_right_outlet(page))
		return
	var failures := check_pin_exchange(g)+check_palm_following_set(g)+check_deep_right_outlet(page)+check_authored_plant(g)+check_pin_carry(g)+check_slide_carry(g)+check_setter_dump(g)+check_diving_set_and_block_landing(g)+check_second_ball_takeover(g)+check_middle_glance(g)+check_pin_line_cover(g)+check_libero_cover_after_set(g)+check_seam_choices()+check_gym_wall_rebound(g)+check_highlight_replay(page)+check_tall_hitter_set(g)+check_pin_depth_reads()+check_pin_entry_angles(g)+check_block_fingers(g)+check_block_takeoff_squat(g)+check_single_block_crosscourt()+check_contact_pose_limits(g)+check_set_arrival(g)+check_lab_controls(page)+check_tool_read(g)
	for side in 2:
		g.start_feed(1,1,1,true)
		var setter:int=g.first_on(side)+g.lineup_roles[side].find(0)
		var libero:int=g.choose_setter(side,setter)
		var pin:int=g.first_on(side)+g.lineup_roles[side].find(g.role_for_route("left",1))
		var attacker:int=g.front_middle(1-side)
		g.phase=g.Phase.LIVE
		g.previous_attacker=attacker
		g.last_player=attacker
		g.possession_team=1-side
		g.touches=3
		if not g.can_touch(pin,true) or g.touches!=0: failures+=1
		g.last_player=pin
		if g.can_touch(attacker) or g.touches!=0: failures+=1
		g.flight_kind="block"
		var contact:Vector3=g.frames[side].to_global(Vector3(0.,1.2,0.))
		var goal:Vector3=g.frames[side].to_global(Vector3(0.,2.,2.))
		var motion:Vector3=(goal-contact)+Vector3.UP*.5*g.Flight.GRAVITY
		g.receive_contact(libero,contact,motion,0)
		if g.touches!=1 or g.flight_kind!="pass" or g.rally_setter!=setter or g.first_ball_source!="block": failures+=1
		g.players[pin].position=g.attack_lane_for(pin)-Vector3.BACK*1.7
		g.players[pin].rotation.y=0.
		for source:String in ["serve","free","block","spike"]:
			g.first_ball_source=source
			for tempo in [0,1]:
				var expected:int=tempo if source in ["serve","free"] else 2
				if g.pin_tempo(setter,pin,g.SETTER_BASE,tempo)!=expected or g.pin_tempo(libero,pin,g.SETTER_BASE,tempo)!=2: failures+=1
		g.first_ball_source="serve"
		g.players[pin].position=g.attack_lane_for(pin)
		if g.pin_tempo(setter,pin,g.SETTER_BASE,0)!=2: failures+=1
		if absf(g.pin_staging(pin,g.attack_lane_for(pin)).x)<=4.5: failures+=1
		for rotation in range(1,7):
			g.setter_zones[side]=rotation
			var opposite:int=g.first_on(side)+g.lineup_roles[side].find(3)
			var back:bool=g.Formation.zone(3,rotation) in [1,5,6]
			var c_lane:Vector3=g.attack_lane_for(opposite)
			if back and (not c_lane.is_finite() or c_lane.x>=-3. or absf(c_lane.z-(g.Net.NET_Z-2.12))>.01): failures+=1
	var setter_meet:=Vector3(.12,2.8,1.55)
	var quick:Vector3=g.setter_relative_quick(setter_meet,false)
	var slide:Vector3=g.setter_relative_quick(setter_meet,true)
	if not is_equal_approx(quick.x-setter_meet.x,1.) or not is_equal_approx(slide.x-setter_meet.x,2.3) or quick.z>=2.6: failures+=1
	var field:=LineEdit.new()
	field.text="1a2.5"
	field.caret_column=field.text.length()
	page.player_panel.filter_number(field.text,field,true,false)
	if field.text!="12.5" or field.caret_column!=4: failures+=1
	page.player_panel.filter_number(field.text,field,false,false)
	if field.text!="125": failures+=1
	field.free()
	failures += check_high_backset_shots()+check_defense_reflexes(g)+check_emergency_setter(g)+check_transition_movement(page)
	failures += check_backup_set_contacts(page)+check_c_passer_retreat(page)+check_long_zone_four_outlet(page)+check_diving_outlet_flight(page)
	failures += check_first_touch_facing(page)
	print("CONTACT RULES failures ",failures)
	for lane:String in ["left","middle","right"]:
		var hits:=0
		var clears:=0
		var hard:=0
		var worst_turn:=0.
		var speeds:=[]
		var ground_times: Array[float] = []
		for rep in 8:
			seed(1820+rep)
			g.start_attack_plan(3,1,{lane:1 if lane=="middle" else 2},true)
			var id:int=g.feed_hitter
			var last_yaw:float=g.players[id].rotation.y
			var turn:=0.
			var started:=false
			var contacted:=false
			var recorded_plant := false
			for tick in 580:
				var flight:int=g.flight_number
				g.tick_match(1./60.,page.ground)
				var driver: Node3D = g.attackers[g.team(id)]
				if not recorded_plant and driver.enabled and driver.setter==g.players[id] and driver.jump.active:
					ground_times.append(driver.jump.load_duration())
					recorded_plant = true
				var y:float=g.players[id].rotation.y
				if g.players[id].position.y>g.PLAYER_GROUND_Y+.10:
					if started: turn+=absf(angle_difference(last_yaw,y))
					started=true
				elif started:
					worst_turn=maxf(worst_turn,rad_to_deg(turn))
					if contacted: break
					started=false
					turn=0.
				last_yaw=y
				if not contacted and flight!=g.flight_number and g.flight_kind=="spike" and g.last_player==id:
					contacted=true
					var local:Vector3=g.frames[1].global_basis.inverse()*g.velocity
					if lane=="middle" and local.z<=0.: failures+=1
					hits+=1
					if local.z>0. and g.net_hit.is_empty(): clears+=1
					if local.length()*3.6>=60.: hard+=1
					speeds.append(roundi(local.length()*3.6))
					var trace:Dictionary=g.replay.current.back().trace
					if trace.attack_decision.is_empty() or trace.set_decision.is_empty(): failures+=1
					if rep==0:
						var recorded:Dictionary=g.replay.current.back()
						g.replay.toggle(g,true,[recorded,recorded] as Array[Dictionary])
						var live:String=g.attack_decision
						g.attack_decision="later rally"
						page.running=true
						page.decision_toggle.set_pressed_no_signal(true)
						page.update_decision_label()
						if not page.decision_label.text.contains(trace.attack_decision) or page.decision_label.text.contains("later rally"): failures+=1
						g.attack_decision=live
						g.replay.toggle(g,false)
					print("SWING ",lane," ",rep," ",trace.attack_decision.replace("\n"," "), " yaw ",rad_to_deg(turn))
				if g.phase==g.Phase.DEAD and not started: break
			worst_turn=maxf(worst_turn,rad_to_deg(turn))
			await process_frame
		print("RALLY CHECK ",lane," hits ",hits,"/8 clean crossings ",clears," hard ",hard," speeds ",speeds," max air turn ",snappedf(worst_turn,.1))
		print("GROUND APPROACH ",lane," seconds ",ground_times)
		var minimum_crossings:=8 if lane=="left" else 5
		if hits!=8 or clears<minimum_crossings or hard<1 or worst_turn>(90. if lane=="middle" else 165.): failures+=1
	failures+=check_adaptive_floor_defense(page)
	failures+=check_opposite_runway(g)
	failures+=check_cpu_c_ball(page)
	print("TRANSITION CHECK failures ",failures)
	quit(1 if failures else 0)
