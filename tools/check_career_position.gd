extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var career=root.get_node("CareerSession")
	career.store_path="user://position-check-%d.cfg"%OS.get_process_id()
	career.data=ConfigFile.new()
	career.athlete_id=""
	var profile=career.base_profile()
	profile.name="Test Middle"
	assert(career.create_athlete(profile))
	var vp:int=career.balance()
	assert(not career.skip_tutorial("unknown"))
	career.choose_start_position=true
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	await process_frame
	assert(current_scene.screen=="Choose your position")
	current_scene.column.find_child("Keeptutorial",true,false).pressed.emit()
	assert(not career.league_started())
	current_scene.column.find_child("Skiptutorial",true,false).pressed.emit()
	current_scene.column.find_child("Middleblocker1",true,false).pressed.emit()
	assert(current_scene.screen=="ATHLETE" and career.league_started())
	assert(career.balance()==vp and not career.skip_tutorial("M2"))
	var saved:=ConfigFile.new()
	assert(saved.load(career.store_path)==OK)
	var world:Dictionary=saved.get_value("seasons",career.athlete_id)
	assert(world.players.user.role=="M1" and world.teams[world.user_team].roster.count("user")==1)
	assert(saved.get_value("athletes",career.athlete_id).position=="M1")
	print("PASS optional tutorial, position selection, VP, season enrollment and reload")
	DirAccess.remove_absolute(career.store_path)
	quit()
