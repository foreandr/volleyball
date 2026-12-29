extends RefCounted

const BallNet = preload("res://scripts/net_collision.gd")
const TECHNIQUES := preload("res://scripts/serve_techniques.gd").CAMP_ORDER
const SwingSpeed = preload("res://scripts/swing_speed.gd")
const ServeProfile = preload("res://scripts/player_profile.gd")
const TOSS_POWER_STEP := 0.75
const LABELS := ["Spin toss","Jump float toss","Standing toss","Underhand toss"]
const SPIN_LABELS := ["Topspin","Left spin","Right spin","Float"]
const SPIN_TOSS_APEX := 5.85
const MAX_TOSS_APEX := TECHNIQUES[0].MAX_TOSS_APEX
const SERVE_EARLY := -.26
const SERVE_LATE := .075
const SERVE_PERFECT := .055
const SERVE_HOLD_SECONDS := .25
const AIM_HALF_WIDTH := 6.0
const SERVE_STATION_HALF_WIDTH := 7.0
# Matches let the server start anywhere on the floor behind the end line.
const MATCH_STATION_HALF_WIDTH := 10.9
const CONTROLLER_TOSS_DISTANCE := 1.25
const AIM_MIN_DEPTH := .2
const AIM_MAX_DEPTH := 10.5
const TOSS_HEIGHT_MIN := -2.0
const TOSS_HEIGHT_MAX := 1.8
const TOSS_HEIGHT_STEP := .15

static func toss_height_adjusted(height:float,direction:int) -> float:
	return clampf(height+direction*TOSS_HEIGHT_STEP,TOSS_HEIGHT_MIN,TOSS_HEIGHT_MAX)

static func configure_serve_curve(shot,origin:Vector3,maximum:float,toss:int,spin_mode:int,clearance:float,arc_offset:float,boosted := false) -> void:
	shot.test_speed_mps=maximum*pow(TOSS_POWER_STEP,toss)/3.6
	shot.tape_clearance=clearance
	if spin_mode==3: shot.recover_jump_float_range=toss==1
	if spin_mode!=3:
		shot.boosted_spin=boosted and toss==0
		shot.sidespin=[0.,.30,-.30][spin_mode]
	shot.apex=maxf(origin.y+.03,(4.9 if spin_mode==3 else 4.3)+arc_offset)

static func serve_skill(toss: int, spin: int, arc := 0.) -> String:
	if toss==3 and spin==3 and arc>=.75: return "Sky ball"
	var skill:String=["Spin serve","Jump float","Standing float","Underhand serve"][toss]
	if toss==0 and spin==3: skill="Hybrid spin to float"
	elif toss==1 and spin!=3: skill="Hybrid float to spin"
	return skill

static func serve_speed_line(actor:Node3D,toss:int,spin:int,shot,test_kmh:=0.,arc:=0.) -> String:
	var skill := serve_skill(toss,spin,arc)
	var rating: int=actor.effective_rating(skill)
	var base: String="Test %.1f"%test_kmh if test_kmh>0. else SwingSpeed.rating_terms(actor)
	if test_kmh<=0. and toss==0 and spin!=3: base="Jump spin × 60% + physical ratings × 40%, plus base pace, adjusted for stamina"
	var result:float=shot.velocity.length()*3.6
	var toss_factor := pow(TOSS_POWER_STEP,toss)
	var power: float=shot.test_speed_mps*3.6/maxf(.001,(test_kmh if test_kmh>0. else SwingSpeed.serve_kmh(actor,toss==0 and spin!=3))*toss_factor)
	var path_factor:float=shot.velocity.length()/maxf(.001,shot.test_speed_mps)
	return "%s %d  ·  Off-timing aim drift ×%.2f\n(%s) × %.3f toss × %.3f poise × %.3f timing/flight = %.1f km/h"%[
		ServeProfile.rating_label(skill),rating,ServeProfile.serve_drift(rating),base,toss_factor,power,path_factor,result]

static func flight_button(button: int) -> int:
	return [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_DOWN].find(button)

static func toss_button(button: int) -> int:
	return [JOY_BUTTON_B,JOY_BUTTON_Y,JOY_BUTTON_X].find(button)

static func serve_timing_power(error: float) -> float:
	var edge:=absf(SERVE_EARLY) if error<0.0 else SERVE_LATE
	return lerpf(1.0,.67,smoothstep(SERVE_PERFECT,edge,absf(error)))

static func serve_target_at_pace(target:Vector3,spinning:bool,speed_mps:float) -> Vector3:
	if spinning:
		var minimum_depth:=lerpf(2.5,5.5,smoothstep(65.,120.,speed_mps*3.6))+2.75*smoothstep(100.,130.,speed_mps*3.6)
		target.z=maxf(target.z,BallNet.NET_Z+minimum_depth)
	return target

# Pick a depth once before looking for an open lateral lane.
static func cpu_float_target_z(short:bool) -> float:
	if short: return BallNet.NET_Z+randf_range(2.25,3.15)
	return BallNet.NET_Z+(randf_range(5.1,6.5) if randf()<.28 else randf_range(6.5,8.45))

static func float_depth_power(target:Vector3) -> float:
	return lerpf(.70,1.,smoothstep(.75,5.,target.z-BallNet.NET_Z))

static func strike_serve(shot,origin:Vector3,destination:Vector3,error:float,spin_toss:bool,resolve_full_curve:=false,control:=65.,timed_power:=false) -> void:
	shot.origin=origin
	var drift := ServeProfile.serve_drift(control)
	shot.target=destination+Vector3(0,0,-error*8.*drift)
	var quality:=1.-clampf(absf(error)/(absf(SERVE_EARLY) if error<0. else SERVE_LATE),0.,1.)
	if spin_toss:
		var scatter:=Vector2.from_angle(randf()*TAU)*sqrt(randf())*lerpf(.12,.38,1.-quality)*drift
		shot.target+=Vector3(scatter.x,0.,scatter.y)
	var power:=serve_timing_power(error) if timed_power else (lerpf(.84,1.,quality) if spin_toss else 1.)
	if timed_power:
		var spinning:bool=shot.get_script()==TECHNIQUES[0]
		shot.target=serve_target_at_pace(shot.target,spinning,shot.test_speed_mps*power)
		if not spinning: power*=float_depth_power(shot.target)
	shot.velocity=shot.aimed_velocity(origin,power)
	if preload("res://scripts/pass_flight.gd").black_timing(error,SERVE_EARLY,SERVE_LATE):
		shot.velocity=preload("res://scripts/pass_flight.gd").mistimed_velocity(destination-origin,shot.velocity,shot.aimed_velocity(origin,power if timed_power else 1.).length(),error<0.)
	shot.planned_duration=preload("res://scripts/pass_flight.gd").landing_time(origin,shot.velocity)
	shot.begin_serve_curve()
	if resolve_full_curve: shot.advance_serve_curve(shot.planned_duration)
	shot.net_hit=BallNet.first_hit(shot.flight_point,0.,shot.planned_duration)

static func jump_toss_apex(style:int,source:Vector3,endpoint:Vector3,boosted := false) -> float:
	var highest := maxf(source.y,endpoint.y)
	if style!=0: return highest+TECHNIQUES[1].TOSS_CLEARANCE
	return maxf(SPIN_TOSS_APEX+(.25 if boosted else 0.),highest+.40)
