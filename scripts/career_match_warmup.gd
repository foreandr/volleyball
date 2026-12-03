extends RefCounted

const Coach := preload("res://scripts/tryout_coach.gd")
const Routes := preload("res://scripts/six_rotations.gd")
const TOSS_TIME := .65
const LANE_MARKS := [-1.4,1.0]

var match_view
var game
var toss := Coach.new()
var second_toss: RefCounted
var second: RefCounted
var coaches: Array[Node3D] = []
var team_coaches: Array[Array] = []
var reps: Array[Vector2i] = []
var attempt := 0
var age := 0.
var tossed := false
var passer := -1
var coin_age := -1.
var coin: MeshInstance3D
var opening_side := 0
var previous_report := true
var previous_waiting := false
var previous_spectator := false
var starter_profile: Dictionary = {}
var warmup_profile: Dictionary = {}
var station := Vector3.ZERO
var station_ring: MeshInstance3D
var user_claimed := false
var toss_delay := 0.
var team_attempts := [0,0]
var available_reserves := [[],[]]
var yielding_actor: Node3D
var yielding_target := Vector3.ZERO
var toss_requested := true
var line_targets := {}
var coach_targets := {}
var coach_receivers := {}
var next_idle_capture := 0.
var official_marks := {}
var coin_returning := false
var turn_side := -1
var fans := 0
var main_finished := false
var second_finished := false

func start(view: Control, skip: bool) -> void:
	match_view=view
	game=view.game
	previous_report=game.track_match_report
	previous_waiting=game.career_waiting_for_sub
	previous_spectator=game.spectator
	var rng := CareerSession.Season.random_for(str(CareerSession.season_fixture.get("id","scrimmage")).hash()+CareerSession.athlete_id.hash())
	opening_side=rng.randi_range(0,1)
	if skip:
		begin_coin()
		return
	game.track_match_report=false
	game.warmup_control=true
	warmup_profile=CareerSession.Season.match_profile(CareerSession.season_world(),"user")
	station_ring=MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius=.40
	ring.outer_radius=.46
	var ink := StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color("80e5cf")
	ring.material=ink
	station_ring.mesh=ring
	game.frames[0].add_child(station_ring)
	second_toss=Coach.new()
	second=preload("res://scripts/career_warmup_lane.gd").new()
	second.configure(view)
	# Reserves also take warm-up swings. Restore their starter before the toss.
	if previous_waiting:
		starter_profile=game.human.base_attributes.duplicate(true)
		game.human.apply_profile(view.exchange_profile)
		if game.controlled_identity in [2,5,6]:
			game.middle_profiles[0][game.controlled_identity]=view.exchange_profile
		game.career_waiting_for_sub=false
	for side in 2:
		var club: Dictionary=StorySession.offline_clubs[1-side if StorySession.offline_controller==1 else side]
		var pair := []
		for staff_role in ["Head coach","Assistant coach"]:
			var coach: Node3D=view.team_benches.actor(club.kit,true)
			coach.display_name=club.staff[staff_role].name
			coach.set_meta("bench_role",staff_role)
			coach.set_meta("warmup_team",side)
			coach.hide()
			pair.append(coach)
			game.replay_extras.append(coach)
		team_coaches.append(pair)
	game.replay_extras.append_array([second.setter,second.hitter,second.ball,station_ring])
	var user_role: int=game.lineup_role(0)
	var home_routes: Array[int]=[1,2,3,4,5]
	if user_role in [1,2,3,4,5] and not game.human_libero:
		home_routes.erase(user_role)
		home_routes.push_front(user_role)
	for role in home_routes: reps.append(Vector2i(0,role))
	for role in [1,2,3,4,5]: reps.append(Vector2i(1,role))
	for side in 2:
		var club: Dictionary=StorySession.offline_clubs[1-side if StorySession.offline_controller==1 else side]
		for player: Dictionary in club.reserves:
			if not str(player.get("scouting_id","")).begins_with("career:"): available_reserves[side].append(player)
		if side==0 and previous_waiting: available_reserves[side].append(starter_profile)
	prepare_rep()

func prepare_rep() -> void:
	second.clear_rep()
	yielding_actor=null
	var rep: Vector2i=reps[attempt]
	var before: Array[Vector3]=[]
	for actor: Node3D in game.players: before.append(actor.global_position)
	if turn_side!=rep.x:
		for coach in coaches: coach.hide()
		coaches.assign(team_coaches[rep.x])
		for i in coaches.size():
			coaches[i].global_position=game.frames[rep.x].to_global(Vector3(5.8+i*.81,.045,game.Net.NET_Z+2.55))
			coaches[i].show()
		turn_side=rep.x
	var user_position: Vector3=game.human.position
	for zone in [1,6,5,4,3,2]:
		if Routes.zone(rep.y,zone) in [2,3,4]:
			game.setter_zones[rep.x]=zone
			break
	game.begin_point()
	game.serve.ball.hide()
	game.serve.aim_ring.hide()
	for side in 2:
		stage_lines(side,side==rep.x)
	if not game.spectator:
		if game.human.attributes.get("scouting_id","")!=warmup_profile.scouting_id:
			game.human.apply_profile(warmup_profile)
		if attempt>0: game.human.position=user_position
	var primary_left := rep.y in [1,4]
	var center: Vector3=game.SETTER_BASE
	center.x=LANE_MARKS[1] if primary_left else LANE_MARKS[0]
	center.z=minf(game.Net.NET_Z-.85,center.z+.30)
	game.warmup_set_target=center
	var first: int=game.first_on(rep.x)
	game.warmup_setter=first+game.lineup_roles[rep.x].find(0)
	if game.is_human(game.warmup_setter):
		game.warmup_setter=first+game.lineup_roles[rep.x].find(5 if rep.y!=5 else 2)
	game.players[game.warmup_setter].position=center
	game.warmup_hitter=first+game.lineup_roles[rep.x].find(rep.y)
	game.warmup_route="left" if primary_left else ("right" if rep.y==3 else "middle")
	var alternate_role := (2 if attempt%2==0 else 3) if primary_left else 1
	if game.is_human(game.warmup_hitter):
		for index: int in game.slots_for(rep.x):
			if index!=0 and index!=game.warmup_setter and game.lineup_role(index)!=alternate_role and game.active_identities.get(index,-1)!=6:
				game.warmup_hitter=index
				break
	passer=game.warmup_hitter
	if rep.y in [2,3,5]:
		for index: int in game.slots_for(rep.x):
			if index!=game.warmup_setter and not game.is_human(index) and game.active_identities.get(index,-1)==6:
				passer=index
				break
	var receiver: Node3D=game.players[passer]
	var lane: Vector3=game.attack_lane_for(game.warmup_hitter)
	if lane.is_finite():
		var hitter: Node3D=game.players[game.warmup_hitter]
		hitter.position=Vector3(lane.x,game.PLAYER_GROUND_Y,lane.z-2.)
	station=Vector3(lane.x,game.PLAYER_GROUND_Y,1.35)
	station_ring.position=Vector3(station.x,.027,station.z)
	station_ring.visible=rep.x==0 and not game.spectator
	if attempt==0 and not game.spectator: game.human.position=station
	if passer!=game.warmup_hitter: receiver.position=Vector3(center.x+1.4,game.PLAYER_GROUND_Y,1.5)
	game.warmup_receiver=passer
	game.warmup_result.clear()
	age=0.
	tossed=false
	user_claimed=false
	toss_delay=1.1 if rep.x==0 and not game.spectator else 0.
	main_finished=false
	second_finished=false
	var alternate: Node3D=game.players[first+game.lineup_roles[rep.x].find(alternate_role)]
	if game.is_human(first+game.lineup_roles[rep.x].find(alternate_role)) or alternate==game.players[game.warmup_setter]:
		for index: int in game.slots_for(rep.x):
			if index!=0 and index!=game.warmup_setter and index!=game.warmup_hitter and index!=passer:
				alternate=game.players[index]
				break
	var alternate_passer := alternate
	if primary_left:
		for index: int in game.slots_for(rep.x):
			if game.active_identities.get(index,-1)==6 and not game.is_human(index) and index!=game.warmup_hitter and index!=game.warmup_setter:
				alternate_passer=game.players[index]
				break
	var second_x: float=LANE_MARKS[0] if primary_left else LANE_MARKS[1]
	var second_pin := -.48 if alternate_role==2 else (-3.65 if alternate_role==3 else 3.65)
	var club: Dictionary=StorySession.offline_clubs[1-rep.x if StorySession.offline_controller==1 else rep.x]
	var reserve_setter: Dictionary=club.reserves[0]
	for reserve: Dictionary in club.reserves:
		if reserve.get("position","")=="Setter":
			reserve_setter=reserve
			break
	var reserve_queue: Array=available_reserves[rep.x]
	var queue_index: int=team_attempts[rep.x]
	var reserve_hitter: Dictionary=reserve_queue[queue_index] if queue_index<reserve_queue.size() else {}
	if reserve_hitter==reserve_setter:
		reserve_setter=game.players[game.warmup_setter].base_attributes
	second.prepare(rep.x,alternate,alternate_passer,reserve_setter,second_x,alternate_role==2,second_pin,reserve_hitter)
	team_attempts[rep.x]+=1
	place_coach(coaches[0],rep.x,center.x,receiver)
	place_coach(coaches[1],rep.x,second_x,second.passer)
	line_targets.clear()
	if attempt>0:
		for i in game.players.size():
			if game.is_human(i) or not game.players[i].visible: continue
			line_targets[game.players[i]]=game.players[i].global_position
			game.players[i].global_position=before[i]
	# Read the next request before starting the toss animation.
	if rep.x==0 and toss_requested: claim_rep(false)
	update_banner()
	match_view.banner.show()

func update_banner() -> void:
	var side: int=reps[attempt].x
	if side!=0 or not game.is_human(0):
		match_view.banner.text="Warm-up  ·  %s"%game.side_names[side]
	elif not tossed and not user_claimed:
		var request: String = "Your toss is queued" if toss_requested else match_view.Xbox.hint("Press A for the next toss","Press Space for the next toss")
		match_view.banner.text="Warm-up  ·  "+request
	elif game.flight_kind=="pass" or game.flight_kind=="set":
		match_view.banner.text=match_view.Xbox.hint("Hold X, Y or B to hit","Hold J, I or L to hit")
	else:
		match_view.banner.text="Warm-up  ·  "+game.side_names[side]

func request_toss() -> bool:
	if coin_age>=0. or reps[attempt].x!=0 or not game.is_human(0): return false
	if user_claimed and tossed and game.phase==game.Phase.LIVE and game.flight_kind!="spike": return false
	if not tossed and claim_rep(false): return true
	toss_requested=true
	if attempt+1>=reps.size() or reps[attempt+1].x!=0:
		reps.insert(attempt+1,reps[attempt])
	update_banner()
	return true

func claim_rep(require_marker: bool) -> bool:
	if tossed or reps[attempt].x!=0 or not game.is_human(0): return false
	var position: Vector3=game.human.position
	if require_marker and position.distance_to(station)>.82: return false
	if absf(position.x)>5.2 or position.z< -4.: return false
	if user_claimed: return true
	yielding_actor=game.players[game.warmup_hitter]
	line_targets.erase(yielding_actor)
	yielding_target=game.frames[0].to_global(Vector3(station.x+signf(station.x)*.88,game.PLAYER_GROUND_Y,station.z-1.25))
	game.warmup_hitter=0
	game.warmup_receiver=0
	passer=0
	user_claimed=true
	toss_requested=false
	place_coach(coaches[0],0,game.warmup_set_target.x,game.human)
	return true

func move_between_contacts(delta: float) -> void:
	if not game.is_human(0): return
	var controls: RefCounted=match_view.ground
	controls.read_pace_input()
	var input: Vector2=controls.movement_input()
	if input.is_zero_approx() and toss_requested and not tossed and turn_side==0 and (
			absf(game.human.position.x)>5.2 or game.human.position.z< -4.):
		var target: Vector3=game.frames[0].to_global(station)
		match_view.team_benches.walk_exchange(game.human,target,delta)
		return
	controls.move_player(input,delta,false,Vector3.INF,1.,0.,false,3.42)

func place_coach(coach: Node3D, side: int, lane: float, receiver: Node3D) -> void:
	coach_targets[coach]=game.frames[side].to_global(Vector3(lane,.045,game.Net.NET_Z+1.6))
	coach_receivers[coach]=receiver
	coach.animator.pause()

func walk_to_marks(delta: float) -> bool:
	for marks in [line_targets,coach_targets]:
		for actor: Node3D in marks.keys():
			var target: Vector3=marks[actor]
			if actor.global_position.distance_to(target)<=delta*3.8+.045:
				actor.global_position=target
				actor.reset_ready_idle()
				if actor in coaches:
					var receiver: Node3D=coach_receivers[actor]
					var facing: Vector3=receiver.global_position-actor.global_position
					actor.rotation.y=atan2(facing.x,facing.z)
					actor.animator.pause()
				marks.erase(actor)
			else:
				match_view.team_benches.walk_exchange(actor,target,delta)
	return not line_targets.is_empty() or not coach_targets.is_empty()

func record_between_touches(delta: float) -> void:
	game.match_clock+=delta
	if game.match_clock>=next_idle_capture:
		game.replay.record(game)
		next_idle_capture=game.match_clock+1./30.

func stage_lines(side: int, attacking: bool) -> void:
	for index: int in game.slots_for(side):
		var role: int=game.lineup_role(index)
		var actor: Node3D=game.players[index]
		if not attacking:
			actor.position=Vector3(-3.0+role*1.15,game.PLAYER_GROUND_Y,-5.75)
			continue
		var spot := Vector2.ZERO
		if game.active_identities.get(index,-1)==6:
			spot=Vector2(LANE_MARKS[side]+1.4,1.5)
		else:
			match role:
				0: spot=Vector2(LANE_MARKS[side],3.10)
				1: spot=Vector2(3.95,.6)
				4: spot=Vector2(4.35,-.6)
				2: spot=Vector2(.40,.65)
				5: spot=Vector2(.46,-.55)
				3: spot=Vector2(-4.05,.60)
		actor.position=Vector3(spot.x,game.PLAYER_GROUND_Y,spot.y)

func advance(delta: float) -> bool:
	if coin_age>=0.:
		record_between_touches(delta)
		if coin_age==0. and walk_to_marks(delta): return true
		coin_age+=delta
		var toss_age:=clampf(coin_age-.18,0.,.88)
		coin.visible=coin_age>=.18 and not coin_returning
		coin.position.y=1.22+sin(PI*toss_age/.88)*.92
		coin.rotation.x=10.*toss_age
		if coin_age>=1.06:
			var call: String="Heads" if opening_side==0 else "Tails"
			match_view.banner.text="%s  ·  %s serves first"%[call,game.side_names[opening_side]]
		if coin_age<2.2: return true
		if not coin_returning:
			coin_returning=true
			line_targets=official_marks
		if walk_to_marks(delta): return true
		coin.queue_free()
		game.replay_extras.clear()
		for pair in team_coaches:
			for coach in pair: coach.queue_free()
		if second: second.close()
		if is_instance_valid(station_ring): station_ring.queue_free()
		game.begin_point()
		game.replay.reset()
		return false
	update_banner()
	if not tossed or main_finished: move_between_contacts(delta)
	if not tossed and walk_to_marks(delta):
		record_between_touches(delta)
		return true
	age+=delta
	if not tossed and toss_requested and not user_claimed and turn_side==0:
		if not claim_rep(false) and age<6.:
			record_between_touches(delta)
			return true
	if is_instance_valid(yielding_actor) and match_view.team_benches.walk_exchange(yielding_actor,yielding_target,delta):
		yielding_actor=null
	if not tossed and age>=toss_delay and not user_claimed: claim_rep(true)
	if not second_finished: second_finished=not second.advance(delta,coaches[1],second_toss)
	if not tossed:
		var coach:=coaches[0]
		var point := toss.toss(coach,clampf((age-toss_delay)/TOSS_TIME,0.,1.))
		game.ball.global_position=point
		game.ball.show()
		if age<toss_delay+TOSS_TIME:
			record_between_touches(delta)
			return true
		station_ring.hide()
		var receiver: Vector3=game.players[passer].global_position
		var platform_lead := (point-receiver).slide(Vector3.UP).normalized()*.38
		var target := receiver+platform_lead+Vector3.UP*1.12
		var rise := sqrt(2.*game.Flight.GRAVITY*maxf(.15,3.85-point.y))
		var flight: float=(rise+sqrt(rise*rise+2.*game.Flight.GRAVITY*(point.y-target.y)))/game.Flight.GRAVITY
		var motion := (target-point)/flight
		motion.y=rise
		game.phase=game.Phase.LIVE
		game.launch(point,motion,"free",game.first_on(1-reps[attempt].x))
		if user_claimed and match_view.warmup_pass_held():
			game.manual.reception.button(true,game)
			game.manual.owners[JOY_BUTTON_A]="receive"
		tossed=true
		return true
	if not main_finished: game.tick_match(delta,match_view.ground)
	else: record_between_touches(delta)
	if not main_finished and game.phase==game.Phase.DEAD and game.dead_age>=.8:
		main_finished=true
		var result: Dictionary=game.warmup_result
		if result.get("highlight","")=="Bounce":
			match_view.warmup_cheer()
			if int(result.hitter)==0 and game.career_player_id(0)=="user":
				fans+=2
				match_view.show_fan_gain(2)
	if (main_finished and second_finished) or age>=10.:
		attempt+=1
		if attempt>=reps.size(): begin_coin()
		else: prepare_rep()
	return true

func begin_coin() -> void:
	if coin_age>=0.: return
	var warmup_frames: Array[Dictionary]=game.replay.recent_through_now(game)
	var previous_positions: Array[Vector3]=[]
	for actor: Node3D in game.players: previous_positions.append(actor.global_position)
	for coach in coaches: coach.hide()
	coach_targets.clear()
	toss.dispose()
	if second:
		second.clear_rep()
		for node: Node3D in [second.hitter,second.setter,second.ball]: node.hide()
		second_toss.dispose()
	if previous_waiting and not starter_profile.is_empty():
		game.human.apply_profile(starter_profile)
		if game.controlled_identity in [2,5,6]:
			game.middle_profiles[0][game.controlled_identity]=starter_profile
	game.career_waiting_for_sub=previous_waiting
	game.spectator=previous_spectator
	game.warmup_hitter=-1
	game.warmup_receiver=-1
	game.warmup_setter=-1
	game.warmup_route=""
	game.warmup_control=false
	if game.controlled_identity in [2,5,6] and game.active_identities.has(0):
		var identity: int=game.active_identities[0]
		game.human.apply_profile(game.middle_profiles[0][identity])
	if is_instance_valid(station_ring): station_ring.hide()
	game.warmup_set_target=Vector3.INF
	game.track_match_report=previous_report
	game.opening_service_team=opening_side
	game.reset_match()
	game.replay.previous=warmup_frames
	line_targets.clear()
	for i in game.players.size():
		var actor: Node3D=game.players[i]
		line_targets[actor]=actor.global_position
		if not team_coaches.is_empty(): actor.global_position=previous_positions[i]
	for player in game.players: player.stamina.restore_full()
	for reserves in game.middle_stamina:
		for stamina in reserves.values(): stamina.restore_full()
	game.ball.hide()
	game.serve.ball.hide()
	game.serve.aim_ring.hide()
	official_marks=line_targets.duplicate()
	for side in 2:
		var captain: Node3D=game.players[game.first_on(side)+game.lineup_roles[side].find(0)]
		var target: Vector3=game.frames[side].to_global(Vector3(0.,game.PLAYER_GROUND_Y,game.Net.NET_Z-.72))
		line_targets[captain]=target
	var mesh := CylinderMesh.new()
	mesh.top_radius=.075
	mesh.bottom_radius=.075
	mesh.height=.016
	var gold := StandardMaterial3D.new()
	gold.albedo_color=Color("e8b653")
	gold.metallic=.55
	mesh.material=gold
	coin=MeshInstance3D.new()
	coin.mesh=mesh
	match_view.world.add_child(coin)
	game.replay_extras.append(coin)
	coin.position=Vector3(0.,1.6,game.Net.NET_Z)
	coin.hide()
	match_view.banner.text="Coin toss"
	match_view.banner.show()
	match_view.set_warmup_skip_visible(false)
	coin_age=0.

func close() -> void:
	if coin_age<0.:
		toss.dispose()
		if second:
			second.close()
			second_toss.dispose()
