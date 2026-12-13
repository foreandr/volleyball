extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	seed(1234)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	var g=page.game
	page.set_process(false)
	var pad=g.manual
	var fail:=0
	for end in 2:
		if end==1:
			g.court_ends_changed.emit(true)
			assert(page.ends_reversed)
		for j in 9:
			g.manual.clear_input()
			g.practice_zone=2
			g.begin_point()
			var pos:=Vector3(-1.5,2.4,2.9)
			var rb=pad.Xbox.physical(JOY_BUTTON_RIGHT_SHOULDER)
			stage_pass(g,pos)
			g.human.position.z-=1.4
			var face=pad.Xbox.physical([JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_B][j%3])
			call_play(g,rb if j%2 else face)
			g.step_match(1./60.,page.ground)
			call_play(g,face if j%2 else rb)
			var at:int=[16,32,44][int(j/3)]
			for i in 150:
				if i==at:
					if not g.cpu_second_spike: fail+=1
					var jump=g.attackers[0].jump
					call_play(g,rb,false)
					if not pad.fake_set or g.attackers[0].swing_target.visible:fail+=1
					if jump.active and jump!=g.set_jumps[0]:fail+=1
				g.step_match(1./60.,page.ground)
				if g.flight_kind!="pass" or g.phase==g.Phase.DEAD: break
			var route=g.attack_route_for(g.expected_hitter) if g.expected_hitter>=0 else "none"
			print("FAKE ",end," ",j," ",at," ",g.flight_kind," ",route," ",g.human.position," ",g.elapsed," ",g.set_decision)
			if g.flight_kind!="set" or route!=["left","middle","right"][j%3]:fail+=1
	print("FAILURES ",fail)
	quit(int(fail!=0))
func call_play(game,physical: int, down:=true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index=physical
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty(): event.device=pads[0]
	event.pressed=down
	assert(game.manual.handle(event))

func stage_pass(game, origin: Vector3) -> void:
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=1
	game.human.position=Vector3(origin.x,.04,origin.z)
	var motion:Vector3=Vector3.UP*6.9+Vector3.BACK*(3.5/((6.9+sqrt(6.9*6.9-2.*game.Flight.GRAVITY*1.2))/game.Flight.GRAVITY))
	game.launch(game.frames[0].to_global(Vector3(origin.x,1.2,origin.z-3.5)),game.frames[0].global_basis*motion,"pass",1)
	game.rally_setter=0
