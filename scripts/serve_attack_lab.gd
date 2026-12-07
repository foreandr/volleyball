extends "res://scripts/cpu_serve_lab.gd"

const SetHands = preload("res://scripts/hand_setting_pose.gd")
var reception := preload("res://scripts/match_manual_reception.gd").new()
var setter:Node3D
var set_point:=Vector3.ZERO
var set_time:=0.
# Match reception planner inputs for this single incoming serve.
var players:Array[Node3D]=[]
var frames:Array[Node3D]=[]
var last_player:=0
var warmup_control:=false
var flight_kind:="serve"
var SETTER_BASE:=Vector3(-1.25,.04,2.75)
func flight_end() -> float: return strike_floor
func path_point(t:float) -> Vector3: return strike_path(t)
func is_human(_index:int) -> bool: return false
func defensive_ball() -> bool: return false
func team(_index:int) -> int: return 0
func six_on_six() -> bool: return false

var setting_edits:Dictionary={}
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
	elbow_panel.show()
	match_rail.hide()
	server_marker.hide()
	aim_marker.hide()
	court_root.add_child(receiving_side)
	receiving_side.position.z=Net.NET_Z*2.
	receiving_side.rotation.y=PI
	passer=add_athlete("Passer",4)
	setter=add_athlete("Setter",5)
	players.assign([server,passer])
	frames.append(receiving_side)
	add_child(reception)
	for i in 3: hitters.append(add_athlete(["Left","Right","Middle"][i],i+1))
	setup_offhand_slider()
	serve_replay.teammates.assign([passer,setter]+hitters)
	receiving_side.add_child(spike)
	spike.configure_for_match(hitters[0],readout)
	spike.struck.connect(on_attack)
	var adjustments:=preload("res://scripts/studio_drill_adjustment.gd")
	adjustments.new().configure(server,attack,"serve")
	for key in ["front_set","back_set"]:
		var edit:=adjustments.new()
		edit.configure(setter,null,key)
		if not edit.rotations.is_empty() or not edit.positions.is_empty():setting_edits[key]=edit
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
		rep=[0,0,2,1][clip] if clip>=0 else (1 if StorySession.get_meta("studio_return").get("set_type","")=="back_set" else 0)
	next_ball()

func setup_offhand_slider() -> void:
	var column:VBoxContainer=elbow_panel.get_child(0)
	var settings:=StorySession.load_drill_setup("serve_attack_lab")
	var initial:=clampf(float(settings.get("off_roll_degrees",8.)),0.,30.)
	make_slider(column,"off_roll_degrees","Offhand turn","°",0.,30.,1.,initial)
	for actor:Node3D in [server]+hitters:
		actor.skeleton.set_meta("off_roll_degrees",initial)
	sliders.off_roll_degrees.value_changed.connect(func(value:float):
		for actor:Node3D in [server]+hitters:
			actor.skeleton.set_meta("off_roll_degrees",value)
		settings["off_roll_degrees"]=value
		StorySession.save_drill_setup("serve_attack_lab",settings))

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
	reception.stop_pose()
	setter.position=SETTER_BASE
	setter.rotation.y=PI*.5
	setter.reset_ready_idle()
	passer.basis=Basis.IDENTITY
	passer.position=Vector3(0.,.04,Net.NET_Z-5.8)
	passer.reset_ready_idle()
	spike.enabled=false
	var next_style:=1 if spin==3 else 0
	attack.camp_swing.extra_heel_tuck=.12 if next_style==1 else 0.
	if style!=next_style: change_style(next_style)
	else: start_rep(true)
	caption.text="%s toss · %s     %s attack → Zone %d"%["Left" if toss_hands==2 else "Right",["Topspin","Right curve","Left curve","Jump float"][spin],["Left","Right","Middle"][lane],zone]
	for athlete:Node3D in [server]+hitters:
		athlete.skeleton.set_meta("swing_lock_frame",-100)
		athlete.skeleton.set_meta("spike_arm_frame",-100)
	rep+=1

func on_set_attack(actor:Node3D,point:Vector3,motion:Vector3,spins:float) -> void:
	super.on_set_attack(actor,point,motion,spins)
	var rise:float=strike_motion.y
	var gravity:float=-strike_acceleration.y
	receive_at=(rise+sqrt(maxf(0.,rise*rise+2.*gravity*(point.y-1.12))))/gravity
	receive_point=strike_path(receive_at)
	var meet:=receiving_side.to_local(receive_point)
	passer_goal=Vector3(meet.x+[-.48,.48,0.][lane],.04,meet.z+[-.9,-.8,-.43][lane])

func sample_pass(offset:float) -> void:
	var motion:=reception.motion
	var frame:=clampf(float(motion.contact)+offset*60.,0.,motion.frames)
	reception.mapper.sample_receiver(motion,frame,true,reception.mapper.legs)

func pin_point() -> Vector3:
	return Vector3([3.25,-3.25,0.][lane],2.85,2.85)

func begin_pass() -> void:
	phase="to_setter"
	phase_age=0.
	pass_from=receiving_side.to_local(driver.ball.global_position)
	set_point=setter.position+setter.basis.z*SetHands.SET_CONTACT_FORWARD+Vector3.UP*SetHands.CONTACT_HEIGHT
	pass_velocity=Flight.target_velocity(pass_from,{"position":Vector2(set_point.x,set_point.z),"fit":"height","height":3.65,"end_y":set_point.y},0.)
	set_time=(pass_velocity.y+sqrt(pass_velocity.y**2+2.*Flight.GRAVITY*(pass_from.y-set_point.y)))/Flight.GRAVITY
	print("Studio reception ",reception.motion.id," ",reception.motion.kind)

func pose_setter(offset:float) -> void:
	var push:Vector3=receiving_side.global_basis*(pin_point()-set_point+Vector3.UP*6.).normalized()
	var travel:=receiving_side.global_basis*(pin_point()-set_point)
	SetHands.standing_set(setter,receiving_side.to_global(set_point),travel,push,offset,smoothstep(-.35,-.07,offset))
	var key:="back_set" if setter.global_basis.z.dot(travel)<0. else "front_set"
	if setting_edits.has(key):
		var edit=setting_edits[key]
		edit.set_time=offset
		setter.skeleton.set_meta("studio_adjustment",edit)

func begin_set() -> void:
	phase="pass"
	phase_age=0.
	var rig:Skeleton3D=setter.skeleton
	var before:Dictionary={}
	if rig.has_meta("studio_adjustment"):before=rig.get_meta("studio_adjustment").apply(rig,true)
	pass_from=receiving_side.to_local(SetHands.contact_center(setter))
	for id:int in before:rig.set_bone_pose(id,before[id])
	driver.ball.global_position=receiving_side.to_global(pass_from)
	var pin:=pin_point()
	pass_velocity=Flight.target_velocity(pass_from,{"position":Vector2(pin.x,pin.z),"fit":"height","height":4.65,"end_y":pin.y},0.)
	var cell:=preload("res://scripts/match_plan_court.gd").zone_center(zone)
	target=Vector3(cell.x,Flight.FLOOR,cell.y)
	spike.camp_swing.extra_heel_tuck=-.10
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
	if not is_instance_valid(passer) or serve_replay.active: return
	CameraControls.move_camera(camera,-1,delta,false)
	var dt:=minf(delta,.04)
	for i in hitters.size():
		if i!=lane or phase=="serve": hitters[i].animator.advance(dt)
	setter.animator.advance(dt)
	if reception.motion.is_empty(): passer.animator.advance(dt)
	if setter.skeleton.has_meta("studio_adjustment"):
		setter.skeleton.remove_meta("studio_adjustment")
	phase_age+=dt
	match phase:
		"serve":
			step_jump_serve(dt)
			if strike_age>=0. and strike_net.is_empty():
				if reception.motion.is_empty():
					passer.position=passer.position.move_toward(passer_goal,dt*8.)
					reception.plan(self,maxf(0.,strike_age-dt),1)
				if not reception.motion.is_empty():
					sample_pass(strike_age-reception.contact_at)
					if reception.mapper.segment_touch(reception.motion,strike_path(maxf(0.,strike_age-dt)),strike_path(strike_age)):
						begin_pass()
			if phase=="serve" and (wait>0. or phase_age>8.): next_ball()
		"to_setter":
			if not reception.motion.is_empty():
				sample_pass(phase_age)
				if phase_age>.45: reception.stop_pose()
			var t:=minf(phase_age,set_time)
			driver.ball.global_position=receiving_side.to_global(pass_from+pass_velocity*t+Vector3.DOWN*.5*Flight.GRAVITY*t*t)
			pose_setter(t-set_time)
			if t>=set_time: begin_set()
		"pass":
			if phase_age<SetHands.CPU_FOLLOW_TIME: pose_setter(phase_age)
			# The CPU has committed. Its first physical strike releases the ball.
			spike.manual_release_valid=true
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
			if phase_age>.8:
				next_ball()
				return
	for athlete:Node3D in [server,hitters[lane]]:
		var rig:Skeleton3D=athlete.skeleton
		if rig.get_meta("swing_lock_frame",-1)==Engine.get_process_frames():
			preload("res://scripts/practice_joint_limits.gd").stabilize_swing_joints(rig)
			var pull:float=rig.get_meta("off_elbow_pull",0.)
			if pull>0.: preload("res://scripts/practice_joint_limits.gd").pose_guide_pull(rig,pull)
	serve_replay.record(server,driver.ball,{},dt)
	if phase=="reset": serve_replay.rep_finished=true

func toggle_match_replay() -> void:
	super.toggle_match_replay()
	if serve_replay.active: caption.hide()

func leave_replay_for_pause() -> void:
	if not serve_replay.active: return
	super.leave_replay_for_pause()
	controls_panel.hide()
	match_rail.hide()
	aim_marker.hide()
	server_marker.hide()
	elbow_panel.show()
	caption.show()

func _input(event:InputEvent) -> void:
	if serve_replay.active or (is_instance_valid(pause_menu) and pause_menu.visible): return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_R:
		toggle_match_replay()
		get_viewport().set_input_as_handled()
		return
	if CameraControls.mouse_camera(camera,event): get_viewport().set_input_as_handled()
