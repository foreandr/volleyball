extends Control

const ServeRules = preload("res://scripts/serve_rules.gd")

const CourtDimensions = preload("res://scripts/court_dimensions.gd")

const ReplayControls=preload("res://scripts/replay_controls.gd")
var live_camera:=Transform3D.IDENTITY
var live_fov:=55.
var camera_changed_in_replay:=false
var timeline:=HSlider.new()
const Xbox = preload("res://scripts/xbox_controls.gd")
const Player = preload("res://scripts/volleyball_player.gd")
const Venue = preload("res://scripts/match_venue.gd")
const Kit = preload("res://scripts/practice_kit.gd")
var world := Node3D.new()
var preview := Control.new()
var preview_player: Node3D
var camera := Camera3D.new()
var game := preload("res://scripts/volleyball_match.gd").new()
var ground: RefCounted
var board := Label.new()
var status := Label.new()
var footer := HFlowContainer.new()
var line_judges:Array[Node3D]=[]
var point_signal:=""
var official_age:=0.
var official_side:=0
var ref: Node3D
var whistle := preload("res://scripts/official_whistle.gd").new()
var authorized := false
const INCIDENT_DIRECTORY := "user://net_attack_notifications"
var incident_directory := INCIDENT_DIRECTORY
var replay_notice := ""
var replay_notice_until := 0
var signaled_rally := -1
var club_calls:Control
var setter_playbook:PanelContainer
var on_court_routes:MeshInstance3D
var route_key:=PackedInt32Array()
var club_call_rally := -1
var crowd_rally := 0
var crowd_bed:AudioStreamPlayer
var crowd_vocal:AudioStreamPlayer
const MATCH_APPLAUSE:=preload("res://assets/audio/medium_crowd_clapping.mp3")
const GASP:=preload("res://assets/audio/crowd_gasp.mp3")
var opening_applause_pending:=false
var crowd_silent:=false
var point_audio_fading:=false
var crowd_fade_delay:=0.
var crowd_cheer:AudioStreamPlayer
var crowd_roar:AudioStreamPlayer
var crowd_sound_rally:=-1
var rally_noise_age:=0.
var cheer_hold:=0.
const CROWD_BUS := &"Gym Crowd"
const BIG_CHEER:=preload("res://assets/audio/crowd_big_cheer.mp3")
const CROWD_YES:=preload("res://assets/audio/crowd_yes.mp3")
const COOL_PLAY:=preload("res://assets/audio/cool_play.mp3")
const OPEN_NET:=preload("res://assets/audio/open_net_gasp.mp3")
const SOFT_GASP:=preload("res://assets/audio/soft_group_gasp.mp3")
const HORN:=preload("res://assets/audio/serve_ambience.mp3")
const CHANT:=preload("res://assets/audio/crowd_chant.mp3")
const PRE_SERVE_LOOPS:=[HORN,preload("res://assets/audio/serve_chant.mp3"),preload("res://assets/audio/crowd_repeat.mp3"),preload("res://assets/audio/stands_crowd.mp3")]
const BOO:=preload("res://assets/audio/home_boo.mp3")
const LAUGH:=preload("res://assets/audio/crowd_laugh.mp3")
const ACE_FLYBYS:=[preload("res://assets/audio/rare_spin_ace.mp3"),preload("res://assets/audio/rare_spin_ace_alt.mp3")]
const CELEBRATION:=preload("res://assets/audio/celebration.mp3")
static var fast_aces_until_flyby:=randi_range(6,10)
const BLOCK_VOICE:=preload("res://assets/audio/stuff_block_cheer.mp3")
const SET_CLAP:=preload("res://assets/audio/set_clapper.mp3")
var contact_voice:AudioStreamPlayer
var chant_rally:=-1
var chant_attacks:=0
var crowd_loop:AudioStreamPlayer
var crowd_loop_rally:=-1
var distract_serve:=false
const TEMPO_CLAP:=preload("res://assets/audio/tempo_clap.mp3")
const CLAP_PERIOD:=1.78
const STARTING_CLAP_SPEED:=.5
var clap_speed:=STARTING_CLAP_SPEED
var loop_gap:=0.
var title_chants:=0
var challenge_reaction:=false
var challenge_zoom:Tween
var landing_ring:MeshInstance3D
var intro_home_delay:=-1.
var crowd_section:AudioStreamPlayer
var section_delay:=-1.
var toss_gasp_rally:=-1
var crowd_clap: AudioStreamPlayer
var pause_menu:Control
var crowd_court:Node3D
var team_benches:Node3D
var benches_for_rally:=-1
const CROWD_UPDATE_GROUPS := 4
const CROWD_GROUP_INTERVAL := .075/CROWD_UPDATE_GROUPS
# Strong clap transients in seconds, measured from the imported recordings.
const APPLAUSE_CONTACTS:={
	MATCH_APPLAUSE:[.225,.555,.835,1.185,1.365,1.545,1.895,2.235,2.585,2.92,3.115,3.335,3.695,3.94,4.215,4.555,4.855,5.105,5.295,5.48,5.895],
	SET_CLAP:[.195,.54,.925,1.11,1.325,1.625,1.895,2.17,2.51],
	TEMPO_CLAP:[.055],
	preload("res://assets/audio/crowd_repeat.mp3"):[.075,.295,.50,.715,.97,1.185,1.445,1.75,1.99,2.18,2.47,2.70,3.005,3.205,3.415,3.675]
}
var clap_output_latency:=0.
var crowd_clock := 0.
var crowd_next_update := CROWD_GROUP_INTERVAL
var crowd_previous_update := 0.
var crowd_group := 0
var crowd_group_updated: Array[float] = [0.,0.,0.,0.]
var club_merch_id := ""
var club_attendance := 0
var club_seat_capacity := 0
var club_excitement := 0
var merch_settled := false
const DISTANT_STANDS:=preload("res://assets/audio/distant_stands.mp3")
var stands_level_db:=-35.
var crowd_base_volume := -22.
var cinematic_replay := false
var cinematic_caption := Label.new()
var cinematic_focus := Vector3.ZERO
var cinematic_subjects:Array[Vector3]=[]
var cinematic_samples:Array[Dictionary]=[]
var cinematic_actor:=-1
var cinematic_angle:=0
var cinematic_point:=0.
var cinematic_ace:=false
const CAMERA_DEFAULTS := {"Camera orbit":0.,"Elevation":18.,"Horizontal pan":0.,"Distance":16.5,"Tilt":0.,"Field of view":55.}
var camera_settings:=CAMERA_DEFAULTS.duplicate()
var replay_event_point := -1
var replay_speed_before_cut := .25
const CROWD_HIGHLIGHTS := ["Stuff block","Bounce","Spin serve ace"]
var banner := Label.new()
var match_summary: Control
var summary_queue: Array = []
var summary_replay := false
var saving_result := false
var result_saved := false
var earned_vp := 0
var match_fans := 0
var vp_breakdown: Dictionary = {}
var game_plan: PanelContainer
var season_match := false
var exchange_started:=false
var exchange_profile: Dictionary = {}
const SchoolGradeMark:=preload("res://scripts/school_grade_mark.gd")
var teammate_grade:SchoolGradeMark
var grade_reason:Label
var clap_pose_blend := 0.0
var last_clap_closure := 0.0
var grade_vp_multiplier:Label
var grade_card:PanelContainer
var grade_progress:ProgressBar
var displayed_grade:=-1.
var last_audible_rank:=-1
var grade_revision:=-1
var grade_tone:AudioStreamPlayer
var target_grade:=100.*CareerSession.Season.MATCH_START_GRADE

var warmup: RefCounted
var warmup_skip_hold:=0.
var require_join_release:=false
var warmup_progress:ProgressBar
var running_sim:=false
var warmup_skip: Button
var fan_notice: Label
var fan_notice_until := 0
var match_fan_gain := 0
var warmup_bounce_award:=""
var warmup_fans := 0
var sub_hold: ProgressBar
var sub_hold_time := 0.
var sim_to_sub := false
var bench_card: PanelContainer
var bench_caption: Label
var bench_action: Label
var bench_glyph: TextureRect
var bench_camera_blend := 0.
var bench_fade: ColorRect
var bench_fade_text: Label
var bench_fade_amount := 0.

signal court_ready
var building_court := false

func _ready() -> void:
	building_court=DisplayServer.get_name()!="headless" and is_instance_valid(MenuPresentation.loading_screen)
	var build_started:=Time.get_ticks_usec()
	season_match=not CareerSession.season_fixture.is_empty()
	game.replay.show_analysis=not (season_match or StorySession.career_scrimmage)
	exchange_profile=CareerSession.season_substitute.duplicate(true) if season_match else {}
	game.career_waiting_for_sub=not exchange_profile.is_empty()
	add_to_group("gameplay_pause")
	if season_match or not game.external_point_reset:
		add_to_group("match_soundtrack_off")
		add_to_group("point_break_soundtrack")
	else:
		add_to_group("practice_soundtrack")
	pause_menu=MenuPresentation.attach_pause(self)
	var config:Dictionary=StorySession.match_preference("exhibition",{})
	add_child(world)
	var where:=clampi(config.get("venue",0),0,Venue.NAMES.size()-1)
	var crowd:=clampi(config.get("crowd",16),0,96)
	var club_match := not game.external_point_reset and not StorySession.career_scrimmage and StorySession.offline_clubs.size()==2
	var home_arena := {}
	if club_match:
		var home:Dictionary=StorySession.offline_clubs[0]
		home_arena=home.arena.duplicate()
		home_arena["club"]=home.name
		home_arena["tier"]=home_arena.get("tier",home.get("tier",-1))
		home_arena["color"]=home.kit
		home_arena["mark"]=home.get("mark",home.name)
		where=home.arena.venue
		club_merch_id=home.get("id","")
		var capacity:=maxi(1,int(home.arena.capacity))
		var visible_seats:=mini(Venue.CLUB_SEATS,capacity)
		var supporters:int=home.fans
		if home.has("roster_fans"):
			supporters=int(home.roster_fans)+int(StorySession.offline_clubs[1].roster_fans)
		var attendance:=clampi(home_arena.get("attendance",supporters),0,capacity)
		home_arena["attendance"]=attendance
		crowd=roundi(float(attendance)/capacity*visible_seats)
		club_attendance=attendance if home.has("roster_fans") else crowd
		club_seat_capacity=capacity if home.has("roster_fans") else visible_seats
	if StorySession.career_scrimmage: where=0
	match_fans=club_attendance if club_match else crowd
	var full_match := StorySession.offline_size==6 and StorySession.offline_away_size==6
	var court=Venue.build(world,where,crowd,full_match,home_arena)
	crowd_court=court
	var force_low := "--low-spec" in OS.get_cmdline_user_args()
	var video := StorySession.game_options
	game.low_spec=force_low or (float(video.get_value("video","render_scale",0.))==.8 and int(video.get_value("video","msaa",-1))==0 and float(video.get_value("video","lod_threshold",1.))>=4.)
	if game.low_spec:
		Venue.batch_seated_fans(court)
		for light in world.find_children("*","Light3D",true,false):
			light.shadow_enabled=false
		if force_low:
			var viewport:=get_viewport()
			viewport.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
			viewport.scaling_3d_scale=minf(.65,720./maxf(1.,viewport.get_visible_rect().size.y))
			viewport.msaa_3d=Viewport.MSAA_DISABLED
			viewport.mesh_lod_threshold=4.
			world.tree_exiting.connect(func(): StorySession.apply_render_quality(viewport))
		print("Low-spec match rendering enabled")
	game.court_ends_changed.connect(set_court_ends)
	build_officials(court)
	MenuPresentation.court_load_stage(60,"Preparing teams")
	var venue_ready:=Time.get_ticks_usec()
	if building_court: await get_tree().process_frame
	world.add_child(camera)
	camera.current=true
	for key in camera_settings:
		var fallback: float=camera_settings[key]
		if key=="Field of view":
			fallback=float(StorySession.game_options.get_value("tryout_camera",key,fallback))
		camera_settings[key]=float(StorySession.game_options.get_value("match_camera",key,fallback))
	apply_match_camera()
	add_child(preview)
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_player=Player.new()
	world.add_child(preview_player)
	ground=preload("res://scripts/preview_player_control.gd").new(self,true)
	var away:=StorySession.offline_controller==1
	game.venue_home_side=int(away)
	if court.has_method("set_match_score"):
		game.venue_scoreboard=court
	game.exhibition=true
	game.spectator=StorySession.offline_controller==-1
	game.track_match_report=not game.external_point_reset
	if StorySession.career_scrimmage and not StorySession.offline_roster.is_empty():
		var chosen_role:=game.Formation.ROLES.find(StorySession.offline_roster[0].get("position",""))
		if chosen_role>=0:
			# Start in zone four so the next side-outs go through three and two.
			game.opening_setter_zone=posmod(3-chosen_role,6)+1
	game.foot_fault_called.connect(func():
		whistle.sound.stream=whistle.short_chirp
		whistle.sound.play())
	if game.lab_incidents: game.incident_detected.connect(handle_incident,CONNECT_DEFERRED)
	game.side_names=["Away","Home"] if away else ["Home","Away"]
	if club_match:
		for side in 2: game.side_names[side]=StorySession.offline_clubs[1-side if away else side].name
	game.win_score=5 if StorySession.career_scrimmage else clampi(config.get("points",21),1,99)
	if club_match:
		game.win_score=StorySession.club_match_points
		game.sets_to_win=(StorySession.club_best_of+1)/2
	game.gym_wall_contacts=where==0
	if DisplayServer.get_name()!="headless":
		game.scouting.open("user://scouting_lab.cfg" if game.external_point_reset else "user://scouting_matches.cfg")
		if not game.external_point_reset:
			game.scouting.import_previous("user://scouting_exhibition.cfg")
			for file in DirAccess.get_files_at("user://"):
				if file.begins_with("scouting_career_") and file.ends_with(".cfg"):
					game.scouting.import_previous("user://"+file)
	if season_match:
		game.league_ball_tier=int(home_arena.get("tier",-1))
		var season:=CareerSession.season_world()
		for club:Dictionary in StorySession.offline_clubs:
			for id:String in club.roster:
				var athlete:Dictionary=season.players[id]
				var scout_id:String=athlete.profile.get("scouting_id","")
				if not scout_id.is_empty():
					game.scouting.league_history[scout_id]=athlete.get("simulated_scouting",{})
					game.scouting.season_kills[scout_id]=athlete.get("season",{})
	world.add_child(game)
	game.career_milestone.connect(enqueue_milestone)
	build_hud()
	game.configure(preview_player,board,status,"Offline",StorySession.offline_away_size if away else StorySession.offline_size,false,false,StorySession.offline_size if away else StorySession.offline_away_size)
	opening_rotation_pending=season_match and game.six_on_six() and not game.career_waiting_for_sub and not game.spectator
	if opening_rotation_pending:
		next_rotation=posmod(3-game.lineup_role(0),6)+1
	if not season_match: MenuPresentation.populate_match_lineup(game)
	MenuPresentation.court_load_stage(85,"Preparing match")
	var roster_ready:=Time.get_ticks_usec()
	if building_court: await get_tree().process_frame
	game.replay.speed=.25
	game.set_ball_sound(true)
	game.update_score()
	game.held_input.visible=show_match_debug_controls()
	game.held_input.set_process(game.held_input.visible)
	game.serve_style=3
	game.set_serve_style(3)
	if club_match:
		team_benches=preload("res://scripts/team_benches.gd").new()
		team_benches.name="TeamBenches"
		world.add_child(team_benches)
		team_benches.configure(court,game,StorySession.offline_clubs)
		if int(home_arena.get("tier",-1)) in [1,2]: team_benches.add_commentary_desk(court)
	if match_fans>0:
		crowd_base_volume=clampf(-28.+10.*log(float(match_fans))/log(10.),-28.,-2.)
		stands_level_db=clampf(-43.+7.*log(float(match_fans))/log(10.),-43.,-14.)
		if int(home_arena.get("tier",-1)) == 2:
			stands_level_db += 6.*smoothstep(800.,5000.,float(match_fans))
		clap_output_latency=AudioServer.get_output_latency()
		prepare_crowd_bus()
		AudioServer.set_bus_mute(AudioServer.get_bus_index(CROWD_BUS),false)
		crowd_vocal=make_crowd_player(GASP)
		crowd_clap=make_crowd_player(MATCH_APPLAUSE)
		crowd_section=make_crowd_player(CROWD_YES)
		crowd_loop=make_crowd_player(HORN)
		prepare_crowd_bus(&"Rally Voices")
		contact_voice=make_crowd_player(preload("res://assets/audio/rally_bump.mp3"))
		contact_voice.bus=&"Rally Voices"
		game.crowd_contact.connect(on_crowd_contact)
		opening_applause_pending=true
		crowd_cheer=make_crowd_player(BIG_CHEER)
		crowd_roar=make_crowd_player(CELEBRATION)
		crowd_bed=make_crowd_player(DISTANT_STANDS)
		crowd_bed.volume_db=-60.
		crowd_sound_rally=game.rallies
	if full_match and (club_match or season_match or StorySession.career_scrimmage or (game.manual and game.manual.playbook_enabled())):
		club_calls=preload("res://scripts/pre_serve_calls.gd").new()
		club_calls.scrimmage=season_match or StorySession.career_scrimmage
		club_calls.setter_only=not club_match and not club_calls.scrimmage
		add_child(club_calls)
	if full_match and game.manual:
		setter_playbook=preload("res://scripts/setter_playbook_card.gd").new()
		add_child(setter_playbook)
		if club_calls: club_calls.stack_above(setter_playbook)
	if StorySession.CAREER_MATCH_WARMUP_ENABLED and season_match and game.six_on_six():
		warmup=preload("res://scripts/career_match_warmup.gd").new()
		banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		banner.offset_left=-480
		banner.offset_right=-24
		banner.offset_top=56
		banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		status.hide()
		warmup_skip=Button.new()
		warmup_skip.text="Hold A to start match"
		warmup_skip.focus_mode=Control.FOCUS_NONE
		warmup_skip.custom_minimum_size=Vector2(200,44)
		add_child(warmup_skip)
		warmup_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		warmup_skip.offset_left=22
		warmup_skip.offset_right=310
		warmup_skip.offset_top=-113
		warmup_skip.offset_bottom=-69
		warmup_progress=ProgressBar.new()
		warmup_skip.add_child(warmup_progress)
		warmup_progress.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		warmup_progress.offset_top=-5
		warmup_progress.show_percentage=false
		warmup_progress.max_value=2.
		warmup_progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
		warmup_skip.pressed.connect(skip_warmup)
		warmup.start(self,bool(StorySession.match_preference("skip_warmup",false)))
	refresh_prompts()
	if DisplayServer.get_name()!="headless":
		var setup_ready:=Time.get_ticks_usec()
		var stages:={"venue_ms":(venue_ready-build_started)*.001,
			"roster_ms":(roster_ready-venue_ready)*.001,
			"finish_setup_ms":(setup_ready-roster_ready)*.001,
			"venue":where,"crowd":int(court.get_meta("bowl_attendance",crowd)),"players":game.players.size()}
		RenderingServer.frame_post_draw.connect(log_match_startup.bind(stages,setup_ready),CONNECT_ONE_SHOT)

	if season_match:
		checkpoint_file=CareerSession.checkpoint_path(CareerSession.season_fixture)
		restore_checkpoint()
		InteractionTrace.record("career_match_loaded",{"rallies":game.rallies,"low_spec":game.low_spec,"debug":OS.is_debug_build()})
		MenuPresentation.populate_match_lineup(game)
		game.set_completed.connect(write_checkpoint)
	building_court=false
	court_ready.emit()

func log_match_startup(stages:Dictionary,setup_ready:int) -> void:
	stages["first_draw_wait_ms"]=(Time.get_ticks_usec()-setup_ready)*.001
	InteractionTrace.record("match_startup",stages)

func match_camera_value(key:String) -> float:
	return float(camera_settings[key])

func set_match_camera(key:String,value:float,save:bool) -> void:
	camera_settings[key]=value
	if game.replay.active: camera_changed_in_replay=true
	else: apply_match_camera()
	if save:
		StorySession.game_options.set_value("match_camera",key,value)
		StorySession.save_options()

func apply_match_camera() -> void:
	camera.transform=match_camera_transform()
	camera.fov=camera_settings["Field of view"]

func match_camera_transform() -> Transform3D:
	var focus:=Vector3(0,.90,.40)
	var yaw:=deg_to_rad(camera_settings["Camera orbit"])
	var pitch:=deg_to_rad(camera_settings.Elevation)
	var radius:float=camera_settings.Distance
	var eye:=focus+Vector3(sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))*radius
	if crowd_court and crowd_court.has_method("indoor_eye"):
		eye=world.to_local(crowd_court.indoor_eye(world.to_global(focus),world.to_global(eye)))
	var transform:=Transform3D(Basis.IDENTITY,eye).looking_at(focus)
	transform.basis=transform.basis.rotated(Vector3.UP,-deg_to_rad(camera_settings["Horizontal pan"]))
	transform.basis*=Basis(Vector3.BACK,deg_to_rad(camera_settings.Tilt))
	transform.origin+=serve_shift
	return transform

# The view backs up and slides across with a server who leaves the usual spot.
var serve_shift:=Vector3.ZERO
const SERVE_PULL_LIMIT := 11.

func serve_shift_needed() -> Vector3:
	var view:=match_camera_transform()
	view.origin-=serve_shift
	var ahead:=-view.basis.z.slide(Vector3.UP).normalized()
	# Side-on and far-end presets already see the whole serving area.
	if ahead.z<.75: return Vector3.ZERO
	var feet:Vector3=game.human.position
	var size:=camera.get_viewport().get_visible_rect().size
	var tall:=tan(deg_to_rad(camera_settings["Field of view"])*.5)*.97
	var wide:=tall*size.x/maxf(size.y,1.)*.93
	var across:=Vector3(signf(feet.x),0.,0.)
	var shift:=Vector3.ZERO
	for step in int(SERVE_PULL_LIMIT/.1)+1:
		shift=-ahead*step*.1+across*minf(step*.05,absf(feet.x)*.4)
		var seen:=true
		for height in [0.,2.1]:
			var point:Vector3=(feet+Vector3.UP*height-view.origin-shift)*view.basis
			if point.z>-.5 or absf(point.y)>-point.z*tall or absf(point.x)+.45>-point.z*wide:
				seen=false
				break
		if seen: break
	return shift

func follow_deep_server(delta:float) -> void:
	if game.replay.active or cinematic_replay or bench_camera_blend>0. or warmup or sim_to_sub: return
	var serving:bool=game.manual!=null and game.service_team==0 and game.is_human(game.server_index()) and game.phase==game.Phase.READY
	if crowd_court.has_method("open_corner"): crowd_court.open_corner(game.human.global_position,serving or (game.phase==game.Phase.LIVE and game.human.position.z<-5. and game.service_team==0))
	var goal:=Vector3.ZERO
	if serving:
		# Hold still from the toss to contact.
		if game.serve_pending: return
		goal=serve_shift_needed()
	elif serve_shift==Vector3.ZERO: return
	elif game.phase==game.Phase.LIVE:
		goal=serve_shift_needed().limit_length(serve_shift.length())
	serve_shift=serve_shift.lerp(goal,1.-exp(-delta*(7. if serving else 2.5)))
	if serve_shift.distance_to(goal)<.004: serve_shift=goal
	camera.transform=match_camera_transform()

func restore_live_camera() -> void:
	if challenge_zoom: challenge_zoom.kill()
	if is_instance_valid(landing_ring): landing_ring.queue_free()
	if team_benches: team_benches.end_challenge_stand()
	if is_in_group("replay_soundtrack"): remove_from_group("replay_soundtrack")
	MenuPresentation.refresh_music()
	if camera_changed_in_replay:
		camera_changed_in_replay=false
		apply_match_camera()
	else:
		camera.global_transform=live_camera
		camera.fov=live_fov

var ends_reversed:=false

func set_court_ends(reversed:bool) -> void:
	if ends_reversed==reversed: return
	ends_reversed=reversed
	var turn:=Transform3D(Basis(Vector3.UP,PI),Vector3(0.,0.,2.*CourtDimensions.NET_Z))
	var net:Node3D=crowd_court.get_node("DynamicNet")
	var net_pose:=net.global_transform
	crowd_court.transform=turn if reversed else Transform3D.IDENTITY
	net.global_transform=net_pose
	if crowd_court.has_method("back_wall_limit"): game.back_wall=crowd_court.back_wall_limit()
	for node in world.get_children():
		if node is Light3D: node.transform=turn*node.transform
	if team_benches: team_benches.switch_ends(crowd_court.transform)
	if not game.replay.active: apply_match_camera()

func build_officials(court:Node3D) -> void:
	var stand_x := CourtDimensions.HALF_WIDTH+1.16
	var stand:=StandardMaterial3D.new()
	var trim:Color=court.get_meta("equipment_color",Color("395565"))
	stand.albedo_color=trim
	for rung in 4:
		court.box("Stand ladder rung",Vector3(.05,.035,.72),Vector3(stand_x+.42,.23+rung*.25,4.),stand)
	if court.get_meta("padded_equipment",false):
		court.box("Stand safety pad",Vector3(.14,1.18,.87),Vector3(stand_x-.48,.67,4.),court.material(trim.lightened(.16).to_html(false)))
		court.box("Stand rear rail",Vector3(.055,.055,.85),Vector3(stand_x+.42,2.03,4.),stand)
		for z in [3.6,4.4]: court.box("Rail upright",Vector3(.045,.77,.045),Vector3(stand_x+.42,1.66,z),stand)
	court.box("Referee platform",Vector3(1.1,.14,1.05),Vector3(stand_x,1.28,4),stand)
	for x in [stand_x-.42,stand_x+.42]:
		for z in [3.62,4.38]:
			court.box("Platform leg",Vector3(.06,1.26,.06),Vector3(x,.64,z),stand)
	ref=official(Vector3(stand_x,1.36,4),-PI/2,false,0)
	ref.animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	whistle.fit_whistle(ref.skeleton)
	whistle.sound.volume_db=0.
	official(Vector3(-CourtDimensions.HALF_WIDTH-1.20,.045,4),PI/2,false,1)
	var variant := 2
	for pos in [Vector3(-CourtDimensions.HALF_WIDTH-.45,.045,-5.6),Vector3(CourtDimensions.HALF_WIDTH+.45,.045,13.6)]:
		var judge=official(pos,atan2(-pos.x,4-pos.z),true,variant)
		line_judges.append(judge)
		variant+=1
		var grip:=BoneAttachment3D.new()
		judge.skeleton.add_child(grip)
		grip.bone_name="hand_r"
		var flag:=MeshInstance3D.new()
		var cloth:=BoxMesh.new()
		cloth.size=Vector3(.26,.24,.012)
		flag.mesh=cloth
		var red:=StandardMaterial3D.new()
		red.albedo_color=Color("e54336")
		flag.material_override=red
		grip.add_child(flag)
		flag.position=Vector3(.10,-.14,0)
		judge.set_meta("flag_mesh",flag)

func official(pos:Vector3,yaw:float,line_judge:bool,variant:int) -> Node3D:
	var person:=Player.new()
	person.background_actor=true
	crowd_court.add_child(person)
	person.position=pos
	person.rotation.y=yaw
	Kit.apply_official(person,line_judge,variant)
	person.get_node("DirectionArrows").hide()
	person.play_action("base/Idle",0)
	person.animator.advance(0)
	person.animator.pause()
	return person

func build_hud() -> void:
	if show_match_debug_controls(): build_match_debug_controls()
	var plate:=PanelContainer.new()
	plate.name="MatchScoreCorner"
	plate.position=Vector2(6,44)
	plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel",MenuPresentation.box(Color("091522f7"),Color("54cbb8"),3))
	add_child(plate)
	var box:=VBoxContainer.new()
	plate.add_child(box)
	var format:="MATCH   ·   %dv%d   ·   FIRST TO %d"%[StorySession.offline_size,StorySession.offline_away_size,game.win_score]
	if game.sets_to_win>1: format+="   ·   BEST OF %d"%(2*game.sets_to_win-1)
	MenuPresentation.section_label(box,format).add_theme_font_size_override("font_size",11)
	box.add_child(board)
	if not game.external_point_reset:
		build_score_rows(box)
		board.hide()
	board.add_theme_font_size_override("font_size",24)
	if game.sets_to_win>1:
		game.sets_label=Label.new()
		box.add_child(game.sets_label)
		game.sets_label.visible=score_rows.is_empty()
	box.add_child(status)
	status.add_theme_font_size_override("font_size",12)
	if season_match:
		grade_tone=AudioStreamPlayer.new()
		grade_tone.volume_db=-9.
		add_child(grade_tone)
		grade_card=PanelContainer.new()
		add_child(grade_card)
		grade_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		grade_card.offset_left=-185
		grade_card.offset_right=-5
		grade_card.offset_top=5
		grade_card.add_theme_stylebox_override("panel",MenuPresentation.box(Color("112433ed"),Color("5fb9ad"),2))
		var grade_stack:=VBoxContainer.new()
		grade_card.add_child(grade_stack)
		var grade_row:=HBoxContainer.new()
		grade_stack.add_child(grade_row)
		MenuPresentation.section_label(grade_row,"Teammate grade")
		teammate_grade=MenuPresentation.grade_badge("—",32)
		grade_row.add_child(teammate_grade)
		grade_progress=ProgressBar.new()
		grade_progress.custom_minimum_size=Vector2(142,9)
		grade_progress.max_value=1.
		grade_progress.step=.001
		grade_progress.show_percentage=false
		grade_stack.add_child(grade_progress)
		var vp_row := HBoxContainer.new()
		grade_stack.add_child(vp_row)
		grade_vp_multiplier=MenuPresentation.vp_amount(vp_row,"",14)
		grade_reason=MenuPresentation.section_label(grade_stack,"")
		grade_reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		grade_reason.hide()
		grade_card.hide()
		fan_notice=MenuPresentation.section_label(box,"")
		fan_notice.hide()
		build_bench_card()
	var replay_layout:=MenuPresentation.match_prompt_rail(self,footer)
	replay_layout.add_child(timeline)
	timeline.focus_mode=Control.FOCUS_NONE
	timeline.step=.001
	timeline.hide()
	timeline.value_changed.connect(func(value:float):
		if game.replay.active:
			game.replay.playing=false
			game.replay.seek(game,value))
	add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	banner.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	banner.offset_top=65
	banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size",28)
	banner.add_theme_constant_override("outline_size",6)
	banner.hide()
	add_child(cinematic_caption)
	cinematic_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	cinematic_caption.offset_left=24
	cinematic_caption.offset_top=-91
	cinematic_caption.offset_bottom=-57
	cinematic_caption.add_theme_font_size_override("font_size",22)
	cinematic_caption.add_theme_constant_override("outline_size",6)
	cinematic_caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cinematic_caption.hide()

func show_match_debug_controls() -> bool:
	return game.external_point_reset

func build_bench_card() -> void:
	bench_card=PanelContainer.new()
	bench_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bench_card.add_theme_stylebox_override("panel",MenuPresentation.box(Color("0c1c2aef"),Color("68d7bd"),3))
	add_child(bench_card)
	bench_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bench_card.offset_left=22
	bench_card.offset_right=350
	bench_card.offset_top=-128
	bench_card.offset_bottom=-42
	var stack := VBoxContainer.new()
	bench_card.add_child(stack)
	bench_caption=MenuPresentation.section_label(stack,"On the bench")
	bench_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var prompt := HBoxContainer.new()
	prompt.alignment=BoxContainer.ALIGNMENT_CENTER
	stack.add_child(prompt)
	bench_glyph=TextureRect.new()
	bench_glyph.texture=Xbox.glyph(JOY_BUTTON_A)
	bench_glyph.custom_minimum_size=Vector2(29,29)
	bench_glyph.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	bench_glyph.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bench_glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
	prompt.add_child(bench_glyph)
	bench_action=Label.new()
	bench_action.add_theme_font_size_override("font_size",24)
	prompt.add_child(bench_action)
	sub_hold=ProgressBar.new()
	sub_hold.show_percentage=false
	sub_hold.max_value=.65
	sub_hold.custom_minimum_size.y=8
	sub_hold.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(sub_hold)
	bench_card.hide()
	bench_fade=ColorRect.new()
	add_child(bench_fade)
	bench_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bench_fade.color=Color("09131f")
	bench_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bench_fade.z_index=95
	bench_fade_text=Label.new()
	bench_fade_text.text="Simulating to substitution…"
	bench_fade_text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	bench_fade_text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	bench_fade_text.add_theme_font_size_override("font_size",27)
	bench_fade.add_child(bench_fade_text)
	bench_fade_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bench_fade.hide()

func build_match_debug_controls() -> void:
	var actions := HBoxContainer.new()
	add_child(actions)
	actions.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	actions.offset_left = -16
	actions.offset_right = -16
	actions.offset_top = 44
	actions.offset_bottom = 72
	actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	actions.add_theme_constant_override("separation",8)
	if StorySession.offline_size==6 and StorySession.offline_away_size==6:
		var plan_button := Button.new()
		plan_button.text="Game plan"
		actions.add_child(plan_button)
		game_plan=preload("res://scripts/match_game_plan.gd").new()
		add_child(game_plan)
		plan_button.pressed.connect(func():
			if game_plan.visible: game_plan.hide()
			else: open_game_plan())
	var pause:=Button.new()
	pause.text="Pause"
	actions.add_child(pause)
	pause.pressed.connect(pause_menu.show)

var checkpoint_file:=""
const MATCH_FIELDS := ["score","sets_won","rallies","opening_service_team","opening_setter_zone","setter_zones","service_team","server_slot","match_clock","last_point","lost_point_runs","between_sets","career_waiting_for_sub","career_stat_lines","rotation_stats","scored_31"]
const ENERGY_FIELDS := ["match_capacity_fraction","value","rested_capacity","spent_total","exhausted","delay"]

func capture_energy(energy) -> Dictionary:
	var result:={}
	for key in ENERGY_FIELDS: result[key]=energy.get(key)
	return result

# Record the roster moves as slot exchanges so checkpoint restoration can replay them in order.
var temporary_bench_slot := -1
var temporary_bench_until := -1
var last_performance_bench := -8
var coach_subs:Array=[]
var coach_sub_set:=[-1,-1]

func apply_coach_sub(side:int,index:int,reserve_slot:int) -> void:
	var player=game.players[index]
	var reserve=team_benches.teams[side].reserves[reserve_slot]
	var outgoing:Dictionary=player.base_attributes.duplicate(true)
	var energy=player.stamina
	player.stamina=reserve.stamina
	reserve.stamina=energy
	player.apply_profile(reserve.base_attributes.duplicate(true))
	reserve.apply_profile(outgoing)
	if game.active_identities.has(index):
		var identity:int=game.active_identities[index]
		game.middle_profiles[side][identity]=player.base_attributes.duplicate(true)
		game.middle_stamina[side][identity]=player.stamina
	team_benches.teams[side].identity=-1

func coach_line_changes() -> void:
	if not season_match or not team_benches or game.phase==game.Phase.FINISHED: return
	var set_index:int=game.match_report.sets.size()-int(game.between_sets)
	var sheet:Dictionary=game.match_report.sets.back() if game.between_sets else game.match_report.current
	for side in 2:
		if coach_sub_set[side]==set_index: continue
		var largest:=2
		var slot:=-1
		var choice:=-1
		for index:int in game.slots_for(side):
			if index==0: continue # The career athlete uses the controlled substitution and bench-camera flow.
			var stats:Dictionary=sheet.stats.get("%d:%s"%[side,game.scouting_id(index)],{})
			var deficit:=int(stats.get("errors",0))+int(stats.get("shank",0))+int(stats.get("missed_assignments",0))-int(stats.get("kills",0))-int(stats.get("blocks",0))-int(stats.get("aces",0))
			if deficit<=largest: continue
			var group=CareerSession.Season.RoleGroups.get(game.players[index].base_attributes.get("position",""))
			if group==null: continue
			for j in team_benches.teams[side].reserves.size():
				var candidate:Dictionary=team_benches.teams[side].reserves[j].base_attributes
				if candidate.get("scouting_id","")==exchange_profile.get("scouting_id","reserved") or str(candidate.get("scouting_id","")).begins_with("career:"): continue
				if CareerSession.Season.RoleGroups.get(candidate.get("position",""))!=group: continue
				slot=index
				choice=j
				largest=deficit
				break
		if slot<0: continue
		apply_coach_sub(side,slot,choice)
		coach_subs.append([side,slot,choice])
		coach_sub_set[side]=set_index
	team_benches.update_lineup()

func write_checkpoint() -> void:
	if checkpoint_file.is_empty() or result_saved: return
	coach_line_changes()
	var state:={"coach_subs":coach_subs,"coach_sub_set":coach_sub_set,"performance_bench":[temporary_bench_slot,temporary_bench_until,last_performance_bench]}
	for key in MATCH_FIELDS: state[key]=game.get(key)
	state.finished=game.phase==game.Phase.FINISHED
	state.last_timeout=last_timeout_rally
	state.challenge_counts=challenges_left
	state.challenge_set=challenge_set
	state.opening=opening_rotation_pending
	state.energy=[]
	state.middle_energy=[]
	for player in game.players: state.energy.append(capture_energy(player.stamina))
	for team in game.middle_stamina:
		var reserves:={}
		for id in team: reserves[id]=capture_energy(team[id])
		state.middle_energy.append(reserves)
	state.loading_rosters=MenuPresentation.active_loading_rosters(game)
	state.portraits=game.report_portraits
	state.report={"players":game.match_report.players,"sets":game.match_report.sets,"current":game.match_report.current,"winner":game.match_report.winner}
	var config:=ConfigFile.new()
	config.set_value("match","v1",state)
	if config.save(checkpoint_file+".tmp")!=OK or DirAccess.rename_absolute(checkpoint_file+".tmp",checkpoint_file)!=OK:
		push_error("Failed to save match checkpoint")

func restore_checkpoint() -> void:
	var config:=ConfigFile.new()
	if not FileAccess.file_exists(checkpoint_file) or config.load(checkpoint_file)!=OK: return
	var state:Dictionary=config.get_value("match","v1",{})
	if state.is_empty(): return
	opening_applause_pending=false
	for key in MATCH_FIELDS: game.set(key,state[key])
	for key in state.report: game.match_report.set(key,state.report[key])
	game.report_portraits=state.get("portraits",{})
	last_timeout_rally=state.last_timeout
	challenges_left=state.get("challenge_counts",Vector2i(CHALLENGES_PER_SET,CHALLENGES_PER_SET))
	challenge_set=int(state.get("challenge_set",-1))
	var bench_state: Array=state.get("performance_bench",[-1,-1,-8])
	temporary_bench_slot=bench_state[0]
	temporary_bench_until=bench_state[1]
	last_performance_bench=bench_state[2]
	if (not game.career_waiting_for_sub or temporary_bench_slot>=0) and not exchange_profile.is_empty():
		if team_benches and team_benches.teams[0].has("reserve"):
			team_benches.teams[0].reserve.apply_profile(game.players[0].base_attributes)
		game.players[0].apply_profile(exchange_profile)
		if game.controlled_identity in [2,5,6]: game.middle_profiles[0][game.controlled_identity]=exchange_profile
	coach_subs=state.get("coach_subs",[])
	coach_sub_set=state.get("coach_sub_set",[-1,-1])
	for swap:Array in coach_subs: apply_coach_sub(swap[0],swap[1],swap[2])
	var set_break:bool=game.between_sets
	game.between_sets=false
	game.begin_point()
	for i in game.players.size():
		if game.active_identities.has(i): continue
		for key in ENERGY_FIELDS:
			if state.energy[i].has(key): game.players[i].stamina.set(key,state.energy[i][key])
	for side in game.middle_stamina.size():
		for id in game.middle_stamina[side]:
			for key in ENERGY_FIELDS:
				if state.middle_energy[side][id].has(key): game.middle_stamina[side][id].set(key,state.middle_energy[side][id][key])
	game.between_sets=set_break
	if set_break: game.phase=game.Phase.DEAD
	if state.finished:
		game.phase=game.Phase.FINISHED
		game.dead_age=1.25
	set_court_ends(game.reversed_court_ends())
	crowd_rally=game.rallies
	replay_event_point=game.rallies
	opening_rotation_pending=state.opening
	game.update_score()

func restart_activity() -> void:
	if not checkpoint_file.is_empty() and FileAccess.file_exists(checkpoint_file):
		if DirAccess.remove_absolute(checkpoint_file)!=OK: return
	checkpoint_file=""
	MenuPresentation.load_scene(scene_file_path)

var score_rows: Array[PanelContainer]=[]
var point_labels: Array[Label]=[]
var set_tracks: Array[HBoxContainer]=[]
var timeout_labels: Array[Label]=[]
var score_rally := -1
var opening_rotation_pending := false
var next_rotation := 1

func build_rotation_stats(parent:Container) -> void:
	for side in 2:
		MenuPresentation.section_label(parent,game.side_names[side])
		var table:=GridContainer.new()
		table.columns=6
		table.add_theme_constant_override("h_separation",12)
		parent.add_child(table)
		for title in ["Rotation","To 4","Middle","Right","Pipe","Middle kills"]:
			var heading:=Label.new()
			heading.text=title
			table.add_child(heading)
		for zone in range(1,7):
			var row:Dictionary=game.rotation_row(side,zone)
			var values:=["S%d"%zone,row.sets.get("left",0),row.sets.get("middle",0),row.sets.get("right",0),row.sets.get("pipe",0),row.kills.get("middle",0)]
			for value in values:
				var cell:=Label.new()
				cell.text=str(value)
				cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				if zone==game.setter_zones[side]: cell.modulate=Color("ffc460")
				table.add_child(cell)

var rotation_panel:PanelContainer
var rotation_positions:Array[Label]=[]
var rotation_faces:Array[TextureRect]=[]
var rotation_title:Label
var rotation_service:Label
var rotation_assignment:Label
var rotation_hold:BreakPrompt
var rotation_display_key:=Vector3i(-1,-1,-1)

func rotation_label(parent:Control, caption:String, points:int, ink:Color) -> Label:
	var label:=Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",ink)
	parent.add_child(label)
	return label

func build_rotation_card() -> void:
	rotation_panel=PanelContainer.new()
	var hud:=CanvasLayer.new()
	hud.layer=12
	add_child(hud)
	hud.add_child(rotation_panel)
	rotation_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rotation_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	rotation_panel.offset_left=-294
	rotation_panel.offset_right=294
	rotation_panel.offset_top=-238
	rotation_panel.offset_bottom=-20
	var surface:=StyleBoxFlat.new()
	surface.bg_color=Color("102331")
	surface.border_color=Color("67d8c6")
	surface.border_width_top=3
	surface.set_corner_radius_all(7)
	surface.shadow_size=5
	surface.shadow_color=Color(0,0,0,.4)
	surface.content_margin_left=16
	surface.content_margin_right=16
	surface.content_margin_top=10
	surface.content_margin_bottom=8
	rotation_panel.add_theme_stylebox_override("panel",surface)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",6)
	rotation_panel.add_child(stack)
	var header:=HBoxContainer.new()
	stack.add_child(header)
	var title:=rotation_label(header,"Starting rotation",20,Color.WHITE)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rotation_service=rotation_label(header,"",16,Color.WHITE)
	var body:=HBoxContainer.new()
	body.add_theme_constant_override("separation",16)
	stack.add_child(body)
	var court:=Control.new()
	court.custom_minimum_size=Vector2(402,112)
	body.add_child(court)
	court.draw.connect(func():
		var bounds:=Rect2(Vector2(1,3),court.size-Vector2(2,4))
		court.draw_rect(bounds,Color("204955"))
		court.draw_rect(bounds,Color("639092"),false,1)
		court.draw_line(Vector2(1,3),Vector2(court.size.x-1,3),Color("cbefdf"),3)
		court.draw_line(Vector2(1,38),Vector2(court.size.x-1,38),Color("527981"),1))
	for i in 6:
		var face:=TextureRect.new()
		face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.position=Vector2(4+(i%3)*132,8+int(i/3)*52)
		face.size=Vector2(36,40)
		court.add_child(face)
		rotation_faces.append(face)
		var marker:=rotation_label(court,"",13,Color.WHITE)
		marker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		marker.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		marker.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		marker.position=face.position+Vector2(37,0)
		marker.size=Vector2(92,40)
		rotation_positions.append(marker)
	var details:=VBoxContainer.new()
	details.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_child(details)
	rotation_title=rotation_label(details,"",24,Color.WHITE)
	rotation_assignment=rotation_label(details,"",15,Color("ffd080"))
	var footer:=HBoxContainer.new()
	footer.alignment=BoxContainer.ALIGNMENT_CENTER
	stack.add_child(footer)
	if Xbox.keyboard_prompts(): rotation_label(footer,"Arrows to rotate",15,Color.WHITE)
	else: Xbox.prompts(footer,[["D-pad Left/Right","Rotate"]])
	rotation_hold=BreakPrompt.new()
	footer.add_child(rotation_hold)
	rotation_hold.caption.text="Hold to start"

func show_rotation_card() -> void:
	if not rotation_panel: build_rotation_card()
	rotation_panel.show()
	rotation_hold.set_fraction(break_hold/.55)
	var set_number:int=1+game.sets_won.x+game.sets_won.y
	var server:int=game.next_set_service_team() if game.between_sets else game.service_team
	var key:=Vector3i(next_rotation,set_number,server)
	if key==rotation_display_key: return
	rotation_display_key=key
	rotation_service.text="We serve first" if server==0 else "We receive first"
	rotation_service.modulate=Color("83e1c4") if server==0 else Color("a6ceff")
	rotation_title.text="S%d"%next_rotation
	for i in game.slots_for(0):
		var zone:int=game.Formation.zone(game.lineup_role(i),next_rotation)
		var slot: int=[4,3,2,5,6,1].find(zone)
		var actor=game.players[i]
		var profile:Dictionary=actor.base_attributes
		var role:int=game.lineup_role(i)
		var position:String=game.Formation.SHORT[role]
		if role in [2,5]:
			var identity:=6 if game.Formation.back_row_libero(role,next_rotation) and not (server==0 and zone==1) else role
			profile=game.middle_profiles[0][identity]
			if identity==6: position="L"
		var kit:Color=actor.team_color
		if position=="L": kit=Color("f9f1cb") if kit.get_luminance()<.52 else Color("172c48")
		rotation_faces[slot].texture=SchoolHeadshots.request(profile,0,kit,false,actor.shirt_fabric.get_shader_parameter("club_accent"))
		var label:=rotation_positions[slot]
		var parts:=str(profile.get("name",actor.display_name)).split(" ",false)
		label.text="%s\n%s · %d"%[parts[-1] if not parts.is_empty() else "",position,zone]
		var badge:=StyleBoxFlat.new()
		badge.bg_color=Color("ffd080") if i==0 else Color("142e3c")
		badge.set_corner_radius_all(14)
		label.add_theme_stylebox_override("normal",badge)
		label.add_theme_color_override("font_color",Color("192a33") if i==0 else Color("eaf4f4"))
		if i==0: rotation_assignment.text="Zone %d  /  %s"%[zone,"Front" if zone in [2,3,4] else "Back"]

var baseline_reached:=false
var break_age := 0.
var break_hold := 0.
var break_camera := Transform3D.IDENTITY

func build_score_rows(box: VBoxContainer) -> void:
	for side in 2:
		var club: Dictionary={"name":game.side_names[side]}
		if StorySession.offline_clubs.size()==2 and not game.external_point_reset:
			club=StorySession.offline_clubs[side if game.venue_home_side==0 else 1-side]
		var row:=PanelContainer.new()
		row.add_theme_stylebox_override("panel",MenuPresentation.box(Color("152b3c"),club.get("kit",Color("68d7bd")),3))
		box.add_child(row)
		score_rows.append(row)
		var strip:=HBoxContainer.new()
		strip.add_theme_constant_override("separation",5)
		row.add_child(strip)
		strip.add_child(preload("res://scripts/editor_art.gd").logo(club,20.))
		var nameplate:=Label.new()
		var full_name:String=game.side_names[side]
		var city:=str(club.get("city",full_name.get_slice(" ",0)))
		nameplate.text=city.left(1)+". "+full_name.trim_prefix(city+" ") if full_name.begins_with(city+" ") else full_name
		nameplate.tooltip_text=full_name
		if side==0 and not game.spectator:
			var badge:=Label.new()
			badge.text="YOUR TEAM"
			badge.add_theme_font_size_override("font_size",9)
			badge.modulate=Color("80f6cc")
			strip.add_child(badge)
		nameplate.custom_minimum_size.x=74
		nameplate.add_theme_font_size_override("font_size",14)
		nameplate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		strip.add_child(nameplate)
		for group in [timeout_labels,point_labels]:
			var label:=Label.new()
			strip.add_child(label)
			group.append(label)
		timeout_labels[side].add_theme_font_size_override("font_size",10)
		timeout_labels[side].modulate=Color("9ab9c8")
		var sets:=HBoxContainer.new()
		sets.add_theme_constant_override("separation",4)
		strip.add_child(sets)
		strip.move_child(sets,point_labels[side].get_index())
		set_tracks.append(sets)
		var caption:=Label.new()
		caption.text="SETS"
		caption.add_theme_font_size_override("font_size",10)
		caption.modulate=Color("9ab9c8")
		sets.add_child(caption)
		for slot in game.sets_to_win:
			var pip:=Panel.new()
			pip.custom_minimum_size=Vector2(9,7)
			pip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			pip.mouse_filter=Control.MOUSE_FILTER_IGNORE
			sets.add_child(pip)
		var score_tile:=PanelContainer.new()
		score_tile.add_theme_stylebox_override("panel",MenuPresentation.box(Color("091723"),Color("091723"),0))
		strip.add_child(score_tile)
		point_labels[side].reparent(score_tile)
		point_labels[side].custom_minimum_size.x=22
		point_labels[side].horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		point_labels[side].add_theme_font_size_override("font_size",21)
	if game.venue_home_side==1:
		box.move_child(score_rows[1],score_rows[0].get_index())

const LineCourt=preload("res://scripts/court_dimensions.gd")
const CHALLENGES_PER_SET := 2
var challenges_left:=Vector2i(2,2)
var challenge_set:=-1
var reviewed_point:=-1.

func challenges_enabled() -> bool:
	return season_match and StorySession.offline_clubs.size()==2 and int(StorySession.offline_clubs[0].get("tier",-1)) in [1,2]

func can_challenge(side:=0) -> bool:
	if not challenges_enabled() or challenges_left[side]<=0 or game.replay.active: return false
	if game.phase not in [game.Phase.DEAD,game.Phase.READY] or not game.last_point.has("line_landing"): return false
	return game.last_point.winner==1-side and game.last_point.time!=reviewed_point and (game.replay.current.size()>=2 or game.replay.previous.size()>=2)

func challenge_line(side:=0) -> void:
	if not can_challenge(side): return
	var impact:Vector3=game.last_point.line_landing
	toggle_match_replay()
	if not game.replay.active: return
	reviewed_point=game.last_point.time
	if team_benches: team_benches.stand_for_challenge(side)
	whistle.sound.stream=whistle.short_chirp
	whistle.sound.play()
	var edge:=Vector2(absf(impact.x)-LineCourt.HALF_WIDTH,absf(impact.z-LineCourt.NET_Z)-LineCourt.HALF_LENGTH)-Vector2.ONE*LineCourt.LINE_MARGIN
	var gap:=edge.max(Vector2.ZERO).length() if edge.x>0. or edge.y>0. else maxf(edge.x,edge.y)
	var called_in:bool=game.last_point.reason=="Ball down"
	var upheld:=called_in==(gap<=0.)
	replay_notice="%s challenge  |  Reviewing landing"%game.side_names[side]
	replay_notice_until=Time.get_ticks_msec()+60000
	var contact_clock:=clampf(reviewed_point-float(game.replay.frames.front().time),0.,game.replay.duration())
	game.replay.seek(game,maxf(0.,contact_clock-.36))
	game.replay.playing=true
	var eye:=camera.global_position
	var focus:=impact+Vector3(0,.045,0)
	var close_eye:=focus+Vector3(0.35,1.15,0.65)
	challenge_zoom=create_tween()
	challenge_zoom.tween_method(func(t:float):
		camera.global_position=eye.lerp(close_eye,t)
		camera.look_at(focus),0.,1.,.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	challenge_zoom.tween_callback(func():
		game.replay.playing=false
		game.replay.seek(game,contact_clock)
		landing_ring=MeshInstance3D.new()
		var ring:=TorusMesh.new()
		ring.inner_radius=.066
		ring.outer_radius=.080
		landing_ring.mesh=ring
		var ink:=StandardMaterial3D.new()
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color=Color("ffe297")
		landing_ring.material_override=ink
		add_child(landing_ring)
		landing_ring.global_position=Vector3(impact.x,.055,impact.z))
	challenge_zoom.tween_interval(.65)
	challenge_zoom.tween_callback(func():
		replay_notice="%s  |  %s  |  %.1f cm %s"%["Challenge failed" if upheld else "Challenge successful","IN" if gap<=0. else "OUT",absf(gap)*100.,"inside" if gap<=0. else "outside"]
		if crowd_loop:
			challenge_reaction=true
			set_crowd_silent(false)
			var home_wins:bool=(side==game.venue_home_side)!=upheld
			crowd_loop.stream=[MATCH_APPLAUSE,CROWD_YES].pick_random() if home_wins else BOO
			crowd_loop.volume_db=crowd_base_volume-3.
			crowd_loop.play())
	if side==1:
		challenge_zoom.tween_interval(2.3)
		challenge_zoom.tween_callback(toggle_match_replay)
	if upheld: challenges_left[side]-=1
	shown_timeouts=Vector2i(-1,-1)

var milestone_queue:Array[Dictionary]=[]
var milestone_card:PanelContainer
var milestone_title:Label
var milestone_value:Label
var milestone_sound:AudioStreamPlayer

func enqueue_milestone(title:String,count:int,vp:int) -> void:
	enqueue_award({"title":"Milestone   ·   %d %s"%[count,title.to_lower()],"vp":vp})
func show_coach_bonk() -> void:
	enqueue_award({"title":"Secret achievement | Heads Up, Coach!","vp":1000,"sound":coach_bonk_jingle()})

func coach_bonk_jingle() -> AudioStreamWAV:
	const RATE := 22050
	var samples:=PackedByteArray()
	samples.resize(RATE*2)
	for i in RATE:
		var time:=float(i)/RATE
		var note:=mini(3,floori(time/.145))
		var age:=time-float(note)*.145
		var pitch:float=[587.33,739.99,880.0,392.0][note]
		var wave:=sin(TAU*(pitch*age+(145.*age*age*sin(48.*age) if note==3 else 0.)))
		var length:=.143 if note<3 else .49
		var envelope:=smoothstep(0.,.006,age)*(1.-smoothstep(.028,length,age))
		samples.encode_s16(i*2,roundi(10500.*wave*envelope))
	var sound:=AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=RATE
	sound.data=samples
	return sound

func enqueue_award(award:Dictionary) -> void:
	milestone_queue.append(award)
	if not is_instance_valid(milestone_card):
		var layer:=CanvasLayer.new()
		layer.layer=75
		add_child(layer)
		milestone_card=PanelContainer.new()
		layer.add_child(milestone_card)
		milestone_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		milestone_card.grow_horizontal=Control.GROW_DIRECTION_BOTH
		milestone_card.offset_top=26
		milestone_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		milestone_card.add_theme_stylebox_override("panel",MenuPresentation.box(Color("122b3b"),Color("f5c665"),3))
		var row:=HBoxContainer.new()
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation",12)
		milestone_card.add_child(row)
		milestone_title=Label.new()
		milestone_title.add_theme_color_override("font_color",Color("ffe3a0"))
		milestone_title.add_theme_font_size_override("font_size",22)
		row.add_child(milestone_title)
		milestone_value=MenuPresentation.vp_amount(row,"",22)
		milestone_card.hide()
		milestone_sound=AudioStreamPlayer.new()
		milestone_sound.volume_db=-6.
		add_child(milestone_sound)
	if not milestone_card.visible: next_milestone()

func next_milestone() -> void:
	if milestone_queue.is_empty():
		milestone_card.hide()
		return
	var award:Dictionary=milestone_queue.pop_front()
	milestone_title.text=award.title
	milestone_value.text="+%d"%award.vp
	milestone_card.reset_size()
	milestone_card.modulate.a=0.
	milestone_card.show()
	milestone_sound.stream=award.get("sound",preload("res://assets/audio/achievement_chime.wav"))
	milestone_sound.play()
	var tween:=create_tween()
	tween.tween_property(milestone_card,"modulate:a",1.,.18)
	tween.tween_interval(1.65)
	tween.tween_property(milestone_card,"modulate:a",0.,.32)
	tween.tween_callback(next_milestone)

var shown_points:=Vector2i(-1,-1)
var shown_sets:=Vector2i(-1,-1)
var shown_timeouts:=Vector2i(-1,-1)
var shown_timeout_visibility:=false

func update_set_track(side:int, wins:int) -> void:
	var track:=set_tracks[side]
	track.tooltip_text="%d of %d sets needed to win"%[wins,game.sets_to_win]
	for i in game.sets_to_win:
		var pip:=track.get_child(i+1) as Panel
		var style:=StyleBoxFlat.new()
		style.set_corner_radius_all(2)
		style.bg_color=Color("ffd080") if i<wins else Color("102332")
		if i>=wins:
			style.set_border_width_all(1)
			style.border_color=Color("658392")
		pip.add_theme_stylebox_override("panel",style)

func update_score_rows() -> void:
	if score_rows.is_empty(): return
	var set_index:int=game.sets_won.x+game.sets_won.y
	if challenge_set!=set_index and game.phase==game.Phase.READY:
		challenge_set=set_index
		challenges_left=Vector2i(CHALLENGES_PER_SET,CHALLENGES_PER_SET)
		reviewed_point=float(game.last_point.get("time",-1.))
		shown_timeouts=Vector2i(-1,-1)
	var replaying: bool=game.replay.active and not game.replay.frames.is_empty()
	var frame: Dictionary=game.replay.frames[game.replay.index] if replaying else {}
	var points: Vector2i=frame.get("point_score",Vector2i(game.score[0],game.score[1]))
	var sets: Vector2i=frame.get("sets_score",game.sets_won)
	var counts: Vector2i=frame.get("timeout_counts",game.match_report.current.timeouts)
	var show_counts:=not replaying or frame.has("timeout_counts")
	if points!=shown_points or sets!=shown_sets or counts!=shown_timeouts or show_counts!=shown_timeout_visibility:
		game.present_wall_score(points)
		for side in 2:
			point_labels[side].text=str(points[side])
			if sets[side]!=shown_sets[side]: update_set_track(side,sets[side])
			timeout_labels[side].visible=show_counts
			timeout_labels[side].text="TO "+("●".repeat(2-counts[side])+"○".repeat(counts[side]))
			if challenges_enabled():
				var left:=challenges_left[side]
				timeout_labels[side].text+="  CH "+("●".repeat(left)+"○".repeat(CHALLENGES_PER_SET-left))
		shown_points=points
		shown_sets=sets
		shown_timeouts=counts
		shown_timeout_visibility=show_counts
	if score_rally!=game.rallies:
		score_rally=game.rallies
		if game.rallies>0 and not replaying:
			var score:=point_labels[int(game.last_point.get("winner",0))]
			score.modulate=Color("80f6cc")
			create_tween().tween_property(score,"modulate",Color.WHITE,.85)

var timeouts_left: int:
	get: return 2-game.match_report.current.timeouts.x

var last_timeout_rally := -100
var timeout_side := 0

func can_take_timeout(side:=0) -> bool:
	return timeout_formation.is_empty() and not game.between_sets and (authorized or game.phase==game.Phase.DEAD) and game.match_report.current.timeouts[side]<2 and game.phase in [game.Phase.READY,game.Phase.DEAD] and not game.replay.active

var timeout_formation:Array[Transform3D]=[]

func take_timeout(side:=0) -> void:
	if not can_take_timeout(side): return
	last_timeout_rally=game.rallies
	timeout_side=side
	game.match_report.timeout(side)
	for athlete in game.players:
		athlete.stamina.recover(30.)
		if team_benches: timeout_formation.append(athlete.transform)
	if not team_benches: reset_after_timeout()
	write_checkpoint()

func reset_after_timeout() -> void:
	timeout_formation.clear()
	if game.manual: game.manual.clear_input()
	game.hold_deciding_point=false
	game.begin_point()
	point_end_spots.clear()
	formation_spots.clear()
	skipped_greeting_rally=game.rallies
	greeting_rally=game.rallies
	replay_event_point=game.rallies
	point_signal=""
	signaled_rally=-1
	club_call_rally=-1
	authorized=false
	banner.hide()

func update_on_court_routes() -> void:
	var display:bool=game.frames.size()==2 and game.manual!=null and club_call_rally==game.rallies and game.phase==game.Phase.READY and game.service_team==1 and not game.replay.active and not game.spectator and not game.career_waiting_for_sub and not game.between_sets and not cinematic_replay
	if not display:
		if on_court_routes: on_court_routes.hide()
		return
	if not on_court_routes:
		on_court_routes=MeshInstance3D.new()
		game.frames[0].add_child(on_court_routes)
		on_court_routes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on_court_routes.show()
	var key:=PackedInt32Array([game.rallies,game.setter_zones[0],int(game.middle_31[0]),club_calls.selection,game.manual.play_revision if game.manual else 0])
	if key==route_key: return
	route_key=key
	if is_instance_valid(club_calls.diagram): club_calls.diagram.queue_redraw()
	var mesh:=ImmediateMesh.new()
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo=true
	var origin:Vector3=preload("res://scripts/setter_playbook.gd").DefaultOrigin
	var colors:Dictionary={"left":Color("ffbf53"),"middle":Color("79f2ca"),"right":Color("73baff"),"pipe":Color("e99eff")}
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,ink)
	for index:int in game.slots_for(0):
		var route:String=game.attack_route_for(index)
		var pin:Vector3=game.attack_lane_for(index)
		if not pin.is_finite() or not colors.has(route) or game.excluded_from_attack(index): continue
		var plan:Dictionary=game.manual_play_trajectory(index,origin)
		var tempo:int=game.scrimmage_route_tempo(index)
		var duration:float=plan.time
		if game.manual_play_routes(): pin=plan.pin
		else:
			pin.y=plan.pin.y
			var peak:float=game.six_set_apex(origin.y,pin.y,tempo)
			duration=game.Attack.set_flight_time(origin.y,peak,pin.y)
		mesh.surface_set_color(colors[route])
		for j in 20:
			for offset:float in [0.,.72]:
				var t:float=(j+offset)/20.
				mesh.surface_add_vertex(origin.lerp(pin,t)+Vector3.UP*.5*game.Flight.GRAVITY*duration*duration*t*(1.-t))
	mesh.surface_end()
	on_court_routes.mesh=mesh

func open_match_summary() -> void:
	MenuPresentation.stop_point_music(self)
	if on_court_routes: on_court_routes.hide()
	if grade_card: grade_card.hide()
	if bench_card: bench_card.hide()
	if bench_fade:
		bench_fade.hide()
		bench_fade_amount=0.
		sim_to_sub=false
	game.save_pending_highlight()
	match_summary=preload("res://scripts/match_summary.gd").new()
	match_summary.name="MatchSummary"
	var overlay:=CanvasLayer.new()
	overlay.layer=100
	add_child(overlay)
	overlay.add_child(match_summary)
	match_summary.visibility_changed.connect(MenuPresentation.refresh_music)
	MenuPresentation.refresh_music()
	match_summary.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	match_summary.action_requested.connect(on_summary_action)
	match_summary.clips_requested.connect(play_summary_clips)
	var achievements:Array=[]
	if season_match and not game.spectator and not CareerSession.season_fixture.is_empty():
		var world:=CareerSession.season_world()
		var player:Dictionary=world.players.user
		var stats:Dictionary=game.career_stat_lines.get("user",{}).duplicate()
		stats.wins=int(game.match_report.winner==0)
		stats.starts=int("user" in CareerSession.Season.lineup(world,world.user_team))
		stats.played=1
		stats.great_grade=int(CareerSession.Season.teammate_grade(stats)>=.90)
		for key in stats:
			if not CareerSession.Season.Accolades.has(key): continue
			var before:=int(player.career.get(key,0))
			for threshold in CareerSession.Season.milestones_crossed(before,before+int(stats[key])):
				achievements.append({"label":CareerSession.Season.Accolades[key],"count":threshold,"vp":CareerSession.Season.milestone_reward(threshold)})
		var preview:Dictionary={"performance_records":player.get("performance_records",{}).duplicate(true)}
		achievements.append_array(CareerSession.Season.performance_awards(preview,stats,"Match",1.))
		for i in game.match_report.sets.size():
			var line:Dictionary=game.match_report.sets[i].stats.get("0:career:"+CareerSession.athlete_id,{})
			achievements.append_array(CareerSession.Season.performance_awards(preview,line,"Set",1.,i+1))
	var mvp_id:String=game.match_report.mvp()
	if not mvp_id.is_empty():
		var portrait:Dictionary=game.report_portraits.get(mvp_id,{})
		if season_match:
			var world:=CareerSession.season_world()
			var id:=CareerSession.match_mvp_id({"mvp":mvp_id})
			if world.players.has(id):
				var player:Dictionary=world.players[id]
				portrait={"profile":CareerSession.profile() if id=="user" else player.profile,
					"club":world.teams.get(player.get("team",""),{})}
		if not portrait.is_empty():
			if portrait.get("club",{}).is_empty() and StorySession.offline_clubs.size()==2:
				var side:int=game.match_report.players[mvp_id].side
				portrait.club=StorySession.offline_clubs[1-side if StorySession.offline_controller==1 else side]
			game.report_portraits[mvp_id]=portrait
	match_summary.portraits=game.report_portraits
	match_summary.build(game.match_report,game.side_names,game.sets_won,achievements)
	match_summary.continue_button.grab_focus()
	match_summary.continue_button.grab_focus.call_deferred()

func career_end_readiness() -> int:
	var starting:=CareerSession.Season.readiness(CareerSession.season_world())
	if game.career_waiting_for_sub: return starting
	for i in game.players.size():
		if game.career_player_id(i)=="user":
			return mini(starting,roundi(game.players[i].stamina.fraction()*100.))
	for id in game.middle_profiles[0]:
		if str(game.middle_profiles[0][id].get("scouting_id","")).begins_with("career:"):
			return mini(starting,roundi(game.middle_stamina[0][id].fraction()*100.))
	for reserve in team_benches.teams[0].reserves:
		if str(reserve.base_attributes.get("scouting_id","")).begins_with("career:"):
			return mini(starting,roundi(reserve.stamina.fraction()*100.))
	return starting

func save_finished_match() -> bool:
	if result_saved or game.phase!=game.Phase.FINISHED: return true
	if game.spectator or (not season_match and not StorySession.career_scrimmage): return true
	game.save_pending_highlight()
	var summary: Dictionary=game.match_report.save_data()
	summary.teams=game.side_names.duplicate()
	var won: bool=game.match_report.winner==0
	var stats: Dictionary=game.career_stat_lines.get("user",{})
	var grade: float=CareerSession.Season.teammate_grade(stats)
	vp_breakdown=preload("res://scripts/match_vp.gd").breakdown(stats,grade,match_fans,game.match_report.sets.size(),won)
	if season_match and not warmup_bounce_award.is_empty():
		var bonus:=preload("res://scripts/career_match_warmup.gd").BOUNCE_REWARD
		vp_breakdown.rows.append({"label":"Warm-up · "+warmup_bounce_award,"change":bonus})
		vp_breakdown.total+=bonus
	summary.vp=vp_breakdown
	if season_match:
		summary.end_readiness=career_end_readiness()
		var fixture:=CareerSession.season_fixture.duplicate()
		var played_day:int=CareerSession.season_world().day
		var fans_before: int=CareerSession.season_world().players.user.fame
		earned_vp=CareerSession.finish_season_match(won,game.sets_won,grade,game.career_stat_lines,summary,vp_breakdown.total,warmup_fans)

		result_saved=CareerSession.season_fixture.is_empty()
		if result_saved and crowd_loop and fixture.get("type","")=="playoff":
			var title:Dictionary=CareerSession.season_world().results.get("playoffs-%d"%fixture.tier,{})
			if title.get("day",-1)==played_day:
				title_chants=2
				crowd_loop.stop()
		if result_saved: match_fan_gain=int(CareerSession.season_world().players.user.fame)-fans_before
	else:
		var role:=str(StorySession.offline_roster[0].get("position",""))
		earned_vp=CareerSession.finish_opening_scrimmage(role,won,game.rallies,game.match_clock,grade,summary,vp_breakdown.total)
		result_saved=CareerSession.league_started()
	return result_saved

func on_summary_action(action: String) -> void:
	if saving_result: return
	if action=="restart":
		restart_activity()
		return
	saving_result=true
	if not game.spectator and (season_match or StorySession.career_scrimmage):
		match_summary.saving(true,"Saving career…")
		await RenderingServer.frame_post_draw if DisplayServer.get_name()!="headless" else get_tree().process_frame
		if not save_finished_match():
			saving_result=false
			match_summary.saving(false,"Save failed")
			return
		await match_summary.reveal_vp(vp_breakdown,earned_vp,action,match_fan_gain)
	if action=="menu":
		StorySession.career_scrimmage=false
		MenuPresentation.return_page="Home"
		MenuPresentation.load_scene("res://scenes/main.tscn")
	else:
		leave_match()

func leave_match() -> void:
	if not save_finished_match(): return
	if season_match:
		CareerSession.season_fixture.clear()
		CareerSession.season_substitute.clear()
		CareerSession.season_return=true
		MenuPresentation.load_scene("res://scenes/story.tscn")
		return
	if StorySession.career_scrimmage:
		CareerSession.tournament=""
		StorySession.career_scrimmage=false
		CareerSession.season_return=CareerSession.league_started()
		MenuPresentation.load_scene("res://scenes/story.tscn")
		return
	MenuPresentation.return_page="Quick Play" if not club_merch_id.is_empty() else "Match setup"
	MenuPresentation.load_scene("res://scenes/main.tscn")

func refresh_prompts() -> void:
	var reviewing:bool=game.replay.active and not cinematic_replay
	game.held_input.visible=reviewing or show_match_debug_controls()
	footer.visible=reviewing
	footer.get_parent().get_parent().visible=reviewing
	if not reviewing: return
	var keyboard:=Xbox.keyboard_prompts()
	if footer.get_meta("keyboard",not keyboard)==keyboard: return
	footer.set_meta("keyboard",keyboard)
	if keyboard:
		for child in footer.get_children():
			footer.remove_child(child)
			child.queue_free()
		var help:=Label.new()
		help.text="Space  Play / pause     ← →  Frame     Tab  Speed     H  Block hitboxes     F5  Save     R  Return"
		footer.add_child(help)
	else:
		Xbox.prompts(footer,[["LT","Rewind"],["RT","Advance"],[JOY_BUTTON_A,"Play / pause"],["D-pad Left/Right","Frame"],["LS","Move"],["RS","Look"],[JOY_BUTTON_RIGHT_STICK,"Speed"],[JOY_BUTTON_DPAD_UP,"Block hitboxes"],[JOY_BUTTON_Y,"Save"],["View","Return"]],true)

var greeting_rally := -1
var greeting_age := 0.
var skipped_greeting_rally := -1
const SERVE_WHISTLE_SPEED := 2.4
var formation_spots: Array[Vector3] = []
var point_end_spots: Array[Vector3] = []

func greet_between_points(delta:float) -> bool:
	if not game.six_on_six() or game.replay.active: return false
	if game.phase not in [game.Phase.READY,game.Phase.FINISHED]: return false
	if greeting_rally!=game.rallies:
		greeting_rally=game.rallies
		greeting_age=0.
		formation_spots.clear()
		for i in game.players.size():
			formation_spots.append(game.players[i].position)
			if game.phase==game.Phase.READY and point_end_spots.size()==game.players.size():
				game.players[i].position=point_end_spots[i]
	if formation_spots.is_empty(): return false
	if game.phase==game.Phase.READY and game.is_human(0) and ground.movement_input().length_squared()>.01:
		skipped_greeting_rally=game.rallies
	var pads:=StorySession.match_pads()
	if not pads.is_empty() and Input.is_joy_button_pressed(pads[0],Xbox.physical(JOY_BUTTON_A)):
		skipped_greeting_rally=game.rallies
	if skipped_greeting_rally==game.rallies:
		finish_greeting()
		return false
	greeting_age+=delta
	var returning:=greeting_age>=3.6
	var settled:=true
	for i in game.players.size():
		var actor=game.players[i]
		var partner=game.players[i^1]
		var angle:=TAU*floori((i%6)/2.)/3.
		var radial:=Vector3(sin(angle),0.,cos(angle))
		var spot:=Vector3(0,.04,-.9)+radial*1.05+Vector3(radial.z,0.,-radial.x)*(.42 if i%2==0 else -.42)
		var destination:=formation_spots[i] if returning else spot
		var travel:Vector3=destination-actor.position
		var moving:=travel.length()>.035
		settled=settled and not moving
		var face:Vector3=travel if moving else (Vector3.BACK if returning else partner.position-actor.position)
		if not face.slide(Vector3.UP).is_zero_approx():
			actor.rotation.y=rotate_toward(actor.rotation.y,atan2(face.x,face.z),delta*5.)
		var pace:=minf(4.1,sqrt(8.*travel.length())) if moving else 0.
		var before:Vector3=actor.position
		actor.position=actor.position.move_toward(destination,delta*pace)
		actor.animator.speed_scale=1.
		actor.play_ground_gait(actor.position.distance_to(before)/maxf(delta,.0001))
		actor.animator.advance(delta)
		if not moving and not returning and greeting_age>2.0 and actor.position.distance_to(partner.position)<1.1:
			var weight:=smoothstep(2.,2.6,greeting_age)*(1.-smoothstep(3.,3.55,greeting_age))
			var palm:Vector3=actor.global_position.lerp(partner.global_position,.5)
			palm.y=minf(actor.height_cm,partner.height_cm)*.009
			actor.pose_high_five(palm,weight)
	if returning and settled:
		finish_greeting()
		return false
	banner.hide()
	return true

func finish_greeting() -> void:
	for i in game.players.size():
		game.players[i].position=formation_spots[i]
		game.players[i].rotation.y=0.
		game.players[i].reset_ready_idle()
	if game.phase==game.Phase.READY: game.serve.pose(0.)
	formation_spots.clear()
	banner.hide()

func allows_video_capture() -> bool:
	return false

func _process(delta:float) -> void:
	InteractionTrace.begin_work()
	measured_match_controller(delta)
	InteractionTrace.end_work("match_controller")

func measured_match_controller(delta:float) -> void:
	if not is_instance_valid(ground) or is_instance_valid(MenuPresentation.loading_screen): return
	if crowd_court and crowd_court.has_method("open_for_camera"): crowd_court.open_for_camera(camera.global_position)
	if is_in_group("match_soundtrack_off") and not running_sim and not sim_to_sub and not is_instance_valid(match_summary):
		if game.phase==game.Phase.DEAD and (not is_in_group("point_break_soundtrack") or MenuPresentation.point_music_fading) and not is_in_group("gym_break_soundtrack"):
			InteractionTrace.begin_work()
			MenuPresentation.start_point_music(self)
			InteractionTrace.end_work("point_music")
		elif game.phase==game.Phase.LIVE and is_in_group("point_break_soundtrack"):
			MenuPresentation.fade_point_music()
	if crowd_bed: update_crowd_sound(delta)
	if is_instance_valid(match_summary) and match_summary.visible: return
	if season_match and team_benches and game.phase==game.Phase.READY and game.rallies-last_timeout_rally>=4:
		for side in 2:
			if game.lost_point_runs[side]>=4 and can_take_timeout(side): take_timeout(side)
	if running_sim:
		# Recovery and timeout credit apply during simulation; the huddle is for live play.
		timeout_formation.clear()
		var deadline := Time.get_ticks_usec()+6000
		for point in 8:
			if game.phase==game.Phase.FINISHED: break
			game.simulate_bench_point()
			if Time.get_ticks_usec()>=deadline: break
		if game.phase==game.Phase.FINISHED:
			running_sim=false
			open_match_summary()
		return
	if not timeout_formation.is_empty():
		run_set_break(delta)
		return
	InteractionTrace.begin_work()
	if not game.replay.active: update_spectators(delta)
	InteractionTrace.end_work("crowd_animation")
	InteractionTrace.begin_work()
	update_score_rows()
	InteractionTrace.end_work("scoreboard_ui")
	if fan_notice: fan_notice.visible=Time.get_ticks_msec()<fan_notice_until
	if warmup:
		if game.replay.active:
			step_match_view(delta)
			return
		var held:=join_button_held()
		warmup_skip_hold=warmup_skip_hold+delta if held and can_skip_warmup() else 0.
		warmup_progress.value=warmup_skip_hold
		if warmup_skip_hold>=2.: skip_warmup()
		if warmup.advance(delta):
			status.hide()
			refresh_prompts()
			return
		warmup_bounce_award=warmup.bounce_award
		warmup_fans=warmup.fans
		warmup=null
		require_join_release=held
		banner.hide()
		banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		banner.offset_top=65
		banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		update_bench_hold(0.)
	if opening_rotation_pending:
		show_rotation_card()
		banner.hide()
		break_hold=break_hold+delta if join_button_held() else 0.
		if break_hold<.55: return
		game.opening_setter_zone=next_rotation
		game.setter_zones[0]=next_rotation
		game.begin_point()
		break_hold=0.
		rotation_panel.hide()
		opening_rotation_pending=false
		banner.hide()
		return
	update_bench_hold(delta)
	update_bench_fade(delta)
	if sim_to_sub and bench_fade_amount>=1.:
		# Resolve the scorebook directly during bench simulation.
		for point in 32:
			if game.phase==game.Phase.FINISHED or game.is_human(0): break
			if career_substitution_due():
				step_career_substitution(2.)
				break
			game.simulate_bench_point()
		if game.phase==game.Phase.FINISHED or game.is_human(0): sim_to_sub=false
		if game.phase==game.Phase.FINISHED: step_match_view(delta)
	else:
		step_match_view(delta)
	if break_age==0.:
		update_bench_view(delta)
		follow_deep_server(delta)
		follow_home_toss(delta)

var toss_zoom_progress:=0.
var toss_zoom_degrees:=0.

# Evaluate the actual toss once during windup. Keep the normal lens whenever
# the whole ball fits, including on wider screens and custom camera presets.
func toss_fov_extra(source:Vector3, contact:Vector3, curve:float) -> float:
	var viewport_size:=camera.get_viewport().get_visible_rect().size
	var aspect:=viewport_size.x/maxf(viewport_size.y,1.)
	var keep_height:=camera.keep_aspect==Camera3D.KEEP_HEIGHT
	var view:=camera.get_camera_transform().affine_inverse()
	var base:float=camera_settings["Field of view"]
	var needed:=0.
	for i in 25:
		var t:=i/24.
		var point:=view*(source.lerp(contact,t)+Vector3.UP*curve*4.*t*(1.-t))
		if point.z>=0.: return 0.
		var extent:=point.abs()+Vector3.ONE*game.Net.RADIUS
		var span:=maxf(extent.y,extent.x/aspect) if keep_height else maxf(extent.x,extent.y*aspect)
		needed=maxf(needed,span/-point.z)
	var extra:=rad_to_deg(2.*atan(needed))-base
	return 0. if extra<=0. else minf(extra+.5,4. if game.serve_style==3 else 2.)

func home_toss_extra() -> float:
	var driver=game.serve
	var source:Vector3=driver.toss_origin
	var contact:Vector3=driver.preview_origin
	var curve:float=driver.toss_curve_height()
	if game.manual and game.is_human(game.server_index()):
		var service=game.manual.service
		source=service.toss_origin if service.airborne else source+service.station-driver.serve_start
		contact=service.endpoint if service.airborne else service.jump_toss_endpoint(game,service.station,source)
		var apex:float=service.adjusted_toss_apex(game,source,contact)
		curve=pow(sqrt(apex-source.y)+sqrt(apex-contact.y),2.)*.25
	return toss_fov_extra(driver.to_global(source),driver.to_global(contact),curve)

func follow_home_toss(delta:float) -> void:
	if game.replay.active or bench_camera_blend>0. or warmup or sim_to_sub: return
	var tossing:bool=game.phase==game.Phase.READY and game.serve_pending and game.service_team==0 and game.serve_style>=2 and is_instance_valid(game.serve)
	if not tossing and toss_zoom_progress<=0.: return
	# Start during the windup. A single reversible curve avoids chasing the ball frame by frame.
	if toss_zoom_progress<=0.: toss_zoom_degrees=home_toss_extra()
	var t:=move_toward(toss_zoom_progress,1. if tossing else 0.,delta/(1.35 if tossing else 1.20))
	toss_zoom_progress=t
	if toss_zoom_degrees==0.: return
	var eased:=t*t*t*(10.+t*(-15.+6.*t))
	camera.fov=float(camera_settings["Field of view"])+toss_zoom_degrees*eased

var break_prompt_card:PanelContainer
const BreakPrompt=preload("res://scripts/drill_entry_prompt.gd")
var break_prompt:BreakPrompt

func show_break_prompt(timeout:bool) -> void:
	if not break_prompt_card:
		break_prompt_card=PanelContainer.new()
		break_prompt_card.add_theme_stylebox_override("panel",MenuPresentation.box(Color("102331"),Color("67d8c6"),3))
		add_child(break_prompt_card)
		break_prompt_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		break_prompt_card.offset_left=22
		break_prompt_card.offset_top=-82
		break_prompt_card.offset_bottom=-24
		break_prompt=BreakPrompt.new()
		break_prompt_card.add_child(break_prompt)
	break_prompt_card.show()
	break_prompt.caption.text=game.side_names[timeout_side]+" timeout  /  Hold to resume" if timeout else "Hold to start next set"
	break_prompt.set_fraction(break_hold/.55)

func run_set_break(delta:float) -> bool:
	var timeout:=not timeout_formation.is_empty()
	if break_age==0.:
		add_to_group("gym_break_soundtrack")
		MenuPresentation.stop_point_music(self)
		MenuPresentation.refresh_music()
		next_rotation=game.opening_setter_zone
		whistle.signal_drill(ref,1.)
		whistle.long_signal=not timeout
	break_age+=delta
	whistle.step_whistle(ref,delta)
	if not timeout and break_age>1.3: whistle.cross_arms(ref,smoothstep(1.3,1.8,break_age)*(1.-smoothstep(3.,3.5,break_age)))
	var pads:=StorySession.match_pads()
	var held:=Input.is_physical_key_pressed(KEY_ENTER) or (not pads.is_empty() and Input.is_joy_button_pressed(pads[0],Xbox.physical(JOY_BUTTON_A)))
	break_hold=break_hold+delta if held else 0.
	var final_point:=game.phase==game.Phase.FINISHED
	var at_bench:=timeout or (baseline_reached and not final_point and team_benches!=null)
	var all_at_baseline:=true
	for side in 2:
		var coach:=Vector3.ZERO
		if at_bench:
			coach=team_benches.teams[side].bench.global_position+team_benches.basis*Vector3(-.6,-.42,1.1)
			team_benches.gather(side,coach,delta,break_age)
		for index in game.slots_for(side):
			var actor:Node3D=game.players[index]
			var slot:int=index-game.first_on(side)
			var target:=Vector3((slot-(game.count_for(side)-1)*.5)*1.1,.04,game.Net.NET_Z-game.CourtDimensions.HALF_LENGTH)
			if at_bench:
				var angle:=PI*(.24+.72*slot/5.)
				var destination:=coach+team_benches.basis*Vector3(-sin(angle)*1.6,0.,cos(angle)*1.6)
				if timeout and team_benches.to_local(actor.global_position).x<game.CourtDimensions.HALF_WIDTH+.25:
					destination.z=actor.global_position.z
				target=actor.get_parent_node_3d().to_local(destination)
				target.y=.04
			var offset:=target-actor.position
			var facing:=offset if offset.length()>.12 else (game.frames[side].to_local(coach)-actor.position if at_bench else Vector3.BACK)
			actor.rotation.y=rotate_toward(actor.rotation.y,atan2(facing.x,facing.z),delta*5.)
			var before:=actor.position
			actor.position=before.move_toward(target,delta*2.5)
			if actor.position.distance_to(target)>.05: all_at_baseline=false
			if at_bench and offset.length()<.12 and slot%3==1:
				actor.play_action("base/Idle",.22)
			else:
				actor.play_ground_gait(actor.position.distance_to(before)/maxf(.0001,delta))
			actor.animator.advance(delta)
	if not timeout and not baseline_reached:
		baseline_reached=all_at_baseline and break_age>=3.5
		break_hold=0.
		if not baseline_reached: return true
		if final_point:
			remove_from_group("gym_break_soundtrack")
			open_match_summary()
			return true
	if at_bench:
		var bench: Vector3=team_benches.teams[timeout_side if timeout else 0].bench.global_position
		camera.global_position=camera.global_position.lerp(bench+team_benches.basis*Vector3(-4.,2.,3.4),1.-exp(-2.*delta))
		camera.look_at(bench+team_benches.basis*Vector3(-.45,1.,0.))
	banner.hide()
	var choosing:=season_match and game.six_on_six() and game.is_human(0) and not timeout
	if choosing: show_rotation_card()
	else: show_break_prompt(timeout)
	if break_hold<.55 and (choosing or break_age<(30. if timeout else 15.)): return true
	if rotation_panel: rotation_panel.hide()
	if break_prompt_card: break_prompt_card.hide()
	if team_benches: team_benches.dismiss_huddle()
	baseline_reached=false
	if timeout:
		reset_after_timeout()
	else:
		game.opening_setter_zone=next_rotation
		game.begin_point()
	# The next set can switch ends, so rebuild the view inside the turned gym.
	apply_match_camera()
	if is_in_group("match_soundtrack_off"):
		add_to_group("point_break_soundtrack")
		authorized=false
		signaled_rally=-1
	remove_from_group("gym_break_soundtrack")
	MenuPresentation.refresh_music()
	break_age=0.
	break_hold=0.
	return false

func update_bench_fade(delta: float) -> void:
	if not bench_fade: return
	bench_fade_amount=move_toward(bench_fade_amount,1. if sim_to_sub else 0.,delta*(4.6 if sim_to_sub else 2.8))
	bench_fade.modulate.a=smoothstep(0.,1.,bench_fade_amount)
	bench_fade.visible=bench_fade_amount>0.
	if sim_to_sub and bench_fade_amount>=1. and game.phase==game.Phase.FINISHED:
		sim_to_sub=false

func step_official_signal(delta:float) -> void:
	if point_signal.is_empty() or game.replay.active: return
	official_age+=delta
	var finish:=1.36 if point_signal=="serve" else 1.65
	var weight:=smoothstep(0.,.15,official_age)*(1.-smoothstep(finish-.18,finish,official_age))
	var toward:Vector3=game.frames[official_side].to_global(Vector3(0,0,-3))
	var sx:=signf(ref.skeleton.to_local(toward).x)
	if whistle.signal_time<0.: ref.animator.seek(0.,true)
	if point_signal=="set":
		whistle.cross_arms(ref,weight)
	elif point_signal=="serve":
		whistle.match_signal(ref,"serve",sx,official_age,weight)
	else:
		var call:="award"
		if official_age>.62:
			if point_signal=="in": call="down"
			if point_signal=="touch": call="touch"
		whistle.match_signal(ref,call,sx,official_age,weight)
	for judge in line_judges:
		judge.animator.seek(0.,true)
		if point_signal in ["out","touch","in"]:
			whistle.match_signal(judge,point_signal,0.,official_age,weight)
			var flag:MeshInstance3D=judge.get_meta("flag_mesh")
			# Keep the fabric beyond the hand, along the direction of the signal.
			var direction:=Vector3.UP if point_signal!="in" else (judge.global_basis.z-Vector3.UP).normalized()
			flag.global_position=flag.get_parent().global_position+direction*.16*weight+flag.get_parent().global_basis*Vector3(.10,-.14,0)*(1.-weight)
	if official_age>=finish: point_signal=""

func step_match_view(delta: float) -> void:
	if point_signal!="serve": step_official_signal(delta)
	if club_calls: update_on_court_routes()
	if not sim_to_sub and not cinematic_replay and not game.replay.active and game.last_point.get("set_winner",false) and replay_event_point!=game.rallies and game.phase in [game.Phase.DEAD,game.Phase.FINISHED]:
		if game.dead_age<1.2 or (is_finite(game.dead_flight_from) and game.bounce_end<=0.) or (game.wall_rebound and game.wall_floor_pending):
			game.hold_deciding_point=true
			game.tick_match(delta,ground)
			game.hold_deciding_point=false
			return
		if try_cinematic_replay(): return
	var finished_live:bool=game.phase==game.Phase.FINISHED and game.track_match_report and game.last_point.get("set_winner",false)
	if (game.between_sets or finished_live) and not game.replay.active and not sim_to_sub:
		if game.rallies>crowd_rally:
			InteractionTrace.begin_work()
			react_to_point()
			InteractionTrace.end_work("point_crowd")
		point_signal=""
		if run_set_break(delta): return
	if grade_card:
		grade_card.visible=not game.replay.active and game.is_human(0) and game.phase!=game.Phase.FINISHED
		if grade_card.visible:
			grade_reason.visible=game.match_clock<game.grade_notice_until
			grade_reason.text=game.grade_notice
			grade_reason.modulate=Color("ff998a") if game.grade_notice.begins_with("−") else Color("83e1af")
			if grade_revision!=game.user_grade_revision:
				var next_grade:=100.*CareerSession.Season.teammate_grade(game.career_stat_lines.get("user",{}))
				target_grade=next_grade
				grade_vp_multiplier.text="×%.2f" % preload("res://scripts/match_vp.gd").grade_multiplier(next_grade*.01)
				grade_revision=game.user_grade_revision
			displayed_grade=target_grade if displayed_grade<0. else move_toward(displayed_grade,target_grade,delta*7.5)
			var rank:=CareerSession.Season.grade_rank(displayed_grade)
			if last_audible_rank>=0 and CareerSession.Season.GRADE_STEPS[last_audible_rank][0]!=CareerSession.Season.GRADE_STEPS[rank][0] and not sim_to_sub and not running_sim:
				grade_tone.stream=preload("res://assets/audio/grade_gain.wav") if rank>last_audible_rank else preload("res://assets/audio/grade_loss.wav")
				grade_tone.play()
			last_audible_rank=rank
			teammate_grade.set_grade(CareerSession.Season.GRADE_STEPS[rank])
			grade_progress.value=inverse_lerp(CareerSession.Season.GRADE_CUTOFFS[rank],CareerSession.Season.GRADE_CUTOFFS[rank+1],displayed_grade)
	try_performance_bench()
	if career_substitution_due():
		if step_career_substitution(delta): return
	if team_benches and game.phase==game.Phase.READY and benches_for_rally!=game.rallies:
		benches_for_rally=game.rallies
		team_benches.update_lineup()
	if team_benches and not game.replay.active: team_benches.advance(delta)
	if cinematic_replay:
		step_cinematic_replay(delta)
		return
	if not game.replay.active:
		if game.rallies<crowd_rally:
			crowd_rally=0
			replay_event_point=-1
			club_excitement=0
			merch_settled=false
		if game.rallies>crowd_rally:
			InteractionTrace.begin_work()
			react_to_point()
			InteractionTrace.end_work("point_crowd")
		if not sim_to_sub and try_cinematic_replay(): return
	if setter_playbook:
		var card_was_visible := setter_playbook.visible
		setter_playbook.update_view(game,delta)
		if card_was_visible!=setter_playbook.visible: refresh_prompts()
	if sim_to_sub: skipped_greeting_rally=game.rallies
	InteractionTrace.begin_work()
	var greeting:=greet_between_points(delta)
	InteractionTrace.end_work("point_greeting")
	if greeting: return
	if club_calls and not game.replay.active and game.phase==game.Phase.READY and signaled_rally!=game.rallies:
		if club_call_rally!=game.rallies:
			club_call_rally=game.rallies
			banner.hide()
			club_calls.open_call(game)
			if is_instance_valid(game_plan) and game_plan.visible: game_plan.hide()
		if game.manual: game.manual_ready_movement(delta,ground,false)
		if not club_calls.advance(delta): return
	elif club_calls and club_calls.visible:
		if (setter_playbook and setter_playbook.visible) or not club_calls.scrimmage or game.replay.active or game.phase in [game.Phase.DEAD,game.Phase.FINISHED]:
			club_calls.hide()
		elif game.phase==game.Phase.LIVE:
			club_calls.advance_after_serve(delta)
	if not game.replay.active and game.phase==game.Phase.READY and signaled_rally!=game.rallies:
		signaled_rally=game.rallies
		point_signal="serve"
		official_age=0.
		official_side=game.service_team
		authorized=false
		whistle.signal_drill(ref,SERVE_WHISTLE_SPEED)
		banner.hide()
	if whistle.signal_time>=0 and not game.replay.active:
		var whistles_before:int=whistle.play_count
		whistle.step_whistle(ref,delta)
		if not authorized and whistle.play_count>whistles_before:
			MenuPresentation.fade_point_music()
			if crowd_bed:
				point_audio_fading=true
				crowd_fade_delay=MenuPresentation.SERVICE_FADE_DELAY
				section_delay=-1.
			authorized=true
			game.replay.service_whistle(game)
			banner.hide()
	if point_signal=="serve": step_official_signal(delta)
	if not authorized and game.phase==game.Phase.READY and not game.replay.active:
		if game.manual: game.manual_ready_movement(delta,ground,false)
		elif game.six_on_six(): game.pose_serve_receive_wait(delta)
	if authorized or game.replay.active or game.phase in [game.Phase.DEAD,game.Phase.FINISHED]:
		if not game.spectator and not game.replay.active and game.manual.context()=="receive": aim_stick(delta)
		if game.replay.active:
			var pads:=StorySession.match_pads()
			var pad:int=pads[0] if not pads.is_empty() else -1
			ReplayControls.move_camera(camera,pad,delta)
			var scrub:=ReplayControls.scrub(pad)
			if scrub!=0.:
				game.replay.playing=false
				game.replay.seek(game,game.replay.clock+delta*scrub)
		if game.phase==game.Phase.DEAD and game.six_on_six():
			point_end_spots.resize(game.players.size())
			for i in game.players.size(): point_end_spots[i]=game.players[i].position
		game.tick_match(delta,ground)
		if game.phase==game.Phase.LIVE and is_in_group("point_break_soundtrack"):
			MenuPresentation.fade_point_music()
	if game.replay.active:
		timeline.max_value=game.replay.duration()
		timeline.set_value_no_signal(game.replay.clock)
		var frame:Dictionary=game.replay.frames[game.replay.index]
		var heading:String=replay_notice if Time.get_ticks_msec()<replay_notice_until else ("Replay" if game.six_on_six() else game.replay_meter.get("label","Replay"))
		if game.replay.show_hands: heading="Block hitboxes ON"
		banner.text="%s   ·   %sx   ·   Frame %d / %d"%[heading,game.replay.speed,game.replay.index+1,game.replay.frames.size()]
		if frame.has("recorded_at"): banner.text+="   ·   "+str(frame.recorded_at)
		banner.show()

	elif game.phase!=game.Phase.READY or game.serve_pending: banner.hide()
	if game.manual and authorized and game.phase==game.Phase.READY and not game.serve_pending and game.is_human(game.server_index()) and not game.replay.active:
		status.text="%s  /  %s"%[ServeRules.LABELS[3-game.serve_style],ServeRules.SPIN_LABELS[game.manual.service.spin]]
	status.visible=game.replay.active or (authorized and (game.phase!=game.Phase.LIVE))
	if game.track_match_report and game.phase==game.Phase.FINISHED and game.dead_age>=1.25 and not game.replay.active and not is_instance_valid(match_summary):
		open_match_summary()
	refresh_prompts()

func clap_hand_closure(player:AudioStreamPlayer) -> float:
	if not player or not player.playing or player.volume_db < -48. or not APPLAUSE_CONTACTS.has(player.stream): return -1.
	var clock:=player.get_playback_position()+AudioServer.get_time_since_last_mix()-clap_output_latency
	var beats:Array=APPLAUSE_CONTACTS[player.stream]
	var next:=beats.bsearch(clock)
	var closed:=0.
	if next<beats.size(): closed=1.-smoothstep(0.,.11,float(beats[next])-clock)
	if next>0: closed=maxf(closed,1.-smoothstep(0.,.14,clock-float(beats[next-1])))
	return closed

func update_spectators(delta:float) -> void:
	var closure:=-1.
	if crowd_clap and not crowd_silent:
		closure=clap_hand_closure(crowd_loop)
		if closure<0.: closure=clap_hand_closure(crowd_clap)
		if closure<0. and crowd_loop.stream==TEMPO_CLAP and game.phase==game.Phase.READY and not game.serve_pending:
			closure=0.
	clap_pose_blend=move_toward(clap_pose_blend,1. if closure>=0. else 0.,delta/(.28 if closure>=0. else .42))
	if closure>=0.: last_clap_closure=closure
	if clap_pose_blend>0.:
		closure=last_clap_closure
		for roof:bool in [false,true]:
			var material:=preload("res://scripts/seated_fan_mesh.gd").reaction_material(roof,6)
			material.set_shader_parameter("hand_closure",closure)
			material.set_shader_parameter("applause_blend",smoothstep(0.,1.,clap_pose_blend))
	crowd_clock+=delta
	if crowd_clock+.000001<crowd_next_update: return
	var target:Vector3=game.ball.global_position if game.ball.visible else (game.serve.ball.global_position if game.serve.ball.visible else Vector3(0.,1.6,game.Net.NET_Z))
	Venue.watch_crowd(crowd_court,target,crowd_clock-crowd_group_updated[crowd_group],
		crowd_clock-crowd_previous_update,crowd_group,CROWD_UPDATE_GROUPS,closure,true)
	crowd_previous_update=crowd_clock
	crowd_group_updated[crowd_group]=crowd_clock
	crowd_group=(crowd_group+1)%CROWD_UPDATE_GROUPS
	# Keep cadence across ordinary frame jitter. Never replay missed crowd work
	# in a burst after a slow frame.
	crowd_next_update=maxf(crowd_next_update+CROWD_GROUP_INTERVAL,crowd_clock)

func set_warmup_skip_visible(value: bool) -> void:
	warmup_skip.visible=value

func can_skip_warmup() -> bool:
	return warmup!=null and not warmup.finished and not game.replay.active

func warmup_pass_held() -> bool:
	if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_Q): return true
	var pads := StorySession.match_pads()
	return not pads.is_empty() and Input.is_joy_button_pressed(pads[0],Xbox.physical(JOY_BUTTON_A))

func can_sim_to_end() -> bool:
	return not warmup and not game.external_point_reset and not game.replay.active and game.phase!=game.Phase.FINISHED

func sim_to_end() -> void:
	if can_sim_to_end():
		sim_to_sub=false
		running_sim=true

func skip_warmup() -> void:
	if warmup: warmup.finish_warmup()

func on_crowd_contact(spike:bool) -> void:
	if running_sim or sim_to_sub or warmup or game.replay.active or game.phase!=game.Phase.LIVE: return
	if chant_rally!=game.rallies:
		chant_rally=game.rallies
		chant_attacks=0
	if spike: chant_attacks+=1
	var tight_finish:=maxi(game.score[0],game.score[1])>=game.win_score-2 and absi(game.score[0]-game.score[1])<=2
	if chant_attacks<2 and not (tight_finish and rally_noise_age>=3.): return
	contact_voice.stream=preload("res://assets/audio/rally_spike.mp3") if spike else preload("res://assets/audio/rally_bump.mp3")
	contact_voice.volume_db=crowd_base_volume+randf_range(-11.,-8.)
	contact_voice.play()

func prepare_crowd_bus(bus_name:StringName=CROWD_BUS) -> void:
	if AudioServer.get_bus_index(bus_name)>=0: return
	AudioServer.add_bus()
	var bus:=AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,bus_name)

func make_crowd_player(stream:AudioStream) -> AudioStreamPlayer:
	var player:=AudioStreamPlayer.new()
	player.bus=CROWD_BUS
	player.stream=stream
	add_child(player)
	return player

func update_crowd_sound(delta:float) -> void:
	var viewing:=not running_sim and not sim_to_sub and (not game.replay.active or cinematic_replay) and not warmup and not (match_summary and match_summary.visible)
	if point_audio_fading:
		var held:=minf(delta,crowd_fade_delay)
		crowd_fade_delay-=held
		for layer in [crowd_section,crowd_cheer,crowd_clap,crowd_vocal]:
			if layer.playing: layer.volume_db=move_toward(layer.volume_db,-60.,(delta-held)*12.)
	var live:=viewing and game.phase==game.Phase.LIVE
	if contact_voice and contact_voice.playing and (not live or game.replay.active): contact_voice.stop()
	var quiet:=not viewing or live or (game.phase==game.Phase.READY and authorized)
	if title_chants>0 and game.phase==game.Phase.FINISHED:
		set_crowd_silent(false)
		if not crowd_loop.playing:
			crowd_loop.stream=CHANT
			crowd_loop.volume_db=crowd_base_volume-5.
			crowd_loop.play()
			title_chants-=1
		return
	if title_chants==0 and game.phase==game.Phase.FINISHED and crowd_loop.stream==CHANT and crowd_loop.playing: return
	if challenge_reaction and game.replay.active and crowd_loop.playing: return
	challenge_reaction=false
	if viewing and game.phase==game.Phase.READY:
		quiet=false
		if crowd_loop_rally!=game.rallies:
			crowd_loop_rally=game.rallies
			distract_serve=game.service_team!=game.venue_home_side and randf()<.35
			var excited:bool=game.last_point.get("highlight","") in CROWD_HIGHLIGHTS or game.last_point.get("long_set",false) or (game.rallies>0 and maxi(game.score[0],game.score[1])>=game.win_score-2)
			clap_speed=STARTING_CLAP_SPEED
			crowd_loop.stream=CHANT if distract_serve else PRE_SERVE_LOOPS.pick_random()
			if excited and randf()<.7: crowd_loop.stream=TEMPO_CLAP
			loop_gap=randf_range(.7,2.)
			crowd_loop.volume_db=crowd_base_volume-12.
		var tossing:bool=game.serve_pending and (not game.serve.has_method("toss_release_time") or game.serve.swing_time>=game.serve.toss_release_time())
		if crowd_loop.stream==TEMPO_CLAP and not crowd_section.playing and (not crowd_clap.playing or authorized):
			step_tempo_clap(delta)
		if tossing:
			camera.h_offset=.005*sin(game.match_clock*21.) if distract_serve and crowd_loop.playing else 0.
			crowd_loop.volume_db=move_toward(crowd_loop.volume_db,-60.,delta*17.)
			crowd_bed.volume_db=move_toward(crowd_bed.volume_db,-60.,delta*15.)
			if game.serve.get_script()==game.SERVES[game.TOPSPIN_SERVE] and toss_gasp_rally!=game.rallies:
				toss_gasp_rally=game.rallies
				crowd_vocal.stream=SOFT_GASP
				crowd_vocal.volume_db=crowd_base_volume-18.
				crowd_vocal.play()
			return
		if crowd_loop.stream!=TEMPO_CLAP and not crowd_loop.playing and not crowd_section.playing and not crowd_clap.playing:
			loop_gap-=delta
			if loop_gap<=0.:
				crowd_loop.play()
				loop_gap=randf_range(.6,2.4)
		if distract_serve and crowd_loop.playing:
			camera.h_offset=.008*sin(game.match_clock*21.)
	else:
		camera.h_offset=0.
		if crowd_loop.playing and not quiet: crowd_loop.stop()
	var bus:=AudioServer.get_bus_index(CROWD_BUS)
	if quiet and not crowd_silent:
		var gain:=move_toward(AudioServer.get_bus_volume_db(bus),-60.,delta*18.)
		AudioServer.set_bus_volume_db(bus,gain)
		if gain<=-60.: set_crowd_silent(true)
	elif not quiet:
		set_crowd_silent(false)
		AudioServer.set_bus_volume_db(bus,0.)
	if opening_applause_pending and not quiet:
		opening_applause_pending=false
		if game.rallies==0 and game.phase==game.Phase.READY:
			crowd_section.stream=preload("res://assets/audio/away_intro.mp3")
			crowd_section.volume_db=crowd_base_volume-12.
			crowd_section.play()
			intro_home_delay=minf(3.,crowd_section.stream.get_length())
			crowd_clap.volume_db=crowd_base_volume-8.
			crowd_clap.play()
	if intro_home_delay>=0.:
		intro_home_delay-=delta
		if intro_home_delay<0. and game.rallies==0 and not authorized and not quiet:
			crowd_section.stream=preload("res://assets/audio/player_intro.mp3")
			crowd_section.play()
	if game.rallies!=crowd_sound_rally:
		if not quiet and game.rallies>crowd_sound_rally and game.last_point.get("reason","")!="Simulated rally":
			point_audio_fading=false
			var highlight:String=game.last_point.get("highlight","")
			var big:bool=highlight in CROWD_HIGHLIGHTS or highlight=="Float serve ace" or (highlight in ["Clean kill","Deflected kill"] and game.last_point.get("speed_kmh",0.)>=70.)
			var late:bool=maxi(game.score[0],game.score[1])>=game.win_score-2 or game.last_point.get("set_winner",false)
			var home_point:bool=game.last_point.get("winner",game.venue_home_side)==game.venue_home_side
			var turnout := smoothstep(300.,5000.,float(match_fans))
			var peak:=crowd_base_volume-3.+3.*turnout+(4. if big else 0.)+(3. if late else 0.)+3.*smoothstep(3.,18.,rally_noise_age)
			cheer_hold=4.5 if big or late else 2.4
			var supporter_gain:=minf(-4.,peak-3.)-(0. if home_point else 6.)
			if home_point or not highlight.is_empty():
				crowd_cheer.stream=BIG_CHEER if big else CROWD_YES
				crowd_cheer.volume_db=supporter_gain
				crowd_cheer.play()
				if big and turnout>.25:
					crowd_roar.volume_db=lerpf(-23.,-10.,turnout) - (0. if home_point else 4.)
					crowd_roar.play()
			else:
				crowd_cheer.stop()
			var clearance:float=game.last_point.get("line_clearance",INF)
			if not home_point and absf(clearance)<=.15:
				crowd_vocal.stream=BOO
				crowd_vocal.volume_db=peak-5.
				crowd_vocal.play()
			elif (game.last_point.get("head_hit",false) or game.last_point.get("tip_kill",false) or (game.last_point.get("hard_attack_out",false) and clearance < -1.5)) and randf()<.65:
				crowd_vocal.stream=LAUGH
				crowd_vocal.volume_db=peak-8.
				crowd_vocal.play()
			elif game.last_point.get("hard_attack_out",false):
				crowd_vocal.stream=GASP
				crowd_vocal.volume_db=minf(-9.,peak-5.)
				crowd_vocal.play()
			elif game.last_point.get("unblocked_attack",false):
				crowd_vocal.stream=OPEN_NET if randf()<.5 else SOFT_GASP
				crowd_vocal.volume_db=peak-(11. if crowd_vocal.stream==SOFT_GASP else 5.)
				crowd_vocal.play()
			elif home_point:
				crowd_vocal.stop()
			else:
				crowd_vocal.stream=SOFT_GASP
				crowd_vocal.volume_db=peak-8.
				crowd_vocal.play()
			section_delay=-1.
			if game.last_point.get("long_set",false) or (not highlight.is_empty() and (big or randf()<.42)):
				crowd_section.stream=CROWD_YES if randf()<.5 else COOL_PLAY
				if game.last_point.get("long_set",false): crowd_section.stream=COOL_PLAY
				elif highlight=="Stuff block": crowd_section.stream=BLOCK_VOICE
				if big and late and crowd_section.stream!=BLOCK_VOICE and not game.last_point.get("long_set",false) and randf()<.4:
					crowd_section.stream=CELEBRATION
				if game.last_point.get("fast_spin_ace",false):
					fast_aces_until_flyby-=1
					if fast_aces_until_flyby<=0:
						crowd_section.stream=ACE_FLYBYS.pick_random()
						fast_aces_until_flyby=randi_range(6,10)
				crowd_section.volume_db=supporter_gain-randf_range(5.,9.)
				section_delay=randf_range(.09,.48)
			crowd_clap.stream=MATCH_APPLAUSE
			if game.last_point.get("set_winner",false): crowd_clap.stream=SET_CLAP
			if crowd_vocal.playing:
				if crowd_section.stream in ACE_FLYBYS and section_delay>=0.: crowd_vocal.stop()
				else: section_delay=-1.
			if section_delay>=0.: crowd_section.volume_db-=2.
			crowd_clap.volume_db=minf(-2.,peak+2.)-(0. if home_point else 3.)
			crowd_clap.play()
		crowd_sound_rally=game.rallies
		rally_noise_age=0.
	if live: rally_noise_age+=delta
	if quiet: return
	if section_delay>=0.:
		section_delay-=delta
		if section_delay<0.: crowd_section.play()
	if not crowd_bed.playing:
		crowd_bed.stream=DISTANT_STANDS
		crowd_bed.volume_db=-60.
		crowd_bed.play(randf_range(.1,crowd_bed.stream.get_length()*.35))
	crowd_bed.volume_db=move_toward(crowd_bed.volume_db,stands_level_db+2.-(7. if crowd_clap.playing or crowd_loop.playing else 0.),delta*24.)
	cheer_hold=maxf(0.,cheer_hold-delta)
	if (live or not viewing or cheer_hold<=0.) and crowd_cheer.playing:
		crowd_cheer.volume_db=move_toward(crowd_cheer.volume_db,-60.,delta*36.)
		if crowd_cheer.volume_db<=-60.: crowd_cheer.stop()

func step_tempo_clap(delta:float) -> void:
	loop_gap-=delta
	if loop_gap>0.: return
	crowd_loop.play()
	loop_gap=CLAP_PERIOD/clap_speed
	clap_speed=minf(clap_speed*2.,8.)

func set_crowd_silent(quiet:bool) -> void:
	if not quiet: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(CROWD_BUS),0.)
	if quiet==crowd_silent: return
	crowd_silent=quiet
	AudioServer.set_bus_mute(AudioServer.get_bus_index(CROWD_BUS),quiet)
	if quiet:
		section_delay=-1.
		for player:AudioStreamPlayer in [crowd_loop,crowd_section,crowd_vocal,crowd_cheer,crowd_clap,crowd_bed,crowd_roar]:
			player.stop()
		crowd_bed.volume_db=-60.

func warmup_cheer() -> void:
	Venue.react_crowd(crowd_court,true)
	if crowd_cheer:
		crowd_cheer.volume_db=crowd_base_volume-7.
		crowd_cheer.play()
		crowd_clap.volume_db=crowd_cheer.volume_db-3.
		crowd_clap.play()

func show_fan_gain(amount: int) -> void:
	if not fan_notice or amount<=0: return
	fan_notice.text="+%d fans"%amount
	fan_notice.show()
	fan_notice_until=Time.get_ticks_msec()+3200

func join_button_held() -> bool:
	for pad in StorySession.match_pads():
		if Input.is_joy_button_pressed(pad,Xbox.physical(JOY_BUTTON_A)): return true
	return Input.is_action_pressed("ui_accept")

func update_bench_hold(delta: float) -> void:
	if not sub_hold: return
	if game.is_human(0) or game.phase==game.Phase.FINISHED or game.replay.active:
		sim_to_sub=false
		sub_hold_time=0.
	else:
		var confirm_held:=join_button_held()
		if not confirm_held: require_join_release=false
		confirm_held=confirm_held and not require_join_release
		sub_hold_time=minf(sub_hold.max_value,sub_hold_time+delta) if confirm_held else 0.
		sim_to_sub=sim_to_sub or sub_hold_time>=sub_hold.max_value
	sub_hold.value=sub_hold_time
	sub_hold.visible=not sim_to_sub and not bench_exchange_live()

func bench_exchange_live() -> bool:
	return exchange_started and game.career_waiting_for_sub

func update_bench_view(delta: float) -> void:
	if not bench_card: return
	var replays: bool=game.replay.active or cinematic_replay
	var benched: bool=not game.is_human(0) and game.phase!=game.Phase.FINISHED
	bench_card.visible=benched and not replays and bench_fade_amount<1.
	if replays: return
	if benched:
		var exchanging := bench_exchange_live()
		bench_caption.text="Substitution" if exchanging else "On the bench"
		bench_glyph.visible=not Xbox.keyboard_prompts() and not sim_to_sub and not exchanging
		bench_action.text=str(exchange_profile.name)+" is entering" if exchanging else (
			"Simulating to substitution…" if sim_to_sub else Xbox.hint("Hold to join match","Hold Enter to join match"))
	if not benched and bench_camera_blend<=0.: return
	if not benched and bench_fade_amount>=.85:
		bench_camera_blend=0.
		apply_match_camera()
		return
	bench_camera_blend=move_toward(bench_camera_blend,1. if benched else 0.,delta*2.2)
	var bench: Node3D=team_benches.teams[0].bench
	var eye := bench.global_position+team_benches.basis*Vector3(-.60,1.10,-1.05)
	var aim := Vector3(-.35,1.42,3.56)
	if bench_exchange_live():
		var entrance: Vector3=team_benches.to_global(team_benches.teams[0].entry)
		aim=aim.lerp(entrance+Vector3.UP*1.30,.40)
	var view:=Transform3D(Basis.IDENTITY,eye).looking_at(aim)
	var amount:=smoothstep(0.,1.,bench_camera_blend)
	camera.transform=match_camera_transform().interpolate_with(view,amount)
	camera.fov=lerpf(camera_settings["Field of view"],73.,amount)

func react_to_point() -> void:
	crowd_rally=game.rallies
	if not sim_to_sub:
		official_side=game.last_point.get("winner",0)
		official_age=0.
		match game.last_point.get("reason",""):
			"Ball down": point_signal="in"
			"Block out": point_signal="touch"
			"Out","Outside the antenna": point_signal="out"
			_: point_signal="award"
		if point_signal=="out" and game.last_point.get("highlight","")=="Deflected kill": point_signal="touch"
		if game.last_point.get("set_winner",false): point_signal="set"
	var featured:bool=game.last_point.get("highlight","") in CROWD_HIGHLIGHTS
	Venue.react_crowd(crowd_court,featured or game.last_point.get("highlight","")=="Clean kill",game.last_point.get("highlight","")=="Stuff block")
	if featured and game.last_point.winner==game.venue_home_side: club_excitement+=1
	if game.phase==game.Phase.FINISHED and not merch_settled and not club_merch_id.is_empty():
		merch_settled=true
		var clubs:=preload("res://scripts/volleyball_world.gd").new()
		clubs.sell_match_merch(club_merch_id,club_attendance,club_excitement)
		clubs.save()

static func automatic_replay_qualifies(point:Dictionary,frequency:int) -> bool:
	if frequency<=0: return false
	var tier:=clampi(frequency-1,0,2)
	var speed:float=point.get("speed_kmh",0.)
	match point.get("highlight",""):
		"Clean kill","Deflected kill": return speed>=[95.,65.,40.][tier]
		"Bounce": return speed>=[95.,65.,45.][tier] or float(point.get("bounce_rise_speed",0.))>=[6.5,5.,3.8][tier]
		"Stuff block": return true
		"Block out": return speed>=[75.,45.,0.][tier]
		"Float serve ace": return speed>=[65.,40.,0.][tier]
		"Spin serve ace": return speed>=[90.,60.,0.][tier]
	return false

func try_cinematic_replay() -> bool:
	if game.external_point_reset or game.rallies==replay_event_point or game.phase not in [game.Phase.DEAD,game.Phase.FINISHED]: return false
	var title:String=game.last_point.get("highlight","")
	var deciding:bool=game.last_point.get("set_winner",false)
	if game.dead_age<(1.2 if deciding else 1.): return false
	var is_ace := title in ["Spin serve ace","Float serve ace"]
	if deciding: title="Set winner" if title.is_empty() else "Set winner · "+title
	var line_margin:=float(game.last_point.get("line_clearance",INF))
	var cpu_challenge:=absf(line_margin)<=.06 and can_challenge(1)
	if not deciding and not cpu_challenge and not automatic_replay_qualifies(game.last_point,MenuPresentation.replay_frequency()): return false
	if cpu_challenge:
		replay_event_point=game.rallies
		challenge_line(1)
		return game.replay.active
	var point_time:float=game.last_point.time
	var cut_start:=point_time-(3.6 if is_ace else 2.8)
	var clip:Array[Dictionary]=[]
	for sample:Dictionary in game.replay.current:
		if sample.time>=cut_start and sample.time<=point_time+maxf(1.2,game.dead_age): clip.append(sample)
	if deciding and clip.size()<2 and not game.replay.previous.is_empty() and float(game.replay.previous.back().time)>=point_time:
		clip.clear()
		for sample:Dictionary in game.replay.previous:
			if sample.time>=cut_start and sample.time<=point_time+1.2: clip.append(sample)
	if clip.size()<2: return false
	if not start_cinematic(clip,title,point_time,int(game.last_point.get("highlight_actor",-1)),deciding): return false
	replay_event_point=game.rallies
	return true

func start_cinematic(clip: Array[Dictionary], title: String, point_time: float, actor: int=-1, single_angle:=false) -> bool:
	live_camera=camera.global_transform
	live_fov=camera.fov
	replay_speed_before_cut=game.replay.speed
	if game.manual: game.manual.clear_input()
	game.replay.toggle(game,true,clip)
	if not game.replay.active: return false
	add_to_group("replay_soundtrack")
	MenuPresentation.refresh_music()
	cinematic_replay=true
	cinematic_point=point_time-float(clip.front().time)
	cinematic_ace=title in ["Spin serve ace","Float serve ace"]
	cinematic_actor=actor
	# Play once in chronological order. Cut from the approach to the finish.
	var impact:=cinematic_point-.45
	var nearest:=INF
	for sample in clip:
		var t:=float(sample.time)-float(clip.front().time)
		if t>cinematic_point or cinematic_actor<0 or cinematic_actor>=mini(game.players.size(),sample.actors.size()): continue
		var root_at:Vector3=game.players[cinematic_actor].get_parent_node_3d().to_global(sample.actors[cinematic_actor].root.origin)
		var gap:=Vector3(sample.ball.origin).distance_squared_to(root_at+Vector3.UP*2.25)
		if gap<nearest:
			nearest=gap
			impact=t
	cinematic_cut=clampf(impact+.09,.1,maxf(.1,cinematic_point-.1))
	cinematic_angle=2 if summary_replay or single_angle or cinematic_point<.65 else 0
	game.replay.seek(game,maxf(0.,impact-(1.55 if cinematic_ace else .95)))
	game.replay.playing=true
	frame_cinematic_angle()
	banner.hide()
	cinematic_caption.text="Replay  ·  "+title
	cinematic_caption.show()
	status.hide()
	refresh_prompts()
	return true

func collect_replay_subjects(clip:Array[Dictionary]) -> void:
	cinematic_subjects.clear()
	cinematic_samples.clear()
	var bounds:=AABB(clip[0].ball.origin,Vector3.ZERO)
	for i in clip.size():
		var sample:=clip[i]
		var ball_at:Vector3=sample.ball.origin
		cinematic_subjects.append(ball_at)
		bounds=bounds.expand(ball_at)
		if cinematic_actor>=0 and cinematic_actor<sample.actors.size() and cinematic_actor<game.players.size():
			var parent:Node3D=game.players[cinematic_actor].get_parent_node_3d()
			var feet:=parent.to_global(sample.actors[cinematic_actor].root.origin)
			var head:=feet+Vector3.UP*2.2
			cinematic_subjects.append(feet)
			cinematic_subjects.append(head)
			bounds=bounds.expand(feet).expand(head)
		if i%maxi(1,ceili(clip.size()/16.))==0 or i==clip.size()-1: cinematic_samples.append(sample)
	cinematic_focus=bounds.get_center()

func clear_court_angle(eye:Vector3) -> bool:
	for sample in cinematic_samples:
		var targets:Array[Vector3]=[sample.ball.origin]
		if cinematic_actor>=0 and cinematic_actor<mini(game.players.size(),sample.actors.size()):
			var parent:Node3D=game.players[cinematic_actor].get_parent_node_3d()
			targets.append(parent.to_global(sample.actors[cinematic_actor].root.origin)+Vector3.UP*1.55)
		for target in targets:
			var ray:=target-eye
			if ray.length_squared()<.01: return false
			if absf(ray.z)>.001:
				var t:=(CourtDimensions.NET_Z-eye.z)/ray.z
				var cross_at:=eye+ray*t
				if t>0. and t<1. and absf(cross_at.x)<5.4 and cross_at.y<2.55: return false
			for j in mini(sample.actors.size(),game.players.size()):
				if j==cinematic_actor or not sample.actors[j].get("visible",true): continue
				var root_at:Vector3=game.players[j].get_parent_node_3d().to_global(sample.actors[j].root.origin)
				var chest:=root_at+Vector3.UP*1.3
				var along:=(chest-eye).dot(ray)/ray.length_squared()
				if along<0. or along>=1.: continue
				var sight:=eye+along*ray
				if (sight-root_at).slide(Vector3.UP).length()<.55 and sight.y<root_at.y+2.1: return false
	return true

func frame_replay_subjects(view:Camera3D,eye:Vector3,focus:Vector3,subjects:Array[Vector3],aspect:float,locked_low:=false) -> float:
	return ReplayControls.frame_replay_subjects(view,eye,focus,subjects,aspect,locked_low)

var cinematic_cut:=0.
var first_eye:=Vector3.ZERO

func frame_cinematic_angle() -> void:
	var review=game.replay
	var segment:Array[Dictionary]=[]
	var end_time:=cinematic_cut if cinematic_angle==0 else cinematic_point+.4
	for sample in review.frames:
		var time:=float(sample.time)-float(review.frames[0].time)
		if time>=review.clock-.025 and time<=end_time+.025: segment.append(sample)
	if segment.is_empty(): segment.append(review.frames[review.index])
	var actor:=cinematic_actor
	# Follow the ball on the receiving side instead of framing the distant hitter.
	if cinematic_angle==1: cinematic_actor=-1
	collect_replay_subjects(segment)
	var net:=CourtDimensions.NET_Z
	var aspect:=camera.get_viewport().get_visible_rect().size.aspect()
	var side:=1. if cinematic_focus.z>=net else -1.
	var flank:=1. if game.rallies%2==0 else -1.
	var center:=clampf(cinematic_focus.x,-3.,3.)
	var eyes:Array[Vector3]=[]
	for sign_x:float in [flank,-flank]:
		var rear:=clampf(cinematic_focus.z+side*4.8,net-11.,net+11.)
		var wing:=net+side*clampf(absf(cinematic_focus.z-net)+1.25,2.,8.)
		# Stay inside the sideline furniture and away from the referee towers.
		var shoulder:=Vector3(clampf(center+sign_x*1.55,-4.4,4.4),2.25,rear)
		var sideline:=Vector3(sign_x*6.4,3.25,wing)
		eyes.append(shoulder if cinematic_angle==0 else sideline)
		eyes.append(Vector3(sign_x*4.4,4.25,net+side*8.3))
		eyes.append(Vector3(sign_x*7.,5.2,wing))
		eyes.append(Vector3(sign_x*7.5,6.8,net+side*6.))
	var best:=INF
	var chosen:=Vector3.INF
	for eye in eyes:
		if not clear_court_angle(eye): continue
		var fov:=frame_replay_subjects(camera,eye,cinematic_focus,cinematic_subjects,aspect,true)
		if fov>ReplayControls.MAX_FOV: continue
		var cost:=eye.distance_to(cinematic_focus)+eye.y*.55
		if cinematic_angle==1:
			var previous:=cinematic_focus.direction_to(first_eye)
			cost+=12.*smoothstep(.55,.95,previous.dot(cinematic_focus.direction_to(eye)))
		if cinematic_angle==0: cost+=absf(eye.x-center)*.75
		if cinematic_angle==1: cost+=absf(eye.z-cinematic_focus.z)*.75
		if cost<best:
			best=cost
			chosen=eye
	if chosen.is_finite():
		frame_replay_subjects(camera,chosen,cinematic_focus,cinematic_subjects,aspect,true)
	else:
		# An obstructed courtside view needs a high angle on the relevant half.
		frame_replay_subjects(camera,Vector3(flank*7.,6.8,net+side*6.),cinematic_focus,cinematic_subjects,aspect)
	if cinematic_angle==0: first_eye=camera.global_position
	cinematic_actor=actor

func step_cinematic_replay(delta:float) -> void:
	var review=game.replay
	if not review.active:
		finish_cinematic_replay()
		return
	review.speed=.38 if absf(review.clock-cinematic_cut)<.26 else .68
	game.tick_match(delta,ground)
	if not review.playing or review.clock>=cinematic_point+.40:
		finish_cinematic_replay()
	elif cinematic_angle==0 and review.clock>=cinematic_cut:
		cinematic_angle=1
		frame_cinematic_angle()

func finish_cinematic_replay() -> void:
	cinematic_replay=false
	if game.replay.active: game.replay.toggle(game,false)
	game.replay.speed=replay_speed_before_cut
	restore_live_camera()
	cinematic_caption.hide()
	refresh_prompts()
	if summary_replay: next_summary_clip()

func play_summary_clips(clips: Array) -> void:
	if saving_result or clips.is_empty(): return
	summary_queue=clips.duplicate()
	summary_replay=true
	match_summary.hide()
	next_summary_clip()

func next_summary_clip() -> void:
	while not summary_queue.is_empty():
		var clip: Dictionary=summary_queue.pop_front()
		var actor:=-1
		for i in game.players.size():
			if game.players[i].display_name==clip.get("athlete",""):
				actor=i
				break
		if start_cinematic(clip.frames,clip.title,clip.time,actor): return
	summary_replay=false
	match_summary.show()
	match_summary.continue_button.grab_focus()

func aim_stick(delta:float) -> void:
	var pads:=StorySession.match_pads()
	if pads.is_empty(): return
	var dir:=Vector2(Input.get_joy_axis(pads[0],JOY_AXIS_RIGHT_X),-Input.get_joy_axis(pads[0],JOY_AXIS_RIGHT_Y))
	if dir.length()<.18: return
	var target:Vector3=game.aim_point if game.aim_point.is_finite() else Vector3(0,.055,8)
	game.set_aim(Vector3(clampf(target.x-dir.x*9.*delta,-6.,6.),.055,clampf(target.z+dir.y*12.*delta,-4.,14.5)))

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED] and is_instance_valid(game) and game.manual:
		game.manual.clear_input()
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(game):
		save_finished_match()

func _exit_tree() -> void:
	if warmup: warmup.close()

func handle_incident(details:Dictionary) -> void:
	if DisplayServer.get_name()=="headless" and incident_directory==INCIDENT_DIRECTORY: return
	if details.type in ["hit_net","under_net"] and not game.lab_incidents: return
	if not game.replay.active: toggle_match_replay()
	replay_notice=details.reason
	replay_notice_until=Time.get_ticks_msec()+4500
	if not game.replay.active:
		get_tree().paused=true
		push_error("Could not open the incident replay. The match is paused.")
	queue_replay_incident(details,game.replay.frames)

func save_current_replay() -> void:
	var path: String = game.save_reviewed_rep("Match",game.rallies,camera,Vector3(0,.9,.4))
	replay_notice="Replay saved" if not path.is_empty() else "Could not save replay"
	replay_notice_until=Time.get_ticks_msec()+1800

func save_replay_for_montage() -> String:
	return game.save_reviewed_rep("Match",game.rallies,camera,Vector3(0,.9,.4),true)

func queue_replay_report(timestamp: String) -> bool:
	var replay = game.replay
	var samples: Array[Dictionary] = replay.frames if replay.active else replay.current
	if not replay.active and (samples.size()<2 or game.phase==game.Phase.READY) and replay.previous.size()>=2:
		samples=replay.previous
	if samples.size()<2: return false
	var frame_index: int = replay.index if replay.active else samples.size()-1
	var sample := samples[frame_index]
	var details := {"type":"manual_replay_report","reason":"Player reported the replay",
		"time":sample.time,"recorded_at":sample.get("recorded_at",timestamp),"reported_at":timestamp,
		"frame":frame_index,"speed":replay.speed,"camera":camera.global_transform,"fov":camera.fov}
	if not replay.active: details["clip"]=GameRecording.save_incident_clip(details)
	queue_replay_incident(details,samples,frame_index)
	return true

func queue_replay_incident(details: Dictionary, samples: Array[Dictionary], end_index := -1) -> void:
	var frames_:Array[Dictionary]=[]
	var end := samples.size()-1 if end_index<0 else mini(samples.size()-1,maxi(1,end_index))
	for i in range(end+1):
		if float(samples[i].time)>=float(details.time)-10.: frames_.append(samples[i])
	var evidence := details.duplicate()
	if end_index>=0: evidence.frame=maxi(0,frames_.size()-1-(end-end_index))
	var record := game.review.replay_record(game,evidence,frames_)
	var task_id := WorkerThreadPool.add_task(
		game.review.store_incident.bind(record,incident_directory),false,"Save incident replay")
	game.highlight_writes.append(task_id)

func try_performance_bench() -> void:
	if not season_match or not team_benches or not game.is_human(0) or game.phase!=game.Phase.READY or game.replay.active or game.serve_pending: return
	if game.rallies<12 or game.rallies-last_performance_bench<14: return
	var stats: Dictionary = game.career_stat_lines.get("user",{})
	if CareerSession.Season.teammate_grade(stats)>=.34: return
	var original: Dictionary=game.players[0].base_attributes
	var role_group: String = CareerSession.Season.RoleGroups.get(original.get("position",""),"")
	if role_group.is_empty(): return
	var reserves: Array = team_benches.teams[0].reserves
	for index in reserves.size():
		var profile: Dictionary = reserves[index].base_attributes
		if str(profile.get("scouting_id","")).begins_with("career:"): continue
		if CareerSession.Season.RoleGroups.get(profile.get("position",""),"")!=role_group: continue
		temporary_bench_slot=index
		temporary_bench_until=game.rallies+2
		last_performance_bench=game.rallies
		apply_coach_sub(0,0,index)
		coach_subs.append([0,0,index])
		game.career_waiting_for_sub=true
		game.update_indicator_participants()
		if game.server_index()==0: game.prepare_serve(game.serve_style)
		authorized=false
		signaled_rally=-1
		banner.text="Coach substitution · Performance"
		banner.show()
		return

func career_substitution_due() -> bool:
	if not game.career_waiting_for_sub or game.phase!=game.Phase.READY or game.replay.active or not team_benches or game.rallies<2: return false
	if game.controlled_identity>=0 and game.active_identities.get(0,-1)!=game.controlled_identity: return false
	if temporary_bench_slot>=0: return game.rallies>=temporary_bench_until
	var zone:int=game.Formation.zone(game.lineup_role(0),game.setter_zones[0])
	return zone in [1,5,6] if game.controlled_identity==6 else zone in [3,4]

func step_career_substitution(delta: float) -> bool:
	if temporary_bench_slot>=0:
		apply_coach_sub(0,0,temporary_bench_slot)
		coach_subs.append([0,0,temporary_bench_slot])
		temporary_bench_slot=-1
		last_performance_bench=game.rallies
		game.career_waiting_for_sub=false
		sim_to_sub=false
		sub_hold_time=0.
		game.update_indicator_participants()
		if game.server_index()==0: game.prepare_serve(game.serve_style)
		authorized=false
		signaled_rally=-1
		banner.text="Coach substitution · Back on court"
		banner.show()
		return false
	if not exchange_started:
		exchange_started=true
		banner.text="Substitution  ·  "+str(exchange_profile.name)
		banner.show()
		whistle.signal_drill(ref,SERVE_WHISTLE_SPEED)
		team_benches.start_exchange(game.players[0],exchange_profile)
	whistle.step_whistle(ref,delta)
	if whistle.signal_time>=0 and whistle.signal_time<.75: return true
	if not team_benches.step_exchange(delta): return true
	exchange_started=false
	game.career_waiting_for_sub=false
	sim_to_sub=false
	sub_hold_time=0.
	if game.controlled_identity in [2,5,6]:
		game.middle_profiles[0][game.controlled_identity]=exchange_profile
		game.middle_stamina[0][game.controlled_identity]=game.players[0].stamina
	game.update_indicator_participants()
	if game.server_index()==0: game.prepare_serve(game.serve_style)
	authorized=false
	signaled_rally=-1
	return false

func open_match_replay() -> void:
	if cinematic_replay or not game.replay.active: toggle_match_replay()

func toggle_match_replay() -> void:
	if cinematic_replay:
		cinematic_replay=false
		cinematic_caption.hide()
		game.replay.speed=replay_speed_before_cut
		# Restore the live state before replacing a short broadcast cut with the rally.
		game.replay.toggle(game,false)
		game.replay.freeze_here(game)
	elif game.replay.active:
		replay_notice_until=0
		restore_live_camera()
		game.replay.freeze_here(game)
		if summary_replay: next_summary_clip()
	else:
		live_camera=camera.global_transform
		live_fov=camera.fov
		game.replay.freeze_here(game)
	if game.manual: game.manual.clear_input()
	if game.replay.active:
		add_to_group("replay_soundtrack")
		MenuPresentation.refresh_music()
		get_viewport().gui_release_focus()
		cinematic_actor=int(game.last_point.get("highlight_actor",-1)) if game.phase in [game.Phase.DEAD,game.Phase.FINISHED] else game.last_player
		collect_replay_subjects(game.replay.frames)
		var eye:=Vector3(8.2,5.8,CourtDimensions.NET_Z-3.8)
		frame_replay_subjects(camera,eye,cinematic_focus,cinematic_subjects,camera.get_viewport().get_visible_rect().size.aspect())
	timeline.visible=game.replay.active
	if warmup:
		warmup_skip.visible=can_skip_warmup()
	refresh_prompts()

func _input(event:InputEvent) -> void:
	if is_instance_valid(game) and game.replay.active and not cinematic_replay and not get_tree().paused and not (is_instance_valid(match_summary) and match_summary.visible):
		# Handle frame controls before focus navigation or rotation selection.
		var step := 0
		if event is InputEventJoypadButton:
			var devices:=StorySession.match_pads()
			if devices.is_empty() or event.device==devices[0]:
				if event.button_index==JOY_BUTTON_DPAD_LEFT: step=-1
				elif event.button_index==JOY_BUTTON_DPAD_RIGHT: step=1
		elif event is InputEventKey:
			if event.keycode==KEY_LEFT: step=-1
			elif event.keycode==KEY_RIGHT: step=1
		if step!=0:
			if event.is_pressed() and not event.is_echo(): game.replay.step_frame(game,step)
			get_viewport().set_input_as_handled()
			return
		var hands_key:bool=event is InputEventKey and event.physical_keycode==KEY_H
		var hands_pad:bool=event is InputEventJoypadButton and event.button_index==JOY_BUTTON_DPAD_UP
		if hands_key or hands_pad:
			if event.is_pressed() and not event.is_echo(): game.replay.toggle_hands(game)
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(game) and game.replay.active and not get_tree().paused and event is InputEventJoypadButton and event.pressed and event.button_index==Xbox.physical(JOY_BUTTON_Y):
		var pads := StorySession.match_pads()
		if pads.is_empty() or event.device==pads[0]:
			save_current_replay()
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(match_summary) and match_summary.visible: return
	if is_instance_valid(game) and game.replay.active and not get_tree().paused and ReplayControls.is_zoom_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE and not get_tree().paused and is_instance_valid(pause_menu):
		pause_menu.show()
		get_viewport().set_input_as_handled()
		return
	var choosing_opening:=opening_rotation_pending and not warmup
	if (choosing_opening or (break_age>0. and timeout_formation.is_empty())) and not get_tree().paused and event.is_pressed() and not event.is_echo():
		var left:bool=event is InputEventJoypadButton and event.button_index==JOY_BUTTON_DPAD_LEFT or event is InputEventKey and event.keycode==KEY_LEFT
		var right:bool=event is InputEventJoypadButton and event.button_index==JOY_BUTTON_DPAD_RIGHT or event is InputEventKey and event.keycode==KEY_RIGHT
		if left or right:
			next_rotation=posmod(next_rotation-1+(-1 if right else 1),6)+1
			get_viewport().set_input_as_handled()
			return
	if choosing_opening and not get_tree().paused: return
	if warmup and not get_tree().paused:
		var presses_replay: bool=(event is InputEventKey and event.physical_keycode==KEY_R) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_BACK)
		if presses_replay and event.is_pressed() and not event.is_echo():
			toggle_match_replay()
			get_viewport().set_input_as_handled()
			return
		var pressed_skip: bool=(event is InputEventKey and event.physical_keycode==KEY_K) or (event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_LEFT_STICK))
		if pressed_skip and event.is_pressed() and not event.is_echo() and can_skip_warmup():
			skip_warmup()
			get_viewport().set_input_as_handled()
			return
		if not game.replay.active:
			if warmup.finished: return
			var pass_key: bool=(event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_A)) or (
				event is InputEventKey and event.physical_keycode in [KEY_SPACE,KEY_Q])
			if not warmup.tossed:
				if pass_key and warmup.user_claimed: game.manual.handle(event)
				return
	if cinematic_replay:
		if get_tree().paused: return
		if event.is_pressed() and not event.is_echo() and ((event is InputEventKey and event.physical_keycode==KEY_R) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_BACK)):
			open_match_replay()
			get_viewport().set_input_as_handled()
			return
		var skip:bool=event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ENTER]
		if event is InputEventJoypadButton and event.pressed:
			skip=event.button_index==Xbox.physical(JOY_BUTTON_A)
		if skip:
			finish_cinematic_replay()
			get_viewport().set_input_as_handled()
		return
	if not game.replay.active and not get_tree().paused and game.manual and game.manual.handle_play_input(event):
		get_viewport().set_input_as_handled()
		return
	if not formation_spots.is_empty() and not game.replay.active:
		if event.is_pressed() and not event.is_echo():
			var space: bool=event is InputEventKey and (event.physical_keycode==KEY_SPACE or event.keycode==KEY_SPACE)
			var confirm: bool=event is InputEventJoypadButton and event.button_index==Xbox.physical(JOY_BUTTON_A)
			if space or confirm:
				skipped_greeting_rally=game.rallies
				get_viewport().set_input_as_handled()
		return
	if game.replay.active and ReplayControls.mouse_camera(camera,event):
		get_viewport().set_input_as_handled()
		return
	if game.manual==null or not game.is_human(0) or game.replay.active or get_tree().paused or is_instance_valid(MenuPresentation.loading_screen): return
	if game.phase in [game.Phase.READY,game.Phase.LIVE] and game.manual.handle(event):
		get_viewport().set_input_as_handled()

func open_game_plan(selected := -1) -> void:
	game_plan.display(game,selected)

func pick_player(mouse:Vector2) -> int:
	var picked:=-1
	var best:=INF
	var front:=INF
	for i in game.players.size():
		var actor=game.players[i]
		var feet:Vector3=actor.global_position
		if camera.is_position_behind(feet): continue
		var base:=camera.unproject_position(feet)
		var head:=camera.unproject_position(feet+Vector3.UP*actor.height_cm*.01)
		var radius:=clampf(head.distance_to(base)*.19,10.,36.)
		var gap:=Geometry2D.get_closest_point_to_segment(mouse,base,head).distance_to(mouse)/radius
		var depth:=camera.global_position.distance_to(feet)
		if gap<=1. and (gap<best-.08 or (absf(gap-best)<=.08 and depth<front)):
			picked=i
			best=gap
			front=depth
	return picked

func _unhandled_input(event:InputEvent) -> void:
	if is_instance_valid(match_summary) and match_summary.visible: return
	if cinematic_replay or not is_instance_valid(ground) or is_instance_valid(MenuPresentation.loading_screen): return
	if is_instance_valid(game_plan):
		if event is InputEventKey and event.keycode==KEY_F3 and event.pressed and not event.echo:
			if game_plan.visible: game_plan.hide()
			else: open_game_plan()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion and not game.spectator and not game.replay.active:
		var src:=camera.project_ray_origin(event.position)
		var dir:=camera.project_ray_normal(event.position)
		var hit=Plane(Vector3.UP,.055).intersects_ray(src,dir)
		if hit is Vector3: game.set_aim(hit)
		return
	var down:bool
	var action:String
	if event is InputEventJoypadButton:
		var devices:=StorySession.match_pads()
		if devices.size() and event.device!=devices[0]: return
		down=event.pressed
		if event.button_index==JOY_BUTTON_BACK: action="replay"
		elif game.replay.active and event.button_index==Xbox.physical(JOY_BUTTON_LEFT_STICK): action="save"
		elif event.button_index==Xbox.physical(JOY_BUTTON_RIGHT_STICK): action="speed"
		elif event.button_index==Xbox.physical(JOY_BUTTON_A): action="jump"
		elif event.button_index==Xbox.physical(JOY_BUTTON_X): action="forearm"
		elif event.button_index==Xbox.physical(JOY_BUTTON_Y): action="hands"
	elif event is InputEventKey and not event.echo:
		down=event.pressed
		action={KEY_SPACE:"jump",KEY_Q:"forearm",KEY_E:"hands",KEY_R:"replay",KEY_F5:"save",KEY_TAB:"speed"}.get(event.keycode,"")
	if action.is_empty(): return
	if not formation_spots.is_empty() and action!="replay": return
	if action=="replay" and down: toggle_match_replay()
	elif game.replay.active:
		if down and action=="jump":
			if game.replay.clock>=game.replay.duration(): game.replay.seek(game,0.)
			game.replay.playing=not game.replay.playing
		if down and action=="save": save_current_replay()
		if down and action=="speed":
			var speeds:=[.25,.125,.0625,1.,.5]
			game.replay.speed=speeds[(speeds.find(game.replay.speed)+1)%speeds.size()]
	else: return
	get_viewport().set_input_as_handled()
