extends SceneTree
func _initialize():run.call_deferred()
func run():
	var dir=OS.get_environment("CUT")+"/"
	if dir=="/" or not "qa_pipe" in OS.get_user_data_dir():quit(2);return
	# Source artwork in CUT from https://cdn.jsdelivr.net/npm/simple-icons@11.15.0/icons/{steam,xbox}.svg
	for logo in ["steam","xbox"]:
		var im=Image.new()
		var svg=FileAccess.get_file_as_string(dir+logo+".svg").replace("<path","<path fill='#ffffff'")
		assert(im.load_svg_from_string(svg,12.)==OK)
		im.save_png(dir+logo+".png")
	var career=root.get_node("CareerSession")
	if not career.rename_athlete("Eli","Navarro"):quit(3);return
	career.athlete_menu=true
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	for k in 18:await RenderingServer.frame_post_draw
	root.get_node("GameRecording").plate_panel.hide()
	root.get_node("MenuPresentation").song_card.hide()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(dir+"navarro.jpg",.98)
	if "--profile-only" in OS.get_cmdline_user_args():quit();return
	change_scene_to_file("res://scenes/cpu_serve_lab.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	page.manual_mode=false
	var vp=SubViewport.new()
	vp.size=Vector2i(1920,1080)
	vp.world_3d=page.camera.get_world_3d()
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_2X
	root.add_child(vp)
	var cam=Camera3D.new()
	vp.add_child(cam)
	cam.current=true
	for j in 2:
		var folder=dir+"toss"+str(j)+"/"
		DirAccess.make_dir_recursive_absolute(folder)
		page.toss_hands=j
		page.change_style(j)
		page.toss_guide.hide()
		page.aim_marker.hide()
		page.server_marker.hide()
		var origin=page.server.global_position
		print("start ",origin)
		for i in 78:
			page.step_jump_serve(1./40.)
			var ball=page.driver.ball.global_position
			var aim=page.server.global_position+Vector3(0,1.32,.25)
			aim.y=clampf(lerpf(aim.y,ball.y,.36),1.28,3.6)
			var offset=Vector3(-2.25,.25,2.38) if j==0 else Vector3(1.38,.15,3.05)
			cam.global_position=aim+offset
			cam.look_at(aim)
			cam.fov=42.
			if i%10==0:print(i," ",ball)
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_jpg(folder+"%04d.jpg"%i,.96)
	quit()
