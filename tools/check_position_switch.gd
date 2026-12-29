extends "res://tools/check_career_season_match.gd"

# Every position switch keeps a full lineup, saves, and is what the next match uses.
func run() -> void:
	var career=root.get_node("CareerSession")
	career.data=ConfigFile.new()
	career.store_path="user://qa_position_switch.cfg"
	career.athlete_id="qa-position"
	career.data.set_value("selection","athlete",career.athlete_id)
	var profile:Dictionary=career.Profile.clean({"name":"Position Tester","position":"P1","country":"CA"})
	for rating in career.Profile.RATINGS: profile[rating]=85
	career.data.set_value("athletes",career.athlete_id,profile)
	assert(career.skip_tutorial("P1"))
	var failures:=0
	for role in ["M1","Libero","Setter","Opposite","M2","P2","P1","Setter","M1"]:
		var saved:bool=career.switch_position(role)
		career.data=ConfigFile.new()
		career.data.load(career.store_path)
		var world:Dictionary=career.season_world()
		var starters:Array=career.Season.lineup(world,world.user_team)
		var ok:bool=saved and world.players.user.role==role and career.profile().position==role and starters.size()==7 and world.teams[world.user_team].roster.size()==12 and "user" in starters
		failures+=int(not ok)
		print("SWITCH ",role," starters ",starters.map(func(id): return world.players[id].role)," ","ok" if ok else "BAD")
	career.simulate_season(career.Season.next_match_day(career.season_world())-career.Season.Day)
	career.athlete_menu=true
	career.developing=true
	change_scene_to_file("res://scenes/create.tscn")
	await scene_changed
	for i in 30: await process_frame
	var picker=current_scene.find_child("PositionPicker",true,false)
	failures+=int(picker==null or picker.disabled or picker.text!="Middle blocker 1")
	print("PICKER ",picker.text if picker else "missing"," disabled ",picker.disabled if picker else true)
	var hands=current_scene.find_child("HandPicker",true,false)
	hands.select(1)
	hands.item_selected.emit(1)
	for i in 30: await process_frame
	career.data=ConfigFile.new()
	career.data.load(career.store_path)
	var hand_ok:bool=career.profile().handedness=="Left" and career.season_world().players.user.profile.handedness=="Left" and current_scene.preview_player.mirror_animation
	failures+=int(not hand_ok)
	print("HAND saved and previewed left ",hand_ok)
	if DisplayServer.get_name()!="headless": root.get_texture().get_image().save_png("/tmp/shots/dev.png")
	career.developing=false
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	current_scene.show_athlete()
	current_scene.find_child("NextActivity",true,false).pressed.emit()
	await scene_changed
	var g=current_scene.game
	for i in 600:
		if i>=300: break
		await process_frame
	failures+=int(g.lineup_role(0)!=2 or not g.is_human(0) or g.human.handedness!="Left" or not g.human.mirror_animation)
	print("MATCH role index ",g.lineup_role(0)," (2 is middle blocker 1) human ",g.is_human(0)," hand ",g.human.handedness)
	print("FAIL " if failures else "PASS ","position switch")
	quit(int(failures>0))
