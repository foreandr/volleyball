extends SceneTree

const Net := preload("res://scripts/net_collision.gd")

func _initialize() -> void:
	ProjectSettings.set_setting("application/config/custom_user_dir_name","VolleyballServeNetQA")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"))
	check.call_deferred()

func check() -> void:
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var match_scene = current_scene
	match_scene.set_process(false)
	var game = match_scene.game
	game.external_point_reset = true
	for side in 2:
		game.service_team = side
		game.begin_point()
		for contact: String in ["cloth","tape rebound","tape rollover","under"]:
			var serving := game.server_index() as int
			var direction := 1. if side == 0 else -1.
			var height := {"cloth":2.1,"tape rebound":2.51,"tape rollover":2.58,"under":1.2}
			var origin := Vector3(0.,height[contact],Net.NET_Z-direction*.18)
			var motion := Vector3(0.,-.5,direction*12.)
			game.phase = game.Phase.LIVE
			game.launch(origin,motion,"serve",serving,0.,-1,Vector3.ZERO,Vector3.DOWN*9.81,Vector3.ZERO,true)
			assert(game.receiving_team==1-side,"An accelerated serve must still belong to the receiving team")
			assert(not game.can_touch(game.partner_of(serving)),"A serving teammate cannot play the serve")
			var hit: Dictionary = game.net_hit
			var expected_kind := "tape" if contact.begins_with("tape") else contact
			assert(hit.get("kind") == expected_kind, str(hit))
			var crosses := contact == "tape rollover"
			assert(hit.rollover == crosses)
			var score_before: Array = game.score.duplicate()
			game.elapsed = hit.time - .001
			game.step_match(1./60.,match_scene.ground)
			if crosses:
				assert(game.phase == game.Phase.LIVE and game.score == score_before)
				assert(game.receiving_team == 1-side)
			else:
				assert(game.phase == game.Phase.DEAD and game.score[1-side] == score_before[1-side]+1)
				assert(game.last_point.reason == ("Under the net" if contact == "under" else "Serve into net"))
				assert(is_finite(game.dead_flight_from))
				for tick in 120:
					game.step_match(1./60.,match_scene.ground)
					if game.bounce_end > 0.: break
				assert(game.bounce_end > 0.)
				assert(game.flight_kind == "serve")
				assert(game.phase == game.Phase.DEAD and game.score[1-side] == score_before[1-side]+1)
			print("PASS side ",side," ",contact)
			game.score.fill(0)
			game.service_team = side
			game.begin_point()
		var direction := 1. if side == 0 else -1.
		game.phase = game.Phase.LIVE
		game.launch(Vector3(0.,2.1,Net.NET_Z-direction*.18),Vector3(0.,-.5,direction*12.),"spike",game.server_index())
		assert(game.net_hit.get("kind") == "cloth")
		game.elapsed = game.net_hit.time - .001
		game.step_match(1./60.,match_scene.ground)
		assert(game.phase == game.Phase.LIVE and game.receiving_team == side)
		print("PASS side ",side," spike rebound remains available for coverage")
		game.begin_point()
		game.phase=game.Phase.LIVE
		game.last_was_block=true
		var blocker:int=game.first_on(side)
		game.launch(Vector3(0.,.53,Net.NET_Z-direction*.18),Vector3(0.,0.,direction*12.),"block",blocker)
		for tick in 8:
			game.step_match(1./60.,match_scene.ground)
			if game.phase!=game.Phase.LIVE: break
		assert(game.last_point.reason=="Under the net" and game.last_point.winner==1-side)
		print("PASS blocked ball crossing under the net faults the last toucher on side ",side)
	match_scene.queue_free()
	await process_frame
	quit()
