extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var career=root.get_node("CareerSession")
	career.data=ConfigFile.new()
	career.store_path="user://qa-rally-feedback.cfg"
	career.athlete_id="qa-rally"
	var profile:Dictionary=career.Profile.clean({"name":"Rally Tester","position":"P1","country":"CA"})
	career.data.set_value("athletes",career.athlete_id,profile)
	career.data.set_value("league_unlocked",career.athlete_id,true)
	career.athlete_menu=true
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	current_scene.show_league()
	assert(career.sign_season_offer())
	assert(career.simulate_season(career.Season.next_match_day(career.season_world())-career.Season.Day))
	var base:float=career.Season.teammate_grade({})
	for play in ["set_win","set_loss","cover","fast_dig","set_block"]:
		assert(career.Season.teammate_grade({play:1})>base,play)
	assert(career.Season.teammate_grade({"set_win":1})>career.Season.teammate_grade({"set_loss":1}))
	var checkpoint:String=career.checkpoint_path(career.Season.user_match(career.season_world(),career.season_world().day))
	if FileAccess.file_exists(checkpoint): DirAccess.remove_absolute(checkpoint)
	career.play_season_match()
	await scene_changed
	var page=current_scene
	while page.game.frames.size()<2 or page.club_calls==null: await process_frame
	page.set_process(false)
	var game=page.game
	game.career_waiting_for_sub=false
	game.spectator=false
	game.service_team=1
	game.phase=game.Phase.READY
	page.club_calls.open_call(game)
	page.club_call_rally=game.rallies
	page.update_on_court_routes()
	assert(page.on_court_routes.visible and page.on_court_routes.mesh.get_surface_count()==1)
	var preview_vertices:PackedVector3Array=page.on_court_routes.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in preview_vertices: assert(vertex.y>1.)
	game.phase=game.Phase.LIVE
	page.update_on_court_routes()
	assert(not page.on_court_routes.visible)
	var world:Dictionary=career.season_world()
	var attacker:Dictionary
	for athlete:Dictionary in world.players.values():
		if athlete.role=="P1":
			attacker=athlete.duplicate(true)
			break
	attacker.erase("simulated_scouting")
	career.Season.record_simulated_scouting(attacker,{"kills":12,"pipe_kill":2,"line":3,"seam":2,"errors":3},career.Season.random_for(9))
	var kills:=0
	for row:Array in attacker.simulated_scouting.values(): kills+=int(row[0])
	assert(kills==12)
	game.scouting.league_history["qa"]=attacker.simulated_scouting
	assert(not game.scouting.route_rows("qa",2,1).is_empty())
	game.scouting.season_kills["legacy"]={"kills":10,"cross":6,"seam":3,"line":1}
	assert(game.scouting.season_tendency("legacy")=="60% cross kills")
	var front_pin: int=-1
	game.setter_zones[0]=1
	for i:int in game.slots_for(0):
		if game.attack_route_for(i)=="right" and game.Formation.zone(game.lineup_role(i),1)==2:
			front_pin=i
			break
	assert(front_pin>=0)
	var hitter_id:String=game.career_player_id(front_pin)
	game.last_player=front_pin
	game.flight_kind="spike"
	game.last_was_block=false
	game.award(0,"Ball down")
	assert(game.career_stat_lines[hitter_id].get("right_kill",0)==1)
	assert(game.career_stat_lines[hitter_id].get("pipe_kill",0)==0)
	game.phase=game.Phase.LIVE
	game.last_player=game.first_on(1)
	game.previous_attacker=front_pin
	game.last_was_block=true
	game.flight_kind="block"
	game.possession_team=1
	game.touches=0
	var coverer:int=game.partner_of(front_pin)
	var coverer_id:String=game.career_player_id(coverer)
	game.receive_contact(coverer,game.frames[0].to_global(Vector3(1.,1.3,1.4)),Vector3.UP*6.,0)
	assert(game.career_stat_lines[hitter_id].get("recycles",0)==1)
	assert(game.career_stat_lines[coverer_id].get("cover",0)==1)
	print("PASS legal cover credits the defender and recycles the original attack")
	var meter=load("res://scripts/player_stamina.gd").new()
	meter.set_ratings(50.,100.)
	meter.restore_full()
	meter.value-=30.
	meter.delay=.7
	var initial:float=meter.value
	meter.recover(.7)
	assert(is_equal_approx(initial,meter.value))
	meter.recover(1.)
	assert(is_equal_approx(meter.value-initial,10.))
	print("PASS front-row side-out kill and endurance recovery")
	print("PASS career launch, court routes before serve only, grade events, simulated scouting and kill totals")
	if FileAccess.file_exists(checkpoint): DirAccess.remove_absolute(checkpoint)
	quit()
