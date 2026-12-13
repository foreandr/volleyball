extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	var g=page.game
	page.set_process(false)
	var options=root.get_node("StorySession").game_options
	var was=options.get_value("video","block_highlight",true)
	options.set_value("video","block_highlight",true)
	g.begin_point()
	g.mark_contact(0,"hand")
	var snap=g.block_impact
	var t=g.match_clock
	g.show_block_impact(snap,t+.08)
	if DisplayServer.get_name()!="headless":
		var cam=Camera3D.new()
		g.add_child(cam)
		var center=g.human.global_position+Vector3.UP*1.42
		cam.global_position=center+Vector3(.6,.2,2.4)
		cam.look_at(center)
		cam.make_current()
		for j in 4: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://work/contact_glow.png")
	var light=g.impact_light.lights[0]
	assert(light.paired and light.targets.size()>0 and light.material.get_shader_parameter("strength")>.8)
	assert(light.material.get_shader_parameter("paired"))
	g.match_clock+=.1
	g.mark_contact(1,"forearm")
	assert(g.impact_light.lights.size()==2 and snap.contacts.size()==1)
	assert(g.impact_light.lights[1].paired)
	g.show_block_impact(snap,t+.36)
	assert(g.impact_light.lights.size()==1 and light.material.get_shader_parameter("strength")<.4)
	g.show_block_impact(snap,t+.5)
	assert(g.impact_light.lights.is_empty() and light.targets.is_empty())
	g.show_block_impact({"time":t,"part":"forearm","actor":0,"side":1},t+.1)
	assert(not g.impact_light.lights[0].paired)
	options.set_value("video","block_highlight",false)
	g.show_block_impact(snap,t+.1)
	assert(g.impact_light.lights.is_empty())
	options.set_value("video","block_highlight",was)
	print("GLOW PASS paired, overlap, replay, fade, old block, toggle")
	quit()
