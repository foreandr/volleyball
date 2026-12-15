extends SceneTree
func _initialize():
	run.call_deferred()

func snap(tag):
	for i in 7:await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("CUT")+"/"+tag+".jpg",.95)

func tap(node,id,b):
	var ev=InputEventJoypadButton.new()
	ev.device=id
	ev.button_index=b
	ev.pressed=true
	node._input(ev)

func press_pad(id,b):
	var ev=InputEventJoypadButton.new()
	ev.device=id
	ev.button_index=b
	ev.pressed=true
	root.push_input(ev)
	ev.pressed=false
	root.push_input(ev)

func run():
	if not "qa_pipe" in OS.get_user_data_dir():quit(2);return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var m=current_scene
	var session=root.get_node("StorySession")
	for choice in [-1,0,1]:
		var browser=load("res://scripts/league_browser.gd").new()
		root.add_child(browser)
		if choice>=0:browser.seats[choice]=9
		browser.devices=[4,9]
		browser.configure(false,func():pass,func():pass)
		await snap("picker"+str(choice))
		var side=maxi(0,choice)
		assert(browser.selectors[side].has_focus())
		press_pad(9,JOY_BUTTON_DPAD_UP)
		assert(browser.leagues.has_focus() or browser.formats.has_focus())
		press_pad(9,JOY_BUTTON_DPAD_DOWN)
		assert(browser.selectors[side].has_focus())
		var before=browser.club_ids.duplicate()
		press_pad(9,JOY_BUTTON_DPAD_RIGHT)
		assert(browser.club_ids[side]!=before[side] and browser.selectors[side].has_focus())
		press_pad(9,JOY_BUTTON_LEFT_SHOULDER if side else JOY_BUTTON_RIGHT_SHOULDER)
		press_pad(9,JOY_BUTTON_DPAD_DOWN)
		assert(root.gui_get_focus_owner().text=="Roster")
		press_pad(9,JOY_BUTTON_DPAD_UP)
		assert(browser.selectors[1-side].has_focus())
		press_pad(9,JOY_BUTTON_DPAD_LEFT)
		assert(browser.club_ids[1-side]!=before[1-side])
		var picks=browser.club_ids.duplicate()
		for team in 2:
			var roster=browser.body.find_child("Roster"+str(team),true,false)
			roster.grab_focus()
			press_pad(9,JOY_BUTTON_A)
			assert(browser.roster_page.get_child(1).get_child_count()==10)
			assert(browser.roster_page.get_child(2).get_child_count()==browser.database.teams[picks[team]].roster.size())
			press_pad(9,JOY_BUTTON_B)
			assert(roster.has_focus() and browser.club_ids==picks)
		browser.start.pressed.emit()
		assert(session.offline_controller==choice)
		assert(session.offline_roster.size()==session.offline_size*2)
		print("PASS seat ",choice)
		root.remove_child(browser)
		browser.queue_free()
	m.show_quick_play()
	await snap("sides")
	var panel=m.column.get_node("Devices") if m.column.has_node("Devices") else m.column.find_child("Devices",true,false).get_parent()
	panel.set_devices([4,9])
	assert(panel.seats==[-2,-2])
	tap(panel,9,JOY_BUTTON_DPAD_LEFT)
	assert(panel.seats==[9,-2])
	tap(panel,4,JOY_BUTTON_DPAD_RIGHT)
	assert(panel.seats==[9,4])
	await snap("two")
	panel.advance.pressed.emit()
	await snap("clubs")
	var menu=m.quick_browser
	var old=menu.club_ids.duplicate()
	tap(menu,4,JOY_BUTTON_DPAD_RIGHT)
	assert(old[0]==menu.club_ids[0] and old[1]!=menu.club_ids[1])
	tap(menu,9,JOY_BUTTON_DPAD_LEFT)
	assert(old[0]!=menu.club_ids[0])
	await snap("picked")
	tap(menu,9,JOY_BUTTON_A)
	assert(menu.confirmed==[true,false])
	tap(menu,4,JOY_BUTTON_A)
	await scene_changed
	await snap("court")
	var c=current_scene
	assert(c.devices==[9,4])
	assert(c.game.side_names[0]==session.offline_clubs[0].name)
	assert(c.game.side_names[1]==session.offline_clubs[1].name)
	tap(c,9,JOY_BUTTON_X)
	tap(c,4,JOY_BUTTON_B)
	assert(c.game.team_calls==["left","right"])
	print("PASS split ",c.game.side_names," ",c.devices)
	quit()
