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
var fans := 0
var captains: Array[Node3D] = []
var captain_starts: Array[Vector3] = []
var captain_targets: Array[Vector3] = []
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
		var coach: Node3D = view.team_benches.actor(view.game.players[game.first_on(side)].team_color,true)
		coach.set_meta("bench_role","Warm-up coach")
		coach.global_position=game.frames[side].to_global(Vector3(LANE_MARKS[side],.045,game.Net.NET_Z+1.6))
		coaches.append(coach)
	var user_role: int=game.lineup_role(0)
	var home_routes: Array[int]=[1,2,3]
	if user_role in [1,2,3,4,5] and not game.human_libero:
		home_routes.erase(1 if user_role==4 else (2 if user_role==5 else user_role))
		home_routes.push_front(user_role)
	for role in home_routes: reps.append(Vector2i(0,role))
	if user_role in [1,2,3,4,5] and not game.human_libero:
		reps.append(Vector2i(0,user_role))
	for role in [1,2,3]: reps.append(Vector2i(1,role))
	prepare_rep()

func prepare_rep() -> void:
	second.clear_rep()
	var rep: Vector2i=reps[attempt]
	if rep.x==1: game.spectator=true
	for zone in [1,6,5,4,3,2]:
		if Routes.zone(rep.y,zone) in [2,3,4]:
			game.setter_zones[rep.x]=zone
			break
	game.begin_point()
	game.serve.ball.hide()
	game.serve.aim_ring.hide()
	for side in 2:
		stage_lines(side,side==rep.x)
	var primary_left := rep.y in [1,4]
	var center: Vector3=game.SETTER_BASE
	center.x=LANE_MARKS[1] if primary_left else LANE_MARKS[0]
	center.z=minf(game.Net.NET_Z-.85,center.z+.30)
	game.warmup_set_target=center
	var first: int=game.first_on(rep.x)
	game.players[first+game.lineup_roles[rep.x].find(0)].position=center
	game.warmup_hitter=first+game.lineup_roles[rep.x].find(rep.y)
	passer=game.warmup_hitter
	if rep.y in [2,3,5]:
		for index: int in game.slots_for(rep.x):
			if game.active_identities.get(index,-1)==6:
				passer=index
				break
	var receiver: Node3D=game.players[passer]
	var lane: Vector3=game.attack_lane_for(game.warmup_hitter)
	if lane.is_finite():
		var hitter: Node3D=game.players[game.warmup_hitter]
		hitter.position=Vector3(lane.x,game.PLAYER_GROUND_Y,lane.z-2.)
	if passer!=game.warmup_hitter: receiver.position=Vector3(center.x+1.4,game.PLAYER_GROUND_Y,1.5)
	game.warmup_receiver=passer
	game.warmup_result.clear()
	age=0.
	tossed=false
	main_finished=false
	second_finished=false
	var alternate_role := (2 if attempt%2==0 else 3) if primary_left else 1
	var alternate: Node3D=game.players[first+game.lineup_roles[rep.x].find(alternate_role)]
	var alternate_passer := alternate
	if primary_left:
		for index: int in game.slots_for(rep.x):
			if game.active_identities.get(index,-1)==6 and index!=game.warmup_hitter:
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
	second.prepare(rep.x,alternate,alternate_passer,reserve_setter,second_x,alternate_role==2,second_pin)
	place_coach(coaches[0],rep.x,center.x,receiver)
	place_coach(coaches[1],rep.x,second_x,second.passer)
	match_view.banner.text="Warm-up  ·  %s"%game.side_names[rep.x]
	match_view.banner.show()

func place_coach(coach: Node3D, side: int, lane: float, receiver: Node3D) -> void:
	coach.global_position=game.frames[side].to_global(Vector3(lane,.045,game.Net.NET_Z+1.6))
	coach.rotation.y=atan2(receiver.global_position.x-coach.global_position.x,receiver.global_position.z-coach.global_position.z)
	coach.animator.pause()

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
		var before := coin_age
		coin_age+=delta
		for i in captains.size():
			var progress:=smoothstep(0.,1.1,coin_age)
			captains[i].global_position=captain_starts[i].lerp(captain_targets[i],progress)
			if before<1.1 and coin_age>=1.1: captains[i].reset_ready_idle()
			if coin_age<1.1: captains[i].animator.advance(delta)
		var toss_age:=clampf(coin_age-1.1,0.,.88)
		coin.visible=coin_age>=1.1
		coin.position.y=1.22+sin(PI*toss_age/.88)*.92
		coin.rotation.x=10.*toss_age
		if coin_age>=1.98:
			var call: String="Heads" if opening_side==0 else "Tails"
			match_view.banner.text="%s  ·  %s serves first"%[call,game.side_names[opening_side]]
		if coin_age<3.15: return true
		coin.queue_free()
		game.begin_point()
		return false
	age+=delta
	if not second_finished: second_finished=not second.advance(delta,coaches[1],second_toss)
	if not tossed:
		var coach:=coaches[0]
		var point := toss.toss(coach,clampf(age/TOSS_TIME,0.,1.))
		game.ball.global_position=point
		game.ball.show()
		if age<TOSS_TIME: return true
		var target: Vector3=game.players[passer].global_position+Vector3.UP*1.12
		var rise := sqrt(2.*game.Flight.GRAVITY*maxf(.15,3.85-point.y))
		var flight: float=(rise+sqrt(rise*rise+2.*game.Flight.GRAVITY*(point.y-target.y)))/game.Flight.GRAVITY
		var motion := (target-point)/flight
		motion.y=rise
		game.phase=game.Phase.LIVE
		game.launch(point,motion,"free",game.first_on(1-reps[attempt].x))
		tossed=true
		return true
	if not main_finished: game.tick_match(delta,match_view.ground)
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
	for coach in coaches: coach.queue_free()
	coaches.clear()
	toss.dispose()
	if second:
		second.close()
		second_toss.dispose()
	if previous_waiting and not starter_profile.is_empty():
		game.human.apply_profile(starter_profile)
		if game.controlled_identity in [2,5,6]:
			game.middle_profiles[0][game.controlled_identity]=starter_profile
	game.career_waiting_for_sub=previous_waiting
	game.spectator=previous_spectator
	game.warmup_hitter=-1
	game.warmup_receiver=-1
	game.warmup_set_target=Vector3.INF
	game.track_match_report=previous_report
	game.opening_service_team=opening_side
	game.reset_match()
	for player in game.players: player.stamina.restore_full()
	for reserves in game.middle_stamina:
		for stamina in reserves.values(): stamina.restore_full()
	game.ball.hide()
	game.serve.ball.hide()
	game.serve.aim_ring.hide()
	for side in 2:
		var captain: Node3D=game.players[game.first_on(side)+game.lineup_roles[side].find(0)]
		captains.append(captain)
		captain_starts.append(captain.global_position)
		var target: Vector3=game.frames[side].to_global(Vector3(0.,game.PLAYER_GROUND_Y,game.Net.NET_Z-.72))
		captain_targets.append(target)
		captain.rotation.y=atan2(target.x-captain.global_position.x,target.z-captain.global_position.z)
		captain.play_action("base/Walk",.16)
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
