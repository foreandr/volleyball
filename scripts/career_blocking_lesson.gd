extends "res://scripts/blocking_camp.gd"


const REQUIRED_TOUCHES := 5
var touches := 0
var training_balls:=0
var pending_player_touch := false
const PLAYER_JUMP_ASSIST_IN := 8.
const OBSERVER := Vector3(6.,START.y,7.1)
var career_blocker:Node3D
var sideline_blocker:Node3D
var entry_widget:Control
var join_time := 0.
var join_held := false

func next_attack_route() -> int:
	return 0 # The opposing left pin, position four.

func camp_title() -> String:
	if automatic_block: return "BLOCKING   /   WATCH THE STUFF BLOCK"
	if CareerSession.season_practice: return "BLOCKING   /   Ball %d/9   /   %d touches"%[mini(9,training_balls+1),touches]
	return "BLOCKING   /   POSITION 4   /   %d of %d touches"%[touches,REQUIRED_TOUCHES]

func start_drill() -> void:
	touches=clampi(CareerSession.progress(),0,REQUIRED_TOUCHES-1) if CareerSession.stage()=="blocking_lesson" else 0
	automatic_block=true
	manual_slot=0
	blocker_homes=[3.65]
	coach_only_feeds=true
	random_heights=false
	attack_tempo=2
	aim_mode=AimMode.INTO_BLOCK
	super.start_drill()
	var profile:=CareerSession.profile()
	if profile.is_empty(): profile=preload("res://scripts/player_profile.gd").load_profile()
	career_blocker=athlete(OBSERVER,"286881")
	career_blocker.apply_profile(profile)
	preload("res://scripts/practice_kit.gd").apply(career_blocker,false,0,false)
	energy[career_blocker]=career_blocker.stamina
	sideline_blocker=career_blocker
	place_observer(sideline_blocker)
	var demo:=blockers[manual_slot]
	var demo_profile:Dictionary=demo.base_attributes.duplicate()
	demo_profile["Blocking"]=92
	demo.apply_profile(demo_profile)
	block_vertical=36.
	update_prompts(phase)
	say(coach,"Watch the blocker press over the net. Hold A when you’re ready to try.",4.)

func place_observer(actor:Node3D) -> void:
	actor.position=OBSERVER
	GroundControls.face(actor,Vector3(3.65,START.y,BallNet.NET_Z)-actor.position,1.,PI)
	actor.play_action("idle",0.)

func enter_blocking_turn() -> void:
	var demonstrator:=blockers[manual_slot]
	blockers[manual_slot]=career_blocker
	sideline_blocker=demonstrator
	automatic_block=false
	block_vertical=clampf(float(career_blocker.attributes.vertical_in)+PLAYER_JUMP_ASSIST_IN,0.,60.)
	jumps[manual_slot]=null
	block_load.cancel()
	block_held=false
	pending_manual_jump=-1.
	career_blocker.position=Vector3(blocker_homes[manual_slot],START.y,BallNet.NET_Z+block_standoff())
	career_blocker.rotation.y=PI
	place_observer(demonstrator)
	if rotation_drill.issued: rotation_drill.free_ball(Vector3.ZERO)
	reset_feed()
	title.text=camp_title()
	update_prompts(phase)
	trace("block_demo_join",{"boost_inches":PLAYER_JUMP_ASSIST_IN,"block_vertical_inches":block_vertical})

func _input(event:InputEvent) -> void:
	if replay_inspector.active:
		join_held=false
		join_time=0.
		return
	if automatic_block and not settings.visible and not get_tree().paused:
		var enter:bool=event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_A)
		enter=enter or (event is InputEventKey and event.physical_keycode==KEY_ENTER)
		if enter:
			if not event.is_echo(): join_held=event.is_pressed()
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _process(delta:float) -> void:
	if is_instance_valid(sideline_blocker) and not settings.visible: sideline_blocker.animator.advance(delta)
	if automatic_block and not changing_turn and not settings.visible and not replay_inspector.active and not get_tree().paused:
		join_time=join_time+delta if join_held else 0.
		if is_instance_valid(entry_widget): entry_widget.set_fraction(join_time)
		if join_time>=1.: handoff_drill(enter_blocking_turn)
	super._process(delta)

func block_standoff() -> float:
	return .28

func cpu_block_lead() -> float:
	# Time the peak press to the ball arriving at the tape, after the hit.
	return .015

func uses_fixed_attack_step() -> bool:
	return true

func tracks_driven_palm() -> bool:
	return true

func planned_attack_contact_height() -> float:
	return super.planned_attack_contact_height()-.12

func attack_contact_stance(destination:Vector3) -> Vector3:
	var aim := blockers[manual_slot].position
	var shot := (aim-destination).slide(Vector3.UP).normalized()
	return super.attack_contact_stance(destination)-shot*.43

func reset_feed() -> void:
	pending_player_touch=false
	if route<0:
		register_student(hitter,1)
		var attacker_profile:Dictionary=hitter.base_attributes.duplicate()
		attacker_profile.merge({"height_cm":184.,"vertical_in":30.,"Attack jump":35,"Arm swing":64,"Strength":63},true)
		hitter.apply_profile(attacker_profile)
		camp_jump_height=float(setter.attributes.vertical_in)*.0254
	super.reset_feed()

func attack_speed() -> float:
	return preload("res://scripts/swing_speed.gd").kmh(hitter)/3.6

func update_prompts(_next:String) -> void:
	if automatic_block:
		entry_widget=EntryPrompt.mount(controls_row,"Enter")
		return
	Xbox.prompts(controls_row,[["LS","Move"],[JOY_BUTTON_A,"Hold and release to block"],["LT","Lock shuffle / left reach"],["RT","Right reach"]])

func choose_block_target() -> void:
	aim_committed=true
	var landing:=strike_landing(endpoint)
	review_setup.x=-landing.x
	review_setup.z=landing.z

func strike_landing(origin:Vector3) -> Vector3:
	# Aim along the blocker's lane. Shorten the landing depth until the
	# descending ball just clears the tape at its current swing speed.
	var blocker:=blockers[manual_slot]
	var aim_x:=blocker.position.x
	var jump:RefCounted=jumps[manual_slot]
	var hand_depth:=blocker.position.z
	var hand_height:=BallNet.NET_TOP+Contact.BALL_RADIUS+.085
	if jump!=null and jump.hands.size()==2 and jump.wrists.size()==2:
		var slot:=0 if absf(jump.hands[0].x-origin.x)<absf(jump.hands[1].x-origin.x) else 1
		var palm:=Vector3(jump.wrists[slot]).lerp(jump.hands[slot],.52)
		aim_x=palm.x
		hand_depth=clampf(palm.z,BallNet.NET_Z-.27,BallNet.NET_Z+.23)
		hand_height=clampf(palm.y,hand_height,maxf(hand_height,origin.y-.17))
	var slope:=(aim_x-origin.x)/maxf(.2,hand_depth-origin.z)
	var near_depth:=BallNet.NET_Z
	var far_depth:=BallNet.NET_Z+8.9
	var landing:=Vector3.ZERO
	for i in 10:
		var z:=far_depth if i==0 else (near_depth+far_depth)*.5
		var candidate:=Vector3(clampf(origin.x+slope*(z-origin.z),-4.4,4.4),Contact.BALL_RADIUS,z)
		var duration:=attack_flight_time(origin,candidate)
		var spin:=shot_spin_force(origin,candidate,duration)
		var velocity:=launch_velocity(origin,candidate,duration,spin)
		var t:=(BallNet.NET_Z+.055-origin.z)/maxf(.01,velocity.z)
		var y:=origin.y+velocity.y*t+.5*(spin.y-9.81)*t*t
		if i==0: landing=candidate
		var to_hands:=(hand_depth-origin.z)/maxf(.01,velocity.z)
		var y_at_hands:=origin.y+velocity.y*to_hands+.5*(spin.y-9.81)*to_hands*to_hands
		if y>=BallNet.NET_TOP+Contact.BALL_RADIUS+.085 and y_at_hands>=hand_height:
			far_depth=z
			landing=candidate
		else:
			near_depth=z
	return landing

func resolve_block_contact(previous:Vector3,block_jumps:Array,attack_direction:=1.) -> bool:
	if deflected or not super.resolve_block_contact(previous,block_jumps,attack_direction): return false
	pending_player_touch=not automatic_block
	return true

func attack_drill_succeeded(point:Vector3,floor_hit:bool) -> bool:
	return (pending_player_touch or automatic_block) and super.attack_drill_succeeded(point,floor_hit)

func attack_surface_contact(point:Vector3,floor_hit:bool) -> void:
	var already_decided:=attack_decided
	super.attack_surface_contact(point,floor_hit)
	if automatic_block and not already_decided and attack_decided:
		trace("block_demo_result",{"deflected":deflected,"in_bounds":floor_hit and CourtDimensions.contains(point),"pace_kmh":strike_launch_speed*3.6,"stuff":last_block_result.text.begins_with("Stuff block")})
	if CareerSession.season_practice and not automatic_block and not already_decided and attack_decided:
		training_balls+=1
		touches+=int(pending_player_touch and floor_hit and CourtDimensions.contains(point))
		pending_player_touch=false
		title.text=camp_title()
		if training_balls==9: CareerSession.complete_training.call_deferred(touches,training_balls)
		return
	if already_decided or not attack_decided or not pending_player_touch: return
	pending_player_touch=false
	if not floor_hit or not CourtDimensions.contains(point): return
	if touches>=REQUIRED_TOUCHES: return
	touches+=1
	title.text=camp_title()
	trace("tutorial_block_touch",{"touches":touches,"rep":rep})
	if touches==REQUIRED_TOUCHES:
		if CareerSession.checkpoint("defense_lesson",0):
			get_tree().create_timer(1.,false).timeout.connect(finish_practice)
	else:
		CareerSession.checkpoint("blocking_lesson",touches)

func finish_practice() -> void:
	MenuPresentation.load_scene("res://scenes/defense_lesson.tscn")

func reset_drill() -> void:
	if CareerSession.checkpoint("blocking_lesson",0): super.reset_drill()

func save_and_leave_drill() -> void:
	if touches==REQUIRED_TOUCHES: MenuPresentation.load_scene("res://scenes/story.tscn")
	elif CareerSession.checkpoint("blocking_lesson",touches):
		MenuPresentation.load_scene("res://scenes/story.tscn")
