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
	var wide:=OS.get_cmdline_user_args().has("--31")
	g.manual.base_tempos[1]=0
	g.manual.route_steps[1]=-8 if wide else 0
	var spikes:={}
	var passes:={}
	for i in 2200:
		await process_frame
		if g.rallies>=2:
			assert(spikes.size()==2 and passes.size()==2)
			print("PASS both fast middles hit")
			quit()
			return
		if g.phase!=g.Phase.LIVE: continue
		if g.flight_kind=="spike":
			assert(g.actual_tempo==0 and g.attackers[0].inherited_quick_jump)
			if wide:
				assert(g.attackers[0].rally_set_target.x>1.3)
				assert(g.attackers[0].pin_arrival<.4)
			spikes[g.rallies]=true
		if g.flight_kind=="pass" and g.manual.context()=="set" and not passes.has(g.rallies):
			passes[g.rallies]=true
			var when:float=g.arrival(2.4)
			var at:Vector3=g.path_point(when)
			if g.rallies==1:
				# Reproduce the pass position that previously led to a free ball.
				var offset:=Vector3(-.475518,2.4,2.766057)-at
				g.velocity+=offset.slide(Vector3.UP)/when
				at=g.path_point(when)
			print("CHECK quick pass ",at)
			g.human.position=Vector3(at.x-.14,.04,at.z)
			g.manual.lane=1
			g.manual.set_jump=true
		if g.manual.context()=="set" and g.manual.lane>=0 and g.manual.set_offset()>=-.006 and not is_finite(g.manual.set_release):
			g.manual.release_set()
	push_error("FAILED fast middle")
	quit(1)
