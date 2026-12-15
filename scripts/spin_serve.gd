extends "res://scripts/spike_approach_serve.gd"

func prepare_spike_driver() -> void:
	super.prepare_spike_driver()
	var swing=spike_pose_driver.camp_swing
	var kmh:=preload("res://scripts/swing_speed.gd").jump_spin_launch_kmh(player)
	swing.serve_power_motion=swing.power_serve_motion(kmh)
	swing.configure_serve_finish(swing.serve_power_motion)

const MAX_TOSS_APEX := 6.5
const MAX_SERVE_SPEED := 1.55
const MAX_SPIN_ARC := .16
const TOSS_TOPSPIN_RPS := 6.0
const PERK_SIDE_SCALE := 1.20
const PERK_TOP_SCALE := 1.08
var boosted_spin := false
var released_spin_scale := 1.0
var topspin_rise := 0.0
var ball_spin_response := 1.0
var spin_enabled:=true

func apply_spin_rating(rating:float) -> void:
	topspin_rise=.78*smoothstep(45.,100.,rating)

# Fast serves have less time to bend. Fit clearance with the same curve
# that the preview and the live ball add to the ballistic flight.
func pace_weight(speed:float) -> float:
	return smoothstep(70.,140.,speed*3.6)

func spin_lift(duration:float,weight:float,scale_factor:float) -> float:
	return (minf(MAX_SPIN_ARC,.15*duration*duration)+topspin_rise*lerpf(1.,.78,weight))*scale_factor*ball_spin_response

func minimum_aim_duration(start:Vector3) -> float:
	var duration:=super.minimum_aim_duration(start)
	if not spin_enabled: return duration
	# The topspin arc already lifts the path by 4*h*f*(1-f) at the tape.
	var weight:=pace_weight(test_speed_mps) if test_speed_mps>0. else 1.
	var lift:=spin_lift(0.,weight,PERK_TOP_SCALE if boosted_spin else 1.)
	# Drive hard serves closer to the tape without overriding a high aim.
	lift+=weight*minf(.12,maxf(0.,tape_clearance-.08))
	return sqrt(maxf(0.,duration*duration-8.*lift/Flight.GRAVITY))

var toss_wait := 0.0
var serve_speed := MAX_SERVE_SPEED
var sidespin := 0.0
var released_sidespin := 0.0

func configure(actor: Node3D, start := START, yaw := 0.0) -> void:
	super.configure(actor,start,yaw)
	apex = 3.70
	update_path_preview()

func reset() -> void:
	toss_wait=0.
	boosted_spin=preload("res://scripts/career_perks.gd").active(player.attributes,"Spin serve")
	super.reset()
	if cpu_match_serve:
		# Fit the flight to the contact point by retiming the approach before takeoff.
		var peak:=maxf(maxf(toss_origin.y,preview_origin.y)+.05,minf(MAX_TOSS_APEX,5.85+(.25 if boosted_spin else 0.)+toss_height_bonus))
		var duration:=sqrt(2.*(peak-toss_origin.y)/Flight.GRAVITY)+sqrt(2.*(peak-preview_origin.y)/Flight.GRAVITY)
		toss_wait=maxf(duration-(contact_time()-toss_release_time()),toss_release_time()-approach_start_time())
		super.reset()

func toss_curve_height() -> float:
	if cpu_match_serve:
		var duration:=contact_time()-toss_release_time()
		return Flight.GRAVITY*duration*duration/8.
	return super.toss_curve_height()

func contact_time() -> float:
	if cpu_match_serve: return takeoff_time()+approach.flight_duration(active_jump_height,true)*.48
	return takeoff_time()+(SPIN_CONTACT-SPIN_TAKEOFF)

func takeoff_time() -> float:
	return approach_start_time()+(SPIN_TAKEOFF-APPROACH_START)

func approach_start_time() -> float:
	return schedule_approach(APPROACH_START+toss_wait+(.33 if cpu_match_serve else 0.)+toss_height_bonus*.16)

func set_serve_speed(value: float) -> void:
	serve_speed = value
	update_path_preview()

func set_sidespin(value: float) -> void:
	sidespin = value
	update_path_preview()

static func rotate_toss(ball_: Node3D, direction: Vector3, air_time: float) -> void:
	if air_time <= 0.0: return
	var axis := Flight.spin_axis(direction,"Topspin")
	if not axis.is_zero_approx(): ball_.rotate(axis,TAU*TOSS_TOPSPIN_RPS*air_time)

func spin_toss_ball(previous: float, time: float, rate: float) -> void:
	if spin_toss_override==1 or (spin_toss_override<0 and spin_enabled): rotate_toss(ball,forward,(time-maxf(previous,toss_release_time()))/rate)

func spike_contact_forward_reach() -> float:
	return .26

func preview_lane_count() -> int:
	return 1

func flight_duration(start: Vector3) -> float:
	return super.flight_duration(start)*0.65/serve_speed

func clear_net_launch(start: Vector3,launch: Vector3) -> Vector3:
	if absf(launch.z)<.01: return launch
	var crossing := (Net.NET_Z-start.z)/launch.z
	if crossing<=0.: return launch
	var clearance := Net.NET_TOP+BallPreview.RADIUS+.12
	launch.y=maxf(launch.y,(clearance-start.y)/crossing+.5*Flight.GRAVITY*crossing)
	return launch

func aimed_velocity(start: Vector3,pace := 1.) -> Vector3:
	var launch := super.aimed_velocity(start,pace)
	return launch if test_speed_mps>0. else clear_net_launch(start,launch)

func launch_velocity(start: Vector3, duration: float) -> Vector3:
	return clear_net_launch(start,(target-start)/duration+Vector3.UP*(0.5*Flight.GRAVITY*duration))

func preview_lane_offset(_lane: int, progress: float, launch: Vector3) -> Vector3:
	var duration := Flight.landing_time(preview_origin,launch)
	return spin_offset(progress,launch,selected_curve(),duration,PERK_TOP_SCALE if boosted_spin else 1.)

func selected_curve() -> float:
	return sidespin*(PERK_SIDE_SCALE if boosted_spin else 1.)

func begin_serve_curve() -> void:
	released_sidespin = selected_curve()
	released_spin_scale = PERK_TOP_SCALE if boosted_spin else 1.

func advance_serve_curve(_time: float) -> void:
	pass

func serve_curve_offset(time: float, duration: float) -> Vector3:
	return spin_offset(clampf(time/maxf(duration,0.001),0.0,1.0),velocity,released_sidespin,duration,released_spin_scale)

func spin_offset(progress: float, launch: Vector3, curve: float, duration: float, spin_scale: float) -> Vector3:
	if not spin_enabled: return Vector3.ZERO
	var side := Vector3.UP.cross(launch.slide(Vector3.UP).normalized())
	var envelope := 4.0*progress*(1.0-progress)
	var weight:=pace_weight(launch.length())
	var lateral:=curve*lerpf(.55,.12,weight)*ball_spin_response
	return (-side*lateral+Vector3.UP*spin_lift(duration,weight,spin_scale))*envelope


func reception_spin_rps() -> float:
	return 8.0*released_spin_scale*Vector2(1.0,released_sidespin).length() if spin_enabled else 0.

func reception_spin_vector() -> Vector3:
	if not spin_enabled: return Vector3.ZERO
	return (Vector3.UP.cross(velocity.slide(Vector3.UP).normalized())+Vector3.UP*released_sidespin)*8.0*released_spin_scale

func spin_serve_ball(delta: float) -> void:
	var rotation_rate := reception_spin_vector()
	if not rotation_rate.is_zero_approx(): ball.rotate(rotation_rate.normalized(),TAU*rotation_rate.length()*delta)
