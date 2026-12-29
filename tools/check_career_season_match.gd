extends SceneTree

func enter_loaded_scene() -> void:
	var menu=root.get_node("MenuPresentation")
	while is_instance_valid(menu.loading_screen):
		if is_instance_valid(menu.match_lineup) and menu.match_lineup.ready_to_enter:
			menu.match_lineup.hold_input("qa",true)
		await process_frame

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
	assert(current_scene.screen=="LEAGUE" and current_scene.calendar==null)
	assert(career.sign_season_offer())
	assert(career.simulate_season(career.Season.next_match_day(career.season_world())-career.Season.Day))
	current_scene.show_athlete()
	var match_: Dictionary=career.Season.user_match(career.season_world(),career.season_world().day)
	assert(not match_.is_empty())
	# Keep a clearly stronger teammate ahead so this covers the bench entrance.
	var league:Dictionary=career.season_world()
	for id in league.teams[league.user_team].roster:
		if id!="user" and league.players[id].role==league.players.user.role: league.players[id].form=100.
	assert(career.Season.lineup_status(league,league.user_team)=="You're coming off the bench")
	current_scene.find_child("NextActivity",true,false).pressed.emit()
	assert(not career.season_fixture.is_empty() and not career.season_substitute.is_empty())
	await scene_changed
	var page = current_scene
	assert(page.scene_file_path=="res://scenes/offline_match.tscn")
	page.set_process(false)
	await enter_loaded_scene()
	var game=page.game
	if root.get_node("StorySession").CAREER_MATCH_WARMUP_ENABLED:
		check_warmup(page,game)
	else:
		assert(page.warmup==null and game.rallies==0)
	page.warmup_fans=2
	assert(game.score==[0,0])
	assert(page.season_match and game.career_waiting_for_sub and not game.is_human(0))
	page.update_bench_view(.6)
	assert(page.bench_card.visible and is_equal_approx(page.bench_camera_blend,1.))
	assert(page.camera.global_position.x>5. and not page.camera.transform.is_equal_approx(page.match_camera_transform()))
	Input.action_press("ui_accept")
	page.update_bench_hold(.66)
	Input.action_release("ui_accept")
	assert(page.sim_to_sub)
	page.update_bench_fade(.25)
	assert(page.bench_fade.visible and is_equal_approx(page.bench_fade.modulate.a,1.))
	assert(game.win_score==11 and game.sets_to_win==2)
	var before_skip:int=game.rallies
	while game.rallies<4: game.simulate_bench_point()
	assert(game.rallies>before_skip and game.score[0]+game.score[1]==4)
	page.update_score_rows()
	assert(page.point_labels[0].text==str(game.score[0]) and page.point_labels[1].text==str(game.score[1]))
	var complete := false
	for tick in 240:
		if not page.step_career_substitution(1./24.):
			complete=true
			break
	assert(complete and game.is_human(0) and game.players[0].display_name=="Season Tester",
		"Exchange done %s, controller %s, athlete %s"%[complete,game.is_human(0),game.players[0].display_name])
	assert(not page.sim_to_sub)
	page.update_bench_view(.6)
	assert(not page.bench_card.visible and page.camera.transform.is_equal_approx(page.match_camera_transform()))
	assert(game.career_player_id(0)=="user")
	game.between_sets=true
	for frame in 300: assert(page.run_set_break(1./60.))
	assert(page.break_age>4. and page.whistle.long_signal)
	var rotate:=InputEventJoypadButton.new()
	rotate.button_index=JOY_BUTTON_DPAD_RIGHT
	rotate.pressed=true
	page._input(rotate)
	var chosen:int=page.next_rotation
	assert(chosen!=game.opening_setter_zone)
	var enter:=InputEventKey.new()
	enter.keycode=KEY_ENTER
	enter.physical_keycode=KEY_ENTER
	enter.pressed=true
	Input.parse_input_event(enter)
	Input.flush_buffered_events()
	var on_break:=true
	for tick in 40:
		on_break=page.run_set_break(1./60.)
		if not on_break:break
	enter=enter.duplicate()
	enter.pressed=false
	Input.parse_input_event(enter)
	Input.flush_buffered_events()
	assert(not on_break)
	assert(game.setter_zones[0]==chosen and not game.between_sets)
	print("PASS scorebook simulation, bench huddle and next-set rotation")
	game.career_count(0,"kills")
	game.career_count(0,"line")
	game.career_count(0,"perfect_pass")
	game.report_point_landing(0,"Kill")
	game.match_report.timeout(0)
	game.replay.record(game)
	game.match_clock+=.5
	game.replay.record(game)
	game.match_report.offer_highlight("Dig","Dig","Season Tester",game.match_clock,5,20.)
	game.phase=game.Phase.LIVE
	game.score=[10,5]
	game.sets_won=Vector2i(1,0)
	var before: int=career.balance()
	game.award(0,"Ball down")
	assert(game.phase==game.Phase.FINISHED and not career.season_fixture.is_empty())
	assert(career.balance()==before)
	page.open_match_summary()
	var summary=page.match_summary
	assert(summary.continue_button.has_focus())
	assert(game.match_report.timeouts()==Vector2i(1,0) and game.match_report.highlights.size()==1)
	summary.show_stats(0)
	summary.pick_player(game.report_player(0))
	assert(summary.court.locations.size()==1)
	summary.show_highlights()
	page.play_summary_clips(game.match_report.highlights)
	assert(game.replay.active and not summary.visible)
	page.finish_cinematic_replay()
	assert(not game.replay.active and summary.visible)
	assert(page.save_finished_match() and career.season_fixture.is_empty())
	assert(page.match_fan_gain>=2)
	var world: Dictionary=career.season_world()
	assert(world.results[match_.id].played)
	assert(world.results[match_.id].summary.highlights.size()==1)
	assert(not world.results[match_.id].summary.highlights[0].has("frames"))
	var tally: Dictionary=world.results[match_.id].summary.vp
	var tally_total := 0
	for row: Dictionary in tally.rows: tally_total+=int(row.change)
	assert(tally_total==tally.total and tally.total<=career.balance()-before)
	assert(world.players.user.career.kills==1 and world.players.user.career.line==1)
	assert(career.balance()>before and world.cash>0)
	var after: int=career.balance()
	assert(page.save_finished_match() and career.balance()==after)
	print("PASS story calendar, recruitment, play today, bench exchange, career stats, match VP and next day")
	await enter_loaded_scene()
	page.queue_free()
	await process_frame
	for won in [false,true]:
		career.athlete_id="qa-school-"+str(won)
		career.data.set_value("athletes",career.athlete_id,career.Profile.clean({"name":"School Tester","position":"Setter","Speed":40}))
		career.data.set_value(career.key(),"stage","serving_complete")
		career.data.set_value("league_unlocked",career.athlete_id,true)
		assert(not career.league_started() and not career.league_available())
		var earned: int=career.finish_opening_scrimmage("P1",won,8,120.,.70)
		assert(earned>0 and career.balance()==earned)
		assert(career.finish_opening_scrimmage("Opposite",won,8,120.,.70)==0)
		var reopened:=ConfigFile.new()
		assert(reopened.load(career.store_path)==OK)
		career.data=reopened
		var school: Dictionary=career.season_world()
		var team: Dictionary=school.teams[school.user_team]
		assert(team.name=="Riverside Falcons" and team.roster.count("user")==1 and school.offer.is_empty())
		assert(career.league_started() and career.profile().position=="P1" and school.players.user.role=="P1")
		assert(school.day==career.Season.date(career.Season.OPENING_YEAR,9,9))
		var first: Dictionary=career.Season.user_match(school,school.day)
		assert(first.type=="match" and first.tier==career.Season.HIGH_SCHOOL)
		var wallet: int=career.balance()
		var quote: Dictionary=career.training_quote({"Speed":2,"vertical_in":1})
		assert(not quote.is_empty() and quote.profile.Speed>career.profile().Speed and career.balance()==wallet)
		assert(career.confirm_training({"Speed":2,"vertical_in":1}))
		assert(career.balance()==wallet-quote.cost and career.profile().position=="P1")
		if won:
			career.season_return=true
			change_scene_to_file("res://scenes/story.tscn")
			await scene_changed
			assert(current_scene.find_child("NextActivity",true,false)!=null)
			var options: ConfigFile=root.get_node("StorySession").match_preferences
			options.set_value("match","skip_warmup",true)
			career.play_season_match()
			await scene_changed
			assert(current_scene.season_match and current_scene.game.win_score==11)
			await enter_loaded_scene()
			if root.get_node("StorySession").CAREER_MATCH_WARMUP_ENABLED:
				assert(not current_scene.warmup_skip.visible and current_scene.warmup.finished)
				current_scene.warmup.advance(4.)
				current_scene.warmup=null
			else:
				assert(current_scene.warmup==null)
			var fixture_balance: int=career.balance()
			var first_game=current_scene.game
			first_game.phase=first_game.Phase.LIVE
			first_game.score=[10,5]
			first_game.sets_won=Vector2i(1,0)
			first_game.award(0,"Ball down")
			current_scene.open_match_summary()
			current_scene.match_summary.action_requested.emit("restart")
			await scene_changed
			assert(current_scene.game.phase!=current_scene.game.Phase.FINISHED)
			assert(career.balance()==fixture_balance and career.season_fixture.id==first.id)
			assert(career.finish_season_match(true,Vector2i(2,0),.75,{"user":{"kills":4}})>0)
			var played: Dictionary=career.season_world()
			assert(played.results[first.id].played and played.cash==0 and played.players.user.role=="P1")
	print("PASS high school enrollment after wins and losses, position and VP after reload, first fixture and live reward")
	career.data.set_value("points",career.athlete_id,6000)
	var perk_tests: Dictionary=career.profile().duplicate(true)
	perk_tests.prestige.Athleticism=1
	career.data.set_value("athletes",career.athlete_id,perk_tests)
	assert(not career.apply_perk("Athleticism",2,"Athleticism/rating","buy"))
	assert(not career.apply_perk("Blocking",0,"Blocking/special","buy"))
	assert(career.apply_perk("Athleticism",0,"Athleticism/rating","buy"))
	assert(career.balance()==4100 and career.Profile.Perks.bonus(career.profile(),"Athleticism")==2)
	assert(career.apply_perk("Athleticism",1,"Athleticism/special","buy"))
	assert(career.Profile.Perks.active(career.profile(),"Athleticism") and career.balance()==900)
	assert(career.apply_perk("Athleticism",1,"Athleticism/special","deactivate"))
	assert(not career.Profile.Perks.active(career.profile(),"Athleticism") and career.balance()==900)
	assert(career.apply_perk("Athleticism",1,"Athleticism/special","equip"))
	var perks_save := ConfigFile.new()
	assert(perks_save.load(career.store_path)==OK)
	var loaded: Dictionary=career.Profile.clean(perks_save.get_value("athletes",career.athlete_id))
	assert(career.Profile.Perks.active(loaded,"Athleticism") and career.Profile.Perks.bonus(loaded,"Athleticism")==2)
	assert(is_equal_approx(career.Profile.poise_pace(0.,3),.88) and career.Profile.poise_pace(100.,3)==1.)
	assert(career.Profile.tactical_error_rate(100.,2)==0. and career.Profile.serve_drift(100.)<career.Profile.serve_drift(0.))
	print("PASS paid perks, locked swing block, two prestige slots, deactivation, re-equip, reload, poise and serve drift")
	quit()

func check_warmup(page:Node,game:Node) -> void:
	assert(page.warmup and page.warmup_skip.visible and game.rallies==0)
	assert(game.is_human(0) and game.human.display_name=="Season Tester")
	assert(page.warmup.available_reserves[0].size()==5 and page.warmup.available_reserves[1].size()==5)
	var movement := InputEventKey.new()
	movement.physical_keycode=KEY_D
	movement.pressed=true
	Input.parse_input_event(movement)
	Input.flush_buffered_events()
	var start_spot: Vector3=game.human.position
	page.warmup.move_between_contacts(.15)
	assert(game.human.position.distance_to(start_spot)>.02)
	assert(page.ground.movement_input().x>0.)
	movement=movement.duplicate()
	movement.pressed=false
	Input.parse_input_event(movement)
	Input.flush_buffered_events()
	var other_team_started := false
	for rep: Vector2i in page.warmup.reps:
		if rep.x==1: other_team_started=true
		else: assert(not other_team_started)
	var accept := InputEventKey.new()
	accept.physical_keycode=KEY_SPACE
	accept.pressed=true
	assert(page.warmup.attempt==0)
	game.human.position=page.warmup.station+Vector3(-2.,0.,0.)
	for frame in 700: page.warmup.advance(1./60.)
	assert(not page.warmup.tossed)
	game.human.position=page.warmup.station
	page.warmup.advance(1./60.)
	page._input(accept)
	assert(page.warmup.user_claimed and game.manual.reception.held)
	for frame in 430:
		page.warmup.advance(1./60.)
		if page.warmup.tossed: break
	assert(game.phase==game.Phase.LIVE and game.warmup_receiver==0 and game.manual.reception.eligible(game))
	assert(page.warmup.second.phase in ["toss","pass","set"])
	assert(game.ball.visible and page.warmup.second.ball.visible)
	var passed := false
	for frame in 150:
		page.warmup.advance(1./60.)
		if game.flight_kind=="pass" and game.last_player==0:
			passed=true
			break
	assert(passed,"The held warm-up pass must register against the moving coach toss.")
	var set_back := false
	for frame in 180:
		page.warmup.advance(1./60.)
		if game.flight_kind=="set" and game.expected_hitter==0:
			set_back=true
			break
	assert(set_back,"The warm-up setter must set the career athlete after their pass.")
	assert(page.warmup.coaches.all(func(coach): return coach.get_meta("warmup_team")==0))
	assert(page.warmup.team_coaches[1].all(func(coach): return not coach.visible and coach.get_meta("warmup_team")==1))
	var age: float=page.warmup.age
	var prop_transform: Transform3D=page.warmup.second.ball.global_transform
	page.pause_menu.show()
	for child in page.pause_menu.home.get_children():
		if child is Button and child.text=="Replay":
			child.pressed.emit()
			break
	assert(game.replay.active and page.timeline.visible and game.replay.restore.props.size()==8)
	game.replay.seek(game,0.)
	game.replay.playing=true
	page._process(1./60.)
	assert(is_equal_approx(page.warmup.age,age) and game.replay.clock>0.)
	var view := InputEventJoypadButton.new()
	view.button_index=JOY_BUTTON_BACK
	view.pressed=true
	page._input(view)
	assert(not game.replay.active and page.warmup.second.ball.global_transform.is_equal_approx(prop_transform))
	game.flight_kind="spike"
	game.last_player=0
	game.human.position=page.warmup.station
	for frame in 900: page.warmup.advance(1./60.)
	assert(page.warmup.attempt==0 and page.warmup.leaving_lane)
	game.human.position=page.warmup.station+Vector3.FORWARD*2.
	page.warmup.advance(1./60.)
	assert(page.warmup.attempt==1 and not page.warmup.user_claimed)
	var skip:=InputEventJoypadButton.new()
	skip.button_index=JOY_BUTTON_LEFT_STICK
	skip.pressed=true
	page._input(skip)
	assert(page.warmup.finished and game.service_team==page.warmup.opening_side)
	for i in 4:
		if not page.warmup.advance(4.): break
	page.warmup=null
