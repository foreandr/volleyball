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
	print("Direction failures ",failures)
	quit(int(failures>0))
