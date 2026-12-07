extends SceneTree

const Net = preload("res://scripts/net_collision.gd")

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	const Shots=preload("res://scripts/cpu_attack_shots.gd")
	for play in [[Vector3(2.894,3.136,3.181),Vector3(-1.085,-4.455,4.732)], [Vector3(-4.105,3.306,1.890),Vector3(1.884,-2.061,6.036)]]:
		var contact:Vector3=play[0]
		var motion:Vector3=play[1]
		var adjusted:=Shots.lift_over_tape(contact,motion,10.,30)
		assert(not Shots.clears_tape(contact,motion,10.) and Shots.playable_drive(contact,adjusted,10.))
		assert(is_equal_approx(motion.length(),adjusted.length()))
	print("PASS both recorded CPU fingertip drives clear the tape at measured speed")
	var page = load("res://scenes/block_defense_scenario.tscn").instantiate()
	var directory := "user://net_attack_test-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	page.incident_directory = directory
	root.add_child(page)
	page.set_process(false)
	await process_frame
	var game = page.game
	await check_dig_miss(page,directory)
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
	check_montage_save(page,true)
	page.toggle_match_replay()
	assert(not game.replay.active)
	check_montage_save(page,false)
	for step in 4:
		game.tick_match(tick,page.ground)
		if game.match_clock>frozen: break
	assert(game.match_clock>frozen)
	await process_frame
	assert(not game.replay.active and DirAccess.get_files_at(directory).size()==2,
		"Replay active: %s, saved files: %s"%[game.replay.active,DirAccess.get_files_at(directory)])
	for entry in entries: DirAccess.remove_absolute(directory.path_join(entry))
	DirAccess.remove_absolute(directory)
	print("PASS net attack paused on impact frame, archived editable replay, resumed once")
	await check_incident(page,directory,"under_net")
	await check_incident(page,directory,"soft_middle_wide")
	await check_incident(page,directory,"defender_180")
	await check_incident(page,directory,"missed_set_attack")
	check_floor_spin(page)
	quit()

func check_incident(page, directory:String, kind:String) -> void:
	var game = page.game
	assert(game.start_attack_plan(3,1,{"middle":1},true))
	var hitter:int=game.front_middle(0)
	game.phase=game.Phase.LIVE
	match kind:
		"under_net":
			game.launch(Vector3(0,.90,Net.NET_Z-.6),Vector3(0,0,11),"dump",0)
		"soft_middle_wide":
			game.flight_kind="set"
			game.expected_hitter=hitter
			game.launch(Vector3(1.3,3.0,3.3),Vector3(5.5,0,10),"spike",hitter)
		"defender_180":
			game.launch(Vector3(0,3.4,3.1),Vector3(0,0,8),"spike",0)
			for step in 4: game.tick_match(1./120.,page.ground)
			var defender:int=game.first_on(1)
			game.cpu_choice=defender
			game.players[defender].rotation.y=PI
			var roots:Dictionary={defender:Transform3D.IDENTITY}
			game.check_defender_turn(roots)
			game.check_defender_turn(roots)
		"missed_set_attack":
			var setter:int=game.first_on(0)+game.lineup_roles[0].find(0)
			game.launch(Vector3(0,2.5,2),Vector3.UP*2.,"set",setter,0.,hitter,Vector3(1,3.2,3))
			for step in 4: game.tick_match(1./120.,page.ground)
			var driver:Node3D=game.attackers[0]
			driver.swing_drive_started=driver.clock-driver.swing_drive_duration-.13
	for step in 130:
		game.tick_match(1./120.,page.ground)
		await process_frame
		if game.replay.active: break
	assert(game.replay.active and not game.replay.playing,kind)
	for task in game.highlight_writes: WorkerThreadPool.wait_for_task_completion(task)
	game.highlight_writes.clear()
	var files := DirAccess.get_files_at(directory)
	assert(files.size()==2,kind)
	for entry in files:
		if entry.ends_with(".json"):
			var details:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(entry)))
			assert(details.type==kind,kind)
			assert(details.frame_count>=2 and FileAccess.file_exists(details.replay),kind)
	for entry in files: DirAccess.remove_absolute(directory.path_join(entry))
	DirAccess.remove_absolute(directory)
	page.toggle_match_replay()
	print("PASS incident ",kind," opens automatic replay")

func check_dig_miss(page: Node, directory:String) -> void:
	var game = page.game
	assert(game.start_attack_plan(3,1,{"middle":1},true))
	game.phase=game.Phase.LIVE
	game.launch(Vector3(2.8,3.4,3.1),Vector3(0,0,5),"spike",0)
	game.begin_ball_bounce()
	game.award(0,"Ball down")
	await process_frame
	assert(not game.replay.active and not paused)
	assert(not DirAccess.dir_exists_absolute(directory) or DirAccess.get_files_at(directory).is_empty())
	print("PASS untouched attack ends with no dig replay alert")

func check_montage_save(page: Node, reviewing: bool) -> void:
	var game=page.game
	var saved_frame: int=game.replay.index if reviewing else game.replay.current.size()-1
	var path: String=page.save_replay_for_montage()
	assert(not path.is_empty() and game.replay.active==reviewing)
	var file:=FileAccess.open(path,FileAccess.READ)
	var recording: Dictionary=file.get_var()
	file.close()
	DirAccess.remove_absolute(path)
	assert(recording.frames.size()>=2 and recording.evidence.highlight=="montage candidate")
	assert(recording.evidence.frame==saved_frame)
	var subject:Vector3=recording.frames[saved_frame].ball.origin
	subject.y=clampf(subject.y,1.2,3.4)
	assert(recording.evidence.camera_focus.is_equal_approx(subject))
	assert(recording.evidence.camera.is_equal_approx(recording.evidence.camera.looking_at(subject)))
	assert(is_equal_approx(recording.evidence.fov,51.))
	print("PASS montage candidate via ", "replay" if reviewing else "live match")

func check_floor_spin(page: Node) -> void:
	var game=page.game
	assert(game.start_attack_plan(3,1,{"left":2},true))
	game.lab_incidents=false
	game.phase=game.Phase.LIVE
	game.launch(Vector3(0.,2.,6.),Vector3(0.,-5.,6.),"spike",0,4.)
	var before: float=game.ball_spin.length()
	game.begin_ball_bounce()
	game.award(0,"Ball down")
	var floor_pose: Basis=game.ball.global_basis
	assert(game.ball_spin.length()>0. and game.ball_spin.length()<before)
	game.tick_match(1./60.,page.ground)
	assert(not floor_pose.is_equal_approx(game.ball.global_basis))
	assert(game.replay.current.back().match_ball.basis.is_equal_approx(game.ball.global_basis))
	assert(game.ball_spin.length()>0. and game.ball_spin.length()<before)
	print("PASS floor rebound preserves spin and records ball rotation in replay")
