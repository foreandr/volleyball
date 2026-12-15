extends SceneTree
func _initialize():run.call_deferred()
func run():
	if OS.get_environment("CUT").is_empty() or not "qa_pipe" in OS.get_user_data_dir():quit(2);return
	change_scene_to_file("res://scenes/local_duel.tscn")
	await scene_changed
	var c=current_scene
	c.set_process_input(false)
	if DisplayServer.get_name()!="headless":root.get_node("GameRecording").plate_panel.hide()
	if not "game" in c:quit(1);return
	for key in [KEY_A,KEY_RIGHT]:
		var ev=InputEventKey.new()
		ev.keycode=key
		ev.pressed=true
		c._input(ev)
	print("JOIN ",c.game.team_calls)
	if c.game.team_calls!=["left","right"]:quit(1);return
	var path=OS.get_environment("CUT")+"/duel/"
	DirAccess.make_dir_recursive_absolute(path)
	var flight=-1
	for i in 1800:
		if DisplayServer.get_name()=="headless":await process_frame
		else:await RenderingServer.frame_post_draw
		if c.game.flight_number!=flight:
			print("PLAY ",i," ",c.game.flight_kind," ",c.game.last_player)
			flight=c.game.flight_number
		if DisplayServer.get_name()!="headless" and i<205:root.get_texture().get_image().save_jpg(path+"%04d.jpg"%i,.96)
		if c.game.rallies>0:
			print("POINT ",c.game.score)
			quit()
			return
	quit(1)
