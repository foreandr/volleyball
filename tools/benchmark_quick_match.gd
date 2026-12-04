extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var story:=root.get_node("StorySession")
	story.offline_size=6
	story.offline_away_size=6
	story.offline_controller=-1
	var args:=OS.get_cmdline_user_args()
	var match_seed:=int(args[0]) if not args.is_empty() else 5006
	seed(match_seed)
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page:=current_scene
	var game:Node=page.game
	game.win_score=5
	game.sets_to_win=1
	game.set_spectator(true)
	var trace:=root.get_node("InteractionTrace")
	trace.work_us={}
	var started:=Time.get_ticks_usec()
	var frames:=0
	var last:=started
	var worst:=0
	var phase_times:Dictionary={}
	var previous_state:="ready"
	var times:=PackedFloat64Array()
	var old_score:=[0,0]
	while game.phase!=game.Phase.FINISHED and frames<36000:
		await process_frame
		if frames==0:
			started=Time.get_ticks_usec()
			last=started
			trace.work_us={}
		else:
			var now:=Time.get_ticks_usec()
			times.append((now-last)*.001)
			if not phase_times.has(previous_state): phase_times[previous_state]=[]
			phase_times[previous_state].append((now-last)*.001)
			worst=maxi(worst,now-last)
			last=now
		previous_state="replay" if game.replay.active else str(game.Phase.keys()[game.phase])
		frames+=1
		if game.score!=old_score:
			print("POINT ",game.score)
			old_score=game.score.duplicate()
	var elapsed:=last-started
	times.sort()
	for state in phase_times:
		var samples:Array=phase_times[state]
		samples.sort()
		var total:=0.
		for ms in samples: total+=ms
		print("PHASE ",state," n=",samples.size()," avg_ms=",total/samples.size()," p95_ms=",samples[floori(samples.size()*.95)]," max_ms=",samples[-1])
	print("FIVE_RESULT ",JSON.stringify({"seed":match_seed,"fps":times.size()*1e6/elapsed,"over_12_5_ms":times.size()-times.bsearch(12.5,false),"score":game.score,"finished":game.phase==game.Phase.FINISHED,"frames":times.size(),"wall_us":elapsed,"p95_ms":times[floori(times.size()*.95)],"max_us":worst,"exclusive_us":trace.work_us if DisplayServer.get_name()=="headless" else {}}))
	quit(int(game.phase!=game.Phase.FINISHED))
