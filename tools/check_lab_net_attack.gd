extends SceneTree

const Net = preload("res://scripts/net_collision.gd")

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var page = load("res://scenes/block_defense_scenario.tscn").instantiate()
	var directory := "user://net_attack_test-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	page.net_attack_directory = directory
	root.add_child(page)
	page.set_process(false)
	await process_frame
	var game = page.game
	assert(game.start_attack_plan(3,1,{"left":2},true))
	page.running = true
	game.phase = game.Phase.LIVE
	game.launch(Vector3(0,1.45,Net.NET_Z-.7),Vector3(0,0,11),"spike",0)
	var tick := 1.0/120.0
	for step in 20:
		game.tick_match(tick,page.ground)
		await process_frame
		if game.replay.active: break
	assert(game.replay.active and not game.replay.playing)
	assert(game.replay.index==game.replay.frames.size()-1)
	assert(game.replay.frames.back().time==game.match_clock)
	var frozen:float=game.match_clock
	for step in 3:
		game.tick_match(tick,page.ground)
		assert(game.match_clock==frozen)
	for task in game.highlight_writes:
		WorkerThreadPool.wait_for_task_completion(task)
	game.highlight_writes.clear()
	var entries := DirAccess.get_files_at(directory)
	assert(entries.size()==2)
	var manifest := entries[0] if entries[0].ends_with(".json") else entries[1]
	var incident:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(manifest)))
	assert(incident.frame_count>=2 and FileAccess.file_exists(incident.replay))
	var saved:Dictionary=FileAccess.open(incident.replay,FileAccess.READ).get_var()
	assert(saved.frames.back().time==frozen and saved.evidence.flight=="spike")
	page.toggle_match_replay()
	assert(not game.replay.active)
	game.tick_match(tick,page.ground)
	assert(game.match_clock>frozen)
	await process_frame
	assert(not game.replay.active and DirAccess.get_files_at(directory).size()==2)
	for entry in entries: DirAccess.remove_absolute(directory.path_join(entry))
	DirAccess.remove_absolute(directory)
	print("PASS net attack paused on impact frame, archived editable replay, resumed once")
	quit()
