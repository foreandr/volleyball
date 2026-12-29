extends "res://scripts/attack_drill.gd"

signal struck(actor: Node3D, point: Vector3, velocity: Vector3, spin: float)

var timed_human := false
var setter_attack := false
var timing_at_player := false

func show_contact_timing() -> bool:
	return not timing_at_player and not personalized_contact and not timed_human
var manual_release_valid := false
var enabled := false
var front_lift_from_plant := true
# Rotation tracks sampled from Attack Camp's original right-handed approach.
const GroundMovement = preload("res://scripts/player_ground_controls.gd")
const SPIKE_CLIP: Animation = preload("res://assets/animations/attack_camp_approach.res")
var spike_pose_bones := PackedInt32Array()
var camp_swing := preload("res://scripts/camp_spike_pose.gd").new()
var feed_origin := Vector3.ZERO
var contact_offset := Vector3.ZERO
var contact_phase := 0.
var live_swing_phase := 0.
var first_air_pose := -INF
var air_pose_rate := 1.
const FIRST_AIR_PHASE := -.07
const ATTACK_PLANT_DEPTH := .095
var quick_entry_arm := {}
const CPU_PIN_PLANT_EXTENSION := .40
var contact_arm := {}
var contact_body := {}
var finish_speed := 0.
var release_transfer := 0.
var intended_release_speed := 0.
var fast_pin_set := false
var cpu_pin_attack := false
var cpu_pipe_attack := false
var human_pipe_attack := false
var cpu_c_attack := false
var inherited_quick_jump := false
var attack_contact_lean := Vector2.ZERO
var cpu_middle_attack := false
var human_middle_attack := false
var middle_zero := false
var set_pace: RefCounted
var off_net_shovel := false
var chase_late_sets := false
var decoy_swing := false
var rally_shot := "spike"
var controlled_outlet := false
var shot_plan := "Drive"
var drill_speed_mps := 0.
var practice_drive := false
var spike_strength := 1.0
# Jog_Fwd is a loop. The leading ankle reaches support at 0.023 s and half a cycle later.
const JOG_LEFT_PLANT_PHASE := 0.025
var run_into_plant := false
var run_entry_velocity := Vector3.ZERO
var planned_attack_plant := Vector3.INF

func run_left_plant_distance() -> float:
	var animator: AnimationPlayer = setter.animator
	var length := animator.current_animation_length
	return fposmod(JOG_LEFT_PLANT_PHASE*length-animator.current_animation_position,length)

func record_run_footfalls(before: float, after: float, length: float) -> bool:
	var advance := fposmod(after-before,length)
	var left_landed := false
	for foot in ["left","right"]:
		var phase := JOG_LEFT_PLANT_PHASE+(0.5 if foot == "right" else 0.0)
		var distance := fposmod(length*phase-before,length)
		if distance <= 0.00001 or distance > advance+0.00001: continue
		var actual: String = foot
		if setter.mirror_animation: actual = "right" if foot == "left" else "left"
		trace.write("approach_run_footfall",clock,{"foot":actual,"position":setter.position})
		left_landed = left_landed or foot == "left"
	return left_landed

func queue_run_plant(velocity: Vector3) -> void:
	var intercept := find_approach_intercept(true,0)
	if not intercept.is_finite(): return
	approach_steps = 2
	approach_pressed_at = clock
	approach_space_held = true
	approach_jump_queued = true
	run_into_plant = true
	run_entry_velocity = velocity
	trace.write("approach_run_plant",clock,{"foot":setter.animation_side("l"),"remaining_steps":2,"position":setter.position,"velocity":velocity},true)

func begin_attack_jump(direction: Vector2, plant_time := 0.36, jump_height := 0.0, tempo := 1.0, contact_air_time := -1.) -> void:
	if jump_height<=0.: jump_height=approach_jump_height()
	if chase_late_sets and setter.has_meta("approach_velocity"):
		capture_ground_stride()
	if personalized_contact and not timed_human and approach_intercept.is_finite() and (setter_attack or cpu_middle_attack or cpu_pin_attack or cpu_pipe_attack or absf(approach_intercept.x)>2.5):
		planned_attack_plant = spike_body_target(approach_intercept)
	if planned_attack_plant.is_finite() and not timed_human and jump_height>0. and contact_air_time>0.:
		var usable_reach := maxf(.25,approach_intercept.y-approach_hand_height()+(.10 if cpu_pipe_attack else .24))
		var demand := usable_reach/maxf(.01,jump.COURT_VERTICAL_SCALE*approach_jump_effectiveness())
		var selected := clampf(demand,jump_height*.82,jump_height)
		contact_air_time*=sqrt(selected/jump_height)
		plant_time+=maxf(0.,jump.flight_duration(jump_height,true)-jump.flight_duration(selected,true))*.46
		jump_height=selected
	# A four-step entry can consume the time reserved for ascent on a fast set.
	# Keep the plant and accelerate the lead steps to meet the scheduled contact.
	if fast_pin_set and cpu_pin_attack and not cpu_c_attack and approach_steps>2 and contact_air_time>0.:
		var lead_budget:=approach_expected_hit_at-clock-contact_air_time-plant_time
		var cadence:=lead_budget/(jump.LEAD_STEP_TIME*(approach_steps-2))
		tempo=clampf(cadence,.42,tempo)
	super.begin_attack_jump(direction,plant_time,jump_height,tempo,contact_air_time)
	jump.attack_plant_depth=ATTACK_PLANT_DEPTH
	if run_into_plant and jump.active:
		setter.animator.speed_scale = 1.0
		jump.carry_run_into_plant(run_entry_velocity,planned_attack_plant)
	if planned_attack_plant.is_finite() and jump.active and contact_air_time>0.:
		if cpu_c_attack or cpu_pipe_attack:
			jump.fit_back_row_contact(planned_attack_plant,contact_air_time)
		else:
			jump.fit_spike_carry(planned_attack_plant,contact_air_time,true)

func configure_for_match(actor: Node3D, readout: Label) -> void:
	swing_practice = false
	var saved := actor.transform
	configure(actor,readout,true)
	actor.transform = saved
	receiver.hide()
	ball.hide()
	bump.hide()
	ready_range.hide()
	approach_rings.hide()
	region.hide()
	set_ball_audio_muted(true)
	bind_plant_tracks(actor)

func bind_plant_tracks(actor:Node3D) -> void:
	spike_pose_bones.resize(SPIKE_CLIP.get_track_count())
	for track in SPIKE_CLIP.get_track_count():
		var joint := SPIKE_CLIP.track_get_path(track).get_concatenated_subnames()
		spike_pose_bones[track] = actor.skeleton.find_bone(joint)

var entry_velocity := Vector3.ZERO
var stride_pose := {}
var stride_age := 0.
const STRIDE_BLEND := .14

func capture_ground_stride() -> void:
	stride_pose.clear()
	stride_age=0.
	var rig: Skeleton3D=setter.skeleton
	for joint in ["pelvis","spine_01","spine_02","thigh_l","thigh_r","calf_l","calf_r","foot_l","foot_r"]:
		var index := rig.find_bone(joint)
		if index>=0: stride_pose[index]=rig.get_bone_pose(index)

func blend_ground_stride(delta: float) -> void:
	if stride_pose.is_empty(): return
	stride_age+=delta
	if stride_age>=STRIDE_BLEND:
		stride_pose.clear()
		return
	var rig: Skeleton3D=setter.skeleton
	var weight := smoothstep(0.,STRIDE_BLEND,stride_age)
	for index in stride_pose:
		var previous: Transform3D=stride_pose[index]
		rig.set_bone_pose(index,previous.interpolate_with(rig.get_bone_pose(index),weight))

func start_set(actor: Node3D, origin: Vector3, velocity: Vector3, target: Vector3, shot: Vector3, age: float, held: bool, on_two := false) -> void:
	setter_attack=on_two
	set_pace=null
	inherited_quick_jump=false
	attack_contact_lean=Vector2.ZERO
	quick_entry_arm.clear()
	contact_arm.clear()
	contact_body.clear()
	finish_speed=0.
	live_swing_phase=-INF
	first_air_pose=-INF
	air_pose_rate=1.
	camp_swing.begin_plant_frame(false)
	camp_swing.last_shoulder_time = -1.
	camp_swing.previous_drive_wrist_height = -INF
	camp_swing.previous_drive_ball_height = -INF
	camp_swing.finish_hip = -1.
	camp_swing.reach_assist = Vector3.ZERO
	release_transfer = 0.
	intended_release_speed = 0.
	ball_contact_offset = INF
	setter = actor
	planned_jump_effectiveness = actor.stamina.jump_effectiveness(jump.max_height-.2032)
	c_rig_reach = c_ball_rig_reach(actor) if cpu_c_attack and personalized_contact else INF
	stride_pose.clear()
	if chase_late_sets and actor.has_meta("approach_velocity"): capture_ground_stride()
	entry_velocity=actor.get_parent_node_3d().global_basis.inverse()*Vector3(actor.get_meta("approach_velocity",Vector3.ZERO))
	rally_shot="spike"
	shot_plan="Drive"
	feed_origin=origin
	jump.attack_arm_lift=chase_late_sets or timed_human or front_lift_from_plant
	jump.reserve_two_step_runway=chase_late_sets
	bump.setter = actor
	run_into_plant = false
	run_entry_velocity = Vector3.ZERO
	planned_attack_plant = Vector3.INF
	var saved := actor.transform
	super.reset_feed()
	actor.transform = saved
	stage = Stage.SET
	stage_start = clock-age
	pass_origin = origin
	pass_motion = velocity
	var apex := origin.y+maxf(0.0,velocity.y)**2/(2.0*Flight.GRAVITY)
	# On two, the pass already exists. Use the same reachable crossing for
	# the plant, swing and timing meter, including when the pass drifts sideways.
	pin_arrival = descending_time(origin,velocity,target.y if setter_attack else set_contact_height(apex))
	flight_end = Flight.landing_time(origin,velocity)
	rally_set_target = target
	swing_aim = shot
	approach_set_touched_at = stage_start
	approach_space_held = held
	approach_rings.hide()
	bump.hide()
	region.hide()
	swing_target.hide()
	enabled = true

func use_set_strike_pace(pace: RefCounted) -> void:
	set_pace=pace
	pin_arrival=pace.clock_time(pin_arrival)
	flight_end=pace.clock_time(flight_end)

func flight_point(from: Vector3, motion: Vector3, time: float) -> Vector3:
	if set_pace and stage==Stage.SET and from==pass_origin and motion==pass_motion:
		time=set_pace.arc_time(time)
	return super.flight_point(from,motion,time)

func descending_time(from: Vector3, motion: Vector3, height: float) -> float:
	var time := super.descending_time(from,motion,height)
	if set_pace and stage==Stage.SET and from==pass_origin and motion==pass_motion:
		return set_pace.clock_time(time)
	return time

var standing_contact := 2.22
var personalized_contact := false
var diagonal_entry := false
var deferred_shot_read := false
var c_rig_reach := INF
var planned_jump_effectiveness := 1.

static func c_ball_rig_reach(actor: Node3D) -> float:
	var rig: Skeleton3D=actor.skeleton
	var shoulder := rig.find_bone("upperarm_r")
	var joints := [shoulder,rig.find_bone("lowerarm_r"),rig.find_bone("hand_r"),rig.find_bone("middle_01_r")]
	var length := 0.
	for i in range(1,joints.size()):
		var a := rig.to_global(rig.get_bone_global_pose(joints[i-1]).origin)
		var b := rig.to_global(rig.get_bone_global_pose(joints[i]).origin)
		length+=a.distance_to(b)
	var shoulder_height := rig.to_global(rig.get_bone_global_rest(shoulder).origin).y-actor.global_position.y
	return shoulder_height+length-.055

func approach_hand_height() -> float:
	return minf(standing_contact,c_rig_reach)

func extra_spike_reach() -> float:
	if not personalized_contact: return 0.
	var jump_rise:float=(jump.max_height-.2032)*planned_jump_effectiveness*jump.COURT_VERTICAL_SCALE
	return maxf(0.,standing_contact+jump_rise-3.78)

func approach_reach_height() -> float:
	if cpu_c_attack and is_finite(c_rig_reach):
		var jump_rise:float=approach_jump_height()*planned_jump_effectiveness*jump.COURT_VERTICAL_SCALE
		return approach_hand_height()+jump_rise*.98-.06
	return approach_hand_height()+(jump.max_height-0.2032)*planned_jump_effectiveness*0.91+.40*extra_spike_reach()

func set_contact_height(apex := INF) -> float:
	return set_contact_band(approach_reach_height(),extra_spike_reach(),apex)

static func set_contact_band(reach:float,extra:float,apex:=INF) -> float:
	return minf(clampf(reach,2.70,3.38+.82*extra),maxf(2.62,apex-.22))

func approach_band_shift() -> float:
	return maxf(0.,set_contact_height()-3.38)

func apex_for_set_time(origin_height: float, apex: float, minimum_time: float) -> float:
	return apex_for_contact_time(origin_height,apex,set_contact_height(),minimum_time)

static func apex_for_contact_time(origin_height:float,apex:float,reach:float,minimum_time:float) -> float:
	if set_flight_time(origin_height,apex,reach)>=minimum_time: return apex
	# Find the lowest arc that gives the hitter the required time to the contact point.
	var low := apex
	var high := maxf(apex,reach)+0.5*Flight.GRAVITY*minimum_time**2
	for sample in 10:
		var middle := (low+high)*0.5
		if set_flight_time(origin_height,middle,reach)<minimum_time: low=middle
		else: high=middle
	return high

static func set_flight_time(origin_height:float,apex:float,reach:float) -> float:
	var contact := minf(reach,maxf(2.62,apex-.22))
	var rise := sqrt(2.*Flight.GRAVITY*maxf(0.,apex-origin_height))
	return (rise+sqrt(2.*Flight.GRAVITY*maxf(0.,apex-contact)))/Flight.GRAVITY

func adaptive_approach_timing() -> bool:
	return true

func tick_attack(delta: float) -> void:
	if not enabled: return
	if stage == Stage.SET:
		if not (chase_late_sets and absf(rally_set_target.x)>2.5):
			queued_approach_input(delta)
		if chase_late_sets and not jump.active and not is_finite(swing_started):
			chase_committed_set(delta)
	var planting := jump.active and jump.elapsed < jump.load_duration()
	step_jump(delta)
	blend_ground_stride(delta)
	clock += delta
	if planting and jump.active:
		pose_ground_phases(camp_swing,delta,drill_speed_mps)
	var age := clock-stage_start
	if rally_shot=="spike" and stage in [Stage.SET,Stage.HIT]:
		select_studio_swing(age-pin_arrival if stage==Stage.SET else age)
	if stage == Stage.SET:
		play_pin_ball(age,maxf(0.0,age-delta),delta)
		if decoy_swing and stage==Stage.SET and jump.active and is_finite(swing_started) and age>=pin_arrival:
			hit_spike(1.,right_palm())
	elif stage == Stage.HIT and age < SWING_FOLLOW_TIME:
		var follow := 1.0-pow(1.0-clampf(age/0.19,0.0,1.0),2.0)
		pose_bow_draw(delta,1.0-smoothstep(0.19,SWING_FOLLOW_TIME,age),swing_contact,swing_contact_extension,follow)
	elif not jump.active:
		enabled = false

	if rally_shot=="spike":
		var rig:Skeleton3D=setter.skeleton
		var air_age:float=jump.elapsed-jump.load_duration() if jump.active else 0.
		if cpu_pipe_attack and jump.active and air_age<=0.:
			rig.set_meta("pipe_plant_frame",Engine.get_process_frames())
			rig.set_meta("pipe_plant_weight",smoothstep(-.13,-.045,air_age))
		elif rig.has_meta("pipe_plant_frame"):
			rig.remove_meta("pipe_plant_frame")
		preload("res://scripts/practice_joint_limits.gd").finish_jump_swing(rig,air_age if jump.active else 0.,age-pin_arrival if stage==Stage.SET else clock-stage_start,clock-swing_drive_started,stage!=Stage.SET)
	elif jump.active and jump.elapsed>jump.load_duration():
		preload("res://scripts/practice_joint_limits.gd").face_off_palm_in(setter.skeleton,smoothstep(0.,.08,jump.elapsed-jump.load_duration()))

func select_studio_swing(relative_time:float) -> void:
	var key:="middle" if absf(rally_set_target.x)<1.5 else ("left" if rally_set_target.x>0. else "right")
	preload("res://scripts/studio_drill_adjustment.gd").select_swing(setter,"serve" if camp_swing.serve_arm_motion else key,relative_time)

func chase_committed_set(delta: float) -> void:
	var remaining := pin_arrival-(clock-stage_start)
	if remaining<-.08: return
	var contact := flight_point(pass_origin,pass_motion,pin_arrival)
	var plant := spike_body_target(contact)
	var gap := (plant-setter.position).slide(Vector3.UP)
	if cpu_middle_attack:
		setter.rotation.y=rotate_toward(setter.rotation.y,GroundMovement.middle_approach_yaw(gap),8.*delta)
	var jump_height := approach_jump_height()
	var rise := jump.flight_duration(jump_height*approach_jump_effectiveness(),true)*.46+approach_takeoff_lead()
	var full_approach := (cpu_middle_attack or absf(contact.x)>2.5) and gap.length()>.8 and remaining>=rise+jump.LEAD_STEP_TIME+.10
	var lead := jump.LEAD_STEP_TIME if full_approach else 0.
	var runway := 1.7 if full_approach else 1.35
	var plant_extension := approach_plant_extension()
	var start_margin := .12 if fast_pin_set else 0.
	if remaining>rise+lead+.18+plant_extension+start_margin:
		var lead_time := maxf(delta,remaining-rise-lead-.18-plant_extension-start_margin)
		var pace := clampf((gap.length()-runway)/lead_time,.55,4.8)
		entry_velocity=entry_velocity.move_toward(gap.normalized()*pace,11.*delta)
		var step := (entry_velocity*delta).limit_length(gap.length())
		setter.position+=step
		if not cpu_middle_attack:
			setter.rotation.y=rotate_toward(setter.rotation.y,atan2(gap.x,gap.z),8.*delta)
		setter.play_travel_gait(step/maxf(delta,.001))
		setter.animator.advance(delta)
		return
	if gap.length()>2.1:
		entry_velocity=entry_velocity.move_toward(gap.normalized()*4.8,18.*delta)
		var step := (entry_velocity*delta).limit_length(gap.length())
		setter.position+=step
		if cpu_middle_attack:
			setter.play_travel_gait(step/maxf(delta,.001))
		else:
			setter.play_ground_gait(step.length()/maxf(delta,.001))
		setter.animator.advance(delta)
		return
	approach_jump_queued=false
	approach_steps=3 if full_approach else 2
	approach_intercept=contact
	approach_expected_hit_at=stage_start+pin_arrival
	begin_attack_jump(Vector2.ZERO,clampf(remaining-rise-lead,.115,.25+plant_extension),jump_height,1.,rise)
	jump.release()

func try_queue_approach(log_rejection:bool) -> void:
	super.try_queue_approach(log_rejection)
	if maximum_approach_steps<=2 or not approach_jump_queued or timed_human or approach_steps!=2 or (not cpu_middle_attack and absf(rally_set_target.x)<=2.5) or run_into_plant: return
	var time_left := pin_arrival-(clock-stage_start)
	var runway := (spike_body_target(rally_set_target)-setter.position).slide(Vector3.UP).length()
	if runway>=1.45 and time_left>=.79 and find_approach_intercept(true,1).is_finite(): approach_steps=3

func approach_plant_extension() -> float:
	return CPU_PIN_PLANT_EXTENSION if not timed_human and not cpu_middle_attack and absf(rally_set_target.x)>2.5 else 0.

func find_approach_intercept(respect_timing := true, tier := 2) -> Vector3:
	if not setter_attack or stage!=Stage.SET: return super.find_approach_intercept(respect_timing,tier)
	var gap:=(rally_set_target-setter.position).slide(Vector3.UP)
	if gap.length()>APPROACH_RADII[tier]+REGION_RADIUS+approach_radius_bonus: return Vector3.INF
	return rally_set_target

func approach_contact_time(ball_target: Vector3, jump_height: float) -> float:
	if setter_attack or human_pipe_attack or human_middle_attack or cpu_middle_attack or (cpu_pin_attack and fast_pin_set) or (not timed_human and absf(rally_set_target.x)>2.5): return pin_arrival
	return super.approach_contact_time(ball_target,jump_height)

static func maximum_attack_lift(actor: Node3D) -> float:
	var rig: Skeleton3D = actor.skeleton
	var waist := rig.to_global(rig.get_bone_global_rest(rig.find_bone("pelvis")).origin)
	var elevation := maxf(0.,actor.position.y-.04)
	var waist_limit := maxf(.12,Net.NET_TOP-waist.y+elevation-.04)
	var block_limit := preload("res://scripts/match_block.gd").maximum_block_lift(actor)+elevation+.19
	return minf(waist_limit,block_limit)

func approach_jump_height() -> float:
	var scale := jump.COURT_VERTICAL_SCALE*maxf(.01,approach_jump_effectiveness())
	var cap := maximum_attack_lift(setter)/scale
	if (human_pipe_attack or human_middle_attack) and pin_arrival>0.:
		var contact:=flight_point(pass_origin,pass_motion,pin_arrival)
		var rise:=maxf(.12,contact.y-approach_hand_height())
		return minf(super.approach_jump_height(),minf(rise/scale,cap))
	var height := super.approach_jump_height()*(.91 if cpu_c_attack else (.97 if cpu_long_left_outlet() else 1.))
	return minf(height,cap)

func cpu_long_left_outlet() -> bool:
	return not setter_attack and not timed_human and rally_set_target.x>2.5 and feed_origin.z<1.45

func approach_takeoff_lead() -> float:
	if timed_human: return 0.
	if middle_zero: return .075
	if cpu_c_attack: return .06
	if cpu_long_left_outlet(): return .055
	return .035 if feed_origin.z<1.45 and not cpu_middle_attack else 0.

func approach_jump_effectiveness() -> float:
	return setter.stamina.jump_effectiveness(jump.max_height-.2032)

func spike_body_target(ball_target: Vector3) -> Vector3:
	# A grounded middle plants behind the set even if the shot goes across the body.
	var shot := Vector3.BACK if grounded_middle_contact() or deferred_shot_read else (swing_aim-ball_target).slide(Vector3.UP).normalized()
	if deferred_shot_read and (cpu_c_attack or (cpu_pin_attack and not controlled_outlet and ball_target.z<Net.NET_Z-1.05)):
		# Keep an off-net pin set in front of the hitting shoulder for the crosscourt swing.
		# The hitter can still turn the shot or choose a seam in the air.
		shot=Vector3(-signf(ball_target.x)*.65,0.,.76).normalized()
	if inherited_quick_jump:
		var crossing_axis := Vector3(signf(pass_motion.x)*.70,0.,.71).normalized()
		shot=shot.lerp(crossing_axis,quick_crossing()).normalized()
	var hitting_side := shot.cross(Vector3.UP)
	if setter.mirror_animation: hitting_side = -hitting_side
	var forward_space := .52 if cpu_c_attack else (.29 if cpu_long_left_outlet() else .38)
	if cpu_pipe_attack:
		# The low crossing feed needs the shoulder closer so the palm can reach up through it.
		forward_space=lerpf(.52,.34,smoothstep(2.85,4.40,absf(pass_motion.x)))
	var side_space := .26 if timed_human else .32
	if cpu_pipe_attack and not timed_human:
		# On a fast lateral set, plant nearer the contact line as the ball crosses the shoulder.
		side_space=lerpf(side_space,.16,smoothstep(2.85,4.40,absf(pass_motion.x)))
	if cpu_c_attack and personalized_contact:
		var reach := float(setter.attributes.wingspan_in)*.0254
		side_space=clampf(reach*.10,.17,.28)
		forward_space=clampf(reach*.13,.25,.36)
	var front_pin := personalized_contact and not timed_human and not cpu_c_attack and (cpu_pin_attack or absf(ball_target.x)>2.5)
	if front_pin and not cpu_long_left_outlet():
		forward_space = .30
		side_space = .27
	if rally_shot=="spike" and not off_net_shovel:
		forward_space*=.83
		side_space*=.88
	if setter_attack:
		forward_space=.15
		side_space=.20
	var target := ball_target-shot*forward_space-hitting_side*side_space
	if front_pin or cpu_long_left_outlet():
		var room:=.10
		if cpu_long_left_outlet() and cpu_pin_attack and committed_swing():
			# Leave room to turn a crosscourt approach into a line swing
			# without carrying the hand past a steeply descending set.
			var arrival:float=set_pace.arc_time(pin_arrival) if set_pace else pin_arrival
			var fall:=Flight.GRAVITY*arrival-pass_motion.y
			room=lerpf(.10,.34,smoothstep(4.,6.,fall))
		target.z=minf(target.z,ball_target.z-room)
	# Approach an outward pin set from outside, including a near-vertical set at the antenna.
	if front_pin and not setter_attack and absf(ball_target.x)>2.5 and (pass_motion.x*ball_target.x>0. or absf(pass_motion.x)<.65):
		var outward:=signf(ball_target.x)
		target.x=outward*maxf(outward*target.x,absf(ball_target.x)+.22)
	target.z = minf(target.z,jump.front_limit)
	return target

func approach_heading_yaw() -> float:
	if cpu_middle_attack: return GroundMovement.middle_approach_yaw(jump.heading)
	if not timed_human and absf(rally_set_target.x)<2.5:
		return clampf(wrapf(super.approach_heading_yaw(),-PI,PI),-.68,.68)
	if not chase_late_sets:
		return clampf(wrapf(super.approach_heading_yaw(),-PI,PI),-deg_to_rad(70.),deg_to_rad(70.))
	if diagonal_entry and jump.heading.z>.01: return atan2(jump.heading.x,jump.heading.z)
	# The pin can chase a wide ball with its feet while opening into the court.
	var inward := -signf(rally_set_target.x)
	return atan2(inward*clampf(jump.heading.x*inward,.20,.65),maxf(.65,jump.heading.z))

func use_solid_drive_pad() -> bool:
	# Only the active airborne drive uses this swept volume. Front pins and
	# pipe need the same moving hand coverage as middle and back-right.
	return (timed_human or personalized_contact or cpu_middle_attack or cpu_c_attack) and not decoy_swing and committed_swing()

func track_palm_edges() -> bool:
	return personalized_contact or timed_human or cpu_middle_attack or cpu_c_attack

func accepts_swing_contact(contact:Dictionary) -> bool:
	if contact.is_empty() or contact.get("solid_player_drive",false) or not personalized_contact: return true
	var relative: Vector3=contact.hand_velocity-contact.incoming
	var surface: Vector3=contact.outward
	if not cpu_middle_attack and not cpu_pipe_attack and relative.dot(surface)<.18:
		# A pad already tracking the set at the same speed has no closing impact.
		return false
	# Contact and shot quality are separate. A closing touch can still go into the net.
	return true

func accepts_last_fingertip(contact: Dictionary) -> bool:
	if not personalized_contact or contact.is_empty() or contact.part!=StrikePalm.FINGERTIP: return false
	var aim := Vector3(contact.point).direction_to(swing_aim)
	var drive: Vector3=contact.hand_velocity
	return drive.dot(aim)>.45 and (cpu_middle_attack or cpu_pipe_attack or (drive-Vector3(contact.incoming)).dot(contact.outward)>=.18) \
		and StrikePalm.outgoing(contact,aim*22.).z>.02

func shovel_velocity(point:Vector3) -> Vector3:
	var duration:=maxf(.72,(swing_aim-point).slide(Vector3.UP).length()/8.)
	return (swing_aim-point)/duration+Vector3.UP*.5*Flight.spike_gravity(2.)*duration

func airborne_turn_weight(air_age:float) -> float:
	if timed_human or inherited_quick_jump: return super.airborne_turn_weight(air_age)
	return smoothstep(0.,.085,air_age)

func airborne_turn_rate() -> float:
	return super.airborne_turn_rate()*(1.12 if cpu_middle_attack else 1.)

func airborne_shot_yaw(target:float) -> float:
	if not timed_human and absf(rally_set_target.x)<2.5:
		var limit := .74 if cpu_middle_attack else .68
		return clampf(wrapf(target,-PI,PI),-limit,limit)
	return takeoff_yaw+clampf(angle_difference(takeoff_yaw,target),-deg_to_rad(65.),deg_to_rad(65.))

func approach_glide_distance() -> float:
	return .38 if chase_late_sets else .27

func uses_air_reach_assist() -> bool:
	return true

func align_attack_contact(contact: Vector3) -> void:
	if timed_human or inherited_quick_jump: return
	var shot := (swing_aim-contact).slide(Vector3.UP).normalized()
	var desired := spike_body_target(contact)+shot.cross(Vector3.UP)*clampf(shot.x*.16,-.14,.14)
	if planned_attack_plant.is_finite():
		planned_attack_plant+=(desired-planned_attack_plant).slide(Vector3.UP).limit_length(.26)
	var local := setter.basis.inverse()*shot
	attack_contact_lean=Vector2(clampf(local.x,-1.,1.)*.19,clampf(local.z,0.,1.)*.13)

func step_jump(delta: float) -> void:
	var original := trace_input
	if stage == Stage.SET and not inherited_quick_jump and jump.active and approach_intercept.is_finite() and jump.elapsed > jump.load_duration():
		var air_age: float = jump.elapsed-jump.load_duration()
		var until_contact := maxf(0.,approach_expected_hit_at-clock)
		var predicted := setter.position+jump.projected_air_carry(minf(.32,until_contact))
		var body_target := planned_attack_plant if planned_attack_plant.is_finite() else spike_body_target(approach_intercept)
		var error := (body_target-predicted).slide(Vector3.UP)
		var gain := smootherstep(0.10,0.29,air_age)*0.92
		var steering := error.limit_length(.58)*gain/.46
		trace_input = original+Vector2(-steering.x,steering.z)
	super.step_jump(delta)
	trace_input = original

func uses_front_right_lift() -> bool:
	return true

func keeps_strike_palm_presented() -> bool:
	return true

func can_drive_to(offset: Vector3,duration: float) -> bool:
	if inherited_quick_jump:
		var phase:=clampf((jump.elapsed-jump.load_duration()+duration)/jump.air_time,0.,1.)
		var at_contact:float=jump.start.y+4.*jump.height*jump.COURT_VERTICAL_SCALE*phase*(1.-phase)
		var vertical_reach:float=SWING_CONTACT_HEIGHT*setter.height_cm/180.+at_contact-setter.position.y
		return offset.slide(Vector3.UP).length()<=SWING_REACH and offset.y<=vertical_reach
	if not (chase_late_sets or timed_human):
		return offset.slide(Vector3.UP).length()<=SWING_REACH and offset.y<=maxf(SWING_CONTACT_HEIGHT,standing_contact) if extra_spike_reach()>.10 else super.can_drive_to(offset,duration)
	var reach: float=SWING_CONTACT_HEIGHT*setter.height_cm/180.
	var available_rise := maxf(0.,jump.start.y+jump.height-setter.position.y)
	return offset.slide(Vector3.UP).length()<=SWING_REACH and offset.y<=reach+minf(.60,available_rise)+.18

func drive_lead_time(duration: float) -> float:
	return duration+.055 if chase_late_sets or inherited_quick_jump or middle_zero else super.drive_lead_time(duration)

func spike_assist_radius() -> float:
	return PALM_RADIUS if chase_late_sets else .19

func sync_approach_arm_lift() -> bool:
	return false

func attack_arm_turn_rate() -> float:
	if stage == Stage.SET and clock-swing_started <= 0.26: return deg_to_rad(3200.0)
	return deg_to_rad(1580.0)

func spike_speed_multiplier() -> float:
	return spike_strength

static func authored_plant_phase(phase: float, duration: float) -> float:
	# The full clip includes a lead step. On a rushed plant give its rearward sweep
	# more of the available frames, keeping the original poses and takeoff frame.
	var rushed := 1.-smoothstep(.12,.28,duration)
	var draw_start := lerpf(.44,.29,rushed)
	var draw_end := lerpf(.65,.76,rushed)
	if phase < draw_start: return remap(phase,0.,draw_start,0.,.44)
	if phase < draw_end: return remap(phase,draw_start,draw_end,.44,.65)
	return remap(phase,draw_end,1.,.65,1.)

func pose_ground_phases(swing:RefCounted,delta:float,pace:float) -> void:
	if is_instance_valid(setter) and rally_shot=="spike":
		setter.skeleton.set_meta("swing_lock_frame",Engine.get_process_frames())
		# The last swing's off-arm pull would otherwise pin the arm through this backswing.
		setter.skeleton.set_meta("off_elbow_pull",0.)
	play_authored_plant(setter,jump)
	if not front_lift_from_plant or jump.elapsed>jump.load_duration(): return
	var lifting:bool=jump.elapsed>jump.load_duration()-plant_lift_window()
	swing.begin_plant_frame(lifting)
	if lifting: lift_arms_during_plant()
	swing.finish_lift(setter,jump,delta,false,pace)

func play_authored_plant(actor: Node3D, approach: RefCounted) -> void:
	var duration: float = approach.load_duration()
	var phase := clampf(approach.elapsed/maxf(duration,.001),0.,1.)
	var authored_phase := authored_plant_phase(phase,duration)
	var sample := SPIKE_CLIP.length*authored_phase
	var draw := smoothstep(.40,.55,authored_phase)*(1.-smoothstep(.62,.76,authored_phase))
	var entry_blend := smoothstep(0.,.17,phase)
	var rig: Skeleton3D = actor.skeleton
	for track in spike_pose_bones.size():
		var bone := spike_pose_bones[track]
		if bone < 0: continue
		var rotation := SPIKE_CLIP.rotation_track_interpolate(track,sample)
		var joint := rig.get_bone_name(bone)
		if draw>0. and joint in [&"upperarm_l",&"upperarm_r",&"spine_01",&"spine_02"]:
			var entry := SPIKE_CLIP.rotation_track_interpolate(track,SPIKE_CLIP.length*.41)
			var sweep := entry.inverse()*rotation
			var emphasis := .96 if joint.begins_with("upperarm") else .32
			rotation=(rotation*Quaternion.IDENTITY.slerp(sweep,draw*emphasis)).normalized()
		if entry_blend < 1.:
			rotation = rig.get_bone_pose_rotation(bone).slerp(rotation,entry_blend)
		rig.set_bone_pose_rotation(bone,rotation)
	if draw>0.:
		var rear := (rig.global_basis.inverse()*-actor.global_basis.z).normalized()
		for side in ["l","r"]:
			var upper := rig.find_bone("upperarm_"+side)
			var wrist := rig.find_bone("hand_"+side)
			var elbow := rig.find_bone("lowerarm_"+side)
			var shoulder_pos := rig.get_bone_global_pose(upper).origin
			var elbow_pos := rig.get_bone_global_pose(elbow).origin
			var upper_inverse := rig.get_bone_global_pose(upper).basis.orthonormalized().inverse()
			var forearm_axis := upper_inverse*(rig.get_bone_global_pose(wrist).origin-elbow_pos).normalized()
			var upper_axis := upper_inverse*(elbow_pos-shoulder_pos).normalized()
			var straighten := Quaternion.IDENTITY.slerp(Quaternion(forearm_axis,upper_axis),draw)
			rig.set_bone_pose_rotation(elbow,(straighten*rig.get_bone_pose_rotation(elbow)).normalized())
			var opposite := rig.find_bone("upperarm_r" if side=="l" else "upperarm_l")
			var outward := (shoulder_pos-rig.get_bone_global_pose(opposite).origin).slide(Vector3.UP).normalized()
			var extension := rig.get_bone_global_pose(wrist).origin-shoulder_pos
			var parent := rig.get_bone_global_pose(rig.get_bone_parent(upper)).basis.orthonormalized().inverse()
			var from := parent*extension.normalized()
			var swept := parent*(extension.normalized()+(rear*.62+outward*.24)*draw).normalized()
			rig.set_bone_pose_rotation(upper,(Quaternion(from,swept)*rig.get_bone_pose_rotation(upper)).normalized())

func inherit_quick_windup(swing_phase: float) -> void:
	var rig: Skeleton3D=setter.skeleton
	for joint in ["clavicle_r","upperarm_r","lowerarm_r","hand_r"]:
		var bone:=rig.find_bone(joint)
		quick_entry_arm[bone]=rig.get_bone_pose_rotation(bone)
	live_swing_phase=maxf(live_swing_phase,swing_phase)

func deep_c_outlet() -> bool:
	# Present the palm while the C ball is still in front of the hitting shoulder.
	return cpu_c_attack and feed_origin.z<1.45 and rally_set_target.z<2.55

func grounded_middle_contact() -> bool:
	return cpu_middle_attack and not inherited_quick_jump

func uses_precise_contact() -> bool:
	return setter_attack or not timed_human and (controlled_outlet or is_finite(jump.plant_limit) or cpu_long_left_outlet() or cpu_middle_attack or (personalized_contact and (cpu_pin_attack or absf(rally_set_target.x)>2.5)))

func quick_crossing() -> float:
	return smoothstep(2.8,5.0,absf(pass_motion.x)) if inherited_quick_jump else 0.

func pose_bow_draw(delta: float, weight: float, contact: Vector3, extension := 0., follow := 0., draw_progress := 1., arm_lift := 1., frame: Node3D = null) -> void:
	if is_instance_valid(setter) and rally_shot=="spike": setter.skeleton.set_meta("swing_lock_frame",Engine.get_process_frames())
	var pose_frame: Node3D = self if frame==null else frame
	var sampled_serve := frame!=null
	var speed := drill_speed_mps if drill_speed_mps>0. else 25.
	var factor := pow(speed/14.,.48)*lerpf(.70,1.20,preload("res://scripts/swing_speed.gd").arm(setter))*(lerpf(1.10,1.34,camp_swing.serve_power_motion) if camp_swing.serve_arm_motion else 1.)
	var hit := stage==Stage.HIT
	# Fast crossing balls reach the striking shoulder before their nominal target.
	var quick_lead := .040*smoothstep(3.25,4.10,absf(pass_motion.x)) if inherited_quick_jump else 0.
	var physical_arrival:float=set_pace.arc_time(pin_arrival) if set_pace else pin_arrival
	var falling_speed := Flight.GRAVITY*physical_arrival-pass_motion.y
	var steep_pin := cpu_pin_attack and not cpu_c_attack and not controlled_outlet and absf(rally_set_target.x)>2.5 \
		and feed_origin.z<1.20 and rally_set_target.z<2.65 and falling_speed>=5.20
	var manual_pin := timed_human and manual_release_valid and absf(rally_set_target.x)>2.5
	var drive_at:=pin_arrival-(.060 if cpu_long_left_outlet() else (.050 if steep_pin else (.030 if not inherited_quick_jump else quick_lead)))
	if cpu_pin_attack and not cpu_c_attack and not controlled_outlet and rally_set_target.x< -2.5:
		# Keep the drive active when the right-pin feed arrives, rather than
		# letting the descending ball fall onto an arm that already reached.
		drive_at+=.022
	if cpu_c_attack:
		# On a nearly vertical backset the hand can sweep past the ball
		# before it descends into reach. Keep the crossing-feed timing.
		drive_at+=.018*(1.-smoothstep(1.,3.,absf(pass_motion.x)))
	if cpu_pipe_attack:
		drive_at-=.023*smoothstep(2.85,4.40,absf(pass_motion.x))
	var swing_age := contact_phase+(clock-stage_start)*air_pose_rate if hit else clock-stage_start-drive_at+.13/factor
	if not hit:
		var nominal_start := drive_at-(.13-FIRST_AIR_PHASE)/factor
		if not is_finite(first_air_pose):
			first_air_pose = clock-stage_start
			# A late takeoff gets less playback time, but starts at the same pose.
			if first_air_pose > nominal_start:
				var available := maxf(.050,drive_at-first_air_pose)
				air_pose_rate = maxf(1.,(drive_at-nominal_start)/available)
		if first_air_pose > nominal_start:
			swing_age = FIRST_AIR_PHASE/factor+(clock-stage_start-first_air_pose)*air_pose_rate
		var rig: Skeleton3D=setter.skeleton
		var shoulder := rig.to_global(rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin)
		var meet:=pose_frame.to_global(contact if sampled_serve else flight_point(pass_origin,pass_motion,drive_at))
		var distance := shoulder.distance_to(meet)
		var arm_length: float=setter.height_cm*.0042
		var proximity := 1.-smoothstep(arm_length+.10,arm_length+.65,distance)
		if camp_swing.serve_arm_motion:
			# Use the serve's descending contact clock through chamber and drive.
			var remaining:=stage_start-clock if sampled_serve else pin_arrival-(clock-stage_start)
			var drive_rate:=lerpf(1.18,1.56,camp_swing.serve_power_motion)
			var drive_phase:=clampf(.144-remaining*drive_rate,FIRST_AIR_PHASE,.21)/factor
			swing_age=maxf(live_swing_phase,drive_phase)
		else:
			swing_age=maxf(live_swing_phase,minf(swing_age,lerpf(.025,.21,proximity)/factor))
		live_swing_phase=swing_age
	if inherited_quick_jump and not hit and not sampled_serve:
		# Key one forward drive to the set arrival while holding the chamber during the feed.
		var seconds_left := drive_at-(clock-stage_start)
		swing_age=clampf((.132-seconds_left*1.20)/factor,.009/factor,.20/factor)
		live_swing_phase=swing_age
	var precise_landing := uses_precise_contact()
	var height := jump.assisted_height*jump.takeoff_effectiveness
	var momentum:float=jump.horizontal_velocity().slide(Vector3.UP).length()
	var pike_scale:=lerpf(1.,1.14,smoothstep(.8,3.2,momentum)) if hit and not timed_human else 1.
	# Drive to the interception while the set descends. Following the ball from
	# above the hitter makes the fingers poke upward before the palm can swing.
	var contact_time:=drive_at
	var intercept := pose_frame.to_global(contact)
	if hit: intercept=pose_frame.to_global(swing_contact)
	elif not sampled_serve:
		# Track the moving set as the palm accelerates. An interception fixed in space
		# lets a cross-body set run into the side of a stationary hand.
		var ahead:=clampf(contact_time-(clock-stage_start),0.,.055)
		# Leading a fast lateral feed puts the pad on the far side of the ball.
		ahead*=1.-quick_crossing()
		intercept=pose_frame.to_global(flight_point(pass_origin,pass_motion,clock-stage_start+ahead))
		if inherited_quick_jump:
			var at := clock-stage_start
			var track := 1.-smoothstep(.045,.11,drive_at-at)
			intercept=pose_frame.to_global(flight_point(pass_origin,pass_motion,lerpf(drive_at,at,track)))
	var pose_aim := swing_aim
	if hit:
		var contact_blend := smoothstep(0.,.14,clock-stage_start)
		var planned_axis := swing_contact.direction_to(swing_aim)
		var release_axis := swing_contact.direction_to(swing_contact_aim)
		if not planned_axis.is_zero_approx() and not release_axis.is_zero_approx():
			pose_aim=swing_contact+planned_axis.slerp(release_axis,contact_blend)*4.
	camp_swing.serve_frame_delta=delta
	camp_swing.apply(setter,jump,"spike" if hit else "set",swing_age,contact_phase,intercept,
		pose_frame.to_global(feed_origin),pose_frame.to_global(rally_set_target),pose_frame.to_global(swing_contact) if hit else (intercept if sampled_serve else ball.global_position),
		pose_frame.to_global(pose_aim),contact_offset,height,factor,finish_speed if hit else speed,pike_scale,struck_spike_spin if hit else spike_spin_for_contact(),-1.,rally_shot=="roll",rally_shot=="tip",.35,true,off_net_shovel,((absf(rally_set_target.x)>2.5 or precise_landing) and not timed_human) or manual_pin,precise_landing or manual_pin,steep_pin or controlled_outlet or cpu_long_left_outlet() or deep_c_outlet() or cpu_pipe_attack or (cpu_middle_attack and quick_crossing()<.70),deg_to_rad(lerpf(880.,1260.,camp_swing.serve_power_motion) if camp_swing.serve_arm_motion else 560.)*delta if personalized_contact else INF,quick_crossing(),inherited_quick_jump,attack_contact_lean,contact_body,practice_drive,
		clock-stage_start-pin_arrival if personalized_contact and (setter_attack or cpu_pin_attack or manual_pin) and not hit and not sampled_serve else INF,drive_at-(clock-stage_start) if not sampled_serve else INF,pose_frame.to_global(contact))

	# Run the visible arm at spike speed before palm contact correction is needed.
	if hit or swing_age*factor>.015:
		setter.skeleton.set_meta("spike_arm_frame",Engine.get_process_frames())
	if not hit and not quick_entry_arm.is_empty():
		var blend := smoothstep(0.,minf(.10,pin_arrival*.40),clock-stage_start)
		var rig: Skeleton3D=setter.skeleton
		for bone:int in quick_entry_arm:
			rig.set_bone_pose_rotation(bone,Quaternion(quick_entry_arm[bone]).slerp(rig.get_bone_pose_rotation(bone),blend))
		if blend>=1.: quick_entry_arm.clear()
	if hit and not contact_arm.is_empty():
		var blend:=smoothstep(0.,.042 if camp_swing.serve_arm_motion else .095,clock-stage_start)
		var rig:Skeleton3D=setter.skeleton
		for bone:int in contact_arm:
			rig.set_bone_pose_rotation(bone,Quaternion(contact_arm[bone]).slerp(rig.get_bone_pose_rotation(bone),blend))
		if blend>=1.: contact_arm.clear()

	if not hit and jump.active and jump.elapsed>jump.load_duration():
		camp_swing.finish_lift(setter,jump,delta,is_finite(swing_drive_started),speed)
	# Keep a hard drive in front of the turning rib cage at impact and release.
	if not sampled_serve and rally_shot=="spike" and not off_net_shovel:
		var drive_weight:=smoothstep(.07,.125,swing_age*factor) if not hit else 1.-smoothstep(.16,.28,clock-stage_start)
		if drive_weight>0.: guide_front_drive(setter.skeleton,drive_weight)
	# Finalize the visible wrist before the collision sweep reads the rig.
	if not sampled_serve and rally_shot=="spike" and not off_net_shovel and swing_age>0.:
		var rig:Skeleton3D=setter.skeleton
		var hand:=rig.find_bone("hand_r")
		var wrist:=rig.get_bone_global_pose(hand).origin
		var axis:=rig.get_bone_global_pose(rig.find_bone("lowerarm_r")).origin.direction_to(wrist)
		var fingers:=wrist.direction_to(rig.get_bone_global_pose(rig.find_bone("middle_01_r")).origin)
		var bend:=axis.angle_to(fingers)
		var limit:=deg_to_rad(28.)
		if bend>limit:
			var parent:=rig.get_bone_global_pose(rig.get_bone_parent(hand)).basis.orthonormalized()
			var relax:=Quaternion((parent.inverse()*fingers).normalized(),(parent.inverse()*axis).normalized())
			var amount:=smoothstep(.0,.055,swing_age)*(1.-limit/bend)
			rig.set_bone_pose_rotation(hand,Quaternion.IDENTITY.slerp(relax,amount)*rig.get_bone_pose_rotation(hand))

func guide_front_drive(rig:Skeleton3D,weight:float) -> void:
	var arm:=rig.find_bone("upperarm_r")
	var shoulder:=rig.get_bone_global_pose(arm)
	var across:=rig.get_bone_global_pose(rig.find_bone("upperarm_l")).origin-shoulder.origin
	var up:=rig.get_bone_global_pose(rig.find_bone("neck_01")).origin-rig.get_bone_global_pose(rig.find_bone("spine_03")).origin
	var front:=across.cross(up).normalized()
	var lever:=rig.get_bone_global_pose(rig.find_bone("middle_01_r")).origin-shoulder.origin
	var gap:=across.length()*.28-lever.dot(front)
	if gap<=0.: return
	var turn:=Quaternion(lever.normalized(),(lever+front*gap).normalized())
	var parent:=rig.get_bone_global_pose(rig.get_bone_parent(arm)).basis.orthonormalized().get_rotation_quaternion()
	var local_turn:=parent.inverse()*Quaternion.IDENTITY.slerp(turn,weight)*parent
	rig.set_bone_pose_rotation(arm,local_turn*rig.get_bone_pose_rotation(arm))

func spike_spin_for_contact() -> int:
	return selected_spike_spin if rally_shot=="spike" else SpikeSpin.TOPSPIN

func sample_striking_hand() -> Dictionary:
	if rally_shot=="spike" and not off_net_shovel and is_finite(swing_drive_started):
		preload("res://scripts/practice_joint_limits.gd").stabilize_swing_joints(setter.skeleton,0.)
	var rig:Skeleton3D=setter.skeleton
	if not rig.has_meta("studio_adjustment"):return super.sample_striking_hand()
	var before:Dictionary=rig.get_meta("studio_adjustment").apply(rig,true)
	var hand:=super.sample_striking_hand()
	for id:int in before:rig.set_bone_pose(id,before[id])
	return hand

func committed_swing() -> bool:
	return rally_shot=="spike" and not controlled_outlet and not off_net_shovel \
		and shot_plan not in ["Tip","Roll shot"]

func drives_through_contact(part:int) -> bool:
	return committed_swing() and part in [StrikePalm.PALM,StrikePalm.FINGERTIP,StrikePalm.WRIST]

func hit_spike(charge: float, point: Vector3, palm_gap := 0.0) -> void:
	if timed_human and not manual_release_valid: return
	contact_phase=live_swing_phase
	var rig: Skeleton3D=setter.skeleton
	contact_offset=rig.to_local(to_global(point))-rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin
	if cpu_middle_attack and not decoy_swing:
		for joint in [&"pelvis",&"spine_01",&"spine_02"]:
			var bone := rig.find_bone(joint)
			contact_body[bone]=rig.get_bone_pose_rotation(bone)
	var arm_joints := ["clavicle_r","upperarm_r","lowerarm_r","hand_r"]
	if uses_precise_contact(): arm_joints.append_array(["index_01_r","middle_01_r","ring_01_r","pinky_01_r"])
	for joint in arm_joints:
		var bone:=rig.find_bone(joint)
		contact_arm[bone]=rig.get_bone_pose_rotation(bone)
	# A swept full-hand strike already passed the contact check. Distance
	# from the centre of the palm must not reduce its power a second time.
	var committed := not strike_sample.is_empty() and drives_through_contact(strike_sample.part)
	if committed: strike_sample.solid_player_drive=true
	super.hit_spike(charge,point,palm_gap)
	if rally_shot=="spike" and stage==Stage.HIT: select_studio_swing(clock-stage_start)
	if decoy_swing: return
	if drill_speed_mps>0.:
		var displacement := swing_contact_aim-point
		var g := Flight.spike_gravity(spike_topspin_rps)
		var term := drill_speed_mps*drill_speed_mps-g*displacement.y
		var discriminant := term*term-g*g*displacement.length_squared()
		if discriminant>=0. and displacement.length_squared()>.01:
			flight_end=sqrt(2.*displacement.length_squared()/(term+sqrt(discriminant)))
			pass_motion=displacement/flight_end+Vector3.UP*.5*g*flight_end
	if off_net_shovel:
		pass_motion=shovel_velocity(point)
		spike_topspin_rps=2.
	intended_release_speed=pass_motion.length()
	if not strike_sample.is_empty():
		var impact_drive := personalized_contact or practice_drive
		release_transfer=StrikePalm.transfer(strike_sample,pass_motion,impact_drive)
		pass_motion=StrikePalm.outgoing(strike_sample,pass_motion,controlled_outlet,impact_drive)
		for modifier in rig.get_children():
			if modifier.has_method("mark_spike_contact"):
				modifier.mark_spike_contact(setter.get_pose_author(),to_global(point),global_basis*Vector3(strike_sample.outward),strike_sample.get("measured_part",strike_sample.part))
		spike_topspin_rps*=lerpf(.20,1.,release_transfer)
	finish_speed=pass_motion.length()
	struck.emit(setter,to_global(point),global_basis*pass_motion,spike_topspin_rps)
