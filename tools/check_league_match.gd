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
	assert(db.sign_created_player(club,player,"northline","brightside").is_empty())
	assert(db.payroll(club)>before and db.profiles(club).back()["Shoe color"]=="Teal")
	var no_budget: String = db.create_team(league,"Budget Test")
	db.teams[no_budget].payroll_budget=0
	assert(not db.sign_created_player(no_budget,player,"northline","").is_empty())
	assert(db.athletes["created-player"].team==club)
	assert(db.save()==OK and World.new(path).teams[club].roster.has("created-player"))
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
			assert(court.world.get_children().any(func(node): return "sand" in node and node.sand))
			assert(court.club_calls==null)
		else:
			assert(game.six_on_six() and game.side_names[0]==session.offline_clubs[0].name)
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
	var tested:=0
	for side in 2:
		var setter:int=game.first_on(side)+game.lineup_roles[side].find(0)
		for attempt in 6:
			seed(12+attempt)
			game.service_team=1-side
			game.setter_zones.assign([1,1])
			game.begin_point()
			var start:Vector3=game.players[setter].position
			var start_gap:float=(start-game.SETTER_BASE).slide(Vector3.UP).length()
			var serve_gap:=start_gap
			var passer:=-1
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
						tested+=1
					break
			if tested>side: break
	return tested==2
