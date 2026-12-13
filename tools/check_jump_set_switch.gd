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
	# Compare the same visible ball and shoulder geometry at two ratings.
	var reader=g.Block.new()
	reader.actor=g.players[g.wall[0]]
	var origin:Vector3=reader.actor.global_position
	reader.shoulders.assign([origin+Vector3.LEFT*.2,origin+Vector3.RIGHT*.2])
	var old=reader.actor.attributes["Blocking"]
	var shifts:=[]
	for rating in [35,90]:
		reader.actor.attributes["Blocking"]=rating
		reader.read_shift=Vector2.ZERO
		for step in 8:
			reader.read_cpu_hands(Vector3(origin.x+.60,3.,g.Net.NET_Z),Vector3.ZERO,1./60.)
		shifts.append(reader.read_shift.y)
	reader.actor.attributes["Blocking"]=old
	print("CHECK reach by skill ",shifts)
	assert(shifts[1]>shifts[0] and shifts[1]<=.14)
	# Same hand contact, different reads of the approaching attack.
	reader.jump_height=.72
	reader.age=.42
	for step in 12:
		reader.read_height(Vector3(origin.x,3.95,g.Net.NET_Z-1.),Vector3(0,-3,0),false,1./60.)
	assert(reader.soft_read>.7)
	var incoming:=Vector3(0.,-4.,22.)
	var hit:={"normal":Vector3.FORWARD,"arm":true,"segment":2,"surface":Vector3(origin.x,3.25,g.Net.NET_Z-.1),"side":0}
	var rebound:Dictionary=reader.block_rebound(hit,incoming,1.,85.)
	assert(not rebound.stuff and rebound.velocity.y>0. and rebound.velocity.length()<incoming.length()*.45)
	for step in 15:
		reader.read_height(Vector3(origin.x,2.80,g.Net.NET_Z-.2),incoming,true,1./60.)
	assert(reader.soft_read<.10 and reader.block_rebound(hit,incoming,1.,85.).stuff)
	print("CHECK high touch and low press ",rebound.velocity)
	var stage:=0
	var gap:=0.
	var final_error:=0.
	var max_shift:=0.
	var seen:={}
	for frame in 2200:
		await process_frame
		for id in g.blocks:
			var b=g.blocks[id]
			max_shift=maxf(max_shift,maxf(absf(b.read_shift.x),absf(b.read_shift.y)))
			assert(max_shift<=.141)
		if g.rallies>=2:
			print("CHECK completed ",seen," max shift ",max_shift)
			assert(seen.size()==2 and max_shift>.005)
			print("PASS jump set changes and skill reach")
			quit()
			return
		if g.phase!=g.Phase.LIVE: continue
		if g.flight_kind=="serve": stage=0
		if g.flight_kind=="set" and stage==4:
			print("CHECK target ",g.attack_route_for(g.expected_hitter)," timing ",m.feedback_text," expected ",final_error)
			assert(absf(m.feedback.offset-final_error)<.0001)
			assert(g.attack_route_for(g.expected_hitter)=="right")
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
			if g.rallies==0: button(m,JOY_BUTTON_B,true)
			button(m,JOY_BUTTON_X,false)
			gap=g.elapsed
			stage=2
		if stage==2 and g.elapsed-gap>=.040:
			if g.rallies==1: button(m,JOY_BUTTON_B,true)
			print("CHECK after ",m.lane," ",m.set_jump," ",m.set_release," ",m.feedback_text)
			assert(g.human.position.y>.1)
			assert(m.lane==2 and m.set_jump and g.set_jumps[0].active and not is_finite(m.set_release))
			assert(not is_finite(m.pending_up))
			stage=3
		if stage==3 and m.set_offset()>=-.006:
			final_error=m.set_offset()
			button(m,JOY_BUTTON_B,false)
			stage=4
	push_error("FAILED jump set")
	quit(1)
