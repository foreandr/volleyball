extends RefCounted

const Jump = preload("res://scripts/setter_jump.gd")
const Swing = preload("res://scripts/spike_arm_swing.gd")
const Contact = preload("res://scripts/gym_physics.gd")
const HandPose = preload("res://scripts/hand_setting_pose.gd")
const StrikePalm = preload("res://scripts/spike_palm_contact.gd")
const ATTACK_CONTACT_RADIUS := .46
const PALM_CONTACT := 2./60.
var last_elbow := Quaternion.IDENTITY
var last_shoulder := Quaternion.IDENTITY
var last_shoulder_time := -1.
var reach_assist := Vector3.ZERO
const DRIVE_CONTACT_JOINTS := ["pelvis","spine_01","spine_02","clavicle_r","upperarm_r","lowerarm_r","hand_r"]
var drive_contact_pose: Dictionary = {}
var previous_drive_wrist_height := -INF
var previous_drive_ball_height := -INF
var finish_hip := -1.

func remember_drive_contact(rig:Skeleton3D) -> void:
	drive_contact_pose.clear()
	for joint in DRIVE_CONTACT_JOINTS:
		var id := rig.find_bone(joint)
		drive_contact_pose[id]=rig.get_bone_pose_rotation(id)

var follow_through_scale := 1.
var leg_extension_rate := 1.
const JUMP_FLOAT_TUCK_SCALE := .30
const JUMP_FLOAT_TOSS_SCALE := .65
var body_finish_scale := 1.
var float_windup_bend := 0.
var serve_power_motion := 0.
enum AttackPhase { BACKSWING, LIFT, PULLBACK, SWING }
var attack_phase := AttackPhase.BACKSWING

func begin_plant_frame(lifting: bool) -> void:
	attack_phase=AttackPhase.LIFT if lifting else AttackPhase.BACKSWING

var serve_arm_motion := false
var serve_frame_delta := 1./60.

static func power_serve_motion(kmh:float) -> float:
	return smoothstep(95.,130.,kmh)
const JUMP_FLOAT_WINDUP_BEND := 28.
var leg_tuck_scale := 1.
var extra_heel_tuck := -.10
const GUIDE_JOINTS := ["upperarm_l","lowerarm_l","hand_l"]
const GUIDE_DEGREES_PER_SECOND := [720.,600.,420.]
var guide_pose: Array[Quaternion]=[]
var guide_rig_id := 0
var guide_age := -INF

func apply(hitter: Node3D,attack_jump: Jump,phase: String,swing_time: float,contact_swing_time: float,
		ball_world: Vector3,source: Vector3,endpoint: Vector3,strike_point: Vector3,landing: Vector3,
		strike_shoulder_offset: Vector3,height: float,speed_factor: float,speed: float,
		spike_pike_scale: float,spin_choice: int,net_clear_time: float,roll_shot := false,tip_shot := false,roll_reach := 0., track_contact := false, shovel := false, pin_contact := false, precise_pad_contact := false, early_palm := false, shoulder_step := INF, crossing_quick := 0., quick_stroke := false, contact_lean := Vector2.ZERO, contact_body := {}, drive_palm := false, contact_offset_seconds := INF, seconds_to_drive := INF, guide_contact := Vector3.INF) -> void:
	if swing_time>.65:
		if attack_jump.active: limit_guide_arm(hitter.skeleton,attack_jump.elapsed)
		if last_shoulder_time>=0.:
			var rig: Skeleton3D=hitter.skeleton
			var id := rig.find_bone("upperarm_r")
			var rest_target := rig.get_bone_pose_rotation(id)
			var gap := last_shoulder.angle_to(rest_target)
			var budget := deg_to_rad(660.)*(swing_time-last_shoulder_time)
			if gap>budget:
				last_shoulder=last_shoulder.slerp(rest_target,budget/gap)
				rig.set_bone_pose_rotation(id,last_shoulder)
				last_shoulder_time=swing_time
			else: last_shoulder_time=-1.
			protect_hitting_arm(hitter)
		return
	var recovery := smoothstep(.36,.65,swing_time)
	var rig: Skeleton3D=hitter.skeleton
	# This chain already has its own swing and twist limits. Render the same
	# chain that the swept palm contact test samples on this frame.
	if track_contact and not (tip_shot or roll_shot or shovel) and swing_time>0.:
		rig.set_meta("driven_arm_frame",Engine.get_process_frames())
	var pose: Array=[]
	for id in rig.get_bone_count(): pose.append(rig.get_bone_pose(id))
	var drive_age := swing_time*speed_factor
	var reach := smoothstep(.025,.13,drive_age)
	# Give the elbow and ribs a real-time lead even on a very fast stroke.
	# The final extension still uses the original contact clock.
	var preparation := 0.
	if phase=="set" and not (tip_shot or roll_shot or shovel) and is_finite(seconds_to_drive):
		preparation=1.-smoothstep(.045,.26,seconds_to_drive)
		var pre_reach:=.18 if serve_arm_motion else .45
		# Let the shoulder and ribs prepare during pullback. Ball tracking can
		# extend the hitting arm only once the forward swing has begun.
		var lead := pre_reach*preparation
		if not serve_arm_motion: lead*=smoothstep(.025,.065,drive_age)
		reach=lead+(1.-lead)*reach
	if attack_jump.active and attack_jump.elapsed>attack_jump.load_duration():
		attack_phase=AttackPhase.SWING if phase=="spike" or reach>0. else AttackPhase.PULLBACK
	var follow := 0.0
	var straight_finish := not (roll_shot or tip_shot or shovel)
	var directed_finish := phase=="spike" and not contact_body.is_empty()
	if phase!="spike": finish_hip=-1.
	if phase=="spike":
		var progress := clampf((swing_time-contact_swing_time)*speed_factor/(.32*follow_through_scale),0.,1.)
		follow=progress*(1.5-.5*progress)
		if tip_shot: follow*=.16
		if roll_shot: follow*=lerpf(.42,.70,roll_reach)
	var author = hitter.get_pose_author()
	var airborne := smoothstep(0.,.12,attack_jump.elapsed-attack_jump.load_duration()) if attack_jump.active else 0.
	var air_age := attack_jump.elapsed-attack_jump.load_duration()
	var apex_offset := air_age-attack_jump.flight_duration(height,true)*.48
	var hardness := 0.0 if tip_shot or roll_shot else smoothstep(12.,32.,speed)
	var turn_phase := apex_offset*lerpf(1.,1.65,hardness)+.035*hardness
	var load_weight := airborne*(1.-smoothstep(-.14,.14,turn_phase))
	var toward_feed := (source-hitter.global_position).slide(Vector3.UP).normalized()
	var feed_local := hitter.global_basis.inverse()*toward_feed
	# A right-handed hitter draws the striking shoulder back on either pin.
	var opening := -deg_to_rad(lerpf(78.,34.,smoothstep(-.8,.8,feed_local.x)))*load_weight*lerpf(1.,1.12,hardness)
	var hip_turn := opening*.28
	var twist := opening-hip_turn
	var shot_origin := strike_point if phase=="spike" else endpoint
	var shot_local := rig.global_basis.inverse()*shot_origin.direction_to(landing)
	var heading := clampf(atan2(shot_local.x,shot_local.z),-1.35,1.35)
	var hip_share := lerpf(.46,.72,smoothstep(.15,.95,absf(heading)))
	hip_turn+=heading*hip_share*smoothstep(-.20,.055,turn_phase)
	twist+=heading*(1.-hip_share)*smoothstep(-.15,.085,turn_phase)
	if phase=="spike" and not directed_finish:
		var carry := smoothstep(PALM_CONTACT,.27,(swing_time-contact_swing_time)*lerpf(1.,1.45,serve_power_motion))
		if tip_shot: carry*=.18
		if roll_shot: carry*=lerpf(.4,.65,roll_reach)
		hip_turn+=(heading*.30+deg_to_rad(24.)*hardness)*carry*lerpf(1.,1.23,serve_power_motion)
		twist+=(heading*.13+deg_to_rad(12.)*hardness)*carry*lerpf(1.,1.25,serve_power_motion)
	# Load the chest through the draw, then release the arch into the strike.
	var draw_load := smoothstep(.055,attack_jump.flight_duration(height,true)*.48-.11,air_age)
	draw_load *= 1.-smoothstep(-.11,.045,apex_offset)
	var arch := (deg_to_rad(9.)*load_weight+deg_to_rad(11.)*draw_load)*spike_pike_scale*lerpf(1.,1.50,serve_power_motion)
	twist-=deg_to_rad(lerpf(18.,25.,hardness))*draw_load
	if straight_finish:
		var square:=smoothstep(.35,.96,reach)
		hip_turn=lerpf(hip_turn,heading*hip_share,square)
		twist=lerpf(twist,heading*(1.-hip_share),square)
	author.rotate_world(pose,"spine_01",Vector3.RIGHT,-arch*.45)
	author.rotate_world(pose,"spine_02",Vector3.RIGHT,-arch*.55)
	author.rotate_world(pose,"spine_01",Vector3.UP,twist*.45)
	author.rotate_world(pose,"spine_02",Vector3.UP,twist*.55)
	# Raise the striking shoulder in the chest's own lateral plane as the arm reaches.
	var across: Vector3=author.point(pose,"upperarm_l")-author.point(pose,"upperarm_r")
	var bend_axis := Vector3.UP.cross(across).normalized()
	var contact_bend := deg_to_rad(28.)*smoothstep(-.19,-.025,apex_offset)*(1.-smoothstep(.055,.28,apex_offset))
	author.rotate_world(pose,"spine_01",bend_axis,contact_bend*.45)
	author.rotate_world(pose,"spine_02",bend_axis,contact_bend*.55)
	var lean_weight := reach*airborne if phase=="set" else 1.-smoothstep(0.,.13,swing_time-contact_swing_time)
	if not contact_lean.is_zero_approx() and lean_weight>0.:
		author.rotate_world(pose,"spine_01",Vector3.BACK,contact_lean.x*lean_weight*.45)
		author.rotate_world(pose,"spine_02",Vector3.BACK,contact_lean.x*lean_weight*.55)
		author.rotate_world(pose,"spine_02",Vector3.RIGHT,contact_lean.y*lean_weight)
	var tuck_age := maxf(0.,air_age-.015)
	var since_hit := swing_time-contact_swing_time if phase=="spike" else 0.
	var leg_apex_offset := apex_offset-maxf(0.,since_hit)*(1.-leg_extension_rate) + .06*serve_power_motion*smoothstep(0.,.13,since_hit)
	var extension := smoothstep(-.055,.245,leg_apex_offset)
	var landing_blend := 1.-smoothstep(.19,.33,since_hit)
	var leg_weight := smoothstep(0.,.055,tuck_age)*landing_blend*leg_tuck_scale if attack_jump.active else 0.
	var athleticism := clampf(float(hitter.attributes.get("Athleticism",65))/100.,0.,1.)
	var clearance := maxf(0.,absf(4.-hitter.global_position.z)-.23)
	var reach_length := float(hitter.height_cm)*.006
	var net_angle := asin(clampf(clearance/reach_length,0.,1.)) if roll_shot or tip_shot else INF
	var drive := smoothstep(9.,40.,speed) if not (roll_shot or tip_shot) else .12
	var intensity := lerpf(.13,1.,maxf(drive,hardness))
	var peak_time := lerpf(.235,.175,drive*(.55+.45*athleticism))
	var crunch_time:=since_hit*lerpf(1.,1.65,serve_power_motion)
	var pike := smoothstep(.015,peak_time,crunch_time)*(1.-smoothstep(peak_time,.38,crunch_time))
	var chest_fold := minf(deg_to_rad((lerpf(26.,60.,athleticism)+15.*hardness))*spike_pike_scale,net_angle)*intensity*pike*body_finish_scale*lerpf(1.,1.45,serve_power_motion)
	if serve_arm_motion:
		chest_fold *= .75
	author.rotate_world(pose,"spine_01",Vector3.RIGHT,chest_fold*.65)
	author.rotate_world(pose,"spine_02",Vector3.RIGHT,chest_fold*.35)
	var leg_angle := minf(deg_to_rad((lerpf(24.,53.,athleticism)+12.*hardness))*spike_pike_scale,net_angle)*minf(1.,intensity*spike_pike_scale)*body_finish_scale*lerpf(1.,1.28,serve_power_motion)
	var heel_rise := smoothstep(2./60.,16./60.,air_age)
	var knee_load := leg_weight*(1.-extension)
	var lift_pose := knee_load
	var pelvis := rig.find_bone("pelvis")
	var parent_pose: Transform3D = author.world_pose(pose,rig.get_bone_parent(pelvis))
	pose[pelvis].origin += parent_pose.basis.inverse()*Vector3.BACK*.045*lift_pose/rig.global_basis.z.length()
	rig.set_bone_pose_position(pelvis,pose[pelvis].origin)
	author.rotate_world(pose,"pelvis",Vector3.RIGHT,deg_to_rad(-15.1)*lift_pose)
	author.rotate_world(pose,"pelvis",Vector3.BACK,deg_to_rad(-2.7)*lift_pose)
	for side in ["r","l"]:
		var calf := "calf_"+str(side)
		var foot := "foot_"+str(side)
		var thigh := "thigh_"+str(side)
		var hip: Vector3 = author.point(pose,thigh)
		var leg: Vector3 = (author.point(pose,calf)-hip).normalized()
		var outward := -.12 if side=="r" else .12
		var thigh_axis := Vector3(.33,-.74,.58) if side=="l" else Vector3(-.13,-.80,.59)
		var trailing_thigh := Vector3(.17,-.89,-.43) if side=="l" else Vector3(-.14,-.84,-.53)
		thigh_axis = thigh_axis.normalized().slerp(trailing_thigh.normalized(),lift_pose)
		author.aim_joint(pose,thigh,calf,hip+leg.slerp(thigh_axis.slerp(Vector3(outward,-cos(leg_angle),sin(leg_angle)).normalized(),extension),leg_weight))
		var knee: Vector3 = author.point(pose,calf)
		var shin: Vector3 = (author.point(pose,foot)-knee).normalized()
		# In the edited hang the ankles rise above the knees while the toes hang down.
		var seat := hip+Vector3(outward*.45,-.065,-.17)/rig.global_basis.y.length()
		var full_tuck := (seat-knee).normalized()
		var previous_tuck := Vector3(outward,.83,-.55).normalized()
		var heel := previous_tuck.slerp(full_tuck,lerpf(.28,.84,athleticism))
		var extended := (knee-hip).normalized()
		var blend := heel_rise*landing_blend*(leg_tuck_scale+extra_heel_tuck*(1.-extension))
		# Unfold in the forward/back plane; a 3D arc can swing an ankle sideways mid-stroke.
		var folded := atan2(heel.z,-heel.y)
		if folded>0.: folded-=TAU
		if not serve_arm_motion: folded+=deg_to_rad(10.)*lift_pose
		# Let the heels begin to drop as the tuck peaks, before the full extension.
		folded+=deg_to_rad(12.)*smoothstep(16./60.,28./60.,air_age)
		var fold_angle := lerpf(folded,atan2(extended.z,-extended.y),extension)
		var lateral := lerpf(heel.x,extended.x,extension)
		var plane_length := sqrt(maxf(0.,1.-lateral*lateral))
		var shin_target := Vector3(lateral,-cos(fold_angle)*plane_length,sin(fold_angle)*plane_length)
		author.aim_joint(pose,calf,foot,knee+shin.slerp(shin_target,blend))
		var ankle: Vector3 = author.point(pose,foot)
		var toes := "ball_"+str(side)
		var toe_axis: Vector3 = (author.point(pose,toes)-ankle).normalized()
		var shin_axis := (ankle-knee).normalized()
		var foot_side := Vector3.RIGHT.rotated(Vector3.UP,outward*.85)
		var hanging_toes := shin_axis.cross(foot_side).normalized()
		author.aim_joint(pose,foot,toes,ankle+toe_axis.slerp(hanging_toes,leg_weight))
	# Apply pelvic rotation after solving the tuck so both legs inherit it.
	author.rotate_world(pose,"pelvis",Vector3.UP,hip_turn)
	var narrow_tuck := maxf(.88,1.-leg_tuck_scale)*smoothstep(.035,.14,air_age)*landing_blend
	if attack_jump.active and narrow_tuck>0.:
		# Ease out the sideways kick as the feet leave the plant.
		for side in ["l","r"]:
			var thigh := "thigh_"+str(side)
			var calf := "calf_"+str(side)
			var foot := "foot_"+str(side)
			var hip: Vector3 = author.point(pose,thigh)
			var knee: Vector3 = author.point(pose,calf)
			var thigh_axis := hip.direction_to(knee)
			var shin_axis := knee.direction_to(author.point(pose,foot))
			var hip_axis:Vector3=author.point(pose,"thigh_l").direction_to(author.point(pose,"thigh_r"))
			thigh_axis-=hip_axis*thigh_axis.dot(hip_axis)*narrow_tuck
			shin_axis-=hip_axis*shin_axis.dot(hip_axis)*narrow_tuck
			author.aim_joint(pose,thigh,calf,hip+thigh_axis)
			knee = author.point(pose,calf)
			author.aim_joint(pose,calf,foot,knee+shin_axis)
	var draw_end := attack_jump.flight_duration(height,true)*.48-.095
	var draw := smoothstep(0.,minf(.12,draw_end),air_age) if attack_jump.active else 0.
	var origin := strike_point if phase=="spike" else ball_world
	var shot_axis := (rig.global_basis.inverse()*origin.direction_to(landing)).normalized()
	var hip_drive := smoothstep(.06,.80,reach) if phase!="spike" else 1.
	var chest_drive := smoothstep(.24,.96,reach) if phase!="spike" else 1.
	var cross_body := smoothstep(.46,.80,absf(shot_axis.slide(Vector3.UP).normalized().x)) if drive_palm and phase=="set" else 0.
	var drive_through_torso := track_contact and precise_pad_contact and not (roll_shot or tip_shot or shovel)
	if drive_through_torso:
		# Lead the hard swing with the hips and ribs so the arm can extend in front of the chest.
		var turn_in := smoothstep(lerpf(.12,.06,cross_body),lerpf(.65,.51,cross_body),reach)
		hip_drive=maxf(hip_drive,.96*turn_in)
		chest_drive=maxf(chest_drive,turn_in)
	if directed_finish:
		# The pelvis carries both knees. Lead with it, then square the ribs to the same shot.
		Swing.turn_into_shot(pose,author,shot_axis,1.,1.,.95)
		var settle := smoothstep(0.,.105,since_hit)
		for bone:int in contact_body:
			var rotation:Quaternion=contact_body[bone]
			pose[bone].basis=Basis(rotation.slerp(pose[bone].basis.get_rotation_quaternion(),settle))
	else:
		Swing.turn_into_shot(pose,author,shot_axis,.88*hip_drive*airborne,chest_drive*airborne,lerpf(.65,.77,cross_body))
	var arm_target := rig.to_local(ball_world)
	if phase=="spike":
		arm_target=author.point(pose,"upperarm_r")+strike_shoulder_offset
	if phase=="spike" and finish_hip<0.: finish_hip=1. if shot_axis.x>.12 else 0.
	var raised := serve_arm_motion or not (quick_stroke or roll_shot or tip_shot or shovel)
	var elbow_cap:=180.
	if serve_arm_motion and phase=="set":
		if is_finite(contact_offset_seconds):
			elbow_cap=lerpf(129.,176.,smoothstep(-.073,.016,contact_offset_seconds))
		else:
			elbow_cap=lerpf(129.,177.,smoothstep(.48,.99,reach))
	var hip_choice := finish_hip if follow>0. and straight_finish else (1. if follow>0. and shot_axis.x>.12 else 0.)
	Swing.apply(pose,hitter.get_pose_author(),arm_target,maxf(preparation,maxf(draw,smoothstep(0.,.065,swing_time))),reach,follow,maxf(draw,reach),1. if quick_stroke else 0.,hip_choice,Swing.DEFAULT_ELBOW_CLEARANCE,0.,INF,shot_axis,0.,.055,false,true,false,smoothstep(0.,.12,swing_time-net_clear_time) if phase=="spike" and net_clear_time>=0. and spin_choice!=3 else 0.,(hip_turn+twist)*draw_load,straight_finish,float_windup_bend,raised,elbow_cap,Swing.elbow_bend if phase=="set" else 0.0)
	# Pronate through the forearm while the striking hand is drawing back.
	var palm_weight := smoothstep(.015,.11,air_age)*(1.-smoothstep(.10,.65,reach))
	if palm_weight>0. and follow==0. and not quick_stroke and not serve_arm_motion:
		var hand: Vector3=author.point(pose,"hand_r")
		var elbow_point: Vector3=author.point(pose,"lowerarm_r")
		var arm_axis := elbow_point.direction_to(hand)
		var fingers_axis: Vector3=hand.direction_to(author.point(pose,"middle_01_r"))
		var across_hand: Vector3=author.point(pose,"pinky_01_r")-author.point(pose,"index_01_r")
		var normal := fingers_axis.cross(across_hand).normalized().slide(arm_axis)
		var down := Vector3.DOWN.slide(arm_axis)
		if normal.length_squared()>.01 and down.length_squared()>.01:
			var turn := normal.signed_angle_to(down,arm_axis)
			author.rotate_world(pose,"lowerarm_r",arm_axis,turn*palm_weight)
	var wrap := smoothstep(.055,.14,swing_time)*(1.-smoothstep(.34,.54,swing_time))
	if phase=="spike" and straight_finish: wrap*=1.-smoothstep(PALM_CONTACT,.10,swing_time-contact_swing_time)
	if wrap>0. and not tip_shot and (not serve_arm_motion or phase=="spike"):
		var wrap_axis := attack_spin_axis(shot_axis,spin_choice)
		var wrap_degrees := [24.,33.,33.,0.,-16.]
		author.rotate_world(pose,"hand_r",wrap_axis,deg_to_rad(float(wrap_degrees[spin_choice]))*wrap)
	var expected_contact := guide_contact if guide_contact.is_finite() else endpoint
	var guide_target := rig.to_local(strike_point if phase=="spike" else expected_contact)
	var shoulder: Vector3 = author.point(pose,"upperarm_l")
	const Limits=preload("res://scripts/practice_joint_limits.gd")
	var guide_clock:=since_hit if phase=="spike" or not serve_arm_motion else (contact_offset_seconds if is_finite(contact_offset_seconds) else -1.)
	var guide_phase:=Limits.guide_phase(guide_clock,Limits.SERVE_GUIDE_DELAY if serve_arm_motion else Limits.GUIDE_DELAY)
	var guide_drop:=smoothstep(.14,1.,guide_phase)
	Swing.apply_guide_arm(pose,author,guide_target-shoulder,Vector3(.8,.1,-.2),guide_drop,airborne)
	Swing.extend_pointing_hand(pose,author,"l",airborne*(1.-guide_drop))
	# The striking hand still opens and closes on the original contact clock.
	var strike_drop:=maxf(smoothstep(.19 if serve_arm_motion else .30,.86 if serve_arm_motion else .97,reach),follow)
	if phase=="spike": strike_drop=1.
	elif is_finite(contact_offset_seconds):
		strike_drop=maxf(strike_drop,smoothstep(-.198 if serve_arm_motion else -.14,-.028 if serve_arm_motion else -.005,contact_offset_seconds))
	Swing.extend_pointing_hand(pose,author,"r",airborne*(1.-strike_drop))
	if airborne>0.:
		var wrist: Vector3=author.point(pose,"hand_l")
		var forearm: Vector3=author.point(pose,"lowerarm_l").direction_to(wrist)
		var pointing := airborne*(1.-guide_drop)
		# Keep the small palm turn in the forearm and let it unwind as the guide arm tucks.
		author.rotate_world(pose,"lowerarm_l",forearm,deg_to_rad(-28.)*pointing)
		var fingers: Vector3=wrist.direction_to(author.point(pose,"middle_01_l"))
		var target_axis := wrist.direction_to(guide_target)
		var bend := minf(pointing,deg_to_rad(22.)/maxf(.001,forearm.angle_to(target_axis)))
		var direction := fingers.slerp(forearm.slerp(target_axis,bend),airborne)
		author.aim_joint(pose,"hand_l","middle_01_l",wrist+direction)
	# Nudge the authored pose toward the near surface of a reachable ball.
	var palm_center: Vector3=author.point(pose,"hand_r").lerp(author.point(pose,"middle_01_r"),.8)
	var offset := ball_world-rig.to_global(palm_center)
	var wanted := Vector3.ZERO
	if phase=="set" and swing_time>0. and offset.length()>.001:
		var proximity := 1.-smoothstep(ATTACK_CONTACT_RADIUS,.62,offset.length())
		wanted=offset.normalized()*clampf(offset.length()-Contact.BALL_RADIUS,0.,.20)*proximity*reach
	var assist_dt := clampf(swing_time-maxf(0.,last_shoulder_time),0.,.033)
	reach_assist=reach_assist.move_toward(wanted,assist_dt*1.8)
	var shift := rig.global_basis.inverse()*reach_assist
	for bone in ["spine_02","upperarm_r"]:
		if directed_finish and bone=="spine_02": continue
		var pivot: Vector3=author.point(pose,bone)
		var lever := palm_center-pivot
		var target := lever+shift*(.45 if bone=="spine_02" else .55)
		var axis := lever.cross(target)
		if axis.length_squared()>.00000001:
			author.rotate_world(pose,bone,axis.normalized(),minf(lever.angle_to(target),deg_to_rad(5. if bone=="spine_02" else 8.)))
	var tracked_drive := track_contact and phase=="set" and attack_phase==AttackPhase.SWING and not tip_shot
	if tracked_drive and reach>.10:
		# Accelerate from behind the ball into its back face. A vertical reach from
		# underneath can brush a ball, but cannot drive it toward the target.
		var drive_axis:=ball_world.direction_to(landing)
		if quick_stroke: drive_axis=hitter.get_parent_node_3d().global_basis.z.normalized().slerp(drive_axis,.32)
		if shovel: drive_axis=(drive_axis.slide(Vector3.UP).normalized()+Vector3.UP*.55).normalized()
		var travel:=lerpf(.33,-.11,smoothstep(.083,.146,swing_time*speed_factor))
		if precise_pad_contact:
			var receding := (ball_world-source).dot(hitter.get_parent_node_3d().global_basis.z)<0.
			# Hold the draw a little longer when the set is moving away from the net.
			travel=lerpf(.38,-.15,smoothstep(.102 if receding else .077,.171 if receding else .136,swing_time*speed_factor))
			if early_palm: travel=lerpf(.35,-.15,smoothstep(.043,.104,swing_time*speed_factor))
			if quick_stroke: travel=lerpf(.30,-.09,smoothstep(.063,.136,swing_time*speed_factor))
			if drive_palm:
				# Keep driving the pad through the set's contact window,
				# then ease it out into the authored follow-through.
				travel=lerpf(.28,-.12,smoothstep(.065,.150,drive_age))
				travel+=clampf((.175-drive_age)*2.6,-.055,.095)*smoothstep(.097,.141,drive_age)
		if is_finite(contact_offset_seconds) and not drive_palm and not roll_shot and not shovel:
			# Keep the palm moving relative to the set through the contact window.
			# Authored playback can reach full extension before this moving ball arrives.
			travel=lerpf(.24,-.15,smoothstep(-.075,.045,contact_offset_seconds))
		# A crossing quick can reach the wrist first. Keep the pad lower and in the drive path.
		var crossing_offset := (drive_axis*.04+Vector3.DOWN*.08)*crossing_quick
		if quick_stroke: crossing_offset=Vector3.UP*.055*crossing_quick
		var pad_axis := (drive_axis.slide(Vector3.UP).normalized()+Vector3.UP*.24).normalized() if drive_palm else drive_axis
		var desired:=rig.to_local(ball_world+crossing_offset-pad_axis*(Contact.BALL_RADIUS+float(StrikePalm.PAD_RADII[0])+travel))
		var wrist_at:Vector3=author.point(pose,"hand_r")
		var knuckle:Vector3=author.point(pose,"middle_01_r")
		var pad:=wrist_at.lerp(knuckle,.64)
		var pole:Vector3=author.point(pose,"lowerarm_r")-author.point(pose,"upperarm_r")
		var shoulder_r:Vector3=author.point(pose,"upperarm_r")
		var authored_upper:=pole
		var outside := (shoulder_r-Vector3(author.point(pose,"upperarm_l"))).normalized()
		# Use the same bend plane when handing the chamber over to contact IK.
		pole=(outside+Vector3.UP*.18) if quick_stroke else pole.normalized().lerp((outside+Vector3.UP*.30).normalized(),smoothstep(.10,.54,reach))
		if raised:
			pole=Swing.serve_elbow_pole(-outside)
		var weight:=smoothstep(.10,.60 if quick_stroke else .72,reach)
		if not precise_pad_contact:
			author.limb(pose,"upperarm_r","lowerarm_r","hand_r",wrist_at+(desired-pad).limit_length(.27),pole,weight,178.,true)
		var forearm:Vector3=author.point(pose,"lowerarm_r").direction_to(author.point(pose,"hand_r"))
		var striking_fingers:Vector3=author.point(pose,"hand_r").direction_to(author.point(pose,"middle_01_r"))
		var edge:Vector3=author.point(pose,"pinky_01_r")-author.point(pose,"index_01_r")
		var normal:=striking_fingers.cross(edge).slide(forearm)
		var toward:=(rig.global_basis.inverse()*drive_axis).slide(forearm)
		if not precise_pad_contact and normal.length_squared()>.001 and toward.length_squared()>.001:
			var roll:=clampf(normal.signed_angle_to(toward,forearm),-1.25,1.25)
			author.rotate_world(pose,"lowerarm_r",forearm,roll*weight)
		# Keep the wrist laid back through approach. Finger turnover follows impact.
		var loaded_fingers:Vector3=author.point(pose,"hand_r").direction_to(author.point(pose,"middle_01_r"))
		var hand_edge:Vector3=author.point(pose,"pinky_01_r")-author.point(pose,"index_01_r")
		var palm_face:Vector3=loaded_fingers.cross(hand_edge).normalized()
		# Lay the fingers behind the pad on a descending pin set.
		var face_goal:Vector3=(rig.global_basis.inverse()*(drive_axis.slide(Vector3.UP).normalized()+Vector3.UP*(.82 if early_palm else (.55 if pin_contact else .17)))).normalized()
		if quick_stroke: face_goal=(rig.global_basis.inverse()*(drive_axis.slide(Vector3.UP).normalized()+Vector3.DOWN*.10)).normalized()
		if drive_palm: face_goal=(rig.global_basis.inverse()*pad_axis).normalized()
		var tilt:=palm_face.cross(face_goal)
		if precise_pad_contact:
			var hand_id_r := rig.find_bone("hand_r")
			var palm_up := Vector3.UP.slide(face_goal).normalized()
			var hand_pose_r: Transform3D = author.world_pose(pose,hand_id_r)
			var fitted := HandPose.hand_basis(palm_up,face_goal.cross(palm_up))*HandPose.hand_basis(loaded_fingers,hand_edge).inverse()*hand_pose_r.basis
			var hand_basis := hand_pose_r.basis.orthonormalized().slerp(fitted.orthonormalized(),weight)
			var pad_offset:Vector3 = hand_pose_r.basis.inverse()*(author.point(pose,"middle_01_r")-hand_pose_r.origin)*.64
			var pad_target := desired-hand_basis*pad_offset-face_goal*.014
			var fitted_wrist := wrist_at.lerp(wrist_at+(pad_target-wrist_at).limit_length(.48),weight)
			if not serve_arm_motion and pad_target.y>shoulder_r.y+.07 and is_finite(previous_drive_wrist_height):
				# Keep the chamber rising, then track the real drop through pin contact.
				var downward_travel := .01
				if drive_palm and is_finite(previous_drive_ball_height):
					downward_travel+=clampf(previous_drive_ball_height-ball_world.y,0.,.12)
				elif pin_contact and not quick_stroke and is_finite(previous_drive_ball_height):
					var drop := clampf(previous_drive_ball_height-ball_world.y,0.,.13)
					downward_travel+=drop*smoothstep(.080,.120,swing_time*speed_factor)
				fitted_wrist.y=maxf(fitted_wrist.y,shoulder_r.y+previous_drive_wrist_height-downward_travel)
			author.limb(pose,"upperarm_r","lowerarm_r","hand_r",fitted_wrist,pole,weight,minf(178.,elbow_cap),true)
			if not serve_arm_motion and not (tip_shot or roll_shot or shovel):
				# Swivel only around the shoulder-wrist axis. This preserves the
				# fitted wrist, reach and elbow flexion on either handed rig.
				var axis:=shoulder_r.direction_to(author.point(pose,"hand_r"))
				var original:=authored_upper.slide(shoulder_r.direction_to(wrist_at))
				var fitted_upper:Vector3=author.point(pose,"lowerarm_r")-shoulder_r
				var correction:=elbow_swivel(axis,original,fitted_upper)
				if not is_zero_approx(correction):
					author.rotate_world(pose,"upperarm_r",axis,correction)
			author.set_world_basis(pose,"hand_r",hand_basis)
			# Keep extended fingertips behind the pad until the ball clears the hand.
			for digit in ["index","middle","ring","pinky"]:
				var finger: Vector3 = author.point(pose,digit+"_01_r").direction_to(author.point(pose,digit+"_02_r"))
				var layback := finger.cross(-face_goal)
				if layback.length_squared()>.001:
					author.rotate_world(pose,digit+"_01_r",layback.normalized(),deg_to_rad(30. if early_palm else 17.)*weight)
		elif tilt.length_squared()>.0001:
			author.rotate_world(pose,"hand_r",tilt.normalized(),minf(1.35 if pin_contact else .92,palm_face.angle_to(face_goal))*weight)
	if tracked_drive:
		previous_drive_ball_height=ball_world.y
		previous_drive_wrist_height=float(author.point(pose,"hand_r").y)-float(author.point(pose,"upperarm_r").y)
	Swing.shape_attack_hand(pose,author,airborne*(1.0-recovery))
	var had_previous_arm:=last_shoulder_time>=0.
	var arm_dt := maxf(0.,swing_time-last_shoulder_time)
	var joints := ["pelvis","spine_01","spine_02","thigh_r","thigh_l","calf_r","calf_l","foot_r","foot_l","clavicle_r","upperarm_r","lowerarm_r","hand_r","clavicle_l","upperarm_l","lowerarm_l","hand_l"]
	for side in ["l","r"]:
		for digit in ["thumb","index","middle","ring","pinky"]:
			for segment in range(1,4):
				joints.append("%s_%02d_%s" % [digit,segment,side])
	var elbow_compensation := Quaternion.IDENTITY
	var settle_contact:=lerpf(.063,.039,serve_power_motion) if serve_arm_motion else .095
	var contact_blend := smoothstep(0.,settle_contact,since_hit) if drive_palm and phase=="spike" else 1.
	for joint in joints:
		var id := rig.find_bone(joint)
		var release_blend := recovery
		if phase=="spike" and joint in ["upperarm_r","lowerarm_r","hand_r"]:
			release_blend=smoothstep(contact_swing_time+.32/speed_factor,.65,swing_time)
		var rotation: Quaternion=pose[id].basis.get_rotation_quaternion().slerp(rig.get_bone_pose_rotation(id),release_blend)
		if contact_blend<1. and drive_contact_pose.has(id):
			rotation=Quaternion(drive_contact_pose[id]).slerp(rotation,contact_blend)
		if joint=="upperarm_r":
			# Near full extension the elbow solver can choose opposite shoulder twists on adjacent frames.
			if is_finite(shoulder_step) or (drive_palm and phase=="set" and swing_time>.055):
				var previous := last_shoulder if last_shoulder_time>=0. else rig.get_bone_pose_rotation(id)
				var elbow := rig.find_bone("lowerarm_r")
				if rig.get_bone_parent(elbow)==id:
					var axis := rig.get_bone_pose_position(elbow).normalized()
					var twist_step := shoulder_step if is_finite(shoulder_step) else deg_to_rad(440.)*arm_dt
					var limited := limit_shoulder_twist(previous,rotation,axis,twist_step)
					# Keep the authored elbow direction and palm path while smoothing upper-arm roll.
					elbow_compensation = limited.inverse()*rotation
					rotation=limited
			elif phase=="spike" and since_hit>PALM_CONTACT and last_shoulder_time>=0.:
				var budget := deg_to_rad(660.)*clampf(speed_factor,1.,3.50)*arm_dt/follow_through_scale
				rotation=limit_shoulder_step(last_shoulder,rotation,budget)
			last_shoulder=rotation
			last_shoulder_time=swing_time
		if joint=="lowerarm_r":
			if phase=="spike" and since_hit>PALM_CONTACT and not straight_finish:
				var gap := last_elbow.angle_to(rotation)
				var budget := deg_to_rad(840.)*clampf(speed_factor,1.,3.50)*arm_dt
				if gap>budget: rotation=last_elbow.slerp(rotation,budget/gap)
			if serve_arm_motion:
				rotation=elbow_compensation*rotation
				if had_previous_arm:
					var wrist_axis:=rig.get_bone_pose_position(rig.find_bone("hand_r")).normalized()
					var roll_budget:=deg_to_rad(lerpf(760.,1060.,serve_power_motion))*serve_frame_delta
					rotation=limit_shoulder_twist(last_elbow,rotation,wrist_axis,roll_budget)
					if phase=="set":
						var bend_budget:=deg_to_rad(lerpf(1430.,1880.,serve_power_motion))*serve_frame_delta
						rotation=limit_shoulder_step(last_elbow,rotation,bend_budget)
				last_elbow=rotation
			else:
				last_elbow=rotation
				rotation=elbow_compensation*rotation
		if serve_arm_motion and joint=="hand_r":
			rotation=limit_shoulder_step(rig.get_bone_pose_rotation(id),rotation,deg_to_rad(1440.)*serve_frame_delta)
		rig.set_bone_pose_rotation(id,rotation)
	if attack_jump.active and guide_drop<.98: limit_guide_arm(rig,attack_jump.elapsed)
	if phase=="spike" and since_hit>PALM_CONTACT: protect_hitting_arm(hitter)

var lift_local:Array[Quaternion]=[]
var lift_world:Array[Quaternion]=[]
var lift_rig:=0
var last_lift_age:=-INF
const LIFT_BONES:=["upperarm_l","upperarm_r","lowerarm_l","lowerarm_r"]

func finish_lift(actor:Node3D,plant:RefCounted,dt:float,driving:bool,pace:float) -> void:
	var rig:Skeleton3D=actor.skeleton
	var age:float=plant.elapsed-plant.load_duration()
	if lift_rig!=rig.get_instance_id() or age<last_lift_age-.001:
		lift_local.clear()
		lift_world.clear()
	lift_rig=rig.get_instance_id()
	last_lift_age=age
	var drive:=maxf(smoothstep(12.,36.,pace),clampf(float(actor.attributes["Arm swing"])/100.,0.,1.))
	var rate:=lerpf(360.,2950.,drive)+500.*serve_power_motion if driving else lerpf(420.,1350.,drive)
	if age>0.: rate=lerpf(480.,rate,smoothstep(.10,.22,age))
	var next_local:Array[Quaternion]=[]
	var next_world:Array[Quaternion]=[]
	for i in LIFT_BONES.size():
		var bone:=rig.find_bone(LIFT_BONES[i])
		var goal:=rig.get_bone_pose_rotation(bone)
		if lift_world.size()==4 and age>0. and age<.14:
			var parent:=rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.orthonormalized().get_rotation_quaternion()
			goal=(parent.inverse()*lift_world[i]).slerp(goal,smoothstep(0.,.14,age))
		if lift_local.size()==4:
			goal=limit_shoulder_step(lift_local[i],goal,deg_to_rad(rate+(lerpf(90.,400.,drive) if i>=2 else 0.))*dt)
		rig.set_bone_pose_rotation(bone,goal)
	var paired:=smoothstep(.42,.65,plant.elapsed/maxf(.001,plant.load_duration()))*(1.-smoothstep(.045,.165,age))
	if paired>0.: Swing.mirror_serve_lift(rig,paired)
	for joint in LIFT_BONES:
		var bone:=rig.find_bone(joint)
		next_local.append(rig.get_bone_pose_rotation(bone))
		if age<=0.: next_world.append(rig.get_bone_global_pose(bone).basis.orthonormalized().get_rotation_quaternion())
	lift_local=next_local
	if age<=0.: lift_world=next_world

func limit_guide_arm(rig:Skeleton3D,age:float) -> void:
	var id := rig.get_instance_id()
	var delta := age-guide_age
	var continuous := id==guide_rig_id and delta>=0. and delta<=.09
	guide_pose.resize(GUIDE_JOINTS.size())
	for i in GUIDE_JOINTS.size():
		var bone := rig.find_bone(GUIDE_JOINTS[i])
		var rotation := rig.get_bone_pose_rotation(bone)
		if continuous:
			rotation=limit_shoulder_step(guide_pose[i],rotation,deg_to_rad(GUIDE_DEGREES_PER_SECOND[i])*delta)
			rig.set_bone_pose_rotation(bone,rotation)
		guide_pose[i]=rotation
	guide_rig_id=id
	guide_age=age

static func limit_shoulder_twist(previous: Quaternion, target: Quaternion, axis: Vector3, budget: float) -> Quaternion:
	if axis.is_zero_approx(): return target
	var aligned := Quaternion(previous*axis,target*axis)*previous
	return limit_shoulder_step(aligned,target,budget)

static func limit_shoulder_step(previous: Quaternion, target: Quaternion, budget: float) -> Quaternion:
	var gap := previous.angle_to(target)
	return previous.slerp(target,budget/gap) if gap>budget else target

static func elbow_swivel(axis:Vector3,reference:Vector3,fitted:Vector3) -> float:
	var goal:=reference.slide(axis)
	var current:=fitted.slide(axis)
	# The bend plane becomes undefined as the arm straightens.
	var confidence:=smoothstep(.025,.075,minf(goal.length(),current.length()))
	if confidence<=0.: return 0.
	var error:=current.signed_angle_to(goal,axis)
	var limit:=deg_to_rad(35.)
	return (error-clampf(error,-limit,limit))*confidence

func protect_hitting_arm(hitter: Node3D) -> void:
	var rig: Skeleton3D=hitter.skeleton
	preload("res://scripts/player_arm_clearance.gd").resolve(rig,"r")
	last_shoulder=rig.get_bone_pose_rotation(rig.find_bone("upperarm_r"))

static func attack_spin_axis(direction: Vector3, spin: int) -> Vector3:
	var top := Vector3.UP.cross(direction).normalized()
	if spin in [1,2]:
		return (top*.8+Vector3.UP*(-.6 if spin==1 else .6)).normalized()
	return top


func configure_serve_windup(jump_float: bool) -> void:
	extra_heel_tuck = .12 if jump_float else 0.
	leg_tuck_scale = JUMP_FLOAT_TUCK_SCALE if jump_float else 1.0
	body_finish_scale = leg_tuck_scale
	float_windup_bend = JUMP_FLOAT_WINDUP_BEND if jump_float else 0.0

func configure_serve_finish(power: float) -> void:
	follow_through_scale = lerpf(.80, .62, power)
