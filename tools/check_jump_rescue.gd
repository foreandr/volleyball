extends "res://tools/check_career_pin_swings.gd"

func press(m,down:bool,key:int):
	var event:=InputEventJoypadButton.new()
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty(): event.device=pads[0]
	event.button_index=m.Xbox.physical(key)
	event.pressed=down
	m.handle(event)

func run():
	var page=await load_career_match()
	var g=page.game
	var m=g.manual
	var shots=load("res://scripts/cpu_attack_shots.gd")
	var empty:Array[Vector3]=[]
	for x in [-3.,0.,3.]:
		var plan=shots.plan(Vector3(x,3.55,3.55),Vector3(x,.145,12.),30.,6.,empty,empty)
		print("Drive ",plan)
		if plan.is_empty() or plan.target.z>7.35 or plan.motion.length()<29.: quit(1); return
	var line_defense:Array[Vector3]=[Vector3(-3.,.04,6.35),Vector3(-3.,.04,7.35)]
	var cross=shots.plan(Vector3(-3.,3.55,3.55),Vector3(3.,.145,7.),30.,6.,line_defense,empty)
	print("Cross ",cross)
	if cross.target.x<=0. or cross.target.z>7.35: quit(1); return
	g.replay.active=true
	page.refresh_prompts()
	g.held_input.display((1<<JOY_BUTTON_X)|(1<<JOY_BUTTON_LEFT_SHOULDER))
	if not g.held_input.visible or g.held_input.row.get_child_count()!=3: quit(1); return
	g.replay.active=false
	page.refresh_prompts()
	g.setter_zones[0]=2
	g.service_team=1
	g.begin_point()
	var setter=g.lineup_roles[0].find(0)
	g.lineup_roles[0][setter]=g.lineup_roles[0][0]
	g.lineup_roles[0][0]=0
	g.phase=g.Phase.LIVE
	g.blocks.clear()
	g.recoveries.clear()
	g.human.position=Vector3(0,.04,3.5)
	g.serve_pending=false
	g.serve.moved_after_contact=true
	g.possession_team=0
	g.touches=1
	var start:=Vector3(0,1.25,1.)
	var end:=Vector3(0,2.9,4.)
	g.launch(start,(end-start)/.85+Vector3.UP*4.905*.85,"free",1)
	g.overpass_flight=g.flight_number
	g.rally_setter=0
	press(m,true,JOY_BUTTON_LEFT_SHOULDER)
	press(m,true,JOY_BUTTON_X)
	var released:=false
	for frame in 65:
		g.step_match(1./60.,page.ground,false)
		if is_finite(m.set_met) and not released:
			press(m,false,JOY_BUTTON_X)
			released=true
		if g.flight_kind!="free": break
	print("Rescue ",released," ",g.flight_kind," ",g.last_player," ",g.expected_hitter," ",m.context()," ",m.lane," ",g.human.position)
	var success:bool=released and g.flight_kind=="set" and g.last_player==0
	if success: print("PASS jump rescue")
	quit(int(not success))
