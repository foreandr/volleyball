extends SceneTree

func _initialize() -> void:
	test.call_deferred()

func button(m, key:int, down:bool) -> void:
	var event:=InputEventJoypadButton.new()
	event.button_index=m.Xbox.physical(key)
	event.pressed=down
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty(): event.device=pads[0]
	assert(m.handle(event))

func test() -> void:
	seed(14833)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var g=current_scene.game
	var m=g.manual
	var stage:=0
	var gap:=0.
	var final_error:=0.
	var spikes:={}
	var seen:={}
	for frame in 2200:
		await process_frame
		if g.phase==g.Phase.LIVE and g.flight_kind=="spike": spikes[g.rallies]=true
		if g.rallies>=2:
			print("CHECK completed ",seen," spikes ",spikes)
			assert(seen.size()==2 and spikes.size()==2)
			print("PASS airborne X to A pipe")
			quit()
			return
		if g.phase!=g.Phase.LIVE: continue
		if g.flight_kind=="serve": stage=0
		if g.flight_kind=="set" and stage==4:
			print("CHECK target ",g.attack_route_for(g.expected_hitter)," timing ",m.feedback_text," expected ",final_error)
			assert(absf(m.feedback.offset-final_error)<.0001)
			assert(g.attack_route_for(g.expected_hitter)=="pipe")
			seen[g.rallies]=true
			stage=5
		if m.context()!="set": continue
		if stage==0:
			var at:Vector3=g.path_point(g.arrival(2.4))
			g.human.position=Vector3(at.x-.18,.04,at.z)
			button(m,JOY_BUTTON_LEFT_SHOULDER,true)
			button(m,JOY_BUTTON_X,true)
			button(m,JOY_BUTTON_LEFT_SHOULDER,false)
			stage=1
		if stage==1 and g.set_jumps[0].active and m.set_offset()>=-.17:
			print("CHECK swap ",g.rallies," ",m.set_offset()," y ",g.human.position.y)
			if g.rallies==0: button(m,JOY_BUTTON_A,true)
			button(m,JOY_BUTTON_X,false)
			gap=g.elapsed
			stage=2
		if stage==2 and g.elapsed-gap>=.040:
			if g.rallies==1: button(m,JOY_BUTTON_A,true)
			print("CHECK after ",m.lane," ",m.set_jump," ",m.set_release," ",m.feedback_text)
			assert(g.human.position.y>.1)
			assert(m.lane==3 and m.set_jump and g.set_jumps[0].active and not is_finite(m.set_release))
			assert(not is_finite(m.pending_up))
			stage=3
		if stage==3 and m.set_offset()>=-.006:
			final_error=m.set_offset()
			button(m,JOY_BUTTON_A,false)
			stage=4
	push_error("FAILED jump set")
	quit(1)
