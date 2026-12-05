extends "res://scripts/spike_approach_serve.gd"

const FLOAT_TOSS := .62
const FLOAT_APPROACH := .67
const FLOAT_TAKEOFF := FLOAT_APPROACH+.50
const FLOAT_STRIKE := FLOAT_TAKEOFF+.31
const TOSS_CLEARANCE := 1.60
const CPU_TOSS_WAIT := .16

func _init() -> void:
	recover_jump_float_range = true
	serve_approach_steps = 2
	toss_stride = 0.

func toss_release_time() -> float:
	return FLOAT_TOSS

func approach_start_time() -> float:
	return schedule_approach(FLOAT_APPROACH+(CPU_TOSS_WAIT if cpu_match_serve else 0.)+toss_height_bonus*.16)

func takeoff_time() -> float:
	return approach_start_time()+(FLOAT_TAKEOFF-FLOAT_APPROACH)

func contact_time() -> float:
	if cpu_match_serve: return takeoff_time()+approach.flight_duration(active_jump_height,true)*.45
	return takeoff_time()+(FLOAT_STRIKE-FLOAT_TAKEOFF)

func front_start_limit() -> float:
	return -7.12

func strike_spin_mode() -> int:
	return 3

func position_toss_hands(pose: Array, rig: Skeleton3D, author: RefCounted, time: float, weight: float) -> void:
	var scale_: float = rig.global_basis.y.length()
	var left: Vector3 = author.point(pose,"upperarm_l")
	var right: Vector3 = author.point(pose,"upperarm_r")
	var lateral := (left-right).slide(Vector3.UP).normalized()
	var lift := smoothstep(toss_release_time()-.31,toss_release_time(),time)
	var cradle := (left+right)*.5+Vector3(0.,lerpf(-.40,.015,lift),lerpf(.27,.42,lift))/scale_
	for side in ["l","r"]:
		var outward := lateral if side=="l" else -lateral
		var wrist := cradle+outward*.072/scale_
		var fingers := (Vector3.BACK-outward*.25+Vector3.UP*.10).normalized()
		author.limb(pose,"upperarm_"+side,"lowerarm_"+side,"hand_"+side,wrist,outward+Vector3.DOWN*.65,weight)
		orient_palm(pose,rig,author,side,fingers,fingers.cross(Vector3.UP).normalized(),weight)

func toss_palm(pose: Array, _rig: Skeleton3D, author: RefCounted, _time: float) -> Vector3:
	var left: Vector3 = author.point(pose,"hand_l").lerp(author.point(pose,"middle_01_l"),.75)
	var right: Vector3 = author.point(pose,"hand_r").lerp(author.point(pose,"middle_01_r"),.75)
	return (left+right)*.5

func begin_serve_curve() -> void:
	super.begin_serve_curve()
	advance_serve_curve(planned_duration)

func toss_curve_height() -> float:
	var apex := maxf(toss_origin.y,preview_origin.y)+TOSS_CLEARANCE+toss_height_bonus
	return pow(sqrt(apex-toss_origin.y)+sqrt(apex-preview_origin.y),2.)*.25

func prepare_spike_driver() -> void:
	super.prepare_spike_driver()
	spike_pose_driver.approach_steps=serve_approach_steps
	spike_pose_driver.camp_swing.leg_tuck_scale=spike_pose_driver.camp_swing.JUMP_FLOAT_TUCK_SCALE
	spike_pose_driver.camp_swing.leg_extension_rate=.10

func shape_float_strike(pose: Array, rig: Skeleton3D, author: RefCounted, time: float) -> void:
	# Lead with the non-hitting shoulder, square at contact, then finish across.
	var strike:=contact_time()
	var takeoff:=takeoff_time()
	var drive:=smoothstep(strike-.17,strike,time)
	var coil:=smoothstep(0.,FLOAT_TOSS,time)*(1.-drive)
	var follow:=smoothstep(strike,strike+.11,time)*(1.-smoothstep(strike+.11,strike+.34,time))
	var turn:=deg_to_rad(-18.)*coil+deg_to_rad(12.)*follow
	author.rotate_world(pose,"spine_02",Vector3.UP,turn*.45)
	author.rotate_world(pose,"spine_03",Vector3.UP,turn*.55)
	# Anchor the strike to this athlete's overhead reach, including on cached approaches.
	var reach_weight:=drive*(1.-smoothstep(strike,strike+.095,time))
	if reach_weight>0.:
		var shoulder:Vector3=author.point(pose,"upperarm_r")
		var length:float=shoulder.distance_to(author.point(pose,"lowerarm_r"))+author.point(pose,"lowerarm_r").distance_to(author.point(pose,"hand_r"))
		var direction:=Vector3(-.12,.91,.40).normalized()
		author.limb(pose,"upperarm_r","lowerarm_r","hand_r",shoulder+direction*length*.97,Vector3(-.8,.1,-.35),reach_weight,176.)
	var weight:=smoothstep(FLOAT_TOSS,FLOAT_TOSS+.18,time)*(1.-smoothstep(takeoff,takeoff+.16,time))
	if weight<=0.: return
	var scale_:float=rig.global_basis.y.length()
	var lateral:Vector3=(author.point(pose,"upperarm_l")-author.point(pose,"upperarm_r")).slide(Vector3.UP).normalized()
	for side in ["l","r"]:
		var outward:=lateral if side=="l" else -lateral
		var shoulder:Vector3=author.point(pose,"upperarm_"+side)
		var wrist:=shoulder+(outward*.14+Vector3.UP*.33+Vector3.BACK*(.22 if side=="l" else .02))/scale_
		author.limb(pose,"upperarm_"+side,"lowerarm_"+side,"hand_"+side,wrist,outward+Vector3.UP*.22,weight)
