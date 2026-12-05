extends Control

const MatchAttack := preload("res://scripts/match_attack.gd")
const Player := preload("res://scripts/volleyball_player.gd")
const Venue := preload("res://scripts/match_venue.gd")
const Camp := preload("res://scripts/serving_camp.gd")
const Profile := preload("res://scripts/player_profile.gd")
const CameraControls := preload("res://scripts/replay_controls.gd")
const Flight := preload("res://scripts/pass_flight.gd")
const Net := preload("res://scripts/net_collision.gd")
const SERVE_PLANT_TIME := .38
const SERVE_CURVE := 4.0
const Styles := ["Jump spin","Jump float","Standing float","Underhand"]
const Skills := {"vertical_in":36.0,"Serve jump":75.0,"Arm swing":80.0,"Strength":80.0,"Spin serve":85.0}

var court_root := Node3D.new()
var camera := Camera3D.new()
var server:Node3D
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
var strike_net:Dictionary={}
var rep_delay:=0.0
var rep_spin:=0
var aim_x:=0.0
var aim_depth:=6.35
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
var values:=Skills.duplicate()
var toss_height:=0.0
var approach_delay:=0.69
var toss_distance:=1.15
var wait:=0.0
var readout:Label
var toss_readout:Label
var spin_picker:OptionButton
var controls_panel:PanelContainer
var rows:Dictionary={}

func _ready() -> void:
	restore_settings()
	add_child(court_root)
	Venue.build(court_root,0,0)
	server=Player.new()
	court_root.add_child(server)
	preload("res://scripts/practice_kit.gd").apply(server,false,0,false)
	court_root.add_child(camera)
	var station:=server_start()
	camera.position=station+Vector3(-6.8,3.4,1.35)
	camera.look_at(station+Vector3(.55,2.40,1.25))
	camera.fov=54.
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
	attack=MatchAttack.new()
	court_root.add_child(attack)
	attack.configure_for_match(server,readout)
	attack.front_lift_from_plant=true
	attack.maximum_approach_steps=2
	attack.approach_radius_bonus=.55
	attack.minimum_serve_plant=SERVE_PLANT_TIME
	attack.struck.connect(on_set_attack)
	change_style(style)

func build_controls() -> void:
	var panel:=PanelContainer.new()
	controls_panel=panel
	panel.offset_left=16
	panel.offset_top=50
	panel.offset_right=324
	panel.offset_bottom=minf(size.y-16.,490.)
	resized.connect(func(): panel.offset_bottom=minf(size.y-16.,490.))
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
	var style_picker:=OptionButton.new()
	for label in Styles: style_picker.add_item(label)
	style_picker.select(style)
	style_picker.item_selected.connect(change_style)
	column.add_child(style_picker)
	spin_picker=OptionButton.new()
	for label in ["Topspin","Topspin + left curve","Topspin + right curve","No spin"]:
		spin_picker.add_item(label)
	spin_picker.select(spin)
	spin_picker.item_selected.connect(func(value:int):
		spin=value
		save_settings())
	column.add_child(spin_picker)
	var handedness:=OptionButton.new()
	handedness.add_item("Right-handed")
	handedness.add_item("Left-handed")
	handedness.select(int(left_handed))
	handedness.item_selected.connect(func(value:int):
		left_handed=value==1
		save_settings())
	column.add_child(handedness)
	toss_picker=OptionButton.new()
	for label in ["Toss: single hand","Toss: both hands","Toss: opposite hand"]: toss_picker.add_item(label)
	toss_picker.item_selected.connect(func(value:int):
		toss_hands=value
		save_settings())
	column.add_child(toss_picker)
	make_slider(column,"toss_height","Toss height","m",-2.,1.8,.05,toss_height)
	make_slider(column,"approach_delay","Approach delay","s",0.,1.40,.01,approach_delay)
	make_slider(column,"toss_distance","Toss distance","m",.30,3.00,.05,toss_distance)
	make_slider(column,"aim_x","Aim left / right","m",-4.,4.,.1,aim_x)
	make_slider(column,"aim_depth","Aim beyond net","m",1.,8.7,.1,aim_depth)
	make_slider(column,"vertical_in","Vertical jump","in",24.,48.,.25,values.vertical_in)
	for skill in ["Serve jump","Arm swing","Strength","Spin serve"]:
		make_slider(column,skill,skill,"",0.,100.,1.,values[skill])
	toss_readout=Label.new()
	column.add_child(toss_readout)
	readout=Label.new()
	column.add_child(readout)
	var back:=Button.new()
	back.text="Main menu"
	back.pressed.connect(func(): MenuPresentation.load_scene("res://scenes/main.tscn"))
	column.add_child(back)
	style_picker.grab_focus()

func make_slider(column:VBoxContainer,key:String,title:String,unit:String,minimum:float,maximum:float,step_:float,initial:float) -> void:
	var row:=HBoxContainer.new()
	column.add_child(row)
	rows[key]=row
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
	if style in [0,1]:
		driver.cpu_match_serve=true
		driver.independent_toss=true
		driver.compact_toss=style==0
		if style==1: driver.toss_stride=1.0
	court_root.add_child(driver)
	driver.configure(server,server_start())
	driver.aim(serve_aim())
	spin_picker.disabled=style!=0
	toss_picker.visible=style!=3
	toss_picker.select(toss_hands if toss_hands>=0 else [0,1,2,2][style])
	rows.toss_height.visible=style!=3
	rows.approach_delay.visible=style in [0,1]
	rows.toss_distance.visible=style in [0,1]
	rows.vertical_in.visible=style in [0,1]
	rows["Serve jump"].visible=style in [0,1]
	rows["Spin serve"].visible=style==0
	sliders.toss_height.min_value=-2. if style in [0,1] else -.35
	update_server_marker()
	save_settings()
	start_rep()

func start_rep() -> void:
	toss_live=false
	toss_age=0.
	strike_age=-1.
	strike_net.clear()
	toss_plant_pose.clear()
	rep_delay=approach_delay
	rep_spin=spin
	driver.serve_start=server_start()
	driver.aim(serve_aim())
	attack.enabled=false
	for skill in values: server.attributes[skill]=values[skill]
	server.handedness="Left" if left_handed else "Right"
	server.set_animation_mirror(left_handed)
	server.stamina.restore_full()
	if style!=3:
		driver.toss_height_bonus=toss_height
		driver.toss_hand_override=toss_hands if toss_hands>=0 else [0,1,2,2][style]
	if style in [0,1]:
		driver.approach_delay_override=approach_delay
		driver.toss_distance_override=toss_distance
		driver.jump_height=Profile.trained_jump_inches(server.attributes,"Serve jump")*.0254
		driver.cache_match_approach=true
	if style==0:
		driver.spin_enabled=spin!=3
		driver.set_sidespin([0.,.30,-.30,0.][spin]*minf(SERVE_CURVE,2.))
		driver.apply_spin_rating(values["Spin serve"])
	driver.test_speed_mps=Camp.SwingSpeed.serve_kmh(server,style==0 and spin!=3)*pow(Camp.TOSS_POWER_STEP,style)/3.6
	driver.reset()
	if style in [0,1]:
		driver.configure_independent_toss(1.816 if style==0 else 1.562)
	driver.serve()
	toss_readout.visible=style!=3
	if style in [0,1]:
		toss_readout.text="Toss apex   %.2f m"%driver.independent_toss_apex
	elif style!=3:
		var arc:float=driver.toss_curve_height()
		var release:float=driver.toss_origin.y
		var contact:float=driver.preview_origin.y
		var apex_at:=clampf(.5+(contact-release)/maxf(.001,8.*arc),0.,1.)
		toss_readout.text="Toss apex   %.2f m"%[lerpf(release,contact,apex_at)+4.*arc*apex_at*(1.-apex_at)]
	wait=0.
	readout.text="Serving..."

func _process(delta:float) -> void:
	CameraControls.move_camera(camera,-1,delta,false)
	camera.global_position=camera.global_position.clamp(Vector3(-15.,.75,-14.),Vector3(15.,12.,18.))
	if not is_instance_valid(driver): return
	if wait>0.:
		wait-=delta
		if wait<=0.: start_rep()
		return
	var step:=minf(delta,.04)
	if style in [0,1]:
		step_jump_serve(step)
		return
	var before:float=driver.contact_clock
	driver.step(step)
	if not is_finite(before) and is_finite(driver.contact_clock):
		readout.text="%.0f km/h   |   %.1f spins/s"%[driver.velocity.length()*3.6,driver.reception_spin_rps()]
	if driver.elapsed<0.: wait=.65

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
		attack.drill_speed_mps=driver.test_speed_mps
		var choices:=[attack.SpikeSpin.TOPSPIN,attack.SpikeSpin.LEFT,attack.SpikeSpin.RIGHT,attack.SpikeSpin.FLOAT]
		attack.setter=server
		attack.capture_ground_stride()
		var toss_stride:Dictionary=attack.stride_pose.duplicate()
		toss_plant_pose=toss_stride.duplicate()
		var rig:Skeleton3D=server.skeleton
		for joint in ["clavicle_l","upperarm_l","lowerarm_l","hand_l","clavicle_r","upperarm_r","lowerarm_r","hand_r"]:
			var bone:=rig.find_bone(joint)
			if bone>=0: toss_stride[bone]=rig.get_bone_pose(bone)
		attack.start_set(server,origin,motion,driver.preview_origin,driver.target,toss_age,false)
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
		if style==0 and rep_spin!=3:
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
	for bone in arms: previous.append(rig.get_bone_pose_rotation(bone))
	if not attack.jump.active:
		server.animator.advance(delta)
		if attack.stage==attack.Stage.SET:
			for bone:int in toss_plant_pose: rig.set_bone_pose(bone,toss_plant_pose[bone])
			if toss_age<.27 and not attack.approach_space_held:
				var bones:Array=[]
				for bone in rig.get_bone_count(): bones.append(rig.get_bone_pose(bone))
				driver.apply_toss_hand_override(bones,rig,server.get_pose_author(),driver.toss_release_time()+toss_age)
				for bone in rig.get_bone_count(): rig.set_bone_pose_rotation(bone,bones[bone].basis.get_rotation_quaternion())
	attack.tick_attack(delta)
	if not attack.jump.active and strike_age<0.: return
	for index in arms.size():
		var goal:=rig.get_bone_pose_rotation(arms[index])
		var radians:=previous[index].angle_to(goal)
		var upper_rate:=1600. if is_finite(attack.swing_drive_started) else 1100.
		var budget:=deg_to_rad(upper_rate if index<2 else upper_rate+400.)*delta
		if radians>budget: rig.set_bone_pose_rotation(arms[index],previous[index].slerp(goal,budget/radians))

func strike_path(time:float) -> Vector3:
	return strike_point+strike_motion*time+strike_acceleration*.5*time*time

func on_set_attack(_actor:Node3D,point:Vector3,motion:Vector3,_spins:float) -> void:
	strike_age=0.
	strike_point=point
	var spinning:=style==0 and rep_spin!=3
	var gravity:=Vector3.DOWN*Flight.GRAVITY
	strike_acceleration=gravity
	if spinning:
		var bend:Vector3=attack.spike_acceleration(driver.target-point,attack.struck_spike_spin)-gravity
		var arm_swing:=clampf(float(server.attributes["Arm swing"])/100.,0.,1.)
		var side_curve:=2.25*SERVE_CURVE*lerpf(.08,1.,arm_swing)
		strike_acceleration+=Vector3(bend.x*side_curve,bend.y,bend.z*side_curve)
	var offset:Vector3=driver.target-point
	var crossing_fraction:=clampf((Net.NET_Z-point.z)/maxf(.001,offset.z),.01,.99)
	var rise:=maxf(0.,Net.NET_TOP+Net.RADIUS+.08-lerpf(point.y,driver.target.y,crossing_fraction))
	var net_factor:=crossing_fraction*(1.-crossing_fraction)
	var pace:=maxf(float(driver.test_speed_mps),motion.length())
	var skill:=clampf(float(server.attributes["Arm swing"])/100.,0.,1.)
	if style==0:
		var kmh:=lerpf(45.,85.,skill*2.) if skill<=.5 else 85.+45.*pow((skill-.5)*2.,1.30)
		var support:=lerpf(.85,1.,(.7*float(server.attributes["Spin serve"])+.3*float(server.attributes.Strength))/100.)
		pace=kmh*support/3.6
	var desired_time:=maxf(.3,Flight.strike_time(offset,strike_acceleration,pace))
	var needed_drop:=2.*rise/maxf(.01,net_factor*desired_time*desired_time)
	var dip_limit:=lerpf(29.,58.,smoothstep(.80,1.0,skill)) if spinning else 14.
	strike_acceleration.y=-maxf(-strike_acceleration.y,minf(dip_limit,needed_drop))
	var clearance_time:=sqrt(2.*rise/maxf(.01,-strike_acceleration.y*net_factor))
	var travel_time:=maxf(desired_time,clearance_time)
	strike_motion=offset/travel_time-strike_acceleration*.5*travel_time
	var spin_gain:=lerpf(1.15,1.85,float(server.attributes["Spin serve"])/100.)
	strike_spin=attack.strike_angular_velocity(strike_motion)*spin_gain if spinning else Vector3.ZERO
	strike_floor=travel_time
	strike_net=Net.first_hit(strike_path,0.,strike_floor)
	if not strike_net.is_empty(): strike_floor=strike_net.end_time
	driver.ball.position=point
	readout.text="%.0f km/h   |   %.1f spins/s"%[strike_motion.length()*3.6,strike_spin.length()]

func serve_aim() -> Vector3:
	return Vector3(aim_x,Flight.FLOOR,Net.NET_Z+aim_depth)

func update_aim_marker() -> void:
	aim_marker.position=Vector3(aim_x,.075,Net.NET_Z+aim_depth)

func server_start() -> Vector3:
	if server_spot.is_finite(): return Vector3(server_spot.x,.04,server_spot.y)
	return Vector3(3.2 if style in [0,1] else 0.,.04,[-8.15,-7.4,-6.4,-6.4][style])

func update_server_marker() -> void:
	var spot:=server_start()
	server_marker.position=Vector3(spot.x,.075,spot.z)

func save_settings() -> void:
	StorySession.save_drill_setup("cpu_serve_lab",{
		"style":style,"spin":spin,"left_handed":left_handed,"toss_hands":toss_hands,"skills":values,"height":toss_height,"delay":approach_delay,"distance":toss_distance,
		"aim_x":aim_x,"depth":aim_depth,"station":server_spot,
	})

func restore_settings() -> void:
	var settings:=StorySession.load_drill_setup("cpu_serve_lab")
	style=clampi(int(settings.get("style",0)),0,3)
	spin=clampi(int(settings.get("spin",0)),0,3)
	left_handed=bool(settings.get("left_handed",false))
	toss_hands=clampi(int(settings.get("toss_hands",-1)),-1,2)
	values.merge(settings.get("skills",{}),true)
	toss_height=clampf(float(settings.get("height",toss_height)),-2.,1.8)
	approach_delay=float(settings.get("delay",approach_delay))
	toss_distance=float(settings.get("distance",toss_distance))
	aim_x=float(settings.get("aim_x",aim_x))
	aim_depth=float(settings.get("depth",aim_depth))
	server_spot=settings.get("station",Vector2.INF)

func drag_court_marker(mouse:Vector2) -> void:
	var hit=Plane(Vector3.UP,.04).intersects_ray(camera.project_ray_origin(mouse),camera.project_ray_normal(mouse))
	if hit==null: return
	if dragging==1:
		server_spot=Vector2(clampf(hit.x,-4.4,4.4),clampf(hit.z,-12.,-5.5))
		update_server_marker()
	elif dragging==2:
		sliders.aim_x.set_value_no_signal(clampf(hit.x,-4.,4.))
		sliders.aim_depth.set_value_no_signal(clampf(hit.z-Net.NET_Z,1.,8.7))
		aim_x=sliders.aim_x.value
		aim_depth=sliders.aim_depth.value
		sliders.aim_x.value_changed.emit(aim_x)
		sliders.aim_depth.value_changed.emit(aim_depth)

func _input(event:InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and dragging!=0:
			dragging=0
			save_settings()
			get_viewport().set_input_as_handled()
			return
		if is_instance_valid(controls_panel) and controls_panel.get_global_rect().has_point(event.position): return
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

func _unhandled_input(event:InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		MenuPresentation.load_scene("res://scenes/main.tscn")
