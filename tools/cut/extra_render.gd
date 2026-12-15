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
	var prev=-1
	var frames=[]
	for shot in shots:
		var n=int(shot[0])
		if prev!=n:
			frames=FileAccess.open(dir+str(n)+".bin",FileAccess.READ).get_var()
			for sample in frames: sample.erase("block_impact")
			prev=n
			g.replay.apply(g,frames[0],frames[0],0.)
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
			# Short post-whistle continuation for replays ending on the exact floor tick.
			if sample_time>frame and frames[-1].ball.origin.y<.2:
				var v=(frames[-1].ball.origin-frames[-3].ball.origin)*15.
				var dt=(sample_time-frame)/30.
				g.ball.global_position=frames[-1].ball.origin+Vector3(v.x*.74,-v.y*.78-4.9*dt,v.z*.74)*dt
			var aim=hit+Vector3.UP*float(shot[9])
			var eye=aim+offset+Vector3(offset.z,0,-offset.x)*t*.24
			cam.global_position=eye
			cam.look_at(aim.lerp(g.ball.global_position,.18))
			cam.fov=shot[5]
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_jpg(folder+"%04d.jpg"%i,.96)
		print("SHOT ",shot[7]," ",hit)
	quit()
