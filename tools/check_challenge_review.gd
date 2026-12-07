extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var page=load("res://scenes/block_defense_scenario.tscn").instantiate()
	root.add_child(page)
	page.set_process(false)
	await process_frame
	page.running=true
	page.season_match=true
	var session=root.get_node("StorySession")
	session.offline_clubs.assign([{"tier":1},{"tier":1}])
	var game=page.game
	game.start_feed(1,1,1,true)
	var sample:Dictionary=game.replay.current.back().duplicate()
	sample.time+=.1
	game.replay.current.append(sample)
	game.match_clock=sample.time
	game.phase=game.Phase.DEAD
	game.last_point={"winner":1,"reason":"Out","time":game.match_clock,"line_landing":Vector3(5.08,.04,2.)}
	page.challenge_line()
	await create_timer(1.8).timeout
	assert(game.replay.active and not game.replay.playing)
	assert(page.footer.is_visible_in_tree() and page.footer.get_child_count()>0)
	assert(page.replay_notice.contains("Challenge failed") and page.replay_notice.contains("5.0 cm"))
	assert(page.camera.global_position.distance_to(game.last_point.line_landing)<1.6)
	assert(is_instance_valid(page.landing_ring) and page.challenges_left.x==1)
	page.toggle_match_replay()
	await process_frame
	assert(not page.footer.is_visible_in_tree() and not is_instance_valid(page.landing_ring))
	print("PASS challenge zoom, five-centimeter verdict, replay controls and exit")
	quit()
