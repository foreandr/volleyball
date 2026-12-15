extends SkeletonModifier3D

const ARM_RADII := [.51,.55,.54,.49]

static func bone_point(rig:Skeleton3D, bone:StringName) -> Vector3:
	return rig.get_bone_global_pose(rig.find_bone(bone)).origin

var bone_version := -1
var left_arm := Vector4i()
var right_arm := Vector4i()
var head := -1
var neck := -1
var spine := Vector3i()

static func arm_ids(rig:Skeleton3D,side:String) -> Vector4i:
	return Vector4i(rig.find_bone("upperarm_"+side),rig.find_bone("lowerarm_"+side),rig.find_bone("hand_"+side),rig.find_bone("middle_03_"+side))

func _process_modification() -> void:
	var rig := get_skeleton()
	if not rig: return
	if rig.get_meta("support_gait_frame",-1)==Engine.get_process_frames(): return
	InteractionTrace.begin_work()
	if bone_version!=rig.get_version():
		bone_version=rig.get_version()
		left_arm=arm_ids(rig,"l")
		right_arm=arm_ids(rig,"r")
		head=rig.find_bone("Head")
		neck=rig.find_bone("neck_01")
		spine=Vector3i(rig.find_bone("spine_03"),rig.find_bone("spine_02"),rig.find_bone("spine_01"))
	var left:=rig.get_bone_global_pose(left_arm.x).origin
	var right:=rig.get_bone_global_pose(right_arm.x).origin
	var head_point:=rig.get_bone_global_pose(head).origin
	var neck_point:=rig.get_bone_global_pose(neck).origin
	var crown:=head_point+(head_point-neck_point).normalized()*left.distance_to(right)*.18
	var centers:=PackedVector3Array([crown,rig.get_bone_global_pose(spine.x).origin,rig.get_bone_global_pose(spine.y).origin,rig.get_bone_global_pose(spine.z).origin])
	var forward:=(left-right).normalized().cross((crown-neck_point).normalized())
	resolve_arm(rig,right_arm,right,left,centers,forward)
	resolve_arm(rig,left_arm,left,right,centers,forward)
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
	return resolve_arm(rig,arm_ids(rig,side),left if side=="l" else right,right if side=="l" else left,centers,forward)

static func resolve_arm(rig:Skeleton3D,ids:Vector4i,shoulder:Vector3,opposite:Vector3,centers:PackedVector3Array,forward:Vector3) -> bool:
	var outside:=(shoulder-opposite).normalized()
	var width:=shoulder.distance_to(opposite)
	var upper:=ids.x
	var changed := false
	var elbow:=rig.get_bone_global_pose(ids.y).origin
	var wrist:=rig.get_bone_global_pose(ids.z).origin
	var tip:=rig.get_bone_global_pose(ids.w).origin
	var joint_basis:Basis
	var parent_basis:Basis
	var inverse_parent:Basis
	var local_scale:Vector3
	var rotation:Quaternion
	for attempt in 12:
		var start:=shoulder.lerp(elbow,.55)
		var lo:=start.min(elbow).min(wrist).min(tip)
		var hi:=start.max(elbow).max(wrist).max(tip)
		var depth := 0.
		var axis := Vector3.ZERO
		var turn := 0.
		for j in centers.size():
			var radius:float=width*ARM_RADII[j]
			var center:=centers[j]
			if center.distance_squared_to(center.clamp(lo,hi))>=radius*radius: continue
			# Walk the three segments in order without allocating a new array
			# on each solver pass, including the common clear-arm case.
			var from_point:=start
			for i in 3:
				var to_point:=elbow if i==0 else (wrist if i==1 else tip)
				var near := Geometry3D.get_closest_point_to_segment(center,from_point,to_point)
				from_point=to_point
				var offset:=near-center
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
