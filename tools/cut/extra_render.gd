extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var dir=OS.get_environment("CUT")+"/"
	if OS.get_environment("CUT").is_empty() or not "qa_pipe" in OS.get_user_data_dir():quit(2);return
	var size=int(OS.get_environment("TEAMCOUNT"))
	if size not in [0,2,4]:quit(2);return
	if size==0:
		root.get_node("CareerSession").play_season_match()
	else:
		var session=root.get_node("StorySession")
		session.offline_controller=-1
		session.offline_size=size
		session.offline_away_size=size
		session.offline_roster.clear()
		session.offline_clubs.clear()
		session.match_preferences.set_value("match","exhibition",{"venue":3 if size==2 else (1 if size==4 else 0),"crowd":0})
		seed(301+size)
		for i in range(size*2):
			var p=load("res://scripts/player_profile.gd").generate()
			p.position=["Setter","P1","M1","Opposite","P2","M2"][i%size]
			p.jersey_number=i+1
			session.offline_roster.append(load("res://scripts/career_cheats.gd").boost(p,true,false))
		change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page=current_scene
	for k in 8: await process_frame
	page.set_process(false)
	var g=page.game
	g.spectator=true
	g.replay.active=true
	g.flight_guide.hide()
	for actor in g.players+g.replay_extras:
		for anim in actor.find_children("*","AnimationPlayer",true,false):anim.active=false
		for mod in actor.find_children("*","SkeletonModifier3D",true,false):mod.active=false
	g.replay.show_analysis=false
	g.serve.ball.hide()
	g.serve.path_preview.hide()
	for actor in g.players: actor.animator.active=false
	g.player_label.hide()
	g.aim_ring.hide()
	g.trajectory_node.hide()
	for node in page.find_children("*","Label3D",true,false):
		if node in g.key_labels or node in g.animation_labels:node.hide()
	var vp=SubViewport.new()
	vp.size=Vector2i(1920,1080)
	vp.world_3d=page.camera.get_world_3d()
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.msaa_3d=Viewport.MSAA_2X
	root.add_child(vp)
	var cam=Camera3D.new()
	vp.add_child(cam)
	cam.current=true
	print("COURT ",page.camera.global_position," ",g.frames[0].global_position," ",g.frames[1].global_position)
	var shots=JSON.parse_string(FileAccess.get_file_as_string("res://tools/cut/angles"+str(size)+".json"))
	var rebound=OS.get_environment("BOUNCE")=="1"
	if rebound:
		# Sample center, camera offset, lens, count, clip, duration, target.
		shots={
			0:[[29,167,-9,4,6,53,49,"drive9",18,0,0,1.7,8],
			   [17,409,8,4.6,5,54,49,"angle9",18,0,1.85,1.9,.35],
			   [20,301,-4.8,1.5,3.8,48,49,"roof9",17,0,-3.2,1.9,5.85],
			   [28,439,2.3,2.35,6,51,49,"seal9",17,0,-1.8,1.68,5.3]],
			4:[[405,182,-5.1,1.7,3.6,52,49,"line9",14,0,-3.5,1.9,5.4]],
			2:[[203,186,10,4,-5,54,50,"sand9",24,0,0,1.8,3.8]]
		}[size]
	var prev=-1
	var frames=[]
	for shot in shots:
		var n=int(shot[0])
		if prev!=n:
			frames=FileAccess.open(dir+str(n)+".bin",FileAccess.READ).get_var()
			for sample in frames: sample.erase("block_impact")
			prev=n
			g.replay.apply(g,frames[0],frames[0],0.)
		var events=JSON.parse_string(FileAccess.get_file_as_string(dir+str(n)+".json"))
		var xyz=events[-1][3].trim_prefix("(").trim_suffix(")").split_floats(",")
		var landing=Vector3(xyz[0],xyz[1],xyz[2])
		var at=clampi(int(shot[1]),0,frames.size()-1)
		var hit=frames[at].ball.origin
		if shot.size()>10: hit=Vector3(shot[10],shot[11],shot[12])
		var offset=Vector3(shot[2],shot[3],shot[4])
		var count=int(shot[6])
		var folder=dir+str(shot[7])+"/"
		DirAccess.make_dir_recursive_absolute(folder)
		for i in count:
			var t=float(i)/max(1,count-1)-.5
			var sample_time=at+t*float(shot[8])
			var frame=clampf(sample_time,0,frames.size()-1)
			var a=frames[int(frame)]
			var b=frames[mini(int(frame)+1,frames.size()-1)]
			g.replay.apply(g,a,b,frame-floor(frame))
			preload("res://tools/cut/rebound.gd").finish(g,frames,sample_time,landing,.37 if size==2 else .74,.42 if size==2 else .70)
			g.indicators.hide()
			g.aim_ring.hide()
			for tag in g.key_labels:tag.hide()
			var aim=hit+Vector3.UP*float(shot[9])
			var eye=aim+offset+Vector3(offset.z,0,-offset.x)*t*.24
			cam.global_position=eye
			var follow=.18
			cam.fov=shot[5]
			if rebound:
				follow=.54
				if n in [29,17]:
					follow=.72
					cam.fov=32.
				elif size==0:cam.fov=43.
				elif size==4:cam.fov=46.
			cam.look_at(aim.lerp(g.ball.global_position,follow))
			if rebound and i>=count-17:print(shot[7]," ",i," ",g.ball.global_position," ",cam.unproject_position(g.ball.global_position))
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_jpg(folder+"%04d.jpg"%i,.96)
		print("SHOT ",shot[7]," ",hit)
	quit()
