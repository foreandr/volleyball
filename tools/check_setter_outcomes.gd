extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var story = root.get_node("StorySession")
	var profiles = load("res://scripts/player_profile.gd")
	story.offline_size=6
	story.offline_away_size=6
	story.offline_controller=0
	story.career_scrimmage=true
	story.offline_clubs.clear()
	story.offline_roster.clear()
	for side in 2:
		for role in ["Setter","P1","M1","Opposite","P2","M2"]:
			var athlete: Dictionary=profiles.clean({"name":"Test "+role,"position":role,"Hand setting":95,"height_cm":190.,"vertical_in":35.})
			story.offline_roster.append(athlete)
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page = current_scene
	page.set_process(false)
	var game = page.game
	game.service_team=1
	game.begin_point()
	assert(game.manual.playbook_enabled() and game.manual.play_choice==0)
	var g=game
	var m=g.manual
	var server=g.players[g.server_index()]
	var rig=g.human.skeleton
	var left=rig.find_bone("upperarm_l")
	var rest=rig.get_bone_pose_rotation(left)
	g.pose_service_signal(2,0,.1)
	assert(rest.is_equal_approx(rig.get_bone_pose_rotation(left)))
	for i in g.slots_for(0):
		var actor=g.players[i]
		assert(actor.skeleton.get_node("BallGaze").target==g.serve.ball)
		if i!=0: assert(actor.global_basis.z.normalized().dot((server.global_position-actor.global_position).slide(Vector3.UP).normalized())>.90)
	g.start_serve()
	assert(g.service_signal_side==-1)
	print("PASS sign and gaze")
	for slot in 4:
		for sign_ in [-1.,1.]:
			g.begin_point()
			g.phase=g.Phase.LIVE
			g.possession_team=0
			g.touches=1
			g.human.position=Vector3(-1.4,.04,2.18)
			g.launch(Vector3(-1.4,1.2,2.18),Vector3.UP*6.9,"pass",1)
			g.rally_setter=0
			m.lane=slot
			# The pass gives the right-side hitter time to leave serve receive.
			if slot==3:
				var runner:int=g.manual_play_hitter("right")
				g.players[runner].position=g.pin_staging(runner,g.attack_lane_for(runner))
			var to:Vector3=(m.aim_set()-g.human.position).slide(Vector3.UP).normalized()
			var stance:Vector3=to*sign_
			g.human.rotation.y=atan2(stance.x,stance.z)
			assert(m.setup_heading().dot(stance)>.999)
			for side in 2:
				var b:Basis=g.frames[side].global_basis
				assert(m.Hands.set_heading_for(b*stance,b*to,b*to).dot(b*stance)>.999)
			var hand=g.human.handedness
			var behind:bool=sign_<0.
			g.human.position-=stance*.19
			var touched:=false
			for tick in 195:
				var previous:float=g.elapsed
				g.elapsed+=1./120.
				g.match_clock+=1./120.
				g.advance_set_jumps(1./120.)
				g.ball.global_position=g.path_point(g.elapsed)
				m.manual_set(previous)
				if behind: assert(g.human.basis.z.normalized().dot(stance)>.999)
				if g.flight_kind=="set": break
				if not touched and is_finite(m.set_met):
					touched=true
					m.release_set()
			print("CHECK slot ",slot," rear ",behind," touch ",touched," result ",g.flight_kind," yaw alignment ",g.human.basis.z.normalized().dot(stance))
			assert(g.human.handedness==hand and touched and g.flight_kind=="set")
			var snap:Dictionary=g.replay.capture(g)
			if behind: assert(snap.actors[0].root.basis.z.normalized().dot(stance)>.999)
	print("PASS rear and forward")
	g.track_match_report=true
	g.human.attributes["scouting_id"]="career:test"
	for trial in ["set_single","set_open","set_rescue","set_stuffed","clean_stuff","single_stuff","rescue_stuff","backup_stuff","set_unreachable","set_off_target"]:
		g.match_clock+=1.
		g.begin_point()
		g.phase=g.Phase.LIVE
		g.career_stat_lines.clear()
		var hitter:int=g.manual_play_hitter("left")
		var pin:=Vector3(3.6,3.15,3.1)
		var origin:=Vector3(-1.,2.55,0. if trial in ["set_rescue","rescue_stuff"] else 2.6)
		if trial=="backup_stuff": g.lineup_roles[0][0]=3
		g.launch(origin,Vector3(6.,4.,0.),"set",0,1.,hitter,pin)
		if trial in ["set_stuffed","set_unreachable","set_off_target"]: g.set_review.error=1.2
		if trial=="set_unreachable":
			g.career_point(1,"Ball down","")
		else:
			var wall:=1 if trial in ["set_single","single_stuff","backup_stuff","rescue_stuff"] else (2 if trial in ["clean_stuff","set_stuffed"] else 0)
			var roles:Vector3i=g.pin_coverage_roles(1,-3.6)
			for j in wall:
				var id:int=roles[j]
				g.players[id].global_position=pin+Vector3(-j*.7,-2.6,1.5)
				g.blocks[id]=g.Block.new()
			g.launch(pin,Vector3(0.,-3.,12.),"spike",hitter)
			g.review_chance(hitter,pin,wall)
			if wall==2 or trial.ends_with("_stuff"):
				g.last_was_block=true
				g.last_player=roles.x
				g.flight_kind="block"
				g.career_point(1,"Ball down","")
			elif trial=="set_single": g.career_point(0,"Ball down","")
			else: g.finish_set_review(false)
		var stats:Dictionary=g.career_stat_lines.get("user",{})
		print("CHECK ",trial," ",stats," ",g.grade_notice)
		if trial.ends_with("_stuff"):
			assert(stats.get("set_stuffed",0)==1 and not stats.has("set_off_target") and not stats.has("nearby_drops"))
			assert(g.grade_notice.contains("Your set was blocked"))
			if trial=="backup_stuff": g.lineup_roles[0][0]=0
		else: assert(stats.get(trial,0)==1)
		if trial=="set_single": assert(stats.get("assists")==1)
		g.blocks.clear()
	print("PASS outcomes")
	for side in 2:
		g.begin_point()
		g.phase=g.Phase.LIVE
		g.flight_kind="set"
		g.spectator=true
		var h:=-1
		for id in g.slots_for(side):
			if g.attack_route_for(id)=="right": h=id
		assert(h>=0)
		g.players[h].attributes["Volleyball IQ"]=100
		var frame=g.frames[side]
		var hit:=Vector3(-4.,3.42,3.13)
		var pin:int=g.front_middle(1-side)
		for index in g.slots_for(1-side): g.players[index].global_position=frame.to_global(Vector3(0.,.04,10.))
		for shift:float in [1.25,0.,9.]:
			g.blocks.clear()
			if shift<8.:
				var wall=g.Block.new()
				wall.age=.4
				wall.hands.assign([frame.to_global(Vector3(-4.2+shift,3.35,4.2)),frame.to_global(Vector3(-3.8+shift,3.35,4.2))])
				g.blocks[pin]=wall
			var read=g.choose_contact_attack(h,hit,Vector3(3.8,.14,12.),Vector3.BACK*24.,8.)
			var delivered=g.choose_contact_attack(h,hit,read.target,read.motion,8.,true)
			print("CHECK right ",side," shift ",shift," ",read.type," ",read.target," release ",delivered)
			if shift>1. and shift<8.: assert(read.target.x< -3.5 and delivered.target.x< -3.5)
			if shift==0.: assert(read.target.x> -3.)
		var driver=g.attackers[side]
		driver.setter=g.players[h]
		driver.jump.active=true
		driver.jump.elapsed=driver.jump.load_duration()+.11
		driver.deferred_shot_read=true
		driver.approach_intercept=hit
		driver.swing_drive_started=-INF
		driver.off_net_shovel=false
		driver.stage_start=driver.clock
		g.flight_number+=1
		var moving=g.Block.new()
		moving.age=.4
		g.blocks[pin]=moving
		for shift:float in [0.,1.25]:
			moving.hands.assign([frame.to_global(Vector3(-4.2+shift,3.35,4.2)),frame.to_global(Vector3(-3.8+shift,3.35,4.2))])
			g.players[pin].global_position=frame.to_global(Vector3(-4.+shift,.5,4.5))
			g.match_clock+=.10
			driver.pin_arrival=.34 if shift==0. else .24
			g.update_air_attack_read(h,pin,driver,g.players[pin].global_position)
			print("CHECK moving ",side," ",shift," ",driver.swing_aim)
			assert(driver.swing_aim.x< -3.5 if shift>0. else driver.swing_aim.x> -3.)
		driver.jump.active=false
		var errors:=0
		g.players[h].attributes["Volleyball IQ"]=20
		for i in 120:
			g.flight_number+=1
			if g.reads_play_incorrectly(h,false): errors+=1
		assert(errors>0 and errors<100)
		print("CHECK IQ20 misreads ",errors)
	print("PASS right pin")
	quit()
