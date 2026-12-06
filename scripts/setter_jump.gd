extends RefCounted

const AnimationCatalog = preload("res://scripts/volleyball_animations.gd")
const HandPose = preload("res://scripts/hand_setting_pose.gd")
const Court = preload("res://scripts/preview_court.gd")
const LOAD_TIME := 0.24
const APPROACH_LOAD_TIME := 0.36
const FULL_AIR_TIME := 1.02
const LAND_TIME := 0.16
const FULL_HEIGHT := 1.27
const TAP_HEIGHT := 0.18
const AIR_TRAVEL_FRACTION := 0.38
const SPIKE_FORWARD_CARRY := 1.06
const AIR_STEER_SPEED := 1.00
const AIR_STEER_ACCELERATION := 5.0
var active := false
var load_bend_extra := 0.0
var attack_plant_depth := 0.0
var reserve_two_step_runway := false
var attack_arm_lift := false
var load_arm_extra := 0.0
var plant_limit := INF
var front_limit := 2.5
var back_limit := Court.RUNOFF_NEAR_BASELINE
var elapsed := 0.0
var held := false
var hold_time := 0.0
const COURT_VERTICAL_SCALE := preload("res://scripts/player_profile.gd").COURT_VERTICAL_SCALE

var max_height := FULL_HEIGHT
var height := FULL_HEIGHT
var air_time := FULL_AIR_TIME
var start: Vector3
var lead_heading: Vector3
var heading: Vector3
var stride := 0.0
var carry_velocity := Vector3.ZERO
var air_velocity := Vector3.ZERO
var air_offset := Vector3.ZERO
const LEAD_STEP_TIME := 0.24
var lead_time := 0.0
var lead_step_duration := LEAD_STEP_TIME
var air_glide_duration := 0.58
var entry_time := 0.0
var entry_distance := 0.0
var lead_arm_clip: Animation
var lead_distance := 0.0
var approach_plant := false
var setting_jump := false
var assisted_load_time := APPROACH_LOAD_TIME
var takeoff_effectiveness := 1.0
var assisted_height := 0.0
var standing_load_time := LOAD_TIME
var approach_lunge := Vector3.ZERO
var right_foot_start: Vector3
var left_foot_start: Vector3
var right_plant: Vector3
var left_plant: Vector3
var set_free_foot := ""
var plant_legs := {}
var plant_ground := 0.0
var entry_leg_rotations := {}
var entry_body_pose := {}
var attack_entry_speed := 0.0
var incoming_plant_speed := 0.0
var attack_glide := 0.0
var broad_backshift := 0.
var broad_contact_time := 0.

func load_lead_arm_clip() -> void:
	var copies := AnimationCatalog.custom_entries()
	for index in range(copies.size()-1,-1,-1):
		var entry := copies[index]
		if entry.get("source") == "approach_first_left_step":
			lead_arm_clip = load(entry.path) as Animation
			return

func begin(actor: Node3D, input: Vector2, ball_target := Vector3.INF, plant_time := APPROACH_LOAD_TIME, jump_height := 0.0, approach_steps := 2, from_sprint := false, tempo := 1.0, for_setting := false, glide := 0.0, contact_air_time := -1.) -> void:
	if active: return
	active = true
	takeoff_effectiveness=actor.stamina.jump_effectiveness(jump_height if jump_height>0. else max_height)
	held = true
	hold_time = 0.0
	height = TAP_HEIGHT
	elapsed = 0.0
	air_velocity = Vector3.ZERO
	carry_velocity = Vector3.ZERO
	air_offset = Vector3.ZERO
	start = actor.position
	var travel := Vector3(-input.x,0,input.y)
	stride = 0.17+0.31*travel.length()
	heading = travel.normalized() if not travel.is_zero_approx() else actor.basis.z.normalized()
	lead_heading = heading
	approach_lunge = Vector3.ZERO
	approach_plant = ball_target.is_finite()
	setting_jump = for_setting
	set_free_foot = ""
	standing_load_time = LOAD_TIME
	assisted_load_time = plant_time
	assisted_height = jump_height
	lead_step_duration = LEAD_STEP_TIME*tempo
	air_glide_duration = 0.58*lerpf(0.72,1.0,tempo)
	lead_time = lead_step_duration*(approach_steps-2)
	entry_time = lead_step_duration if approach_steps == 4 else 0.0
	entry_distance = 0.0
	lead_distance = 0.0
	plant_legs.clear()
	entry_leg_rotations.clear()
	entry_body_pose.clear()
	attack_entry_speed = 0.0
	incoming_plant_speed = 0.0
	attack_glide = 0.0
	broad_contact_time=0.
	broad_backshift=0.
	if approach_plant and not setting_jump:
		var rig: Skeleton3D = actor.skeleton
		var parent := actor.get_parent_node_3d()
		for side in ["l","r"]:
			var foot := rig.find_bone("foot_"+side)
			plant_legs[side] = parent.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(foot)
		plant_ground = minf(plant_legs.l.origin.y,plant_legs.r.origin.y)
		for joint in ["pelvis","spine_01","spine_02","spine_03","neck_01","head"]:
			var bone := rig.find_bone(joint)
			if bone >= 0: entry_body_pose[bone] = rig.get_bone_pose(bone)
		for joint in ["thigh_l","thigh_r","calf_l","calf_r","foot_l","foot_r","ball_l","ball_r"]:
			var bone := rig.find_bone(joint)
			entry_leg_rotations[bone] = rig.get_bone_pose_rotation(bone)
	if from_sprint:
		actor.model.rotation.y = 0.0
		actor.animator.speed_scale = 1.0
		actor.play_action("idle",0.0)
		actor.animator.advance(0.0)
	if approach_plant:
		var ball_offset := (ball_target-start).slide(Vector3.UP)
		if entry_time > 0.0: entry_distance = clampf(ball_offset.length()-1.85,0.45,1.15)
		if lead_time > 0.0: lead_distance = clampf(ball_offset.length()-entry_distance-1.12,0.40,0.90 if setting_jump else 1.35)
		stride = minf(0.40,minf(stride,maxf(0.08,ball_offset.length()*0.60)))
		if not setting_jump:
			stride = minf(.72,ball_offset.length()*.30)
		var rig: Skeleton3D = actor.skeleton
		right_foot_start = actor.get_parent_node_3d().to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("foot_r")).origin))
		left_foot_start = actor.get_parent_node_3d().to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("foot_l")).origin))
		if not plant_legs.is_empty():
			right_foot_start = plant_legs.r.origin
			left_foot_start = plant_legs.l.origin
		right_plant = right_foot_start+heading*(entry_distance+lead_distance+stride*0.68)
		var toward_ball := (ball_target-right_plant).slide(Vector3.UP).normalized()
		var reach := (ball_target-start-heading*(stride+entry_distance+lead_distance)).slide(Vector3.UP)
		approach_lunge = reach.normalized()*clampf(reach.length()-0.055,0.0,0.95)
		attack_glide = minf(glide,stride*0.68)
		stride -= attack_glide
		if attack_arm_lift and glide>0. and (approach_steps>=3 or reserve_two_step_runway):
			# Reserve the last metre for takeoff-to-contact travel when runway allows.
			var runway := ball_offset.length()
			var reserve := minf(1.05,runway) if reserve_two_step_runway else .90*smoothstep(.65,1.85,runway)
			var ground := entry_distance+lead_distance+stride
			var ground_scale := clampf((runway-reserve)/maxf(.001,ground),0.,1.)
			entry_distance*=ground_scale
			lead_distance*=ground_scale
			stride*=ground_scale
			var rise := flight_duration(jump_height*takeoff_effectiveness,true)*.48
			var carry := reserve if reserve_two_step_runway else minf(reserve,2.8*rise)
			attack_glide=maxf(0.,carry-stride*AIR_TRAVEL_FRACTION*.48)/(minf(rise,.46)/.46+AIR_TRAVEL_FRACTION*.48)
			var remaining := runway-ground*ground_scale-carry
			approach_lunge=heading*clampf(remaining,0.,.95)

		if toward_ball.is_zero_approx(): toward_ball = heading.slide(Vector3.UP).normalized()
		var plant_width := -0.19 if actor.mirror_animation else 0.19
		left_plant = right_plant+toward_ball*0.43+Vector3.UP.cross(toward_ball)*plant_width
		right_plant.y = minf(right_foot_start.y,left_foot_start.y)
		left_plant.y = right_plant.y
		if not plant_legs.is_empty():
			# Aim the last two steps around the body's takeoff spot.
			var center := start+heading*(entry_distance+lead_distance+stride)
			var width := heading.cross(Vector3.UP)*plant_width
			right_plant = center-heading*0.19+width
			if attack_arm_lift and approach_steps==3:
				right_plant += heading*0.22
			left_plant = center+heading*0.20-width
			right_plant.y = plant_ground
			left_plant.y = plant_ground
		if glide>0. and not setting_jump and heading.z>.30:
			var duration := flight_duration(jump_height*takeoff_effectiveness,true)
			broad_contact_time=contact_air_time if contact_air_time>0. else duration*.48
			reserve_spike_carry(duration)
	if not from_sprint: actor.play_action("idle")

func reserve_spike_carry(duration:float) -> void:
	if broad_contact_time<=.18: return
	# Keep the intercept and late swing path. Move the plant back to leave room in the air.
	var time := broad_contact_time
	var ascent := clampf(time/duration,0.,1.)
	var native := heading.z*(stride*AIR_TRAVEL_FRACTION*ascent+attack_glide*(minf(time,.46)/.46+AIR_TRAVEL_FRACTION*ascent))
	native+=approach_lunge.z*smoothstep(0.,air_glide_duration,time)
	var ground_room := heading.z*(entry_distance+lead_distance+stride)
	broad_backshift=clampf(SPIKE_FORWARD_CARRY-native,0.,maxf(0.,ground_room-.11))
	right_plant.z-=broad_backshift
	left_plant.z-=broad_backshift

func carry_run_into_plant(velocity: Vector3, contact_target:=Vector3.INF) -> void:
	var entry_speed := velocity.dot(heading)
	if entry_speed <= 0.0: return
	# Reserve the longer stride for the right, then close through to the left.
	var running_left := (left_foot_start-start).dot(heading)
	var width := (right_plant-start).dot(heading.cross(Vector3.UP))
	var lateral := heading.cross(Vector3.UP)*width
	var right_step := 0.80
	var left_step := 0.42
	# Shorten the plant if the set leaves too little time for two full strides.
	var fit_time := clampf((entry_speed*load_duration()-running_left+0.16)/right_step,0.20,1.0)
	var timed_fit := lerpf(fit_time,1.0,smoothstep(0.16,0.25,load_duration()))
	right_step *= timed_fit
	left_step *= timed_fit
	if heading.z > 0.0:
		var available := (minf(front_limit,plant_limit)-start.z-absf(lateral.z))/heading.z-running_left
		var fit := clampf(available/(right_step+left_step),0.0,1.0)
		right_step *= fit
		left_step *= fit
	if contact_target.is_finite():
		var runway := (contact_target-start).dot(heading)
		var plant_room := maxf(0.,runway-.08-running_left)
		var fit := minf(1.,plant_room/maxf(.001,right_step+left_step))
		right_step *= fit
		left_step *= fit
	var right_distance := running_left+right_step
	var left_distance := right_distance+left_step
	right_plant = start+heading*right_distance+lateral
	left_plant = start+heading*left_distance-lateral
	right_plant.y = plant_ground
	left_plant.y = plant_ground
	var ground_advance := maxf(0.0,right_distance-0.16-stride)
	stride += ground_advance
	incoming_plant_speed = minf(entry_speed,3.0*stride/load_duration())
	approach_lunge = approach_lunge.move_toward(Vector3.ZERO,ground_advance*(1.0+AIR_TRAVEL_FRACTION))
	if broad_contact_time>0.: reserve_spike_carry(flight_duration(assisted_height*takeoff_effectiveness,true))

func fit_spike_carry(contact_target: Vector3, contact_air_time: float, close_shortfall := false) -> void:
	var duration := flight_duration(assisted_height*takeoff_effectiveness,true)
	var time := clampf(contact_air_time+.06,0.,duration)
	var flight := time/maxf(.001,duration)
	var ground := stride+(entry_distance+lead_distance if incoming_plant_speed<=0. else 0.)
	var runway := (contact_target-start).dot(heading)
	var available := maxf(0.,runway+.08-ground-stride*AIR_TRAVEL_FRACTION*flight)
	var glide := attack_glide*(air_glide_fraction(time)+AIR_TRAVEL_FRACTION*flight)
	var lunge := maxf(0.,approach_lunge.dot(heading))*smoothstep(0.,air_glide_duration,time)
	var fit := minf(1.,available/maxf(.001,glide+lunge))
	attack_glide *= fit
	approach_lunge -= heading*maxf(0.,approach_lunge.dot(heading))*(1.-fit)

	if close_shortfall:
		# Set the broad-jump direction at plant time, before airborne steering.
		var age := clampf(contact_air_time,0.,duration)
		var weight := smoothstep(0.,air_glide_duration,age)
		var span := air_glide_fraction(age)+AIR_TRAVEL_FRACTION*age/duration
		var predicted := start+heading*(ground+stride*AIR_TRAVEL_FRACTION*age/duration+attack_glide*span)+approach_lunge*weight
		var correction := (contact_target-predicted).slide(Vector3.UP)
		if correction.length()>.12 and weight>.1:
			approach_lunge+=(correction-correction.normalized()*.12).limit_length(.28)/weight

func fit_back_row_contact(contact_target: Vector3, contact_air_time: float) -> void:
	var duration := flight_duration(assisted_height*takeoff_effectiveness,true)
	var contact_age := clampf(contact_air_time,0.,duration)
	var fraction := contact_age/maxf(.001,duration)
	var ground_distance := stride+(entry_distance+lead_distance if incoming_plant_speed<=0. else 0.)
	var takeoff := start+heading*ground_distance-Vector3.BACK*broad_backshift
	# The plant and the planned body path must obey the same attack-line clearance.
	var latest_ground := minf(plant_limit,front_limit)-.015
	if takeoff.z>latest_ground:
		var retreat := takeoff.z-latest_ground
		broad_backshift+=retreat
		right_plant.z-=retreat
		left_plant.z-=retreat
		takeoff.z=latest_ground
	if broad_contact_time<=.18: broad_contact_time=maxf(.20,contact_age)
	var lunge_weight := smoothstep(0.,air_glide_duration,contact_age)
	var glide := attack_glide*(air_glide_fraction(contact_age)+AIR_TRAVEL_FRACTION*fraction)
	var forward_shift := broad_backshift*smoothstep(0.,broad_contact_time*.90,contact_age)
	var predicted := takeoff+heading*(stride*AIR_TRAVEL_FRACTION*fraction+glide)+approach_lunge*lunge_weight+Vector3.BACK*forward_shift
	var error := (contact_target-predicted).slide(Vector3.UP)
	approach_lunge+=error.limit_length(.45)/maxf(.30,lunge_weight)

func air_glide_fraction(age: float) -> float:
	var fade := clampf((age-.46)/.20,0.,1.)
	return (minf(age,.46)+.20*(fade-fade**3+.5*fade**4))/.46

func begin_set_jump(actor: Node3D, load: float, jump_height := 0.56) -> void:
	if active: return
	# A staggered entry uses the leading foot for takeoff. A level stance loads both.
	var rig: Skeleton3D = actor.skeleton
	var left := rig.to_global(rig.get_bone_global_pose(rig.find_bone("foot_l")).origin)
	var right := rig.to_global(rig.get_bone_global_pose(rig.find_bone("foot_r")).origin)
	var stagger := (left-right).dot(actor.global_basis.z.normalized())
	begin(actor,Vector2.ZERO,Vector3.INF,APPROACH_LOAD_TIME,jump_height,2,false,1.0,true)
	if absf(stagger)>.16: set_free_foot = "r" if stagger>0. else "l"
	standing_load_time = load
	stride = 0.0

func guide_set_jump(displacement: Vector3, contact_age: float) -> void:
	if not active or not setting_jump or elapsed>load_duration(): return
	approach_lunge=displacement.slide(Vector3.UP).limit_length(maxf(0.,contact_age)*3.4)
	air_glide_duration=maxf(.12,contact_age)

func release() -> void:
	held = false

func spike_power_factor() -> float:
	# Use the run into the plant and the ground distance covered by the approach.
	var ground_distance := entry_distance+lead_distance+stride*(1.-AIR_TRAVEL_FRACTION)
	var approach_speed := maxf(attack_entry_speed,ground_distance/maxf(.01,load_duration()))
	var drive := smoothstep(.8,3.5,approach_speed)
	var lift := clampf(sqrt(maxf(0.,height)/1.27),0.,1.)
	return (1.+.12*drive)*(.98+.02*lift)

func remaining_spike_carry(seconds:float) -> float:
	if broad_backshift<=0.: return 0.
	var age := maxf(0.,elapsed-load_duration())
	return broad_backshift*(smoothstep(0.,broad_contact_time*.90,age+seconds)-smoothstep(0.,broad_contact_time*.90,age))

func projected_air_carry(seconds:float) -> Vector3:
	var age:=clampf(elapsed-load_duration(),0.,air_time)
	var end:=minf(air_time,age+maxf(0.,seconds))
	var duration:=end-age
	var flight_fraction:=duration/maxf(.001,air_time)
	var glide_fraction:=air_glide_fraction(end)-air_glide_fraction(age)
	var lunge_fraction:=smoothstep(0.,air_glide_duration,end)-smoothstep(0.,air_glide_duration,age)
	return (carry_velocity+air_velocity)*duration \
		+heading*(stride*AIR_TRAVEL_FRACTION*flight_fraction+attack_glide*(glide_fraction+AIR_TRAVEL_FRACTION*flight_fraction)) \
		+approach_lunge*lunge_fraction+Vector3.BACK*remaining_spike_carry(duration)

func horizontal_velocity() -> Vector3:
	return carry_velocity+air_velocity+heading*(stride*AIR_TRAVEL_FRACTION/air_time+attack_glide*glide_speed())

func glide_speed() -> float:
	return (1.0-smoothstep(0.46,0.66,elapsed-load_duration()))/0.46

func load_duration() -> float:
	return assisted_load_time+lead_time if approach_plant else standing_load_time

static func approach_recovery(actor: Node3D, distance: float) -> float:
	var speed := clampf(float(actor.effective_rating("Speed"))*.01,0.,1.)
	return smoothstep(1.85,3.35,distance)*lerpf(.20,1.,speed)

func flight_duration(jump_height: float, assisted: bool) -> float:
	return FULL_AIR_TIME*sqrt(jump_height*COURT_VERTICAL_SCALE/FULL_HEIGHT)*(1.09 if assisted else 1.0)

func step(actor: Node3D, delta: float, input: Vector2) -> void:
	var load_time := load_duration()
	if elapsed < load_time:
		if held: hold_time += minf(delta,load_time-elapsed)
		height = assisted_height if assisted_height > 0.0 else lerpf(TAP_HEIGHT,max_height,clampf(hold_time/LOAD_TIME,0.0,1.0))
		height*=takeoff_effectiveness
		air_time = maxf(.001,flight_duration(height,assisted_height > 0.0))
	var previous_flight := clampf(elapsed-load_time,0.0,air_time)
	elapsed += delta
	var air_delta := clampf(elapsed-load_time,0.0,air_time)-previous_flight
	if air_delta > 0.0:
		var steering := Vector3(-input.x,0.0,input.y).limit_length()*AIR_STEER_SPEED
		air_velocity = air_velocity.move_toward(steering,AIR_STEER_ACCELERATION*air_delta)
		air_offset += (carry_velocity+air_velocity)*air_delta
	var flight := clampf((elapsed-load_time)/air_time,0.0,1.0)
	var pose_time := minf(maxf(0.0,elapsed-lead_time),load_time-lead_time)*LOAD_TIME/(load_time-lead_time)+maxf(0.0,elapsed-load_time)
	var first := smoothstep(0.015,0.12,pose_time)
	var second := smoothstep(0.12,0.225,pose_time)
	if lead_time > 0.0:
		first = smoothstep(0.045,0.135,pose_time)
		second = smoothstep(0.135,0.21,pose_time)
	var lead_age := elapsed-entry_time
	var lead_progress := smoothstep(0.0,lead_step_duration,lead_age) if lead_time > 0.0 else 0.0
	var entry_progress := smoothstep(0.0,entry_time,elapsed) if entry_time > 0.0 else 0.0
	var distance := entry_distance*entry_progress+lead_distance*lead_progress+stride*(0.34*first+0.66*second+AIR_TRAVEL_FRACTION*flight)
	var transfer_hop := 0.0
	if lead_time > 0.0:
		transfer_hop = 0.05*smoothstep(lead_step_duration*0.82,lead_step_duration,lead_age)*(1.0-smoothstep(0.0,0.135,pose_time))
	if not plant_legs.is_empty() and lead_time > 0.0:
		if attack_arm_lift and entry_time==0.:
			# Bound off the lead left foot and descend into the right plant.
			var push_off := lead_foot_release()
			var landing := lead_time+(load_time-lead_time)*.53
			var progress := clampf((elapsed-push_off)/(landing-push_off),0.,1.)
			transfer_hop = .045*pow(sin(PI*progress),2.)
		else:
			transfer_hop *= .30
		# Carry momentum between the lead step and the final plant.
		var ground_distance := entry_distance+lead_distance+stride
		var stepped_distance := distance-stride*AIR_TRAVEL_FRACTION*flight
		var continuous_distance := ground_distance*smoothstep(0.0,load_time,elapsed)
		distance += (continuous_distance-stepped_distance)*0.32
	if incoming_plant_speed > 0.0:
		var progress := clampf(elapsed/load_time,0.0,1.0)
		var plant_distance := stride*smoothstep(0.0,1.0,progress)
		plant_distance += incoming_plant_speed*load_time*progress*(1.0-progress)**2
		distance = plant_distance+stride*AIR_TRAVEL_FRACTION*flight
	var base := start+heading*distance+Vector3.UP*(4.0*height*COURT_VERTICAL_SCALE*flight*(1.0-flight)+transfer_hop)
	if lead_time>0.:
		base += (lead_heading-heading)*lead_distance*lead_progress*(1.-smoothstep(lead_time,load_time,elapsed))
	var lunge := approach_lunge*smoothstep(0.0,air_glide_duration,elapsed-load_time)
	# Carry part of the approach stride through the air and ease it out after the strike.
	var air_age := maxf(0.0,elapsed-load_time)
	var glide := heading*attack_glide*(air_glide_fraction(air_age)+AIR_TRAVEL_FRACTION*flight)
	var position := base+air_offset+lunge+glide
	if broad_backshift>0.:
		if air_age>0.:
			position.z-=broad_backshift*(1.-smoothstep(0.,broad_contact_time*.90,air_age))
		else:
			position.z-=broad_backshift*smoothstep(0.,load_time,elapsed)
	if air_delta<=0. and elapsed<=load_time: position.z=minf(position.z,plant_limit)
	actor.position = Court.clamp_setter(position,front_limit,back_limit)
	if air_delta > 0.0: air_offset += actor.position-position
	actor.animator.advance(delta)
	var landing := elapsed-load_time-air_time
	if landing >= LAND_TIME:
		active = false
		return
	var lead_load := 0.70*smoothstep(0.0,lead_step_duration*0.78,lead_age) if lead_time > 0.0 else 0.0
	var load_in := lerpf(lead_load,1.0,smoothstep(0.035 if lead_time > 0.0 else 0.02,0.12 if lead_time > 0.0 else 0.19,pose_time))
	var entry_load := run_entry_load(pose_time)
	var load := maxf(load_in,entry_load*0.66)*(1.0-smoothstep(0.19,LOAD_TIME+0.055,pose_time))
	var impact := smoothstep(-0.025,0.04,landing)*(1.0-smoothstep(0.04,LAND_TIME,landing))
	var knee_impact := impact
	if not plant_legs.is_empty():
		knee_impact = smoothstep(-0.065,0.065,landing)*(1.0-smoothstep(0.065,LAND_TIME,landing))
	var arm_drive := smoothstep(0.17,0.37,pose_time)*(1.0-smoothstep(LOAD_TIME+air_time*0.56,LOAD_TIME+air_time*0.93,pose_time))
	pose_jump(actor,first,second,load,impact,arm_drive,pose_time,flight,load_in,transfer_hop,knee_impact)

func run_entry_load(pose_time: float) -> float:
	if incoming_plant_speed <= 0.0: return 0.0
	return smoothstep(0.0,0.075,pose_time)*(1.0-smoothstep(0.095,0.17,pose_time))

func lead_foot_release() -> float:
	return lead_time+(load_duration()-lead_time)*.08

func attack_plant_foot(side: String) -> Vector3:
	var left := side == "l"
	var from: Vector3 = plant_legs[side].origin
	var to := left_plant if left else right_plant
	var end := load_duration()
	var start_step := lead_time*0.48 if not left else lead_time*0.92
	var end_step := lead_time+(end-lead_time)*(0.53 if not left else 0.96)
	if incoming_plant_speed > 0.0:
		if left: start_step = end*0.36
		end_step = end*(0.91 if left else 0.65)
	if (left and lead_time > 0.0) or (not left and entry_time > 0.0):
		var early_start := entry_time*0.70 if left else 0.0
		var early_end := lead_time*0.86 if left else entry_time*0.88
		if left and attack_arm_lift and entry_time==0.:
			early_end=lead_time*.48
			start_step=lead_foot_release()
		var early := smoothstep(early_start,early_end,elapsed)
		var step_end := from+heading*entry_distance
		if left: step_end += lead_heading*lead_distance
		step_end.y = plant_ground
		from = from.lerp(step_end,early)+Vector3.UP*(0.09*pow(sin(PI*early),2.0))
	var step := smoothstep(start_step,end_step,elapsed)
	return from.lerp(to,step)+Vector3.UP*((0.095 if left else 0.075)*pow(sin(PI*step),2.0))

func pose_jump(actor: Node3D, first: float, second: float, load: float, impact: float, arm_drive: float, pose_time: float, flight: float, load_in: float, transfer_hop: float, knee_impact: float) -> void:
	var rig: Skeleton3D = actor.skeleton
	var author: RefCounted = actor.get_pose_author()
	var pose: Array = []
	for bone in rig.get_bone_count(): pose.append(rig.get_bone_pose(bone))
	var original := pose.duplicate()
	var pelvis := rig.find_bone("pelvis")
	var parent := rig.get_bone_parent(pelvis)
	var hips: Transform3D = author.world_pose(pose,parent)
	var scale_: float = rig.global_basis.y.length()
	var lead_age := elapsed-entry_time
	var backswing_peak := 0.
	if attack_arm_lift and approach_plant and lead_time>0.:
		# Load over the long right step, then unfold through the closing left plant.
		var plant_phase := (elapsed-lead_time)/(load_duration()-lead_time)
		backswing_peak = smoothstep(.035,.53,plant_phase)*(1.-smoothstep(.53,1.,plant_phase))
		author.rotate_world(pose,"spine_01",Vector3.RIGHT,deg_to_rad(10.)*backswing_peak)
		author.rotate_world(pose,"spine_02",Vector3.RIGHT,deg_to_rad(6.)*backswing_peak)
	var lead_plant_load := 0.0
	if lead_time > 0.0:
		lead_plant_load = smoothstep(lead_step_duration*0.38,lead_step_duration*0.82,lead_age)*(1.0-smoothstep(0.0,0.135,pose_time))
	var load_phase := clampf(elapsed/maxf(.001,load_duration()),0.,1.)
	var plant_depth := attack_plant_depth*smoothstep(.18,.50,load_phase)*(1.-smoothstep(.69,1.,load_phase)) if approach_plant and not setting_jump else 0.
	pose[pelvis].origin -= hips.basis.inverse()*Vector3.UP*(0.15*load+0.14*impact+0.035*lead_plant_load+plant_depth)/scale_
	author.rotate_world(pose,"spine_02",Vector3.RIGHT,(0.16+load_bend_extra)*load+0.13*impact-0.22*arm_drive)
	if approach_plant and not setting_jump:
		var penultimate_plant := 0.135 if lead_time > 0.0 else 0.105
		var rise := 0.0
		if entry_time > 0.0:
			rise = 0.58*smoothstep(0.045,penultimate_plant,pose_time)
		rise = lerpf(rise,1.0,smoothstep(penultimate_plant,LOAD_TIME,pose_time))
		var upright := rise*(1.0-smoothstep(LOAD_TIME,LOAD_TIME+0.12,pose_time))
		# Start unfolding during the penultimate step and finish over the push-off.
		upright = lerpf(upright,smoothstep(0.07,LOAD_TIME+0.055,pose_time)*(1.0-smoothstep(LOAD_TIME+0.055,LOAD_TIME+0.15,pose_time)),0.75)
		var torso: Vector3 = author.point(pose,"neck_01")-author.point(pose,"spine_02")
		var pitch := atan2(torso.z,torso.y)
		author.rotate_world(pose,"spine_02",Vector3.RIGHT,(-deg_to_rad(5.0)-pitch)*upright)
	var body_entry := 1.0-smoothstep(0.0,0.14,elapsed)
	if body_entry > 0.0:
		for bone in entry_body_pose:
			pose[bone] = pose[bone].interpolate_with(entry_body_pose[bone],body_entry)
	if approach_plant and attack_arm_lift and not setting_jump and elapsed<=load_duration():
		# Limit the combined run-in, inherited reception pose and plant lean.
		var trunk: Vector3=author.point(pose,"neck_01")-author.point(pose,"pelvis")
		var excess:=atan2(trunk.z,trunk.y)-deg_to_rad(18.+8.*backswing_peak)
		if excess>0.:
			author.rotate_world(pose,"pelvis",Vector3.RIGHT,-excess)
	var travel := actor.basis.inverse()*heading*stride/scale_
	if actor.mirror_animation: travel.x = -travel.x
	var stagger := 0.34*(first-second)
	var tuck := sin(PI*flight)
	var leg_pose := pose
	if not plant_legs.is_empty():
		# Absorb the landing over more frames while keeping the torso and arm tracks intact.
		leg_pose = pose.duplicate()
		leg_pose[pelvis].origin -= hips.basis.inverse()*Vector3.UP*(0.14*(knee_impact-impact))/scale_
	for side in ["l","r"]:
		var left: bool = side == "l"
		var foot: String = "foot_"+side
		var foot_pose: Transform3D = author.world_pose(original,rig.find_bone(foot))
		var lift := sin(PI*first) if left else sin(PI*second)
		var target := foot_pose.origin+travel*stagger*(1.0 if left else -1.0)+Vector3.UP*(0.085*lift+0.07*tuck)
		if side==set_free_foot:
			var drive := smoothstep(0.,LOAD_TIME,pose_time)*(1.-smoothstep(.05,.32,flight))
			target += Vector3(0.,.17,.09)*drive
		if not plant_legs.is_empty() and pose_time < LOAD_TIME+0.14:
			var takeoff := smoothstep(LOAD_TIME,LOAD_TIME+0.14,pose_time)
			var planted := attack_plant_foot(side)
			if attack_arm_lift and entry_time==0. and elapsed<load_duration(): planted.y+=transfer_hop
			# Once airborne, carry the feet up with the body before folding the knees.
			planted.y += maxf(0.0,actor.position.y-start.y)*smoothstep(LOAD_TIME-0.04,LOAD_TIME+0.035,pose_time)
			target = rig.to_local(actor.get_parent_node_3d().to_global(planted)).lerp(target,takeoff)
			var entry_basis: Basis = plant_legs[side].basis
			var entry_world := actor.get_parent_node_3d().global_basis*entry_basis
			var entry_local := (rig.global_basis.inverse()*entry_world).orthonormalized()
			foot_pose.basis = entry_local.slerp(foot_pose.basis.orthonormalized(),smoothstep(0.0,0.16,elapsed))
		elif approach_plant and pose_time < LOAD_TIME+0.08:
			var step_progress := smoothstep(0.105,0.21,pose_time) if left else smoothstep(0.015,0.105,pose_time)
			if lead_time > 0.0:
				step_progress = smoothstep(0.135,0.21,pose_time) if left else smoothstep(0.045,0.135,pose_time)
			var plant_from := left_foot_start if left else right_foot_start
			if not left and entry_time > 0.0:
				var entry_progress := smoothstep(0.0,entry_time*0.86,elapsed)
				plant_from += heading*(entry_distance+0.07)*entry_progress+Vector3.UP*0.10*sin(PI*entry_progress)
			if left and lead_time > 0.0:
				var lead_progress := smoothstep(0.0,lead_step_duration*0.82,lead_age)
				plant_from += heading*(entry_distance+lead_distance+0.07)*lead_progress+Vector3.UP*0.08*sin(PI*lead_progress)
			var plant_to := left_plant if left else right_plant
			var planted := plant_from.lerp(plant_to,step_progress)
			planted.y += transfer_hop+sin(PI*step_progress)*(0.12 if left else 0.09)
			var release_weight := smoothstep(LOAD_TIME,LOAD_TIME+0.08,pose_time)
			target = rig.to_local(actor.get_parent_node_3d().to_global(planted)).lerp(target,release_weight)
		var pole := Vector3(0.15 if left else -0.15,0.08,1.0) if not plant_legs.is_empty() else Vector3(0.09 if left else -0.09,0.25,1.0)
		if plant_legs.is_empty():
			author.limb(pose,"thigh_"+side,"calf_"+side,foot,target,pole)
		else:
			author.limb(leg_pose,"thigh_"+side,"calf_"+side,foot,target,pole,1.0,162.0,true)
			for joint in ["thigh_"+side,"calf_"+side]:
				var bone := rig.find_bone(joint)
				pose[bone].basis = leg_pose[bone].basis
		author.set_world_basis(pose,foot,foot_pose.basis)
		if setting_jump: continue
		var upper_arm: String = "upperarm_"+side
		var forearm: String = "lowerarm_"+side
		var arm_load := load
		if approach_plant:
			# Carry the plant's backswing into the spike instead of pumping overhead first.
			arm_load = maxf(load_in,run_entry_load(pose_time)*0.58)*(1.0-smoothstep(LOAD_TIME,LOAD_TIME+0.17,pose_time))
		var front_swing := 0.0
		if lead_time > 0.0:
			var sweep_back := smoothstep(0.0,0.12,pose_time)
			front_swing = 0.20*smoothstep(0.0,lead_step_duration*0.72,lead_age)*(1.0-sweep_back)
			arm_load *= sweep_back
			if attack_arm_lift and approach_plant:
				# Start both hands back with the long right step, then drive
				# them forward as the closing left foot accepts weight.
				var plant_phase := (elapsed-lead_time)/(load_duration()-lead_time)
				var sweep := smoothstep(lead_time*.44,lead_time+(load_duration()-lead_time)*.53,elapsed)
				arm_load = sweep*(1.-smoothstep(.66,1.10,plant_phase))
		var jump_drive := arm_drive if not approach_plant or attack_arm_lift else 0.0
		author.rotate_world(pose,upper_arm,Vector3.RIGHT,(1.52+load_arm_extra)*arm_load-front_swing+deg_to_rad(15.)*backswing_peak)
		author.rotate_world(pose,forearm,Vector3.RIGHT,-0.25*jump_drive)
		var shoulder: Vector3 = author.point(pose,upper_arm)
		var elbow: Vector3 = author.point(pose,forearm)
		if approach_plant and arm_load > 0.0:
			var upper_direction := elbow-shoulder
			var tucked_direction := upper_direction
			tucked_direction.x += (1.0 if left else -1.0)*upper_direction.length()*.20*arm_load
			var upper_pose: Transform3D = author.world_pose(pose,rig.find_bone(upper_arm))
			var tuck_rotation := Quaternion(upper_direction.normalized(),tucked_direction.normalized())
			author.set_world_basis(pose,upper_arm,Basis(tuck_rotation)*upper_pose.basis)
			elbow = author.point(pose,forearm)
		var wrist: Vector3 = author.point(pose,"hand_"+side)
		var extension := (0.52+0.20*arm_load if approach_plant else 0.52)*smoothstep(0.02,0.16,(shoulder.z-elbow.z)*scale_)
		if approach_plant:
			extension = maxf(extension,smoothstep(.05,.65,arm_load))
		if extension > 0.0:
			var forearm_pose: Transform3D = author.world_pose(pose,rig.find_bone(forearm))
			var straighten := Quaternion((wrist-elbow).normalized(),(elbow-shoulder).normalized())
			author.set_world_basis(pose,forearm,Basis(Quaternion.IDENTITY.slerp(straighten,extension))*forearm_pose.basis)
		if jump_drive > 0.0:
			var outward := 1.0 if left else -1.0
			var hand: String = "hand_"+side
			var overhead := shoulder+Vector3(-outward*0.065,0.49,0.16)/scale_
			var raised := pose.duplicate()
			author.limb(raised,upper_arm,forearm,hand,overhead,Vector3(outward*0.50,-0.42,0.52),1.0,151.0)
			for joint in [upper_arm,forearm]:
				var bone := rig.find_bone(joint)
				pose[bone].basis = pose[bone].basis.slerp(raised[bone].basis,jump_drive)
			var base: Transform3D = author.world_pose(pose,rig.find_bone(hand))
			var fingers: Vector3 = author.point(pose,"middle_01_"+side)-base.origin
			var across: Vector3 = author.point(pose,"index_01_"+side)-author.point(pose,"pinky_01_"+side)
			var hand_orientation := HandPose.hand_basis(Vector3(-outward*0.24,0.85,0.34),Vector3(-outward*0.72,-0.24,-0.52))
			var rotation := hand_orientation*HandPose.hand_basis(fingers,across).inverse()
			author.set_world_basis(pose,hand,Basis(Quaternion.IDENTITY.slerp(rotation.get_rotation_quaternion(),jump_drive*0.75))*base.basis)
		# Advance the original front arc without compressing its key intervals.
		if attack_arm_lift and approach_plant:
			var plant := load_duration()-lead_time
			var advance := minf(.065,plant*.18)
			var front_phase := inverse_lerp(plant*.38,plant+.065,elapsed-lead_time+advance)
			var blend := smoothstep(0.,.17,front_phase)*(1.-smoothstep(1.,1.35,front_phase))
			if blend>0.:
				var pitch := preload("res://scripts/spike_arm_swing.gd").front_lift_pitch(front_phase*18.)
				var length := shoulder.distance_to(elbow)+elbow.distance_to(wrist)
				var outward := 1. if left else -1.
				var arc := Vector3(outward*.10,sin(pitch),cos(pitch)).normalized()
				var goal := shoulder+arc*length*.94
				author.limb(pose,upper_arm,forearm,"hand_"+side,goal,Vector3(outward,-.15,.35),blend,158.,true)
	if lead_time > 0.0 and lead_arm_clip != null and lead_age >= 0.0 and elapsed < lead_time+0.10:
		var track := lead_arm_clip.find_track(^"Armature/Skeleton3D:upperarm_r",Animation.TYPE_ROTATION_3D)
		if track >= 0:
			var bone := rig.find_bone("upperarm_r")
			var clip_time := minf(lead_age/lead_step_duration,1.0)*lead_arm_clip.length
			var edited := lead_arm_clip.rotation_track_interpolate(track,clip_time)
			var blend := smoothstep(0.0,0.035,lead_age)*(1.0-smoothstep(lead_time,lead_time+0.10,elapsed))
			pose[bone].basis = Basis(pose[bone].basis.get_rotation_quaternion().slerp(edited,blend))
	if attack_arm_lift and approach_plant and lead_time>0. and entry_time==0. and elapsed<lead_time:
		var phase := elapsed/lead_time
		var gather := smoothstep(0.,.50,phase)*(1.-smoothstep(.55,1.,phase))
		var center: Vector3 = author.point(pose,"spine_02")
		for side in ["l","r"]:
			var hand := "hand_"+str(side)
			var wrist: Vector3 = author.point(pose,hand)
			var goal := wrist+Vector3(0.,.035,.095)/scale_
			goal.x = lerpf(wrist.x,center.x,.32)
			var elbow_axis: Vector3 = author.point(pose,"lowerarm_"+side)-author.point(pose,"upperarm_"+side)
			author.limb(pose,"upperarm_"+side,"lowerarm_"+side,hand,goal,elbow_axis.normalized(),gather)
	rig.set_bone_pose_position(pelvis,pose[pelvis].origin)
	var entry := 1.0-smoothstep(0.0,0.085,elapsed)
	for bone in rig.get_bone_count():
		var rotation: Quaternion = pose[bone].basis.get_rotation_quaternion()
		if entry > 0.0 and entry_leg_rotations.has(bone):
			rotation = rotation.slerp(entry_leg_rotations[bone],entry)
		rig.set_bone_pose_rotation(bone,rotation)
