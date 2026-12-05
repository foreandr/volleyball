extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var career=root.get_node("CareerSession")
	career.data=ConfigFile.new()
	career.store_path="user://qa-rally-feedback.cfg"
	career.athlete_id="qa-rally"
	var profile:Dictionary=career.Profile.clean({"name":"Rally Tester","position":"P1","country":"CA"})
	career.data.set_value("athletes",career.athlete_id,profile)
	career.data.set_value("league_unlocked",career.athlete_id,true)
	career.athlete_menu=true
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	current_scene.show_league()
	assert(career.sign_season_offer())
	assert(career.simulate_season(career.Season.next_match_day(career.season_world())-career.Season.Day))
	var base:float=career.Season.teammate_grade({})
	assert(career.Season.grade_letter(base*100.)=="C")
	for play in ["set_win","set_loss","cover","fast_dig","set_block","forced_attack_error","cover_attempt"]:
		assert(career.Season.teammate_grade({play:1})>base,play)
	assert(career.Season.teammate_grade({"set_win":1})>career.Season.teammate_grade({"set_loss":1}))
	var replay_policy:=load("res://scripts/offline_match.gd")
	for title in ["Clean kill","Deflected kill","Float serve ace"]:
		var point:={"highlight":title,"speed_kmh":68.}
		assert(replay_policy.automatic_replay_qualifies(point,2))
		assert(not replay_policy.automatic_replay_qualifies(point,0))
	assert(not replay_policy.automatic_replay_qualifies({"highlight":"Clean kill","speed_kmh":30.},2))
	var records:Dictionary={}
	assert(career.Season.performance_awards(records,{"kills":4},"Set",1.,1).size()==2)
	assert(career.Season.performance_awards(records,{"kills":4},"Set",1.,2).is_empty())
	assert(career.Season.performance_awards(records,{"kills":4},"Match",1.).size()==1)
	var checkpoint:String=career.checkpoint_path(career.Season.user_match(career.season_world(),career.season_world().day))
	if FileAccess.file_exists(checkpoint): DirAccess.remove_absolute(checkpoint)
	career.play_season_match()
	await scene_changed
	var page=current_scene
	while page.game.frames.size()<2 or page.club_calls==null: await process_frame
	page.set_process(false)
	var game=page.game
	var crowd:Array=page.crowd_court.get_meta("crowd_fans",[])
	for card:MeshInstance3D in crowd:
		assert(card.mesh.get_aabb().size.z>.4)
		assert(card.basis.z.dot(Vector3.LEFT*signf(card.position.x))>.999)
	for seat in page.crowd_court.spectator_seats: assert(seat.actor.get_parent()==page.crowd_court)
	if "--crowd-preview" in OS.get_cmdline_user_args():
		var view:Transform3D=page.camera.global_transform
		page.camera.global_position=Vector3(0.,2.5,-2.)
		page.camera.look_at(Vector3(-12.,1.6,3.))
		page.Venue.react_crowd(page.crowd_court,true,true)
		for i in 10:
			page.Venue.watch_crowd(page.crowd_court,Vector3.ZERO,.055)
			await process_frame
		await RenderingServer.frame_post_draw
		page.get_viewport().get_texture().get_image().save_png(OS.get_temp_dir().path_join("volley-crowd-replay.png"))
		page.camera.global_transform=view
	var original_sets:int=game.sets_to_win
	var original_target:int=game.win_score
	var net:Node3D=page.crowd_court.get_node("DynamicNet")
	var original_net:Transform3D=net.global_transform
	for needed:int in [2,3]:
		game.sets_to_win=needed
		game.win_score=11 if needed==2 else 15
		game.phase=game.Phase.READY
		for completed in 2*(needed-1)+1:
			game.sets_won=Vector2i(ceili(completed*.5),floori(completed*.5))
			game.between_sets=completed>0
			game.begin_point()
			assert(page.ends_reversed==(completed%2==1))
		var threshold:=ceili(game.win_score*.5)
		for points:int in [threshold-1,threshold,threshold+1]:
			game.score=[0,points]
			game.begin_point()
			assert(page.ends_reversed==(points>=threshold))
			assert(net.global_transform.is_equal_approx(original_net))
			var row:Dictionary=page.team_benches.teams[0]
			assert(row.bench.global_position.z<page.CourtDimensions.NET_Z)
			assert(row.coach.global_position.distance_to(row.bench.global_position)<2.5)
	game.sets_to_win=original_sets
	game.win_score=original_target
	game.reset_match()
	assert(not page.ends_reversed)
	assert(career.Season.grade_letter(100.*career.Season.teammate_grade(game.career_stat_lines.get("user",{})))=="C")
	game.career_stat_lines["user"]={"live_grade":.72}
	game.between_sets=true
	game.begin_point()
	assert(is_equal_approx(career.Season.teammate_grade(game.career_stat_lines.user),.72))
	game.reset_match()
	print("PASS alternating set ends, deciding-set threshold, net and team bench")
	game.career_waiting_for_sub=false
	game.spectator=false
	game.service_team=1
	game.phase=game.Phase.DEAD
	game.dead_age=1.25
	game.last_point={"highlight":"Float serve ace","speed_kmh":100.,"time":game.match_clock,"highlight_actor":0}
	game.replay.current.clear()
	assert(not page.try_cinematic_replay())
	game.replay.record(game)
	game.match_clock+=.25
	game.replay.record(game)
	assert(page.try_cinematic_replay() and page.cinematic_ace and game.replay.active)
	for angle in 3:
		page.cinematic_angle=angle
		page.frame_cinematic_angle()
		assert(page.camera.fov<=48.)
		var eye:Vector3=page.camera.global_position
		assert(eye.y>=4. or (page.CourtDimensions.contains(eye,-.5) and page.clear_court_angle(eye)))
		var viewport:Rect2=page.camera.get_viewport().get_visible_rect()
		for point:Vector3 in page.cinematic_subjects:
			assert(not page.camera.is_position_behind(point))
			assert(viewport.has_point(page.camera.unproject_position(point)))
		if angle==0 and "--camera-preview" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			page.get_viewport().get_texture().get_image().save_png(OS.get_temp_dir().path_join("volley-replay-broadcast.png"))
	var wide_subjects:Array[Vector3]=[Vector3(-4.,4.,-5.),Vector3(4.,.2,13.)]
	page.frame_replay_subjects(page.camera,Vector3(3.,2.,3.),Vector3(0.,2.,4.),wide_subjects,page.get_viewport_rect().size.aspect())
	assert(page.camera.fov<=48.)
	for point in wide_subjects:
		assert(not page.camera.is_position_behind(point) and page.get_viewport_rect().has_point(page.camera.unproject_position(point)))
	for start:Vector3 in [Vector3(35.,5.,4.),Vector3(-35.,4.,4.),Vector3(0.,5.,40.),Vector3(0.,5.,-30.),Vector3(0.,30.,6.)]:
		page.camera.global_position=start
		page.ReplayControls.move_camera(page.camera,-1,0.)
		var bounded:Vector3=start.clamp(page.ReplayControls.MIN_EYE,page.ReplayControls.MAX_EYE)
		assert(page.camera.global_position.is_equal_approx(bounded))
		page.frame_replay_subjects(page.camera,start,Vector3(0,2,4),wide_subjects,page.get_viewport_rect().size.aspect())
		var eye:Vector3=page.camera.global_position
		assert(eye.is_equal_approx(eye.clamp(page.ReplayControls.MIN_EYE,page.ReplayControls.MAX_EYE)))
		for point in wide_subjects:
			assert(not page.camera.is_position_behind(point) and page.get_viewport_rect().has_point(page.camera.unproject_position(point)))
	print("PASS replay cameras inside the gym at all four walls and the ceiling")
	print("PASS replay subjects in frame and low cameras on court")
	page.finish_cinematic_replay()
	assert(not page.try_cinematic_replay())
	game.phase=game.Phase.READY
	page.club_calls.open_call(game)
	page.club_call_rally=game.rallies
	page.update_on_court_routes()
	assert(page.on_court_routes.visible and page.on_court_routes.mesh.get_surface_count()==1)
	var preview_vertices:PackedVector3Array=page.on_court_routes.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in preview_vertices: assert(vertex.y>1.)
	game.phase=game.Phase.LIVE
	page.update_on_court_routes()
	assert(not page.on_court_routes.visible)
	var world:Dictionary=career.season_world()
	var attacker:Dictionary
	for athlete:Dictionary in world.players.values():
		if athlete.role=="P1":
			attacker=athlete.duplicate(true)
			break
	attacker.erase("simulated_scouting")
	career.Season.record_simulated_scouting(attacker,{"kills":12,"pipe_kill":2,"line":3,"seam":2,"errors":3},career.Season.random_for(9))
	var kills:=0
	for row:Array in attacker.simulated_scouting.values(): kills+=int(row[0])
	assert(kills==12)
	game.scouting.league_history["qa"]=attacker.simulated_scouting
	assert(not game.scouting.route_rows("qa",2,1).is_empty())
	game.scouting.season_kills["legacy"]={"kills":10,"cross":6,"seam":3,"line":1}
	assert(game.scouting.season_tendency("legacy")=="60% cross kills")
	var front_pin: int=-1
	game.setter_zones[0]=1
	for i:int in game.slots_for(0):
		if game.attack_route_for(i)=="right" and game.Formation.zone(game.lineup_role(i),1)==2:
			front_pin=i
			break
	assert(front_pin>=0)
	var hitter_id:String=game.career_player_id(front_pin)
	game.last_player=front_pin
	game.flight_kind="spike"
	game.last_was_block=false
	game.award(0,"Ball down")
	assert(game.career_stat_lines[hitter_id].get("right_kill",0)==1)
	assert(game.career_stat_lines[hitter_id].get("pipe_kill",0)==0)
	game.phase=game.Phase.LIVE
	game.last_player=game.first_on(1)
	game.previous_attacker=front_pin
	game.last_block_contact=game.last_player
	game.last_was_block=true
	game.flight_kind="block"
	game.possession_team=1
	game.touches=0
	var coverer:int=game.partner_of(front_pin)
	var coverer_id:String=game.career_player_id(coverer)
	game.receive_contact(coverer,game.frames[0].to_global(Vector3(1.,1.3,1.4)),Vector3.UP*6.,0)
	assert(game.career_stat_lines[hitter_id].get("recycles",0)==1)
	assert(game.career_stat_lines[coverer_id].get("cover",0)==1)
	assert(game.scoring_blocker(1,"Under the net")==game.first_on(1))
	assert(game.highlight_kind(1,"Under the net")=="Stuff block")
	game.covered_block=-1
	game.last_player=front_pin
	game.flight_kind="spike"
	game.last_was_block=false
	var opposing:int=game.first_on(1)
	var opposing_id:String=game.career_player_id(opposing)
	game.pressure_blockers.assign([opposing])
	game.career_point(1,"Out","")
	assert(game.career_stat_lines[opposing_id].get("forced_attack_error",0)==1)
	game.pressure_blockers.clear()
	game.career_point(1,"Out","")
	assert(game.career_stat_lines[opposing_id].get("forced_attack_error",0)==1)
	print("PASS legal cover credits the defender and recycles the original attack")
	var meter=load("res://scripts/player_stamina.gd").new()
	meter.set_ratings(50.,100.)
	for energy:float in [0.,.25,.5,.75,1.]:
		meter.value=meter.capacity()*energy
		assert(is_equal_approx(meter.effectiveness(),.75+.25*energy))
		assert(is_equal_approx(meter.jump_height(30.*.0254)/.0254,25.+5.*energy))
		assert(is_equal_approx(meter.jump_height(22.*.0254)/.0254,22.))
		assert(is_equal_approx(meter.jump_height(40.*.0254)/.0254,30.+10.*energy))
	var destination:=Vector3(2.,.05,game.Net.NET_Z+5.)
	game.scouted_attack={"side":0,"player":"pressure-qa","pass_area":1,"route":2,"rotation":3,"target":Vector3.INF,"intended":destination}
	game.finish_scouted_attack(2)
	var zones:Array=load("res://scripts/match_plan_court.gd").scoring_targets(game.scouting.players["pressure-qa"],2)
	assert(zones.size()==1 and zones[0].score_pct==0 and zones[0].attempt_pct==100 and zones[0].risk==0)
	print("PASS stamina curve, trained jump floor and blocked swing zone")

	meter.restore_full()
	meter.value-=30.
	meter.delay=.7
	var initial:float=meter.value
	meter.recover(.7)
	assert(is_equal_approx(initial,meter.value))
	meter.recover(1.)
	assert(is_equal_approx(meter.value-initial,10.))
	print("PASS front-row side-out kill and endurance recovery")
	print("PASS career launch, court routes before serve only, grade events, simulated scouting and kill totals")
	if FileAccess.file_exists(checkpoint): DirAccess.remove_absolute(checkpoint)
	game.phase=game.Phase.LIVE
	game.last_player=0
	game.flight_kind="spike"
	game.last_was_block=false
	game.players[0].attributes["scouting_id"]="career:"+career.athlete_id
	game.career_passer=0
	game.career_setter=game.partner_of(0)
	game.career_point(0,"Ball down","")
	assert(game.grade_notice.contains("Kill") and "+ Pass to assist" in game.grade_notice.split("\n"))
	for i in 50: game.career_count(0,"assists",true)
	game.grade_notice_until=-1.
	game.career_count(0,"aces")
	assert(game.grade_notice=="+ Service ace")
	assert(is_equal_approx(game.career_stat_lines.user.live_grade,1.))
	game.career_count(0,"errors")
	assert(is_equal_approx(game.career_stat_lines.user.live_grade,.901))
	game.career_count(0,"errors")
	assert(is_equal_approx(game.career_stat_lines.user.live_grade,.802))
	for side in 2:
		for index:int in game.slots_for(side):
			if index==0: continue
			for rep in 3: game.match_report.count(game.report_player(index),"errors")
	page.coach_line_changes()
	assert(page.coach_subs.size()==2)
	page.coach_line_changes()
	assert(page.coach_subs.size()==2)
	print("PASS stacked grade reasons and both coaches substituting at most once per set")
	game.match_report.winner=0
	game.match_report.finish_set([11,7])
	game.phase=game.Phase.FINISHED
	game.sets_won=Vector2i(2,0)
	game.career_stat_lines["user"]={"kills":4,"cover_attempt":1}
	game.match_report.sets[0].stats["0:career:"+career.athlete_id]={"kills":4}
	var star_id:String=game.report_player(0)
	for n in 20: game.match_report.count(star_id,"kills")
	var old:int=career.balance()
	page.open_match_summary()
	await process_frame
	assert(root.gui_get_focus_owner()==page.match_summary.continue_button)
	assert(game.match_report.mvp()==star_id and page.match_summary.presented_mvp)
	if "--mvp-preview" in OS.get_cmdline_user_args():
		await create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("volley-mvp-preview.png"))
	assert(page.save_finished_match())
	var summary:Dictionary={}
	for result:Dictionary in career.season_world().results.values():
		if result.has("summary"): summary=result.summary
	assert(summary.has("achievements"))
	var found:Dictionary={}
	for item:Dictionary in summary.achievements:
		if item.label=="Kills": found[item.get("scope","Career")]=true
	assert(found.has("Career") and found.has("Match") and found.has("Set"))
	print("Match settlement: ",old," + ",summary.vp.total," = ",career.balance())
	assert(career.balance()-old==int(summary.vp.total))
	assert(career.team_chemistry()==1)
	assert(page.save_finished_match() and career.balance()-old==int(summary.vp.total))
	print("PASS Continue focus, pressure credit, three achievement scopes, exact payout, chemistry and idempotent save")
	assert(career.finish_practice_score("hitting_lesson",8,9))
	assert(career.finish_practice_score("hitting_lesson",8,9,true))
	change_scene_to_file("res://scenes/story.tscn")
	await scene_changed
	current_scene.show_athlete()
	assert(root.gui_get_focus_owner().text.begins_with("Sim"))
	print("PASS calendar returns to Sim after simulated practice")
	quit()
