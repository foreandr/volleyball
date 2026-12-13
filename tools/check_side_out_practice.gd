extends SceneTree
func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	seed(14833)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	var g=page.game
	assert(g.slots_for(0).size()==6 and g.wall.size()==3 and g.manual.playbook_enabled() and g.human.mirror_animation)
	assert(g.setter_zones[0]==1 and g.human.handedness=="Left")
	await process_frame
	await process_frame
	var checked_hitters:={}
	for zone in [2,3,4,5,6,1]:
		var button:Button=page.rotations[zone-1]
		var rect:=button.get_global_rect()
		print("CLICK S",zone," ",rect)
		assert(root.get_visible_rect().encloses(rect))
		for down in [true,false]:
			var click:=InputEventMouseButton.new()
			click.position=rect.get_center()
			click.global_position=click.position
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=down
			root.push_input(click,true)
		await process_frame
		assert(button.button_pressed and g.setter_zones[0]==zone and g.service_team==1)
		for id in range(1,6):
			var role:int=g.active_identities.get(id,g.lineup_role(id))
			if role==6 or checked_hitters.has(role): continue
			var hitter=g.players[id]
			print("CHECK hitter ",role," ",hitter.height_cm," ",hitter.handedness," swing ",hitter.attributes["Arm swing"])
			assert(hitter.height_cm>=194.)
			if role!=3: assert(hitter.handedness=="Right")
			checked_hitters[role]=true
	assert(checked_hitters.size()==5)
	g.manual.tempo_slot=0
	for slot in 4:
		var event:=InputEventJoypadButton.new()
		event.button_index=JOY_BUTTON_DPAD_RIGHT
		event.pressed=true
		var pads:=Input.get_connected_joypads()
		if not pads.is_empty(): event.device=pads[0]
		assert(g.manual.handle_play_input(event) and g.manual.tempo_slot==mini(slot+1,3))
	g.manual.select_play(0)
	print("PASS six receivers plus three blockers and server, left setter, six rotations, all D-pad calls")
	var last:=""
	var held_frames:=0
	var orientation:=Basis.IDENTITY
	var seated:={}
	var lifted:={}
	var jumped:={}
	var spike:=false
	var bounce:=false
	for i in 3800:
		await process_frame
		for blocker in g.blocks:
			assert(blocker in g.wall)
			jumped[blocker]=true
		assert(g.score[0]==0 and g.score[1]==0)
		assert(not page.get_node("MatchScoreCorner").visible)
		for id in range(6,12):
			if id!=g.server_index(): assert(g.players[id].visible==(id in g.wall))
		if g.phase==g.Phase.LIVE and g.flight_kind in ["pass","set","spike","block"]:
			assert(not g.players[g.server_index()].visible)
		if g.phase==g.Phase.LIVE and g.flight_kind=="set" and g.elapsed<.03:
			print("CHECK memory ",g.rotation_row(0,1))
		if g.flight_kind=="pass" and g.manual.lane>=0 and (is_finite(g.manual.set_met) or absf(g.manual.set_offset()+.10)<.009):
			var C=g.manual.GymContact
			var actor=g.human
			assert(C.joint(actor,"hand_l").distance_to(C.joint(actor,"hand_r"))>.19)
			for side in ["l","r"]:
				var elbow:Vector3=C.joint(actor,"lowerarm_"+side)
				var shoulder:Vector3=C.joint(actor,"upperarm_"+side)
				var wrist:Vector3=C.joint(actor,"hand_"+side)
				assert(rad_to_deg((shoulder-elbow).angle_to(wrist-elbow))>120.)
				assert(wrist.y>shoulder.y+.33)
				var rig:Skeleton3D=actor.skeleton
				var across:Vector3=(C.joint(actor,"index_01_"+side)-C.joint(actor,"pinky_01_"+side)).normalized()
				var pocket:Vector3=g.manual.Hands.palm_pocket(actor)
				var outward:Vector3=rig.global_basis.x.normalized()*(1. if side=="l" else -1.)
				var previous_tip:=Vector3.INF
				for digit in ["index","middle","ring","pinky"]:
					var tip:Vector3=C.joint(actor,digit+"_03_"+side)
					assert((tip-pocket).dot(outward)>.012)
					if previous_tip.is_finite(): assert((previous_tip-tip).dot(across)>.005)
					previous_tip=tip
			if not is_finite(g.manual.set_met): lifted[g.manual.lane]=true
		if g.held_ball and g.flight_kind=="pass":
			if held_frames>0: assert(orientation.is_equal_approx(g.ball.global_basis))
			orientation=g.ball.global_basis
			held_frames+=1
		elif held_frames>0:
			print("CHECK frozen frames ",held_frames," released spin ",g.ball_spin.length())
			assert(held_frames>=2 and g.flight_kind=="set" and g.ball_spin.length()>0.)
			held_frames=0
		if is_finite(g.manual.set_met) and g.flight_kind=="pass":
			assert(g.manual.GymContact.palm(g.human,"l").distance_to(g.manual.GymContact.palm(g.human,"r"))<.171)
			for side in ["l","r"]:
				var radius:float=g.ball.global_position.distance_to(g.manual.GymContact.palm(g.human,side))
				assert(absf(radius-g.manual.GymContact.BALL_RADIUS)<.002)
			assert(g.ball.global_position.distance_to(g.manual.Hands.palm_pocket(g.human))<.005)
			assert(g.ball.global_position.distance_to(g.manual.GymContact.joint(g.human,"Head"))>.24)
			seated[g.manual.lane]=true
		var stage:String=str(g.phase)+g.flight_kind
		if stage!=last:
			last=stage
			print("REP ",g.rallies," whistle ",page.whistle.play_count," stage ",stage," speed ",g.velocity.length()*3.6," setter ",g.rally_setter," bounce ",g.bounce_end," point ",g.last_point.get("reason",""))
			if g.phase==g.Phase.LIVE and g.flight_kind=="serve":
				assert(page.whistle.play_count>g.rallies and g.velocity.length()*3.6>58.)
				if bounce and g.rallies>=2:
					assert(lifted.has(0) and lifted.has(2))
					assert(seated.has(0) and seated.has(2))
					print("CHECK jumps ",jumped," memory ",g.rotation_row(0,1))
					assert(not jumped.is_empty() and g.rotation_row(0,1).total>=2)
					print("PASS front and back palm gathers, spike, bounce, new whistle and serve")
					quit()
					return
			if g.phase==g.Phase.LIVE and g.flight_kind=="spike":
				assert(g.drive_only and g.attackers[0].rally_shot=="spike" and g.stroke not in ["Tip","Roll shot"])
				print("CHECK attack ",g.stroke," ",g.attackers[0].shot_plan)
				spike=true
			if g.phase==g.Phase.LIVE and g.flight_kind=="pass" and g.manual.context()=="set":
				# Stage feet under the actual received ball for deterministic contact testing.
				var at:Vector3=g.path_point(g.arrival(g.human.height_cm*.0108))
				print("CHECK pass at ",at)
				assert((at-g.SETTER_BASE).slide(Vector3.UP).length()<3.5)
				g.human.position=Vector3(at.x-.14,.04,at.z)
				g.manual.lane=0 if g.rallies%2==0 else 2
		if g.manual.context()=="set" and g.manual.lane>=0 and g.manual.set_offset()>=-.006 and not is_finite(g.manual.set_release):
			g.manual.release_set()
		if spike and g.phase==g.Phase.DEAD and g.bounce_end>0. and g.dead_age>g.bounce_start+.05: bounce=true
	push_error("FAILED side-out sequence")
	quit(1)
