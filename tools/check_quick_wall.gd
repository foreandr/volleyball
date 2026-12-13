extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var jump:=OS.get_cmdline_user_args().has("--jump")
	seed(1234)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	var g=page.game
	page.set_process(false)
	await process_frame
	# S2, the recorded fast middle and pipe widths, fully rated setter.
	var stats=g.human.base_attributes.duplicate(true)
	for key in page.Profile.RATINGS: stats[key]=100
	stats.vertical_in=page.Profile.MAX_VERTICAL
	g.human.apply_build(stats)
	for key in page.Profile.RATINGS: g.human.attributes[key]=100
	g.human.stamina.set_ratings(100,100)
	g.human.stamina.restore_full()
	g.size_attack_jump(g.attackers[0],0)
	page.swap_zone(2)
	g.manual.base_tempos.assign([0,0,1,0])
	g.manual.route_steps.assign([-1,-5,1,1])
	g.manual.tempo_slot=1
	var swings=[0,0]
	var stuffs=[0,0]
	var touches=[0,0]
	var slowed=[0,0]
	var help=[0,0]
	for r in (16 if jump else 36):
		var lane=0 if r<24 else 1
		g.manual.clear_input()
		g.begin_point()
		seed((1444 if jump else 444)+r)
		# Isolate the wall after the serve switch.
		g.pending_pin_exchange.clear()
		for b in g.wall: g.players[b].position=g.formation_home(b,true)
		stage_pass(g,Vector3(-1.35+.27*(r%5),2.4,2.85-.21*(r%3)))
		var key=JOY_BUTTON_Y if lane==0 else JOY_BUTTON_A
		if jump: call_play(g,g.manual.Xbox.physical(JOY_BUTTON_LEFT_SHOULDER))
		call_play(g,key)
		var released=false
		var swung=false
		var pace:=0.
		var touch=""
		for i in 250:
			if not released and g.manual.set_offset()>=-.008 and g.flight_kind=="pass":
				call_play(g,key,false)
				released=true
			g.step_match(1./60.,page.ground)
			if g.flight_kind=="spike" and not swung:
				swung=true
				pace=g.velocity.length()
				swings[lane]+=1
				for b in g.wall:
					if b!=g.front_middle(1) and g.blocks.has(b) and g.players[b].position.y>.35:
						help[lane]+=1
						break
			if swung and g.last_was_block and touch=="":
				touch=g.stroke
				if g.flight_kind=="block" and g.velocity.length()<pace*.7: slowed[lane]+=1
			if g.phase==g.Phase.DEAD: break
		if touch.begins_with("Stuff block"): stuffs[lane]+=1
		elif touch.begins_with("Block touch"): touches[lane]+=1
		print("REP ",r," ",swung," ",touch," ",g.last_point.reason)
	print("Middle / pipe swings ",swings," stuffs ",stuffs," touches ",touches," slowed ",slowed," airborne pin help ",help)
	if jump:
		quit(0 if swings[0]>=12 and stuffs[0]>=2 and slowed[0]>=2 else 1)
		return
	quit(0 if swings[0]>=10 and stuffs[0]>0 and slowed[0]>0 and help[0]>0 and help[1]>0 and slowed[1]>0 else 1)

func call_play(game,physical: int, down:=true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index=physical
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty(): event.device=pads[0]
	event.pressed=down
	var accepted=game.manual.handle(event)
	assert(accepted)

func stage_pass(game, origin: Vector3) -> void:
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=1
	game.human.position=Vector3(origin.x,.04,origin.z)
	game.launch(Vector3(origin.x,1.2,origin.z-3.5),Vector3.UP*6.9+Vector3.BACK*(3.5/((6.9+sqrt(6.9*6.9-2.*game.Flight.GRAVITY*1.2))/game.Flight.GRAVITY)),"pass",1)
	game.rally_setter=0
