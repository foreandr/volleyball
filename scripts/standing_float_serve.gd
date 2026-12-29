extends "res://scripts/underhand_serve.gd"

const SpikeArm = preload("res://scripts/spike_arm_swing.gd")

const FLOAT_CONTACT := 0.79
const TOSS_RELEASE := 0.34

var toss_height_bonus:=0.0
var toss_origin: Vector3
var drift_segments: Array[Dictionary] = []
var recover_jump_float_range := false

func aimed_velocity(start: Vector3, pace := 1.0) -> Vector3:
	var nominal := super.aimed_velocity(start,pace)
	if not recover_jump_float_range or test_speed_mps<=0. or start.z>=Net.NET_Z:
		return nominal
	if target.z<=Net.NET_Z or not Net.CourtDimensions.contains(target):
		return nominal
	var crossing_time := (Net.NET_Z-start.z)/maxf(.001,nominal.z)
	var landing_time := Flight.landing_time(start,nominal)
	var tape := Net.NET_TOP+Net.RADIUS
	var crossing_height := start.y+nominal.y*crossing_time-.5*Flight.GRAVITY*crossing_time*crossing_time
	var requested_clearance := minf(.14,tape_clearance) if tape_clearance>=0. else .14
	if crossing_time<landing_time and crossing_height>=tape+requested_clearance:
		return nominal
	var speed := test_speed_mps*pace
	# Try the same target first. At lower pace, keep the serving lane and
	# shorten the target until the ball can both clear the tape and land in.
	for attempt in 16:
		var depth := lerpf(target.z,Net.NET_Z+.65,attempt/15.)
		var goal := start.lerp(target,(depth-start.z)/(target.z-start.z))
		goal.y=Flight.FLOOR
		var displacement := goal-start
		var fraction := (Net.NET_Z-start.z)/displacement.z
		var fast_time := Flight.strike_time(displacement,Vector3.DOWN*Flight.GRAVITY,speed)
		var rise := tape+.20-lerpf(start.y,goal.y,fraction)
		var clear_time := sqrt(maxf(0.,2.*rise/(Flight.GRAVITY*fraction*(1.-fraction))))
		var time := maxf(fast_time,clear_time)
		var candidate := displacement/time+Vector3.UP*.5*Flight.GRAVITY*time
		if candidate.length_squared()<=speed*speed+.001:
			return candidate
	return nominal

func flight_duration(start: Vector3) -> float:
	if tape_clearance<0. or target.z<=start.z: return super.flight_duration(start)
	var net := preload("res://scripts/net_collision.gd")
	var u := clampf((Net.NET_Z-start.z)/(target.z-start.z),.01,.99)
	var rise := Net.NET_TOP+Net.RADIUS+tape_clearance-lerpf(start.y,Flight.FLOOR,u)
	return sqrt(maxf(.01,2.*rise/(Flight.GRAVITY*u*(1.-u))))

func launch_velocity(start: Vector3,duration: float) -> Vector3:
	if tape_clearance<0.: return super.launch_velocity(start,duration)
	return Vector3(target.x-start.x,Flight.FLOOR-start.y,target.z-start.z)/duration+Vector3.UP*.5*Flight.GRAVITY*duration

const DRIFT_RADIUS := 0.34

func configure(actor: Node3D, start := START, yaw := 0.0) -> void:
	apex = 3.85
	super.configure(actor,start,yaw)
	var marker := aim_ring.material_override as StandardMaterial3D
	if marker: marker.albedo_color = Color("64cfff")

func contact_time() -> float:
	return FLOAT_CONTACT

func toss_release_time() -> float:
	return TOSS_RELEASE

func reset() -> void:
	super.reset()
	pose(toss_release_time())
	toss_origin = ball.position
	pose(0.0)

func front_start_limit() -> float:
	return -6.55

func float_body_scale() -> float:
	return 0.73

func preview_lane_count() -> int:
	return 3

func preview_lane_offset(lane: int, progress: float, launch: Vector3) -> Vector3:
	if lane == 0: return Vector3.ZERO
	var side := Vector3.UP.cross(launch.slide(Vector3.UP).normalized())
	return side*DRIFT_RADIUS*progress*(1.0 if lane == 1 else -1.0)

func begin_serve_curve() -> void:
	drift_segments.clear()
	add_drift_segment(0.0,Vector2.ZERO)

func add_drift_segment(start: float, previous: Vector2) -> void:
	var sample := Vector2.from_angle(randf_range(0.0,TAU))*sqrt(randf())
	var next := previous.lerp(sample,0.65)
	drift_segments.append({"start":start,"end":start+randf_range(0.28,0.54),"from":previous,"to":next})

func advance_serve_curve(time: float) -> void:
	while not drift_segments.is_empty() and time >= float(drift_segments.back().end):
		var previous: Dictionary = drift_segments.back()
		add_drift_segment(previous.end,previous.to)

func serve_curve_offset(time: float, duration: float) -> Vector3:
	if drift_segments.is_empty() or time <= 0.0: return Vector3.ZERO
	var segment: Dictionary = drift_segments.back()
	for candidate in drift_segments:
		if time <= float(candidate.end):
			segment = candidate
			break
	var blend := smoothstep(float(segment.start),float(segment.end),time)
	var start_offset: Vector2 = segment.from
	var offset := start_offset.lerp(segment.to,blend)
	var progress := clampf(time/maxf(duration,0.001),0.0,1.0)
	var side := Vector3.UP.cross(velocity.slide(Vector3.UP).normalized())
	var vertical := offset.y*(1.0-smoothstep(0.78,1.0,progress))
	return (side*offset.x+Vector3.UP*vertical)*DRIFT_RADIUS*progress

func float_approach(time: float, plant_time: float, land_time: float, jump_height: float, stride_scale: float, lead_time := 0.0, lead_plant_time := 0.0, lead_stride := 1.0) -> Array:
	var phase := (time-lead_time)/(plant_time-lead_time)
	var lead_end := lead_plant_time if lead_plant_time > 0.0 else lead_time
	var lead := smoothstep(0.035,lead_end,time) if lead_time > 0.0 else 0.0
	var left_lead := smoothstep(0.09,0.38,phase)
	var right_step := smoothstep(0.40,0.72,phase)
	var left_plant := smoothstep(0.72,0.96,phase)
	var flight := clampf((time-plant_time)/(land_time-plant_time),0.0,1.0) if jump_height > 0.0 else 0.0
	var load := smoothstep(0.65,0.90,phase)*(1.0-smoothstep(0.90,1.04,phase))
	var lift := 4.0*jump_height*preload("res://scripts/setter_jump.gd").COURT_VERTICAL_SCALE*flight*(1.0-flight)
	var jumping := jump_height > 0.0
	var drift := (0.78 if jumping else 0.58)*flight
	var contact_space := SERVE_CONTACT_LEAD*smoothstep(toss_release_time(),contact_time(),time)
	var recovery := smoothstep(contact_time()-0.02,contact_time()+0.31,time)
	var ground_travel := (0.30*left_lead+0.41*right_step+0.43*left_plant)*stride_scale
	if jumping:
		var run := clampf((phase-0.05)/0.95,0.0,1.0)
		ground_travel = 1.14*stride_scale*pow(run,1.53)
	player.position = serve_start+forward*(0.32*lead*lead_stride+ground_travel+drift-contact_space+(0.20*recovery if not jumping else 0.0))+Vector3.UP*(lift-(0.23 if jumping else 0.13)*load)
	player.animator.seek(0.0,true)
	var rig: Skeleton3D = player.skeleton
	var author: RefCounted = player.get_pose_author()
	var bones: Array = []
	for bone in rig.get_bone_count(): bones.append(rig.get_bone_pose(bone))
	var coil := smoothstep(0.25,contact_time()-0.23,time)
	var unwind := smoothstep(contact_time()-0.22,contact_time(),time)
	var settle := smoothstep(contact_time(),contact_time()+0.36,time)
	var hip_turn := (-0.40*coil*(1.0-unwind)+0.44*unwind*(1.0-settle))*float_body_scale()
	author.rotate_world(bones,"pelvis",Vector3.UP,hip_turn)
	if jumping: author.rotate_world(bones,"spine_02",Vector3.RIGHT,0.32*load)
	for side in ["l","r"]:
		var left: bool = side == "l"
		var foot: Vector3 = foot_starts[side]
		var advance := (0.49*left_lead+0.93*left_plant if left else 1.12*right_step)*stride_scale
		var step_height := 0.13*(sin(PI*left_lead)+sin(PI*left_plant)) if left else 0.15*sin(PI*right_step)
		if lead_time > 0.0:
			advance += 0.48*(left_lead if left else lead*lead_stride)
			if not left: step_height += 0.10*sin(PI*lead) if lead_stride>0. else 0.
		if not left:
			var kick := sin(PI*flight)*(1.0-smoothstep(0.02,0.24,time-contact_time())) if jumping else sin(PI*recovery)*0.45
			advance += (0.38*recovery if jump_height == 0.0 else 0.0)-0.33*kick*float_body_scale()
			step_height += 0.25*kick*float_body_scale()
		var tuck := 0.09*sin(PI*flight)*(1.0-smoothstep(0.02,0.22,time-contact_time()))
		foot += forward*(advance+drift-contact_space)+Vector3.UP*(lift+step_height+tuck)
		author.limb(bones,"thigh_"+side,"calf_"+side,"foot_"+side,rig.to_local(foot),Vector3(0.12 if left else -0.12,0.2,1.0))
	return bones

func float_step_pose(time: float) -> Array:
	return float_approach(time,0.70,1.20,0.0,0.78)

var toss_hand_override := -1

func pose(time: float) -> void:
	var contact := contact_time()
	var toss_release := toss_release_time()
	var bones := float_step_pose(time)
	var rig: Skeleton3D = player.skeleton
	var author: RefCounted = player.get_pose_author()
	var scale_: float = rig.global_basis.y.length()
	if uses_float_arm_pose():
		var windup := smoothstep(0.09,contact-0.21,time)
		var drive := smoothstep(contact-0.22,contact,time)
		var follow := smoothstep(contact,contact+0.40,time)
		author.rotate_world(bones,"spine_03",Vector3.UP,(-0.48*windup*(1.0-drive)+0.39*drive*(1.0-0.60*follow))*float_body_scale())
		author.rotate_world(bones,"spine_02",Vector3.RIGHT,-0.17*windup*(1.0-drive)+0.22*follow)
		var left_shoulder: Vector3 = author.point(bones,"upperarm_l")
		var right_shoulder: Vector3 = author.point(bones,"upperarm_r")
		var toss_lift := smoothstep(0.07,toss_release,time)
		var left_drop := smoothstep(toss_release,0.72,time-preload("res://scripts/practice_joint_limits.gd").SERVE_GUIDE_DELAY)
		var left_wrist := left_shoulder+Vector3(-0.14-0.12*toss_lift,-0.37+0.48*toss_lift,0.41)/scale_
		var left_ready: Vector3 = author.point(bones,"hand_l")
		author.limb(bones,"upperarm_l","lowerarm_l","hand_l",left_wrist.lerp(left_ready,left_drop),Vector3(0.30,-0.9,-0.15))
		orient_palm(bones,rig,author,"l",Vector3.BACK,Vector3.LEFT,1.0-left_drop)
		var low_right := right_shoulder+Vector3(-0.08,-0.53,0.03)/scale_
		var drawn_right := right_shoulder+Vector3(-0.24,0.34,-0.47)/scale_
		var contact_right := right_shoulder+Vector3(-0.045,0.53,0.28+SERVE_CONTACT_LEAD)/scale_
		var follow_right := right_shoulder+Vector3(0.36,-0.42,0.30)/scale_
		var right_wrist := low_right.lerp(drawn_right,windup).lerp(contact_right,drive).lerp(follow_right,follow)
		author.limb(bones,"upperarm_r","lowerarm_r","hand_r",right_wrist,Vector3(-0.62,-0.55,-0.35).slerp(Vector3(-0.35,-0.3,0.6),drive),1.0,176.0)
	if toss_hand_override < 0:
		prepare_toss_hands(bones,rig,author,time)
	else:
		apply_toss_hand_override(bones,rig,author,time)
	shape_float_strike(bones,rig,author,time)
	finish_float_wrist(bones,rig,author,time)
	for bone in rig.get_bone_count(): rig.set_bone_pose_rotation(bone,bones[bone].basis.get_rotation_quaternion())
	if time <= toss_release:
		if toss_hand_override < 0:
			var palm:Vector3=toss_palm(bones,rig,author,time)
			ball.position=to_local(rig.to_global(palm))+Vector3.UP*(BallPreview.RADIUS+0.012)
		else:
			ball.position=to_local(rig.to_global(toss_ball_center(bones,rig,author)))
	elif is_equal_approx(time,contact):
		var palm: Vector3 = author.point(bones,"hand_r").lerp(author.point(bones,"middle_01_r"),0.76)
		ball.position = to_local(rig.to_global(palm))+forward*(BallPreview.RADIUS+0.012)
	elif time < contact:
		var portion := (time-toss_release)/(contact-toss_release)
		ball.position = toss_origin.lerp(preview_origin,portion)+Vector3.UP*toss_curve_height()*4.0*portion*(1.0-portion)

func set_toss_carry_hand(hand:int) -> void:
	toss_hand_override=2-hand if player.mirror_animation else hand

func hold_selected_toss_ball() -> void:
	if toss_hand_override<0: return
	var rig:Skeleton3D=player.skeleton
	var author:RefCounted=player.get_pose_author()
	var bones:Array=[]
	for bone in rig.get_bone_count(): bones.append(rig.get_bone_pose(bone))
	apply_toss_hand_override(bones,rig,author,0.)
	for bone in rig.get_bone_count(): rig.set_bone_pose_rotation(bone,bones[bone].basis.get_rotation_quaternion())
	ball.global_position=rig.to_global(toss_ball_center(bones,rig,author))

func apply_toss_hand_override(bones: Array, rig: Skeleton3D, author: RefCounted, time: float) -> void:
	var release := toss_release_time()
	var weight := 1.0-smoothstep(release+.06,release+.27,time)
	if weight <= 0.0: return
	if time<=release:
		rig.set_meta("toss_pose_frame",Engine.get_process_frames())
		rig.set_meta("toss_pose_hand",toss_hand_override)
	var carrying:=1.0-smoothstep(.01,.16,time)
	var load := smoothstep(release-.62,release-.36,time)
	var lift := smoothstep(release-.38,release+.02,time)
	var lean := smoothstep(release-.45,release-.16,time)*(1.0-smoothstep(release-.12,release+.12,time))
	author.rotate_world(bones,"spine_01",Vector3.RIGHT,deg_to_rad(30.)*lean*(1.0-carrying))
	var follow := smoothstep(release-.025,release+.13,time)
	var cup := 1.0-smoothstep(release-.13,release+.04,time)
	var pitch := deg_to_rad(-32.*load*(1.-lift)+28.*follow)
	var fingers := Vector3(0.,sin(pitch),cos(pitch)).lerp(Vector3.BACK,carrying).normalized()
	var scale_: float = rig.global_basis.y.length()
	var middle:Vector3=(author.point(bones,"upperarm_l")+author.point(bones,"upperarm_r"))*.5
	for side in ["r","l"]:
		var outward := 1.0 if side=="l" else -1.0
		var shoulder:Vector3=author.point(bones,"upperarm_"+side)
		var active:bool=toss_hand_override==1 or (toss_hand_override==0 and side=="r") or (toss_hand_override==2 and side=="l")
		var wrist:=Vector3(outward*.08,-.50,.07)
		if active:
			var lateral := outward*.03
			wrist=Vector3(
				lateral+outward*.08*load*(1.-lift),
				lerpf(-.38-.09*load,.13,lift)+.14*follow,
				lerpf(.23-.34*load,.43,lift)+.06*follow)
		if not active:
			wrist=wrist.lerp(Vector3(outward*.025,-.54,.055),carrying)
		var target:=shoulder+wrist/scale_
		if active:
			var elbow:Vector3=author.point(bones,"lowerarm_"+side)
			var hand:Vector3=author.point(bones,"hand_"+side)
			var reach:=shoulder.distance_to(elbow)+elbow.distance_to(hand)
			var x:=wrist.x/scale_
			if toss_hand_override==1:
				x=middle.x+outward*.075/scale_-shoulder.x
			var arc_radius:=sqrt(maxf(0.,reach*reach-x*x))
			var arm_pitch:=atan2(wrist.z,-wrist.y)
			target=shoulder+Vector3(x,-cos(arm_pitch)*arc_radius,sin(arm_pitch)*arc_radius)
			var carry_base:=middle if toss_hand_override==1 else shoulder
			var carry_width:=.075 if toss_hand_override==1 else .025
			var carry_wrist:=carry_base+Vector3(outward*carry_width,-.48,.20)/scale_
			target=target.lerp(carry_wrist,carrying)
		var pole:=Vector3(outward,-.65,.1)
		if not active: pole=pole.lerp(Vector3(outward*.12,-.60,-.70),carrying)
		author.limb(bones,"upperarm_"+side,"lowerarm_"+side,"hand_"+side,target,pole,weight)
		if not active:
			var down:=Vector3(0.,-1.,.08).normalized()
			var inward:=Vector3.LEFT*outward
			var width:=down.cross(inward).normalized()
			orient_palm(bones,rig,author,side,down,width if side=="r" else -width,weight)
		if active:
			var normal:=Vector3.UP
			if toss_hand_override==1: normal=Vector3(-outward*.42,.91,0.)
			var across:=fingers.cross(normal).normalized()
			orient_palm(bones,rig,author,side,fingers,across if side=="r" else -across,weight)
			for digit in ["index","middle","ring","pinky"]:
				author.rotate_world(bones,digit+"_01_"+side,across,deg_to_rad(20.)*cup*weight)
				author.rotate_world(bones,digit+"_02_"+side,across,deg_to_rad(25.)*cup*weight)
				author.rotate_world(bones,digit+"_03_"+side,across,deg_to_rad(12.)*cup*weight)

func toss_ball_center(bones: Array, rig: Skeleton3D, author: RefCounted) -> Vector3:
	var scale_:float=rig.global_basis.y.length()
	if toss_hand_override==1:
		var right:=palm_ball_center(bones,author,"r",scale_)
		var left:=palm_ball_center(bones,author,"l",scale_)
		return (right+left)*.5
	return palm_ball_center(bones,author,"r" if toss_hand_override==0 else "l",scale_)

func palm_ball_center(bones: Array, author: RefCounted, side: String, scale_: float) -> Vector3:
	var wrist:Vector3=author.point(bones,"hand_"+side)
	var knuckles:Vector3=author.point(bones,"middle_01_"+side)
	var width:Vector3=author.point(bones,"index_01_"+side)-author.point(bones,"pinky_01_"+side)
	var normal:=width.cross(knuckles-wrist).normalized()
	if side=="l": normal=-normal
	return wrist.lerp(knuckles,.70)+normal*(BallPreview.RADIUS+.008)/scale_

func uses_float_arm_pose() -> bool:
	return true

func finish_float_wrist(pose: Array, rig: Skeleton3D, author: RefCounted, time: float) -> void:
	var contact := contact_time()
	var weight := smoothstep(toss_release_time(),toss_release_time()+0.22,time)
	SpikeArm.align_wrist_to_forearm(pose,author,0.88*weight)
	var hand := rig.find_bone("hand_r")
	var neutral := rig.get_bone_rest(hand).basis.get_rotation_quaternion()
	var wrist_rotation: Quaternion = pose[hand].basis.get_rotation_quaternion()
	pose[hand].basis = Basis(wrist_rotation.slerp(neutral,0.78*weight))
	var finish := smoothstep(contact,contact+0.18,time)*(1.0-smoothstep(contact+0.26,recovery_end(),time))
	if finish <= 0.0: return
	var wrist: Vector3 = author.point(pose,"hand_r")
	var elbow: Vector3 = author.point(pose,"lowerarm_r")
	author.rotate_world(pose,"hand_r",(wrist-elbow).normalized(),deg_to_rad(12.0)*finish)

func shape_float_strike(_pose: Array, _rig: Skeleton3D, _author: RefCounted, _time: float) -> void:
	pass

func toss_curve_height() -> float:
	return 0.42+toss_height_bonus

func prepare_toss_hands(_pose: Array, _rig: Skeleton3D, _author: RefCounted, _time: float) -> void:
	pass

func toss_palm(pose: Array, _rig: Skeleton3D, author: RefCounted, _time: float) -> Vector3:
	return author.point(pose,"hand_l").lerp(author.point(pose,"middle_01_l"),0.72)

func orient_palm(pose: Array, rig: Skeleton3D, author: RefCounted, side: String, direction: Vector3, across: Vector3, weight: float) -> void:
	var hand := "hand_"+side
	var base: Transform3D = author.world_pose(pose,rig.find_bone(hand))
	var fingers: Vector3 = author.point(pose,"middle_01_"+side)-base.origin
	var width: Vector3 = author.point(pose,"index_01_"+side)-author.point(pose,"pinky_01_"+side)
	var basis := HandPose.hand_basis(direction,across)*HandPose.hand_basis(fingers,width).inverse()*base.basis
	author.set_world_basis(pose,hand,base.basis.orthonormalized().slerp(basis.orthonormalized(),weight))
	for digit in ["thumb","index","middle","ring","pinky"]:
		for joint in ["01","02","03"]:
			var bone := rig.find_bone("%s_%s_%s" % [digit,joint,side])
			if bone >= 0:
				pose[bone].basis=SpikeArm.blend_finger_basis(pose[bone].basis,rig.get_bone_rest(bone).basis,weight)
