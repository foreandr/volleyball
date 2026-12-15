extends "res://scripts/setting_drill.gd"

const SpikeSpin = preload("res://scripts/spike_spin.gd")
const CourtDimensions = preload("res://scripts/court_dimensions.gd")

const PromptControls = preload("res://scripts/xbox_controls.gd")

signal shot_sequence_changed(playing: bool)

const Court = preload("res://scripts/preview_court.gd")
const AnimationCatalog = preload("res://scripts/volleyball_animations.gd")
const SpikeArm = preload("res://scripts/spike_arm_swing.gd")
const HandPose = preload("res://scripts/hand_setting_pose.gd")
const Footwork = preload("res://scripts/directional_footwork.gd")
const PIN := Vector3(3.55,0.065,3.35)
const ATTACK_FRONT_LIMIT := 3.55
const APPROACH_MIN_PLANT_TIME := 0.20
const APPROACH_SET_TURN_RATE := 3.1
const APPROACH_START := Vector3(3.10,0.04,-0.05)
const APPROACH_RADII := [1.15,1.8,2.5]
const RECEIVE_START := Vector3(3.05,0.04,-3.10)
const ATTACK_SERVE_SOURCE := Vector3(3.05,2.8,8.5)
const CPU_HOME := Vector3(-0.55,0.04,3.10)
const RALLY_SET_ZONES := 7
const RALLY_SET_NET_CLEARANCE := 0.3048
const RALLY_SET_CONTACT_HEIGHT := 3.40
const PIN_HEIGHT := 2.75
const SET_APEX := 5.0
const SET_TOPSPIN_RPS := 2.2
const LOW_BOW_FRAME := 1.0/30.0

enum Stage { SERVE, PASS, SET, HIT, MISS, SHANK, APPROACH_RETURN }
const SWING_CHARGE_TIME := 0.65
const SWING_REACH := 1.55
const SWING_CONTACT_HEIGHT := 2.22
const PALM_RADIUS := 0.065
const ASSISTED_PALM_RADIUS := 0.24
const SWING_FOLLOW_TIME := 0.49
const CONTACT_FORWARD_SPACE := 0.66
const DEFAULT_BOUNCINESS := 2.25
const DEFAULT_BACKSWING_BEND := 85.0
const DEFAULT_BACKSWING_REACH := 0.48
const SEQUENCE_SET_X := [3.55,0.0,-3.55]
const SEQUENCE_SHOT_X := [
	[3.55,0.0,-3.55],
	[2.0,0.0,-3.55],
	[-3.55,0.0,3.55],
]
const SHOT_AIM_HALF_WIDTH := 7.5
const SHOT_AIM_NEAR := 4.3
const SHOT_AIM_FAR := 16.0
var stage := Stage.SERVE
var swing_practice := true
var approach_practice := false
var takeoff_yaw := 0.0
var approach_jump_queued := false
var approach_steps := 2
var approach_from_sprint := false
var approach_space_held := false
var approach_intercept := Vector3.INF
var approach_start := APPROACH_START
var rally_set_index := -1
var rally_set_target := PIN
var rally_set_call: Label
var approach_set_target := PIN
var approach_set_apex := SET_APEX
var approach_setup_drag := ""
var approach_rings: Node3D
var approach_pressed_at := -INF
var approach_released_at := INF
var approach_set_touched_at := INF
var approach_expected_hit_at := INF
var approach_run_speed := 0.0
var shot_sequence_index := -1
var manual_shot_aim := Vector3.ZERO
var practice_takeoff := PIN+Vector3(-0.70,RECEIVE_START.y-PIN.y,-0.98)
var practice_set_target := PIN
var practice_setup_path := "user://attack_practice.cfg"
var torso_rotation_scale := 2.0
var leg_kickback_scale := 2.0
var leg_rotation_scale := 1.0
var air_turn_speed := 135.0
var draw_delay := SpikeArm.DEFAULT_DRAW_DELAY
var elbow_clearance := SpikeArm.DEFAULT_ELBOW_CLEARANCE
var two_step_tilt := 40.0
var force_contact_tilt := false
var torso_forward_bias_degrees := 0.0
var lift_lean_back_degrees := 0.0
var backswing_bend := DEFAULT_BACKSWING_BEND
var backswing_reach := DEFAULT_BACKSWING_REACH
var stage_start := 0.0
var serve_target: Vector3
var serve_origin := ATTACK_SERVE_SOURCE
var pass_origin: Vector3
var pass_motion: Vector3
var cpu_contact_time := 0.0
var cpu_contact_point: Vector3
var cpu_stand: Vector3
var cpu_set: MeshInstance3D
var cpu_set_style := 0
var active_cpu_set_style := 0
var cpu_feet: RefCounted
var pin_arrival := 0.0
var flight_end := 0.0
var swing_started := -INF
var swing_charge_started := -INF
var swing_released := -INF
var swing_drive_started := -INF
var swing_drive_duration := 0.15
const StrikePalm = preload("res://scripts/spike_palm_contact.gd")
var previous_hand_sample := {}
var strike_sample := {}
var nearest_swing_palm := INF
var swept_contact_found := false
var previous_palm := Vector3.INF
var swing_hand_speed := 0.0
var swing_impact_speed := 0.0
var swing_aim := Vector3(PIN.x,Flight.FLOOR,9.5)
var swing_contact_aim: Vector3
var swing_finish_pose: Array[Transform3D] = []
var approach_arm_transition: Array[Transform3D] = []
var approach_render_rotations: Array[Quaternion] = []
var approach_entry_yaw := 0.0
const ATTACK_BODY_BONES := ["pelvis","spine_01","spine_02","spine_03","neck_01","head"]
var swing_palm_roll := 0.0
var plant_arm_lift_started := false
const PLANT_ARM_LIFT_TIME := 0.165
var plant_arm_lift_age := 0.30
var swing_contact: Vector3
var swing_contact_extension := 1.0
var swing_power := 0.0
var spike_topspin_rps := 0.0
var selected_spike_spin := SpikeSpin.TOPSPIN
var struck_spike_spin := SpikeSpin.TOPSPIN
var ball_bounciness := DEFAULT_BOUNCINESS
var spike_bounce_speed := 0.0
var swing_net_hit := {}
var dynamic_net: Node3D
var net_audio: AudioStreamPlayer
var spike_audio: AudioStreamPlayer
var floor_audio: AudioStreamPlayer
var ball_audio_muted := false
var net_sound_played := false
var mute_net := false
var swing_target: MeshInstance3D

func _ready() -> void:
	dynamic_net = get_parent().get_node_or_null("VolleyballCourt/DynamicNet")
	net_audio = Net.contact_sound()
	add_child(net_audio)
	spike_audio = create_ball_sound(preload("res://scripts/ball_contact_sounds.gd").SPIKE,-6.0)
	floor_audio = create_ball_sound(preload("res://assets/audio/floor_impacts.tres"),-9.0)
	load_practice_target()
	jump.load_lead_arm_clip()
	build_approach_rings()

func build_approach_rings() -> void:
	approach_rings = Node3D.new()
	add_child(approach_rings)
	approach_rings.hide()
	for i in APPROACH_RADII.size():
		var radius: float = APPROACH_RADII[i]
		var mesh := TorusMesh.new()
		mesh.inner_radius = radius-0.023
		mesh.outer_radius = radius
		mesh.rings = 48
		mesh.ring_segments = 8
		var ring := MeshInstance3D.new()
		ring.mesh = mesh
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = [Color("64edba"),Color("72baff"),Color("8ba1bd")][i]
		ring.material_override = material
		approach_rings.add_child(ring)

func place_approach_setup(point: Vector3, place_set: bool, restart := true) -> void:
	var position := Court.clamp_setter(Vector3(point.x,0.04,point.z),ATTACK_FRONT_LIMIT)
	if place_set:
		approach_set_target = Vector3(position.x,PIN.y,position.z)
		region.position = approach_set_target
		region.show()
	else:
		approach_start = position
		setter.position = position
		approach_rings.position = Vector3(position.x,0.061,position.z)
	if restart: reset_feed()

func create_ball_sound(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player

func set_ball_audio_muted(muted: bool) -> void:
	ball_audio_muted = muted
	if muted:
		spike_audio.stop()
		floor_audio.stop()
		net_audio.stop()

func play_floor_sound(speed: float) -> void:
	if not ball_audio_muted and speed>=preload("res://scripts/gym_physics.gd").HARD_SPIKE_SPEED: floor_audio.play()

func _exit_tree() -> void:
	show_attack_net({},0.0)
	super._exit_tree()

func show_attack_net(hit: Dictionary, elapsed: float) -> void:
	if is_instance_valid(dynamic_net): dynamic_net.sample(hit,elapsed)
	var squeeze := Net.squeeze(hit,elapsed)
	if is_instance_valid(ball):
		ball.scale = Vector3(1.0+0.04*squeeze,1.0+0.04*squeeze,1.0-0.12*squeeze)
	if hit.is_empty() or elapsed < float(hit.time):
		if net_sound_played and is_instance_valid(net_audio): net_audio.stop()
		net_sound_played = false
	elif not mute_net and not net_sound_played and is_instance_valid(net_audio):
		net_sound_played = true
		if not ball_audio_muted: net_audio.play()

func load_practice_target() -> void:
	var config := ConfigFile.new()
	if config.load(practice_setup_path) != OK: return
	var point: Variant = config.get_value("practice","set_target",PIN)
	if point is Vector3 and point.is_finite():
		practice_set_target = clamp_practice_target(point)

func move_practice_target(point: Vector3) -> void:
	practice_set_target = clamp_practice_target(point)
	var config := ConfigFile.new()
	config.set_value("practice","set_target",practice_set_target)
	var error := config.save(practice_setup_path)
	if error != OK: push_warning("Could not save the swing practice target: %s" % error_string(error))

func clamp_practice_target(point: Vector3) -> Vector3:
	return Vector3(clampf(point.x,-CourtDimensions.HALF_WIDTH,CourtDimensions.HALF_WIDTH),PIN.y,clampf(point.z,-5.0,4.0))

func reset_feed() -> void:
	if trace.feed > 0:
		trace.write("feed_end",clock,{"result":status.text,"closest_check":trace.closest_check},true)
	if shot_sequence_index >= 0 and stage in [Stage.HIT,Stage.MISS]:
		shot_sequence_index += 1
		if shot_sequence_index == 9: stop_shot_sequence()
	clock = 0.0
	stage_start = 0.0
	stage = Stage.SERVE
	bump.forearm_setting = false
	if cpu_set == null:
		cpu_set = BumpSetting.new()
		add_child(cpu_set)
		cpu_set.configure(receiver,bump.clip)
		cpu_set.hand_setting = true
		cpu_set.hide()
		cpu_feet = Footwork.new(receiver)
	receiver.animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	receiver.play_action("idle")
	receiver.position = CPU_HOME
	receiver.rotation.y = PI
	cpu_set.reset()
	active_cpu_set_style = 0
	jump.active = false
	approach_jump_queued = false
	approach_steps = 2
	approach_from_sprint = false
	approach_intercept = Vector3.INF
	approach_setup_drag = ""
	approach_rings.visible = uses_assisted_approach()
	approach_pressed_at = -INF
	approach_released_at = INF
	approach_set_touched_at = INF
	approach_expected_hit_at = INF
	approach_run_speed = 0.0
	jump.front_limit = ATTACK_FRONT_LIMIT
	setter.position = RECEIVE_START
	setter.rotation.y = 0.0
	bump.reset()
	bump.green_start = 0.01
	bump.green_end = 0.60
	bump.green_forearm_allowance = 0.30
	bump.green_hand_allowance = 0.45
	bump.show()
	bump.hand_setting = false
	bump.quick_hand_receive = false
	bump.catch_only = false
	bump.destination = Vector2(-0.55,3.0)
	bump.height = 3.8
	ball.position = ATTACK_SERVE_SOURCE
	ball.rotation = Vector3.ZERO
	region.position = PIN
	region.hide()
	if is_instance_valid(rally_set_call): rally_set_call.hide()
	swing_started = -INF
	swing_charge_started = -INF
	swing_released = -INF
	swing_drive_started = -INF
	previous_palm = Vector3.INF
	previous_hand_sample.clear()
	strike_sample.clear()
	nearest_swing_palm=INF
	swept_contact_found=false
	swing_net_hit.clear()
	show_attack_net({},0.0)
	swing_finish_pose.clear()
	approach_arm_transition.clear()
	approach_render_rotations.clear()
	swing_palm_roll = 0.0
	plant_arm_lift_started = false
	if swing_target == null:
		swing_target = region.duplicate()
		add_child(swing_target)
	swing_target.hide()
	timing_cue.hide()
	if swing_practice:
		start_swing_practice()
		return
	if approach_practice:
		stage = Stage.PASS
		bump.hide()
		setter.position = approach_start
		region.position = approach_set_target
		pass_origin = Vector3(-2.0,1.25,-1.0)
		face_receiver(pass_origin-receiver.position,PI)
		cpu_stand = CPU_HOME
		var incoming := (pass_origin-cpu_stand).slide(Vector3.UP).normalized()
		cpu_contact_point = cpu_stand+incoming*HandPose.CONTACT_FORWARD*receiver.scale.z
		cpu_contact_point.y += HandPose.CONTACT_HEIGHT*receiver.scale.y
		cpu_contact_time = 0.90
		pass_motion = (cpu_contact_point-pass_origin)/cpu_contact_time+Vector3.UP*Flight.GRAVITY*cpu_contact_time*0.5
		ball.position = pass_origin
		region.show()
		aim_swing(swing_aim)
		status.text = "Setter receiving pass"
		trace.begin_feed({"mode":"approach_practice","source":pass_origin,"velocity":pass_motion,"pin":approach_set_target,"start":setter.position})
		return
	setter.position = Vector3(randf_range(-3.0,3.0),RECEIVE_START.y,randf_range(-3.7,0.0))
	var offset := Vector2.from_angle(randf_range(0.0,TAU))*randf_range(0.85,1.90)
	serve_target = Vector3(clampf(setter.position.x+offset.x,-4.15,4.15),1.17,clampf(setter.position.z+offset.y,-4.65,1.25))
	serve_velocity = (serve_target-ATTACK_SERVE_SOURCE)/SERVE_TIME+Vector3.UP*Flight.GRAVITY*SERVE_TIME*0.5
	status.text = "Receive  |  Q forearms, I / E hands"
	trace.begin_feed({"mode":"attacking","source":ATTACK_SERVE_SOURCE,"serve_velocity":serve_velocity,"serve_target":serve_target,"receiver_start":setter.position})

func call_rally_set(passer: Vector3) -> void:
	# Number the lanes from left to right as seen from the receiving end.
	var nearest := clampi(roundi(3.0-passer.x*RALLY_SET_ZONES/CourtDimensions.WIDTH),0,RALLY_SET_ZONES-1)
	var candidates: Array[int] = []
	for zone in range(maxi(0,nearest-1),mini(RALLY_SET_ZONES,nearest+2)):
		candidates.append(zone)
	if candidates.size() > 1: candidates.erase(rally_set_index)
	rally_set_index = candidates.pick_random()
	rally_set_target = Vector3(rally_zone_x(rally_set_index),PIN.y,Net.NET_Z-RALLY_SET_NET_CLEARANCE)
	region.position = rally_set_target
	region.show()
	if is_instance_valid(rally_set_call):
		rally_set_call.text = "Setter calls Zone %d" % ((rally_set_index+1)*10)
		rally_set_call.show()
	trace.write("setter_call",clock,{"zone":rally_set_index+1,"target":rally_set_target,"passer":passer},true)

func rally_zone_x(zone: int) -> float:
	return (3-zone)*CourtDimensions.WIDTH/RALLY_SET_ZONES

func toggle_shot_sequence() -> void:
	if shot_sequence_index >= 0:
		stop_shot_sequence()
	else:
		manual_shot_aim = swing_aim
		shot_sequence_index = 0
		shot_sequence_changed.emit(true)
	stage = Stage.SET
	reset_feed()

func stop_shot_sequence() -> void:
	if shot_sequence_index < 0: return
	shot_sequence_index = -1
	aim_swing(manual_shot_aim)
	shot_sequence_changed.emit(false)

func set_swing_practice(enabled: bool, approach := false) -> void:
	stop_shot_sequence()
	approach_space_held = false
	swing_practice = enabled
	approach_practice = approach
	reset_feed()

func start_swing_practice() -> void:
	stage = Stage.SET
	bump.hide()
	var pin := PIN
	var set_target := practice_set_target
	var takeoff := practice_takeoff
	if shot_sequence_index >= 0:
		var lane := floori(shot_sequence_index/3.0)
		pin.x = SEQUENCE_SET_X[lane]
		set_target = pin
		takeoff = pin+Vector3(-0.40,RECEIVE_START.y-PIN.y,-0.83)
		aim_swing(Vector3(SEQUENCE_SHOT_X[lane][shot_sequence_index%3],Flight.FLOOR,9.5))
	setter.position = takeoff
	region.position = set_target
	receiver.rotation.y = atan2(pin.x-CPU_HOME.x,pin.z-CPU_HOME.z)
	var source := to_local(receiver.to_global(Vector3(0.0,HandPose.CONTACT_HEIGHT,HandPose.CONTACT_FORWARD)))
	var velocity := set_toward_pin(source,pin)
	var lead := 0.72
	var preroll := descending_time(source,velocity,PIN_HEIGHT)-lead
	pass_origin = flight_point(source,velocity,preroll)
	pass_motion = velocity+Vector3.DOWN*Flight.GRAVITY*preroll+(set_target-pin)/lead
	jump.begin(setter,Vector2(0.0,0.65))
	jump.approach_lunge = (spike_body_target(set_target)-set_target).limit_length(0.38)
	for frame in range(16): jump.step(setter,1.0/60.0,Vector2.ZERO)
	jump.release()
	setter.rotation.y = incoming_set_heading()
	pin_arrival = lead
	flight_end = Flight.landing_time(pass_origin,pass_motion)
	ball.position = pass_origin
	region.show()
	aim_swing(swing_aim)
	swing_started = clock
	status.text = ""
	trace.begin_feed({"mode":"swing_practice","source":pass_origin,"velocity":pass_motion,"pin":set_target,"takeoff":takeoff})

func set_key() -> int:
	return KEY_Q if stage == Stage.SERVE else KEY_NONE

func can_aim_set() -> bool:
	return stage == Stage.SERVE and not is_finite(bump.touch_time)

func set_pass_aim(point: Vector3) -> void:
	# The landing marker is beyond the setterÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢s overhead interception point.
	bump.destination = Vector2(clampf(point.x,-3.0,3.0),clampf(point.z,0.0,4.5))

func queue_hand_receive() -> void:
	if stage != Stage.SERVE or is_finite(bump.touch_time): return
	if is_finite(bump.pressed_at):
		if bump.hand_setting or is_finite(bump.pose_started_at): return
		bump.reset()
	bump.hand_setting = true
	bump.quick_hand_receive = true
	queue_set()

func receive_cue_time() -> float:
	if not bump.hand_setting: return SERVE_TIME
	var height := RECEIVE_START.y+HandPose.CONTACT_HEIGHT*setter.scale.y+HandPose.CONTACT_RADIUS
	var latest := descending_time(ATTACK_SERVE_SOURCE,serve_velocity,height)
	if not jump.active: return latest
	var earliest := descending_time(ATTACK_SERVE_SOURCE,serve_velocity,height+jump.height)
	if earliest < 0.0: return latest
	var jump_start := clock-stage_start-jump.elapsed
	for iteration in range(10):
		var midpoint := (earliest+latest)*0.5
		var progress := clampf((midpoint-jump_start-jump.load_duration())/jump.air_time,0.0,1.0)
		var hand_height := height+4.0*jump.height*progress*(1.0-progress)
		if flight_point(serve_origin,serve_velocity,midpoint).y > hand_height:
			earliest = midpoint
		else:
			latest = midpoint
	return latest

func incoming_set_heading() -> float:
	var incoming := pass_motion.slide(Vector3.UP)
	return setter.rotation.y if incoming.is_zero_approx() else atan2(-incoming.x,-incoming.z)

func court_facing_weight() -> float:
	if stage == Stage.SET and jump.active: return 0.0
	return 0.5 if stage == Stage.PASS or stage == Stage.SET else 0.0

func aim_swing(point: Vector3) -> void:
	swing_aim = Vector3(clampf(point.x,-SHOT_AIM_HALF_WIDTH,SHOT_AIM_HALF_WIDTH),Flight.FLOOR,clampf(point.z,SHOT_AIM_NEAR,SHOT_AIM_FAR))
	swing_target.position = Vector3(swing_aim.x,0.065,swing_aim.z)
	swing_target.show()

func uses_assisted_approach() -> bool:
	return not swing_practice

func swing_input(pressed: bool) -> void:
	if swing_practice or uses_assisted_approach() or stage != Stage.SET: return
	if not pressed:
		if is_finite(swing_started) and not is_finite(swing_released): swing_released = clock
		return
	if is_finite(swing_started) and not is_finite(swing_released): return
	start_attack_swing()

func capture_approach_arm_pose() -> void:
	var rig: Skeleton3D = setter.skeleton
	approach_arm_transition.clear()
	for bone in rig.get_bone_count(): approach_arm_transition.append(rig.get_bone_pose(bone))

func start_attack_swing() -> void:
	if uses_assisted_approach() and not plant_arm_lift_started: capture_approach_arm_pose()
	swing_started = clock
	swing_charge_started = -INF
	swing_released = -INF
	swing_drive_started = -INF
	previous_palm = Vector3.INF
	previous_hand_sample.clear()
	strike_sample.clear()
	status.text = "Swing queued"
	trace.write("swing_start",clock,{"player":setter.position,"aim":swing_aim},true)

func swing_charge() -> float:
	if uses_assisted_approach():
		return approach_hold_charge(approach_expected_hit_at)
	return clampf((minf(clock,swing_released if is_finite(swing_released) else clock)-swing_charge_started)/(0.48 if swing_practice else SWING_CHARGE_TIME),0.0,1.0)

func approach_hold_charge(contact_clock: float) -> float:
	if not is_finite(approach_pressed_at): return 0.0
	if not is_finite(contact_clock) or not is_finite(approach_set_touched_at): return 0.15
	var window := maxf(0.001,contact_clock-approach_set_touched_at)
	var hold_start := maxf(approach_pressed_at,approach_set_touched_at)
	var hold_end := minf(minf(clock,contact_clock),approach_released_at)
	return lerpf(0.15,1.0,clampf((hold_end-hold_start)/window,0.0,1.0))

func queue_set() -> void:
	if stage != Stage.SERVE: return
	bump.queue_bump(clock-stage_start)
	trace.write("attack_input",clock,{"stage":stage,"technique":"hands" if bump.hand_setting else "forearms","aim":bump.destination,"height":bump.height,"position":setter.position,"ball":ball.position},true)

func setter_is_diving() -> bool:
	if not bump.low_save.active: return false
	if stage == Stage.SERVE: return not bump.low_save.finished(clock-stage_start)
	return stage == Stage.PASS and not bump.low_save.finished(bump.touch_time+clock-stage_start)

func queue_jump(direction: Vector2) -> void:
	if uses_assisted_approach():
		approach_space_held = true
		try_queue_approach(true)
		return
	if jump.active or setter_is_diving() or stage in [Stage.HIT,Stage.SHANK]: return
	begin_attack_jump(direction)

var maximum_approach_steps := 4
var approach_radius_bonus := 0.0
var minimum_serve_plant := 0.0

func try_queue_approach(log_rejection: bool) -> void:
	if stage not in [Stage.PASS,Stage.SET] or is_finite(approach_pressed_at) or setter_is_diving(): return
	if stage == Stage.PASS and not approach_practice and not is_finite(cpu_set.touch_time): return
	var intercept := Vector3.INF
	for tier in mini(APPROACH_RADII.size(),maximum_approach_steps-1):
		intercept = find_approach_intercept(true,tier)
		if intercept.is_finite():
			approach_steps = tier+2
			break
	if not intercept.is_finite():
		if log_rejection:
			status.text = unavailable_approach_status()
			trace.write("approach_rejected",clock,{"target":called_set_target(),"range":APPROACH_RADII.back()+REGION_RADIUS,"reason":status.text},true)
		return
	approach_pressed_at = clock
	approach_jump_queued = true
	trace.write("approach_press",clock,{"stage":stage,"position":setter.position,"intercept":intercept,"steps":approach_steps},true)

func release_approach_jump() -> void:
	approach_space_held = false
	if is_finite(approach_pressed_at) and not is_finite(approach_released_at):
		approach_released_at = clock
		trace.write("approach_release",clock,{"held":clock-approach_pressed_at},true)

func unavailable_approach_status() -> String:
	return "Too late to plant" if find_approach_intercept(false).is_finite() else "Set outside approach reach"

func adaptive_approach_timing() -> bool:
	return false

func approach_reach_height() -> float:
	return INF

func approach_hand_height() -> float:
	return 2.32

func approach_band_shift() -> float:
	return 0.

func find_approach_intercept(respect_timing := true, tier := 2) -> Vector3:
	var origin := pass_origin if stage == Stage.SET else cpu_contact_point
	var velocity := pass_motion if stage == Stage.SET else set_toward_pin(origin,approach_set_target,approach_set_apex)
	if stage == Stage.PASS and is_finite(cpu_set.touch_time):
		origin = cpu_contact_point
		velocity = cpu_set.outgoing
	var apex := origin.y+velocity.y*velocity.y/(2.0*Flight.GRAVITY)
	var reach_height := approach_reach_height()
	# On the descending branch the higher contact always comes first.
	var shift := approach_band_shift()
	var upper := minf(apex-0.06,minf(3.59+shift,reach_height))
	var lower := minf(upper-0.09,minf(3.10+shift,reach_height-0.23))
	var earliest := descending_time(origin,velocity,upper)
	var latest := descending_time(origin,velocity,lower)
	if respect_timing and stage == Stage.SET:
		var minimum_plant := 0.115 if adaptive_approach_timing() else APPROACH_MIN_PLANT_TIME
		var minimum_step := jump.LEAD_STEP_TIME*(0.55 if adaptive_approach_timing() else 1.0)
		earliest = maxf(earliest,clock-stage_start+maxf(minimum_plant,minimum_serve_plant)+0.10+minimum_step*tier)
	if earliest > latest: return Vector3.INF
	for sample in 7:
		var point := flight_point(origin,velocity,lerpf(earliest,latest,sample/6.0))
		if (point-setter.position).slide(Vector3.UP).length() <= APPROACH_RADII[tier]+REGION_RADIUS+approach_radius_bonus: return point
	return Vector3.INF

func queued_approach_input(delta: float, sprint_held := false) -> Vector2:
	approach_run_speed = 0.0
	if stage == Stage.APPROACH_RETURN:
		var offset := (approach_start-setter.position).slide(Vector3.UP)
		approach_run_speed = minf(3.2,offset.length()/delta)
		return Vector2(-offset.x,offset.z).normalized()
	if approach_space_held and not approach_jump_queued and not jump.active: try_queue_approach(false)
	if not approach_jump_queued:
		return Vector2.ZERO if jump.active else trace_input
	if stage == Stage.SET: time_approach_plant(delta)
	if not approach_practice and sprint_held and trace_input.y > 0.3 and not jump.active:
		return trace_input
	return Vector2.ZERO

func time_approach_plant(delta: float) -> void:
	var ball_target := find_approach_intercept(true,approach_steps-2)
	if not ball_target.is_finite(): return
	var toward := (ball_target-setter.position).slide(Vector3.UP)
	var distance_weight := smoothstep(0.15,APPROACH_RADII[0],toward.length())
	var jump_height := approach_jump_height()
	var far_cadence := lerpf(1.,.81,jump.approach_recovery(setter,toward.length()))
	var plant_time := (lerpf(0.30,jump.APPROACH_LOAD_TIME,distance_weight)+0.15)*far_cadence+approach_plant_extension()
	var minimum_plant := APPROACH_MIN_PLANT_TIME
	var lead_time := jump.LEAD_STEP_TIME*(approach_steps-2)
	var air_fraction := 0.54
	var contact_at := approach_contact_time(ball_target,jump_height)
	var air_duration := jump.flight_duration(jump_height*approach_jump_effectiveness(),true)
	if adaptive_approach_timing():
		minimum_plant = 0.115
		var remaining := contact_at-(clock-stage_start)
		var nominal_rise := air_duration*air_fraction
		var ground_budget := remaining-nominal_rise
		var rush := 1.0-smoothstep(minimum_plant+lead_time*0.55,plant_time+lead_time,ground_budget)
		air_fraction = lerpf(0.54,0.43,rush)
	if minimum_serve_plant>0.:
		minimum_plant=maxf(minimum_plant,minimum_serve_plant)
		plant_time=maxf(plant_time,minimum_plant)
	var time_before_lift := contact_at-(clock-stage_start)-air_duration*air_fraction-approach_takeoff_lead()
	if time_before_lift > plant_time+lead_time+delta: return
	var lead_scale := 1.0
	if adaptive_approach_timing():
		lead_scale = lerpf(0.55,1.0,clampf((time_before_lift-minimum_plant)/maxf(.001,lead_time+plant_time-minimum_plant),0.0,1.0))
	lead_time *= lead_scale
	approach_jump_queued = false
	approach_expected_hit_at = stage_start+contact_at
	approach_intercept = flight_point(pass_origin,pass_motion,contact_at)
	var direction := (approach_intercept-setter.position).slide(Vector3.UP).normalized()
	begin_attack_jump(Vector2(-direction.x,direction.z),clampf(time_before_lift-lead_time,minimum_plant,plant_time),jump_height,lead_scale,air_duration*air_fraction+approach_takeoff_lead())

func approach_contact_time(ball_target: Vector3, jump_height: float) -> float:
	var contact_height := minf(ball_target.y,approach_hand_height()+jump_height*0.91)
	return descending_time(pass_origin,pass_motion,contact_height)

func approach_jump_height() -> float:
	return jump.max_height-.2032

func approach_jump_effectiveness() -> float:
	return 1.

func approach_plant_extension() -> float:
	return 0.

func approach_takeoff_lead() -> float:
	return 0.0

func spike_body_target(ball_target: Vector3) -> Vector3:
	var shot := (swing_aim-ball_target).slide(Vector3.UP).normalized()
	return ball_target-shot*CONTACT_FORWARD_SPACE

func begin_attack_jump(direction: Vector2, plant_time := 0.36, jump_height := 0.0, tempo := 1.0, contact_air_time := -1.) -> void:
	takeoff_yaw = setter.rotation.y
	approach_entry_yaw = takeoff_yaw
	var ball_target := Vector3.INF
	if uses_assisted_approach():
		ball_target = spike_body_target(approach_intercept)
		var toward := (ball_target-setter.position).slide(Vector3.UP).normalized()
		direction = Vector2(-toward.x,toward.z)
	jump.begin(setter,direction,ball_target,plant_time,jump_height,approach_steps if uses_assisted_approach() else 2,approach_from_sprint,tempo,false,approach_glide_distance(),contact_air_time)
	trace.write("jump",clock,{"position":setter.position,"direction":jump.heading,"plant_time":jump.load_duration(),"assisted_height":jump_height},true)

func approach_glide_distance() -> float:
	return .38

func approach_heading_yaw() -> float:
	return atan2(jump.heading.x,jump.heading.z)

func step_jump(delta: float) -> void:
	jump.load_bend_extra = deg_to_rad(backswing_bend)*0.36 if uses_assisted_approach() else 0.0
	jump.load_arm_extra = backswing_reach*0.85 if uses_assisted_approach() else 0.0
	if uses_assisted_approach() and jump.active and jump.elapsed < jump.load_duration():
		var yaw := approach_heading_yaw()
		var turn_time := minf(0.22,jump.load_duration())
		setter.rotation.y = lerp_angle(approach_entry_yaw,yaw,smootherstep(0.0,turn_time,jump.elapsed+delta))
		takeoff_yaw = setter.rotation.y
	super.step_jump(delta)
	if stage == Stage.SET and jump.active and sync_approach_arm_lift() and not is_finite(swing_started):
		lift_arms_during_plant()

func plant_lift_window() -> float:
	# A short plant still needs a backswing before the arms travel forward.
	return minf(PLANT_ARM_LIFT_TIME,jump.load_duration()*.60)

func lift_arms_during_plant() -> void:
	var window := plant_lift_window()
	var progress := clampf((jump.elapsed-jump.load_duration()+window)/window,0.0,1.0)
	if progress <= 0.0: return
	if not plant_arm_lift_started:
		capture_approach_arm_pose()
		plant_arm_lift_started = true
	var rig: Skeleton3D = setter.skeleton
	var pose: Array[Transform3D] = []
	for bone in rig.get_bone_count(): pose.append(rig.get_bone_pose(bone))
	var author: RefCounted = setter.get_pose_author()
	apply_launch_back_arch(pose,author,smootherstep(0.12,0.95,progress))
	apply_two_arm_lift(pose,author,0.0,0.0,progress*plant_arm_lift_age)
	approach_render_rotations.clear()
	for bone in rig.get_bone_count():
		var rotation := pose[bone].basis.get_rotation_quaternion()
		approach_render_rotations.append(rotation)
		if rig.get_bone_name(bone) in ["spine_01","spine_02","upperarm_r","lowerarm_r","hand_r","upperarm_l","lowerarm_l","hand_l"]:
			rig.set_bone_pose_rotation(bone,rotation)

func apply_launch_back_arch(pose: Array[Transform3D], author: RefCounted, weight: float) -> void:
	var arch := deg_to_rad(-26.0)*weight
	author.rotate_world(pose,"spine_01",Vector3.RIGHT,arch*0.65)
	author.rotate_world(pose,"spine_02",Vector3.RIGHT,arch*0.35)

func setter_movement_scale() -> float:
	if stage == Stage.SERVE:
		return bump.movement_scale(clock-stage_start,receive_cue_time(),ball.position)
	return 1.0

func advances_receiver_animation() -> bool:
	return true

func step(delta: float) -> void:
	drill_glow.advance(delta)
	if uses_assisted_approach():
		approach_rings.position = Vector3(setter.position.x,0.061,setter.position.z)
	clock += delta
	var time := clock-stage_start
	var previous := maxf(0.0,time-delta)
	restore_torso_lean(receiver)
	if advances_receiver_animation(): receiver.animator.advance(delta)
	apply_torso_lean(receiver)
	match stage:
		Stage.SERVE: play_serve(time,previous,delta)
		Stage.PASS:
			if not approach_practice and not (trace_sprint and trace_input.y > 0.3): follow_receive(time)
			play_cpu_set(time,delta)
		Stage.SHANK:
			follow_receive(time)
			play_shank(time,previous)
		Stage.SET:
			if is_finite(cpu_set.release_time) and not swing_practice:
				if uses_assisted_approach(): face_receiver(called_set_target()-receiver.position,delta*APPROACH_SET_TURN_RATE)
				if active_cpu_set_style == 1:
					cpu_set.follow_forearm(cpu_set.touch_time+time,Vector3.DOWN*5.0)
				else:
					cpu_set.update_hand_push(cpu_set.release_time+time,cpu_set.release_time+time-cpu_set.touch_time)
				if active_cpu_set_style >= 2:
					receiver.position.y = CPU_HOME.y+cpu_jump_set_lift()*(1.0-smoothstep(0.0,0.33,time))
			play_pin_ball(time,previous,delta)
		Stage.HIT: play_spike(time,delta)
		Stage.MISS:
			if time >= (0.26 if swing_practice else 0.85) and (not approach_practice or not jump.active): finish_attack_rep()
		Stage.APPROACH_RETURN:
			if setter.position.distance_to(approach_start) < 0.04: reset_feed()
	if stage == Stage.SERVE or stage == Stage.SET: trace.check_contact(bump.contact_check)
	if clock >= trace.next_sample: trace.sample(clock,trace_snapshot(clock-stage_start))

func trace_snapshot(time: float) -> Dictionary:
	var velocity := Vector3.ZERO
	match stage:
		Stage.SERVE: velocity = serve_velocity+Vector3.DOWN*Flight.GRAVITY*time
		Stage.HIT: velocity = pass_motion+spike_acceleration(swing_contact_aim-pass_origin,struck_spike_spin)*time
		Stage.PASS,Stage.SET,Stage.SHANK: velocity = pass_motion+Vector3.DOWN*Flight.GRAVITY*time
	var platform: Vector3 = bump.platform_center()
	return {
		"stage":stage,"result":status.text,"ball_position":ball.position,"ball_velocity":velocity,
		"player_position":setter.position,"cpu_position":receiver.position,
		"ball_to_player":ball.position.distance_to(setter.position),
		"ball_to_cpu":ball.position.distance_to(receiver.position),
		"ball_to_platform":ball.position.distance_to(platform),
		"contact_check":bump.contact_check,"jumping":jump.active,
		"reach":bump.reach,"reach_step":bump.reach_step,"rear_setup":bump.rear_setup,"reach_progress":bump.reach_progress,
	}

func serve_flight_point(time: float) -> Vector3:
	return flight_point(serve_origin,serve_velocity,time)

func incoming_serve_spin() -> float:
	return 0.0

func play_serve(time: float, previous: float, delta: float) -> void:
	var path := serve_flight_point
	var end := Flight.landing_time(serve_origin,serve_velocity)
	ball.position = path.call(minf(time,end))
	var cue := receive_cue_time()
	timing_cue.update_timing(time,cue,bump.green_start,bump.green_end)
	bump.update_aim()
	var sample_start := maxf(0.0,time-0.001)
	var sample_end := time+0.001
	var incoming_ball: Vector3 = (path.call(sample_end)-path.call(sample_start))/(sample_end-sample_start)
	var awaiting_touch:=not is_finite(bump.touch_time)
	bump.update_attempt(time,previous,end,path,incoming_ball,delta,cue,incoming_serve_spin())
	if awaiting_touch and is_finite(bump.touch_time): drill_glow.touch(setter,"hand" if bump.hand_setting else "forearm")
	if awaiting_touch and is_finite(bump.touch_time) and is_finite(bump.pressed_at):
		var reference:float=bump.touch_time if bump.low_save.active else cue
		var offset:float=bump.pressed_at+lerpf(bump.green_start,bump.green_end,.4)-reference
		ContactTiming.scored("Reception",offset,bump.grade==BallPreview.Grade.PERFECT,true)
	if is_finite(bump.touch_time):
		if bump.hand_setting and not is_finite(bump.release_time):
			ball.position = bump.touch.lerp(bump.platform_center(),smoothstep(0.0,0.05,time-bump.touch_time))
			return
		pass_origin = bump.release_point if bump.hand_setting else bump.touch
		pass_motion = bump.outgoing
		active_cpu_set_style = cpu_set_style
		cpu_contact_time = descending_time(pass_origin,pass_motion,cpu_set_contact_height())
		if cpu_contact_time <= 0.0:
			shank("Pass was too low to set")
			return
		cpu_contact_point = flight_point(pass_origin,pass_motion,cpu_contact_time)
		if cpu_contact_point.z >= 3.75 or (not bump.net_hit.is_empty() and bump.net_hit.time < cpu_contact_time):
			shank("Pass went past the setter")
			return
		bump.hide()
		var incoming := (pass_origin-cpu_contact_point).slide(Vector3.UP).normalized()
		cpu_stand = Court.clamp_setter(Vector3(cpu_contact_point.x,CPU_HOME.y,cpu_contact_point.z)-incoming*HandPose.CONTACT_FORWARD*receiver.scale.z,ATTACK_FRONT_LIMIT)
		stage = Stage.PASS
		stage_start = clock
		call_rally_set(setter.position)
		status.text = PromptControls.hint("Move into approach range","Move into range  |  Hold Space")
		trace.write("player_pass",clock,{"point":pass_origin,"velocity":pass_motion,"cpu_contact":cpu_contact_point,
			"grade":bump.grade,"reach":bump.reach,"contact":bump.contact_check},true)
	elif time >= end:
		miss("Serve missed")

func follow_receive(time: float) -> void:
	if bump.hand_setting: return
	var receive_time: float = bump.touch_time+time
	if setter_is_diving():
		bump.low_save.sample(setter,receive_time,bump.touch_time)
	elif not bump.low_save.active:
		bump.follow_forearm(receive_time,serve_velocity+Vector3.DOWN*Flight.GRAVITY*bump.touch_time)

func shank(message: String, elapsed := 0.0) -> void:
	trace.check_contact(bump.contact_check)
	miss(message)
	stage = Stage.SHANK
	stage_start = clock-elapsed
	bump.hide()

func play_shank(time: float, previous: float) -> void:
	var hit: Dictionary = bump.net_hit
	var end := Flight.landing_time(pass_origin,pass_motion) if hit.is_empty() else float(hit.end_time)
	show_attack_net(hit,time)
	if not hit.is_empty() and time >= hit.time:
		ball.position = Net.after_hit(hit,minf(time,end))
	else:
		ball.position = flight_point(pass_origin,pass_motion,minf(time,end))
	if previous >= end: reset_feed()

func face_receiver(direction: Vector3, max_turn: float) -> void:
	if direction.slide(Vector3.UP).length_squared() > 0.0001:
		var yaw := atan2(direction.x,direction.z)
		receiver.rotation.y = rotate_toward(receiver.rotation.y,yaw,max_turn)

func called_set_target() -> Vector3:
	return approach_set_target if approach_practice else rally_set_target

func cpu_jump_set_lift() -> float:
	return 0.44*preload("res://scripts/setter_jump.gd").COURT_VERTICAL_SCALE

func cpu_jump_set_rise(lead: float) -> float:
	return cpu_jump_set_lift()*(1.0-smoothstep(0.0,0.24,lead))

func cpu_set_contact_height() -> float:
	if active_cpu_set_style == 1: return CPU_HOME.y+1.0
	var height := CPU_HOME.y+HandPose.CONTACT_HEIGHT*receiver.scale.y
	return height+cpu_jump_set_lift() if active_cpu_set_style >= 2 else height

func cpu_set_apex() -> float:
	return approach_set_apex if approach_practice else SET_APEX

func cpu_set_launch(origin: Vector3) -> Vector3:
	return set_toward_pin(origin,called_set_target(),cpu_set_apex(),PIN_HEIGHT if approach_practice else RALLY_SET_CONTACT_HEIGHT)

func released_set_velocity(origin: Vector3) -> Vector3:
	return cpu_set.outgoing if approach_practice else cpu_set_launch(origin)

func set_requested() -> bool:
	return true

func prepare_cpu_set(lead: float) -> void:
	if lead > 0.22: return
	var weight := 1.0-smoothstep(0.0,0.22,lead)
	if active_cpu_set_style == 1: cpu_set.apply_pose(cpu_set.contact_frame,weight)
	else: HandPose.apply(receiver,to_global(cpu_contact_point),weight)

func cpu_set_move_speed(_distance: float) -> float:
	return 3.2

func play_cpu_set(time: float, delta: float) -> void:
	if is_finite(cpu_set.touch_time):
		var push_time: float = time-cpu_set.touch_time
		if uses_assisted_approach():
			var anchor: Vector3 = receiver.to_global(cpu_set.hand_anchor)
			face_receiver(called_set_target()-receiver.position,delta*APPROACH_SET_TURN_RATE)
			cpu_set.hand_anchor = receiver.to_local(anchor)
		if active_cpu_set_style != 1:
			cpu_set.update_hand_push(time,push_time)
			ball.position = cpu_set.platform_center()
		if is_finite(cpu_set.release_time):
			pass_origin = cpu_set.release_point
			pass_motion = released_set_velocity(pass_origin)
			pin_arrival = descending_time(pass_origin,pass_motion,PIN_HEIGHT if approach_practice else RALLY_SET_CONTACT_HEIGHT)
			flight_end = Flight.landing_time(pass_origin,pass_motion)
			stage = Stage.SET
			stage_start = clock
			bump.reset()
			bump.hand_setting = false
			trace.closest_check.clear()
			trace.closest_margin = INF
			status.text = PromptControls.hint("Approach and spike","Hold Space to approach and spike")
			region.show()
			aim_swing(swing_aim)
			trace.write("cpu_set",clock,{"point":pass_origin,"velocity":pass_motion,"pin_arrival":pin_arrival},true)
		return
	ball.position = flight_point(pass_origin,pass_motion,minf(time,cpu_contact_time))
	var remaining := (cpu_stand-receiver.position).slide(Vector3.UP)
	var move_speed := cpu_set_move_speed(remaining.length())
	var running := move_speed > 3.2
	var travel := remaining.limit_length(move_speed*delta)
	receiver.position += travel
	var toward_ball := (ball.position-receiver.position).slide(Vector3.UP)
	if toward_ball.length_squared() < 0.09 and travel.is_zero_approx():
		toward_ball = (pass_origin-cpu_contact_point).slide(Vector3.UP)
	var lead := cpu_contact_time-time
	if running:
		face_receiver(travel,delta*12.0)
		receiver.play_action("run")
	elif uses_assisted_approach() and lead < 0.30:
		var target := called_set_target()-receiver.position
		var preturn := 1.0-smoothstep(0.0,0.30,lead)
		var yaw := lerp_angle(atan2(toward_ball.x,toward_ball.z),atan2(target.x,target.z),preturn*0.28)
		face_receiver(Vector3(sin(yaw),0.0,cos(yaw)),delta*lerpf(9.0,APPROACH_SET_TURN_RATE,preturn))
	else:
		face_receiver(toward_ball,delta*9.0)
	if not running:
		receiver.play_action("idle")
		cpu_feet.step(receiver.basis.inverse()*travel/maxf(delta*move_speed,0.001),delta,1.4,true)
	if active_cpu_set_style >= 2 and set_requested():
		receiver.position.y = CPU_HOME.y+cpu_jump_set_rise(lead)
	if lead <= 0.34 and set_requested():
		if running and lead <= 0.22: receiver.play_action("idle",0.0)
		prepare_cpu_set(lead)
	if time >= cpu_contact_time:
		if (receiver.position-cpu_stand).slide(Vector3.UP).length()>0.60:
			shank("CPU could not reach the pass",time)
			return
		if not set_requested():
			shank("Set missed",time)
			return
		drill_glow.touch(receiver,"forearm" if active_cpu_set_style==1 else "hand")
		cpu_set.height = cpu_set_apex()
		var ideal := cpu_set_launch(cpu_contact_point)
		var target := flight_point(cpu_contact_point,ideal,Flight.landing_time(cpu_contact_point,ideal))
		cpu_set.destination = Vector2(target.x,target.z)
		if active_cpu_set_style == 1:
			cpu_set.touch = cpu_contact_point
			cpu_set.touch_time = time
			cpu_set.release_time = time
			cpu_set.release_point = cpu_contact_point
			cpu_set.outgoing = ideal
		else:
			cpu_set.begin_hand_contact(cpu_contact_point,time)
		if uses_assisted_approach(): approach_set_touched_at = clock

func accepts_swing_contact(_contact:Dictionary) -> bool:
	return true

func airborne_shot_yaw(target:float) -> float:
	return target

func play_pin_ball(time: float, previous: float, delta: float) -> void:
	if uses_assisted_approach() and not is_finite(approach_pressed_at):
		status.text = PromptControls.hint("Charge the spike","Hold Space to charge the spike") if find_approach_intercept().is_finite() else unavailable_approach_status()
	var spin_axis := Vector3.UP.cross(pass_motion).normalized()
	if not spin_axis.is_zero_approx(): ball.rotate(spin_axis,TAU*SET_TOPSPIN_RPS*delta)
	ball.position = flight_point(pass_origin,pass_motion,minf(time,flight_end))
	timing_cue.update_timing(time,pin_arrival,BumpSetting.GREEN_START,BumpSetting.GREEN_END)
	var in_air := jump.active and setter.position.y > jump.start.y+0.02 and (not uses_assisted_approach() or jump.elapsed > jump.load_duration())
	var air_age := maxf(0.0,jump.elapsed-jump.load_duration())
	if uses_assisted_approach() and in_air and not is_finite(swing_started): start_attack_swing()
	if in_air and not swing_practice and not is_finite(swing_started):
		var incoming_yaw := incoming_set_heading()
		if uses_assisted_approach():
			var glance := clampf(angle_difference(takeoff_yaw,incoming_yaw),-deg_to_rad(25.0),deg_to_rad(25.0))
			incoming_yaw = takeoff_yaw+glance
		var turn_rate := 210.0 if uses_assisted_approach() else 360.0
		if uses_assisted_approach():
			setter.rotation.y = rotate_toward(setter.rotation.y,airborne_shot_yaw(incoming_yaw),deg_to_rad(turn_rate)*delta)
		else:
			setter.rotation.y = rotate_toward(setter.rotation.y,incoming_yaw,deg_to_rad(turn_rate)*delta)
	if is_finite(swing_started) and in_air:
		if not is_finite(swing_charge_started): swing_charge_started = clock
		var charge := swing_charge()
		status.text = "Swing power  |  %d%%" % roundi(charge*100.0)
		var airborne := setter.position.y > jump.start.y+0.08
		var duration := lerpf(0.21,0.09,charge)+(0.035 if uses_assisted_approach() else 0.0)
		var predicted := flight_point(pass_origin,pass_motion,minf(time+duration,flight_end))
		var toward_ball := predicted-to_local(setter.global_position)
		if not is_finite(swing_drive_started) and airborne and time >= pin_arrival-drive_lead_time(duration):
			if can_drive_to(toward_ball,duration):
				swing_drive_started = clock
				swing_drive_duration = duration
				swing_hand_speed = 0.0
		var load := smoothstep(0.0,0.26 if uses_assisted_approach() else 0.18,clock-swing_charge_started)
		var set_apex := pass_origin.y+pass_motion.y*pass_motion.y/(2.0*Flight.GRAVITY)
		var estimated_contact := descending_time(pass_origin,pass_motion,minf(PIN_HEIGHT+1.0+approach_band_shift(),set_apex-0.025))
		var draw_reference := estimated_contact-5.0*LOW_BOW_FRAME
		var hold_delay := 0.0 if swing_practice else minf(0.12,0.24-draw_delay)*charge
		var draw_end := draw_reference+draw_delay+hold_delay
		var draw_progress := smoothstep(draw_end-7.0*LOW_BOW_FRAME,draw_end,time)
		# An early draw holds the low chamber until the lift window opens.
		var lift_start := clampf(draw_end-LOW_BOW_FRAME,draw_reference+SpikeArm.DEFAULT_DRAW_DELAY-LOW_BOW_FRAME,estimated_contact-0.04)
		var arm_lift := smoothstep(lift_start,estimated_contact,time)
		if uses_assisted_approach():
			draw_progress = 1.0
			arm_lift = smootherstep(0.08,0.26,clock-swing_started)
		if airborne:
			var expected_contact := flight_point(pass_origin,pass_motion,estimated_contact)
			var shot := swing_aim-expected_contact
			var target_yaw := airborne_shot_yaw(atan2(shot.x,shot.z))
			var turn_weight := airborne_turn_weight(air_age)
			setter.rotation.y = rotate_toward(setter.rotation.y,target_yaw,deg_to_rad(airborne_turn_rate())*turn_weight*delta)
		var drive := clock-swing_drive_started if is_finite(swing_drive_started) else -INF
		var approach_point := flight_point(pass_origin,pass_motion,clampf(maxf(time+0.12,pin_arrival-0.14),0.0,flight_end))
		var drive_phase := clampf(drive/swing_drive_duration,0.0,1.0)
		var extension := smootherstep(0.08,1.0,drive_phase) if uses_assisted_approach() else smoothstep(0.0,1.0,drive_phase*(1.18-0.18*drive_phase))
		if drive < 0.0:
			pose_bow_draw(delta,load,approach_point,0.0,0.0,draw_progress,arm_lift)
		else:
			var follow := smoothstep(swing_drive_duration+0.035,swing_drive_duration+0.16,drive)
			var contact_target := approach_point.lerp(ball.position,smoothstep(0.0,0.50,extension))
			pose_bow_draw(delta,load,contact_target,extension,follow,draw_progress,arm_lift)
		var tracked := keeps_strike_palm_presented()
		var hand := sample_striking_hand() if tracked else {}
		var palm:Vector3 = hand.points[StrikePalm.PALM] if tracked else right_palm()
		if airborne and drive > 0.0 and drive <= swing_drive_duration+0.12 and previous_palm.is_finite():
			swing_impact_speed = palm.distance_to(previous_palm)/maxf(delta,0.001)
			swing_hand_speed = maxf(swing_hand_speed,swing_impact_speed)
			var previous_ball := flight_point(pass_origin,pass_motion,previous)
			var before := previous_ball-previous_palm
			var after := ball.position-palm
			var fraction := hand_contact_fraction(before,after)
			var palm_gap := Geometry3D.get_closest_point_to_segment(Vector3.ZERO,before,after).length()
			nearest_swing_palm=minf(nearest_swing_palm,palm_gap)
			# Give the real palm a chance to meet the ball before accepting an assisted hit.
			var leaving_reach := after.dot(after-before) >= 0.0 or drive+delta > swing_drive_duration+0.12
			if tracked:
				var solid_drive:=use_solid_drive_pad()
				var candidate:=StrikePalm.sweep(previous_hand_sample,hand,previous_ball,ball.position,maxf(delta,.0001),false,-1.,solid_drive)
				strike_sample=candidate
				if track_palm_edges() and candidate.get("part",-1) in [StrikePalm.WRIST,StrikePalm.FINGERTIP]:
					var palm_hit:=StrikePalm.sweep(previous_hand_sample,hand,previous_ball,ball.position,maxf(delta,.0001),true)
					if not palm_hit.is_empty() and accepts_swing_contact(palm_hit): strike_sample=palm_hit
				if not accepts_swing_contact(strike_sample):
					strike_sample=StrikePalm.sweep(previous_hand_sample,hand,previous_ball,ball.position,maxf(delta,.0001),true)
					if not accepts_swing_contact(strike_sample): strike_sample={}
					if strike_sample.is_empty() and leaving_reach and accepts_last_fingertip(candidate): strike_sample=candidate
				fraction=strike_sample.get("fraction",-1.)
			elif uses_assisted_approach() and fraction < 0.0 and leaving_reach:
				fraction = hand_contact_fraction(before,after,spike_assist_radius())
			if fraction >= 0.0:
				swept_contact_found=true
				previous_hand_sample=hand
				var contact_error:=lerpf(previous,time,fraction)-pin_arrival
				ball_contact_offset=contact_error
				if show_contact_timing(): ContactTiming.scored("Attack",contact_error,absf(contact_error)<=.055,true)
				swing_contact_extension = extension
				var contact_charge := approach_hold_charge(clock-(time-previous)*(1.0-fraction)) if uses_assisted_approach() else charge
				hit_spike(contact_charge,previous_ball.lerp(ball.position,fraction),palm_gap)
				return
		previous_hand_sample=hand
		previous_palm = palm
	if time >= flight_end:
		var result := "Spike missed"
		if uses_assisted_approach() and not is_finite(approach_pressed_at):
			result = "Set went untouched"
		miss(result)

func sample_striking_hand() -> Dictionary:
	return StrikePalm.sample(setter.skeleton,self,track_palm_edges())

func use_solid_drive_pad() -> bool:
	return false

func track_palm_edges() -> bool:
	return false

func accepts_last_fingertip(_contact: Dictionary) -> bool:
	return false

var ball_contact_offset := INF

func show_contact_timing() -> bool:
	return true

func smootherstep(start: float, end: float, time: float) -> float:
	var t := clampf((time-start)/(end-start),0.0,1.0)
	return t*t*t*(t*(t*6.0-15.0)+10.0)

func airborne_turn_weight(air_age: float) -> float:
	var turn_weight := smoothstep(0.0,0.12,clock-swing_charge_started)
	if not swing_practice: turn_weight *= smoothstep(0.10,0.22,air_age)
	if uses_front_right_lift(): turn_weight *= smootherstep(0.08,0.28,clock-swing_started)
	return turn_weight

func airborne_turn_rate() -> float:
	return air_turn_speed

func can_drive_to(offset: Vector3,_duration: float) -> bool:
	return offset.slide(Vector3.UP).length()<=SWING_REACH and offset.y<=SWING_CONTACT_HEIGHT

func drive_lead_time(_duration: float) -> float:
	return .46

func right_palm() -> Vector3:
	var rig: Skeleton3D = setter.skeleton
	var wrist := rig.get_bone_global_pose(rig.find_bone("hand_r")).origin
	var knuckle := rig.get_bone_global_pose(rig.find_bone("middle_01_r")).origin
	var index := rig.get_bone_global_pose(rig.find_bone("index_01_r")).origin
	var pinky := rig.get_bone_global_pose(rig.find_bone("pinky_01_r")).origin
	var palm_normal := (knuckle-wrist).cross(pinky-index).normalized()
	return to_local(rig.to_global(wrist.lerp(knuckle,0.75)+palm_normal*0.018))

func hand_contact_fraction(before: Vector3, after: Vector3, palm_radius := PALM_RADIUS) -> float:
	var radius := BallPreview.RADIUS+palm_radius
	var gap := before.length_squared()-radius*radius
	if gap <= 0.0: return 0.0
	var relative := after-before
	var length_squared := relative.length_squared()
	if length_squared <= 0.000001: return -1.0
	var projection := before.dot(relative)
	var discriminant := projection*projection-length_squared*gap
	if discriminant < 0.0: return -1.0
	var entry := (-projection-sqrt(discriminant))/length_squared
	return entry if entry >= 0.0 and entry <= 1.0 else -1.0

func spike_assist_radius() -> float:
	return ASSISTED_PALM_RADIUS

func keeps_strike_palm_presented() -> bool:
	return false

func spike_speed_multiplier() -> float:
	return 1.0

func _input(event:InputEvent) -> void:
	if has_signal("struck") or not is_visible_in_tree() or get_tree().paused or stage!=Stage.SET: return
	var direction := SpikeSpin.input_step(event)
	if direction!=0:
		cycle_spike_spin(direction)
		get_viewport().set_input_as_handled()

func cycle_spike_spin(direction:int) -> void:
	selected_spike_spin=SpikeSpin.cycle(selected_spike_spin,direction)
	status.text="Spike spin · "+SpikeSpin.LABELS[selected_spike_spin]

func spike_spin_for_contact() -> int:
	return selected_spike_spin

func spike_acceleration(direction:Vector3,choice:int) -> Vector3:
	var strength := minf(13.,spike_topspin_rps)*.52
	return Vector3.DOWN*Flight.GRAVITY+SpikeSpin.curve(direction,choice,strength*.65 if choice==SpikeSpin.BACKSPIN else strength)

func strike_angular_velocity(direction:Vector3) -> Vector3:
	return SpikeSpin.rotation_axis(direction,struck_spike_spin)*spike_topspin_rps

func hit_spike(charge: float, point: Vector3, palm_gap := 0.0) -> void:
	if not has_signal("struck"): drill_glow.strike(setter,to_global(point))
	if uses_assisted_approach(): capture_approach_arm_pose()
	spike_bounce_speed = 0.0
	swing_contact = point
	ball.position = point
	swing_power = charge
	spike_topspin_rps = clampf(3.5+swing_impact_speed*0.54,6.0,13.0)
	struck_spike_spin=spike_spin_for_contact()
	pass_origin = swing_contact
	swing_contact_aim = swing_aim
	var target := swing_contact_aim-pass_origin
	var speed := clampf(swing_hand_speed*2.2,1.0,32.0)
	if uses_assisted_approach():
		var palm_bonus := lerpf(0.95,1.05,smoothstep(5.0,15.0,swing_hand_speed))
		var contact_bonus := 1.12 if strike_sample.get("solid_player_drive",false) else lerpf(1.12,0.74,smoothstep(BallPreview.RADIUS,BallPreview.RADIUS+ASSISTED_PALM_RADIUS,palm_gap))
		speed = lerpf(12.0,27.0,charge)*palm_bonus*contact_bonus
	elif not swing_practice:
		var completion := smoothstep(0.22,0.93,swing_contact_extension)
		speed *= lerpf(0.56,1.0,charge)*lerpf(0.65,1.0,completion)
	var pace := speed*spike_speed_multiplier()*jump.spike_power_factor()
	var acceleration := spike_acceleration(target,struck_spike_spin)
	var duration := Flight.strike_time(target,acceleration,pace)
	pass_motion=Flight.strike_velocity(target,acceleration,duration,pace)
	duration=Flight.landing_time(pass_origin,pass_motion,-acceleration.y)
	if not ball_audio_muted and pass_motion.length()>=preload("res://scripts/gym_physics.gd").HARD_SPIKE_SPEED: spike_audio.play()
	if not has_signal("struck"):
		ContactTiming.launch_speed(pass_motion,"Contact %.1f km/h  ·  Power ×%.2f  ·  Momentum ×%.2f"%[speed*3.6,spike_speed_multiplier(),jump.spike_power_factor()])
	flight_end = duration
	swing_net_hit = Net.first_hit(spike_flight_point,0.0,duration)
	stage = Stage.HIT
	stage_start = clock
	region.hide()
	timing_cue.hide()
	status.text = "Spike  |  %d%% power" % roundi(charge*100.0)
	trace.write("spike",clock,{"point":swing_contact,"aim":swing_aim,"velocity":pass_motion,"power":charge,"palm_gap":palm_gap,"swing":SpikeArm.SWING_NAME,"palm_speed":swing_impact_speed,"peak_palm_speed":swing_hand_speed,"topspin_rps":spike_topspin_rps,"net":not swing_net_hit.is_empty()},true)

func projected_landing() -> Vector3:
	if not is_visible_in_tree() or ball.position.y<=.15: return Vector3.INF
	match stage:
		Stage.SERVE: return to_global(serve_flight_point(Flight.landing_time(serve_origin,serve_velocity)))
		Stage.HIT:
			if not swing_net_hit.is_empty(): return to_global(Net.after_hit(swing_net_hit,swing_net_hit.end_time))
			return to_global(spike_flight_point(flight_end))
		Stage.PASS,Stage.SET,Stage.SHANK: return to_global(flight_point(pass_origin,pass_motion,Flight.landing_time(pass_origin,pass_motion)))
	return Vector3.INF

func spike_flight_point(time: float) -> Vector3:
	return pass_origin+pass_motion*time+spike_acceleration(swing_contact_aim-pass_origin,struck_spike_spin)*0.5*time*time

func play_spike(time: float, delta: float) -> void:
	show_attack_net(swing_net_hit,time)
	var angular := strike_angular_velocity(pass_motion)
	if not angular.is_zero_approx(): ball.rotate(angular.normalized(),TAU*angular.length()*delta)
	var hit_net := not swing_net_hit.is_empty()
	var landing_time := float(swing_net_hit.end_time) if hit_net else flight_end
	var bounce_end := landing_time
	if hit_net and time >= swing_net_hit.time:
		ball.position = Net.after_hit(swing_net_hit,minf(time,landing_time))
		status.text = "Spike hit the net"
	else:
		ball.position = spike_flight_point(minf(time,landing_time))
	if time >= landing_time:
		var ground := Vector3(ball.position.x,Flight.FLOOR,ball.position.z)
		var fall_time := float(swing_net_hit.drop_time) if hit_net else landing_time
		var landing_velocity: Vector3 = swing_net_hit.velocity if hit_net else pass_motion
		var acceleration := Vector3.DOWN*Flight.GRAVITY if hit_net else spike_acceleration(swing_contact_aim-pass_origin,struck_spike_spin)
		landing_velocity+=acceleration*fall_time
		if spike_bounce_speed == 0.0:
			if pass_motion.length()>=preload("res://scripts/gym_physics.gd").HARD_SPIKE_SPEED: play_floor_sound(landing_velocity.length())
			spike_bounce_speed = clampf(-landing_velocity.y*0.58,3.8,6.5)*sqrt(ball_bounciness)
		var bounce_velocity := landing_velocity.slide(Vector3.UP)*0.25+Vector3.UP*spike_bounce_speed
		var bounce_time := Flight.landing_time(ground,bounce_velocity)
		bounce_end += bounce_time
		ball.position = flight_point(ground,bounce_velocity,minf(time-landing_time,bounce_time))
	if time < SWING_FOLLOW_TIME:
		var follow := 1.0-pow(1.0-clampf(time/0.19,0.0,1.0),2.0)
		pose_bow_draw(delta,1.0-smoothstep(0.19,SWING_FOLLOW_TIME,time),swing_contact,swing_contact_extension,follow)
	if time >= maxf(SWING_FOLLOW_TIME,bounce_end) and not jump.active: finish_attack_rep()

func finish_attack_rep() -> void:
	if approach_practice:
		stage = Stage.APPROACH_RETURN
		return
	reset_feed()

func uses_front_right_lift() -> bool:
	return false

func uses_air_reach_assist() -> bool:
	return false

func attack_pose_smoothing_time() -> float:
	return 0.016

func sync_approach_arm_lift() -> bool:
	return false

func attack_arm_turn_rate() -> float:
	return INF

func lift_lean_offset(arm_lift: float, extension: float) -> float:
	var lift := smoothstep(0.04,0.52,arm_lift)*(1.0-smoothstep(0.81,1.0,arm_lift))
	return -deg_to_rad(lift_lean_back_degrees)*lift*(1.0-smoothstep(0.22,0.74,extension))

func pose_bow_draw(delta: float, weight: float, contact: Vector3, extension := 0.0, follow := 0.0, draw_progress := 1.0, arm_lift := 1.0, frame: Node3D = null) -> void:
	if frame == null: frame = self
	var rig: Skeleton3D = setter.skeleton
	var pose: Array[Transform3D] = []
	for bone in rig.get_bone_count(): pose.append(rig.get_bone_pose(bone))
	pose = build_bow_draw_pose(frame,pose,delta,weight,contact,extension,follow,draw_progress,arm_lift)
	var smoothing := 0.0
	if uses_assisted_approach() and not approach_arm_transition.is_empty():
		if approach_render_rotations.is_empty():
			for source in approach_arm_transition:
				approach_render_rotations.append(source.basis.get_rotation_quaternion())
		smoothing = exp(-delta/attack_pose_smoothing_time())*smoothstep(0.0,0.32,weight)
	for bone in rig.get_bone_count():
		var rotation := pose[bone].basis.get_rotation_quaternion()
		if smoothing > 0.0:
			var previous := approach_render_rotations[bone]
			var bone_name := str(rig.get_bone_name(bone))
			var retention := smoothing
			if bone_name in ATTACK_BODY_BONES:
				var response := 0.047 if stage == Stage.SET else 0.036
				retention = exp(-delta/response)*smoothstep(0.0,0.32,weight)
			rotation = rotation.slerp(previous,retention)
			var rate := attack_arm_turn_rate()
			if keeps_strike_palm_presented() and stage == Stage.SET:
				rate = lerpf(deg_to_rad(1080.0),rate,smootherstep(0.14,0.28,clock-swing_started))
			if is_finite(rate) and bone_name in ["upperarm_r","lowerarm_r","hand_r"]:
				var angle := previous.angle_to(rotation)
				if angle > rate*delta: rotation = previous.slerp(rotation,rate*delta/angle)
			approach_render_rotations[bone] = rotation
		rig.set_bone_pose_rotation(bone,rotation)
	var contact_reach := smootherstep(0.68,0.98,extension)*(1.0-smoothstep(0.0,0.22,follow))
	if keeps_strike_palm_presented() and stage == Stage.SET and contact_reach > 0.0 and not sync_approach_arm_lift() and not approach_render_rotations.is_empty():
		var author: RefCounted = setter.get_pose_author()
		for bone in rig.get_bone_count(): pose[bone] = rig.get_bone_pose(bone)
		var shoulder: Vector3 = author.point(pose,"upperarm_r")
		var elbow: Vector3 = author.point(pose,"lowerarm_r")
		var wrist: Vector3 = author.point(pose,"hand_r")
		var arm_length := shoulder.distance_to(elbow)+elbow.distance_to(wrist)
		var ball_target := rig.to_local(frame.to_global(contact))
		var direction := (ball_target-shoulder).normalized()
		var target := shoulder+direction*arm_length
		var pole := (elbow-shoulder).slide((wrist-shoulder).normalized()).normalized()
		if pole.is_zero_approx(): pole = Vector3.LEFT
		author.limb(pose,"upperarm_r","lowerarm_r","hand_r",target,pole,contact_reach,179.0,true)
		for joint in ["upperarm_r","lowerarm_r"]:
			var bone := rig.find_bone(joint)
			var rotation := pose[bone].basis.get_rotation_quaternion()
			rig.set_bone_pose_rotation(bone,rotation)
			approach_render_rotations[bone] = rotation

	if stage == Stage.SET and sync_approach_arm_lift() and not approach_render_rotations.is_empty():
		pose_hitting_elbow(rig,pose,frame.to_global(contact),follow)

	if stage == Stage.SET and keeps_strike_palm_presented():
		var turnover := smootherstep(0.16,0.72,extension)
		if turnover > 0.0:
			# Begin pronation during the drive, while the wrist is still rising to contact.
			rotate_strike_wrist(rig,strike_hand_axis(rig),deg_to_rad(105.0)*turnover)

func strike_hand_axis(rig: Skeleton3D) -> Vector3:
	var wrist := rig.get_bone_global_pose(rig.find_bone("hand_r")).origin
	var middle := rig.get_bone_global_pose(rig.find_bone("middle_01_r")).origin
	return (middle-wrist).normalized()

func rotate_strike_wrist(rig: Skeleton3D, axis: Vector3, correction: float) -> void:
	var hand := rig.find_bone("hand_r")
	var parent := rig.get_bone_parent(hand)
	var parent_axis := (rig.get_bone_global_pose(parent).basis.inverse()*axis).normalized()
	rig.set_bone_pose_rotation(hand,(Quaternion(parent_axis,correction)*rig.get_bone_pose_rotation(hand)).normalized())

func build_bow_draw_pose(frame: Node3D, pose: Array[Transform3D], delta: float, weight: float, contact: Vector3, extension: float, follow: float, draw_progress: float, arm_lift: float) -> Array[Transform3D]:
	var rig: Skeleton3D = setter.skeleton
	var author: RefCounted = setter.get_pose_author()
	var drive_age := clock-swing_drive_started if is_finite(swing_drive_started) else 0.0
	var rotation_phase := smoothstep(0.0,swing_drive_duration+0.02,drive_age) if is_finite(swing_drive_started) else 0.0
	var shot_aim := swing_contact_aim if stage == Stage.HIT else swing_aim
	var power := swing_power if stage == Stage.HIT else swing_charge()
	var rotation_weight := weight*torso_rotation_scale*lerpf(0.48,1.22,power)
	var drive_turn := lerpf(-0.57,0.36,rotation_phase)
	var turn := lerpf(drive_turn,0.0,follow)
	var airborne := smoothstep(0.08,0.45,setter.position.y-jump.start.y)
	var strike_reach := smootherstep(0.24,0.83,extension)*(1.0-smoothstep(0.0,0.58,follow)) if keeps_strike_palm_presented() else 0.0
	if stage == Stage.HIT: strike_reach *= 1.0-smootherstep(0.0,0.14,clock-stage_start)
	var leg_release := smoothstep(0.0,1.0,rotation_phase)
	var leg_turn := tanh(turn*rotation_weight*0.75)*0.32*leg_release*leg_rotation_scale*airborne
	var kick_release := 0.32*leg_release*smoothstep(0.0,1.5,leg_rotation_scale)
	var leg_follow := smoothstep(0.0,0.42,clock-stage_start) if stage == Stage.HIT and uses_assisted_approach() else follow
	var straighten := (leg_follow if stage == Stage.HIT and uses_assisted_approach() else smoothstep(0.12,0.88,leg_follow))*weight*smoothstep(0.03,0.22,setter.position.y-jump.start.y)
	if not is_zero_approx(leg_turn):
		var spine: Transform3D = author.world_pose(pose,rig.find_bone("spine_01"))
		var hips: Vector3 = author.point(pose,"pelvis")
		author.rotate_world(pose,"pelvis",(spine.origin-hips).normalized(),leg_turn)
		author.set_world_basis(pose,"spine_01",spine.basis)
	var kick_load := smoothstep(0.0,0.30,clock-swing_charge_started)
	var tuck := airborne*weight*kick_load*minf(leg_kickback_scale,1.0)*(1.0-0.75*leg_follow)
	if tuck > 0.0 or straighten > 0.0:
		for side in ["l","r"]:
			var thigh: String = "thigh_"+side
			var calf: String = "calf_"+side
			var foot: String = "foot_"+side
			var hip: Vector3 = author.point(pose,thigh)
			var knee: Vector3 = author.point(pose,calf)
			var ankle: Vector3 = author.point(pose,foot)
			var outward := 1.0 if side == "l" else -1.0
			var thigh_axis := (knee-hip).normalized().slerp(Vector3(0.18*outward,-1.0,0.16).normalized().rotated(Vector3.UP,leg_turn),tuck)
			var heel_lift := (0.24 if side == "r" else 0.10)+0.78*maxf(0.0,leg_kickback_scale-1.0)
			var kick_axis := Vector3(0.07*outward,heel_lift,-1.0).normalized()
			var release_axis := kick_axis.slerp(Vector3(0.07*outward,-1.0,-0.15).normalized(),kick_release)
			var shin_axis := (ankle-knee).normalized().slerp(release_axis.rotated(Vector3.UP,leg_turn),tuck)
			author.aim_joint(pose,thigh,calf,hip+thigh_axis)
			knee = author.point(pose,calf)
			author.aim_joint(pose,calf,foot,knee+shin_axis.slerp(thigh_axis,straighten*(0.86 if uses_assisted_approach() else 0.98)))
	if uses_assisted_approach():
		var hip_open := deg_to_rad(8.0)*smoothstep(0.0,0.80,rotation_phase)
		hip_open *= 1.0-smootherstep(0.02,0.25,clock-stage_start) if stage == Stage.HIT else 1.0
		var spine: Transform3D = author.world_pose(pose,rig.find_bone("spine_01"))
		author.rotate_world(pose,"pelvis",Vector3.UP,hip_open*airborne*weight)
		author.set_world_basis(pose,"spine_01",spine.basis)
	# Tilt after the leg solve so the hips carry the tucked legs into the reach.
	var reach_weight := airborne*weight*maxf(0.72*arm_lift,extension)
	reach_weight *= 1.0-smoothstep(0.0,0.85,follow)
	var lean := airborne_reach_lean(contact,frame)*reach_weight
	var body_reach := 1.0
	if uses_assisted_approach():
		body_reach = 0.28
		if uses_air_reach_assist(): body_reach *= smoothstep(0.10,0.30,clock-swing_started)
	author.rotate_world(pose,"pelvis",Vector3.RIGHT,lean.x*body_reach)
	author.rotate_world(pose,"pelvis",Vector3.BACK,lean.y*body_reach)
	var ball_target := rig.to_local(frame.to_global(contact))
	# Twist the ribcage around its own axis so the lean stays independent.
	var chest_axis: Vector3 = (author.point(pose,"neck_01")-author.point(pose,"spine_03")).normalized()
	var chest_yaw := clampf(turn*rotation_weight-deg_to_rad(12.0)*strike_reach*weight,-0.60,0.60)
	author.rotate_world(pose,"spine_03",chest_axis,chest_yaw)
	var load_back := 1.0-smoothstep(0.04,0.55,extension)
	var backswing_weight := draw_progress*(1.0-arm_lift)*(1.0-smoothstep(0.0,0.38,extension))
	var contact_crunch := smoothstep(0.42,0.95,extension)
	var pitch := deg_to_rad((-50.0-torso_lean_degrees)*load_back+11.5*contact_crunch+backswing_bend*backswing_weight)
	if stage == Stage.HIT:
		var hit_age := clock-stage_start
		var forward_crunch := smoothstep(0.0,0.09,hit_age)
		pitch = lerpf(pitch,deg_to_rad(30.0-torso_lean_degrees),forward_crunch)
		pitch *= 1.0-smoothstep(0.10,0.27,hit_age)
	var follow_crunch := 0.0
	if uses_assisted_approach():
		pitch *= 0.38
		if stage == Stage.SET:
			var rise_age := clock-swing_started
			var arch_release := smoothstep(0.04,0.78,extension) if approach_steps == 2 else smootherstep(0.25,0.43,rise_age)
			var arch := smootherstep(0.08,0.25,rise_age)*(1.0-arch_release)
			pitch = lerpf(pitch,deg_to_rad(-40.0),arch)
		elif stage == Stage.HIT:
			var hit_age := clock-stage_start
			follow_crunch = smootherstep(0.0,0.11,hit_age)*(1.0-smootherstep(0.14,0.32,hit_age))
	if stage == Stage.SET:
		pitch += lift_lean_offset(arm_lift,extension)
	var lean_blend := maxf(contact_crunch,follow_crunch)
	if stage == Stage.HIT: lean_blend *= 1.0-smootherstep(0.14,0.34,clock-stage_start)
	var torso_pitch := pitch-deg_to_rad(12.0)*strike_reach+deg_to_rad(30.0)*follow_crunch+deg_to_rad(torso_forward_bias_degrees)*lean_blend
	author.rotate_world(pose,"spine_01",Vector3.RIGHT,torso_pitch*0.45*weight)
	author.rotate_world(pose,"spine_02",Vector3.RIGHT,torso_pitch*0.55*weight)
	if stage == Stage.SET and plant_arm_lift_started and clock > swing_started:
		var arch_release := smootherstep(0.08,0.34,clock-swing_started)
		var drive_release := smootherstep(0.0,0.65,extension)
		apply_launch_back_arch(pose,author,1.0-maxf(arch_release,drive_release))
	if uses_air_reach_assist() and stage == Stage.SET:
		var torso_reach := smootherstep(0.03,0.18,clock-swing_started)*0.68
		author.rotate_world(pose,"spine_01",Vector3.RIGHT,lean.x*torso_reach)
		author.rotate_world(pose,"spine_01",Vector3.BACK,lean.y*torso_reach)
	if uses_assisted_approach() and (approach_steps == 2 or force_contact_tilt):
		var tilt_weight := smoothstep(0.04,0.78,extension)
		if stage == Stage.HIT:
			tilt_weight *= 1.0-smootherstep(0.0,0.32,clock-stage_start)
		var across: Vector3 = author.point(pose,"upperarm_l")-author.point(pose,"upperarm_r")
		var torso_up: Vector3 = author.point(pose,"neck_01")-author.point(pose,"spine_01")
		var chest_forward := across.cross(torso_up).normalized()
		author.rotate_world(pose,"spine_01",chest_forward,deg_to_rad(-two_step_tilt)*tilt_weight*weight)
	if strike_reach > 0.0:
		# Raise the hitting shoulder and leave space between the arm and head.
		var roll := deg_to_rad(-36.0)*strike_reach*weight
		author.rotate_world(pose,"spine_01",Vector3.BACK,roll*0.45)
		author.rotate_world(pose,"spine_02",Vector3.BACK,roll*0.55)
	if stage == Stage.SET and plant_arm_lift_started and clock > swing_started:
		# Carry one continuous arch from the arm lift into the loaded swing.
		var rise_age := clock-swing_started
		var bridge := smootherstep(0.0,0.065,rise_age)*(1.0-smootherstep(0.21,0.30,rise_age))
		bridge *= 1.0-smootherstep(0.0,0.45,extension)
		var spine: Vector3 = author.point(pose,"neck_01")-author.point(pose,"pelvis")
		var pitch_now := atan2(spine.z,spine.y)
		var pitch_target := deg_to_rad(lerpf(-7.0,-23.0,smootherstep(0.035,0.21,rise_age)))
		author.rotate_world(pose,"spine_01",Vector3.RIGHT,(pitch_target-pitch_now)*bridge)
	var shot_direction := (rig.to_local(frame.to_global(shot_aim))-ball_target).normalized()
	var hip_drive := smoothstep(.05,.78,extension)
	var chest_drive := smoothstep(.22,.97,extension)
	if stage == Stage.HIT:
		hip_drive = 1.
		chest_drive = 1.
	var body_weight := airborne*weight
	# Open the hitting side during the draw, even when the shot is straight ahead.
	author.rotate_world(pose,"pelvis",Vector3.UP,-deg_to_rad(23.)*body_weight*draw_progress*(1.-hip_drive))
	SpikeArm.turn_into_shot(pose,author,shot_direction,.88*hip_drive*body_weight,chest_drive*body_weight)
	var neck: Vector3 = author.point(pose,"neck_01")
	var gaze := ball_target-neck
	var flat_gaze := gaze.slide(Vector3.UP)
	var ball_pitch := clampf(atan2(gaze.y,flat_gaze.length()),-0.45,0.45)
	var ball_yaw := clampf(atan2(gaze.x,gaze.z),-0.85,0.85)
	var yaw_weight := smoothstep(0.05,0.45,flat_gaze.length())
	author.rotate_world(pose,"neck_01",Vector3.UP,(ball_yaw*0.5-chest_yaw*0.55)*yaw_weight*weight)
	author.rotate_world(pose,"neck_01",Vector3.RIGHT,(-pitch*0.72-ball_pitch*(0.32+0.42*strike_reach)+deg_to_rad(16.0)*follow_crunch)*weight)
	var line_weight := shot_line_weight(shot_aim,contact)
	if stage == Stage.HIT and weight < 1.0 and not swing_finish_pose.is_empty():
		if line_weight < 0.5:
			SpikeArm.recover_same_side_arm(pose,swing_finish_pose,author,weight)
		else:
			SpikeArm.blend_arm(pose,swing_finish_pose,author,weight)
		SpikeArm.blend_arm(pose,swing_finish_pose,author,weight,"l")
		SpikeArm.open_strike_hand(pose,author,0.94*weight)
	else:
		# Smooth the roll through the near-vertical hand angle using game time.
		var roll_step := deg_to_rad(2700.0)*delta
		var compact_finish := SpikeArm.compact_finish_weight(shot_aim,contact,line_weight < 0.5)
		var arm_weight := 1.0 if uses_assisted_approach() and stage == Stage.SET else weight
		swing_palm_roll = SpikeArm.apply(pose,author,ball_target,arm_weight,extension,follow,draw_progress,arm_lift,line_weight,elbow_clearance,swing_palm_roll,roll_step,shot_direction,compact_finish,backswing_reach*backswing_weight,uses_assisted_approach(),keeps_strike_palm_presented(),stage == Stage.HIT and keeps_strike_palm_presented(),1.,0.,true,0.,true,180.,SpikeArm.elbow_bend if stage==Stage.SET else 0.)
		var guide_drop := maxf(smoothstep(0.07,0.83,extension),smoothstep(0.0,0.62,follow))
		if uses_assisted_approach() and stage == Stage.SET:
			guide_drop = maxf(guide_drop*0.75,0.72*smootherstep(0.28,0.49,clock-swing_started))
		guide_drop = lerpf(guide_drop,1.0,0.90*strike_reach)
		var guide := (ball_target-Vector3(author.point(pose,"upperarm_l"))).normalized()*.76
		SpikeArm.apply_guide_arm(pose,author,guide,Vector3(0.26,-0.55,0.15),guide_drop,arm_weight,strike_reach)
		if stage == Stage.HIT and follow >= 0.90:
			swing_finish_pose = pose.duplicate()
	if uses_assisted_approach() and not approach_arm_transition.is_empty():
		var handoff_age := clock-stage_start if stage == Stage.HIT else clock-swing_started
		if stage == Stage.SET and handoff_age < 0.43 and sync_approach_arm_lift():
			apply_two_arm_lift(pose,author,handoff_age,extension,handoff_age+plant_arm_lift_age if plant_arm_lift_started else handoff_age)
		elif stage == Stage.SET and handoff_age < 0.43:
			var front_pose := pose.duplicate()
			var across: Vector3 = (author.point(pose,"upperarm_l")-author.point(pose,"upperarm_r")).normalized()
			var up: Vector3 = (author.point(pose,"neck_01")-author.point(pose,"spine_01")).normalized()
			var forward := across.cross(up).normalized()
			for side in ["r","l"]:
				var upper: String = "upperarm_"+side
				var shoulder: Vector3 = author.point(pose,upper)
				var outward := across*(1.0 if side == "l" else -1.0)
				var elbow: Vector3 = author.point(pose,"lowerarm_"+side)
				var wrist: Vector3 = author.point(pose,"hand_"+side)
				var arm_length := shoulder.distance_to(elbow)+elbow.distance_to(wrist)
				var overhead := clampf((handoff_age-0.08)/0.18,0.0,1.0)
				var front := (forward*sin(deg_to_rad(80.0))-up*cos(deg_to_rad(80.0))).normalized()
				var overhead_axis := shoulder.direction_to(ball_target) if side=="l" else Vector3.UP
				var lift_direction := front.slerp(overhead_axis,overhead)
				var front_reach := 0.43 if side == "r" else arm_length
				var inward := lerpf(0.16 if side == "r" else 0.07,0.02,overhead*overhead if side == "r" else overhead)
				var target := shoulder+lift_direction*lerpf(front_reach,arm_length*0.995,overhead)-outward*inward
				# Keep the elbow bend on the same side as the hand passes overhead.
				var elbow_pole := lerp_angle(0.0,PI*0.5,overhead)
				var bend := forward*sin(elbow_pole)-up*cos(elbow_pole)-outward*(0.10+(0.22*(1.0-overhead*overhead) if side == "r" else 0.0))
				var front_weight := 1.0-smootherstep(0.20 if side == "r" else 0.21,0.34 if side == "r" else 0.40,handoff_age)
				var source_weight := 1.0-smootherstep(0.0,0.12,handoff_age)
				if side == "r" and uses_front_right_lift():
					# Trace one arc from the loaded pose through the front of the right shoulder.
					front_pose = pose.duplicate()
					SpikeArm.blend_arm(front_pose,approach_arm_transition,author,1.0)
					var source_wrist: Vector3 = author.point(front_pose,"hand_r")
					var source_elbow: Vector3 = author.point(front_pose,"lowerarm_r")
					var source_axis := (source_wrist-shoulder).normalized()
					var source_pole := (source_elbow-shoulder).slide(source_axis).normalized()
					var rise := smootherstep(0.015,0.35,handoff_age)
					var angle := lerpf(-0.48,PI*0.5,rise)
					var arc := (forward*cos(angle)+up*sin(angle)).normalized()
					var reach := lerpf(0.43,arm_length*0.96,rise)
					var entry := smootherstep(0.0,0.17,handoff_age)
					# Keep the wrist outside the shoulder as the backswing passes the hip.
					var sweep := (outward*0.58-up*0.82).normalized()
					var outgoing := (arc*reach+outward*0.015).normalized()
					var lift_direction_from_load := source_axis.slerp(sweep,smoothstep(0.0,0.55,entry))
					lift_direction_from_load = lift_direction_from_load.slerp(outgoing,smoothstep(0.28,1.0,entry))
					target = shoulder+lift_direction_from_load*lerpf(source_wrist.distance_to(shoulder),reach,entry)
					var lift_axis := (target-shoulder).normalized()
					var carried_pole := Quaternion(source_axis,lift_axis)*source_pole
					var lift_pole := (forward*0.30-up*(1.0-rise)+outward*0.55).slide(lift_axis).normalized()
					var pole := carried_pole.rotated(lift_axis,carried_pole.signed_angle_to(lift_pole,lift_axis)*entry)
					author.limb(front_pose,upper,"lowerarm_r","hand_r",target,pole,1.0,lerpf(165.0,174.0,rise),true)
					SpikeArm.align_wrist_to_forearm(front_pose,author,entry*0.65)
					front_weight = 1.0-smootherstep(0.24,0.42,handoff_age)
					if keeps_strike_palm_presented():
						front_weight *= 1.0-smootherstep(0.18,0.67,extension)
					source_weight = 0.0
				else:
					author.limb(front_pose,upper,"lowerarm_"+side,"hand_"+side,target,bend,1.0,180.0 if side=="l" else lerpf(155.0,174.0,overhead))
				SpikeArm.blend_arm(pose,front_pose,author,front_weight,side)
				SpikeArm.blend_arm(pose,approach_arm_transition,author,source_weight,side)
		elif stage == Stage.HIT:
			var source_weight := 1.0-smootherstep(0.0,0.09,handoff_age)
			if source_weight > 0.0:
				SpikeArm.blend_arm(pose,approach_arm_transition,author,source_weight)
				SpikeArm.blend_arm(pose,approach_arm_transition,author,source_weight,"l")
	for side in ["l","r"]:
		SpikeArm.extend_pointing_hand(pose,author,side,weight*(1.0-smoothstep(.1,.8,extension))*(1.0-follow))
	SpikeArm.shape_attack_hand(pose,author,weight)
	return pose

func pose_hitting_elbow(rig: Skeleton3D, pose: Array[Transform3D], world_contact: Vector3, follow: float) -> void:
	if follow > 0.0: return
	var author: RefCounted = setter.get_pose_author()
	for bone in rig.get_bone_count(): pose[bone] = rig.get_bone_pose(bone)
	var shoulder: Vector3 = author.point(pose,"upperarm_r")
	var elbow: Vector3 = author.point(pose,"lowerarm_r")
	var wrist: Vector3 = author.point(pose,"hand_r")
	var upper := elbow-shoulder
	var lower := wrist-elbow
	var axis := (wrist-shoulder).normalized()
	# Keep the elbow outside the shoulder as the hand rolls from load into reach.
	var load := smootherstep(0.0,0.10,clock-swing_started)
	var drive := clampf((clock-swing_drive_started)/swing_drive_duration,0.0,1.0) if is_finite(swing_drive_started) else 0.0
	var gather := smootherstep(0.18,0.29,clock-swing_started)
	var cocked := maxf(gather,smootherstep(0.0,0.12,drive))*(1.0-smootherstep(0.30,0.72,drive))
	var opening := smoothstep(0.30,0.97,drive)
	var across: Vector3 = (author.point(pose,"upperarm_l")-shoulder).normalized()
	var out := -across
	# Move the hand outside the head and let the elbow hang beneath it for the loaded pose.
	var loaded_axis := (out*0.76+Vector3.UP*0.59+Vector3.FORWARD*0.10).normalized()
	axis = axis.slerp(loaded_axis,cocked)
	if keeps_strike_palm_presented():
		var ball_axis := (rig.to_local(world_contact)-shoulder).normalized()
		axis = axis.slerp(ball_axis,smoothstep(0.34,0.86,drive))
	var angle := lerpf(lerpf(86.0,clampf(112.-SpikeArm.elbow_bend,25.,178.),load),179.0,opening)
	var pole := Vector3(-1.0,0.05,0.30).slide(axis).normalized()
	var loaded_pole := (Vector3.DOWN+out*0.24).slide(axis).normalized()
	pole = pole.rotated(axis,pole.signed_angle_to(loaded_pole,axis)*cocked)
	if pole.is_zero_approx(): pole = upper.slide(axis).normalized()
	var reach := sqrt(upper.length_squared()+lower.length_squared()-2.0*upper.length()*lower.length()*cos(deg_to_rad(angle)))
	author.limb(pose,"upperarm_r","lowerarm_r","hand_r",shoulder+axis*reach,pole,1.0,angle,true)
	for joint in ["upperarm_r","lowerarm_r"]:
		var bone := rig.find_bone(joint)
		var rotation := pose[bone].basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(bone,rotation)
		approach_render_rotations[bone] = rotation

# Shoulder-to-wrist pitch for each 60 fps frame of the paired lift.


func apply_two_arm_lift(pose: Array, author: RefCounted, age: float, extension: float, lift_age: float) -> void:
	var source := pose.duplicate()
	for side in ["r","l"]:
		SpikeArm.blend_arm(source,approach_arm_transition,author,1.0,side)
	var raise := smootherstep(0.0,0.28,lift_age)
	var together := smoothstep(0.0,0.14,lift_age)
	var shared_angle := SpikeArm.front_lift_pitch(lift_age*60.)
	for side in ["r","l"]:
		var upper: String = "upperarm_"+side
		var lower: String = "lowerarm_"+side
		var hand: String = "hand_"+side
		var shoulder: Vector3 = author.point(source,upper)
		var elbow: Vector3 = author.point(source,lower)
		var wrist: Vector3 = author.point(source,hand)
		var initial := wrist-shoulder
		var angle := atan2(initial.y,initial.z)
		if angle > 0.0 and initial.z < 0.0: angle -= TAU
		angle = lerpf(angle,shared_angle,together)
		# Carry both long arms past the hips and up in front, with room between the hands.
		var arm_length := shoulder.distance_to(elbow)+elbow.distance_to(wrist)
		var radius := lerpf(Vector2(initial.y,initial.z).length(),arm_length*0.985,together)
		var lateral := lerpf(initial.x,0.07 if side == "l" else -0.07,together)
		var target := shoulder+Vector3(lateral,sin(angle)*radius,cos(angle)*radius)
		var initial_axis := initial.normalized()
		var axis := (target-shoulder).normalized()
		var pole := Quaternion(initial_axis,axis)*(elbow-shoulder).slide(initial_axis).normalized()
		var outward := Vector3.RIGHT if side == "l" else Vector3.LEFT
		var stable_pole := (outward+Vector3.BACK*0.35).slide(axis).normalized()
		pole = pole.rotated(axis,pole.signed_angle_to(stable_pole,axis)*raise)
		var elbow_limit := lerpf(119.0,86.0,smootherstep(0.0,0.27,lift_age)) if side == "r" else 180.0
		if side=="l": target=shoulder+axis*arm_length
		author.limb(source,upper,lower,hand,target,pole,1.0,elbow_limit,true)
		var palm_lift := smoothstep(0.05,0.24,lift_age)
		if palm_lift > 0.0:
			face_lift_palm_forward(source,author,side,palm_lift)
		var release := smootherstep(0.24,0.42,age) if side == "r" else smootherstep(0.22,0.39,age)
		if side == "r": release = maxf(release,smootherstep(0.18,0.67,extension))
		SpikeArm.blend_arm(pose,source,author,1.0-release,side)

func face_lift_palm_forward(pose: Array, author: RefCounted, side: String, weight: float) -> void:
	var hand := "hand_"+side
	var wrist: Vector3 = author.point(pose,hand)
	var elbow: Vector3 = author.point(pose,"lowerarm_"+side)
	var middle := "middle_01_"+side
	var fingers: Vector3 = (author.point(pose,middle)-wrist).normalized()
	var reach := fingers.slerp((wrist-elbow).normalized(),weight*0.88)
	author.aim_joint(pose,hand,middle,wrist+reach)
	var across: Vector3 = author.point(pose,"pinky_01_"+side)-author.point(pose,"index_01_"+side)
	var palm := reach.cross(across).normalized()*(1.0 if side == "r" else -1.0)
	var forward := Vector3.BACK.slide(reach)
	if forward.length_squared() < 0.01: return
	var roll := palm.signed_angle_to(forward.normalized(),reach)
	author.rotate_world(pose,hand,reach,roll*weight)

func shot_line_weight(target: Vector3, origin: Vector3) -> float:
	# Only an inward angle crosses the court. Outward aim can still run down the near sideline.
	var lateral := target.x-origin.x
	var inward := absf(lateral) if is_zero_approx(origin.x) else -signf(origin.x)*lateral
	var across_court := inward/maxf(target.z-origin.z,0.1)
	return 1.0-smoothstep(0.16,0.38,across_court)

func airborne_reach_lean(contact: Vector3, frame: Node3D) -> Vector2:
	var drift: Vector3 = jump.horizontal_velocity()*0.12
	var reach := setter.to_local(frame.to_global(contact-drift))
	if setter.mirror_animation: reach.x = -reach.x
	reach -= Vector3(-0.24,0.0,0.28)
	var tilt := Vector2(reach.z,-reach.x)
	var angle := clampf((tilt.length()-0.10)*1.20,0.0,0.68)
	return tilt.normalized()*angle

func miss(message: String) -> void:
	stage = Stage.MISS
	stage_start = clock
	status.text = message
	swing_target.hide()
	trace.write("attack_miss",clock,{"ball":ball.position,"player":setter.position,"closest_check":trace.closest_check},true)

func set_toward_pin(origin: Vector3, pin := PIN, apex := SET_APEX, contact_height := PIN_HEIGHT) -> Vector3:
	var rise := sqrt(2.0*Flight.GRAVITY*(apex-origin.y))
	var duration := (rise+sqrt(2.0*Flight.GRAVITY*(apex-contact_height)))/Flight.GRAVITY
	return (pin-origin).slide(Vector3.UP)/duration+Vector3.UP*rise

func descending_time(origin: Vector3, velocity: Vector3, height: float) -> float:
	var square := velocity.y*velocity.y+2.0*Flight.GRAVITY*(origin.y-height)
	return (velocity.y+sqrt(square))/Flight.GRAVITY if square >= 0.0 else -1.0
