extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(2951)
	change_scene_to_file("res://scenes/block_defense_scenario.tscn")
	await scene_changed
	await process_frame
	var page=current_scene
	page.set_process(false)
	var g=page.game
	g.instructions.clear()
	page.defense.select(2)
	page.offense.select(0)
	page.quality.select(0)
	page.repeat_option.button_pressed=true
	page.set_peaks.clear()
	assert(check_tempo_preview(page))
	for lane:String in g.ROUTES:
		var cell:Button=page.find_child(lane+"_off",true,false)
		cell.grab_focus()
		for down in [true,false]:
			var event:=InputEventAction.new()
			event.action="ui_accept"
			event.pressed=down
			root.push_input(event,true)
		assert(cell.button_pressed and page.selected_tempos[lane]==-1)
	assert(page.run_button.disabled and not g.start_attack_plan(3,1,page.selected_tempos,true))
	var right:Button=page.find_child("right_2",true,false)
	right.button_pressed=true
	right.pressed.emit()
	assert(not page.run_button.disabled)
	page.setup=page.selected_setup()
	assert(page.restore_tempos(page.setup)==page.selected_tempos)
	assert(page.restore_tempos({"offense":1,"role":1,"tempo":3}).right==3)
	page.show_settings(false)
	page.run_feed(false)
	for rep in 2:
		for tick in 650:
			g.tick_match(1./60.,page.ground)
			if g.released_route!="": break
		assert(g.released_route=="right" and g.released_tempo==2)
		assert(g.expected_hitter==g.feed_hitter and g.attack_lane_for(g.feed_hitter).x< -3.)
		if rep==0:
			g.award(0,"Test feed complete")
			page.toggle_match_replay()
			var before:int=g.feed_number
			for t in 4: page._process(1.)
			assert(g.replay.active and g.feed_number==before)
			page.toggle_match_replay()
			page.show_settings(true)
			page._process(4.)
			assert(g.feed_number==before)
			page.show_settings(false)
			# Let the bounce play before the lab starts a fresh serve.
			for frame in 420:
				page._process(1./60.)
				if g.feed_number>before: break
			assert(g.feed_number>before and not g.replay.previous.is_empty())
	print("PASS 20 tempo cells, all-off guard, saved settings, right-side-only repeat and replay/placement preserves the rally")
	var mix:={"left":1,"middle":0,"pipe":3,"right":-1}
	assert(g.start_attack_plan(3,1,mix,true))
	var found:Dictionary={}
	var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
	for opening in 60:
		assert(g.start_attack_plan(3,1,mix,true,true))
		g.receiving_team=1
		g.possession_team=1
		g.flight_kind="pass"
		g.touches=1
		g.flight_number=g.feed_number
		var hitter:int=g.hitter_for_set(setter)
		var lane:String=g.Formation.attack_route(g.lineup_role(hitter),1)
		assert(mix[lane]>=0 and g.six_set_tempo(hitter,Vector3.ZERO)==mix[lane])
		if lane=="pipe":
			assert(g.pin_tempo(setter,hitter,g.SETTER_BASE,mix[lane])==1)
			assert(g.preview_set(lane,0,1)==g.preview_set(lane,1,1))
		for frame in 12: assert(g.hitter_for_set(setter)==hitter)
		found[lane]=int(found.get(lane,0))+1
	assert(found.size()==3 and not found.has("right"))
	var right_transition:int=g.first_on(1)+g.lineup_roles[1].find(g.role_for_route("right",1))
	assert(not g.attack_route_allowed(setter,right_transition))
	g.flight_number+=4
	g.transition_possession[1]=true
	assert(not g.planned_pass() and g.attack_route_allowed(setter,right_transition))
	assert(g.scenario_set_choice(setter,right_transition).is_empty())
	assert(not is_finite(g.requested_set_peak(setter,right_transition,1,Vector3.ZERO,Vector3.ZERO)))
	var side:Node3D=g.frames[1]
	var contact:=Vector3(-1.4,2.55,1.8)
	var world_contact:=side.to_global(contact)
	g.phase=g.Phase.LIVE
	g.serve.moved_after_contact=true
	g.first_ball_source="spike"
	var passer:int=g.front_middle(1)
	g.launch(world_contact,Vector3.UP*4.,"pass",passer)
	g.rally_setter=setter
	g.cpu_choice=setter
	for index:int in g.slots_for(1):
		if index!=right_transition and index!=setter: g.interrupted_hitters[index]=true
	g.players[right_transition].position=g.attack_lane_for(right_transition)-Vector3.BACK*1.9
	g.receive_contact(setter,world_contact,Vector3.UP*4.,1)
	assert(g.flight_kind=="set" and g.expected_hitter==right_transition and g.actual_tempo>=2)
	assert(not "lab selection" in g.set_decision)
	print("PASS opening draws from enabled options; transition may set the previously disabled right pin")
	var times:Array[float]=[]
	for tempo in 3:
		seed(185)
		g.start_feed(3,1,g.role_for_route("right",1),true,tempo,{"right":tempo})
		for tick in 480:
			g.step_match(1./60.,page.ground)
			if g.released_route!="": break
		print("Tempo ",tempo," released ",g.released_route," ",g.set_decision)
		assert(g.released_route=="right" and g.released_tempo==tempo)
		times.append(g.set_strike_pace.arc_time(g.attackers[1].pin_arrival))
	print("Opening pin tempo 0/1/2 flight times in seconds ",times)
	assert(times[1]-times[0]>=.10 and times[2]-times[1]>=.10)
	var left:int=g.first_on(1)+g.lineup_roles[1].find(g.role_for_route("left",1))
	var right_index:int=g.first_on(1)+g.lineup_roles[1].find(g.role_for_route("right",1))
	g.flight_kind="pass"
	g.flight_number=g.feed_number
	assert(g.libero_outlet(setter,left)==right_index)
	assert(not g.attack_route_allowed(setter,left))
	assert(g.attack_route_allowed(setter,right_index))
	assert(g.start_attack_plan(3,1,{"middle":1},true))
	g.flight_kind="pass"
	g.flight_number=g.feed_number
	assert(g.libero_outlet(setter,left)==-1)
	print("PASS disabled zone 4 excluded from libero and emergency pin selection")
	# Verify the configured peak reaches the physical flight, after AI runway fitting.
	g.set_peaks={"right/0":3.30}
	seed(185)
	g.start_feed(3,1,g.role_for_route("right",1),true,0,{"right":0})
	for tick in 480:
		g.step_match(1./60.,page.ground)
		if g.released_route!="": break
	assert(g.released_route=="right" and g.released_tempo==0)
	assert(is_equal_approx(g.last_set_apex,3.30))
	assert(is_equal_approx(g.origin.y+g.velocity.y*g.velocity.y/(2.*g.Flight.GRAVITY),3.30))
	g.set_peaks.clear()
	print("PASS custom peak reaches the live set and Auto restores the reference arc")
	check_short_pin_feed(page)
	var steady := check_cross_pin_low_override(page,[1./60.])
	var stuttered := check_cross_pin_low_override(page,[1./120.,1./24.,.110,1./72.,1./30.])
	assert(steady.origin.distance_to(stuttered.origin)<.005 and steady.velocity.distance_to(stuttered.velocity)<.015)
	print("PASS #510 hits the same point and launches at the same velocity with steady and irregular frame delivery")
	check_off_net_tube(page)
	check_custom_middle_zero(page)
	check_high_release_middle_zero(page)
	check_middle_block_commit(page)
	check_strike_pace_by_route(page)
	check_set_selection_against_arrival(page)
	check_set_patterns(page)
	check_recorded_pipe(page)
	check_volleyball_iq(page)
	await check_manual_middle()
	quit()

func check_tempo_preview(page: Node) -> bool:
	var g=page.game
	var before:int=g.flight_number
	var apex:=0.
	var duration:=0.
	for tempo in 4:
		var button:Button=page.find_child("left_%d"%tempo,true,false)
		button.pressed.emit()
		var arc:Dictionary=page.set_preview
		assert(page.preview_ball.visible and page.preview_path.visible)
		assert(arc.release.x==g.SETTER_BASE.x and arc.release.z==g.SETTER_BASE.z)
		print("PREVIEW tempo ",tempo," ",arc)
		assert(arc.apex>apex and arc.duration>duration)
		apex=arc.apex
		duration=arc.duration
		assert(absf(page.set_preview_position(arc.motion.y/g.Flight.GRAVITY).y-apex)<.002)
		page._process(duration*.40)
		assert(page.preview_ball.position.is_equal_approx(page.set_preview_position(duration*.40)))
		assert(g.flight_number==before)
	page.select_tempo("left",0)
	var untouched:float=page.set_preview.apex
	page.peak_slider.value=3.20
	assert(is_equal_approx(page.set_preview.apex,3.20) and page.set_preview.apex<untouched-1.)
	assert(is_equal_approx(page.ScenarioMatch.clean_set_peaks(page.selected_setup().set_peaks)["left/0"],3.20))
	page.select_tempo("left",1)
	assert(not is_equal_approx(page.set_preview.apex,3.20))
	page.select_tempo("left",0)
	assert(is_equal_approx(page.set_preview.apex,3.20))
	page.peak_auto.pressed.emit()
	assert(is_equal_approx(page.set_preview.apex,untouched) and page.set_peaks.is_empty())
	var off:Button=page.find_child("left_off",true,false)
	off.pressed.emit()
	assert(not page.preview_ball.visible and not page.preview_path.visible)
	page.select_tempo("left",1)
	page.show_settings(false)
	assert(not page.preview_ball.visible and not page.preview_path.visible)
	page.show_settings(true)
	assert(page.preview_ball.visible)
	print("PASS tempo preview shows increasing apex and flight time, animates at the calculated speed, pauses the rally, and clears on X or exit")
	return true

func check_short_pin_feed(page: Node) -> void:
	var g=page.game
	seed(422)
	g.set_peaks={"left/0":3.60}
	var reference:Dictionary=g.preview_set("left",0,1,3.60)
	for ready:bool in [true,false]:
		assert(g.start_attack_plan(3,1,{"left":0},true))
		var hitter:int=g.feed_hitter
		var setter:int=g.first_on(1)+g.lineup_roles[1].find(4)
		var passer:int=g.first_on(1)+g.lineup_roles[1].find(5)
		var lane:Vector3=g.attack_lane_for(hitter)
		var frame:Node3D=g.frames[1]
		var point:=Vector3(lane.x-1.25,2.55,2.82)
		var world_point:=frame.to_global(point)
		g.phase=g.Phase.LIVE
		g.serve.moved_after_contact=true
		g.possession_team=1
		g.touches=1
		g.launch(world_point,Vector3.UP*4.,"pass",passer)
		g.feed_number=g.flight_number
		g.rally_setter=setter
		g.cpu_choice=setter
		g.rally_hitter=hitter
		g.first_ball_source="spike"
		var staging:Vector3=g.pin_staging(hitter,lane,true)
		assert(staging.distance_to(lane)<1.56 and g.prepare_fast_pin(hitter))
		g.players[hitter].position=staging if ready else staging-Vector3.BACK*2.0
		var entry:Vector3=lane-g.players[hitter].position
		g.players[hitter].rotation.y=atan2(entry.x,entry.z)
		g.players[setter].position=Vector3(point.x,g.PLAYER_GROUND_Y,point.z-.14)
		g.receive_contact(setter,world_point,Vector3.UP*5.,1)
		assert(g.released_route=="left" and g.released_tempo==(0 if ready else 2))
		if ready:
			var driver:Node3D=g.attackers[1]
			print("SHORT PIN WINDOW ",g.last_set_apex," vs ",reference.apex," / ",driver.pin_arrival," vs ",reference.duration," ",g.set_decision)
			assert(g.last_set_apex<reference.apex and g.set_strike_pace.arc_time(driver.pin_arrival)<reference.duration)
			var airborne:=false
			for tick in 135:
				g.tick_match(1./60.,page.ground)
				airborne=airborne or g.players[hitter].position.y>g.PLAYER_GROUND_Y+.15
				if g.flight_kind=="spike" or g.phase==g.Phase.DEAD: break
			print("SHORT PIN ",g.set_decision," airborne ",airborne," attack ",g.attack_decision)
			assert(airborne and g.flight_kind=="spike" and g.last_player==hitter)
	g.set_peaks.clear()
	print("PASS short emergency zero stays lower and faster, hitter attacks; an unready hitter gets tempo two")

func check_cross_pin_low_override(page:Node,frame_times:Array[float]) -> Dictionary:
	var g=page.game
	seed(510)
	g.set_peaks={"left/0":4.15}
	assert(g.start_attack_plan(3,1,{"left":0},true))
	var hitter:int=g.feed_hitter
	var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
	var passer:int=g.first_on(1)+g.lineup_roles[1].find(5)
	var lane:Vector3=g.attack_lane_for(hitter)
	var frame:Node3D=g.frames[1]
	var point:=Vector3(-3.6,2.86,2.85)
	var world_point:=frame.to_global(point)
	g.phase=g.Phase.LIVE
	g.possession_team=1
	g.touches=1
	g.launch(world_point,Vector3.UP*4.,"pass",passer)
	g.feed_number=g.flight_number
	g.rally_setter=setter
	g.cpu_choice=setter
	g.first_ball_source="serve"
	g.players[setter].position=Vector3(point.x,g.PLAYER_GROUND_Y,point.z-.14)
	g.players[hitter].position=Vector3(6.37,.04,1.08)
	var entry:Vector3=lane-g.players[hitter].position
	g.players[hitter].rotation.y=atan2(entry.x,entry.z)
	g.court_velocities[hitter]=Vector3.ZERO
	var stage:Vector3=g.pin_staging(hitter,lane,true)
	assert(stage.x>g.CourtDimensions.HALF_WIDTH and stage.distance_to(lane)<2.46)
	g.receive_contact(setter,world_point,Vector3.UP*5.,1)
	var driver:Node3D=g.attackers[1]
	print("CROSS PIN ",g.set_decision," apex ",g.last_set_apex," ETA ",driver.pin_arrival)
	assert(g.released_route=="left" and g.released_tempo==0 and is_equal_approx(g.last_set_apex,4.15))
	assert(driver.pin_arrival>g.set_strike_pace.arc_time(driver.pin_arrival)+.008)
	var live:Dictionary=g.player_decision(setter).set_choice
	assert(live.reason=="Only enabled route" and live.route=="left" and "Disabled" in live.candidates.right.reason)
	var saved:Dictionary=page.recorded_player_decision(g.trace_snapshot(),setter,0).set_choice
	assert(saved==live)
	for tick in 150:
		g.tick_match(frame_times[tick%frame_times.size()],page.ground)
		if g.flight_kind=="spike" or g.phase==g.Phase.DEAD: break
	print("CROSS PIN CONTACT ",g.flight_kind," ",g.attack_decision)
	assert(g.flight_kind=="spike" and g.last_player==hitter)
	g.set_peaks.clear()
	print("PASS #510 cross-court tempo zero retains its selected apex and gains time only at contact")
	return {"origin":g.origin,"velocity":g.velocity}

func check_off_net_tube(page:Node) -> void:
	var g=page.game
	seed(513)
	assert(g.start_attack_plan(3,1,{"left":0,"middle":0},true))
	var hitter:int=g.first_on(1)+g.lineup_roles[1].find(g.role_for_route("left",1))
	var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
	var passer:int=g.first_on(1)+g.lineup_roles[1].find(5)
	var frame:Node3D=g.frames[1]
	# #513's recorded second contact, about four metres off the net.
	var point:=Vector3(-3.02,2.66,-.02)
	assert(not g.needs_high_pin_outlet(point) and g.needs_high_pin_outlet(Vector3(point.x,point.y,-1.10)))
	var world_point:=frame.to_global(point)
	g.phase=g.Phase.LIVE
	g.serve.moved_after_contact=true
	g.possession_team=1
	g.touches=1
	g.launch(world_point,Vector3.UP*5.,"pass",passer)
	g.feed_number=g.flight_number
	g.feed_hitter=hitter
	g.feed_tempo=0
	g.rally_setter=setter
	g.cpu_choice=setter
	g.first_ball_source="serve"
	g.players[hitter].position=Vector3(5.86,.04,1.38)
	g.players[hitter].rotation.y=-.72
	g.court_velocities[hitter]=Vector3(-2.10,0.,-.72)
	g.players[setter].position=Vector3(-3.01,.77,-.02)
	g.receive_contact(setter,world_point,Vector3.UP*5.,2)
	var time:float=g.set_strike_pace.arc_time(g.attackers[1].pin_arrival)
	print("OFF-NET TUBE ",g.set_decision," apex ",g.last_set_apex," original flight ",time)
	assert(g.released_route=="left" and g.released_tempo==2 and "pass off the net" in g.set_decision)
	assert(g.last_set_apex<5.75 and time>=1.10 and time<=1.42)
	for tick in 160:
		g.tick_match(1./60.,page.ground)
		if g.flight_kind=="spike" or g.phase==g.Phase.DEAD: break
	print("OFF-NET TUBE CONTACT ",g.flight_kind," ",g.attack_decision)
	assert(g.flight_kind=="spike" and g.last_player==hitter)

func check_custom_middle_zero(page:Node) -> void:
	var g=page.game
	seed(509)
	g.set_peaks={"middle/0":3.10}
	assert(g.start_attack_plan(3,1,{"middle":0},true))
	var hitter:int=g.front_middle(1)
	var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
	var passer:int=g.first_on(1)+g.lineup_roles[1].find(5)
	var frame:Node3D=g.frames[1]
	var runner:Node3D=g.players[hitter]
	var from:=Vector3(.54,1.40,.95)
	var goal:=Vector3(.57,1.94,2.99)
	var duration:=1.1
	var motion:Vector3 = (goal-from)/duration+Vector3.UP*(.5*g.Flight.GRAVITY*duration)
	g.phase=g.Phase.LIVE
	g.possession_team=1
	g.touches=1
	g.serve.moved_after_contact=true
	g.launch(frame.to_global(from),frame.global_basis*motion,"pass",passer)
	g.feed_number=g.flight_number
	g.rally_setter=setter
	g.setter_can_run_middle[1]=true
	g.middle_31[1]=true
	g.next_touch_cue=duration
	runner.position=Vector3(.63,.04,1.45)
	runner.rotation.y=0.
	var before:=runner.position
	for tick in 40:
		g.elapsed=float(tick)/60.
		g.match_clock+=1./60.
		g.prepare_middle_quick(1,1./60.)
	assert(runner.position.distance_to(before)>.40 and absf(runner.rotation.y)<=.61)
	assert(not g.set_jumps[hitter].active)
	g.receive_contact(setter,frame.to_global(goal),Vector3.UP*5.,2)
	assert(g.expected_hitter==hitter and g.actual_tempo==0 and is_equal_approx(g.last_set_apex,3.10))
	var driver:Node3D=g.attackers[1]
	var left:float=driver.pin_arrival
	var liftoff:=INF
	for tick in 105:
		g.tick_match(1./60.,page.ground)
		if runner.position.y>.16 and not is_finite(liftoff): liftoff=float(tick)/60.
		if g.flight_kind=="spike" or g.phase==g.Phase.DEAD: break
	print("CUSTOM MIDDLE ZERO · staged ",before," → ",runner.position," · takeoff ",liftoff," · contact ETA ",left," · ",g.flight_kind," ",g.attack_decision)
	assert(liftoff<left-.14 and g.flight_kind=="spike" and g.last_player==hitter)
	g.set_peaks.clear()

func check_high_release_middle_zero(page:Node) -> void:
	var g=page.game
	seed(509)
	g.set_peaks={"middle/0":3.10}
	assert(g.start_attack_plan(3,1,{"middle":0},true))
	var hitter:int=g.front_middle(1)
	var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
	var passer:int=g.first_on(1)+g.lineup_roles[1].find(5)
	var frame:Node3D=g.frames[1]
	var runner:Node3D=g.players[hitter]
	var release:=Vector3(-1.06366,3.59709,2.49109)
	var from:=Vector3(-.98,4.25,1.98)
	var time:=.30
	var motion:Vector3=(release-from)/time+Vector3.UP*(.5*g.Flight.GRAVITY*time)
	g.phase=g.Phase.LIVE
	g.possession_team=1
	g.touches=1
	g.serve.moved_after_contact=true
	g.launch(frame.to_global(from),frame.global_basis*motion,"pass",passer)
	g.feed_number=g.flight_number
	g.rally_setter=setter
	g.cpu_choice=setter
	g.cpu_technique=0
	g.next_touch_cue=time
	g.setter_can_run_middle[1]=true
	g.middle_31[1]=true
	runner.position=Vector3(.95,.04,2.84)
	runner.rotation.y=0.
	var liftoff := INF
	for tick in 18:
		g.elapsed=float(tick)/60.
		g.match_clock+=1./60.
		g.prepare_middle_quick(1,1./60.)
		g.advance_set_jumps(1./60.)
		if runner.position.y>.08 and not is_finite(liftoff): liftoff=float(tick+1)/60.
	assert(liftoff<time and runner.position.y>.08)
	g.players[setter].position=Vector3(-1.30,1.10,2.50)
	g.players[setter].rotation.y=PI*.5
	g.receive_contact(setter,frame.to_global(release),frame.global_basis*motion,2)
	assert(g.expected_hitter==hitter and g.attackers[1].inherited_quick_jump)
	assert(g.actual_tempo==0 and is_equal_approx(g.last_set_apex,release.y+.18))
	for tick in 65:
		g.tick_match(1./60.,page.ground)
		if g.flight_kind=="spike" or g.phase==g.Phase.DEAD: break
	print("HIGH RELEASE MIDDLE ZERO · takeoff %d ms before release · "%roundi((time-liftoff)*1000.),g.flight_kind," ",g.attack_decision)
	assert(g.flight_kind=="spike" and g.last_player==hitter and g.attackers[1].strike_sample.get("part",-1)==0)
	g.set_peaks.clear()

func check_middle_block_commit(page:Node) -> void:
	var g=page.game
	for variant in ["quick","off-net","grounded"]:
		assert(g.start_attack_plan(3,1,{"middle":0,"left":1},true))
		var attacker:int=g.front_middle(1)
		var blocker:int=g.front_middle(0)
		var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
		var passer:int=g.first_on(1)+g.lineup_roles[1].find(5)
		var frame:Node3D=g.frames[1]
		var runner:Node3D=g.players[attacker]
		var defender:Node3D=g.players[blocker]
		var from:=Vector3(-.50,1.4,1.50)
		var target:=Vector3(-.50,2.8,1.75 if variant=="off-net" else 2.90)
		var time:=.65
		var motion:Vector3=(target-from)/time+Vector3.UP*.5*g.Flight.GRAVITY*time
		g.phase=g.Phase.LIVE
		g.possession_team=1
		g.touches=1
		g.serve.moved_after_contact=true
		g.launch(frame.to_global(from),frame.global_basis*motion,"pass",passer)
		g.feed_number=g.flight_number
		g.rally_setter=setter
		g.cpu_choice=setter
		g.setter_can_run_middle[1]=true
		g.next_touch_cue=time
		g.elapsed=time-.30
		runner.position=Vector3(1.25,.04,1.83)
		defender.position=Vector3(-1.25,.04,3.42)
		defender.attributes.Reflexes=100
		if variant!="grounded":
			var jump=g.set_jumps[attacker]
			jump.begin(runner,Vector2(0.,1.),runner.position+Vector3.BACK,.20,.8,2)
			jump.release()
			jump.elapsed=jump.load_duration()-.11
			g.quick_actor[1]=attacker
			g.quick_lanes[1]=runner.position+Vector3.BACK
			g.quick_flight[1]=g.flight_number
		g.position_defense(1./60.)
		assert(g.blocks.has(blocker)==(variant=="quick"),variant)
		if variant=="quick":
			assert(g.blocks[blocker].committed_to_hitter and g.blocks[blocker].square_block)
			var liftoff:=INF
			for tick in 10:
				g.tick_blocks(1./60.,g.elapsed-1./60.)
				if defender.position.y>.075:
					liftoff=float(tick+1)/60.
					break
			assert(liftoff<=.20 and g.flight_kind=="pass")
			print("MIDDLE BLOCK · liftoff %.0f ms before setter release"%[(.30-liftoff)*1000.])
	print("PASS middle block commits to a credible zero before release and waits on off-net and grounded cues")

func check_strike_pace_by_route(page:Node) -> void:
	var g=page.game
	for attempt in [[1,"left"],[1,"right"],[3,"right"],[1,"middle"],[1,"pipe"]]:
		var rotation:int=attempt[0]
		var route:String=attempt[1]
		assert(g.start_attack_plan(3,rotation,{route:1},true))
		var hitter:int=g.feed_hitter
		var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
		var frame:Node3D=g.frames[1]
		var lane:Vector3=g.attack_lane_for(hitter)
		var point:=Vector3(lane.x-1.8,2.68,lane.z)
		var target:=Vector3(lane.x,3.15,lane.z)
		var time:=.72
		var motion:Vector3=(target-point)/time+Vector3.UP*.5*g.Flight.GRAVITY*time
		g.launch(frame.to_global(point),frame.global_basis*motion,"set",setter,0.,hitter,frame.to_global(lane),Vector3.INF,Vector3.INF,false,false,time)
		var pace=g.set_strike_pace
		assert(pace.entry>0. and pace.exit>time)
		var sample:float=pace.clock_time(time)
		assert(g.path_point(pace.entry-.01).is_equal_approx(g.flight_point(pace.entry-.01)))
		assert(g.path_point(sample).is_equal_approx(frame.to_global(target)))
		assert(is_equal_approx(pace.arc_time(sample+.01)-pace.arc_time(sample),.0075))
		assert(sample-time<=.0201 and pace.clock_time(pace.exit)-pace.exit<=.0401)
		var after:float=pace.clock_time(pace.exit)+.04
		assert(is_equal_approx(pace.arc_time(after+.01)-pace.arc_time(after),.01))
		var driver:Node3D=g.attackers[1]
		assert(driver.flight_point(driver.pass_origin,driver.pass_motion,sample).is_equal_approx(target))
		assert(is_equal_approx(driver.pin_arrival,sample))
		g.launch(frame.to_global(target),Vector3.FORWARD*10.,"spike",hitter)
		assert(is_equal_approx(pace.arc_time(.25),.25))
	print("PASS both pins, pipe, C-ball and middle keep the same arc and slow only at strike height")

func check_set_selection_against_arrival(page:Node) -> void:
	var g=page.game
	# Contact window from Costa's 23:18:19 replay leading to #504's miss.
	assert(g.start_attack_plan(3,1,{"left":2},true))
	var setter:int=g.lineup_roles[0].find(0)
	var left:int=g.lineup_roles[0].find(g.role_for_route("left",3))
	var right:int=g.lineup_roles[0].find(g.role_for_route("right",3))
	var passer:int=g.lineup_roles[0].find(5)
	var frame:Node3D=g.frames[0]
	var point:=Vector3(-1.045,3.13,2.76)
	var world_point:=frame.to_global(point)
	g.phase=g.Phase.LIVE
	g.serve.moved_after_contact=true
	g.possession_team=0
	g.touches=1
	g.launch(world_point,Vector3.UP*5.,"pass",passer)
	g.rally_setter=setter
	g.cpu_choice=setter
	g.first_ball_source="spike"
	g.setter_can_run_middle[0]=false
	g.players[setter].position=Vector3(-1.32,.94,2.85)
	g.players[left].position=Vector3(5.90,.04,1.55)
	g.players[right].position=Vector3(-4.15,.04,-1.066)
	var choice:Dictionary=g.rate_set_options(setter,point)
	print("COSTA ROUTES Left ",g.pin_contact_window(setter,left,point,g.attack_lane_for(left)),
		" Right ",g.pin_contact_window(setter,right,point,g.attack_lane_for(right))," choice ",choice)
	assert(choice.get("hitter",-1)==left and choice.late.has("right"))
	g.receive_contact(setter,world_point,Vector3.UP*5.,2)
	assert(g.flight_kind=="set" and g.expected_hitter==left)
	var read:Dictionary=g.player_decision(setter)
	assert("Right needs" in read.reason)
	assert(read.set_choice.reason=="Highest eligible set rating")
	var left_read:Dictionary=read.set_choice.candidates.left
	assert(left_read.has("block") and left_read.has("floor") and left_read.has("runway") and left_read.has("pace"))
	var right_read:Dictionary=read.set_choice.candidates.right
	assert("Late" in right_read.reason)
	assert(page.recorded_player_decision(g.trace_snapshot(),setter,0).set_choice==read.set_choice)
	# Both pins can run the high ball, so a recently fed left side leaves an option on the right.
	g.last_set_to[left]=g.flight_number
	g.last_set_to[right]=g.flight_number-12
	assert(g.available_high_pin(setter,point,true,Vector3.ZERO)==right)
	# Remove the on-time outlet. The opposite can still reach a higher set.
	g.possession_team=0
	g.touches=1
	g.launch(world_point,Vector3.UP*5.,"pass",passer)
	g.rally_setter=setter
	g.cpu_choice=setter
	g.first_ball_source="spike"
	g.setter_can_run_middle[0]=false
	g.players[left].position=Vector3(4.25,.04,-2.15)
	g.court_velocities[left]=Vector3(0.,0.,-4.)
	g.receive_contact(setter,world_point,Vector3.UP*5.,2)
	assert(g.flight_kind=="set" and g.expected_hitter==right and g.actual_tempo==3)
	assert("high pin outlet" in g.set_decision)
	for tick in 165:
		g.tick_match(1./60.,page.ground)
		if g.flight_kind=="spike" or g.phase==g.Phase.DEAD: break
	assert(g.flight_kind=="spike" and g.last_player==right and not g.attackers[0].strike_sample.is_empty())
	g.possession_team=0
	g.touches=1
	g.launch(world_point,Vector3.UP*5.,"pass",passer)
	g.rally_setter=setter
	g.cpu_choice=setter
	g.first_ball_source="spike"
	g.setter_can_run_middle[0]=false
	g.players[right].position=Vector3(-4.25,.04,-4.2)
	g.players[left].position=Vector3(4.25,.04,-4.2)
	g.receive_contact(setter,world_point,Vector3.UP*5.,2)
	assert(g.flight_kind=="free")
	print("PASS Costa selects an on-time left, a high ball to the opposite when needed, and a free ball when both pins are unreachable")

func check_set_patterns(page: Node) -> void:
	var g=page.game
	for test in [["middle",2.01,false,false],["middle",2.,false,true],
			["pipe",1.90,false,false],["pipe",1.90,true,true]]:
		var route:String=test[0]
		var legal:bool=test[3]
		assert(g.start_attack_plan(3,1,{route:1},true))
		var hitter:int=g.feed_hitter
		var middle:int=g.front_middle(1)
		var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
		var passer:int=g.first_on(1)+g.lineup_roles[1].find(5)
		var frame:Node3D=g.frames[1]
		var point:=Vector3(.2,2.55,g.Net.NET_Z-float(test[1]))
		var world_point:=frame.to_global(point)
		g.phase=g.Phase.LIVE
		g.serve.moved_after_contact=true
		g.possession_team=1
		g.touches=1
		g.launch(world_point,Vector3.UP*5.,"pass",passer)
		g.feed_number=g.flight_number
		g.rally_setter=setter
		g.cpu_choice=setter
		g.rally_hitter=hitter
		g.players[hitter].position=g.attack_lane_for(hitter)-Vector3.BACK
		if test[2]:
			g.quick_flight[1]=g.flight_number
			g.players[middle].position.y=g.PLAYER_GROUND_Y+.30
		assert(g.set_pattern_available(setter,hitter,point)==legal)
		g.receive_contact(setter,world_point,Vector3.UP*5.,1)
		print("SET RULE ",test," released ",g.flight_kind," ",g.released_route)
		assert(g.flight_kind==("set" if legal else "free"))
		if legal: assert(g.released_route==route)
	print("PASS middle release at 2 m, blocked at 2.01 m, pipe blocked until middle airborne")

func check_recorded_pipe(page: Node) -> void:
	var g=page.game
	assert(g.start_attack_plan(3,1,{"pipe":0},true))
	var hitter:int=g.feed_hitter
	var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
	var middle:int=g.front_middle(1)
	var passer:int=g.first_on(1)+g.lineup_roles[1].find(5)
	var frame:Node3D=g.frames[1]
	var point:=Vector3(.473,2.01,3.21)
	var world_point:=frame.to_global(point)
	g.phase=g.Phase.LIVE
	g.serve.moved_after_contact=true
	g.possession_team=1
	g.touches=1
	g.feed_number=g.flight_number+1
	g.launch(world_point,frame.global_basis*Vector3(0.,2.,.49),"pass",passer)
	g.rally_setter=setter
	g.cpu_choice=setter
	g.quick_flight[1]=g.flight_number
	g.players[middle].position.y=.37
	g.pipe_gap[1]=-.90
	g.players[hitter].position=Vector3(-.603,.04,-.599)
	g.players[hitter].rotation.y=0.
	g.receive_contact(setter,world_point,Vector3.UP*4.,0)
	assert(g.flight_kind=="set" and g.released_route=="pipe" and g.actual_tempo==1)
	var flight:int=g.flight_number
	for tick in 130:
		g.step_match(1./60.,page.ground)
		if g.flight_number!=flight or g.phase==g.Phase.DEAD: break
	var sample:Dictionary=g.attackers[1].strike_sample
	print("PIPE #511 route ",g.set_decision," swing ",g.attack_decision)
	assert(g.flight_kind=="spike" and g.last_player==hitter and sample.get("part",-1)==0 and g.net_hit.is_empty())
	assert(g.velocity.length()*3.6>=70.)
	assert(g.CpuShots.clears_tape(frame.to_local(g.origin),frame.global_basis.inverse()*g.velocity,g.Flight.spike_gravity(g.spin)))

func check_manual_middle() -> void:
	change_scene_to_file("res://scenes/offline_match.tscn")
	var session=root.get_node("StorySession")
	session.offline_size=6
	session.offline_away_size=6
	session.offline_controller=0
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var game=page.game
	for depth:float in [2.01,1.95]:
		game.reset_match()
		game.phase=game.Phase.LIVE
		game.serve.moved_after_contact=true
		game.possession_team=0
		game.touches=1
		var middle:int=game.front_middle(0)
		var middle_slot:int=game.lineup_roles[0][middle]
		if middle==0:
			game.lineup_roles[0][0]=game.lineup_roles[0][1]
			game.lineup_roles[0][1]=middle_slot
			middle=1
		var meet:Vector3=game.frames[0].to_global(Vector3(0.,2.60,game.Net.NET_Z-depth))
		game.launch(meet,Vector3.UP*5.,"pass",middle)
		game.rally_setter=0
		game.manual.lane=1
		assert(game.manual_target_hitter(0)==middle)
		game.platforms[0].height=4.70
		game.receive_contact(0,meet,Vector3.UP*5.,1)
		assert(game.flight_kind=="set")
		var route:String=game.Formation.attack_route(game.lineup_role(game.expected_hitter),game.setter_zones[0])
		assert(route in (["left","right"] if depth>2. else ["middle"]))
	print("PASS playable six-on-six manual middle target redirects to a pin from outside 2 m")

func check_volleyball_iq(page:Node) -> void:
	var g=page.game
	var profile=preload("res://scripts/player_profile.gd")
	assert(profile.clean({})["Volleyball IQ"]==80)
	assert(profile.clean({"Volleyball IQ":23})["Volleyball IQ"]==23)
	var actor:Node=g.players[1]
	var original:int=actor.attributes.get("Volleyball IQ",80)
	var original_flight:int=g.flight_number
	var low_attack:=0
	var low_set:=0
	for rep in 400:
		g.flight_number=rep
		actor.attributes["Volleyball IQ"]=0
		if g.reads_play_incorrectly(1,false): low_attack+=1
		if g.reads_play_incorrectly(1,true): low_set+=1
		actor.attributes["Volleyball IQ"]=100
		assert(not g.reads_play_incorrectly(1,false) and not g.reads_play_incorrectly(1,true))
	actor.attributes["Volleyball IQ"]=original
	g.flight_number=original_flight
	assert(low_attack>100 and low_set>15 and low_set<low_attack*.45)
	print("PASS Volleyball IQ defaults and saved values; IQ 0 attack/set misreads in 400 reads ",low_attack,"/",low_set,", IQ 100 selects without misread")