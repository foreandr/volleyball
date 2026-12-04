extends "res://scripts/attacking_camp.gd"

const POSITIONS:=["Left (4)","Middle (3)","Right (2)"]
const ZONES:=[1,6,5]
const FEED_LANES := [Vector3(2.85,.04,-.4),Vector3(0.,.04,-.4),Vector3(-2.85,.04,-.4)]
const OFF_COURT := Vector3(-5.5,.04,-2.8)
var demo_rep := 0
var demo_decision := ""
var cpu_movement := Vector2.ZERO
var demo_last_result := ""
var human_height := 130.
# In this court frame +X is the hitter's left. Entries run left to right.
const LOCATION_NAMES := [
	["Left pin","Outside","Inside","31 gap"],
	["31 gap","41","51","61"],
	["61","Short back","Right side","Right pin"]
]
const LOCATION_X := [
	[4.15,3.65,2.8,1.75],
	[1.75,.85,0.,-1.5],
	[-1.5,-2.45,-3.65,-4.15]
]
var location_indices:=[1,2,2]

func requested_location_x(lane:int) -> float:
	var slot:int=location_indices[lane]
	if (lane==1 and slot==3) or (lane==2 and slot==0):
		return setter.position.x
	return LOCATION_X[lane][slot]

func location_name() -> String:
	return LOCATION_NAMES[active_lane][location_indices[active_lane]]

func show_height_preview(index:int,preview_x:=INF) -> void:
	super.show_height_preview(index,preview_x if cpu_hitter else requested_location_x(active_lane))
	if not cpu_hitter:
		height_preview.notice.text="%s   ·   Height %d"%[location_name(),index]

const HALF_ZONE:=1.35
var feed_after_return:=""
var career_hitter:Node3D
var sideline_actor:Node3D
var graded_attempts:=0
var live_feed:=false
var makes:=0
var demo_target:=0
var demo_hit:=false
var platform_held:=false
var receive_release:=INF
var reception:=preload("res://scripts/mapped_reception.gd").new()
var zones:Array[Dictionary]=[]
var motion:Dictionary={}
var receive_at:=0.
var closest_receive_gap:=INF
var touched_at:=-INF
var modifier_states:Dictionary={}
var feed_index:=0
var toss_start:=Vector3.ZERO
var receive_point:=Vector3.ZERO
const RECEIVE_TIME:=1.65

func saved_set_percent() -> float:
	return SET_HEIGHTS[3]

func save_set_height(value:float) -> void:
	human_height=value
	if not cpu_hitter: set_arc_percent=value
	title.text=camp_title()
	update_prompts(phase)

var join_time:=0.
var entry_widget:Control
var mark:=MeshInstance3D.new()
var closing:=false

func start_drill() -> void:
	coach_only_feeds=true
	makes=clampi(CareerSession.progress() if CareerSession.stage()=="hitting_lesson" else 0,0,8)
	var surface:=PlaneMesh.new()
	surface.size=Vector2.ONE*HALF_ZONE*2.
	var ink:=StandardMaterial3D.new()
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=Color(.22,1.,.56,.48)
	surface.material=ink
	mark.mesh=surface
	world.add_child(mark)
	super.start_drill()
	if not CareerSession.profile().is_empty(): hitter.apply_profile(CareerSession.profile())
	world.add_child(reception)
	reception.pose_origin=Node3D.new()
	world.add_child(reception.pose_origin)
	reception.defenders.append(reception.pose_origin)
	reception.clips=JSON.parse_string(FileAccess.get_file_as_string("res://assets/reception_studio.json"))
	zones=reception.assigned_boxes()
	career_hitter=hitter
	var teammate:=athlete(hitter.position,"e97937")
	register_student(teammate,1)
	preload("res://scripts/practice_kit.gd").apply(teammate,false,1)
	energy[teammate]=teammate.stamina
	switch_attacker(teammate,career_hitter)
	say(coach,"Watch the approach. Then hit the highlighted zone from each position.",4.)

func switch_attacker(active:Node3D,waiting:Node3D) -> void:
	rings.extra_jumps.erase(waiting)
	rings.extra_jumps[active]=attack_jump
	finish_reception()
	hitter=active
	jump_height=preload("res://scripts/player_profile.gd").trained_jump_inches(active.attributes,"Attack jump")*.0254
	sideline_actor=waiting
	active.position=FEED_LANES[attack_lane]
	waiting.position=GroundControls.BACK_MIDDLE if cpu_hitter else OFF_COURT
	waiting.look_at(Vector3(coach.position.x,waiting.position.y,coach.position.z),Vector3.UP,true)
	waiting.play_action("idle",0.)
	waiting.animator.advance(0.)

func shot_slot() -> int:
	var slot := demo_target if cpu_hitter else (graded_attempts if CareerSession.season_practice else makes)%3
	return 2-slot if attack_lane==2 else slot

func zone_center() -> Vector3:
	return Vector3([2.9,0.,-2.9][shot_slot()],.065,BallNet.NET_Z+5.8)

func attack_target_cue() -> Dictionary:
	if phase not in ["receive_toss","pass","set_contact","set"] or is_finite(release_at): return {}
	var slot := shot_slot()
	return {"anchor":mark.global_position+Vector3.UP*.65,"button":SHOT_BUTTONS[slot],"key":SHOT_KEYS[slot]}

func initial_attack_aim() -> Vector2:
	return Vector2([2.9,0.,-2.9][manual_shot],BallNet.NET_Z+5.8)

func cpu_attack_button() -> int:
	return shot_slot()

func drive_cpu_attack() -> void:
	if phase=="receive_toss":
		if not platform_held and not is_finite(receive_release):
			send_cpu_button(JOY_BUTTON_A,true)
		elif platform_held and elapsed>=receive_at:
			send_cpu_button(JOY_BUTTON_A,false)
		return
	super.drive_cpu_attack()

func allow_cpu_soft_attack() -> bool:
	return false

func uses_player_attack_controls() -> bool:
	return true

func set_destination(origin:Vector3,aim:Vector3,height_index:int) -> Vector3:
	if not cpu_hitter: active_set.x=requested_location_x(active_lane)
	return super.set_destination(origin,aim,height_index)

func planned_attack_contact_height() -> float:
	# Meet the ball below full extension so the palm can drive through it.
	return super.planned_attack_contact_height()-.12

func tracks_driven_palm() -> bool:
	return not roll_shot and not tip_shot

func attack_contact_stance(destination:Vector3) -> Vector3:
	var stance := super.attack_contact_stance(destination)
	if manual_shot<0 or not tracks_driven_palm(): return stance
	var aim := initial_attack_aim() if aim_center==Vector2.INF else aim_center
	var direction := (Vector3(aim.x,destination.y,aim.y)-destination).normalized()
	return stance-direction*.43

func camp_title() -> String:
	if cpu_hitter: return "Hitting   /   Reyes to zone %d" % ZONES[shot_slot()]
	if CareerSession.season_practice: return "Hitting · Ball %d/9 · %d targets"%[mini(9,graded_attempts+1),makes]
	return "Hitting   /   %s to zone %d   /   Set height %d   /   %d of 9 correct"%[POSITIONS[mini(2,makes/3)],ZONES[shot_slot()],height_preset(),makes]

var special_hits:=0
var rep_hit:=false
var score_note:="Awaiting first ball"
var last_live_grade:=""
const GradeMark:=preload("res://scripts/school_grade_mark.gd")
var practice_mark:GradeMark
var practice_score:Label
var credited_hits:=0
var career_hits:=0

func jump_rep() -> bool:
	# The coach feeds a reachable pass to the automatic setter in hitting practice.
	return false if automatic_setter() else super.jump_rep()

func show_rep_drop(made:bool) -> void:
	var camera:=get_viewport().get_camera_3d()
	if not camera or camera.is_position_behind(hitter.global_position): return
	var tag:=Label.new()
	title.get_parent().get_parent().add_child(tag)
	tag.top_level=true
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tag.text=("✓  " if made else "×  ")+score_note
	tag.modulate=Color("90edc0") if made else Color("ffac9c")
	tag.add_theme_constant_override("outline_size",5)
	tag.global_position=camera.unproject_position(hitter.global_position+Vector3.UP*2.2)-Vector2(tag.get_minimum_size().x*.5,0.)
	var tween:=tag.create_tween()
	tween.tween_property(tag,"position:y",tag.position.y-22.,.6)
	tween.tween_interval(.4)
	tween.tween_property(tag,"modulate:a",0.,.35)
	tween.tween_callback(tag.queue_free)

func build_hud() -> void:
	super.build_hud()
	if not CareerSession.season_practice: return
	var world:=CareerSession.season_world()
	var today=world.practice.get(str(world.day),{})
	credited_hits=int(today.get("hitting_lesson",{}).get("credited_hits",0)) if today is Dictionary else 9
	career_hits=int(world.players.user.career.get("practice_targets",0))
	var column:=title.get_parent()
	var grade_row:=HBoxContainer.new()
	column.add_child(grade_row)
	column.move_child(grade_row,title.get_index()+1)
	practice_mark=MenuPresentation.grade_badge("—",36)
	grade_row.add_child(practice_mark)
	practice_score=Label.new()
	grade_row.add_child(practice_score)
	show_practice_grade(0)

func show_practice_grade(attempts:int) -> void:
	var vp:=CareerSession.practice_payout(makes,9,credited_hits,career_hits)
	var possible:=CareerSession.practice_payout(9,9,credited_hits,career_hits)
	var grade:=CareerSession.practice_grade(makes,attempts,special_hits) if attempts else "—"
	if attempts>0 and grade!=last_live_grade:
		last_live_grade=grade
		var pop:=VBoxContainer.new()
		var layer:=CanvasLayer.new()
		add_child(layer)
		layer.layer=9
		layer.add_child(pop)
		pop.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var caption:=Label.new()
		caption.text="Practice grade"
		caption.add_theme_constant_override("outline_size",6)
		pop.add_child(caption)
		pop.add_child(MenuPresentation.grade_badge(grade,60))
		pop.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		pop.position.x-=32
		pop.pivot_offset=pop.size*.5
		pop.scale=Vector2.ONE*.75
		var pulse:=pop.create_tween()
		pulse.tween_property(pop,"scale",Vector2.ONE,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pulse.tween_interval(.85)
		pulse.tween_property(pop,"modulate:a",0.,.20)
		pulse.tween_callback(layer.queue_free)
	practice_mark.set_grade(grade)
	practice_score.text="Practice grade    ·    %d / %d \n%s"%[vp,possible,score_note]

func feed_attack_lane() -> int:
	return mini(2,(demo_rep if cpu_hitter else (graded_attempts if CareerSession.season_practice else makes))/3)

func advance_demo_target() -> bool:
	return demo_hit

func reset_feed() -> void:
	if closing: return
	if CareerSession.season_practice and live_feed:
		graded_attempts+=1
		if not rep_hit:
			score_note="Missed target · +0 "
			show_rep_drop(false)
		rep_hit=false
		show_practice_grade(graded_attempts)
		live_feed=false
		if graded_attempts>=9:
			closing=true
			CareerSession.exit_lesson_practice()
			CareerSession.finish_practice_score("hitting_lesson",makes,graded_attempts,false,special_hits)
			CareerSession.season_return=true
			MenuPresentation.load_scene("res://scenes/story.tscn")
			return
	finish_reception()
	if cpu_hitter and advance_demo_target():
		demo_rep=(demo_rep+1)%9
	demo_target=demo_rep%3
	set_arc_percent=SET_HEIGHTS[2-demo_rep%2] if cpu_hitter else human_height
	demo_hit=false
	coach_station=Vector3(-.58,0,BallNet.NET_Z+2.6)
	attack_lane=feed_attack_lane()
	next_set=Vector3([3.65,0.,-3.65][attack_lane] if cpu_hitter else requested_location_x(attack_lane),2.65,3.)
	var previous:=hitter.position
	var previous_yaw:=hitter.rotation.y
	super.reset_feed()
	hitter.rotation.y=previous_yaw
	hitter.position=Vector3(previous.x,START.y,previous.z)
	prep_velocity=Vector3.ZERO
	if cpu_hitter and phase in ["cart","walk"]:
		feed_after_return=phase
		begin("return_to_five")
	mark.position=zone_center()
	panel.show()
	title.text=camp_title()
	if cpu_hitter:
		demo_decision="Drive Â· timing the palm through the set"

func practice_player_decision(actor:Node3D) -> String:
	if actor!=hitter or not cpu_hitter: return ""
	var next := "%s â†’ Zone %d Â· tempo %d\n%s"%[POSITIONS[active_lane],ZONES[shot_slot()],height_preset(),demo_decision]
	return next if demo_last_result.is_empty() else next+"\nLast: "+demo_last_result

func miss_attack() -> bool:
	if cpu_hitter:
		demo_decision="Miss Â· the hand did not reach the ball in the swing window"
		demo_last_result=demo_decision
	return super.miss_attack()

func change_feed_phase(next:String) -> void:
	if next=="pass" and phase=="feed" and is_instance_valid(hitter):
		live_feed=CareerSession.season_practice and not cpu_hitter
		toss_start=ball.position
		var offsets:=[Vector3(0,1.12,.58),Vector3(-.34,1.55,.54),Vector3(.10,2.05,.42)]
		receive_point=FEED_LANES[active_lane]+Vector3(offsets[feed_index%offsets.size()])
		feed_index+=1
		receive_at=RECEIVE_TIME
		closest_receive_gap=INF
		touched_at=-INF
		platform_held=false
		receive_release=INF
		super.change_feed_phase("receive_toss")
		return
	super.change_feed_phase(next)

func team_controls_approach() -> bool:
	return phase in ["return_to_five","cart","walk","feed","between","drop","spike"]

func attack_stick_axis(which:JoyAxis) -> float:
	if cpu_hitter and which==JOY_AXIS_TRIGGER_LEFT and not approach_started:
		if phase in ["cart","feed","receive_toss","set_contact"] or (phase=="pass" and cpu_movement.is_zero_approx()):
			return 1.
	if cpu_hitter and (phase=="return_to_five" or (phase=="pass" and not approach_started)):
		match which:
			JOY_AXIS_LEFT_X: return cpu_movement.x
			JOY_AXIS_LEFT_Y: return cpu_movement.y
			JOY_AXIS_TRIGGER_LEFT: return 1. if phase=="return_to_five" else 0.
	return super.attack_stick_axis(which)

func uses_fixed_attack_step() -> bool:
	return true

func approach_runway() -> Vector3:
	var target := zone_center()
	var shot := (target-active_set).slide(Vector3.UP).normalized()
	var across := smoothstep(.12,.78,absf(shot.x))
	var lateral := -shot.x*1.25
	if attack_lane!=1:
		var inside := maxf(0.,-shot.x*signf(active_set.x))
		lateral=signf(active_set.x)*lerpf(.40,1.55,smoothstep(.18,.78,inside))
	return Vector3(active_set.x+lateral,START.y,active_set.z-lerpf(2.18,1.88,across))

func aim_cpu_movement(direction:Vector3,amount:float) -> void:
	var right:=camera.global_basis.x.slide(Vector3.UP).normalized()
	cpu_movement=Vector2(direction.dot(right),direction.dot(right.cross(Vector3.UP)))*amount

func step_attack(delta:float) -> void:
	if phase=="return_to_five":
		var goal:Vector3=FEED_LANES[active_lane]
		var remaining:=(goal-hitter.position).slide(Vector3.UP)
		if remaining.length()<=.12:
			cpu_movement=Vector2.ZERO
			begin(feed_after_return)
			return
		var waypoint:=rotation_drill.routes.waypoint(hitter,goal,delta)
		var direction:=(waypoint-hitter.position).slide(Vector3.UP).normalized()
		var input_amount:=lerpf(.16,1.,minf(1.,remaining.length()*2.5))
		aim_cpu_movement(direction,input_amount)
		var before:=hitter.position
		super.step_attack(delta)
		if (hitter.position-before).length()<.2*prep_velocity.length()*delta:
			rotation_drill.routes.reroute(hitter,goal)
		return
	if cpu_hitter and phase=="pass" and not approach_started:
		var remaining := (approach_runway()-hitter.position).slide(Vector3.UP)
		var amount := lerpf(.16,1.,smoothstep(.10,.65,remaining.length()))
		aim_cpu_movement(remaining.normalized(),amount if remaining.length()>.16 else 0.)
	var before_step:=hitter.position
	super.step_attack(delta)
	if not motion.is_empty(): reception.pose_origin.position+=(hitter.position-before_step).slide(Vector3.UP)
	if phase in ["cart","feed"]:
		GroundControls.face(coach,Vector3(FEED_LANES[active_lane])-coach.position,delta)
	elif phase=="receive_toss":
		var previous:=ball.position
		ball.position=feed_point(elapsed)
		message.text="Coach toss"
		var armed:=platform_held or is_finite(receive_release)
		if armed and motion.is_empty() and elapsed>RECEIVE_TIME-.6: bind_reception()
		if not motion.is_empty():
			var frame:=clampf(motion.contact+60.*(elapsed-receive_at),0.,motion.frames)
			reception.sample_receiver(motion,frame,true,reception.legs)
		var gap:=reception.segment_gap(hitter,motion,previous,ball.position)
		closest_receive_gap=minf(closest_receive_gap,gap)
		if not motion.is_empty() and gap<=0.: touched_at=elapsed
		var released:=absf(receive_release-receive_at)<=.21
		if released and elapsed-touched_at<=.095:
			if not cpu_hitter: ContactTiming.scored("Reception",receive_release-receive_at,absf(receive_release-receive_at)<.05,true)
			source=ball.position
			var apex:=maxf(5.8,catch_point.y+.5)
			var rise:=sqrt(2.*(apex-source.y)/9.81)
			forehead_arrival=rise+sqrt(2.*(apex-forehead_target.y)/9.81)
			contact_time=rise+sqrt(2.*(apex-catch_point.y)/9.81)
			super.change_feed_phase("pass")
		elif ball.position.y<=Contact.BALL_RADIUS:
			play_drill_result(false)
			ball.position=feed_point(LandingMarker.Flight.landing_time(toss_start,feed_velocity()))
			finish_reception()
			attack_floor_pending=true
			drop_velocity=feed_velocity()+Vector3.DOWN*9.81*elapsed
			message.text="Missed reception"
			if not cpu_hitter:
				ContactTiming.missed_reception(receive_release-receive_at,closest_receive_gap)
			begin("drop")
	elif phase=="pass":
		if not motion.is_empty():
			if elapsed<.28:
				reception.sample_receiver(motion,minf(motion.frames,motion.contact+elapsed*60.),true,reception.legs)
			else: finish_reception()
		message.text="Pass to setter"

func projected_landing() -> Vector3:
	if phase=="receive_toss" and not replay_inspector.active:
		return feed_point(LandingMarker.Flight.landing_time(toss_start,feed_velocity()))
	return super.projected_landing()

func feed_velocity() -> Vector3:
	return (receive_point-toss_start)/RECEIVE_TIME+Vector3.UP*4.905*RECEIVE_TIME

func feed_point(t:float) -> Vector3:
	return toss_start+feed_velocity()*t+Vector3.DOWN*4.905*t*t

func bind_reception() -> void:
	var home:=hitter.position
	var facing:=atan2(toss_start.x-home.x,toss_start.z-home.z)
	var t:=elapsed
	var previous:=(feed_point(t)-home).rotated(Vector3.UP,-facing)
	while t<RECEIVE_TIME+.30:
		t+=1./60.
		var point:=(feed_point(t)-home).rotated(Vector3.UP,-facing)
		var best:Dictionary={}
		var earliest:=INF
		for zone in zones:
			var span:=reception.zone_interval(previous,point,zone.bounds)
			if span.y>span.x and span.x<earliest:
				earliest=span.x
				best=zone
		if not best.is_empty():
			receive_at=t-(1.-earliest)/60.
			reception.set_intercept=feed_point(receive_at)
			reception.incoming_lead_seconds=maxf(0.,receive_at-elapsed)
			reception.feed_kmh=3.6*receive_point.distance_to(toss_start)/RECEIVE_TIME
			reception.pass_goal=forehead_target
			for mod in hitter.skeleton.get_children():
				if mod is SkeletonModifier3D: modifier_states[mod]=mod.active
			var original:=hitter.global_transform
			motion=reception.begin_mapped_motion(reception.pose_origin,hitter,home,toss_start,best,.12)
			receive_at=reception.align_contact(motion,feed_point,receive_at,elapsed,RECEIVE_TIME+.30)
			hitter.global_transform=original
			trace("attack_reception_grid",{"clip":motion.id,"kind":motion.kind,"cell":str(best.cell)})
			return
		previous=point

func finish_reception() -> void:
	if motion.is_empty(): return
	for mod in modifier_states: mod.active=modifier_states[mod]
	modifier_states.clear()
	hitter.global_basis=Basis(Vector3.UP,hitter.rotation.y)*Basis.from_scale(reception.athlete_scale)
	hitter.position.y=START.y
	hitter.play_action("idle",.18)
	hitter.animator.play()
	motion={}
	reception.player=null

func attacking_receive_meter() -> Dictionary:
	if phase!="receive_toss" or cpu_hitter or (not platform_held and not is_finite(receive_release)): return {}
	var offset := (receive_release if is_finite(receive_release) else elapsed)-receive_at
	return {"value":clampf(.5+offset/.4,0.,1.),"released":is_finite(receive_release)}

func update_prompts(next:String) -> void:
	if cpu_hitter: entry_widget=EntryPrompt.mount(controls_row,"Enter")
	elif next=="receive_toss": Xbox.prompts(controls_row,[["A","Hold / release to receive"],["D-pad Left/Right",location_name()]])
	else:
		Xbox.prompts(controls_row,[["LS","Move / aim"],["LT","Lock on"],["RT","Sprint"],[JOY_BUTTON_X,"Hold left"],[JOY_BUTTON_Y,"Hold middle"],[JOY_BUTTON_B,"Hold right"],[JOY_BUTTON_LEFT_SHOULDER,"Roll"],[JOY_BUTTON_RIGHT_SHOULDER,"Tip"],["D-pad Left/Right",location_name()]])

func _input(event:InputEvent) -> void:
	var simulated := event is InputEventJoypadButton and event.device==CPU_PAD_DEVICE

	if not cpu_hitter and not simulated and not settings.visible and not get_tree().paused and not replay_inspector.active:
		var step:=SpikeSpin.input_step(event)
		if step!=0:
			location_indices[active_lane]=clampi(location_indices[active_lane]+step,0,3)
			next_set.x=requested_location_x(active_lane)
			if phase not in ["set_contact","set","spike","drop"]: active_set.x=next_set.x
			show_height_preview(height_preset())
			update_prompts(phase)
			get_viewport().set_input_as_handled()
			return
	if phase=="receive_toss" and (not cpu_hitter or simulated) and not settings.visible and not get_tree().paused and not event.is_echo():
		if (event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_A)) or (event is InputEventKey and event.physical_keycode==KEY_SPACE):
			if event.is_pressed(): platform_held=true
			elif platform_held and not is_finite(receive_release):
				receive_release=elapsed
				platform_held=false
			get_viewport().set_input_as_handled()
			return
	if not settings.visible and (event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_BACK) or event is InputEventKey and event.physical_keycode==KEY_TAB): return
	super._input(event)

func _process(delta:float) -> void:
	if closing: return
	if sideline_actor and not settings.visible: sideline_actor.animator.advance(delta)
	if is_instance_valid(entry_widget) and cpu_hitter and not changing_turn and not settings.visible and not get_tree().paused:
		var down:=Input.is_key_pressed(KEY_ENTER) or (pad()>=0 and Input.is_joy_button_pressed(pad(),Xbox.physical(JOY_BUTTON_A)))
		join_time=join_time+delta if down else 0.
		if is_instance_valid(entry_widget): entry_widget.set_fraction(join_time)
		if join_time>=1.: handoff_drill(enter_hitting_turn)
	super._process(delta)

func enter_hitting_turn() -> void:
	cpu_hitter=false
	feed_index=0
	attack_lane=0
	switch_attacker(career_hitter,hitter)
	if rotation_drill.issued: rotation_drill.free_ball(Vector3.ZERO)
	coach_motion.whistle_cue.signal_drill(coach)
	reset_feed()
	update_prompts(phase)

func attack_drill_succeeded(point:Vector3,floor_hit:bool) -> bool:
	var error:=point-zone_center()
	return floor_hit and drop_net_hit.is_empty() and absf(error.x)<=HALF_ZONE and absf(error.z)<=HALF_ZONE

func attack_surface_contact(point:Vector3,floor_hit:bool) -> void:
	var first_contact:=not attack_decided
	super.attack_surface_contact(point,floor_hit)
	if cpu_hitter and first_contact and attack_decided:
		demo_last_result="%s Â· %.0f km/h Â· %s"%["Roll" if roll_shot else "Spike",strike_launch_speed*3.6,"Target hit" if attack_drill_succeeded(point,floor_hit) else "Outside the target"]
		trace("career_demo_attack",{"lane":active_lane,"zone":ZONES[shot_slot()],"decision":demo_decision,"result":demo_last_result})
	if not first_contact or not attack_decided or not attack_drill_succeeded(point,floor_hit): return
	coach_react("praise")
	if cpu_hitter:
		demo_hit=true
		return
	makes+=1
	if CareerSession.season_practice:
		rep_hit=true
		var quality:=not roll_shot and not tip_shot and absf(release_grade+GRADE_ADVANCE)<=.035 and point.distance_to(Vector3(zone_center().x,point.y,zone_center().z))<=.50
		if quality: special_hits+=1
		var gain:=CareerSession.practice_payout(makes,9,credited_hits,career_hits)-CareerSession.practice_payout(makes-1,9,credited_hits,career_hits)
		score_note=("%s · +%d "%["Precision drive" if quality else "Target hit",gain])
		show_rep_drop(true)
		show_practice_grade(graded_attempts+1)
		return
	if makes==9:
		closing=true
		if not CareerSession.practice_stage.is_empty() or CareerSession.league_started():
			CareerSession.exit_lesson_practice()
			CareerSession.season_return=true
			MenuPresentation.load_scene("res://scenes/story.tscn")
		elif CareerSession.checkpoint("blocking_lesson",0): MenuPresentation.load_scene("res://scenes/career_blocking_lesson.tscn")
	else:
		CareerSession.checkpoint("hitting_lesson",makes)
		title.text=camp_title()
		mark.position=zone_center()

func reset_drill() -> void:
	if CareerSession.checkpoint("hitting_lesson",0): MenuPresentation.load_scene(scene_file_path)

func save_and_leave_drill() -> void:
	leave()

func leave() -> void:
	if CareerSession.checkpoint("hitting_lesson",makes): MenuPresentation.load_scene("res://scenes/story.tscn")
