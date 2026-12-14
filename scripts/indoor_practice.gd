extends Control

const CourtDimensions = preload("res://scripts/court_dimensions.gd")

@export var solo_setting := false

const Court = preload("res://scripts/preview_court.gd")
const Player = preload("res://scripts/volleyball_player.gd")
const Hands = preload("res://scripts/hand_setting_pose.gd")
const TARGETS := ["10","32","72"]
const TEMPOS := ["Medium","High"]
const Xbox = preload("res://scripts/xbox_controls.gd")
const BUTTONS := [JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_B]
const KEYS := [KEY_J,KEY_I,KEY_L]
const PINS := [Vector3(4.75,2.65,3.0),Vector3(1.05,2.65,3.3),Vector3(-4.75,2.65,3.0)]
# Midway between the centers of zones 2 (x=-3) and 3 (x=0).
const BASE := Vector3(-1.5,0.04,1.35)
const ORDER := [0,2,1]
var forehead_arrival := 1.0
var catch_start_local := Vector3.ZERO
const CATCH_GIVE := .115
var SET_RECEIVE_TIME:float:
	get: return Hands.gather_seconds()
var SET_PUSH_TIME:float:
	get: return .025*Hands.contact_scale()
var PERFECT_PUSH_TIME:float:
	get: return .016*Hands.contact_scale()
const RELEASE_ADVANCE := .016
const FOREHEAD_REACH := .075
var receive_local := Vector3.ZERO
var push_axis := Vector3.UP
var last_camp_toss := Vector3.INF
var camp_call := 0
var coach_windup := 0.0
var camp_receive_spot := BASE
var camp_velocity := Vector3.ZERO
var grip_open := 0.
var camp_jump_height := .52
var camp_jump_ability := 65.
var plant_time := -1.0
var plant_start_yaw := 0.0
const PLANT_DURATION := .64
var forehead_target := Vector3.ZERO
var contact_time := 1.0
const DURATION := [1.25,1.62]
const APEX := [1.92,3.22]
const LINES := ["Welcome to the team, %s. Iâ€™m Coach Ellis.","Youâ€™re trying out at setter. Watch the three targets. Iâ€™ll toss the first ones right to you.","Three calls from each coach station. Keep your spot. Iâ€™ll toss above your forehead, including on the jump sets."]
var coach_only_feeds := false
var coach_motion := preload("res://scripts/tryout_coach.gd").new()
var last_toss := -10.0
var next_release := 0.0
var coach_goal := Vector3.ZERO
var focused := false
var active_pad := -1
var floor_speed := 0.0
var phase := ""
var elapsed := 0.0
const BallNet = preload("res://scripts/net_collision.gd")
var drop_net_hit := {}
var drop_net_time := 0.
var clock := 0.0
var spectator_prompt := PanelContainer.new()
var timing_actor: Node3D
const TIMING_LABEL_SECONDS := 1.45
var timing_note := Label.new()
var timing_until := 0.0
const ON_TIME := .065
const BUMP_ON_TIME := .115
const HAND_CUSHION := .18
var buffered_at := 0.
var buffered_contact_time := 0.
var bump_aim := Vector3.ZERO
var bump_armed := true
var bump_released := false
var bump_touched := false
var bump_overlap_time := -INF
var bump_overlap_point := Vector3.ZERO
var bump_assist_travel := 0.0
var bump_arrival := 0.
var bump_offset := 0.
var bump_follow_start := 0.
var bump_incoming := Vector3.ZERO
var reception_pose: Node3D
var pending_release := false
var input_hold := 0.0
var contact_local := Vector3.ZERO
var measured_release := false
const EntryPrompt=preload("res://scripts/drill_entry_prompt.gd")
var spectator_progress=EntryPrompt.new()
var skip_time := 0.0
var camera_lead := Vector3.ZERO
var rings := preload("res://scripts/tryout_player_ring.gd").new()
var replay_inspector := preload("res://scripts/practice_replay.gd").new()

func toggle_practice_replay() -> void:
	replay_inspector.toggle()

var camera := Camera3D.new()
var world := Node3D.new()
var setter: Node3D
var targets: Array[Node3D] = []
var squat := preload("res://scripts/tryout_squat.gd").new()
const Contact = preload("res://scripts/gym_physics.gd")
var rotation_drill := preload("res://scripts/tryout_rotation.gd").new()
var contacts := Contact.new()
var training_club:Dictionary={}
var gym := preload("res://scripts/tryout_gym.gd").new()
var seats_in_use: Array[RefCounted] = []
var last_contact := -100.0
var cushion := 0.0
var early_switch_until := -1.0
var roll_time := -1.0
var drop_velocity := Vector3.ZERO
var old_palms := {}
var jump := preload("res://scripts/setter_jump.gd").new()
var cpu_setting := false
var cpu_bump := false
var cpu_jump_lead := .40
const CPU_TIMINGS := ["Natural","Early","On time","Late"]
var cpu_timing_mode := 0
var cpu_release_delay := 0.
var cpu_jump_started := false

func plan_cpu_timing() -> void:
	cpu_jump_started=false
	cpu_jump_lead=.40
	cpu_release_delay=0.
	if not automatic_setter() or demonstration: return
	var rng=rotation_drill.random
	cpu_jump_lead=rng.randf_range(.31,.46)
	if solo_setting:
		var jump_error: float = (1.-camp_jump_ability*setter.stamina.effectiveness()/100.)*.14
		cpu_jump_lead=.07+jump.flight_duration(setter.stamina.jump_height(camp_jump_height),true)*.5+rng.randf_range(-jump_error,jump_error)
	var clean_chance: float = setter.effective_rating("Forearm setting" if cpu_bump and cpu_setting else "Hand setting")/100. if solo_setting else .32
	if rng.randf()>clean_chance:
		cpu_release_delay=rng.randf_range(.012,.055)*(-1. if rng.randf()<.5 else 1.)

	if cpu_setting and cpu_timing_mode!=0:
		cpu_release_delay=cpu_preview_offset()

func cpu_preview_offset() -> float:
	# Late forearm contact must still happen above the floor on fast feeds.
	return [-0.14,0.0,0.065][cpu_timing_mode-1] if cpu_bump else [-0.10,0.0,0.10][cpu_timing_mode-1]

func set_cpu_timing_mode(mode: int) -> void:
	cpu_timing_mode=mode
	prompt_phase=""
	update_prompts(phase)
	if cpu_setting and phase=="pass" and not bump_released:
		plan_cpu_timing()

var demonstration := false

func automatic_setter() -> bool:
	return cpu_setting or demonstration or rotation_drill.turn!=0
var demo_index := 0
var pressed_at := 0.0
var endpoint := Vector3.ZERO
var settings := preload("res://scripts/tryout_pause.gd").new()
var yaw := 0.0
var elevation := 27.0
var camera_pan := 0.0
var player_inspector:CanvasLayer
var distance := 12.0
var meter := ProgressBar.new()

var coach: Node3D

const LandingMarker = preload("res://scripts/ball_landing_marker.gd")
var ball := MeshInstance3D.new()
var panel := PanelContainer.new()
var title := Label.new()
var message := Label.new()
var controls_row := HFlowContainer.new()
var prompt_phase := ""
var hint := Label.new()
var skip := TextureProgressBar.new()
var finish := Button.new()
var retry := Button.new()
var score_strip := HBoxContainer.new()
var score_labels: Array[Label]=[]
var score_cue := AudioStreamPlayer.new()
var scorecard: Array=[]
var placement_error := 10.
var rep := 0
var held := -1
var selected_tempo := 1
var previous_time_scale := 1.0
var slow_motion := false
var preview_until := 0.0
var source := Vector3.ZERO
var catch_point := Vector3.ZERO
var target := 0
var free_squat := preload("res://scripts/tryout_squat.gd").new()
var free_jump := preload("res://scripts/setter_jump.gd").new()
var free_jump_used := false
var free_target := -1
var free_press := 0.0
const GroundControls = preload("res://scripts/player_ground_controls.gd")
var shuffle_steps := {}
var ground_velocity := {}
var cue_until := 0.0
var meter_start := 0.
var meter_rate := 1.
var grade_contact := Vector2.ZERO
var grade_band := Vector2(.55,.85)
var push_time := SET_PUSH_TIME
var graded_fill := 0.0
var first_contact := -100.0
var set_grade_until := 0.0
var set_error := 0.0
var energy := {}
var toss_curve := 1.0
var toss_spin := Vector3.ZERO
var preview_enabled := false
var tempo := 0
var success := false
var rim_touch_credited := false
var feedback := ""
var flight_time := 1.0

@export var populated_practice := false

func athlete(at: Vector3,color: String) -> Node3D:
	var actor := Player.new()
	actor.team_color = Color(color)
	actor.position = at
	world.add_child(actor)
	actor.animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actor.get_node("DirectionArrows").hide()
	var turn_steps := preload("res://scripts/ground_turn_steps.gd").new()
	turn_steps.name="GroundTurnSteps"
	turn_steps.actor=actor
	actor.skeleton.add_child(turn_steps)
	actor.skeleton.add_child(preload("res://scripts/practice_joint_limits.gd").new())
	actor.limit_live_turns(replay_inspector)
	actor.watch_ball(ball)
	return actor

var original_render_scale := 1.0
var original_scaling_mode := Viewport.SCALING_3D_MODE_BILINEAR
var original_msaa := Viewport.MSAA_DISABLED

var floor_sound_count := 0
var attack_floor_pending := false
var hard_spike_floor_pending := false
var wall_impact := AudioStreamPlayer.new()
var floor_impact := AudioStreamPlayer.new()

var court_boundary:=preload("res://scripts/court_boundary_flash.gd").new()
var landing_ring: MeshInstance3D
var held_input := preload("res://scripts/held_input_hud.gd").new()

func _ready() -> void:
	if held_input.get_parent()==null: add_child(held_input)
	floor_impact.stream=preload("res://assets/audio/floor_impacts.tres")
	add_child(floor_impact)
	wall_impact.stream=preload("res://assets/audio/ball_floor.wav")
	wall_impact.pitch_scale=.78
	add_child(wall_impact)
	original_render_scale=get_viewport().scaling_3d_scale
	original_scaling_mode=get_viewport().scaling_3d_mode
	original_msaa=get_viewport().msaa_3d
	add_to_group("practice_soundtrack")
	add_child(world)
	MenuPresentation.court_load_stage(42,"Building court")
	if CareerSession.season_practice:
		var career := CareerSession.season_world()
		var club: Dictionary = career.teams.get(career.user_team,{})
		if not club.is_empty():
			training_club=club
			gym.club_name = club.training_gym
			gym.league_tier = CareerSession.club_tier(career)
			gym.club_color = club.kit
			gym.club_mark = preload("res://scripts/club_emblem.gd").texture(str(club.mark),club.kit)
	world.add_child(gym)
	if gym.league_tier in [1,2]:
		preload("res://scripts/team_benches.gd").build_commentary_desk(gym)
	preload("res://scripts/tryout_gym.gd").light_gym(world)
	StorySession.apply_render_quality(get_viewport(),.90 if get_viewport().get_window().size.y>900 else 1.,Viewport.MSAA_2X)
	camera.fov = 52
	world.add_child(camera)
	camera.current = true
	MenuPresentation.court_load_stage(60,"Preparing players")
	setter = athlete(Vector3(-0.8,0.04,1.1),"e97937")
	var profile := CareerSession.profile()
	if solo_setting and profile.is_empty(): profile=preload("res://scripts/player_profile.gd").load_profile()
	setter.apply_profile(profile)
	setter.play_action("idle")
	coach = athlete(Vector3(-2.5,0.04,-1.2),"48574d")
	coach.play_action("idle")
	preload("res://scripts/practice_kit.gd").apply(setter,false)
	preload("res://scripts/practice_kit.gd").apply(coach,true)
	setter.set_meta("school_photo",SchoolHeadshots.request(setter.attributes))
	coach_motion.dress(coach)
	if not solo_setting and not populated_practice: seat_teammates()
	for i in PINS.size():
		var basket := preload("res://scripts/tryout_target.gd").new()
		basket.position = PINS[i]
		basket.is_net = true
		basket.depth = 0.88 if basket.is_net else 0.50
		world.add_child(basket)
		targets.append(basket)
	ball.mesh = preload("res://scripts/animation_ball_preview.gd").make_ball()
	world.add_child(ball)
	world.add_child(court_boundary)
	landing_ring=LandingMarker.attach(ball,projected_landing)
	MenuPresentation.court_load_stage(78,"Preparing drill")
	rotation_drill.configure(self)
	add_child(replay_inspector)
	for a in rotation_drill.roster: energy[a]=a.stamina
	rings.game=self
	add_child(rings)
	squat.configure(world)
	free_squat.configure(world)
	free_jump.front_limit=14.0
	build_hud()
	build_score_strip()
	if StorySession.dev_mode():
		player_inspector=preload("res://scripts/practice_player_inspector.gd").new()
		player_inspector.practice=self
		add_child(player_inspector)
	build_settings()
	var commands := preload("res://scripts/tryout_command_overlay.gd").new()
	commands.game = self
	add_child(commands)
	MenuPresentation.court_load_stage(90,"Preparing gym")
	start_drill()
	if populated_practice and not has_meta("live_sampler") and not has_meta("sampling_attack"):
		var ambience := preload("res://scripts/practice_ambience.gd").new()
		add_child(ambience)
		ambience.populate(self)

	if not training_club.is_empty():
		var kit:=preload("res://scripts/practice_kit.gd")
		var color:Color=training_club.get("home_jersey",training_club.kit)
		var accent:=StorySession.club_kit_accent(training_club.kit,color)
		var crest:Texture2D=gym.club_mark
		for actor in world.get_children():
			if not actor is Player or not actor.shirt_fabric: continue
			actor.team_color=color
			if actor.shorts_fabric:
				kit.match_uniform(actor,color,accent)
			else:
				actor.shirt_fabric.set_shader_parameter("fabric",color.darkened(.30))
				actor.shirt_fabric.set_shader_parameter("club_staff",true)
			actor.shirt_fabric.set_shader_parameter("team_crest",crest)

func finish_intro() -> bool:
	return true

func reset_drill() -> void:
	trace("drill_reset",{})
	MenuPresentation.load_scene(scene_file_path)

func start_drill() -> void:
	start_practice()

func register_student(actor: Node3D, variant: int) -> void:
	var names := ["Jordan Reyes","Micah Bell","Noah Park","Eli Chen","Kai Singh","Luca Costa","Sam Rivera","Jules Martin","Rin Ito","Ari Kim","Alex Lewis","Sol Evans","Toby Wright","Casey Lee","Morgan Cole","Jamie Hall","Reese Gray","Dev Patel"]
	var index := variant - 1 if variant < 20 else variant - 12
	var values := {"name":names[index],"age":15 + index % 4,"hometown":["Hamilton","Burlington","Toronto","Oshawa","Kingston"][index % 5],"handedness":"Left" if index % 4 == 1 else "Right"}
	if variant >= 20: values.height_cm = 172 + ((variant - 20) * 7) % 29
	if variant == 1:
		values.merge({"vertical_in":42,"Spike placement":85,"Arm swing":85,"Strength":85})
	actor.apply_profile(values)
	actor.set_meta("school_photo",SchoolHeadshots.request(actor.attributes,variant,actor.team_color))

func seat_teammates() -> void:
	seats_in_use.append_array(gym.seat_teammates(athlete,register_student))

func build_hud() -> void:
	panel.anchor_top = 1
	panel.anchor_bottom = 1
	panel.offset_left = 20
	panel.offset_bottom = -22
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel",MenuPresentation.box(Color("112534ed"),Color("6de4d1"),4))
	add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	title.add_theme_color_override("font_color",Color("7be3d3"))
	column.add_child(title)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 395
	message.add_theme_font_size_override("font_size",20)
	column.add_child(message)
	hint.add_theme_font_size_override("font_size",13)
	hint.add_theme_color_override("font_color",Color("c1d0ce"))
	column.add_child(hint)
	column.add_child(controls_row)
	controls_row.custom_minimum_size.x = 480
	meter.custom_minimum_size = Vector2(180,5)
	meter.add_theme_stylebox_override("fill",MenuPresentation.box(Color("69dfc7"),Color("69dfc7"),0))
	meter.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	meter.hide()
	meter.show_percentage = false
	column.add_child(meter)
	retry.text="Restart tryout"
	retry.pressed.connect(reset_drill)
	column.add_child(retry)
	retry.hide()
	finish.text = "Continue story"
	finish.pressed.connect(leave)
	column.add_child(finish)
	finish.hide()
	var img := Image.create(54,54,false,Image.FORMAT_RGBA8)
	for y in 54:
		for x in 54:
			var r := Vector2(x-26.5,y-26.5).length()
			img.set_pixel(x,y,Color(1,1,1,clampf(minf(r-19,25-r),0,1)))
	var ring := ImageTexture.create_from_image(img)
	skip.texture_under = ring
	skip.tint_under = Color("445a68")
	skip.texture_progress = ring
	skip.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	skip.tint_progress = Color("72e2cf")
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -86
	skip.offset_top = -88
	skip.offset_right = -32
	skip.offset_bottom = -34
	add_child(skip)
	add_child(spectator_prompt)
	spectator_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spectator_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	spectator_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	spectator_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	spectator_prompt.offset_bottom = -24
	spectator_prompt.add_theme_stylebox_override("panel",MenuPresentation.box(Color("112534f5"),Color("6de4d1"),3))
	var skip_column := VBoxContainer.new()
	spectator_prompt.add_child(skip_column)
	spectator_progress.key_name="Space"
	add_child(timing_note)
	timing_note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	timing_note.add_theme_font_size_override("font_size",20)
	timing_note.add_theme_constant_override("outline_size",5)
	timing_note.hide()
	skip_column.add_child(spectator_progress)
	spectator_prompt.hide()
	skip.hide()

func begin(next: String) -> void:
	early_switch_until=-1.
	if next in ["drop","spike"]:
		if not drop_net_hit.is_empty() and not has_meta("live_sampler"): gym.get_node("DynamicNet").sample({},0.)
		drop_net_hit={}
		drop_net_time=0.
	if next=="drop": roll_time=-1.
	trace("phase",{"next":next})
	update_prompts(next)
	meter.hide()
	phase = next
	elapsed = 0
	held = -1

func update_prompts(next: String) -> void:
	var group := "spectate" if rotation_drill.turn == 1 and next not in ["intro","complete"] else next if next in ["intro","complete","ground"] else "practice"
	if group==prompt_phase: return
	prompt_phase = group
	var entries := []
	match group:
		"spectate": entries = [[JOY_BUTTON_A,"Hold to skip"]]
		"intro": entries = [[JOY_BUTTON_A,"Hold to skip"]]
		"complete": entries = [[JOY_BUTTON_A,"Continue"]]
		"ground": entries = [[JOY_BUTTON_LEFT_SHOULDER,"Next toss"],[JOY_BUTTON_START,"Settings"]]
		_:
			if solo_setting:
				entries.append([BUTTONS[0],"Hold to set to 4"])
				if middle_available(): entries.append([BUTTONS[1],"Hold to set middle"])
				entries.append([BUTTONS[2],"Hold to back set"])
				entries.append(["RS","Aim / release to bump"])
			else:
				for i in BUTTONS.size(): entries.append([BUTTONS[i],TARGETS[i]])
			entries.append_array([[JOY_BUTTON_RIGHT_SHOULDER,"Set height"],[JOY_BUTTON_LEFT_STICK,"Show / hide arc"],[JOY_BUTTON_LEFT_SHOULDER,"Hold with target to jump set"],["LT","Focus"],["RT","Sprint"],[JOY_BUTTON_START,"Settings"]])
	if solo_setting:
		if cpu_setting:
			entries=[[JOY_BUTTON_LEFT_STICK,"Timing: "+CPU_TIMINGS[cpu_timing_mode]],[JOY_BUTTON_RIGHT_SHOULDER,"Set height"],[JOY_BUTTON_START,"Settings"]]
			if not cpu_bump: entries.push_front([BUTTONS[called()],["CPU set to 4","CPU set middle","CPU back set"][called()]])
			entries.push_front([JOY_BUTTON_RIGHT_STICK,"Watch hand sets" if cpu_bump else "Watch bump sets"])
		entries.push_front(["View","Take control" if cpu_setting else "Watch CPU set"])
	Xbox.prompts(controls_row,entries)

func camp_title() -> String:
	if cpu_setting and cpu_bump: return "SET TO TARGET   /   CPU BUMP SETTER"
	return "SET TO TARGET   /   CPU SETTER" if cpu_setting else "SET TO TARGET   /   PLAYER SETTER"

func switch_camp_control() -> void:
	cpu_setting = not cpu_setting
	refresh_camp_control()

func refresh_camp_control() -> void:
	squat.cancel()
	focused=false
	held=-1
	pending_release=false
	prompt_phase=""
	if phase in ["feed","pass","set_contact","forehead_catch"]:
		rotation_drill.free_ball(Vector3.ZERO)
		reset_feed()
	else:
		update_prompts(phase)
	title.text=camp_title()

func leave() -> void:
	MenuPresentation.load_scene("res://scenes/drills.tscn" if solo_setting else "res://scenes/story.tscn")

func start_practice() -> void:
	cpu_setting = solo_setting
	coach_motion.whistle_cue.signal_drill(coach)
	if not solo_setting: rotation_drill.advance_turn()
	rotation_drill.stage_start()
	skip_time = 0
	demonstration = false
	demo_index = 0
	reset_feed()
	if rotation_drill.turn == 1: say(coach, "%s, you're up first." % setter.display_name,4.0)

func jump_rep() -> bool:
	if cpu_setting and cpu_bump: return false
	if not automatic_setter(): return jump.active or (held>=0 and jump_modifier())
	if solo_setting: return rep%2==1
	return demo_index%2==1 if demonstration else rotation_drill.round_index==1

func called() -> int:
	if solo_setting: return int(StorySession.drill_preset.get("set_target",camp_call))
	return ORDER[demo_index if demonstration else rotation_drill.attempts]

func middle_available() -> bool:
	return camp_receive_spot.z>1. and absf(camp_receive_spot.x)<CourtDimensions.HALF_WIDTH

func camp_toss_rise(air_time: float) -> float:
	return maxf(3.2,9.81*air_time*air_time/8.)

func choose_camp_toss() -> Vector3:
	if solo_setting and StorySession.drill_preset.has("set_drift"):
		var drift := float(StorySession.drill_preset.set_drift)
		return BASE+Vector3(drift*(1. if rep%2==0 else -1.),0.,-drift)
	var rng = rotation_drill.random
	var start := Vector3(setter.position.x,BASE.y,setter.position.z)
	for attempt in 64+23*18:
		var spread := 1.35 if rng.randf()<.8 else 3.1
		var spot := BASE+Vector3(rng.randfn(0.,spread),0.,rng.randfn(0.,spread))
		if attempt>=64:
			var cell := attempt-64
			spot=Vector3(-5.5+(cell%23)*.5,BASE.y,-5.5+floorf(cell/23.)*.5)
		if absf(spot.x-last_camp_toss.x)<1. or absf(spot.z-last_camp_toss.z)<1.: continue
		if absf(spot.x)>5.85 or spot.z< -5.85 or spot.z>3.4: continue
		var distance := start.distance_to(spot)
		if distance<.05 or distance>4.65*minf(1.,camp_speed_scale()): continue
		var clear := true
		for obstacle in [coach,rotation_drill.basket]:
			var center := Vector3(obstacle.position.x,BASE.y,obstacle.position.z)
			# A setter can finish the previous rep inside the clearance margin.
			# Accept an outward route that exits it without cutting closer.
			var clearance := minf(1.35,start.distance_to(center))
			var nearest := Geometry3D.get_closest_point_to_segment(center,start,spot)
			if spot.distance_to(center)<1.35 or nearest.distance_to(center)+.001<clearance:
				clear=false
				break
		if clear: return spot
	return Vector3.INF

var drill_result_played := false
var drill_grade_label: Label
var drill_grade_hits := 0
var drill_grade_reps := 0

func play_drill_result(made:bool) -> void:
	if drill_result_played or replay_inspector.active or has_meta("live_sampler") or has_meta("sampling_attack"): return
	drill_result_played=true
	ContactTiming.drill_result(made)
	if not CareerSession.season_practice and StorySession.drill_preset.size()>2:
		drill_grade_reps+=1
		if made: drill_grade_hits+=1
		if not is_instance_valid(drill_grade_label):
			drill_grade_label=Label.new()
			add_child(drill_grade_label)
			drill_grade_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			drill_grade_label.offset_left=-280
			drill_grade_label.offset_right=-22
			drill_grade_label.offset_top=44
			drill_grade_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			drill_grade_label.add_theme_constant_override("outline_size",6)
		drill_grade_label.text="Teammate grade  %s   ·   %d/%d" % [CareerSession.practice_grade(drill_grade_hits,drill_grade_reps),drill_grade_hits,drill_grade_reps]
	if not CareerSession.season_practice:
		ContactTiming.drill_indicator(made)

func reset_feed() -> void:
	drill_result_played=false
	rim_touch_credited=false
	attack_floor_pending=false
	hard_spike_floor_pending=false
	bump_aim=Vector3.ZERO
	bump_released=false
	bump_touched=false
	bump_overlap_time=-INF
	bump_assist_travel=0.
	if reception_pose: reception_pose.reset()
	if solo_setting:
		camp_receive_spot=choose_camp_toss()
		if not camp_receive_spot.is_finite():
			begin("waiting_for_space")
			return
		var choices := [0,2]
		if middle_available(): choices.append(1)
		camp_call=choices[rotation_drill.random.randi_range(0,choices.size()-1)]
		prompt_phase=""
		plant_time=-1.
		setter.skeleton.get_node("GroundTurnSteps").set_sequence(-1.,cpu_setting)
		camp_velocity=Vector3.ZERO
	refresh_scores()
	pending_release = false
	measured_release = false
	placement_error=10.
	success=false
	set_grade_until=0.0
	for i in targets.size(): targets[i].beacon.visible=i==called()
	last_contact = -100
	first_contact = -100
	cushion = 0
	old_palms.clear()
	begin("cart" if not demonstration else "walk")
	coach_goal = rotation_drill.basket.position+rotation_drill.FEED_SPOT
	squat.cancel()
	if jump.active:
		jump.active=false
		setter.position.y=BASE.y
	if demonstration: setter.position = BASE
	if not solo_setting or automatic_setter() or Vector3(ground_velocity.get(setter,Vector3.ZERO)).length()<.075:
		setter.rotation.y = atan2(coach.position.x-BASE.x,coach.position.z-BASE.z)
		setter.play_action("idle")
	catch_point = BASE + Vector3.UP*(1.93*setter.height_cm/180.0 + (preload("res://scripts/setter_jump.gd").COURT_VERTICAL_SCALE*setter.stamina.jump_height(camp_jump_height if solo_setting else .52) if jump_rep() else 0.0))
	coach.show()
	if not coach_only_feeds: coach.rotation.y = atan2(catch_point.x-coach.position.x,catch_point.z-coach.position.z)
	ball.visible = demonstration or rotation_drill.issued!=null
	apply_camera()
	if demonstration: title.text="COACH DEMO   /   %d OF 3" % (demo_index+1)
	message.text = (["Position 4","Middle","Back set"][called()] if solo_setting else TARGETS[called()])+"    /    "+(("Jump set" if jump_rep() else "Standing set") if automatic_setter() else "Choose your set")
	if not demonstration:
		var made := 0
		for attempt in scorecard:
			if attempt.setter==rotation_drill.turn and attempt.made: made+=1
		title.text="ZONE %d   /   %s   /   %d/9 MADE" % [[1,6,5][rotation_drill.round_index],TARGETS[called()],made]
		if called()==2: message.text = "72   /   Back set"
	if solo_setting: title.text=camp_title()
	panel.visible=demonstration or rotation_drill.turn==0
	hint.text = ""
	hint.hide()
	meter.value = 0

func apply_camera() -> void:
	place_practice_camera(gym.transform*Vector3(0,1.35,1.0)+camera_lead,distance)

func place_practice_camera(pivot: Vector3, arm_length: float) -> void:
	var angle := deg_to_rad(elevation)
	var arm := gym.basis*Vector3(sin(yaw)*cos(angle),sin(angle),-cos(yaw)*cos(angle))*arm_length
	var obstruction := contacts.sweep(world,contacts.camera_shape,pivot,arm,Contact.GYM)
	camera.position = pivot+arm*float(obstruction.get("fraction",1.0))
	camera.look_at(pivot)
	camera.rotate_y(-camera_pan)

func build_settings() -> void:
	settings.configure(self)
	settings.visibility_changed.connect(func(): rotation_drill.pause_balls(settings.visible))

func projected_landing() -> Vector3:
	if replay_inspector.active or ball.position.y<=.15: return Vector3.INF
	match phase:
		"pass":
			if forehead_arrival>.001: return LandingMarker.ballistic(source,(forehead_target-source)/forehead_arrival+Vector3.UP*4.905*forehead_arrival)
		"set": return LandingMarker.parabola(source,endpoint,flight_time,set_arc_height)
		"drop","spike","rim":
			if not drop_net_hit.is_empty(): return BallNet.after_hit(drop_net_hit,drop_net_hit.end_time)
			if roll_time<0.: return LandingMarker.ballistic(ball.position,drop_velocity)
	return Vector3.INF

func arc(a: Vector3,b: Vector3,t: float,height: float) -> Vector3:
	var u := clampf(t,0,1)
	return a.lerp(b,u)+Vector3.UP*4.0*height*u*(1.0-u)

func set_flight_point(progress:float) -> Vector3:
	return arc(source,endpoint,progress,set_arc_height)

func set_completion_time() -> float:
	return flight_time

func pad() -> int:
	var pads := Input.get_connected_joypads()
	return active_pad if active_pad in pads else (-1 if pads.is_empty() else pads[0])

func axis(which: JoyAxis) -> float:
	var id := pad()
	return Input.get_joy_axis(id,which) if id >= 0 else 0.0

func set_heading(actor: Node3D,choice: int) -> float:
	var travel:Vector3=PINS[choice]-actor.position
	if actor==setter and automatic_setter():
		var direction:=Hands.zone_four_facing(actor.position,PINS[0])
		return atan2(direction.x,direction.z)
	if actor.basis.z.slide(Vector3.UP).dot(travel)<0.: return actor.rotation.y
	var aim: Vector3=(PINS[choice]-actor.position).slide(Vector3.UP).normalized()
	return atan2(aim.x,aim.z)

func set_alignment(actor: Node3D,choice: int) -> float:
	var angle := absf(angle_difference(actor.rotation.y,set_heading(actor,choice)))
	return 1.-smoothstep(deg_to_rad(18. if choice==2 else 8.),deg_to_rad(140.),angle)

func facing_scatter(actor: Node3D,choice: int) -> Vector3:
	var radius := (.035 if choice==2 else 0.)+.65*(1.-set_alignment(actor,choice))
	var angle := rotation_drill.random.randf()*TAU
	return Vector3(cos(angle),0,sin(angle))*radius*sqrt(rotation_drill.random.randf())

func track_feed_or_target(dt: float) -> void:
	if not automatic_setter() and axis(Xbox.trigger(true))<=.25 and not Input.is_key_pressed(KEY_CTRL): return
	if automatic_setter() or held>=0:
		face_set(setter,held,dt)
		return
	var offset := (ball.position-setter.position).slide(Vector3.UP)
	if offset.length()>.12: focus_headings[setter]=atan2(offset.x,offset.z)

func face_set(actor: Node3D,choice: int,dt: float) -> void:
	var heading := set_heading(actor,choice)
	focus_headings[actor]=heading
	actor.rotation.y=rotate_toward(actor.rotation.y,heading,dt*(10./3.))

func cycle_height() -> void:
	selected_tempo=(selected_tempo+1)%TEMPOS.size()
	preview_until=clock+2.

func accepts_rim_touch() -> bool:
	return false

func toss_at(time: float) -> Vector3:
	return source.lerp(forehead_target,time/forehead_arrival)+Vector3.UP*(4.905*time*(forehead_arrival-time))

func camp_speed_scale() -> float:
	return lerpf(.65,1.25,setter.effective_rating("Speed")/100.)

func camp_range(height_index: int, airborne := false) -> float:
	var base: float=setter.reachable_set(Vector3.ZERO,Vector3.RIGHT*100.,airborne).x
	return base*(.78 if height_index==1 else 1.)

func set_destination(origin: Vector3, aim: Vector3, height_index: int) -> Vector3:
	var airborne := setter.position.y-BASE.y>.12
	var motion: Vector3=jump.horizontal_velocity() if airborne and jump.active else Vector3.ZERO
	var scale := .78 if solo_setting and height_index==1 else 1.
	return setter.reachable_set(origin,aim,airborne,motion,DURATION[height_index],scale)

var set_arc_height := 3.22

func requested_set_arc() -> float:
	return APEX[tempo]

func start_set_flight() -> void:
	set_arc_height=requested_set_arc()
	flight_time=DURATION[tempo]*sqrt(set_arc_height/float(APEX[tempo]))

func chosen_tempo() -> int:
	return selected_tempo

var still_seconds := 0.0

func move_setter(delta: float,actor: Node3D=setter,off_ball := false) -> bool:
	var motion := Vector2(axis(JOY_AXIS_LEFT_X),axis(JOY_AXIS_LEFT_Y))
	motion += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var amount := clampf((motion.length()-.14)/.86,0.,1.)
	motion=motion.normalized()*amount*lerpf(.64,1.,amount)
	var direction := GroundControls.screen_motion(Vector2(motion.x,-motion.y),camera.global_basis) if off_ball or solo_setting else Vector3.ZERO
	var focus := GroundControls.focus(axis)
	var sprint := GroundControls.sprint(axis)
	if not off_ball and focus!=focused:
		focused = focus
		trace("focus",{"active":focus})
		message.text = ("Focused on ball   /   " if focus else "")+TARGETS[called()]
	sprint=sprint and energy[actor].can_sprint()
	if sprint and not direction.is_zero_approx(): energy[actor].spend(delta*25,"Sprint")
	var speed := GroundControls.speed(focus,sprint)
	var previous_position := actor.position
	if solo_setting and actor==setter: speed*=camp_speed_scale()
	var planting := not off_ball and (phase=="set_contact" or (phase=="pass" and held>=0 and elapsed>contact_time-.13))
	var velocity: Vector3=ground_velocity.get(actor,Vector3.ZERO)
	var desired := direction*speed
	if planting: desired*=.30
	velocity=velocity.move_toward(desired,delta*(21. if planting or desired.is_zero_approx() else 15.))
	actor.position = rotation_drill.move_actor(actor,velocity*delta)
	ground_velocity[actor]=(actor.position-previous_position)/maxf(.001,delta)
	if solo_setting and not off_ball: camp_velocity=(actor.position-previous_position)/maxf(.001,delta)
	if not off_ball: actor.position.z = minf(actor.position.z,3.65)
	var at_net := absf(actor.position.z-4.)<1.55 and absf(direction.x)>absf(direction.z)*1.35 and not sprint
	var focus_point := ball.position if ball.visible else coach.position
	var facing := focus_point-actor.position if focus else (coach.position-actor.position if phase=="walk" and direction.is_zero_approx() else direction)
	if at_net and not focus: facing=Vector3(0,0,1 if actor.position.z<4 else -1)
	var choice := free_target if off_ball else held
	if not off_ball and phase in ["feed","pass"] and focus:
		pass # The live feed updates focus after moving the ball this frame.
	elif focus and choice>=0:
		face_set(actor,choice,delta)
	elif Vector2(facing.x,facing.z).length()>0.05:
		actor.rotation.y = rotate_toward(actor.rotation.y,atan2(facing.x,facing.z),delta*(3.33 if focus else 4.5))
	var resting := direction.is_zero_approx() and not focus and not free_squat.charging and not free_jump.active and choice < 0 and (off_ball or phase == "ground")
	still_seconds = still_seconds + delta if resting else 0.0
	if still_seconds >= 3.0:
		actor.play_action("base/Idle",0.65)
	elif planting or focus or at_net:
		actor.play_action("idle",.22)
	else:
		actor.play_ground_gait(velocity.length())

	if not shuffle_steps.has(actor): shuffle_steps[actor]=preload("res://scripts/directional_footwork.gd").new(actor)
	var steps: RefCounted=shuffle_steps[actor]
	GroundControls.shuffle(actor,steps,ground_velocity[actor],(focus or at_net) and not planting,delta)
	return not direction.is_zero_approx()

var angular_speed := {}
var focus_headings := {}

var changing_turn := false

var cpu_goals := {}

func cpu_goal(id: int) -> int:
	if not cpu_goals.has(id):
		for entry in scorecard:
			if entry.setter==id and entry.has("cpu_goal"):
				cpu_goals[id]=entry.cpu_goal
				return cpu_goals[id]
		cpu_goals[id]=rotation_drill.random.randi_range(2,4)
	return cpu_goals[id]

func cpu_aims_inside(id: int) -> bool:
	var remaining := 9
	var needed := cpu_goal(id)
	for entry in scorecard:
		if entry.setter == id:
			remaining -= 1
			if entry.made: needed -= 1
	return remaining > 0 and rotation_drill.random.randi_range(1,remaining) <= needed

func handoff_drill(handoff: Callable) -> void:
	if changing_turn: return
	changing_turn=true
	finish_drill_handoff.call_deferred(handoff)

func finish_drill_handoff(handoff: Callable) -> void:
	if handoff.is_valid(): handoff.call()
	changing_turn=false

func change_setter(skipping: bool) -> void:
	changing_turn = true
	skip.hide()
	finish_setter_change.call_deferred(skipping)

func finish_setter_change(skipping: bool) -> void:
	if skipping:
		var previous := scorecard.duplicate(true)
		var done := 0
		for entry in scorecard:
			if entry.setter == 1: done += 1
		for i in range(done,9):
			var made := cpu_aims_inside(1)
			scorecard.append({"setter":1,"cpu_goal":cpu_goal(1),"target":ORDER[i%3],"station":i/3,"made":made,"error":0.22 if made else 1.65})
		if not save_scorecard():
			scorecard.assign(previous)
			changing_turn = false
			return
		rotation_drill.free_ball(Vector3.DOWN)
	rotation_drill.advance_turn()
	for i in 3:
		rotation_drill.roster[i].position = BASE if i == rotation_drill.turn else rotation_drill.WAIT[(i-rotation_drill.turn+3)%3]
	jump.active = false
	skip_time = 0
	camera_lead = Vector3.ZERO
	prompt_phase = ""
	reset_feed()
	changing_turn = false

var contact_glow:=preload("res://scripts/contact_highlights.gd").new()

func _process(delta: float) -> void:
	if not replay_inspector.active and not settings.visible: contact_glow.advance(delta)
	InteractionTrace.begin_work()
	measured_practice_gameplay(delta)
	InteractionTrace.end_work("practice_gameplay")

func measured_practice_gameplay(delta: float) -> void:
	spectator_prompt.visible = rotation_drill.turn == 1 and phase not in ["intro","net_guide","complete"] and not demonstration and not settings.visible and not changing_turn
	if changing_turn: return
	update_speech(delta)
	update_timing_note()
	score_strip.visible=not solo_setting and phase not in ["intro","net_guide"] and not settings.visible and (not demonstration or phase=="complete")
	if settings.visible or phase=="net_guide": return
	if coach_motion.whistle_cue.step_whistle(coach,delta): return
	if phase=="complete":
		clock+=delta
		rotation_drill.huddle(delta)
		return
	if rotation_drill.turn == 1 and phase != "intro" and not demonstration:
		var holding := Input.is_key_pressed(KEY_SPACE) or (pad() >= 0 and Input.is_joy_button_pressed(pad(),Xbox.physical(JOY_BUTTON_A)))
		skip_time = minf(1,skip_time + delta) if holding else 0.0
		spectator_progress.set_fraction(skip_time)
		if skip_time >= 1:
			change_setter(true)
			return
	var before := {}
	for actor in rotation_drill.roster+[coach]+rotation_drill.workers.map(func(w): return w.actor):
		before[actor]=actor.rotation.y
	focus_headings.clear()
	step_practice(delta)
	if not coach_only_feeds and phase in ["pass","set","set_contact","result","drop"]:
		var active:Node3D=setter
		if "hitter" in self and get("hitter")!=null: active=get("hitter")
		if "automatic_block" in self and not get("blockers").is_empty(): active=call("frame_editor_blocker")
		GroundControls.face(coach,active.position-coach.position,delta)
	# Compose all AI, input and animation requests first. Enforce a single
	# turn budget per actor even when several actions change in one frame.
	var dt := minf(delta,.05)
	for actor: Node3D in before:
		if actor==setter and cpu_setting and plant_time>=0. and not jump.active: continue
		var old: float=before[actor]
		var heading: float=focus_headings.get(actor,actor.rotation.y)
		var change := angle_difference(old,heading)
		var limit := 3.33 if focus_headings.has(actor) or (actor==setter and focused) else 4.5
		if actor==setter and automatic_setter() and (held>=0 or phase=="set") and focus_headings.has(actor):
			limit=Hands.CPU_SQUARE_RATE
			if phase=="pass":
				var remaining := maxf(.08,contact_time+cpu_release_delay-RELEASE_ADVANCE-elapsed-(.05 if held==2 else .18))
				limit=clampf(absf(change)/remaining,limit,3.45 if held==2 else 4.3)
		if focus_headings.has(actor): limit=minf(limit,sqrt(2.*20.*absf(change)))
		var desired := clampf(change/maxf(.0001,dt),-limit,limit)
		var velocity := move_toward(float(angular_speed.get(actor,0.)),desired,dt*20.)
		if focus_headings.has(actor) and (absf(change)<.001 or (velocity*change>0. and absf(velocity*dt)>=absf(change))):
			actor.rotation.y=heading
			velocity=0.
		else: actor.rotation.y=old+velocity*dt
		angular_speed[actor]=velocity

func receive_stance(yaw_angle: float) -> Vector3:
	var local_head := setter.to_local(Contact.joint(setter,"Head"))
	var offset := (local_head.slide(Vector3.UP)+Vector3.BACK*FOREHEAD_REACH).rotated(Vector3.UP,yaw_angle)
	return camp_receive_spot-offset

func catch_pocket() -> Vector3:
	return Contact.joint(setter,"Head")+Vector3.UP*.235+setter.global_basis.z*FOREHEAD_REACH

func extended_receive_point() -> Vector3:
	return catch_pocket()+Vector3.UP*CATCH_GIVE+setter.global_basis.z*.085

func receive_hand_lift(arrival: float) -> float:
	if solo_setting and elapsed<arrival:
		var distance_to_head := ball.position.distance_to(catch_pocket())
		if elapsed<arrival*.5: return 0.
		return maxf(1.-smoothstep(.85,2.25,distance_to_head),1.-smoothstep(.12,.46,arrival-elapsed))*smoothstep(0.,.14,maxf(0.,clock-pressed_at))
	var remaining := arrival-elapsed
	var held_time := maxf(0.,clock-pressed_at)
	var lift := .48*smoothstep(0.,.50,held_time)+.52*(1.-smoothstep(.035,.34,remaining))
	return lift*smoothstep(0.,.12,held_time)

func shape_catch_hands(lift := 1., arch := 0.) -> void:
	lift*=grip_open
	if lift<=0.: return
	var receive := extended_receive_point()
	var contact_weight := 1. if phase!="pass" else 1.-smoothstep(.035,.18,ball.position.distance_to(receive))
	var hand_target := receive.lerp(ball.position,contact_weight)
	Hands.apply(setter,hand_target,lift,Vector3.ZERO,0.,0.,false,Vector3.ZERO,0.,PINS[target]-setter.position if arch>0. else Vector3.INF,arch,true,-1.,null,Vector3.ZERO,true)
	if contact_weight>0. and lift>=.99: Hands.cradle(setter,Hands.high_guard(setter).lerp(hand_target,.45*contact_weight),1.,false,Hands.approach(setter,ball.position))

func reach_for_toss(lift: float) -> void:
	var pocket := extended_receive_point()
	var lateral := (ball.position-pocket).slide(Vector3.UP)
	var distance := lateral.length()
	var vertical := ball.position.y-pocket.y
	var head_gap := (ball.position-Contact.joint(setter,"Head")).slide(Vector3.UP).length()
	var weight := lift*(1.-smoothstep(.76,1.02,head_gap))*(1.-smoothstep(.48,1.45,absf(vertical)))
	if weight<=0. or distance<.045: return
	var rig: Skeleton3D=setter.skeleton
	var author: RefCounted=setter.get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.ARMS)
	var axis := (rig.global_basis.inverse()*Vector3.UP.cross(lateral.normalized())).normalized()
	var bend := deg_to_rad(36.)*smoothstep(.08,.70,distance)*weight
	for spine in ["spine_01","spine_02"]:
		author.rotate_world(pose,spine,axis,bend*.5)
		var id := rig.find_bone(spine)
		rig.set_bone_pose_rotation(id,pose[id].basis.orthonormalized().get_rotation_quaternion())
	var target_point := extended_receive_point()
	target_point+=(ball.position-target_point).slide(Vector3.UP).limit_length(.66)
	target_point.y=clampf(ball.position.y,pocket.y-.36,pocket.y+.15)
	Contact.track_hands(setter,target_point,true,weight,159.,.68)

func jump_modifier() -> bool:
	var id := pad()
	return (id>=0 and Input.is_joy_button_pressed(id,Xbox.physical(JOY_BUTTON_LEFT_SHOULDER))) or Input.is_key_pressed(KEY_SPACE)

func player_jump_carry() -> Vector3:
	if phase!="pass" or camp_velocity.length()<.25: return camp_velocity
	# Intersect the descending toss with the forehead along this charged jump.
	var last_gap := ball.position.y-catch_pocket().y
	for frame in range(1,ceili(jump.air_time*120.)):
		var t := frame/120.
		var flight := t/jump.air_time
		var toss_t := elapsed+t
		var toss := source.lerp(forehead_target,toss_t/forehead_arrival)+Vector3.UP*(4.905*toss_t*(forehead_arrival-toss_t))
		var head := forehead_target.y+.055+4.*jump.height*flight*(1.-flight)
		var gap := toss.y-head
		if last_gap>=0. and gap<=0. and t>.05:
			var offset := (toss-catch_pocket()).slide(Vector3.UP)
			var needed := offset/t
			if needed.dot(camp_velocity)>0.:
				return camp_velocity.move_toward(needed,minf(.85,camp_velocity.length()*.25))
			break
		last_gap=gap
	return camp_velocity

func move_to_camp_toss(delta: float) -> void:
	var footwork = setter.skeleton.get_node("GroundTurnSteps")
	var target_yaw := set_heading(setter,called())
	var stance := receive_stance(target_yaw)
	if cpu_bump and cpu_setting:
		stance=toss_at(bump_arrival)-Vector3.BACK.rotated(Vector3.UP,target_yaw)*.62
	var offset := (stance-setter.position).slide(Vector3.UP)
	var moving_jump := jump_rep() and rep%4==3 and not cpu_jump_started
	if moving_jump:
		var remaining := maxf(.08,contact_time+cpu_release_delay-RELEASE_ADVANCE-elapsed-.07)
		var pace := minf(6.2*camp_speed_scale(),offset.length()/remaining)
		camp_velocity=camp_velocity.move_toward(offset.normalized()*pace,14.*delta)
		setter.position=rotation_drill.move_actor(setter,(camp_velocity*delta).limit_length(offset.length()))
		setter.play_ground_gait(camp_velocity.length())
		if camp_velocity.length()>4.75: setter.stamina.spend(delta*setter.stamina.SPRINT_DRAIN,"Sprint")
		focus_headings[setter]=target_yaw
		return
	if plant_time<0. and offset.length()>.16:
		var available := maxf(.15,contact_time-elapsed-PLANT_DURATION-(cpu_jump_lead if jump_rep() else .08))
		var max_pace := 6.2 if offset.length()/available>3.8 else 4.0
		var pace := minf(max_pace*camp_speed_scale(),sqrt(2.*14.*offset.length()))
		camp_velocity=camp_velocity.move_toward(offset.normalized()*pace,14.*delta)
		setter.position=rotation_drill.move_actor(setter,(camp_velocity*delta).limit_length(offset.length()))
		setter.play_ground_gait(camp_velocity.length())
		if camp_velocity.length()>4.75: setter.stamina.spend(delta*setter.stamina.SPRINT_DRAIN,"Sprint")
		focus_headings[setter]=target_yaw
		return
	if plant_time<0.:
		plant_time=0.
		plant_start_yaw=setter.rotation.y
		setter.play_action("idle",.18)
	plant_time=minf(PLANT_DURATION,plant_time+delta)
	var fraction := plant_time/PLANT_DURATION
	var turn := .22*smoothstep(0.,.38,fraction)+.78*smoothstep(.30,1.,fraction)
	setter.rotation.y=lerp_angle(plant_start_yaw,target_yaw,turn)
	footwork.set_sequence(fraction,true,target_yaw)

func standing_set_load(depth: float) -> void:
	if depth<=0.: return
	var rig: Skeleton3D=setter.skeleton
	var author: RefCounted=setter.get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.LEGS)
	var ankles := [author.point(pose,"foot_l"),author.point(pose,"foot_r")]
	var hips := rig.find_bone("pelvis")
	var parent: Transform3D=author.world_pose(pose,rig.get_bone_parent(hips))
	var pin: Vector3=PINS[target if phase=="set_contact" else (held if held>=0 else called())]
	var distance := (pin-setter.position).slide(Vector3.UP).length()
	var drive := smoothstep(.18,.90,distance/maxf(1.,camp_range(0)))
	pose[hips].origin+=parent.basis.inverse()*(rig.global_basis.inverse()*Vector3.DOWN*lerpf(.035,.155,drive)*depth)
	rig.set_bone_pose_position(hips,pose[hips].origin)
	for i in 2:
		var side := "l" if i==0 else "r"
		var thigh := "thigh_"+side
		var calf := "calf_"+side
		author.limb(pose,thigh,calf,"foot_"+side,ankles[i],Vector3.BACK,1.,180.,true)
		for joint in [thigh,calf]:
			var id := rig.find_bone(joint)
			rig.set_bone_pose_rotation(id,pose[id].basis.get_rotation_quaternion())

func bump_destination() -> Vector3:
	var lateral := bump_aim.x
	return Vector3(PINS[1]).lerp(PINS[0] if lateral<0. else PINS[2],absf(lateral))

func start_bump_meter() -> void:
	if not reception_pose:
		var sampler=preload("res://scripts/bump_setting.gd").new()
		setter.PassRecipes.refresh()
		sampler.configure(setter,setter.PassRecipes.clip(setter,setter.FOREARM_PLATFORM))
		add_child(sampler)
		sampler.hide()
		reception_pose=sampler
	var vy := (forehead_target.y-source.y)/forehead_arrival+4.905*forehead_arrival
	var contact_height: float=setter.position.y+setter.height_cm*.0055
	bump_arrival=(vy+sqrt(maxf(0.,vy*vy-19.62*(contact_height-source.y))))/9.81
	start_set_meter()

func aim_bump(stick: Vector2) -> void:
	if stick.length()<.25:
		if not bump_armed and not bump_aim.is_zero_approx() and not bump_released:
			if phase=="pass":
				bump_offset=release_offset()
				if not automatic_setter(): ContactTiming.window("Bump set",bump_offset,-timing_window()-.065,late_contact_limit(),-BUMP_ON_TIME,BUMP_ON_TIME)
				show_timing(signf(bump_offset)*maxf(0.,absf(bump_offset)-BUMP_ON_TIME))
				trace("bump_release",{"offset_ms":roundi(bump_offset*1000.),"early_limit_ms":roundi(-(timing_window()+.065)*1000.),"setter":str(setter.position),"ball":str(ball.position)})
				graded_fill=set_fill()
				grade_band=timing_band()
				grade_contact=contact_band()
				bump_released=true
				set_grade_until=clock+.65
				if bump_offset< -(timing_window()+.065) or bump_offset>late_contact_limit():
					miss("Bump released too early." if bump_offset<0. else "Bump released too late.")
			elif phase in ["cart","feed"]: bump_aim=Vector3.ZERO
		bump_armed=true
		return
	if stick.length()<.55 or not solo_setting or automatic_setter() or held>=0 or pending_release or bump_released: return
	if phase not in ["cart","feed","pass"] or (not bump_armed and bump_aim.is_zero_approx()): return
	var starting := bump_aim.is_zero_approx()
	bump_aim=Vector3(stick.normalized().x,0.,-stick.normalized().y)
	if starting and phase=="pass": start_bump_meter()
	bump_armed=false
	message.text="Bump set"

static func bump_overlap(actor:Node3D,previous:Vector3,point:Vector3) -> Dictionary:
	var elbows := [Contact.joint(actor,"lowerarm_l"),Contact.joint(actor,"lowerarm_r")]
	var wrists := [Contact.joint(actor,"hand_l"),Contact.joint(actor,"hand_r")]
	var platform: Vector3=preload("res://scripts/forearm_contact.gd").surface(elbows,wrists,.055).ball
	var near := Geometry3D.get_closest_point_to_segment(platform,previous,point)
	var gap := platform.distance_to(near)
	for side in 2:
		var pair := Geometry3D.get_closest_points_between_segments(previous,point,elbows[side],wrists[side])
		gap=minf(gap,pair[0].distance_to(pair[1]))
	return {"gap":gap,"point":platform}

func play_bump(previous: Vector3, incoming: Vector3, dt: float) -> void:
	var intercept_time := bump_arrival
	if bump_released and bump_offset<0. and not reception_pose.low_save.active:
		# Buffer the early command to the first descending, shoulder-high intercept.
		var shoulder_height: float=setter.position.y+setter.height_cm*.0081
		var vy := (forehead_target.y-source.y)/forehead_arrival+4.905*forehead_arrival
		var upper_time := (vy+sqrt(maxf(0.,vy*vy-19.62*(shoulder_height-source.y))))/9.81
		intercept_time=clampf(bump_arrival+bump_offset,upper_time,bump_arrival)
	var predicted := toss_at(intercept_time)
	var offset: Vector3=predicted-reception_pose.ready_contact()
	var remaining := intercept_time-elapsed
	var sampler=reception_pose
	var distance := offset.slide(Vector3.UP).length()
	if not bump_touched and remaining<.5 and sampler.reach.is_empty() and not sampler.low_save.active:
		var lateral := absf((setter.basis.inverse()*offset).x)
		if distance<=.31:
			# A toss already inside the platform still gets a small weight-transfer step.
			if remaining<=.36:
				var toward := (predicted-setter.position).slide(Vector3.UP)
				var step := toward.limit_length(.14)
				var left := Contact.joint(setter,"foot_l").distance_squared_to(predicted)
				var right := Contact.joint(setter,"foot_r").distance_squared_to(predicted)
				sampler.reach={"tier":1,"lead":"l" if left<right else "r","side_lunge":false}
				sampler.reach_step=step
		elif distance<=1.32:
			sampler.plan_reach(offset,lateral>.8 and lateral>distance*.76)
		if sampler.reach.is_empty() and distance>.65:
			if sampler.low_save.plan(setter,toss_at,elapsed,forehead_arrival+.65,sampler.clip,true,false,false,camp_velocity,true):
				bump_arrival=sampler.low_save.contact_time
				remaining=bump_arrival-elapsed
				predicted=toss_at(bump_arrival)
				energy[setter].spend(energy[setter].DIVE_COST,"Dive")
	sampler.apply_pose(sampler.contact_frame,1.-smoothstep(.14,.48,remaining))
	if sampler.low_save.active:
		var before := setter.position
		sampler.low_save.sample(setter,elapsed,bump_arrival+.07,predicted)
		var move := setter.position-before
		setter.position=before
		setter.position=rotation_drill.move_actor(setter,move)
	elif not sampler.reach.is_empty():
		var prev: float=sampler.reach_progress
		sampler.reach_progress=minf(1.,prev+dt/maxf(dt,remaining-.08)*(1.-prev))
		var travel: Vector3=(sampler.reach_step+sampler.rear_setup)*(smoothstep(0.,1.,sampler.reach_progress)-smoothstep(0.,1.,prev))
		var before := setter.position
		setter.position=rotation_drill.move_actor(setter,travel)
		sampler.reach_travel+=setter.position-before
		sampler.pose_reach(smoothstep(0.,1.,sampler.reach_progress),predicted)
	if not sampler.low_save.active:
		var distance_to_target := predicted.slide(Vector3.UP).distance_to(bump_destination().slide(Vector3.UP))
		if not bump_touched:
			var height: float=APEX[chosen_tempo()]
			# Peak rise of arc(source, target, t, height), relative to contact.
			var rise := pow(clampf(bump_destination().y-predicted.y+4.*height,0.,8.*height),2)/(16.*height)
			var demand := .60*smoothstep(.7,9.,distance_to_target)+.40*smoothstep(2.,4.6,rise)
			sampler.planned_bump_effort=lerpf(.26,1.,demand)
			sampler.bump_load_depth=lerpf(.12,.26,demand)
			sampler.bump_receive_phase=-remaining
		sampler.pose_bump_receive(sampler.bump_receive_phase)
	if remaining<.38 and not sampler.low_save.active:
		var platform_height: float= setter.position.y+setter.height_cm*.0055
		# Prepare at intercept height while the toss is overhead. Follow it lower only
		# after the intended contact time, when the player is still holding for a late set.
		var tracking := predicted
		if cpu_setting:
			tracking=toss_at(bump_arrival+cpu_release_delay)
		elif remaining<0. and not bump_released:
			tracking=toss_at(elapsed)
		elif bump_released and bump_offset>0.:
			tracking=toss_at(bump_arrival+bump_offset)
		tracking.y=clampf(tracking.y,setter.position.y+.27,setter.position.y+setter.height_cm*.0081)
		if not automatic_setter() and remaining<.26:
			var correction: Vector3=(tracking-sampler.platform_center()).slide(Vector3.UP)
			if correction.length()>.12 and correction.length()<.80:
				var travel := correction.limit_length(minf(maxf(0.,.23-bump_assist_travel),dt*1.5))
				var before := setter.position
				setter.position=rotation_drill.move_actor(setter,travel)
				bump_assist_travel+=before.distance_to(setter.position)
		var low := smoothstep(.05,.52,platform_height-tracking.y)
		sampler.reach_platform(tracking-sampler.platform_center(),1.-smoothstep(.055,.38,remaining),.77,true,false,low)
	var hit:=bump_overlap(setter,previous,ball.position)
	var gap:float=hit.gap
	var platform:Vector3=hit.point
	if incoming.y<0. and gap<=.27:
		bump_overlap_time=elapsed
		bump_overlap_point=platform
	if not bump_released:
		if elapsed>bump_arrival+late_contact_limit(): miss("Bump release too late.")
		return
	# A fast descending ball can travel nearly a metre during a green release.
	# Resolve from the last real forearm overlap inside the input grace period.
	var contact_grace := BUMP_ON_TIME+.035 if not automatic_setter() else .065
	if incoming.y>=0. or elapsed-bump_overlap_time>contact_grace:
		if elapsed>forehead_arrival+.35: miss("Outside platform reach.")
		return
	bump_touched=true
	bump_incoming=incoming/maxf(dt,.001)
	bump_follow_start=elapsed
	source=bump_overlap_point
	ball.position=source
	target=0
	var desired := bump_destination()
	for i in PINS.size():
		if desired.distance_squared_to(PINS[i])<desired.distance_squared_to(PINS[target]): target=i
	tempo=chosen_tempo()
	start_set_flight()
	var intended := desired
	var error := signf(bump_offset)*maxf(0.,absf(bump_offset)-BUMP_ON_TIME)
	desired+=(desired-source).slide(Vector3.UP).normalized()*error*lerpf(5.,2.,setter.effective_rating("Forearm setting")/100.)
	var accuracy=preload("res://scripts/reception_accuracy.gd")
	var spread: Vector2=accuracy.spread(clampf(absf(error)/timing_window(),0.,1.),bump_incoming.length(),0.,setter.effective_rating("Forearm setting"),true)
	desired+=accuracy.sample_set_offset(spread)
	endpoint=setter.reachable_set(source,desired,false,Vector3.ZERO,flight_time,1.20*(.78 if tempo==1 else 1.))
	camp_call=target
	placement_error=endpoint.distance_to(intended)
	success=placement_error<targets[target].mouth_radius-.10
	feedback="Bump set   /   Target made" if success else "Bump set   /   Off target"
	energy[setter].spend(2)
	rings.pulse_stamina(setter)
	sampler.bump_back_set=target==2
	contact_glow.touch(setter,"forearm")
	sampler.capture_bump_contact()
	sampler.touch=source
	sampler.touch_time=elapsed
	sampler.outgoing=(endpoint-source+Vector3.UP*4.*set_arc_height)/flight_time
	trace("bump_set",{"release_ms":roundi(bump_offset*1000.),"placement_m":placement_error,"reach":sampler.reach.get("tier",0),"dive":sampler.low_save.active,"aim":str(bump_aim),"from":str(source),"to":str(endpoint)})
	begin("set")
	message.text=feedback

func step_practice(delta: float) -> void:
	if phase=="pass" and early_switch_until>=0. and clock>=early_switch_until:
		measured_release=true
		set_grade_until=clock+.65
		miss("Too early for contact.")
	if solo_setting and not cpu_setting: aim_bump(Vector2(axis(JOY_AXIS_RIGHT_X),axis(JOY_AXIS_RIGHT_Y)))
	setter.skeleton.set_meta("fast_set_push",phase=="set_contact" and elapsed+delta>SET_RECEIVE_TIME or phase=="set" and elapsed<.04)
	setter.animator.advance(delta)
	var gathering := phase=="pass" and (plant_time>=0. or jump.active or squat.charging or (held>=0 and (not cpu_setting or jump_rep() and contact_time-elapsed<.46)))
	var overhead := bump_aim.is_zero_approx()
	var back:bool=phase=="set" and setter.basis.z.slide(Vector3.UP).dot(endpoint-source)<0.
	var open := overhead and (gathering or phase=="set_contact" or (phase=="set" and elapsed<(.34 if back else .28)))
	grip_open=move_toward(grip_open,1. if open else 0.,delta*6.)
	setter.skeleton.set_meta("grip_open",grip_open)
	setter.skeleton.set_meta("fixed_setting_hands",overhead and grip_open>0.)
	var follow := smoothstep(0.,.060,elapsed)*(1.-smoothstep(.14,.32,elapsed)) if phase=="set" else 0.
	if phase=="set" and not back:
		# The grip interpolates from 26 degrees back to 23 forward.
		var flat := 26./49.
		follow=flat*smoothstep(0.,.045,elapsed)+(1.-flat)*smoothstep(.165,.235,elapsed)
		follow*=1.-smoothstep(.26,.42,elapsed)
	setter.skeleton.set_meta("wrist_follow",follow if overhead else 0.)
	var back_finish := 0.
	if overhead and back:
		back_finish=smoothstep(0.,.095,elapsed)*(1.-smoothstep(.16,.32,elapsed))
		setter.skeleton.set_meta("wrist_follow",0.)
	setter.skeleton.set_meta("back_grip",back_finish)
	setter.skeleton.set_meta("back_extension",back_finish)
	if bump_aim.is_zero_approx() and not jump.active and (not automatic_setter() or not jump_rep()):
		if phase=="pass":
			standing_set_load(smoothstep(contact_time-.24,contact_time,elapsed))
		elif phase=="set_contact":
			standing_set_load(1.-smoothstep(SET_RECEIVE_TIME,SET_RECEIVE_TIME+push_time,elapsed))
	coach.animator.advance(delta)
	InteractionTrace.begin_work()
	for seat in seats_in_use:
		seat.advance_spectator(ball.position if ball.visible else coach.position+Vector3.UP*1.5,delta)
	InteractionTrace.end_work("practice_seated_players")
	for a in energy:
		energy[a].recover(delta)
		a.exertion_total=energy[a].spent_total
	clock += delta
	elapsed += delta
	if phase == "intro":
		play_intro(delta)
		return
	if not solo_setting: rotation_drill.tick(delta)
	# Leave the three targets in frame while easing toward the live ball.
	var lead := (ball.position-Vector3(0,1.6,1.0))*Vector3(0.10,0.08,0.055)
	camera_lead = camera_lead.lerp(lead.limit_length(0.5),1.0-exp(-3.2*delta))
	apply_camera()
	if solo_setting and squat.charging:
		camp_velocity=camp_velocity.move_toward(Vector3.ZERO,3.5*delta)
		setter.position=rotation_drill.move_actor(setter,camp_velocity*delta)
	squat.update(setter,delta)
	squat.ring.hide()
	if jump.active: jump.step(setter,delta,Vector2.ZERO)
	elif not automatic_setter() and not squat.charging and (solo_setting or phase!="cart"): move_setter(delta)
	if (jump.active or squat.charging or phase=="cart") and held>=0 and not automatic_setter() and axis(Xbox.trigger(true))>.25: face_set(setter,held,delta)
	match phase:
		"waiting_for_space":
			if elapsed>=.25: reset_feed()
		"cart":
			var incoming_ready := not jump.active and not squat.charging and (solo_setting or rotation_drill.walk(setter,BASE,delta,5.2))
			if held>=0 and not solo_setting: Hands.apply(setter,catch_point,.18*smoothstep(0.,.5,clock-pressed_at))
			var coach_ready := rotation_drill.station_ready(delta)
			coach_goal = rotation_drill.basket.position+rotation_drill.FEED_SPOT
			if coach_ready and incoming_ready and rotation_drill.floor_clear() and rotation_drill.take_ball():
				setter.rotation.y = atan2(coach.position.x-setter.position.x,coach.position.z-setter.position.z)
				change_feed_phase("feed")
				if not coach_only_feeds: coach.rotation.y = atan2(catch_point.x-coach.position.x,catch_point.z-coach.position.z)
		"walk":
			var step := coach_goal-coach.position
			if step.length()>0.05:
				coach.rotation.y = atan2(step.x,step.z)
				coach.play_action("base/Walk")
				coach.position = coach.position.move_toward(coach_goal,delta*1.9)
				ball.position = coach.position+Vector3.UP*1.12+coach.basis.z*0.28
			else:
				if not coach_only_feeds: coach.rotation.y = atan2(catch_point.x-coach.position.x,catch_point.z-coach.position.z)
				coach.play_action("idle")
				change_feed_phase("feed")
		"feed":
			setter.animator.advance(0.0)
			if cpu_setting: setter.play_action("idle")
			if held>=0 and not solo_setting: Hands.apply(setter,catch_point,.18*smoothstep(0.,.5,clock-pressed_at))
			ball.position = coach_motion.toss(coach,clampf((clock-maxf(clock-elapsed,next_release-.30))/.30,0,1))
			track_feed_or_target(delta)
			# Measure the athlete who actually arrived, including their rig scale.
			var head := Contact.joint(setter,"Head")
			forehead_target=head+Vector3.UP*.17+setter.global_basis.z*.048
			forehead_target.y-=maxf(0,setter.position.y-BASE.y)
			if solo_setting:
				forehead_target.x=camp_receive_spot.x
				forehead_target.z=camp_receive_spot.z
			catch_point=forehead_target+Vector3.UP*(.09+(preload("res://scripts/setter_jump.gd").COURT_VERTICAL_SCALE*setter.stamina.jump_height(camp_jump_height if solo_setting else .52) if jump_rep() else 0.))
			if elapsed>=.30 and clock>=next_release and rotation_drill.floor_clear():
				if solo_setting: last_camp_toss=camp_receive_spot
				last_toss = clock
				next_release = clock+2.0
				if not demonstration: rotation_drill.tosses+=1
				source = ball.position
				toss_curve=[1.35,2.65,3.95][rotation_drill.tosses%3]*rotation_drill.random.randf_range(.91,1.09)
				if solo_setting:
					var run_distance := (camp_receive_spot-setter.position).slide(Vector3.UP).length()
					var air_time := run_distance/4.8+.45+PLANT_DURATION+(.48 if jump_rep() else .30)
					toss_curve=camp_toss_rise(air_time)
				var apex := maxf(source.y,catch_point.y)+toss_curve
				if solo_setting: apex=minf(apex,gym.CEILING_HEIGHT-.85) # Leave clearance under the gym roof steel.
				forehead_arrival=sqrt(2.*(apex-source.y)/9.81)+sqrt(2.*(apex-forehead_target.y)/9.81)
				contact_time=sqrt(2.*(apex-source.y)/9.81)+sqrt(2.*(apex-catch_point.y)/9.81)
				toss_spin=Vector3([-8.0,1.4,7.5][rotation_drill.tosses%3],rotation_drill.random.randf_range(-3,3),rotation_drill.random.randf_range(-2,2))
				trace("coach_release",{"from":str(source),"to":str(catch_point),"arc":toss_curve,"spin":str(toss_spin)})
				cue_until=clock+1.05
				plan_cpu_timing()
				change_feed_phase("pass")
				if cpu_setting and cpu_bump: bump_aim=[Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT][called()]
				if held>=0: start_set_meter()
				elif not bump_aim.is_zero_approx(): start_bump_meter()
		"pass":
			var cpu_forearm := cpu_setting and cpu_bump
			if cpu_forearm and not bump_released and elapsed>=bump_arrival+cpu_release_delay:
				bump_armed=false
				aim_bump(Vector2.ZERO)
				if phase!="pass": return
			if not (held>=0 and first_contact>=0 and clock-first_contact<=HAND_CUSHION): ball.rotation+=toss_spin*delta
			if cpu_setting and not jump.active and (not cpu_forearm or (reception_pose.reach.is_empty() and not reception_pose.low_save.active)): move_to_camp_toss(delta)
			var height := camp_jump_height if solo_setting else .52
			var takeoff_lead := cpu_jump_lead
			if not automatic_setter():
				var rise: float=setter.stamina.jump_height(height) if jump_rep() else 0.
				catch_point.y=forehead_target.y+.09+rise*preload("res://scripts/setter_jump.gd").COURT_VERTICAL_SCALE
				var velocity := (forehead_target.y-source.y)/forehead_arrival+4.905*forehead_arrival
				contact_time=(velocity+sqrt(maxf(0.,velocity*velocity-19.62*(catch_point.y-source.y))))/9.81
				takeoff_lead=.07+jump.flight_duration(rise,true)*.5
			if jump_rep() and not cpu_jump_started and not jump.active and elapsed>=contact_time-takeoff_lead and elapsed<contact_time:
				cpu_jump_started=true
				energy[setter].spend(5,"Jump")
				jump.begin_set_jump(setter,.07,height)
				jump.height=height*jump.takeoff_effectiveness
				jump.air_time=maxf(.001,jump.flight_duration(jump.height,true))
				if not automatic_setter(): jump.carry_velocity=player_jump_carry()
				elif cpu_setting and rep%4==3:
					var air_remaining := maxf(.08,contact_time+cpu_release_delay-RELEASE_ADVANCE-elapsed-jump.load_duration())
					var aim := set_heading(setter,called())
					var stance := receive_stance(aim)
					jump.carry_velocity=((stance-setter.position).slide(Vector3.UP)/air_remaining).limit_length(camp_velocity.length()+.4)
				jump.release()
			if held>=0 and first_contact>=0 and not automatic_setter():
				if clock-first_contact <= HAND_CUSHION:
					ball.position=setter.to_global(contact_local)-Vector3.UP*cushion*smoothstep(0,HAND_CUSHION,clock-first_contact)
					Hands.apply(setter,ball.position,1.0)
					Contact.track_hands(setter,ball.position)
					return
				miss("Held through contact. Release as the ball reaches your hands.")
				return
			var previous := ball.position
			var flight_t := minf(elapsed,forehead_arrival) if cpu_setting and not cpu_forearm else elapsed
			ball.position = toss_at(flight_t)
			if cpu_setting and not cpu_forearm:
				var release_time := contact_time+cpu_release_delay-RELEASE_ADVANCE
				var receive := extended_receive_point()
				var settle := smoothstep(release_time-.16,release_time,elapsed)
				var correction := receive-ball.position
				var lateral := correction.slide(Vector3.UP).limit_length(.22)
				ball.position+=(lateral+Vector3.UP*correction.y)*settle
			# Once the meter accepts a release, guide the last part of the toss
			# into the moving hand pocket. Sweep that path before awarding contact.
			var buffered_touch := false
			if pending_release and not automatic_setter():
				var receive_point := toss_at(buffered_contact_time)
				shape_catch_hands()
				reach_for_toss(1.)
				Contact.track_hands(setter,receive_point,true,1.,159.,.68)
				var pads := (Contact.palm(setter,"l")+Contact.palm(setter,"r"))*.5+Vector3.UP*.06
				var settle := smoothstep(buffered_at,buffered_contact_time,elapsed)
				ball.position=ball.position.lerp(pads,settle)
				buffered_touch=elapsed>=buffered_contact_time
			var incoming := ball.position-previous
			var obstacle := contacts.sweep(world,contacts.ball_shape,previous,incoming,Contact.GYM|Contact.EQUIPMENT|64|rotation_drill.CART_WALL)
			if not obstacle.is_empty():
				ball.position = previous+incoming*float(obstacle.fraction)
				var floor_hit: bool=obstacle.normal.y>.85 and ball.position.y<.25
				if floor_hit and not bump_aim.is_zero_approx() and reception_pose:
					play_bump(previous,incoming,delta)
					if bump_touched or phase!="pass": return
				miss("Ball reached the floor outside platform reach." if floor_hit else "Toss deflected off the gym equipment.")
				drop_velocity = (incoming/maxf(.001,delta)).bounce(obstacle.normal)*.45
				if floor_hit:
					roll_time=0.
					drop_velocity.y=0.
					ball.position.y+=.004
				return
			if not coach_only_feeds and elapsed<0.16: coach_motion.toss(coach,1.0)
			ball.position.y = maxf(0.15,ball.position.y)
			if cpu_forearm:
				play_bump(previous,incoming,delta)
				return
			var turn_gap := angle_difference(setter.rotation.y,set_heading(setter,called()))
			var turn_lead := Hands.preparation_lead(turn_gap,called()==2 and not cpu_setting)
			if cpu_setting: turn_lead=maxf(turn_lead,.48)
			if automatic_setter() and held<0 and elapsed>=.07 and (contact_time+cpu_release_delay-RELEASE_ADVANCE-elapsed<=turn_lead or (incoming.y<0 and ball.position.distance_to(catch_point)<=2.10)):
				held = called()
				pressed_at = clock
				start_set_meter()
			if not cpu_setting: track_feed_or_target(delta)
			elif jump.active: focus_headings[setter]=set_heading(setter,called())
			if cpu_setting:
				if held>=0: shape_catch_hands(receive_hand_lift(contact_time+cpu_release_delay-RELEASE_ADVANCE))
				if elapsed>=contact_time+cpu_release_delay-RELEASE_ADVANCE: release(called())
				return
			if not bump_aim.is_zero_approx():
				play_bump(previous,incoming,delta)
				return
			if held>=0 and not pending_release:
				meter.value = set_fill()*100
				var lift := receive_hand_lift(contact_time)
				shape_catch_hands(lift)
				if not automatic_setter() and incoming.y<0.: reach_for_toss(lift)
			if held<0 and not automatic_setter():
				var head := Contact.joint(setter,"Head")+Vector3.UP*.10+setter.global_basis.z*.048
				var closest := Geometry3D.get_closest_point_to_segment(head,previous,ball.position)
				if head.distance_to(closest)<.205 and incoming.y<0:
					var normal := (closest-head).normalized()
					miss("Loose ball off the head.")
					drop_velocity=(incoming/maxf(delta,.001)).bounce(normal)*.33
					trace("head_contact",{})
					return
			var collided := buffered_touch
			for side in ["l","r"]:
				for landmark in ["hand_","index_03_","thumb_03_","middle_02_"]:
					var bone: String = landmark+side
					var hand := Contact.joint(setter,bone)
					if Contact.touched(previous,ball.position,old_palms.get(bone,hand),hand): collided = true
					old_palms[bone] = hand
			if held>=0 and not automatic_setter() and incoming.y<0:
				# Cover the space between the palms as well as individual fingers.
				var pocket := (Contact.palm(setter,"l")+Contact.palm(setter,"r"))*.5+Vector3.UP*.06
				var closest := Geometry3D.get_closest_point_to_segment(pocket,previous,ball.position)
				if closest.distance_to(pocket)<.22:
					collided=true
					ball.position=closest
			if collided and last_contact<0:
				contact_local=setter.to_local(ball.position)
				first_contact = clock
				last_contact = clock
				cushion = clampf(previous.distance_to(ball.position)/maxf(delta,.001)*.012,.02,.10)
				trace("palm_contact",{"held":held,"give_m":cushion,"ball":str(ball.position),"head":str(Contact.joint(setter,"Head"))})
				if held<0:
					miss("Loose ball off the hands.")
					drop_velocity += setter.basis.z*.85
					return
			if collided: last_contact = clock
			if pending_release and collided:
				release(held)
				return
			if held>=0 and clock-last_contact<.11:
				Hands.apply(setter,ball.position-Vector3.UP*cushion,1.0,Vector3.ZERO,cushion)
			if automatic_setter() and elapsed>=contact_time+cpu_release_delay-RELEASE_ADVANCE: release(called())
			elif elapsed>forehead_arrival+0.25: miss("The toss dropped. Hold the target, then release at contact.")
		"set_contact":
			var pocket := Hands.high_guard(setter)
			if elapsed<=SET_RECEIVE_TIME:
				var t := clampf(elapsed/SET_RECEIVE_TIME,0.,1.)
				ball.position=setter.to_global(receive_local).lerp(pocket,1.-pow(1.-t,2.))
				shape_catch_hands(1.,smoothstep(0.,.18,elapsed))
				ball.position=Hands.cradle(setter,ball.position,1.,false,lerpf(Hands.approach(setter,setter.to_global(receive_local)),1.,t))
			else:
				var extension := smoothstep(0.,push_time,elapsed-SET_RECEIVE_TIME)
				Hands.apply(setter,pocket,1.,push_axis*.23*extension,0.,0.,false,Vector3.ZERO,extension,endpoint-pocket,smoothstep(0.,.18,elapsed),true,-1.,null,Vector3.ZERO,true)
				# Carry the ball on the finger pads until elbow extension is complete.
				ball.position=Hands.cradle(setter,pocket+push_axis*.23*extension,1.,false,1.-extension)
				if elapsed>=SET_RECEIVE_TIME+push_time:
					source=ball.position
					push_axis=(endpoint-source+Vector3.UP*4.*set_arc_height).normalized()
					var flight_age := elapsed-SET_RECEIVE_TIME-push_time
					begin("set")
					elapsed=maxf(0.,flight_age)
		"forehead_catch":
			var give := 1.-pow(1.-clampf(elapsed/.19,0.,1.),3.)
			ball.position=setter.to_global(catch_start_local).lerp(catch_pocket(),give)
			shape_catch_hands()
			if elapsed>=1.5:
				rotation_drill.free_ball(Vector3.ZERO)
				begin("between")
		"set":
			if not bump_aim.is_zero_approx() and reception_pose:
				if reception_pose.low_save.active and not reception_pose.low_save.finished(bump_follow_start+elapsed):
					reception_pose.low_save.sample(setter,bump_follow_start+elapsed,bump_follow_start)
				else: reception_pose.follow_forearm(bump_follow_start+elapsed,bump_incoming)
			if bump_aim.is_zero_approx() and automatic_setter() and elapsed<=Hands.CPU_FOLLOW_TIME: face_set(setter,target,delta)
			if not bump_aim.is_zero_approx():
				preload("res://scripts/pass_flight.gd").rotate_reception_ball(ball,(endpoint-source)/flight_time,delta)
			else: ball.rotate_x(delta*4.0)
			var t := elapsed/flight_time
			var desired := set_flight_point(t)
			var motion := desired-ball.position
			var start_point := ball.position
			var cloth := BallNet.first_hit(func(u): return start_point+motion*u/delta,0.,delta) if delta>0. and absf(start_point.z-4.)<absf(motion.z)+.13 else {}
			if not cloth.is_empty() and cloth.kind!="under":
				miss("Set into the net.")
				drop_net_hit=cloth
				drop_net_time=delta
				ball.position=BallNet.after_hit(cloth,delta)
				drop_velocity=cloth.velocity
				return
			var hit := contacts.sweep(world,contacts.ball_shape,ball.position,motion,Contact.GYM|Contact.EQUIPMENT|64|rotation_drill.CART_WALL)
			ball.position += motion*float(hit.get("fraction",1.0))
			if not hit.is_empty():
				for net in targets:
					if ball.position.distance_to(net.position)<net.mouth_radius+.14: net.impact(ball.position,motion/maxf(delta,.001))
				if absf(ball.position.z-4)<.18: rotation_drill.net_reaction(ball.position,motion/maxf(delta,.001))
				var rebound := (motion/maxf(delta,.001)).bounce(hit.normal)*.45
				if targets[target].rim_bodies.has(hit.get("rid")):
					drop_velocity = rebound
					ball.position += Vector3(hit.normal)*0.004
					begin("rim")
					return
				miss("Ball deflected off the gym equipment.")
				drop_velocity = rebound
				return
			if handle_attack_contact(desired-motion,delta): return
			var follow_weight := 1.-smoothstep(.14,.34,elapsed) if back else 1.-elapsed/.22
			if follow_weight>0. and bump_aim.is_zero_approx():
				var arch := smoothstep(0.,.18,SET_RECEIVE_TIME+push_time+elapsed) if back else 1.
				Hands.apply(setter,source,follow_weight,push_axis*.22,0.,.3,false,Vector3.ZERO,1.,endpoint-source,arch,true)
			if elapsed>=set_completion_time():
				if endpoint.distance_to(PINS[target])<targets[target].mouth_radius-0.10: targets[target].impact(ball.position,motion/maxf(delta,.001))
				finish_set()
		"rim":
			var remaining := minf(delta,0.1)
			while remaining > 0.0001:
				var dt := minf(remaining,1.0/120)
				remaining -= dt
				var start := ball.position
				drop_velocity.y -= 9.81*dt
				var motion := drop_velocity*dt
				var hit := contacts.sweep(world,contacts.ball_shape,start,motion,Contact.GYM|Contact.EQUIPMENT|64|rotation_drill.CART_WALL)
				ball.position += motion*float(hit.get("fraction",1.0))
				var net: Node3D = targets[target]
				if net.crossed_mouth(start,ball.position):
					endpoint = ball.position
					placement_error = endpoint.distance_to(net.position)
					success = target == called()
					feedback = "Rim and in" if success else "Wrong target"
					net.impact(ball.position,drop_velocity)
					finish_set()
					return
				if not hit.is_empty():
					drop_velocity = drop_velocity.bounce(hit.normal)*0.45
					ball.position += Vector3(hit.normal)*0.004
				if ball.position.y < net.position.y-0.15 or elapsed > 1.6:
					if accepts_rim_touch() and target==called():
						rim_touch_credited=true
						success=true
						feedback="Hoop touched"
						finish_set()
						return
					var velocity := drop_velocity
					miss("Rim and out")
					drop_velocity = velocity
					return
		"drop":
			advance_missed_ball(delta)
			if roll_time>=.5:
				if demonstration: begin("result")
				else:
					rotation_drill.free_ball(drop_velocity)
					begin("between")
					message.text=feedback
		"result":
			if success and not rim_touch_credited: ball.position = endpoint-Vector3.UP*minf(targets[target].depth-.12,elapsed*3.1)
			if elapsed>(.045 if solo_setting else .08) and (not demonstration or not jump.active):
				if demonstration:
					demo_index+=1
					if demo_index>=ORDER.size(): demonstration=false
					reset_feed()
				else:
					var exit_velocity:=Vector3.DOWN*.4 if success else (endpoint-source).normalized()*2.9
					rotation_drill.free_ball(drop_velocity if rim_touch_credited else exit_velocity)
					begin("between")
		"between":
			if elapsed>.025 and not jump.active and not free_jump.active:
				if solo_setting:
					rep+=1
					rotation_drill.attempts=rep%3
					reset_feed()
					return
				if rotation_drill.attempts==2: next_release = maxf(next_release,last_toss+3.5)
				var entry := {"setter":rotation_drill.turn,"target":called(),"station":rotation_drill.station,"made":success,"error":placement_error}
				if rotation_drill.turn!=0: entry["cpu_goal"]=cpu_goal(rotation_drill.turn)
				scorecard.append(entry)
				if not save_scorecard():
					scorecard.pop_back()
					return
				show_attempt_feedback(rotation_drill.turn,success)
				if scorecard.size()>=27:
					complete()
					return
				var current_count := 0
				for attempt in scorecard:
					if attempt.setter == rotation_drill.turn: current_count += 1
				if current_count == 9:
					change_setter(false)
					return
				rotation_drill.advance_turn()
				reset_feed()

	if coach_only_feeds and phase!="cart": return
	rotation_drill.prepare_next_ball(delta)
	if solo_setting and rotation_drill.waiting_ball and rotation_drill.fetch_time>=.74:
		if (phase=="set" and elapsed>=flight_time-.30) or phase in ["rim","result","between","cart"] and coach_windup>0.:
			coach_windup=minf(.30,coach_windup+delta)
			rotation_drill.waiting_ball.position=coach_motion.toss(coach,coach_windup/.30)

func play_intro(delta: float) -> void:
	ball.hide()
	var line := mini(2,int(elapsed/4.2))
	camera.position = [Vector3(4.2,2.9,-3),Vector3(-0.3,1.85,3.8),Vector3(3.2,4.2,-4.5)][line]+Vector3.RIGHT*0.12*fmod(elapsed,4.2)
	camera.look_at(coach.position+Vector3.UP*1.5 if line==1 else setter.position+Vector3.UP*1.4)
	coach.rotation.y = atan2(setter.position.x-coach.position.x,setter.position.z-coach.position.z)
	title.text = "INDOOR  /  DAY ONE     â€¢     COACH ELLIS"
	message.text = ""
	if line != intro_line:
		intro_line = line
		say(coach, LINES[0] % CareerSession.profile().name if line==0 else LINES[line], 4.2)
	hint.hide()
	var holding := Input.is_key_pressed(KEY_SPACE) or (pad()>=0 and Input.is_joy_button_pressed(pad(),Xbox.physical(JOY_BUTTON_A)))
	skip_time = minf(1,skip_time+delta) if holding else 0.0
	skip.visible = true
	skip.value = skip_time*100
	if skip_time>=1 or elapsed>=12.6:
		if finish_intro():
			speech_left = 0
			skip.hide()
			start_practice()

func handle_attack_contact(_previous: Vector3,_delta: float) -> bool:
	return false

func attack_surface_contact(_point: Vector3, _floor_hit: bool) -> void:
	pass

func block_on_flight_segment(_previous: Vector3) -> bool:
	return false

func advance_missed_ball(delta: float, rebound_floor := false) -> void:
	var remaining := delta
	while remaining>.00001:
		var dt := minf(remaining,1./120.)
		remaining-=dt
		if roll_time<0.:
			drop_velocity.y-=9.81*dt
		else:
			roll_time+=dt
			drop_velocity=drop_velocity.move_toward(Vector3.ZERO,1.5*dt)
		var motion := drop_velocity*dt
		var start := ball.position
		var now := drop_net_time
		drop_net_time+=dt
		if (drop_net_hit.is_empty() or now>=float(drop_net_hit.release_time)) and absf(start.z-BallNet.NET_Z)<=absf(motion.z)+BallNet.RADIUS+.02 and (BallNet.NET_Z-start.z)*motion.z>0.:
			var impact := BallNet.first_hit(func(t): return start+motion*(t-now)/dt,now,drop_net_time)
			if not impact.is_empty() and impact.kind!="under": drop_net_hit=impact
		if not drop_net_hit.is_empty() and now<float(drop_net_hit.release_time):
			ball.position=BallNet.after_hit(drop_net_hit,drop_net_time)
			drop_velocity=drop_net_hit.velocity
			continue
		var hit := contacts.sweep(world,contacts.ball_shape,ball.position,motion,Contact.GYM|Contact.EQUIPMENT|rotation_drill.CART_WALL)
		ball.position+=motion*float(hit.get("fraction",1.))
		if block_on_flight_segment(start):
			var unused := dt*(1.-clampf(start.distance_to(ball.position)/maxf(.000001,motion.length()),0.,1.))
			remaining+=unused
			drop_net_time-=unused
			continue
		if roll_time<0. and ((not hit.is_empty() and hit.normal.y>.8 and ball.position.y<.25) or ball.position.y<=Contact.BALL_RADIUS+.004):
			if attack_floor_pending: court_boundary.flash(ball.position,CourtDimensions.contains(ball.position))
			attack_surface_contact(ball.position,true)
			var hard_landing: bool = hard_spike_floor_pending and (drop_velocity.length()>=Contact.HARD_SPIKE_SPEED or get_meta("blocked_attack",false))
			set_meta("blocked_attack",false)
			hard_spike_floor_pending=false
			if (hard_landing or attack_floor_pending) and not has_meta("live_sampler"):
				floor_impact.stream=preload("res://assets/audio/floor_impacts.tres") if hard_landing else preload("res://assets/audio/ball_floor.wav")
				floor_impact.volume_db=linear_to_db(clampf(-drop_velocity.y/12.,.06,.88))
				floor_impact.play()
				floor_sound_count+=1
			attack_floor_pending=false
			if rebound_floor and drop_velocity.y < -1.5:
				ball.position.y=maxf(ball.position.y,Contact.BALL_RADIUS+.006)
				drop_velocity=drop_velocity.bounce(Vector3.UP)*.70
				continue
			roll_time=0.
			ball.position.y=maxf(ball.position.y,Contact.BALL_RADIUS+.004)+.003
			drop_velocity=drop_velocity.slide(Vector3.UP)*.72
		elif not hit.is_empty():
			var body := instance_from_id(int(hit.get("collider_id",0))) as StaticBody3D
			var impact_speed := -drop_velocity.dot(hit.normal)
			if body and body.get_parent().is_in_group("gym_wall") and impact_speed>1. and not has_meta("live_sampler") and not has_meta("sampling_attack"):
				wall_impact.volume_db=linear_to_db(clampf(impact_speed/15.,.12,1.))
				wall_impact.play()
				trace("wall_impact",{"point":str(ball.position),"impact_mps":impact_speed,"surface":str(body.get_parent().name)})
			attack_surface_contact(ball.position,false)
			ball.position+=Vector3(hit.normal)*.004
			drop_velocity=drop_velocity.bounce(hit.normal)*.45
			if roll_time>=0.: drop_velocity.y=0.
		var flat := drop_velocity.slide(Vector3.UP)
		if flat.length_squared()>.0001:
			ball.rotate(Vector3.UP.cross(flat).normalized(),flat.length()*dt/Contact.BALL_RADIUS)

	if not drop_net_hit.is_empty() and not has_meta("live_sampler"): gym.get_node("DynamicNet").sample(drop_net_hit,drop_net_time)

func finish_set() -> void:
	play_drill_result(success)
	if not demonstration: coach_react("praise" if success else "miss")
	if success and not demonstration:
		if rotation_drill.turn==0:
			gym.update_board(rep+1)
		for i in seats_in_use.size():
			seats_in_use[i].celebrate(i,rep%8==0)
		trace("bleacher_applause",{"completed":rep})
	if success:
		begin("result")
	else:
		if phase=="set": drop_velocity=(endpoint-source-Vector3.UP*4.*set_arc_height)/flight_time
		begin("drop")
	message.text = feedback
	if not success and measured_release: show_timing(set_error)

func miss(reason: String) -> void:
	play_drill_result(false)
	if not demonstration: coach_react("miss")
	success = false
	if measured_release and not pending_release and not is_zero_approx(set_error): show_timing(set_error)
	trace("miss",{"reason":reason})
	drop_velocity = (forehead_target-source)/forehead_arrival+Vector3.UP*9.81*(forehead_arrival/2.0-elapsed)
	feedback = reason
	begin("drop")
	message.text = reason

func show_timing(offset: float) -> void:
	if automatic_setter(): return
	var percent := roundi(100.0 * absf(offset) / timing_window())
	show_player_timing(setter,"%d%% too %s" % [percent,"early" if offset < 0 else "late"] if percent > 0 else "On time")

func show_player_timing(actor: Node3D, caption: String, tint := Color.WHITE) -> void:
	timing_note.add_theme_color_override("font_color",tint)
	timing_actor=actor
	timing_note.text=caption
	timing_note.reset_size()
	timing_until=clock+TIMING_LABEL_SECONDS
	update_timing_note()

func update_timing_note() -> void:
	var remaining := timing_until-clock
	timing_note.visible=remaining>0. and is_instance_valid(timing_actor) and phase!="complete" and not settings.visible
	if not timing_note.visible: return
	var above_head := Contact.joint(timing_actor,"Head")+Vector3.UP*.32
	if camera.is_position_behind(above_head):
		timing_note.hide()
		return
	timing_note.position=camera.unproject_position(above_head)-Vector2(timing_note.size.x*.5,timing_note.size.y)
	timing_note.modulate.a=lerpf(.90,1.,smoothstep(0.,.045,TIMING_LABEL_SECONDS-remaining))*smoothstep(0.,.40,remaining)

func timing_window() -> float:
	return set_window(setter,not bump_aim.is_zero_approx())

static func set_window(actor:Node3D,forearms:bool) -> float:
	var skill:=clampf(actor.effective_rating("Forearm setting" if forearms else "Hand setting")/100.,0.,1.)
	return (.125 if forearms else .085)+.135*skill

# Predict arrival in flight, then anchor the cue to the hands cushioning the ball.
func release_offset() -> float:
	if not bump_aim.is_zero_approx(): return elapsed-bump_arrival
	if first_contact>=0: return clock-first_contact-.055+RELEASE_ADVANCE
	return elapsed-contact_time+RELEASE_ADVANCE

func start_set_meter() -> void:
	meter_start=clock
	# Reserve space after the ideal release, even for a very late press.
	meter_rate=minf(.70/maxf(.18,-release_offset()),.96/maxf(.18,-release_offset()+late_contact_limit()))

func set_fill() -> float:
	if phase!="pass": return 0.
	if not bump_aim.is_zero_approx(): return bump_meter_position(release_offset())
	return clampf((clock-meter_start)*meter_rate,0.,1.)

# Reserve the bulk of the arc for playable releases, independently of toss duration.
func bump_meter_position(offset: float) -> float:
	var early := -(timing_window()+.065)
	var late := late_contact_limit()
	return clampf(inverse_lerp(early-.055,late+.055,offset),0.,1.)

func timing_band() -> Vector2:
	if not bump_aim.is_zero_approx(): return Vector2(bump_meter_position(-BUMP_ON_TIME),bump_meter_position(BUMP_ON_TIME))
	if phase!="pass": return Vector2(.55,.85)
	var ideal := (clock-meter_start-release_offset())*meter_rate
	return Vector2(clampf(ideal-ON_TIME*meter_rate,0.,1.),clampf(ideal+ON_TIME*meter_rate,0.,1.))

func late_contact_limit() -> float:
	if not bump_aim.is_zero_approx(): return timing_window()+.055
	return minf(timing_window(),HAND_CUSHION-.055+RELEASE_ADVANCE)

func toss_in_reach() -> bool:
	if first_contact>=0 or automatic_setter(): return true
	# A descending ball can already be below the extended fingertips on the
	# frame of a green release. Test the swept path past the moving pocket.
	var pocket:=catch_pocket()
	var previous:=toss_at(maxf(0.,elapsed-.12))
	var nearest_ball:=Geometry3D.get_closest_point_to_segment(pocket,previous,ball.position) if not previous.is_equal_approx(ball.position) else ball.position
	if absf(release_offset())<=timing_window() and nearest_ball.distance_to(pocket)<=.78: return true
	if elapsed>contact_time and ball.position.y<pocket.y-.28: return false
	var arrival := toss_at(contact_time)
	var head := Contact.joint(setter,"Head")
	if jump.active: head+=jump.horizontal_velocity()*clampf(contact_time-elapsed,0.,.24)
	# Use the same outer reach as the torso lean. Check the swept approach as well:
	# a jump can carry the head past an otherwise reachable descending ball.
	var current := (ball.position-Contact.joint(setter,"Head")).slide(Vector3.UP)
	var future := (arrival-head).slide(Vector3.UP)
	var nearest := future
	if absf(contact_time-elapsed)<=.20 and not current.is_equal_approx(future):
		nearest=Geometry3D.get_closest_point_to_segment(Vector3.ZERO,current,future)
	return nearest.length()<1.02

func contact_band() -> Vector2:
	if not bump_aim.is_zero_approx(): return Vector2(bump_meter_position(-(timing_window()+.065)),bump_meter_position(late_contact_limit()))
	if phase!="pass": return Vector2(.30,.96)
	var ideal := (clock-meter_start-release_offset())*meter_rate
	return Vector2(clampf(ideal-(timing_window()+.065)*meter_rate,0.,1.),clampf(ideal+late_contact_limit()*meter_rate,0.,1.))

func release(index: int) -> void:
	if phase!="pass" or held!=index: return
	if not pending_release:
		graded_fill=set_fill()
		grade_band=timing_band()
		grade_contact=contact_band()
		var raw_offset := release_offset()
		set_error = raw_offset
		input_hold=clock-pressed_at
		if not automatic_setter():
			ContactTiming.window("Set",raw_offset,-timing_window()-.065,late_contact_limit(),-ON_TIME,ON_TIME)
			set_error = signf(raw_offset)*maxf(0.,absf(raw_offset)-ON_TIME)
			trace("set_button_up",{"raw_offset_s":raw_offset,"held_s":input_hold,"ball":str(ball.position),"head":str(Contact.joint(setter,"Head"))})
		if not automatic_setter() and raw_offset < -(timing_window()+.065):
			# Allow the thumb to cross between face buttons before committing an early miss.
			early_switch_until=clock+maxf(.18,-raw_offset-timing_window()-.065)
			held=-1
			return
		if not automatic_setter() and (raw_offset>late_contact_limit() or not toss_in_reach()):
			measured_release=true
			set_grade_until=clock+.65
			miss("Out of reach." if not toss_in_reach() else ("Too early for contact." if raw_offset<0. else "Too late for contact."))
			return
		if first_contact < 0 and not automatic_setter():
			buffered_at=elapsed
			buffered_contact_time=maxf(contact_time,elapsed+.025)
			pending_release = true
			measured_release = true
			return
	pending_release = false
	measured_release = true
	set_grade_until=clock+.65
	trace("release",{"target":TARGETS[index],"held_s":input_hold,"alignment":set_alignment(setter,index),"timing_error":set_error,"air_m":setter.position.y-BASE.y})
	held = -1
	var skill := float(setter.effective_rating("Hand setting"))/100
	var gap := Vector2(setter.position.x-catch_point.x,setter.position.z-catch_point.z).length()
	var airborne := setter.position.y-BASE.y
	if not automatic_setter():
		if first_contact<0 or clock-last_contact>HAND_CUSHION:
			miss("No hand contact. Get under the ball before release.")
			return
		
	var release_error := cpu_release_delay if cpu_setting else set_error
	push_time=PERFECT_PUSH_TIME if absf(release_error)<.001 else SET_PUSH_TIME
	target = index
	tempo = chosen_tempo() if solo_setting or not automatic_setter() else 1
	source = ball.position
	start_set_flight()
	var error := 0.0 if demonstration else set_error*(3.6-skill)+gap*0.22
	endpoint = PINS[target]+Vector3(error,0,error*0.4)
	if not demonstration and not cpu_setting:
		endpoint+=facing_scatter(setter,target)
	if cpu_setting:
		# Timing the push early or late displaces the set along its intended line.
		var aim: Vector3=(PINS[target]-setter.position).slide(Vector3.UP).normalized()
		endpoint=PINS[target]+aim*(cpu_release_delay*12.)+facing_scatter(setter,target)
	elif rotation_drill.turn!=0 and not demonstration:
		var angle := rotation_drill.random.randf()*TAU
		var distance := rotation_drill.random.randf_range(.03,.15) if cpu_aims_inside(rotation_drill.turn) else rotation_drill.random.randf_range(.82,1.55)
		endpoint = PINS[target]+Vector3(cos(angle),0,sin(angle))*distance
	elif not demonstration:
		# Poor releases can carry past the pin into the tape or court.
		var late := clampf((absf(set_error)-.065)/.135,0,1)
		endpoint.z += 1.5*late
	endpoint=set_destination(source,endpoint,tempo)
	energy[setter].spend(2)
	rings.pulse_stamina(setter)
	placement_error=endpoint.distance_to(PINS[target])
	success = target==called() and endpoint.distance_to(PINS[target])<targets[target].mouth_radius-0.10
	feedback = TARGETS[target]+"   /   Target made" if success else "Missed the called target. Try it again."
	if not automatic_setter(): show_timing(set_error)
	trace("set",{"requested":TARGETS[called()],"actual":TARGETS[target],"made":success,"error_m":error})
	receive_local=setter.to_local(ball.position)
	push_axis=(endpoint-source+Vector3.UP*4.*set_arc_height).normalized()
	shape_catch_hands()
	contact_glow.touch(setter,"hand")
	begin("set_contact")

var bubble := Panel.new()
var words := Label.new()
var speaker: Node3D
var speech_left := 0.0
var intro_line := -1


var gesture_age:=-1.
var gesture_keys:Dictionary={}

func coach_react(event:String) -> void:
	if not StorySession.game_options.get_value("presentation","coach_feedback",true): return
	if speech_left>0. and speaker!=coach: return
	if randf()>.75: return
	var quip:=preload("res://scripts/coach_reactions.gd").line(event)
	say(coach,quip,clampf(.7+quip.length()*.047,3.,6.))
	if quip.length()>10 and phase in ["footwork_demo","footwork","pepper","demo"] and randf()<.55 and coach_motion.whistle_cue.signal_time<0.:
		begin_coach_gesture(event=="praise")

func begin_coach_gesture(praise:bool) -> void:
	var rig:Skeleton3D=coach.skeleton
	var author:RefCounted=coach.get_pose_author()
	var pose:Array=[]
	for id in rig.get_bone_count(): pose.append(rig.get_bone_pose(id))
	gesture_keys.clear()
	for side in ["l","r"]:
		var arm:String="upperarm_"+side
		var elbow:String="lowerarm_"+side
		var wrist:String="hand_"+side
		var shoulder:Vector3=author.point(pose,arm)
		var sign_:=signf(shoulder.x)
		var reach:=Vector3(sign_*.22,.09,.31) if praise else (Vector3(sign_*.12,.04,.46) if side=="r" else Vector3(sign_*.14,-.18,.17))
		for bone in [arm,elbow]:
			var id:=rig.find_bone(bone)
			gesture_keys[id]=[rig.get_bone_pose_rotation(id)]
		author.limb(pose,arm,elbow,wrist,shoulder+reach,Vector3(sign_,-.55,0.))
		for bone in [arm,elbow]:
			var id:=rig.find_bone(bone)
			gesture_keys[id].append(pose[id].basis.orthonormalized().get_rotation_quaternion())
	gesture_age=0.

func step_coach_gesture(delta:float) -> void:
	if gesture_age<0.: return
	gesture_age+=delta
	if coach_motion.whistle_cue.signal_time>=0. or phase not in ["footwork_demo","footwork","pepper","demo"]: gesture_age=1.5
	var emphasis:=smoothstep(0.,.33,gesture_age)*(1.-smoothstep(.85,1.45,gesture_age))*(.91+.09*cos(gesture_age*11.))
	for id in gesture_keys:
		var keys:Array=gesture_keys[id]
		coach.skeleton.set_bone_pose_rotation(id,keys[0].slerp(keys[1],emphasis))
	if gesture_age>=1.45: gesture_age=-1.

func say(actor: Node3D, speech: String, seconds: float) -> void:
	speaker = actor
	words.text = speech
	var font:=words.get_theme_font("font")
	var width:=clampf(ceilf(font.get_string_size(speech,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+2.,18.,minf(235.,size.x*.36))
	var height:=ceilf(font.get_multiline_string_size(speech,HORIZONTAL_ALIGNMENT_LEFT,width,14).y)+4.
	words.position=Vector2(8,4)
	words.size=Vector2(width,height)
	bubble.size=Vector2(width+16.,height+8.)
	bubble.clip_contents=false
	speech_left = seconds
	update_speech(0)

func update_speech(delta: float) -> void:
	step_coach_gesture(delta)
	speech_left = maxf(0, speech_left - delta)
	bubble.visible = speech_left > 0 and not settings.visible
	if not bubble.visible: return
	var target := head_position(speaker) + Vector3.UP * 0.25
	if camera.is_position_behind(target):
		bubble.hide()
		return
	var tip := camera.unproject_position(target)
	bubble.position = (tip - Vector2(bubble.size.x / 2, bubble.size.y + 8)).clamp(Vector2.ZERO, (size - bubble.size).max(Vector2.ZERO))
	bubble.modulate.a = minf(1, speech_left / 0.35)

func head_position(actor: Node3D) -> Vector3:
	var rig: Skeleton3D = actor.skeleton
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)

func portrait(actor: Node3D) -> TextureRect:
	var photo := TextureRect.new()
	photo.texture = actor.get_meta("school_photo")
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.custom_minimum_size = Vector2(50, 50)
	photo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var mask := Shader.new()
	mask.code = """shader_type canvas_item;
	void fragment() {
		float r = length(UV - vec2(0.5));
		vec3 photo = texture(TEXTURE, UV).rgb;
		COLOR = vec4(mix(photo,vec3(0.68,0.85,0.83),smoothstep(0.46,0.48,r)),1.0-smoothstep(0.48,0.5,r));
	}"""
	var mat := ShaderMaterial.new()
	mat.shader = mask
	photo.material = mat
	return photo

func build_score_strip() -> void:
	add_child(bubble)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.z_index = 4
	var style := MenuPresentation.box(Color("f5f5ef"),Color("304957"),2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 12
	style.content_margin_right = 12
	bubble.add_theme_stylebox_override("panel",style)
	words.add_theme_font_size_override("font_size",14)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_color_override("font_color",Color("172b39"))
	bubble.add_child(words)
	var tail := Polygon2D.new()
	tail.color = Color("f5f5ef")
	tail.polygon = PackedVector2Array([Vector2(-8,-3),Vector2(8,-3),Vector2(0,8)])
	bubble.add_child(tail)
	bubble.resized.connect(func(): tail.position = Vector2(bubble.size.x / 2, bubble.size.y - 2))
	bubble.hide()
	var anchor := CenterContainer.new()
	anchor.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	anchor.offset_top=12
	anchor.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(anchor)
	anchor.add_child(score_strip)
	for actor in rotation_drill.roster:
		var card := PanelContainer.new()
		card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel",MenuPresentation.box(Color("102431e8"),Color("50636d"),1))
		score_strip.add_child(card)
		var label := Label.new()
		label.custom_minimum_size=Vector2(156,38)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",16)
		var stack := VBoxContainer.new()
		card.add_child(stack)
		stack.add_child(portrait(actor))
		var nameplate := Label.new()
		nameplate.text = actor.display_name
		nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(nameplate)
		card.tooltip_text = "%s / Age %d / %s / %s-handed" % [actor.display_name,actor.attributes.age,actor.attributes.hometown,actor.handedness]
		stack.add_child(label)
		score_labels.append(label)
	add_child(score_cue)

func refresh_scores() -> void:
	for i in score_labels.size():
		var hits := 0
		var taken := 0
		for entry in scorecard:
			if entry.setter==i:
				taken+=1
				if entry.made: hits+=1
		score_labels[i].text="%d/%d made" % [hits,taken]
		score_labels[i].add_theme_color_override("font_color",Color("ffce75") if i==rotation_drill.turn else Color.WHITE)

func show_attempt_feedback(index: int,made: bool) -> void:
	refresh_scores()
	var label := score_labels[index]
	label.modulate=Color("74f6a9") if made else Color("ff9283")
	var tween := create_tween()
	tween.tween_interval(.65)
	tween.tween_property(label,"modulate",Color.WHITE,.35)
	score_cue.stream=preload("res://assets/audio/tryout_made.wav") if made else preload("res://assets/audio/tryout_miss.wav")
	score_cue.play()

func save_scorecard() -> bool:
	if rotation_drill.turn==0 and success: rep+=1
	return true

func rankings() -> Array:
	var table := []
	for i in 3: table.append({"id":i,"made":0,"error":0.})
	for attempt in scorecard:
		var row: Dictionary=table[attempt.setter]
		if attempt.made: row.made+=1
		row.error+=attempt.error
	table.sort_custom(func(a,b):
		if a.made!=b.made: return a.made>b.made
		if a.error!=b.error: return a.error<b.error
		return a.id<b.id)
	return table

func complete() -> void:
	coach_motion.whistle_cue.signal_drill(coach)
	for net in targets: net.beacon.hide()
	begin("complete")
	refresh_scores()
	for actor in rotation_drill.roster+rotation_drill.workers.map(func(w): return w.actor):
		actor.play_action("base/Idle",0.)
		actor.animator.advance(0.)
	camera.position = Vector3(-2.7,2.65,-5.6)
	camera.fov=40.
	camera.look_at(rotation_drill.HUDDLE_CENTER+Vector3.UP*1.04)
	ball.hide()
	coach.show()
	panel.show()
	title.text = "INDOOR PRACTICE"
	message.text = "Practice complete"
	hint.hide()
	finish.show()
	retry.show()
	retry.grab_focus()

func trace(kind: String, fields: Dictionary) -> void:
	fields.merge({"phase":phase,"rep":rep+1,"demo":demonstration,"phase_s":elapsed})
	InteractionTrace.record(kind,fields)

func change_feed_phase(next: String) -> void:
	if next=="feed": cue_until=clock+1.05
	var prepared := held
	begin(next)
	if next=="feed":
		elapsed=coach_windup
		coach_windup=0.
	held = prepared

func _exit_tree() -> void:
	get_viewport().scaling_3d_mode=original_scaling_mode
	get_viewport().scaling_3d_scale=original_render_scale
	StorySession.apply_render_quality(get_viewport(),original_render_scale,original_msaa)
	if slow_motion: Engine.time_scale=previous_time_scale
	coach_motion.dispose()

func _input(event: InputEvent) -> void:
	if changing_turn: return
	if phase=="net_guide": return
	if event is InputEventKey and event.echo: return
	if get_tree().paused: return
	if settings.visible:
		if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_START) and event.pressed):
			settings.hide()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		active_pad = event.device
	if (event is InputEventKey and event.keycode==KEY_ESCAPE or event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_START)) and event.is_pressed():
		trace("pause",{})
		squat.cancel()
		settings.show()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_DPAD_UP and event.pressed and phase!="intro":
		if not slow_motion: previous_time_scale=Engine.time_scale
		slow_motion=not slow_motion
		Engine.time_scale=previous_time_scale*(.35 if slow_motion else 1.)
		get_viewport().set_input_as_handled()
		return
	if phase in ["intro","complete"]: return
	if event.is_pressed() and ((event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_RIGHT_SHOULDER)) or (event is InputEventKey and event.keycode==KEY_RIGHT)):
		cycle_height()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_LEFT_STICK) and event.pressed:
		if solo_setting and cpu_setting:
			set_cpu_timing_mode((cpu_timing_mode+1)%CPU_TIMINGS.size())
		else: preview_enabled=not preview_enabled
		get_viewport().set_input_as_handled()
		return
	if solo_setting and ((event is InputEventJoypadButton and event.button_index==JOY_BUTTON_BACK) or (event is InputEventKey and event.physical_keycode==KEY_TAB)):
		if event.is_pressed(): switch_camp_control()
		get_viewport().set_input_as_handled()
		return
	if cpu_setting:
		if solo_setting and event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_RIGHT_STICK) and event.pressed:
			cpu_bump=not cpu_bump
			refresh_camp_control()
			get_viewport().set_input_as_handled()
		return
	if rotation_drill.turn!=0 and not demonstration:
		if rotation_drill.turn == 1 and ((event is InputEventJoypadButton and event.button_index == Xbox.physical(JOY_BUTTON_A)) or (event is InputEventKey and event.keycode == KEY_SPACE)): return
		free_input(event)
		return
	if demonstration:
		if event is InputEventJoypadButton: trace("input_in_demo",{"id":event.button_index})
		return
	if (event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_LEFT_SHOULDER) or event is InputEventKey and event.keycode==KEY_ENTER) and event.is_pressed() and phase=="ground":
		reset_feed()
		get_viewport().set_input_as_handled()
		return
	var index := -1
	if event is InputEventJoypadButton:
		for i in BUTTONS.size():
			if event.button_index==Xbox.physical(BUTTONS[i]): index = i
	elif event is InputEventKey: index = KEYS.find(event.keycode)
	if index<0: return
	if solo_setting and index==1 and not middle_available(): return
	if phase not in ["cart","walk","feed","pass"]:
		trace("target_unavailable",{"target":TARGETS[index],"down":event.is_pressed()})
		if phase=="ground": message.text = "Call the next toss"
	elif event.is_pressed():
		early_switch_until=-1.
		measured_release=false
		set_grade_until=-INF
		if solo_setting:
			bump_aim=Vector3.ZERO
			bump_released=false
			bump_touched=false
			camp_call=index
			for i in targets.size(): targets[i].beacon.visible=i==index
		pending_release = false
		held = index
		pressed_at = clock
		if phase=="pass": start_set_meter()
		message.text = "Preparing   /   "+TARGETS[index]
		trace("prepare",{"target":TARGETS[index]})
	elif held==index:
		if phase=="pass": release(index)
		else:
			trace("released_before_toss",{"target":TARGETS[index]})
			held = -1
			message.text = "Released before the toss"
	else: trace("unmatched_release",{"target":TARGETS[index]})
	get_viewport().set_input_as_handled()

func end_free_motion() -> void:
	free_squat.cancel()
	free_jump.active=false
	free_target=-1
	rotation_drill.roster[0].position.y=BASE.y

func free_motion(dt: float,actor: Node3D) -> bool:
	free_squat.update(actor,dt)
	free_squat.ring.hide()
	if free_jump.active: free_jump.step(actor,dt,Vector2.ZERO)
	if free_target<0: free_jump_used=false
	if free_target>=0:
		if jump_modifier() and not free_jump_used and not free_jump.active:
			free_jump_used=true
			energy[actor].spend(5,"Jump")
			free_jump.begin_set_jump(actor,.07,.52)
			free_jump.release()
		if axis(Xbox.trigger(true))>.25: face_set(actor,free_target,dt)
		var hands: Vector3 = actor.position+Vector3.UP*(actor.height_cm*.0108)+actor.basis.z*.14
		Hands.apply(actor,hands,smoothstep(0,.22,clock-free_press))
	return free_jump.active or free_squat.charging or free_target>=0

func free_input(event: InputEvent) -> void:
	var actor := rotation_drill.roster[0]
	if rotation_drill.unloading.has(actor): return
	for i in BUTTONS.size():
		if not ((event is InputEventJoypadButton and event.button_index==Xbox.physical(BUTTONS[i])) or (event is InputEventKey and event.keycode==KEYS[i])): continue
		if event.is_pressed():
			free_target=i
			free_press=clock
			rotation_drill.manual_wait=true
		elif free_target==i:
			free_target=-1
			var palms := (Contact.palm(actor,"l")+Contact.palm(actor,"r"))*.5
			var body: RigidBody3D
			if not rotation_drill.human_cargo.is_empty():
				body=rotation_drill.human_cargo.pop_back()
				body.position=palms
				rotation_drill.loose.append(body)
			else:
				for candidate in rotation_drill.loose:
					if not candidate.freeze and candidate.position.distance_to(palms)<.38: body=candidate; break
			if body:
				body.freeze=false
				body.collision_layer=128
				body.sleeping=false
				var duration: float=DURATION[chosen_tempo()]
				body.linear_velocity=(PINS[i]+facing_scatter(actor,i)-body.position)/duration+Vector3.UP*4.905*duration
				energy[actor].spend(2)
			trace("off_turn_set",{"target":TARGETS[i],"contact":body!=null})
		get_viewport().set_input_as_handled()
		return
