extends SkeletonModifier3D

static func attach(rig:Skeleton3D) -> void:
	if rig.has_node("PracticeJointLimits"):return
	var limits:=new()
	limits.name="PracticeJointLimits"
	rig.add_child(limits)

const CourtDimensions = preload("res://scripts/court_dimensions.gd")
const FLOOR_CONTACT_BONES := ["Head","pelvis","spine_03","calf_l","calf_r","lowerarm_l","lowerarm_r","hand_l","hand_r","middle_03_l","middle_03_r"]
const COURT_FLOOR := .04
const RUNOFF_FLOOR := -.02
const OUT_OF_COURT_DEPTH := CourtDimensions.NET_Z-CourtDimensions.HALF_LENGTH
const FAR_COURT_DEPTH := CourtDimensions.NET_Z+CourtDimensions.HALF_LENGTH
var floor_contacts: Array[Vector2] = []
var floor_feet := Vector2i(-1,-1)
var floor_pelvis := -1

# Applied to the final animated skeleton, including procedural reaches and
# ducking. Angles here are local deviations from the rig's neutral rotation.
var joints: Array[int]=[]
var neutral: Array[Quaternion]=[]
var excursion: Array[float]=[]
var previous: Array[Quaternion]=[]
const LIMB_RATE := 0
const HEAD_RATE := 1
const SPINE_RATE := 2
const TURN_RATES := [deg_to_rad(540.),deg_to_rad(250.),deg_to_rad(210.)]
var rate_index: Array[int]=[]
var step_cos: Array[float]=[0.,0.,0.]
var right_arm: Array[bool]=[]
var excursion_cos: Array[float]=[]
var push_arm: Array[bool]=[]

var editor_bones: Array[Transform3D] = []
var replay_bones: Array[Transform3D] = []

var strike_author: RefCounted
var strike_center := Vector3.INF

const StrikePalm = preload("res://scripts/spike_palm_contact.gd")
var strike_outward := Vector3.ZERO
var strike_part := StrikePalm.PALM

func mark_spike_contact(author: RefCounted, center: Vector3, outward:Vector3, part:int) -> void:
	strike_author=author
	strike_center=center
	strike_outward=outward.normalized()
	strike_part=part

func contact_pad(pose:Array) -> Vector3:
	var wrist:Vector3=strike_author.point(pose,"hand_r")
	if strike_part==StrikePalm.WRIST: return wrist
	if strike_part==StrikePalm.FINGERTIP: return strike_author.point(pose,"middle_03_r")
	var knuckle:Vector3=strike_author.point(pose,"middle_01_r")
	var across:Vector3=strike_author.point(pose,"pinky_01_r")-strike_author.point(pose,"index_01_r")
	return wrist.lerp(knuckle,.64)+(knuckle-wrist).cross(across).normalized()*.014

static func contact_rotation(previous_pose: Quaternion, target: Quaternion, budget: float) -> Quaternion:
	var turn := previous_pose.angle_to(target)
	return previous_pose.slerp(target,budget/turn) if turn>budget else target

func finish_contact_pose(rig: Skeleton3D, prior: Array[Quaternion], delta: float) -> void:
	var pose: Array[Transform3D]=[]
	for bone in rig.get_bone_count(): pose.append(rig.get_bone_pose(bone))
	# The swept contact normal belongs to an earlier instant in the step.
	# Fit the displayed pad to the nearest point on the ball after joint smoothing.
	var normal:=rig.to_global(contact_pad(pose)).direction_to(strike_center)
	if normal.is_zero_approx(): normal=strike_outward
	var target:=rig.to_local(strike_center-normal*(StrikePalm.BALL_RADIUS+float(StrikePalm.PAD_RADII[strike_part])))
	var rates := {"spine_02":420.,"upperarm_r":2160.,"lowerarm_r":2160.}
	for iteration in 5:
		var pad:=contact_pad(pose)
		var error:=target-pad
		if error.length_squared()<.000004: break
		var wrist:Vector3=strike_author.point(pose,"hand_r")
		var pole:Vector3=strike_author.point(pose,"lowerarm_r")-strike_author.point(pose,"upperarm_r")
		strike_author.limb(pose,"upperarm_r","lowerarm_r","hand_r",wrist+error,pole,1.,178.,true)
		if iteration<2:
			var pivot:Vector3=strike_author.point(pose,"spine_02")
			var lever:=contact_pad(pose)-pivot
			var axis:=lever.cross(target-pivot)
			if axis.length_squared()>.000001:
				strike_author.rotate_world(pose,"spine_02",axis.normalized(),minf(deg_to_rad(3.),lever.angle_to(target-pivot)))
		# Constrain the contact solve to the previous displayed frame on every iteration.
		for joint: String in rates:
			var id := rig.find_bone(joint)
			var rotation := pose[id].basis.orthonormalized().get_rotation_quaternion()
			pose[id].basis=Basis(contact_rotation(prior[joints.find(id)],rotation,deg_to_rad(rates[joint])*delta))
	var residual:=target-contact_pad(pose)
	var clavicle:=rig.find_bone("clavicle_r")
	var parent:Transform3D=strike_author.world_pose(pose,rig.get_bone_parent(clavicle))
	var glide:=rig.global_basis.inverse()*(rig.global_basis*residual).limit_length(.050)
	rig.set_bone_pose_position(clavicle,pose[clavicle].origin+parent.basis.inverse()*glide)
	for name_ in ["spine_02","upperarm_r","lowerarm_r"]:
		var bone:=rig.find_bone(name_)
		var rotation:=pose[bone].basis.orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(bone,rotation)
		previous[joints.find(bone)]=rotation
	strike_center=Vector3.INF

func resume_from_current_pose() -> void:
	# Mapped motion bypasses the limiter. Resume from the displayed contact pose.
	var rig := get_skeleton()
	if not rig: return
	for j in joints.size():
		previous[j]=rig.get_bone_pose_rotation(joints[j]).normalized()

func _process_modification() -> void:
	InteractionTrace.begin_work()
	measured_joint_constraints()
	InteractionTrace.end_work("joint_constraints")

func measured_joint_constraints() -> void:
	var rig := get_skeleton()
	if joints.is_empty():
		cache_floor_bones(rig)
		for i in rig.get_bone_count():
			var bone := String(rig.get_bone_name(i))
			var cone := 0.
			var rate := LIMB_RATE
			if bone.begins_with("spine"): cone=38.; rate=SPINE_RATE
			elif bone in ["neck_01","Head"]: cone=55.; rate=HEAD_RATE
			elif bone.begins_with("upperarm") or bone.begins_with("thigh"): cone=160.
			elif bone.begins_with("lowerarm") or bone.begins_with("calf"): cone=165.
			elif bone.begins_with("hand_") or bone.begins_with("foot_"): cone=95.
			else: continue
			joints.append(i)
			push_arm.append(bone.begins_with("upperarm") or bone.begins_with("lowerarm") or bone.begins_with("hand_"))
			right_arm.append(push_arm[-1] and bone.ends_with("_r"))
			excursion_cos.append(cos(deg_to_rad(cone)*.5))
			neutral.append(rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion())
			previous.append(rig.get_bone_pose_rotation(i))
			excursion.append(deg_to_rad(cone))
			rate_index.append(rate)
	var dt := clampf(get_process_delta_time(),0.,.05)
	var fast_step := deg_to_rad(1800.)*dt
	var fast_cos := cos(fast_step*.5)
	for rate in TURN_RATES.size():
		step_cos[rate]=cos(TURN_RATES[rate]*dt*.5)
	var before_contact: Array[Quaternion] = []
	if strike_center.is_finite(): before_contact.assign(previous)
	var frame_id := Engine.get_process_frames()
	var spike_arm:bool=frame_id-int(rig.get_meta("spike_arm_frame",-100))<=1
	var driven_arm := int(rig.get_meta("driven_arm_frame",-1))==frame_id
	var toss_hand:=int(rig.get_meta("toss_pose_hand",-1)) if int(rig.get_meta("toss_pose_frame",-1))==frame_id else -1
	var cradling:=int(rig.get_meta("cradle_frame",-1))==frame_id
	var fast_set_push:bool=rig.get_meta("fast_set_push",false)
	# Most players are moving off the ball. Resolve the arm exceptions once per rig.
	var free_right := driven_arm or cradling or toss_hand==1 or toss_hand==0
	var free_left := cradling or toss_hand==1 or toss_hand==2
	var free_arm := free_right or free_left
	var accelerating := fast_set_push or spike_arm
	for j in joints.size():
		var original := rig.get_bone_pose_rotation(joints[j])
		# Avoid dirtying skeleton descendants for floating point roundoff.
		var q := original if absf(original.length_squared()-1.)<.000001 else original.normalized()
		if free_arm and push_arm[j] and (free_right if right_arm[j] else free_left):
			previous[j]=q
			continue
		if absf(neutral[j].dot(q))<excursion_cos[j]:
			q=neutral[j].slerp(q,excursion[j]/neutral[j].angle_to(q))
		var fast := accelerating and push_arm[j] and (fast_set_push or right_arm[j])
		var cos_step := fast_cos if fast else step_cos[rate_index[j]]
		if absf(previous[j].dot(q)) < cos_step:
			var step:float=fast_step if fast else TURN_RATES[rate_index[j]]*dt
			var change := previous[j].angle_to(q)
			if change > step: q=previous[j].slerp(q,step/change)
		if q!=original: rig.set_bone_pose_rotation(joints[j],q)
		previous[j]=q

	if not cradling and rig.get_meta("fixed_setting_hands",false):
		var grip := preload("res://scripts/hand_setting_pose.gd").setting_grip(rig)
		var follow: float=rig.get_meta("wrist_follow",0.)
		var openness:float=rig.get_meta("grip_open",1.)
		for joint in grip:
			var target: Quaternion=grip[joint][0].slerp(grip[joint][1],follow)
			rig.set_bone_pose_rotation(joint,rig.get_bone_pose_rotation(joint).slerp(target,openness))
		var back_grip: float=rig.get_meta("back_grip",0.)
		if back_grip>0.:
			for side in ["l","r"]:
				orient_back_palm(rig,side,back_grip,rig.get_meta("back_extension",0.))
	enforce_court_floor(rig)
	if cradling:
		# Spine smoothing and floor corrections move the shoulders after animation.
		preload("res://scripts/hand_setting_pose.gd").cradle(rig.get_meta("cradle_actor"),rig.get_meta("cradle_center"),1.,true)
	if rig.get_meta("platform_frame",-1)==frame_id:
		preload("res://scripts/reception_pass_drive.gd").solve_platform(rig,rig.get_meta("platform_author"),1.,rig.get_meta("platform_extension"),rig.get_meta("platform_point"))
	var swing_locked:bool=rig.get_meta("swing_lock_frame",-1)==frame_id
	if spike_arm or swing_locked:
		stabilize_swing_joints(rig)
		if swing_locked:
			pose_guide_pull(rig,rig.get_meta("off_elbow_pull",0.))
	# Solve the hand against the ball after wrist stabilization.
	if strike_center.is_finite(): finish_contact_pose(rig,before_contact,dt)
	# The displayed hand must still touch the ball after shoulder smoothing.
	if rig.get_meta("dump_frame",-1)==frame_id:
		var hands=preload("res://scripts/hand_setting_pose.gd")
		var actor:Node3D=rig.get_meta("dump_actor")
		if rig.get_meta("dump_guard_frame",-1)==frame_id:
			hands.keep_dump_guard(actor,rig.get_meta("dump_guard"),rig.get_meta("dump_guard_weight"))
		hands.left_dump_tip(actor,rig.get_meta("dump_point"),rig.get_meta("dump_push"),rig.get_meta("dump_weight"),true)
		for j in joints.size():
			if push_arm[j]: previous[j]=rig.get_bone_pose_rotation(joints[j]).normalized()
	if rig.has_meta("studio_adjustment"):
		rig.get_meta("studio_adjustment").apply(rig)
	if not editor_bones.is_empty():
		if is_same(editor_bones,replay_bones): replay_bones=[]
		for i in rig.get_bone_count(): editor_bones[i]=rig.get_bone_pose(i)
		editor_bones=[]
	if not replay_bones.is_empty():
		for i in rig.get_bone_count(): replay_bones[i] = rig.get_bone_pose(i)
		replay_bones = []

func orient_back_palm(rig: Skeleton3D, side: String, weight: float, extension: float) -> void:
	var hand := rig.find_bone("hand_"+side)
	var frame := rig.get_bone_global_pose(hand)
	var fingers := rig.get_bone_global_pose(rig.find_bone("middle_01_"+side)).origin-frame.origin
	var across := rig.get_bone_global_pose(rig.find_bone("index_01_"+side)).origin-rig.get_bone_global_pose(rig.find_bone("pinky_01_"+side)).origin
	var sign_ := 1. if side=="l" else -1.
	var normal := (Vector3.UP-Vector3.RIGHT*sign_*lerpf(.42,.045,extension)).normalized()
	var fingertips := Vector3(sign_*.32,0.,-1.).slide(normal).normalized()
	var solver=preload("res://scripts/hand_setting_pose.gd")
	var desired: Basis=solver.hand_basis(fingertips,normal.cross(fingertips)*sign_)*solver.hand_basis(fingers,across).inverse()*frame.basis
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(hand))
	var local := (parent.basis.inverse()*desired).orthonormalized().get_rotation_quaternion()
	var neutral_hand := rig.get_bone_rest(hand).basis.orthonormalized().get_rotation_quaternion()
	var angle := neutral_hand.angle_to(local)
	if angle>deg_to_rad(95.): local=neutral_hand.slerp(local,deg_to_rad(95.)/angle)
	rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand).slerp(local,weight))

static var sole_hulls := {}

static func sole_floor_gap(rig: Skeleton3D, side: String, ankle: Transform3D, penetration_only := false) -> float:
	var sole: Node3D=rig.get_meta("sole_"+side,null) if rig.has_meta("sole_"+side) else null
	if not sole: return 0.
	var shoe := sole.get_child(0) as MeshInstance3D
	var frame := ankle*sole.transform*shoe.transform
	var bounds := frame*shoe.mesh.get_aabb()
	if penetration_only and bounds.position.y>=COURT_FLOOR: return 0.
	if not sole_hulls.has(shoe.mesh):
		sole_hulls[shoe.mesh]=shoe.mesh.create_convex_shape(true,false).points
	var hull: PackedVector3Array=sole_hulls[shoe.mesh]
	var start := bounds.position
	var end := bounds.end
	var inside := start.x>=-CourtDimensions.HALF_WIDTH and end.x<=CourtDimensions.HALF_WIDTH and start.z>=OUT_OF_COURT_DEPTH and end.z<=FAR_COURT_DEPTH
	var outside := start.x>CourtDimensions.HALF_WIDTH or end.x<-CourtDimensions.HALF_WIDTH or start.z>FAR_COURT_DEPTH or end.z<OUT_OF_COURT_DEPTH
	var gap := INF
	if inside or outside:
		var up := Vector3(frame.basis.x.y,frame.basis.y.y,frame.basis.z.y)
		for local in hull: gap=minf(gap,up.dot(local))
		return gap+frame.origin.y-(COURT_FLOOR if inside else RUNOFF_FLOOR)
	# A shoe crossing a line can touch either floor height.
	for local in hull:
		var point := frame*local
		gap=minf(gap,point.y-floor_height(point))
	return gap

func cache_floor_bones(rig: Skeleton3D) -> void:
	floor_feet=Vector2i(rig.find_bone("foot_l"),rig.find_bone("foot_r"))
	floor_pelvis=rig.find_bone("pelvis")
	for i in FLOOR_CONTACT_BONES.size():
		var bone := rig.find_bone(FLOOR_CONTACT_BONES[i])
		if bone>=0: floor_contacts.append(Vector2(bone,.09 if i<3 else .035))

func enforce_court_floor(rig: Skeleton3D) -> void:
	if floor_contacts.is_empty(): cache_floor_bones(rig)
	var lift := 0.0
	var world := rig.global_transform
	# Seat the supporting shoe during the final pipe plant only. Leave jump physics alone.
	var planting:bool=rig.get_meta("pipe_plant_frame",-1)==Engine.get_process_frames()
	if planting: lift=-.16
	for i in range(2):
		var ankle := floor_feet[i]
		if ankle<0: continue
		var frame := world*rig.get_bone_global_pose(ankle)
		lift=maxf(lift,-sole_floor_gap(rig,"l" if i==0 else "r",frame,not planting))
	if lift<0.: lift*=float(rig.get_meta("pipe_plant_weight",0.))
	for contact in floor_contacts:
		var point := world*rig.get_bone_global_pose(int(contact.x)).origin
		# The court is the higher of the two surfaces. Skip a bounds check if
		# even the court could not increase the correction already required.
		if COURT_FLOOR+contact.y-point.y<=lift: continue
		lift=maxf(lift,floor_height(point)+contact.y-point.y)
	if lift>.08 and Time.get_ticks_msec()>=int(rig.get_meta("next_floor_report",0)):
		rig.set_meta("next_floor_report",Time.get_ticks_msec()+10000)
		push_error("COURT FLOOR PENETRATION: %s requires %.3f m of pose correction" % [rig.get_path(),lift])
	if not is_zero_approx(lift) and floor_pelvis>=0:
		var parent := rig.get_bone_parent(floor_pelvis)
		var basis := world.basis
		if parent>=0: basis *= rig.get_bone_global_pose(parent).basis
		rig.set_bone_pose_position(floor_pelvis,rig.get_bone_pose_position(floor_pelvis)+basis.inverse()*(Vector3.UP*lift))

static func floor_height(point: Vector3) -> float:
	return COURT_FLOOR if CourtDimensions.contains(point) else RUNOFF_FLOOR

# Keep the hand neutral and remove axial roll while preserving the elbow bend
# and the wrist position solved by the swing and contact systems.
static func stabilize_swing_joints(rig:Skeleton3D, replay_weight:float=-1.) -> void:
	var weight:=replay_weight
	if weight<0.:
		weight=rig.get_meta("lift_palm_weight",0.) if rig.get_meta("swing_lock_frame",-1)==Engine.get_process_frames() else 0.
	for side in ["l","r"]:
		var elbow:=rig.find_bone("lowerarm_"+side)
		var hand:=rig.find_bone("hand_"+side)
		var axis:=rig.get_bone_pose_position(hand).normalized()
		var rest:=rig.get_bone_rest(elbow).basis.orthonormalized().get_rotation_quaternion()
		var posed:=rig.get_bone_pose_rotation(elbow)
		rig.set_bone_pose_rotation(elbow,(Quaternion(rest*axis,posed*axis)*rest).normalized())
		rig.set_bone_pose_rotation(hand,rig.get_bone_rest(hand).basis.orthonormalized().get_rotation_quaternion())

		if weight<=0.: continue
		# Keep the palm facing inward through the rise, including shoulder roll.
		# Use rest knuckles so finger curl cannot steer the forearm.
		var wrist:=rig.get_bone_global_rest(hand)
		var finger:=wrist.affine_inverse()*rig.get_bone_global_rest(rig.find_bone("middle_01_"+side)).origin
		var across:=wrist.basis.inverse()*(rig.get_bone_global_rest(rig.find_bone("index_01_"+side)).origin-rig.get_bone_global_rest(rig.find_bone("pinky_01_"+side)).origin)
		var palm:=finger.cross(across).normalized()*(-1. if side=="r" else 1.)
		var roll_axis:Vector3=rig.get_bone_global_pose(elbow).basis*axis
		roll_axis=roll_axis.normalized()
		var inward:=rig.get_bone_global_pose(rig.find_bone("upperarm_"+("l" if side=="r" else "r"))).origin-rig.get_bone_global_pose(rig.find_bone("upperarm_"+side)).origin
		var desired:=inward.normalized().slide(roll_axis)
		var current:=(rig.get_bone_global_pose(hand).basis*palm).slide(roll_axis)
		if desired.length_squared()<.04 or current.length_squared()<.04: continue
		var turn:=current.normalized().signed_angle_to(desired.normalized(),roll_axis)
		rig.set_bone_pose_rotation(elbow,(rig.get_bone_pose_rotation(elbow)*Quaternion(axis,turn*weight)).normalized())

# One chest-relative arc owns the upper arm, elbow hinge and thumb roll.
# The same phase reconstructs the pose on live frames and interpolated replay frames.
const GUIDE_DELAY:=.2
# A serve releases the toss arm sooner so it does not hang above the swing.
const SERVE_GUIDE_DELAY:=.12

# The lift keeps its original clock. The arm then holds before the delayed pull.
const GUIDE_HOLD:=.14

static func guide_phase(relative_time:float,delay:=GUIDE_DELAY) -> float:
	var lift:=clampf((relative_time+.39)/.36,0.,GUIDE_HOLD)
	return maxf(lift,clampf((relative_time+.39-delay)/.36,0.,1.))

static func finish_jump_swing(rig:Skeleton3D,air_age:float,relative_time:float,drive_age:float,hit:bool,delay:=GUIDE_DELAY) -> void:
	rig.set_meta("swing_lock_frame",Engine.get_process_frames())
	rig.set_meta("lift_palm_weight",0. if hit else 1.-smoothstep(.09,.20,maxf(air_age,0.)))
	rig.set_meta("off_roll_drive",smoothstep(0.,.09,drive_age))
	if not rig.has_meta("off_roll_degrees"):
		var settings:=StorySession.load_drill_setup("serve_attack_lab")
		rig.set_meta("off_roll_degrees",clampf(float(settings.get("off_roll_degrees",8.)),0.,30.))
	stabilize_swing_joints(rig)
	var pull:=0.
	if air_age>0.: pull=guide_phase(relative_time,delay)
	rig.set_meta("off_elbow_pull",pull)
	if pull>0.:pose_guide_pull(rig,pull)

static func pose_guide_pull(rig:Skeleton3D,phase:float,drive_weight:float=-1.) -> void:
	if phase<=0.: return
	var upper:=rig.find_bone("upperarm_l")
	var lower:=rig.find_bone("lowerarm_l")
	var hand:=rig.find_bone("hand_l")
	var shoulder:=rig.get_bone_global_pose(upper).origin
	var elbow:=rig.get_bone_global_pose(lower).origin
	var hip:=rig.get_bone_global_pose(rig.find_bone("thigh_l")).origin
	var outside:=rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin.direction_to(shoulder)
	var down:Vector3=(shoulder.direction_to(hip)+outside*.34).normalized()
	var forward:=down.cross(outside).normalized()
	var guide_up:=(-down+forward*.38+outside*.12).normalized()
	var drop:=smoothstep(GUIDE_HOLD,1.,phase)
	var arc:=guide_up.slerp(down,drop)
	var entry:=smoothstep(0.,.18,phase)
	guide_aim(rig,upper,shoulder.direction_to(elbow),arc,entry)
	elbow=rig.get_bone_global_pose(lower).origin
	var along:=shoulder.direction_to(elbow)
	var hinge:=outside.slide(along).normalized()
	var folded:=along.cross(hinge).normalized()
	# For a downward upper arm the flexed forearm points forward.
	var bend:=smoothstep(.15,.42,phase)
	var axis:=along.slerp(folded,bend).normalized()
	var wrist:=rig.get_bone_global_pose(hand).origin
	guide_aim(rig,lower,elbow.direction_to(wrist),axis,entry)
	rig.set_bone_pose_rotation(hand,rig.get_bone_rest(hand).basis.orthonormalized().get_rotation_quaternion())
	wrist=rig.get_bone_global_pose(hand).origin
	axis=elbow.direction_to(wrist)
	face_off_palm_in(rig,entry)
	var local_axis:=rig.get_bone_pose_position(hand).normalized()
	var weight:float=rig.get_meta("off_roll_drive",0.) if drive_weight<0. else drive_weight
	if weight<=0.: return
	# The saved off-hand roll still trims the thumb upward from there.
	var thumb:=rig.get_bone_global_pose(rig.find_bone("thumb_03_l")).origin-wrist
	var lifted:=axis.cross(hinge).normalized()
	var roll:=thumb.slide(axis).normalized().signed_angle_to(lifted,axis)
	var limit:=deg_to_rad(float(rig.get_meta("off_roll_degrees",8.)))
	rig.set_bone_pose_rotation(lower,(rig.get_bone_pose_rotation(lower)*Quaternion(local_axis,clampf(roll,-limit,limit)*weight)).normalized())

# The off palm turns to face the body for the whole way down, at every shot angle.
static func face_off_palm_in(rig:Skeleton3D,weight:float) -> void:
	if weight<=0.: return
	var lower:=rig.find_bone("lowerarm_l")
	var hand:=rig.find_bone("hand_l")
	var inward:=rig.get_bone_global_pose(rig.find_bone("upperarm_l")).origin.direction_to(rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin)
	var axis:=rig.get_bone_global_pose(lower).origin.direction_to(rig.get_bone_global_pose(hand).origin)
	var goal:=inward.slide(axis)
	var palm:=(rig.get_bone_global_pose(hand).basis*palm_normal(rig,"l")).slide(axis)
	if goal.length_squared()<.04 or palm.length_squared()<.04: return
	var turn:=palm.normalized().signed_angle_to(goal.normalized(),axis)
	rig.set_bone_pose_rotation(lower,(rig.get_bone_pose_rotation(lower)*Quaternion(rig.get_bone_pose_position(hand).normalized(),turn*weight)).normalized())

# Use rest knuckles so finger curl cannot steer the forearm.
static func palm_normal(rig:Skeleton3D,side:String) -> Vector3:
	var wrist:=rig.get_bone_global_rest(rig.find_bone("hand_"+side))
	var finger:=wrist.affine_inverse()*rig.get_bone_global_rest(rig.find_bone("middle_01_"+side)).origin
	var across:=wrist.basis.inverse()*(rig.get_bone_global_rest(rig.find_bone("index_01_"+side)).origin-rig.get_bone_global_rest(rig.find_bone("pinky_01_"+side)).origin)
	return finger.cross(across).normalized()*(-1. if side=="r" else 1.)

static func guide_aim(rig:Skeleton3D,bone:int,current:Vector3,target:Vector3,weight:float) -> void:
	var parent:=rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.inverse()
	var turn:=Quaternion((parent*current).normalized(),(parent*target).normalized())
	rig.set_bone_pose_rotation(bone,(Quaternion.IDENTITY.slerp(turn,weight)*rig.get_bone_pose_rotation(bone)).normalized())
