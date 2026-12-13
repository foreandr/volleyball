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
	var seen:={}
	var check_pose:=func():
		if g.flight_kind=="set" and g.elapsed<.24:
			var c=g.manual.GymContact
			var x:Vector3=g.human.skeleton.global_basis.x.normalized()
			var gaps:=[]
			for joint in ["hand","middle_01","middle_03"]:
				gaps.append(snappedf((c.joint(g.human,joint+"_l")-c.joint(g.human,joint+"_r")).dot(x),.001))
			if g.elapsed<.15:
				assert(gaps.min()>.08,"Hands crossed after final pose correction")
				seen[g.rallies]=true
			print("FINAL ",g.rallies," ",snappedf(g.elapsed,.001)," ",gaps)
	for child in g.human.skeleton.get_children():
		if "replay_bones" in child: child.modification_processed.connect(check_pose)
	for i in 3800:
		await process_frame
		if g.rallies>=2:
			assert(seen.size()==2)
			print("PASS front and back rendered hand separation")
			quit()
			return
		var stage:String=str(g.phase)+g.flight_kind
		if stage!=last:
			last=stage
			print("REP ",g.rallies," whistle ",page.whistle.play_count," stage ",stage," speed ",g.velocity.length()*3.6," setter ",g.rally_setter," bounce ",g.bounce_end," point ",g.last_point.get("reason",""))
			if g.phase==g.Phase.LIVE and g.flight_kind=="pass" and g.manual.context()=="set":
				# Stage feet under the actual received ball for deterministic contact testing.
				var at:Vector3=g.path_point(g.arrival(2.4))
				print("CHECK pass at ",at)
				assert((at-g.SETTER_BASE).slide(Vector3.UP).length()<3.5)
				g.human.position=Vector3(at.x-.14,.04,at.z)
				g.manual.lane=0 if g.rallies==0 else 2
				g.manual.set_jump=true
		if g.manual.context()=="set" and g.manual.lane>=0 and g.manual.set_offset()>=-.006 and not is_finite(g.manual.set_release):
			g.manual.release_set()
	push_error("FAILED side-out sequence")
	quit(1)
