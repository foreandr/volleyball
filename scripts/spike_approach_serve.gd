extends "res://scripts/standing_float_serve.gd"

const MatchAttack = preload("res://scripts/match_attack.gd")
const SetterJump = preload("res://scripts/setter_jump.gd")

const TOSS_STEP := 0.90
const TOSS_BACKSWING_END := 0.39
const FIRST_STEP_STRIDE := 1.40
const APPROACH_START := TOSS_STEP+0.36
const SPIN_TAKEOFF := APPROACH_START+0.74
const SPIN_CONTACT := SPIN_TAKEOFF+0.55
const JUMP_HEIGHT := 1.12
const APPROACH_SAMPLE_RATE := 60.0
const PIKE_PEAK_DELAY := .14
const LANDING_FINISH_HOLD := .32
const LANDING_RECOVERY_TIME := .45
const LEG_BONES := ["thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r"]
const SPIKE_APPROACH_STEPS := 3
const SPIKE_GLIDE := 0.27

var spin_toss_override := -1
var compact_toss := false
var approach_delay_override := -1.0
var toss_distance_override := -1.0
var toss_distance_correction := 0.0
var independent_toss := false
var match_hand_contact := false
var previous_serve_hand:Dictionary={}
var previous_toss_center:=Vector3.ZERO
var toss_released_at := INF
var independent_toss_origin := Vector3.ZERO
var independent_toss_velocity := Vector3.ZERO
var independent_toss_settings:Array=[]
var independent_toss_apex := 0.0
var independent_toss_floor := 0.0
var missed_toss := false
var cpu_match_serve := false
var jump_height := JUMP_HEIGHT
var jump_carry_enabled := true
var active_jump_height := JUMP_HEIGHT
var active_jump_carry := true
const DEFAULT_FORWARD_LEAN := -21.0
var forward_lean_degrees := DEFAULT_FORWARD_LEAN
var active_forward_lean_degrees := 0.0
var approach := SetterJump.new()
var spike_pose_driver := MatchAttack.new()
var approach_positions: PackedVector3Array = []
var cache_match_approach:=false
var approach_sample_origin: Vector3
var approach_sample_forward: Vector3
var approach_poses: Array[Array] = []

var serve_approach_steps := SPIKE_APPROACH_STEPS
var toss_stride := FIRST_STEP_STRIDE

func configure(actor: Node3D, start := START, yaw := 0.0) -> void:
	approach.load_lead_arm_clip()
	super.configure(actor,start,yaw)

func _exit_tree() -> void:
	spike_pose_driver.free()

func contact_time() -> float:
	return SPIN_CONTACT

func toss_release_time() -> float:
	return TOSS_STEP

func takeoff_time() -> float:
	return SPIN_TAKEOFF

func approach_start_time() -> float:
	return schedule_approach(APPROACH_START)

func schedule_approach(default_start:float) -> float:
	return default_start if approach_delay_override<0. else toss_release_time()+approach_delay_override

func strike_spin_mode() -> int:
	return 0

func front_start_limit() -> float:
	return -7.70

func jump_landing_time() -> float:
	return takeoff_time()+approach.flight_duration(active_jump_height,true)

func recovery_end() -> float:
	return jump_landing_time()+LANDING_FINISH_HOLD+LANDING_RECOVERY_TIME

func can_run_after_contact() -> bool:
	return is_finite(contact_clock) and swing_time >= jump_landing_time()

func float_body_scale() -> float:
	return 1.62

func uses_float_arm_pose() -> bool:
	return false

func prepare_toss_hands(pose: Array, rig: Skeleton3D, author: RefCounted, time: float) -> void:
	var weight := 1.0-smoothstep(toss_release_time()+0.08,toss_release_time()+0.29,time)
	if weight > 0.0: position_toss_hands(pose,rig,author,time,weight)

func prepare_serve_reset() -> void:
	if not approach_poses.is_empty(): return
	var cache_slot:=StringName("serve_approach_"+get_script().resource_path.get_file().get_basename())
	var recipe: Array=[SpikeArm.elbow_bend,active_jump_height,active_jump_carry,active_forward_lean_degrees,forward,player.attributes.hash(),player.scale,compact_toss,toss_height_bonus,approach_start_time(),takeoff_time(),contact_time()]
	if cache_match_approach and player.has_meta(cache_slot):
		var saved:Dictionary=player.get_meta(cache_slot)
		if saved.recipe==recipe:
			approach_sample_origin=saved.origin
			approach_sample_forward=forward
			approach_positions=saved.positions
			approach_poses=saved.poses
			return
	approach_sample_origin = serve_start
	approach_sample_forward = forward
	var rig: Skeleton3D = player.skeleton
	var setup := float_approach(approach_start_time(),takeoff_time(),jump_landing_time(),active_jump_height,1.17,approach_start_time(),toss_release_time(),toss_stride)
	for bone in rig.get_bone_count():
		rig.set_bone_pose_rotation(bone,setup[bone].basis.get_rotation_quaternion())
	approach.active = false
	approach.back_limit = serve_start.z
	approach.load_bend_extra = deg_to_rad(85.0)*0.36
	approach.load_arm_extra = 0.48*0.85
	var intercept := player.position+forward*(1.35 if compact_toss else 2.14)+Vector3.UP*3.0
	approach.begin(player,Vector2(-forward.x,forward.z),intercept,takeoff_time()-approach_start_time()-SetterJump.LEAD_STEP_TIME*(serve_approach_steps-2),active_jump_height,serve_approach_steps,false,1.0,false,SPIKE_GLIDE)
	if active_jump_carry:
		# Build forward momentum through contact and carry it into the landing.
		approach.air_glide_duration = 0.76
		approach.approach_lunge = forward*(.70 if compact_toss else 1.98)
	approach.approach_lunge -= forward*SERVE_CONTACT_LEAD
	prepare_spike_driver()
	var leg_bones := PackedInt32Array()
	for joint in LEG_BONES: leg_bones.append(rig.find_bone(joint))
	var feet_ready := jump_landing_time()-.035
	var peak := minf(contact_time()+PIKE_PEAK_DELAY,feet_ready-.10)
	var pike_frame := roundi((peak-approach_start_time())*APPROACH_SAMPLE_RATE)
	var pike_time := approach_start_time()+pike_frame/APPROACH_SAMPLE_RATE
	var landing_rotations: Array[Quaternion] = []
	var sample_count := ceili((recovery_end()-approach_start_time())*APPROACH_SAMPLE_RATE)
	for index in range(sample_count+1):
		if index > 0: approach.step(player,1.0/APPROACH_SAMPLE_RATE,Vector2.ZERO)
		var time := approach_start_time()+index/APPROACH_SAMPLE_RATE
		if time <= takeoff_time():
			spike_pose_driver.pose_ground_phases(spike_pose_driver.camp_swing,1./APPROACH_SAMPLE_RATE,test_speed_mps)
		else:
			landing_rotations.clear()
			var blend := smoothstep(pike_time,feet_ready,time) if index>pike_frame else 0.
			if index>pike_frame:
				for bone in leg_bones: landing_rotations.append(rig.get_bone_pose_rotation(bone))
			sample_spike_swing(time)
			if index>pike_frame:
				# Fade the actual pike into the jump's landing pose. The arm uses its own clock.
				for leg_index in leg_bones.size():
					var bone := leg_bones[leg_index]
					var pike_rotation: Quaternion = approach_poses[pike_frame][bone].basis.get_rotation_quaternion()
					rig.set_bone_pose_rotation(bone,pike_rotation.slerp(landing_rotations[leg_index],blend))
		approach_positions.append(player.position)
		var sample: Array[Transform3D] = []
		for bone in rig.get_bone_count(): sample.append(rig.get_bone_pose(bone))
		approach_poses.append(sample)
	if cache_match_approach:
		player.set_meta(cache_slot,{"recipe":recipe,"origin":serve_start,"positions":approach_positions,"poses":approach_poses})
	player.position = serve_start

func pose(time:float) -> void:
	super.pose(time)
	var relative_time:=time-contact_time()
	preload("res://scripts/studio_drill_adjustment.gd").select_swing(player,"serve",relative_time)
	if time>=approach_start_time() and time<=jump_landing_time():
		preload("res://scripts/practice_joint_limits.gd").finish_jump_swing(player.skeleton,time-takeoff_time(),relative_time,relative_time+spike_pose_driver.swing_drive_duration,relative_time>=0.,preload("res://scripts/practice_joint_limits.gd").SERVE_GUIDE_DELAY)
	if is_equal_approx(time,contact_time()) and player.skeleton.has_meta("studio_adjustment"):
		var rig:Skeleton3D=player.skeleton
		var before:Dictionary=rig.get_meta("studio_adjustment").apply(rig,true)
		if not before.is_empty():
			var wrist:=rig.get_bone_global_pose(rig.find_bone("hand_r")).origin
			var fingers:=rig.get_bone_global_pose(rig.find_bone("middle_01_r")).origin
			ball.position=to_local(rig.to_global(wrist.lerp(fingers,.76)))+forward*(BallPreview.RADIUS+.012)
			for id:int in before:rig.set_bone_pose(id,before[id])

func float_step_pose(time: float) -> Array:
	if time < approach_start_time() or approach_poses.is_empty():
		var pose := float_approach(time,takeoff_time(),jump_landing_time(),active_jump_height,1.17,approach_start_time(),toss_release_time(),toss_stride)
		var load_weight := smoothstep(0.04,toss_release_time()*0.69,time)*(1.0-smoothstep(toss_release_time(),approach_start_time(),time))
		if load_weight <= 0.0: return pose
		var rig: Skeleton3D = player.skeleton
		var author: RefCounted = player.get_pose_author()
		var foot_targets: Array[Vector3] = []
		for side in ["l","r"]:
			foot_targets.append(rig.to_global(author.point(pose,"foot_"+side)))
		player.position += (forward*0.065+Vector3.DOWN*0.055)*load_weight
		for index in 2:
			var side := "l" if index == 0 else "r"
			author.limb(pose,"thigh_"+side,"calf_"+side,"foot_"+side,rig.to_local(foot_targets[index]),
				Vector3(0.12 if index == 0 else -0.12,0.2,1.0))
		return pose
	var frame := minf((time-approach_start_time())*APPROACH_SAMPLE_RATE,approach_poses.size()-1)
	var index := floori(frame)
	var next := mini(index+1,approach_poses.size()-1)
	var weight := frame-index
	player.position = serve_start-approach_sample_origin+approach_positions[index].lerp(approach_positions[next],weight)
	if toss_distance_correction!=0.:
		player.position+=forward*toss_distance_correction*smoothstep(approach_start_time(),takeoff_time(),time)
	var pose: Array[Transform3D] = []
	var rig: Skeleton3D = player.skeleton
	for bone in rig.get_bone_count():
		var sample: Transform3D = approach_poses[index][bone]
		pose.append(sample.interpolate_with(approach_poses[next][bone],weight))
		rig.set_bone_pose_position(bone,pose[bone].origin)
	return pose

func toss_curve_height() -> float:
	var air_time := contact_time()-toss_release_time()
	return Flight.GRAVITY*air_time*air_time/8.0+toss_height_bonus

func serve_swing_rate(_launch_speed: float) -> float:
	return lerpf(.78,1.14,preload("res://scripts/swing_speed.gd").arm(player))

func reset() -> void:
	if active_jump_height != jump_height or active_jump_carry != jump_carry_enabled or active_forward_lean_degrees != forward_lean_degrees or approach_sample_forward != forward:
		approach_poses=[]
		approach_positions=PackedVector3Array()
	active_forward_lean_degrees = forward_lean_degrees
	active_jump_height = jump_height
	active_jump_carry = jump_carry_enabled
	toss_distance_correction=0.
	toss_released_at=INF
	missed_toss=false
	super.reset()
	if toss_distance_override>=0. and not approach_positions.is_empty():
		toss_distance_correction=toss_distance_override-(preview_origin-toss_origin).dot(forward)
		pose(contact_time())
		preview_origin=ball.position
		pose(0.)
		update_path_preview()
	ball.rotation = Vector3.ZERO

func configure_independent_toss(reference_airtime:float) -> void:
	var settings:=[reference_airtime,toss_height_bonus,toss_origin,preview_origin]
	if settings==independent_toss_settings: return
	independent_toss_settings=settings
	independent_toss_origin=toss_origin
	var rise_to_contact:=preview_origin.y-toss_origin.y
	var reference_speed:=rise_to_contact/reference_airtime+.5*Flight.GRAVITY*reference_airtime
	independent_toss_apex=maxf(maxf(preview_origin.y,toss_origin.y)+.05,
		toss_origin.y+reference_speed*reference_speed/(2.*Flight.GRAVITY)+toss_height_bonus)
	var up_speed:=sqrt(2.*Flight.GRAVITY*(independent_toss_apex-toss_origin.y))
	var drop_time:=sqrt(2.*maxf(0.,independent_toss_apex-preview_origin.y)/Flight.GRAVITY)
	independent_toss_velocity=(preview_origin-toss_origin).slide(Vector3.UP)/(up_speed/Flight.GRAVITY+drop_time)
	independent_toss_velocity.y=up_speed
	independent_toss_floor=Flight.landing_time(toss_origin,independent_toss_velocity)

func independent_toss_point(age:float) -> Vector3:
	var time:=clampf(age,0.,independent_toss_floor)
	return independent_toss_origin+independent_toss_velocity*time+Vector3.DOWN*.5*Flight.GRAVITY*time*time

func update_toss_contact(previous:float,swing_rate:float,striking:bool) -> bool:
	if match_hand_contact and not independent_toss:
		# step() samples the exact strike pose on the crossing frame. Sweep the
		# toss to that same instant, before advancing the launched ball.
		var sample_time:=contact_time() if striking else swing_time
		var relative:=sample_time-contact_time()
		if relative<-.22:
			previous_serve_hand.clear()
			missed_toss=false
			return false
		var point:=ball.position
		if relative>=0.:
			var portion:float=(sample_time-toss_release_time())/(contact_time()-toss_release_time())
			point=toss_origin.lerp(preview_origin,portion)+Vector3.UP*toss_curve_height()*4.*portion*(1.-portion)
			ball.position=point
		const Contact=preload("res://scripts/spike_palm_contact.gd")
		var current:=Contact.serve_sample(player.skeleton,self)
		if previous_serve_hand.is_empty():
			previous_serve_hand=current
			previous_toss_center=point
		var hit:=Contact.sweep(previous_serve_hand,current,previous_toss_center,point,maxf(.00001,(sample_time-previous)/swing_rate))
		previous_serve_hand=current
		previous_toss_center=point
		if not hit.is_empty():
			ball.position=hit.point
			return true
		missed_toss=relative>.12
		return false
	if not independent_toss: return striking
	var release:=toss_release_time()
	if not is_finite(toss_released_at) and previous<=release and swing_time>=release:
		toss_released_at=elapsed-(swing_time-release)/swing_rate
	if not is_finite(toss_released_at): return false
	var age:=elapsed-toss_released_at
	if striking:
		var hit_age:=age-(swing_time-contact_time())/swing_rate
		var point:=independent_toss_point(hit_age)
		if hit_age<independent_toss_floor and ball.position.distance_to(point)<=.30:
			ball.position=point
			return true
		missed_toss=true
	ball.position=independent_toss_point(age)
	if missed_toss and age>=independent_toss_floor+.35 and swing_time>=recovery_end(): reset()
	return false

func toss_palm(pose: Array, rig: Skeleton3D, author: RefCounted, _time: float) -> Vector3:
	var wrist: Vector3 = author.point(pose,"hand_r")
	var knuckles: Vector3 = author.point(pose,"middle_01_r")
	var across: Vector3 = author.point(pose,"index_01_r")-author.point(pose,"pinky_01_r")
	var normal := across.cross(knuckles-wrist).normalized()
	var scale_: float = rig.global_basis.y.length()
	# Center the ball on the cupped palm as it tilts through the swing.
	var offset := (BallPreview.RADIUS+0.012)/scale_
	return wrist.lerp(knuckles,0.78)+(normal-Vector3.UP)*offset

func position_toss_hands(pose: Array, rig: Skeleton3D, author: RefCounted, time: float, weight: float) -> void:
	var backswing := spike_pose_driver.smootherstep(0.0,TOSS_BACKSWING_END,time)
	var upswing := spike_pose_driver.smootherstep(TOSS_BACKSWING_END,toss_release_time()+0.09,time)
	var pitch := deg_to_rad(lerpf(53.0,-47.0,backswing)+137.0*upswing)
	var scale_: float = rig.global_basis.y.length()
	var shoulder: Vector3 = author.point(pose,"upperarm_r")
	var left_shoulder: Vector3 = author.point(pose,"upperarm_l")
	var elbow: Vector3 = author.point(pose,"lowerarm_r")
	var hand: Vector3 = author.point(pose,"hand_r")
	# Aim both segments along the same shoulder-led arc.
	var direction := Vector3(-0.26,-cos(pitch),sin(pitch)).normalized()
	var upper_axis := (elbow-shoulder).normalized().slerp(direction,weight)
	var lower_goal:Vector3=direction
	var lower_axis := (hand-elbow).normalized().slerp(lower_goal,weight)
	author.aim_joint(pose,"upperarm_r","lowerarm_r",shoulder+upper_axis)
	elbow = author.point(pose,"lowerarm_r")
	author.aim_joint(pose,"lowerarm_r","hand_r",elbow+lower_axis)
	# Let the wrist follow the arm's arc, then open the fingers into release.
	var release := smoothstep(toss_release_time()-0.12,toss_release_time()+0.055,time)
	var hand_pitch := clampf(pitch-deg_to_rad(52.0),deg_to_rad(-14.0),deg_to_rad(27.0))
	var hand_yaw := deg_to_rad(12.0+70.0*(1.0-smoothstep(-47.0,35.0,rad_to_deg(pitch))))
	var fingers := Vector3(-sin(hand_yaw)*cos(hand_pitch),sin(hand_pitch),cos(hand_yaw)*cos(hand_pitch))
	var across := fingers.cross(Vector3.UP).normalized()
	orient_palm(pose,rig,author,"r",fingers,across,weight)
	SpikeArm.relax_thumb_spread(pose,author,"r",weight)
	var cup := weight*(1.0-release)
	for digit in ["index","middle","ring","pinky"]:
		author.rotate_world(pose,digit+"_01_r",across,deg_to_rad(12.0)*cup)
		author.rotate_world(pose,digit+"_02_r",across,deg_to_rad(17.0)*cup)
		author.rotate_world(pose,digit+"_03_r",across,deg_to_rad(9.0)*cup)
	var off_hand := left_shoulder+Vector3(0.11,-0.51,0.07)/scale_
	author.limb(pose,"upperarm_l","lowerarm_l","hand_l",off_hand,Vector3(0.60,-0.20,0.25),weight)

func prepare_spike_driver() -> void:
	spike_pose_driver.setter = player
	spike_pose_driver.bind_plant_tracks(player)
	spike_pose_driver.jump = approach
	spike_pose_driver.swing_practice = false
	spike_pose_driver.camp_swing.serve_power_motion=0.
	spike_pose_driver.camp_swing.configure_serve_windup(false)
	spike_pose_driver.camp_swing.serve_arm_motion=true
	spike_pose_driver.camp_swing.configure_serve_finish(spike_pose_driver.camp_swing.serve_power_motion)
	spike_pose_driver.approach_steps = serve_approach_steps
	spike_pose_driver.force_contact_tilt = true
	spike_pose_driver.torso_forward_bias_degrees = active_forward_lean_degrees
	spike_pose_driver.attack_contact_lean=Vector2(0.,deg_to_rad(active_forward_lean_degrees))
	spike_pose_driver.first_air_pose=-INF
	spike_pose_driver.air_pose_rate=1.
	spike_pose_driver.live_swing_phase=0.
	spike_pose_driver.contact_phase=0.
	spike_pose_driver.swing_started = takeoff_time()
	spike_pose_driver.swing_charge_started = takeoff_time()
	spike_pose_driver.swing_drive_started = -INF
	spike_pose_driver.swing_drive_duration = 0.18
	spike_pose_driver.swing_power = 1.0
	spike_pose_driver.swing_contact = Vector3.INF
	spike_pose_driver.approach_pressed_at = approach_start_time()
	spike_pose_driver.approach_set_touched_at = approach_start_time()
	spike_pose_driver.approach_expected_hit_at = contact_time()
	spike_pose_driver.swing_aim = serve_start+forward*18.0
	spike_pose_driver.swing_contact_aim = spike_pose_driver.swing_aim
	spike_pose_driver.plant_arm_lift_started = false
	spike_pose_driver.swing_palm_roll = 0.0
	spike_pose_driver.selected_spike_spin = strike_spin_mode()
	spike_pose_driver.struck_spike_spin = strike_spin_mode()
	spike_pose_driver.approach_arm_transition.clear()
	spike_pose_driver.approach_render_rotations.clear()
	spike_pose_driver.swing_finish_pose.clear()

func spike_contact_forward_reach() -> float:
	return .33+SERVE_CONTACT_LEAD*.5

func sample_spike_swing(time: float) -> void:
	var age := maxf(0.0,time-contact_time())
	var weight := 1.0-smoothstep(0.19,0.44,age)
	if age >= .65: return
	var rig: Skeleton3D = player.skeleton
	var drive_start := contact_time()-spike_pose_driver.swing_drive_duration
	var drive := clampf((time-drive_start)/spike_pose_driver.swing_drive_duration,0.0,1.0)
	var extension := spike_pose_driver.smootherstep(0.08,1.0,drive)
	var follow := 1.0-(1.0-clampf(age/0.19,0.0,1.0))**2
	var shoulder := rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin
	var reach := Vector3(-0.05,0.78,spike_contact_forward_reach())/rig.global_basis.y.length()
	var contact := to_local(rig.to_global(shoulder+reach))
	spike_pose_driver.clock = time
	spike_pose_driver.stage_start = contact_time()
	spike_pose_driver.stage = MatchAttack.Stage.HIT if age > 0.0 else MatchAttack.Stage.SET
	spike_pose_driver.swing_drive_started = drive_start if time >= drive_start else -INF
	if age > 0.0 and not spike_pose_driver.swing_contact.is_finite():
		spike_pose_driver.contact_phase=spike_pose_driver.live_swing_phase
		spike_pose_driver.approach_arm_transition.assign(approach_poses.back())
		spike_pose_driver.contact_offset=reach
		spike_pose_driver.swing_contact = contact
	if age > 0.0: contact = spike_pose_driver.swing_contact
	var lift := spike_pose_driver.smootherstep(0.08,0.26,time-takeoff_time())
	spike_pose_driver.pose_bow_draw(1.0/APPROACH_SAMPLE_RATE,weight,contact,extension,follow,1.0,lift,self)

func shape_float_strike(_pose: Array, _rig: Skeleton3D, _author: RefCounted, _time: float) -> void:
	# The spike strike is already included in the sampled approach poses.
	pass

func finish_float_wrist(pose: Array, rig: Skeleton3D, author: RefCounted, time: float) -> void:
	if time>=takeoff_time() and time<=contact_time()+.44:
		rig.set_meta("driven_arm_frame",Engine.get_process_frames())
	var weight := smoothstep(toss_release_time()+0.09,toss_release_time()+0.25,time)*(1.0-smoothstep(toss_release_time()+0.22,approach_start_time(),time))
	SpikeArm.align_wrist_to_forearm(pose,author,0.82*weight)

func set_forward_lean(value: float) -> void:
	forward_lean_degrees = value
	if elapsed < 0.0 and not running: reset()

func set_jump_height(value: float) -> void:
	jump_height = value
	if elapsed < 0.0 and not running: reset()

func set_jump_carry(enabled: bool) -> void:
	jump_carry_enabled = enabled
	if elapsed < 0.0 and not running: reset()
