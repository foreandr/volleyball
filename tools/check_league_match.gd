extends SceneTree

const Profile = preload("res://scripts/player_profile.gd")
var started := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var World := load("res://scripts/volleyball_world.gd")
	var Browser := load("res://scripts/league_browser.gd")
	var session := root.get_node("StorySession")
	var path:="user://league-check-%d.cfg"%OS.get_process_id()
	var db: RefCounted = World.new(path)
	assert(db.leagues.size()==4 and db.teams.size()==12)
	var league: String = db.create_league("Test League",0)
	var club: String = db.create_team(league,"Test Club")
	var player:=Profile.clean({"name":"Test Setter","position":"Setter"})
	var before: int = db.payroll(club)
	var sponsor:String=db.create_company("Test Sponsor")
	db.companies[sponsor].annual=12345
	db.companies[sponsor].gear="Performance shoes"
	db.companies[sponsor].kit={"Shoe color":"Teal"}
	var logo:=Image.create_empty(24,18,false,Image.FORMAT_RGBA8)
	logo.fill(Color("fcbd36"))
	var bytes:=logo.save_png_to_buffer()
	db.companies[sponsor].logo=bytes
	db.teams[club].logo=bytes
	assert(db.sign_created_player(club,player,"northline",sponsor).is_empty())
	assert(db.athletes["created-player"].sponsor==sponsor)
	assert(db.payroll(club)>before and db.profiles(club).back()["Shoe color"]=="Teal")
	var base_sales: int = db.sell_match_merch(club,600,0)
	assert(db.sell_match_merch(club,600,3)>base_sales)
	assert(db.sell_match_merch(club,300,0)<base_sales)
	var no_budget: String = db.create_team(league,"Budget Test")
	db.teams[no_budget].payroll_budget=0
	assert(not db.sign_created_player(no_budget,player,"northline","").is_empty())
	assert(db.athletes["created-player"].team==club)
	assert(db.save()==OK)
	var restored:RefCounted=World.new(path)
	assert(restored.teams[club].roster.has("created-player") and restored.teams[club].logo==bytes)
	assert(restored.companies[sponsor].logo==bytes and restored.companies[sponsor].annual==12345)
	var management: Control = Browser.new()
	root.add_child(management)
	management.configure(true,func(): pass,func(): pass,db)
	assert(management.body.get_children().any(func(node): return node is TabContainer and node.get_tab_count()==4))
	management.queue_free()
	var menu: Control = Browser.new()
	root.add_child(menu)
	menu.configure(false,func(): started=true,func(): pass,db)
	for format in World.FORMATS.size():
		menu.format=format
		menu.league_id=""
		menu.update_leagues()
		started=false
		menu.start_club_match(0)
		assert(started and World.SIZES[format]==session.offline_size)
		assert(session.offline_roster.size()==2*World.SIZES[format])
		assert(session.offline_clubs[0].arena.venue==(0 if format==0 else 3))
		var court: Node = load("res://scenes/offline_match.tscn").instantiate()
		root.add_child(court)
		court.set_process(false)
		await process_frame
		var game=court.game
		if format!=0:
			assert(game.team_size==World.SIZES[format])
			assert(game.win_score==11 and game.sets_to_win==2)
			assert(court.world.get_children().any(func(node): return "sand" in node and node.sand))
			assert(court.club_calls==null)
		else:
			assert(game.six_on_six() and game.side_names[0]==session.offline_clubs[0].name)
			assert(game.venue_scoreboard.board_values==Vector2i.ZERO)
			assert(court.club_attendance==69 and court.club_seat_capacity==96)
			assert(court.pause_menu==court.get_node("GameplayPause/Menu"))
			var escape:=InputEventKey.new()
			escape.physical_keycode=KEY_ESCAPE
			escape.pressed=true
			court._input(escape)
			assert(court.pause_menu.visible and paused)
			court.pause_menu._input(escape)
			assert(not paused)
			var seats:Array=game.venue_scoreboard.spectator_seats
			assert(seats.size()==22)
			assert(seats.filter(func(seat): return seat.actor.get_meta("woman_spectator")).size()==11)
			assert(court.Venue.spectator_texture(0) in court.Venue.WOMEN_FAN_TEXTURES)
			assert(court.Venue.spectator_texture(1) in court.Venue.FAN_TEXTURES)
			assert(court.team_benches.teams.size()==2)
			assert(court.team_benches.get_children().any(func(node): return node.get_meta("bench_role","")=="Warm-up"))
			assert(court.ref.shirt_fabric.get_shader_parameter("official"))
			court.set_match_camera("Tilt",8.,false)
			assert(is_equal_approx(court.match_camera_value("Tilt"),8.))
			court.set_match_camera("Tilt",0.,false)
			assert(game.win_score==11 and game.sets_to_win==2)
			assert(check_set_length(court))
			court.Venue.watch_crowd(game.venue_scoreboard,Vector3(2,4,4),.1)
			assert(seats[0].gaze.length()>.01)
			court.Venue.react_crowd(game.venue_scoreboard,true)
			assert(seats[0].duration>0.)
			assert(game.venue_scoreboard.get_children().filter(func(node): return String(node.name).begins_with("SeatedFan")).size()==47)
			assert(check_presentation(court))
			assert(game.middle_profiles[0][6].scouting_id==session.offline_clubs[0].libero.scouting_id)
			game.service_team=1
			game.begin_point()
			court.club_calls.open_call(game)
			assert(court.club_calls.receiving and court.club_calls.remaining==5.)
			assert(court.club_calls.selection==game.club_default_call(0))
			assert(court.club_calls.anchor_right==1. and court.club_calls.anchor_bottom==1.)
			game.spectator=true
			var libero:int
			var setter:int
			for i in game.slots_for(0):
				if game.active_identities.get(i,-1)==6: libero=i
				if game.lineup_role(i)==0: setter=i
			assert(libero!=setter and not game.is_human(setter))
			game.flight_kind="serve"
			game.rally_setter=-1
			game.receiving_team=0
			game.possession_team=1
			game.cpu_choice=libero
			assert(game.cpu_pass_target(libero)==game.SETTER_BASE)
			assert(game.cpu_pass_target(setter)==game.players[libero].position)
			game.spectator=false
			court.club_calls.select(2)
			assert(game.middle_31[0] and game.called_service_route=="middle")
			game.first_ball_source="serve"
			assert(game.use_service_play(0) and not game.use_service_play(1))
			game.pose_service_signal(2)
			assert(court.club_calls.advance(5.))
			game.service_team=0
			game.begin_point()
			assert(game.called_service_route=="")
			court.club_calls.open_call(game)
			court.club_calls.select(2)
			assert(not court.club_calls.receiving and game.called_block_tactic==2)
			assert(check_served_ball(court))
		court.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS league creation, clubs, contract budget, sponsors, saved rosters, four formats, registered libero, setter release and pre-serve calls")
	quit()

func check_served_ball(court:Node) -> bool:
	var game=court.game
	game.spectator=true
	for side in 2:
		var tested:=false
		var setter:int=game.first_on(side)+game.lineup_roles[side].find(0)
		for attempt in 8:
			seed(12+attempt)
			game.service_team=1-side
			game.setter_zones.assign([1,1])
			game.begin_point()
			var start:Vector3=game.players[setter].position
			var start_gap:float=(start-game.SETTER_BASE).slide(Vector3.UP).length()
			var serve_gap:=start_gap
			var passer:=-1
			for slot in game.slots_for(side):
				if game.active_identities.get(slot,-1)==6:
					var target:Vector3=game.frames[1-side].to_local(game.players[slot].global_position)
					game.serve.aim(Vector3(clampf(target.x,-3.7,3.7),game.Flight.FLOOR,clampf(target.z+1.4,9.2,12.4)))
					break
			game.start_serve()
			for frame in 350:
				game.tick_match(1./60.,court.ground)
				if game.phase in [game.Phase.DEAD,game.Phase.FINISHED]: break
				if game.phase!=game.Phase.LIVE: continue
				var gap:float=(game.players[setter].position-game.SETTER_BASE).slide(Vector3.UP).length()
				if game.flight_kind=="pass" and passer<0:
					passer=game.last_player
					serve_gap=gap
				if game.flight_kind=="set":
					if game.last_player==setter and game.active_identities.get(passer,-1)==6 and serve_gap<start_gap*.55 and gap<.70:
						print("Side %d: libero pass with setter %.2f m from 2.5, set released %.2f m away."%[side,serve_gap,gap])
						tested=true
					break
			if tested: break
		if not tested: return false
	return true

func check_presentation(court:Node) -> bool:
	var game=court.game
	var gym:Node3D=game.venue_scoreboard
	game.score=[17,12]
	game.update_score()
	assert(gym.board_values==Vector2i(17,12))
	game.replay.record(game)
	game.match_clock+=.60
	game.phase=game.Phase.LIVE
	game.flight_kind="serve"
	game.last_player=0
	game.last_strike_kmh=100.
	game.ball_spin=Vector3.UP*20.
	game.award(0,"Ball down")
	assert(gym.board_values==Vector2i(18,12) and game.last_point.highlight=="Spin serve ace")
	assert(game.highlight_kind(0,"Out")=="")
	game.ball_spin=Vector3.ZERO
	assert(game.highlight_kind(0,"Ball down")=="Float serve ace")
	game.flight_kind="spike"
	game.velocity=Vector3(0,-12,18)
	game.bounce_velocity=Vector3(0,4,2)
	game.bounce_origin=Vector3(0,.145,game.Net.NET_Z+2.)
	game.net_hit.clear()
	assert(game.highlight_kind(0,"Ball down")=="Bounce")
	game.last_was_block=true
	game.previous_attacker=game.first_on(1)
	assert(game.highlight_kind(0,"Ball down")=="Stuff block")
	game.match_clock+=.30
	game.dead_age=1.2
	game.replay.record(game)
	assert(court.try_cinematic_replay())
	assert(game.replay.active and gym.board_values==Vector2i(17,12))
	var angles:Array[Vector3]=[]
	for i in 3:
		angles.append(court.camera.global_position)
		assert(angles[i].y>=4. or game.CourtDimensions.contains(angles[i],-.5))
		if i<2:
			court.step_cinematic_replay(1.0)
			assert(court.cinematic_angle==i+1)
	assert(angles[0].distance_to(angles[1])>2. and angles[0].distance_to(angles[2])>2.)
	court.step_cinematic_replay(.02)
	assert(game.replay.active and is_equal_approx(game.replay.speed,.48))
	while court.cinematic_replay and game.replay.clock<game.replay.duration()*.25:
		court.step_cinematic_replay(.02)
	court.step_cinematic_replay(.02)
	assert(game.replay.active and is_equal_approx(game.replay.speed,.31))
	for frame in 300:
		if not court.cinematic_replay: break
		court.step_cinematic_replay(.02)
	assert(not game.replay.active and gym.board_values==Vector2i(18,12))
	game.venue_home_side=1
	game.update_score()
	assert(gym.board_values==Vector2i(12,18))
	game.venue_home_side=0
	game.reset_match()
	assert(gym.board_values==Vector2i.ZERO)
	game.spectator=true
	for side in 2:
		var rotations:=0
		for rotation in range(1,7):
			game.setter_zones[side]=rotation
			game.service_team=side
			game.begin_point()
			var server:int=game.server_index()
			if game.lineup_role(server) not in [2,5]: continue
			assert(game.active_identities[server]==game.lineup_role(server))
			court.team_benches.update_lineup()
			assert(court.team_benches.teams[side].identity==6)
			game.service_team=1-side
			game.begin_point()
			assert(game.active_identities[server]==6)
			court.team_benches.update_lineup()
			assert(court.team_benches.teams[side].identity==game.lineup_role(server))
			rotations+=1
		assert(rotations==2)
	game.spectator=false
	game.reset_match()
	return true

func check_set_length(court:Node) -> bool:
	var game=court.game
	game.score=[10,10]
	game.phase=game.Phase.LIVE
	game.award(0,"Test point")
	assert(game.score==[11,10] and game.sets_won==Vector2i.ZERO)
	game.phase=game.Phase.LIVE
	game.award(0,"Test point")
	assert(game.between_sets and game.sets_won==Vector2i(1,0))
	game.begin_point()
	assert(game.score==[0,0] and game.service_team==1)
	game.score=[10,4]
	game.phase=game.Phase.LIVE
	game.award(0,"Test point")
	assert(game.phase==game.Phase.FINISHED and game.sets_won==Vector2i(2,0))
	game.sets_to_win=3
	game.reset_match()
	for n in 3:
		game.score=[10,2]
		game.phase=game.Phase.LIVE
		game.award(0,"Test point")
		assert((game.phase==game.Phase.FINISHED)==(n==2))
		if n<2: game.begin_point()
	game.sets_to_win=2
	game.reset_match()
	return true
