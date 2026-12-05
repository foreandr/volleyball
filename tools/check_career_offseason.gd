extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var career = root.get_node("CareerSession")
	career.data = ConfigFile.new()
	career.store_path = "user://qa_offseason.cfg"
	career.athlete_id = "qa_offseason"
	var profile: Dictionary = career.Profile.clean({"name":"QA Champion","position":"P1"})
	career.data.set_value("athletes",career.athlete_id,profile)
	career.data.set_value("league_unlocked",career.athlete_id,true)
	var season = career.Season
	var world: Dictionary = season.create(4378,profile,2026)
	season.enroll_high_school(world,profile,"P1")
	world.day = season.date(2026,12)
	world.results["playoffs-3"] = {"champion":world.user_team,"type":"playoffs"}
	assert(career.save_season(world))
	career.athlete_menu = true
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	assert(current_scene.screen == "Offseason" and not current_scene.sim_shortcut.enabled)
	assert(not career.sim_to_match() and not career.rest_activity())
	var options: Array = season.representation_options(world,profile)
	await current_scene.offseason_choice("agent",options[1].id)
	world = career.season_world()
	assert(season.offseason_stage(world) == "teams" and world.players.user.agent == options[1].id)
	var beach: Dictionary = world.duplicate(true)
	beach.offseason_offers.clear()
	assert(career.save_season(beach))
	current_scene.show_athlete()
	await current_scene.offseason_choice("beach","")
	assert(career.season_world().results["beach-0"].matches[0].home.size() == 2)
	assert(career.save_season(world))
	var team: String = world.offseason_offers[0].team
	await current_scene.offseason_choice("teams",team)
	world = career.season_world()
	assert(world.year == 2027 and world.user_team == team and season.offseason_stage(world) == "")
	var day: int = season.next_match_day(world)
	assert(day >= world.day)
	var event: Dictionary = season.user_match(world,day)
	var reward: int = season.match_result(world,event,season.random_for(42))
	assert(reward == world.last_match.vp + world.last_match.pay)
	assert(world.last_match.agent_fee > 0 and world.last_match.agent_bonus > 0)
	print("PASS returning champion, mandatory agent selection, club offers, summer beach doubles, new season and match commission")
	await create_timer(1.0).timeout
	DirAccess.remove_absolute(career.store_path)
	quit()
