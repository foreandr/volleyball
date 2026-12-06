extends Control

const MatchAttack := preload("res://scripts/match_attack.gd")
const Player := preload("res://scripts/volleyball_player.gd")
const Venue := preload("res://scripts/match_venue.gd")
const Camp := preload("res://scripts/serving_camp.gd")
const Profile := preload("res://scripts/player_profile.gd")
const Xbox := preload("res://scripts/xbox_controls.gd")
const PlayerRing := preload("res://scripts/tryout_player_ring.gd")
const Ground := preload("res://scripts/player_ground_controls.gd")
const CameraControls := preload("res://scripts/replay_controls.gd")
const SpikeSpin := preload("res://scripts/spike_spin.gd")
const Flight := preload("res://scripts/pass_flight.gd")
const Net := preload("res://scripts/net_collision.gd")
const SERVE_PLANT_TIME := .38
const SERVE_CURVE := 4.0
const MANUAL_CAMERA_BACK_LIMIT := -15.4
const Skills := {"vertical_in":36.0,"Serve jump":75.0,"Arm swing":80.0,"Strength":80.0,"Spin serve":85.0}

var court_root := Node3D.new()
var camera := Camera3D.new()
var server:Node3D
var serve_gaze:Node
var driver:Node3D
var attack:Node3D
var toss_live:=false
var toss_age:=0.0
var strike_age:=-1.0
var strike_point:=Vector3.ZERO
var strike_motion:=Vector3.ZERO
var strike_acceleration:=Vector3.ZERO
var strike_spin:=Vector3.ZERO
var strike_floor:=0.0
var toss_plant_pose:Dictionary={}
var lift_entry: Array[Quaternion] = []
var forearm_reference: Array[Quaternion] = []
var strike_net:Dictionary={}
var rep_delay:=0.0
var rep_spin:=0
var aim_x:=0.0
var aim_depth:=6.35
var aim_clearance:=.08
var aim_marker:=MeshInstance3D.new()
var server_marker:=MeshInstance3D.new()
var server_spot:=Vector2.INF
var dragging:=0
var sliders:Dictionary={}
var style:=0
var spin:=0
var left_handed:=false
var toss_hands:=-1
var toss_picker:OptionButton
var flight_picker:OptionButton
var hand_picker:OptionButton
var manual_toggle:CheckButton
var serve_indicators:Control
var manual_mode:=false
var rep_active:=false
var serve_hold:=-1.
var release_error:=INF
var ready_station:=Vector3.ZERO
var ready_walking:=false
var values:=Skills.duplicate()
var toss_height:=0.0
const MIN_CHAMBER_BEND := -70.0
const MAX_CHAMBER_BEND := 95.0
var chamber_extra_bend := 10.0
var approach_delay:=0.69
var toss_distance:=1.15
var wait:=0.0
var readout:Label
var toss_readout:Label
var controls_panel:PanelContainer
var elbow_panel:=PanelContainer.new()
var match_rail:Control
var match_status:Label
var pause_menu:Control
var serve_replay:=preload("res://scripts/serve_lab_replay.gd").new()
var toss_guide:=preload("res://scripts/serve_toss_guide.gd").new()
var aim_preview_inputs:Array=[]

func _ready() -> void:
	manual_mode=OS.get_cmdline_user_args().has("--manual-serve-lab")
	restore_settings()
	add_child(court_root)
	Venue.build(court_root,0,0)
	server=Player.new()
	court_root.add_child(server)
	preload("res://scripts/practice_kit.gd").apply(server,false,0,false)
	court_root.add_child(camera)
	court_root.add_child(toss_guide)
	frame_serve_camera()
	camera.current=true
	var ring:=TorusMesh.new()
	ring.inner_radius=.20
	ring.outer_radius=.24
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color("f9cc72")
	ring.material=ink
	aim_marker.mesh=ring
	court_root.add_child(aim_marker)
	server_marker.mesh=ring
	court_root.add_child(server_marker)
	update_aim_marker()
	update_server_marker()
	build_controls()
	build_match_serve_hud()
	attack=MatchAttack.new()
	court_root.add_child(attack)
	attack.configure_for_match(server,readout)
	attack.camp_swing.chamber_extra_bend=chamber_extra_bend
	attack.front_lift_from_plant=true
	attack.maximum_approach_steps=2
	attack.approach_radius_bonus=.55
	attack.minimum_serve_plant=SERVE_PLANT_TIME
	attack.struck.connect(on_set_attack)
	serve_indicators=PlayerRing.new()
	serve_indicators.participants=[server] if manual_mode else []
	serve_indicators.match_meter=serve_meter
	add_child(serve_indicators)
	add_child(serve_replay)
	serve_replay.return_to_pause.connect(func():
		leave_replay_for_pause()
		pause_menu.show())
	pause_menu=MenuPresentation.attach_pause(self)
	change_style(style)

func frame_serve_camera() -> void:
	var station:=server_start()
	if manual_mode:
		camera.position=Vector3(station.x,3.6,maxf(MANUAL_CAMERA_BACK_LIMIT,station.z-5.25))
		camera.look_at(Vector3(station.x*.65,1.05,station.z+4.0))
		camera.fov=55.
	else:
		camera.position=station+Vector3(-6.8,3.4,1.35)
		camera.look_at(station+Vector3(.55,2.40,1.25))
		camera.fov=54.

func build_controls() -> void:
	var panel:=PanelContainer.new()
	controls_panel=panel
	panel.offset_left=16
	panel.offset_top=50
	panel.offset_right=324
	panel.offset_bottom=minf(size.y-16.,566.)
	resized.connect(func(): panel.offset_bottom=minf(size.y-16.,566.))
	panel.add_theme_stylebox_override("panel",MenuPresentation.box(Color("112534ed"),Color("6de4d1"),3))
	add_child(panel)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	panel.add_child(scroll)
	var column:=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",4)
	var theme_:Theme=Theme.new()
	theme_.default_font_size=14
	column.theme=theme_
	scroll.add_child(column)
	MenuPresentation.section_label(column,"CPU SERVE LAB")
	manual_toggle=CheckButton.new()
	manual_toggle.text="Controller serve"
	manual_toggle.button_pressed=manual_mode
	manual_toggle.toggled.connect(set_manual_mode)
	column.add_child(manual_toggle)
	flight_picker=OptionButton.new()
	for label in ["Straight topspin","Left curve","Right curve","Float"]: flight_picker.add_item(label)
	flight_picker.select(3 if style==1 else spin)
	flight_picker.item_selected.connect(func(value:int):
		spin=value if value<3 else 0
		change_style(int(value==3)))
	column.add_child(flight_picker)
	hand_picker=OptionButton.new()
	hand_picker.add_item("Right-handed")
	hand_picker.add_item("Left-handed")
	hand_picker.select(int(serve_left_handed()))
	hand_picker.disabled=manual_mode
	hand_picker.item_selected.connect(func(value:int):
		left_handed=value==1
		save_settings())
	column.add_child(hand_picker)
	toss_picker=OptionButton.new()
	for label in ["Toss: right hand","Toss: both hands","Toss: left hand"]: toss_picker.add_item(label)
	toss_picker.item_selected.connect(select_toss_hands)
	column.add_child(toss_picker)
	make_slider(column,"toss_height","Toss height","m",Camp.TOSS_HEIGHT_MIN,Camp.TOSS_HEIGHT_MAX,.05,toss_height)
	make_slider(column,"approach_delay","Approach delay","s",0.,1.40,.01,approach_delay)
	make_slider(column,"toss_distance","Toss distance","m",.30,3.00,.05,toss_distance)
	make_slider(column,"aim_x","Aim left / right","m",-Camp.AIM_HALF_WIDTH,Camp.AIM_HALF_WIDTH,.1,aim_x)
	make_slider(column,"aim_depth","Aim beyond net","m",Camp.AIM_MIN_DEPTH,Camp.AIM_MAX_DEPTH,.1,aim_depth)
	make_slider(column,"vertical_in","Vertical jump","in",24.,48.,.25,values.vertical_in)
	for skill in ["Serve jump","Arm swing","Strength","Spin serve"]:
		make_slider(column,skill,skill,"",0.,100.,1.,values[skill])
	toss_readout=Label.new()
	column.add_child(toss_readout)
	readout=Label.new()
	column.add_child(readout)
	var prompts:=HBoxContainer.new()
	Xbox.prompts(prompts,[[JOY_BUTTON_X,"Left"],[JOY_BUTTON_Y,"Both"],[JOY_BUTTON_B,"Right"],[JOY_BUTTON_A,"Toss / hit"]])
	column.add_child(prompts)
	var help:=Label.new()
	help.text="D-pad flight  |  LS move  |  RS aim"
	column.add_child(help)
	var back:=Button.new()
	back.text="Main menu"
	back.pressed.connect(func(): MenuPresentation.load_scene("res://scenes/main.tscn"))
	column.add_child(back)
	if not manual_mode: flight_picker.grab_focus()

func build_match_serve_hud() -> void:
	add_child(elbow_panel)
	elbow_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	elbow_panel.offset_left=-376
	elbow_panel.offset_right=-16
	elbow_panel.offset_top=50
	elbow_panel.add_theme_stylebox_override("panel",MenuPresentation.box(Color("112534ed"),Color("6de4d1"),3))
	var column:=VBoxContainer.new()
	elbow_panel.add_child(column)
	make_slider(column,"chamber_extra_bend","Raised elbow bend","°",MIN_CHAMBER_BEND,MAX_CHAMBER_BEND,1.,chamber_extra_bend)
	var footer:=HFlowContainer.new()
	var layout:VBoxContainer=MenuPresentation.match_prompt_rail(self,footer)
	match_rail=layout.get_parent()
	MenuPresentation.fit_match_prompt_rail(match_rail,true)
	Xbox.serve_prompts(footer)
	match_status=Label.new()
	match_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	match_status.add_theme_font_size_override("font_size",15)
	layout.add_child(match_status)
	layout.move_child(match_status,0)
	update_serve_hud()

func update_serve_hud() -> void:
	controls_panel.visible=not manual_mode
	match_rail.visible=manual_mode
	aim_marker.visible=not manual_mode
	server_marker.visible=not manual_mode

func make_slider(column:VBoxContainer,key:String,title:String,unit:String,minimum:float,maximum:float,step_:float,initial:float) -> void:
	var row:=HBoxContainer.new()
	column.add_child(row)
	var caption:=Label.new()
	caption.custom_minimum_size.x=114
	caption.text=title
	row.add_child(caption)
	var slider:=HSlider.new()
	sliders[key]=slider
	slider.min_value=minimum
	slider.max_value=maximum
	slider.step=step_
	slider.value=initial
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var number_label:=Label.new()
	number_label.custom_minimum_size.x=60
	number_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number_label)
	var show_value:=func(value:float):
		var number:=("%.2f %s"%[value,unit]) if not unit.is_empty() else str(roundi(value))
		number_label.text=number
	show_value.call(initial)
	slider.value_changed.connect(func(value:float):
		show_value.call(value)
		if key=="toss_height": toss_height=value
		elif key=="chamber_extra_bend":
			chamber_extra_bend=value
			attack.camp_swing.chamber_extra_bend=value
		elif key=="approach_delay": approach_delay=value
		elif key=="toss_distance": toss_distance=value
		elif key=="aim_x":
			aim_x=value
			update_aim_marker()
		elif key=="aim_depth":
			aim_depth=value
			update_aim_marker()
		else: values[key]=value
		if dragging==0: save_settings())

func change_style(value:int) -> void:
	style=value
	if is_instance_valid(driver): driver.queue_free()
	driver=Camp.TECHNIQUES[style].new()
	driver.aim_preview_enabled=false
	driver.safe_cpu_serve=true
	driver.cpu_match_serve=true
	driver.independent_toss=true
	driver.compact_toss=style==0
	if style==1: driver.toss_stride=1.0
	court_root.add_child(driver)
	driver.configure(server,server_start())
	aim_preview_inputs.clear()
	driver.aim(serve_aim())
	server.watch_ball(null)
	serve_gaze=server.skeleton.get_node("BallGaze")
	serve_gaze.track_fast_motion=true
	toss_picker.select(toss_hands)
	update_server_marker()
	save_settings()
	start_rep(not manual_mode)

func start_rep(launch_toss:=true) -> void:
	lift_entry.clear()
	forearm_reference.clear()
	serve_replay.next_rep()
	rep_active=launch_toss
	serve_hold=-1.
	release_error=INF
	serve_gaze.target=null
	serve_gaze.angles=Vector2.ZERO
	toss_live=false
	toss_age=0.
	strike_age=-1.
	strike_net.clear()
	toss_plant_pose.clear()
	rep_delay=approach_delay
	rep_spin=spin
	driver.serve_start=server_start()
	ready_station=driver.serve_start
	ready_walking=false
	driver.aim(serve_aim())
	attack.enabled=false
	for skill in values: server.attributes[skill]=values[skill]
	var left:=serve_left_handed()
	server.handedness="Left" if left else "Right"
	server.set_animation_mirror(left)
	server.stamina.restore_full()
	driver.toss_height_bonus=toss_height
	driver.set_toss_carry_hand(toss_hands)
	driver.approach_delay_override=approach_delay
	var float_scale:float=attack.camp_swing.JUMP_FLOAT_TUCK_SCALE if style==1 else 1.
	attack.camp_swing.leg_tuck_scale=float_scale
	attack.camp_swing.body_finish_scale=float_scale
	attack.camp_swing.serve_arm_motion=true
	attack.camp_swing.follow_through_scale=.80
	attack.camp_swing.float_windup_bend=attack.camp_swing.JUMP_FLOAT_WINDUP_BEND if style==1 else 0.
	driver.toss_distance_override=toss_distance*(attack.camp_swing.JUMP_FLOAT_TOSS_SCALE if style==1 else 1.)
	if manual_mode: driver.toss_distance_override=Camp.CONTROLLER_TOSS_DISTANCE
	driver.jump_height=Profile.trained_jump_inches(server.attributes,"Serve jump")*.0254
	driver.cache_match_approach=true
	if style==0:
		driver.spin_enabled=true
		driver.set_sidespin([0.,.60,-.60][spin])
		driver.apply_spin_rating(values["Spin serve"])
	driver.test_speed_mps=serve_speed_mps()
	attack.camp_swing.serve_power_motion=attack.camp_swing.power_serve_motion(driver.test_speed_mps*3.6) if style==0 else 0.
	driver.reset()
	driver.configure_independent_toss(1.816 if style==0 else 1.562)
	if launch_toss:
		driver.serve()
		serve_replay.record(server,driver.ball,serve_meter(),0.)
	toss_readout.text="Toss apex   %.2f m"%driver.independent_toss_apex
	wait=0.
	readout.text="Hold A, then release on green" if manual_mode and not launch_toss else "Serving..."
	update_match_aim_preview()

func serve_left_handed() -> bool:
	if manual_mode and CareerSession.has_athlete():
		return CareerSession.profile().get("handedness","Right")=="Left"
	return left_handed

func set_manual_mode(enabled: bool) -> void:
	if manual_mode==enabled: return
	manual_mode=enabled
	update_serve_hud()
	frame_serve_camera()
	manual_toggle.set_pressed_no_signal(enabled)
	hand_picker.disabled=enabled
	hand_picker.select(int(serve_left_handed()))
	serve_indicators.participants=[server] if enabled else []
	var focus:=get_viewport().gui_get_focus_owner()
	if focus and enabled: focus.release_focus()
	start_rep(not enabled)

func _process(delta:float) -> void:
	if serve_replay.active: return
	CameraControls.move_camera(camera,-1,delta,false)
	camera.global_position=camera.global_position.clamp(Vector3(-15.,.75,MANUAL_CAMERA_BACK_LIMIT if manual_mode else -14.),Vector3(15.,12.,18.))
	if not is_instance_valid(driver): return
	if manual_mode:
		var flight:String=Camp.SPIN_LABELS[3 if style==1 else spin]
		var hands:String=["Right toss","Both hands","Left toss"][toss_hands]
		match_status.text=flight+"  /  "+hands if not rep_active and readout.text.begins_with("Hold") else readout.text
	var step:=minf(delta,.04)
	if wait>0.:
		wait-=delta
		if wait<=0.:
			var result:=readout.text
			start_rep(not manual_mode)
			if manual_mode: readout.text=result+" | Hold A"
		return
	if manual_mode:
		move_or_aim(step)
		if not rep_active:
			if serve_hold>=0.:
				serve_hold+=step
				if serve_hold>=Camp.SERVE_HOLD_SECONDS:
					start_rep()
			return
	if toss_live and strike_age<0.0 and forearm_reference.is_empty():
		for side in ["l","r"]:
			var rig: Skeleton3D = server.skeleton
			forearm_reference.append(rig.get_bone_pose_rotation(rig.find_bone("lowerarm_"+side)))
	step_jump_serve(step)
	if strike_age<0.0 and (not attack.jump.active or attack.jump.elapsed<=attack.jump.load_duration()):
		if preload("res://scripts/court_dimensions.gd").grounded_service_foot_over_line(server.skeleton,court_root):
			readout.text="Foot fault"
			wait=.85
	if toss_live and strike_age<0.0 and not forearm_reference.is_empty():
		delay_forearm_turn()
	if strike_age<0.0: hold_neutral_serve_wrists(serve_replay.frames.size()+1)
	serve_replay.record(server,driver.ball,serve_meter(),step)
	if wait>0.: serve_replay.rep_finished=true

func live_serve_error() -> float:
	if not toss_live: return Camp.SERVE_EARLY-.08
	var expected:float=attack.approach_expected_hit_at
	if not is_finite(expected): expected=attack.stage_start+attack.pin_arrival
	return attack.clock-(expected-Camp.SERVE_LATE)

func serve_meter() -> Dictionary:
	if serve_replay.active: return serve_replay.frame_meter
	if not manual_mode or not rep_active: return {}
	var released:=is_finite(release_error)
	var error:=release_error if released else live_serve_error()
	return PlayerRing.window_meter(error,Camp.SERVE_EARLY,Camp.SERVE_LATE,Camp.SERVE_PERFECT,released)

func move_or_aim(delta:float) -> void:
	var pads:=Input.get_connected_joypads()
	if pads.is_empty():
		if not rep_active: move_ready_server(Vector2.ZERO,delta)
		return
	var id:=pads[0]
	if not rep_active:
		move_ready_server(CameraControls.replay_stick(id,JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y),delta)
	elif strike_age>=0.:
		return
	var aim:=CameraControls.replay_stick(id,JOY_AXIS_LEFT_X if rep_active else JOY_AXIS_RIGHT_X,JOY_AXIS_LEFT_Y if rep_active else JOY_AXIS_RIGHT_Y)
	if aim.length_squared()==0.: return
	var aim_click:=JOY_BUTTON_LEFT_STICK if rep_active else JOY_BUTTON_RIGHT_STICK
	if Input.is_joy_button_pressed(id,Xbox.physical(aim_click)):
		aim_clearance=clampf(aim_clearance-aim.y*delta*1.25,.03,2.2)
		aim.y=0.
	aim_x=clampf(aim_x-aim.x*5.*delta,-Camp.AIM_HALF_WIDTH,Camp.AIM_HALF_WIDTH)
	aim_depth=clampf(aim_depth-aim.y*5.*delta,Camp.AIM_MIN_DEPTH,Camp.AIM_MAX_DEPTH)
	sliders.aim_x.set_value_no_signal(aim_x)
	sliders.aim_depth.set_value_no_signal(aim_depth)
	update_aim_marker()

func move_ready_server(move:Vector2,delta:float) -> void:
	var velocity:=Ground.screen_motion(Vector2(move.x,-move.y),camera.global_basis)*Ground.speed(false,false)
	var next:Vector3=(ready_station+velocity*delta).clamp(Vector3(-Camp.SERVE_STATION_HALF_WIDTH,.04,-12.),Vector3(Camp.SERVE_STATION_HALF_WIDTH,.04,-5.5))
	if next.is_equal_approx(ready_station):
		if ready_walking:
			ready_walking=false
			driver.serve_start=ready_station
			driver.reset()
			update_match_aim_preview()
		return
	ready_walking=true
	camera.position+=next-ready_station
	camera.position.z=maxf(camera.position.z,MANUAL_CAMERA_BACK_LIMIT)
	server.position=next
	ready_station=next
	server_spot=Vector2(next.x,next.z)
	server.play_ground_gait(velocity.length())
	server.animator.advance(delta)
	driver.hold_selected_toss_ball()
	update_server_marker()
	update_match_aim_preview()

func step_jump_serve(delta:float) -> void:
	if not toss_live:
		driver.step(delta)
		if not is_finite(driver.toss_released_at): return
		toss_live=true
		toss_age=driver.elapsed-driver.toss_released_at
		var origin:Vector3=driver.independent_toss_origin
		var motion:Vector3=driver.independent_toss_velocity
		attack.jump.max_height=driver.jump_height+.2032
		attack.personalized_contact=true
		attack.standing_contact=maxf(1.75,Profile.attack_standing_reach(server.attributes)-.14)
		attack.cpu_pin_attack=true
		attack.diagonal_entry=true
		attack.drill_speed_mps=Camp.SwingSpeed.serve_kmh(server,style==0)*pow(Camp.TOSS_POWER_STEP,style)/3.6
		var choices:=[attack.SpikeSpin.TOPSPIN,attack.SpikeSpin.LEFT,attack.SpikeSpin.RIGHT,attack.SpikeSpin.FLOAT]
		attack.setter=server
		attack.capture_ground_stride()
		var toss_stride:Dictionary=attack.stride_pose.duplicate()
		toss_plant_pose=toss_stride.duplicate()
		var rig:Skeleton3D=server.skeleton
		for joint in ["clavicle_l","upperarm_l","lowerarm_l","hand_l","clavicle_r","upperarm_r","lowerarm_r","hand_r"]:
			var bone:=rig.find_bone(joint)
			if bone>=0: toss_stride[bone]=rig.get_bone_pose(bone)
		attack.start_set(server,origin,motion,driver.preview_origin,serve_aim(),toss_age,false)
		var early_contact:Vector3=attack.find_approach_intercept(false,0)
		if early_contact.is_finite():
			var rise:float=attack.jump.flight_duration(attack.approach_jump_height()*attack.approach_jump_effectiveness(),true)*.54+attack.approach_takeoff_lead()
			var contact_at:float=attack.approach_contact_time(early_contact,attack.approach_jump_height())
			rep_delay=minf(rep_delay,maxf(0.,contact_at-rise-SERVE_PLANT_TIME-.05))
		attack.stride_pose=toss_stride
		attack.stride_age=0.
		attack.attack_contact_lean=Vector2(0.,deg_to_rad(-9.))
		server.play_action("idle",.18)
		attack.selected_spike_spin=choices[rep_spin] if style==0 else attack.SpikeSpin.FLOAT
		return
	toss_age+=delta
	if strike_age<0.:
		attack.approach_space_held=toss_age>=rep_delay
		step_set_attack(delta)
		if strike_age>=0.: return
		driver.ball.position=driver.independent_toss_point(toss_age)
		if serve_gaze.target==null and attack.jump.active and attack.jump.elapsed>attack.jump.load_duration():
			serve_gaze.target=driver.ball
		if style==0:
			driver.rotate_toss(driver.ball,driver.forward,delta)
		if toss_age>=driver.independent_toss_floor and not attack.jump.active:
			readout.text="Missed toss"
			wait=.65
		return
	strike_age+=delta
	step_set_attack(delta)
	var time:=minf(strike_age,strike_floor)
	driver.ball.position=Net.after_hit(strike_net,time) if not strike_net.is_empty() and time>=strike_net.time else strike_path(time)
	if not strike_spin.is_zero_approx():
		driver.ball.rotate(strike_spin.normalized(),TAU*strike_spin.length()*delta)
	if strike_age>=strike_floor+.25: wait=.65

func step_set_attack(delta:float) -> void:
	var rig:Skeleton3D=server.skeleton
	var arms:=[rig.find_bone("upperarm_l"),rig.find_bone("upperarm_r"),rig.find_bone("lowerarm_l"),rig.find_bone("lowerarm_r")]
	var previous:Array[Quaternion]=[]
	var ground_axes:Array[Quaternion]=[]
	if attack.jump.active and attack.jump.elapsed<=attack.jump.load_duration():
		for bone in arms: ground_axes.append(rig.get_bone_global_pose(bone).basis.get_rotation_quaternion())
	for bone in arms: previous.append(rig.get_bone_pose_rotation(bone))
	if not attack.jump.active:
		server.animator.advance(delta)
		if attack.stage==attack.Stage.SET:
			for bone:int in toss_plant_pose: rig.set_bone_pose(bone,toss_plant_pose[bone])
			if toss_age<.27 and not attack.approach_space_held:
				var bones:Array=[]
				for bone in rig.get_bone_count(): bones.append(rig.get_bone_pose(bone))
				driver.apply_toss_hand_override(bones,rig,server.get_pose_author(),driver.toss_release_time()+toss_age)
				var toss_weight := 1.0-smoothstep(.14,.27,toss_age)
				for bone in rig.get_bone_count():
					var base := rig.get_bone_pose_rotation(bone)
					rig.set_bone_pose_rotation(bone,base.slerp(bones[bone].basis.get_rotation_quaternion(),toss_weight))
	var was_grounded: bool = not attack.jump.active or attack.jump.elapsed <= attack.jump.load_duration()
	attack.tick_attack(delta)
	if not attack.jump.active and strike_age<0.: return
	var air_age: float = attack.jump.elapsed-attack.jump.load_duration()
	if was_grounded and air_age>0.0 and strike_age<0.0:
		lift_entry.assign(ground_axes)
	var lift_blend := smoothstep(0.0,.14,air_age)
	var pace_weight:=smoothstep(12.,36.,float(driver.test_speed_mps))
	var arm_rating:=clampf(float(server.attributes["Arm swing"])/100.,0.,1.)
	var drive_weight:=maxf(pace_weight,arm_rating)
	var driving:=is_finite(attack.swing_drive_started)
	var upper_rate:=lerpf(420.,1350.,drive_weight)
	if driving: upper_rate=lerpf(360.,2950.,drive_weight)+500.*attack.camp_swing.serve_power_motion
	if not lift_entry.is_empty() and strike_age<0.:
		upper_rate=lerpf(480.,upper_rate,smoothstep(.10,.22,air_age))
	for index in arms.size():
		var goal:=rig.get_bone_pose_rotation(arms[index])
		if not lift_entry.is_empty() and strike_age<0.0 and lift_blend<1.0:
			var parent_basis := rig.get_bone_global_pose(rig.get_bone_parent(arms[index])).basis.orthonormalized()
			var entry := parent_basis.get_rotation_quaternion().inverse()*lift_entry[index]
			goal=entry.slerp(goal,lift_blend)
			rig.set_bone_pose_rotation(arms[index],goal)
		var radians:=previous[index].angle_to(goal)
		var budget:=deg_to_rad(upper_rate if index<2 else upper_rate+lerpf(90.,400.,drive_weight))*delta
		if radians>budget: rig.set_bone_pose_rotation(arms[index],previous[index].slerp(goal,budget/radians))

	if attack.jump.active and strike_age<0.0:
		var plant_phase: float = attack.jump.elapsed/maxf(.001,attack.jump.load_duration())
		var paired := smoothstep(.42,.65,plant_phase)*(1.0-smoothstep(.045,.165,air_age))
		if paired>0.0:
			mirror_serve_lift(rig,paired)

func hold_neutral_serve_wrists(frame: int) -> void:
	var hold := smoothstep(60.,65.,frame)*(1.-smoothstep(70.,76.,frame))
	if hold<=0.: return
	var rig: Skeleton3D = server.skeleton
	for side in ["l","r"]:
		var wrist := rig.find_bone("hand_"+side)
		var neutral := rig.get_bone_rest(wrist).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(wrist,rig.get_bone_pose_rotation(wrist).slerp(neutral,hold))

func delay_forearm_turn() -> void:
	var next_frame := serve_replay.frames.size()+1
	var release := smoothstep(75.0,84.0,float(next_frame))
	if release>=1.0: return
	var rig: Skeleton3D = server.skeleton
	for i in 2:
		var side := "l" if i==0 else "r"
		var elbow := rig.find_bone("lowerarm_"+side)
		var wrist := rig.find_bone("hand_"+side)
		var axis := rig.get_bone_pose_position(wrist).normalized()
		var goal := rig.get_bone_pose_rotation(elbow)
		var reference := forearm_reference[i]
		var aligned := Quaternion(reference*axis,goal*axis)*reference
		rig.set_bone_pose_rotation(elbow,aligned.slerp(goal,release).normalized())

func mirror_serve_lift(rig: Skeleton3D, weight: float) -> void:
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

func strike_path(time:float) -> Vector3:
	return strike_point+strike_motion*time+strike_acceleration*.5*time*time

func serve_speed_mps() -> float:
	if style==1: return Camp.SwingSpeed.serve_kmh(server,false)*Camp.TOSS_POWER_STEP/3.6
	return Camp.SwingSpeed.jump_spin_launch_kmh(server)/3.6

func on_set_attack(_actor:Node3D,point:Vector3,_motion:Vector3,_spins:float) -> void:
	if manual_mode and not is_finite(release_error): release_error=Camp.SERVE_LATE+.04
	var target:=serve_aim()
	strike_age=0.
	update_match_aim_preview()
	strike_point=point
	var spinning:=style==0
	var power:=Camp.serve_timing_power(release_error) if manual_mode else 1.
	var spin_rating:=clampf(float(server.attributes["Spin serve"])/100.,0.,1.)
	var spin_rps:=maxf(attack.spike_topspin_rps,lerpf(2.5,7.0,spin_rating)*power)
	var path:=solve_serve_path(point,target,power,attack.struck_spike_spin,spin_rps)
	strike_acceleration=path.acceleration
	strike_motion=path.motion
	if spinning: attack.camp_swing.serve_power_motion=attack.camp_swing.power_serve_motion(strike_motion.length()*3.6)
	attack.camp_swing.follow_through_scale=lerpf(.80,.62,attack.camp_swing.serve_power_motion)
	var spin_gain:=lerpf(1.15,1.85,float(server.attributes["Spin serve"])/100.)
	strike_spin=SpikeSpin.rotation_axis(strike_motion,attack.struck_spike_spin)*spin_rps*spin_gain if spinning else Vector3.ZERO
	strike_floor=path.duration
	if manual_mode and Flight.black_timing(release_error,Camp.SERVE_EARLY,Camp.SERVE_LATE):
		strike_motion=Flight.mistimed_velocity(target-point,strike_motion,strike_motion.length(),release_error<0.)
		strike_floor=Flight.landing_time(point,strike_motion,-strike_acceleration.y)
	strike_net=Net.first_hit(strike_path,0.,strike_floor)
	if not strike_net.is_empty(): strike_floor=strike_net.end_time
	driver.ball.position=point
	readout.text="%.0f km/h   |   %.1f spins/s"%[strike_motion.length()*3.6,strike_spin.length()]
	if manual_mode:
		var grade:="Perfect" if absf(release_error)<=Camp.SERVE_PERFECT else ("Early" if release_error<0. else "Late")
		readout.text=grade+" | "+readout.text

func solve_serve_path(point:Vector3,target:Vector3,power:float,spin_choice:int,spin_rps:float) -> Dictionary:
	var spinning:=style==0
	var pace:=float(driver.test_speed_mps)*power
	target=Camp.serve_target_at_pace(target,spinning,pace)
	if not spinning: pace*=Camp.float_depth_power(target)
	var gravity:=Vector3.DOWN*Flight.GRAVITY
	var acceleration:=gravity
	if spinning:
		var bend:Vector3=SpikeSpin.curve(target-point,spin_choice,minf(13.,spin_rps)*.52)
		var arm_swing:=clampf(float(server.attributes["Arm swing"])/100.,0.,1.)
		var side_curve:=2.25*SERVE_CURVE*lerpf(.08,1.,arm_swing)
		acceleration+=Vector3(bend.x*side_curve,bend.y,bend.z*side_curve)
	var offset:Vector3=target-point
	var crossing_fraction:=clampf((Net.NET_Z-point.z)/maxf(.001,offset.z),.01,.99)
	var rise:=maxf(0.,Net.NET_TOP+Net.RADIUS+aim_clearance-lerpf(point.y,target.y,crossing_fraction))
	var net_factor:=crossing_fraction*(1.-crossing_fraction)
	var skill:=clampf(float(server.attributes["Arm swing"])/100.,0.,1.)

	var desired_time:=maxf(.3,Flight.strike_time(offset,acceleration,pace))
	var needed_drop:=2.*rise/maxf(.01,net_factor*desired_time*desired_time)
	var dip_limit:=lerpf(29.,58.,smoothstep(.80,1.0,skill)) if spinning else 14.
	acceleration.y=-maxf(-acceleration.y,minf(dip_limit,needed_drop))
	var clearance_time:=sqrt(2.*rise/maxf(.01,-acceleration.y*net_factor))
	var travel_time:=maxf(desired_time,clearance_time)
	return {"acceleration":acceleration,"motion":offset/travel_time-acceleration*.5*travel_time,"duration":travel_time}

func update_match_aim_preview() -> void:
	if not is_instance_valid(driver): return
	var visible_:=manual_mode and strike_age<0.
	driver.aim_ring.visible=visible_
	driver.path_preview.visible=visible_
	if not visible_:
		toss_guide.hide()
		return
	if not driver.path_preview.multimesh:
		driver.build_aim_preview()
		driver.aim_ring.material_override.albedo_color=Color("64cfff")
	var shift:Vector3=Vector3.ZERO if rep_active else ready_station-driver.serve_start
	var point:Vector3=driver.preview_origin+shift
	toss_guide.show_path(driver.independent_toss_origin+shift,point,driver.independent_toss_apex)
	var target:=serve_aim()
	var inputs:=[point,target,style,spin,driver.test_speed_mps,aim_clearance]
	if inputs==aim_preview_inputs: return
	aim_preview_inputs=inputs
	var path:=solve_serve_path(point,target,1.,spin if style==0 else SpikeSpin.FLOAT,8.)
	var dots:MultiMesh=driver.path_preview.multimesh
	var count:int=driver.PREVIEW_DOTS
	if dots.instance_count!=count: dots.instance_count=count
	for i in count:
		var time:float=path.duration*(i+1)/float(count)
		var at:Vector3=point+path.motion*time+path.acceleration*.5*time*time
		dots.set_instance_transform(i,Transform3D(Basis.IDENTITY,at))
	var landing:=Camp.serve_target_at_pace(target,style==0,driver.test_speed_mps)
	driver.aim_ring.position=Vector3(landing.x,.062,landing.z)

func serve_aim() -> Vector3:
	return Vector3(aim_x,Flight.FLOOR,Net.NET_Z+aim_depth)

func update_aim_marker() -> void:
	aim_marker.position=Vector3(aim_x,.075,Net.NET_Z+aim_depth)
	update_match_aim_preview()

func server_start() -> Vector3:
	if server_spot.is_finite(): return Vector3(server_spot.x,.04,server_spot.y)
	return Vector3(3.2,.04,-8.15 if style==0 else -7.4)

func update_server_marker() -> void:
	var spot:=server_start()
	server_marker.position=Vector3(spot.x,.075,spot.z)

func save_settings() -> void:
	StorySession.save_drill_setup("cpu_serve_lab",{
		"style":style,"spin":spin,"left_handed":left_handed,"toss_hands":toss_hands,"absolute_toss_hand":true,"skills":values,"height":toss_height,"delay":approach_delay,"distance":toss_distance,
		"aim_x":aim_x,"depth":aim_depth,"station":server_spot,"chamber_extra_bend":chamber_extra_bend,
	})

func restore_settings() -> void:
	var settings:=StorySession.load_drill_setup("cpu_serve_lab")
	chamber_extra_bend=clampf(float(settings.get("chamber_extra_bend",10.0)),MIN_CHAMBER_BEND,MAX_CHAMBER_BEND)
	style=1 if int(settings.get("style",0))==1 or int(settings.get("spin",0))==3 else 0
	spin=clampi(int(settings.get("spin",0)),0,2)
	left_handed=bool(settings.get("left_handed",false))
	toss_hands=clampi(int(settings.get("toss_hands",1 if style==1 else 0)),0,2)
	if left_handed and not settings.get("absolute_toss_hand",false): toss_hands=2-toss_hands
	values.merge(settings.get("skills",{}),true)
	toss_height=clampf(float(settings.get("height",toss_height)),Camp.TOSS_HEIGHT_MIN,Camp.TOSS_HEIGHT_MAX)
	approach_delay=float(settings.get("delay",approach_delay))
	toss_distance=float(settings.get("distance",toss_distance))
	aim_x=float(settings.get("aim_x",aim_x))
	aim_depth=float(settings.get("depth",aim_depth))
	server_spot=settings.get("station",Vector2.INF)

func drag_court_marker(mouse:Vector2) -> void:
	var hit=Plane(Vector3.UP,.04).intersects_ray(camera.project_ray_origin(mouse),camera.project_ray_normal(mouse))
	if hit==null: return
	if dragging==1:
		server_spot=Vector2(clampf(hit.x,-Camp.SERVE_STATION_HALF_WIDTH,Camp.SERVE_STATION_HALF_WIDTH),clampf(hit.z,-12.,-5.5))
		update_server_marker()
	elif dragging==2:
		sliders.aim_x.set_value_no_signal(clampf(hit.x,-Camp.AIM_HALF_WIDTH,Camp.AIM_HALF_WIDTH))
		sliders.aim_depth.set_value_no_signal(clampf(hit.z-Net.NET_Z,Camp.AIM_MIN_DEPTH,Camp.AIM_MAX_DEPTH))
		aim_x=sliders.aim_x.value
		aim_depth=sliders.aim_depth.value
		sliders.aim_x.value_changed.emit(aim_x)
		sliders.aim_depth.value_changed.emit(aim_depth)

func select_toss_hands(hand:int) -> void:
	toss_hands=hand
	toss_picker.select(hand)
	save_settings()
	if not is_instance_valid(driver) or rep_active: return
	driver.set_toss_carry_hand(toss_hands)
	if ready_walking: driver.hold_selected_toss_ball()
	else: start_rep(false)

func handle_serve_buttons(event:InputEventJoypadButton) -> bool:
	var button:=event.button_index
	for logical in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_START,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		if Xbox.physical(logical)==event.button_index:
			button=logical
			break
	if button==JOY_BUTTON_START: return false
	var flight:=Camp.flight_button(button)
	var toss:=Camp.toss_button(button)
	var bumper:=button in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]
	if flight<0 and toss<0 and button!=JOY_BUTTON_A and not bumper: return false
	if not manual_mode:
		if not event.pressed: return false
		set_manual_mode(true)
	if button==JOY_BUTTON_A:
		if event.pressed and not rep_active:
			serve_hold=0.
		elif not event.pressed:
			serve_hold=-1.
			if rep_active and strike_age<0. and not is_finite(release_error):
				release_error=live_serve_error()
				if style==0: attack.camp_swing.serve_power_motion=attack.camp_swing.power_serve_motion(driver.test_speed_mps*Camp.serve_timing_power(release_error)*3.6)
		return true
	if not event.pressed or rep_active: return true
	if bumper:
		sliders.toss_height.value=Camp.toss_height_adjusted(toss_height,1 if button==JOY_BUTTON_RIGHT_SHOULDER else -1)
		start_rep(false)
		readout.text="Hold A, then release on green"
	if flight>=0:
		flight_picker.select(flight)
		spin=flight if flight<3 else 0
		change_style(int(flight==3))
	if toss>=0: select_toss_hands(toss)
	return true

func _input(event:InputEvent) -> void:
	if serve_replay.active: return
	if event is InputEventJoypadButton and handle_serve_buttons(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and dragging!=0:
			dragging=0
			save_settings()
			get_viewport().set_input_as_handled()
			return
		if elbow_panel.get_global_rect().has_point(event.position): return
		if is_instance_valid(controls_panel) and controls_panel.visible and controls_panel.get_global_rect().has_point(event.position): return
		if event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			var mouse:Vector2=event.position
			var feet:=server_marker.global_position
			var torso:Vector3=server.global_position+Vector3.UP
			if (not camera.is_position_behind(torso) and camera.unproject_position(torso).distance_to(mouse)<42.) or (not camera.is_position_behind(feet) and camera.unproject_position(feet).distance_to(mouse)<30.):
				dragging=1
			elif not camera.is_position_behind(aim_marker.global_position) and camera.unproject_position(aim_marker.global_position).distance_to(mouse)<36.:
				dragging=2
			if dragging!=0: get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion and dragging!=0:
		drag_court_marker(event.position)
		get_viewport().set_input_as_handled()
		return
	if CameraControls.mouse_camera(camera,event): get_viewport().set_input_as_handled()

func toggle_serve_lab_controls() -> void:
	set_manual_mode(not manual_mode)

func can_toggle_match_replay() -> bool:
	return serve_replay.can_open()

func toggle_match_replay() -> void:
	serve_replay.open(server,driver.ball,camera)
	if not serve_replay.active: return
	controls_panel.hide()
	match_rail.hide()
	aim_marker.hide()
	server_marker.hide()
	driver.aim_ring.hide()
	driver.path_preview.hide()
	toss_guide.hide()

func leave_replay_for_pause() -> void:
	if not serve_replay.active: return
	serve_replay.close()
	update_serve_hud()
	update_match_aim_preview()
