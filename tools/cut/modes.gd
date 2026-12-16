extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var dir=OS.get_environment("CUT")+"/"
	if OS.get_environment("CUT").is_empty() or not "qa_pipe" in OS.get_user_data_dir():quit(2);return
	# The replay has two players per side, ordered by team.
	var size=2
	var session=root.get_node("StorySession")
	session.offline_controller=-1
	session.offline_size=size
	session.offline_away_size=size
	session.offline_roster.clear()
	session.offline_clubs.clear()
	session.match_preferences.set_value("match","exhibition",{"venue":3,"crowd":0})
	seed(301+size)
	for i in range(size*2):
		var p=load("res://scripts/player_profile.gd").generate()
		p.position=["Setter","P1"][i%size]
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
	var frames=FileAccess.open(dir+"203.bin",FileAccess.READ).get_var()
	for f in frames:f.erase("block_impact")
	g.replay.apply(g,frames[0],frames[0],0.)
	g.indicators.hide()
	var court=page.crowd_court
	var old_lines=[]
	var short_lines=[]
	for child in court.get_children():
		if child is Node3D and "background_actor" in child:child.hide()
		if child is MeshInstance3D and child.mesh is BoxMesh and child.position.x>5.6 and absf(child.position.z-4)<.55 and child.position.y<2.1:child.hide()
	for node in court.get_children():
		if node is MeshInstance3D and node.mesh is BoxMesh:
			var dims=node.mesh.size
			if absf(node.position.y-.045)<.001:
				old_lines.append(node)
				node.hide()
			elif absf(node.position.x)==5 and dims.y<.2:
				node.position.x=signf(node.position.x)*4.5
	court.get_node("Floorboard0").material_override.set_shader_parameter("court_half_size",Vector2(4.5,3))
	var tape=court.material("0b4d80")
	for side in [-1,1]:
		short_lines.append(court.box("ShortBaseline",Vector3(9.06,.009,.075),Vector3(0,.048,4+3*side),tape))
		short_lines.append(court.box("ShortSideline",Vector3(.075,.009,6.06),Vector3(4.5*side,.048,4),tape))
	for actor in g.replay_extras:actor.hide()
	var events=JSON.parse_string(FileAccess.get_file_as_string(dir+"203.json"))
	var xyz=events[-1][3].trim_prefix("(").trim_suffix(")").split_floats(",")
	var landing=Vector3(xyz[0],xyz[1],xyz[2])
	for kind in ["shortcourt9","vollace"]:
		if kind=="vollace" and OS.get_environment("BOUNCE")=="1":break
		var folder=dir+kind+"/"
		DirAccess.make_dir_recursive_absolute(folder)
		if kind=="vollace":
			for line in short_lines:line.hide()
			for line in old_lines:line.show()
			court.get_node("Floorboard0").material_override.set_shader_parameter("court_half_size",Vector2(5,9))
		var count=54 if kind=="shortcourt9" else 96
		for i in count:
			var u=i/float(count-1)
			var t=174.+24.*u if kind=="shortcourt9" else 78.
			var a=frames[mini(int(t),frames.size()-1)]
			var b=frames[mini(int(t)+1,frames.size()-1)]
			g.replay.apply(g,a,b,t-floor(t))
			for child in court.get_children():
				if child is Node3D and "background_actor" in child:child.hide()
			for node in g.key_labels+g.replay_extras:node.hide()
			for actor in g.players:actor.show()
			if kind=="shortcourt9":
				preload("res://tools/cut/rebound.gd").finish(g,frames,t,landing,.35,.35)
				for j in 4:
					var p=g.players[j]
					if i%12==0:print(i," actor ",j," ",p.global_position)
					if j==0:
						p.global_position.z=maxf(1.18,p.global_position.z)
					else:
						p.global_position.z=clampf(p.global_position.z,1.26,3.66) if j==1 else clampf(p.global_position.z,4.28,6.55)
						if j==3:
							p.global_position.x=2.48+.65*u
							p.global_position.z=6.24-.27*u
						elif j==1:
							p.global_position.x=-2.38+.32*u
							p.global_position.z=1.63+.26*u
				cam.global_position=Vector3(3.5-1.8*u,10.5,-5.7)
				cam.look_at(Vector3(0,.92,4))
				cam.fov=40.
			else:
				g.players[1].hide()
				g.players[3].hide()
				var beat=u*3.38-.19
				var targets=[-2.65,-2.25,2.65,2.25,-2.65,-2.25]
				for side in 2:
					var phase=wrapf(beat-side,-1.,1.)
					var age=sin(phase*PI*.5)
					var idx=78.+age*11.
					var l=frames[int(idx)].actors[0]
					var h=frames[int(idx)+1].actors[0]
					var player=g.players[side*2]
					var chase=beat-side
					var travel=smoothstep(.27,1.94,chase)
					var x=lerpf(targets[1+side],targets[3+side],travel)
					if chase<0.:x=lerpf(-targets[1+side],targets[1+side],smoothstep(-1.45,-.04,chase))
					player.transform=Transform3D(Basis.IDENTITY,Vector3(0,.04,.04))
					player.global_position.x=x
					player.model.transform=l.model.interpolate_with(h.model,idx-floor(idx))
					var rig=player.skeleton
					for k in rig.get_bone_count():
						rig.set_bone_pose(k,l.bones[k].interpolate_with(h.bones[k],idx-floor(idx)))
					# Use approach footwork between platforms, blending out at each reception.
					var stride=138.+fposmod((beat+side)*30.,14.)
					var weight=smoothstep(.13,.57,absf(phase))
					for k in rig.get_bone_count():
						var limb=rig.get_bone_name(k).to_lower()
						if limb.begins_with("thigh") or limb.begins_with("calf") or limb.begins_with("foot"):
							var step_pose=frames[int(stride)].actors[0].bones[k].interpolate_with(frames[int(stride)+1].actors[0].bones[k],stride-floor(stride))
							rig.set_bone_pose(k,rig.get_bone_pose(k).interpolate_with(step_pose,weight))
					if abs(phase)<.021:
						var wrists=Vector3.ZERO
						for suffix in ["_r","_l"]:
							var wrist=rig.get_bone_global_pose(rig.find_bone("hand"+suffix)).origin
							var elbow=rig.get_bone_global_pose(rig.find_bone("lowerarm"+suffix)).origin
							wrists+=rig.to_global(wrist.lerp(elbow,.32))*.5
						print("PASS ",i," ",wrists)
				var f=beat-floor(beat)
				var z=lerpf(.54,7.46,f)
				if int(floor(beat))%2!=0:z=8.-z
				g.ball.global_position=Vector3(lerpf(targets[1+int(floor(beat))],targets[2+int(floor(beat))],f),1.18+9.35*f*(1.-f),z)
				g.ball.global_rotation.x=beat*5.
				cam.global_position=Vector3(10.9,9.35,-.65+u*1.8)
				cam.look_at(Vector3(0,1.18,4))
				cam.fov=40.
			g.ball.show()
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_jpg(folder+"%04d.jpg"%i,.97)
		print("SHOT ",kind)
	quit()
