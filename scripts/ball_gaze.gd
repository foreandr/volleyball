extends SkeletonModifier3D

var target: Node3D
var track_fast_motion := false
var angles := Vector2.ZERO
var previous_origin := Vector3.INF

var block_frame:=-1

# Author the head before joint limits and replay capture. The shoulders and
# collision chains remain in the block pose even when the ball changes lanes.
func follow_block(rig:Skeleton3D,point:Vector3,dt:float) -> void:
	follow_contact(rig,point,dt,false)

func follow_attack(rig:Skeleton3D,point:Vector3,dt:float) -> void:
	follow_contact(rig,point,dt,true)

func follow_contact(rig:Skeleton3D,point:Vector3,dt:float,attacking:bool) -> void:
	var head:=rig.find_bone("Head")
	if head<0: return
	var neck:=rig.get_bone_parent(head)
	var parent:=rig.get_bone_global_pose(neck).basis.orthonormalized()
	var neutral:=parent*rig.get_bone_global_rest(neck).basis.orthonormalized().inverse()
	var local:=neutral.inverse()*(rig.to_local(point)-rig.get_bone_global_pose(head).origin)
	var yaw:=atan2(local.x,local.z)
	var pitch:=atan2(local.y,Vector2(local.x,local.z).length())
	# Release the read smoothly once a ball passes behind the blocker.
	var front:=1.-smoothstep(1.65,2.55,absf(yaw))
	if attacking:
		# Near vertical, horizontal noise must not flip the head left to right.
		var overhead:=smoothstep(.85,1.45,pitch)
		yaw=lerpf(yaw,angles.x,overhead)
		front=lerpf(front,1.,overhead)
	var goal:=Vector2(clampf(yaw,-1.15,1.15),clampf(pitch,-.74,1.14))*front
	angles=angles.move_toward(goal,dt*8.5)
	var turn:=Basis(Vector3.UP,angles.x)*Basis(Vector3.RIGHT,-angles.y)
	var aimed:=parent.inverse()*neutral*turn*rig.get_bone_global_rest(head).basis.orthonormalized()
	rig.set_bone_pose_rotation(head,aimed.orthonormalized().get_rotation_quaternion())
	block_frame=Engine.get_process_frames()
	previous_origin=rig.global_position

func _process_modification() -> void:
	if block_frame==Engine.get_process_frames(): return
	var rig := get_skeleton()
	var head := rig.find_bone("Head")
	if head<0: return
	var dt := clampf(get_process_delta_time(),.001,.05)
	var origin := rig.global_position
	var speed := 0. if not previous_origin.is_finite() else (origin-previous_origin).slide(Vector3.UP).length()/dt
	previous_origin=origin
	var desired := Vector2.ZERO
	var parent_id := rig.get_bone_parent(head)
	var parent := rig.get_bone_global_pose(parent_id).basis.orthonormalized()
	var neutral_frame := parent*rig.get_bone_global_rest(parent_id).basis.orthonormalized().inverse()
	var rest := rig.get_bone_rest(head).basis.orthonormalized()
	if is_instance_valid(target) and target.is_inside_tree() and target.is_visible_in_tree():
		var local := neutral_frame.inverse()*(rig.to_local(target.global_position)-rig.get_bone_global_pose(head).origin)
		var yaw := atan2(local.x,local.z)
		var pitch := atan2(local.y,Vector2(local.x,local.z).length())
		var weight := (1.-smoothstep(1.6,2.5,absf(yaw)))*(1.-smoothstep(3.6,6.2,speed))
		desired=Vector2(clampf(yaw,-.85,.85),clampf(pitch,-.48,.68))*weight
		if track_fast_motion:
			desired=Vector2(clampf(yaw,-1.15,1.15),clampf(pitch,-.72,1.25))
	angles=angles.move_toward(desired,dt*(9.0 if track_fast_motion else 2.6))
	if angles.length_squared()<.00001: return
	var rotation := Basis(Vector3.UP,angles.x)*Basis(Vector3.RIGHT,-angles.y)
	var aimed := parent.inverse()*neutral_frame*rotation*neutral_frame.inverse()*parent*rest
	var authored := rig.get_bone_pose_rotation(head)
	rig.set_bone_pose_rotation(head,authored.slerp(aimed.orthonormalized().get_rotation_quaternion(),smoothstep(0.,.15,angles.length())*(1.0 if track_fast_motion else .85)))
