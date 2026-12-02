extends SceneTree

const Player := preload("res://scripts/volleyball_player.gd")
const SwingPose := preload("res://scripts/camp_spike_pose.gd")
const Jump := preload("res://scripts/setter_jump.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var hitter := Player.new()
	root.add_child(hitter)
	hitter.animator.stop()
	var rig := hitter.skeleton
	var jump := Jump.new()
	jump.active=true
	var failures := 0
	for angle in [-32.,0.,32.]:
		for mirrored in [false,true]:
			hitter.set_animation_mirror(mirrored)
			var swing := SwingPose.new()
			var direction := Vector3(sin(deg_to_rad(angle)),0.,cos(deg_to_rad(angle)))
			var contact := rig.to_global(Vector3(-.23,1.98,.42))
			var landing := contact+direction*6.+Vector3.DOWN*2.
			var body := {}
			rig.reset_bone_poses()
			jump.elapsed=jump.load_duration()+.28
			swing.apply(hitter,jump,"set",.12,.12,contact,Vector3(1.,2.7,0.),contact,contact,landing,Vector3.ZERO,.85,1.15,36.7,1.,0,-1.)
			var offset := rig.to_local(contact)-rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin
			for joint in [&"pelvis",&"spine_01",&"spine_02"]:
				var bone := rig.find_bone(joint)
				body[bone]=rig.get_bone_pose_rotation(bone)
			rig.reset_bone_poses()
			swing.apply(hitter,jump,"spike",.12,.12,contact,Vector3(1.,2.7,0.),contact,contact,landing,offset,.85,1.15,36.7,1.,0,-1.,false,false,0.,false,false,false,false,false,INF,0.,0.,false,Vector2.ZERO,body)
			for bone:int in body:
				var difference := rad_to_deg(rig.get_bone_pose_rotation(bone).angle_to(body[bone]))
				if difference>.52:
					failures+=1
					push_error("%s changed by %.2f° on the contact frame"%[rig.get_bone_name(bone),difference])
			for age in [.11,.14,.17,.20]:
				rig.reset_bone_poses()
				jump.elapsed=jump.load_duration()+.28+age
				swing.apply(hitter,jump,"spike",.12+age,.12,contact,Vector3(1.,2.7,0.),contact,contact,landing,offset,.85,1.15,36.7,1.,0,-1.,false,false,0.,false,false,false,false,false,INF,0.,0.,false,Vector2.ZERO,body)
				var local := rig.global_basis.inverse()*direction
				var hip_error := heading_error(rig,"thigh_l","thigh_r",local)
				var chest_error := heading_error(rig,"upperarm_l","upperarm_r",local)
				if maxf(hip_error,chest_error)>5.:
					failures+=1
					push_error("Shot %.0f° mirrored %s at %.2f s, hips %.1f° chest %.1f°"%[angle,mirrored,age,hip_error,chest_error])
	print("Middle follow-through: 24 heading samples, 18 contact rotations, %d failures"%failures)
	hitter.queue_free()
	await process_frame
	quit(1 if failures else 0)

func heading_error(rig:Skeleton3D,left:String,right:String,target:Vector3) -> float:
	var across := rig.get_bone_global_pose(rig.find_bone(left)).origin-rig.get_bone_global_pose(rig.find_bone(right)).origin
	return rad_to_deg(across.cross(Vector3.UP).angle_to(target.slide(Vector3.UP)))
