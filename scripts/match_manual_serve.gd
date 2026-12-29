extends Node3D

const CourtDimensions = preload("res://scripts/court_dimensions.gd")

const ServeRules=preload("res://scripts/serve_rules.gd")
const SpinServe=preload("res://scripts/spin_serve.gd")
const Contact=preload("res://scripts/gym_physics.gd")
const Net=preload("res://scripts/net_collision.gd")
const Ground=preload("res://scripts/player_ground_controls.gd")
const Xbox=preload("res://scripts/xbox_controls.gd")
var curves:Array=[]
var spin:=0
var toss_hands:=0
var pending:=-1
var hold_time:=0.
var spike_hold := preload("res://scripts/spike_hold.gd").new()
var preview_inputs:Array=[]
var release_at:=INF
var clock:=0.
var contact_time:=INF
var target:=Vector3(0,.065,10.)
var station:=Vector3.ZERO
var clearance:=.20
var arc:=0.
var grip:=0.
var toss_height:=0.
var previous_serve_hand:Dictionary={}
var served_kmh:=0.
var toss_guide:=preload("res://scripts/serve_toss_guide.gd").new()
var launched:=false
var toss_origin:=Vector3.ZERO
var endpoint:=Vector3.ZERO
var toss_time:=0.
var airborne:=false
var plant:=preload("res://scripts/setter_jump.gd").new()
var swing:=preload("res://scripts/camp_spike_pose.gd").new()
var plant_pose:=preload("res://scripts/match_attack.gd").new()
var swing_age:=-1.
var struck_phase:=0.
var struck_point:=Vector3.ZERO
var shoulder_offset:=Vector3.ZERO

func _ready() -> void:
	add_child(toss_guide)
	plant_pose.jump=plant
	for style in [0,1]:
		var driver=ServeRules.TECHNIQUES[style].new()
		add_child(driver)
		curves.append(driver)
	plant.attack_arm_lift=true
	plant.back_limit=-15.2
	plant.load_lead_arm_clip()
	var saved:Dictionary=StorySession.game_options.get_value("serving","match_setup",{})
	spin=clampi(saved.get("spin",0),0,3)
	toss_hands=clampi(saved.get("hands",0),0,2)
	toss_height=clampf(saved.get("height",0.),ServeRules.TOSS_HEIGHT_MIN,ServeRules.TOSS_HEIGHT_MAX)
	clearance=clampf(saved.get("clearance",.2),.03,2.2)
	arc=clampf(saved.get("arc",0.),-1.7,2.)
	target=saved.get("target",target)
	grip=StorySession.game_options.get_value("serving","grip_angle",0.)

func _exit_tree() -> void:
	plant_pose.free()

func reset(g) -> void:
	toss_guide.hide()
	preview_inputs.clear()
	spike_hold.clear()
	pending=-1
	release_at=INF
	previous_serve_hand.clear()
	clock=0.
	contact_time=INF
	launched=false
	served_kmh=0.
	airborne=false
	plant.active=false
	swing_age=-1.
	swing.last_shoulder_time=-1.
	swing.reach_assist=Vector3.ZERO
	station=g.human.position

var toss_arm_raised:=false

func curve():
	return curves[int(spin==3)]

func button(g,style:int,down:bool) -> void:
	if g.serve_pending:
		if g.serve_style==3 and style==3:
			if down:
				spike_hold.press(style,clock)
				release_at=INF
			else:
				spike_hold.release(style,clock)
				release_at=spike_hold.frozen_error
		elif not down and style==g.serve_style and not is_finite(release_at): release_at=clock
		return
	if down:
		if style!=g.serve_style:
			g.serve_style=style
			g.prepare_serve(style,station)
		pending=style
		hold_time=0.
	elif pending==style: pending=-1

func adjust_toss_height(direction:int) -> void:
	toss_height=ServeRules.toss_height_adjusted(toss_height,direction)

func error() -> float:
	if not spike_hold.buttons.is_empty() or is_finite(spike_hold.frozen_error): return spike_hold.meter_error(clock)-(contact_time-ServeRules.SERVE_LATE)
	return (release_at if is_finite(release_at) else clock)-(contact_time-ServeRules.SERVE_LATE)

func prepare_curve(g,origin:Vector3):
	var shot=curve()
	if spin!=3:
		shot.ball_spin_response=g.ball_spin_response
		shot.apply_spin_rating(g.human.effective_rating("Spin serve") if g.serve_style==3 else 0.)
	var maximum:=ServeRules.SwingSpeed.jump_spin_launch_kmh(g.human) if g.serve_style==3 and spin!=3 else ServeRules.SwingSpeed.serve_kmh(g.human,false)
	ServeRules.configure_serve_curve(shot,origin,maximum*g.poise_multiplier(0),3-g.serve_style,spin,clearance,arc,ServeRules.ServeProfile.Perks.active(g.human.attributes,"Spin serve"))
	shot.target=target
	return shot

func jump_toss_endpoint(g,from:Vector3,release:Vector3) -> Vector3:
	var height:float=g.human.stamina.jump_height(g.jump_inches(0,g.serve_vertical,"Serve jump")*.0254)
	return Vector3(from.x,.04+g.human.height_cm*.0118+height,release.z+ServeRules.CONTROLLER_TOSS_DISTANCE)

func adjusted_toss_apex(g,release:Vector3,contact:Vector3) -> float:
	var boost:=spin!=3 and ServeRules.ServeProfile.Perks.active(g.human.attributes,"Spin serve")
	var apex:=ServeRules.jump_toss_apex(3-g.serve_style,release,contact,boost)
	return maxf(maxf(release.y,contact.y)+.05,minf(ServeRules.MAX_TOSS_APEX,apex+toss_height))

func preview_toss_apex(g) -> float:
	if g.serve_style<2: return g.serve.apex
	var release:Vector3=toss_origin if airborne else g.serve.toss_origin+station-g.serve.serve_start
	var contact:=endpoint if airborne else jump_toss_endpoint(g,station,release)
	return adjusted_toss_apex(g,release,contact)

func aim(g,dt:float) -> void:
	var device:=StorySession.match_pads()
	if not device.is_empty():
		var id:=device[0]
		var stick:=Vector2(Input.get_joy_axis(id,JOY_AXIS_LEFT_X if g.serve_pending else JOY_AXIS_RIGHT_X),Input.get_joy_axis(id,JOY_AXIS_LEFT_Y if g.serve_pending else JOY_AXIS_RIGHT_Y))
		if Input.is_joy_button_pressed(id,Xbox.physical(JOY_BUTTON_LEFT_STICK if g.serve_pending else JOY_BUTTON_RIGHT_STICK)):
			if absf(stick.y)>.16:
				clearance=clampf(clearance-stick.y*dt*1.25,.03,2.2)
				arc=clampf(arc-stick.y*dt*1.25,-1.7,2.)
			stick.y=0.
		if stick.length()>.16:
			target.x=clampf(target.x-stick.x*5.*dt,-ServeRules.AIM_HALF_WIDTH,ServeRules.AIM_HALF_WIDTH)
			target.z=clampf(target.z-stick.y*5.*dt,Net.NET_Z+ServeRules.AIM_MIN_DEPTH,Net.NET_Z+ServeRules.AIM_MAX_DEPTH)
	var driver=g.serve
	var origin:Vector3=endpoint if airborne else driver.preview_origin
	if g.serve_style>=2 and not launched:
		var release:Vector3=toss_origin if airborne else driver.toss_origin+station-driver.serve_start
		origin=endpoint if airborne else jump_toss_endpoint(g,station,release)
		toss_guide.show_path(driver.to_global(release),driver.to_global(origin),adjusted_toss_apex(g,release,origin))
	else: toss_guide.hide()
	var shot=prepare_curve(g,origin)
	var inputs: Array=[driver.get_instance_id(),origin,target,spin,shot.test_speed_mps,shot.tape_clearance,shot.apex,g.serve_style]
	driver.aim_ring.position=Vector3(target.x,.062,target.z)
	if inputs==preview_inputs: return
	preview_inputs=inputs
	shot.target=ServeRules.serve_target_at_pace(shot.target,spin!=3,shot.test_speed_mps)
	if spin==3: shot.test_speed_mps*=ServeRules.float_depth_power(shot.target)
	shot.preview_origin=origin
	shot.path_preview=driver.path_preview
	shot.update_path_preview()

func ready_step(g,controls,dt:float,can_toss:=true) -> void:
	controls.read_pace_input()
	var stick:Vector2=controls.movement_input()
	var velocity:Vector3=controls.match_move_direction(stick)*Ground.speed(controls.focus_requested,controls.sprint_requested and g.human.stamina.can_sprint())
	var pos:=station+velocity*dt
	pos.x=clampf(pos.x,-ServeRules.MATCH_STATION_HALF_WIDTH,ServeRules.MATCH_STATION_HALF_WIDTH)
	pos.z=clampf(pos.z,g.back_wall,-5.1)
	velocity=(pos-station)/dt
	g.serve.preview_origin+=pos-station
	station=pos
	g.human.position=pos
	if velocity.length()>.01 or g.human.get_meta("walked_to_serve",false):
		Ground.face(g.human,Vector3.BACK if controls.focus_requested else velocity,dt)
		g.human.play_ground_gait(0. if controls.focus_requested else velocity.length())
		g.human.animator.advance(dt)
		Ground.shuffle(g.human,g.footwork[0],velocity,controls.focus_requested,dt)
		g.human.set_meta("walked_to_serve",true)
		if g.serve_style>=2: g.serve.hold_selected_toss_ball()
		else: g.serve.ball.global_position=Contact.palm(g.human,"l")+Vector3.UP*.10
	if controls.sprint_requested and velocity.length()>.1: g.human.stamina.spend(g.human.stamina.SPRINT_DRAIN*dt,"Sprint")
	g.serve.ball.basis=Basis(Vector3.UP,grip)
	aim(g,dt)
	if pending<0: return
	hold_time+=dt
	if not can_toss or hold_time<ServeRules.SERVE_HOLD_SECONDS: return
	pending=-1
	if g.exhibition and not g.external_point_reset and not g.warmup_control:
		var setup:={"spin":spin,"hands":toss_hands,"height":toss_height,"clearance":clearance,"arc":arc,"target":target}
		if setup!=StorySession.game_options.get_value("serving","match_setup",{}):
			StorySession.game_options.set_value("serving","match_setup",setup)
			StorySession.save_options()
	g.serve.serve_start=station
	if g.serve_style>=2:
		g.serve.set_toss_carry_hand(toss_hands)
	g.serve.reset()
	preview_inputs.clear()
	aim(g,0.)
	g.serve.ball.basis=Basis(Vector3.UP,grip)
	g.start_serve()
	g.serve.aim_ring.position=Vector3(target.x,.062,target.z)
	if g.serve_style==3: spike_hold.press(3,clock)
	contact_time=g.serve.contact_time()

func jump_pose(g,dt:float,after:bool) -> void:
	var human=g.human
	if plant.active: plant.step(human,dt,Vector2.ZERO)
	if swing_age>=0.: swing_age+=dt
	preload("res://scripts/studio_drill_adjustment.gd").select_swing(human,"serve",clock-contact_time)
	if not plant.active: return
	var height:float=plant.assisted_height*plant.takeoff_effectiveness
	swing.configure_serve_windup(g.serve_style==2)
	var predicted:float=ServeRules.SwingSpeed.jump_spin_launch_kmh(human)*g.poise_multiplier(0) if g.serve_style==3 else 0.
	if is_finite(release_at): predicted*=ServeRules.serve_timing_power(error())
	swing.serve_power_motion=swing.power_serve_motion(served_kmh if after else predicted) if g.serve_style==3 else 0.
	swing.serve_arm_motion=true
	swing.serve_frame_delta=dt
	swing.configure_serve_finish(swing.serve_power_motion)
	if plant.elapsed<=plant.load_duration():
		if plant_pose.setter!=human:
			plant_pose.setter=human
			plant_pose.bind_plant_tracks(human)
		plant_pose.pose_ground_phases(swing,dt,predicted/3.6)
		return
	g.track_jump_serve_ball(g.serve.ball if not launched else g.ball)
	swing.apply(human,plant,"spike" if after else "set",swing_age,struck_phase,g.serve.ball.global_position,toss_origin,endpoint,struck_point,target,shoulder_offset,height,lerpf(1.10,1.34,swing.serve_power_motion),20.,1.45,spin,-1.,false,false,0.)
	if not after: swing.finish_lift(human,plant,dt,swing_age>=0.,predicted/3.6)
	preload("res://scripts/practice_joint_limits.gd").finish_jump_swing(human.skeleton,plant.elapsed-plant.load_duration(),clock-contact_time,swing_age,after,preload("res://scripts/practice_joint_limits.gd").SERVE_GUIDE_DELAY)

func step(g,dt:float) -> void:
	g.check_service_foot_fault(not plant.active or plant.elapsed<=plant.load_duration())
	var driver=g.serve
	clock+=dt
	driver.swing_time=clock
	driver.elapsed=clock
	aim(g,dt)
	var old:Vector3=driver.ball.position
	if g.serve_style>=2:
		var toss:float=driver.toss_release_time()
		if clock<toss:
			driver.pose(clock)
			return
		if not airborne:
			driver.pose(toss)
			toss_origin=driver.ball.position
			endpoint=jump_toss_endpoint(g,g.human.position,toss_origin)
			var apex:=adjusted_toss_apex(g,toss_origin,endpoint)
			toss_time=sqrt(2.*(apex-toss_origin.y)/9.81)+sqrt(2.*(apex-endpoint.y)/9.81)
			contact_time=toss+toss_time
			airborne=true
			var rig:Skeleton3D=g.human.skeleton
			toss_arm_raised=rig.get_bone_global_pose(rig.find_bone("hand_l")).origin.y>rig.get_bone_global_pose(rig.find_bone("upperarm_l")).origin.y-.12
		var t:=clock-toss
		driver.ball.position=toss_origin.lerp(endpoint,t/toss_time)+Vector3.UP*4.905*t*(toss_time-t)
		if g.serve_style==3: SpinServe.rotate_toss(driver.ball,endpoint-toss_origin,minf(dt,t))
		var remaining:=contact_time-clock
		var height:float=g.jump_inches(0,g.serve_vertical,"Serve jump")*.0254
		if not plant.active and swing_age<0. and remaining<=plant.flight_duration(g.human.stamina.jump_height(height),true)*.48+.94*(plant.LEAD_STEP_TIME+.30)+.025:
			var stance:=Vector3(endpoint.x+.09,.04,endpoint.z-.09)
			var heading:Vector3=(stance-g.human.position).slide(Vector3.UP).normalized()
			g.human.rotation.y=atan2(heading.x,heading.z)
			plant_pose.plant_arm_lift_started=false
			plant.back_limit=g.back_wall
			plant.begin(g.human,Vector2(-heading.x,heading.z),stance,.30*.94,height,3,false,.94,false,.38)
			plant.release()
		if not plant.active and swing_age<0.:
			# Bring the toss arm down while waiting to start the approach.
			if toss_arm_raised: preload("res://scripts/practice_joint_limits.gd").pose_guide_pull(g.human.skeleton,clampf((t-.06)/.42,0.,1.),0.)
		if remaining<=.20 and swing_age<0.: swing_age=0.
		jump_pose(g,dt,false)
		g.check_service_foot_fault(plant.active and plant.elapsed<=plant.load_duration())
		const Hand=preload("res://scripts/spike_palm_contact.gd")
		var current:=Hand.serve_sample(g.human.skeleton,driver)
		var impact:Dictionary={}
		if swing_age>=.055 and is_finite(release_at) and not previous_serve_hand.is_empty():
			impact=Hand.sweep(previous_serve_hand,current,old,driver.ball.position,dt)
		previous_serve_hand=current
		if impact.is_empty():
			if remaining<-.10:fault(g)
			return
		driver.ball.position=impact.point
	else:
		driver.pose(minf(clock,contact_time))
		g.check_service_foot_fault(true)
		if clock<contact_time: return
	var grade:=error()
	if not is_finite(grade) or not is_finite(release_at): grade=ServeRules.SERVE_LATE+.04
	var hit:Vector3=driver.ball.position
	var shot=prepare_curve(g,hit)
	ServeRules.strike_serve(shot,hit,target,grade,g.serve_style==3,true,g.human.effective_rating(ServeRules.serve_skill(3-g.serve_style,spin,arc)),true)
	driver.contact_clock=clock
	driver.external_rally=true
	driver.hide()
	struck_phase=swing_age
	struck_point=hit
	shoulder_offset=g.human.skeleton.to_local(hit)-g.human.skeleton.get_bone_global_pose(g.human.skeleton.find_bone("upperarm_r")).origin
	launched=true
	served_kmh=shot.velocity.length()*3.6
	toss_guide.hide()
	g.phase=g.Phase.LIVE
	g.stroke="Serve"
	g.play_touch(g.serve_style>=2)
	var angular:Vector3=shot.reception_spin_vector() if shot.has_method("reception_spin_vector") else Vector3.ZERO
	g.launch(hit,shot.velocity,"serve",0,shot.reception_spin_rps(),-1,Vector3.ZERO,Vector3.INF,angular,true)
	g.finish_foot_fault()

func follow(g,dt:float) -> void:
	clock+=dt
	g.serve.swing_time=clock
	if airborne and plant.active: jump_pose(g,dt,true)
	elif not airborne and clock<g.serve.recovery_end() and not g.serve.moved_after_contact: g.serve.pose(clock)

func fault(g) -> void:
	g.service_fault("Service fault","free")
