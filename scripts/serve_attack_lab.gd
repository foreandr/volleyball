extends "res://scripts/cpu_serve_lab.gd"

var receiving_side:=Node3D.new()
var passer:Node3D
var hitters:Array[Node3D]=[]
var spike:=MatchAttack.new()
var rep:=0
var lane:=0
var zone:=1
var caption:=Label.new()
var phase:="serve"
var phase_age:=0.
var receive_at:=0.
var hit_from:=Vector3.ZERO
var hit_motion:=Vector3.ZERO
var target:=Vector3.ZERO
var passer_goal:=Vector3.ZERO
var receive_point:=Vector3.ZERO
var pass_from:=Vector3.ZERO
var pass_velocity:=Vector3.ZERO

func _ready() -> void:
	super._ready()
	controls_panel.hide()
	elbow_panel.hide()
	match_rail.hide()
	server_marker.hide()
	aim_marker.hide()
	court_root.add_child(receiving_side)
	receiving_side.position.z=Net.NET_Z*2.
	receiving_side.rotation.y=PI
	passer=add_athlete("Passer",4)
	for i in 3: hitters.append(add_athlete(["Left","Right","Middle"][i],i+1))
	receiving_side.add_child(spike)
	spike.configure_for_match(hitters[0],readout)
	spike.struck.connect(on_attack)
	var adjustments:=preload("res://scripts/studio_drill_adjustment.gd")
	adjustments.new().configure(server,attack,"serve")
	for i in hitters.size(): adjustments.new().configure(hitters[i],spike,["left","right","middle"][i])
	camera.global_position=Vector3(14,7.,2.)
	camera.look_at(Vector3(0,1.4,Net.NET_Z))
	camera.fov=65.
	add_child(caption)
	caption.position=Vector2(16,60)
	caption.add_theme_constant_override("outline_size",5)
	if StorySession.has_meta("studio_return"):
		var back:=Button.new()
		back.text="Back to editor"
		add_child(back)
		back.position=Vector2(16,94)
		back.pressed.connect(func():MenuPresentation.load_scene("res://scenes/swing_studio.tscn"))
		var clip:int=StorySession.get_meta("studio_return").clip
		rep=[0,0,2,1][clip]
	next_ball()

func save_settings() -> void:
	pass

func add_athlete(role:String,number:int) -> Node3D:
	var actor:=Player.new()
	receiving_side.add_child(actor)
	actor.animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actor.apply_profile(Profile.clean({"name":role,"jersey_number":number,"vertical_in":32.,"Arm swing":82,"Attack jump":82}))
	preload("res://scripts/practice_kit.gd").apply(actor,false,number,false)
	return actor

func next_ball() -> void:
	lane=rep%3
	zone=[1,5,6][(rep/3)%3]
	manual_mode=false
	spin=randi_range(0,3)
	toss_hands=2 if randf()<.5 else 0
	aim_x=0.
	aim_depth=5.8
	phase="serve"
	phase_age=0.
	wait=0.
	for i in 3:
		hitters[i].position=Vector3([3.35,-3.35,0.][i],.04,.55)
		hitters[i].rotation.y=0.
		hitters[i].reset_ready_idle()
	passer.position=Vector3(0.,.04,Net.NET_Z-5.8)
	passer.reset_ready_idle()
	spike.enabled=false
	var next_style:=1 if spin==3 else 0
	if style!=next_style: change_style(next_style)
	else: start_rep(true)
	caption.text="%s toss · %s     %s attack → Zone %d"%["Left" if toss_hands==2 else "Right",["Topspin","Right curve","Left curve","Jump float"][spin],["Left","Right","Middle"][lane],zone]
	rep+=1

func on_set_attack(actor:Node3D,point:Vector3,motion:Vector3,spins:float) -> void:
	super.on_set_attack(actor,point,motion,spins)
	var rise:float=strike_motion.y
	var gravity:float=-strike_acceleration.y
	receive_at=(rise+sqrt(maxf(0.,rise*rise+2.*gravity*(point.y-1.12))))/gravity
	receive_point=strike_path(receive_at)
	var meet:=receiving_side.to_local(receive_point)
	passer_goal=Vector3(meet.x,.04,meet.z-.43)

func begin_pass() -> void:
	phase="pass"
	phase_age=0.
	pass_from=receiving_side.to_local(driver.ball.global_position)
	var pin:=Vector3([3.25,-3.25,0.][lane],2.85,2.85)
	pass_velocity=Flight.target_velocity(pass_from,{"position":Vector2(pin.x,pin.z),"fit":"height","height":4.65,"end_y":pin.y},0.)
	var cell:=preload("res://scripts/match_plan_court.gd").zone_center(zone)
	target=Vector3(cell.x,Flight.FLOOR,cell.y)
	spike.jump.max_height=.98
	spike.personalized_contact=true
	spike.timed_human=true
	spike.manual_release_valid=false
	spike.cpu_middle_attack=lane==2
	spike.cpu_pin_attack=lane!=2
	spike.diagonal_entry=lane!=2
	spike.drill_speed_mps=22.
	spike.start_set(hitters[lane],pass_from,pass_velocity,pin,target,0.,false)
	spike.queue_jump(Vector2.ZERO)

func on_attack(_athlete:Node3D,point:Vector3,motion:Vector3,_spin:float) -> void:
	phase="hit"
	phase_age=0.
	hit_from=receiving_side.to_local(point)
	hit_motion=receiving_side.global_basis.inverse()*motion
	driver.ball.global_position=point

func _process(delta:float) -> void:
	if not is_instance_valid(passer): return
	CameraControls.move_camera(camera,-1,delta,false)
	var dt:=minf(delta,.04)
	for i in hitters.size():
		if i!=lane or phase=="serve": hitters[i].animator.advance(dt)
	passer.animator.advance(dt)
	phase_age+=dt
	match phase:
		"serve":
			step_jump_serve(dt)
			if strike_age>=0.:
				passer.position=passer.position.move_toward(passer_goal,dt*8.)
				var weight:=smoothstep(0.,.3,strike_age)
				preload("res://scripts/reception_pass_drive.gd").pose_joined_platform(passer,weight,174.,receive_point)
			if strike_age>=0. and strike_net.is_empty() and strike_age>=receive_at:
				begin_pass()
			elif wait>0. or phase_age>8.: next_ball()
		"pass":
			# Feed the same release gate as a timed player swing. Palm overlap still decides contact.
			spike.manual_release_valid=phase_age>=spike.pin_arrival-.12
			attack.tick_attack(dt)
			spike.tick_attack(dt)
			if phase=="pass":
				driver.ball.global_position=receiving_side.to_global(pass_from+pass_velocity*phase_age+Vector3.DOWN*.5*Flight.GRAVITY*phase_age*phase_age)
				if phase_age>=Flight.landing_time(pass_from,pass_velocity): phase="reset"; phase_age=0.
		"hit":
			spike.tick_attack(dt)
			var gravity:=Flight.spike_gravity(spike.spike_topspin_rps)
			var land_at:=Flight.landing_time(hit_from,hit_motion,gravity)
			var t:=minf(phase_age,land_at)
			driver.ball.global_position=receiving_side.to_global(hit_from+hit_motion*t+Vector3.DOWN*.5*gravity*t*t)
			if phase_age>=land_at:
				driver.ball.position.y=Flight.FLOOR
				phase="reset"
				phase_age=0.
		"reset":
			if phase_age>.8: next_ball()

func _input(event:InputEvent) -> void:
	if CameraControls.mouse_camera(camera,event): get_viewport().set_input_as_handled()
