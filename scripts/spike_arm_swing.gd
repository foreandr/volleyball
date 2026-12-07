extends RefCounted

const SWING_NAME := "06 Low Bow"
const DEFAULT_DRAW_DELAY := 0.05
const DEFAULT_ELBOW_CLEARANCE := 0.12

const ARM_LIFT_PITCH := [-153.0,-148.0,-142.0,-134.0,-124.0,-113.0,-101.0,-88.0,-74.0,-59.0,-44.0,-29.0,-14.0,0.0,14.0,27.0,39.0,49.0,54.0]

static func front_lift_pitch(frame: float) -> float:
	var last := ARM_LIFT_PITCH.size()-1
	var t := clampf(frame,0.,last)
	var i := floori(t)
	return deg_to_rad(lerpf(ARM_LIFT_PITCH[i],ARM_LIFT_PITCH[mini(i+1,last)],t-i))

static func follow_heading(target: Vector3, origin: Vector3, facing := 0.0) -> float:
	var direction := target-origin
	return clampf(angle_difference(facing,atan2(direction.x,direction.z)),-0.95,0.95)

# Both landmarks and the outgoing direction are in skeleton space, including on a mirrored rig.
static func turn_into_shot(pose: Array, author: RefCounted, direction: Vector3, hip_drive: float, chest_drive: float, chest_limit := .65) -> void:
	var target := direction.slide(Vector3.UP).normalized()
	if target.is_zero_approx(): return
	var hips: Vector3 = author.point(pose,"thigh_l") - author.point(pose,"thigh_r")
	var hip_forward := hips.cross(Vector3.UP).normalized()
	var hip_angle := clampf(hip_forward.signed_angle_to(target,Vector3.UP),-PI/3.,PI/3.)
	author.rotate_world(pose,"pelvis",Vector3.UP,hip_angle*hip_drive)
	# The hips have already carried both legs and the chest. Finish the remaining angle through the rib cage.
	var shoulders: Vector3 = author.point(pose,"upperarm_l") - author.point(pose,"upperarm_r")
	var chest_forward := shoulders.cross(Vector3.UP).normalized()
	var chest_angle := clampf(chest_forward.signed_angle_to(target,Vector3.UP),-chest_limit,chest_limit)
	author.rotate_world(pose,"spine_01",Vector3.UP,chest_angle*chest_drive*.45)
	author.rotate_world(pose,"spine_02",Vector3.UP,chest_angle*chest_drive*.55)

const PLAYER_ELBOW_BEND := 80.0

static func cpu_elbow_bend(identity: String) -> float:
	return 50.0+float(posmod(hash(identity),46))

static func apply(pose: Array, author: RefCounted, ball: Vector3, weight: float, extension: float, follow: float, draw_progress: float, arm_lift: float, line_weight: float, elbow_clearance: float, previous_roll: float, roll_step: float, shot_direction: Vector3, compact_finish: float, backswing_reach: float, overhead_entry := false, contact_palm := false, preserve_finish_roll := false, release_roll := 1., draw_yaw := 0., straight_finish := true, windup_elbow_bend := 0.0, raised_chamber := false, serve_elbow_limit := 180.0, chamber_extra_bend := 0.0, limit_chamber_flexion := false) -> float:
	var shoulder: Vector3 = author.point(pose,"upperarm_r")
	var draw := Vector3(-0.04,0.40,0.08).lerp(Vector3(0.02,0.05,-0.12),draw_progress)
	var wrist_target := ball-(ball-shoulder).normalized()*0.06-shot_direction*0.11
	var reach := 0.0
	if contact_palm:
		reach = smoothstep(0.30,0.84,extension)*(1.0-smoothstep(0.0,0.58,follow))
		# Set the wrist underneath the ball so the palm can meet it at full reach.
		wrist_target = wrist_target.lerp(ball-(ball-shoulder).normalized()*0.09,reach)
	var lift_target := Vector3(-0.095,0.035,-0.065) if overhead_entry else Vector3(-0.08,0.40,0.22)
	var raised_draw := draw.lerp(lift_target,arm_lift)
	raised_draw.z -= backswing_reach
	if raised_chamber: raised_draw.y = .40
	raised_draw=raised_draw.rotated(Vector3.UP,draw_yaw)
	var target := (shoulder+raised_draw).lerp(wrist_target,extension)
	target += Vector3(-0.05,0.14,-0.10)*sin(PI*extension)
	var finish := follow
	var straight := smoothstep(0.0,.14,finish) if straight_finish else 0.
	var same_side := line_weight < 0.5
	var finish_point := hip_finish(pose,author,same_side)
	var across: Vector3 = (author.point(pose,"upperarm_l")-shoulder).normalized()
	if contact_palm and finish>0.:
		var hip: Vector3=author.point(pose,"thigh_r" if same_side else "thigh_l")
		var front := across.cross(Vector3.UP).normalized()
		finish_point=hip+front*.085+across*(-.045 if same_side else .035)
	var chest_center: Vector3 = shoulder.lerp(author.point(pose,"upperarm_l"),0.5)
	var cross_body := (finish_point-chest_center).dot(across) > 0.0
	target = follow_through_target(pose,author,shoulder,target,finish_point,finish,same_side,compact_finish,shot_direction if contact_palm else Vector3.ZERO)
	if reach > 0.0 or straight > 0.0:
		var elbow: Vector3 = author.point(pose,"lowerarm_r")
		var wrist: Vector3 = author.point(pose,"hand_r")
		var arm_length := shoulder.distance_to(elbow)+elbow.distance_to(wrist)
		var reach_vector := target-shoulder
		var extended := shoulder+reach_vector.normalized()*maxf(reach_vector.length(),arm_length*0.998)
		target = target.lerp(extended,maxf(reach,straight))
	var elbow_pole := Vector3(-1.0,0.16,-0.84).lerp(Vector3(-0.75,0.38,-0.28),smoothstep(0.62,1.0,extension))
	elbow_pole=elbow_pole.rotated(Vector3.UP,draw_yaw*(1.-smoothstep(.12,.65,extension)))
	var draw_elbow_limit := 112.0+42.0*smoothstep(0.0,0.60,backswing_reach)
	var elbow_limit := lerpf(draw_elbow_limit,178.0 if contact_palm else 158.0,smoothstep(0.29,0.98,extension))
	if contact_palm:
		var wrist_axis := (target-shoulder).normalized()
		var natural_pole := Vector3(-0.78,0.22,0.32).slide(wrist_axis)
		var fallback := Vector3.FORWARD.slide(wrist_axis)
		if fallback.length_squared() < 0.08: fallback = Vector3.DOWN.slide(wrist_axis)
		natural_pole = natural_pole.lerp(fallback,1.0-smoothstep(0.09,0.32,natural_pole.length()))
		elbow_pole = elbow_pole.lerp(natural_pole.normalized(),smoothstep(0.16,0.78,extension))
	elbow_limit = lerpf(lerpf(elbow_limit,179.0,reach),164.0 if same_side else 172.0,finish)
	elbow_limit=lerpf(elbow_limit,179.,straight)
	elbow_limit-=windup_elbow_bend*(1.0-smoothstep(.38,.88,extension))*(1.0-smoothstep(0.,.18,follow))
	elbow_pole = elbow_pole.lerp(finish_elbow_pole(same_side),finish)
	if raised_chamber:
		elbow_pole=serve_elbow_pole(across)
		elbow_limit=minf(elbow_limit,serve_elbow_limit)
		var extra := chamber_extra_bend*(1.0-smoothstep(.10,.72,extension))
		if not is_zero_approx(extra):
			var elbow: Vector3 = author.point(pose,"lowerarm_r")
			var upper := shoulder.distance_to(elbow)
			var lower := elbow.distance_to(author.point(pose,"hand_r"))
			var cosine := (upper*upper+lower*lower-shoulder.distance_squared_to(target))/maxf(.00001,2.0*upper*lower)
			var target_angle := rad_to_deg(acos(clampf(cosine,-1.0,1.0)))
			elbow_limit=clampf(minf(elbow_limit,target_angle)-extra,25.0,178.0)
			if limit_chamber_flexion:
				# The CPU profile specifies flexion from straight. Subtracting it from
				# an already bent arm can close the hand against the forehead.
				var minimum_angle := 180.-chamber_extra_bend
				elbow_limit=maxf(elbow_limit,lerpf(minimum_angle,25.,smoothstep(.10,.72,extension)))
			if extra < 0.0 or (limit_chamber_flexion and target_angle<elbow_limit):
				var distance := sqrt(maxf(0.0,upper*upper+lower*lower-2.0*upper*lower*cos(deg_to_rad(elbow_limit))))
				target=shoulder+shoulder.direction_to(target)*distance
	var base := pose
	if finish > 0.0:
		pose = base.duplicate()
	var solve_weight := 1.0 if finish > 0.0 else weight
	author.limb(pose,"upperarm_r","lowerarm_r","hand_r",target,elbow_pole,solve_weight,elbow_limit,contact_palm and finish>0.)
	if not raised_chamber:
		drop_low_bow_elbow(pose,author,weight*draw_progress*(1.0-arm_lift)*(1.0-smoothstep(0.0,0.48,extension)),elbow_clearance)
	if contact_palm:
		var turnover := smoothstep(0.31,0.88,extension)*(1.0-smoothstep(0.23,0.83,follow))*(1.-straight)
		rotate_strike_shoulder_inward(pose,author,deg_to_rad(42.0)*release_roll*turnover*solve_weight)
	var wrist_alignment := lerpf(0.90,0.68,smoothstep(0.04,0.70,extension))
	wrist_alignment = lerpf(wrist_alignment,0.96,smoothstep(0.0,0.86,follow))
	align_wrist_to_forearm(pose,author,wrist_alignment*solve_weight)
	var palm_progress := maxf(smoothstep(0.20,0.74,extension),follow)
	var face_weight := smoothstep(0.07,0.35,extension)*(1.0-smoothstep(0.35,0.72,extension))*(1.0-smoothstep(0.03,0.60,follow))
	if contact_palm:
		var at_strike := smoothstep(0.36,0.79,extension)*(1.0-smoothstep(0.015,0.38,follow))
		face_weight = maxf(face_weight,at_strike)
		palm_progress = lerpf(palm_progress,follow,at_strike)
	if contact_palm:
		palm_progress *= release_roll
		face_weight=maxf(face_weight,smoothstep(.36,.79,extension)*(1.-release_roll))
	var roll := previous_roll
	if not preserve_finish_roll:
		roll = roll_finish_palm(pose,author,1.-straight,palm_progress,cross_body,previous_roll,roll_step,shot_direction,face_weight*(1.-straight),ball,release_roll*.72*smoothstep(0.015,0.25,follow)*(1.-straight) if contact_palm else 0.0)
	if straight>0.:
		var hip:Vector3=author.point(pose,"thigh_r" if same_side else "thigh_l")
		face_finish_palm(pose,author,hip,smoothstep(.44,1.,finish))
	if finish > 0.0:
		blend_arm(base,pose,author,weight)
	open_strike_hand(base,author,weight*lerpf(0.70,0.94,smoothstep(0.12,0.85,extension)))
	return roll

static func face_finish_palm(pose:Array,author:RefCounted,hip:Vector3,weight:float) -> void:
	if weight<=0.: return
	var wrist:Vector3=author.point(pose,"hand_r")
	var fingers:Vector3=wrist.direction_to(author.point(pose,"middle_01_r"))
	var edge:Vector3=author.point(pose,"pinky_01_r")-author.point(pose,"index_01_r")
	var normal:=fingers.cross(edge).normalized()
	var inward:=wrist.direction_to(hip).slide(fingers)
	if inward.length_squared()<.01 or normal.is_zero_approx(): return
	var adjustment:=clampf(normal.signed_angle_to(inward.normalized(),fingers),-deg_to_rad(22.),deg_to_rad(22.))
	author.rotate_world(pose,"hand_r",fingers,adjustment*weight)

static func open_strike_hand(pose: Array, author: RefCounted, weight: float) -> void:
	# Release the curl inherited from the jump pose without locking the fingers at full extension.
	for finger in ["index","middle","ring","pinky","thumb"]:
		for segment in range(1,4):
			var index: int = author.rig.find_bone("%s_%02d_r" % [finger,segment])
			var current: Quaternion = pose[index].basis.get_rotation_quaternion()
			var relaxed: Quaternion = author.rig.get_bone_rest(index).basis.get_rotation_quaternion()
			pose[index].basis = Basis(current.slerp(relaxed,weight))

static func extend_pointing_hand(pose: Array, author: RefCounted, side: String, weight: float) -> void:
	if weight <= 0.0: return
	for digit in ["thumb","index","middle","ring","pinky"]:
		var base := "%s_01_%s" % [digit,side]
		var middle := "%s_02_%s" % [digit,side]
		var tip := "%s_03_%s" % [digit,side]
		for joint in [base,middle,tip]:
			var id: int = author.rig.find_bone(joint)
			var rest: Basis = author.rig.get_bone_rest(id).basis
			pose[id].basis = pose[id].basis.slerp(rest,weight)
		var knuckle: Vector3 = author.point(pose,middle)
		var axis: Vector3 = author.point(pose,base).direction_to(knuckle)
		var current: Vector3 = knuckle.direction_to(author.point(pose,tip))
		author.aim_joint(pose,middle,tip,knuckle+current.slerp(axis,weight))

	relax_thumb_spread(pose,author,side,weight)

static func relax_thumb_spread(pose: Array, author: RefCounted, side: String, weight: float) -> void:
	var base := "thumb_01_"+side
	var middle := "thumb_02_"+side
	var origin: Vector3 = author.point(pose,base)
	var thumb: Vector3 = origin.direction_to(author.point(pose,middle))
	var index_axis: Vector3 = author.point(pose,"index_01_"+side).direction_to(author.point(pose,"index_02_"+side))
	# Narrow the spread at the base while keeping the outer thumb joints extended.
	var angle := thumb.angle_to(index_axis)
	if angle > deg_to_rad(25.0):
		var turn := minf(deg_to_rad(18.0),angle-deg_to_rad(25.0))
		author.aim_joint(pose,base,middle,origin+thumb.slerp(index_axis,weight*turn/angle))

# Per-finger offsets from the middle finger, measured across the palm.
const ATTACK_FINGER_SPREAD_DEG := {"index":8.0,"ring":-5.0,"pinky":-12.0}

static func shape_attack_hand(pose: Array, author: RefCounted, weight: float) -> void:
	if weight <= 0.0: return
	var wrist: Vector3 = author.point(pose,"hand_r")
	var forward: Vector3 = wrist.direction_to(author.point(pose,"middle_01_r"))
	var across: Vector3 = author.point(pose,"index_01_r")-author.point(pose,"pinky_01_r")
	across=across.slide(forward).normalized()
	var normal := forward.cross(across).normalized()
	var middle: Vector3 = author.point(pose,"middle_01_r").direction_to(author.point(pose,"middle_02_r"))
	var center := middle.slide(normal).normalized()
	for digit: String in ATTACK_FINGER_SPREAD_DEG:
		var base := digit+"_01_r"
		var end := digit+"_02_r"
		var origin: Vector3 = author.point(pose,base)
		var axis: Vector3 = origin.direction_to(author.point(pose,end))
		var fan := center.rotated(normal,deg_to_rad(ATTACK_FINGER_SPREAD_DEG[digit]))
		var target := (fan*axis.slide(normal).length()+normal*axis.dot(normal)).normalized()
		author.aim_joint(pose,base,end,origin+axis.slerp(target,weight))
	# Lay the extended thumb along the index side, in the plane of the palm.
	var thumb: Vector3 = author.point(pose,"thumb_01_r")
	var thumb_axis: Vector3 = thumb.direction_to(author.point(pose,"thumb_02_r"))
	var thumb_goal := forward.rotated(normal,deg_to_rad(32.0))
	author.aim_joint(pose,"thumb_01_r","thumb_02_r",thumb+thumb_axis.slerp(thumb_goal,weight))

static func serve_elbow_pole(across:Vector3) -> Vector3:
	return (-across+Vector3.UP*.20+Vector3.FORWARD*.26).normalized()

static func apply_guide_arm(pose: Array, author: RefCounted, reach: Vector3, reach_pole: Vector3, drop: float, weight: float, strike_reach := 0.0) -> void:
	if weight <= 0.0: return
	var shoulder: Vector3 = author.point(pose,"upperarm_l")
	var elbow: Vector3 = author.point(pose,"lowerarm_l")
	var wrist: Vector3 = author.point(pose,"hand_l")
	var outside: Vector3 = (shoulder-author.point(pose,"upperarm_r")).normalized()
	var up: Vector3 = (author.point(pose,"neck_01")-author.point(pose,"spine_03")).normalized()
	var forward := outside.cross(up).normalized()
	# The guide hand stays on its own side as the elbow descends beside the ribs.
	var tuck_pole := shoulder.direction_to(author.point(pose,"thigh_l")+outside*.035)
	var forearm := forward.slide(tuck_pole).normalized()
	var upper_length:=shoulder.distance_to(elbow)
	var lower_length:=elbow.distance_to(wrist)
	var tuck:=tuck_pole*upper_length+forearm*lower_length
	var lowering:=clampf(maxf(drop,strike_reach),0.,1.)
	# Move around the shoulder on an arc. A straight wrist path through the
	# shoulder collapses the elbow halfway through the swing.
	var axis:=reach.normalized().slerp(tuck.normalized(),lowering) if reach.length_squared()>.00001 else tuck.normalized()
	var radius:=lerpf(upper_length+lower_length,tuck.length(),lowering)
	var target:=shoulder+axis*radius
	author.limb(pose,"upperarm_l","lowerarm_l","hand_l",target,reach_pole.lerp(tuck_pole,smoothstep(.0,.65,lowering)),weight,lerpf(180.0,90.0,lowering))
	# The IK solver leaves a small bend at maximum reach. Finish the pointing pose explicitly.
	elbow = author.point(pose,"lowerarm_l")
	var settle:=smoothstep(.45,.95,lowering)*weight
	if settle>0.:
		author.aim_joint(pose,"upperarm_l","lowerarm_l",shoulder+shoulder.direction_to(elbow).slerp(tuck_pole,settle))
		elbow=author.point(pose,"lowerarm_l")
	var lower_axis: Vector3 = elbow.direction_to(author.point(pose,"hand_l"))
	var extension_weight := weight*(1.0-smoothstep(0.0,.12,lowering))
	author.aim_joint(pose,"lowerarm_l","hand_l",elbow+lower_axis.slerp(shoulder.direction_to(elbow),extension_weight))

static func blend_arm(base: Array, target: Array, author: RefCounted, weight: float, side := "r") -> void:
	# Fade local joint rotations so the IK pole cannot twist the elbow as the wrist comes to rest.
	for joint in ["upperarm","lowerarm","hand"]:
		var index: int = author.rig.find_bone(joint+"_"+side)
		var from: Quaternion = base[index].basis.get_rotation_quaternion()
		var to: Quaternion = target[index].basis.get_rotation_quaternion()
		base[index].basis = Basis(from.slerp(to,weight))

static func recover_same_side_arm(pose: Array, finish: Array, author: RefCounted, weight: float) -> void:
	blend_arm(pose,finish,author,weight)
	var hip: Vector3 = author.point(pose,"thigh_r")
	var left_hip: Vector3 = author.point(pose,"thigh_l")
	var outside := (hip-left_hip).slide(Vector3.UP).normalized()
	# Ease the hanging arm forward beside the hip as the body straightens.
	var arc := sin(PI*weight)
	author.rotate_world(pose,"upperarm_r",outside,0.26*arc)
	var forward := Vector3.UP.cross(outside)
	var shoulder: Vector3 = author.point(pose,"upperarm_r")
	var elbow: Vector3 = author.point(pose,"lowerarm_r")
	var wrist: Vector3 = author.point(pose,"hand_r")
	var fingertips: Vector3 = author.point(pose,"middle_03_r")
	var knee: Vector3 = author.point(pose,"calf_r")
	var thigh_axis := (knee-hip).slide(outside)
	var flank_angle := 0.0
	var thigh_angle := 0.0
	for point: Vector3 in [elbow.lerp(wrist,0.5),wrist,wrist.lerp(fingertips,0.6),fingertips]:
		var height := clampf((point.y-hip.y)/maxf(0.10,shoulder.y-hip.y),0.0,1.0)
		var flank := hip.lerp(shoulder,height)
		var offset := point-flank
		var side_gap := offset.dot(outside)
		var beside_body := 1.0-smoothstep(0.12,0.28,offset.dot(forward))
		var lever := maxf(0.18,shoulder.y-point.y)
		flank_angle = maxf(flank_angle,(0.055-side_gap)*beside_body/lever)

		var along_thigh := clampf((point-hip).dot(thigh_axis)/maxf(0.001,thigh_axis.length_squared()),0.0,1.0)
		var from_thigh := point-hip.lerp(knee,along_thigh)
		var radius := lerpf(0.19,0.13,along_thigh)
		var depth := from_thigh.slide(outside).length()
		var near_thigh := 1.0-smoothstep(radius,radius+0.06,depth)
		var thigh_gap := sqrt(maxf(0.0,pow(radius+0.04,2.0)-depth*depth))
		thigh_angle = maxf(thigh_angle,(thigh_gap-from_thigh.dot(outside))*near_thigh/lever)
	# Hold the leg clearance through the return even after the wrist clears the ribs.
	var flank_turn := minf(flank_angle,0.25)*smoothstep(0.0,0.24,arc)
	var thigh_turn := minf(thigh_angle,0.46)*smoothstep(0.0,0.045,1.0-weight)
	author.rotate_world(pose,"upperarm_r",forward,-maxf(flank_turn,thigh_turn))

static func hip_finish(pose: Array, author: RefCounted, crosscourt: bool, clearance := 0.06) -> Vector3:
	var hip: Vector3 = author.point(pose,"thigh_r" if crosscourt else "thigh_l")
	if not crosscourt: return hip+Vector3(clearance,0.02,0.09)
	var left_hip: Vector3 = author.point(pose,"thigh_l")
	var outside := (hip-left_hip).slide(Vector3.UP).normalized()
	var forward := Vector3.UP.cross(outside)
	return hip+outside*(clearance+0.045)-forward*0.30+Vector3.UP*0.08

static func finish_elbow_pole(same_side: bool) -> Vector3:
	return Vector3(-0.85,-0.08,-0.09) if same_side else Vector3(-0.85,0.04,-0.33)

static func follow_through_target(pose: Array, author: RefCounted, shoulder: Vector3, contact: Vector3, hip: Vector3, progress: float, same_side: bool, compact_finish: float, shot_axis := Vector3.ZERO) -> Vector3:
	var start := contact-shoulder
	var end := hip-shoulder
	var sweep_direction := Vector3(-0.22,-0.32,0.87) if same_side else Vector3(-0.10,-0.12,1.0)
	if not shot_axis.is_zero_approx():
		var chest_side: Vector3=author.point(pose,"upperarm_l")-shoulder
		var chest_front := chest_side.cross(Vector3.UP).normalized()
		# Descend in front of the turning chest along one continuous arc to the hip.
		var guide := shoulder+chest_front*start.length()*.82
		return contact.lerp(guide,progress).lerp(guide.lerp(hip,progress),progress)
	var forward := sweep_direction.lerp(Vector3(-0.07,-0.60,0.79),compact_finish).normalized()
	# Carry the wrist around the shoulder instead of cutting across its reach.
	var from := start.normalized().slerp(forward,progress)
	var toward := forward.slerp(end.normalized(),progress)
	var direction := from.slerp(toward,progress)
	var radius := lerpf(start.length(),end.length(),progress)+lerpf(0.06,-0.09,compact_finish)*sin(PI*progress)
	var across: Vector3 = author.point(pose,"upperarm_l")-shoulder
	var up: Vector3 = author.point(pose,"neck_01")-author.point(pose,"spine_03")
	var chest_forward := across.cross(up).normalized()
	var clearance := lerpf(0.08 if same_side else 0.15,0.035,compact_finish)*smoothstep(0.08,0.58,progress)*(1.0-smoothstep(0.63,1.0,progress))
	# Carry the arm forward of the ribs while preserving reach and both endpoints.
	var offset := (direction*radius+chest_forward*clearance).normalized()*radius
	var target := shoulder+offset
	if same_side:
		# Keep the wrist outside the ribs as the chest turns and pitches forward.
		var outside := -across.normalized()
		var flank := shoulder.lerp(hip,progress)
		var side_gap := (target-flank).dot(outside)
		var guide := smoothstep(0.08,0.48,progress)*(1.0-smoothstep(0.78,1.0,progress))
		target += outside*maxf(0.0,0.055-side_gap)*guide
	return target

static func compact_finish_weight(target: Vector3, origin: Vector3, same_side: bool) -> float:
	var slope := absf(target.x-origin.x)/maxf(target.z-origin.z,0.1)
	return 1.0-smoothstep(0.30,0.55,slope) if same_side else 1.0-smoothstep(0.065,0.27,slope)

static func rotate_strike_shoulder_inward(pose: Array, author: RefCounted, angle: float) -> void:
	if is_zero_approx(angle):
		return
	var shoulder: Vector3 = author.point(pose,"upperarm_r")
	var elbow: Vector3 = author.point(pose,"lowerarm_r")
	var forearm_basis: Basis = author.world_pose(pose,author.rig.find_bone("lowerarm_r")).basis
	author.rotate_world(pose,"upperarm_r",(elbow-shoulder).normalized(),-angle)
	author.set_world_basis(pose,"lowerarm_r",forearm_basis)

static func roll_finish_palm(pose: Array, author: RefCounted, amount: float, follow: float, cross_body: bool, previous_roll := 0.0, roll_step := INF, shot_direction := Vector3.ZERO, face_weight := 0.0, ball := Vector3.ZERO, forearm_turn := 0.0) -> float:
	var weight := amount*smoothstep(0.05,0.84,follow)
	if weight <= 0.0 and face_weight <= 0.0: return 0.0
	var wrist: Vector3 = author.point(pose,"hand_r")
	var knuckle: Vector3 = author.point(pose,"middle_01_r")
	var axis := (knuckle-wrist).normalized()
	var pinky: Vector3 = author.point(pose,"pinky_01_r")
	var thumb: Vector3 = author.point(pose,"thumb_01_r")
	var edge := (pinky-thumb).slide(axis).normalized()
	var pinky_target := (Vector3.DOWN if cross_body else Vector3.UP).slide(axis)
	if not cross_body:
		# Carry the pinky out as the hand approaches vertical so the thumb does not flip.
		var outside: Vector3 = (author.point(pose,"upperarm_r")-author.point(pose,"upperarm_l")).normalized()
		pinky_target += outside.slide(axis)*lerpf(0.48,0.20,smoothstep(0.12,0.78,pinky_target.length()))
	var roll := edge.signed_angle_to(pinky_target.normalized(),axis)
	# The two edges have no meaningful height difference when the hand points straight down.
	var visibility := smoothstep(0.015,0.10,pinky_target.length()) if cross_body else smoothstep(0.10,0.34,pinky_target.length())
	var target_roll := roll*weight*visibility
	if face_weight > 0.0:
		var index: Vector3 = author.point(pose,"index_01_r")
		var palm_normal := axis.cross(pinky-index).normalized()
		var toward_ball := (ball-wrist.lerp(knuckle,0.75)).normalized().slide(axis)
		var shot_normal := shot_direction.slide(axis)
		var strike_normal := shot_normal.normalized().lerp(toward_ball.normalized(),smoothstep(0.06,0.24,toward_ball.length()))
		var face_roll := palm_normal.signed_angle_to(strike_normal.normalized(),axis)
		target_roll = lerp_angle(target_roll,face_roll,face_weight*smoothstep(0.04,0.25,strike_normal.length()))
	var applied := target_roll
	if is_finite(roll_step):
		if not cross_body:
			var limit := roll_step*lerpf(0.76,0.43,smoothstep(0.22,0.80,follow))
			var turn := angle_difference(previous_roll,target_roll)
			applied = previous_roll+clampf(turn*0.72,-limit,limit)
		else:
			applied = rotate_toward(previous_roll,target_roll,roll_step)
	if forearm_turn > 0.0:
		var elbow: Vector3 = author.point(pose,"lowerarm_r")
		var forearm_axis := (wrist-elbow).normalized()
		author.rotate_world(pose,"lowerarm_r",forearm_axis,applied*forearm_turn)
		# Correct the residual around the new hand axis while keeping the wrist on its swing path.
		var rolled_knuckle: Vector3 = author.point(pose,"middle_01_r")
		var rolled_axis := (rolled_knuckle-wrist).normalized()
		author.rotate_world(pose,"hand_r",rolled_axis,applied*(1.0-forearm_turn))
	else:
		author.rotate_world(pose,"hand_r",axis,applied)
	return applied

static func align_wrist_to_forearm(pose: Array, author: RefCounted, amount: float) -> void:
	if amount <= 0.0: return
	var wrist: Vector3 = author.point(pose,"hand_r")
	var fingers: Vector3 = author.point(pose,"middle_01_r")
	var elbow: Vector3 = author.point(pose,"lowerarm_r")
	var relaxed := (wrist-elbow).normalized()
	var direction := (fingers-wrist).normalized().slerp(relaxed,amount)
	author.aim_joint(pose,"hand_r","middle_01_r",wrist+direction)

static func drop_low_bow_elbow(pose: Array, author: RefCounted, weight: float, clearance: float) -> void:
	if weight <= 0.0: return
	var shoulder: Vector3 = author.point(pose,"upperarm_r")
	var opposite: Vector3 = author.point(pose,"upperarm_l")
	var outside := (shoulder-opposite).slide(Vector3.UP).normalized()
	var forward := Vector3.UP.cross(outside)
	var elbow: Vector3 = author.point(pose,"lowerarm_r")
	var upper := (elbow-shoulder).normalized()
	var lowered := (outside*(0.10+clearance)+forward*0.03+Vector3.DOWN*0.30).normalized()
	author.aim_joint(pose,"upperarm_r","lowerarm_r",shoulder+upper.slerp(lowered,weight))
	elbow = author.point(pose,"lowerarm_r")
	var wrist: Vector3 = author.point(pose,"hand_r")
	var chest: Vector3 = author.point(pose,"spine_03")
	var draw_target := chest+outside*(0.12+clearance*(0.19/DEFAULT_ELBOW_CLEARANCE))+forward*0.23+Vector3.UP*0.04
	var forearm := (wrist-elbow).normalized()
	var toward_chest := (draw_target-elbow).normalized()
	author.aim_joint(pose,"lowerarm_r","hand_r",elbow+forearm.slerp(toward_chest,weight))

static func mirror_serve_lift(rig: Skeleton3D, weight: float) -> void:
	var left := rig.get_bone_global_pose(rig.find_bone("upperarm_l")).origin
	var right := rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin
	var across := left.direction_to(right)
	for segment in [["upperarm","lowerarm"],["lowerarm","hand"],["hand","middle_01"]]:
		var guide := rig.find_bone(segment[0]+"_l")
		var guide_end := rig.find_bone(segment[1]+"_l")
		var joint := rig.find_bone(segment[0]+"_r")
		var end := rig.find_bone(segment[1]+"_r")
		var guide_axis := rig.get_bone_global_pose(guide).origin.direction_to(rig.get_bone_global_pose(guide_end).origin)
		var current := rig.get_bone_global_pose(joint).origin.direction_to(rig.get_bone_global_pose(end).origin)
		var parent := rig.get_bone_global_pose(rig.get_bone_parent(joint)).basis.orthonormalized().inverse()
		var align := Quaternion(parent*current,parent*guide_axis.bounce(across))
		rig.set_bone_pose_rotation(joint,(Quaternion.IDENTITY.slerp(align,weight)*rig.get_bone_pose_rotation(joint)).normalized())
