extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var career = root.get_node("CareerSession")
	career.data=ConfigFile.new()
	career.store_path="user://qa_career_season_match.cfg"
	career.athlete_id="qa-season"
	career.data.set_value("selection","athlete",career.athlete_id)
	var profile: Dictionary=career.Profile.clean({"name":"Season Tester","position":"P1","country":"CA","Arm swing":22,"Forearm reception":24,"Spike placement":20})
	career.data.set_value("athletes",career.athlete_id,profile)
	career.data.set_value("league_unlocked",career.athlete_id,true)
	career.athlete_menu=true
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	current_scene.show_league()
	assert(current_scene.screen=="LEAGUE" and current_scene.calendar!=null)
	assert(career.sign_season_offer())
	assert(career.simulate_season(career.Season.next_match_day(career.season_world())-career.Season.Day))
	current_scene.show_league()
	var match_: Dictionary=career.Season.user_match(career.season_world(),career.season_world().day)
	assert(not match_.is_empty())
	assert(career.Season.lineup_status(career.season_world(),career.season_world().user_team).begins_with("Bench"))
	career.play_season_match()
	assert(not career.season_fixture.is_empty() and not career.season_substitute.is_empty())
	await scene_changed
	var page = current_scene
	assert(page.scene_file_path=="res://scenes/offline_match.tscn")
	page.set_process(false)
	var game=page.game
	assert(page.season_match and game.career_waiting_for_sub and not game.is_human(0))
	assert(game.win_score==11 and game.sets_to_win==2)
	game.rallies=4
	var complete := false
	for tick in 240:
		if not page.step_career_substitution(1./24.):
			complete=true
			break
	assert(complete and game.is_human(0) and game.players[0].display_name=="Season Tester",
		"Exchange done %s, controller %s, athlete %s"%[complete,game.is_human(0),game.players[0].display_name])
	assert(game.career_player_id(0)=="user")
	game.career_count(0,"kills")
	game.career_count(0,"line")
	game.career_count(0,"perfect_pass")
	game.phase=game.Phase.LIVE
	game.score=[10,5]
	game.sets_won=Vector2i(1,0)
	var before: int=career.balance()
	game.award(0,"Ball down")
	assert(game.phase==game.Phase.FINISHED and career.season_fixture.is_empty())
	var world: Dictionary=career.season_world()
	assert(world.results[match_.id].played)
	assert(world.players.user.career.kills==1 and world.players.user.career.line==1)
	assert(career.balance()>before and world.cash>0)
	print("PASS story calendar, recruitment, play today, bench exchange, career stats, match VP and next day")
	page.queue_free()
	await process_frame
	quit()
