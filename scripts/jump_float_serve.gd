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

func spin_toss_ball(previous: float, time: float, rate: float) -> void:
	if spin_toss_override==1:
		preload("res://scripts/spin_serve.gd").rotate_toss(ball,forward,(time-maxf(previous,toss_release_time()))/rate)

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
		orient_palm(pose,rig,author,side,fingers,fingers.cross(Vector3.UP).normalized()*(1. if side=="r" else -1.),weight)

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
	var swing=spike_pose_driver.camp_swing
	swing.leg_tuck_scale=swing.JUMP_FLOAT_TUCK_SCALE
	swing.body_finish_scale=swing.JUMP_FLOAT_TUCK_SCALE
	swing.float_windup_bend=swing.JUMP_FLOAT_WINDUP_BEND

func spike_contact_forward_reach() -> float:
	return super.spike_contact_forward_reach()*spike_pose_driver.camp_swing.JUMP_FLOAT_TOSS_SCALE
