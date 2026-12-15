extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var actor=load("res://scripts/volleyball_player.gd").new()
	var world:=Node3D.new()
	root.add_child(world)
	world.add_child(actor)
	var controller=load("res://scripts/match_manual_reception.gd").new()
	root.add_child(controller)
	var mapper=controller.mapper
	var anchor=controller.anchor
	var story=root.get_node("StorySession")
	var failures:=0
	var home:=Vector3(0,.04,-2)
	var rig:Skeleton3D=actor.skeleton
	for id in [1,2,11,12,13,72,74,76,77]:
		for side in [-1.,1.]:
			for flip in [false,true]:
				var cell:=Vector3i(0 if side<0 else 2,0,2)
				var key=mapper.assignment_key(cell,0)
				story.game_options.set_value("studio_mirror",key,flip)
				actor.global_transform=Transform3D(Basis.IDENTITY,home)
				mapper.incoming_lead_seconds=.65
				mapper.set_intercept=home+Vector3(.98*side,.45,.85)
				mapper.pass_goal=home+Vector3(0.,2.,5.)
				var clip=mapper.begin_mapped_motion(anchor,actor,home,home+Vector3.BACK,{"id":id,"cell":cell,"part":0},0.)
				mapper.entry_pose.clear()
				for phase in [.75,1.]:
					mapper.sample_receiver(clip,clip.contact*phase)
					var pelvis:Vector3=rig.to_global(rig.get_bone_global_pose(rig.find_bone("pelvis")).origin)
					var chest:Vector3=rig.to_global(rig.get_bone_global_pose(rig.find_bone("spine_03")).origin)
					var hands:Vector3=mapper.platform_center(clip)
					var step:=0.
					for foot in ["foot_l","foot_r"]:
						step+=rig.to_global(rig.get_bone_global_pose(rig.find_bone(foot)).origin).x*.5
					if side*hands.x<.1 or side*chest.x<0. or (chest.x-pelvis.x)*side<-.035 or side*step<-.12:
						print("WRONG ",id," side ",side," flip ",flip," phase ",phase," pelvis/chest/hands/step ",Vector4(pelvis.x,chest.x,hands.x,step))
						failures+=1
	# 15:15:21.2, away #11 against a right-pin drive. Reflect the path
	# about the stance and rotate the court independently of handedness.
	mapper.defensive_contact=true
	for yaw in [PI,0.]:
		var court:=Basis(Vector3.UP,yaw)
		var stance:=court*Basis(Vector3.UP,atan2(.608797,.852766))
		for side in [1.,-1.]:
			var path:=func(t:float)->Vector3:
				var point:=Vector3(2.032736-33.5087*t,1.250299-13.707*t-7.235*t*t,.998033-37.28445*t)
				var rel:=stance.inverse()*court*point
				rel.x*=side
				return home+stance*rel
			for left in [false,true]:
				actor.set_animation_mirror(left)
				mapper.incoming_lead_seconds=.07
				mapper.feed_kmh=186.
				mapper.pass_goal=home+court.z*5.
				var cell:=Vector3i(2 if side>0 else 0,1,2)
				for lead in ["Auto","Left" if side>0 else "Right"]:
					story.game_options.set_value("studio_lead_foot",mapper.assignment_key(cell,0),lead)
					actor.global_transform=Transform3D(stance,home)
					mapper.set_intercept=path.call(.021)
					var clip=mapper.begin_mapped_motion(anchor,actor,home,home+stance.z,{"id":14,"cell":cell,"part":0},.12)
					mapper.align_contact(clip,path,.021,-.06,.085)
					mapper.entry_pose.clear()
					var foot:=rig.find_bone("foot_l" if (side>0)!=left else "foot_r")
					mapper.sample_receiver(clip,0.)
					var start:=rig.get_bone_global_pose(foot).origin
					for phase in [.8,1.]:
						mapper.sample_receiver(clip,clip.contact*phase)
						var stride:=rig.global_basis*(rig.get_bone_global_pose(foot).origin-start)
						var step:float=side*stance.x.dot(stride)
						var reach:float=side*stance.x.dot(mapper.platform_center(clip)-actor.global_position)
						var advance:=stance.z.dot(stride)
						if step<.12 or reach<.1 or (lead!="Auto" and advance<.08):
							print("SHOT ",lead," ",yaw," ",side," ",left," ",phase," foot ",step," arms ",reach," forward ",advance)
							failures+=1
	print("Direction failures ",failures)
	quit(int(failures>0))
