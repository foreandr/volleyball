extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/story_animations.tscn")
	await scene_changed
	current_scene.start_demo_match(6,false,true)
	for i in 150: await process_frame
	var game=current_scene.demo_match
	var first:int=game.rallies
	var samples:Array[float]=[]
	var previous:=Time.get_ticks_usec()
	while samples.size()<2400 or (game.rallies-first<2 and samples.size()<4800):
		await process_frame
		var now:=Time.get_ticks_usec()
		samples.append((now-previous)*.001)
		previous=now
	samples.sort()
	var passed:bool=game.six_on_six() and game.rallies-first>=2
	print("LIVE_6V6 ",JSON.stringify({"passed":passed,"frames":samples.size(),"rallies_advanced":game.rallies-first,
		"fps":1000.*samples.size()/samples.reduce(func(a,b):return a+b,0.),"p95_ms":samples[floori(samples.size()*.95)],"max_ms":samples.back()}))
	quit(0 if passed else 1)
