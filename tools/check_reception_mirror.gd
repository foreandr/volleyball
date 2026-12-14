extends "res://tools/check_career_pin_swings.gd"

func run():
	var page=await load_career_match()
	var g=page.game
	var actor=g.players[2]
	for other in g.players: other.visible=other==actor
	var mapper=g.cpu_reception.mapper
	var anchor=g.cpu_reception.anchor
	var story=root.get_node("StorySession")
	var render:=DisplayServer.get_name()!="headless"
	var cam=Camera3D.new()
	if render:
		page.add_child(cam)
		cam.make_current()
		cam.fov=35.
		for layer in page.find_children("*","CanvasLayer",true,false): layer.hide()
		for c in page.find_children("*","Control",true,false): c.hide()
		g.ball.hide()
	var home:=Vector3(0.,.04,-2.)
	var cell:=Vector3i(1,0,2)
	var key=mapper.assignment_key(cell,0)
	story.game_options.set_value("studio_lead_foot",key,"Auto")
	var worst:=0.
	var checked:=0
	var failures:=0
	for id in [1,11,12,13]:
		worst=0.
		var reference:={}
		for flipped in [false,true]:
			story.game_options.set_value("studio_mirror",key,flipped)
			actor.global_transform=Transform3D(Basis.from_scale(actor.global_basis.get_scale().abs()),home)
			actor.reset_ready_idle()
			actor.animator.advance(.2)
			mapper.incoming_lead_seconds=.65
			var sign_x:float=-1. if flipped else 1.
			mapper.set_intercept=home+Vector3(.9*sign_x,.35,1.)
			mapper.pass_goal=home+Vector3(.5*sign_x,2.,5.)
			var clip=mapper.begin_mapped_motion(anchor,actor,home,home+Vector3.BACK,{"id":id,"cell":cell,"part":0},0.)
			mapper.entry_pose.clear()
			mapper.intercept_shift=Vector3.ZERO
			for f in range(0,int(clip.frames)+1):
				mapper.sample_receiver(clip,float(f))
				assert(actor.global_basis.determinant()>0 and actor.skeleton.global_basis.determinant()>0)
				for joint in ["hand_l","hand_r","foot_l","foot_r","Head"]:
					var name_=joint
					if flipped: name_=joint.replace("_l","_t").replace("_r","_l").replace("_t","_r")
					var pos:Vector3=actor.skeleton.to_global(actor.skeleton.get_bone_global_pose(actor.skeleton.find_bone(name_)).origin)
					pos.x*=sign_x
					var tag=joint+str(f)
					if flipped:
						worst=maxf(worst,pos.distance_to(reference[tag]))
						checked+=1
					else: reference[tag]=pos
				if render and id in [1,12] and f in [int(clip.contact*.7),int(clip.contact)]:
					for view in [1,-1]:
						cam.global_position=home+Vector3(0,1.35,4.5*view)
						cam.look_at(home+Vector3(0,1,0))
						await process_frame
						await RenderingServer.frame_post_draw
						root.get_texture().get_image().save_jpg("res://work/mirror_%d_%d_%d_%d.jpg"%[id,int(flipped),f,view],.95)
			print("Mirror ",id," ",flipped," max error ",worst)
			if worst>.045: failures+=1
	print("Compared ",checked," joint samples")
	quit(int(failures>0))
