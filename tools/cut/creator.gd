extends SceneTree
var dir=OS.get_environment("CUT")+"/"
func _initialize():
	run.call_deferred()
func snap(tag):
	for i in 12:await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(dir+tag+".jpg",.97)
	print(tag)
func run():
	if OS.get_environment("CUT").is_empty() or not "qa_pipe" in OS.get_user_data_dir():quit(2);return
	var career=root.get_node("CareerSession")
	career.athlete_menu=true
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	await snap("career")
	career.developing=true
	change_scene_to_file("res://scenes/create.tscn")
	await scene_changed
	await snap("ratings")
	if OS.get_environment("PERKS_ONLY")=="1":
		current_scene.open_perks("Arm swing",0)
		await snap("perkboard12")
		quit()
		return
	career.developing=false
	change_scene_to_file("res://scenes/create.tscn")
	await scene_changed
	await snap("designer")
	var c=current_scene
	c.set_process(false)
	var actor=c.preview_player
	var vp=c.preview_camera.get_viewport()
	c.preview.stretch=false
	vp.size=Vector2i(1920,1080)
	vp.msaa_3d=Viewport.MSAA_4X
	vp.transparent_bg=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dir+"kit16")
	var original_scale=actor.model.scale
	# Lock the pose and orbit the torso at an even step per output frame.
	actor.set_process(false)
	actor.animator.active=false
	for mod in actor.find_children("*","SkeletonModifier3D",true,false):mod.active=false
	var skeleton=actor.skeleton
	var pose=[]
	for bone in skeleton.get_bone_count():pose.append(skeleton.get_bone_pose(bone))
	var previous=-1
	# Three looks, one per beat, using the editor's absolute frame clock.
	var frames_per_beat=30.*60./145.
	var first=ceili(7.*frames_per_beat)
	var count=ceili(10.*frames_per_beat)-first
	for i in count:
		var phase=(first+i)/frames_per_beat-7.
		var k=[2,3,0][floori(phase)]
		if k!=previous:
			previous=k
			actor.model.scale=original_scale
			var p=c.profile.duplicate(true)
			p.name="MAYA RIVERS" if k in [1,3] else "ALEX RIVERS"
			p["Beard"]="None"
			p["Moustache"]="None"
			p["Facial hair"]="Clean-shaven"
			p.jersey_number=7
			p["Headwear"]=["None","None","Cap","None"][k]
			p["Hair"]=["Buzz cut","Long ponytail","Side part","Buns"][k]
			p["Sunglasses"]="Sport" if k==2 else "None"
			p["Underlayer"]="None"
			actor.apply_profile(p)
			var color=Color(["176cc4","ef4233","171e30","0c938d"][k])
			actor.team_color=color
			preload("res://scripts/practice_kit.gd").match_uniform(actor,color,Color.WHITE)
			if k in [1,3]:
				actor.model.scale=original_scale*Vector3(.87,.965,.91)
		for bone in pose.size():skeleton.set_bone_pose(bone,pose[bone])
		var head=skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin)
		var torso=skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("spine_02")).origin)
		# Ease through the outfit changes without stopping or reversing.
		var turn=phase-.48*sin(TAU*phase)/TAU
		c.orbit_yaw=PI*(turn/3.-.5)
		c.orbit_pitch=.02
		c.view_focus=torso.lerp(head,.37)
		c.view_focus.y=head.y-.38
		c.view_distance=2.25
		c.update_camera()
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(dir+"kit16/%04d.png"%i)
	if OS.get_environment("KIT_ONLY")=="1":quit();return
	var world=c.preview_camera.get_parent()
	for light in world.find_children("*","Light3D",true,false):light.visible=false
	for env in world.find_children("*","WorldEnvironment",true,false):env.environment.ambient_light_energy=.014
	var key=DirectionalLight3D.new()
	world.add_child(key)
	key.rotation_degrees=Vector3(-14,77,0)
	key.light_energy=1.3
	key.shadow_enabled=true
	var rim=DirectionalLight3D.new()
	world.add_child(rim)
	rim.rotation_degrees=Vector3(-15,-127,0)
	rim.light_color=Color("ff0620")
	rim.light_energy=2.
	var fs=FileAccess.open(dir+"0.bin",FileAccess.READ).get_var()
	for k in [0,1,3,5,6,7,9,10]:
		var p=fs[0].actors[k].profile
		actor.apply_profile(p)
		await RenderingServer.frame_post_draw
		var rig=actor.skeleton
		for j in 3:
			var head=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)
			c.orbit_yaw=[-.17,.50,-.65][j]
			c.orbit_pitch=0.
			c.view_focus=head+Vector3.UP*(.084 if j else -.035)
			c.view_distance=[.72,.31,.43][j]
			c.update_camera()
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png(dir+"face%d-%d.png"%[k,j])
	quit()
