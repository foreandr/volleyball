extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var attack=load("res://scripts/attacking_camp.gd")
	var serve_camp=load("res://scripts/serving_camp.gd")
	var timing_flight:=preload("res://scripts/pass_flight.gd")
	for window:Vector2 in [Vector2(attack.EARLY_LIMIT,attack.LATE_LIMIT),Vector2(serve_camp.SERVE_EARLY,serve_camp.SERVE_LATE)]:
		assert(not timing_flight.black_timing(window.y-.001,window.x,window.y))
		assert(not timing_flight.black_timing(window.x,window.x,window.y))
		assert(not timing_flight.black_timing(window.y,window.x,window.y))
		assert(timing_flight.black_timing(window.x-.001,window.x,window.y) and timing_flight.black_timing(window.y+.001,window.x,window.y))
	print("PASS red contacts stay aimed and only black triggers wild contact on spikes and serves")
	var career=root.get_node("CareerSession")
	career.data=ConfigFile.new()
	career.store_path="user://qa-checkpoint-feedback.cfg"
	career.athlete_id="qa-checkpoint"
	var profile:Dictionary=career.Profile.clean({"name":"Rally Tester","position":"P1","country":"CA"})
	career.data.set_value("athletes",career.athlete_id,profile)
	career.data.set_value("league_unlocked",career.athlete_id,true)
	career.athlete_menu=true
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	current_scene.show_league()
	assert(career.sign_season_offer())
	assert(career.simulate_season(career.Season.next_match_day(career.season_world())-career.Season.Day))
	var fixture:Dictionary=career.Season.user_match(career.season_world(),career.season_world().day)
	var path:String=career.checkpoint_path(fixture)
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	while is_instance_valid(root.get_node("MenuPresentation").loading_screen): await process_frame
	career.play_season_match()
	await scene_changed
	var page=current_scene
	while page.checkpoint_file.is_empty(): await process_frame
	page.set_process(false)
	var opening_audio=root.get_node("MenuPresentation")
	assert(page.is_in_group("point_break_soundtrack") and opening_audio.point_music_active and opening_audio.soundtrack_audible)
	print("PASS gym PA audible before opening authorization")
	var game=page.game
	var story=root.get_node("StorySession")
	assert(story.kit_colors[0]==story.offline_clubs[0].kit)
	assert(story.kit_colors[1]!=story.offline_clubs[1].kit)
	for side in 2:
		var fixture_side:int=1-side if story.offline_controller==1 else side
		var jersey:Color=story.kit_colors[fixture_side]
		assert(page.team_benches.teams[side].color==jersey)
		var accent:Color=story.offline_clubs[fixture_side].match_accent
		assert(accent!=jersey and page.team_benches.teams[side].accent==accent)
		for index:int in game.slots_for(side):
			assert(game.players[index].team_color==jersey)
			assert(game.players[index].shirt_fabric.get_shader_parameter("club_accent")==accent)
	var supporters:=0
	for club in story.offline_clubs:
		for id in club.roster:
			supporters+=career.fans() if id=="user" else int(career.season_world().players[id].fame)
	assert(page.match_fans==mini(supporters,story.offline_clubs[0].arena.capacity))
	var eye:Camera3D=page.camera
	var original:=eye.global_transform
	eye.global_position.y=-3.
	load("res://scripts/replay_controls.gd").move_camera(eye,-1,0.)
	assert(eye.global_position.y>.65)
	eye.global_transform=original
	game.score=[7,3]
	page.update_score_rows()
	var home:int=game.venue_home_side
	assert(game.venue_scoreboard.board_values==Vector2i(game.score[home],game.score[1-home]))
	assert(page.score_rows[home].get_index()<page.score_rows[1-home].get_index())
	assert(page.point_labels[home].text==str(game.score[home]))
	game.score=[0,0]
	game.update_score()
	print("PASS attendance, replay eye clearance and scoreboard team order")
	print("PASS fixture jerseys and team accents on both lineups and benches")
	while is_instance_valid(root.get_node("MenuPresentation").loading_screen): await process_frame
	var shortcut=load("res://scripts/career_sim_shortcut.gd").new()
	root.add_child(shortcut)
	var confirms:=[0]
	shortcut.enabled=true
	shortcut.has_edits=func(): return true
	shortcut.confirm_edits=func(): confirms[0]+=1
	var input:=InputEventJoypadButton.new()
	input.button_index=JOY_BUTTON_Y
	input.pressed=true
	shortcut._input(input)
	shortcut._process(.35)
	input.pressed=false
	shortcut._input(input)
	assert(confirms[0]==0)
	input.pressed=true
	shortcut._input(input)
	shortcut._process(.71)
	assert(confirms[0]==1)
	shortcut.queue_free()
	print("PASS Hold Y confirms pending edits once, tap cancels")
	var controls=game.manual
	for flight:String in ["set","spike"]:
		controls.owners[JOY_BUTTON_A]="block"
		controls.load_block.begin(game.human)
		controls.flight_changed(flight,game.team_size,game.team_size,game.human.global_position+Vector3.RIGHT*3.)
		assert(not controls.load_block.charging and controls.block_buffer<0.)
		assert(controls.owners[JOY_BUTTON_A]=="cancelled")
	controls.owners.erase(JOY_BUTTON_A)
	print("PASS held block cancels on a distant set and an attack")
	var accuracy=preload("res://scripts/reception_accuracy.gd")
	assert(accuracy.serve_receive_radius(50./3.6,40.)>1.25)
	assert(accuracy.serve_receive_radius(50./3.6,90.)<.5)
	print("PASS 50 km/h serve scatter differentiates 40 and 90 reception")
	var struck:int=game.team_size
	game.flight_kind="spike"
	game.last_player=struck
	game.previous_attack_origin=game.players[struck].global_position
	game.launch(game.human.global_position+Vector3.UP,Vector3(8.,4.,0.),"pass",0)
	assert(game.deflected_attack==struck)
	var attacker_id:String=game.career_player_id(struck)
	var before_kills:int=game.career_stat_lines.get(attacker_id,{}).get("kills",0)
	game.career_point(1,"Out","")
	assert(game.career_stat_lines[attacker_id].kills==before_kills+1)
	game.launch(game.human.global_position+Vector3.UP,Vector3(0.,4.,0.),"pass",1)
	assert(game.deflected_attack<0)
	game.begin_point()
	print("PASS attack off a defender and out credits the attacker exactly once")
	page.opening_rotation_pending=false
	game.phase=game.Phase.LIVE
	game.award(1,"Out")
	assert(not FileAccess.file_exists(path))
	game.begin_point()
	page.authorized=true
	page.take_timeout()
	page.show_break_prompt(true)
	assert(page.break_prompt_card.visible and page.break_prompt.caption.text.contains("resume"))
	assert(FileAccess.file_exists(path))
	var server:int=game.server_index()
	var energy:float=game.players[0].stamina.value
	var rows:Dictionary=game.match_report.players.duplicate(true)
	var timeout_snapshot:=FileAccess.get_file_as_bytes(path)
	game.phase=game.Phase.LIVE
	game.award(0,"Out")

	assert(FileAccess.get_file_as_bytes(path)==timeout_snapshot)
	game.simulate_bench_point()
	game.simulate_bench_point()
	assert(FileAccess.get_file_as_bytes(path)==timeout_snapshot)
	while is_instance_valid(root.get_node("MenuPresentation").loading_screen): await process_frame
	career.play_season_match()
	await scene_changed
	page=current_scene
	while page.checkpoint_file.is_empty(): await process_frame
	page.set_process(false)
	game=page.game
	assert(game.score==[0,1] and game.rallies==1 and game.server_index()==server)
	assert(game.match_report.current.timeouts.x==1 and game.match_report.players==rows)
	assert(is_equal_approx(game.players[0].stamina.value,energy))
	var tendency:Dictionary=game.rotation_row(1,3)
	tendency.total=6
	tendency.sets={"left":5,"middle":1}
	assert(not game.middle_commit_read(tendency))
	tendency.sets={"middle":4,"left":2}
	tendency.kills={"middle":2}
	assert(game.middle_commit_read(tendency))
	page.pause_menu.show_section("Stats")
	assert(page.pause_menu.body.get_child_count()==4)
	page.show_rotation_card()
	assert(page.rotation_panel.visible and page.rotation_positions.size()==6)
	assert(page.rotation_faces.size()==6 and page.rotation_faces[0].texture!=null)
	game.manual.height_requested=true
	game.manual.requested_tempo=3
	game.career_waiting_for_sub=false
	assert(game.scrimmage_route_tempo(0)==3)
	assert(game.manual_play_trajectory(0,Vector3(0,2.4,1)).tempo==3)

	var old_zone:int=game.setter_zones[0]
	var old_phase:int=game.phase
	var old_expected:int=game.expected_hitter
	game.phase=game.Phase.LIVE
	game.expected_hitter=0
	for rotation in range(1,7):
		game.setter_zones[0]=rotation
		if game.attack_route_for(0)=="left": break
	assert(game.attack_route_for(0)=="left")
	var direction:=InputEventJoypadButton.new()
	direction.button_index=page.Xbox.physical(JOY_BUTTON_DPAD_RIGHT)
	direction.pressed=true
	assert(game.manual.handle(direction))
	assert(game.manual.location_label("left")=="Inside")
	assert(is_equal_approx(game.attack_lane_for(0).x,2.8))
	assert(is_equal_approx(game.manual_play_trajectory(0,Vector3(0,2.4,2.)).pin.x,2.8))
	direction.pressed=false
	game.manual.handle(direction)
	direction.button_index=page.Xbox.physical(JOY_BUTTON_DPAD_LEFT)
	direction.pressed=true
	game.manual.handle(direction)
	assert(is_equal_approx(game.attack_lane_for(0).x,3.65))
	direction.pressed=false
	game.manual.handle(direction)
	game.setter_zones[0]=old_zone
	game.expected_hitter=old_expected
	game.phase=old_phase
	print("PASS six-on-six attacker D-pad selects inside and outside set lanes")
	assert(career.Season.Accolades["cover"]=="Block covers")
	assert(career.Season.performance_awards({},{"cover":2},"Set",1.)[0].label=="Block covers")
	page.crowd_loop.stream=page.TEMPO_CLAP
	page.clap_speed=page.STARTING_CLAP_SPEED
	page.loop_gap=0.
	for speed:float in [.5,1.,2.,4.,8.,8.]:
		page.step_tempo_clap(page.loop_gap+.001)
		assert(page.crowd_loop.playing and is_equal_approx(page.loop_gap,page.CLAP_PERIOD/speed))
	page.crowd_loop.stop()
	var previous_phase:int=game.phase
	var previous_point:Dictionary=game.last_point.duplicate()
	var crowd_rally:int=game.rallies
	game.phase=game.Phase.LIVE
	page.update_crowd_sound(2.)
	assert(not page.crowd_silent)
	page.update_crowd_sound(1.5)
	assert(page.crowd_silent)
	page.on_crowd_contact(true)
	page.on_crowd_contact(true)
	assert(page.contact_voice.playing and page.contact_voice.stream.resource_path.ends_with("rally_spike.mp3"))
	page.on_crowd_contact(false)
	assert(page.contact_voice.stream.resource_path.ends_with("rally_bump.mp3") and page.crowd_silent)
	page.update_crowd_sound(18.)
	assert(not page.crowd_bed.playing and not page.crowd_vocal.playing and not page.crowd_cheer.playing and not page.crowd_clap.playing)
	game.phase=game.Phase.DEAD
	game.rallies+=1
	game.last_point={"reason":"Ball down"}
	page.update_crowd_sound(.016)
	assert(page.crowd_bed.playing and not page.crowd_silent)
	var normal_cheer:float=page.crowd_cheer.volume_db
	assert(page.crowd_clap.playing and page.crowd_clap.stream==page.MATCH_APPLAUSE and page.crowd_cheer.bus==page.crowd_clap.bus)
	assert(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(page.crowd_cheer.bus))==0)
	game.rallies+=1
	game.last_point={"reason":"Ball down","highlight":"Stuff block","set_winner":true}
	page.update_crowd_sound(.016)
	assert(page.crowd_cheer.playing and page.crowd_cheer.volume_db>normal_cheer)
	assert(not page.crowd_vocal.playing and page.crowd_clap.stream==page.SET_CLAP)
	page.update_crowd_sound(.5)
	assert(page.crowd_section.playing and page.crowd_cheer.stream==page.BIG_CHEER and page.crowd_clap.playing)
	game.rallies+=1
	game.last_point={"winner":1-game.venue_home_side,"reason":"Ball down","highlight":"Stuff block"}
	page.update_crowd_sound(.016)
	assert(page.crowd_vocal.playing and page.crowd_cheer.playing and page.crowd_clap.playing)
	game.rallies+=1
	game.last_point={"winner":1-game.venue_home_side,"reason":"Under the net"}
	page.update_crowd_sound(.016)
	assert(page.crowd_vocal.playing and not page.crowd_cheer.playing)
	game.rallies+=1
	game.last_point={"winner":game.venue_home_side,"reason":"Out","hard_attack_out":true}
	page.update_crowd_sound(.016)
	assert(page.crowd_vocal.playing and page.crowd_vocal.stream==page.GASP)
	game.rallies+=1
	game.last_point={"winner":1-game.venue_home_side,"reason":"Out","line_clearance":-.04}
	page.update_crowd_sound(.016)
	assert(page.crowd_vocal.stream==page.BOO)
	game.rallies+=1
	game.last_point={"winner":game.venue_home_side,"reason":"Ball down","long_set":true}
	page.update_crowd_sound(.016)
	page.update_crowd_sound(.6)
	assert(page.crowd_section.stream==page.COOL_PLAY and page.crowd_section.playing)
	var previous_count:int=page.fast_aces_until_flyby
	page.fast_aces_until_flyby=1
	game.rallies+=1
	game.last_point={"reason":"Ball down","highlight":"Float serve ace"}
	page.update_crowd_sound(.016)
	assert(page.fast_aces_until_flyby==1)
	game.rallies+=1
	game.last_point={"reason":"Ball down","highlight":"Spin serve ace","fast_spin_ace":true}
	page.update_crowd_sound(.016)
	page.update_crowd_sound(.6)
	assert(page.crowd_section.stream in page.ACE_FLYBYS and page.crowd_section.playing)
	page.fast_aces_until_flyby=previous_count
	game.last_point=previous_point
	game.phase=previous_phase
	game.rallies=crowd_rally
	page.crowd_sound_rally=crowd_rally
	print("PASS live rally silence, dead-ball chatter, amplified point cheer, cover accolade")
	var original_rallies:int=game.rallies
	var patterns:Dictionary={}
	var scout=preload("res://scripts/match_plan_court.gd").new()
	for rally in 48:
		game.rallies=rally
		game.choose_opponent_pattern()
		patterns[str(game.opponent_pattern)]=true
		scout.display_front_row(game,1)
		var visible_calls:=0
		for row in scout.front_row:
			if row.has("play"): visible_calls+=1
		assert(visible_calls>=2)
		for hitter in game.slots_for(1):
			if game.Formation.zone(game.lineup_role(hitter),game.setter_zones[1]) not in [2,3,4]: continue
			var slot:int=game.opponent_route_slot(game.attack_route_for(hitter))
			if slot<0: continue
			var pair:Vector2i=game.opponent_pattern[slot]
			assert(is_equal_approx(game.attack_lane_for(hitter).x,game.HitterLocations.target_x(slot,pair.x,-1.5)))
			var contact:Vector3=game.attack_lane_for(hitter)
			var stage:Vector3=game.HitterLocations.angled_start(contact,contact-Vector3.BACK*2.1,game.opponent_entry_angles[slot])
			assert(is_equal_approx(stage.distance_to(contact),2.1) and stage.z<contact.z-1.6)
			assert(game.six_set_tempo(hitter,Vector3(-1.5,2.5,3.))==pair.y)
	assert(patterns.size()==game.CPU_PATTERNS.size())
	scout.free()
	game.rallies=original_rallies
	game.choose_opponent_pattern()
	print("PASS opponent route and tempo packages across 48 rallies and block-defense game plan")
	var audio=root.get_node("MenuPresentation")
	audio.start_point_music(page)
	assert(audio.point_music_active and audio.music.playing)
	var cue:float=audio.music.get_playback_position()/audio.music_duration(audio.music_track)
	assert(cue>=.24 and cue<=.76)
	audio.step_practice_music(.4)
	assert(AudioServer.get_bus_effect_count(audio.music_bus)==2 and audio.music.pitch_scale==1.)
	game.begin_point()
	page.skipped_greeting_rally=game.rallies
	page.signaled_rally=-1
	var blows:int=page.whistle.play_count
	var extended:=Vector3.INF
	var wrist:=-1
	var swept:=false
	for tick in 720:
		page.step_match_view(1./60.)
		if page.point_signal!="serve": continue
		var rig:Skeleton3D=page.ref.skeleton
		if wrist<0:
			var side_x:=signf(rig.to_local(game.frames[page.official_side].to_global(Vector3(0,0,-3))).x)
			var left:=rig.find_bone("upperarm_l")
			wrist=rig.find_bone("hand_l" if signf(rig.get_bone_global_rest(left).origin.x)==side_x else "hand_r")
		if page.official_age>.24 and not extended.is_finite(): extended=rig.get_bone_global_pose(wrist).origin
		if page.official_age>.99:
			assert(extended.distance_to(rig.get_bone_global_pose(wrist).origin)>.25)
			swept=true
			break
	assert(swept and page.whistle.play_count==blows+1 and audio.point_music_fading)
	print("PASS service whistle triggers PA fade and the referee sweeps his hand across his body")
	var whistle_gain:float=audio.break_music_gain
	audio.step_practice_music(.10)
	assert(audio.point_music_active and is_equal_approx(audio.break_music_gain,whistle_gain))
	audio.step_practice_music(.40)
	assert(audio.point_music_active)
	assert(audio.break_music_gain<whistle_gain)
	audio.step_practice_music(audio.SERVICE_WHISTLE_FADE)
	assert(not audio.point_music_active and not page.is_in_group("point_break_soundtrack"))
	for call in ["in","out","touch","serve","set"]:
		page.point_signal=call
		page.official_age=0.
		page.step_official_signal(.45)
		page.step_official_signal(2.)
		assert(page.point_signal.is_empty())
	print("PASS between-point cue, whistle fade and five official signals")
	game.score=[10,1]
	game.phase=game.Phase.LIVE
	game.award(0,"Out")
	assert(game.last_point.set_winner)
	page.run_set_break(.016)
	var music=root.get_node("MenuPresentation")
	assert(page.is_in_group("gym_break_soundtrack") and music.break_music_active)
	var gain:float=music.break_music_gain
	music.step_practice_music(.3)
	assert(music.break_music_gain>gain and music.break_music_gain<1.)
	while is_instance_valid(root.get_node("MenuPresentation").loading_screen): await process_frame
	career.play_season_match()
	await scene_changed
	page=current_scene
	while page.checkpoint_file.is_empty(): await process_frame
	page.set_process(false)
	game=page.game
	assert(game.between_sets and game.sets_won==Vector2i(1,0) and game.match_report.sets.size()==1)
	page.show_rotation_card()
	var service_notice:String=page.rotation_service.text
	game.begin_point()
	assert(service_notice==("We serve first" if game.service_team==0 else "We receive first"))
	assert(game.score==[0,0] and game.match_report.current.timeouts==Vector2i.ZERO)
	game.score=[10,10]
	game.win_score=11
	while game.phase!=game.Phase.FINISHED and game.sets_won==Vector2i(1,0): game.simulate_bench_point()
	var saved:=ConfigFile.new()
	assert(saved.load(path)==OK)
	assert(saved.get_value("match","v1").sets_won==game.sets_won)
	DirAccess.remove_absolute(path)
	print("PASS career reload at timeout and set boundaries only; service, stamina, report, rotation card and middle commitment")
	for side in 2:
		var setter:int=game.first_on(side)+game.lineup_roles[side].find(0)
		game.receiving_team=side
		game.possession_team=1-side
		game.last_player=game.first_on(1-side)
		game.touches=0
		game.last_was_block=false
		game.touched_tape=false
		game.phase=game.Phase.LIVE
		game.flight_kind="serve"
		game.cpu_choice=setter
		game.select_receiver()
		assert(game.cpu_choice>=0 and game.cpu_choice!=setter)
		game.receive_contact(setter,game.players[setter].global_position,Vector3.DOWN,0)
		assert(game.touches==0)
		game.possession_team=side
		game.touches=1
		game.flight_kind="pass"
		game.last_player=game.cpu_choice
		game.rally_setter=setter
		game.select_receiver()
		assert(game.cpu_choice==setter and not game.setter_skips_serve_receive(setter))
		for kind in ["spike","free","dump","block"]:
			game.flight_kind=kind
			game.receiving_team=side
			game.possession_team=1-side
			game.touches=0
			game.last_player=game.first_on(1-side)
			var contact:Vector3=game.frames[side].to_global(Vector3(0,1.1,1.))
			game.ball.global_position=contact
			game.receive_contact(setter,contact,Vector3.DOWN,0,true)
			assert(game.last_player==setter and game.touches==1)
	print("PASS both setters skip serve receive, take second contact and play rally defense")
	game.service_team=0
	game.setter_zones[1]=5
	game.begin_point()
	var lane:=Vector3(-3.95,.04,-4.3)
	var initial:PackedVector2Array=game.receive_marks[1].duplicate()
	var last_gap:=INF
	var first_gap:=INF
	for attempt in 6:
		if attempt>0: game.serve_coverage[1].beaten(lane)
		game.begin_point()
		var gap:=INF
		for i:int in game.slots_for(1):
			var role:int=game.lineup_role(i)
			var mark:Vector2=game.receive_marks[1][role]
			assert(game.players[i].position.is_equal_approx(game.Formation.on_court(mark)))
			if role!=0:
				gap=minf(gap,game.players[i].position.distance_to(lane))
		for edge in game.Formation.receive_edges(game.setter_zones[1]):
			assert(game.receive_marks[1][edge.x][edge.z]<=game.receive_marks[1][edge.y][edge.z]+.0001)
		assert(gap<=last_gap+.001)
		if attempt==0: first_gap=gap
		last_gap=gap
	assert(first_gap-last_gap>.6)
	assert(not game.receive_marks[1][0].is_equal_approx(initial[0]))
	print("PASS repeated aces: nearest receiver gap ",first_gap," -> ",last_gap," metres")
	# Three reception lanes, with a strong passer on the left, a weak passer
	# on the right, and a libero in the middle with deliberately poor ratings.
	var offset:=-1
	for index:int in game.slots_for(1):
		if game.lineup_role(index)==0: continue
		offset+=1
		var actor=game.players[index]
		var skill:=85 if offset==0 else (40 if offset==1 else 10)
		actor.attributes["Forearm reception"]=skill
		actor.attributes["Hand reception"]=skill
		actor.attributes["position"]="Libero" if offset==2 else "P1"
		game.active_identities.erase(index)
		var marks:PackedVector2Array=game.receive_marks[1]
		marks[game.lineup_role(index)]=Vector2([.1,.9,.5][offset] if offset<3 else .5,.75 if offset<3 else .01)
		game.receive_marks[1]=marks
	var weak:=0
	var libero:=0
	game.players[0].attributes["Volleyball IQ"]=50
	seed(442)
	for trial in 300:
		var aim:Vector3=game.pick_serve_lane(0,Vector3(0.,.1,10.75),0)
		var local:Vector3=game.frames[1].to_local(game.frames[0].to_global(aim))
		if local.x< -1.8: weak+=1
		elif absf(local.x)<=1.8: libero+=1
	assert(weak>150 and weak<240 and libero>0 and libero<=30)
	print("PASS serve targets over 300 decisions: weak passer ",weak,", libero ",libero)
	game.phase=game.Phase.FINISHED
	page.break_age=0.
	page.baseline_reached=false
	page.timeout_formation.clear()
	page.run_set_break(.1)
	assert(page.whistle.long_signal and not is_instance_valid(page.match_summary))
	for step in 200:
		if page.baseline_reached: break
		page.run_set_break(.05)
	assert(page.baseline_reached and is_instance_valid(page.match_summary))
	for actor in game.players:
		assert(absf(actor.position.z-(game.Net.NET_Z-game.CourtDimensions.HALF_LENGTH)) < .06)
	print("PASS final whistle and baseline ceremony precede summary")
	page.queue_free()
	await process_frame
	await process_frame
	quit()
