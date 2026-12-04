extends SkeletonModifier3D

const ARM_RADII := [.51,.55,.54,.49]

static func bone_point(rig:Skeleton3D, bone:StringName) -> Vector3:
	return rig.get_bone_global_pose(rig.find_bone(bone)).origin

func _process_modification() -> void:
	var rig := get_skeleton()
	if not rig: return
	InteractionTrace.begin_work()
	var left:=bone_point(rig,"upperarm_l")
	var right:=bone_point(rig,"upperarm_r")
	var centers:=body_centers(rig,left.distance_to(right))
	var forward:=(left-right).normalized().cross((centers[0]-bone_point(rig,"neck_01")).normalized())
	resolve_arm(rig,"r",right,left,centers,forward)
	resolve_arm(rig,"l",left,right,centers,forward)
	InteractionTrace.end_work("arm_clearance")

static func body_centers(rig:Skeleton3D,width:float) -> PackedVector3Array:
	var head:=bone_point(rig,"Head")
	var up:=(head-bone_point(rig,"neck_01")).normalized()
	return PackedVector3Array([head+up*width*.18,bone_point(rig,"spine_03"),bone_point(rig,"spine_02"),bone_point(rig,"spine_01")])

static func resolve(rig: Skeleton3D, side: String) -> bool:
	var left:=bone_point(rig,"upperarm_l")
	var right:=bone_point(rig,"upperarm_r")
	var centers:=body_centers(rig,left.distance_to(right))
	var forward:=(left-right).normalized().cross((centers[0]-bone_point(rig,"neck_01")).normalized())
	return resolve_arm(rig,side,left if side=="l" else right,right if side=="l" else left,centers,forward)

static func resolve_arm(rig:Skeleton3D,side:String,shoulder:Vector3,opposite:Vector3,centers:PackedVector3Array,forward:Vector3) -> bool:
	var outside:=(shoulder-opposite).normalized()
	var width:=shoulder.distance_to(opposite)
	var upper:=rig.find_bone("upperarm_"+side)
	var elbow_id:=rig.find_bone("lowerarm_"+side)
	var wrist_id:=rig.find_bone("hand_"+side)
	var tip_id:=rig.find_bone("middle_03_"+side)
	var changed := false
	var elbow:=rig.get_bone_global_pose(elbow_id).origin
	var wrist:=rig.get_bone_global_pose(wrist_id).origin
	var tip:=rig.get_bone_global_pose(tip_id).origin
	var joint_basis:Basis
	var parent_basis:Basis
	var inverse_parent:Basis
	var local_scale:Vector3
	var rotation:Quaternion
	for attempt in 12:
		var start:=shoulder.lerp(elbow,.55)
		var lo:=start.min(elbow).min(wrist).min(tip)
		var hi:=start.max(elbow).max(wrist).max(tip)
		var chain := [start,elbow,wrist,tip]
		var depth := 0.
		var axis := Vector3.ZERO
		var turn := 0.
		for j in centers.size():
			var radius:float=width*ARM_RADII[j]
			if centers[j].distance_squared_to(centers[j].clamp(lo,hi))>=radius*radius: continue
			for i in range(chain.size()-1):
				var near := Geometry3D.get_closest_point_to_segment(centers[j],chain[i],chain[i+1])
				var offset: Vector3=near-centers[j]
				var overlap: float=radius-offset.length()
				if overlap<=depth: continue
				var lever := near-shoulder
				var push := (outside+forward*1.6).slide(lever.normalized())
				if push.length()<.01: push=offset.slide(lever.normalized())
				var normal := lever.cross(push)
				if normal.length_squared()<.000001: continue
				depth=overlap
				axis=normal.normalized()
				turn=minf(.18,(overlap+.002)/maxf(.04,lever.length()))
		if depth<.001: break
		if not changed:
			joint_basis=rig.get_bone_global_pose(upper).basis
			parent_basis=rig.get_bone_global_pose(rig.get_bone_parent(upper)).basis
			inverse_parent=parent_basis.inverse()
			local_scale=rig.get_bone_pose_scale(upper)
			changed=true
		rotation=(inverse_parent*(Basis(axis,turn)*joint_basis)).orthonormalized().get_rotation_quaternion()
		var next:=parent_basis*(Basis(rotation)*Basis.from_scale(local_scale))
		var transfer:=next*joint_basis.inverse()
		elbow=shoulder+transfer*(elbow-shoulder)
		wrist=shoulder+transfer*(wrist-shoulder)
		tip=shoulder+transfer*(tip-shoulder)
		joint_basis=next
	if changed: rig.set_bone_pose_rotation(upper,rotation)
	return changed
