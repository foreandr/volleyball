extends Control

const Player := preload("res://scripts/volleyball_player.gd")
const Venue := preload("res://scripts/match_venue.gd")
const Camp := preload("res://scripts/serving_camp.gd")
const Profile := preload("res://scripts/player_profile.gd")
const CameraControls := preload("res://scripts/replay_controls.gd")
const Flight := preload("res://scripts/pass_flight.gd")
const Styles := ["Jump spin","Jump float","Standing float","Underhand"]
const Skills := {"vertical_in":36.0,"Serve jump":75.0,"Arm swing":80.0,"Strength":80.0,"Spin serve":85.0}

var court_root := Node3D.new()
var camera := Camera3D.new()
var server:Node3D
var driver:Node3D
var style:=0
var spin:=0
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
	add_child(court_root)
	Venue.build(court_root,0,0)
	server=Player.new()
	court_root.add_child(server)
	preload("res://scripts/practice_kit.gd").apply(server,false,0,false)
	court_root.add_child(camera)
	camera.position=Vector3(6.7,3.8,-10.1)
	camera.look_at(Vector3(-.4,2.35,-4.95))
	camera.fov=48.
	camera.current=true
	build_controls()
	change_style(0)

func build_controls() -> void:
	var panel:=PanelContainer.new()
	controls_panel=panel
	panel.position=Vector2(24,34)
	panel.custom_minimum_size.x=315
	panel.add_theme_stylebox_override("panel",MenuPresentation.box(Color("112534ed"),Color("6de4d1"),3))
	add_child(panel)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	panel.add_child(column)
	MenuPresentation.section_label(column,"CPU SERVE LAB")
	var style_picker:=OptionButton.new()
	for label in Styles: style_picker.add_item(label)
	style_picker.item_selected.connect(change_style)
	column.add_child(style_picker)
	spin_picker=OptionButton.new()
	for label in ["Topspin","Topspin + left curve","Topspin + right curve","No spin"]:
		spin_picker.add_item(label)
	spin_picker.item_selected.connect(func(value:int): spin=value)
	column.add_child(spin_picker)
	make_slider(column,"toss_height","Extra toss height","m",0.,1.8,.05,0.)
	make_slider(column,"approach_delay","Approach after release","s",0.,1.40,.01,approach_delay)
	make_slider(column,"toss_distance","Toss forward distance","m",.30,3.00,.05,toss_distance)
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
	var row:=VBoxContainer.new()
	column.add_child(row)
	rows[key]=row
	var caption:=Label.new()
	row.add_child(caption)
	var slider:=HSlider.new()
	slider.min_value=minimum
	slider.max_value=maximum
	slider.step=step_
	slider.value=initial
	row.add_child(slider)
	var show_value:=func(value:float):
		var number:=("%.2f %s"%[value,unit]) if not unit.is_empty() else str(roundi(value))
		caption.text=title+"   "+number
	show_value.call(initial)
	slider.value_changed.connect(func(value:float):
		show_value.call(value)
		if key=="toss_height": toss_height=value
		elif key=="approach_delay": approach_delay=value
		elif key=="toss_distance": toss_distance=value
		else: values[key]=value)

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
	court_root.add_child(driver)
	driver.configure(server,Vector3(0.,.04,[-8.15,-7.4,-6.4,-6.4][style]))
	driver.aim(Vector3(0.,Flight.FLOOR,10.35))
	spin_picker.disabled=style!=0
	rows.toss_height.visible=style!=3
	rows.approach_delay.visible=style in [0,1]
	rows.toss_distance.visible=style in [0,1]
	rows.vertical_in.visible=style in [0,1]
	rows["Serve jump"].visible=style in [0,1]
	rows["Spin serve"].visible=style==0
	start_rep()

func start_rep() -> void:
	for skill in values: server.attributes[skill]=values[skill]
	server.stamina.restore_full()
	if style!=3: driver.toss_height_bonus=toss_height
	if style in [0,1]:
		driver.approach_delay_override=approach_delay
		driver.toss_distance_override=toss_distance
		driver.jump_height=Profile.trained_jump_inches(server.attributes,"Serve jump")*.0254
		driver.cache_match_approach=true
	if style==0:
		driver.spin_enabled=spin!=3
		driver.set_sidespin([0.,.30,-.30,0.][spin])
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
	readout.text="Serving…"

func _process(delta:float) -> void:
	CameraControls.move_camera(camera,-1,delta,false)
	camera.global_position=camera.global_position.clamp(Vector3(-15.,.75,-14.),Vector3(15.,12.,18.))
	if not is_instance_valid(driver): return
	if wait>0.:
		wait-=delta
		if wait<=0.: start_rep()
		return
	var before:float=driver.contact_clock
	driver.step(minf(delta,.04))
	if not is_finite(before) and is_finite(driver.contact_clock):
		readout.text="%.0f km/h   ·   %.1f spins/s"%[driver.velocity.length()*3.6,driver.reception_spin_rps()]
	if style in [0,1] and driver.missed_toss: readout.text="Missed toss"
	if driver.elapsed<0.: wait=.65

func _input(event:InputEvent) -> void:
	if event is InputEventMouseButton and is_instance_valid(controls_panel):
		if controls_panel.get_global_rect().has_point(event.position): return
	if CameraControls.mouse_camera(camera,event): get_viewport().set_input_as_handled()

func _unhandled_input(event:InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		MenuPresentation.load_scene("res://scenes/main.tscn")
