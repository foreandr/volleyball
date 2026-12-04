extends SceneTree

# Run rendered with --script res://tools/benchmark_career_route.gd in a project
# whose custom user directory is volley-career-route-<id>. Copy my_career.cfg
# and game_options.cfg there first. The route plays and saves an official fixture.

var stage := "Career entry"
var samples := {}
var previous := 0

func _initialize() -> void:
	process_frame.connect(tick)
	run.call_deferred()

func tick() -> void:
	var now := Time.get_ticks_usec()
	if previous:
		if not samples.has(stage): samples[stage]=[]
		samples[stage].append((now-previous)*.001)
	previous=now

func mark(value:String) -> void:
	print("ROUTE ",value)
	stage=value

func settle(count:int) -> void:
	for frame in count: await process_frame

func loaded(path:String) -> void:
	while not current_scene or current_scene.scene_file_path!=path or is_instance_valid(root.get_node("MenuPresentation").loading_screen):
		await process_frame

func run() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("volley-career-route-"):
		push_error("Requires an isolated career benchmark user directory")
		quit(1)
		return
	var career=root.get_node("CareerSession")
	career.athlete_menu=true
	var story:="res://scenes/story.tscn"
	change_scene_to_file(story)
	await loaded(story)
	mark("Career home")
	await settle(90)
	mark("Open development")
	current_scene.development()
	await loaded("res://scenes/create.tscn")
	mark("Development")
	await settle(90)
	mark("Return to hub")
	current_scene.open_menu()
	await loaded(story)
	mark("League directory")
	current_scene.show_league()
	await settle(60)
	current_scene.show_athlete()
	await settle(30)
	mark("Advance calendar")
	var world:Dictionary=career.season_world()
	if career.Season.user_match(world,world.day).is_empty(): career.sim_to_match()
	current_scene.show_athlete()
	await settle(30)
	mark("Load career match")
	career.play_season_match()
	await loaded("res://scenes/offline_match.tscn")
	var page=current_scene
	if page.warmup: page.skip_warmup()
	if page.opening_rotation_pending:
		Input.action_press("ui_accept")
		while page.opening_rotation_pending: await process_frame
		Input.action_release("ui_accept")
	mark("Live career match")
	await settle(1500)
	print("CAREER_RALLIES ",page.game.rallies)
	while not page.can_sim_to_end() and page.game.phase!=page.game.Phase.FINISHED: await process_frame
	mark("Sim to result")
	if page.can_sim_to_end(): page.sim_to_end()
	while not is_instance_valid(page.match_summary): await process_frame
	mark("Match summary")
	await settle(60)
	mark("Save and rewards")
	page.on_summary_action("continue")
	while not is_instance_valid(page.match_summary.dismiss_vp) or page.match_summary.dismiss_vp.disabled: await process_frame
	mark("Postmatch return")
	page.match_summary.dismiss_vp.pressed.emit()
	await loaded(story)
	mark("Next day")
	await settle(60)
	if career.off_day_available(career.season_world()):
		mark("Load hitting practice")
		career.practice_season()
		await loaded("res://scenes/career_hitting_lesson.tscn")
		mark("Hitting practice")
		await settle(600)
	for key in samples:
		var times:Array=samples[key]
		times.sort()
		var total:=0.
		for ms:float in times: total+=ms
		print("CAREER_FPS ",key," ",JSON.stringify({"frames":times.size(),"fps":1000.*times.size()/total,"p95_ms":times[floori(times.size()*.95)],"max_ms":times[-1],"seconds":total*.001}))
	print("CAREER_COMPLETE ",career.season_world().day)
	quit()
