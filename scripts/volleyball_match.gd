extends "res://scripts/match_court_movement.gd"


const PromptControls = preload("res://scripts/xbox_controls.gd")

const ReceiveAnimations = preload("res://scripts/volleyball_animations.gd")

const Trace = preload("res://scripts/setting_trace.gd")
const Replay = preload("res://scripts/match_replay.gd")
const Review = preload("res://scripts/match_review.gd")
signal crowd_contact(spike:bool)
signal review_flagged(caption: String)
signal incident_detected(details: Dictionary)
const Player = preload("res://scripts/volleyball_player.gd")
const Bump = preload("res://scripts/bump_setting.gd")
const Attack = preload("res://scripts/match_attack.gd")
const Block = preload("res://scripts/match_block.gd")
const Flight = preload("res://scripts/pass_flight.gd")
const GroundMovement = preload("res://scripts/player_ground_controls.gd")
const BallPreview = preload("res://scripts/animation_ball_preview.gd")
const Court = preload("res://scripts/preview_court.gd")
const GymPaths = preload("res://scripts/tryout_paths.gd")
var gym_contacts := preload("res://scripts/gym_physics.gd").new()
var court_velocities := {}
var movement_times := {}
const Footwork = preload("res://scripts/directional_footwork.gd")
const CONTACT_SOUND = preload("res://scripts/ball_contact_sounds.gd").PASS
const SPIKE_SOUND = preload("res://scripts/ball_contact_sounds.gd").SPIKE
const ZONE_FOUR := Vector3(3.75,.065,3.20)
const SET_ZONES := [-3.75,-2.50,-1.25,0.0,1.25,2.50,3.75]
const SERVES := preload("res://scripts/serve_techniques.gd").MATCH_ORDER
const TOPSPIN_SERVE := 3
const LEAGUE_BALLS := [["Molten",.94],["Baden",1.06],["Mikasa",1.0],["Tachikara",.86]]
var league_ball_tier := -1
var ball_spin_response := 1.0
const SERVICE_START := [-6.40,-6.40,-7.4,-8.15]
const CpuShots = preload("res://scripts/cpu_attack_shots.gd")
const CpuPolicy = preload("res://scripts/cpu_policy.gd")
const WIN_SCORE := 15
const CPU_COURT_FRONT_LIMIT := 3.43
const RECOVERY_TIME := 0.32
const ForearmDrive = preload("res://scripts/reception_pass_drive.gd")
const FAST_DIG_ELBOW_DURATION := preload("res://scripts/reception_pass_drive.gd").FAST_DIG_ELBOW_DURATION
const FAST_RECEIVE_HOLD := 0.28
const FAST_RECEIVE_RISE := 0.75
const SERVE_RUN_BLEND := 0.15
const CPU_HAND_RECEIVE_MAX_SPEED := 16.0
const RUSHED_RECEIVE_WINDOW := 0.35
const CPU_SPRINT_SPEED := 6.05
const DEFENSE_ADJUSTMENT_RADIUS := sqrt(2./PI)
const FIRST_TOUCH_SHUFFLE_SPEED := 3.3
const CPU_SHUFFLE_SPEED_SCALE := 0.75
const OPPOSITE_RUNWAY := 3.0
const SHORT_PIN_SPAN := 2.75
const SHORT_PIN_RUNWAY := 1.55
const SetStrikePace = preload("res://scripts/set_strike_pace.gd")
var set_strike_pace := SetStrikePace.new()
const C_BALL_CLEARANCE_Z := Net.NET_Z-3.35
const HAND_DIG_REACH := 0.46
const FOREARM_DIG_REACH := 0.66
const BODY_CONTACT_SEGMENTS := [
	["pelvis","spine_02",0.15],["spine_02","neck_01",0.17],["neck_01","Head",0.105],
	["thigh_l","calf_l",0.095],["thigh_r","calf_r",0.095],["calf_l","foot_l",0.070],["calf_r","foot_r",0.070],
	["upperarm_l","lowerarm_l",0.063],["upperarm_r","lowerarm_r",0.063],
]
static var serve_contact_segments := BODY_CONTACT_SEGMENTS + [
	["lowerarm_l","hand_l",.055],["lowerarm_r","hand_r",.055],
	["hand_l","middle_03_l",.05],["hand_r","middle_03_r",.05],
	["foot_l","ball_l",.065],["foot_r","ball_r",.065],["Head","Head",.125],
]
enum Phase { READY, LIVE, DEAD, FINISHED }

var phase := Phase.READY
var frames: Array[Node3D] = []
var players: Array[Node3D] = []
var platforms: Array[MeshInstance3D] = []
var attackers: Array[Node3D] = []
var set_jumps: Array[RefCounted] = []
var blocks := {}
var footwork: Array[RefCounted] = []
var called_pin := Vector3.ZERO
var called_pin_flight := -1
var attack_aim_flight := -1
var attack_aim_read_at := -INF
var last_called_set_x := [INF,INF]
var transition_possession := [false,false]
var first_ball_source := ""
var last_block_contact:=-1
var covered_block:=-1
var deflected_attack := -1
var deflected_dump := false
var previous_attacker := -1
var last_strike_kmh := 0.
var previous_attack_origin := Vector3.INF
var pin_tool_reads := {}
# Per-team counts of released indoor attacks (drive, roll, tip). Count forced
# outlets too so they reduce the need for deliberate changes of pace.
var indoor_shots: Array[Vector3i] = [Vector3i.ZERO,Vector3i.ZERO]
var attack_decision := ""
var attack_plan_at_contact := ""
var setter_option_read := {}
var setter_candidate_details := {}
var released_set_reads := {}
var setter_late_routes := {}
var setter_option_player := -1
var setter_option_flight := -1
var set_decision := ""
var actual_tempo := -1
var human: Node3D
var saved_transform: Transform3D
var saved_callback: int
var saved_arrows: bool
var displayed_stamina := -1
var score_label: Label
var info: Label
var ball: MeshInstance3D
var aim_ring: MeshInstance3D
var player_label: Label3D
var trajectory: ImmediateMesh
var trajectory_node: MeshInstance3D
var trajectory_style := StandardMaterial3D.new()
var preview_origin := Vector3.INF
var preview_velocity := Vector3.INF
var player_blocks := false
var match_clock := 0.0
var last_input_at := -INF
var last_input_technique := -1
var show_pass_trajectory:=true
var displayed_flight:=-1
var flight_guide:=MeshInstance3D.new()
const MatchReception = preload("res://scripts/match_manual_reception.gd")
var cpu_reception:=MatchReception.new()
var backup_reception:=MatchReception.new()
var backup_digger := -1
var backup_read_at := 0.
var backup_contact_at := INF
var triple_block_flight := [-1,-1]
var manual: Node3D
var replay_meter:Dictionary={}
var replay_action_stamina := Vector3(-1,0,0)
var replay_stamina_name := ""
var stamina_name := ""
const PlayerRing := preload("res://scripts/tryout_player_ring.gd")
const ActionTiming := preload("res://scripts/match_action_timing.gd")
var completed_action_timing := {}
var stamina_actor := -1
var stamina_action_at := -INF
var attack_block_stamina := {}
var replay_attack_block_stamina := {}
var cpu_dig_attempts := {}
var indicators: Control
var serve: Node3D
var ball_sound_enabled := true
var forearm_audio:AudioStreamPlayer
var touch_audio: AudioStreamPlayer
var spike_audio: AudioStreamPlayer
var net_audio: AudioStreamPlayer
var floor_audio: AudioStreamPlayer
var wall_audio: AudioStreamPlayer
var gym_wall_contacts := false
var wall_rebound := false
var wall_rebound_velocity := Vector3.ZERO
var wall_rebound_until := 0.
var wall_floor_pending := false
var wall_contacts := preload("res://scripts/gym_physics.gd").new()
var serve_style := TOPSPIN_SERVE
var jump_serve_gaze: Node
var cpu_serve_override := -1
var drive_only := false
var score := [0,0]
var sets_won:=Vector2i.ZERO
var sets_to_win:=1
var sets_label:Label
var hold_deciding_point:=false
signal court_ends_changed(reversed:bool)
var between_sets:=false

func reversed_court_ends() -> bool:
	var completed:=maxi(0,sets_won.x+sets_won.y-int(between_sets or phase==Phase.FINISHED))
	var deciding:=sets_to_win>1 and completed==2*(sets_to_win-1)
	var half_reached:=maxi(score[0],score[1])>=ceili(win_score*.5)
	return posmod(completed+int(deciding and half_reached),2)==1

var venue_scoreboard:Node3D
var venue_home_side:=0
var server_slot := [0,0]
var service_team := 0
var opening_service_team := 0
var warmup_hitter := -1
var warmup_receiver := -1
var warmup_setter := -1
var warmup_route := ""
var warmup_control := false
var warmup_set_target := Vector3.INF
var warmup_result := {}
var replay_extras: Array[Node3D] = []
var rallies := 0
var ready_age := 0.0
var dead_age := 0.0
var bounce_origin := Vector3.ZERO
var bounce_velocity := Vector3.ZERO
var bounce_end := 0.0
var bounce_start := 0.0
var dead_flight_from := INF
var spectator := false
var team_calls:Array=[]
var team_aim:Array=[]
var squat_rise_duration := 0.20
var receive_animation_labels := {}
var animation_labels: Array[Label3D] = []
var key_labels: Array[Label3D] = []
var key_until := [0.0,0.0,0.0,0.0]
var defender_assignment := [-1,-1]
var cpu_dump := false
var cpu_second_spike := false
var cpu_fake_dump := false
var second_ball_options := 0
var dump_looks: Array[int] = [0,0]
var dump_look_flight: Array[int] = [-1,-1]
var last_ordinary_dump: Array[int] = [0,0]
var block_calls := [0,0]
var jump_set_started := [false,false,false,false]
var recoveries := {}
var trace := Trace.new()
var block_lane_flight := [-1,-1]
var opponent_shot_reads: Array[Dictionary] = [{},{}]
var repeated_shot_landings: Array[Dictionary] = [{},{}]
var released_coverage_key := Vector3i(-1,0,0)
const Scouting := preload("res://scripts/match_scouting.gd")
var scouting := Scouting.new()
var scouted_attack := {}
var scouted_miss_flight := -1
var forecast_flight := -1
var pin_forecast := {}
var scouting_coverage := {}
var carried_shot_reads: Array[Dictionary] = [{},{}]
var completed_read_matches := 0
var cpu_policy := CpuPolicy.new()
var block_line := [true,true]
var pocket_x := [0.0,0.0]
var last_set_apex := 0.0
var animated := [false,false,false,false]
var low_spec := false
var inspiration_sources:Array[int]=[]
var intermediate_live_step := false
var deferred_cpu_pose := PackedFloat32Array()
var elapsed := 0.0
var origin := Vector3.ZERO
var velocity := Vector3.ZERO
var duration := 0.0
var net_ripple := {}
var net_hit := {}
var spin := 0.0
var ball_spin := Vector3.ZERO
var flight_kind := ""
var block_deflection:=false
var flight_number := 0
var receiving_team := 1
var possession_team := -1
var serve_run_started := -INF
var serve_run_rotations := {}
var touches := 0
var last_player := -1
var quick_block_flight := {}
var last_was_block := false
var expected_hitter := -1
var kick_pressed_until := -INF
var space_held := false
var requested := -1
var request_age := -INF
var cpu_choice := -1
var cpu_technique := 0
var aim_point := Vector3.INF
var pass_height := 4.6
var attack_vertical := 45.0
var passing_skill := 25.0
var setting_skill := 40.0
var held_ball := false
var last_point := {}
var replay := Replay.new()
const SIXES_REPLAY_HZ := 30.0
var next_replay_sample := 0.0
var overpass_flight := -1
var overpass_plan_flight := -1
var overpass_player := -1
var overpass_action := ""
var overpass_at := INF
var rear_chaser := -1
var backshuffle_receiver := -1
var setter_chasing := -1
var dig_switch_at := -INF
var block_vertical := 30.0
var serve_vertical := 30.0
var live_speed := 1.0
var drill_pass_target := Vector3.INF
var drill_set_pin := Vector3.INF
var drill_force_forearm_serve_receive := false
var drill_spike_target := Vector3.INF
var drill_spike_pace := 1.0
var drill_set_apex := INF
var drill_feed_acceleration := Vector3.INF
var attack_lift_lean := 66.0
var court_boundary:=preload("res://scripts/court_boundary_flash.gd").new()
var spike_strength := 1.0
var serve_pending := false
var crossed_net := false
var next_touch_cue := INF
var touched_tape := false
var stroke := ""
var receive_prepared := false
var roster_active := false
var team_size := 2 # Home count retained for legacy replay files.
var away_size := 2
var cached_team_slots: Array[Array] = [[0,1],[2,3]]
var side_names := ["Blue", "Orange"]
var exhibition := false
var win_score := WIN_SCORE
var auto_rematch := false
var review := Review.new()
var rally_setter := -1
var middle_set_takeover := -1
var pending_highlight := {}
var wide_attack_miss := {}
var pin_depth_reads := preload("res://scripts/pin_set_depth.gd").new()
var pin_depth_trial := {}
var highlight_writes: Array[int] = []
var next_setter_read := 0.
var recent_routes:Array[Array]=[[],[]]
var deep_left_run:Array[int]=[0,0]

func preferred_deep_pin(side:int) -> String:
	return "right" if deep_left_run[side]>=3 else "left"
var scoring_run:Dictionary={}

func record_outlet(side:int,route:String) -> void:
	if route not in ["left","right","middle","pipe"]: return
	var history:=recent_routes[side]
	history.append(route)
	if history.size()>11: history.pop_front()

func outlet_value(side:int,route:String,player_key:String,quality:float) -> float:
	# One extra recent set matters more than a small difference in readiness.
	var volume:=recent_routes[side].count(route)
	var streak:=clampi(int(scoring_run.get(player_key,0))-1,0,3)
	return quality-.16*volume+.12*streak

var last_set_to: Dictionary[int,int] = {}
var rally_hitter := -1
var deep_defenders := [-1,-1]
var support_lanes := [0.0,0.0]

var held_input := preload("res://scripts/held_input_hud.gd").new()

func configure(actor: Node3D, board: Label, status: Label, build := "", players_per_team := 2, learn_from_demo := false, mirror_blue_right := true, away_count := 0) -> void:
	if cpu_reception.get_parent()==null: add_child(cpu_reception)
	if backup_reception.get_parent()==null: add_child(backup_reception)
	if held_input.get_parent()==null: add_child(held_input)
	team_size = clampi(players_per_team,2,6)
	away_size = clampi(away_count,2,6) if away_count > 0 else team_size
	cached_team_slots=[range(team_size),range(team_size,team_size+away_size)]
	for slots in cached_team_slots: slots.make_read_only()
	roster_active = (exhibition or not spectator) and StorySession.offline_roster.size() == team_size + away_size
	key_until.resize(team_size + away_size)
	jump_set_started.resize(team_size + away_size)
	animated.resize(team_size + away_size)
	deferred_cpu_pose.resize(team_size + away_size)
	trace.open(build)
	if six_on_six() and DisplayServer.get_name()!="headless": pin_depth_reads.load_reads()
	cpu_policy.demo_recording = learn_from_demo
	if not learn_from_demo: cpu_policy.load_profile()
	human = actor
	saved_transform = actor.transform
	saved_callback = actor.animator.callback_mode_process
	saved_arrows = actor.get_node("DirectionArrows").visible
	score_label = board
	info = status
	var backward_clip: Animation
	var copies := ReceiveAnimations.custom_entries()
	for i in range(copies.size()-1,-1,-1):
		if copies[i].get("source") == "d2_backward_from_d1":
			backward_clip = load(copies[i].path) as Animation
			if backward_clip != null: break
	for side in 2:
		var frame := Node3D.new()
		if side == 1:
			frame.position.z = 2.0*Net.NET_Z
			frame.rotation.y = PI
		add_child(frame)
		frames.append(frame)
		for slot in count_for(side):
			var avatar := actor if side == 0 and slot == 0 else Player.new()
			if avatar != actor:
				avatar.name = ("Teammate" if slot == 1 else "Teammate2") if side == 0 else "Opponent%d" % (slot+1)
				avatar.team_color = Color("287fda") if side == 0 else Color("d9874e")
				if side == 0 and slot == 1 and mirror_blue_right and not roster_active:
					avatar.handedness = "Left"
					avatar.mirror_animation = true
				frame.add_child(avatar)
			var setup_side := 1-side if exhibition and StorySession.offline_controller == 1 else side
			if roster_active:
				var roster_index := (0 if setup_side == 0 else StorySession.offline_size)+slot if exhibition else first_on(side)+slot
				avatar.apply_profile(StorySession.offline_roster[roster_index])
				avatar.stamina.enter_match(StorySession.offline_roster[roster_index].get("career_readiness",100))
			if roster_active or exhibition:
				avatar.team_color = StorySession.kit_colors[setup_side]
				if avatar.kit_material: avatar.kit_material.albedo_color = avatar.team_color
			if not avatar.shirt_fabric:
				preload("res://scripts/practice_kit.gd").apply(avatar,false,setup_side*6+slot if exhibition else first_on(side)+slot,false)
			avatar.shirt_fabric.set_shader_parameter("fabric",avatar.team_color)
			if exhibition:
				var club:Dictionary=StorySession.offline_clubs[setup_side] if setup_side<StorySession.offline_clubs.size() else {}
				preload("res://scripts/practice_kit.gd").match_uniform(avatar,avatar.team_color,club.get("match_accent",Color.TRANSPARENT))
			if not avatar.skeleton.find_child("PracticeJointLimits",false,false):
				var turn_steps := preload("res://scripts/ground_turn_steps.gd").new()
				turn_steps.actor=avatar
				avatar.skeleton.add_child(turn_steps)
				preload("res://scripts/practice_joint_limits.gd").attach(avatar.skeleton)
			avatar.animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			avatar.get_node("DirectionArrows").hide()
			players.append(avatar)
			footwork.append(Footwork.new(avatar))
			avatar.play_action("forearm")
			var bump := Bump.new()
			bump.receive_front_limit = CPU_COURT_FRONT_LIMIT
			frame.add_child(bump)
			bump.configure(avatar,avatar.animator.get_animation("custom_forearm/clip"))
			bump.set_custom_backward(backward_clip)
			bump.green_start = 0.01
			bump.green_end = 0.55
			bump.green_forearm_allowance = 0.30
			bump.green_hand_allowance = 0.38
			bump.hide()
			platforms.append(bump)
			set_jumps.append(Jump.new())
		var driver := Attack.new()
		frame.add_child(driver)
		var hidden_status := Label.new()
		hidden_status.hide()
		add_child(hidden_status)
		driver.configure_for_match(players[first_on(side)],hidden_status)
		driver.struck.connect(on_spike)
		driver.lift_lean_back_degrees = attack_lift_lean
		attackers.append(driver)
	ball = MeshInstance3D.new()
	var ball_brand:=str(StorySession.match_preference("ball_brand","Mikasa"))
	if league_ball_tier>=0 and league_ball_tier<LEAGUE_BALLS.size():
		ball_brand=str(LEAGUE_BALLS[league_ball_tier][0])
		ball_spin_response=float(LEAGUE_BALLS[league_ball_tier][1])
	ball.mesh = BallPreview.make_ball(ball_brand)
	add_child(ball)
	add_child(court_boundary)
	preload("res://scripts/ball_landing_marker.gd").attach(ball,match_marker)
	for i in players.size():
		var avatar := players[i]
		avatar.limit_live_turns(replay)
		avatar.watch_ball(ball)
		if six_on_six():
			avatar.fabric_interval=1./30.
			avatar.fabric_until_update=avatar.fabric_interval*float(i)/players.size()
	aim_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.31
	ring.outer_radius = 0.35
	aim_ring.mesh = ring
	var ring_style := StandardMaterial3D.new()
	ring_style.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_style.albedo_color = Color("62d9f0")
	aim_ring.material_override = ring_style
	add_child(aim_ring)
	player_label = Label3D.new()
	player_label.text = "YOU"
	player_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	player_label.font_size = 44
	player_label.outline_size = 12
	player_label.modulate = Color("86f2ff")
	player_label.pixel_size = 0.007
	player_label.no_depth_test = true
	player_label.visible=not spectator and not exhibition
	add_child(player_label)
	for index in players.size():
		var key := Label3D.new()
		key.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		key.font_size = 42
		key.outline_size = 13
		key.pixel_size = 0.0065
		key.no_depth_test = true
		key.modulate = Color("ffd278")
		add_child(key)
		key_labels.append(key)
		var animation_label := key.duplicate() as Label3D
		animation_label.modulate = Color("86f2ff")
		add_child(animation_label)
		animation_labels.append(animation_label)
	trajectory = ImmediateMesh.new()
	trajectory_node = MeshInstance3D.new()
	trajectory_node.mesh = trajectory
	trajectory_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trajectory_style.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trajectory_style.albedo_color = Color("62d9f0")
	add_child(trajectory_node)
	flight_guide.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flight_guide)
	flight_guide.hide()
	show_pass_trajectory=StorySession.game_options.get_value("match","pass_trajectory",true)
	forearm_audio=make_ball_audio(preload("res://assets/audio/pass_contact.wav"),-3.)
	touch_audio = make_ball_audio(CONTACT_SOUND,3.0)
	spike_audio = make_ball_audio(SPIKE_SOUND,2.0)
	floor_audio = make_ball_audio(preload("res://assets/audio/floor_impacts.tres"),1.5)
	wall_audio = make_ball_audio(preload("res://assets/audio/ball_floor.wav"),0.)
	wall_audio.pitch_scale=.78
	net_audio = Net.contact_sound()
	add_child(net_audio)
	if exhibition and not spectator:
		manual=preload("res://scripts/match_court_controls.gd").new()
		add_child(manual)
		manual.configure(self)
	if six_on_six(): build_six_lineups()
	if learn_from_demo or six_on_six(): reset_match()
	else: begin_point()

	indicators = PlayerRing.new()
	update_indicator_participants()
	if manual: indicators.match_meter=func(): return replay_meter if replay.active else manual.timing()
	indicators.match_action_ring=func():
		var state := replay_action_stamina if replay.active else action_stamina_state()
		var index := int(state.x)
		if index<0 or index>=players.size(): return {}
		return {"actor":players[index],"alpha":state.y,"fraction":state.z,
			"surname":replay_stamina_name if replay.active else stamina_name}
	indicators.match_role_rings=func():
		var states := replay_attack_block_stamina if replay.active else attack_block_stamina_state()
		var views: Array[Dictionary]=[]
		for index in states:
			var state: Dictionary=states[index]
			var timing:Dictionary=state.get("timing",{})
			# Keep the recorded action for replay and scoring. A receiver reads the toss.
			if not replay.active and not external_point_reset and not is_human(index) and index==server_index() and (phase==Phase.READY or flight_kind=="serve"):
				timing={}
			views.append({"actor":players[index],"alpha":state.alpha,"fraction":state.fraction,
				"surname":state.surname,"persistent":state.get("persistent",false),"timing":timing})
		return views
	add_child(indicators)

func update_indicator_participants() -> void:
	if not indicators: return
	if exhibition: indicators.participants=[human] if is_human(0) else []
	else: indicators.participants=players

func stop() -> void:
	if replay.active: toggle_replay()
	human.transform = saved_transform
	human.animator.callback_mode_process = saved_callback
	human.get_node("DirectionArrows").visible = saved_arrows
	queue_free()

func team(index: int) -> int:
	return 0 if index < team_size else 1

func count_for(side: int) -> int:
	return team_size if side == 0 else away_size

func first_on(side: int) -> int:
	return 0 if side == 0 else team_size

func slots_for(side: int) -> Array:
	return cached_team_slots[int(side!=0)]

func partner_of(index: int) -> int:
	var first := first_on(team(index))
	return first + (1 if index == first else 0)

func setter_skips_serve_receive(index:int) -> bool:
	if flight_kind!="serve" or not six_on_six() or team(index)!=receiving_team: return false
	return lineup_role(index)==0 or (not is_human(index) and hidden_from_serve(index))

func hidden_from_serve(index:int) -> bool:
	var side:=team(index)
	return six_on_six() and lineup_role(index)==3 and receive_marks.size()==2 and Formation.opposite_hidden(receive_marks[side],setter_zones[side])

func nearest_on_team(side: int, target: Vector3, exclude := -1, also_exclude := -1, receiving := false) -> int:
	var best := -1
	var best_cost := INF
	for index in slots_for(side):
		if index == exclude or index == also_exclude or (receiving and (setter_skips_serve_receive(index) or (flight_kind=="serve" and hidden_from_serve(index)))): continue
		var cost := players[index].global_position.distance_squared_to(target)
		if blocks.has(index) or recoveries.has(index): cost += 2.0
		if cost < best_cost:
			best = index
			best_cost = cost
	return best

func setter_for_pass(passer: int) -> int:
	if count_for(team(passer)) == 2: return partner_of(passer)
	if rally_setter >= 0 and team(rally_setter) == team(passer) and rally_setter != passer:
		return rally_setter
	return choose_setter(team(passer),passer)

func choose_setter(side:int,passer:int) -> int:
	if warmup_setter>=0 and team(warmup_setter)==side and warmup_setter!=passer:
		return warmup_setter
	if six_on_six() and lineup_roles.size()==2:
		for slot in count_for(side):
			var i:=first_on(side)+slot
			if lineup_role(passer)==0:
				if active_identities.get(i,-1)==6: return i
			elif lineup_role(i)==0: return i
	return nearest_on_team(side,path_point(arrival(1.92)),passer)

# Team-local +X is the left pin. A back-row outside starts the pipe behind the attack line.
func back_row_setter(index:int) -> bool:
	if index==warmup_hitter: return false
	return six_on_six() and lineup_role(index)==0 and setter_zones[team(index)] in [1,6,5]

func excluded_from_attack(index:int) -> bool:
	if index==warmup_hitter: return false
	return back_row_setter(index) or (six_on_six() and active_identities.get(index,-1)==6)

func is_back_row_opposite(index: int) -> bool:
	if index==warmup_hitter: return false
	return six_on_six() and lineup_role(index)==3 and Formation.zone(3,setter_zones[team(index)]) in [1,5,6]

func switches_setter_one_pins(side:int) -> bool:
	# The team that served this point exchanges pins. Possession changes do not change that assignment.
	return side==service_team

func attack_route_for(index:int,preview_rotation:=0) -> String:
	if index==warmup_hitter and not warmup_route.is_empty(): return warmup_route
	var side:=team(index)
	var rotation:=setter_zones[side] if preview_rotation==0 else preview_rotation
	return Formation.attack_route(lineup_role(index),rotation,switches_setter_one_pins(side))

func attack_lane_for(index: int, preview_rotation := 0) -> Vector3:
	if not sharing_position_reads or preview_rotation!=0: return resolve_attack_lane(index,preview_rotation)
	if not position_lanes.has(index): position_lanes[index]=resolve_attack_lane(index,0)
	return position_lanes[index]

func resolve_attack_lane(index:int, preview_rotation:int) -> Vector3:
	if index==warmup_hitter and not warmup_route.is_empty():
		match warmup_route:
			"left": return Vector3(CourtDimensions.HALF_WIDTH-.75,.065,3.28)
			"right": return Vector3(-CourtDimensions.HALF_WIDTH+.75,.065,3.20)
			"middle": return Vector3(0.,.065,3.30)
	if preview_rotation==0 and team(index)==0 and manual_play_routes():
		return manual_play_lane(index,manual.forecast_set_origin())
	var stock:=stock_attack_lane(index,preview_rotation)
	if team(index)==1 and not opponent_pattern.is_empty() and stock.is_finite() and not is_back_row_opposite(index):
		var idx:=opponent_route_slot(attack_route_for(index,preview_rotation))
		if idx>=0: stock.x=HitterLocations.target_x(idx,opponent_pattern[idx].x,-1.5)
	if preview_rotation==0 and manual and index==0 and not manual.requested_locations.is_empty():
		return manual.requested_pin(stock,attack_route_for(index),manual.Playbook.DefaultOrigin.x)
	return stock

const BACK_ROW_STAGE_Z := Net.NET_Z-5.25

func back_row_contact_z(index:int, c_ball:bool) -> float:
	# Keep the runway independent of the lead. Use the same trained lift as the approach.
	var actor:=players[index]
	var lift:float=actor.stamina.jump_height(jump_inches(index,attack_vertical,"Attack jump")*.0254)
	var skill:=clampf(actor.effective_rating("Attack jump")*.01,0.,1.)
	var carry:=lerpf(.40,.92,skill)*clampf(sqrt(maxf(0.,lift)/.90),.65,1.12)
	return Net.NET_Z-3.+carry+(.18 if c_ball else .0)

func stock_attack_lane(index: int, preview_rotation := 0) -> Vector3:
	# Manual targets and playbook previews can ask for the same player's
	# stamina-dependent back-row lead several times during positioning.
	if not sharing_position_reads or preview_rotation!=0: return resolve_stock_lane(index,preview_rotation)
	if not position_stock_lanes.has(index): position_stock_lanes[index]=resolve_stock_lane(index,0)
	return position_stock_lanes[index]

func resolve_stock_lane(index:int,preview_rotation:int) -> Vector3:
	var role:=lineup_role(index)
	var rotation:=setter_zones[team(index)] if preview_rotation==0 else preview_rotation
	match attack_route_for(index,rotation):
		"left": return Vector3(CourtDimensions.HALF_WIDTH-.75,ZONE_FOUR.y,ZONE_FOUR.z)
		"right":
			if Formation.zone(role,rotation) in [2,3,4]: return Vector3(-CourtDimensions.HALF_WIDTH+.75,.065,3.20)
			if role==3: return Vector3(-CourtDimensions.HALF_WIDTH+.85,.065,back_row_contact_z(index,true))
		"pipe": return Vector3(pipe_gap[team(index)],.065,back_row_contact_z(index,false))
		"middle": return Vector3(1.30 if middle_31[team(index)] else 0.,.065,3.30)
	return Vector3.INF

func manual_play_routes() -> bool:
	if warmup_control: return false
	if not manual or not manual.playbook_enabled(): return false
	if phase==Phase.READY: return service_team==1
	return phase==Phase.LIVE and receiving_team==0 and (flight_kind in ["serve","free"] or (flight_kind=="pass" and rally_setter==0))

func manual_play_hitter(route: String) -> int:
	for i in slots_for(0):
		if i==0 or excluded_from_attack(i) or interrupted_hitters.has(i): continue
		if attack_route_for(i)==route and stock_attack_lane(i).is_finite(): return i
	return -1

func manual_play_lane(hitter: int, point: Vector3) -> Vector3:
	var route:=attack_route_for(hitter)
	var pin:Vector3=manual.Playbook.lane(route,stock_attack_lane(hitter),point,manual.play_choice,is_back_row_opposite(hitter))
	var slot:int=manual.Playbook.Routes.find(route)
	if slot>=0 and manual.play_choice==0 and manual.Playbook.in_system(point) and pin.is_finite():
		pin.x=manual.shifted_lane(slot,pin.x)
	return manual.requested_pin(pin,route,point.x) if hitter==0 else pin

func inside_pin(hitter:int,lane:Vector3) -> bool:
	return team(hitter)==0 and manual!=null and manual.playbook_enabled() and not is_back_row_opposite(hitter) and absf(lane.x)<=3.5 and attack_route_for(hitter) in ["left","right"]

func manual_play_trajectory(hitter: int, point: Vector3, forecasting:=false) -> Dictionary:
	var route := attack_route_for(hitter)
	var pin := manual_play_lane(hitter,point)
	var actor := players[hitter]
	var standing := maxf(1.75,Player.Profile.attack_standing_reach(actor.attributes)-.14)
	var jump: float = actor.stamina.jump_height(playable_attack_jump(hitter))
	var extra := maxf(0.,standing+jump*Jump.COURT_VERTICAL_SCALE-3.78)
	var reach := Attack.set_contact_band(standing+jump*.91+.40*extra,extra)
	var back := is_back_row_opposite(hitter)
	var rise: float=attackers[0].jump.flight_duration(jump,true)
	var approach := pin_approach_time(hitter,pin,rise) if route!="middle" and not forecasting else .0
	var live := phase==Phase.LIVE and flight_kind=="pass"
	var quick := route=="middle" and middle_showing_quick(0)
	var tempo: int=manual.Playbook.tempo(route,point,manual.play_choice,quick,live and approach>.82,back)
	var slot:int=manual.Playbook.Routes.find(route)
	if manual.play_choice==0 and slot>=0 and manual.Playbook.in_system(point):
		tempo=manual.base_tempos[slot]
	if manual.height_requested and is_human(hitter): tempo=manual.requested_tempo
	var apex := six_set_apex(point.y,reach,tempo)
	if route!="middle":
		var span := (pin-point).slide(Vector3.UP).length()
		var ready := approach if live and not forecasting else (.78 if back else .47)
		# A compact inside approach starts during the pass. Do not buy a
		# second full sideline approach with extra height on a quick call.
		if tempo<=1 and inside_pin(hitter,pin) and manual.Playbook.in_system(point):
			ready=minf(ready,.72 if tempo==0 else .90)
		var minimum := maxf(ready+.035,span/(11.2 if tempo==0 else 8.1))
		apex=Attack.apex_for_contact_time(point.y,apex,reach,minimum)
	var contact := Attack.set_contact_band(reach,extra,apex)
	var duration := Attack.set_flight_time(point.y,apex,contact)
	if route in ["left","right"] and not back and tempo==0 and manual.Playbook.in_system(point):
		# A shoot meets the hand shortly after the apex. Keep the same contact
		# height and respect the cross-court speed limit.
		var span:float=(pin-point).slide(Vector3.UP).length()
		var rise_time:=sqrt(2.*maxf(0.,contact-point.y)/Flight.GRAVITY)
		var run_in:=smoothstep(1.35,2.45,(actor.position-pin).slide(Vector3.UP).length())
		duration=maxf(maxf(.63+.09*run_in,rise_time+.10),span/11.2)
		var vy:float=(contact-point.y)/duration+.5*Flight.GRAVITY*duration
		apex=point.y+maxf(0.,vy)**2/(2.*Flight.GRAVITY)
	pin.y=contact
	return {"route":route,"pin":pin,"apex":apex,"tempo":tempo,"time":duration,"rise":rise}

func release_manual_play(hitter: int, point: Vector3, world_point: Vector3, airborne: bool, carry: Vector3) -> void:
	var plan := manual_play_trajectory(hitter,point)
	var target: Vector3=plan.pin
	var seconds: float=plan.time
	var quick := {}
	if plan.route=="middle" and plan.tempo==0:
		# Time a moving quick to the runner's existing jump before trying a fixed apex.
		if quick_flight[0]==flight_number and set_jumps[hitter].active:
			quick=airborne_quick_feed(hitter,point,0,true)
		if quick.is_empty(): quick=planned_quick_contact(hitter,point,plan.apex)
	if not quick.is_empty():
		target=quick.target
		seconds=quick.time
	else:
		var quality := clampf(absf(manual.feedback.get("offset",0.))/.21,0.,1.)
		var incoming := velocity+Vector3.DOWN*Flight.GRAVITY*elapsed
		var skill:float=human.effective_rating("Hand setting")
		var error := Bump.Accuracy.sample_set_offset(Bump.Accuracy.spread(quality,incoming.length(),spin,skill,true))
		var reachable: Vector3=human.reachable_set(point,target+error.slide(Vector3.UP),airborne,carry,seconds)
		target.x=reachable.x
		target.z=reachable.z
	var motion := (target-point)/maxf(.04,seconds)+Vector3.UP*.5*Flight.GRAVITY*seconds
	actual_tempo=plan.tempo
	last_set_apex=point.y+maxf(0.,motion.y)**2/(2.*Flight.GRAVITY)
	last_called_set_x[0]=target.x
	set_decision="%s · %s · Tempo %d"%[manual.Playbook.Names[manual.play_choice],plan.route.capitalize(),plan.tempo]
	attack_decision=""
	trace.write("manual_play_release",match_clock,{"play":manual.play_choice,"route":plan.route,"tempo":plan.tempo,
		"hitter":hitter,"target":target,"arrival_seconds":seconds,"horizontal_kmh":motion.slide(Vector3.UP).length()*3.6},true)
	launch(world_point,frames[0].global_basis*motion,"set",0,1.,hitter,frames[0].to_global(target),
		Vector3.INF,Vector3.INF,false,false,seconds)
	if not set_review.is_empty() and quick.is_empty():
		set_review.error=(target-Vector3(plan.pin)).slide(Vector3.UP).length()
	replay.release_data=replay.set_plan(self,hitter,point,plan)
	replay.release_data.merge({"sent":frames[0].to_global(target),"seconds":seconds,
		"angle":rad_to_deg(atan2(motion.y,motion.slide(Vector3.UP).length())),"apex":last_set_apex,
		"quick":not quick.is_empty()})

func front_middle(side:int) -> int:
	if sharing_position_reads and position_middles[side]!=-2: return position_middles[side]
	if not six_on_six(): return -1
	var roles:=lineup_roles[side]
	var middle:=2 if Formation.zone(2,setter_zones[side]) in [2,3,4] else 5
	var slot:=roles.find(middle)
	var index:=first_on(side)+slot if slot>=0 else -1
	if sharing_position_reads: position_middles[side]=index
	return index

func middle_showing_quick(side:int) -> bool:
	var i:=front_middle(side)
	if forecasting_set: return i>=0 and set_jumps[i].active and quick_flight[side]==flight_number
	return i>=0 and players[i].position.y>PLAYER_GROUND_Y+.075 and (quick_flight[side]==flight_number or is_human(i))

const MIDDLE_SET_DEPTH := preload("res://scripts/setter_playbook.gd").SYSTEM_DEPTH
var middle_phase:="Waiting"
var middle_phase_flight:=-1
var middle_goal:=Vector3.INF

func manual_release_in() -> float:
	if is_finite(manual.set_met):
		return maxf(0.,manual.set_met+2.*manual.Hands.gather_seconds()-elapsed)
	var touch:float=arrival(2.4 if manual.set_jump else human.height_cm*.0108)
	return maxf(0.,touch-elapsed+2.*manual.Hands.gather_seconds())

# A pass has one projected release. Each supporting runner can reuse a
# short-lived estimate, but the release countdown and movement stay at 60 Hz.
var route_reads := {}
var release_tick := -1
# A defender facing a routine pass can reuse the previous shoulder direction.
# Keep current positions, movement limits and footwork at simulation frequency.
var defense_look: Array[Vector3]=[]
var defense_look_ticks:=PackedInt32Array()
func coverage_facing(index:int) -> Vector3:
	if flight_kind!="pass" or elapsed+.35>=duration:
		return toward_incoming(index,players[index].global_position)
	if defense_look.size()!=players.size():
		defense_look.resize(players.size())
		defense_look_ticks.resize(players.size())
		defense_look_ticks.fill(-1)
	if defense_look_ticks[index]<0 or (live_step_index+index)%4==0 or live_step_index-defense_look_ticks[index]>=4:
		defense_look[index]=toward_incoming(index,players[index].global_position)
		defense_look_ticks[index]=live_step_index
	return defense_look[index]

var release_meet := Vector3.ZERO
var release_in := 0.
var release_called := false
var release_setter := -1

func read_release(side:int,called:bool) -> void:
	if sharing_position_reads and release_tick==live_step_index and release_called==called and rally_setter==release_setter: return
	release_tick=live_step_index if sharing_position_reads else -1
	release_called=called
	release_setter=rally_setter
	if called:
		release_meet=manual.forecast_set_origin()
		release_in=manual_release_in()
	else:
		var cue:=next_touch_cue if is_finite(next_touch_cue) else arrival(hand_contact_height(2))
		release_meet=frames[side].to_local(path_point(cue))
		release_in=maxf(0.,cue-elapsed+platforms[rally_setter].hand_release_delay())

# Plan every available route, not just the currently selected receiver. The
# release solver can still adjust for execution error and late changes.
func stage_called_hitter(hitter:int,lane:Vector3,delta:float) -> bool:
	if flight_kind!="pass" or not six_on_six() or not lane.is_finite(): return false
	var side:=team(hitter)
	var called:=side==0 and manual_play_routes()
	var route:=attack_route_for(hitter)
	if not called and (side!=1 or rally_setter<0 or opponent_pattern.is_empty() or opponent_route_slot(route)<0): return false
	if is_human(hitter) or hitter==rally_setter or excluded_from_attack(hitter) or route=="": return false
	if owns_action(hitter) or recoveries.has(hitter) or interrupted_hitters.has(hitter) or yielding.has(hitter): return true
	var actor:=players[hitter]
	read_release(side,called)
	var meet:=release_meet
	var release:=release_in
	if called:
		if not manual.Playbook.in_system(meet): return false
	elif absf(meet.z-Net.NET_Z)>MIDDLE_SET_DEPTH: return false
	var flight:float
	var rise:float
	var tempo:int
	var revision:int=manual.play_revision if called else opponent_pattern[opponent_route_slot(route)].y
	var jump_call:bool=called and manual.set_jump
	var read:Dictionary=route_reads.get(hitter,{})
	# Refresh every third tick during early staging. Inputs and changes of
	# contact point take effect immediately, as does the final 350 ms.
	var reusable:=release>.35 and route!="middle" and sharing_position_reads and hitter!=rally_hitter
	if (reusable and not read.is_empty() and live_step_index<read.until_tick
			and read.meet==meet and read.revision==revision and read.jump==jump_call
			and read.target==lane and read.called==called and read.setter==rally_setter):
		rise=read.rise
		flight=read.flight
		tempo=read.tempo
		lane=read.lane
	else:
		var original_lane:=lane
		if called:
			var plan:=manual_play_trajectory(hitter,meet,true)
			flight=plan.time
			rise=plan.rise
			tempo=plan.tempo
			lane=human.reachable_set(meet,plan.pin,manual.set_jump,Vector3.ZERO,flight)
		else:
			tempo=revision
			var lift:float=actor.stamina.jump_height(playable_attack_jump(hitter))
			rise=attackers[side].jump.flight_duration(lift,true)
			var reach:=Attack.set_contact_band(Player.Profile.attack_standing_reach(actor.attributes)-.14+lift*.91,0.)
			flight=Attack.set_flight_time(meet.y,six_set_apex(meet.y,reach,tempo),reach)
		if reusable:
			route_reads[hitter]={
				"until_tick":live_step_index+3,"meet":meet,"revision":revision,"jump":jump_call,
				"target":original_lane,"called":called,"setter":rally_setter,
				"rise":rise,"flight":flight,"tempo":tempo,"lane":lane
			}
	var back:=is_back_row_opposite(hitter) or route=="pipe"
	var stage:=pin_staging(hitter,lane,tempo<=1)
	if called and route=="middle":
		# A wide middle still enters from the setter side, never from the antenna.
		stage=lane-Vector3(signf(lane.x-manual.forecast_set_origin().x)*.42,0.,.64)
	elif called and is_back_row_opposite(hitter) and absf(lane.x)<=3.5:
		stage.x=lane.x+signf(lane.x)*.45
		stage.z=BACK_ROW_STAGE_Z
	var plant:=Vector3(lane.x,PLAYER_GROUND_Y,lane.z-.38)
	if back: plant.z=minf(plant.z,Net.NET_Z-3.18)
	var runway:=(stage-plant).slide(Vector3.UP)
	# Budget the last two steps and ascent before allocating time to run.
	var spare:=maxf(0.,release+flight-rise*.46-.22)
	var pace:=CPU_SPRINT_SPEED*lerpf(.76,1.,clampf(actor.effective_rating("Speed")*.01,0.,1.))
	var room:=.78+spare*pace*.66
	# Close the last part of a quick route during the pass. Keep the diagonal
	# and enough runway for a forward takeoff instead of running under the set.
	if called and tempo==0 and route in ["left","right"] and not back:
		room=minf(room,1.48+minf(.8,release*pace*.45))
	stage=plant+runway.limit_length(room)
	if back: stage.z=minf(stage.z,Net.NET_Z-3.18)
	var gap:=(stage-actor.position).slide(Vector3.UP)
	var speed:=clampf(gap.length()/maxf(.10,release-.16),2.8,minf(6.2,pace))
	move_cpu_to_approach(hitter,stage,delta,speed)
	return true

func run_called_middle(delta:float) -> void:
	var h:=front_middle(0)
	var meet:Vector3=manual.forecast_set_origin()
	middle_phase_flight=flight_number
	middle_goal=Vector3.INF
	var inside:bool=manual.Playbook.in_system(meet)
	setter_can_run_middle[0]=inside and active_identities.get(rally_setter,-1)!=6
	if h<0 or excluded_from_attack(h) or is_human(h) or h==rally_setter:
		middle_phase="No eligible middle"
		return
	if interrupted_hitters.has(h):
		middle_phase="Route interrupted"
		return
	if quick_flight[0]==flight_number:
		middle_phase="Committed"
		middle_goal=middle_takeoff_goal
		return
	if recoveries.has(h) or owns_action(h):
		middle_phase="Recovering"
		return
	var lane:=middle_set_lane(0,meet)
	if not lane.is_finite():
		middle_phase="No lane"
		return
	middle_goal=lane
	if yielding.has(h):
		middle_phase="Clearing setter"
		return
	if not inside:
		middle_phase="High fallback"
		stage_grounded_middle(h,delta,meet)
		return
	if planned_middle_tempo(0)==0:
		var cue:=next_touch_cue if is_finite(next_touch_cue) else arrival(hand_contact_height(2))
		prepare_planned_middle_zero(h,meet,lane,cue-elapsed,INF,delta)
		if quick_flight[0]==flight_number:
			middle_takeoff_goal=lane
			middle_phase="Committed"
			return
	else:
		if not stage_called_hitter(h,lane,delta): stage_grounded_middle(h,delta,meet)
	var gap:=(players[h].position-lane).slide(Vector3.UP).length()
	middle_phase="In position" if gap<1.05 else "Approaching"

var middle_takeoff_goal:=Vector3.INF
var grounded_middle_run_in: Array[int] = [-1,-1]

func middle_set_lane(side:int,meet:Vector3) -> Vector3:
	if side==0 and manual and front_middle(0)==0 and manual.requested_locations.has("middle"):
		return manual.requested_pin(stock_attack_lane(0),"middle",meet.x)
	if side==0 and manual_play_routes():
		var hitter := front_middle(0)
		if hitter>=0: return manual_play_lane(hitter,meet)
	var target:=setter_relative_quick(meet,middle_31[side])
	if side==1 and not opponent_pattern.is_empty():
		target.x=HitterLocations.target_x(1,opponent_pattern[1].x,meet.x)
	return target

func planned_middle_tempo(side:int) -> int:
	if warmup_hitter>=0:
		return 0 if warmup_hitter==front_middle(side) else -1
	if side==0 and manual_play_routes():
		if not manual.Playbook.in_system(manual.forecast_set_origin()): return -1
		return manual.base_tempos[1] if manual.play_choice==0 else 0
	if side==1 and not opponent_pattern.is_empty() and setter_can_run_middle[side]: return opponent_pattern[1].y
	return 0 if announced_service_side==side and use_service_play(side) and setter_can_run_middle[side] else -1

func planned_middle_peak(_side:int,_tempo:int) -> float:
	return INF

func prepare_middle_quick(side:int,delta:float) -> void:
	if (not setter_can_run_middle[side] and planned_middle_tempo(side) not in [0,1]) or quick_flight[side]==flight_number: return
	# Higher middle sets need a fresh approach after release.
	if side==0 and manual_play_routes() and manual.play_choice==0 and planned_middle_tempo(side)>0: return
	var i:=front_middle(side)
	if i<0 or yielding.has(i) or interrupted_hitters.has(i) or is_human(i) or i==rally_setter or owns_action(i) or recoveries.has(i): return
	var actor:=players[i]
	var cue:=next_touch_cue if is_finite(next_touch_cue) else arrival(hand_contact_height(2))
	var remaining:=cue-elapsed
	var meet:=frames[side].to_local(path_point(cue))
	var lane := middle_set_lane(side,meet)
	var plant := middle_runway_start(meet,lane,lane-Vector3.BACK*1.65)
	if side==1 and not opponent_pattern.is_empty() and remaining>.79:
		plant=HitterLocations.angled_start(lane,plant,opponent_entry_angles[1])
	var gap := (plant-actor.position).slide(Vector3.UP).length()
	var separation := (meet-actor.position).slide(Vector3.UP).length()
	var peak := planned_middle_peak(side,0)
	if planned_middle_tempo(side)==0:
		prepare_planned_middle_zero(i,meet,lane,remaining,peak,delta)
		return
	if remaining>.79 or (remaining>.41 and (gap>.80 or separation<MIDDLE_RUNWAY_DISTANCE)):
		move_cpu_to_approach(i,plant,delta,6.4)
		return
	if remaining<-.05 or separation<MIDDLE_RUNWAY_DISTANCE: return
	var height:=minf(jump_inches(i,attack_vertical,"Attack jump")*.0254,Attack.maximum_attack_lift(actor)/Jump.COURT_VERTICAL_SCALE)
	# Set jump intent before the plant. Longer runways and higher feeds use more of the athlete's reach.
	var runway_load := smoothstep(1.85,2.65,separation)
	var feed_load := smoothstep(2.55,3.12,meet.y)
	height*=lerpf(.90,1.,maxf(runway_load,feed_load))
	var steps:=3 if remaining>.34 else 2
	var lead:=.19 if steps==3 else 0.
	begin_middle_plant(i,lane,height,steps,clampf(remaining-lead-.18,.08,.36))

func prepare_planned_middle_zero(hitter:int,meet:Vector3,lane:Vector3,remaining:float,peak:float,delta:float) -> void:
	var actor := players[hitter]
	var height := minf(jump_inches(hitter,attack_vertical,"Attack jump")*.0254,Attack.maximum_attack_lift(actor)/Jump.COURT_VERTICAL_SCALE)
	var apex := maxf(peak if is_finite(peak) else meet.y+.24,meet.y+.18)
	var standing := maxf(1.75,Player.Profile.attack_standing_reach(actor.attributes)-.14)
	var effectiveness: float = actor.stamina.jump_effectiveness(height)
	var reach := standing+height*effectiveness*.91
	var extra := maxf(0.,standing+height*Jump.COURT_VERTICAL_SCALE-3.78)
	var contact := Attack.set_contact_band(reach+.40*extra,extra,apex)
	var flight := Attack.set_flight_time(meet.y,apex,contact)
	var palm_height := minf(standing,float(actor.height_cm)*.011)
	var transition_custom: bool = transition_possession[team(hitter)] and is_finite(peak)
	if transition_custom:
		# The setter can release below the forecast jump-set height. Size the takeoff for the chosen low peak.
		palm_height=float(actor.height_cm)*.0107
		contact=minf(contact,peak-.06)
	var minimum_jump := height*(.54 if transition_custom else .82)
	var jump_height := clampf((contact-palm_height-PLAYER_GROUND_Y)/(Jump.COURT_VERTICAL_SCALE*effectiveness),minimum_jump,height)
	var rise:float=set_jumps[hitter].flight_duration(jump_height*effectiveness,true)*.52
	var until_liftoff := remaining+flight-rise
	if rally_setter>=0 and cpu_choice==rally_setter and cpu_technique>0:
		# The hands meet the incoming pass before the set is released.
		var setting := platforms[rally_setter]
		var until_touch: float = setting.touch_time-elapsed if is_finite(setting.touch_time) else remaining
		until_liftoff=until_touch+setting.hand_release_delay()+flight-rise
	# A widened quick travels while the middle is airborne. Account for
	# hand dwell and the same speed ceiling used by the release solver.
	if team(hitter)==0 and manual_play_routes():
		var span:float=(lane-meet).slide(Vector3.UP).length()
		if span>1.5:
			var release_in:=manual_release_in()
			var transit:=span/manual_quick_speed()
			# Meet slightly after peak (52% rise plus 9% of that rise for the drive).
			until_liftoff=maxf(until_liftoff,release_in+transit-rise*1.09)
	if remaining<-.04 or flight>.60 or until_liftoff>.32 or (lane-actor.position).slide(Vector3.UP).length()>2.15:
		stage_grounded_middle(hitter,delta,meet)
		return
	begin_middle_plant(hitter,lane,jump_height,2,clampf(until_liftoff,.09,.25))

func begin_middle_plant(hitter:int,lane:Vector3,height:float,steps:int,load_time:float) -> void:
	var side:=team(hitter)
	var actor:=players[hitter]
	var jump:=set_jumps[hitter]
	# The shoulder needs room behind the set at the top of the approach.
	jump.front_limit=minf(3.25 if planned_middle_tempo(side)==0 else 3.45,lane.z+.15)
	jump.attack_arm_lift=true
	var heading:=(lane-actor.position).slide(Vector3.UP).normalized()
	jump.begin(actor,Vector2(-heading.x,heading.z),lane,load_time,height,steps,false,.80,false,.38)
	jump.attack_plant_depth=attackers[side].ATTACK_PLANT_DEPTH
	var plant=quick_plant[side]
	plant.setter=players[hitter]
	plant.jump=jump
	plant.bind_plant_tracks(players[hitter])
	plant.plant_arm_lift_started=false
	plant.camp_swing.begin_plant_frame(false)
	plant.camp_swing.last_shoulder_time=-1.
	plant.camp_swing.reach_assist=Vector3.ZERO
	jump.release()
	quick_actor[side]=hitter
	quick_lanes[side]=lane
	quick_flight[side]=flight_number

# A controlled defender reads the CPU setter before release. The setter really
# commits to this hitter, so the marker shows a decision instead of a guess.
var set_read:={}
var next_set_read:=0.
var set_read_marker:Node3D
var forecasting_set:=false
var forecast_lead:=0.

func update_set_read() -> void:
	if not six_on_six() or not is_human(0) or phase!=Phase.LIVE or external_point_reset or warmup_control:
		set_read={}
		return
	if not set_read.is_empty() and set_read.flight!=flight_number:
		# Follow the hitter through the set, then clear on the next contact.
		if flight_kind=="set" and team(last_player)==1 and flight_number==int(set_read.flight)+1:
			if not set_read.has("released") and expected_hitter>=0:
				set_read.released=true
				set_read.hitter=expected_hitter
				set_read.x=attackers[1].rally_set_target.x
			return
		set_read={}
		next_set_read=0.
	if not set_read.is_empty() or flight_kind!="pass" or possession_team!=1 or touches!=1 or rally_setter<0 or team(rally_setter)!=1: return
	var cue:=next_touch_cue if is_finite(next_touch_cue) else arrival(hand_contact_height(cpu_technique if cpu_choice==rally_setter else 1))
	if cue-elapsed>Player.Profile.set_read_lead(volleyball_iq(0)*100.): return
	# Weighing every hitter is not free. Retry an undecided read 20 times a second.
	if match_clock<next_set_read: return
	next_set_read=match_clock+.05
	var point:=frames[1].to_local(path_point(cue))
	var hitter:=-1
	if (cpu_dump and cpu_choice==rally_setter) or (cpu_second_spike and attackers[1].enabled):
		hitter=rally_setter
	else:
		forecasting_set=true
		forecast_lead=cue-elapsed
		hitter=forecast_set_hitter(rally_setter,point)
		forecasting_set=false
	if hitter<0: return
	# A quick depends on the runner's jump, which only settles late in the pass.
	# Hold the read until then instead of showing a guess.
	if hitter==front_middle(1) and cue-elapsed>.25: return
	var x:=point.x if hitter==rally_setter else (middle_set_lane(1,point).x if hitter==front_middle(1) else delivery_lane(rally_setter,hitter,point).x)
	set_read={"flight":flight_number,"setter":rally_setter,"hitter":hitter,"x":x,"lead":cue-elapsed}
	trace.write("set_read",match_clock,set_read)
	set_read.path=set_read_path(hitter,point,x)

func forecast_set_hitter(setter:int,point:Vector3) -> int:
	if active_identities.get(setter,-1)==6: return libero_outlet(setter)
	return int(rate_set_options(setter,point,cpu_technique==0).get("hitter",-1))

func committed_hitter(setter:int) -> int:
	if set_read.is_empty() or set_read.flight!=flight_number or set_read.setter!=setter or set_read.hitter==setter: return -1
	return set_read.hitter

func show_set_read() -> void:
	# The sketch belongs to the pass. It fades as the real set leaves the hands.
	var shown:bool=not set_read.is_empty() and set_read.flight==flight_number and phase==Phase.LIVE
	if replay.active or spectator:
		if set_read_marker: set_read_marker.hide()
		return
	if not shown and not set_read_marker: return
	if not set_read_marker:
		set_read_marker=preload("res://scripts/set_read_marker.gd").new()
		add_child(set_read_marker)
	if shown: set_read_marker.draw_path(set_read.path,flight_number)
	set_read_marker.fade(shown,get_process_delta_time())

# The setter picks the exact height at contact, so this uses the usual one for the route.
func set_read_path(hitter:int,point:Vector3,x:float) -> PackedVector3Array:
	var goal:=Vector3(x,Flight.FLOOR,Net.NET_Z+2.2)
	var apex:=maxf(point.y,Net.NET_TOP)+.35
	if hitter!=rally_setter:
		var middle:=hitter==front_middle(1)
		goal=middle_set_lane(1,point) if middle else delivery_lane(rally_setter,hitter,point)
		var driver:=attackers[1]
		var tempo:=0 if middle else (1 if attack_route_for(hitter)=="pipe" else (3 if needs_high_pin_outlet(point) else 2))
		apex=maxf(point.y+.18,six_set_apex(point.y,driver.set_contact_height(),tempo)+.55) # Releases average this much above the stock height.
		goal.y=minf(driver.set_contact_height(apex),apex-.02)
	var rise:=sqrt(2.*Flight.GRAVITY*(apex-point.y))
	var time:=(rise+sqrt(2.*Flight.GRAVITY*(apex-goal.y)))/Flight.GRAVITY
	var result:=PackedVector3Array()
	for i in 33:
		var t:=time*i/32.
		var at:=point.lerp(goal,i/32.)
		at.y=point.y+rise*t-.5*Flight.GRAVITY*t*t
		result.append(frames[1].to_global(at))
	return result

func choose_at_set_contact(setter:int,point:Vector3,pins_only:=false) -> void:
	var side:=team(setter)
	if active_identities.get(setter,-1)==6:
		rally_hitter=libero_outlet(setter,committed_hitter(setter))
		return
	read_pipe(side,true)
	if rally_hitter>=0 and (team(rally_hitter)!=side or rally_hitter==setter or interrupted_hitters.has(rally_hitter) or excluded_from_attack(rally_hitter)):
		rally_hitter=-1
	if side==0 and called_this_pass and rally_hitter==0 and not interrupted_hitters.has(0): return
	var rate := rate_set_options(setter,point,pins_only)
	var committed:=committed_hitter(setter)
	if not rate.is_empty() and committed>=0 and rate.options.has(attack_route_for(committed)): rate.hitter=committed
	if not rate.is_empty():
		rally_hitter = rate.hitter
		setter_option_read = rate.options
		setter_candidate_details = rate.candidates
		setter_late_routes = rate.late
		setter_option_player = setter
		setter_option_flight = flight_number
		trace.write("setter_read",match_clock,rate)
		return
	setter_can_run_middle[side] = setter_can_run_middle[side] and point.z>=Net.NET_Z-MIDDLE_SET_DEPTH
	rally_hitter = -1
	rally_hitter = hitter_for_set(setter,false)

func attack_route_allowed(setter:int,hitter:int) -> bool:
	if warmup_hitter>=0: return hitter==warmup_hitter
	if six_on_six() and not external_point_reset and is_human(hitter) and not is_human(setter):
		# A request makes the human eligible even if the setter does not promise the ball.
		return set_call_used
	return true

func middle_running(side:int) -> bool:
	var middle:=front_middle(side)
	if middle<0 or interrupted_hitters.has(middle) or recoveries.has(middle) or yielding.has(middle): return false
	if is_human(middle): return middle_showing_quick(side)
	if forecasting_set: return setter_can_run_middle[side]
	return quick_actor[side]==middle and quick_flight[side]==flight_number and set_jumps[middle].active

func set_pattern_available(setter:int,hitter:int,point:Vector3) -> bool:
	if not six_on_six(): return true
	if hitter<0: return false
	var side := team(setter)
	match attack_route_for(hitter):
		"middle": return point.z>=Net.NET_Z-MIDDLE_SET_DEPTH
		"pipe": return point.z>=Net.NET_Z-MIDDLE_SET_DEPTH and setter!=front_middle(side) and middle_running(side)
	return true

# A deep CPU release cancels inside combinations. Score and deliver the same lane.
func deep_cpu_pin(setter:int,hitter:int,point:Vector3) -> bool:
	return point.z<Net.NET_Z-MIDDLE_SET_DEPTH and six_on_six() and not is_human(setter) and attack_route_for(hitter) in ["left","right"]

func delivery_lane(setter:int,hitter:int,point:Vector3) -> Vector3:
	return stock_attack_lane(hitter) if deep_cpu_pin(setter,hitter,point) else attack_lane_for(hitter)

# Estimate scoring opportunity from who can get to their lane and where the defense can close.
func secondary_set_route_allowed(setter:int,hitter:int) -> bool:
	if not six_on_six() or lineup_role(setter)==0 or active_identities.get(setter,-1)==6: return true
	if attack_route_for(hitter) not in ["left","right"]: return false
	var forward:=Bump.HandPose.zone_four_facing(players[setter].position,ZONE_FOUR)
	return (attack_lane_for(hitter)-players[setter].position).slide(Vector3.UP).dot(forward)>=0.

func can_set_to(setter: int, hitter: int, point: Vector3) -> bool:
	if hitter<0 or hitter==setter or team(hitter)!=team(setter): return false
	if not secondary_set_route_allowed(setter,hitter): return false
	if not attack_route_allowed(setter,hitter) or not set_pattern_available(setter,hitter,point): return false
	if excluded_from_attack(hitter) or interrupted_hitters.has(hitter) or blocks.has(hitter) or recoveries.has(hitter): return false
	var side := team(hitter)
	var tempo := planned_middle_tempo(side)
	var planned_quick := hitter==front_middle(side) and tempo in [0,1]
	var lane := middle_set_lane(side,point) if planned_quick else delivery_lane(setter,hitter,point)
	if planned_quick and transition_possession[side] and not is_human(hitter):
		if point.z>Net.NET_Z or Net.gap_squared(point)<Net.RADIUS*Net.RADIUS: return false
		if quick_actor[side]!=hitter or quick_flight[side]!=flight_number:
			var configured_peak := planned_middle_peak(side,tempo)
			var available_time := .74 if tempo==0 else .94
			if is_finite(configured_peak):
				var apex := maxf(point.y+.18,configured_peak)
				var actor := players[hitter]
				var standing := maxf(1.75,Player.Profile.attack_standing_reach(actor.attributes)-.14)
				var jump_height: float = actor.stamina.jump_height(playable_attack_jump(hitter))
				var extra := maxf(0.,standing+jump_height*Jump.COURT_VERTICAL_SCALE-3.78)
				var reach := Attack.set_contact_band(standing+jump_height*.91+.40*extra,extra,apex)
				available_time=Attack.set_flight_time(point.y,apex,reach)
			var gap := (lane-players[hitter].position).slide(Vector3.UP).length()
			if available_time<.40+maxf(0.,gap-1.75)/5.6: return false
	if not lane.is_finite(): return false
	if is_human(hitter): return true
	if set_jumps[hitter].active:
		var planned_plant := quick_actor[side]==hitter and quick_flight[side]==flight_number and planned_middle_tempo(side)==0
		return hitter==front_middle(side) and (planned_plant or not airborne_quick_feed(hitter,point,0).is_empty())
	return not owns_action(hitter,true) and (lane-players[hitter].position).slide(Vector3.UP).length()<5.75

func available_high_pin(setter:int,point:Vector3,airborne:bool,carry:Vector3) -> int:
	var side := team(setter)
	var best := -1
	var best_score := -INF
	for hitter:int in slots_for(side):
		if attack_route_for(hitter) not in ["left","right"] or not can_set_to(setter,hitter,point): continue
		var lane := delivery_lane(setter,hitter,point)
		var actor := players[hitter]
		var height:float=actor.stamina.jump_height(playable_attack_jump(hitter))
		var rise:float=attackers[side].jump.flight_duration(height,true)
		var ready := pin_approach_time(hitter,lane,rise)
		var seconds := maxf(1.55,ready+.12)
		if seconds>1.90: continue
		var reachable:Vector3=players[setter].reachable_set(point,lane,airborne,carry,seconds)
		if reachable.distance_to(lane)>.65: continue
		if deep_cpu_pin(setter,hitter,point) and attack_route_for(hitter)==preferred_deep_pin(side): return hitter
		var age := flight_number-int(last_set_to.get(hitter,flight_number-10))
		var score := 1.90-ready+.34*smoothstep(1.,10.,float(age))
		if score>best_score:
			best=hitter
			best_score=score
	return best
func available_pin_outlet(setter: int, point: Vector3, respect_timing := false) -> int:
	var side := team(setter)
	var best := -1
	var shortest := INF
	for hitter in slots_for(side):
		if attack_route_for(hitter) not in ["left","right"] or not can_set_to(setter,hitter,point): continue
		var lane := delivery_lane(setter,hitter,point)
		if respect_timing and not is_human(hitter) and pin_contact_window(setter,hitter,point,lane).slack<0.: continue
		if point.z<Net.NET_Z-MIDDLE_SET_DEPTH and attack_route_for(hitter)==preferred_deep_pin(side): return hitter
		var gap := (lane-players[hitter].position).slide(Vector3.UP).length_squared()
		if gap<shortest:
			best=hitter
			shortest=gap
	return best

func emergency_pin_target(setter: int, preferred: int, point: Vector3, airborne: bool, carry: Vector3) -> int:
	var actor := players[setter]
	var side := team(setter)
	var requested := delivery_lane(setter,preferred,point)
	var limited: Vector3=actor.reachable_set(point,requested,airborne,carry,1.35)
	if (requested-limited).slide(Vector3.UP).length()<=.65: return preferred
	var best := preferred
	var best_cost := INF
	for hitter in slots_for(side):
		if hitter==preferred or not can_set_to(setter,hitter,point): continue
		if attack_route_for(hitter) not in ["left","right"]: continue
		var lane := delivery_lane(setter,hitter,point)
		var reachable: Vector3=actor.reachable_set(point,lane,airborne,carry,1.35)
		if (lane-reachable).slide(Vector3.UP).length()>.65: continue
		var cost := (lane-players[hitter].position).slide(Vector3.UP).length()+.25*(lane-point).slide(Vector3.UP).length()
		if cost<best_cost:
			best=hitter
			best_cost=cost
	return best

func pin_contact_window(setter:int,hitter:int,point:Vector3,lane:Vector3) -> Dictionary:
	var actor := players[hitter]
	var c_ball := is_back_row_opposite(hitter)
	var jump_height:float=actor.stamina.jump_height(playable_attack_jump(hitter))
	var standing := maxf(1.75,Player.Profile.attack_standing_reach(actor.attributes)-.14)
	var extra := maxf(0.,standing+jump_height*Jump.COURT_VERTICAL_SCALE-3.78)
	var reach := Attack.set_contact_band(standing+jump_height*.91+.40*extra,extra)
	var emergency:bool=lineup_role(setter)!=0 or active_identities.get(setter,-1)==6
	var runway := (lane-actor.position).slide(Vector3.UP).length()
	# Check the quickest ordinary pin arc the setter may release in this situation.
	var quick:=pin_delay_reason(setter,hitter,point,lane).is_empty() and not needs_high_pin_outlet(point)
	var tempo := 1 if quick else (3 if needs_high_pin_outlet(point) else 2)
	if announced_service_side==team(hitter) and use_service_play(team(hitter)):
		tempo=3 if needs_high_pin_outlet(point) else 2
		quick=false
	var deep_pin := deep_cpu_pin(setter,hitter,point)
	if deep_pin: tempo=2
	var apex := maxf(point.y+.18,six_set_apex(point.y,reach,tempo))
	var full_rise:float=attackers[team(hitter)].jump.flight_duration(jump_height,true)
	var ready_time := pin_approach_time(hitter,lane,full_rise)
	var tube := tempo==2 and not emergency and not c_ball
	var flight_budget := fast_pin_flight_budget(runway,full_rise*.46,tempo) if quick else high_pin_flight_budget(lane.x,runway,.10 if active_identities.get(setter,-1)==6 else 0.)
	if c_ball:
		apex=maxf(apex,maxf(reach+1.65+.65*smoothstep(3.60,4.07,reach),point.y+1.45))
		flight_budget=maxf(flight_budget,minf(1.65,ready_time+.075))
		flight_budget=maxf(flight_budget,1.04+maxf(0.,actor.position.z-pin_staging(hitter,lane).z-.18)/3.55)
	elif not quick and lane.x>2.5 and actor.position.x>CourtDimensions.HALF_WIDTH-.05:
		flight_budget=maxf(flight_budget,zone_four_flight_time(lane.x-point.x))
	if tube:
		flight_budget=tube_pin_flight_budget(point,lane,ready_time)
		if deep_pin: flight_budget=maxf(flight_budget,ready_time+.06)
	elif not quick:
		flight_budget+=.24*smoothstep(3.60,4.07,reach)
		if diagonal_pin_entry(hitter,lane): flight_budget+=.29*smoothstep(5.1,6.45,absf(actor.position.x))
	apex=Attack.apex_for_contact_time(point.y,apex,reach,flight_budget)
	var arrival_time := Attack.set_flight_time(point.y,apex,reach)
	return {"arrival":arrival_time,"ready":ready_time,"slack":arrival_time-ready_time}

func pin_approach_time(hitter:int,lane:Vector3,full_rise:float) -> float:
	var actor := players[hitter]
	var c_ball := is_back_row_opposite(hitter)
	var plant := Vector3(lane.x,actor.position.y,minf(lane.z-.30,Net.NET_Z-3.18) if c_ball else lane.z-.30)
	var approach := plant-actor.position
	var direction := approach.normalized()
	var initial := Vector3(court_velocities.get(hitter,Vector3.ZERO)).dot(direction)
	var speed := CPU_SPRINT_SPEED*lerpf(.76,1.,clampf(actor.effective_rating("Speed")*.01,0.,1.))
	var distance := maxf(0.,approach.length()-(.60 if c_ball else 1.25))
	var run_time := approach_run_time(distance,initial,speed)
	var turn := .12*(1.-clampf(actor.basis.z.dot(direction),0.,1.)) if distance>.10 else 0.
	# A back-row takeoff needs time to organize the plant behind the line and reach forward.
	return run_time+turn+full_rise*.42+(.44 if c_ball else .28)

func volleyball_iq(index:int) -> float:
	var rating:float=players[index].attributes.get("Volleyball IQ",Player.Profile.DEFAULT_VOLLEYBALL_IQ)
	return clampf(rating*.01,0.,1.)

func defense_read_strength(index:int,confidence:float) -> float:
	var iq := volleyball_iq(index)
	return smoothstep(lerpf(.32,.12,iq),lerpf(1.05,.53,iq),confidence)*lerpf(.68,1.,smoothstep(0.,.80,iq))

func reads_play_incorrectly(index:int,setting:bool) -> bool:
	var iq := volleyball_iq(index)*100.
	# Read once per flight and athlete, independently of frame rate and random animation calls.
	var draw := float(posmod(hash([flight_number,index,int(setting)]),10000))*.0001
	return draw<Player.Profile.decision_error_rate(iq,setting)

func tactical_misread(index: int, kind: int) -> bool:
	if is_human(index): return false
	var draw := float(posmod(hash(Vector3i(flight_number,index,kind+2)),10000))*.0001
	var perk := .5 if Player.Profile.Perks.active(players[index].attributes,"Volleyball IQ") else 1.
	return draw<Player.Profile.tactical_error_rate(volleyball_iq(index)*100.,kind)*perk

func poise_multiplier(index: int) -> float:
	return Player.Profile.poise_pace(players[index].effective_rating("Confidence"),lost_point_runs[team(index)])
# Use the defensive assignment, including pin switches, rather than the roster label.
func player_block_matchup(side:int,point:Vector3) -> String:
	if side!=1 or external_point_reset or warmup_control or not is_human(0): return ""
	if point.z<Net.NET_Z-MIDDLE_SET_DEPTH or Formation.zone(lineup_role(0),setter_zones[0]) not in [2,3,4]: return ""
	if front_middle(0)==0: return "middle"
	# The opponent's left pin faces our negative-X blocker.
	return "left" if pin_coverage_roles(0,-1.).x==0 else "right"

func rate_set_options(setter: int, point: Vector3, pins_only := false) -> Dictionary:
	if not six_on_six(): return {}
	var side := team(setter)
	var matchup:=player_block_matchup(side,point)
	var middle := front_middle(side)
	var quick := false
	if not pins_only and setter_can_run_middle[side] and middle_showing_quick(side) and point.z>=Net.NET_Z-MIDDLE_SET_DEPTH:
		if is_human(middle):
			quick = true
		else:
			quick = not airborne_quick_feed(middle,point,0).is_empty()
	var grounded_middle:=false
	if not quick and not pins_only and middle>=0 and setter_can_run_middle[side] and not set_jumps[middle].active and point.z>=Net.NET_Z-MIDDLE_SET_DEPTH:
		var gap:float=(middle_set_lane(side,point)-players[middle].position).slide(Vector3.UP).length()
		grounded_middle=gap<=(4.6 if forecasting_set else 3.2) and can_set_to(setter,middle,point)
	var best := {}
	var best_score := -INF
	var scores := {}
	var reads := {}
	var late := {}
	var candidates := {}
	for i in slots_for(side):
		var lane := delivery_lane(setter,i,point)
		if not lane.is_finite(): continue
		var route := attack_route_for(i)
		var candidate := {"jersey":players[i].get_meta("school_jersey_number",i)}
		candidates[route]=candidate
		if pins_only and route not in ["left","right"]:
			candidate.reason="Requires a hand set"
			continue
		if not can_set_to(setter,i,point):
			candidate.reason="Unavailable"
			if not set_pattern_available(setter,i,point):
				candidate.reason="Contact too far off the net" if point.z<Net.NET_Z-MIDDLE_SET_DEPTH else "Middle not running"
			elif i==setter: candidate.reason="Taking second contact"
			elif recoveries.has(i): candidate.reason="Recovering from previous play"
			continue
		if route=="middle":
			if not quick and not grounded_middle:
				candidate.reason="Middle outside approach range"
				continue
			lane=middle_set_lane(side,point)
		if route=="pipe" and (point.z<Net.NET_Z-MIDDLE_SET_DEPTH or not pipe_runner_ready(i)):
			candidate.reason="Pass off net" if point.z<Net.NET_Z-MIDDLE_SET_DEPTH else "Pipe approach not ready"
			continue
		var actor := players[i]
		var travel := (lane-actor.position).slide(Vector3.UP).length()
		if route=="pipe": travel=pipe_run_distance(actor.position,lane)
		var pace: float = preload("res://scripts/swing_speed.gd").kmh(actor)
		var readiness := 1.-smoothstep(1.25,3.9,travel) if route!="middle" else 1.
		var ready_time := 0.
		if route in ["left","right"] and not is_human(i):
			var window := pin_contact_window(setter,i,point,lane)
			# The hitter keeps running for the rest of the pass.
			if forecasting_set: window.slack+=forecast_lead
			if window.slack<0.:
				late[route]=window
				candidate.reason="Late · needs %.2f s, has %.2f s"%[window.ready,window.arrival]
				continue
			ready_time=window.ready
			readiness=smoothstep(0.,.40,float(window.slack))
		var supply := (lane-point).slide(Vector3.UP).length()
		var closing := .18 if route=="middle" else clampf(supply/7.,.30,1.)
		var block_risk := 0.
		var deep_cross := Vector3(-signf(lane.x)*2.8,Flight.FLOOR,Net.NET_Z+6.8)
		var floor_gap := INF
		for defender in slots_for(1-side):
			var opponent := players[defender]
			var at := frames[side].to_local(opponent.global_position)
			var zone := Formation.zone(lineup_role(defender),setter_zones[1-side])
			if zone in [2,3,4]:
				var separation := absf(at.x-lane.x)
				var closing_reach: float = .6+closing*(3.+opponent.effective_rating("Blocking")*.024)
				if blocks.has(defender): closing_reach = .6
				block_risk += 1.-smoothstep(.35,closing_reach,separation)
			else:
				floor_gap = minf(floor_gap,(deep_cross-at).slide(Vector3.UP).length())
		var runway_score := .21*readiness
		var pace_score := .24*smoothstep(40.,115.,pace)
		var floor_score := .18*smoothstep(1.,4.,floor_gap)
		var block_cost := .12*minf(2.4,block_risk)
		var age := flight_number-int(last_set_to.get(i,flight_number-12))
		var variety := .045*smoothstep(2.,16.,float(age))
		var request_bonus := .025 if cpu_set_calls.has(i) and not external_point_reset else 0.
		var score := clampf(.15+runway_score+pace_score+floor_score-block_cost+variety+request_bonus,.05,.97)
		if track_match_report:
			var stats:Dictionary=match_report.current.stats.get(report_player(i),{})
			var grade:=CareerSession.Season.teammate_grade(stats)
			var charisma:float=actor.effective_rating("Charisma")*.01
			var calling:=cpu_set_calls.has(i) or (is_human(i) and called_this_pass)
			score*=lerpf(.85,1.15,grade)*lerpf(.94,1.06,charisma)*(1.04 if calling else 1.)
			if is_human(i) and calling: score+=.025
		if route=="middle" and (quick or grounded_middle): score+=.10
		if request_bonus>0.: candidate["request_bonus"]=request_bonus
		if use_service_play(side) and point.z>=Net.NET_Z-MIDDLE_SET_DEPTH and route==called_service_route:
			score+=.32
			candidate["call_bonus"]=.32
		elif first_ball_source=="serve" and not transition_possession[side] and not use_service_play(side):
			var default_call:=club_default_call(side)
			if default_call>=0 and SERVICE_ROUTES[default_call]==route: score+=.07
		var quality:=score
		if not is_human(setter):
			if route=="pipe": score-=.075 if pipe_open[side] else .15
			# Smaller than one recent set, so variety still wins on comparable reads.
			if route==matchup and not matchup.is_empty():
				candidate["matchup_bonus"]=.09
				score+=candidate.matchup_bonus
			score=outlet_value(side,route,scouting_id(i),score)
		candidate.merge({"score":score,"runway":runway_score,"pace":pace_score,"floor":floor_score,"block":block_cost,"variety":variety})
		scores[route] = score
		reads[route]={"hitter":i,"route":route,"score":quality,"priority":score,"ready":ready_time}
		if score>best_score:
			best_score = score
			best = {"hitter":i,"route":route,"score":quality,"priority":score,"ready":ready_time}
	if best.is_empty() and late.is_empty(): return best
	if best.is_empty(): best={"hitter":-1,"score":0.}
	if reads.size()>1 and not is_human(setter) and reads_play_incorrectly(setter,true):
		var alternate := {}
		for route in reads:
			var choice:Dictionary=reads[route]
			if choice.hitter==best.hitter or choice.priority<best.priority-.18: continue
			if alternate.is_empty() or choice.priority>alternate.priority: alternate=choice
		if not alternate.is_empty(): best=alternate
	if not is_human(setter) and point.z<Net.NET_Z-MIDDLE_SET_DEPTH and reads.has(preferred_deep_pin(side)):
		best=reads[preferred_deep_pin(side)].duplicate()
	elif not team_calls.is_empty() and reads.has(team_calls[side]):
		best=reads[team_calls[side]].duplicate()
	best["options"]=scores
	best["late"]=late
	best["candidates"]=candidates
	return best

func pipe_runner_ready(index:int) -> bool:
	if interrupted_hitters.has(index) or yielding.has(index) or recoveries.has(index): return false
	var lane:=attack_lane_for(index)
	var runner:=players[index].position
	# The airborne lead is not ground the runner still has to cover.
	var line:=Net.NET_Z-3.
	if forecasting_set: return pipe_run_distance(runner,lane)<=3.4
	return runner.z<=line and lane.z-runner.z>=.35 and absf(lane.x-runner.x)<=.75 and pipe_run_distance(runner,lane)<=1.30

func pipe_run_distance(runner:Vector3,lane:Vector3) -> float:
	return Vector2(lane.x-runner.x,maxf(0.,Net.NET_Z-3.18-runner.z)).length()

func read_pipe(side:int,at_release:=false) -> void:
	var middle_x:=0.
	var pins:Array[float]=[]
	for i in slots_for(1-side):
		var role:=lineup_role(i)
		if Formation.zone(role,setter_zones[1-side]) not in [2,3,4]: continue
		var x:=frames[side].to_local(players[i].global_position).x
		if role in [2,5]: middle_x=x
		else: pins.append(x)
	# At release reassess the block over the lane the runner actually prepared.
	if at_release:
		var clearance:=absf(pipe_gap[side]-middle_x)
		for outer in pins: clearance=minf(clearance,absf(pipe_gap[side]-outer))
		pipe_open[side]=clearance>=1.05
		return
	var best:=-1.
	for pin in pins:
		var gap:=clampf((middle_x+pin)*.5,-1.8,1.8)
		var clearance:=absf(gap-middle_x)
		for outer in pins: clearance=minf(clearance,absf(gap-outer))
		if clearance>best:
			best=clearance
			pipe_gap[side]=gap
	pipe_open[side]=best>=1.05

func libero_outlet(setter:int, preferred := -1) -> int:
	var side:=team(setter)
	if preferred<0: preferred=rally_hitter
	var best:=-1
	var best_score:=-INF
	for i in slots_for(side):
		if i==setter: continue
		var lane:=attack_route_for(i)
		if lane not in ["left","right"] or not attack_route_allowed(setter,i) or not attack_lane_for(i).is_finite(): continue
		var score:float=-float(last_set_to.get(i,-1))
		if interrupted_hitters.has(i): score-=100000.
		if i==preferred and not interrupted_hitters.has(i): return i
		if score>best_score:
			best=i
			best_score=score
	return best

func hitter_for_set(setter: int, allow_quick: bool = true) -> int:
	if warmup_hitter>=0 and team(warmup_hitter)==team(setter) and setter!=warmup_hitter:
		return warmup_hitter
	if active_identities.get(setter,-1)==6: return libero_outlet(setter)
	if count_for(team(setter)) == 2: return partner_of(setter)
	if manual and is_human(setter) and manual.lane>=0: return manual_target_hitter(setter)
	if rally_hitter >= 0 and not interrupted_hitters.has(rally_hitter) and team(rally_hitter) == team(setter) and rally_hitter != setter and not excluded_from_attack(rally_hitter) and attack_route_allowed(setter,rally_hitter):
		return rally_hitter
	var side := team(setter)
	if six_on_six():
		var hitters:Array[int]=[]
		for i in slots_for(side):
			if interrupted_hitters.has(i) or i==setter or not attack_route_allowed(setter,i) or not attack_lane_for(i).is_finite(): continue
			var role:=lineup_role(i)
			if role in [2,5] and (not allow_quick or not setter_can_run_middle[side]): continue
			if role in [1,4] and Formation.zone(role,setter_zones[side]) in [1,5,6]:
				if allow_quick and setter_can_run_middle[side] and middle_showing_quick(side) and pipe_open[side] and pipe_runner_ready(i): return i
				continue
			hitters.append(i)
		if not hitters.is_empty():
			var chosen:=hitters[posmod(flight_number+rallies,hitters.size())]
			for candidate in hitters:
				if last_set_to.get(candidate,-1)<last_set_to.get(chosen,-1): chosen=candidate
			return chosen
		for i in slots_for(side):
			if i!=setter and attack_route_allowed(setter,i) and not interrupted_hitters.has(i) and not excluded_from_attack(i): return i
		return -1
	return nearest_on_team(side,frames[side].to_global(Vector3(0.0,0.04,1.45)),setter)

func manual_target_hitter(setter:int) -> int:
	if manual.playbook_enabled() and not manual.bump_set and manual.lane>=0:
		var selected := manual_play_hitter(manual.Playbook.Routes[manual.lane])
		if selected>=0: return selected
	var target:Vector3=manual.aim_set()
	if six_on_six():
		var closest:=-1
		var best:=INF
		for i in slots_for(0):
			var lane:=attack_lane_for(i)
			if interrupted_hitters.has(i) or i==setter or not lane.is_finite(): continue
			var gap:=lane.distance_squared_to(target)
			if gap<best:
				best=gap
				closest=i
		if closest>=0: return closest
	return nearest_on_team(0,frames[0].to_global(target),setter)

func human_can_set() -> bool:
	return last_player > 0 and team(last_player) == 0 and (team_size == 2 or rally_setter == 0)

func is_human(index: int) -> bool:
	if warmup_control: return index==0 and not spectator
	if index!=0 or spectator or career_waiting_for_sub: return false
	return controlled_identity<0 or active_identities.get(0,-1)==controlled_identity

func set_spectator(value: bool) -> void:
	if spectator == value: return
	spectator = value
	update_indicator_participants()
	carried_shot_reads = [{},{}]
	completed_read_matches = 0
	reset_match()

func show_key(index: int, caption: String) -> void:
	if exhibition: return
	key_labels[index].text = caption
	key_until[index] = match_clock+0.64

func server_index() -> int:
	return first_on(service_team)+server_slot[service_team]

const Formation=preload("res://scripts/six_rotations.gd")
var middle_31:Array[bool]=[false,false]
const SERVICE_ROUTES := ["left","middle","middle","pipe","right"]
var called_service_route := ""
var announced_service_side := -1
var service_signal_side := -1
var called_block_tactic := 0
var pending_pin_exchange := {}

func club_default_call(side:int) -> int:
	if not exhibition or external_point_reset or StorySession.career_scrimmage or StorySession.offline_clubs.size()!=2: return -1
	var club_side:=1-side if StorySession.offline_controller==1 else side
	var calls:Array=StorySession.offline_clubs[club_side].get("rotation_calls",[1,0,2,4,1,3])
	return calls[setter_zones[side]-1]

func call_service_play(choice:int, side:=0) -> void:
	called_service_route=SERVICE_ROUTES[choice]
	middle_31[side]=(opponent_pattern[1].x==0) if side==1 and not opponent_pattern.is_empty() else choice==2

func announce_scrimmage_play() -> int:
	announced_service_side=1-service_team
	var side:=announced_service_side
	var choice:=2 if middle_31[side] else 1
	if is_human(0) and side==0:
		var route:=attack_route_for(0)
		if route=="left": choice=0
		elif route=="right": choice=4
	# A pin call still uses the middle's 51 as the quick option.
	call_service_play(choice,side)
	return choice

var sign_choice:=0

func pose_service_signal(choice:int,side:int,_delta:float) -> void:
	if serve_pending or phase!=Phase.READY or side==service_team: return
	var setter:=first_on(side)+lineup_roles[side].find(0)
	service_signal_side=side
	sign_choice=choice
	players[setter].pose_setter_signal(choice)

func clear_service_signal(side:int) -> void:
	if service_signal_side==side: service_signal_side=-1
	for index in slots_for(side):
		if lineup_role(index)==0 and players[index].shirt_fabric:
			players[index].shirt_fabric.set_shader_parameter("signal_lift",0.)
			return

func use_service_play(side:int) -> bool:
	var caller:=announced_service_side if announced_service_side>=0 else 0
	return side==caller and service_team!=side and not called_service_route.is_empty() and first_ball_source=="serve" and not transition_possession[side]

func scrimmage_route_tempo(hitter:int) -> int:
	if manual and is_human(hitter) and manual.height_requested: return manual.requested_tempo
	match attack_route_for(hitter):
		"middle": return 0
		"pipe": return 1
		"left", "right": return 2
	return -1
# Each entry pairs the lateral slot and intended tempo for left, middle and right.
# Pin hitters stay at their antennas. Only the middle changes lanes here.
const CPU_PATTERNS:=[
	[Vector2i(0,1),Vector2i(2,0),Vector2i(3,1)],
	[Vector2i(0,1),Vector2i(3,0),Vector2i(3,1)],
	[Vector2i(0,1),Vector2i(0,1),Vector2i(3,1)],
	[Vector2i(0,1),Vector2i(2,1),Vector2i(3,1)],
	[Vector2i(0,1),Vector2i(0,0),Vector2i(3,1)],
	[Vector2i(0,1),Vector2i(1,0),Vector2i(3,1)]
]
const HitterLocations=preload("res://scripts/hitter_set_locations.gd")
var opponent_pattern: Array=[]
var opponent_entry_angles:=Vector3.ZERO

func choose_opponent_pattern() -> void:
	opponent_pattern=[]
	if not six_on_six() or external_point_reset or warmup_control: return
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([side_names[1],setter_zones[1],rallies,sets_won])
	opponent_pattern=CPU_PATTERNS[rng.randi_range(0,CPU_PATTERNS.size()-1)]
	for route in 3:
		var direction:=1. if route==0 else -1.
		if route==1: direction=1. if rng.randf()<.5 else -1.
		opponent_entry_angles[route]=direction*deg_to_rad(rng.randf_range(15.,34.))

func opponent_route_slot(route:String) -> int:
	return HitterLocations.ROUTES.find(route) if not opponent_pattern.is_empty() else -1

var pipe_gap:Array[float]=[0.,0.]
var quick_actor:Array[int]=[-1,-1]
var quick_lanes:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var quick_read_flight:Array[int]=[-1,-1]
var scored_31:Array[int]=[0,0]
var attacking_31_side:=-1
var quick_plant:Array=[Attack.new(),Attack.new()]
var quick_flight:Array[int]=[-1,-1]
var pipe_open:Array[bool]=[false,false]
var setter_can_run_middle:Array[bool]=[true,true]
var setter_zones: Array[int]=[1,1]
var opening_setter_zone := 1
var lineup_roles: Array[PackedInt32Array]=[]
var human_pre_serve_bounds:=Rect2()
var receive_marks: Array[PackedVector2Array]=[]
var defense_marks: Array[PackedVector2Array]=[]

# Keep the six animation controllers in place across substitutions. The on-court
# identities and their stamina follow the athletes as the two middles rotate.
var middle_profiles:Array[Dictionary]=[]
var middle_stamina:Array[Dictionary]=[]
var active_identities:Dictionary={}
var lineup_template:Array[PackedInt32Array]=[]
var human_libero:=false
var controlled_identity := -1

func build_six_lineups() -> void:
	for side in 2:
		var first:=first_on(side)
		var roles:=Formation.lineup(players.slice(first,first+6))
		lineup_template.append(roles)
		lineup_roles.append(roles.duplicate())
		var profiles:Dictionary={}
		var energies:Dictionary={}
		var roster_side:=1-side if exhibition and StorySession.offline_controller==1 else side
		for j in 6:
			var role:=roles[j]
			if role not in [2,5]: continue
			var actor:=players[first+j]
			var profile:Dictionary=StorySession.offline_roster[roster_side*6+j].duplicate(true) if roster_active else actor.attributes.duplicate(true)
			var identity:=6 if profile.get("position","")=="Libero" else role
			if first+j==0 and not spectator and (identity==6 or StorySession.career_scrimmage or not CareerSession.season_fixture.is_empty()):
				controlled_identity=identity
				human_libero=identity==6
			profiles[identity]=profile
			energies[identity]=actor.stamina
			active_identities[first+j]=identity
		if exhibition and not external_point_reset and not StorySession.career_scrimmage and StorySession.offline_clubs.size()==2 and StorySession.offline_clubs[roster_side].has("libero"):
			var club=StorySession.offline_clubs[roster_side]
			if club.has("reserve_middle"):profiles[5]=club.reserve_middle
			profiles[6]=club.libero
			energies[6]=preload("res://scripts/player_stamina.gd").new()
			energies[6].enter_match(profiles[6].get("career_readiness",100))
		for identity in [2,5,6]:
			if profiles.has(identity): continue
			var reserve:=preload("res://scripts/player_profile.gd").generate()
			reserve.position="Libero" if identity==6 else Formation.ROLES[identity]
			reserve.jersey_number=90+identity
			if not team_calls.is_empty() and StorySession.offline_clubs.is_empty(): reserve=preload("res://scripts/career_cheats.gd").boost(reserve,true,false)
			profiles[identity]=reserve
			energies[identity]=preload("res://scripts/player_stamina.gd").new()
		middle_profiles.append(profiles)
		middle_stamina.append(energies)

func apply_receive_substitutions() -> void:
	for side in 2:
		var roles:=lineup_template[side].duplicate()
		var back_role:=2 if Formation.back_row_libero(2,setter_zones[side]) else 5
		var libero_serving_slot:=side==service_team and Formation.zone(back_role,setter_zones[side])==1
		var controlled_libero:=side==0 and human_libero
		if controlled_libero and roles[0]!=back_role:
			var other:=roles.find(back_role)
			roles[other]=roles[0]
			roles[0]=back_role
		lineup_roles[side]=roles
		for j in 6:
			var role:=roles[j]
			if role not in [2,5]: continue
			var id:=first_on(side)+j
			var identity:=6 if role==back_role and not libero_serving_slot else role
			var actor:=players[id]
			var expected:Dictionary=middle_profiles[side][identity]
			var wrong_athlete:bool=actor.display_name!=str(expected.name) or actor.attributes.get("jersey_number",-1)!=expected.get("jersey_number",-1)
			if active_identities[id]!=identity or wrong_athlete:
				active_identities[id]=identity
				actor.stamina=middle_stamina[side][identity]
				actor.apply_profile(expected)
			var color:Color=actor.team_color
			if identity==6: color=Color("#f9f1cb") if color.get_luminance()<.52 else Color("#172c48")
			actor.shirt_fabric.set_shader_parameter("fabric",color)
		server_slot[side]=rotation_server(side)
	update_indicator_participants()

func six_on_six() -> bool:
	return team_size==6 and away_size==6

func lineup_role(index:int) -> int:
	return lineup_roles[0][index] if index<team_size else lineup_roles[1][index-team_size]

func rotation_server(side:int) -> int:
	for i in 6:
		if Formation.zone(lineup_roles[side][i],setter_zones[side])==1: return i
	return 0

var defense_home_by_role:Array[PackedVector3Array]=[]
var receive_home_by_role:Array[PackedVector3Array]=[]

func formation_home(index:int,defense:bool) -> Vector3:
	var positions:=defense_home_by_role if defense else receive_home_by_role
	return positions[team(index)][lineup_role(index)]

func court_positions(marks:PackedVector2Array) -> PackedVector3Array:
	var positions:=PackedVector3Array()
	for mark in marks:
		positions.append(Formation.on_court(mark))
	return positions

func formation_slot(index:int) -> int:
	if exhibition and StorySession.career_scrimmage and roster_active:
		var role:String=StorySession.offline_roster[index].get("position","")
		var slot:=["Setter","P2","M2","Opposite","P1","M1"].find(role)
		if role=="Libero": return 2
		if slot>=0: return slot
	return index-first_on(team(index))

func starting_lane(index: int) -> float:
	if six_on_six():
		var court_zone:=Formation.zone(lineup_role(index),setter_zones[team(index)])
		return float([-1,-1,0,1,1,0][court_zone-1])
	var lane: float = [-1.0,1.0,0.0,-1.0,1.0,0.0][formation_slot(index)]
	return -lane if team(index) == 0 else lane

func reset_match() -> void:
	rotation_stats.clear()
	middle_heat.fill(0)
	last_middle_x.fill(0.)
	save_pending_highlight()
	scouting.flush()
	scouted_attack.clear()
	pin_tool_reads.clear()
	indoor_shots.fill(Vector3i.ZERO)
	repeated_shot_landings = [{},{}]
	wide_attack_miss.clear()
	pin_depth_reads.reset_players()
	pin_depth_trial.clear()
	scored_31.assign([0,0])
	last_set_to.clear()
	recent_routes=[[],[]]
	deep_left_run.fill(0)
	scoring_run.clear()
	lost_point_runs=Vector2i.ZERO
	career_stat_lines.clear()
	user_grade_revision+=1
	last_in_play_credit=-1
	grade_notice_until=-1.
	match_report=preload("res://scripts/match_report.gd").new()
	court_velocities.clear()
	movement_times.clear()
	if replay.active: toggle_replay()
	if cpu_policy.demo_recording:
		cpu_policy.load_profile()
		cpu_policy.load_demo(team_size,spectator)
		cpu_policy.demo_exploring = spectator
		completed_read_matches = cpu_policy.demo_matches
		carried_shot_reads = [{},{}]
		for side in mini(2,cpu_policy.demo_shot_history.size()):
			var history: Dictionary = cpu_policy.demo_shot_history[side]
			for zone in history:
				var sample: Array = history[zone]
				carried_shot_reads[side][int(zone)] = Vector2(float(sample[0]),float(sample[1]))
	replay.reset()
	last_point.clear()
	last_called_set_x = [INF,INF]
	block_calls = [0,0]
	opponent_shot_reads = carried_shot_reads.duplicate(true)
	second_ball_options = 0
	dump_looks.fill(0)
	dump_look_flight.fill(-1)
	last_ordinary_dump.fill(0)
	score = [0,0]
	sets_won=Vector2i.ZERO
	between_sets=false
	service_team = opening_service_team
	server_slot = [0,0]
	if six_on_six():
		setter_zones.assign([opening_setter_zone,1])
		for side in 2:
			server_slot[side]=rotation_server(side)
	rallies = 0
	begin_point()

func scouting_id(index: int) -> String:
	if StorySession.career_scrimmage and is_human(index):
		return "career:"+CareerSession.athlete_id
	var actor := players[index]
	var saved: String=actor.attributes.get("scouting_id","")
	if not saved.is_empty(): return saved
	return scouting_profile_id(team(index),actor.display_name,actor.get_meta("school_jersey_number",index))

func scouting_attack_route(index: int, lane: Vector3i, rotation: int) -> int:
	if rotation<=0: return Scouting.route(lane)
	var front := Formation.zone(lineup_role(index),rotation) in [2,3,4]
	match attack_route_for(index,rotation):
		"middle": return 0
		"pipe": return 3
		"left": return Scouting.route(lane) if lane.y!=0 else (1 if front else 4)
		"right": return Scouting.route(lane) if lane.y!=0 else (2 if front else 5)
	return Scouting.route(lane)

func scouting_profile_id(side: int, athlete_name: String, number: int) -> String:
	var prefix := "%d:"%side if external_point_reset else ""
	return "%s%s:%d"%[prefix,athlete_name,number]

func scouting_pass_area(side: int) -> int:
	return Scouting.pass_zone(frames[side].to_local(origin)) if flight_kind=="set" else 0

var rotation_stats:Dictionary={}
# Public outcomes only. Remember the last successful lane in blocker coordinates.
var middle_heat:Array[int]=[0,0]
var last_middle_x:Array[float]=[0.,0.]

func remember_middle_result(side:int,lane:String,won:bool,block_x:float) -> void:
	if lane=="middle" and won:
		last_middle_x[side]=block_x
		middle_heat[side]=mini(5,middle_heat[side]+1)
	else:
		middle_heat[side]=maxi(0,middle_heat[side]-(1 if lane=="middle" else 2))

func rotation_row(side:int, rotation:int) -> Dictionary:
	var key:=Vector2i(side,rotation)
	if not rotation_stats.has(key): rotation_stats[key]={"total":0,"sets":{},"kills":{},"pin_x":{}}
	return rotation_stats[key]

func middle_commit_read(row:Dictionary) -> bool:
	var middle:=int(row.sets.get("middle",0))
	return middle>=3 and middle*2>=int(row.total) and int(row.kills.get("middle",0))*2>=middle

func finish_scouted_attack(result: int, landing := Vector3.INF) -> void:
	if scouted_attack.is_empty(): return
	var destination: Vector3 = frames[scouted_attack.side].to_local(landing) if landing.is_finite() else scouted_attack.target
	if result==2 and scouting.landing_zone(destination)==0:
		destination=scouted_attack.get("intended",destination)
	if six_on_six() and scouted_attack.has("lane_name"):
		scoring_run[scouted_attack.player]=int(scoring_run.get(scouted_attack.player,0))+1 if result in [0,1] else 0
		remember_middle_result(scouted_attack.side,scouted_attack.lane_name,result in [0,1],frames[1-scouted_attack.side].to_local(previous_attack_origin).x)
	scouting.record(scouted_attack.player,scouted_attack.pass_area,scouted_attack.route,destination,result,scouted_attack.rotation)
	if result in [0,1] and six_on_six() and scouted_attack.has("lane_name"):
		var row:=rotation_row(scouted_attack.side,scouted_attack.rotation)
		var lane:String=scouted_attack.lane_name
		row.kills[lane]=int(row.kills.get(lane,0))+1
	scouted_attack.clear()

func scout_missed_attack(index: int, driver: Node3D) -> void:
	if not (exhibition or six_on_six()) or scouted_miss_flight==flight_number: return
	scouted_miss_flight=flight_number
	var side:=team(index)
	var threat:=frames[1-side].to_local(frames[side].to_global(driver.rally_set_target))
	var lane:=shot_coverage_key(1-side,index,threat.x)
	var rotation := setter_zones[side] if six_on_six() else 0
	scouting.record(scouting_id(index),scouting_pass_area(side),scouting_attack_route(index,lane,rotation),Vector3.INF,3,rotation)

func set_player_blocks(value: bool) -> void:
	player_blocks = value

var serve_coverage := [preload("res://scripts/coverage_read.gd").new(),preload("res://scripts/coverage_read.gd").new()]

var report_portraits:Dictionary={}
var coverage_server := ""

func shade_serve_receive(side:int, marks:PackedVector2Array) -> void:
	var server:=scouting_id(server_index())
	var recent=serve_coverage[side]
	var identity:="%d/%s"%[service_team,server]
	if coverage_server!=identity:
		recent.confidence=0.
		coverage_server=identity
	var report:=scouting.serve_read(server)
	if recent.confidence<=.01 and report.y<=.01: return
	var target:Vector3
	if recent.confidence>.01:
		target=Vector3(recent.pressure.x,.04,recent.pressure.y)
	else:
		target=frames[side].to_local(frames[service_team].to_global(Vector3(report.x,.04,report.z)))
	var closest:=-1
	var best_gap:=INF
	for index in slots_for(side):
		var role:=lineup_role(index)
		if role==0 or hidden_from_serve(index) or (role not in [1,4] and marks[role].y<3./CourtDimensions.HALF_LENGTH): continue
		var gap:=Formation.on_court(marks[role]).distance_squared_to(target)
		if gap<best_gap:
			best_gap=gap
			closest=role
	if closest<0: return
	var home:=Formation.on_court(marks[closest])
	var step:=2.8*float(recent.confidence) if recent.confidence>.01 else minf(.65,1.25*report.y)
	var anchor:=marks[closest]
	# Leave room beyond the passer for teammates stacked toward the sideline.
	var destination:=Formation.from_court(home.move_toward(target,step)).clamp(
		anchor.lerp(Vector2.ONE*.035,.65),anchor.lerp(Vector2.ONE*.965,.65))
	# Shift each axis around the passer. The ordered mapping keeps teammates
	# on their legal side of one another, even in a stacked rotation.
	for role in marks.size():
		var mark:=marks[role]
		for axis in 2:
			var edge:=.035 if mark[axis]<anchor[axis] else .965
			var weight:=1. if is_equal_approx(mark[axis],anchor[axis]) else clampf((edge-mark[axis])/(edge-anchor[axis]),0.,1.)
			mark[axis]+=(destination[axis]-anchor[axis])*weight
		marks[role]=mark

func next_set_service_team() -> int:
	return (opening_service_team+sets_won.x+sets_won.y)%2

var block_impact:Dictionary={}
var impact_light:=preload("res://scripts/contact_highlights.gd").new()

func mark_contact(index:int,part:String,side:=-1) -> void:
	impact_light.record(players,index,part,side,match_clock)
	block_impact=impact_light.events

func mark_strike(index:int,point:Vector3) -> void:
	var rig:Skeleton3D=players[index].skeleton
	var local:=rig.to_local(point)
	var left:=rig.get_bone_global_pose(rig.find_bone("hand_l")).origin
	var right:=rig.get_bone_global_pose(rig.find_bone("hand_r")).origin
	mark_contact(index,"hand",int(local.distance_squared_to(right)<local.distance_squared_to(left)))


func show_block_impact(event:Dictionary,now:float) -> void:
	impact_light.display(players,event,now)

var pending_back_attack:=-1
var setter_plants:Dictionary={}

func begin_point() -> void:
	attack_setter=-1
	pending_back_attack=-1
	setter_plants.clear()
	set_review={}
	grade_notice=""
	grade_notice_until=-1.
	middle_phase_flight=-1
	block_impact={}
	impact_light.events={}
	show_block_impact({},match_clock)
	var point_started := Time.get_ticks_usec() if measure_step_costs else 0
	called_service_route=""
	announced_service_side=-1
	service_signal_side=-1
	called_block_tactic=0
	live_step_debt=0.
	live_step_index=0
	deferred_cpu_pose.fill(0.)
	scouting_coverage={}
	attack_block_stamina.clear()
	completed_action_timing.clear()
	set_call_at=-INF
	cpu_set_calls.clear()
	released_set_reads.clear()
	cpu_dig_attempts.clear()
	save_pending_highlight()
	if between_sets:
		between_sets=false
		score=[0,0]
		lost_point_runs=Vector2i.ZERO
		service_team=next_set_service_team()
		server_slot=[0,0]
		if six_on_six(): setter_zones.assign([opening_setter_zone,1])
	court_ends_changed.emit(reversed_court_ends())
	pin_depth_trial.clear()
	attacking_31_side=-1
	if manual: manual.reception.stop_pose()
	receive_prepared = false
	cpu_policy.begin_point()
	review.reset()
	InteractionTrace.begin_work()
	replay.finish_point()
	InteractionTrace.end_work("point_replay_finalize")
	last_input_at = -INF
	kick_pressed_until = -INF
	last_input_technique = -1
	bounce_end = 0.0
	bounce_start = 0.0
	wall_rebound=false
	wall_rebound_until=0.
	wall_floor_pending=false
	dead_flight_from = INF
	key_until.fill(0.0)
	rally_setter = -1
	rally_hitter = -1
	deep_defenders.fill(-1)
	defender_assignment = [-1,-1]
	long_set_this_rally=false
	head_hit_this_rally=false
	unblocked_attack_this_rally=false
	pressure_blockers.clear()
	cover_starts.clear()
	missed_blocker_at_swing = -1
	assigned_at_swing=-1
	serve_responsibility=-1
	block_lane_flight = [-1,-1]
	last_set_apex = 0.0
	if measure_step_costs: point_started=measure_point_slice(0,point_started)
	choose_opponent_pattern()
	var service_marks := PackedVector2Array()
	pending_pin_exchange.clear()
	if six_on_six():
		InteractionTrace.begin_work()
		apply_receive_substitutions()
		InteractionTrace.end_work("rotation_substitutions")
		if measure_step_costs: point_started=measure_point_slice(1,point_started)
		receive_marks.clear()
		defense_marks.clear()
		defense_home_by_role.clear()
		receive_home_by_role.clear()
		for side in 2:
			quick_actor[side]=-1
			quick_read_flight[side]=-1
			quick_flight[side]=-1
			var club_call:=club_default_call(side)
			middle_31[side]=club_call==2 if club_call>=0 else randf()<.5
			if side==1 and not opponent_pattern.is_empty(): middle_31[side]=opponent_pattern[1].x==0
			pipe_gap[side]=0.
			pipe_open[side]=false
			setter_can_run_middle[side]=true
			grounded_middle_run_in[side]=-1
			receive_marks.append(Formation.layout(StorySession.game_options,setter_zones[side],false))
			var defense:=Formation.layout(StorySession.game_options,setter_zones[side],true)
			if setter_zones[side]==1:
				var outside_on_left:=defense[1].x<defense[3].x
				if outside_on_left!=switches_setter_one_pins(side):
					var outside_spot:=defense[1]
					defense[1]=defense[3]
					defense[3]=outside_spot
			defense_marks.append(defense)
			if side!=service_team:
				receive_marks[side]=Formation.stage_blocking_middle(receive_marks[side],defense,setter_zones[side])
				shade_serve_receive(side,receive_marks[side])
			defense_home_by_role.append(court_positions(defense_marks[side]))
			receive_home_by_role.append(court_positions(receive_marks[side]))
		service_marks=Formation.service_layout(defense_marks[service_team],setter_zones[service_team])
		if setter_zones[service_team]==1:
			for role in [1,3]:
				pending_pin_exchange[first_on(service_team)+lineup_roles[service_team].find(role)]=true
		var serving_home:=service_team==0
		var ready_marks:=service_marks if serving_home else receive_marks[0]
		human_pre_serve_bounds=Formation.receive_bounds(ready_marks,lineup_role(0),Formation.receive_edges(setter_zones[0],serving_home))
	if track_match_report:
		for index in players.size(): report_player(index)
	for index in recoveries.keys(): end_recovery(index)
	for index in players.size():
		var actor := players[index]
		var slot := formation_slot(index)
		var front_row:=slot>=3 or (count_for(team(index))==3 and slot==2)
		actor.position=Vector3(2.1*starting_lane(index),.04,.70) if front_row else Vector3(GroundMovement.BACK_ROW_SPACING*starting_lane(index),.04,GroundMovement.BACK_ROW_DEPTH)
		if six_on_six():
			actor.position=Formation.on_court(service_marks[lineup_role(index)]) if team(index)==service_team else formation_home(index,false)
		elif team(index)!=service_team and not is_human(index):
			actor.position=serve_coverage[team(index)].position_for(actor.position)
		actor.rotation.y = 0.0
		actor.model.rotation.y = 0.0
		actor.reset_ready_idle()
		set_jumps[index].active = false
		footwork[index].weight = 0.0
	for driver in attackers:
		driver.enabled = false
		driver.jump.active = false
	blocks.clear()
	quick_block_flight.clear()
	pin_defense_plans=[{},{}]
	possession_team = -1
	transition_possession = [false,false]
	first_ball_source = ""
	deflected_attack=-1
	last_block_contact=-1
	covered_block=-1
	previous_attacker = -1
	previous_attack_origin = Vector3.INF
	attack_decision = ""
	set_decision = ""
	actual_tempo = -1
	touches = 0
	last_player = -1
	last_was_block = false
	expected_hitter = -1
	space_held = false
	reset_receives()
	phase = Phase.READY
	ready_age = 0.0
	ball.hide()
	aim_ring.hide()
	trajectory_node.hide()
	if measure_step_costs: point_started=measure_point_slice(2,point_started)
	var server := server_index()
	stamina_actor=server
	stamina_name=PlayerRing.surname(players[server])
	stamina_action_at=match_clock
	if manual and is_human(server) and exhibition and not external_point_reset:
		serve_style=2 if manual.service.spin==3 else 3
	var style := serve_style
	if not is_human(server):
		if cpu_serve_override>=0:
			style=cpu_serve_override
		elif external_point_reset:
			style=cpu_policy.choose_serve(team(server),players[server])
		else:
			var choice:=cpu_policy.choose_jump_serve(scouting_id(server),players[server])
			style=2 if choice.flight==3 else TOPSPIN_SERVE
			cpu_policy.decisions[team(server)]["serve type"]=style
	prepare_serve(style)
	if manual: manual.new_point()
	update_score()
	trace.begin_feed({"mode":"offline_match" if exhibition else "demo_match","score":score,"server":server_index(),"spectator":spectator,"team_size":team_size,"away_size":away_size})
	if measure_step_costs: measure_point_slice(3,point_started)

func prepare_serve(style: int, station := Vector3.INF) -> void:
	if is_instance_valid(jump_serve_gaze):
		jump_serve_gaze.target=ball
		jump_serve_gaze.track_fast_motion=false
	jump_serve_gaze=null
	serve_run_rotations.clear()
	foot_fault=false
	if is_instance_valid(serve):
		serve.hide()
		serve.queue_free()
	var index := server_index()
	var side := team(index)
	serve = SERVES[style].new()
	serve.shared_ball_mesh = ball.mesh
	serve.aim_preview_enabled = is_human(index)
	frames[side].add_child(serve)
	var x := 1.6*starting_lane(index)
	if six_on_six() and not is_human(index) and not external_point_reset:
		# Local right back is zone 1, left back is zone 5.
		var offset:=float(posmod(hash(scouting_id(index)),101)-50)*.014
		x=[0.0,0.0,2.65,-2.65,0.0,2.65][lineup_role(index)]+offset
	if serve.has_method("set_jump_height"):
		serve.jump_height=jump_inches(index,serve_vertical,"Serve jump")*.0254
		serve.cache_match_approach=true
		serve.cpu_match_serve=not is_human(index) and not external_point_reset
		serve.match_hand_contact=not is_human(index)
	var choice:Dictionary=cpu_policy.current_jump_serve
	if style>=2 and is_human(index) and manual:
		var toss:int=manual.service.toss_hands
		serve.toss_hand_override=2-toss if players[index].mirror_animation else toss
	if style>=2 and not choice.is_empty():
		var actor:=players[index]
		serve.toss_hand_override=choice.toss
		serve.spin_toss_override=int(choice.spin_toss)
		var reach:=lerpf(.93,1.34,smoothstep(40.,95.,actor.effective_rating("Spin serve")))
		serve.toss_distance_override=(reach if style==TOPSPIN_SERVE else .72)*(1.10 if choice.long_toss else .90)
	if style==TOPSPIN_SERVE:
		serve.compact_toss=not is_human(index)
		serve.ball_spin_response=ball_spin_response
	InteractionTrace.begin_work()
	serve.configure(players[index],station if station.is_finite() else Vector3(x,0.04,SERVICE_START[style]))
	if style == TOPSPIN_SERVE:
		serve.apply_spin_rating(players[index].effective_rating("Spin serve"))
		serve.set_serve_speed(1.12)
		if not choice.is_empty():
			var spin_rating:float=players[index].effective_rating("Spin serve")
			serve.set_sidespin([0.,.85,-.85][choice.flight]*lerpf(.25,1.,spin_rating/100.))
	InteractionTrace.end_work("serve_driver_setup")
	var aim := Vector3(0.0,Flight.FLOOR,10.7)
	if not is_human(index):
		var placement := cpu_policy.choose(side,"serve lane",[0,-1,1],0)
		aim.x = randf_range(-3.35,3.35)
		if placement != 0: aim.x = clampf(aim.x*0.35+placement*2.45,-3.35,3.35)
		if style in [1,2]:
			var short_float:bool=choice.short if not choice.is_empty() else randf()<.15
			aim.z=preload("res://scripts/serve_rules.gd").cpu_float_target_z(short_float)
		else:
			aim.z=randf_range(9.2,12.4)
		if not external_point_reset: aim=pick_serve_lane(index,aim,placement)
	serve.test_speed_mps=preload("res://scripts/swing_speed.gd").serve_kmh(players[index],style==TOPSPIN_SERVE)*poise_multiplier(index)*pow(preload("res://scripts/serve_rules.gd").TOSS_POWER_STEP,3-style)/3.6
	if style==TOPSPIN_SERVE and not choice.is_empty():
		serve.test_speed_mps=preload("res://scripts/swing_speed.gd").jump_spin_launch_kmh(players[index])*poise_multiplier(index)/3.6
	if not is_human(index) and style>=2:
		var rules:=preload("res://scripts/serve_rules.gd")
		aim=rules.serve_target_at_pace(aim,style==TOPSPIN_SERVE,serve.test_speed_mps)
		if style!=TOPSPIN_SERVE: serve.test_speed_mps*=rules.float_depth_power(aim)
	serve.safe_cpu_serve=not is_human(index) and not external_point_reset
	serve.aim(aim)
	serve.aim_ring.visible = is_human(index)
	serve.path_preview.visible = is_human(index)
	serve_pending = false
	if six_on_six():
		for receiver in slots_for(1-side):
			var actor:=players[receiver]
			actor.watch_ball(serve.ball)
			actor.skeleton.get_node("BallGaze").angles=Vector2.ZERO
			var to_server:=frames[1-side].to_local(players[index].global_position)-actor.position
			actor.rotation.y=0. if lineup_role(receiver)==0 else clampf(atan2(to_server.x,to_server.z),-.65,.65)
	if style>=2:
		players[index].watch_ball(null)
		jump_serve_gaze=players[index].skeleton.get_node("BallGaze")
		jump_serve_gaze.angles=Vector2.ZERO
		jump_serve_gaze.track_fast_motion=true
	info.text = "" if six_on_six() and not external_point_reset else ("Your serve" if is_human(index) else str(side_names[side])+" serving")

func track_jump_serve_ball(target: Node3D) -> void:
	if is_instance_valid(jump_serve_gaze) and jump_serve_gaze.target!=target:
		jump_serve_gaze.target=target

func pick_serve_lane(server: int, fallback: Vector3, preferred_lane: int) -> Vector3:
	var side := team(server)
	if not team_aim.is_empty() and absf(team_aim[side])>.2:
		fallback.x=team_aim[side]*3.5
		return fallback
	var receiving := 1-side
	# Rank lanes by the athlete who can actually receive there. A weak passer
	# several metres away cannot make a libero's lane an attractive target.
	var allow_libero:=randf()<.05
	var read_weakness:=randf()<lerpf(.10,.92,pow(volleyball_iq(server),1.5)) and not tactical_misread(server,2)
	var receiver_ranks:Dictionary={}
	var best:=fallback
	var best_rank:=-INF
	for x:float in [-4.15,-3.6,-2.4,-1.2,0.,1.2,2.4,3.6,4.15]:
		var target:=Vector3(x,fallback.y,fallback.z)
		var point:=frames[receiving].to_local(frames[side].to_global(target))
		var nearest:=-1
		var gap:=INF
		for defender in slots_for(receiving):
			if six_on_six() and (lineup_role(defender)==0 or hidden_from_serve(defender)): continue
			var mark:=players[defender].position
			if six_on_six(): mark=Formation.on_court(receive_marks[receiving][lineup_role(defender)])
			var distance:=Vector2(mark.x-point.x,mark.z-point.z).length()
			if distance<gap:
				gap=distance
				nearest=defender
		if nearest<0: continue
		var receiver:=players[nearest]
		var skill:float=.8*receiver.effective_rating("Forearm reception")+.2*receiver.effective_rating("Hand reception")
		# Sample a passer once. Covering extra lanes shouldn't give them extra lottery tickets.
		if not receiver_ranks.has(nearest):
			receiver_ranks[nearest]=(-skill+randf_range(-3.,3.)) if read_weakness else randf_range(0.,100.)
		var rank:float=receiver_ranks[nearest]+minf(gap,3.)*(2.4 if read_weakness else 1.)+randf_range(0.,2.)
		if active_identities.get(nearest,-1)==6 or receiver.attributes.get("position","")=="Libero":
			if not allow_libero: rank-=150.
		if preferred_lane==int(signf(x)): rank+=1.
		if rank>best_rank:
			best_rank=rank
			best=target
	return best

func jump_inches(index:int,fallback:float,skill:="") -> float:
	if not exhibition or not roster_active: return fallback
	return Player.Profile.trained_jump_inches(players[index].attributes,skill)

# Share the physical limit before stamina scales the jump. The approach subtracts
# its eight-inch reserve before takeoff, so keep it out of the set calculation.
func playable_attack_jump(hitter:int) -> float:
	var base:=jump_inches(hitter,attack_vertical,"Attack jump")*.0254
	if not six_on_six() or is_human(hitter): return base
	return minf(base,Attack.maximum_attack_lift(players[hitter])/Jump.COURT_VERTICAL_SCALE)

func size_attack_jump(driver:Node3D,hitter:int) -> void:
	driver.jump.max_height=playable_attack_jump(hitter)+.2032
	# Before start_set binds the new hitter, never read the previous C runner's skeleton.
	driver.c_rig_reach=INF
	driver.personalized_contact=six_on_six()
	driver.standing_contact=maxf(1.75,Player.Profile.attack_standing_reach(players[hitter].attributes)-.14) if driver.personalized_contact else clampf(float(players[hitter].attributes.reach_in)*.0254-.14,1.75,2.75)
	driver.planned_jump_effectiveness=players[hitter].stamina.jump_effectiveness(driver.jump.max_height-.2032)

func set_attack_vertical(inches: float) -> void:
	attack_vertical = inches
	for driver in attackers: driver.jump.max_height = inches*0.0254+0.2032

func set_serve_vertical(inches: float) -> void:
	serve_vertical = inches
	if phase == Phase.READY and not serve_pending and serve.has_method("set_jump_height"):
		serve.set_jump_height(inches*0.0254)

func set_live_speed(percent: float) -> void:
	live_speed = clampf(percent*0.01,0.10,1.0)

func set_attack_lift_lean(degrees: float) -> void:
	attack_lift_lean = clampf(degrees,0.0,110.0)
	for driver in attackers:
		driver.lift_lean_back_degrees = attack_lift_lean

func set_spike_strength(percent: float) -> void:
	spike_strength = percent*0.01
	for driver in attackers: driver.spike_strength = spike_strength

func set_serve_style(style: int) -> void:
	serve_style = style
	if phase == Phase.READY and is_human(server_index()) and not serve_pending: prepare_serve(style)

func set_aim(point: Vector3) -> void:
	if spectator: return
	if manual and phase==Phase.READY and is_human(server_index()):
		if point.z>Net.NET_Z: manual.service.target=Vector3(clampf(point.x,-6.,6.),Flight.FLOOR,clampf(point.z,Net.NET_Z+.2,Net.NET_Z+10.5))
		return
	aim_point = point
	if phase == Phase.READY and is_human(server_index()) and not serve_pending and point.z > Net.NET_Z:
		serve.aim(Vector3(clampf(point.x,-7.0,7.0),Flight.FLOOR,clampf(point.z,4.4,16.0)))
	if phase != Phase.LIVE: return
	var driver := attackers[0]
	if driver.enabled and driver.setter == human and point.z > Net.NET_Z:
		driver.swing_aim = frames[0].to_local(point)

func change_arc(amount: float) -> void:
	if phase == Phase.READY and is_human(server_index()) and not serve_pending: serve.change_arc(amount)
	else: pass_height = clampf(pass_height+amount,2.75,8.5)

var called_this_pass := false
var set_call_used := false
var request_count:=0
var set_call_at := -INF
var cpu_set_calls := {}
var next_cpu_call_read := 0.

func call_for_set() -> void:
	if spectator or phase!=Phase.LIVE or flight_kind!="pass" or possession_team!=0 or touches!=1 or team_size<3 or rally_setter<=0: return
	if excluded_from_attack(0) or interrupted_hitters.has(0) or cpu_second_spike: return
	if six_on_six() and not attack_lane_for(0).is_finite(): return
	if active_identities.get(rally_setter,-1)==6 and attack_route_for(0) not in ["left","right"]: return
	var charisma:float=players[0].effective_rating("Charisma")*.01
	var form:float=CareerSession.Season.teammate_grade(career_stat_lines.get("user",{}))
	request_count+=1
	if set_call_used:
		var allowance:=2+int(charisma>=.65)+int(form>=.75)
		if request_count==allowance+1: career_count(0,"excess_calls")
		return
	set_call_used=true
	set_call_at=match_clock
	var chance:=lerpf(.65,.94,clampf(.5*charisma+.5*form,0.,1.))
	if Player.Profile.Perks.active(players[0].attributes,"Charisma"): chance=1.
	called_this_pass=randf()<chance
	if called_this_pass:
		cpu_dump=false
		cpu_fake_dump=false
		rally_hitter=0
	trace.write("set_call",match_clock,{"setter":rally_setter,"chance":chance,"accepted":called_this_pass})

func read_cpu_set_calls() -> void:
	if not six_on_six() or flight_kind!="pass" or touches!=1 or rally_setter<0 or elapsed<next_cpu_call_read: return
	if possession_team!=receiving_team or held_ball or cpu_second_spike: return
	next_cpu_call_read=elapsed+.12
	var at := arrival(1.92)
	if at-elapsed<.22: return
	var frame := frames[receiving_team]
	var meet := frame.to_local(path_point(at))
	for index in slots_for(receiving_team):
		if is_human(index) or cpu_set_calls.has(index) or owns_action(index,true): continue
		if not can_set_to(rally_setter,index,meet): continue
		cpu_set_calls[index]=match_clock
		trace.write("cpu_set_call",match_clock,{"setter":rally_setter,"hitter":index})
		# Stagger the signals so separate hitters can be read during the pass.
		return

func pose_set_request(index: int, age: float) -> void:
	if age>=.94 or owns_action(index) or recoveries.has(index): return
	var weight:=smoothstep(0.,.16,age)*(1.-smoothstep(.56,.94,age))
	var actor:=players[index]
	var rig: Skeleton3D=actor.skeleton
	var shoulder:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin)
	var outward: Vector3=(shoulder-actor.global_position).slide(Vector3.UP).normalized()
	actor.pose_high_five(shoulder+Vector3.UP*.43+outward*.13+actor.global_basis.z.normalized()*.16,weight)

func input_space(pressed: bool) -> void:
	if not is_human(0): return
	space_held = pressed
	if phase == Phase.FINISHED: return
	if phase == Phase.READY and is_human(server_index()) and pressed:
		start_serve()
		return
	if pressed: call_for_set()
	var driver := attackers[0]
	if driver.enabled and driver.setter == human and driver.stage == driver.Stage.SET:
		if pressed:
			driver.queue_jump(Vector2.ZERO)
			show_key(0,"Space")
		else: driver.release_approach_jump()
	elif pressed and player_blocks and phase == Phase.LIVE and receiving_team == 0 and human.position.z >= 2.25:
		if flight_kind in ["spike","dump"] or (flight_kind == "pass" and possession_team == 1 and touches == 1): start_block(0,INF,flight_kind == "pass")
	elif pressed and player_blocks and phase == Phase.LIVE and expected_hitter >= 0 and team(expected_hitter) == 1 and human.position.z >= 2.25:
		start_block(0)

func click_set() -> void:
	if phase == Phase.LIVE and receiving_team == 0 and possession_team == 0 and touches == 1 and last_player != 0:
		input_receive(1)

func can_play_forearms(index: int) -> bool:
	return players[index].position.y <= PLAYER_GROUND_Y+0.02

func input_receive(technique: int) -> void:
	if not is_human(0) or (technique == 0 and not can_play_forearms(0)): return
	if phase != Phase.LIVE: return
	var bump := platforms[0]
	if is_finite(bump.pressed_at):
		if is_finite(bump.pose_started_at): return
		if requested != technique: bump.reset()
	last_input_at = match_clock
	last_input_technique = technique
	requested = technique
	request_age = elapsed
	next_touch_cue = INF
	if receiving_team == 0 and not blocks.has(0):
		queue_receive(0,technique)

var foot_fault := false
# How far back the player can go before the wall behind them.
var back_wall := -15.1

# The whistle goes as the foot lands on the line. The server still finishes the
# serve, and the point is over at contact (or on a missed toss).
func check_service_foot_fault(grounded: bool) -> void:
	if foot_fault or not grounded or phase!=Phase.READY or not serve_pending: return
	var index := server_index()
	var side := team(index)
	if not CourtDimensions.grounded_service_foot_over_line(players[index].skeleton,frames[side]): return
	foot_fault=true
	foot_fault_called.emit()

func finish_foot_fault() -> bool:
	if not foot_fault: return false
	award(1-service_team,"Foot fault")
	return true

func service_fault(reason:String,flight:String) -> void:
	var index:=server_index()
	var at: Vector3 = serve.ball.global_position
	serve.hide()
	serve.contact_clock=serve.swing_time
	serve.moved_after_contact=true
	serve.external_rally=true
	if manual and is_human(index): manual.service.toss_guide.hide()
	phase=Phase.LIVE
	launch(at,Vector3.DOWN*.5,flight,index)
	award(1-team(index),"Foot fault" if foot_fault else reason)

func start_serve() -> void:
	if serve_pending: return
	serve_pending = true
	if exhibition and not replay.service_authorized and replay.current.size()>1:
		replay.current=replay.current.slice(-1)
	if six_on_six():
		clear_service_signal(1-service_team)
		if manual: manual.play_signal_until=-INF
	var serving_side := team(server_index())
	if not is_human(server_index()):
		cpu_policy.used(serving_side,"serve type")
		cpu_policy.used(serving_side,"serve lane")
	if not exhibition: show_key(server_index(),"Space")
	serve.serve()

func action_stamina_state() -> Vector3:
	if stamina_actor<0 or stamina_actor>=players.size(): return Vector3(-1,0,0)
	var age := maxf(0.,match_clock-stamina_action_at)
	var alpha := PlayerRing.action_opacity(age,phase==Phase.READY)
	return Vector3(stamina_actor,alpha,players[stamina_actor].stamina.fraction())

func attack_block_stamina_state() -> Dictionary:
	var rings := {}
	for index in attack_block_stamina:
		var age := match_clock-float(attack_block_stamina[index])
		var active: bool = blocks.has(index) or (flight_kind=="set" and expected_hitter==index)
		var alpha := PlayerRing.action_opacity(age,active)
		if alpha>.01:
			rings[index]={"alpha":alpha,"fraction":players[index].stamina.fraction(),"surname":PlayerRing.surname(players[index])}
	if exhibition and six_on_six() and is_human(0):
		rings[0]={"alpha":1.,"fraction":human.stamina.fraction(),"surname":PlayerRing.surname(human),"persistent":true}
	var timings := ActionTiming.active(self) if six_on_six() else {}
	for index in completed_action_timing:
		var state: Dictionary=completed_action_timing[index]
		var alpha := PlayerRing.action_opacity(match_clock-float(state.at)+.12)
		if alpha>.01:
			timings[index]=state.duplicate()
			timings[index].alpha=alpha
	for index in timings:
		var state: Dictionary=timings[index]
		if not rings.has(index):
			rings[index]={"alpha":state.get("alpha",1.),"fraction":players[index].stamina.fraction(),"surname":PlayerRing.surname(players[index])}
		rings[index].timing=state
	return rings

func record_action_timing(index: int, action: String, meter: Dictionary) -> void:
	if not exhibition and not six_on_six(): return
	var state:=meter.duplicate()
	state["action"]=action
	state["at"]=match_clock
	completed_action_timing[index]=state

func present_wall_score(points:Vector2i) -> void:
	if is_instance_valid(venue_scoreboard):
		venue_scoreboard.set_match_score(points if venue_home_side==0 else Vector2i(points.y,points.x))

func present_sets(value:Vector2i) -> void:
	if is_instance_valid(sets_label): sets_label.text="Sets   %d – %d"%[value.x,value.y]

func update_score() -> void:
	present_wall_score(Vector2i(score[0],score[1]))
	present_sets(sets_won)
	score_label.text = "%s   %d   -   %d   %s" % [str(side_names[0]).to_upper(),score[0],score[1],str(side_names[1]).to_upper()]
	if not players.is_empty():
		displayed_stamina=roundi(players[0].stamina.value)
		if not exhibition: score_label.text+="   |   Stamina %d/%d" % [displayed_stamina,roundi(players[0].stamina.capacity())]

var lost_point_runs := Vector2i.ZERO
var assigned_at_swing := -1
var serve_responsibility := -1
var long_set_this_rally:=false
var head_hit_this_rally:=false
var unblocked_attack_this_rally:=false
var pressure_blockers:Array[int]=[]
var cover_starts:Dictionary={}
var missed_blocker_at_swing := -1
var career_stat_lines: Dictionary = {}
var career_setter := -1
var attack_setter := -1
var career_passer := -1
var last_in_play_credit := -1
signal career_milestone(title:String, count:int, vp:int)
var user_grade_revision:=0
var grade_notice := ""
var grade_notice_until := -1.
const GRADE_PLAYS:={"set_single":"+ Created one-on-one","set_open":"+ Open net","set_rescue":"+ Out-of-system chance",
	"set_off_target":"− Set off target","set_stuffed":"− Your set was blocked","set_unreachable":"− Unplayable set","forced_attack_error":"+ Forced attack error","cover_attempt":"+ Moved into cover","cover":"+ Block cover","fast_dig":"+ Hard-driven dig","set_block":"+ Established block","set_win":"+ Set won","set_loss":"+ Set completed","excess_calls":"− Excess calls","aces":"+ Service ace","blocks":"+ Stuff block","errors":"− Error","kills":"+ Kill","bounce":"+ Bounce","kong_block":"+ Kong block","digs":"+ Dig","block_touch":"+ Block touch","slowdown":"+ Attack slowed","missed_assignments":"− Missed blocking assignment","beaten_block":"− Scored on your block","aced_against":"− Aced","in_system_pass":"+ In-system pass","shank":"− Off-target pass","tip_kill":"+ Tip kill","roll_kill":"+ Roll-shot kill","second_kill":"+ Second-contact kill","triple_close":"+ Closed triple block","middle_help":"+ Helped seal the middle","serves_in":"+ Serve in","attacks_in":"+ Attack in","wipe":"+ Block out","pass_assists":"+ Pass to assist","assists":"+ Direct assist","nearby_drops":"− Ball dropped nearby"}

var career_waiting_for_sub := false
var track_match_report := false
var match_report := preload("res://scripts/match_report.gd").new()

func career_player_id(index: int) -> String:
	if index<0 or index>=players.size(): return ""
	var id := str(players[index].attributes.get("scouting_id",""))
	if id.begins_with("career:"): return "user"
	if id.begins_with("career-world:"): return id.get_slice(":",2)
	return ""

func career_count(index: int, key: String, simulated:=false, block_out_kill:=false) -> void:
	if warmup_hitter>=0: return
	if index<0 or index>=players.size(): return
	if track_match_report: match_report.count(report_player(index),key,block_out_kill)
	if CareerSession.season_fixture.is_empty() and not StorySession.career_scrimmage: return
	var id := career_player_id(index)
	if id.is_empty(): return
	var stats: Dictionary = career_stat_lines.get_or_add(id,{})
	var prior_notice:=grade_notice if is_equal_approx(grade_notice_until,match_clock+5.) else ""
	CareerSession.Season.count_graded_event(stats,key,block_out_kill)
	if id=="user": user_grade_revision+=1
	if not simulated and id=="user" and not CareerSession.season_fixture.is_empty() and CareerSession.Season.Accolades.has(key):
		var world:Dictionary=CareerSession.data.get_value("seasons",CareerSession.athlete_id,{})
		var total:=int(world.get("players",{}).get("user",{}).get("career",{}).get(key,0))+int(stats[key])
		if total>0 and (total & (total-1))==0:
			career_milestone.emit(CareerSession.Season.Accolades[key],total,CareerSession.Season.milestone_reward(total))
	if not simulated and id=="user" and GRADE_PLAYS.has(key):
		grade_notice=GRADE_PLAYS[key]
		grade_notice_until=match_clock+5.
		if key!="set_stuffed" and not prior_notice.is_empty(): grade_notice=prior_notice.get_slice("\n",prior_notice.count("\n"))+"\n"+grade_notice

func credit_in_play() -> void:
	if last_player<0 or last_in_play_credit==flight_number or flight_kind not in ["serve","spike"]: return
	last_in_play_credit=flight_number
	career_count(last_player,"serves_in" if flight_kind=="serve" else "attacks_in")

func credit_nearby_drop(side:int,landing:Vector3) -> void:
	var local:Vector3=frames[side].to_local(landing)
	if local.z>Net.NET_Z or not CourtDimensions.contains(local,CourtDimensions.LINE_MARGIN): return
	var nearest:=-1
	var limit_sq:=1.5*1.5
	for index in slots_for(side):
		var gap:float=(players[index].global_position-landing).slide(Vector3.UP).length_squared()
		if gap<limit_sq:
			limit_sq=gap
			nearest=index
	if nearest>=0 and nearest==attack_setter and last_was_block: return
	if nearest>=0 and nearest==set_review.get("setter",-1) and (last_was_block or flight_kind=="set"): return
	if nearest>=0: career_count(nearest,"nearby_drops")

func report_player(index: int) -> String:
	var actor := players[index]
	var id := "%d:%s"%[team(index),scouting_id(index)]
	var number: int=actor.attributes.get("jersey_number",actor.get_meta("school_jersey_number",index+1))
	var first:=not report_portraits.has(id)
	match_report.register(id,actor.display_name,number,team(index))
	if first:
		report_portraits[id]={"profile":actor.base_attributes.duplicate(true),"kit":actor.team_color}
	return id

func report_point_landing(index: int, kind: String) -> void:
	var landing := frames[team(index)].to_local(bounce_origin if bounce_end>0. else ball.global_position)
	var location := Vector2((landing.x+CourtDimensions.HALF_WIDTH)/CourtDimensions.WIDTH,
		(landing.z-Net.NET_Z)/CourtDimensions.HALF_LENGTH)
	match_report.landing(report_player(index),location.clamp(Vector2.ZERO,Vector2.ONE),kind)

func career_point(winner: int, reason: String, highlight: String) -> void:
	if (not track_match_report and CareerSession.season_fixture.is_empty()) or last_player<0: return
	if reason=="Ball down":
		if flight_kind!="serve": credit_nearby_drop(1-winner,bounce_origin if bounce_end>0. else ball.global_position)
		if winner==team(last_player): credit_in_play()
	if reason in ["Out","Outside the antenna"] and flight_kind=="spike" and not last_was_block and winner!=team(last_player):
		for blocker in pressure_blockers: career_count(blocker,"forced_attack_error")
	var touched_kill := is_deflected_kill(winner,reason)
	var winning_attack := deflected_attack if touched_kill else (previous_attacker if reason=="Block out" else last_player)
	if flight_kind=="serve" and winner==team(last_player) and reason=="Ball down":
		career_count(last_player,"aces")
		if serve_responsibility>=0 and team(serve_responsibility)!=winner: career_count(serve_responsibility,"aced_against")
		career_count(last_player,"spin_ace" if absf(spin)>4. else "float_ace")
		if track_match_report:
			match_report.offer_highlight("Ace","Ace",players[last_player].display_name,match_clock,rallies,velocity.length())
			report_point_landing(last_player,"Ace")
	if winning_attack>=0 and winner==team(winning_attack) and (touched_kill or flight_kind=="spike" and not last_was_block and reason=="Ball down" or reason=="Block out"):
		if six_on_six() and attack_route_for(winning_attack) in ["left","right"] and pin_entry_angles.has(winning_attack):
			productive_pin_angles[scouting_id(winning_attack)]=pin_entry_angles[winning_attack]
		career_count(winning_attack,"kills",false,reason=="Block out")
		if touched_kill and deflected_dump: career_count(winning_attack,"second_kill")
		if reason=="Block out":
			career_count(winning_attack,"wipe")
			career_count(last_player,"beaten_block")
		elif assigned_at_swing>=0 and assigned_at_swing!=missed_blocker_at_swing:
			career_count(assigned_at_swing,"beaten_block")
		var shot:String=attackers[winner].rally_shot
		if shot=="tip": last_point.tip_kill=true
		if shot in ["tip","roll"]: career_count(winning_attack,shot+"_kill")
		if highlight=="Bounce": career_count(winning_attack,"bounce")
		if career_setter>=0 and career_setter!=winning_attack and team(career_setter)==winner:
			career_count(career_setter,"assists")
			if career_passer>=0 and career_passer!=career_setter and team(career_passer)==winner:
				career_count(career_passer,"pass_assists")
		var route := attack_route_for(winning_attack)
		if is_back_row_opposite(winning_attack): career_count(winning_attack,"back_right_kill")
		elif route in ["left","right","middle","pipe"]: career_count(winning_attack,route+"_kill")
		var frame := frames[team(winning_attack)]
		var landing := frame.to_local(bounce_origin if bounce_end>0. else ball.global_position)
		var start := frame.to_local(previous_attack_origin)
		career_count(winning_attack,"seam" if absf(landing.x)<1.4 else ("line" if absf(landing.x-start.x)<1.8 else "cross"))
		if track_match_report:
			var title := highlight if not highlight.is_empty() else "Kill"
			match_report.offer_highlight("Kill",title,players[winning_attack].display_name,match_clock,rallies,velocity.length()+(5. if title=="Bounce" else 0.))
			if reason!="Block out": report_point_landing(winning_attack,"Kill")
	if flight_kind=="dump" and winner==team(last_player) and reason=="Ball down":
		career_count(last_player,"kills")
		career_count(last_player,"second_kill")
	var blocker:=scoring_blocker(winner,reason)
	if not set_review.is_empty() and winner==team(set_review.setter):
		set_review={}
	finish_set_review(blocker>=0,reason=="Ball down")
	if blocker>=0:
		career_count(blocker,"blocks")
		if previous_attacker>=0 and team(previous_attacker)!=winner:
			career_count(previous_attacker,"errors")
			if attack_setter>=0 and team(attack_setter)!=winner:
				career_count(attack_setter,"set_stuffed")
			if career_player_id(previous_attacker)=="user": grade_notice="− Stuff blocked · hitting error"
		if track_match_report:
			match_report.offer_highlight("Block",highlight if not highlight.is_empty() else "Point block",players[blocker].display_name,match_clock,rallies,velocity.length())
			report_point_landing(blocker,"Block")
		var teammates := 0
		for teammate in blocks:
			if team(teammate)==winner and players[teammate].position.y>.14: teammates+=1
		if teammates>=3: career_count(blocker,"triple")
	if winner!=team(last_player) and reason in ["Out","Outside the antenna","Into the net","Serve into net","Serve hit teammate","Under the net"]:
		career_count(last_player,"errors")
	if flight_kind=="spike" and reason=="Ball down" and not last_was_block and missed_blocker_at_swing>=0:
		career_count(missed_blocker_at_swing,"block_misses")

var attack_alert_flight := -1
var set_miss_alert_flight := -1
var set_attack_hitter := -1
var incident_count := 0
var lab_incidents := false
var soft_middle_flight := false
var defense_heading := {}
var defense_heading_flight := -1
var defense_turn_reported := false
var external_point_reset := false

func report_net_attack(reason:String) -> void:
	if flight_kind!="spike" and not (lab_incidents and reason=="Under the net"): return
	if last_player<0 or attack_alert_flight==flight_number: return
	attack_alert_flight=flight_number
	var kind := "under_net" if reason=="Under the net" else "hit_net"
	var point:Vector3=net_hit.get("point",ball.global_position)
	report_incident(kind,reason,last_player,point,"net_attack_alert")

func report_incident(kind:String,reason:String,player:int,point:Vector3,event:String,context:Dictionary={}) -> void:
	if not lab_incidents: return
	incident_count+=1
	var jersey:Variant=players[player].get_meta("school_jersey_number",player)
	var details:Dictionary={"type":kind,"reason":reason,"ball":Trace.json_value(point),"flight":flight_kind,
		"net":net_hit.get("kind",""),"time":match_clock,"jersey":jersey,"player":player,
		"speed_kmh":velocity.length()*3.6,"decision":attack_decision,"recorded_at":Time.get_datetime_string_from_system()}
	details.merge(context)
	var clip_path:=GameRecording.save_incident_clip(details)
	details["clip"]=ProjectSettings.globalize_path(clip_path) if not clip_path.is_empty() else ""
	trace.write(event,match_clock,details,true)
	incident_detected.emit(details)

func report_missed_set(hitter:int,reason:String) -> void:
	if not lab_incidents or flight_kind!="set" or hitter<0 or hitter!=set_attack_hitter:
		return
	if set_miss_alert_flight==flight_number: return
	set_miss_alert_flight=flight_number
	var driver:=attackers[team(hitter)]
	report_incident("missed_set_attack",reason,hitter,ball.global_position,"missed_set_attack_alert",{
		"setter":last_player,"set_decision":set_decision,"target":Trace.json_value(driver.rally_set_target),
		"tempo":actual_tempo,"swing_started":is_finite(driver.swing_drive_started),
		"contact_eta":driver.pin_arrival,"hitter_position":Trace.json_value(players[hitter].position)
	})

signal set_completed
signal foot_fault_called

func simulate_bench_point() -> void:
	if phase==Phase.FINISHED: return
	if phase==Phase.DEAD:
		begin_point()
		return
	var strength := Vector2.ZERO
	for side in 2:
		for index in slots_for(side):
			var actor:=players[index]
			var attack:=float(actor.effective_rating("Arm swing"))*.55+float(actor.effective_rating("Spike placement"))*.45
			var control:=float(actor.effective_rating("Hand setting")) if lineup_role(index)==0 else float(actor.effective_rating("Forearm reception"))
			var defense:=float(actor.effective_rating("Blocking")) if active_identities.get(index,-1)!=6 else float(actor.effective_rating("Forearm defense"))
			strength[side]+=(attack*.35+control*.30+defense*.20+actor.effective_rating("Volleyball IQ")*.15)/count_for(side)
	var server:=server_index()
	var serving_side:=service_team
	var winner := 0 if randf()<clampf(.5+(strength.x-strength.y)*.005,.18,.82) else 1
	score[winner]+=1
	rallies+=1
	if winner!=service_team:
		service_team=winner
		setter_zones[winner]=posmod(setter_zones[winner]-2,6)+1
		server_slot[winner]=rotation_server(winner)
	lost_point_runs[winner]=0
	lost_point_runs[1-winner]+=1
	last_point={"winner":winner,"reason":"Simulated rally","time":match_clock}
	var roll:=randf()
	if winner==serving_side and roll<.10:
		career_count(server,"aces",true)
	elif roll>.86:
		career_count(slots_for(1-winner).pick_random(),"errors",true)
	else:
		var eligible:=slots_for(winner).filter(func(i:int): return active_identities.get(i,-1)!=6 and lineup_role(i)!=0)
		if not eligible.is_empty():
			var scorer:int=eligible.pick_random()
			career_count(scorer,"attack_attempts",true)
			career_count(scorer,"kills",true)
			var setter:=choose_setter(winner,scorer)
			if setter>=0: career_count(setter,"assists",true)
	phase=Phase.DEAD
	var set_won:bool=score[winner]>=win_score and score[winner]-score[1-winner]>=2
	if set_won:
		sets_won[winner]+=1
		if track_match_report: match_report.finish_set(score)
		between_sets=sets_won[winner]<sets_to_win
		if not between_sets:
			phase=Phase.FINISHED
			match_report.winner=winner
	update_score()
	if set_won: set_completed.emit()
	if phase!=Phase.FINISHED: begin_point()

func award(side: int, reason: String) -> void:
	if phase != Phase.LIVE: return
	if warmup_hitter>=0:
		warmup_result={"hitter":last_player,"highlight":highlight_kind(side,reason),"speed":velocity.length(),"depth":absf(bounce_origin.z-Net.NET_Z),"rise":bounce_velocity.y}
		if bounce_end<=0. and elapsed<flight_end(): dead_flight_from=elapsed
		for driver in attackers:
			if driver.enabled and driver.stage==driver.Stage.SET: driver.stage=driver.Stage.MISS
		if manual: attackers[0].swing_target.hide()
		phase=Phase.DEAD
		dead_age=0.
		return
	if reason in ["Out","Outside the antenna"] and flight_kind=="spike" and last_player>=0 and not last_was_block:
		var flight_point_ := bounce_origin if bounce_end>0. else ball.global_position
		var x := frames[team(last_player)].to_local(flight_point_).x
		if absf(x)>CourtDimensions.HALF_WIDTH+CourtDimensions.LINE_MARGIN: wide_attack_miss[last_player]=signf(x)
	if reason in ["Out","Outside the antenna"] and last_was_block:
		remember_pin_tool(last_player,previous_attacker,origin)
		reason = "Block out"
	if not scouted_attack.is_empty():
		var won := side==int(scouted_attack.side)
		if reason=="Block out" and won: finish_scouted_attack(1)
		elif scouted_attack.blocked: finish_scouted_attack(2)
		elif won and scouted_attack.dig_attempt and reason in ["Ball down","Out","Outside the antenna"]: finish_scouted_attack(0)
		elif won and reason in ["Ball down","Wall"]: finish_scouted_attack(0,bounce_origin if bounce_end>0. else Vector3.INF)
		elif not won: finish_scouted_attack(3)
		else: finish_scouted_attack(4)
	if not pin_depth_trial.is_empty():
		var won := side==team(pin_depth_trial.hitter) and reason in ["Ball down","Block out"]
		finish_pin_depth(1. if won and pin_depth_trial.struck else 0.)
	if attacking_31_side==side: scored_31[side]+=1
	if reason=="Ball down" and last_player>=0 and side!=team(last_player):
		if set_attack_hitter>=0 and is_finite(attackers[team(set_attack_hitter)].swing_drive_started):
			scout_missed_attack(set_attack_hitter,attackers[team(set_attack_hitter)])
		report_missed_set(set_attack_hitter,"Set landed without an attack touch")
	if flight_kind=="set" and manual and set_attack_hitter==0 and is_human(0):
		var error: float=manual.spike_error
		var driver:=attackers[0]
		var diagnosis:="No release"
		var held_lanes: Array[int]=manual.spike_hold.buttons
		if is_finite(error):
			diagnosis="Missed contact" if manual.attack_release_valid() else ("Released early" if error<0. else "Released late")
		elif not held_lanes.is_empty():
			diagnosis="Held past contact"
		trace.write("human_attack_miss",match_clock,{"reason":diagnosis,"release_ms":error*1000.,
			"held_lanes":held_lanes,"aim_lane":manual.attack_lane,"nearest_palm_m":driver.nearest_swing_palm,
			"swept_contact_found":driver.swept_contact_found},true)
		if exhibition or six_on_six(): record_action_timing(0,"Attack",{"grade":diagnosis,"missed":true})
		else: ContactTiming.display("Attack · "+diagnosis,Color("ff998a"))
	finish_mapped_receive_pose()
	finish_mapped_receive_pose(backup_reception)
	if manual and side!=0 and manual.reception.eligible(self) and is_finite(manual.reception.closest_receive_gap):
		var action := "Dig" if defensive_ball() else "Reception"
		var gap: float=manual.reception.closest_receive_gap
		var grade: String=manual.reception.miss_grade
		var result := "Out of reach" if gap>0. else "Missed"
		if exhibition or six_on_six(): record_action_timing(0,action,{"grade":grade,"detail":result,"missed":true})
		else: ContactTiming.missed_reception(manual.reception.miss_offset,gap,action,grade)
	lost_point_runs[side]=0
	lost_point_runs[1-side]+=1
	score[side] += 1
	if not cpu_policy.current_jump_serve.is_empty() and cpu_policy.applied[service_team].has("serve type"):
		var reward:=.60 if side==service_team else .40
		if flight_kind=="serve": reward=1.0 if side==service_team else 0.0
		cpu_policy.observe_jump_serve(reward)
	cpu_policy.finish_point(side)
	rallies += 1
	if rallies%8==0: scouting.flush()
	dead_age = 0.0
	if manual: attackers[0].swing_target.hide()
	if bounce_end <= 0.0 and elapsed < flight_end(): dead_flight_from = elapsed
	last_point = {"reason":reason,"ball":Trace.json_value(ball.global_position),"flight":flight_kind,
		"net":net_hit.get("kind",""),"winner":side,"time":match_clock}
	if long_set_this_rally: last_point.long_set=true
	if head_hit_this_rally: last_point.head_hit=true
	if unblocked_attack_this_rally: last_point.unblocked_attack=true
	if flight_kind=="spike" and reason in ["Out","Outside the antenna"] and not last_was_block and last_strike_kmh>=70.:
		last_point.hard_attack_out=true
	var highlight := highlight_kind(side,reason)
	if highlight=="Spin serve ace" and serve.get_script()==SERVES[TOPSPIN_SERVE] and last_strike_kmh>=90.: last_point.fast_spin_ace=true
	InteractionTrace.begin_work()
	career_point(side,reason,highlight)
	InteractionTrace.end_work("point_career_credit")
	if side != service_team:
		service_team = side
		if six_on_six():
			setter_zones[side]=posmod(setter_zones[side]-2,6)+1
			server_slot[side]=rotation_server(side)
		elif rallies > 0: server_slot[side] = (int(server_slot[side])+1)%count_for(side)
	last_point.highlight_actor=deflected_attack if deflected_attack>=0 and team(deflected_attack)==side else (previous_attacker if reason=="Block out" else last_player)
	if highlight=="Stuff block": last_point.highlight_actor=scoring_blocker(side,reason)
	if not highlight.is_empty():
		last_point["highlight"]=highlight
		last_point["speed_kmh"]=last_strike_kmh if last_strike_kmh>0. and highlight!="Stuff block" else velocity.length()*3.6
		last_point["down_speed"]=maxf(0.,-velocity.y)
		last_point["bounce_rise_speed"]=bounce_velocity.y
	if exhibition and DisplayServer.get_name()!="headless":
		if not highlight.is_empty():
			pending_highlight={"type":highlight,"highlight":highlight,"drill":"Match","time":match_clock,"point":rallies,"speed":.25}
			var view := get_viewport().get_camera_3d()
			if view:
				pending_highlight["camera"]=view.global_transform
				pending_highlight["fov"]=view.fov
	trace.write("point",match_clock,last_point,true)
	if reason in ["Into the net","Under the net"]: report_net_attack(reason)
	for driver in attackers:
		if driver.enabled and driver.stage == driver.Stage.SET:
			driver.stage = driver.Stage.MISS
	for index in players.size():
		if not owns_action(index) and not recoveries.has(index): begin_recovery(index)
	var set_won:bool=score[side]>=win_score and score[side]-score[1-side]>=2
	if set_won:
		last_point.set_winner=true
		for index in players.size(): career_count(index,"set_win" if team(index)==side else "set_loss")
		sets_won[side]+=1
		if track_match_report: match_report.finish_set(score)
	update_score()
	if set_won and sets_won[side]<sets_to_win:
		phase=Phase.DEAD
		between_sets=true
		info.text="%s wins set %d"%( [side_names[side],sets_won.x+sets_won.y] )
	elif set_won:
		phase = Phase.FINISHED
		match_report.winner=side
		scouting.flush()
		remember_opponent_reads()
		if cpu_policy.demo_recording:
			var error: Error = cpu_policy.save_demo(team_size,spectator,carried_shot_reads)
			trace.write("demo_learning_saved",match_clock,{"error":error},true)
			if error != OK: push_warning("Could not save Demo Match learning: "+error_string(error))
		var winner := str(side_names[side])+" wins"
		info.text = winner if exhibition else winner+("\nRematch starting soon" if auto_rematch and spectator else "\nUse Reset Match to play again")
	else:
		phase = Phase.DEAD
		var winner := str(side_names[side])+" point"
		info.text = winner+"  |  "+reason

	if set_won: set_completed.emit()

func reset_receives() -> void:
	if not backup_reception.motion.is_empty(): finish_mapped_receive_pose(backup_reception)
	backup_digger=-1
	backup_read_at=0.
	backup_contact_at=INF
	receive_animation_labels.clear()
	dig_switch_at = -INF
	rear_chaser = -1
	middle_set_takeover = -1
	backshuffle_receiver = -1
	setter_chasing = -1
	held_ball = false
	cpu_second_spike = false
	for bump in platforms:
		bump.reset()
		bump.knee_bend_depth = 0.0
		bump.hide()
	cpu_choice = -1
	cpu_dump = false
	cpu_fake_dump = false
	jump_set_started.fill(false)
	next_touch_cue = INF
	requested = -1
	request_age = -INF

# One creation grade per delivered set. Keep official assists separate.
var set_review:Dictionary={}

func review_delivery(setter:int,hitter:int,start:Vector3,pin:Vector3) -> void:
	set_review={}
	if setter<0 or hitter<0 or setter==hitter or not six_on_six() or lineup_role(setter)!=0 or team(setter)!=team(hitter): return
	if not pin.is_finite() or pin==Vector3.ZERO: return
	var frame:=frames[team(setter)]
	set_review={"setter":setter,"hitter":hitter,"flight":flight_number+1,
		"inside":preload("res://scripts/setter_playbook.gd").in_system(frame.to_local(start)),
		"error":0.,"swung":false,"wall":0,"pin":pin}

func review_chance(hitter:int,point:Vector3,wall:int) -> void:
	if set_review.is_empty() or set_review.swung: return
	if flight_kind!="set" or set_review.flight!=flight_number or hitter!=set_review.hitter or career_setter!=set_review.setter:
		set_review={}
		return
	set_review.swung=true
	set_review.wall=wall
	if set_review.error>.85 and set_review.inside: return
	if point.y<Net.NET_TOP+.05 or point.slide(Vector3.UP).distance_to(set_review.pin.slide(Vector3.UP))>1.1: return
	if not set_review.inside: career_count(set_review.setter,"set_rescue")
	elif wall==0: career_count(set_review.setter,"set_open")
	elif wall==1: career_count(set_review.setter,"set_single")

func finish_set_review(stuffed:bool,down:bool=false) -> void:
	var review:=set_review
	set_review={}
	if review.is_empty() or not review.inside or review.error<=.85: return
	if review.swung:
		if not stuffed: career_count(review.setter,"set_off_target")
	elif down and review.flight==flight_number and flight_kind=="set":
		career_count(review.setter,"set_unreachable")

func track_assist_chain(kind: String, from: int) -> void:
	if kind=="set":
		career_setter=from
		career_passer=last_player if flight_kind=="pass" else -1
	elif kind=="free" and last_was_block:
		# A deflection over the net still belongs to the original attack.
		pass
	elif kind not in ["block","spike"]:
		career_setter=-1
		career_passer=-1
	elif kind=="spike" and flight_kind!="set":
		career_setter=-1
		career_passer=-1

func setter_plant_depth(index:int) -> float:
	var frame:=frames[team(index)]
	var rig:Skeleton3D=players[index].skeleton
	var depth:=-INF
	for foot in ["foot_l","foot_r","ball_l","ball_r"]:
		var bone:=rig.find_bone(foot)
		if bone>=0:
			var world:=rig.to_global(rig.get_bone_global_pose(bone).origin)
			depth=maxf(depth,frame.to_local(world).z+.07)
	return depth if is_finite(depth) else players[index].position.z

func back_attack_candidate(index:int,height:float,depth:float) -> bool:
	return back_row_setter(index) and depth>=Net.NET_Z-3.-.00001 and height>Net.NET_TOP+Net.RADIUS+.00001

func complete_back_attack(opponent:=-1) -> bool:
	if pending_back_attack<0 or phase!=Phase.LIVE: return false
	var side:=pending_back_attack
	if opponent>=0:
		if team(opponent)==side: return false
	elif frames[side].to_local(ball.global_position).z<Net.NET_Z+Net.RADIUS: return false
	pending_back_attack=-1
	award(1-side,"Back-row attack")
	return true

func launch(point: Vector3, motion: Vector3, kind: String, from: int, spin_rate := 0.0, hitter := -1, set_pin := Vector3.ZERO, feed_acceleration := Vector3.INF, angular_spin := Vector3.INF, pace_includes_stamina := false, diving_outlet := false, quick_contact_time := -1.) -> void:
	# A contact can replace the flight inside a decision callback.
	sharing_flight_reads=false
	cached_arc_number=-1
	overpass_crossing_known=false
	route_reads.clear()
	defense_look_ticks.fill(-1)
	release_tick=-1
	sharing_position_reads=false
	if from>=0 and complete_back_attack(from): return
	pending_back_attack=-1
	# Returned blocks travel as free balls for possession, but cover is a reaction to a block.
	block_deflection=kind in ["block","returned_block"]
	if kind=="returned_block": kind="free"
	if from>=0 and (kind=="spike" or (kind=="serve" and not motion.slide(Vector3.UP).is_zero_approx())): mark_strike(from,point)
	if kind in ["set","dump","free","spike"] and from>=0 and back_row_setter(from):
		var depth:float=setter_plants[from] if (set_jumps[from].active or (cpu_second_spike and kind=="spike")) and setter_plants.has(from) else setter_plant_depth(from)
		if back_attack_candidate(from,point.y,depth): pending_back_attack=team(from)
	if kind=="set" and from>=0:
		if hitter>=0 and set_pin!=Vector3.ZERO and (set_pin-point).slide(Vector3.UP).length()>=7.: long_set_this_rally=true
		cover_starts.clear()
		for teammate:int in slots_for(team(from)):
			cover_starts[teammate]=players[teammate].global_position
	elif kind=="spike" and from>=0 and flight_kind=="set":
		for teammate:int in cover_starts:
			if teammate==from or team(teammate)!=team(from): continue
			var here:Vector3=players[teammate].global_position
			var remaining:=here.slide(Vector3.UP).distance_to(point.slide(Vector3.UP))
			var start:Vector3=cover_starts[teammate]
			if remaining<=3.5 and start.slide(Vector3.UP).distance_to(point.slide(Vector3.UP))-remaining>=.55:
				career_count(teammate,"cover_attempt")
	if kind!="set": cover_starts.clear()
	# Keep the attacking touch through one opposing reception. A second play ends the claim.
	covered_block=last_block_contact if last_block_contact>=0 and from>=0 and team(last_block_contact)!=team(from) and kind in ["pass","free"] else -1
	last_block_contact=from if last_was_block and kind in ["block","free"] else -1
	var defensive_touch:=flight_kind in ["spike","dump"] and last_player>=0 and from>=0 and team(from)!=team(last_player) and kind in ["pass","free","block"]
	deflected_attack=last_player if defensive_touch else -1
	deflected_dump=defensive_touch and flight_kind=="dump"
	if kind=="set":
		finish_set_review(false)
		review_delivery(from,hitter,point,set_pin)
	elif kind=="serve": set_review={}
	elif kind not in ["block","spike"] and not last_was_block and not defensive_touch: finish_set_review(false)
	if not defensive_touch: track_assist_chain(kind,from)
	set_strike_pace.clear()
	if kind in ["serve","pass","set"]: scouting_coverage={}
	var pass_area := scouting_pass_area(team(from)) if kind=="spike" and from>=0 else 0
	if not scouted_attack.is_empty():
		if last_was_block and kind in ["block","free"] and from>=0 and team(from)!=scouted_attack.side:
			scouted_attack.blocked=true
		elif kind=="pass" and flight_kind=="spike" and from>=0 and team(from)!=scouted_attack.side:
			scouted_attack.dig_attempt=true
		else:
			finish_scouted_attack(2 if scouted_attack.blocked else 4)
	if kind in ["spike","dump"] and from>=0: career_count(from,"attack_attempts")
	if kind=="spike":
		# Preserve the actual second contact through a block and attempted cover.
		attack_setter=career_setter if career_setter>=0 and career_setter!=from and team(career_setter)==team(from) else -1
		previous_attacker=from
		previous_attack_origin=point
		missed_blocker_at_swing=-1
		if from>=0:
			var attack_side := team(from)
			var defense := 1-attack_side
			var assigned: int=defender_assignment[defense]
			var block_off: bool=manual and defense==0 and manual.block_call==manual.BlockCall.OFF
			assigned_at_swing=assigned if six_on_six() and not block_off else -1
			pressure_blockers.clear()
			for blocker:int in blocks:
				if team(blocker)==defense and players[blocker].position.y>=.14 and absf(players[blocker].global_position.x-point.x)<=1.65:
					pressure_blockers.append(blocker)
			review_chance(from,point,pressure_blockers.size())
			if pressure_blockers.is_empty(): unblocked_attack_this_rally=true
			if assigned_at_swing>=0:
				if not blocks.has(assigned) or players[assigned].position.y<.14:
					missed_blocker_at_swing=assigned
					career_count(assigned,"missed_assignments")
				elif assigned in pressure_blockers:
					career_count(assigned,"set_block")
			var closing := pressure_blockers
			closing.sort_custom(func(a:int,b:int): return players[a].global_position.x<players[b].global_position.x)
			var triple := closing.size()==3 and players[closing[1]].global_position.x-players[closing[0]].global_position.x<=1.15 and players[closing[2]].global_position.x-players[closing[1]].global_position.x<=1.15
			if triple:
				for blocker: int in closing: career_count(blocker,"triple_close")
			if six_on_six() and absf(frames[attack_side].to_local(point).x)<1.8 and closing.size()>=2:
				for blocker: int in closing:
					if blocker!=assigned: career_count(blocker,"middle_help")
			var threat := frames[attack_side].to_global(attackers[attack_side].rally_set_target) if flight_kind=="set" and expected_hitter==from else point
			released_coverage_key=shot_coverage_key(1-attack_side,from,frames[1-attack_side].to_local(threat).x)
	elif not last_was_block: previous_attacker=-1
	if six_on_six() and kind=="spike" and from>=0:
		var side:=team(from)
		attacking_31_side=side if flight_kind=="set" and expected_hitter==from and from==front_middle(side) and middle_31[side] else -1
	elif not (last_was_block and kind in ["free","block"]):
		attacking_31_side=-1
	finish_mapped_receive_pose()
	# A deflection changes the ball's flight immediately, even during a player's slide.
	for index in players.size():
		var save: RefCounted = platforms[index].low_save
		if save.active and not save.finished(elapsed): begin_recovery(index)
	if from>=0 and from<players.size():
		if kind in ["spike","block"] and attack_block_stamina.has(from): attack_block_stamina[from]=match_clock
		var athlete := players[from]
		if kind in ["serve","spike","dump","block"] and not pace_includes_stamina:
			motion*=athlete.stamina.effectiveness()
		if kind=="serve" and not is_human(from):
			record_action_timing(from,ActionTiming.serve_label(serve),ActionTiming.window(serve.swing_time-serve.contact_time(),-.28,.20,-.055,.055,true))
		if kind=="serve" and absf(spin_rate)>4. and completed_action_timing.get(from,{}).get("grade","")=="Perfect":
			career_count(from,"perfect_spin")
		if kind in ["serve","spike"]:
			var base := preload("res://scripts/swing_speed.gd").kmh(athlete)
			var endurance:float=athlete.stamina.effectiveness()
			var shot_scale := motion.length()*3.6/maxf(.001,base*endurance)
			var details:=preload("res://scripts/swing_speed.gd").ratings(athlete)+"\nShot power ×%.2f  ·  Stamina ×%.2f"%[shot_scale,endurance]
			if kind=="serve" and manual and is_human(from) and manual.service.launched:
				var shot=manual.service.curve()
				details=preload("res://scripts/serve_rules.gd").serve_speed_line(athlete,3-serve_style,manual.service.spin,shot,0.,manual.service.arc)
				ContactTiming.launch_speed(shot.velocity,details)
			else:
				ContactTiming.launch_speed(motion,details)
		athlete.stamina.spend(5. if kind in ["serve","spike","block"] else 2.)
		if stamina_actor!=from or not is_equal_approx(stamina_action_at,match_clock):
			stamina_actor=from
			stamina_name=PlayerRing.surname(athlete)
			stamina_action_at=match_clock-(.12 if kind=="serve" else 0.)
	soft_middle_flight=(
		lab_incidents and kind=="spike" and flight_kind=="set" and six_on_six()
		and from>=0 and expected_hitter==from and from==front_middle(team(from))
		and motion.length()<preload("res://scripts/gym_physics.gd").HARD_SPIKE_SPEED
	)
	if manual: manual.flight_changed(kind,from,hitter,set_pin)
	if six_on_six() and kind=="serve":
		var setting_side:=1-team(from)
		clear_service_signal(setting_side)
		for receiver in slots_for(setting_side): players[receiver].watch_ball(ball)
	interrupted_hitters.clear()
	flight_number += 1
	if six_on_six() and kind=="set" and hitter>=0: last_set_to[hitter]=flight_number
	if warmup_hitter<0 and six_on_six() and kind=="set" and hitter>=0:
		var side := team(hitter)
		if not is_human(from):
			var route:=attack_route_for(hitter)
			record_outlet(side,route)
			if route in ["left","right"] and frames[side].to_local(point).z<Net.NET_Z-MIDDLE_SET_DEPTH:
				deep_left_run[side]=deep_left_run[side]+1 if route=="left" else 0
		var rotation := setter_zones[side]
		var lane := shot_coverage_key(1-side,hitter,frames[1-side].to_local(set_pin).x)
		var row:=rotation_row(side,rotation)
		var lane_name:=attack_route_for(hitter)
		row.total+=1
		row.sets[lane_name]=int(row.sets.get(lane_name,0))+1
		row.pin_x[lane_name]=float(row.pin_x.get(lane_name,0.))+frames[1-side].to_local(set_pin).x
		scouting.record_set(scouting_id(hitter),rotation,Scouting.pass_zone(frames[side].to_local(point)),
			scouting_attack_route(hitter,lane,rotation),frames[side].to_local(set_pin))
	line_read_error=randf_range(-1.,1.)
	origin = point
	velocity = motion
	if kind=="spike": crowd_contact.emit(true)
	if kind in ["spike","dump","serve"]: last_strike_kmh=motion.length()*3.6
	elapsed = 0.0
	ball_spin = angular_spin if angular_spin.is_finite() else Flight.spin_axis(motion,"Topspin")*spin_rate
	spin = spin_rate
	flight_kind = kind
	drill_feed_acceleration = feed_acceleration
	expected_hitter = hitter
	set_attack_hitter = hitter if kind=="set" else -1
	crossed_net = false
	touched_tape = false
	duration = Flight.landing_time(origin,velocity,flight_gravity())
	net_hit = Net.first_hit(flight_point,0.0,duration)
	# Below the mesh, brushing its projected thickness cannot end a block.
	# The swept ball centre must actually cross the plane before touching down.
	if last_was_block and (net_hit.get("kind","")=="under" or (origin.z-Net.NET_Z)*velocity.z>=0.): net_hit={}
	if warmup_hitter<0 and (exhibition or six_on_six()) and kind=="spike" and from>=0:
		var side := team(from)
		var rotation := setter_zones[side] if six_on_six() else 0
		var target := frames[side].to_local(flight_point(duration)) if net_hit.is_empty() else Vector3.INF
		var intended:Vector3=attackers[side].swing_aim
		scouted_attack={"lane_name":attack_route_for(from) if six_on_six() else "", "player":scouting_id(from),"side":side,"pass_area":pass_area,
			"route":scouting_attack_route(from,released_coverage_key,rotation),"rotation":rotation,
			"target":target,"intended":intended,"blocked":false,"dig_attempt":false}
	last_player = from
	receiving_team = team(from)
	reset_receives()
	if kind == "serve": receiving_team=1-team(from)
	if kind == "serve" and not feed_acceleration.is_finite():
		var curve=manual.service.curve() if manual and is_human(from) and manual.service.launched else serve
		net_hit = curve.net_hit.duplicate()
		if not net_hit.is_empty():
			net_hit.release_point = serve.to_global(net_hit.release_point)
			net_hit.point = serve.to_global(net_hit.point)
			net_hit.velocity = serve.global_basis*net_hit.velocity
			if team(from) == 1: net_hit.side = -float(net_hit.side)
		duration = curve.planned_duration
	if kind in ["spike","free","dump"]: receiving_team = 1-team(from)
	if last_was_block and kind in ["block","free"]:
		receiving_team = 0 if path_point(flight_end()).z < Net.NET_Z else 1
	if count_for(receiving_team) >= 3 and kind == "pass" and touches == 1 and possession_team == receiving_team:
		called_this_pass=false
		set_call_used=false
		request_count=0
		cpu_set_calls.clear()
		next_cpu_call_read=.08
		rally_setter = choose_setter(receiving_team,from)
		next_setter_read=0.
		if six_on_six():
			for hitter_index:int in slots_for(receiving_team):
				if is_human(hitter_index): continue
				var id:=scouting_id(hitter_index)
				var fresh:=randf_range(-.14,.14)
				pin_entry_angles[hitter_index]=lerpf(fresh,float(productive_pin_angles.get(id,fresh)),.55)
			read_pipe(receiving_team)
			var meet:=frames[receiving_team].to_local(path_point(arrival(1.92)))
			setter_can_run_middle[receiving_team]=meet.z>=Net.NET_Z-MIDDLE_SET_DEPTH and active_identities.get(rally_setter,-1)!=6
		rally_hitter = -1
		rally_hitter = hitter_for_set(rally_setter)
	if not manual and not spectator and kind == "pass" and human_can_set() and receiving_team == 0 and match_clock-last_input_at <= 0.35:
		requested = last_input_technique
		request_age = 0.0
		queue_receive(0,requested)
	if manual:
		if kind=="pass" and from!=0 and manual.context()=="attack" and manual.owners.get(JOY_BUTTON_A)=="receive":
			call_for_set()
		manual.claim_held_target()
	if hitter >= 0:
		var side := team(hitter)
		var frame := frames[side]
		if six_on_six(): attack_block_stamina[hitter]=match_clock
		var defer_read := six_on_six() and not is_human(hitter) and not drill_spike_target.is_finite()
		var shot := Vector3(frame.to_local(set_pin).x,Flight.FLOOR,10.)
		if drill_spike_target.is_finite(): shot=frame.to_local(drill_spike_target)
		elif not defer_read or hitter!=front_middle(side): shot=choose_shot(hitter)
		attackers[side].deferred_shot_read=defer_read
		if drill_spike_target.is_finite():
			attackers[side].spike_strength = drill_spike_pace
		else: set_cpu_swing_power(hitter)
		if exhibition and roster_active: size_attack_jump(attackers[side],hitter)
		var from_back_row := six_on_six() and Formation.zone(lineup_role(hitter),setter_zones[side]) in [1,5,6]
		attackers[side].jump.plant_limit = Net.NET_Z-3.18 if from_back_row else INF
		attackers[side].cpu_c_attack=is_back_row_opposite(hitter) and not is_human(hitter)
		attackers[side].timed_human=manual!=null and is_human(hitter)
		attackers[side].timing_at_player=exhibition
		var lane := frame.to_local(set_pin)
		attackers[side].diagonal_entry=six_on_six() and diagonal_pin_entry(hitter,lane)
		var attack_route := attack_route_for(hitter) if six_on_six() else ""
		attackers[side].cpu_pin_attack=not is_human(hitter) and attack_route in ["left","right"]
		attackers[side].human_pipe_attack=is_human(hitter) and attack_route=="pipe"
		attackers[side].cpu_pipe_attack=not is_human(hitter) and attack_route=="pipe"
		attackers[side].fast_pin_set=six_on_six() and not is_human(hitter) and actual_tempo in [0,1] and (absf(frame.to_local(set_pin).x)>2.5 or (from==0 and inside_pin(hitter,lane)))
		attackers[side].human_middle_attack=is_human(hitter) and attack_route=="middle"
		attackers[side].cpu_middle_attack=six_on_six() and not is_human(hitter) and hitter==front_middle(side)
		attackers[side].middle_zero=attackers[side].cpu_middle_attack and actual_tempo==0
		var plan:Dictionary={}
		attackers[side].off_net_shovel=false
		attackers[side].controlled_outlet=diving_outlet and not is_human(hitter) and not drive_only
		if not drive_only and six_on_six() and not is_human(hitter) and not drill_spike_target.is_finite():
			var at:=frame.to_local(set_pin)
			if at.y<1.: at.y=attackers[side].set_contact_height(last_set_apex)
			var setter_contact := frame.to_local(origin)
			if attackers[side].controlled_outlet:
				shot=Vector3(clampf(-at.x*.32,-1.20,1.20),Flight.FLOOR,9.55)
				plan={"type":"Roll shot"}
				attackers[side].off_net_shovel=true
			elif attackers[side].cpu_middle_attack and quick_contact_time<=0. and setter_contact.z<Net.NET_Z-2.2 and (at-setter_contact).slide(Vector3.UP).length()<1.45:
				shot=Vector3(clampf(at.x,-3.,3.),Flight.FLOOR,8.6)
				plan={"type":"Roll shot"}
				attackers[side].off_net_shovel=true
		var attack := attackers[side]
		attack.start_set(players[hitter],frame.to_local(origin),frame.global_basis.inverse()*velocity,frame.to_local(set_pin),shot,0.0,is_human(hitter) and (manual.attack_lane>=0 if manual else space_held))
		if quick_contact_time>0.: attack.pin_arrival=quick_contact_time
		if kind=="set" and six_on_six():
			var limit := duration if net_hit.is_empty() else float(net_hit.time)
			set_strike_pace.fit(flight_point,attack.pin_arrival,limit)
			attack.use_set_strike_pace(set_strike_pace)
			duration=set_strike_pace.clock_time(duration)
			if not net_hit.is_empty():
				for stamp in ["time","release_time","end_time"]:
					net_hit[stamp]=set_strike_pace.clock_time(float(net_hit[stamp]))
			trace.write("set_strike_pace",match_clock,{"hitter":hitter,"entry":set_strike_pace.entry,"exit":set_strike_pace.exit,"contact":attack.pin_arrival})
		if not plan.is_empty():
			attackers[side].shot_plan=plan.type
			attackers[side].rally_shot="roll" if plan.type=="Roll shot" else "spike"
		elif defer_read:
			attackers[side].shot_plan=""
		if six_on_six() and hitter==front_middle(side) and quick_flight[side]==flight_number-1 and set_jumps[hitter].active:
			var driver:=attackers[side]
			var unused=driver.jump
			quick_actor[side]=-1
			driver.jump=set_jumps[hitter]
			driver.inherited_quick_jump=true
			var preparer=quick_plant[side]
			driver.plant_arm_lift_started=preparer.plant_arm_lift_started
			driver.approach_arm_transition.assign(preparer.approach_arm_transition)
			driver.camp_swing.attack_phase=preparer.camp_swing.attack_phase
			if driver.jump.elapsed>driver.jump.load_duration(): driver.inherit_quick_windup(preparer.camp_swing.last_shoulder_time)
			# The middle already loaded the swing during the pass, before the setter released it.
			driver.approach_pressed_at=driver.stage_start
			driver.approach_space_held=true
			set_jumps[hitter]=unused
			driver.takeoff_yaw=players[hitter].rotation.y
			driver.approach_intercept=frame.to_local(set_pin)
			if driver.approach_intercept.y<=1.: driver.approach_intercept.y=driver.set_contact_height(last_set_apex)
			driver.approach_expected_hit_at=driver.stage_start+driver.pin_arrival

	ball.global_position = point
	ball.show()
	update_flight_guide()

func advance_ball_spin(delta: float) -> void:
	if not ball_spin.is_zero_approx():
		ball.global_rotate(ball_spin.normalized(),TAU*ball_spin.length()*delta)

func ball_spike_gravity(rps:float) -> float:
	return Flight.GRAVITY+(Flight.spike_gravity(rps)-Flight.GRAVITY)*ball_spin_response

func flight_gravity() -> float:
	if drill_feed_acceleration.is_finite(): return -drill_feed_acceleration.y
	return ball_spike_gravity(spin) if flight_kind == "spike" else Flight.GRAVITY

func flight_point(time: float) -> Vector3:
	if flight_kind == "serve" and not drill_feed_acceleration.is_finite() and is_instance_valid(serve):
		if manual and last_player==0 and manual.service.launched: return manual.service.curve().flight_point(time)
		return serve.to_global(serve.flight_point(time))
	var acceleration := drill_feed_acceleration if drill_feed_acceleration.is_finite() else Vector3.DOWN*flight_gravity()
	return origin+velocity*time+acceleration*0.5*time*time

# Both teams read the same lanes during one positioning pass.
var sharing_position_reads := false
var position_lanes := {}
var position_stock_lanes := {}
var position_middles := Vector2i(-2,-2)
# launch() disables caching while installing the next flight and fitting its pace.
# The next live step gets a fresh cache even if a drill resets flight_number.
const MAX_FLIGHT_POINTS := 512
const MAX_FLIGHT_HEIGHTS := 128
var sharing_flight_reads := false
var reusable_arc := false
var cached_arc_number := -1
var position_path_points := {}
var position_arrivals := {}

func begin_flight_reads() -> void:
	# Serve curves depend on the server transform. Tape searches start at the
	# current tick. Neither may reuse the previous tick's sampling grid.
	reusable_arc=flight_kind!="serve" and net_hit.is_empty() and flight_gravity()>0.
	var reset := not reusable_arc or cached_arc_number!=flight_number
	if reset or position_path_points.size()>=MAX_FLIGHT_POINTS: position_path_points.clear()
	if reset or position_arrivals.size()>=MAX_FLIGHT_HEIGHTS: position_arrivals.clear()
	cached_arc_number=flight_number if reusable_arc else -1
	sharing_flight_reads=true

func path_point(time: float) -> Vector3:
	if sharing_flight_reads:
		if not position_path_points.has(time):
			position_path_points[time]=calculate_path_point(time)
		return position_path_points[time]
	return calculate_path_point(time)

func calculate_path_point(time: float) -> Vector3:
	if not net_hit.is_empty() and time >= float(net_hit.time): return Net.after_hit(net_hit,time)
	return flight_point(set_strike_pace.arc_time(time))

func flight_end() -> float:
	return duration if net_hit.is_empty() else float(net_hit.end_time)

func toward_incoming(index: int, point: Vector3) -> Vector3:
	var local := frames[team(index)].global_basis.inverse()*(path_point(maxf(0.0,elapsed-0.10))-point)
	return local.slide(Vector3.UP).normalized()

func choose_shot(index: int, contact := Vector3.INF, block_at := Vector3.INF, previous_shot := Vector3.INF) -> Vector3:
	if is_human(index) and aim_point.is_finite() and aim_point.z > Net.NET_Z:
		return Vector3(clampf(aim_point.x,-6.5,6.5),Flight.FLOOR,clampf(aim_point.z,4.5,15.0))
	var side := team(index)
	var frame := frames[side]
	if not is_human(index) and cpu_is_setting(index):
		var release:=contact if contact.is_finite() else frame.to_local(path_point(arrival(1.92)))
		return open_dump_target(index,release)
	var defending := 1-side
	var blocker: int = defender_assignment[defending]
	var defender := partner_of(blocker) if count_for(defending) == 2 and blocker >= 0 else first_on(defending)
	if defender == blocker: defender += 1
	var backcourt := frame.to_local(players[defender].global_position)
	if not contact.is_finite():
		var lane := attack_lane_for(index) if six_on_six() else Vector3.INF
		if lane.is_finite() and diagonal_pin_entry(index,lane):
			return Vector3(-signf(lane.x)*3.35,Flight.FLOOR,12.)
		return Vector3(clampf(-backcourt.x,-3.8,3.8),Flight.FLOOR,10.7)
	var best := Vector3(0.0,Flight.FLOOR,10.7)
	var best_score := -INF
	var cpu_attacker := not is_human(index)
	var depth_bias := cpu_policy.choose(side,"attack depth",[0,-1,1],0) if cpu_attacker else 0
	var lanes: Array[float] = [-4.02,-2.55,0.0,2.55,4.02]
	var line_x := clampf(contact.x,-4.02,4.02)
	if absf(contact.x) > 2.4: lanes.append(line_x)
	for x in lanes:
		for depth in [5.2,6.55,7.35,9.8,12.1]:
			var target := Vector3(x,Flight.FLOOR,depth)
			var crossing := lane_at_depth(contact,target,Net.NET_Z)
			if absf(crossing) > CourtDimensions.HALF_WIDTH-Net.RADIUS-.12: continue
			var defender_gap := (target-backcourt).slide(Vector3.UP).length()
			if count_for(defending) >= 3:
				for index_ in slots_for(defending):
					if index_ == blocker: continue
					var cover := frame.to_local(players[index_].global_position)
					defender_gap = minf(defender_gap,(target-cover).slide(Vector3.UP).length())
			var shot_score := minf(5.0,defender_gap)*0.19
			shot_score -= absf(x)*0.038
			if previous_shot.is_finite():
				var change := (target-contact).slide(Vector3.UP).angle_to((previous_shot-contact).slide(Vector3.UP))
				shot_score -= change*0.55
			var clear_block := 1.0
			if block_at.is_finite():
				var through := lane_at_depth(contact,target,block_at.z)
				var gap := absf(through-block_at.x)
				clear_block = smoothstep(0.65,1.2,gap)
				shot_score += minf(1.6,gap)*3.4
				shot_score -= 1.6*(1.0-smoothstep(0.22,0.66,gap))
			var distance := (target-contact).slide(Vector3.UP).length()
			var travel := distance/maxf(6.0,22.0*spike_strength)
			var net_time := travel*clampf((Net.NET_Z-contact.z)/(depth-contact.z),0.0,1.0)
			var net_height := lerpf(contact.y,Flight.FLOOR,net_time/travel)+0.5*ball_spike_gravity(9.0)*net_time*(travel-net_time)
			shot_score -= 17.0*(1.0-smoothstep(Net.NET_TOP+Net.RADIUS,Net.NET_TOP+0.25,net_height))
			var near_pin := smoothstep(1.9,3.0,absf(contact.x))
			var down_line := 1.0-smoothstep(0.28,1.25,absf(target.x-line_x))
			var open_line := smoothstep(1.55,3.0,defender_gap)*clear_block
			var safe_line := smoothstep(Net.NET_TOP+0.24,Net.NET_TOP+0.43,net_height)
			shot_score += 2.05*near_pin*down_line*open_line*safe_line
			if depth < Net.NET_Z+3.0:
				var clearance := smoothstep(Net.NET_TOP+0.25,Net.NET_TOP+0.47,net_height)
				var open_floor := smoothstep(1.3,2.8,defender_gap)
				var closeness := 1.0-smoothstep(1.60,7.10,distance)
				shot_score += (0.75+1.85*closeness)*clearance*clear_block*open_floor
				if cpu_attacker:
					var steepness := smoothstep(.25,.65,(contact.y-Flight.FLOOR)/maxf(distance,.01))
					shot_score += 3.0*steepness*clearance*clear_block*open_floor
			if depth_bias != 0:
				shot_score += depth_bias*0.23*clampf((depth-8.0)/3.0,-1.0,1.0)
			if shot_score > best_score:
				best_score = shot_score
				best = target
	return best

func cpu_spike_has_lane(contact: Vector3) -> bool:
	if contact.z >= Net.NET_Z: return false
	for x in [-4.02,0.0,4.02]:
		for depth in [5.2,7.35,9.8,12.1]:
			var target := Vector3(x,Flight.FLOOR,depth)
			var fraction: float = (Net.NET_Z-contact.z)/(depth-contact.z)
			if absf(lerpf(contact.x,x,fraction)) > CourtDimensions.HALF_WIDTH-Net.RADIUS-.12: continue
			var speed := maxf(7.0,22.0*spike_strength)*0.64
			var time := (target-contact).slide(Vector3.UP).length()/speed
			var height := lerpf(contact.y,Flight.FLOOR,fraction)+0.5*ball_spike_gravity(9.0)*time*time*fraction*(1.0-fraction)
			if height >= Net.NET_TOP+Net.RADIUS: return true
	return false

func free_ball_motion(contact: Vector3, planned: Vector3) -> Vector3:
	var landing := Flight.landing_time(contact,planned)
	if planned.z > 0.01:
		var cross := (Net.NET_Z-contact.z)/planned.z
		var at_net := contact+planned*cross+Vector3.DOWN*0.5*Flight.GRAVITY*cross*cross
		var finish := contact+planned*landing
		if cross > 0.0 and cross < landing and absf(at_net.x) < CourtDimensions.HALF_WIDTH-Net.RADIUS-.12 and at_net.y > Net.NET_TOP+Net.RADIUS and absf(finish.x) <= CourtDimensions.HALF_WIDTH-.15 and finish.z <= 12.8:
			return planned
	if contact.z >= Net.NET_Z: return planned
	for depth in [9.8,7.0,5.05]:
		var fraction: float = (Net.NET_Z-contact.z)/(depth-contact.z)
		var x := clampf(-contact.x*0.64,-4.0,4.0)
		if absf(lerpf(contact.x,x,fraction)) > CourtDimensions.HALF_WIDTH-Net.RADIUS-.12: continue
		var clearance := Net.NET_TOP+Net.RADIUS+0.22-lerpf(contact.y,Flight.FLOOR,fraction)
		var time := maxf(1.10,sqrt(maxf(0.0,2.0*clearance/(Flight.GRAVITY*fraction*(1.0-fraction)))))
		return (Vector3(x,Flight.FLOOR,depth)-contact)/time+Vector3.UP*0.5*Flight.GRAVITY*time
	return planned

func can_touch(index: int, block := false) -> bool:
	if phase != Phase.LIVE or committed_middle_on_dump(index) or (not block and cannot_cover_own_attack(index)): return false
	var side := team(index)
	if flight_kind=="serve" and (last_player<0 or side==team(last_player)): return false
	if ball.global_position.y<Net.NET_BOTTOM-Net.RADIUS and frames[side].to_local(ball.global_position).z>Net.NET_Z+Net.RADIUS:
		return false
	if block:
		possession_team=side
		touches=0
		last_was_block=true
		return true
	if side != possession_team:
		possession_team = side
		touches = 0
	elif index == last_player and not last_was_block:
		award(1-side,"Double contact")
		return false
	if touches == 0:
		if side==service_team: pending_pin_exchange.clear()
		first_ball_source="block" if last_was_block else flight_kind
		transition_possession[side]=first_ball_source not in ["serve","free"]
	if touches == 3:
		award(1-side,"Four contacts")
		return false
	touches += 1
	last_was_block = block
	return true

func committed_middle_on_dump(index: int) -> bool:
	if flight_kind != "dump" or not blocks.has(index): return false
	var block = blocks[index]
	return block.committed_to_hitter and block.age >= Block.START and block.age < Block.START+Block.AIR

func cannot_cover_own_attack(index:int) -> bool:
	return last_was_block and index>=0 and index==previous_attacker

func set_cpu_swing_power(hitter: int) -> void:
	var side := team(hitter)
	var effort := cpu_policy.choose(side,"attack effort",[0,1,2],0) if not is_human(hitter) else 0
	var power := preload("res://scripts/swing_speed.gd").rested_kmh(players[hitter])/(3.6*27.)
	var comeback := 1.+.04*mini(lost_point_runs[side],3) if Player.Profile.Perks.active(players[hitter].attributes,"Confidence") else 1.
	attackers[side].spike_strength = spike_strength*(1.0-0.075*effort)*power*poise_multiplier(hitter)*comeback

func on_spike(actor: Node3D, point: Vector3, motion: Vector3, spin_rate: float) -> void:
	var index := players.find(actor)
	if index < 0 or not can_touch(index): return
	if pin_depth_trial.get("hitter",-1)==index: pin_depth_trial["struck"]=true
	if manual and is_human(index) and attackers[0].rally_shot in ["tip","roll"]:
		var tip:bool=attackers[0].rally_shot=="tip"
		var target:Vector3=manual.aim
		var flight:=preload("res://scripts/attacking_camp.gd").soft_shot_duration(point,target,tip)
		spin_rate=0. if tip else 2./.52
		motion=(target-point)/flight+Vector3.UP*.5*ball_spike_gravity(spin_rate)*flight
	var mistimed:=false
	if manual and is_human(index) and attackers[0].rally_shot=="spike":
		var error:float=manual.spike_error
		mistimed=Flight.black_timing(error,manual.Attack.EARLY_LIMIT,manual.Attack.LATE_LIMIT)
		if mistimed:
			var frame:=frames[team(index)]
			spin_rate=2.
			var planned:=frame.global_basis.inverse()*motion
			var swing:Vector3=attackers[0].strike_sample.get("hand_velocity",planned)
			motion=frame.global_basis*Flight.mistimed_velocity(swing,planned,preload("res://scripts/swing_speed.gd").kmh(actor)/3.6,error<0.)
	if drill_spike_target.is_finite():
		play_touch(motion.length()>=preload("res://scripts/gym_physics.gd").HARD_SPIKE_SPEED)
		observe_opponent_shot(1-team(index),point,motion,spin_rate,index)
		stroke = "Spike"
		launch(point,motion,"spike",index,spin_rate)
		return
	stroke = "Second-ball spike" if cpu_second_spike and overpass_flight != flight_number else "Spike"
	if manual and is_human(index) and attackers[0].rally_shot!="spike": stroke=attackers[0].rally_shot.capitalize()
	if not is_human(index):
		var frame := frames[team(index)]
		var start := frame.to_local(point)
		var local_motion := frame.global_basis.inverse()*motion*float(actor.stamina.effectiveness())
		var planned_motion := local_motion
		var shot: Vector3 = attackers[team(index)].swing_aim
		var drive:=attackers[team(index)]
		var original_plan:String=drive.shot_plan
		var part: int=drive.strike_sample.get("part",0)
		var drive_threshold := .44 if high_pin_attack(team(index),start) else .78
		var drive_hand:bool=part==0 or drive.strike_sample.get("solid_player_drive",false)
		var clean:bool=drive.strike_sample.is_empty() or (drive_hand and drive.release_transfer>=drive_threshold)
		var tactic := {}
		if drive.rally_shot=="roll" and original_plan=="Roll shot" and not drive.controlled_outlet and not drive.strike_sample.is_empty():
			tactic=CpuShots.planned_roll(start,shot)
		elif clean and not drive.controlled_outlet:
			tactic=choose_contact_attack(index,start,shot,local_motion,spin_rate,true)
		var reaimed := false
		var needs_alternative: bool = tactic.get("type","")=="Roll shot" and not tactic.get("change_of_pace",false)
		if tactic.is_empty():
			var blockers := 0
			if six_on_six():
				for blocker:int in blocks:
					if team(blocker)!=team(index) and not blocks[blocker].overpass_swing and blocks[blocker].age>Block.START:
						blockers+=1
			needs_alternative=not clean or blockers>=2 or not CpuShots.playable_drive(start,local_motion,ball_spike_gravity(spin_rate))
		var can_reaim:bool=drive_hand and not drive.strike_sample.is_empty() and not drive.off_net_shovel and not drive.controlled_outlet and drive.rally_shot!="tip"
		# Occasionally trust the original swing on a close line call. The actual
		# hand release must clear the tape and be within a ball length of a line.
		var trust_swing:=false
		if exhibition and six_on_six() and clean and stroke=="Spike" and drive.rally_shot=="spike" and not drive_only:
			var gravity:=ball_spike_gravity(spin_rate)
			if CpuShots.close_line_miss(start,local_motion,gravity) and randf()<.04:
				trust_swing=true
				tactic={}
		if needs_alternative and can_reaim and not trust_swing:
			var stamina:float=actor.stamina.effectiveness()
			var intended_speed:float=drive.intended_release_speed
			var palm := {"sample":drive.strike_sample,"speed":intended_speed,"stamina":stamina}
			var speed_limit := maxf(local_motion.length(),intended_speed*stamina)
			var alternative := choose_contact_attack(index,start,shot,Vector3.BACK*speed_limit,spin_rate,true,-1,INF,palm)
			if not alternative.is_empty():
				tactic=alternative
				reaimed=true
		if drive.controlled_outlet: stroke="Roll shot"
		if not tactic.is_empty():
			local_motion = tactic.motion
			drive.shot_plan=tactic.type
			spin_rate=tactic.get("spin",spin_rate)
			if tactic.type in ["Tip","Roll shot"]:
				stroke=tactic.type
				drive.rally_shot="tip" if stroke=="Tip" else "roll"
			trace.write("cpu_attack_choice",match_clock,{"type":tactic.type,"contact":start,"target":tactic.target,"motion":local_motion,"reaimed_from_palm":reaimed})
		var glancing_pin_palm: bool = absf(start.x)>2.5 and part==0 and drive.release_transfer>=.24
		var controlled_palm: bool = drive.controlled_outlet and part==0 and drive.release_transfer>=.16
		# A fingertip drive that is still moving forward can clear a marginal tape hit
		# by pitching up at the same speed along the original shot direction.
		var tip_drive:bool=part==1 and not drive_hand and not drive.cpu_middle_attack and drive.shot_plan not in ["Tip","Wipe block"]
		if tip_drive or clean or glancing_pin_palm or controlled_palm or (part==0 and drive.release_transfer>=.48):
			local_motion=CpuShots.lift_over_tape(start,local_motion,ball_spike_gravity(spin_rate),30 if tip_drive else 15)
		if not trust_swing and not drive_only and six_on_six() and part==0 and drive.shot_plan not in ["Wipe block","Tip","Roll shot"] and not CpuShots.playable_drive(start,local_motion,ball_spike_gravity(spin_rate)):
			var soft_spin := 2.
			var controlled := CpuShots.short_palm_return(start,local_motion,ball_spike_gravity(soft_spin))
			var planned := (shot-start).slide(Vector3.UP)
			if not controlled.is_zero_approx() and not planned.is_zero_approx() and planned.angle_to(controlled.slide(Vector3.UP))>deg_to_rad(20.):
				controlled=Vector3.ZERO
			if controlled.is_zero_approx() and drive.cpu_pin_attack and drive.release_transfer<.24:
				controlled=CpuShots.weak_palm_return(start,local_motion,drive.strike_sample,ball_spike_gravity(soft_spin))
			if not controlled.is_zero_approx():
				local_motion=controlled
				spin_rate=soft_spin
				stroke="Roll shot"
				drive.shot_plan=stroke
		elif stroke=="Roll shot" and not CpuShots.clears_tape(start,local_motion,ball_spike_gravity(spin_rate)):
			var controlled := CpuShots.short_palm_return(start,local_motion,ball_spike_gravity(spin_rate))
			if not controlled.is_zero_approx(): local_motion=controlled
		if six_on_six() and not drive_only and not cpu_second_spike:
			var kind:=1 if stroke=="Roll shot" else (2 if stroke=="Tip" else 0)
			indoor_shots[team(index)][kind]+=1
		attack_plan_at_contact = original_plan
		if drive.cpu_middle_attack and not drive_hand and tactic.is_empty():
			var settled:=CpuShots.settle_middle_glance(start,local_motion,ball_spike_gravity(spin_rate))
			stroke="Glancing touch" if settled.is_equal_approx(local_motion) else "Controlled touch"
			drive.shot_plan=stroke
			local_motion=settled
		if part==0 and not clean and tactic.is_empty() and stroke!="Roll shot":
			stroke="Palm graze"
			drive.shot_plan=stroke
		var surface:String=["Palm","Fingertip","Wrist"][drive.strike_sample.get("measured_part",part)]
		var gap_text:="moving away from net"
		if local_motion.z>.01:
			var t:float=(Net.NET_Z-start.z)/local_motion.z
			var margin:float=start.y+local_motion.y*t-.5*ball_spike_gravity(spin_rate)*t*t-Net.NET_TOP-Net.RADIUS
			var land:=Flight.landing_time(start,local_motion,ball_spike_gravity(spin_rate))
			gap_text="falls %.2f m short of net"%(Net.NET_Z-start.z-local_motion.z*land) if t>land else "net clearance %+.2f m"%margin
		var actual_transfer: float=drive.release_transfer
		if reaimed:
			actual_transfer=CpuShots.Palm.transfer(drive.strike_sample,local_motion)
		var reason:="drive %d%%"%roundi(actual_transfer*100.) if drive_hand else "off-center contact"
		if stroke in ["Roll shot","Tip"]: reason="controlled touch"
		attack_decision="#%s · %s · %s · %.0f km/h\n%s · %s"%[actor.get_meta("school_jersey_number",index),drive.shot_plan,surface,local_motion.length()*3.6,reason,gap_text]
		trace.write("attack_release",match_clock,{"hitter":index,"shot":drive.shot_plan,"intended_shot":original_plan,"surface":surface,"transfer":actual_transfer,"planned_transfer":drive.release_transfer,"palm":drive.strike_sample,"contact":start,"planned_motion":planned_motion,"intended_speed":drive.intended_release_speed,"reaimed":reaimed,"incoming":drive.strike_sample.get("incoming",Vector3.ZERO),"hand":drive.strike_sample.get("hand_velocity",Vector3.ZERO),"aim":shot,"motion":local_motion,"net":gap_text})
		# Contact can re-aim a swing. Drive the visible recovery from the actual release.
		if not local_motion.is_zero_approx():
			drive.swing_contact_aim=drive.swing_contact+local_motion.normalized()*4.
		motion = frame.global_basis*local_motion
	if not is_human(index):
		if CpuShots.playable_drive(frames[team(index)].to_local(point),frames[team(index)].global_basis.inverse()*motion,ball_spike_gravity(spin_rate)):
			wide_attack_miss.erase(index)
		cpu_policy.used(team(index),"attack depth")
		cpu_policy.used(team(index),"attack effort")
	play_touch(motion.length()>=preload("res://scripts/gym_physics.gd").HARD_SPIKE_SPEED)
	var acceleration := Vector3.INF
	var angular := Vector3.INF
	if not mistimed and is_human(index) and attackers[team(index)].rally_shot=="spike":
		var driver := attackers[team(index)]
		if driver.struck_spike_spin!=driver.SpikeSpin.TOPSPIN:
			acceleration=Vector3.DOWN*Flight.GRAVITY+(driver.spike_acceleration(motion,driver.struck_spike_spin)-Vector3.DOWN*Flight.GRAVITY)*ball_spin_response
			angular=driver.strike_angular_velocity(motion)
			spin_rate=angular.length()
	if manual and is_human(index):
		var drive := attackers[team(index)]
		var part: int=drive.strike_sample.get("part",-1)
		var frame := frames[team(index)]
		var start := frame.to_local(point)
		var strike := frame.global_basis.inverse()*motion
		var gravity := -acceleration.y if acceleration.is_finite() else ball_spike_gravity(spin_rate)
		var delivered := strike
		if not mistimed and six_on_six() and drive.rally_shot=="spike" and part==0 and drive.release_transfer>=.48:
			delivered=CpuShots.lift_over_tape(start,strike,gravity)
			if not delivered.is_equal_approx(strike):
				drive.swing_contact_aim=drive.swing_contact+delivered.normalized()*4.
				motion=frame.global_basis*delivered
		var clearance := CpuShots.clears_tape(start,delivered,gravity)
		trace.write("human_attack_release",match_clock,{"release_ms":manual.spike_error*1000.,"contact":start,"part":part,"palm_transfer":drive.release_transfer,"motion":strike,"delivered":delivered,"clears_tape":clearance,"palm":drive.strike_sample},true)
	var attacker := attackers[team(index)]
	var meter: Dictionary=manual.attack_meter(manual.spike_error,true) if manual and is_human(index) and is_finite(manual.spike_error) else {}
	if not is_human(index) and is_finite(attacker.ball_contact_offset):
		meter=ActionTiming.attack_meter(attacker.ball_contact_offset,true)
	var action := ActionTiming.attack_label(attacker)
	if not attacker.strike_sample.is_empty() and attacker.rally_shot=="spike":
		if (attacker.strike_sample.part!=0 and not attacker.strike_sample.get("solid_player_drive",false)) or stroke=="Palm graze":
			action="Glancing hit"
	record_action_timing(index,action,meter)
	observe_opponent_shot(1-team(index),point,motion,spin_rate,index,acceleration)
	launch(point,motion,"spike",index,spin_rate,-1,Vector3.ZERO,acceleration,angular,not is_human(index))

func choose_contact_attack(index: int, contact: Vector3, preferred: Vector3, motion: Vector3, spin_rate: float, committed:=false, planned_blocker:=-1, planned_block_x:=INF, palm: Dictionary = {}) -> Dictionary:
	var side := team(index)
	var frame := frames[side]
	var defense := 1-side
	var defenders: Array[Vector3] = []
	var walls: Array[Vector3] = []
	for opponent in slots_for(defense):
		var position := frame.to_local(players[opponent].global_position)
		if blocks.has(opponent) and not blocks[opponent].overpass_swing and blocks[opponent].hands.size() == 2:
			var block = blocks[opponent]
			var left := frame.to_local(block.hands[0])
			var right := frame.to_local(block.hands[1])
			var height := maxf(left.y,right.y)
			if not committed and six_on_six() and block.age<=Block.START+.10 and position.z<Net.NET_Z+.82:
				# A synchronized blocker may still be loading at the hitter's last read.
				height=maxf(height,Net.NET_TOP+.46)
				walls.append(Vector3(position.x,height,Net.NET_Z+.16))
				continue
			if height > Net.NET_TOP-0.03:
				walls.append(Vector3((left.x+right.x)*0.5,height,maxf(Net.NET_Z+0.12,(left.z+right.z)*0.5)))
				continue
		if opponent==planned_blocker and absf(contact.x)>2.5 and absf(position.x-planned_block_x)<1.25 and position.z<Net.NET_Z+.72:
			walls.append(Vector3(planned_block_x,Net.NET_TOP+.45,Net.NET_Z+.16))
			continue
		defenders.append(position)
	var speed := motion.length()
	var pin := signf(frames[defense].to_local(frame.to_global(contact)).x)
	var seal_read: int = pin_tool_reads.get(Vector3i(defense,index,int(pin)),0)
	var long_left_outlet:=six_on_six() and contact.x>2.5 and frame.to_local(origin).z<1.45
	var forward_share := .68 if long_left_outlet else 0.
	if not committed and attackers[side].inherited_quick_jump:
		# On a fast middle feed, keep the drive in front of the hitting shoulder.
		var crossing_speed := absf(attackers[side].pass_motion.x)
		forward_share=maxf(forward_share,.86*smoothstep(4.65,5.28,crossing_speed))
	if committed and palm.is_empty() and six_on_six() and not is_human(index) and not drive_only and not cpu_second_spike:
		# Target 80/10/10 across a match. Prefer changing pace against a formed
		# block and wait for real space instead of forcing the next soft shot.
		var counts:=indoor_shots[side]
		var total:=counts.x+counts.y+counts.z+1
		var threshold:=4 if walls.size()>=2 else (7 if walls.size()==1 else 10)
		var tip_first:=counts.z<counts.y or (counts.z==counts.y and (side+counts.y)%2==0)
		for attempt in 2:
			var tip:bool=tip_first if attempt==0 else not tip_first
			if total-10*(counts.z if tip else counts.y)<threshold: continue
			var change:=CpuShots.change_of_pace(contact,defenders,walls,tip)
			if not change.is_empty(): return change
	var right_read:=six_on_six() and not is_human(index) and attack_route_for(index)=="right" and not reads_play_incorrectly(index,false)
	var plan:=CpuShots.plan(contact,preferred,speed,spin_rate,defenders,walls,motion if committed else Vector3.ZERO,
		high_pin_attack(side,contact),.65*seal_read,forward_share,six_on_six() and absf(contact.x)>2.5,is_back_row_opposite(index),committed,six_on_six() and diagonal_pin_entry(index,contact),float(wide_attack_miss.get(index,0.)),palm,not committed or six_on_six() or attackers[side].shot_plan=="Wipe block",not committed and not is_human(index) and reads_play_incorrectly(index,false),right_read,ball_spike_gravity(spin_rate),0. if team_aim.is_empty() else team_aim[side])

	if drive_only and plan.get("type","") in ["Tip","Roll shot"]: return {}
	return plan

func high_pin_attack(side:int,contact:Vector3) -> bool:
	return six_on_six() and absf(contact.x)>2.50 and (actual_tempo>=3 or frames[side].to_local(origin).z<Net.NET_Z-2.50 or first_ball_source not in ["serve","free"])

func shot_read_zone(local_x: float) -> int:
	return 0 if absf(local_x) < 1.3 else (1 if local_x > 0.0 else -1)

func observe_opponent_shot(side: int, point: Vector3, motion: Vector3, spin_rate: float, attacker_index: int, acceleration := Vector3.INF) -> void:
	var frame := frames[side]
	for i in slots_for(side): players[i].block_read(players[attacker_index]).record_velocity(frame.global_basis.inverse()*motion)
	var curve := acceleration if acceleration.is_finite() else Vector3.DOWN*ball_spike_gravity(spin_rate)
	var time := Flight.landing_time(point,motion,-curve.y)
	var landing := frame.to_local(point+motion*time+curve*(.5*time*time))
	if absf(landing.x) > CourtDimensions.HALF_WIDTH+CourtDimensions.LINE_MARGIN or landing.z < -5.03 or landing.z > Net.NET_Z: return
	var contact := frame.to_local(point)
	var zone := shot_read_zone(contact.x)
	var reads := opponent_shot_reads[side]
	var count := int(reads.get(zone,Vector2.ZERO).y)
	var previous := float(reads.get(zone,Vector2(landing.x,0.0)).x)
	reads[zone] = Vector2(lerpf(previous,landing.x,0.23),mini(16,count+1))

func learned_cover(side: int, attack_x: float, base_cover: float, defender: int) -> float:
	var read: Vector2 = opponent_shot_reads[side].get(shot_read_zone(attack_x),Vector2.ZERO)
	var confidence := defense_read_strength(defender,smoothstep(1.0,7.0,read.y))
	var limit := 1.10+0.11*mini(completed_read_matches,5)
	return base_cover+clampf(read.x-base_cover,-limit,limit)*confidence

func shot_coverage_key(side: int, hitter: int, attack_x: float) -> Vector3i:
	var lane := shot_read_zone(attack_x)
	var back_row := six_on_six() and Formation.zone(lineup_role(hitter),setter_zones[1-side]) in [1,5,6]
	var identity: int = active_identities.get(hitter,lineup_role(hitter)) if six_on_six() else hitter
	return Vector3i(identity,lane,int(back_row))

func record_uncovered_shot(side: int, point: Vector3) -> void:
	var landing := frames[side].to_local(point)
	var sample: Dictionary = repeated_shot_landings[side].get_or_add(released_coverage_key,{"landings":[],"read":Vector3.ZERO})
	var recent: Array = sample.landings
	recent.append(Vector2(landing.x,landing.z))
	if recent.size()>6: recent.pop_front()
	var best := 1
	var read := Vector3.ZERO
	for i in range(recent.size()-1,-1,-1):
		var total := Vector2.ZERO
		var count := 0
		for hit: Vector2 in recent:
			if hit.distance_squared_to(recent[i])>1.65*1.65: continue
			total+=hit
			count+=1
		if count<=best: continue
		best=count
		var center:=total/count
		read=Vector3(center.x,minf(1.,.65+.175*(count-2)),center.y)
	sample.read=read
	if read.y>0.:
		trace.write("floor_defense_read",match_clock,{"hitter":last_player,"side":side,"route":released_coverage_key,"landing":Vector2(read.x,read.z),"confidence":read.y})

func repeat_shot_read(side: int, hitter: int, attack_x: float) -> Vector3:
	if hitter<0: return Vector3.ZERO
	var key := shot_coverage_key(side,hitter,attack_x)
	var sample: Dictionary = repeated_shot_landings[side].get(key,{})
	if not six_on_six(): return sample.get("read",Vector3.ZERO)
	var rotation := setter_zones[1-side]
	var route := scouting_attack_route(hitter,key,rotation)
	return scouting_read_in_defense(side,hitter,scouting_pass_area(1-side),route,rotation)

func scouting_read_in_defense(side: int, hitter: int, area: int, route: int, rotation: int) -> Vector3:
	var history := scouting.coverage_read(scouting_id(hitter),area,route,rotation)
	if history.y==0.: return Vector3.ZERO
	var destination := frames[side].to_local(frames[1-side].to_global(Vector3(history.x,.04,history.z)))
	return Vector3(destination.x,history.y,destination.z)

func back_row_cover_player(side: int, read: Vector3, line := -1, attack_x := 0., planning := false) -> int:
	if read.y<=0.: return -1
	var best := INF
	var chosen := -1
	for i in slots_for(side):
		if Formation.zone(lineup_role(i),setter_zones[side]) not in [1,5,6] or is_human(i) or (not planning and owns_action(i)): continue
		var home := formation_home(i,true)
		if i==line: home=pin_line_cover(home,attack_x)
		var distance := Vector2(home.x-read.x,home.z-read.z).length()-DEFENSE_ADJUSTMENT_RADIUS*defense_read_strength(i,read.y)
		if distance<best:
			best=distance
			chosen=i
	return chosen

func adjacent_back_row(side: int, primary: int, line: int, attack_x: float, planning := false) -> int:
	if primary<0: return -1
	var base := formation_home(primary,true)
	if primary==line: base=pin_line_cover(base,attack_x)
	var closest := -1
	var best := INF
	for i in slots_for(side):
		if i==primary or Formation.zone(lineup_role(i),setter_zones[side]) not in [1,5,6] or is_human(i) or (not planning and owns_action(i)): continue
		var home := formation_home(i,true)
		if i==line: home=pin_line_cover(home,attack_x)
		var distance := home.distance_squared_to(base)
		if distance<best:
			best=distance
			closest=i
	return closest

func shift_backcourt_cover(index: int, home: Vector3, read: Vector3, primary: int, line := -1, attack_x := 0., neighbor := -1) -> Vector3:
	if primary<0 or read.y<=0.: return home
	var strength := defense_read_strength(primary,read.y)
	var lane := Vector3(clampf(read.x,-CourtDimensions.HALF_WIDTH+.25,CourtDimensions.HALF_WIDTH-.25),
		home.y,clampf(read.z+lerpf(.45,.15,strength),Net.NET_Z-CourtDimensions.HALF_LENGTH+.25,2.10))
	var primary_home := formation_home(primary,true)
	if primary==line: primary_home=pin_line_cover(primary_home,attack_x)
	var shift_limit := DEFENSE_ADJUSTMENT_RADIUS*strength
	if index==primary:
		return home.move_toward(lane,shift_limit)
	var support := 1.-smoothstep(3.,5.,home.distance_to(primary_home))
	if index==neighbor and neighbor>=0: support=1.
	var support_strength := defense_read_strength(index if index>=0 else primary,read.y)
	# Move the supporting lane with the lead defender so the seam moves as a unit.
	var shift := (lane-primary_home).slide(Vector3.UP).limit_length(shift_limit)
	if index==neighbor and neighbor>=0:
		# Fill the seam the primary has vacated instead of following into the same depth.
		var seam := (primary_home-home).slide(Vector3.UP).normalized()*shift.length()
		shift=shift.lerp(seam,.50).normalized()*shift.length()
	var target := home+shift.limit_length(DEFENSE_ADJUSTMENT_RADIUS*support_strength*support)
	var width := CourtDimensions.HALF_WIDTH-.25
	target.x=clampf(target.x,minf(home.x,-width),maxf(home.x,width))
	target.z=maxf(target.z,minf(home.z,Net.NET_Z-CourtDimensions.HALF_LENGTH+.25))
	return target

func remember_opponent_reads() -> void:
	completed_read_matches += 1
	for side in opponent_shot_reads.size():
		carried_shot_reads[side].clear()
		for zone in opponent_shot_reads[side]:
			var read: Vector2 = opponent_shot_reads[side][zone]
			var samples := mini(8,floori(read.y*0.65))
			if samples > 0:
				carried_shot_reads[side][zone] = Vector2(read.x,samples)

func make_ball_audio(stream: AudioStream, gain: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = gain
	player.max_polyphony = 3
	add_child(player)
	return player

func set_ball_sound(enabled: bool) -> void:
	ball_sound_enabled = enabled
	if not enabled:
		for player in [forearm_audio,touch_audio,spike_audio,floor_audio,net_audio,wall_audio]: player.stop()

func play_touch(strong := false) -> void:
	play_ball_impact(&"spike" if strong else &"touch")

func play_ball_impact(kind: StringName, gain := INF) -> void:
	if not ball_sound_enabled: return
	var player: AudioStreamPlayer
	match kind:
		&"forearm": player=forearm_audio
		&"touch": player=touch_audio
		&"spike": player=spike_audio
		&"floor": player=floor_audio
		&"wall": player=wall_audio
		&"net": player=net_audio
		_: return
	if is_finite(gain): player.volume_db=gain
	player.play()
	if not replay.active:
		replay.pending_ball_sounds.append({"kind":kind,"gain":player.volume_db})

func attackable_diving_outlet(hitter: int, pin: Vector3, contact_height: float, duration: float) -> bool:
	return (duration>=1.25 and contact_height>=Net.NET_TOP+.30 and pin.z>=Net.NET_Z-1.45
		and (pin-players[hitter].position).slide(Vector3.UP).length()<=3.)

func set_pin_for(index: int, setter_x := INF) -> Vector3:
	if active_identities.get(index,-1)==6:
		var outlet := libero_outlet(index)
		return attack_lane_for(outlet) if outlet>=0 else Vector3(0.,.065,3.20)
	if manual and is_human(index) and manual.lane>=0: return manual.aim_set()
	if drill_set_pin.is_finite(): return frames[team(index)].to_local(drill_set_pin)
	var side := team(index)
	var frame := frames[side]
	if is_human(index) and aim_point.is_finite():
		var point := frame.to_local(aim_point)
		if point.z <= Net.NET_Z: return Vector3(clampf(point.x,-4.6,4.6),0.065,clampf(point.z,-1.6,3.62))
	var selected_hitter:=hitter_for_set(index)
	var hitter := players[selected_hitter] if selected_hitter>=0 else players[index]
	if six_on_six() and selected_hitter>=0 and not is_human(index):
		var lane:=attack_lane_for(selected_hitter)
		if lane.is_finite(): return lane
	if is_human(index) or (flight_kind != "pass" and not defensive_ball()):
		return Vector3(clampf(hitter.position.x,-3.75,3.75),0.065,3.20)
	if called_pin_flight == flight_number and (not is_finite(setter_x) or absf(called_pin.x-setter_x) >= 1.0):
		return called_pin
	if not is_finite(setter_x):
		var meet := path_point(arrival(1.92))
		setter_x = frame.to_local(meet).x
	var transition: bool = transition_possession[side] or defensive_ball()
	var preparation := maxf(0.0,arrival(1.92)-elapsed-0.26)
	var reach := (3.25 if transition else 2.65)+preparation*3.6
	var lane_bias := cpu_policy.choose(side,"set lane",[0,-1,1],0)
	var fallback := Vector3(clampf(hitter.position.x,-3.75,3.75),0.065,3.20)
	called_pin = fallback
	var called_zone := posmod(flight_number*3+rallies+team(index)*2,SET_ZONES.size())
	var preferred: float = SET_ZONES[called_zone]
	var opposition := 1-team(index)
	var blocker: int = defender_assignment[opposition]
	var best_cost := INF
	var best_is_wide := false
	for x in SET_ZONES:
		var candidate := Vector3(x,0.065,3.20)
		var staging := candidate-Vector3.BACK*2.02
		var gap := (staging-hitter.position).slide(Vector3.UP).length()
		if gap > reach: continue
		var blocker_gap := 0.0
		if blocker >= 0:
			var blocker_x := frame.to_local(players[blocker].global_position).x
			blocker_gap = absf(x-blocker_x)
		var repeat := 0.0
		if is_finite(last_called_set_x[side]):
			repeat = (1.0-smoothstep(0.35,2.05,absf(x-last_called_set_x[side])))*(1.70 if transition else 0.75)
		var same_lane := (1.0-smoothstep(0.45,1.85,absf(x-hitter.position.x)))*0.88 if transition else 0.0
		var cost := 0.34*maxf(0.0,gap-1.8)+0.39*absf(x-preferred)-0.49*minf(blocker_gap,3.6)+repeat+same_lane
		if lane_bias != 0: cost += 0.24*absf(x-lane_bias*2.50)
		var is_wide := absf(x-setter_x) >= 1.0
		if (is_wide and not best_is_wide) or (is_wide == best_is_wide and cost < best_cost):
			best_cost = cost
			best_is_wide = is_wide
			called_pin = candidate
	called_pin_flight = flight_number
	return called_pin

func defensive_ball() -> bool:
	return flight_kind in ["spike","dump","block","free"] or (touched_tape and not net_hit.is_empty())

func defense_read_time(index:int) -> float:
	if is_human(index): return 0.
	var delay:float=players[index].reaction_seconds()
	if defensive_ball():
		if block_deflection or flight_end()<.85: delay+=.055
		if tactical_misread(index,1): delay+=.055
		# A reversal off the wall is only readable after the deflection.
		if block_deflection and last_player>=0 and team(index)!=team(last_player):
			delay+=.115
	return delay

func queue_receive(index: int, technique: int) -> void:
	if technique == 0 and not can_play_forearms(index): return
	var bump := platforms[index]
	if is_finite(bump.pressed_at): return
	bump.hand_setting = technique != 0
	bump.quick_hand_receive = technique == 1 and (team(index) != possession_team or touches == 0)
	bump.forearm_setting = team(index) == possession_team and touches == 1
	bump.green_hand_allowance = 0.50 if is_human(index) and bump.forearm_setting else 0.38
	bump.green_forearm_allowance = 0.48 if is_human(index) else 0.30
	bump.green_start = 0.0 if is_human(index) else 0.01
	bump.green_end = 0.78 if is_human(index) else 0.55
	bump.fast_hand_dig = technique == 1 and not is_human(index) and (defensive_ball() or flight_kind == "serve") and cpu_hand_receive_too_fast(arrival(hand_contact_height(1)))
	bump.defensive_hand_dig = technique == 1 and (defensive_ball() or bump.fast_hand_dig)
	bump.quick_low_save = technique == 0 and not is_human(index)
	bump.allow_pancake = flight_kind not in ["spike","dump"] or touched_tape
	bump.pancake_requires_chase = true
	bump.allow_auto_dive = technique == 0 and (not is_human(index) or not defensive_ball())
	bump.queue_bump(elapsed)
	show_key(index,["Q","E","F"][technique])

func pass_support_receiver(index: int) -> int:
	if count_for(team(index)) == 2: return partner_of(index)
	var side := team(index)
	var target := Vector3(players[index].position.x*0.5,PLAYER_GROUND_Y,2.0)
	return nearest_on_team(side,frames[side].to_global(target),index)

func dig_target(_index:int) -> Vector3:
	return DIG_TARGET

func cpu_pass_target(index: int) -> Vector3:
	if warmup_set_target.is_finite(): return warmup_set_target
	if drill_pass_target.is_finite(): return frames[team(index)].to_local(drill_pass_target)
	if six_on_six() and flight_kind in ["spike","dump"] and possession_team!=team(index): return dig_target(index)
	var setter := setter_for_pass(index)
	var first_ball := possession_team!=team(index) or touches==0 or last_was_block
	if six_on_six() and first_ball and flight_kind in ["serve","free"] and lineup_role(setter)==0:
		if not is_human(setter): return SETTER_BASE
		# Lead a setter who is crowding the net back to a playable depth.
		var target:=players[setter].position
		target.z=minf(target.z,SETTER_BASE.z)
		return target
	return players[setter].position


func aim_receive(index: int) -> void:
	var bump := platforms[index]
	var side := team(index)
	var frame := frames[side]
	var base_destination := cpu_pass_target(index)
	var destination := base_destination
	bump.passing_skill_override = passing_skill
	bump.setting_skill_override = setting_skill
	bump.hard_dig = flight_kind in ["spike","dump","block"]
	if roster_active:
		var skills: Dictionary = players[index].attributes
		var technique := "Hand" if bump.hand_setting else "Forearm"
		bump.passing_skill_override = skills[technique + (" defense" if bump.hard_dig else " reception")]
		bump.setting_skill_override = skills[technique + " setting"]
	var first_in_sixes:=six_on_six() and (possession_team!=side or touches==0 or last_was_block)
	if first_in_sixes: destination=base_destination
	elif manual and is_human(index) and manual.lane>=0: destination=manual.aim_set()
	elif is_human(index) and aim_point.is_finite(): destination = frame.to_local(aim_point)
	elif side == possession_team and (touches >= 2 or (cpu_dump and index == cpu_choice)): destination = choose_shot(index)
	bump.set_follow_target = set_pin_for(index) if cpu_is_setting(index) and not cpu_dump else Vector3.INF
	bump.destination = Vector2(clampf(destination.x,-6.5,6.5),clampf(destination.z,-6.0,13.0))
	bump.height = pass_height if is_human(index) else (3.65 if cpu_dump and index == cpu_choice else Bump.Accuracy.IDEAL_APEX)
	bump.receive_target_y=players[setter_for_pass(index)].height_cm*.0118 if not is_human(index) and not cpu_is_setting(index) and destination==base_destination else Flight.FLOOR


const MAX_QUICK_SET_SPEED := 5.25

func planned_quick_contact(hitter:int,point:Vector3,apex:float) -> Dictionary:
	var runner := players[hitter]
	var jump := set_jumps[hitter]
	var age: float = jump.elapsed-jump.load_duration()
	var air_time: float = jump.air_time if age>0. else jump.flight_duration(jump.assisted_height*jump.takeoff_effectiveness,true)
	if air_time<=0.: return {}
	var upward := sqrt(2.*Flight.GRAVITY*(apex-point.y))
	var right := runner.basis.x if runner.mirror_animation else -runner.basis.x
	var forward := Vector3.BACK.lerp(runner.basis.z.slide(Vector3.UP).normalized(),.26)
	var palm_height: float = runner.height_cm*(.0112 if transition_possession[team(hitter)] else .01045)
	var best := INF
	var plan := {}
	for sample in 31:
		var phase := lerpf(.38,.81,float(sample)/30.)
		var seconds := air_time*phase-age
		if seconds<.35: continue
		var root: Vector3 = runner.position+jump.projected_air_carry(seconds-maxf(0.,-age))
		var contact := root+right*.20+forward*.22
		contact.y=point.y+(upward-.5*Flight.GRAVITY*seconds)*seconds
		# Leave a crossing feed in front of the shoulder even when the runner closes to the tape.
		var crossing := point.y>=2.70 and contact.y>=3.30 \
			and absf(contact.x-point.x)>1.30 and root.z>Net.NET_Z-1.15
		contact.z=minf(contact.z,Net.NET_Z-(.57 if crossing else .72))
		# Let a rising feed cross a descending hitter's palm during the forward drive.
		if phase>.68 and upward>Flight.GRAVITY*seconds:
			contact.x+=signf(contact.x-point.x)*.18
			contact.z-=.065
		var hand_y: float = jump.start.y+4.*jump.assisted_height*jump.takeoff_effectiveness*Jump.COURT_VERTICAL_SCALE*phase*(1.-phase)+palm_height
		var speed := (contact-point).slide(Vector3.UP).length()/seconds
		var cost := absf(contact.y-hand_y)+.32*absf(phase-.53)+.12*maxf(0.,speed-6.4)
		if contact.y<2.68 or cost>=best: continue
		best=cost
		plan={"target":contact,"time":seconds}
	return plan

func manual_quick_speed() -> float:
	return lerpf(7.5,11.5,clampf(human.effective_rating("Strength")/100.,0.,1.))

func airborne_quick_feed(hitter: int, point: Vector3, tempo: int, manual_quick:=false) -> Dictionary:
	var runner := players[hitter]
	var jump := set_jumps[hitter]
	# Project a jump already under way to the moment the setter releases.
	var ahead:=forecast_lead+.04 if forecasting_set else 0.
	var age: float = jump.elapsed-jump.load_duration()+ahead
	if age<=0. or jump.air_time<=0. or (not manual_quick and (runner.position-point).slide(Vector3.UP).length()<MIDDLE_RUNWAY_DISTANCE-.18):
		return {}
	var earliest := maxf(.13,jump.air_time*(.51 if tempo==0 and not manual_quick else .55)-age)
	var latest: float = jump.air_time*.73-age
	if latest<earliest: return {}
	var right := -runner.basis.x if not runner.mirror_animation else runner.basis.x
	var shoulder_y: float = runner.height_cm*.00785
	var forward := Vector3.BACK.lerp(runner.basis.z.slide(Vector3.UP).normalized(),.26)
	for sample in 9:
		var duration := lerpf(earliest,latest,sample/8.)
		var phase: float = (age+duration)/jump.air_time
		var root: Vector3 = runner.position+jump.projected_air_carry(duration+ahead)
		root.y=jump.start.y+4.*jump.height*jump.COURT_VERTICAL_SCALE*phase*(1.-phase)
		root.z=minf(root.z,jump.front_limit)
		var target := root+right*.18+forward*.38
		target.z=minf(target.z,Net.NET_Z-.28)
		var tight := smoothstep(Net.NET_Z-1.05,Net.NET_Z-.43,target.z)
		# Bring tight feeds inside the shoulder's shorter forward-reach envelope.
		target-=right*.075*tight
		target.y=root.y+shoulder_y+runner.height_cm*.00248-.11*tight
		if manual_quick:
			target=root+right*.18+forward*.28
			target.z=minf(target.z,Net.NET_Z-.28)
			target.y=root.y+runner.height_cm*.01065
		var displacement := target-point
		# A widened 31 must cross the extra distance during the same jump.
		var speed:=MAX_QUICK_SET_SPEED
		if manual_quick and displacement.slide(Vector3.UP).length()>1.5:
			speed=manual_quick_speed()
		if displacement.slide(Vector3.UP).length()>speed*duration: continue
		if not manual_quick and displacement.y/duration-.5*Flight.GRAVITY*duration>-.25: continue
		return {"target":target,"time":duration}
	return {}

func six_set_tempo(hitter:int,point:Vector3) -> int:
	if hitter==warmup_hitter: return 0 if lineup_role(hitter) in [2,5] else 2
	var side:=team(hitter)
	if manual and is_human(hitter) and manual.height_requested: return manual.requested_tempo
	if side==1 and not opponent_pattern.is_empty() and not is_back_row_opposite(hitter):
		var idx:=opponent_route_slot(attack_route_for(hitter))
		if idx>=0: return 3 if idx!=1 and needs_high_pin_outlet(point) else opponent_pattern[idx].y
	if announced_service_side==side and use_service_play(side):
		var announced:=scrimmage_route_tempo(hitter)
		if announced>=0: return 3 if announced==2 and needs_high_pin_outlet(point) else announced
	if manual and is_human(hitter): return manual.requested_tempo
	var role:=lineup_role(hitter)
	if role in [2,5]: return 0 if randf()<.90 else 1
	if role in [1,4] and Formation.zone(role,setter_zones[team(hitter)]) in [1,5,6]: return 1
	if needs_high_pin_outlet(point): return 3
	if side==1 and not opponent_pattern.is_empty(): return 1
	return randi_range(1,2)

# Fast pin sets need a designated setter, a controlled first ball and a hitter with a runway.
func pin_tempo(setter:int,hitter:int,point:Vector3,requested_tempo:int) -> int:
	var route:=attack_route_for(hitter)
	if route=="pipe": return manual.requested_tempo if manual and is_human(hitter) else 1
	if route not in ["left","right"]: return requested_tempo
	var reason:=pin_delay_reason(setter,hitter,point,attack_lane_for(hitter))
	set_decision=reason if not reason.is_empty() else "hitter ready"
	return maxi(requested_tempo,2) if not reason.is_empty() else requested_tempo

func pin_delay_reason(setter:int,hitter:int,point:Vector3,lane:Vector3) -> String:
	if lineup_role(setter)!=0 or active_identities.get(setter,-1)==6: return "emergency setter"
	if first_ball_source not in ["serve","free","spike"]: return "transition"
	if point.z<Net.NET_Z-MIDDLE_SET_DEPTH: return "pass off the net"
	var actor:=players[hitter]
	var approach:=(lane-actor.position).slide(Vector3.UP)
	if approach.z<.85 or approach.length()>3.9 or actor.position.y>PLAYER_GROUND_Y+.12 or actor.basis.z.dot(approach.normalized())<.30:
		return "hitter needs approach time"
	return ""

func manual_pin_apex(setter:int,point:Vector3,requested_apex:float) -> float:
	if first_ball_source in ["serve","free"] and lineup_role(setter)==0 and active_identities.get(setter,-1)!=6: return requested_apex
	return maxf(requested_apex,maxf(point.y,attackers[team(setter)].set_contact_height())+1.12)

func prepare_fast_pin(hitter:int) -> bool:
	return six_on_six() and first_ball_source in ["serve","free"] and not transition_possession[team(hitter)]

func set_height_error(error:float) -> float:
	return error

func requested_set_peak(_setter:int,_hitter:int,_tempo:int,_point:Vector3,_pin:Vector3) -> float:
	return INF

func cpu_set_apex(index: int, point: Vector3, pin: Vector3, pace: float, tempo:=-1) -> float:
	if six_on_six():
		if tempo<0:
			var target:=hitter_for_set(index)
			tempo=six_set_tempo(target,point) if target>=0 else 2
		return six_set_apex(point.y,attackers[team(index)].set_contact_height(),tempo)
	var hitter := players[hitter_for_set(index)]
	var tight := smoothstep(0.40,1.35,point.z)
	var distance := (pin-hitter.position).slide(Vector3.UP).length()
	var ready := 1.0-smoothstep(2.15,3.80,distance)
	var controlled := 1.0-smoothstep(8.0,15.0,pace)*0.38
	var variety := float(posmod(second_ball_options+index+rallies,4))/3.0
	var quick := lerpf(2.98,3.30,variety)
	var high := lerpf(5.50,7.28,maxf(variety*0.69,1.0-ready))
	var apex := lerpf(high,quick,tight*ready*controlled)
	if transition_possession[team(index)]:
		var peel := smoothstep(1.50,3.10,hitter.position.z)*smoothstep(0.16,0.9,hitter.position.z-(pin.z-1.85))
		var lateral := smoothstep(0.8,3.45,absf(pin.x-hitter.position.x))
		var transition_load := maxf(peel,lateral)
		apex = maxf(apex,lerpf(2.98,6.15,transition_load))
	var adjustment := cpu_policy.choose(team(index),"set height",[0,-1,1],0)
	return maxf(point.y+0.18,apex+0.32*adjustment)

func receive_contact(index: int, world_point: Vector3, world_motion: Vector3, technique: int, send_free_ball := false) -> void:
	if setter_skips_serve_receive(index): return
	if index>0 and team(index)==0 and flight_kind=="pass" and player_has_set_window(): return
	if complete_back_attack(index): return
	if flight_kind=="serve": serve_coverage[team(index)].covered()
	if frames[team(index)].to_local(world_point).z > Net.NET_Z+0.07: return
	var assigned_cpu_set := six_on_six() and not is_human(index) and index==rally_setter and cpu_is_setting(index)
	if assigned_cpu_set:
		var meet:=frames[team(index)].to_local(world_point)
		if meet.z>=Net.NET_Z and meet.y<Net.NET_TOP+Net.RADIUS:
			# A low pass already in the net plane cannot become a clean outlet to the pin.
			trace.write("setter_net_contact",match_clock,{"setter":index,"contact":meet})
			return
	var perfect_serve_timing:=false
	var timing := {}
	var action := ""
	if not is_human(index) and six_on_six():
		var cue := next_touch_cue
		action=ActionTiming.receive_label(self,index,technique,send_free_ball)
		for receiver in [cpu_reception,backup_reception]:
			if receiver.owns_pose(players[index]):
				cue=receiver.contact_at
				if action.ends_with("dig") and is_finite(receiver.cpu_dive_started): action="Dive dig"
		var touch: float=platforms[index].touch_time
		if is_finite(cue): timing=ActionTiming.receive_meter(self,index,technique,(touch if is_finite(touch) else elapsed)-cue,true)
	var covering:=last_was_block and flight_kind in ["block","free"] and last_player>=0 and previous_attacker>=0 and team(previous_attacker)==team(index) and team(last_player)!=team(index)
	if not can_touch(index): return
	if not action.is_empty(): record_action_timing(index,action,timing)
	if track_match_report or not CareerSession.season_fixture.is_empty():
		var state: Dictionary = completed_action_timing.get(index,{})
		var perfect: bool = state.get("grade","")=="Perfect" and match_clock-float(state.get("at",-8.))<.65
		if touches==1:
			if last_player>=0 and team(index)!=team(last_player): credit_in_play()
			if defensive_ball():
				career_count(index,"digs")
				var dt:=minf(.01,elapsed)
				if dt>0. and (path_point(elapsed)-path_point(elapsed-dt)).length()/dt*3.6>=65.: career_count(index,"fast_dig")
				if covering:
					career_count(previous_attacker,"recycles")
					career_count(index,"cover")
				if perfect: career_count(index,"perfect_dig")
				if track_match_report:
					match_report.offer_highlight("Dig","Dig",players[index].display_name,match_clock,rallies+1,velocity.length()+(3. if perfect else 0.))
			else:
				career_count(index,"passes")
				if perfect and flight_kind=="serve": perfect_serve_timing=true
				elif perfect:
					career_count(index,"perfect_pass")
					if technique!=0: career_count(index,"perfect_hands")
		elif touches==2: career_count(index,"sets")
	if six_on_six() and flight_kind=="serve" and last_player>=0:
		scouting.record_serve(scouting_id(last_player),frames[service_team].to_local(ball.global_position),false)
	if not pin_depth_trial.is_empty():
		if pin_depth_trial.struck:
			finish_pin_depth(.35 if team(index)!=team(pin_depth_trial.hitter) else .20)
		elif index==pin_depth_trial.hitter and flight_kind=="set":
			finish_pin_depth(.10)
	var side := team(index)
	if is_human(index) and velocity.length() > 18.0:
		var pads := StorySession.match_pads()
		if not pads.is_empty():
			var strength := clampf((velocity.length()-14.0)/20.0,0.1,1.0)
			Input.start_joy_vibration(pads[0],strength*0.5,strength,0.13)
	var frame := frames[side]
	var point := frame.to_local(world_point)
	var bump := platforms[index]
	var diving_set: bool = six_on_six() and touches==2 and bump.low_save.active
	var forearm_outlet := six_on_six() and touches==2 and technique==0
	var emergency_pin := diving_set or (touches==2 and index==middle_set_takeover)
	var quick_platform := forearm_outlet and not emergency_pin and lineup_role(index)==0 and point.z>=Net.NET_Z-MIDDLE_SET_DEPTH and Player.Profile.Perks.active(players[index].attributes,"Forearm setting")
	stroke = ["Forearm","Hands","Jump set"][technique]
	if technique==0: play_ball_impact(&"forearm")
	if touches==1: crowd_contact.emit(false)
	if touches == 1 and not is_human(index):
		cpu_policy.used(side,"pass depth")
		cpu_policy.used(side,"pass height")
	if defensive_ball() and not bump.contact_check.is_empty():
		trace.write("dig_contact",match_clock,bump.contact_check)
	var sample_before := maxf(0.0,bump.touch_time-0.003)
	var sample_after := minf(flight_end(),bump.touch_time+0.003)
	var bend := 0.
	if technique==0 and not bump.low_save.active and sample_after>sample_before:
		bend=ForearmDrive.forearm_bend_degrees(path_point(sample_before).distance_to(path_point(sample_after))/(sample_after-sample_before))
	begin_recovery(index)
	if touches==1 and defensive_ball():
		if recoveries[index].has("save"):
			recoveries[index]["save_follow_rate"] = .8
		else:
			recoveries[index]["hold"] = maxf(.18,recoveries[index].get("hold",0.))
			recoveries[index]["rise"] = maxf(.56 if technique==0 else .42,recoveries[index].get("rise",0.))
			recoveries[index]["grounded_dig"] = true
	if bend>0.:
		recoveries[index]["elbow_bend"] = bend
		if bump.knee_bend_depth > 0.001:
			recoveries[index]["hold"] = maxf(FAST_DIG_ELBOW_DURATION,recoveries[index].get("hold",0.))
	if index==0 and manual and manual.dump_call and touches==2 and technique!=0 and is_human(index):
		release_called_dump(point,world_point,technique==2)
		return
	var planned_dump := cpu_dump and index==cpu_choice and not forearm_outlet
	var cpu_dump_attempt := touches==2 and not emergency_pin and planned_dump and not is_human(index)
	if cpu_dump_attempt and try_left_hand_dump(index,point,world_point): return
	if technique==0: mark_contact(index,"forearm")
	elif not (index==0 and manual and is_finite(manual.set_met)): mark_contact(index,"hand")
	var called_set:=side==0 and called_this_pass and rally_hitter==0 and index==rally_setter and flight_kind=="pass"
	var aiming_to_set: bool = not planned_dump and (bump.destination.y<4.0 or (is_human(index) and technique!=0))
	if not send_free_ball and touches==2 and (emergency_pin or assigned_cpu_set or called_set or cpu_dump_attempt or aiming_to_set):
		var setter_x := players[index].position.x
		if emergency_pin:
			setter_can_run_middle[side] = false
			rally_hitter = libero_outlet(index,hitter_for_set(index))
		elif six_on_six() and not is_human(index):
			choose_at_set_contact(index,point,forearm_outlet and not quick_platform)
		var timed_read := setter_option_player==index and setter_option_flight==flight_number
		var hitter := rally_hitter if emergency_pin or timed_read or called_set else hitter_for_set(index)
		var cpu_sixes := six_on_six() and not is_human(index)
		var airborne: bool=players[index].position.y>PLAYER_GROUND_Y+.12
		var carry: Vector3=set_jumps[index].horizontal_velocity() if airborne and set_jumps[index].active else Vector3.ZERO
		var emergency_setter: bool = cpu_sixes and (emergency_pin or lineup_role(index)!=0 or active_identities.get(index,-1)==6)
		var quick_feed := {}
		var called_hitter := hitter
		var high_outlet := false
		var unavailable_pipe:=six_on_six() and hitter>=0 and attack_route_for(hitter)=="pipe" and not set_pattern_available(index,hitter,point)
		if not unavailable_pipe and is_human(index) and manual and manual.playbook_enabled() and manual.lane>=0 and technique!=0 and hitter>=0 and secondary_set_route_allowed(index,hitter):
			release_manual_play(hitter,point,world_point,airborne,carry)
			return
		if emergency_setter and point.z<Net.NET_Z-MIDDLE_SET_DEPTH:
			hitter=available_pin_outlet(index,point,timed_read)
			rally_hitter=hitter
		var pattern_available := set_pattern_available(index,hitter,point)
		if forearm_outlet and hitter>=0:
			var route := attack_route_for(hitter)
			pattern_available=pattern_available and (route in ["left","right"] or (quick_platform and route=="middle"))
		if cpu_sixes or forearm_outlet or not pattern_available:
			if not pattern_available or not can_set_to(index,hitter,point):
				var unavailable := hitter
				hitter=available_pin_outlet(index,point,timed_read)
				rally_hitter=hitter
				trace.write("set_target_unavailable",match_clock,{"setter":index,"unavailable":unavailable,"outlet":hitter,"point":point,"pattern_available":pattern_available})
			if hitter<0 and timed_read and not setter_late_routes.is_empty():
				hitter=available_high_pin(index,point,airborne,carry)
				high_outlet=hitter>=0
				rally_hitter=hitter
				if high_outlet:
					var route:=attack_route_for(hitter)
					setter_candidate_details[route].reason="Selected · reachable on a high ball"
			if hitter<0:
				if timed_read: set_decision="Free ball · no hitter ready"
				if cpu_sixes: record_set_choice(index,-1,called_hitter,timed_read,emergency_setter,called_set)
				var target := Vector3(clampf(point.x,-2.8,2.8),Flight.FLOOR,Net.NET_Z+6.)
				var duration := 1.30
				launch(world_point,frame.global_basis*((target-point)/duration+Vector3.UP*.5*Flight.GRAVITY*duration),"free",index)
				return
			if emergency_setter and attack_route_for(hitter) in ["left","right"]:
				var planned := hitter
				hitter=emergency_pin_target(index,hitter,point,airborne,carry)
				rally_hitter=hitter
				if hitter!=planned:
					trace.write("emergency_pin_outlet",match_clock,{"setter":index,"planned":planned,"hitter":hitter,"contact":point})
			if not is_human(hitter) and hitter==front_middle(side) and middle_showing_quick(side):
				quick_feed=airborne_quick_feed(hitter,point,0)
		var pin := attack_lane_for(hitter) if (emergency_pin or forearm_outlet or hitter!=called_hitter or (cpu_sixes and not drill_set_pin.is_finite())) else set_pin_for(index,setter_x)
		if cpu_sixes and manual and is_human(hitter): pin=manual.requested_pin(pin,attack_route_for(hitter),point.x)
		if side==1 and not opponent_pattern.is_empty() and not is_back_row_opposite(hitter):
			var route_slot:=opponent_route_slot(attack_route_for(hitter))
			if route_slot>=0: pin.x=HitterLocations.target_x(route_slot,opponent_pattern[route_slot].x,point.x)
		var deep_pin := deep_cpu_pin(index,hitter,point) and not drill_set_pin.is_finite()
		if deep_pin: pin=stock_attack_lane(hitter)
		if manual and is_human(index) and manual.playbook_enabled() and manual.lane==2 and attack_route_for(hitter)=="right" and not emergency_pin:
			pin=manual_play_lane(hitter,point)
		if cpu_sixes and not emergency_setter and not emergency_pin and point.z>=Net.NET_Z-1.8 and attack_route_for(hitter) in ["left","right"]:
			pin.z=minf(Net.NET_Z-.55,pin.z+.12)
		last_called_set_x[side] = pin.x
		var incoming := velocity+Vector3.DOWN*Flight.GRAVITY*elapsed
		var driver := attackers[side]
		if exhibition and roster_active: size_attack_jump(driver,hitter)
		driver.planned_jump_effectiveness = players[hitter].stamina.jump_effectiveness(driver.jump.max_height-.2032)
		var minimum := maxf((driver.set_contact_height()+0.22) if is_human(index) else 2.96,point.y+0.18)
		var tempo := 2 if emergency_pin else (six_set_tempo(hitter,point) if six_on_six() and not is_human(index) else -1)
		if tempo>=0:
			set_decision="middle approach" if hitter==front_middle(side) else "pipe approach"
			tempo=pin_tempo(index,hitter,point,tempo)
			if hitter==front_middle(side) and not is_human(hitter) and not set_jumps[hitter].active:
				tempo=1
			if high_outlet and hitter!=front_middle(side) and not (is_human(hitter) and attack_route_for(hitter)=="pipe"):
				tempo=3
				set_decision="high pin outlet · quick window closed"
			elif emergency_pin: set_decision="diving outlet" if diving_set else "middle takes second ball"
			if cpu_sixes and hitter==front_middle(side): tempo=0 if not quick_feed.is_empty() else mini(tempo,1)
			if deep_pin:
				tempo=2
				set_decision="Full pin from behind attack line"
			actual_tempo=tempo
			if hitter==front_middle(side) and not is_human(hitter) and (not middle_showing_quick(side) or planned_middle_tempo(side)>=0) and (tempo<=1 or point.z<2.55):
				pin=middle_set_lane(side,point)
			set_decision="%s · tempo %d · %s"%[attack_route_for(hitter).capitalize(),tempo,set_decision]
			attack_decision=""
		var apex: float = bump.height if is_human(index) and not emergency_pin else cpu_set_apex(index,point,pin,incoming.length(),tempo)
		if cpu_sixes and hitter==front_middle(side) and not set_jumps[hitter].active and tempo==1:
			pin=middle_set_lane(side,point)
		if six_on_six() and is_human(index) and absf(pin.x)>2.5 and not emergency_pin:
			apex=manual_pin_apex(index,point,apex)
		apex = maxf(minimum,apex)
		var timing_error:=0.
		if manual and is_human(index) and is_finite(manual.set_release):
			timing_error=clampf(absf(manual.feedback.get("offset",0.))/.21,0.,1.)
		var error := Bump.Accuracy.sample_set_offset(Bump.Accuracy.spread(timing_error,incoming.length(),spin,bump.setting_skill_override*players[index].stamina.effectiveness(),true))
		var set_width := pin.x-setter_x
		pin += error.slide(Vector3.UP)
		var c_outlet:=not is_human(index) and is_back_row_opposite(hitter)
		if six_on_six() and not c_outlet and not is_human(index) and absf(pin.x)>2.5 and Formation.zone(lineup_role(hitter),setter_zones[side]) in [2,3,4]:
			pin.z=read_pin_depth(index,hitter,pin,technique)
		if c_outlet:
			# Leave room for a legal back-row plant and a forward jump into the outlet.
			pin.z=clampf(pin.z,Net.NET_Z-2.48,Net.NET_Z-1.88)
		if not is_human(index) and absf(set_width) >= 1.0 and (pin.x-setter_x)*signf(set_width) < 1.0:
			pin.x = setter_x+signf(set_width)
		if cpu_sixes and not external_point_reset and not c_outlet and not is_human(hitter):
			if absf(pin.x)>2.5 and Formation.zone(lineup_role(hitter),setter_zones[side]) in [2,3,4]:
				# Keep a wide ball within front-pin approach and hitting-shoulder reach.
				var pin_limit:=CourtDimensions.HALF_WIDTH-.55
				pin.x=clampf(pin.x,-pin_limit,pin_limit)
		apex = maxf(maxf(2.74,point.y+0.18),apex+set_height_error(error.y))
		if c_outlet:
			var contact_target:float=driver.set_contact_height()
			apex=maxf(apex,maxf(contact_target+1.65+.65*smoothstep(3.60,4.07,contact_target),point.y+1.45))
		if not is_human(index) and not six_on_six():
			var span := (pin-point).slide(Vector3.UP).length()
			var time_to_hit := maxf(0.68,span/6.2)
			apex = driver.apex_for_set_time(point.y,apex,time_to_hit)
		if tempo==1 and six_on_six() and attack_route_for(hitter)=="pipe" and not is_human(index):
			# Leave the CPU runner time to gather and rise from behind the line.
			var depth:=maxf(0.,Net.NET_Z-3.18-players[hitter].position.z)
			var minimum_time:=.56 if is_human(hitter) else .91
			apex=driver.apex_for_set_time(point.y,apex,clampf(.56+depth/6.2,minimum_time,.94))
		if tempo in [0,1] and six_on_six() and absf(pin.x)>2.5:
			var runner := players[hitter]
			var jump_height: float = runner.stamina.jump_height(driver.jump.max_height-.2032)
			var rise: float = driver.jump.flight_duration(jump_height,true)*.46
			var gap := (pin-runner.position).slide(Vector3.UP).length()
			var flight_budget := fast_pin_flight_budget(gap,rise,tempo)
			apex=driver.apex_for_set_time(point.y,apex,flight_budget)
		var loose_emergency_pin := false
		if tempo>=2 and six_on_six() and (deep_pin or absf(pin.x)>2.5):
			var tube := tempo==2 and not emergency_setter and not c_outlet and not is_human(index)
			tube=tube and attack_route_for(hitter) in ["left","right"]
			var runway:float=(players[hitter].position-pin).slide(Vector3.UP).length()
			var outlet_delay:=.10 if active_identities.get(index,-1)==6 else 0.
			var minimum_flight := high_pin_flight_budget(pin.x,runway,outlet_delay)
			var full_rise:float=driver.jump.flight_duration((driver.jump.max_height-.2032)*driver.planned_jump_effectiveness,true)
			var ready_time := 0. if is_human(hitter) else pin_approach_time(hitter,pin,full_rise)
			if not tube: minimum_flight=maxf(minimum_flight,ready_time+.075)
			if high_outlet: minimum_flight=maxf(minimum_flight,maxf(1.55,ready_time+.12))
			if pin.x>2.5 and players[hitter].position.x>CourtDimensions.HALF_WIDTH-.05:
				var long_outlet:=smoothstep(4.1,5.2,pin.x-point.x)
				pin=Vector3(minf(pin.x+.34*long_outlet,maxf(4.05,pin.x)),pin.y,pin.z-.56*long_outlet)
				if not tube: minimum_flight=maxf(minimum_flight,zone_four_flight_time(pin.x-point.x))
			if c_outlet and not is_human(hitter):
				var staging_z := pin_staging(hitter,pin).z
				var retreat_left:=maxf(0.,players[hitter].position.z-(staging_z+.18))
				minimum_flight=maxf(minimum_flight,1.04+retreat_left/3.55)
			# A fast lateral outlet can reach the pin before the hitter squares the palm.
			if not tube and not emergency_setter and not is_human(index) and not is_human(hitter) and not c_outlet and pin.z<Net.NET_Z-1.25:
				var cross_court_span := absf(pin.x-point.x)
				if cross_court_span>5.5: minimum_flight=maxf(minimum_flight,cross_court_span/4.1)
			if emergency_setter:
				var reachable: Vector3=players[index].reachable_set(point,pin,airborne,carry,minimum_flight)
				var span := (reachable-point).slide(Vector3.UP).length()
				minimum_flight=maxf(minimum_flight,span/6.2)
				loose_emergency_pin=absf(reachable.x)<2.5 and absf(pin.x-reachable.x)>.9
				if loose_emergency_pin:
					var chase := (reachable-players[hitter].position).slide(Vector3.UP).length()
					minimum_flight=maxf(minimum_flight,clampf(.99+chase/4.3,1.45,2.25))
			if tube:
				minimum_flight=tube_pin_flight_budget(point,pin,ready_time+.06)
				if deep_pin: minimum_flight=maxf(minimum_flight,ready_time+.06)
			else:
				minimum_flight+=.24*smoothstep(3.60,4.07,driver.set_contact_height())
				if diagonal_pin_entry(hitter,pin):
					minimum_flight+=.29*smoothstep(5.1,6.45,absf(players[hitter].position.x))
			apex=driver.apex_for_set_time(point.y,apex,minimum_flight)
		var custom_peak := requested_set_peak(index,hitter,tempo,point,pin)
		if cpu_sixes and is_human(hitter) and attack_route_for(hitter)=="pipe" and not is_finite(custom_peak):
			custom_peak=six_set_apex(point.y,driver.set_contact_height(),manual.requested_tempo)
		if quick_feed.is_empty() and is_finite(custom_peak):
			apex=maxf(apex if deep_pin else point.y+.18,custom_peak)
		if is_finite(drill_set_apex): apex = maxf(point.y+0.18,drill_set_apex)
		var planned_quick := six_on_six() and hitter==front_middle(side) and tempo in [0,1] and planned_middle_tempo(side)==tempo
		var committed_planned_quick := planned_quick and tempo==0 and quick_actor[side]==hitter and quick_flight[side]==flight_number
		if planned_quick and not is_finite(custom_peak):
			var minimum_time := (0. if committed_planned_quick else .74) if tempo==0 else .94
			var peak_floor := 3.46 if committed_planned_quick and transition_possession[side] else 3.10
			apex=driver.apex_for_set_time(point.y,maxf(point.y+.18,peak_floor),minimum_time)
		if committed_planned_quick and transition_possession[side] and is_finite(custom_peak) and point.y>custom_peak+.25:
			# A high hand release already exceeds the selected peak. Use only enough lift to clear the hands.
			apex=point.y+.08
		if cpu_sixes and hitter==front_middle(side) and tempo==1 and not set_jumps[hitter].active and quick_feed.is_empty():
			# A grounded one must still allow the approach after playbook and accuracy adjustments.
			var runway:float=(players[hitter].position-pin).slide(Vector3.UP).length()
			var rise:float=driver.jump.flight_duration(driver.approach_jump_height()*driver.approach_jump_effectiveness(),true)*.46
			var lateral:=absf(players[hitter].position.x-pin.x)
			var approach_time:=clampf(rise+.29+runway/6.2,.84,1.04)+.14*smoothstep(1.65,2.75,lateral)
			apex=driver.apex_for_set_time(point.y,apex,approach_time)
		var contact_height: float = driver.set_contact_height(apex)
		var falling_pin := six_on_six() and tempo>=2 and not is_human(hitter) and not c_outlet \
			and absf(pin.x)>2.5 and point.z<1.45 and lineup_role(hitter) in [1,3,4]
		if falling_pin:
			# The hands meet an off-net set farther down its arc, with the arm in front.
			var drop := lerpf(.13,.23,1.-smoothstep(-.25,1.45,point.z))
			contact_height=maxf(Net.NET_TOP+.32,contact_height-drop)

		last_set_apex = apex
		if not is_human(index):
			cpu_policy.used(side,"set lane")
			cpu_policy.used(side,"set height")
		var duration := (sqrt(2.*Flight.GRAVITY*maxf(0.,apex-point.y))+sqrt(2.*Flight.GRAVITY*maxf(0.,apex-contact_height)))/Flight.GRAVITY
		var fit := planned_quick_contact(hitter,point,apex) if committed_planned_quick else {}
		if not fit.is_empty():
			var target: Vector3 = fit.target
			pin=target
			contact_height=target.y
			duration=fit.time
		if planned_quick and not committed_planned_quick:
			pin=middle_set_lane(side,point)+error.slide(Vector3.UP).limit_length(.10)
		if not fit.is_empty() and airborne and transition_possession[side]:
			var precision := clampf(players[index].effective_rating("Hand setting")/100.,0.,1.)
			pin-=carry.slide(Vector3.UP)*(.22*duration*(1.-precision))
		pin=players[index].reachable_set(point,pin,airborne,carry,duration)
		var diving_pin := diving_set and not is_human(hitter) and absf(pin.x)>2.5
		if diving_pin:
			pin.x=clampf(pin.x,-CourtDimensions.HALF_WIDTH+.55,CourtDimensions.HALF_WIDTH-.55)
			pin.z=minf(pin.z,Net.NET_Z-.85)
		if pin_depth_trial.get("hitter",-1)==hitter:
			pin_depth_trial.offset=pin.z-float(pin_depth_trial.base)
			var depth_offset:float=pin_depth_trial.offset
			if absf(depth_offset)>=.08:
				set_decision+=" · %d cm %s"%[absi(roundi(depth_offset*100.)),"tighter" if depth_offset>0. else "off"]
		var motion: Vector3 = driver.set_toward_pin(point,pin,apex,contact_height)
		if not fit.is_empty():
			motion=(pin-point)/duration+Vector3.UP*(.5*Flight.GRAVITY*duration)
		var controlled_outlet := loose_emergency_pin or (diving_pin and not attackable_diving_outlet(hitter,pin,contact_height,duration))
		var airborne_quick:=not quick_feed.is_empty()
		if airborne_quick:
			var selected := airborne_quick_feed(hitter,point,tempo)
			if not selected.is_empty(): quick_feed=selected
			duration=quick_feed.time
			pin=quick_feed.target
			contact_height=pin.y
			motion=(pin-point)/duration+Vector3.UP*(.5*Flight.GRAVITY*duration)
			apex=point.y+maxf(0.,motion.y)**2/(2.*Flight.GRAVITY)
			last_set_apex=apex
		if technique==0 and not recoveries[index].has("save"):
			var release := frame.global_basis*motion
			var forward := players[index].global_basis.z.slide(Vector3.UP).normalized()
			var back := release.slide(Vector3.UP).normalized().dot(forward)<-.20
			recoveries[index]["bump_set"]={"outgoing":release,"incoming":frame.global_basis*incoming,"effort":ForearmDrive.swing_effort(point,motion),"back":back}
			recoveries[index]["rise"]=maxf(Bump.FOREARM_RECOVERY_TIME/Bump.BUMP_SET_FOLLOW_RATE,recoveries[index].get("rise",0.))
		if six_on_six() and not is_human(index):
			trace.write("cpu_set_release",match_clock,{"setter":index,"hitter":hitter,"role":lineup_role(hitter),"tempo":tempo,"airborne_quick":airborne_quick,"release":point,"route":stock_attack_lane(hitter) if deep_pin else attack_lane_for(hitter),"runner":players[hitter].position,"target":pin,"apex":apex,"contact_height":contact_height,"arrival_seconds":duration,"hitter_stamina":players[hitter].stamina.fraction(),"set_speed_horizontal":motion.slide(Vector3.UP).length()})
		if cpu_sixes: record_set_choice(index,hitter,called_hitter,timed_read,emergency_setter,called_set)
		var contact_pin := Vector3(pin.x,contact_height,pin.z) if planned_quick or falling_pin else pin
		launch(world_point,frame.global_basis*motion,"set",index,1.0,hitter,frame.to_global(contact_pin),Vector3.INF,Vector3.INF,false,controlled_outlet,duration if airborne_quick or planned_quick or falling_pin else -1.)
		return
	if six_on_six() and not is_human(index) and touches==1 and flight_kind in ["spike","dump","block","free"] and not drill_pass_target.is_finite():
		var incoming_speed:=((path_point(sample_after)-path_point(sample_before))/(sample_after-sample_before)).length() if sample_after>sample_before else (velocity+Vector3.DOWN*flight_gravity()*elapsed).length()
		var skill:float=players[index].effective_rating("Forearm defense" if technique==0 else "Hand defense")
		var spread:=Bump.Accuracy.dig_spread(incoming_speed,skill)
		var offset:=Bump.Accuracy.sample_offset(spread)
		# Give hard digs room off the net without narrowing the lateral spread.
		if offset.z>0.: offset.z*=.62
		var outlet:=dig_target(index)
		var center:=Vector2(outlet.x,outlet.z)
		var aim:=center+Vector2(offset.x,offset.z)
		var apex:=maxf(point.y+.18,4.6+offset.y)
		var motion:=Flight.target_velocity(point,{"position":aim,"fit":"height","height":apex,"end_y":minf(2.15,apex-.15)},0.)
		world_motion=frame.global_basis*motion
		trace.write("dig_outlet",match_clock,{"player":index,"speed_kmh":incoming_speed*3.6,"center":center,"target":aim,"apex":apex,"spread":spread})
	if drill_pass_target.is_finite():
		world_motion = drill_pass_motion(world_point,world_motion)
	if send_free_ball or (not is_human(index) and touches == 3):
		world_motion = frame.global_basis*free_ball_motion(point,frame.global_basis.inverse()*world_motion)
	if touches==1 and flight_kind=="serve" and not drill_pass_target.is_finite() and warmup_hitter<0:
		var dt:=minf(.01,elapsed)
		var incoming_speed:float=path_point(elapsed).distance_to(path_point(elapsed-dt))/dt if dt>.00001 else velocity.length()
		var skill:float=players[index].effective_rating("Forearm reception" if technique==0 else "Hand reception")
		var radius:=Bump.Accuracy.serve_receive_radius(incoming_speed,skill)
		var offset:=Vector2.from_angle(randf()*TAU)*sqrt(randf())*radius
		var drop_sq:=maxf(0.,world_motion.y*world_motion.y+2.*Flight.GRAVITY*(world_point.y-2.2))
		var travel_time:=maxf(.25,(world_motion.y+sqrt(drop_sq))/Flight.GRAVITY)
		# Bias first-touch depth scatter off the tape without improving lateral accuracy.
		var toward_net:Vector3=frame.global_basis.z
		var scatter:=Vector3(offset.x,0.,offset.y)
		scatter-=toward_net*maxf(0.,scatter.dot(toward_net))*(.68 if six_on_six() else .45)
		if six_on_six():
			# A clean platform still has to absorb the pace. Keep the existing
			# netward tail and let extra error leak sideways and off the net.
			var pace:=smoothstep(85.,145.,maxf(incoming_speed,velocity.length()*.92)*3.6)
			var pressure:=pace*lerpf(1.12,.78,clampf(skill/100.,0.,1.))
			scatter.x*=1.+.55*pressure
			scatter-=toward_net*pressure*(1.05+.35*absf(offset.y))
		world_motion+=scatter/travel_time
	var crossing := (Net.NET_Z-world_point.z)/world_motion.z if absf(world_motion.z)>0.001 else -1.0
	var over := crossing > 0.0 and crossing < Flight.landing_time(world_point,world_motion)
	if over:
		var crossing_point := world_point+world_motion*crossing+Vector3.DOWN*0.5*Flight.GRAVITY*crossing*crossing
		# A teammate can still play a low pass before it reaches the net.
		over = crossing_point.y >= Net.NET_TOP+0.02
	if touches==1 and flight_kind=="serve":
		var target_height:=2.2
		var rise_sq:=world_motion.y*world_motion.y+2.*Flight.GRAVITY*(world_point.y-target_height)
		var pass_gap:=INF
		if rise_sq>=0. and not over:
			var seconds:=(world_motion.y+sqrt(rise_sq))/Flight.GRAVITY
			if seconds>0.:
				var at:=frame.to_local(world_point+world_motion*seconds)
				pass_gap=(at-SETTER_BASE).slide(Vector3.UP).length()
		if pass_gap<=1.25:
			career_count(index,"in_system_pass")
			if perfect_serve_timing:
				career_count(index,"perfect_pass")
				if technique!=0: career_count(index,"perfect_hands")
				if absf(spin)>4. and velocity.length()*3.6>=90.: career_count(index,"perfect_spin_receive")
		elif pass_gap>3.5: career_count(index,"shank")
	var outgoing_spin := Flight.reception_backspin(world_motion,ball_spin.length(),technique!=0) if touches==1 or technique==0 else Vector3.ZERO
	if technique == 0 and sample_after > sample_before:
		var incoming_motion := (path_point(sample_after)-path_point(sample_before))/(sample_after-sample_before)
		outgoing_spin = Flight.forearm_spin(incoming_motion,world_motion,ball_spin,BallPreview.RADIUS)
	var overpass:=over and touches==1 and not send_free_ball
	launch(world_point,world_motion,("dump" if touches == 2 and technique != 0 else "free") if over else "pass",index,outgoing_spin.length(),-1,Vector3.ZERO,Vector3.INF,outgoing_spin)
	if overpass and flight_kind=="free": overpass_flight=flight_number

func read_pin_depth(setter:int,hitter:int,pin:Vector3,technique:int) -> float:
	var actor := players[hitter]
	var group := pin_depth_reads.reach_key(actor.attributes,diagonal_pin_entry(hitter,pin))
	var skill:float=players[setter].effective_rating("Forearm setting" if technique==0 else "Hand setting")
	var width := pin_depth_reads.range_width(skill)
	var upper := minf(width*.5,Net.NET_Z-.20-pin.z)
	var lower := upper-width
	var offset := pin_depth_reads.suggest(hitter,group,lower,upper,skill)
	pin_depth_trial={"hitter":hitter,"group":group,"base":pin.z,"offset":offset,"struck":false}
	return pin.z+offset

func finish_pin_depth(outcome:float) -> void:
	pin_depth_reads.remember(pin_depth_trial.hitter,pin_depth_trial.group,pin_depth_trial.offset,outcome)
	pin_depth_trial.clear()

func drill_pass_motion(contact: Vector3, motion: Vector3) -> Vector3:
	# Keep the receiver's existing aim error and move the descending arrival to the target height.
	var floor_time := Flight.landing_time(contact,motion)
	var landing := contact+motion*floor_time
	var height := drill_pass_target.y
	var rise := sqrt(maxf(0.0,2.0*Flight.GRAVITY*(height+0.28-contact.y)))
	var vertical := rise if drill_set_pin.is_finite() else maxf(motion.y,rise)
	var discriminant := vertical*vertical+2.0*Flight.GRAVITY*(contact.y-height)
	var arrival_time := maxf(0.08,(vertical+sqrt(maxf(0.0,discriminant)))/Flight.GRAVITY)
	var destination := drill_pass_target if drill_set_pin.is_finite() else landing
	var horizontal := (destination-contact).slide(Vector3.UP)/arrival_time
	return horizontal+Vector3.UP*vertical

func dump_cooldown_allows(side: int, estimate: float) -> bool:
	return estimate>=.99 or dump_looks[side]-last_ordinary_dump[side]>=10

func release_called_dump(point:Vector3,contact:Vector3,tip:bool) -> void:
	var target:Vector3=manual.aim_set()
	var fraction:=clampf((Net.NET_Z-point.z)/maxf(.1,target.z-point.z),.04,.95)
	var clearance:=Net.NET_TOP+Net.RADIUS+(.13 if tip else .32)
	var lift:=maxf(0.,clearance-lerpf(point.y,target.y,fraction))
	var seconds:=maxf(.57 if tip else .90,sqrt(2.*lift/(Flight.GRAVITY*fraction*(1.-fraction))))
	var motion:Vector3=frames[0].global_basis*((target-point)/seconds+Vector3.UP*.5*Flight.GRAVITY*seconds)
	stroke=("Right-hand back dump" if manual.tip_guard.get("back",false) else "Left-hand tip") if tip else "Standing set over"
	if tip:
		mark_strike(0,contact)
		recoveries[0]["left_dump"]={"point":contact,"push":motion.normalized(),"guard":manual.tip_guard.duplicate()}
		recoveries[0]["hold"]=.14
	set_decision=stroke
	play_touch()
	launch(contact,motion,"dump",0,0.,-1,Vector3.ZERO,Vector3.INF,Vector3.INF,true)

func try_left_hand_dump(index: int, point: Vector3, world_point: Vector3) -> bool:
	var side := team(index)
	var frame := frames[side]
	var plan := dump_plan(index,point)
	if plan.is_empty() or not dump_cooldown_allows(side,plan.score): return false
	var attack := rate_set_options(index,point)
	if plan.score < float(attack.get("score",0.)): return false
	var motion: Vector3 = plan.motion
	var push := frame.global_basis*motion.normalized()
	var tip := Bump.HandPose.left_dump_tip(players[index],world_point,push,1.)
	if tip.distance_to(world_point)>Net.RADIUS+.075: return false
	recoveries[index]["left_dump"] = {"point":world_point,"push":push}
	if plan.score<.99: last_ordinary_dump[side] = dump_looks[side]
	stroke = "Left-hand tip"
	mark_strike(index,world_point)
	play_touch()
	released_set_reads[index]={"action":"Setter dump","reason":"Open court %.2f · best set %.2f"%[plan.score,attack.get("score",0.)],"candidates":attack.get("candidates",{})}
	trace.write("left_hand_dump",match_clock,{"setter":index,"contact":world_point,"tip_gap":tip.distance_to(world_point),"target":plan.target,"score":plan.score,"set_score":attack.get("score",0.)})
	launch(world_point,frame.global_basis*motion,"dump",index,0.,-1,Vector3.ZERO,Vector3.INF,Vector3.INF,true)
	return true

func open_dump_target(setter: int, contact: Vector3) -> Vector3:
	return dump_plan(setter,contact).get("target",Vector3(0.,Flight.FLOOR,Net.NET_Z+3.))

func dump_plan(setter: int, contact: Vector3) -> Dictionary:
	if contact.z>=Net.NET_Z-.05: return {}
	var side := team(setter)
	var frame := frames[side]
	var coverage := PackedVector2Array()
	for defender in slots_for(1-side):
		var at := frame.to_local(players[defender].global_position)
		coverage.append(Vector2(at.x,at.z))
	var best := {}
	var best_score := -INF
	var control: float = lerpf(.75,1.,players[setter].stamina.effectiveness())
	for x: float in [-3.7,-1.9,0.,1.9,3.7]:
		for depth: float in [1.35,2.55,3.9,5.2]:
			var target := Vector3(x,Flight.FLOOR,Net.NET_Z+depth)
			var fraction := (Net.NET_Z-contact.z)/(target.z-contact.z)
			var linear_height := lerpf(contact.y,Flight.FLOOR,fraction)
			var needed := maxf(0.,Net.NET_TOP+Net.RADIUS+.085-linear_height)
			var minimum := sqrt(2.*needed/(Flight.GRAVITY*fraction*(1.-fraction)))
			var time := maxf(minimum,sqrt(2.*maxf(0.,contact.y-Flight.FLOOR)/Flight.GRAVITY)*.90)
			var motion := (target-contact)/time+Vector3.UP*.5*Flight.GRAVITY*time
			var apex := contact.y+maxf(0.,motion.y)**2/(2.*Flight.GRAVITY)
			if apex>maxf(contact.y+.24,Net.NET_TOP+.53) or not dump_can_land_in_court(contact,motion): continue
			var landing := Vector2(target.x,target.z)
			var crossing := lerpf(contact.x,x,fraction)
			var margin := INF
			var wall_risk := 0.
			for defender in coverage:
				margin = minf(margin,(defender.distance_to(landing)-.45)/4.7+.17-time)
				if defender.y<=Net.NET_Z+.85:
					wall_risk = maxf(wall_risk,1.-smoothstep(.45,1.24,absf(defender.x-crossing)))
			var score := smoothstep(-.30,.48,margin)*(1.-.8*wall_risk)*control
			var rank := score-time*.035
			if rank>best_score:
				best_score = rank
				best = {"target":target,"motion":motion,"score":score,"apex":apex}
	return best

func dump_can_land_in_court(point: Vector3, motion: Vector3) -> bool:
	if motion.z <= 0.001: return false
	var landing := Flight.landing_time(point,motion)
	var cross := (Net.NET_Z-point.z)/motion.z
	if cross <= 0.0 or cross >= landing: return false
	var at_net := point+motion*cross+Vector3.DOWN*0.5*Flight.GRAVITY*cross*cross
	var floor_point := point+motion*landing
	return absf(at_net.x) <= CourtDimensions.HALF_WIDTH and at_net.y >= Net.NET_TOP+0.02 and CourtDimensions.contains(floor_point,CourtDimensions.LINE_MARGIN)

func owns_action(index: int, allow_serve_move := false) -> bool:
	if manual and is_human(index) and not manual.reception.motion.is_empty(): return true
	if blocks.has(index) or set_jumps[index].active: return true
	var actor := players[index]
	if cpu_reception.owns_pose(actor) or backup_reception.owns_pose(actor): return true
	if not drill_set_pin.is_finite() and serve.player == actor and not serve.moved_after_contact and serve.swing_time < serve.recovery_end():
		if not allow_serve_move or not serve.can_run_after_contact(): return true
	var driver := attackers[team(index)]
	return driver.enabled and driver.setter == actor and (driver.jump.active or driver.stage == driver.Stage.HIT)

func finish_mapped_receive_pose(receiver: Node3D = null) -> void:
	if receiver==null: receiver=cpu_reception
	if receiver.motion.is_empty():
		receiver.stop_pose()
		return
	var actor: Node3D = receiver.mapper.player
	var index := players.find(actor)
	if index < 0:
		receiver.stop_pose()
		return
	if not recoveries.has(index):
		begin_recovery(index)
	var recovery: Dictionary = recoveries[index]
	recovery["hold"] = maxf(.09,recovery.get("hold",0.))
	recovery["rise"] = maxf(.40,recovery.get("rise",0.))
	var reflected := actor.basis.determinant()<0.
	if reflected: recoveries[index]["mapped_mirror"] = true
	receiver.stop_pose(reflected,false)
	animated[index]=true

func end_recovery(index: int) -> void:
	if recoveries.get(index,{}).get("mapped_mirror",false):
		var actor := players[index]
		var facing := actor.basis.z
		actor.basis = Basis(Vector3.UP,atan2(facing.x,facing.z))*Basis.from_scale(actor.basis.get_scale().abs())
	recoveries.erase(index)

func begin_recovery(index: int) -> void:
	var actor := players[index]
	var rig: Skeleton3D = actor.skeleton
	var pose: Array[Transform3D] = []
	var rotations: Array[Quaternion] = []
	for bone in rig.get_bone_count():
		var sample:=rig.get_bone_pose(bone)
		pose.append(sample)
		rotations.append(sample.basis.orthonormalized().get_rotation_quaternion().normalized())
	var recovery := {"started":match_clock,"pose":pose,"rotations":rotations,"animation":receive_animation_labels.get(index,"")}
	var previous_recovery:Dictionary=recoveries.get(index,{})
	if previous_recovery.has("dig_heading"):
		recovery["dig_heading"]=previous_recovery.dig_heading
	elif not is_human(index) and defensive_ball() and index==cpu_choice and not cpu_is_setting(index):
		recovery["dig_heading"]=atan2(actor.basis.z.x,actor.basis.z.z)
	if previous_recovery.get("mapped_mirror",false): recovery["mapped_mirror"] = true
	var bump := platforms[index]
	if is_finite(bump.touch_time) and not bump.hand_setting and not bump.low_save.active:
		recovery["hold"] = 0.06
		recovery["rise"] = RECOVERY_TIME-0.06
	if is_finite(bump.touch_time) and (bump.knee_bend_depth > 0.001 or bump.fast_back_receive or bump.reach.get("tier",0) == 2) and not bump.low_save.active:
		recovery["hold"] = FAST_RECEIVE_HOLD
		recovery["rise"] = squat_rise_duration if bump.knee_bend_depth > 0.001 else FAST_RECEIVE_RISE
	if bump.forearm_setting and bump.reach.has("custom_clip") and is_finite(bump.touch_time):
		recovery["hold"] = 0.02
		recovery["rise"] = Bump.FOREARM_RECOVERY_TIME
	if bump.hand_setting and not bump.defensive_hand_dig and is_finite(bump.release_time):
		recovery["hold"] = 0.08
		recovery["rise"] = 0.65
		recovery["spine_rise"] = 0.80
		if not bump.release_wrist_goals.is_empty():
			recovery["wrist_goals"] = bump.release_wrist_goals.duplicate()
			recovery["wrist_elapsed"] = bump.release_wrist_elapsed
			recovery["wrist_turn_end"] = bump.hand_release_delay()+Bump.HandPose.FRONT_WRIST_FOLLOW_TIME
	if bump.low_save.active:
		recovery["save"] = bump.low_save
		recovery["save_time"] = elapsed
		recovery["save_release"] = bump.touch_time if is_finite(bump.touch_time) else bump.low_save.contact_time+0.07
		bump.low_save = Bump.LowSave.new()
	recoveries[index] = recovery
	actor.animator.speed_scale = 1.0
	animated[index]=true

func advance_recoveries(delta: float) -> void:
	for index in recoveries.keys():
		var recovery: Dictionary = recoveries[index]
		var age := match_clock-float(recovery.started)
		if recovery.has("save"):
			var time := float(recovery.save_time)+age*float(recovery.get("save_follow_rate",1.))
			if not recovery.save.finished(time):
				recovery.save.sample(players[index],time,recovery.save_release)
				if recovery.has("dig_heading"): preserve_dig_heading(players[index],recovery.dig_heading)
				animated[index] = true
				continue
			var final_time: float = recovery.save.end_time()
			recovery.save.sample(players[index],final_time,recovery.save_release)
			if recovery.has("dig_heading"): preserve_dig_heading(players[index],recovery.dig_heading)
			begin_recovery(index)
			animated[index] = true
			continue
		var hold: float = recovery.get("hold",0.0)
		var rise: float = recovery.get("rise",RECOVERY_TIME)
		var spine_rise: float = recovery.get("spine_rise",rise)
		if age >= hold+maxf(rise,spine_rise):
			end_recovery(index)
			continue
		var landing_set: bool = set_jumps[index].active
		if owns_action(index) and not landing_set: continue
		var actor := players[index]
		var rig: Skeleton3D = actor.skeleton
		if not landing_set:
			if actor!=cpu_reception.landing_actor and actor!=backup_reception.landing_actor and (not manual or actor!=manual.reception.landing_actor):
				actor.position.y=move_toward(actor.position.y,PLAYER_GROUND_Y,delta*3.8)
			if not recovery.get("idle_started",false):
				actor.play_action("idle",0.0)
				recovery["idle_started"]=true
			actor.animator.advance(delta)
		if recovery.has("dig_heading"): preserve_dig_heading(actor,recovery.dig_heading)
		animated[index] = true
		var weight := 1.0-smoothstep(hold,hold+rise,age)
		var spine_weight := 1.0-smoothstep(hold,hold+spine_rise,age)
		var wrist_goals: Dictionary = recovery.get("wrist_goals",{})
		for bone in rig.get_bone_count():
			if landing_set:
				var name_ := rig.get_bone_name(bone)
				if name_.begins_with("thigh_") or name_.begins_with("calf_") or name_.begins_with("foot_") or name_.begins_with("ball_") or name_ in ["root","pelvis"]: continue
			var bone_weight := spine_weight if spine_rise > rise and rig.get_bone_name(bone).begins_with("spine_") else weight
			var pose: Transform3D = recovery.pose[bone]
			rig.set_bone_pose_position(bone,rig.get_bone_pose_position(bone).lerp(pose.origin,bone_weight))
			var rotation:Quaternion=recovery.rotations[bone]
			if wrist_goals.has(bone):
				var elapsed_at_release: float = recovery.wrist_elapsed
				var turn_end: float = recovery.wrist_turn_end
				var initial := smoothstep(0.0,turn_end,elapsed_at_release)
				var progress := smoothstep(0.0,turn_end,elapsed_at_release+age)
				rotation = rotation.slerp(wrist_goals[bone],(progress-initial)/maxf(0.0001,1.0-initial))
				var wrist_hold := maxf(hold,turn_end-elapsed_at_release)
				bone_weight = 1.0-smoothstep(wrist_hold,hold+rise,age)
			rig.set_bone_pose_rotation(bone,rig.get_bone_pose_rotation(bone).slerp(rotation,bone_weight))
		if recovery.get("elbow_bend",0.)>0. and age > 0.0 and age < FAST_DIG_ELBOW_DURATION:
			ForearmDrive.recoil_platform(rig,age,recovery.elbow_bend)
		if recovery.has("bump_set"):
			var bump: Dictionary=recovery.bump_set
			ForearmDrive.apply(rig,actor.get_pose_author(),bump.outgoing,ForearmDrive.effort(bump.incoming,bump.outgoing),age*Bump.BUMP_SET_FOLLOW_RATE,true,bump.incoming,bump.effort,bump.back)
		if recovery.has("set_push") and age<Bump.HandPose.CPU_FOLLOW_TIME:
			var push:Dictionary=recovery.set_push
			Bump.HandPose.standing_set(actor,push.point,push.direction,push.direction.normalized(),age,1.)
		if recovery.has("left_dump") and age<(.40 if recovery.left_dump.get("guard",{}).get("back",false) else .25):
			var tip: Dictionary = recovery.left_dump
			var rear:bool=tip.get("guard",{}).get("back",false)
			var follow := smoothstep(-.033,.146,age) if rear else smoothstep(0.,.11,age)
			var weight_tip:=1.-smoothstep(.11,.25,age)
			var brush:Vector3=tip.push*.22*follow
			if tip.has("guard"):
				weight_tip=1.-smoothstep(.158,.40,age) if rear else 1.-smoothstep(.15,.25,age)
				tip.guard.curl=follow
				Bump.HandPose.keep_dump_guard(actor,tip.guard,1.-smoothstep(.23,.40,age) if rear else weight_tip)
				# Reach forward over the tape, then let the fingers sweep down.
				brush=tip.push*.36*follow+Vector3.UP*(.045*sin(PI*follow)-.08*smoothstep(.045,.15,age))
			if tip.get("guard",{}).get("back",false): brush=Vector3.ZERO
			Bump.HandPose.left_dump_tip(actor,tip.point+brush,tip.push,weight_tip)
		if recovery.has("kick_foot"):
			var flick := smoothstep(0.0,0.070,age)*(1.0-smoothstep(0.07,0.22,age))
			if flick > 0.001: pose_kick_leg(actor,recovery.kick_foot,(Vector3.UP*0.15+actor.global_basis.z*0.11)*flick)

func advance_set_jumps(delta: float) -> void:
	for index in players.size():
		var jump := set_jumps[index]
		if jump.active:
			if jump_set_started[index] and cpu_is_setting(index) and six_on_six() and not is_human(index) and active_identities.get(index,-1)==6:
				var leaves_floor:bool=jump.elapsed<=jump.load_duration() and jump.elapsed+delta>jump.load_duration()
				if leaves_floor and not libero_feet_behind_line(index):
					jump.active=false
					players[index].position.y=jump.start.y
					cancel_cpu_jump_set(index,"Libero takeoff crossed the attack line")
					continue
			if jump.elapsed<=jump.load_duration() and jump.elapsed+delta>jump.load_duration() and back_row_setter(index):
				setter_plants[index]=setter_plant_depth(index)
			jump.step(players[index],delta,Vector2.ZERO)
			var side:=team(index)
			if quick_actor[side]==index:
				if not jump.active or (flight_kind=="set" and quick_flight[side]!=flight_number):
					jump.attack_arm_lift=false
					quick_actor[side]=-1
				else:
					var runner:=players[index]
					if jump.elapsed<=jump.load_duration():
						var heading:=GroundMovement.middle_approach_yaw(jump.heading)
						runner.rotation.y=rotate_toward(runner.rotation.y,heading,delta*GymPaths.TURN_RATE)
						quick_plant[side].pose_ground_phases(quick_plant[side].camp_swing,delta,24.)
					var age:float=jump.elapsed-jump.load_duration()
					if age>0.:
						var frame:=frames[side]
						var goal:=frame.to_global(quick_lanes[side]+Vector3.UP*2.9)
						var swing_at:float=jump.air_time*.48
						# Wait on the draw while the setter still owns the first ball.
						var t:=minf(age-swing_at+.11,.025)
						var rig:Skeleton3D=players[index].skeleton
						var strike_offset:=rig.to_local(goal)-rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin
						preload("res://scripts/studio_drill_adjustment.gd").select_swing(runner,"middle",t-.11)
						quick_plant[side].camp_swing.apply(players[index],jump,"set",t,.11,goal,frame.to_global(SETTER_BASE),goal,goal,frame.to_global(Vector3(0.,.14,10.)),strike_offset,jump.height,1.,24.,1.,0,-1.,false,false,0.,false,false,false,false,false,INF,0.,true)
			animated[index] = true

# In team-local space +Z is straight across the net on either court.
func guarding_net(index: int, target_depth: float) -> bool:
	if target_depth < 2.25 or phase != Phase.LIVE: return false
	var side := team(index)
	if six_on_six():
		if Formation.zone(lineup_role(index),setter_zones[side]) not in [2,3,4]: return false
	elif defender_assignment[side] != index: return false
	if flight_kind in ["spike","dump"]: return side == receiving_team and index != cpu_choice
	return side != receiving_team and flight_kind in ["serve","pass","set","block","free"]

func support_pose_delta(index: int, actor: Player, delta: float, guard_net: bool) -> float:
	var deferred := float(deferred_cpu_pose[index])
	# Accumulate off-ball gait time across catch-up ticks. Navigation still runs each tick.
	var catch_up := intermediate_live_step and deferred+delta<.066
	var stagger := deferred==0. and (live_step_index+index)%2==0
	var distance_sq:=actor.global_position.distance_squared_to(ball.global_position)
	if low_spec and distance_sq>25. and team(index)!=receiving_team:
		stagger=deferred+delta<.049 and (live_step_index+index)%3!=0
	# Authored off-ball locomotion doesn't need an additional arm-vs-torso
	# solve on each draw. Only mark this draw, so a new action restores it.
	if low_spec and phase==Phase.LIVE and distance_sq>25. and not guard_net and not is_human(index) and index!=expected_hitter and index!=rally_setter and index!=cpu_choice and index!=backup_digger:
		actor.skeleton.set_meta("support_gait_frame",Engine.get_process_frames())
	if phase==Phase.LIVE and (stagger or catch_up) and not guard_net and not is_human(index) \
		and index!=expected_hitter and index!=rally_setter and index!=cpu_choice \
		and (not (low_spec or catch_up) or (index!=backup_digger and index!=rally_hitter)) \
		and (catch_up or low_spec or team(index)!=receiving_team) \
		and distance_sq>(9. if catch_up else 16.):
		InteractionTrace.deferred_support_poses+=1
		deferred_cpu_pose[index]=deferred+delta
		return 0.
	deferred_cpu_pose[index]=0.
	return delta+deferred

func advance_idle_players(delta: float) -> void:
	for index in players.size():
		if animated[index] or owns_action(index): continue
		var actor: Player = players[index]
		var ready_block := not is_human(index) and guarding_net(index,actor.position.z)
		if phase == Phase.LIVE and not is_human(index):
			var sight:=frames[team(index)].to_local(ball.global_position)-actor.position
			var yaw:=atan2(sight.x,sight.z) if six_on_six() and not ready_block else 0.
			if not ready_block and (active_identities.get(index,-1)==6 or (team(index)==receiving_team and (defensive_ball() or flight_kind=="serve"))):
				yaw=defensive_ready_yaw(sight,actor.rotation.y)
			if six_on_six() and index==front_middle(team(index)) and not ready_block:
				if team(index)==receiving_team and flight_kind in ["pass","set"]: yaw=0.
				elif actor.position.z>1.6: yaw=atan2(sight.x,maxf(1.25,sight.z))
			actor.rotation.y = rotate_toward(actor.rotation.y,yaw,delta*GymPaths.TURN_RATE)
		actor.animator.speed_scale = 1.0
		actor.play_action("idle")
		var pose_delta := support_pose_delta(index,actor,delta,ready_block)
		if pose_delta>0.: actor.animator.advance(pose_delta)
		if pose_delta>0. and not is_human(index):
			var steps := footwork[index]
			steps.step(Vector3.ZERO,pose_delta,1.0,true,ready_block,ready_block)

func advance_attackers(delta: float) -> void:
	for driver in attackers:
		if not driver.enabled: continue
		var index := players.find(driver.setter)
		var stage_before: int=driver.stage
		if cpu_second_spike and index==0 and back_row_setter(index) and (not driver.jump.active or driver.jump.elapsed<driver.jump.load_duration()):
			setter_plants[index]=setter_plant_depth(index)
		driver.tick_attack(delta)
		if index>=0 and driver.enabled and phase==Phase.LIVE and stage_before==driver.Stage.SET:
			var rig:Skeleton3D=players[index].skeleton
			var gaze:=rig.get_node_or_null("BallGaze")
			if gaze and ball.visible: gaze.follow_attack(rig,ball.global_position,delta)
		if index>=0 and stage_before==driver.Stage.SET and driver.stage==driver.Stage.MISS:
			record_action_timing(index,ActionTiming.attack_label(driver),{"grade":"Missed"})
		if flight_kind=="set" and index>=0 and index==set_attack_hitter and is_finite(driver.swing_drive_started):
			if driver.stage==driver.Stage.MISS: scout_missed_attack(index,driver)
			if driver.stage==driver.Stage.MISS or (driver.stage==driver.Stage.SET and driver.clock>=driver.swing_drive_started+driver.swing_drive_duration+.12):
				report_missed_set(index,"Attack swing missed the set")
		if not driver.enabled and index >= 0:
			begin_recovery(index)
			animated[index] = true

func player_game_point_attack() -> bool:
	return phase==Phase.LIVE and not spectator and not replay.active and score[0]+1>=win_score and score[0]>=score[1]+1 and flight_kind in ["spike","dump"] and last_player>=0 and team(last_player)==0

func last_serve_is_human() -> bool:
	return is_instance_valid(serve) and serve.player==human

func settle_point(delta: float) -> void:
	if manual and manual.service.launched and last_serve_is_human():
		manual.service.follow(self,delta)
		if manual.service.plant.active or serve.swing_time<serve.recovery_end(): animated[0]=true
	elif manual and manual.service.plant.active:
		manual.service.plant.step(human,delta,Vector2.ZERO)
		animated[0]=true
	elif not serve.moved_after_contact and serve.swing_time < serve.recovery_end(): serve.step(delta)
	InteractionTrace.begin_work()
	advance_set_jumps(delta)
	InteractionTrace.begin_work()
	advance_attackers(delta)
	InteractionTrace.end_work("attack_motion_and_contact")
	tick_blocks(delta,elapsed)
	advance_recoveries(delta)
	InteractionTrace.end_work("jump_and_recovery")
	advance_idle_players(delta)

# Give the two crossing blockers separate paths behind the middle until the pins exchange.
func block_pin_switch_target(index: int) -> Vector3:
	if not pending_pin_exchange.has(index) or service_team==receiving_team or flight_kind not in ["serve","pass","set","free"]: return Vector3.INF
	var side:=team(index)
	var role:=lineup_role(index)
	var home:=formation_home(index,true)
	var middle_home:=formation_home(front_middle(side),true)
	var center:=middle_home.x
	var direction:=1. if role==1 else -1.
	var current:=players[index].position
	if direction*(current.x-center)>=Formation.BLOCKER_SPACING:
		pending_pin_exchange.erase(index)
		return Vector3.INF
	var depth:float=minf(2.58,middle_home.z-.70)
	if role==3: depth-=.74
	home.z=depth
	if current.z>depth+.12: home.x=current.x
	return home

func block_lane_limits(index:int, target_depth:float) -> Vector2:
	var limits:=Vector2(-INF,INF)
	var side:=team(index)
	if target_depth<2.7 or players[index].position.z<2.6 or side==receiving_team or flight_kind not in ["set","pass"] or not six_on_six(): return limits
	var role:=lineup_role(index)
	if Formation.zone(role,setter_zones[side]) not in [2,3,4]: return limits
	var home_x:=formation_home(index,true).x
	for i in slots_for(side):
		if i==index: continue
		var neighbor_role:=lineup_role(i)
		if Formation.zone(neighbor_role,setter_zones[side]) not in [2,3,4]: continue
		var depth_gap:=absf(players[index].position.z-players[i].position.z)
		if depth_gap>=Formation.BLOCKER_SPACING: continue
		var spacing:=sqrt(Formation.BLOCKER_SPACING*Formation.BLOCKER_SPACING-depth_gap*depth_gap)
		var neighbor_home:=formation_home(i,true).x
		if neighbor_home<home_x: limits.x=maxf(limits.x,players[i].position.x+spacing)
		elif neighbor_home>home_x: limits.y=minf(limits.y,players[i].position.x-spacing)
	if limits.x>limits.y:
		var center:=(limits.x+limits.y)*.5
		return Vector2(center,center)
	return limits

func cpu_dig_turn_limit(index:int) -> float:
	if defensive_ball() and (rear_chaser==index or backup_digger==index): return PI
	return .78

func move_cpu(index: int, target: Vector3, delta: float, speed := 5.3, receive_facing := Vector3.INF, chase := false, turn_to_travel := false, turn_rate := 12.5, paced_run := false, run_cadence := 0.0, shuffle_pace := 0., outside_direction := 0., shoulder_x := 0., backpedal := false, approach_shuffle := false) -> void:
	if recoveries.has(index) or owns_action(index,true): return
	var movement_started := Time.get_ticks_usec() if measure_step_costs else 0
	var actor: Player = players[index]
	var advance_pose: bool = not animated[index]
	var is_server: bool = not drill_set_pin.is_finite() and serve.player == actor
	if is_server:
		if not serve.can_run_after_contact(): return
		if not serve.moved_after_contact:
			serve_run_started = match_clock
			var rig: Skeleton3D = actor.skeleton
			for bone in rig.get_bone_count():
				var name_ := str(rig.get_bone_name(bone))
				if name_.begins_with("spine_") or name_.begins_with("clavicle_") or name_.begins_with("upperarm_") or name_.begins_with("lowerarm_") or name_.begins_with("hand_"):
					serve_run_rotations[bone] = rig.get_bone_pose_rotation(bone)
		serve.moved_after_contact = true
	InteractionTrace.cpu_moves+=1
	InteractionTrace.begin_work()
	var side := team(index)
	var frame := frames[side]
	var local := frame.to_local(target)
	var switch_target:=block_pin_switch_target(index)
	if switch_target.is_finite():
		approach_shuffle=false
		local=switch_target
		receive_facing=Vector3.BACK
		backpedal=actor.position.z>local.z+.12
	# Turn and sprint on a long overpass close, then square up for the jump.
	var closing_overpass:bool=overpass_plan_flight==flight_number and overpass_action=="spike" and defender_assignment[side]==index and side==team(last_player)
	var block_stance := not backpedal and guarding_net(index,local.z) and not (closing_overpass and turn_to_travel)
	if block_stance:
		receive_facing = Vector3.BACK
		chase = false
		turn_to_travel = false
		paced_run = false
	var limits:=block_lane_limits(index,local.z)
	if not switch_target.is_finite():
		if outside_direction>0.: limits.x=maxf(limits.x,shoulder_x)
		elif outside_direction<0.: limits.y=minf(limits.y,shoulder_x)
	if limits.x<=limits.y: local.x=clampf(local.x,limits.x,limits.y)
	var offset := (local-actor.position).slide(Vector3.UP)
	var distance := offset.length()
	var heading := offset / distance if distance>0. else Vector3.ZERO
	var already_running: bool = actor.animator.current_animation == actor.animation_slots["run"]
	if not block_stance and shuffle_pace<=0. and is_server and offset.z > 0.75 and offset.z > absf(offset.x):
		chase = true
		turn_to_travel = true
		speed = maxf(speed,6.5)
	var run_distance := 0.18 if paced_run else (0.48 if already_running else 0.85)
	var run_alignment := 0.66 if already_running else 0.76
	var may_run := chase and distance > run_distance
	var yaw := 0.0
	var set_cover:=six_on_six() and flight_kind=="set" and expected_hitter>=0 and side==team(expected_hitter) and index!=expected_hitter and not block_stance
	var cover_face:=frame.to_local(ball.global_position)-actor.position if set_cover else Vector3.ZERO
	if set_cover and cover_face.slide(Vector3.UP).length_squared()>.01:
		yaw=atan2(cover_face.x,cover_face.z)
	elif (may_run and heading.dot(actor.basis.z.normalized()) >= run_alignment) or (turn_to_travel and distance > 0.25):
		yaw = atan2(heading.x,heading.z)
	elif receive_facing.is_finite() and not receive_facing.is_zero_approx():
		yaw = atan2(receive_facing.x,receive_facing.z)
		if not turn_to_travel: yaw = clampf(yaw,-1.03,1.03)
	if active_identities.get(index,-1)==6 and not turn_to_travel and not block_stance and rear_chaser!=index and not set_cover:
		yaw=defensive_ready_yaw(receive_facing if receive_facing.is_finite() else Vector3.BACK,actor.rotation.y)
	var facing_y := actor.rotation.y
	var pivot:=minf(turn_rate,GymPaths.TURN_RATE)
	if chase and turn_to_travel and rear_chaser==index and defensive_ball():
		pivot*=1.55
		run_alignment=.48
	var next_y := rotate_toward(facing_y,yaw,delta*pivot)
	if next_y!=facing_y: actor.rotation.y=next_y
	var sprint: bool = may_run and actor.stamina.can_sprint() and heading.dot(actor.basis.z.normalized()) >= run_alignment
	var first_touch := (index==cpu_choice or index==backup_digger) and side==receiving_team and not is_human(index) and not cpu_is_setting(index) and (flight_kind=="serve" or defensive_ball())
	var pace := shuffle_pace if shuffle_pace>0. else minf(speed,4.35)*CPU_SHUFFLE_SPEED_SCALE
	if backpedal and is_back_row_opposite(index): pace=maxf(pace,3.55)
	if sprint:
		pace = clampf(speed,0.65,CPU_SPRINT_SPEED) if paced_run else clampf(speed*1.24,5.85,CPU_SPRINT_SPEED)
	if roster_active and exhibition:
		pace*=lerpf(.78,1.18,float(actor.attributes.Speed)/100.)
	var block_scale:=1.
	if six_on_six() and not sprint and local.z>=2.9 and actor.position.z>=2.25 and flight_kind in ["pass","set"] and side!=receiving_team and Formation.zone(lineup_role(index),setter_zones[side]) in [2,3,4]:
		block_scale=lerpf(1.,GroundMovement.block_shuffle_scale(actor),absf(heading.x))
		pace*=block_scale
	if first_touch:
		pace=minf(pace,FIRST_TOUCH_SPEED_LIMIT if sprint else FIRST_TOUCH_SHUFFLE_SPEED)
	if sprint: actor.stamina.spend(delta*actor.stamina.SPRINT_DRAIN,"Sprint")
	var before := actor.position
	var velocity: Vector3 = court_velocities.get(index,Vector3.ZERO)
	if match_clock-float(movement_times.get(index,match_clock))>delta*2.: velocity=Vector3.ZERO
	var acceleration:=GymPaths.WALK_ACCELERATION*block_scale
	if chase and ((first_touch and defensive_ball()) or closing_overpass or (side==receiving_team and flight_kind=="serve" and leaving_serve())):
		acceleration=maxf(acceleration,11. if sprint else 8.)
	if chase and paced_run and flight_kind=="pass" and side==0 and side==receiving_team and manual_play_routes():
		var route_slot:int=manual.Playbook.Routes.find(attack_route_for(index))
		if route_slot>=0 and manual.base_tempos[route_slot]<=1:
			acceleration=maxf(acceleration,9.)
	var setting_footwork := index==rally_setter and cpu_is_setting(index)
	var setter_release := not external_point_reset and six_on_six() and chase and turn_to_travel and index!=cpu_choice \
		and side==receiving_team and lineup_role(index)==0 and flight_kind in ["serve","free"]
	if setter_release:
		acceleration=maxf(acceleration,10.0)
	elif setting_footwork:
		acceleration=maxf(acceleration,8.0)
	if backpedal: acceleration*=2.3 if is_back_row_opposite(index) else 1.75
	# A planted shuffle brakes toward the new lane before accelerating back across.
	var long_pin_run: bool = paced_run and expected_hitter==index and attackers[side].cpu_long_left_outlet()
	if (shuffle_pace>0. or long_pin_run or setting_footwork) and velocity.dot(heading)<0.:
		acceleration*=2.
	if long_pin_run and sprint:
		acceleration=maxf(acceleration,9.0)
	if roster_active and exhibition: acceleration*=lerpf(.82,1.15,float(actor.attributes.Athleticism)/100.)
	velocity=velocity.move_toward(heading*minf(pace,sqrt(2.*acceleration*distance)),acceleration*delta)
	if delta>0.:
		# Brake at the shoulder even if the incoming shuffle still carries lateral speed.
		var left_speed:=minf(0.,limits.x-actor.position.x)/delta
		var right_speed:=maxf(0.,limits.y-actor.position.x)/delta
		velocity.x=clampf(velocity.x,left_speed,right_speed)
	var passer:=priority_passer(index)
	if passer>=0 and delta>0.:
		var away:Vector3=(actor.position-players[passer].position).slide(Vector3.UP)
		var gap:=away.length()
		if gap>.001 and gap<1.15:
			var normal:=away/gap
			var passer_velocity:Vector3=court_velocities.get(passer,Vector3.ZERO)
			if match_clock-float(movement_times.get(passer,-INF))>2.*delta: passer_velocity=Vector3.ZERO
			var closing:float=(passer_velocity-velocity).dot(normal)
			var allowed:=maxf(0.,gap-.62)/delta
			if closing>allowed: velocity+=normal*(closing-allowed)
	if first_touch: velocity=velocity.limit_length(FIRST_TOUCH_SPEED_LIMIT)
	movement_times[index]=match_clock
	court_velocities[index]=velocity
	var world_step := frame.global_basis*(velocity*delta).limit_length(distance)
	var sweep_started := Time.get_ticks_usec() if measure_step_costs else 0
	InteractionTrace.end_work("cpu_move_navigation")
	InteractionTrace.begin_work()
	var safe := gym_contacts.travel(self,actor.global_position,world_step,actor.height_cm*.01)
	InteractionTrace.end_work("cpu_move_collision")
	if measure_step_costs:
		var sweep_finished := Time.get_ticks_usec()
		movement_costs_us.x += sweep_started-movement_started
		movement_costs_us.y += sweep_finished-sweep_started
		movement_started = sweep_finished
	var step_target := frame.to_local(safe)
	var grounded := Court.clamp_setter(step_target,CPU_COURT_FRONT_LIMIT)
	if is_server and before.z < Court.RUNOFF_NEAR_BASELINE:
		grounded.z = clampf(step_target.z,before.z,CPU_COURT_FRONT_LIMIT)
	if step_target.z>grounded.z+.00001 and velocity.z>0.:
		court_velocities[index].z=0.
	grounded.y = move_toward(before.y,PLAYER_GROUND_Y,delta*1.25)
	if before!=grounded: actor.position = grounded
	actor.animator.speed_scale = lerpf(1.60,1.92,smoothstep(5.85,8.4,pace)) if sprint else 1.0
	if sprint and paced_run:
		actor.animator.speed_scale = run_cadence if run_cadence > 0.0 else clampf(pace/3.7,0.22,2.05)
	if first_touch and sprint: actor.animator.speed_scale=clampf(pace/3.7,.75,1.15)
	var travel := (actor.position-before)/maxf(delta,.001)
	var reverse: bool=not approach_shuffle and not block_stance and (first_touch or backpedal or (not paced_run and shuffle_pace<=0.)) and actor.backpedaling(travel)
	InteractionTrace.begin_work()
	if reverse: actor.play_travel_gait(travel)
	else: actor.play_action("run" if sprint else "idle",0.10)
	# Multiple positioning passes can steer the same actor within one match tick.
	var pose_delta := support_pose_delta(index,actor,delta,block_stance) if advance_pose else 0.
	var previous_body_pose:Array[Transform3D]=[]
	var run_bones:PackedInt32Array
	if paced_run and pose_delta>0.:
		var rig: Skeleton3D = actor.skeleton
		if rig.get_meta("run_bones_version",-1)!=rig.get_version():
			var bones:=PackedInt32Array()
			for joint in ["pelvis","spine_01","spine_02","spine_03","neck_01","head","thigh_l","thigh_r","calf_l","calf_r","foot_l","foot_r","ball_l","ball_r"]:
				var bone:=rig.find_bone(joint)
				if bone>=0: bones.append(bone)
			rig.set_meta("run_bones",bones)
			rig.set_meta("run_bones_version",rig.get_version())
		run_bones=rig.get_meta("run_bones")
		for bone in run_bones: previous_body_pose.append(rig.get_bone_pose(bone))
	if pose_delta>0.: actor.animator.advance(pose_delta)
	InteractionTrace.end_work("cpu_move_animation")
	var steps := footwork[index]
	if sprint or reverse:
		steps.weight = 0.0
	elif pose_delta>0.:
		InteractionTrace.begin_work()
		var movement := actor.basis.inverse()*(actor.position-before).slide(Vector3.UP)
		if actor.mirror_animation: movement.x = -movement.x
		steps.step(movement.limit_length(delta*2.1)/maxf(delta*2.1,0.001),pose_delta,clampf(pace/2.06,0.65,2.25),true,block_stance or approach_shuffle,block_stance)
		InteractionTrace.end_work("cpu_move_footwork")
	if pose_delta>0. and not previous_body_pose.is_empty():
		var rig: Skeleton3D = actor.skeleton
		var weight := 1.0-exp(-pose_delta/0.066)
		for k in run_bones.size():
			var bone:=run_bones[k]
			var prior:=previous_body_pose[k]
			var next_pose:=rig.get_bone_pose(bone)
			if prior==next_pose: continue
			var pose:=prior.interpolate_with(next_pose,weight)
			rig.set_bone_pose_rotation(bone,pose.basis.get_rotation_quaternion())
			if prior.origin!=next_pose.origin: rig.set_bone_pose_position(bone,pose.origin)
	if is_server and not serve_run_rotations.is_empty():
		var blend := smoothstep(0.0,SERVE_RUN_BLEND,match_clock-serve_run_started)
		if blend >= 1.0: serve_run_rotations.clear()
		else:
			var rig: Skeleton3D = actor.skeleton
			for bone in serve_run_rotations:
				var source: Quaternion = serve_run_rotations[bone]
				rig.set_bone_pose_rotation(bone,source.slerp(rig.get_bone_pose_rotation(bone),blend))
	animated[index] = true
	if measure_step_costs:
		movement_costs_us.z += Time.get_ticks_usec()-movement_started
		movement_costs_us.w += 1

func arrival(height: float) -> float:
	if sharing_flight_reads:
		if reusable_arc:
			# Only the raw descending crossing is constant. A miss or a crossing
			# already behind us still resolves to the end of this flight.
			if not position_arrivals.has(height):
				position_arrivals[height]=descending_crossing(height,flight_gravity())
			var crossing:float=position_arrivals[height]
			return clampf(crossing,elapsed,duration) if crossing>=elapsed-.00001 else duration
		if not position_arrivals.has(height):
			position_arrivals[height]=calculate_arrival(height)
		return position_arrivals[height]
	return calculate_arrival(height)

func descending_crossing(height:float,gravity:float) -> float:
	var discriminant := velocity.y*velocity.y+2.*gravity*(origin.y-height)
	if discriminant<0.: return -INF
	return set_strike_pace.clock_time((velocity.y+sqrt(discriminant))/gravity)

func calculate_arrival(height: float) -> float:
	var start := elapsed
	if touched_tape and not net_hit.is_empty(): start = maxf(start,float(net_hit.release_time))
	var beginning := start
	var end := flight_end()
	if flight_kind!="serve" and net_hit.is_empty():
		var gravity := flight_gravity()
		if gravity>0.:
			var crossing := descending_crossing(height,gravity)
			return clampf(crossing,start,end) if crossing>=start-.00001 else end
	if not touched_tape and not net_hit.is_empty() and net_hit.kind == "under":
		end = minf(end,float(net_hit.time))
	if beginning >= end: return end
	var previous_y := path_point(start).y
	for i in range(1,26):
		var next := lerpf(beginning,end,i/25.0)
		var next_y := path_point(next).y
		if previous_y >= height and next_y <= height:
			for refine in 8:
				var middle := (start+next)*0.5
				if path_point(middle).y > height: start = middle
				else: next = middle
			return next
		start = next
		previous_y = next_y
	return end

func select_receiver() -> void:
	var side := receiving_team
	var point := path_point(arrival(1.10))
	var first := first_on(side)
	var urgent:=six_on_six() and flight_kind in ["free","block","pass","dump","spike"] and flight_end()-elapsed<.58
	if urgent:
		var landing:=path_point(maxf(elapsed,flight_end()-.04)).slide(Vector3.UP)
		var closest:=INF
		cpu_choice=-1
		for i in slots_for(side):
			if i==last_player and side==possession_team and touches>0 and not last_was_block: continue
			var gap:=players[i].global_position.slide(Vector3.UP).distance_squared_to(landing)
			if recoveries.has(i) or blocks.has(i): gap+=1.
			if gap<closest:
				closest=gap
				cpu_choice=i
	elif side == possession_team and touches > 0 and not last_was_block and not touched_tape:
		cpu_choice = setter_for_pass(last_player) if touches == 1 else (partner_of(last_player) if count_for(side) == 2 else nearest_on_team(side,point,last_player))
	elif warmup_receiver>=0 and not setter_skips_serve_receive(warmup_receiver) and flight_kind=="free" and team(warmup_receiver)==side:
		cpu_choice=warmup_receiver
	elif defensive_ball():
		cpu_choice=-1
		var best_cost := INF
		var end:=flight_end()
		for index in slots_for(side):
			if setter_skips_serve_receive(index) or cannot_cover_own_attack(index) or committed_middle_on_dump(index) or (index==last_player and not last_was_block): continue
			var at := dig_intercept(index)
			var contact := path_point(at)
			var offset:Vector3=(contact-players[index].global_position).slide(Vector3.UP)
			var read_at := maxf(elapsed,defense_read_time(index))
			var run_weight:=smoothstep(.50,.85,players[index].global_basis.z.normalized().dot(offset.normalized()))
			var pace:=lerpf(FIRST_TOUCH_SHUFFLE_SPEED,FIRST_TOUCH_SPEED_LIMIT,run_weight)
			var cost:=offset.length()-maxf(0.,at-read_at-.06)*pace
			if at>=end-.025: cost+=3.
			if blocks.has(index): cost += 2.0
			if recoveries.has(index) and recoveries[index].has("save"): cost += 2.4
			if index == defender_assignment[side]: cost += 0.30
			if active_identities.get(index,-1)==6: cost-=.85
			if cost < best_cost:
				cpu_choice = index
				best_cost = cost
	elif count_for(side) >= 3:
		cpu_choice = nearest_on_team(side,point,-1,-1,true)
	elif point.distance_squared_to(players[first].global_position) <= point.distance_squared_to(players[first+1].global_position):
		cpu_choice = first
	else: cpu_choice = first+1
	if flight_kind=="serve" and side!=possession_team and serve_responsibility<0: serve_responsibility=cpu_choice
	if is_human(0) and side == 0 and cpu_choice == 0 and side != possession_team and not is_finite(platforms[0].pressed_at):
		if point.slide(Vector3.UP).distance_to(human.global_position.slide(Vector3.UP)) > 1.65:
			var fallback:=nearest_on_team(0,point,0,previous_attacker if last_was_block else -1,true)
			if fallback>=0: cpu_choice=fallback
	cpu_technique = 0
	cpu_dump = false
	cpu_fake_dump = false
	if cpu_choice<0 or is_human(cpu_choice): return
	var second_ball := not touched_tape and side == possession_team and touches == 1 and flight_kind == "pass"
	if second_ball and overhead_available(cpu_choice,2):
		cpu_technique = 2
	elif overhead_available(cpu_choice,1):
		cpu_technique = 1
	if second_ball and dump_look_flight[side]!=flight_number:
		dump_look_flight[side] = flight_number
		dump_looks[side] += 1
	if warmup_hitter<0 and second_ball and not (side==0 and called_this_pass) and not excluded_from_attack(cpu_choice):
		second_ball_options += 1
		var hand_point := frames[side].to_local(path_point(arrival(2.35 if cpu_technique == 2 else 1.92)))
		var tight := hand_point.z >= 2.65 and hand_point.z <= 3.70
		var can_fake := cpu_technique == 2 and hand_point.z >= 1.9 and hand_point.z <= 3.70
		if cpu_technique != 0 and (tight or can_fake):
			var dump := dump_plan(cpu_choice,hand_point) if tight else {}
			if not dump.is_empty() and dump_cooldown_allows(side,dump.score):
				var attack := rate_set_options(cpu_choice,hand_point)
				cpu_dump = dump.score>=maxf(.42,float(attack.get("score",0.)))
			cpu_fake_dump = not cpu_dump and can_fake and second_ball_options%3 == 2

const SECOND_BALL_FOREARM_HEIGHTS := [1.10,.79,.54]

func second_ball_recovery_delay(index: int) -> float:
	var recovery: Dictionary = recoveries.get(index,{})
	if recovery.has("save"): return INF
	if recovery.is_empty(): return 0.
	return maxf(0.,minf(.12,float(recovery.get("hold",.06)))-(match_clock-float(recovery.started)))

func second_ball_reach(index:int,opportunities:Array[Vector2]) -> float:
	if index==last_player or owns_action(index,true): return -INF
	var recovery_delay:=second_ball_recovery_delay(index)
	if not is_finite(recovery_delay): return -INF
	var actor:=players[index]
	var speed:=4.8*lerpf(.78,1.18,float(actor.effective_rating("Speed"))*.01)
	var best := -INF
	for chance in opportunities:
		var at := chance.x
		var point := path_point(at)
		if frames[team(index)].to_local(point).z>Net.NET_Z+.03: continue
		var lane := frames[team(index)].to_local(point)-actor.position
		lane.y = 0.
		var reserve := maxf(recovery_delay,.22 if chance.y>1.5 else .11)
		if at-elapsed<recovery_delay: continue
		var travel_time := maxf(0.,at-elapsed-reserve)
		var approach: Vector3 = court_velocities.get(index,Vector3.ZERO)
		var initial_speed := clampf(approach.dot(lane.normalized()),-speed,speed)
		var acceleration := 8.0
		var speeding_up := minf(travel_time,(speed-initial_speed)/acceleration)
		var travel := initial_speed*speeding_up+.5*acceleration*speeding_up**2+speed*(travel_time-speeding_up)
		best=maxf(best,.68+travel-lane.length())
	return best

func forearm_set_cue(index: int, require_reach := false) -> float:
	var first := flight_end()
	for height:float in SECOND_BALL_FOREARM_HEIGHTS:
		var at := arrival(height)
		if at>=flight_end()-.025: continue
		first=minf(at,first)
		if second_ball_reach(index,[Vector2(at,height)])>=0.: return at
	return flight_end() if require_reach else first

func player_has_set_window() -> bool:
	if not manual or not is_human(0) or lineup_role(0)!=0 or last_player<=0 or team(last_player)!=0: return false
	if receiving_team!=0 or not cpu_is_setting(0) or recoveries.has(0) or blocks.has(0): return false
	if rally_setter==0 and (set_jumps[0].active or is_finite(manual.set_met)): return true
	if elapsed>arrival(1.1)+.055: return false
	var radius:float=manual.jump_set_assist_radius(human.effective_rating("Hand setting"))
	var pocket:=human.position+human.basis.z.slide(Vector3.UP).normalized()*.19
	for height in [2.68,2.4,human.height_cm*.0108,1.1]:
		var at:=arrival(height)
		if at<elapsed-.055 or at>=flight_end()-.02: continue
		var point:=frames[0].to_local(path_point(at))
		if point.z>Net.NET_Z or point.y<height-.16: continue
		if (point-pocket).slide(Vector3.UP).length()<=radius: return true
	return false

func assign_emergency_setter() -> void:
	if not six_on_six() or flight_kind!="pass" or last_player<0 or not cpu_is_setting(last_player) or held_ball: return
	if player_has_set_window():
		if rally_setter!=0 and not cpu_second_spike:
			if rally_setter>=0:
				if is_finite(platforms[rally_setter].touch_time): return
				platforms[rally_setter].reset()
			rally_setter=0
			middle_set_takeover=-1
			next_touch_cue=INF
			select_receiver()
		return
	if elapsed<next_setter_read: return
	if cpu_second_spike and attackers[receiving_team].enabled: return
	cpu_second_spike=false
	next_setter_read=elapsed+.08
	if rally_setter<0 or is_finite(platforms[rally_setter].touch_time): return
	if set_jumps[rally_setter].active and elapsed<=next_touch_cue+.055: return
	var available: Array[Vector2] = []
	for height:float in [1.92]+SECOND_BALL_FOREARM_HEIGHTS:
		var time := arrival(height)
		if time<flight_end()-.025: available.append(Vector2(time,height))
	if available.is_empty(): return
	if lineup_role(rally_setter)==0 and second_ball_reach(rally_setter,available)>=0.: return
	var replacement := middle_in_setter_lane(rally_setter,available)
	var middle_takes := replacement>=0
	if not middle_takes:
		if second_ball_reach(rally_setter,available)>=(-.16 if flight_end()-elapsed>.34 else 0.): return
		var best := .02
		var last_outlet := -1
		for candidate:int in slots_for(possession_team):
			if candidate==rally_setter: continue
			var reach := second_ball_reach(candidate,available)
			if reach<0.: continue
			var candidate_lane := attack_lane_for(candidate)
			if candidate==rally_hitter and candidate_lane.is_finite() and absf(candidate_lane.x)>2.5:
				last_outlet=candidate
				continue
			if active_identities.get(candidate,-1)==6:
				replacement=candidate
				break
			if reach>best:
				replacement=candidate
				best=reach
		if replacement<0: replacement=last_outlet
	if replacement<0: return
	platforms[rally_setter].reset()
	rally_setter=replacement
	middle_set_takeover=replacement if middle_takes else -1
	setter_can_run_middle[possession_team]=false
	if rally_hitter==replacement: rally_hitter=-1
	next_touch_cue=INF
	select_receiver()
	cpu_dump=false
	cpu_fake_dump=false
	trace.write("emergency_setter",match_clock,{"setter":replacement,"passer":last_player,"middle_in_lane":middle_takes})

func middle_in_setter_lane(setter:int, opportunities:Array[Vector2]) -> int:
	if lineup_role(setter)!=0 or is_human(setter): return -1
	var middle := front_middle(team(setter))
	if is_human(middle) or second_ball_reach(middle,opportunities)<.12: return -1
	var start := players[setter].global_position.slide(Vector3.UP)
	var obstruction := players[middle].global_position.slide(Vector3.UP)
	for chance in opportunities:
		if chance.x<=elapsed or (chance.x-elapsed>.75 and start.distance_squared_to(obstruction)>.9*.9): continue
		var target := path_point(chance.x).slide(Vector3.UP)
		var lane := target-start
		if lane.length_squared()<1.: continue
		var along := (obstruction-start).dot(lane.normalized())
		if along<.15 or along>minf(2.5,lane.length()): continue
		if obstruction.distance_to(start+lane.normalized()*along)<.58 and second_ball_reach(middle,[chance])>=.12:
			return middle
	return -1

func cpu_is_setting(index: int) -> bool:
	return not touched_tape and team(index) == possession_team and touches == 1 and flight_kind == "pass"

func hand_contact_height(technique: int) -> float:
	if technique == 2:
		var apex := origin.y+maxf(velocity.y,0.0)**2/(2.0*Flight.GRAVITY)
		return clampf(apex-0.15,2.35,maxf(2.35,Bump.HandPose.CONTACT_HEIGHT+attack_vertical*0.0254-0.08))
	return Bump.HandPose.CONTACT_HEIGHT if defensive_ball() or flight_kind == "serve" else 1.92

func hand_receive_reach(index: int) -> float:
	if cpu_is_setting(index): return Bump.HandPose.SET_CONTACT_FORWARD
	if defensive_ball(): return HAND_DIG_REACH
	return Bump.HandPose.CONTACT_FORWARD if flight_kind == "serve" else 0.28

func cpu_hand_receive_too_fast(at: float) -> bool:
	var before := maxf(0.0,at-0.003)
	var after := minf(flight_end(),at+0.003)
	return after > before and path_point(before).distance_to(path_point(after)) > CPU_HAND_RECEIVE_MAX_SPEED*(after-before)

func cpu_prefers_fast_forearms(index: int, hand_at: float) -> bool:
	if not cpu_hand_receive_too_fast(hand_at): return false
	for height in [1.13,0.86,0.60,0.46]:
		var at := arrival(height)
		var point := path_point(at)
		if point.y < height-0.12 or at >= flight_end()-0.025: continue
		if frames[team(index)].to_local(point).z > Net.NET_Z: continue
		var gap := (point-players[index].global_position).slide(Vector3.UP).length()
		var travel := 4.35*CPU_SHUFFLE_SPEED_SCALE*maxf(0.0,at-elapsed-0.10)
		var reach := 1.32 if height >= 0.60 else 1.55
		if gap <= travel+reach: return true
	return false

func cpu_should_backshuffle(index: int, contact: Vector3, cue: float) -> bool:
	if not (defensive_ball() or flight_kind == "serve"): return false
	var frame := frames[team(index)]
	var approach := frame.to_local(contact)-frame.to_local(path_point(maxf(0.0,cue-0.06)))
	var depth := frame.to_local(contact).z-players[index].position.z
	return depth < -0.25 and approach.z < -0.05 and cpu_hand_receive_too_fast(cue)

# Keep the whole takeoff footprint behind the attack line. The ball itself can be in front.
const LIBERO_PLANT_Z := Net.NET_Z - 3.0 - 0.48

func libero_plant(stance:Vector3) -> Vector3:
	return Vector3(stance.x,PLAYER_GROUND_Y,minf(stance.z,LIBERO_PLANT_Z))

func libero_launch_speed(index:int,offset:Vector3) -> float:
	var approach:Vector3=court_velocities.get(index,Vector3.ZERO)
	return clampf(1.5 + approach.dot(offset.normalized()),1.5,4.35)

func libero_feet_behind_line(index:int) -> bool:
	var rig:Skeleton3D=players[index].skeleton
	for name_ in ["foot_l","foot_r","ball_l","ball_r"]:
		var foot:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(name_)).origin)
		if frames[team(index)].to_local(foot).z+.07>=Net.NET_Z-3.: return false
	return true

func cpu_set_contact_height(index: int, technique: int) -> float:
	var height := hand_contact_height(technique)
	if technique!=2 or not six_on_six() or cpu_dump or active_identities.get(index,-1)==6: return height
	if rally_hitter==front_middle(team(index)): return height
	return minf(height,float(players[index].height_cm)*.0108+.88)

func cancel_cpu_jump_set(index: int, reason: String, plant_gap := INF) -> void:
	var previous := cpu_technique
	var remaining := next_touch_cue-elapsed
	platforms[index].reset()
	jump_set_started[index]=false
	var standing_at := arrival(hand_contact_height(1)) if previous==2 else INF
	var standing_window: Array[Vector2] = [Vector2(standing_at,hand_contact_height(1))]
	cpu_technique=1 if previous==2 and overhead_available(index,1) and second_ball_reach(index,standing_window)>=0. else 0
	cpu_fake_dump=false
	cpu_dump=cpu_dump and cpu_technique==1
	next_touch_cue=INF
	queue_receive(index,cpu_technique)
	trace.write("cpu_set_fallback",match_clock,{"setter":index,"reason":reason,"from":previous,"to":cpu_technique,"lead":remaining,"plant_gap":plant_gap})

func overhead_available(index: int, technique: int) -> bool:
	if not is_human(index) and flight_kind == "serve" and not drill_feed_acceleration.is_finite() and serve.get_script() == SERVES[TOPSPIN_SERVE]: return false
	var first_contact := technique == 1 and (defensive_ball() or flight_kind == "serve")
	var setting := cpu_is_setting(index)
	var height := cpu_set_contact_height(index,technique) if setting and not is_human(index) else hand_contact_height(technique)
	var at := arrival(height)
	var read_at := maxf(elapsed,defense_read_time(index)) if first_contact and defensive_ball() else elapsed
	if first_contact and (at<read_at or (not is_human(index) and cpu_prefers_fast_forearms(index,at))): return false
	var frame := frames[team(index)]
	var point := frame.to_local(path_point(at))
	var actor := players[index]
	if setting and six_on_six() and active_identities.get(index,-1)==6:
		if technique!=2 or actor.position.z>=Net.NET_Z-3.: return false
		var stance:=point-Bump.HandPose.zone_four_facing(actor.position,ZONE_FOUR)*hand_receive_reach(index)
		var plant:=libero_plant(stance)
		var runway:=(plant-actor.position).slide(Vector3.UP).length()
		var drift:=(stance-plant).slide(Vector3.UP)
		var max_height:=jump_inches(index,attack_vertical)*.0254
		var lift:=clampf((point.y-PLAYER_GROUND_Y-1.72)*1.12,minf(.56,max_height),max_height)
		var rise:float=set_jumps[index].flight_duration(lift,true)*.43
		var speed:=minf(4.35,libero_launch_speed(index,drift)+sqrt(2.*GymPaths.WALK_ACCELERATION*runway))
		if point.y>PLAYER_GROUND_Y+Bump.HandPose.CONTACT_HEIGHT+lift*set_jumps[index].COURT_VERTICAL_SCALE+.12: return false
		if runway>.23+maxf(0.,at-elapsed-rise-.045)*4.35 or drift.length()>speed*rise+.14: return false
	var offset := (point-actor.position).slide(Vector3.UP)
	var range_ := (0.76 if technique == 2 else 0.92)+minf(0.88,maxf(0.0,at-elapsed-0.24)*2.4)
	if first_contact or setting:
		var approach := frame.global_basis.inverse()*(path_point(maxf(elapsed,at-0.08))-path_point(at))
		var forward := approach.slide(Vector3.UP).normalized()
		if setting and not is_human(index): forward=Bump.HandPose.zone_four_facing(actor.position,ZONE_FOUR)
		if forward.is_zero_approx(): forward = actor.basis.z
		offset -= forward*hand_receive_reach(index)
		var reserve := 0.32 if technique == 2 else 0.10
		var pace := 4.35*CPU_SHUFFLE_SPEED_SCALE if first_contact and (flight_kind == "serve" or cpu_hand_receive_too_fast(at)) else 4.15
		range_ = (0.48 if first_contact else 0.55)+maxf(0.0,at-read_at-reserve)*pace
	return point.z <= Net.NET_Z+0.05 and point.y >= height-0.12 and at < flight_end()-0.03 and (first_contact or setting or point.z >= actor.position.z-0.24) and offset.length() <= range_

func dig_intercept(index: int) -> float:
	var actor := players[index]
	var best := flight_end()
	var read_at := maxf(elapsed,defense_read_time(index))
	var best_cost := INF
	for height in [0.96,1.13,0.78,0.60,0.46]:
		var at := arrival(height)
		if at<read_at or at>=flight_end()-.025: continue
		var point := path_point(at)
		if frames[team(index)].to_local(point).z > Net.NET_Z: continue
		var approach := (path_point(maxf(0.0,at-0.06))-point).slide(Vector3.UP).normalized()
		var body_target := point-approach*FOREARM_DIG_REACH
		var offset := (body_target-actor.global_position).slide(Vector3.UP)
		var aligned := offset.normalized().dot(actor.global_basis.z.normalized())
		var run_weight := smoothstep(.50,.85,aligned)
		var pace := lerpf(4.35,7.2,run_weight) if is_human(index) else lerpf(FIRST_TOUCH_SHUFFLE_SPEED,FIRST_TOUCH_SPEED_LIMIT,run_weight)
		var cost := maxf(0.0,offset.length()-pace*maxf(0.0,at-read_at-0.06))+absf(height-0.86)*0.46
		if cost < best_cost:
			best = at
			best_cost = cost
	return best

func start_second_ball_spike(index: int, require_open_lane := false) -> bool:
	var manual_two:bool = is_human(index) and manual!=null and manual.wants_second_spike()
	if index==middle_set_takeover or (excluded_from_attack(index) and not (manual_two and back_row_setter(index))): return false
	if not manual_two and team(index)==0 and called_this_pass and cpu_is_setting(index): return false
	var side := team(index)
	var driver := attackers[side]
	if driver.enabled or recoveries.has(index): return false
	# A high jumper can reach above a low pass. Use the same descending
	# contact band as start_set so that the approach can still be queued.
	if manual_two and exhibition and roster_active: size_attack_jump(driver,index)
	var apex:=origin.y+maxf(0.,velocity.y)**2/(2.*Flight.GRAVITY)
	var reach:float=driver.set_contact_height(apex if manual_two else INF)
	if manual_two:
		# The approach caps elevation at the rig's legal lift even for maxed stats.
		var lift:=minf(Attack.maximum_attack_lift(players[index]),(driver.jump.max_height-.2032)*driver.planned_jump_effectiveness*Jump.COURT_VERTICAL_SCALE)
		reach=minf(reach,Attack.c_ball_rig_reach(players[index])+lift-.06)
	var at := arrival(reach)
	if not net_hit.is_empty() and (not manual_two or at>=net_hit.time): return false
	if at-elapsed < (0.38 if manual_two else 0.57) or at >= flight_end()-0.07: return false
	var frame := frames[side]
	var contact := frame.to_local(path_point(at))
	if not manual_two and (contact.z < 2.18 or contact.z > 3.68): return false
	var attacker := players[index]
	var gap := (contact-attacker.position).slide(Vector3.UP).length()
	if not manual_two and (gap < 0.45 or gap > 2.30): return false
	var blocker: int = defender_assignment[1-side]
	var wall := Vector3.INF
	if blocker >= 0:
		wall = frame.to_local(players[blocker].global_position)
		wall.z = Net.NET_Z+0.40
	if require_open_lane:
		if not cpu_spike_has_lane(contact): return false
		if blocker >= 0:
			var actual := frame.to_local(players[blocker].global_position)
			var lane_gap := absf(actual.x-contact.x)
			var closing_time := maxf(0.0,at-elapsed-0.25)
			var net_gap := maxf(0.0,actual.z-(Net.NET_Z+0.70))
			if Vector2(maxf(0.0,lane_gap-0.85),net_gap).length() <= closing_time*5.3: return false
	if manual_two:
		driver.timed_human=false
		driver.cpu_pin_attack=false
		driver.cpu_c_attack=false
		driver.human_pipe_attack=false
		driver.jump.plant_limit=INF
	set_cpu_swing_power(index)
	driver.cpu_middle_attack=false
	driver.human_middle_attack=false
	driver.middle_zero=false
	driver.off_net_shovel=false
	driver.deferred_shot_read=false
	driver.start_set(attacker,frame.to_local(origin),frame.global_basis.inverse()*velocity,contact,choose_shot(index,contact,wall),elapsed,false,manual_two)
	if not manual_two and not driver.find_approach_intercept(true).is_finite():
		driver.enabled=false
		return false
	driver.queue_jump(Vector2.ZERO)
	cpu_second_spike = driver.approach_jump_queued
	if not cpu_second_spike:
		driver.enabled=false
		return false
	if manual_two:
		manual.lane=-1
		manual.dump_call=false
		manual.set_jump=false
		manual.spike_error=INF
		setter_plants.erase(index)
	else:
		show_key(index,"Space")
	next_touch_cue = at
	return true

var line_read_error := 0.

func cpu_can_lunge(index: int, contact: Vector3, lead: float) -> bool:
	if contact.y < 0.42 or lead < -0.035: return false
	var actor := players[index]
	var gap := (contact-actor.global_position).slide(Vector3.UP).length()
	var lunge_reach := lerpf(1.02,1.32,smoothstep(0.035,0.22,lead))
	if gap <= lunge_reach: return true
	if lead < 0.10 or gap > 1.55: return false
	var bump := platforms[index]
	var offset: Vector3 = bump.to_local(contact)-bump.ready_contact()
	return Bump.Timing.practice_reach_tier(offset) == 2

func yield_to_manual_receiver(index: int, receiver: Node3D, delta: float) -> bool:
	if index<=0 or team(index)!=0 or not manual or not is_human(0) or setter_skips_serve_receive(0) or not manual.reception.owns_pose(human): return false
	var actor := players[index]
	if actor.position.y>PLAYER_GROUND_Y+.12 or blocks.has(index) or set_jumps[index].active: return false
	if defensive_ball(): return false
	var offset := (actor.position-human.position).slide(Vector3.UP)
	if offset.length()>=.94: return false
	if receiver.owns_pose(actor): receiver.stop_pose()
	var platform := platforms[index]
	if is_finite(platform.pressed_at): platform.reset()
	var side := signf(offset.x) if absf(offset.x)>.06 else signf(actor.position.x)
	if is_zero_approx(side): side=1.
	var target := human.position+Vector3.RIGHT*side*.88
	if absf(target.x)>CourtDimensions.HALF_WIDTH+.1:
		target=human.position+Vector3.RIGHT*(-side*.88)
	move_cpu(index,frames[0].to_global(target),delta,FIRST_TOUCH_SHUFFLE_SPEED,Vector3.BACK,false,false,9.,false,0.,FIRST_TOUCH_SHUFFLE_SPEED)
	return true

func try_chest_dig(index: int, previous: float) -> bool:
	if setter_skips_serve_receive(index): return false
	var actor := players[index]
	if not actor.chest_dig_enabled: return false
	if elapsed<defense_read_time(index) or (is_human(index) and not (manual and manual.reception.held) and not is_finite(platforms[index].pressed_at)): return false
	if last_player<0 or team(last_player)==team(index): return false
	if set_jumps[index].active or actor.position.y>PLAYER_GROUND_Y+.14: return false
	var front := actor.global_basis.z.normalized()
	var center := preload("res://scripts/gym_physics.gd").joint(actor,"spine_03")+front*.09
	var start := path_point(previous)
	var finish := ball.global_position
	if (finish-start).dot(front)>=0.: return false
	var touch := Geometry3D.get_closest_point_to_segment(center,start,finish)
	if touch.distance_to(center)>Net.RADIUS+.16: return false
	var side := team(index)
	var goal := frames[side].to_global(SETTER_BASE)
	var duration := 1.02
	var outgoing := (goal-touch).slide(Vector3.UP)/duration+Vector3.UP*6.
	var flight := flight_number
	record_action_timing(index,"Chest dig",ActionTiming.window(0.,-.18,.18,-.055,.055,true))
	receive_contact(index,touch,outgoing,0)
	return flight_number!=flight


func net_player_committed() -> bool:
	return overpass_flight==flight_number and overpass_plan_flight==flight_number and overpass_action in ["block","spike"] and elapsed<=overpass_at+.07

func tick_receive(delta: float, previous: float) -> void:
	if net_player_committed(): return
	if expected_hitter >= 0 and flight_kind == "set" and not touched_tape:
		var hitter := expected_hitter
		var driver := attackers[team(hitter)]
		if not is_human(hitter):
			if driver.jump.active: return
			var remaining: float = driver.pin_arrival-(driver.clock-driver.stage_start)
			var forecast: Vector3 = frames[team(hitter)].to_local(path_point(clampf(driver.pin_arrival,elapsed,flight_end())))
			var quick_outlet:=six_on_six() and attack_route_for(hitter)=="middle" and forecast.y>=Net.NET_TOP+Net.RADIUS and forecast.z<=Net.NET_Z-.12
			var pin_outlet:=six_on_six() and absf(driver.rally_set_target.x)>2.5 and forecast.y>Net.NET_TOP+Net.RADIUS+.10 and forecast.z<Net.NET_Z-.15
			var safe_lane := quick_outlet or pin_outlet or cpu_spike_has_lane(forecast)
			var approach_window := 0.28 if last_set_apex < 3.65 else 0.54
			if safe_lane and driver.enabled and remaining > approach_window:
				prepare_cpu_approach(hitter,driver,delta)
				return
			if six_on_six() and safe_lane and driver.enabled and not driver.approach_jump_queued and remaining>0. and not recoveries.has(hitter):
				# Check every reachable approach before switching to a save.
				driver.try_queue_approach(false)
				if driver.approach_jump_queued:
					driver.approach_space_held=true
					show_key(hitter,"Space")
			if safe_lane and driver.approach_jump_queued and driver.find_approach_intercept(true,driver.approach_steps-2).is_finite(): return
			driver.approach_jump_queued = false
			driver.enabled = false
			expected_hitter = -1
			cpu_choice = hitter
			cpu_technique = 1 if overhead_available(hitter,1) else 0
			next_touch_cue = INF
		elif driver.jump.active or not is_finite(platforms[0].pressed_at): return
	if cpu_choice < 0 or committed_middle_on_dump(cpu_choice): select_receiver()
	var index := cpu_choice
	var assigned_second:=not touched_tape and six_on_six() and flight_kind=="pass" and touches==1 and receiving_team==possession_team
	if receiving_team==0 and index!=0 and manual and manual.reception.held and not blocks.has(0) and defensive_ball():
		if try_chest_dig(0,previous): return
	if not assigned_second and not setter_skips_serve_receive(0) and is_human(0) and receiving_team == 0 and is_finite(platforms[0].pressed_at) and not blocks.has(0): index = 0
	if not cpu_reception.motion.is_empty() and (index<0 or not cpu_reception.owns_pose(players[index])):
		finish_mapped_receive_pose()
	if index < 0 or blocks.has(index) or cannot_cover_own_attack(index): return
	if defensive_ball() and try_chest_dig(index,previous): return
	if yield_to_manual_receiver(index,cpu_reception,delta): return
	var is_dig := defensive_ball()
	if is_dig and elapsed<defense_read_time(index): return
	if not is_human(index) and last_player>=0 and team(last_player)!=team(index):
		if Flight.reads_out(path_point(flight_end()),line_read_error,players[index].effective_rating("Forearm reception")):
			if flight_kind=="serve": clear_serve_path(delta)
			else: players[index].pose_leave_ball(elapsed)
			return
	if cpu_second_spike: return
	if not is_human(index) and not is_finite(platforms[index].pressed_at):
		# Only position_overpass may commit a CPU to attacking a crossing ball.
		var opportunistic_attack := cpu_is_setting(index) and not cpu_dump and not cpu_fake_dump and not drill_set_pin.is_finite()
		if overpass_flight!=flight_number and opportunistic_attack and start_second_ball_spike(index,true): return
	var frame := frames[team(index)]
	var bump := platforms[index]
	var attempted: bool = is_dig and not is_human(index) and cpu_dig_attempts.get(index,-1)==flight_number
	if attempted and not cpu_reception.owns_pose(players[index]) and not backup_reception.owns_pose(players[index]) and not is_finite(bump.pose_started_at) and not bump.low_save.active: return
	if attempted and backup_reception.owns_pose(players[index]):
		backup_reception.cpu_dig(self,index,previous)
		return
	var technique := requested if is_human(index) else cpu_technique
	if not is_human(index) and flight_kind in ["spike","dump"]:
		var lead:=dig_intercept(index)-elapsed
		if lead>0. and lead<=.35:
			key_labels[index].text="LT"
			key_until[index]=match_clock+.12
	if not is_human(index) and defensive_ball() and not recoveries.has(index) and not set_jumps[index].active and not bump.low_save.active and not is_finite(bump.pose_started_at):
		if cpu_reception.cpu_dig(self,index,previous): return
	var force_forearms := drill_force_forearm_serve_receive and flight_kind == "serve"
	if not force_forearms and not is_human(index) and (defensive_ball() or flight_kind == "serve") and is_finite(bump.pressed_at) and not is_finite(bump.pose_started_at) and not is_finite(bump.touch_time) and not bump.low_save.active and elapsed-dig_switch_at > 0.16:
		var hands_at := arrival(hand_contact_height(1))
		var hands_lead := hands_at-elapsed
		var alternate := technique
		if technique == 0 and defensive_ball() and hands_lead >= 0.065 and hands_lead <= 0.30 and overhead_available(index,1):
			alternate = 1
		elif technique == 1 and (cpu_prefers_fast_forearms(index,hands_at) or (defensive_ball() and (path_point(elapsed).y < players[index].global_position.y+1.54 or (hands_lead < 0.17 and not overhead_available(index,1) and path_point(elapsed).y < 2.10)))):
			alternate = 0
		if alternate != technique:
			bump.reset()
			bump.begin_dig_transition(elapsed)
			technique = alternate
			cpu_technique = alternate
			next_touch_cue = INF
			dig_switch_at = elapsed
			queue_receive(index,alternate)
	var cpu_setting := not is_human(index) and cpu_is_setting(index)
	var free_ball := not is_human(index) and flight_kind == "set" and expected_hitter < 0
	if not force_forearms and not is_human(index) and not is_finite(bump.pressed_at):
		var preferred := technique
		if cpu_setting and not jump_set_started[index] and not set_jumps[index].active and overhead_available(index,2) and arrival(cpu_set_contact_height(index,2))-elapsed>.32:
			preferred = 2
		elif technique == 0 and (cpu_setting or free_ball or defensive_ball() or flight_kind == "serve") and overhead_available(index,1):
			preferred = 1
		if preferred != technique:
			technique = preferred
			cpu_technique = preferred
			next_touch_cue = INF
	var recovering := recoveries.has(index)
	if recovering and cpu_setting and assigned_second and second_ball_recovery_delay(index)<=0. and not owns_action(index,true):
		# The live second ball takes priority over the remainder of a grounded follow-through.
		end_recovery(index)
		recovering=false
	if recovering:
		if technique != 0 or not defensive_ball() or recoveries[index].has("save") or recoveries[index].get("mapped_mirror",false): return
		if index == last_player and not last_was_block and possession_team == team(index): return
	if manual and is_human(index) and (manual.reception.eligible(self) or manual.context()=="set"): return
	if is_human(index) and technique < 0: return
	if is_human(index) and not is_finite(bump.pressed_at) and elapsed-request_age < 0.44: queue_receive(0,technique)
	if technique == 0 and not can_play_forearms(index): return
	var height := 1.10 if technique == 0 else (cpu_set_contact_height(index,technique) if cpu_setting else hand_contact_height(technique))
	var compact_set_jump: bool = six_on_six() and cpu_setting and technique==2 and not cpu_dump and active_identities.get(index,-1)!=6
	var quick_target := compact_set_jump and rally_hitter==front_middle(team(index))
	var hand_pass := technique == 1 and flight_kind == "serve"
	var forearm_dig := technique == 0 and is_dig
	var cpu_dig := forearm_dig and not is_human(index)
	if not is_finite(next_touch_cue):
		if cpu_setting and assigned_second and technique==0:
			next_touch_cue=forearm_set_cue(index)
		else:
			next_touch_cue = dig_intercept(index) if cpu_dig else arrival(height)
	if cpu_setting and assigned_second and not is_finite(bump.touch_time):
		if technique != 0 and elapsed>next_touch_cue+.035 and not set_jumps[index].active:
			cancel_cpu_jump_set(index,"Standing contact window passed" if technique==1 else "Jump-set contact window passed")
			return
		if technique==1 and next_touch_cue-elapsed<.22 and not set_jumps[index].active:
			var standing_window: Array[Vector2] = [Vector2(next_touch_cue,height)]
			if second_ball_reach(index,standing_window)<0. and forearm_set_cue(index,true)<flight_end():
				cancel_cpu_jump_set(index,"Lower contact gives the setter time to plant")
				return
		if technique==0 and elapsed>next_touch_cue+.025:
			next_touch_cue=forearm_set_cue(index)
	var cue := next_touch_cue
	var catch_point := path_point(cue)
	if not is_human(index) and frame.to_local(catch_point).z > Net.NET_Z+0.07:
		var live_point:=frame.to_local(path_point(elapsed))
		if not (cpu_setting and technique!=0 and (is_finite(bump.touch_time) or Bump.HandPose.tight_set_pocket(live_point))): return
		catch_point=frame.to_global(live_point)
		cue=elapsed
	var actor := players[index]
	var max_set_jump := jump_inches(index,attack_vertical)*0.0254
	var set_jump_height := clampf((catch_point.y-actor.global_position.y-1.72)*1.12,minf(0.56,max_set_jump),max_set_jump)
	if compact_set_jump and not setter_can_run_middle[team(index)]:
		set_jump_height = minf(set_jump_height,.56)
	elif compact_set_jump and not quick_target:
		set_jump_height = minf(set_jump_height,.68)
	var set_jump_rise := 0.0
	var libero_jump:bool=cpu_setting and six_on_six() and active_identities.get(index,-1)==6 and technique==2
	var libero_stance:=Vector3.ZERO
	var set_jump_plant_gap := INF
	var set_jump_travel := Vector3.ZERO
	if technique == 2: set_jump_rise = set_jumps[index].flight_duration(set_jump_height,true)*0.43
	bump.low_save_approach_velocity = Vector3.ZERO
	if not is_human(index) and cpu_should_backshuffle(index,catch_point,cue): backshuffle_receiver = index
	var backshuffle := backshuffle_receiver == index
	var square_receive := not is_human(index) and (flight_kind == "serve" or (is_dig and cpu_hand_receive_too_fast(cue)))
	if not is_human(index):
		if technique != 0 and not is_finite(bump.pressed_at) and not set_jumps[index].active and not overhead_available(index,technique):
			cpu_technique = 1 if technique == 2 and overhead_available(index,1) else 0
			cpu_dump = cpu_dump and cpu_technique == 1
			cpu_fake_dump = false
			next_touch_cue = INF
			return
		var before_set_yaw := actor.rotation.y
		var face := toward_incoming(index,catch_point)
		if face.is_zero_approx(): face = Vector3.BACK
		var to_drop := (frame.to_local(catch_point)-actor.position).slide(Vector3.UP)
		var drop_distance := to_drop.length()
		var drop_heading := to_drop.normalized()
		var alignment := drop_heading.dot(actor.basis.z.normalized())
		var lead := cue-elapsed
		var outside_lunge_range := cpu_dig and not cpu_can_lunge(index,catch_point,lead)
		var can_chase := not is_finite(bump.pose_started_at)
		if cpu_dig and can_chase and (dig_needs_turn(to_drop,lead) or (block_deflection and drop_distance>.9 and lead>.10)):
			rear_chaser=index
		if rear_chaser==index: backshuffle=false
		elif cpu_dig and to_drop.z<-.35 and -to_drop.z>=absf(to_drop.x)*.70: backshuffle=true
		var turning_chase := cpu_dig and can_chase and rear_chaser==index and drop_distance>.72 and lead>.12
		var forward_chase := can_chase and is_dig and not square_receive and to_drop.z>=.15 and drop_distance>1.2 and alignment>.48 and lead>.15
		var lateral_chase := can_chase and outside_lunge_range and not square_receive and to_drop.z>-.65 and drop_distance>1.55 and lead>=.30 and absf(drop_heading.x)>.72
		var chase_deflection := cpu_dig and can_chase and block_deflection and drop_distance>.9 and lead>.10
		if chase_deflection: backshuffle=false
		var run_to_drop := turning_chase or forward_chase or lateral_chase or chase_deflection
		var setter_chase := false
		if cpu_setting:
			backshuffle = false
		if backshuffle: face = Vector3.BACK
		elif run_to_drop: face=drop_heading
		elif rear_chaser==index: face=actor.basis.z.normalized()
		elif is_dig or flight_kind=="serve": face=GroundMovement.forward_sight(face)
		# The setter's feet face their own zone four, independent of the chosen hitter.
		if cpu_setting:
			face=Bump.HandPose.zone_four_facing(actor.position,ZONE_FOUR)
		var offset := (FOREARM_DIG_REACH if cpu_dig else 0.52) if technique == 0 else hand_receive_reach(index)
		if not recovering and not set_jumps[index].active and not bump.low_save.active and not bump.reach.get("deep_side",false):
			var spacing := 0.88 if square_receive and cpu_dig and cue < 0.40 else offset
			var target := catch_point-frame.global_basis*face*spacing
			if libero_jump:
				libero_stance=frame.to_local(target)
				target=frame.to_global(libero_plant(libero_stance))
			if backshuffle:
				# Leave room to play the ball behind the hips after the backward steps.
				target = catch_point+frame.global_basis.z*0.45
			var speed := lerpf(1.7,5.3,smoothstep(0.035,0.24,lead))
			if is_dig or hand_pass or cpu_setting or free_ball:
				var distance := (target-actor.global_position).slide(Vector3.UP).length()
				var reserve := 0.26 if cpu_setting and technique == 2 else (0.055 if cpu_dig else 0.12)
				speed = clampf(distance/maxf(0.035,lead-reserve),2.0,7.2)
			elif is_finite(bump.pressed_at):
				speed = minf(speed,2.0)
			if not backshuffle and run_to_drop and drop_distance > 1.55: speed = CPU_SPRINT_SPEED
			var plant := not backshuffle and not outside_lunge_range and is_finite(bump.pose_started_at) and lead < 0.16 and drop_distance < 1.05
			var moving_laterally: bool = cpu_dig and not backshuffle and not run_to_drop and (drop_distance>.65 and absf(alignment)<.65)
			if moving_laterally: speed=maxf(speed,FIRST_TOUCH_SHUFFLE_SPEED)
			var before_move := actor.position
			# Leave the final step to the lunge when the receive pose can cover it.
			if square_receive and technique == 0 and lead <= 0.16 and lead >= -0.035:
				var reach_offset: Vector3 = bump.to_local(catch_point)-bump.ready_contact()
				var reach_tier: int = Bump.Timing.practice_reach_tier(reach_offset)
				if bump.reach.get("tier",0) == 2 or (reach_tier == 2 and cue >= 0.40):
					target = actor.global_position
			var set_travel := (target-actor.global_position).slide(Vector3.UP).length()
			if cpu_setting:
				var gap := .62 if setter_chasing==index else 1.15
				var gather := .25 if technique==2 else .14
				var gait:=setter_gait(set_travel)
				var pace:=GroundMovement.speed(true,gait!=0)
				var needs_quick_steps := set_travel>.32 and set_travel-.30>pace*maxf(0.,lead-gather)
				setter_chase=(set_travel>gap or needs_quick_steps) and (lead>gather or set_travel>1.55)
				setter_chasing=index if setter_chase else -1
				if setter_chase:
					move_cpu(index,target,delta,CPU_SPRINT_SPEED,face,true,false,8.5)
				else:
					move_cpu(index,target,delta,pace,face,false,false,Bump.HandPose.CPU_SQUARE_RATE,false,0.,pace)
			else:
				var chase := (run_to_drop or free_ball) and not plant and not backshuffle
				move_cpu(index,target,delta,speed,face,chase,run_to_drop and chase,12.5,false,0.,FIRST_TOUCH_SHUFFLE_SPEED if moving_laterally else 0.,0.,0.,backshuffle)
			bump.low_save_approach_velocity = (actor.position-before_move)/maxf(delta,0.001)
			set_jump_travel=frame.global_basis.inverse()*(target-actor.global_position).slide(Vector3.UP)
			set_jump_plant_gap=set_jump_travel.length()
		if cpu_setting:
			# Footwork, jump anticipation and arm targets share one bounded LT turn.
			actor.rotation.y=rotate_toward(before_set_yaw,atan2(face.x,face.z),delta*8.5)
		var prep := set_jump_rise+0.16 if technique == 2 else (0.40 if cpu_dig else (0.18 if cpu_setting and technique == 0 else 0.27))
		if elapsed >= cue-prep: queue_receive(index,technique)
	if not is_finite(bump.pressed_at): return
	if touched_tape and not net_hit.is_empty() and elapsed < float(net_hit.release_time): return
	if recovering: end_recovery(index)
	if technique == 2 and not jump_set_started[index] and cue-elapsed <= set_jump_rise+0.13:
		var carry:=Vector3.ZERO
		var legal_takeoff:=true
		if libero_jump:
			var travel:=(libero_stance-actor.position).slide(Vector3.UP)
			carry=(travel/maxf(.01,set_jump_rise)).limit_length(libero_launch_speed(index,travel))
			legal_takeoff=libero_feet_behind_line(index) and travel.distance_to(carry*set_jump_rise)<=.14
		var middle_set_footwork := compact_set_jump and planned_middle_tempo(team(index)) in [0,1]
		if middle_set_footwork: carry=(set_jump_travel/maxf(.18,set_jump_rise)).limit_length(1.65)
		var plant_limit := clampf(set_jump_rise*1.65+.10,.55,.94) if middle_set_footwork else .38
		if not is_human(index) and (set_jump_plant_gap > plant_limit or not legal_takeoff):
			if cue-elapsed > set_jump_rise+0.045:
				return
			cancel_cpu_jump_set(index,"Plant still out of reach" if legal_takeoff else "Libero takeoff unavailable",set_jump_plant_gap)
			return
		jump_set_started[index] = true
		set_jumps[index].front_limit = 3.35
		set_jumps[index].begin_set_jump(actor,clampf(cue-elapsed-set_jump_rise,0.055,0.16),set_jump_height)
		if libero_jump or middle_set_footwork: set_jumps[index].carry_velocity=carry
	if libero_jump and (not set_jumps[index].active or set_jumps[index].elapsed<=set_jumps[index].load_duration()): return
	var end := flight_end()
	var path := func(t: float) -> Vector3: return frame.to_local(path_point(t))
	var motion := (path_point(minf(end,elapsed+0.003))-path_point(maxf(0.0,elapsed-0.003)))/0.006
	bump.setter_jumping = set_jumps[index].active
	aim_receive(index)
	if is_human(index):
		bump.show()
		bump.update_aim()
	var committed_cpu_dig := cpu_dig and is_finite(bump.pose_started_at)
	var floor_lead := end-elapsed
	bump.emergency_low_save = cpu_dig and floor_lead <= 0.25
	var timing_cue := cue if is_human(index) and technique == 0 else INF
	bump.knee_bend_depth = 0.0
	if forearm_dig:
		var low := 1.0-smoothstep(0.48,1.12,catch_point.y)
		bump.ready_knee_bend_depth = lerpf(0.21,0.35,low)
		bump.lunge_bend_depth = lerpf(0.14,0.22,low)
		bump.knee_bend_depth = bump.ready_knee_bend_depth*smoothstep(cue-0.33,cue-0.06,elapsed)
		if cpu_dig:
			bump.allow_auto_dive = not backshuffle and (bump.emergency_low_save or not cpu_can_lunge(index,catch_point,cue-elapsed))
	bump.rushed_cpu_receive = not is_human(index) and technique == 0 and (is_dig or flight_kind == "serve") and cpu_hand_receive_too_fast(cue) and cue-elapsed <= RUSHED_RECEIVE_WINDOW
	if square_receive and technique == 0 and not bump.low_save.active and not bump.deep_squat:
		var reach_offset: Vector3 = bump.to_local(catch_point)-bump.ready_contact()
		if not committed_cpu_dig and bump.reach.is_empty() and cue-elapsed <= 0.22 and Bump.Timing.practice_reach_tier(reach_offset) == 2:
			bump.plan_reach(reach_offset)
		var lunge_in_range := cpu_can_lunge(index,catch_point,cue-elapsed)
		var committed: Vector3 = bump.reach.get("intercept",Vector3.INF)
		var holds_lunge: bool = bump.reach.get("tier",0) == 2 and committed.is_finite() and committed.distance_to(bump.to_local(catch_point)) <= bump.contact_radius()
		# Decide before the dive windup runs out. A viable grounded receive keeps priority.
		bump.allow_auto_dive = not holds_lunge and (not lunge_in_range or elapsed > cue+0.035)
	if cpu_dig and not committed_cpu_dig and not backshuffle and not bump.low_save.active and not bump.deep_squat and not bump.reach.has("custom_clip") and not bump.reach.get("deep_side",false):
		var low_at := maxf(elapsed,arrival(0.60))
		var low_point := path_point(low_at)
		var offset := actor.to_local(low_point)
		var low_in_front := offset.z >= 0.10 and low_point.y <= 0.61
		var side_gap := absf(offset.x)
		if low_in_front and side_gap > 0.45 and side_gap <= 1.12 and offset.z <= 0.95 and low_at-elapsed >= 0.14:
			bump.clear_reach()
			bump.plan_reach(bump.to_local(low_point)-bump.ready_contact(),true)
		elif low_in_front and offset.z <= 1.22 and side_gap <= 0.60:
			bump.deep_squat = true
			bump.clear_reach()
	if cpu_setting and technique==0 and assigned_second and catch_point.y>=.50 and catch_point.y<.88 and (actor.global_position-catch_point).slide(Vector3.UP).length()<1.12:
		bump.deep_squat=true
		bump.clear_reach()
	if cpu_setting and technique==0 and catch_point.y>.50 and (actor.global_position-catch_point).slide(Vector3.UP).length()<1.12:
		# A reachable second ball uses the focused platform. A dive takes over the root yaw.
		bump.allow_auto_dive=false
	if bump.reach.get("deep_side",false):
		bump.allow_auto_dive = false
		bump.lunge_bend_depth = 0.36
	if bump.reach.has("custom_clip"): bump.allow_auto_dive = false
	if bump.deep_squat:
		bump.allow_auto_dive = false
		bump.knee_bend_depth = maxf(bump.knee_bend_depth,0.62*smoothstep(cue-0.33,cue-0.06,elapsed))
	if committed_cpu_dig or (attempted and not bump.low_save.active): bump.allow_auto_dive = false
	if not is_human(index) and frame.to_local(path_point(end)).z > Net.NET_Z: bump.allow_auto_dive = false
	var was_diving: bool = bump.low_save.active
	bump.fast_back_receive = backshuffle and technique == 0 and is_dig
	if not is_human(index) and not cpu_setting and (is_dig or flight_kind=="serve"):
		bump.low_save.turn_rate_limit=GymPaths.TURN_RATE
		bump.low_save.root_speed_limit=FIRST_TOUCH_SPEED_LIMIT
	bump.update_attempt(elapsed,previous,end,path,frame.global_basis.inverse()*motion,delta,timing_cue,spin,cue if is_dig else INF,true)
	if is_dig and not is_human(index) and (is_finite(bump.pose_started_at) or bump.low_save.active):
		cpu_dig_attempts[index]=flight_number
	if cpu_dump and index==cpu_choice and not is_human(index) and technique!=0 and not is_finite(bump.touch_time):
		var tip_load := smoothstep(0.,.14,.16-(cue-elapsed))
		if tip_load>0.: Bump.HandPose.left_dump_tip(actor,catch_point,frame.global_basis.z,tip_load)
	if bump.low_save.active and not was_diving:
		var save := "Pancake" if bump.low_save.pancake else ("One-arm dive" if not bump.low_save.wide_arm.is_empty() else "Dive")
		show_key(index,"Q")
		trace.write("low_save",match_clock,{"player":index,"type":save,"target":frame.to_global(bump.low_save.aim),"flight":flight_kind})
	if is_finite(bump.pose_started_at) or bump.low_save.active:
		var animation := "Forearm receive"
		if bump.low_save.active:
			animation = "Pancake" if bump.low_save.pancake else ("One-arm dive" if not bump.low_save.wide_arm.is_empty() else "Two-arm dive")
		elif technique != 0:
			animation = "Jump set" if technique == 2 else ("Standing set" if cpu_setting else ("Overhead dig" if is_dig else "Hands receive"))
		elif bump.deep_squat:
			animation = "Deep squat"
		elif bump.reach.get("deep_side",false):
			animation = "Deep side lunge"
		elif bump.reach.get("tier",0) == 2:
			animation = "Lunge"
			if bump.reach.get("forward_lunge",false): animation = "Forward lunge"
			elif bump.reach.get("backward",false): animation = "D2 back-leg lift" if bump.reach.has("custom_clip") else "Backward lunge"
			elif bump.reach.get("side_lunge",false): animation = "Side lunge"
		if receive_animation_labels.get(index,"") != animation:
			receive_animation_labels[index] = animation
			trace.write("receive_animation",match_clock,{"player":index,"animation":animation,"flight":flight_kind})
	animated[index] = true
	if cpu_fake_dump and not is_human(index) and technique == 2 and not is_finite(bump.touch_time):
		pose_fake_dump(actor,cue-elapsed)
	if is_finite(bump.touch_time):
		if touched_tape and not net_hit.is_empty() and bump.touch_time < float(net_hit.release_time):
			bump.reset()
			next_touch_cue = INF
			return
		if bump.hand_setting and not is_finite(bump.release_time):
			held_ball = true
			ball.global_position = frame.to_global(bump.platform_center())
			return
		held_ball = false
		var touch: Vector3 = bump.release_point if bump.hand_setting else bump.touch
		if touch.z > Net.NET_Z+0.07:
			touch = bump.touch
		if not is_human(index) and not is_dig and technique != 0 and bump.touch.y < actor.position.y+1.45:
			bump.reset()
			cpu_technique = 0
			cpu_dump = false
			cpu_fake_dump = false
			next_touch_cue = INF
			return
		receive_contact(index,frame.to_global(touch),frame.global_basis*bump.outgoing,technique)
	elif not is_human(index) and not is_dig and previous <= cue and elapsed >= cue and catch_point.y > (.50 if cpu_setting and assigned_second else .55):
		var gap := (actor.global_position-catch_point).slide(Vector3.UP).length()
		var reachable_height := technique == 0 or catch_point.y >= actor.global_position.y+1.49
		var reach := 0.66 if technique == 0 else 0.46
		if gap <= reach and cue < end-0.025 and reachable_height:
			if technique == 0: bump.apply_pose(bump.contact_frame,0.82)
			else: Bump.HandPose.apply(actor,catch_point,0.86)
			var spread: Vector2 = bump.accuracy_bounds(0.0,frame.global_basis.inverse()*motion,spin)
			var result: Vector3 = bump.aim_velocity(frame.to_local(catch_point),spread)
			receive_contact(index,catch_point,frame.global_basis*result,technique)

func input_kick() -> void:
	if spectator or phase != Phase.LIVE or receiving_team != 0 or not can_play_forearms(0): return
	kick_pressed_until = match_clock+0.20

func try_foot_save(previous: float) -> void:
	if held_ball or elapsed > flight_end()+0.05: return
	var end := flight_end()
	var first := path_point(previous)
	var last := path_point(minf(elapsed,end))
	var lookahead := path_point(minf(end,elapsed+0.060))
	if minf(last.y,lookahead.y) > 0.42 or maxf(first.y,last.y) < Flight.FLOOR: return
	var side := receiving_team
	for index in slots_for(side):
		if setter_skips_serve_receive(index) or (index>0 and side==0 and flight_kind=="pass" and player_has_set_window()): continue
		if is_human(index) and match_clock > kick_pressed_until: continue
		if cannot_cover_own_attack(index) or (index == last_player and not last_was_block): continue
		if not can_play_forearms(index) or owns_action(index) or recoveries.has(index): continue
		var bump := platforms[index]
		if bump.low_save.active or is_finite(bump.touch_time): continue
		if is_finite(bump.pose_started_at):
			var reachable: PackedVector3Array = bump.dig_contact_segment(bump.to_local(last),bump.to_local(lookahead))
			if reachable[0].distance_to(reachable[1]) <= Net.RADIUS+0.055: continue
		var actor := players[index]
		if actor.global_position.slide(Vector3.UP).distance_to(last.slide(Vector3.UP)) > 0.95: continue
		var rig: Skeleton3D = actor.skeleton
		var foot_side := ""
		var goal := Vector3.ZERO
		var gap := 0.35
		for suffix in ["l","r"]:
			var toe := rig.to_global(rig.get_bone_global_pose(rig.find_bone("ball_"+suffix)).origin)
			var aim := Geometry3D.get_closest_point_to_segment(toe,last,lookahead)
			var distance := toe.distance_to(aim)
			if distance < gap and aim.y <= 0.42:
				gap = distance
				goal = aim
				foot_side = suffix
		if foot_side.is_empty(): continue
		var foot := "foot_"+foot_side
		var toe_bone := "ball_"+foot_side
		var toe := rig.to_global(rig.get_bone_global_pose(rig.find_bone(toe_bone)).origin)
		var shift := (goal-Vector3.UP*0.055-toe).limit_length(0.30)
		var lift := 1.0-smoothstep(0.16,0.35,gap)
		pose_kick_leg(actor,foot_side,shift*lift)
		animated[index] = true
		var a := rig.to_global(rig.get_bone_global_pose(rig.find_bone(foot)).origin)
		var b := rig.to_global(rig.get_bone_global_pose(rig.find_bone(toe_bone)).origin)
		var pair := Geometry3D.get_closest_points_between_segments(first,last,a,b)
		var contact := pair[0]
		if contact.y > 0.42 or frames[side].to_local(contact).z > Net.NET_Z+0.07 or contact.distance_to(pair[1]) > Net.RADIUS+0.055: continue
		if not can_touch(index): return
		kick_pressed_until = -INF
		show_key(index,"C | Kick")
		begin_recovery(index)
		recoveries[index]["kick_foot"] = foot_side
		var heading := Vector3.BACK.rotated(Vector3.UP,randf_range(-PI,PI))
		var rebound := heading*randf_range(1.8,6.0)+Vector3.UP*randf_range(3.2,6.0)
		trace.write("foot_save",match_clock,{"player":index,"foot":foot_side,"point":contact,"rebound":rebound},true)
		mark_contact(index,"foot",int(foot_side=="r"))
		stroke = "Kick save"
		launch(contact,rebound,"pass",index)
		return

func pose_kick_leg(actor: Node3D, side: String, world_shift: Vector3) -> void:
	var rig: Skeleton3D = actor.skeleton
	var author: RefCounted = actor.get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.LEGS)
	var foot := "foot_"+side
	var thigh := "thigh_"+side
	var calf := "calf_"+side
	var ankle: Vector3 = author.point(pose,foot)
	var knee := Vector3(0.10 if side == "l" else -0.10,0.12,1.0)
	author.limb(pose,thigh,calf,foot,ankle+rig.global_basis.inverse()*world_shift,knee,1.0,174.0)
	for joint in [thigh,calf,foot]:
		var bone := rig.find_bone(joint)
		rig.set_bone_pose_rotation(bone,pose[bone].basis.get_rotation_quaternion())

func deflect_defender_body(previous: float, receiving_serve:=false) -> void:
	var serving:=flight_kind=="serve" and last_player>=0 and not receiving_serve
	if held_ball or (not serving and not receiving_serve and flight_kind not in ["spike","dump","block"]): return
	var contact_side:=team(last_player) if serving else receiving_team
	if serving and frames[contact_side].to_local(ball.global_position).z>Net.NET_Z+.15: return
	var first := path_point(previous)
	var last := path_point(minf(elapsed,flight_end()))
	var travel := last-first
	if travel.length_squared() < 0.000001: return
	var player := -1
	var contact := Vector3.ZERO
	var surface := Vector3.ZERO
	var first_fraction := INF
	var body_part := ""
	if receiving_serve and (frames[contact_side].to_local(last).z>Net.NET_Z+.15 or minf(last.y,first.y)>3.75): return
	var segments:=serve_contact_segments if receiving_serve else BODY_CONTACT_SEGMENTS
	for index in slots_for(contact_side):
		if index == last_player or cannot_cover_own_attack(index): continue
		var actor := players[index]
		if actor.global_position.slide(Vector3.UP).distance_to(last.slide(Vector3.UP)) > 1.1+travel.length(): continue
		var rig: Skeleton3D = actor.skeleton
		for segment in segments:
			var a := rig.to_global(rig.get_bone_global_pose(rig.find_bone(segment[0])).origin)
			var b := rig.to_global(rig.get_bone_global_pose(rig.find_bone(segment[1])).origin)
			var pair := Geometry3D.get_closest_points_between_segments(first,last,a,b)
			var radius := Net.RADIUS+float(segment[2])
			if pair[0].distance_squared_to(pair[1]) > radius*radius: continue
			var enter := 0.0
			var inside := clampf((pair[0]-first).dot(travel)/travel.length_squared(),0.0,1.0)
			for refinement in 6:
				var middle := (enter+inside)*0.5
				var sample := first+travel*middle
				var axis_point := Geometry3D.get_closest_point_to_segment(sample,a,b)
				if sample.distance_squared_to(axis_point) <= radius*radius: inside = middle
				else: enter = middle
			if inside >= first_fraction: continue
			var point := first+travel*inside
			if frames[contact_side].to_local(point).z > Net.NET_Z+0.07: continue
			var normal := (point-Geometry3D.get_closest_point_to_segment(point,a,b)).normalized()
			if travel.dot(normal) > 0.0: continue
			first_fraction = inside
			player = index
			contact = point
			surface = normal
			body_part = segment[0]
	if player<0: return
	var region:String={"upperarm":"upper arm","pelvis":"body","spine":"body","neck":"neck"}.get(body_part.get_slice("_",0),body_part.get_slice("_",0))
	mark_contact(player,region,int(body_part.ends_with("_r")))
	if serving:
		ball.global_position=contact
		play_touch()
		award(1-contact_side,"Serve hit teammate")
		return
	if not can_touch(player): return
	if receiving_serve:
		serve_coverage[contact_side].covered()
		scouting.record_serve(scouting_id(last_player),frames[service_team].to_local(ball.global_position),false)
	var incoming := travel/maxf(0.001,minf(elapsed,flight_end())-previous)
	if surface.is_zero_approx(): surface = -incoming.normalized()
	var rebound := incoming.slide(surface)*0.48-surface*incoming.dot(surface)*0.46
	if body_part.to_lower()=="head": head_hit_this_rally=true
	trace.write("body_contact",match_clock,{"player":player,"body_part":body_part,"point":contact,"rebound":rebound})
	if is_finite(platforms[player].pose_started_at) and not platforms[player].low_save.active and not owns_action(player):
		begin_recovery(player)
	stroke = "Body deflection"
	transition_possession[team(player)] = true
	launch(contact,rebound,"pass",player)

func pose_fake_dump(actor: Node3D, lead: float) -> void:
	var weight := (1.0-smoothstep(0.15,0.28,lead))*smoothstep(0.045,0.12,lead)
	if weight <= 0.001: return
	var rig: Skeleton3D = actor.skeleton
	var author: RefCounted = actor.get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.RIGHT_ARM)
	var shoulder: Vector3 = author.point(pose,"upperarm_r")
	var target := shoulder+Vector3(-0.23,0.35,0.14)/rig.global_basis.y.length()
	author.limb(pose,"upperarm_r","lowerarm_r","hand_r",target,Vector3(-0.85,0.10,0.30),weight)
	for part in ["upperarm_r","lowerarm_r","hand_r"]:
		var bone := rig.find_bone(part)
		rig.set_bone_pose_rotation(bone,pose[bone].basis.orthonormalized().get_rotation_quaternion())

func start_block(index: int, remaining := INF, reads_second := false, overpass_swing := false, partner_push := false) -> void:
	if six_on_six() and Formation.zone(lineup_role(index),setter_zones[team(index)]) in [1,5,6]: return
	if manual and team(index)==0 and not is_human(index) and manual.block_call==manual.BlockCall.OFF and not overpass_swing: return
	if manual and index==0 and manual.reception.landing_actor!=null: return
	if blocks.has(index) or set_jumps[index].active: return
	if flight_kind in ["pass","set"] and quick_block_flight.get(index,-999)==flight_number-int(flight_kind=="set"): return
	if recoveries.has(index): return
	var actor := players[index]
	if not is_human(index) and flight_kind=="set" and elapsed<actor.reaction_seconds() and triple_block_flight[team(index)]!=flight_number:
		var anticipated_middle:=six_on_six() and index==front_middle(team(index)) and quick_read_flight[team(index)]==flight_number-1
		if not anticipated_middle: return
	if manual and is_human(index):
		if manual.service.plant.active: return
	elif serve.player == actor and not serve.can_run_after_contact(): return
	if (not manual or not is_human(index)) and (actor.position.z < 2.25 or actor.position.z > Net.NET_Z-.10): return
	if not is_human(index) and block_pin_switch_target(index).is_finite(): return
	var block := Block.new()
	block.jump_height = jump_inches(index,block_vertical,"Block jump")*0.0254
	var base_vertical := jump_inches(index,block_vertical)*0.0254
	if manual and is_human(index):
		block.jump_height = actor.stamina.jump_height(block.jump_height)
		base_vertical = actor.stamina.jump_height(base_vertical)
	if not overpass_swing: block.net_heading = 0.0
	block.landing_recovery = 0.43 if reads_second else 0.13
	block.overpass_swing = overpass_swing
	if overpass_swing: block.spike_contact = path_point(overpass_at)
	block.committed_to_hitter = six_on_six() and index == front_middle(team(index)) and flight_kind == "pass" and not reads_second and not overpass_swing
	if block.committed_to_hitter and not is_human(index): quick_block_flight[index]=flight_number
	block.aggressive_press = not is_human(index) and not overpass_swing
	if six_on_six() and not overpass_swing:
		block.seal_angle=-clampf(actor.position.x/3.6,-1.,1.)*deg_to_rad(31.)
	block.begin(actor,maxf(0.,manual.block_buffer) if manual and is_human(index) else (1. if partner_push else 0.),base_vertical)
	if is_finite(remaining): block.tempo = clampf((Block.START+Block.AIR*0.5)/maxf(remaining,0.18),.94 if overpass_swing else 1.13,1.80)
	blocks[index] = block
	if six_on_six(): attack_block_stamina[index]=match_clock
	if not is_human(index): cpu_policy.used(team(index),"block lane")
	show_key(index,"Space")

func block_absorption_skill(index:int) -> float:
	return players[index].effective_rating("Blocking")

func soft_block_rebound(rebound: Vector3, power: float) -> Vector3:
	if power > 0.56: return rebound
	var looseness := 1.0-smoothstep(0.0,0.62,power)
	var scatter := lerpf(0.32,1.0,looseness)
	var angle := deg_to_rad(lerpf(34.0,96.0,scatter))
	var horizontal := rebound.slide(Vector3.UP).rotated(Vector3.UP,randf_range(-angle,angle))
	horizontal *= lerpf(1.0,randf_range(0.24,1.85),scatter)
	if randf() < 0.30*looseness:
		horizontal.z *= -randf_range(0.60,1.18)
	var lift := rebound.y+randf_range(-4.0,3.7)*scatter
	return horizontal+Vector3.UP*lift

func block_contact_power(palm_gap: float, along: float, square: float, attack_depth: float) -> float:
	var power := (1.0-smoothstep(0.09,0.24,palm_gap))*(1.0-smoothstep(0.72,1.22,along))*smoothstep(0.18,0.66,square)
	var tight := 1.0-smoothstep(0.30,0.92,attack_depth)
	var palm := (1.0-smoothstep(0.10,0.22,palm_gap))*(1.0-smoothstep(0.78,1.04,along))
	var press := tight*palm*smoothstep(0.16,0.48,square)
	return lerpf(power,1.0,0.58*press)

func tick_blocks(delta: float, previous: float) -> void:
	var incoming_spike := phase == Phase.LIVE and (flight_kind in ["spike","dump"] or overpass_flight == flight_number)
	var first_touch:Dictionary={}
	var touched_by:=-1
	var before := path_point(previous) if incoming_spike and not blocks.is_empty() else Vector3.ZERO
	var after := ball.global_position
	var incoming_velocity := (after-before)/maxf(.0001,elapsed-previous) if incoming_spike else Vector3.ZERO
	for index in blocks.keys():
		var block = blocks[index]
		var holding_commit := committed_middle_on_dump(index)
		if manual and is_human(index) and not holding_commit:
			block.read_air_lane(ball.global_position,players.slice(0,team_size))
			block.lean_input=-manual.axis(JOY_AXIS_LEFT_X)
			var left_reach:float=manual.net_block_stance.air_left_reach(manual.axis(PromptControls.trigger(true)))
			var right_reach:float=manual.axis(PromptControls.trigger(false))
			block.reach_input=Vector2(right_reach,left_reach) if players[index].mirror_animation else Vector2(left_reach,right_reach)
		elif not is_human(index) and not holding_commit:
			block.read_air_lane(ball.global_position,players.slice(first_on(team(index)),first_on(team(index))+count_for(team(index))),incoming_velocity)
			block.read_cpu_hands(ball.global_position,incoming_velocity,delta)
			if incoming_spike or flight_kind=="set":
				var observed:=incoming_velocity if incoming_spike else (ball.global_position-path_point(previous))/maxf(.0001,elapsed-previous)
				block.read_height(ball.global_position,observed,incoming_spike,delta)
		if not holding_commit or not block.last_ball_aim.is_finite():
			block.last_ball_aim = ball.global_position
		var read_velocity := Vector3.ZERO
		if incoming_spike and block.edge_seal>0. and not is_human(index):
			read_velocity=incoming_velocity
		if not block.step(delta,block.last_ball_aim,read_velocity,ball.global_position):
			blocks.erase(index)
			if attack_block_stamina.has(index): attack_block_stamina[index]=match_clock-.12
			continue
		animated[index] = true
		if not incoming_spike or team(index) != receiving_team or committed_middle_on_dump(index): continue
		if exhibition and not block.overpass_swing:
			var hit:Dictionary=block.first_block_touch(before,after,Net.RADIUS)
			if not hit.is_empty() and (first_touch.is_empty() or hit.fraction<first_touch.fraction):
				first_touch=hit
				touched_by=index
			continue
		for sample in 7:
			var fraction := sample/6.0
			var point := before.lerp(after,fraction)
			for hand in block.hands.size():
				if block.overpass_swing and (overpass_flight != flight_number or hand != 1 or block.age < 0.46 or block.age > 0.64): continue
				var tip: Vector3 = block.previous_hands[hand].lerp(block.hands[hand],fraction)
				var wrist: Vector3 = block.previous_wrists[hand].lerp(block.wrists[hand],fraction)
				var center := Geometry3D.get_closest_point_to_segment(point,wrist,tip)
				var gap := point.distance_to(center)
				var reach := 0.28 if block.overpass_swing else (Block.ARM_RADII[2]+(0.16 if block.aggressive_press else 0.13))
				if gap > reach or center.y < Net.NET_TOP or absf(point.z-Net.NET_Z) > 0.9: continue
				if block.overpass_swing:
					if hit_overpass(index,point): return
					continue
				if not can_touch(index,true): return
				var backward := frames[team(index)].global_basis.z.normalized()
				var axis := (tip-wrist).normalized()
				var incoming := velocity.normalized()
				var square := clampf(-incoming.dot(backward),0.0,1.0)
				var palm := wrist.lerp(tip,0.45)
				var travel := (point-palm).dot(backward)/maxf(square,0.10)
				var impact := point+incoming*clampf(travel,0.0,0.29)
				var palm_gap := impact.distance_to(Geometry3D.get_closest_point_to_segment(impact,wrist,tip))
				var along := (impact-wrist).dot(axis)/maxf(0.01,wrist.distance_to(tip))
				var attack_depth := absf(origin.z-Net.NET_Z)
				var power := block_contact_power(palm_gap,along,square,attack_depth)
				var tight := 1.0-smoothstep(0.30,0.92,attack_depth)
				var speed := velocity.length()
				var firm := smoothstep(0.35,0.77,power)*tight
				var rebound := backward*lerpf(-speed*0.16,speed*0.69,power)+Vector3.UP*lerpf(3.1,-6.0,power)
				rebound += backward*speed*0.24*firm+Vector3.DOWN*2.7*firm
				rebound.x += (point.x-center.x)*10.0
				rebound = soft_block_rebound(rebound,power)
				if power <= 0.56:
					rebound += backward*signf(rebound.dot(backward))*speed*0.10*tight*(1.0-firm)
				var outward := signf(center.x)
				var edge := (center.x-players[index].global_position.x)*outward
				if absf(center.x) > 3.4 and edge > 0.16 and (point.x-center.x)*outward > 0.025 and power < 0.56:
					rebound.x = outward*maxf(rebound.x*outward,speed*0.28)
				rebound = Block.block_exit_velocity(rebound,incoming_velocity,block_absorption_skill(index))
				rebound=Block.deep_rebound(point,rebound,incoming_velocity.z)
				career_block_touch(index,incoming_velocity,rebound)
				trace.write("block_contact",match_clock,{"power":power,"palm_gap":palm_gap,"along":along,"tight":tight,"point":point,"rebound":rebound})
				stroke = "Stuff block" if power > 0.56 else "Block"
				play_touch()
				var over := rebound.dot(backward) > 0.0
				launch(point,rebound,"returned_block" if over else "block",index,0.,-1,Vector3.ZERO,Vector3.INF,Vector3.INF,true)
				return

		if not block.overpass_swing:
			var body: Dictionary=block.body_hit(before,after,Net.RADIUS)
			if not body.is_empty() and can_touch(index,true):
				var rebound := velocity*.22
				rebound.y=maxf(3.2,absf(rebound.y))
				rebound=Block.block_exit_velocity(rebound,incoming_velocity,block_absorption_skill(index))
				rebound=Block.deep_rebound(body.point,rebound,incoming_velocity.z)
				career_block_touch(index,incoming_velocity,rebound)
				stroke="Block touch / "+str(body.part)
				trace.write("block_contact",match_clock,{"blocker":index,"part":body.part,"point":body.point,"rebound":rebound})
				play_touch()
				launch(body.point,rebound,"block",index,0.,-1,Vector3.ZERO,Vector3.INF,Vector3.INF,true)
				return
	if touched_by>=0 and can_touch(touched_by,true):
		if complete_back_attack(touched_by): return
		var block_pose=blocks[touched_by]
		var offset: float=(block_pose.age-Block.START-Block.AIR*.5)/block_pose.tempo
		record_action_timing(touched_by,"Block jump",ActionTiming.window(offset,-.24,.24,-.085,.085,true))
		var result:Dictionary=block_pose.block_rebound(first_touch,incoming_velocity,1. if team(touched_by)==1 else -1.,block_absorption_skill(touched_by))
		var rebound:Vector3=result.velocity
		career_block_touch(touched_by,incoming_velocity,rebound)
		stroke=("Stuff block / " if result.stuff else "Block touch / ")+str(first_touch.part)
		mark_contact(touched_by,str(first_touch.part),first_touch.side)
		trace.write("block_contact",match_clock,{"blocker":touched_by,"part":first_touch.part,"point":first_touch.point,"rebound":rebound})
		play_touch()
		var deflection_spin:=Vector3.ZERO
		if first_touch.get("upper_hand",false) and not result.stuff:
			var normal:Vector3=first_touch.normal
			var flick:=normal.cross(incoming_velocity-rebound)
			deflection_spin=(ball_spin*.35+flick*.48).limit_length(14.)
			if deflection_spin.length_squared()<9.:
				deflection_spin=Flight.spin_axis(rebound,"Topspin")*3.
		launch(first_touch.point,rebound,"returned_block" if rebound.dot(frames[team(touched_by)].global_basis.z)>0. else "block",touched_by,deflection_spin.length(),-1,Vector3.ZERO,Vector3.INF,deflection_spin,true)

func career_block_touch(index: int, incoming: Vector3, rebound: Vector3) -> void:
	career_count(index,"block_touch")
	if blocks.has(index):
		var reach:Vector2=blocks[index].reach_input
		if reach.x>=.5 or reach.y>=.5: career_count(index,"kong_block")
	if rebound.y>0. and rebound.length_squared()<incoming.length_squared()*.25:
		career_count(index,"slowdown")

func hit_overpass(index: int, point: Vector3) -> bool:
	var side := team(index)
	var frame := frames[side]
	var contact := frame.to_local(point)
	if contact.z > Net.NET_Z-Net.RADIUS*0.45 or contact.y < Net.NET_TOP+Net.RADIUS: return false
	var defender: int = defender_assignment[1-side]
	var wall := Vector3.INF
	if blocks.has(defender):
		wall = frame.to_local(players[defender].global_position)
		wall.z = Net.NET_Z+0.38
	var shot := choose_shot(index,contact,wall)
	var spin_rate:=6.
	var motion:=Vector3.ZERO
	shot.x=clampf(shot.x,maxf(-4.65,contact.x-2.),minf(4.65,contact.x+2.))
	shot.y=Flight.FLOOR
	for depth:float in [1.35,1.85,2.35,2.85]:
		shot.z=Net.NET_Z+depth
		motion=overpass_motion(index,contact,shot,spin_rate)
		if not motion.is_zero_approx(): break
	if motion.is_zero_approx(): return false
	if not can_touch(index): return false
	stroke = "Overpass attack"
	var world_motion := frame.global_basis*motion
	blocks[index].spike_contact = point
	blocks[index].spike_motion = world_motion
	trace.write("overpass_attack",match_clock,{"player":index,"point":point,"target":shot,"blocker":defender},true)
	play_touch(world_motion.length()>=preload("res://scripts/gym_physics.gd").HARD_SPIKE_SPEED)
	observe_opponent_shot(1-side,point,world_motion,spin_rate,index)
	launch(point,world_motion,"spike",index,spin_rate,-1,Vector3.ZERO,Vector3.INF,Vector3.INF,true)
	return true

func priority_passer(index:int) -> int:
	if flight_kind not in ["serve","pass"] or not six_on_six() or is_human(index) or receiving_team!=team(index): return -1
	var passer:=cpu_choice if flight_kind=="serve" else last_player
	if passer<0 or index==passer or index==rally_setter or team(index)!=team(passer): return -1
	return passer

func route_around_passer(index:int, target:Vector3) -> Vector3:
	var priority:=priority_passer(index)
	if priority<0: return target
	var here:=players[index].position.slide(Vector3.UP)
	var passer:=players[priority].position.slide(Vector3.UP)
	if here.distance_squared_to(passer)>2.4*2.4: return target
	var destination:=target.slide(Vector3.UP)
	var toward:=here.direction_to(destination)
	var ahead:=(passer-here).dot(toward)
	if ahead<=0.: return target
	if here.distance_squared_to(destination)<.0001: return target
	if Geometry3D.get_closest_point_to_segment(passer,here,destination).distance_to(passer)>=.72: return target
	var exit_direction:=passer.direction_to(destination)
	if passer.distance_to(destination)<.72:
		var stop:=passer+passer.direction_to(here)*.76
		return Vector3(stop.x,target.y,stop.z)
	if (here-passer).dot(exit_direction)>=.70: return target
	var lateral:=Vector3.UP.cross(exit_direction)
	if (here-passer).dot(lateral)<0.: lateral=-lateral
	var advance:=clampf((here-passer).dot(exit_direction)+.35,0.,passer.distance_to(destination))
	var center:=passer+exit_direction*advance
	var bypass:=center+lateral*1.05
	if absf(bypass.x)>CourtDimensions.HALF_WIDTH or bypass.z>CPU_COURT_FRONT_LIMIT: bypass=center-lateral*1.05
	return Vector3(bypass.x,target.y,bypass.z)

# Match the focused shuffle while opening out for a set. Keep a running
# approach for long forward chases, and never insert a wait before takeoff.
func shuffle_to_attack(index:int, target:Vector3, delta:float, speed:float, retreating:=false) -> bool:
	if not six_on_six() or is_human(index) or attack_route_for(index) not in ["left","right","pipe"]: return false
	var actor:=players[index]
	var offset:=(target-actor.position).slide(Vector3.UP)
	if offset.z>absf(offset.x) and offset.length_squared()>1.: return false
	var frame:=frames[team(index)]
	var sight:=GroundMovement.forward_sight(frame.to_local(ball.global_position)-actor.position)
	var pace:=minf(speed,4.7) if not retreating else minf(speed,4.35)*CPU_SHUFFLE_SPEED_SCALE
	move_cpu(index,frame.to_global(target),delta,speed,sight,false,false,17.,true,0.,pace,0.,0.,retreating,true)
	return true

func peel_cpu_off_net(index: int, staging: Vector3, delta: float, middle_approach := false) -> void:
	if recoveries.has(index):
		var recovery: Dictionary = recoveries[index]
		if recovery.has("save") or recovery.get("grounded_dig",false) or match_clock-float(recovery.started) < 0.11: return
		end_recovery(index)
	var frame := frames[team(index)] as Node3D
	var actor := players[index]
	var retreating := staging.z<actor.position.z-.14
	if retreating:
		# Keep the first steps backward. Widen toward the sideline as depth opens up.
		var depth := actor.position.z-staging.z
		if absf(staging.x)<CourtDimensions.HALF_WIDTH or attack_route_for(index) not in ["left","right"]:
			staging.x=move_toward(actor.position.x,staging.x,maxf(.20,depth*.75))
	var sight := Vector3.BACK if retreating or (middle_approach and (staging-actor.position).slide(Vector3.UP).length()>.25) else GroundMovement.forward_sight(frame.to_local(ball.global_position)-actor.position)
	staging=route_around_passer(index,staging)
	if not middle_approach and shuffle_to_attack(index,staging,delta,4.1,retreating): return
	move_cpu(index,frame.to_global(staging),delta,4.1,sight,false,false,6.0,false,0.,0.,0.,0.,retreating)

func move_cpu_to_approach(hitter: int, staging: Vector3, delta: float, speed: float) -> void:
	staging=route_around_passer(hitter,staging)
	if shuffle_to_attack(hitter,staging,delta,speed): return
	if manual_play_routes() and team(hitter)==0 and attack_route_for(hitter) in ["left","right"] and not is_back_row_opposite(hitter) and absf(staging.x)<=4.05 and (staging-players[hitter].position).slide(Vector3.UP).length()>1.4:
		move_cpu(hitter,frames[0].to_global(staging),delta,5.8,Vector3.INF,true,true,17.,true,0.,4.7)
		return
	var actor:=players[hitter]
	var offset := (staging-actor.position).slide(Vector3.UP)
	var running_already:bool=actor.animator.current_animation==actor.animation_slots["run"]
	var running := offset.z>(-.04 if running_already else .12) and offset.length()>.18
	var facing := Vector3.INF
	var backpedal := false
	if six_on_six() and hitter==front_middle(team(hitter)):
		var yaw := GroundMovement.middle_approach_yaw(offset)
		facing = Vector3(sin(yaw),0.,cos(yaw))
		# Only turn with a forward run. Lateral and rear steps keep the net-facing stance.
		running = running and offset.normalized().dot(Vector3.BACK)>=cos(.60)
		backpedal = offset.z<-.12
	if offset.length()<=.25 and not is_human(hitter):
		facing=GroundMovement.forward_sight(frames[team(hitter)].to_local(ball.global_position)-actor.position)
		running=false
	move_cpu(hitter,frames[team(hitter)].to_global(staging),delta,speed,facing,running,running,17.0,true,0.,0.,0.,0.,backpedal)

func diagonal_pin_entry(index:int,lane:Vector3) -> bool:
	return absf(lane.x)>2.5 and ((lane.x>0.)!=(players[index].handedness=="Left"))

func short_pin_feed(hitter:int,point:Vector3) -> bool:
	var lane := attack_lane_for(hitter)
	return lane.is_finite() and absf(lane.x)>2.5 and not is_back_row_opposite(hitter) and point.z>=Net.NET_Z-1.8 and (lane-point).slide(Vector3.UP).length()<=SHORT_PIN_SPAN

func projected_pin_release(side:int) -> Vector3:
	return frames[side].to_local(path_point(arrival(hand_contact_height(1))))

var pin_entry_angles:Dictionary={}
var productive_pin_angles:Dictionary={}

func pin_staging(index:int,lane:Vector3,fast_pin:=false) -> Vector3:
	var stage:=GroundMovement.attack_staging(lane)
	if not six_on_six(): return stage
	var custom:=team(index)==0 and manual_play_routes()
	if custom and not is_back_row_opposite(index) and attack_route_for(index) in ["left","right"]:
		var outside:=1. if attack_route_for(index)=="left" else -1.
		var shoot:bool=manual.play_choice==0 and manual.base_tempos[manual.Playbook.Routes.find(attack_route_for(index))]==0 and manual.Playbook.in_system(manual.forecast_set_origin())
		if shoot or inside_pin(index,lane):
			# Keep the origin on the hitter's own side even on a crossing route.
			var inward:=clampf((4.25-outside*lane.x)/4.,0.,1.)
			var width:=lerpf(.84,1.18 if shoot else 1.95,inward)
			return Vector3(lane.x+outside*width,PLAYER_GROUND_Y,lane.z-(1.40 if shoot else 1.85))
	var role := lineup_role(index)
	var front := Formation.zone(role,setter_zones[team(index)]) in [2,3,4]
	if not front:
		# Leave space for the last two steps even on an inside C.
		stage.z=BACK_ROW_STAGE_Z
		# Use the pass to close part of the runway before a tempo-one pipe.
		if flight_kind=="pass" and rally_setter>=0 and not is_human(rally_setter) and not is_human(index) and attack_route_for(index)=="pipe":
			stage.z=Net.NET_Z-4.05
	if absf(lane.x)>2.5 and front:
		if fast_pin:
			stage.z=lane.z-2.28
			stage.x=signf(lane.x)*maxf(CourtDimensions.HALF_WIDTH+.25,absf(lane.x)+.90)
		elif transition_possession[team(index)]:
			stage.x=signf(lane.x)*(CourtDimensions.HALF_WIDTH+.35)
			stage.z=lane.z-(1.65 if diagonal_pin_entry(index,lane) else 1.95)
		else:
			stage.x=signf(lane.x)*(CourtDimensions.HALF_WIDTH+.72)
			stage.z=minf(stage.z,lane.z-2.85)
	if front and diagonal_pin_entry(index,lane):
		# Keep the outside runway diagonal, with about three metres to the set.
		var depth := minf(lane.z-stage.z,3.0/sqrt(2.))
		stage.x=lane.x+signf(lane.x)*depth
		stage.z=lane.z-depth
	if front and role==3 and absf(lane.x)>2.5:
		# Measure the runway along the approach, including the lateral step outside the court.
		var offset := Vector2(stage.x-lane.x,stage.z-lane.z).limit_length(OPPOSITE_RUNWAY)
		stage.x=lane.x+offset.x
		stage.z=lane.z+offset.y
	if fast_pin and front and absf(lane.x)>2.5 and flight_kind=="pass":
		var release := projected_pin_release(team(index))
		var span := (lane-release).slide(Vector3.UP).length()
		var runway_length := lerpf(SHORT_PIN_RUNWAY,2.45,smoothstep(SHORT_PIN_SPAN,5.5,span))
		var runway := (stage-lane).slide(Vector3.UP).limit_length(runway_length)
		stage.x=lane.x+runway.x
		stage.z=lane.z+runway.z
	if front and not is_human(index) and absf(lane.x)>2.5:
		var bias := sin(float(rallies*11+index*7))*.22
		var angle := float(pin_entry_angles.get(index,0.))+bias
		var runway:=(stage-lane).slide(Vector3.UP).rotated(Vector3.UP,angle*signf(lane.x))
		stage=lane+runway
	if front and team(index)==1 and not opponent_pattern.is_empty() and flight_kind in ["serve","pass"]:
		var route:=opponent_route_slot(attack_route_for(index))
		if route>=0:
			stage=HitterLocations.angled_start(lane,stage,opponent_entry_angles[route])
	# A right-side runway preference cannot override the receive rotation
	# or drag a called inside route back out to the antenna.
	if front and role==3 and lane.x< -2.5 and attack_route_for(index)=="right" and not is_human(index) and (rallies+index)%5!=0:
		stage.x=-CourtDimensions.HALF_WIDTH
	if front and role==3 and (flight_kind=="serve" or (flight_kind=="pass" and next_touch_cue-elapsed>.65)):
		stage.z=minf(stage.z,Net.NET_Z-2.1)
	# Keep the waiting position outside, even after a randomized entry angle.
	# The approach can still shorten toward the plant as release approaches.
	if front and not is_human(index) and absf(lane.x)>3.5 and attack_route_for(index) in ["left","right"]:
		stage.x=signf(lane.x)*clampf(absf(stage.x),CourtDimensions.HALF_WIDTH+.35,CourtDimensions.HALF_WIDTH+1.15)
	return stage

func prepare_cpu_approach(hitter: int, driver: Node3D, delta: float) -> void:
	var actor := players[hitter]
	if driver.approach_jump_queued:
		# Fill only the existing wait for the plant. A rushed set can start immediately.
		if not driver.jump.active and not animated[hitter] and not recoveries.has(hitter) and (driver.cpu_pin_attack or driver.cpu_pipe_attack):
			actor.animator.speed_scale=1.
			actor.play_action("idle",.09)
			actor.animator.advance(delta)
			animated[hitter]=true
		return
	var pin: Vector3 = driver.rally_set_target
	var time_left: float = driver.pin_arrival-(driver.clock-driver.stage_start)
	var gap := (pin-actor.position).slide(Vector3.UP).length()
	var plant_extension: float = driver.approach_plant_extension()
	if six_on_six() and (driver.cpu_middle_attack or driver.cpu_pin_attack or driver.cpu_pipe_attack or absf(pin.x)>2.5):
		prepare_pin_approach(hitter,driver,time_left,plant_extension,delta)
		return
	var staging := GroundMovement.attack_staging(pin)
	if six_on_six(): staging.z=minf(staging.z,pin.z-1.92)
	if follow_run_into_plant(hitter,driver,staging,time_left,delta): return
	var peeling: bool = actor.position.z > pin.z-1.70 and time_left > 0.82+plant_extension
	if peeling:
		peel_cpu_off_net(hitter,staging,delta,driver.cpu_middle_attack)
		return
	if recoveries.has(hitter): return
	if gap < 1.86 and time_left > 0.95+plant_extension and last_set_apex > 4.85:
		move_cpu_to_approach(hitter,staging,delta,2.8)
		return
	if not driver.approach_space_held:
		var run_up_gap := (staging-actor.position).slide(Vector3.UP).length()
		var commit_time:=.70
		if (time_left <= 0.88+plant_extension and gap <= 2.40 and run_up_gap <= 0.35) or time_left <= commit_time+plant_extension:
			# Use the same shortest feasible approach as the player input path.
			driver.try_queue_approach(false)
			if driver.approach_jump_queued:
				driver.approach_space_held=true
				show_key(hitter,"Space")
				return
	var distance := (staging-actor.position).slide(Vector3.UP).length()
	if distance > 0.12:
		var speed := clampf(distance/maxf(0.05,time_left-0.82-plant_extension),0.65,CPU_SPRINT_SPEED)
		move_cpu_to_approach(hitter,staging,delta,speed)

func prepare_pin_approach(hitter:int,driver:Node3D,time_left:float,plant_extension:float,delta:float) -> void:
	var actor:=players[hitter]
	var pin:Vector3=driver.rally_set_target
	if (driver.cpu_c_attack or driver.cpu_pipe_attack) and actor.position.z>Net.NET_Z-3.18:
		peel_cpu_off_net(hitter,Vector3(actor.position.x,PLAYER_GROUND_Y,C_BALL_CLEARANCE_Z),delta)
		return
	if recoveries.has(hitter): return
	var intercept:Vector3=driver.flight_point(driver.pass_origin,driver.pass_motion,driver.pin_arrival) if driver.cpu_c_attack or absf(pin.x)<=2.5 else pin
	var plant:Vector3=driver.spike_body_target(intercept)
	plant.y=PLAYER_GROUND_Y
	var entry := (plant-actor.position).slide(Vector3.UP)
	var heading := entry.normalized()
	var early:bool=driver.diagonal_entry or driver.cpu_long_left_outlet()
	if time_left<=(1.08 if early else 1.)+plant_extension and entry.length()<=(2.70 if early else 2.55):
		var stride:Vector3=court_velocities.get(hitter,Vector3.ZERO)
		var entry_speed:=stride.dot(heading)
		if entry_speed>1.4: driver.queue_run_plant(heading*entry_speed)
		if not driver.approach_jump_queued: driver.try_queue_approach(false)
		if driver.approach_jump_queued:
			driver.approach_space_held=true
			show_key(hitter,"Space")
			return
	var run_length := maxf(0.,entry.length()-(.43 if early else .65))
	if run_length>.12:
		var frame:=frames[team(hitter)]
		var run_target:Vector3=actor.position+heading*run_length
		# Run toward the takeoff, leaving room for the plant before the attack line.
		if driver.cpu_c_attack or driver.cpu_pipe_attack:
			run_target.z=minf(run_target.z,C_BALL_CLEARANCE_Z-.20)
		if not driver.cpu_middle_attack and run_length<=1. and shuffle_to_attack(hitter,run_target,delta,4.7): return
		if driver.middle_zero:
			move_cpu_to_approach(hitter,run_target,delta,6.2)
		else:
			move_cpu(hitter,frame.to_global(run_target),delta,6.5 if early else 6.2,Vector3.INF,true,true,17.,true)

func follow_run_into_plant(hitter: int, driver: Node3D, staging: Vector3, time_left: float, delta: float) -> bool:
	var actor := players[hitter]
	var animator: AnimationPlayer = actor.animator
	var run: String = actor.animation_slots["run"]
	var plant_extension: float = driver.approach_plant_extension()
	if recoveries.has(hitter) or animator.current_animation != run or time_left < 0.54 or time_left > 1.2+plant_extension: return false
	# Hand off on an earlier running plant to leave room for both takeoff steps.
	var entry_target := staging+Vector3.BACK*0.43
	var offset := (entry_target-actor.position).slide(Vector3.UP)
	if offset.z < -0.35 or offset.length() > 2.2: return false
	var before := animator.current_animation_position
	var length := animator.current_animation_length
	var until_left: float = driver.run_left_plant_distance()
	var early_entry:bool=driver.cpu_long_left_outlet()
	var window := clampf(time_left-(.97 if early_entry else .89)-plant_extension,.09,.36)
	var cadence := move_toward(animator.speed_scale,clampf(until_left/window,1.4,1.85),delta*6.0)
	var speed := clampf(offset.length()/maxf(window,until_left/maxf(cadence,0.1)),1.45,4.6)
	var before_position := actor.position
	var run_target := entry_target+Vector3.BACK*0.75
	move_cpu(hitter,frames[team(hitter)].to_global(run_target),delta,speed,Vector3.INF,true,true,17.0,true,cadence)
	if animator.current_animation != run: return true
	if driver.record_run_footfalls(before,animator.current_animation_position,length) and time_left <= (1.10 if early_entry else 1.03)+plant_extension:
		driver.queue_run_plant((actor.position-before_position)/delta)
		if driver.approach_jump_queued: show_key(hitter,"Space")
	return true

var interrupted_hitters:Dictionary={}
var yielding:Dictionary={}

func clear_setter_lane(side:int,delta:float) -> void:
	var setter:=rally_setter
	if setter<0 or team(setter)!=side: return
	var start:=players[setter].position.slide(Vector3.UP)
	var end:=frames[side].to_local(path_point(arrival(hand_contact_height(1)))).slide(Vector3.UP)
	var length:=start.distance_to(end)
	var forward:=start.direction_to(end) if length>=.18 else Vector3.BACK
	var lateral:=Vector3.UP.cross(forward)
	for i in slots_for(side):
		if i==setter or owns_action(i) or recoveries.has(i): continue
		var here:=players[i].position.slide(Vector3.UP)
		var along:=(here-start).dot(forward)
		if along<-.12 or along>minf(2.6,length+.35): continue
		var offset:=(here-start).dot(lateral)
		# Even the widest crossover check below excludes this player.
		if absf(offset)>1.35: continue
		var lane:=attack_lane_for(i)
		var about_to_cross:=false
		if lane.is_finite():
			var heading:=(lane-here).slide(Vector3.UP).limit_length(.65)
			about_to_cross=absf(offset+heading.dot(lateral))<.80
		if absf(offset)>.85 and not about_to_cross: continue
		var shoulder:=start.distance_to(here)<.68
		if is_human(i) and not shoulder: continue
		var sign_:float=signf(offset) if absf(offset)>.04 else (1. if i%2==0 else -1.)
		var clearance:=1.45 if about_to_cross else .98
		var target:=here+lateral*(sign_*clearance-offset)
		if absf(target.x)>4.35 or target.z>3.55:
			target=here+lateral*(-sign_*clearance-offset)
		var pin_recovering_route: bool = i==rally_hitter and lane.is_finite() and absf(lane.x)>2.5 \
			and arrival(hand_contact_height(1))-elapsed>.24
		if shoulder and not pin_recovering_route and (i!=front_middle(side) or planned_middle_tempo(side) not in [0,1]):
			interrupted_hitters[i]=true
			if rally_hitter==i: rally_hitter=-1
		yielding[i]=true
		var facing := Vector3.BACK if i==front_middle(side) and not is_human(i) else players[i].basis.z
		move_cpu(i,frames[side].to_global(target),delta,5.,facing,false,false,9.,false,0.,4.4)

const DIG_POT:=Vector3(0.,PLAYER_GROUND_Y,Net.NET_Z-3.)
const SETTER_BASE := Vector3(-1.4,PLAYER_GROUND_Y,2.8)
const DIG_TARGET:=Vector3(-1.4,PLAYER_GROUND_Y,Net.NET_Z-2.75)

static var cover_offsets: Array[Vector3] = []

func open_cover_spot(index:int, base:Vector3) -> Vector3:
	if cover_offsets.is_empty():
		cover_offsets.append(Vector3.ZERO)
		for i in 8: cover_offsets.append(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.)*.95)
	var teammates:=slots_for(team(index))
	var here:=players[index].position.slide(Vector3.UP)
	var closest:=INF
	var best:=here
	# Prefer the normal base, then the nearest free spot around it.
	for slot in 9:
		var spot:=base
		if slot>0:
			spot+=cover_offsets[slot]
			spot.z=minf(spot.z,CPU_COURT_FRONT_LIMIT)
		var distance:=here.distance_squared_to(spot.slide(Vector3.UP))
		if distance>=closest: continue
		var occupied:=false
		for i in teammates:
			if i!=index and (players[i].position-spot).slide(Vector3.UP).length_squared()<.68*.68:
				occupied=true
				break
		if occupied: continue
		if slot==0: return spot
		closest=distance
		best=spot
	return Vector3(best.x,PLAYER_GROUND_Y,best.z)

func release_cpu_setter(index:int, target:Vector3, delta:float, scripted_stage := false) -> void:
	if is_human(index) or index==cpu_choice: return
	var lane := target if external_point_reset else route_around_passer(index,target)
	var destination := frames[team(index)].to_global(lane)
	var facing := toward_incoming(index,destination) if scripted_stage or not external_point_reset else Vector3.BACK
	move_cpu(index,destination,delta,5.3 if scripted_stage else CPU_SPRINT_SPEED,facing,true,true)

func release_setter_for_cover(side:int,first_contact:int,delta:float) -> void:
	var setter:=first_on(side)+lineup_roles[side].find(0)
	if setter==first_contact or is_human(setter) or owns_action(setter): return
	if recoveries.has(setter):
		var recovery:Dictionary=recoveries[setter]
		if recovery.has("save") or recovery.get("grounded_dig",false) or match_clock-float(recovery.started)<.18: return
		end_recovery(setter)
	var goal:=frames[side].to_global(open_cover_spot(setter,SETTER_BASE))
	var run:bool=(goal-players[setter].global_position).slide(Vector3.UP).length()>1.
	move_cpu(setter,goal,delta,GroundMovement.speed(not run,run),toward_incoming(setter,goal),run,run)

func libero_cover_pocket(cover:int,target:Vector3) -> Vector3:
	# Stay inside a pin approach or to one side of a middle or pipe approach.
	var flank:=signf(formation_home(cover,true).x-target.x)
	if absf(target.x)>=2.5: flank=-signf(target.x)
	return Vector3(target.x+(flank if flank!=0. else 1.)*1.6,PLAYER_GROUND_Y,target.z-2.5)

func cover_released_set(hitter:int,delta:float) -> void:
	var side:=team(hitter)
	var cover:=-1
	for index in slots_for(side):
		if active_identities.get(index,-1)==6:
			cover=index
			break
	if cover<0 or is_human(cover) or animated[cover]: return
	var target:Vector3=attackers[side].rally_set_target
	var goal:=frames[side].to_global(open_cover_spot(cover,libero_cover_pocket(cover,target)))
	var run:bool=(goal-players[cover].global_position).slide(Vector3.UP).length()>1.
	move_cpu(cover,goal,delta,GroundMovement.speed(not run,run),toward_incoming(cover,players[cover].global_position),run,run)

func stage_grounded_middle(hitter: int, delta: float, projected_meet := Vector3.INF) -> void:
	if is_human(hitter) or owns_action(hitter) or interrupted_hitters.has(hitter) or yielding.has(hitter): return
	var side := team(hitter)
	var receive_at := next_touch_cue if projected_meet.is_finite() and is_finite(next_touch_cue) else arrival(hand_contact_height(1))
	var meet := projected_meet if projected_meet.is_finite() else frames[side].to_local(path_point(receive_at))
	var lane := middle_set_lane(side,meet)
	var approach_side := signf(lane.x-meet.x)
	# Arrive with room for the last two strides even if the setter releases a grounded one.
	var final_stride:=.64 if projected_meet.is_finite() else 1.40
	var staging := lane-Vector3(approach_side*.42,0.,final_stride)
	var remaining := receive_at-elapsed
	# Don't detour via the generic setter-relative runway for a called zone.
	if side==0 and manual_play_routes() and projected_meet.is_finite():
		move_cpu_to_approach(hitter,staging,delta,5.8)
		return
	if grounded_middle_run_in[side]!=flight_number:
		var separation := (players[hitter].position-meet).slide(Vector3.UP).length()
		if remaining<=.86 or (remaining<=1.25 and separation>=MIDDLE_RUNWAY_DISTANCE):
			grounded_middle_run_in[side]=flight_number
		else:
			var runway_z:=minf(staging.z,Net.NET_Z-2.1)
			var depth := runway_z-meet.z
			var width := sqrt(maxf(.64,(MIDDLE_RUNWAY_DISTANCE+.10)**2-depth*depth))
			var start := Vector3(meet.x+approach_side*width,PLAYER_GROUND_Y,runway_z)
			if side==1 and not opponent_pattern.is_empty(): start=HitterLocations.angled_start(lane,start,opponent_entry_angles[1])
			move_cpu_to_approach(hitter,start,delta,4.7)
			return
	move_cpu_to_approach(hitter,staging,delta,4.7)

func stage_human_attack(delta: float, manual_motion: Vector2) -> bool:
	if not six_on_six() or not manual or manual_motion.length()>.12: return false
	if flight_kind!="pass" or possession_team!=0 or touches!=1 or manual.context()!="attack": return false
	if rally_setter<=0 or active_identities.get(rally_setter,-1)==6 and front_middle(0)==0: return false
	if manual.attack_lane<0 or excluded_from_attack(0) or interrupted_hitters.has(0): return false
	if front_middle(0)==0:
		if not setter_can_run_middle[0] or lineup_role(rally_setter)!=0: return false
		read_release(0,false)
		if not release_meet.is_finite() or not set_pattern_available(rally_setter,0,release_meet): return false
		var target:=middle_set_lane(0,release_meet)
		if not target.is_finite(): return false
		var runway:=target-Vector3(.42*signf(target.x-release_meet.x),0.,.75)
		move_cpu_to_approach(0,runway,delta,5.8)
		return true
	var lane:=attack_lane_for(0)
	if not lane.is_finite(): return false
	var stage:=pin_staging(0,lane,absf(lane.x)>2.5 and not is_back_row_opposite(0) and prepare_fast_pin(0))
	if human.position.z>stage.z+.14:
		peel_cpu_off_net(0,stage,delta,front_middle(0)==0)
	else:
		move_cpu_to_approach(0,stage,delta,5.8)
	return true

func position_attack(delta: float) -> void:
	yielding.clear()
	if six_on_six() and flight_kind=="set" and expected_hitter>=0:
		InteractionTrace.begin_work()
		cover_released_set(expected_hitter,delta)
		InteractionTrace.end_work("attack_cover_set")
		for i in slots_for(receiving_team):
			if i==expected_hitter or is_human(i) or owns_action(i) or animated[i] or active_identities.get(i,-1)==6: continue
			var lane:=attack_lane_for(i)
			if lane.is_finite() and absf(lane.x)>2.5 and (is_back_row_opposite(i) or Formation.zone(lineup_role(i),setter_zones[receiving_team]) in [2,3,4]):
				peel_cpu_off_net(i,pin_staging(i,lane),delta)
	elif six_on_six() and flight_kind=="spike" and last_player>=0 and last_set_to.get(last_player,-1)==flight_number-1:
		cover_released_set(last_player,delta)
	if six_on_six() and flight_kind=="pass": clear_setter_lane(receiving_team,delta)
	if six_on_six() and flight_kind in ["set","spike"] and last_player>=0:
		release_setter_for_cover(team(last_player),expected_hitter if flight_kind=="set" else last_player,delta)
	if six_on_six() and flight_kind in ["serve","pass"]:
		if cpu_choice<0: select_receiver()
		var side:=receiving_team
		var quick:=flight_kind=="pass" and (setter_can_run_middle[side] or planned_middle_tempo(side) in [0,1]) and rally_setter>=0 and rally_setter!=front_middle(side)
		var called:=side==0 and flight_kind=="pass" and manual_play_routes()
		if called:
			run_called_middle(delta)
			quick=true
		elif quick: prepare_middle_quick(side,delta)
		var designated:=hitter_for_set(rally_setter) if flight_kind=="pass" and rally_setter>=0 else -1
		for i in slots_for(side):
			if yielding.has(i) or is_human(i) or i==cpu_choice or i==designated or owns_action(i) or (quick and i==front_middle(side)): continue
			var lane:=attack_lane_for(i)
			var role:=lineup_role(i)
			var target:=formation_home(i,true)
			if lane.is_finite():
				if stage_called_hitter(i,lane,delta): continue
				if manual_play_routes() and inside_pin(i,lane):
					move_cpu_to_approach(i,pin_staging(i,lane),delta,5.8)
					continue
				var nearby_fast_pin := flight_kind=="pass" and absf(lane.x)>2.5 and not is_back_row_opposite(i) and prepare_fast_pin(i)
				target=pin_staging(i,lane,nearby_fast_pin)
				if nearby_fast_pin and players[i].position.z<=target.z+.14:
					move_cpu_to_approach(i,target,delta,5.8)
					continue
				if role in [2,5]: target.z=1.55
			elif role==0:
				if flight_kind=="serve":
					release_cpu_setter(i,SETTER_BASE,delta)
					continue
				target=open_cover_spot(i,SETTER_BASE)
			peel_cpu_off_net(i,target,delta,i==front_middle(side))

	if defensive_ball() and flight_kind != "pass":
		var side := receiving_team
		var frame := frames[side]
		var ball_behind_block := frame.to_local(ball.global_position).z < 2.40
		var own_block := last_was_block and last_player >= 0 and team(last_player) == side
		if six_on_six() and (flight_kind=="free" or last_was_block):
			if cpu_choice<0: select_receiver()
			if flight_kind=="free" and not last_was_block and not external_point_reset:
				var setter:=first_on(side)+lineup_roles[side].find(0)
				release_cpu_setter(setter,SETTER_BASE,delta)
			else:
				release_setter_for_cover(side,cpu_choice,delta)
		if ball_behind_block or own_block:
			if cpu_choice < 0: select_receiver()
			var blocker: int = last_player if own_block else defender_assignment[side]
			if blocker >= 0 and cpu_choice >= 0 and cpu_choice != blocker and not is_human(blocker) and not (six_on_six() and last_was_block and lineup_role(blocker)==0) and players[blocker].position.z > 1.20:
				var stage_from := players[blocker].position
				stage_from.z = 0.95
				peel_cpu_off_net(blocker,stage_from,delta)
		return
	if flight_kind != "pass" or possession_team != receiving_team or touches != 1: return
	var setter := setter_for_pass(last_player)
	var hitter := hitter_for_set(setter)
	if hitter<0 or yielding.has(hitter) or is_human(hitter) or blocks.has(hitter) or set_jumps[hitter].active: return
	if six_on_six() and hitter==front_middle(receiving_team):
		if not manual_play_routes() and not setter_can_run_middle[receiving_team]: stage_grounded_middle(hitter,delta)
		return
	var receive_at := arrival(1.55)
	var lane := set_pin_for(setter)
	if setter==0 and manual_play_routes(): lane=attack_lane_for(hitter)
	if stage_called_hitter(hitter,lane,delta): return
	if manual_play_routes() and inside_pin(hitter,lane):
		move_cpu_to_approach(hitter,pin_staging(hitter,lane),delta,5.8)
		return
	var fast_pin := lane.is_finite() and absf(lane.x)>2.5 and prepare_fast_pin(hitter)
	var staging := pin_staging(hitter,lane,fast_pin)
	if team(hitter)==1 and not opponent_pattern.is_empty() and not is_back_row_opposite(hitter) and absf(lane.x)<=3.5:
		var runner:=players[hitter].position
		var seconds:=maxf(0.,receive_at-elapsed-.16)
		# If the pass is already arriving, spend the remaining steps toward the set.
		if (staging-runner).slide(Vector3.UP).length()>seconds*4.1:
			staging=lane+(runner-lane).slide(Vector3.UP).limit_length(1.55)
	var distance := (staging-players[hitter].position).slide(Vector3.UP).length()
	var speed := clampf(distance/maxf(0.16 if fast_pin else .24,receive_at-elapsed-(.25 if fast_pin else -.16)),1.5,5.8 if fast_pin else 4.1)
	if players[hitter].position.z-staging.z > (.14 if is_back_row_opposite(hitter) else .45):
		peel_cpu_off_net(hitter,staging,delta)
	else:
		move_cpu_to_approach(hitter,staging,delta,speed)

func step_backup_digger(delta: float, previous: float) -> void:
	if net_player_committed(): return
	if cpu_choice<0 or not defensive_ball() or last_player<0 or (possession_team==receiving_team and touches>0 and not last_was_block and not touched_tape): return
	var primary := cpu_choice
	if manual and receiving_team==0 and not setter_skips_serve_receive(0) and not manual.reception.motion.is_empty(): primary=0
	if backup_digger==primary:
		finish_mapped_receive_pose(backup_reception)
		backup_digger=-1
	if backup_digger<0 and elapsed>=backup_read_at:
		backup_read_at=elapsed+.09
		var best_cost := INF
		var landing := path_point(flight_end())
		for index in slots_for(receiving_team):
			if setter_skips_serve_receive(index) or index==primary or (index==last_player and not last_was_block) or is_human(index) or cannot_cover_own_attack(index) or recoveries.has(index) or owns_action(index,true): continue
			if players[index].position.y>PLAYER_GROUND_Y+.16 or Flight.reads_out(landing,line_read_error,players[index].effective_rating("Forearm reception")): continue
			var at := dig_intercept(index)
			if at>=flight_end()-.025: continue
			var read_at := maxf(elapsed,defense_read_time(index))
			var actor := players[index]
			var offset := (path_point(at)-actor.global_position).slide(Vector3.UP)
			var forward := actor.global_basis.z.slide(Vector3.UP).normalized()
			var turn_time:=forward.angle_to(offset.normalized())/GymPaths.TURN_RATE
			var available:=maxf(0.,at-read_at-.04)
			var cost:=offset.length()-minf(available,turn_time)*FIRST_TOUCH_SHUFFLE_SPEED-maxf(0.,available-turn_time)*FIRST_TOUCH_SPEED_LIMIT
			# A deflected ball can still be playable below standing platform height.
			var reach := 1.48 if flight_kind=="block" else 1.12
			if cost<=reach and cost-(.6 if active_identities.get(index,-1)==6 else 0.)<best_cost:
				backup_digger=index
				backup_contact_at=at
				best_cost=cost-(.6 if active_identities.get(index,-1)==6 else 0.)
	if backup_digger<0 or elapsed<defense_read_time(backup_digger): return
	var index := backup_digger
	if yield_to_manual_receiver(index,backup_reception,delta): return
	if blocks.has(index) or recoveries.has(index): return
	var actor := players[index]
	if backup_reception.owns_pose(actor):
		backup_reception.cpu_dig(self,index,previous)
		return
	var at := backup_contact_at
	if at<elapsed-.04 or at>=flight_end()-.025:
		backup_digger=-1
		backup_read_at=elapsed
		return
	var contact := path_point(at)
	# Live contact is resolved in order. A committed teammate can still miss.
	if backup_reception.cpu_dig(self,index,previous): return
	var face := GroundMovement.forward_sight(toward_incoming(index,contact))
	var frame := frames[receiving_team]
	var target := contact-frame.global_basis*face*FOREARM_DIG_REACH
	var travel := (target-actor.global_position).slide(Vector3.UP)
	var running := travel.length()>.95 and at-elapsed>.12
	move_cpu(index,target,delta,FIRST_TOUCH_SPEED_LIMIT,face,running,running,GymPaths.TURN_RATE,true,0.,FIRST_TOUCH_SHUFFLE_SPEED)

func leaving_serve() -> bool:
	return flight_kind=="serve" and cpu_choice>=0 and not is_human(cpu_choice) and Flight.reads_out(path_point(flight_end()),line_read_error,players[cpu_choice].effective_rating("Forearm reception"))

func clear_serve_path(delta:float) -> void:
	# Share the descending, body-height part of the path across the receiving team.
	var frame:=frames[receiving_team]
	var end:=frame.to_local(path_point(flight_end())).slide(Vector3.UP)
	var start:=frame.to_local(path_point(maxf(elapsed,arrival(2.35)))).slide(Vector3.UP)
	var lateral:=(end-start).cross(Vector3.UP).normalized()
	if lateral.is_zero_approx(): lateral=Vector3.RIGHT
	for i in slots_for(receiving_team):
		if is_human(i) or owns_action(i) or elapsed<players[i].reaction_seconds(): continue
		var here:=players[i].position.slide(Vector3.UP)
		var gap:=here-Geometry3D.get_closest_point_to_segment(here,start,end)
		if gap.length_squared()>.85*.85: continue
		var direction:=lateral if gap.dot(lateral)>=0. else -lateral
		var target:=here+direction*(.95-absf(gap.dot(lateral)))
		move_cpu(i,frame.to_global(target),delta,4.35,Vector3.BACK,true)
		animated[i]=true

func position_receive_support(delta: float) -> void:
	if last_player < 0 or team(last_player) == receiving_team: return
	if flight_kind not in ["serve","free","spike","dump","block"]: return
	if cpu_choice < 0 or (not net_hit.is_empty() and not touched_tape): return
	var primary := cpu_choice
	if is_human(0) and receiving_team == 0 and not setter_skips_serve_receive(0) and is_finite(platforms[0].pressed_at) and not blocks.has(0):
		primary = 0
	if team(primary) != receiving_team or blocks.has(primary): return
	var frame := frames[receiving_team]
	var passer := players[primary]
	var support := pass_support_receiver(primary)
	if setter_skips_serve_receive(support) or is_human(support) or animated[support] or is_finite(platforms[support].pressed_at): return
	if defensive_ball() and elapsed<defense_read_time(support): return
	var receive_at := dig_intercept(primary) if defensive_ball() else arrival(1.10)
	var lead := receive_at-elapsed
	if lead <= 0.08: return
	var contact := frame.to_local(path_point(receive_at))
	if contact.z >= Net.NET_Z: return
	var actor := players[support]
	var primary_gap := (contact-passer.position).slide(Vector3.UP).length()
	var support_gap := (contact-actor.position).slide(Vector3.UP).length()
	if primary_gap > 0.62+lead*3.8 or support_gap < maxf(1.35,primary_gap+0.95): return
	var side := 1.0 if actor.position.x >= contact.x else -1.0
	var target := Vector3(clampf(contact.x+side*1.55,-3.85,3.85),PLAYER_GROUND_Y,clampf(contact.z+1.35,-1.35,2.35))
	if target.z <= actor.position.z+0.10: return
	move_cpu(support,frame.to_global(target),delta,2.7,contact-actor.position)

func dig_cover_x(frame: Node3D, attacker: Vector3, blocker: Vector3, depth: float, digger_x: float) -> float:
	var attack := frame.to_local(attacker)
	var wall := frame.to_local(blocker)
	var ratio := (depth-attack.z)/minf(-0.20,wall.z-attack.z)
	var shadow := attack.x+(wall.x-attack.x)*ratio
	var clearance := lerpf(0.85,1.35,clampf((ratio-1.0)/3.0,0.0,1.0))
	var crosscourt := -signf(attack.x) if absf(attack.x) > 0.4 else (-1.0 if digger_x < shadow else 1.0)
	var preferred := shadow+crosscourt*clearance
	if absf(preferred) > 4.05: preferred = shadow-crosscourt*clearance
	return clampf(preferred,-4.05,4.05)

func overpass_front_player(side:int,point:Vector3) -> int:
	if not six_on_six():
		return (0 if player_blocks else 1) if side==0 and not spectator else nearest_on_team(side,point)
	var closest:=-1
	var distance:=INF
	for i in slots_for(side):
		if Formation.zone(lineup_role(i),setter_zones[side]) not in [2,3,4]: continue
		var gap:=players[i].global_position.slide(Vector3.UP).distance_squared_to(point.slide(Vector3.UP))
		if gap<distance:
			distance=gap
			closest=i
	return closest

# Estimate a short, downward put-away from this player's reachable contact.
func tight_overpass_attack(hitter:int,point:Vector3,landing_depth:float) -> bool:
	var profile:Dictionary=players[hitter].attributes
	var standing:=Player.Profile.attack_standing_reach(profile)
	var jump:=Player.Profile.trained_jump_inches(profile,"Attack jump")*.0254
	var reach:=standing+jump
	var skill:=clampf((players[hitter].effective_rating("Arm swing")+players[hitter].effective_rating("Spike placement"))/200.,0.,1.)
	if landing_depth>lerpf(1.18,1.40,skill) or point.y>reach+Net.RADIUS: return false
	var gap:=Net.NET_Z-point.z
	if gap<.045 or gap>lerpf(.35,.62,skill): return false
	var strike:=Vector3(point.x,minf(point.y,reach),point.z)
	return not overpass_motion(hitter,strike,Vector3(point.x,Flight.FLOOR,Net.NET_Z+2.85),6.).is_zero_approx()

# Use the same ball and clearance checks at the read and at hand contact.
func overpass_motion(index:int,contact:Vector3,goal:Vector3,rps:float) -> Vector3:
	var acceleration:=Vector3.DOWN*ball_spike_gravity(rps)
	var speed:float=maxf(9.,26.*spike_strength)*players[index].stamina.effectiveness()
	var span:=goal-contact
	var time:=Flight.strike_time(span,acceleration,speed)
	var motion:=Flight.strike_velocity(span,acceleration,time,speed)
	if motion.z<.01 or motion.y>=0.: return Vector3.ZERO
	var crossing:=(Net.NET_Z-contact.z)/motion.z
	if contact.y+motion.y*crossing+.5*acceleration.y*crossing*crossing<Net.NET_TOP+Net.RADIUS+.025:
		return Vector3.ZERO
	return motion

var overpass_crossing_known:=false
var overpass_crossing:=INF

func position_overpass(delta: float) -> bool:
	if last_player < 0 or (flight_kind not in ["pass","set"] and overpass_flight != flight_number): return false
	var side := 1-team(last_player)
	var frame := frames[side]
	# The crossing is fixed by launch. Hitter ETA, manual challenges and
	# blocker reactions below must still be checked against live movement.
	if not overpass_crossing_known:
		overpass_crossing_known=true
		overpass_crossing=INF
		if net_hit.is_empty():
			if (frame.global_basis.inverse()*velocity).z < -.05:
				overpass_crossing=(Net.NET_Z-origin.z)/velocity.z+.085/absf(velocity.z)
		else:
			var release:Vector3=frame.to_local(net_hit.release_point)
			if release.z<Net.NET_Z and release.y>=Net.NET_TOP: overpass_crossing=float(net_hit.release_time)
	var crossing:=overpass_crossing
	if not is_finite(crossing): return false
	# A set can project across the tape *after* its hitter has already played it.
	# Keep the block assigned to the attack until a genuine overpass is available.
	if flight_kind=="set" and expected_hitter>=0:
		var driver:=attackers[team(expected_hitter)]
		var contact_eta:float=driver.pin_arrival-(driver.clock-driver.stage_start)
		if is_finite(driver.approach_expected_hit_at): contact_eta=driver.approach_expected_hit_at-driver.clock
		if driver.enabled and contact_eta>=-.04 and elapsed+contact_eta<=crossing+.04: return false
	if crossing-elapsed > 1.0: return false
	if overpass_plan_flight==flight_number:
		if overpass_action=="pass":
			# A player can load A after the initial read has already yielded to them.
			if side==0 and overpass_player==0 and manual_overpass_wall():
				join_overpass_wall(side,0,frame.to_local(path_point(overpass_at)),delta,false)
				return true
			return false
		if blocks.has(overpass_player):
			if elapsed>overpass_at+.07: overpass_action="pass"
			elif overpass_action=="block":
				join_overpass_wall(side,overpass_player,frame.to_local(path_point(overpass_at)),delta,false)
			elif overpass_action=="spike":
				# Keep closing while the attacker is airborne, using the original read.
				guard_overpass(side,delta)
			return true
		if elapsed>overpass_at-.09:
			overpass_action="pass"
			return false
	var at := INF
	var point := Vector3.ZERO
	for delay in [0.0,0.045,0.09,0.145,0.21,0.28,0.36,0.45,0.55]:
		var sample := crossing+float(delay)
		if sample < elapsed+0.14 or sample >= flight_end(): continue
		var trial := frame.to_local(path_point(sample))
		if absf(trial.x) >= Net.NET_HALF_WIDTH-Net.RADIUS or trial.z < Net.NET_Z-1.28 or trial.z > Net.NET_Z-0.045: continue
		if trial.y < Net.NET_TOP+Net.RADIUS or trial.y > 2.55+block_vertical*0.0254: continue
		at = sample
		point = trial
		break
	if not is_finite(at):
		if overpass_flight==flight_number:
			overpass_plan_flight=flight_number
			overpass_action="pass"
			overpass_player=-1
		return false
	var target := Vector3(clampf(point.x,-4.30,4.30),PLAYER_GROUND_Y,clampf(point.z-0.32,2.45,3.55))
	var world_target := frame.to_global(target)
	if overpass_plan_flight != flight_number:
		overpass_plan_flight = flight_number
		overpass_player=overpass_front_player(side,world_target)
		overpass_at=at
		overpass_action="pass"
		if overpass_player<0 or is_human(overpass_player) or recoveries.has(overpass_player): return false
		if side==0 and manual and manual.reception.owns_pose(human): return false
		var distance:float=(players[overpass_player].position-target).slide(Vector3.UP).length()
		if distance>.72+maxf(0.,at-elapsed-.24)*4.2: return false
		var depth:=Net.NET_Z-frame.to_local(path_point(flight_end())).z
		if depth<=1.15 and point.z>=Net.NET_Z-.26 and point.y<Net.NET_TOP+.45:
			overpass_action="block"
		elif tight_overpass_attack(overpass_player,point,depth):
			overpass_action="spike"
		else: return false
	var hitter := overpass_player
	var eta := at-elapsed
	defender_assignment[side] = hitter
	if not is_human(hitter):
		move_cpu(hitter,world_target,delta,9.2,Vector3.BACK,true,false)
		var approach_gap := (players[hitter].position-target).slide(Vector3.UP).length()
		if eta <= (.56 if overpass_action=="spike" else .46) and approach_gap <= 0.72:
			start_block(hitter,eta,false,overpass_action=="spike")
	if overpass_action=="block":
		join_overpass_wall(side,hitter,point,delta,false)
		return true
	guard_overpass(side,delta)
	return true

func guard_overpass(attacking_side:int,delta:float) -> void:
	var side:=1-attacking_side
	if side==0 and manual and manual.block_call==manual.BlockCall.OFF: return
	var frame:=frames[side]
	var target:=frame.to_local(path_point(overpass_at))
	target.x=clampf(target.x,-4.3,4.3)
	target.y=PLAYER_GROUND_Y
	target.z=3.55
	var primary:=-1
	var best:=INF
	for i in slots_for(side):
		if six_on_six() and Formation.zone(lineup_role(i),setter_zones[side]) not in [2,3,4]: continue
		var gap:float=(players[i].position-target).slide(Vector3.UP).length()
		if gap<.95 and ((blocks.has(i) and not blocks[i].overpass_swing) or (is_human(i) and manual_overpass_wall())):
			primary=i
			if is_human(i): break
			best=0.
			continue
		if is_human(i) or recoveries.has(i) or owns_action(i): continue
		if gap<best:
			primary=i
			best=gap
	defender_assignment[side]=primary
	if primary>=0: join_overpass_wall(side,primary,target,delta,true)

func manual_overpass_wall() -> bool:
	if not manual or not is_human(0) or overpass_at-elapsed<.10: return false
	if not (manual.load_block.charging or blocks.has(0)): return false
	var point:=frames[0].to_local(path_point(overpass_at))
	return point.z>=Net.NET_Z-.8 and absf(human.position.x-point.x)<.95 and human.position.z>=2.8 and absf(path_point(flight_end()).z-Net.NET_Z)<=1.85

func join_overpass_wall(side:int,primary:int,contact:Vector3,delta:float,defending:bool) -> void:
	if side==0 and manual and manual.block_call==manual.BlockCall.OFF: return
	var eta:=overpass_at-elapsed
	if eta<.10: return
	var center:=clampf(contact.x,-4.3,4.3)
	var anchor:=players[primary].position.x if blocks.has(primary) or is_human(primary) else center
	var lanes:Array[float]=[]
	if six_on_six():
		for sign_x in [-1.,1.]:
			var x:float=anchor+.68*sign_x
			if absf(x)<=4.35 and absf(x-center)<=1.14: lanes.append(x)
	var attack_ready:bool=not defending or (blocks.has(overpass_player) and blocks[overpass_player].overpass_swing)
	for i in slots_for(side):
		if i==primary or not blocks.has(i): continue
		for lane in lanes.duplicate():
			if absf(players[i].position.x-lane)<.49: lanes.erase(lane)
	for i in slots_for(side):
		if is_human(i) or blocks.has(i) or recoveries.has(i) or owns_action(i): continue
		if six_on_six() and Formation.zone(lineup_role(i),setter_zones[side]) not in [2,3,4]: continue
		var x:=center
		if i==primary:
			if not defending: continue
		else:
			if lanes.is_empty(): continue
			x=lanes[0]
			for lane in lanes:
				if absf(players[i].position.x-lane)<absf(players[i].position.x-x): x=lane
			if (players[i].position.x-anchor)*(x-anchor)<-.10: continue
		var target:=Vector3(x,PLAYER_GROUND_Y,3.55)
		var gap:float=(players[i].position-target).slide(Vector3.UP).length()
		if gap>.75+maxf(0.,eta-.15)*6.8: continue
		if i!=primary: lanes.erase(x)
		var sprint:=gap>.85
		move_cpu(i,frames[side].to_global(target),delta,6.8,Vector3.BACK,true,sprint,GymPaths.TURN_RATE,sprint,0.,0.,0.,0.,false)
		var offset:=players[i].position-target
		if i!=primary and (absf(players[i].position.x-anchor)<.40 or absf(players[i].position.x-center)>1.28): continue
		if attack_ready and eta<=.37 and absf(offset.x)<=.65 and offset.z>=-.45:
			start_block(i,eta+(.045 if defending else 0.))

# A set to either antenna gives the pin ownership of the outside shoulder.
# Use the team's saved lanes so the same read works on both sides of the net.
func remember_pin_tool(blocker: int, hitter: int, contact: Vector3) -> void:
	if not six_on_six() or blocker<0 or hitter<0 or is_human(blocker) or team(blocker)==team(hitter): return
	var side := team(blocker)
	var attack_at := previous_attack_origin if previous_attack_origin.is_finite() else contact
	var x := frames[side].to_local(attack_at).x
	if absf(x)<2.5: return
	var key := Vector3i(side,hitter,int(signf(x)))
	var count := mini(4,int(pin_tool_reads.get(key,0))+1)
	pin_tool_reads[key] = count
	trace.write("pin_tool_read",match_clock,{"blocker":blocker,"hitter":hitter,"pin":signf(x),"tools":count})

func pin_tool_adjustment(blocker: int, hitter: int, outward: float) -> float:
	var count: int = pin_tool_reads.get(Vector3i(team(blocker),hitter,int(outward)),0)
	if six_on_six() and hitter>=0:
		var lane := shot_coverage_key(team(blocker),hitter,outward*3.)
		count=maxi(count,scouting.wipes(scouting_id(hitter),scouting_pass_area(team(hitter)),Scouting.route(lane)))
	return block_tool_strength(blocker,count)

func block_tool_strength(blocker:int,count:int) -> float:
	var iq := volleyball_iq(blocker)
	return float(count)*lerpf(.28,1.18,iq)*smoothstep(lerpf(1.,0.,iq),lerpf(4.,1.,iq),float(count))

func pin_cross_defender(side: int, line: int, attack_x: float) -> int:
	var outward := signf(attack_x)
	var cross := -1
	for i in slots_for(side):
		if i==line or Formation.zone(lineup_role(i),setter_zones[side]) not in [1,5,6]: continue
		if cross<0 or outward*formation_home(i,true).x<outward*formation_home(cross,true).x: cross=i
	return cross

func repeated_block_shift(blocker: int, attack: Vector3, read: Vector3) -> float:
	if read.y>0. and tactical_misread(blocker,0): return 0.
	var lane := lane_at_depth(attack,Vector3(read.x,.04,read.z),3.42)
	var limit := lerpf(.48,1.02,volleyball_iq(blocker))
	return clampf(lane-attack.x,-limit,limit)*defense_read_strength(blocker,read.y)

func pin_coverage_roles(side: int, attack_x: float) -> Vector3i:
	var outward:=signf(attack_x)
	var pin:=-1
	var middle:=-1
	var line:=-1
	for i in slots_for(side):
		var front:=Formation.zone(lineup_role(i),setter_zones[side]) in [2,3,4]
		if front and lineup_role(i) in [2,5]: middle=i
		elif front:
			if pin<0 or outward*formation_home(i,true).x>outward*formation_home(pin,true).x: pin=i
		elif line<0 or outward*formation_home(i,true).x>outward*formation_home(line,true).x: line=i
	return Vector3i(pin,middle,line)

func pin_coverage_x(attack: Vector3, read: Vector3, tools: float, blocker: int) -> float:
	var outside := signf(attack.x)*.38*smoothstep(0.,4.,tools)
	var shift := 0. if is_human(blocker) else repeated_block_shift(blocker,attack,read)+outside
	var limit := CourtDimensions.HALF_WIDTH-.35
	return clampf(clampf(attack.x,-limit,limit)+shift,-limit,limit)

func forecast_pin(side: int, pass_area: int) -> Dictionary:
	if forecast_flight==flight_number: return pin_forecast
	forecast_flight=flight_number
	pin_forecast={}
	var offense := 1-side
	var rotation := setter_zones[offense]
	var total := 0
	var best := 0
	for i in slots_for(offense):
		var lane := attack_lane_for(i)
		if not lane.is_finite(): continue
		var attack := frames[side].to_local(frames[offense].to_global(lane))
		var route := scouting_attack_route(i,shot_coverage_key(side,i,attack.x),rotation)
		var releases := scouting.sets_for(scouting_id(i),rotation,-1,route)
		total+=releases
		if releases<=best or absf(attack.x)<2.5: continue
		best=releases
		pin_forecast={"hitter":i,"attack":attack,"route":route}
	if pin_forecast.is_empty(): return pin_forecast
	var pin := pin_coverage_roles(side,pin_forecast.attack.x).x
	if pin<0 or is_human(pin) or tactical_misread(pin,0):
		pin_forecast={}
		return pin_forecast
	var iq := volleyball_iq(pin)
	var read := scouting_read_in_defense(side,pin_forecast.hitter,pass_area,pin_forecast.route,rotation)
	if best<(2 if iq>=.65 else 3) or best<float(total)*lerpf(.76,.55,iq) or defense_read_strength(pin,read.y)<.28:
		pin_forecast={}
	else:
		pin_forecast["read"]=read
	return pin_forecast

func save_scouting_coverage(side: int, hitter: int, attack: Vector3, read: Vector3, roles: Vector3i, pin_x: float, primary: int, neighbor: int, predicted := false) -> void:
	if scouting_coverage.get("flight",-1)==flight_number and scouting_coverage.get("primary",-2)==primary: return
	var markers: Array[Dictionary]=[]
	var cross := pin_cross_defender(side,roles.z,attack.x)
	for i in slots_for(side):
		var base := formation_home(i,true)
		var target := base
		var role := lineup_role(i)
		var front:=Formation.zone(role,setter_zones[side]) in [2,3,4]
		if i==roles.x: target=Vector3(pin_x,.04,3.42)
		elif i==roles.y and not predicted: target=Vector3(pin_x-signf(attack.x)*.68,.04,3.42)
		elif not front:
			if i==roles.z: target=pin_line_cover(target,attack.x)
			elif i==cross: target=pin_cross_cover(target,attack.x,false)
			target=shift_backcourt_cover(i,target,read,primary,roles.z,attack.x,neighbor)
		elif not predicted: target=pin_cross_cover(target,attack.x,true)
		var label: String = "L" if active_identities.get(i,-1)==6 else Formation.SHORT[role]
		markers.append({"base":base,"target":target,"label":label})
	scouting_coverage={"flight":flight_number,"side":side,"hitter":scouting_id(hitter),"primary":primary,
		"rotation":setter_zones[1-side],"predicted":predicted,"positions":markers}
	trace.write("scouting_coverage",match_clock,{"hitter":hitter,"side":side,"pass_area":scouting_pass_area(1-side),
		"predicted":predicted,"read":read,"pin_target":pin_x,"primary":primary})

func scored_lane_for_set(side:int,hitter:int,attack_x:float) -> Vector3:
	var rotation:=setter_zones[1-side]
	var route:=scouting_attack_route(hitter,shot_coverage_key(side,hitter,attack_x),rotation)
	var rows:=scouting.route_rows(scouting_id(hitter),rotation,route)
	var tendency:=scouting.route_coverage_read(rows,route)
	if tendency.y>=.24:
		var corner:=frames[side].to_local(frames[1-side].to_global(Vector3(tendency.x,.04,tendency.z)))
		return Vector3(corner.x,1.,corner.z)
	var total:=0
	var destination:=Vector2.ZERO
	for key:Vector3i in rows:
		if key.y!=route or key.z<=0: continue
		var row:Array=rows[key]
		var kills:=int(row[0])
		if kills<=0: continue
		total+=kills
		if randi_range(1,total)<=kills: destination=Vector2(row[5])/kills
	if total==0: return repeat_shot_read(side,hitter,attack_x)
	var local:=frames[side].to_local(frames[1-side].to_global(Vector3(destination.x,.04,destination.y)))
	return Vector3(local.x,1.,local.z)

var pin_defense_plans:Array[Dictionary]=[{},{}]

# Estimate lateral coverage at the net, without giving a planted jumper
# extra running steps. Allow space for a cross-court lane inside the pin.
static func useful_pin_help(pos:Vector3,speed:Vector3,pin_x:float,attack_x:float,eta:float,skill:float) -> bool:
	var step:=clampf(eta-.18,0.,.20)
	var projected:=pos+speed.slide(Vector3.UP).limit_length(4.7)*step
	var inside:=signf(attack_x)*(pin_x-projected.x)
	var span:=lerpf(1.32,1.68,clampf(skill/100.,0.,1.))
	return projected.z>=2.90 and inside>=-.35 and inside<=span and absf(attack_x-projected.x)<=span+.52

func defend_pin_set(side:int,attack_x:float,driver:Node3D,delta:float) -> void:
	if is_zero_approx(attack_x):
		attack_x=.001 if frames[side].to_local(players[expected_hitter].global_position).x>=0. else -.001
	var outward:=signf(attack_x)
	var frame:=frames[side]
	var plan:Dictionary=pin_defense_plans[side]
	if plan.get("flight",-1)!=flight_number or plan.get("hitter",-1)!=expected_hitter:
		var roles:=pin_coverage_roles(side,attack_x)
		if roles.x<0 or roles.y<0 or roles.z<0: return
		var attack:=frame.to_local(frames[1-side].to_global(driver.rally_set_target))
		attack.x=attack_x
		var read:=scored_lane_for_set(side,expected_hitter,attack_x)
		var tools:=pin_tool_adjustment(roles.x,expected_hitter,outward)
		var pin_x:=pin_coverage_x(attack,read,tools,roles.x)
		var primary:=back_row_cover_player(side,read,roles.z,attack_x)
		var neighbor:=adjacent_back_row(side,primary,roles.z,attack_x)
		var cross:=pin_cross_defender(side,roles.z,attack_x)
		var far:=-1
		var spots:={}
		for i in slots_for(side):
			if i in [roles.x,roles.y]: continue
			var home:=formation_home(i,true)
			var front:=Formation.zone(lineup_role(i),setter_zones[side]) in [2,3,4]
			if front: far=i
			if i==roles.z: home=pin_line_cover(home,attack_x)
			elif i==cross or front: home=pin_cross_cover(home,attack_x,front)
			if not front and read.y>0.:
				var anchor:=home
				home=shift_backcourt_cover(i,home,read,primary,roles.z,attack_x,neighbor)
				if i==primary:
					var radius:=Vector2(2.4,2.8)*defense_read_strength(i,read.y)
					home.x=clampf(read.x,maxf(-CourtDimensions.HALF_WIDTH+.15,anchor.x-radius.x),minf(CourtDimensions.HALF_WIDTH-.15,anchor.x+radius.x))
					home.z=clampf(read.z,maxf(Net.NET_Z-CourtDimensions.HALF_LENGTH+.15,anchor.z-radius.y),minf(Net.NET_Z-1.,anchor.z+radius.y))
					var step_limit:=DEFENSE_ADJUSTMENT_RADIUS*clampf(volleyball_iq(i),.10,1.)
					home=anchor.move_toward(home,step_limit)
			spots[i]=home
		plan={"flight":flight_number,"hitter":expected_hitter,"roles":roles,"attack":attack,"read":read,"tools":tools,"pin_x":pin_x,"far":far,"cross":cross,"spots":spots}
		pin_defense_plans[side]=plan
		save_scouting_coverage(side,expected_hitter,attack,read,roles,pin_x,primary,neighbor)
	var pin:int=plan.roles.x
	var middle:int=plan.roles.y
	var line:int=plan.roles.z
	var cross:int=plan.cross
	var far:int=plan.far
	var attack:Vector3=plan.attack
	var repeated:Vector3=plan.read
	var tools:float=plan.tools
	var pin_x:float=plan.pin_x
	defender_assignment[side]=pin
	var seal_strength:=block_seal_strength(tools)
	var middle_tools:=pin_tool_adjustment(middle,expected_hitter,outward) if not is_human(middle) else 0.
	var middle_seal:=block_seal_strength(middle_tools)*.80
	if side==0 and service_team==0 and first_ball_source=="serve" and not transition_possession[1] and called_block_tactic>0:
		var direction:=1. if called_block_tactic==1 else -1.
		var limit:=CourtDimensions.HALF_WIDTH-.35
		pin_x=clampf(pin_x+direction*outward*.42,-limit,limit)
	var eta:float=driver.pin_arrival-(driver.clock-driver.stage_start)
	if is_finite(driver.approach_expected_hit_at): eta=driver.approach_expected_hit_at-driver.clock+.045
	if is_finite(driver.swing_drive_started): eta=driver.swing_drive_started+driver.swing_drive_duration*.95-driver.clock+.045
	var trap:bool=manual and side==0 and manual.block_call in [manual.BlockCall.LEFT,manual.BlockCall.RIGHT]
	# The middle already closes against the human pin's shoulder. Use that
	# same seam for both helpers' plant checks once the pin is in position.
	var help_x:=attack_x
	if is_human(pin) and (eta<=.55 or blocks.has(pin)):
		var anchor:=players[pin].position
		if anchor.z>=2.90 and absf(anchor.x-attack_x)<=1.55 and outward*anchor.x>0.:
			pin_x=anchor.x
			help_x=anchor.x
	var third_x := pin_x-outward*1.36
	if far>=0 and not is_human(far) and not blocks.has(far):
		var closing_distance := Vector2(players[far].position.x-third_x,players[far].position.z-3.42).length()
		# Once closing, allow the plant to finish rather than switching to coverage mid-step.
		var committed:bool=triple_block_flight[side]==flight_number
		var window:=maxf(0.,eta-(.21 if committed else .28))
		if closing_distance<=(.58 if committed else .42)+window*4.4:
			triple_block_flight[side]=flight_number
		else:
			triple_block_flight[side]=-1
	var triple:bool=far>=0 and triple_block_flight[side]==flight_number
	if not is_human(middle) and not blocks.has(middle) and eta<=.38 and not plan.has("tip_cover"):
		var speed:Vector3=court_velocities.get(middle,Vector3.ZERO) if match_clock-movement_times.get(middle,-INF)<.06 else Vector3.ZERO
		var useful:=useful_pin_help(players[middle].position,speed,pin_x,help_x,eta,block_absorption_skill(middle))
		# Give a closing middle time to reach a late plant before peeling off for tips.
		if not useful and (eta<=.20 or absf(players[middle].position.x-pin_x)>1.75+maxf(0.,eta-.18)*6.8):
			plan.tip_cover=Vector3(pin_x-outward*1.25,PLAYER_GROUND_Y,Net.NET_Z-2.15)
	if plan.has("tip_cover"): triple=false
	for i in slots_for(side):
		if is_human(i) or blocks.has(i) or set_jumps[i].active: continue
		var target:=formation_home(i,true)
		var sight:=toward_incoming(i,players[i].global_position)
		if i==middle and plan.has("tip_cover"):
			move_cpu(i,frame.to_global(plan.tip_cover),delta,5.4,sight,false,false,12.5,false,0.,0.,0.,0.,true)
			continue
		if i==pin or i==middle or (triple and i==far):
			target=Vector3(pin_x,.04,3.42)
			if i==far:
				target.x=outward*minf(outward*third_x,outward*players[middle].position.x-.66)
			if i==middle:
				var inside:=minf(outward*pin_x,outward*players[pin].position.x)-.68
				target.x=clampf(outward*inside,-CourtDimensions.HALF_WIDTH+.35,CourtDimensions.HALF_WIDTH-.35)
			var rush:bool=(i==middle and absf(players[i].position.x-target.x)>.95 or i==far and absf(players[i].position.x-target.x)>.45) and eta>.24
			move_cpu(i,frame.to_global(target),delta,6.45 if i==middle else 7.6,sight,rush,rush,9.,rush,0.,0. if rush else 4.7)
			# Keep closing early. At the last plant a square block can still cover part of the lane.
			var block_width:=.68 if eta<=.24 else .38
			if i==pin and eta>=-.04 and eta<=.37 and (absf(players[i].position.x-target.x)<block_width or eta<=.26):
				start_block(i,eta+.025)
				if blocks.has(i):
					blocks[i].square_block=not trap or tools>0.
					blocks[i].seal_angle-=outward*deg_to_rad(6.*tools)
					blocks[i].edge_seal=seal_strength
					blocks[i].net_heading=0.
		else:
			var back_row := Formation.zone(lineup_role(i),setter_zones[side]) in [1,5,6]
			target=plan.spots[i]
			var facing:=GroundMovement.forward_sight(sight) if i==line else sight
			if back_row:
				# Open the stance to the incoming hitter during the retreat and hold the assignment.
				var toward_hitter := (attack-players[i].position).slide(Vector3.UP).normalized()
				facing=sight.slerp(toward_hitter,.70)
			var retreating: bool = (i==line or i==cross or i==far) and target.z<players[i].position.z-.08
			var cover_speed := 4.8+.45*defense_read_strength(i,repeated.y) if back_row else 4.8
			move_cpu(i,frame.to_global(target),delta,cover_speed,facing,false,false,12.5,false,0.,0.,0.,0.,retreating)

	var leader:RefCounted=blocks.get(pin)
	if triple and not blocks.has(far) and not is_human(far) and eta>=-.03 and eta<=.37:
		var gap := outward*(players[middle].position.x-players[far].position.x)
		if absf(players[far].position.x-third_x)<.56 and gap>=.40 and gap<=1.22 and players[far].position.z>=3.0:
			start_block(far,eta+.025)
			if blocks.has(far):
				var third:RefCounted=blocks[far]
				third.square_block=true
				if leader and leader.age<=Block.START and leader.drive_elapsed>=leader.drive_duration:
					third.age=leader.age
					third.tempo=leader.tempo
	if blocks.has(middle) or is_human(middle) or plan.has("tip_cover"): return
	if not useful_pin_help(players[middle].position,Vector3.ZERO,pin_x,help_x,eta,block_absorption_skill(middle)): return
	var seam:=outward*(players[pin].position.x-players[middle].position.x)
	if not leader or seam<.32 or seam>1.08 or leader.age>Block.START*.65:
		# Plant from the ground even after missing the double-block rendezvous.
		if eta<-.03 or eta>.29: return
		start_block(middle,eta+.035)
		if blocks.has(middle):
			var late:RefCounted=blocks[middle]
			late.square_block=true
			late.edge_seal=middle_seal
			var gap:=absf(players[middle].position.x-pin_x)
			if gap>.72 and gap<=1.65: late.late_quick_x=frame.to_global(Vector3(pin_x,0.,3.42)).x
		return
	var pushing:bool=leader.drive_elapsed<leader.drive_duration
	start_block(middle,INF,false,false,pushing)
	if not blocks.has(middle): return
	var follower:RefCounted=blocks[middle]
	follower.square_block=not trap or middle_tools>0.
	follower.edge_seal=middle_seal
	follower.seal_angle-=outward*deg_to_rad(4.*middle_tools)
	follower.net_heading=0.
	follower.tempo=leader.tempo
	follower.age=leader.age
	if pushing:
		follower.drive_duration=leader.drive_duration
		follower.drive_elapsed=leader.drive_elapsed

func defend_pipe(side:int,x:float,driver:Node3D,delta:float) -> void:
	var middle:=front_middle(side)
	defender_assignment[side]=middle
	var eta:float=driver.pin_arrival-(driver.clock-driver.stage_start)
	if is_finite(driver.approach_expected_hit_at): eta=driver.approach_expected_hit_at-driver.clock+.045
	if is_finite(driver.swing_drive_started): eta=driver.swing_drive_started+driver.swing_drive_duration*.95-driver.clock+.045
	var repeated := repeat_shot_read(side,expected_hitter,x)
	if not is_human(middle):
		var attack := frames[side].to_local(frames[1-side].to_global(driver.rally_set_target))
		x+=repeated_block_shift(middle,attack,repeated)
	var read_delay:float=players[middle].reaction_seconds()+.06
	var read_ready:=elapsed>=read_delay
	var middle_home:=formation_home(middle,true)
	var wing:=-1
	var wing_gap:=clampf(1.15+eta*5.,1.65,3.6)
	if read_ready:
		for i in slots_for(side):
			if i==middle or is_human(i): continue
			if blocks.has(i):
				wing=i
				break
			if owns_action(i) or elapsed<players[i].reaction_seconds()+.05: continue
			if Formation.zone(lineup_role(i),setter_zones[side]) not in [2,3,4]: continue
			var gap:=absf(players[i].position.x-x)
			if gap<wing_gap:
				wing_gap=gap
				wing=i
	var primary := back_row_cover_player(side,repeated)
	var neighbor := adjacent_back_row(side,primary,-1,x)
	for i in slots_for(side):
		if is_human(i) or owns_action(i): continue
		var home:=formation_home(i,true)
		var front:=Formation.zone(lineup_role(i),setter_zones[side]) in [2,3,4]
		var closing:bool=read_ready and (i==middle or i==wing)
		if closing:
			var flank:=signf(home.x-middle_home.x)
			home=Vector3(x+(0. if i==middle else .78*flank),.04,3.42)
			if i==wing:
				if flank>0.: home.x=maxf(home.x,players[middle].position.x+.68)
				else: home.x=minf(home.x,players[middle].position.x-.68)
		elif not front:
			home=shift_backcourt_cover(i,home,repeated,primary,-1,x,neighbor)
		move_cpu(i,frames[side].to_global(home),delta,6.6,toward_incoming(i,players[i].global_position),false,false,9.,false,0.,4.8)
		if closing and eta>=-.04 and eta<=.39 and absf(players[i].position.x-home.x)<.43:
			start_block(i,eta)
			if blocks.has(i): blocks[i].square_block=true

func react_to_dump() -> void:
	# Only the released flight can trigger this read. A fast tip may beat the wall.
	var side:=receiving_team
	if side==0 and manual and manual.block_call==manual.BlockCall.OFF: return
	var frame:=frames[side]
	var here:=frame.to_local(ball.global_position)
	var speed:float=(frame.global_basis.inverse()*velocity).z
	if speed>=-.1: return
	var eta:float=(Net.NET_Z-here.z)/speed
	if eta<.19 or eta>.39: return
	var cross_at:=frame.to_local(path_point(elapsed+eta))
	if cross_at.y>Net.NET_TOP+.72: return
	for i in slots_for(side):
		if blocks.has(i) or is_human(i) or owns_action(i) or recoveries.has(i): continue
		if Formation.zone(lineup_role(i),setter_zones[side]) not in [2,3,4]: continue
		if elapsed<players[i].reaction_seconds() or players[i].position.z<Net.NET_Z-1.55: continue
		if absf(players[i].position.x-cross_at.x)<.62: start_block(i,eta,true)

func position_defense(delta: float) -> void:
	if six_on_six() and flight_kind=="dump":
		react_to_dump()
		return
	if position_overpass(delta): return
	if flight_kind not in ["serve","pass","set","free"]: return
	var hitter_side := receiving_team
	var defense_side := 1-hitter_side
	var frame := frames[defense_side]
	var ordered:bool=manual!=null and defense_side==0 and manual.block_call!=manual.BlockCall.AUTO
	if six_on_six():
		var read_attack:=flight_kind=="set" or (flight_kind=="pass" and possession_team==hitter_side and touches==1)
		var block_off: bool = ordered and manual.block_call==manual.BlockCall.OFF
		if not read_attack or block_off:
			var floor_read := Vector3.ZERO
			if block_off and flight_kind=="set" and expected_hitter>=0:
				var threat_x := frame.to_local(frames[hitter_side].to_global(attackers[hitter_side].rally_set_target)).x
				floor_read=repeat_shot_read(defense_side,expected_hitter,threat_x)
			var primary := back_row_cover_player(defense_side,floor_read)
			for i in slots_for(defense_side):
				if is_human(i) or blocks.has(i) or set_jumps[i].active: continue
				var home := shift_backcourt_cover(i,formation_home(i,true),floor_read,primary)
				move_cpu(i,frame.to_global(home),delta,5.3,toward_incoming(i,players[i].global_position))
			return
	if ordered and manual.block_call==manual.BlockCall.OFF:
		defender_assignment[0]=-1
		for i in range(1,team_size):
			if blocks.has(i): continue
			var lane:=starting_lane(i)
			var depth:float=-1.9 if i<3 else .55
			move_cpu(i,frame.to_global(Vector3(lane*2.85,.04,depth)),delta,4.1,toward_incoming(i,ball.global_position))
		return
	var driver := attackers[hitter_side]
	var tracking_set := flight_kind == "set" and expected_hitter >= 0
	var middle_set:=six_on_six() and tracking_set and expected_hitter==front_middle(hitter_side)
	var threat := frames[hitter_side].to_global(driver.rally_set_target) if tracking_set else path_point(arrival(2.0))
	if six_on_six() and tracking_set and lineup_role(expected_hitter) in [1,4] and Formation.zone(lineup_role(expected_hitter),setter_zones[hitter_side]) in [1,5,6]:
		InteractionTrace.begin_work()
		defend_pipe(defense_side,frame.to_local(threat).x,driver,delta)
		InteractionTrace.end_work("defense_pipe")
		return
	var front_wing := six_on_six() and tracking_set and Formation.zone(lineup_role(expected_hitter),setter_zones[hitter_side]) in [2,3,4]
	if six_on_six() and tracking_set and not middle_set and (front_wing or absf(frame.to_local(threat).x)>=2.5):
		InteractionTrace.begin_work()
		defend_pin_set(defense_side,frame.to_local(threat).x,driver,delta)
		InteractionTrace.end_work("defense_pin")
		return
	var second_ball := flight_kind == "pass" and possession_team == hitter_side and touches == 1
	var second_ball_eta := INF
	var quick_setter_eta := INF
	var quick_pass_point := Vector3.INF
	var forecast := {}
	if second_ball:
		var setter := setter_for_pass(last_player)
		var attack_frame := frames[hitter_side]
		var setter_approaching: bool = driver.enabled and driver.setter == players[setter] and (driver.approach_jump_queued or driver.jump.active)
		var jump_setting: bool = set_jumps[setter].active
		var contact_time := arrival(hand_contact_height(2)) if jump_setting else arrival(driver.set_contact_height())
		var contact := path_point(contact_time)
		var contact_depth := attack_frame.to_local(contact).z
		if six_on_six() and not ordered and not setter_approaching:
			forecast=forecast_pin(defense_side,Scouting.pass_zone(attack_frame.to_local(contact)))
			if setter_can_run_middle[hitter_side]:
				var quick_release := next_touch_cue if is_finite(next_touch_cue) else contact_time
				# A manual setter can cushion the pass after entering reach.
				# Read the descending ball at hand height, not the first reach cue.
				if is_human(setter) and not is_finite(next_touch_cue):
					quick_release=arrival(2.4 if jump_setting else players[setter].height_cm*.0108)+.04
				quick_setter_eta=quick_release-elapsed
				quick_pass_point=attack_frame.to_local(path_point(quick_release))
		if setter_approaching:
			threat = attack_frame.to_global(driver.rally_set_target)
			second_ball_eta = contact_time-elapsed
			if is_finite(driver.approach_expected_hit_at):
				second_ball_eta = driver.approach_expected_hit_at-driver.clock
		elif jump_setting and not six_on_six() and contact_depth >= 2.55 and contact_depth <= Net.NET_Z:
			threat = contact
			second_ball_eta = contact_time-elapsed
		elif six_on_six():
			# Before release the wall can see the pass, the setter and a quick approach.
			# It cannot see the setter's chosen pin.
			threat=frame.to_global(formation_home(front_middle(defense_side),true))
		else:
			var hitter_x := players[hitter_for_set(setter)].position.x
			if not is_human(setter):
				hitter_x = move_toward(hitter_x,set_pin_for(setter).x,0.65)
			threat = attack_frame.to_global(Vector3(hitter_x,0.04,3.20))
	# A real approach cues the middle's feet before release, even if the setter
	# eventually goes to a pin. Keep the jump decision tied to the actual set.
	var shadow_middle:=-1
	var shadow_x:=0.
	var quick_commit_eta:=INF
	var quick_commit_x:=INF
	var release_pin:=-1
	var wide_base:=0.
	if second_ball and six_on_six() and not ordered:
		var runner:=front_middle(hitter_side)
		var defender:=front_middle(defense_side)
		var row:=rotation_row(hitter_side,setter_zones[hitter_side])
		var heat:=middle_heat[hitter_side]
		var skill:=clampf(block_absorption_skill(defender)/100.,0.,1.)
		var hot:=heat>=(2 if skill>=.55 else 3)
		var anticipate_middle:=middle_commit_read(row) and heat>0
		if not is_human(defender) and row.total>=3:
			for lane in ["left","right"]:
				var count:=int(row.sets.get(lane,0))
				if count*3>=int(row.total)*2:
					shadow_middle=defender
					shadow_x=move_toward(formation_home(defender,true).x,float(row.pin_x[lane])/count,.85)
					break
		# A tight 51 often has less than the old 1.82 m separation, or a
		# grounded runner. Read his visible approach and previous contact lane.
		if hot and not is_human(defender) and not recoveries.has(runner) and quick_pass_point.is_finite() and absf(quick_pass_point.z-Net.NET_Z)<=MIDDLE_SET_DEPTH:
			var shown:=frame.to_local(players[runner].global_position)
			var learned:=last_middle_x[hitter_side]
			var rise:=set_jumps[runner]
			var airborne:bool=rise.active and rise.elapsed>=rise.load_duration()
			# Follow the striking shoulder through the runner's visible carry.
			# Court axes are reversed across the net.
			if airborne:
				var projected:Vector3=players[runner].position+rise.projected_air_carry(clampf(quick_setter_eta+.16,0.,.45))
				shown=frame.to_local(frames[hitter_side].to_global(projected))
				var reach:=float(players[runner].attributes.wingspan_in)*.0254
				shown.x+=reach*.265*(-1. if players[runner].mirror_animation else 1.)
			if shown.z<=Net.NET_Z+2.65 and absf(shown.x-learned)<1.85:
				shadow_middle=defender
				shadow_x=lerpf(learned,shown.x,lerpf(.65,1.,skill) if airborne else .22)
				quick_read_flight[defense_side]=flight_number
				var early:=lerpf(.12,.20,skill)
				if quick_setter_eta>=-.035 and quick_setter_eta<=early and (airborne or heat>=4 or (rallies+defender)%3!=0):
					quick_commit_x=shadow_x
					# A first-tempo runner is already rising at release. Time
					# the press to the near shoulder rather than a high set.
					quick_commit_eta=quick_setter_eta+clampf(.135+.022*absf(shown.x+quick_pass_point.x),.15,.30)
		var approach:=set_jumps[runner]
		if not hot and anticipate_middle and not is_human(defender) and approach.active and quick_actor[hitter_side]==runner and approach.elapsed>=players[defender].reaction_seconds():
			shadow_middle=defender
			var shown:=frame.to_local(players[runner].global_position).x
			var base_x:=formation_home(defender,true).x
			var shade:=minf(1.25,.20+.50*scored_31[hitter_side]) if absf(shown-base_x)>.60 else .55
			shadow_x=move_toward(base_x,shown,shade)
			if absf(shown-base_x)>.60:
				for i in slots_for(defense_side):
					if Formation.zone(lineup_role(i),setter_zones[defense_side]) not in [2,3,4]: continue
					var home_x:=formation_home(i,true).x
					if (home_x-base_x)*(shown-base_x)<0.:
						release_pin=i
						wide_base=move_toward(home_x,signf(home_x-base_x)*3.55,.95)
						break
			quick_read_flight[defense_side]=flight_number
			var runner_age:float=approach.elapsed-approach.load_duration()
			if quick_setter_eta>=-.035 and quick_setter_eta<=.32 and runner_age>=-.16 and runner_age<=.22 and quick_pass_point.z>=Net.NET_Z-MIDDLE_SET_DEPTH and quick_pass_point.z<Net.NET_Z-.12:
				var separation:float=(players[runner].position-quick_pass_point).slide(Vector3.UP).length()
				if separation>=MIDDLE_RUNWAY_DISTANCE-.18 and separation<=3.0:
					var crossing:=clampf(separation/MAX_QUICK_SET_SPEED,.22,.39)
					quick_commit_eta=quick_setter_eta+crossing
					var target:Vector3=players[runner].position+approach.projected_air_carry(quick_commit_eta)
					quick_commit_x=frame.to_local(frames[hitter_side].to_global(target)).x
	var x := frame.to_local(threat).x
	var first := first_on(defense_side)
	var near: int = defender_assignment[defense_side]
	if defense_side == 0 and not spectator:
		near = 0 if player_blocks else 1
		if ordered and manual.block_call==manual.BlockCall.COMMIT: near=manual.middle_for_call()
		elif ordered and team_size>=3:
			var wall:=frame.to_global(Vector3(x,.04,3.42))
			near=nearest_on_team(0,wall,0)
	elif near < 0:
		near = first if absf(players[first].position.x-x) < absf(players[first+1].position.x-x) else first+1
		if count_for(defense_side) >= 3:
			near = nearest_on_team(defense_side,frame.to_global(Vector3(x,0.04,3.42)))
	if six_on_six() and second_ball and not ordered:
		# Read from the assigned front-row lane until the setter actually releases.
		var nearest_lane:=INF
		for candidate in slots_for(defense_side):
			if Formation.zone(lineup_role(candidate),setter_zones[defense_side]) not in [2,3,4]: continue
			var lane_gap:=absf(formation_home(candidate,true).x-x)
			if lane_gap<nearest_lane:
				near=candidate
				nearest_lane=lane_gap
	if middle_set:
		near=front_middle(defense_side)
	elif shadow_middle>=0 and (is_finite(quick_commit_eta) or quick_read_flight[defense_side]==flight_number):
		near=shadow_middle
	if six_on_six() and Formation.zone(lineup_role(near),setter_zones[defense_side]) not in [2,3,4]:
		var best:=INF
		for i in range(first,first+6):
			if Formation.zone(lineup_role(i),setter_zones[defense_side]) not in [2,3,4]: continue
			var gap:=players[i].position.distance_to(Vector3(x,.04,3.42))
			if gap<best:
				best=gap
				near=i
	defender_assignment[defense_side] = near
	var depth := -2.15
	var cover := -x*0.48
	var deep := partner_of(near)
	if count_for(defense_side) >= 3:
		deep = deep_defenders[defense_side]
		if deep < 0 or deep == near:
			deep = nearest_on_team(defense_side,frame.to_global(Vector3(cover,0.04,depth)),near)
			deep_defenders[defense_side] = deep
			support_lanes[defense_side] = 3.6 if cover < 0.0 else -3.6
	var remaining := INF
	var repeated := Vector3.ZERO
	if tracking_set:
		var attack := frame.to_local(threat)
		repeated = repeat_shot_read(defense_side,expected_hitter,attack.x)
		var line_goal := Vector3(attack.x,0.0,depth)
		var cross_goal := Vector3(clampf(-attack.x*0.80,-3.7,3.7),0.0,depth)
		var sideline := signf(attack.x) if absf(attack.x) > 0.20 else (1.0 if players[near].position.x >= 0.0 else -1.0)
		var line_x := clampf(lane_at_depth(attack,line_goal,3.42)+sideline*0.25,-CourtDimensions.HALF_WIDTH+.35,CourtDimensions.HALF_WIDTH-.35)
		var cross_x := lerpf(lane_at_depth(attack,cross_goal,3.42),attack.x,0.44)
		var emergency_line: bool = six_on_six() and absf(attack.x)>2.25 and last_player>=0 \
			and (lineup_role(last_player)!=0 or active_identities.get(last_player,-1)==6)
		if block_lane_flight[defense_side] != flight_number:
			var line_cost := absf(players[near].position.x-line_x)+0.35*absf(players[deep].position.x-cross_goal.x)
			var cross_cost := absf(players[near].position.x-cross_x)+0.35*absf(players[deep].position.x-line_goal.x)
			var prefer_line: bool = (block_calls[defense_side]+defense_side)%3 == 0
			if not is_human(near):
				var lane := cpu_policy.choose(defense_side,"block lane",[0,-1,1],0)
				if lane != 0: prefer_line = lane > 0
				if defense_read_strength(near,repeated.y)>=.45:
					prefer_line = absf(repeated.x-line_goal.x) < absf(repeated.x-cross_goal.x)
			if emergency_line: prefer_line=true
			var preferred_cost := line_cost if prefer_line else cross_cost
			var alternate_cost := cross_cost if prefer_line else line_cost
			block_line[defense_side] = prefer_line if preferred_cost <= alternate_cost+(2.45 if emergency_line else 1.8) else not prefer_line
			block_calls[defense_side] += 1
			block_lane_flight[defense_side] = flight_number
		var shoulder_call:bool=ordered and manual.block_call in [manual.BlockCall.LEFT,manual.BlockCall.RIGHT]
		if shoulder_call: block_line[defense_side]=manual.called_line(attack.x)
		var take_line: bool = block_line[defense_side]
		if is_human(near):
			take_line = absf(players[near].position.x-line_x) <= absf(players[near].position.x-cross_x)
		x = line_x if take_line else cross_x
		if shoulder_call and absf(attack.x)<.55: x=attack.x+(.32 if manual.block_call==manual.BlockCall.LEFT else -.32)
		if not is_human(near) and not shoulder_call:
			var pattern: RefCounted=players[near].block_read(players[expected_hitter])
			if not pattern.history.is_empty():
				var shade: float = pattern.shade(attack.z-Net.NET_Z,driver.approach_expected_hit_at-driver.clock)
				x+=clampf(attack.x+shade-x,-1.55,1.55)*defense_read_strength(near,lerpf(.45,1.,pattern.confidence))
		if emergency_line and take_line and not shoulder_call:
			x=sideline*maxf(sideline*x,sideline*line_x-.22)
		cover = cross_goal.x if take_line else line_goal.x
		if not six_on_six() and not is_human(deep):
			cover = learned_cover(defense_side,attack.x,cover,deep)
			if repeated.y > 0.0:
				var intercept := attack.lerp(Vector3(repeated.x,0.0,repeated.z),0.80)
				var strength := defense_read_strength(deep,repeated.y)*.82
				cover = lerpf(cover,intercept.x,strength)
				depth = lerpf(depth,clampf(intercept.z,-3.85,1.10),strength)
		var hit_at: float = driver.approach_expected_hit_at
		if not six_on_six(): update_air_attack_read(expected_hitter,near,driver,frame.to_global(Vector3(x,0.,Net.NET_Z)))
		if is_finite(driver.swing_drive_started):
			hit_at = driver.swing_drive_started+driver.swing_drive_duration*0.95
			var shot: Vector3 = frame.to_local(frames[hitter_side].to_global(driver.swing_aim))
			var crossing := lane_at_depth(attack,shot,3.42)
			if not is_human(near) and not shoulder_call:
				x += clampf(crossing-x,-0.60,0.60)*0.60
		if attack_aim_flight == flight_number or is_finite(driver.swing_drive_started):
			var read := frame.to_local(frames[hitter_side].to_global(driver.swing_aim))
			var front_limit := 0.25 if is_finite(driver.swing_drive_started) else -1.30
			var read_depth := clampf(lerpf(attack.z,read.z,0.72),-3.25,front_limit)
			var read_x := lane_at_depth(attack,read,read_depth)
			cover += clampf(read_x-cover,-2.30,2.30)
			depth = lerpf(depth,read_depth,0.72)
		if is_finite(hit_at): remaining = hit_at-driver.clock+0.045
		elif six_on_six(): remaining=driver.pin_arrival-(driver.clock-driver.stage_start)
		var wall := Vector3(x,0.04,3.42)
		if is_human(near) and players[near].position.z > 2.7: wall = players[near].position
		var shadow := lane_at_depth(attack,wall,depth)
		if absf(cover-shadow) < 0.88:
			if defense_read_strength(deep,repeated.y)>=.45:
				var preferred_side := -1.0 if repeated.x < shadow else 1.0
				cover = shadow+preferred_side*0.90
				if absf(cover) > 4.05: cover = shadow-preferred_side*0.90
			else:
				cover = dig_cover_x(frame,threat,frame.to_global(wall),depth,players[deep].position.x)
	if six_on_six() and tracking_set and triple_block_flight[defense_side]==flight_number:
		var attack:=frame.to_local(threat)
		var shadow:=lane_at_depth(attack,Vector3(x-signf(x)*.68,.04,3.42),depth)
		var cross_sign:float=-signf(attack.x) if absf(attack.x)>.4 else signf(cover)
		if is_zero_approx(cross_sign): cross_sign=1.
		cover=cross_sign*(CourtDimensions.HALF_WIDTH-.35)
		if absf(cover-shadow)<.90:
			cover=clampf(shadow-cross_sign*.95,-CourtDimensions.HALF_WIDTH+.35,CourtDimensions.HALF_WIDTH-.35)
	var commit:bool=ordered and manual.block_call==manual.BlockCall.COMMIT
	if commit and second_ball:
		var setter:=setter_for_pass(last_player)
		var middle:=hitter_for_set(setter)
		var lane:=set_pin_for(setter)
		var pass_meet:=frames[hitter_side].to_local(path_point(arrival(hand_contact_height(1))))
		if middle>=0 and absf(lane.x)<1.8 and pass_meet.z>1.0 and (players[middle].position-lane).slide(Vector3.UP).length()<3.6:
			x=frame.to_local(frames[hitter_side].to_global(lane)).x
			var eta:=arrival(hand_contact_height(1))-elapsed
			if eta>=-.05 and eta<=.29 and absf(players[near].position.x-x)<.9 and manual.committed_flight!=flight_number:
				start_block(near,maxf(.18,eta+.19))
				if blocks.has(near): manual.committed_flight=flight_number
	pocket_x[defense_side] = cover
	var read_quick:=middle_set and (quick_read_flight[defense_side]==flight_number-1 or remaining<=.30)
	var pre_pin := -1
	var pre_markers: Array = []
	if not forecast.is_empty():
		var attack: Vector3=forecast.attack
		var read: Vector3=forecast.read
		var roles := pin_coverage_roles(defense_side,attack.x)
		if roles.x>=0 and roles.x!=shadow_middle:
			pre_pin=roles.x
			var primary := back_row_cover_player(defense_side,read,roles.z,attack.x)
			var neighbor := adjacent_back_row(defense_side,primary,roles.z,attack.x)
			save_scouting_coverage(defense_side,forecast.hitter,attack,read,roles,pin_coverage_x(attack,read,0.,pre_pin),primary,neighbor,true)
			pre_markers=scouting_coverage.get("positions",[])
	if not is_human(near) and not blocks.has(near) and (not tracking_set or read_quick or elapsed>=players[near].reaction_seconds()):
		if near==shadow_middle: x=quick_commit_x if is_finite(quick_commit_x) else shadow_x
		if near==release_pin and not cpu_second_spike: x=wide_base
		if middle_set:
			var attack := frame.to_local(threat)
			x=attack.x if ordered else attack.x+repeated_block_shift(near,attack,repeated)
		if not pre_markers.is_empty() and near==pre_pin: x=pre_markers[near-first].target.x
		var target := frame.to_global(Vector3(clampf(x,-CourtDimensions.HALF_WIDTH+.35,CourtDimensions.HALF_WIDTH-.35),0.04,3.42))
		move_cpu(near,target,delta,8.6 if tracking_set else 7.6,Vector3.INF,true)
		var attack_ready := remaining >= -0.04 and remaining <= (.57 if commit and absf(frame.to_local(threat).x)<1.8 else .41)
		var dump_ready := (shadow_middle<0 or cpu_second_spike) and near!=shadow_middle and near!=pre_pin and second_ball_eta >= -0.06 and second_ball_eta <= 0.30
		var lane_gap:=absf(players[near].position.x-clampf(x,-CourtDimensions.HALF_WIDTH+.35,CourtDimensions.HALF_WIDTH-.35))
		var late_quick:=middle_set and remaining<=.36
		var pre_quick := near==shadow_middle and quick_commit_eta<=.72 and lane_gap<.82
		if pre_quick:
			start_block(near,quick_commit_eta)
			if blocks.has(near):
				blocks[near].square_block=true
				trace.write("middle_quick_block",match_clock,{"blocker":near,"setter_eta":quick_setter_eta,"attack_eta":quick_commit_eta,"lane_gap":lane_gap})
		elif (lane_gap<.62 or late_quick) and (attack_ready or dump_ready):
			var timing := remaining if attack_ready else second_ball_eta+0.035
			start_block(near,timing,dump_ready)
			if middle_set and blocks.has(near):
				blocks[near].square_block=true
				if late_quick and lane_gap>.70: blocks[near].late_quick_x=target.x
	if six_on_six():
		var primary := back_row_cover_player(defense_side,repeated)
		var neighbor := adjacent_back_row(defense_side,primary,-1,0.)
		var middle:=front_middle(defense_side)
		var quick_lane:=shadow_x if shadow_middle==middle else INF
		if middle_set:
			quick_lane=frame.to_local(threat).x
		for i in range(first,first+6):
			if i==near or is_human(i) or blocks.has(i) or set_jumps[i].active: continue
			var home:=formation_home(i,true)
			# The back row never participates in front-row pinch, seam or jump checks.
			if Formation.zone(lineup_role(i),setter_zones[defense_side]) in [1,5,6]:
				if i==deep and tracking_set: home=home.move_toward(Vector3(cover,.04,depth),.9)
				if not pre_markers.is_empty(): home=pre_markers[i-first].target
				home=shift_backcourt_cover(i,home,repeated,primary,-1,0.,neighbor)
				move_cpu(i,frame.to_global(home),delta,5.3,coverage_facing(i))
				continue
			if i==release_pin: home.x=wide_base
			if i==shadow_middle: home.x=shadow_x
			if i==deep and tracking_set:
				home=home.move_toward(Vector3(cover,.04,depth),.9)
			var flank:=0.
			var shoulder_x:=0.
			if is_finite(quick_lane) and i!=middle:
				# Stay on the outside shoulder as the middle tracks and lands from a quick.
				flank=signf(formation_home(i,true).x-formation_home(middle,true).x)
				if is_zero_approx(flank): flank=signf(players[i].position.x-quick_lane)
				shoulder_x=flank*(maxf(flank*quick_lane,flank*players[middle].position.x)+.68)
				if not is_zero_approx(flank): home.x=clampf(flank*maxf(flank*home.x,flank*shoulder_x),-CourtDimensions.HALF_WIDTH+.35,CourtDimensions.HALF_WIDTH-.35)
			# The near pin can pinch on a repeated quick before release.
			# Only double a visible quick when the middle has committed.
			var help_side:=1. if quick_lane>=formation_home(middle,true).x else -1.
			var pinch:=flank==help_side and not ordered and middle_heat[hitter_side]>=2 and (middle_set or is_finite(quick_setter_eta))
			if pinch and second_ball:
				home.x=shoulder_x+.16*flank
				home.z=3.42
			var close_quick:=flank!=0. and tracking_set and (pinch or flank*(quick_lane-formation_home(middle,true).x)>.50)
			if close_quick:
				home.x=shoulder_x
				home.z=3.42
			elif middle_set and flank!=0.:
				home.z=minf(home.z,2.10)
			if not pre_markers.is_empty() and i==pre_pin:
				home=pre_markers[i-first].target
			move_cpu(i,frame.to_global(home),delta,5.3,toward_incoming(i,players[i].global_position),false,false,12.5,false,0.,4.7 if flank!=0. else 0.,flank,shoulder_x)
			var seam_gap:=absf(players[i].position.x-(quick_lane+flank*.68))
			if pinch and second_ball and middle_heat[hitter_side]>=4 and quick_commit_eta<=.39 and blocks.has(middle) and blocks[middle].committed_to_hitter and seam_gap<.50:
				start_block(i,quick_commit_eta)
				if blocks.has(i):
					blocks[i].square_block=true
					blocks[i].committed_to_hitter=true
					quick_block_flight[i]=flight_number
			elif close_quick and remaining>=-.03 and remaining<=.39 and seam_gap<.62:
				start_block(i,remaining)
				if blocks.has(i):
					blocks[i].square_block=true
					if seam_gap>=.57 and absf(players[i].global_position.x-threat.x)>.75: blocks[i].late_quick_x=threat.x
		return
	if not is_human(deep) and not blocks.has(deep) and not set_jumps[deep].active:
		var limit:=CourtDimensions.HALF_WIDTH-.35 if triple_block_flight[defense_side]==flight_number else 4.05
		move_cpu(deep,frame.to_global(Vector3(clampf(cover,-limit,limit),0.04,depth)),delta)
	if count_for(defense_side) >= 3:
		var support := nearest_on_team(defense_side,frame.to_global(Vector3.ZERO),near,deep)
		if not is_human(support) and not blocks.has(support) and not set_jumps[support].active:
			var opposite := lerpf(cover,support_lanes[defense_side],0.78)
			move_cpu(support,frame.to_global(Vector3(opposite,0.04,depth+1.05)),delta)

var final_pin_read:=-1

func update_air_attack_read(hitter: int, blocker: int, driver: Node3D, block_goal: Vector3) -> void:
	if is_human(hitter) or not driver.jump.active or driver.off_net_shovel: return
	if is_finite(driver.swing_drive_started): return
	var air_age:float=driver.jump.elapsed-driver.jump.load_duration()
	if air_age<=(.075 if driver.deferred_shot_read else .018): return
	var seconds_to_contact:float=driver.pin_arrival-(driver.clock-driver.stage_start)
	if seconds_to_contact<.18 or (driver.deferred_shot_read and seconds_to_contact>(.31 if driver.inherited_quick_jump else .39)): return
	var first_read := attack_aim_flight != flight_number
	if not first_read:
		# One last visual read before swing commitment. Use the current block,
		# never its future destination or a post-contact reversal.
		if final_pin_read==flight_number or not six_on_six() or attack_route_for(hitter)!="right": return
		if seconds_to_contact>.255 or match_clock-attack_aim_read_at<.055 or reads_play_incorrectly(hitter,false): return
		final_pin_read=flight_number
		block_goal=players[blocker].global_position if blocker>=0 else Vector3.INF
	var frame := frames[team(hitter)]
	var wall := frame.to_local(players[blocker].global_position) if blocker>=0 else Vector3.INF
	if blocks.has(blocker) and blocks[blocker].hands.size() == 2:
		var hands: Array = blocks[blocker].hands
		wall.x = frame.to_local((hands[0]+hands[1])*0.5).x
	if wall.z > Net.NET_Z+1.60:
		wall = Vector3.INF
	else:
		wall.z = clampf(wall.z-0.36,Net.NET_Z+0.10,Net.NET_Z+0.55)
	var contact: Vector3 = driver.approach_intercept if driver.approach_intercept.is_finite() else driver.rally_set_target
	if contact.y < Net.NET_TOP: contact.y = driver.set_contact_height()
	var preferred:=choose_shot(hitter,contact,wall,driver.swing_aim)
	var pace:=preload("res://scripts/swing_speed.gd").kmh(players[hitter])*poise_multiplier(hitter)/3.6
	var block_x := frame.to_local(block_goal).x if block_goal.is_finite() else INF
	var plan:=choose_contact_attack(hitter,contact,preferred,Vector3.BACK*pace,8.,false,blocker,block_x)
	driver.swing_aim=plan.get("target",preferred)
	driver.align_attack_contact(contact)
	driver.rally_shot="roll" if plan.get("type","")=="Roll shot" else "spike"
	driver.shot_plan=plan.get("type","Drive")
	attack_aim_flight = flight_number
	attack_aim_read_at = match_clock
	trace.write("airborne_attack_read",match_clock,{"hitter":hitter,"air_age":air_age,"contact_eta":seconds_to_contact,"plan":driver.shot_plan})

func read_six_attack_in_air() -> void:
	if not six_on_six() or flight_kind!="set" or expected_hitter<0: return
	var defense := 1-team(expected_hitter)
	if not attackers[1-defense].deferred_shot_read: return
	var blocker:int=defender_assignment[defense]
	var goal := players[blocker].global_position if blocker>=0 else Vector3.INF
	update_air_attack_read(expected_hitter,blocker,attackers[1-defense],goal)

func lane_at_depth(from: Vector3, to: Vector3, depth: float) -> float:
	var span := to.z-from.z
	if absf(span) < 0.02: return to.x
	return lerpf(from.x,to.x,(depth-from.z)/span)

func update_action_labels() -> void:
	for index in players.size():
		var cpu_focus:=key_labels[index].text=="LT" and not is_human(index)
		key_labels[index].visible = (cpu_focus or (not exhibition and (not spectator or drill_pass_target.is_finite()))) and players[index].visible and match_clock < key_until[index]
		if key_labels[index].visible: key_labels[index].global_position=players[index].global_position+Vector3.UP*(2.43 if is_human(index) else 2.18)
		var animation: String = recoveries.get(index,{}).get("animation",receive_animation_labels.get(index,""))
		animation_labels[index].text = animation
		animation_labels[index].visible = (not exhibition) and (not spectator or drill_pass_target.is_finite()) and players[index].visible and not animation.is_empty()
		if animation_labels[index].visible: animation_labels[index].global_position=players[index].global_position+Vector3.UP*(2.75 if is_human(index) else 2.50)

func update_flight_guide() -> void:
	flight_guide.visible=manual!=null and phase==Phase.LIVE and not replay.active and (flight_kind=="serve" or (flight_kind=="set" and expected_hitter==0) or (flight_kind=="pass" and show_pass_trajectory))
	if not flight_guide.visible or displayed_flight==flight_number: return
	var mesh:=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,trajectory_style)
	for i in 65: mesh.surface_add_vertex(path_point(flight_end()*i/64.))
	mesh.surface_end()
	flight_guide.mesh=mesh
	displayed_flight=flight_number

func update_player_guide() -> void:
	update_flight_guide()
	player_label.visible = not spectator and not exhibition
	if player_label.visible: player_label.global_position = human.global_position+Vector3.UP*2.17
	update_action_labels()
	trajectory_node.hide()
	aim_ring.hide()
	if not spectator and phase==Phase.LIVE and manual and manual.show_arc and manual.context()=="set" and manual.lane>=0:
		manual.draw_set_arc()

func hand_over_overpass(side: int) -> void:
	var driver := attackers[team(last_player)]
	if driver.enabled and driver.stage == driver.Stage.SET: driver.stage = driver.Stage.MISS
	expected_hitter = -1
	receiving_team = side
	flight_kind = "free"
	stroke = "Overpass"
	overpass_flight = flight_number
	reset_receives()

func begin_ball_bounce() -> void:
	bounce_origin = path_point(flight_end())
	bounce_origin.y = Flight.FLOOR
	var before_impact := path_point(maxf(0.0,flight_end()-0.015))
	var impact_velocity := (bounce_origin-before_impact)/0.015
	play_floor_impact(impact_velocity.length())
	ball_spin*=.88
	bounce_velocity = impact_velocity.slide(Vector3.UP)*0.37
	bounce_velocity.y = maxf(absf(impact_velocity.y)*0.64,2.10)*sqrt(1.25)
	bounce_end = Flight.landing_time(bounce_origin,bounce_velocity)

func play_floor_impact(speed: float) -> void:
	var strength := smoothstep(2.0,16.0,speed)
	play_ball_impact(&"floor",lerpf(-8.0,1.5,strength))

func check_gym_wall(start:Vector3,finish:Vector3,seconds:float) -> bool:
	if not gym_wall_contacts or seconds<=.0001: return false
	if absf(finish.x)<11.35 and finish.z>-15.5 and finish.z<19.0: return false
	var travel := finish-start
	var hit := wall_contacts.sweep(self,wall_contacts.ball_shape,start,travel,wall_contacts.GYM_WALL)
	if hit.is_empty(): return false
	var normal:Vector3=hit.normal
	var impact := travel/seconds
	if impact.dot(normal)>=-.1: return false
	ball.global_position=start+travel*float(hit.fraction)+normal*.008
	if phase==Phase.LIVE: award(1-team(last_player),"Out")
	if not wall_rebound: wall_floor_pending=bounce_end<=0.
	wall_rebound=true
	dead_flight_from=INF
	wall_rebound_velocity=impact.bounce(normal)*.55
	wall_rebound_until=maxf(wall_rebound_until,dead_age+.45)
	play_ball_impact(&"wall",linear_to_db(clampf(-impact.dot(normal)/15.,.12,1.)))
	trace.write("wall_impact",match_clock,{"position":ball.global_position,"speed":-impact.dot(normal),"normal":normal})
	return true

func advance_wall_rebound(delta:float) -> void:
	var start := ball.global_position
	wall_rebound_velocity+=Vector3.DOWN*Flight.GRAVITY*delta
	var target := start+wall_rebound_velocity*delta
	if check_gym_wall(start,target,delta): return
	if target.y<=Flight.FLOOR:
		target.y=Flight.FLOOR
		if wall_floor_pending: play_floor_impact(wall_rebound_velocity.length())
		wall_floor_pending=false
		wall_rebound_velocity=wall_rebound_velocity.slide(Vector3.UP)*.70+Vector3.UP*maxf(0.,-wall_rebound_velocity.y*.48-.3)
	ball.global_position=target

# A penetrating hand can deflect the ball back toward its own court.
func block_returns_behind_net(index:int) -> bool:
	if not last_was_block or flight_kind!="block" or index<0: return false
	var frame := frames[team(index)]
	return frame.to_local(origin).z>Net.NET_Z and velocity.dot(frame.global_basis.z)<0.

func check_floor(previous: float) -> void:
	if held_ball: return
	if not crossed_net and net_hit.is_empty():
		var before := path_point(previous)
		var after := path_point(minf(elapsed,flight_end()))
		if (before.z-Net.NET_Z)*(after.z-Net.NET_Z) < 0.0:
			crossed_net = true
			var crossing := before.lerp(after,inverse_lerp(before.z,after.z,Net.NET_Z))
			if absf(crossing.x) > CourtDimensions.HALF_WIDTH:
				award(1-team(last_player),"Outside the antenna")
				return
			if crossing.y < Net.NET_TOP and not block_returns_behind_net(last_player):
				award(1-team(last_player),"Under the net")
				return
			if flight_kind in ["pass","set"]:
				hand_over_overpass(1-team(last_player))
				trace.write("overpass",match_clock,{"crossing":crossing,"receiver":receiving_team})
	if elapsed < flight_end(): return
	begin_ball_bounce()
	var point := bounce_origin
	var in_bounds := CourtDimensions.contains(point,CourtDimensions.LINE_MARGIN)
	court_boundary.flash(point,in_bounds)
	var line_clearance:=minf(CourtDimensions.HALF_WIDTH-absf(point.x),CourtDimensions.HALF_LENGTH-absf(point.z-Net.NET_Z))+CourtDimensions.LINE_MARGIN
	if absf(line_clearance)<.3: trace.write("close_line_call",match_clock,{"landing":point,"inside_cm":snappedf(line_clearance*100.,.1),"in":in_bounds})
	if in_bounds:
		var court_side := 0 if point.z < Net.NET_Z else 1
		var reason := "Into the net" if not net_hit.is_empty() and not net_hit.rollover else "Ball down"
		if last_was_block and last_player>=0 and court_side!=team(last_player):
			reason="Ball down"
		if reason=="Ball down" and flight_kind=="serve" and court_side!=service_team:
			serve_coverage[court_side].beaten(frames[court_side].to_local(point))
			if six_on_six() and last_player>=0:
				scouting.record_serve(scouting_id(last_player),frames[service_team].to_local(point),true)
		if not six_on_six() and reason == "Ball down" and flight_kind == "spike" and last_player >= 0 and court_side != team(last_player):
			record_uncovered_shot(court_side,point)
		award(1-court_side,reason)
	else:
		var opponent_half := (point.z>Net.NET_Z)==(team(last_player)==0)
		var wide := absf(point.x)>CourtDimensions.HALF_WIDTH+CourtDimensions.LINE_MARGIN and absf(point.z-Net.NET_Z)<=CourtDimensions.HALF_LENGTH+CourtDimensions.LINE_MARGIN
		if soft_middle_flight and not last_was_block and flight_kind=="spike" and attack_alert_flight!=flight_number and wide and opponent_half:
			attack_alert_flight=flight_number
			report_incident("soft_middle_wide","Soft middle attack wide",last_player,point,"soft_middle_wide_alert",{"wide_by_m":absf(point.x)-CourtDimensions.HALF_WIDTH})
		award(1-team(last_player),"Out")
	if last_point.get("reason","") in ["Out","Block out","Ball down"] and is_equal_approx(last_point.get("time",-1.),match_clock):
		last_point.line_landing=point
		last_point.line_clearance=line_clearance

func defense_contact_shapes() -> Array[Vector4]:
	if not defensive_ball() or cpu_choice<0: return []
	var shapes: Array[Vector4] = []
	if cpu_reception.owns_pose(players[cpu_choice]):
		shapes=cpu_reception.mapper.defense_shapes(players[cpu_choice],cpu_reception.motion)
	elif manual and manual.reception.owns_pose(human):
		shapes=manual.reception.mapper.defense_shapes(human,manual.reception.motion)
	else:
		shapes=platforms[cpu_choice].defense_shapes()
	if backup_digger>=0 and backup_reception.owns_pose(players[backup_digger]):
		shapes.append_array(backup_reception.mapper.defense_shapes(players[backup_digger],backup_reception.motion))
	return shapes

func spike_hand_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for driver in attackers:
		if not driver.enabled or not driver.jump.active or driver.previous_hand_sample.is_empty(): continue
		if driver.stage==driver.Stage.HIT and driver.clock-driver.stage_start>1./60.: continue
		var pads: Array = driver.previous_hand_sample.points
		if driver.stage==driver.Stage.HIT: pads=driver.strike_sample.get("pads",pads)
		for pad: Vector3 in pads:
			points.append(driver.to_global(pad))
	return points

func match_marker() -> Vector3:
	if phase!=Phase.LIVE or replay.active: return Vector3.INF
	if manual and is_human(0) and flight_kind=="pass" and manual.context()=="set" and not manual.bump_set:
		var spot:Vector3=manual.setting_spot()
		if spot.is_finite(): return frames[0].to_global(spot)
	return path_point(flight_end())

func toggle_replay(prefer_current := false) -> void:
	if exhibition and not replay.active and not prefer_current:
		var recent:=replay.recent_through_now(self)
		if recent.size()>=2: replay.toggle(self,true,recent)
		return
	replay.toggle(self,prefer_current or serve_pending or phase in [Phase.LIVE,Phase.DEAD,Phase.FINISHED])

func pose_serve_receive_wait(delta: float, moving_human := false) -> void:
	var weight := smoothstep(0.0,0.24,ready_age)
	if serve_pending:
		var release: float = serve.toss_release_time() if serve.has_method("toss_release_time") else 0.0
		var finish: float = minf(release+0.25,serve.contact_time())
		weight *= 1.0-smoothstep(minf(release,finish-0.01),finish,serve.swing_time)
	var sixes := six_on_six()
	var server := server_index()
	for index in players.size():
		if index==server or (moving_human and is_human(index)): continue
		var actor := players[index]
		if team(index)==service_team:
			if sixes: actor.animator.advance(delta)
			continue
		if not sixes and weight>=.999: actor.animator.seek(0.0,true)
		else: actor.animator.advance(delta)
		if sixes:
			var side:=team(index)
			var to_server:=frames[side].to_local(players[server].global_position)-actor.position
			actor.rotation.y=rotate_toward(actor.rotation.y,0. if lineup_role(index)==0 else clampf(atan2(to_server.x,to_server.z),-.65,.65),GymPaths.TURN_RATE*delta)
			if lineup_role(index)==0:
				if not serve_pending:
					var sign_id:=sign_choice if service_signal_side==side else (1 if middle_31[side] else 0)
					if side==0 and manual and manual.playbook_enabled(): sign_id=manual.Playbook.Signs[manual.play_choice]
					actor.pose_setter_signal(sign_id)
				continue
		if weight <= 0.001: continue
		var bump := platforms[index]
		bump.knee_bend_depth = (0.055 if (index-first_on(team(index))) == 2 else 0.14)*weight
		bump.apply_knee_bend()
		bump.knee_bend_depth = 0.0
		actor.pose_hands_on_knees(weight)

func is_deflected_kill(winner:int,reason:String) -> bool:
	return last_player>=0 and deflected_attack>=0 and team(deflected_attack)==winner and winner!=team(last_player) and reason in ["Ball down","Out","Wall","Into the net","Under the net","Outside the antenna","Block out"]

func scoring_blocker(winner:int,reason:String) -> int:
	if last_player>=0 and last_was_block and winner==team(last_player) and reason=="Ball down": return last_player
	if covered_block>=0 and winner==team(covered_block) and reason in ["Ball down","Under the net","Into the net","Out","Wall","Outside the antenna"]: return covered_block
	return -1

func highlight_kind(winner:int, reason:String) -> String:
	if covered_block>=0 and scoring_blocker(winner,reason)>=0: return "Stuff block"
	if reason=="Block out" and previous_attacker>=0: return "Block out"
	if is_deflected_kill(winner,reason): return "Deflected kill"
	if reason!="Ball down" or last_player<0: return ""
	if last_was_block and previous_attacker>=0 and velocity.y<=0. and winner==team(last_player) and absf(bounce_origin.z-Net.NET_Z)<=3.:
		return "Stuff block"
	if flight_kind=="serve" and winner==team(last_player):
		return "Spin serve ace" if ball_spin.length()>4. else "Float serve ace"
	if flight_kind=="spike" and winner==team(last_player) and net_hit.is_empty():
		if velocity.length()>=18. and absf(bounce_origin.z-Net.NET_Z)<=3.5 and bounce_velocity.y>=3.8:
			return "Bounce"
		return "Clean kill"
	return ""

func save_pending_highlight() -> void:
	if track_match_report and not match_report.candidates.is_empty(): match_report.collect_highlights(replay.current)
	if pending_highlight.is_empty(): return
	var frames_:Array[Dictionary]=[]
	for sample in replay.current:
		if float(sample.time)>=float(pending_highlight.time)-4.5: frames_.append(sample)
	if frames_.size()>=2:
		var record := review.replay_record(self,pending_highlight,frames_)
		var task_id := WorkerThreadPool.add_task(review.store_replay.bind(record,replay.saved_directory("Match")),false,"Save highlight replay")
		highlight_writes.append(task_id)
	pending_highlight={}

const LIVE_STEP := 1./60.
const MAX_LIVE_STEPS := 4
const MAX_LIVE_DEBT := 0.20
var live_step_index := 0
var live_step_debt := 0.
var reflex_flight := -1
var reflex_until := -INF
var measure_step_costs := false
var step_costs_us := Vector3i.ZERO # Simulation, replay capture, and fixed-step count.
var live_costs_us := Vector4i.ZERO # Ball and preparation, attack poses, tactics and blocks, reception.
var tactics_costs_us := Vector4i.ZERO # Setter assignment, offensive positioning, defensive positioning, block read and contact.
var movement_costs_us := Vector4i.ZERO # CPU navigation, obstacle sweeps, gait and poses, movement calls.
var point_costs_us := Vector4i.ZERO # Point cleanup, substitutions, formations and player reset, serve preparation.

func tick_match(delta: float, controls: RefCounted) -> void:
	if measure_step_costs:
		step_costs_us=Vector3i.ZERO
		live_costs_us=Vector4i.ZERO
		tactics_costs_us=Vector4i.ZERO
		movement_costs_us=Vector4i.ZERO
		point_costs_us=Vector4i.ZERO
	while not highlight_writes.is_empty() and WorkerThreadPool.is_task_completed(highlight_writes.front()):
		WorkerThreadPool.wait_for_task_completion(highlight_writes.pop_front())
	if replay.active:
		live_step_debt=0.
		for actor in players: actor.step_live_turn(0.)
		replay.step(self,delta)
		return
	if not six_on_six() or phase!=Phase.LIVE:
		live_step_debt=0.
		tick_match_step(delta*live_speed,controls,true)
		return
	# A display stall may slow the rally, but every contact still receives the same simulation steps.
	# Preserve fractional ticks and recover from brief stalls over several frames.
	live_step_debt=minf(live_step_debt+delta,MAX_LIVE_DEBT)
	var steps:=mini(MAX_LIVE_STEPS,floori((live_step_debt+.000001)/LIVE_STEP))
	for step in steps:
		live_step_index+=1
		live_step_debt=maxf(0.,live_step_debt-LIVE_STEP)
		intermediate_live_step=step!=steps-1
		tick_match_step(LIVE_STEP*live_speed*reflex_pace(),controls,not intermediate_live_step)
		intermediate_live_step=false
		if replay.active or phase!=Phase.LIVE:
			live_step_debt=0.
			break

func reflex_pace() -> float:
	if flight_kind!="spike" or velocity.length_squared()<196. or last_player<0: return 1.
	if reflex_flight!=flight_number:
		for index in slots_for(1-team(last_player)):
			var actor := players[index]
			if not actor.reflex_slowdown: continue
			if (actor.global_position+Vector3.UP*1.15).distance_squared_to(ball.global_position)>4.: continue
			reflex_flight=flight_number
			reflex_until=match_clock+.20
			break
	return .82 if reflex_flight==flight_number and match_clock<reflex_until else 1.

func tick_match_step(delta:float,controls:RefCounted,record_rendered_frame:bool) -> void:
	InteractionTrace.match_ticks+=1
	if phase==Phase.LIVE: InteractionTrace.live_ticks+=1
	var measure_started:=Time.get_ticks_usec() if measure_step_costs else 0
	var previous_rallies := rallies
	var previous_flight:=flight_number
	var previous_incidents:=incident_count
	var defense_roots := save_defender_roots()
	InteractionTrace.begin_work()
	step_match(delta,controls,record_rendered_frame)
	if human.position.z<back_wall: human.position.z=back_wall
	InteractionTrace.end_work("rally_simulation")
	limit_defender_roots(defense_roots,delta)
	for i in players.size(): players[i].step_live_turn(delta,i==rear_chaser and defensive_ball())
	if manual: manual.advance_audible_gesture()
	var strike_frame:=flight_number!=previous_flight and flight_kind=="spike"
	if lab_incidents and phase==Phase.LIVE and flight_number==previous_flight:
		check_defender_turn(defense_roots)
	if measure_step_costs:
		step_costs_us.x+=Time.get_ticks_usec()-measure_started
		step_costs_us.z+=1
	var impact_frame:=incident_count!=previous_incidents
	var event_sample := (flight_number!=previous_flight and flight_kind=="set") or impact_frame or strike_frame or rallies!=previous_rallies or not replay.pending_ball_sounds.is_empty()
	var allow_regular := phase != Phase.FINISHED or dead_age <= 2.0
	var regular_sample := allow_regular and record_rendered_frame and match_clock+0.0005 >= next_replay_sample
	if event_sample or regular_sample:
		if exhibition and not replay.service_authorized and phase==Phase.READY and not serve_pending and replay.current.size()>=90: replay.current.pop_front()
		# Keep the whistle, but bound memory when a server waits indefinitely.
		if replay.service_authorized and phase==Phase.READY and not serve_pending and replay.current.size()>=1800: replay.current.remove_at(1)
		var capture_started:=Time.get_ticks_usec() if measure_step_costs else 0
		InteractionTrace.begin_work()
		replay.record(self)
		InteractionTrace.end_work("match_replay_capture")
		if measure_step_costs: step_costs_us.y+=Time.get_ticks_usec()-capture_started
		if regular_sample:
			next_replay_sample = match_clock+1.0/(SIXES_REPLAY_HZ if six_on_six() else 60.0)
	if dead_age>=1.2: save_pending_highlight()
	if not cpu_policy.demo_recording: return
	var point_finished := rallies > previous_rallies
	if phase == Phase.LIVE:
		review.observe(self,delta)
	elif phase == Phase.READY and serve_pending:
		review.observe_motion(self,delta)
	for motion in review.take_motion(match_clock,point_finished):
		report_review_evidence(motion)
	if point_finished:
		var evidence := review.finding(last_point)
		if not evidence.is_empty(): report_review_evidence(evidence)
		var bad_set := review.unplayed_set(self)
		if not bad_set.is_empty(): report_review_evidence(bad_set)

func save_defender_roots() -> Dictionary:
	var roots := {}
	if phase!=Phase.LIVE or not (defensive_ball() or flight_kind=="serve"): return roots
	for index in slots_for(receiving_team):
		if not is_human(index): roots[index]=players[index].transform
	return roots

func limit_defender_roots(roots:Dictionary, delta:float) -> void:
	for index in roots:
		var actor := players[index]
		var previous: Transform3D = roots[index]
		var before := previous.basis.z
		var pose := actor.transform
		var facing := pose.basis.z
		var target_yaw := atan2(facing.x,facing.z)
		var guide := target_yaw
		var back_row := six_on_six() and Formation.zone(lineup_role(index),setter_zones[team(index)]) in [1,5,6]
		if (index==cpu_choice or back_row) and not cpu_is_setting(index):
			var yaw_limit := cpu_dig_turn_limit(index)
			guide = clampf(wrapf(target_yaw,-PI,PI),-yaw_limit,yaw_limit)
		var limited := rotate_toward(atan2(before.x,before.z),guide,GymPaths.TURN_RATE*delta*(1.55 if index==rear_chaser else 1.))
		if not is_equal_approx(limited,target_yaw):
			pose.basis=Basis(Vector3.UP,angle_difference(target_yaw,limited))*pose.basis
		if index==cpu_choice or recoveries.has(index):
			var movement := pose.origin-previous.origin
			var travel := movement.slide(Vector3.UP)
			if travel.length_squared()>(FIRST_TOUCH_SPEED_LIMIT*delta)**2:
				pose.origin=previous.origin+travel.limit_length(FIRST_TOUCH_SPEED_LIMIT*delta)+Vector3.UP*movement.y
		if pose!=actor.transform: actor.transform=pose

func check_defender_turn(roots:Dictionary) -> void:
	if defense_heading_flight!=flight_number:
		defense_heading_flight=flight_number
		defense_heading.clear()
		defense_turn_reported=false
	if defense_turn_reported: return
	for index:int in roots:
		var before:Vector3=roots[index].basis.z
		var start:float=defense_heading.get_or_add(index,atan2(before.x,before.z))
		if index!=cpu_choice: continue
		var after:=players[index].basis.z
		var turn:=rad_to_deg(absf(angle_difference(start,atan2(after.x,after.z))))
		if turn<170.: continue
		defense_turn_reported=true
		report_incident("defender_180","Defender turned 180° on first touch",index,ball.global_position,"defender_180_alert",{"turn_deg":turn,"rear_chase":rear_chaser==index})

func report_review_evidence(evidence: Dictionary) -> void:
	var point := rallies+1 if phase in [Phase.READY,Phase.LIVE] else rallies
	evidence["point"] = point
	var path := review.save_finding(self,evidence)
	trace.write("automatic_review_marker",match_clock,{"point":point,"evidence":evidence,"replay":path},true)
	review_flagged.emit(str(evidence.type))

func manual_ready_movement(delta:float,controls:RefCounted,can_toss:bool) -> void:
	if not is_human(0): return
	if is_human(server_index()):
		if not serve_pending: manual.service.ready_step(self,controls,delta,can_toss)
		else: manual.service.step(self,delta)
		pose_serve_receive_wait(delta)
		return
	controls.read_pace_input()
	var stick:Vector2=controls.movement_input()
	# Court-forward is local +Z on either half. LT can change the gait.
	var previous:=human.position
	var serving_side := six_on_six() and service_team==0
	var focus := human.global_position+frames[0].global_basis.z if serving_side else players[server_index()].global_position
	controls.move_player(stick,delta,false,focus,1.,.15,false,3.42)
	if serving_side:
		human.rotation.y=rotate_toward(human.rotation.y,0.,GymPaths.TURN_RATE*delta)
		human.model.rotation.y=0.
	if six_on_six():
		var point:=Formation.from_court(human.position)
		var legal:=Formation.on_court(point.clamp(human_pre_serve_bounds.position,human_pre_serve_bounds.end))
		human.position.x=legal.x
		human.position.z=legal.z
		if not serving_side:
			for i in slots_for(0):
				if i==0: continue
				var gap:Vector3=(human.position-players[i].position).slide(Vector3.UP)
				if gap.length_squared()<.64*.64 and gap.length_squared()<(previous-players[i].position).slide(Vector3.UP).length_squared():
					human.position=previous
					break
	pose_serve_receive_wait(delta,stick.length()>.01)

func step_match(delta: float, controls: RefCounted, record_rendered_frame := true) -> void:
	advance_match_step(delta,controls,record_rendered_frame)
	sharing_flight_reads=false
	sharing_position_reads=false

func advance_match_step(delta:float, controls:RefCounted, record_rendered_frame:bool) -> void:
	match_clock += delta
	if not block_impact.is_empty() and (record_rendered_frame or match_clock-block_impact.time>=.46):
		show_block_impact(block_impact,match_clock)
		if match_clock-block_impact.time>=.46: block_impact={}
	cpu_reception.land(delta)
	backup_reception.land(delta)
	if manual: manual.reception.land(delta)
	if not net_ripple.is_empty() and (record_rendered_frame or match_clock>float(net_ripple.release_time)+1.1):
		var mesh := get_parent().get_node_or_null("VolleyballCourt/DynamicNet")
		if mesh: mesh.sample(net_ripple,match_clock)
		if match_clock>float(net_ripple.release_time)+1.1: net_ripple.clear()
	inspiration_sources.clear()
	for index in players.size():
		if players[index].inspires_teammates: inspiration_sources.append(index)
	for index in players.size():
		var boost := 1.
		for source in inspiration_sources:
			if index!=source and team(index)==team(source) and players[index].global_position.distance_squared_to(players[source].global_position)<=9.:
				boost=1.15
				break
		players[index].stamina.recover(delta,boost)
	if not players.is_empty() and roundi(players[0].stamina.value)!=displayed_stamina: update_score()
	if trace.file != null and match_clock >= trace.next_sample:
		trace.sample(match_clock,trace_snapshot())
		# Keep every contact/event. Only the supplementary JSON snapshots
		# of all twelve players need a lower cadence during low-spec play.
		if six_on_six() and phase==Phase.LIVE: trace.next_sample=match_clock+.15
	animated.fill(false)
	for index in deferred_cpu_pose.size():
		if deferred_cpu_pose[index]>0. and owns_action(index): deferred_cpu_pose[index]=0.
	if not spectator and phase==Phase.LIVE: aim_receive(0)
	update_set_read()
	if record_rendered_frame:
		update_player_guide()
		show_set_read()
	if phase in [Phase.DEAD,Phase.FINISHED]:
		dead_age += delta
		settle_point(delta)
		var before_ball := ball.global_position
		var was_wall_rebound := wall_rebound
		if not wall_rebound and is_finite(dead_flight_from) and bounce_end <= 0.0:
			var flight_time := minf(dead_flight_from+dead_age,flight_end())
			ball.global_position = path_point(flight_time)
			if flight_time >= flight_end():
				bounce_start = dead_age
				begin_ball_bounce()
		if not wall_rebound and bounce_end > 0.0:
			var time := minf(dead_age-bounce_start,bounce_end)
			ball.global_position = bounce_origin+bounce_velocity*time+Vector3.DOWN*0.5*Flight.GRAVITY*time*time
			if external_point_reset and time>=bounce_end:
				var second_lift:=bounce_velocity.y*.44
				var second_time:=clampf(dead_age-bounce_start-bounce_end,0.,2.*second_lift/Flight.GRAVITY)
				ball.global_position+=bounce_velocity.slide(Vector3.UP)*.55*second_time+Vector3.UP*(second_lift*second_time-.5*Flight.GRAVITY*second_time*second_time)
		if was_wall_rebound:
			advance_wall_rebound(delta)
		elif not wall_rebound:
			check_gym_wall(before_ball,ball.global_position,delta)
		if ball.visible:
			advance_ball_spin(delta)
			if bounce_end>0. or wall_rebound:
				var damping := 6.0 if ball.global_position.y<=Flight.FLOOR+.004 else .6
				ball_spin*=exp(-damping*delta)
		var auto_reset := warmup_hitter<0 and not external_point_reset and phase==Phase.DEAD and not hold_deciding_point
		var settled_ball := (not is_finite(dead_flight_from) or bounce_end>0.) and dead_age>=maxf(wall_rebound_until,maxf(1.35 if track_match_report else .85,bounce_start+bounce_end+.25))
		# A scored point cannot wait indefinitely for a stray ball or repeated wall hits.
		if auto_reset and (settled_ball or dead_age>=4.):
			if not settled_ball:
				trace.write("dead_ball_timeout",match_clock,{"point":rallies,"bounce":bounce_end,"wall_until":wall_rebound_until})
			var settling := false
			for index in players.size(): settling = settling or owns_action(index)
			if not settling or dead_age >= 1.55: begin_point()
		elif not external_point_reset and phase == Phase.FINISHED and auto_rematch and spectator and dead_age >= maxf(3.0,bounce_start+bounce_end+0.35):
			reset_match()
		return
	if phase == Phase.READY:
		ready_age += delta
		if not is_human(server_index()) and ready_age >= 0.65: start_serve()
		if manual:
			manual_ready_movement(delta,controls,true)
			# A foot fault can end the point and hand over the serve on this very step.
			if phase!=Phase.READY or is_human(server_index()): return
		else: pose_serve_receive_wait(delta)
		if not serve_pending: return
		var jump_serve := serve.has_method("takeoff_time")
		check_service_foot_fault(not jump_serve or serve.swing_time<=serve.takeoff_time())
		serve.step(delta)
		if jump_serve and serve.missed_toss:
			service_fault("Service fault","free")
			return
		check_service_foot_fault(not jump_serve or serve.swing_time<=serve.takeoff_time())
		if is_instance_valid(jump_serve_gaze) and serve.swing_time>serve.takeoff_time():
			track_jump_serve_ball(serve.ball)
		if not is_finite(serve.contact_clock): return
		serve.external_rally = true
		serve.ball.hide()
		serve.aim_ring.hide()
		serve.path_preview.hide()
		phase = Phase.LIVE
		stroke = "Serve"
		play_touch()
		var serve_spin := Vector3.INF
		if serve.has_method("reception_spin_vector"):
			serve_spin = serve.global_basis*serve.reception_spin_vector()
		var strike: Vector3 = serve.to_global(serve.origin)
		var serve_motion: Vector3 = serve.global_basis*serve.velocity
		var spin_rate: float = serve.reception_spin_rps()
		launch(strike,serve_motion,"serve",server_index(),spin_rate,-1,Vector3.ZERO,Vector3.INF,serve_spin,true)
		track_jump_serve_ball(ball)
		finish_foot_fault()
		return
	var measure_started:=Time.get_ticks_usec() if measure_step_costs else 0
	if manual and manual.service.launched: manual.service.follow(self,delta)
	else: serve.step(delta)
	if is_instance_valid(jump_serve_gaze) and jump_serve_gaze.track_fast_motion and serve.can_run_after_contact():
		jump_serve_gaze.track_fast_motion=false
	var previous := elapsed
	var current_flight := flight_number
	elapsed += delta
	begin_flight_reads()
	var previous_ball:=path_point(previous)
	ball.global_position = path_point(minf(elapsed,flight_end()))
	if complete_back_attack(): return
	if not held_ball and last_player>=0:
		var z0:=previous_ball.z-Net.NET_Z
		var z1:=ball.global_position.z-Net.NET_Z
		if (z0<0. and z1>=0.) or (z0>0. and z1<=0.):
			var crossing:=previous_ball.lerp(ball.global_position,z0/(z0-z1))
			if crossing.y<Net.NET_BOTTOM-Net.RADIUS and absf(crossing.x)<=CourtDimensions.HALF_WIDTH:
				award(1-team(last_player),"Under the net")
				return
	if not held_ball and check_gym_wall(previous_ball,ball.global_position,minf(delta,flight_end()-previous)): return
	if not held_ball and not touched_tape and not net_hit.is_empty() and elapsed >= float(net_hit.time):
		position_arrivals.clear()
		touched_tape = true
		if not net_hit.get("rollover",false):
			report_net_attack("Under the net" if net_hit.kind=="under" else "Into the net")
		if net_hit.kind == "under":
			award(1-team(last_player),"Under the net")
			return
		net_ripple=net_hit.duplicate()
		var ripple_offset := match_clock-elapsed
		net_ripple.time+=ripple_offset
		net_ripple.release_time+=ripple_offset
		play_ball_impact(&"net")
		if flight_kind == "serve" and not net_hit.rollover:
			award(1-team(last_player),"Serve into net")
			return
		var release: Vector3 = net_hit.release_point
		var side_after_tape := 0 if release.z < Net.NET_Z else 1
		if side_after_tape == receiving_team:
			if spectator or not is_finite(platforms[0].pressed_at): reset_receives()
			else: next_touch_cue = INF
		else:
			if flight_kind in ["pass","set"] and side_after_tape != team(last_player):
				hand_over_overpass(side_after_tape)
			else:
				receiving_team = side_after_tape
				reset_receives()
	if flight_kind=="serve":
		deflect_defender_body(previous)
		if phase!=Phase.LIVE: return
	# The previous tick's two-hand hold ends only when launch assigns new spin.
	if not held_ball:
		advance_ball_spin(set_strike_pace.arc_time(elapsed)-set_strike_pace.arc_time(previous))
	if flight_kind=="pass" and manual and is_human(0) and not cpu_second_spike:
		manual.try_second_swing()
	var player_attacking: bool = attackers[0].enabled and attackers[0].setter == human and (attackers[0].jump.active or cpu_second_spike)
	var serving_human: bool = (manual.service.plant.active if manual and manual.service.launched and manual.service.airborne else (serve.player == human and not serve.can_run_after_contact()))
	InteractionTrace.begin_work()
	advance_set_jumps(delta)
	advance_recoveries(delta)
	InteractionTrace.end_work("jump_and_recovery")
	if measure_step_costs: measure_started=measure_live_slice(0,measure_started)
	if manual and recoveries.has(0) and not recoveries[0].get("mapped_mirror",false) and controls.movement_input().length()>.12 and not platforms[0].low_save.active:
		end_recovery(0)
	var human_before:=human.position
	var diving: bool = platforms[0].low_save.active and not platforms[0].low_save.finished(elapsed)
	if (not manual or manual.reception.motion.is_empty()) and is_human(0) and not blocks.has(0) and not player_attacking and not serving_human and not set_jumps[0].active and not diving and not recoveries.has(0):
		controls.read_pace_input()
		var motion: Vector2 = controls.movement_input()
		if manual and manual.load_block.charging:
			motion.x*=Block.lateral_scale(manual.load_block.seconds)
		if serve.player==human and motion.length()>.05: serve.moved_after_contact=true
		# Active jumps, dives and serve plants own height until they release the athlete.
		if not manual or manual.reception.landing_actor!=human:
			human.position.y=move_toward(human.position.y,PLAYER_GROUND_Y,delta*3.8)
		var bump := platforms[0]
		var mobility: float = bump.movement_scale(elapsed,next_touch_cue,ball.global_position)
		if is_finite(bump.pressed_at) and (is_finite(bump.pose_started_at) or next_touch_cue-elapsed <= 0.18):
			controls.sprint_requested = false
			mobility = minf(mobility,0.45)
		if receive_prepared and not defensive_ball():
			mobility *= 0.30
		if roster_active:
			mobility *= lerpf(0.78,1.18,human.effective_rating("Speed") / 100.0)
		animated[0] = true
		var block_shuffle:=1.
		var focus_target: Vector3 = ball.global_position
		if manual:
			var near_net_block:bool=(manual.context()=="block" or (flight_kind=="serve" and service_team==0)) and absf(human.position.z-Net.NET_Z)<manual.net_block_stance.NET_RANGE and (not six_on_six() or Formation.zone(lineup_role(0),setter_zones[0]) in [2,3,4])
			var latched:bool=manual.net_block_stance.ground(near_net_block,manual.axis(PromptControls.trigger(true)))
			controls.focus_requested=controls.focus_requested or latched
			if controls.focus_requested and manual.playbook_enabled() and manual.context() in ["receive","set"]:
				focus_target=human.global_position+frames[0].global_basis*manual.zone_four_heading()
			if near_net_block and controls.focus_requested:
				block_shuffle=GroundMovement.block_shuffle_scale(human)
				focus_target=human.global_position+frames[0].global_basis.z
		if not stage_human_attack(delta,motion):
			var setting_now:bool=manual!=null and (manual.lane>=0 or manual.dump_call) and not manual.bump_set and manual.context()=="set"
			if setting_now or (manual and flight_kind=="pass" and manual.context()=="set"):
				motion=manual.jump_set_steps(motion,controls)
				if manual.guiding_set:
					controls.setter_travel=controls.setter_travel.limit_length(motion.length()*mobility)
					if motion.length()>.85 and human.stamina.can_sprint(): controls.sprint_requested=true
			if setting_now and manual.set_stance.is_zero_approx(): manual.setup_heading()
			var before_move_yaw:=human.rotation.y
			controls.move_player(motion,delta,false,focus_target,mobility,0.15,true,3.42,0.0,0.0,true,false,block_shuffle)
			# manual_set owns the turn. Locomotion must not turn into the backset.
			if setting_now: human.rotation.y=before_move_yaw
	if manual and is_human(0):
		if manual.load_block.charging:
			var travel:Vector3=(human.position-human_before)/maxf(.0001,delta)
			manual.load_block.update(human,delta,1.-.82*smoothstep(.85,2.35,travel.length()),true)
			manual.load_block.ring.hide()
			footwork[0].block_step(travel,0.,0.,true,delta)
		manual.jump_if_ready()
		manual.attack_step(delta)
		attackers[0].manual_release_valid=is_finite(manual.spike_error)
	InteractionTrace.begin_work()
	advance_attackers(delta)
	InteractionTrace.end_work("attack_motion_and_contact")
	if measure_step_costs: measure_started=measure_live_slice(1,measure_started)
	if flight_number != current_flight: return
	if warmup_hitter>=0 and (flight_kind=="spike" or (flight_kind=="free" and team(last_player)==team(warmup_hitter))):
		advance_idle_players(delta)
		check_floor(previous)
		return
	position_lanes.clear()
	position_stock_lanes.clear()
	position_middles=Vector2i(-2,-2)
	sharing_position_reads=true
	var tactics_started := measure_started
	InteractionTrace.begin_work()
	assign_emergency_setter()
	InteractionTrace.end_work("setter_assignment")
	if measure_step_costs: tactics_started=measure_tactics_slice(0,tactics_started)
	InteractionTrace.begin_work()
	InteractionTrace.begin_work()
	read_cpu_set_calls()
	InteractionTrace.end_work("cpu_set_calls")
	var leaving:=leaving_serve()
	if not leaving: position_attack(delta)
	InteractionTrace.end_work("attacking_decisions_and_position")
	if measure_step_costs: tactics_started=measure_tactics_slice(1,tactics_started)
	InteractionTrace.begin_work()
	if warmup_hitter<0: position_defense(delta)
	InteractionTrace.end_work("defensive_positioning")
	sharing_position_reads=false
	if measure_step_costs: tactics_started=measure_tactics_slice(2,tactics_started)
	if warmup_hitter<0:
		InteractionTrace.begin_work()
		read_six_attack_in_air()
		tick_blocks(delta,previous)
		InteractionTrace.end_work("block_reads_and_contacts")
	if measure_step_costs:
		measure_tactics_slice(3,tactics_started)
		measure_started=measure_live_slice(2,measure_started)
	if flight_number != current_flight or phase != Phase.LIVE: return
	held_ball = false
	if manual and is_human(0):
		if manual.reception.step(self,previous,delta,controls) or manual.manual_set(previous):
			if measure_step_costs: measure_live_slice(3,measure_started)
			return
	InteractionTrace.begin_work()
	tick_receive(delta,previous)
	InteractionTrace.end_work("receive_decisions_and_contact")
	if measure_step_costs: measure_started=measure_live_slice(3,measure_started)
	if flight_number != current_flight or phase != Phase.LIVE: return
	step_backup_digger(delta,previous)
	if measure_step_costs: measure_started=measure_live_slice(3,measure_started)
	if flight_number != current_flight or phase != Phase.LIVE: return
	InteractionTrace.begin_work()
	if not leaving:
		position_receive_support(delta)
		try_foot_save(previous)
	InteractionTrace.end_work("receive_support")
	if flight_number != current_flight or phase != Phase.LIVE: return
	deflect_defender_body(previous,flight_kind=="serve")
	if flight_number != current_flight or phase != Phase.LIVE: return
	InteractionTrace.begin_work()
	advance_idle_players(delta)
	InteractionTrace.end_work("off_ball_players")
	if is_human(0): pose_set_request(0,match_clock-set_call_at)
	for index in cpu_set_calls:
		if not is_human(index): pose_set_request(index,match_clock-float(cpu_set_calls[index]))
	check_floor(previous)
	if measure_step_costs: measure_live_slice(3,measure_started)
	if phase == Phase.LIVE:
		if spectator:
			info.text = "%s | %s court" % [stroke,side_names[receiving_team]]
			return
		var cue := "Opponent's ball"
		if receiving_team == 0:
			cue = PromptControls.hint("Time the attack","Hold J / I / L to attack" if manual else "Hold Space to attack") if expected_hitter == 0 else ("Set to your teammate" if possession_team == 0 and touches == 1 and human_can_set() else "Receive or cover")
		elif flight_kind == "set": cue = PromptControls.hint("Move up to block","Move up to block | Space") if player_blocks or (manual and manual.context()=="block") else "Teammate blocking | Cover the court"
		info.text = "%s | %s" % [stroke,cue]

func measure_live_slice(index:int,started:int) -> int:
	var now:=Time.get_ticks_usec()
	live_costs_us[index]+=now-started
	return now

func measure_point_slice(index:int,started:int) -> int:
	var now:=Time.get_ticks_usec()
	point_costs_us[index]+=now-started
	return now

func measure_tactics_slice(index:int,started:int) -> int:
	var now:=Time.get_ticks_usec()
	tactics_costs_us[index]+=now-started
	return now

func scenario_set_choice(_setter:int,_hitter:int) -> Dictionary:
	return {}

func record_set_choice(setter:int,hitter:int,planned_hitter:int,rated:bool,emergency:bool,called:bool) -> void:
	var details := scenario_set_choice(setter,hitter)
	if details.is_empty():
		var reason := "Available outlet"
		if hitter<0: reason="No legal hitter could take this set"
		elif planned_hitter<0 and rated: reason="High pin outlet when the normal set was late"
		elif hitter!=planned_hitter: reason="Switched to a reachable outlet"
		elif called: reason="Hitter called for the ball"
		elif emergency: reason="Backup setter chose a reachable pin"
		elif rated:
			var route:=attack_route_for(hitter)
			var scores:=setter_option_read.values()
			reason="Chose another viable set" if not scores.is_empty() and float(setter_option_read.get(route,0.))<float(scores.max()) else "Highest eligible set rating"
		details={"reason":reason,"candidates":setter_candidate_details if rated else {}}
	if hitter>=0:
		details.hitter=players[hitter].get_meta("school_jersey_number",hitter)
		details.route=attack_route_for(hitter)
	details.action="Set released" if hitter>=0 else "Free ball released"
	released_set_reads[setter]=details
	trace.write("set_choice",match_clock,details)

func player_decision(index: int) -> Dictionary:
	var side := team(index)
	var driver := attackers[side]
	var attack_contact := last_player==index and flight_kind=="spike" and not attack_decision.is_empty()
	var set_contact := last_player==index and flight_kind=="set"
	var read := {"action":"Hold position"}
	if is_human(index):
		read.action = "Player controlled"
	elif attack_contact:
		read.action = "Attack contact"
		read.plan = attack_plan_at_contact
		if driver.controlled_outlet: read.reason = "Controlled return off a loose set"
		read.detail = attack_decision
	elif set_contact or released_set_reads.has(index):
		var choice:Dictionary=released_set_reads.get(index,{})
		read.action=choice.get("action","Set released")
		read.detail=set_decision if set_contact else ""
		if not choice.is_empty(): read.set_choice=choice
		if setter_option_player==index and setter_option_flight==flight_number-1:
			read.options = setter_option_read
			for route:String in setter_late_routes:
				var window:Dictionary=setter_late_routes[route]
				read.reason="%s needs %.2f s · set arrives in %.2f s"%[route.capitalize(),window.ready,window.arrival]
				break
	elif phase==Phase.READY:
		read.action = "Serve" if index==server_index() else "Get into formation"
	elif phase!=Phase.LIVE:
		read.action = "Point over"
	elif blocks.has(index):
		read.action = "Load for block" if blocks[index].age<Block.START else "Block"
	elif driver.enabled and driver.setter==players[index]:
		read.plan = driver.shot_plan
		if driver.deferred_shot_read and driver.shot_plan.is_empty(): read.reason="Tracking set · read the block in the air"
		if driver.controlled_outlet: read.reason = "Controlled return off a loose set"
		if driver.stage==driver.Stage.HIT:
			read.action = "Follow through"
		elif driver.stage==driver.Stage.MISS:
			read.action = "Swing missed"
		elif is_finite(driver.swing_drive_started):
			read.action = "Swing at set"
		elif driver.jump.active:
			read.action = "Jump and load swing" if driver.jump.elapsed>driver.jump.load_duration() else "Plant for attack"
		else:
			read.action = "Approach set"
	elif quick_actor[side]==index:
		read.action = "Show middle quick"
	elif recoveries.has(index):
		read.action = "Recover after contact"
	elif index==backup_digger and side==receiving_team:
		read.action="Dive for the ball" if is_finite(backup_reception.cpu_dive_started) else "Pursue as backup"
	elif index==cpu_choice and side==receiving_team:
		if flight_kind=="pass" and touches==1:
			if platforms[index].low_save.active:
				read.action = "Dive for second ball"
			else:
				read.action = "Sprint to setting spot" if setter_chasing==index else "Get to second ball"
		elif defensive_ball():
			read.action = "Read the attack" if elapsed<defense_read_time(index) else "Dig"
		else:
			read.action = "Receive"
	elif yielding.has(index):
		read.action = "Clear setter lane"
	elif (six_on_six() and flight_kind=="pass" and index==rally_hitter
		and index==front_middle(side) and side==receiving_team and not setter_can_run_middle[side]):
		read.action = "Set up middle approach"
	elif expected_hitter>=0 and side==receiving_team and flight_kind=="set":
		read.action = "Cover hitter" if active_identities.get(index,-1)==6 else "Support the attack"
	elif side!=receiving_team and flight_kind in ["serve","pass","set"]:
		read.action = "Close block" if guarding_net(index,players[index].position.z) else "Cover backcourt"
	return read

func trace_snapshot() -> Dictionary:
	var actors: Array = []
	for index in players.size():
		actors.append({"position":Trace.json_value(players[index].global_position),"yaw":atan2(players[index].basis.z.x,players[index].basis.z.z),
			"key":key_labels[index].text if match_clock < key_until[index] else "",
			"animation":animation_labels[index].text,
			"contact":Trace.json_value(platforms[index].contact_check)})
	return {"phase":phase,"score":score,"flight":flight_kind,"ball":ball.global_position,"velocity":velocity,
		"set_decision":set_decision,"attack_decision":attack_decision,
		"receiving_team":receiving_team,"last_touch":last_player,"touches":touches,"set_apex":last_set_apex,"set_zone":SET_ZONES.find(called_pin.x)+1,
		"blocker":defender_assignment,"takes_line":block_line,"dig_pocket":pocket_x,"players":actors}

func save_reviewed_rep(title: String, rep: int, camera: Camera3D, camera_focus: Vector3, for_montage := false) -> String:
	if not replay.active and not for_montage: return ""
	var samples: Array[Dictionary]=replay.frames if replay.active else replay.current
	if not replay.active and (samples.size()<2 or phase==Phase.READY) and replay.previous.size()>=2:
		samples=replay.previous
	if samples.size()<2: return ""
	var frame: int=replay.index if replay.active else samples.size()-1
	var time: float=samples[frame].time
	var evidence := {"type":"Saved replay","drill":title,"rep":rep,"frame":frame,
		"time":time,"clock":replay.clock if replay.active else time-float(samples.front().time),"speed":replay.speed,
		"camera":camera.global_transform,"camera_focus":camera_focus,"fov":camera.fov,"ball_offset":replay.ball_offset,
		"actor_offsets":replay.actor_offsets}
	if for_montage:
		var subject:Vector3=samples[frame].ball.origin
		subject.y=clampf(subject.y,1.2,3.4)
		var eye:=subject+Vector3(7.2 if subject.x>=0. else -7.2,.35,-4.4)
		evidence["camera"]=Transform3D(Basis.IDENTITY,eye).looking_at(subject,Vector3.UP)
		evidence["camera_focus"]=subject
		evidence["fov"]=51.
		evidence["highlight"]="montage candidate"
	return review.write_replay(self,evidence,samples,replay.saved_directory(title))

func mark_trace() -> bool:
	if trace.file == null: return false
	var snapshot: Dictionary = replay.frames[replay.index].trace.duplicate(true) if replay.active else trace_snapshot()
	snapshot["last_point"] = last_point
	snapshot["point"] = rallies if phase != Phase.LIVE else rallies+1
	var samples := replay.frames if replay.active else replay.current
	if replay.active:
		snapshot["replay_time"] = replay.clock
		snapshot["recorded_at"] = replay.frames[replay.index].time
	elif phase == Phase.READY and not replay.previous.is_empty() and not last_point.is_empty():
		samples = replay.previous
		snapshot["recorded_at"] = last_point.time
	var path := review.save_finding(self,{"type":"Player debug marker","time":snapshot.get("recorded_at",match_clock)},samples,Trace.MARKER_REPLAYS)
	if not path.is_empty(): snapshot["replay"] = path
	trace.write("player_marker",match_clock,snapshot,true)
	return true

func _exit_tree() -> void:
	for plant in quick_plant:plant.free()
	scouting.flush()
	pin_depth_reads.flush()
	save_pending_highlight()
	for task_id in highlight_writes: WorkerThreadPool.wait_for_task_completion(task_id)
	trace.close(match_clock)
