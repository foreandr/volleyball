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
	# Standing, jumping, moving, held before reception, front-row,
	# pin, stationary, RB replaced by B, repeated pin and long approach.
	var failures:=0
	for r in 10:
		g.manual.clear_input()
		g.practice_zone=1 if r<4 else 3
		g.begin_point()
		var pos:=Vector3(-2.7 if r in [6,7,8] else -1.5,2.4,2.9)
		var lb=g.manual.Xbox.physical(JOY_BUTTON_LEFT_SHOULDER)
		var rb=g.manual.Xbox.physical(JOY_BUTTON_RIGHT_SHOULDER)
		if r==3: call_play(g,rb)
		stage_pass(g,pos)
		g.human.position.x+=[0.,0.,1.65,0.,1.65,-1.65,0.,0.,0.,1.8][r]
		if r not in [0,3]: call_play(g,lb)
		if r in [0,1,2,4,7]: call_play(g,rb)
		if r==7: call_play(g,rb,false) # Holding both now requests a second-ball spike.
		if r in [5,6,7,8,9]: call_play(g,JOY_BUTTON_B)
		page.ground.setter_travel=Vector3.RIGHT*.55 if r in [5,9] else Vector3.ZERO
		var initial=g.human.position
		var before={}
		var after={}
		var result=""
		var released=false
		for i in 230:
			if r in [5,6,7,8,9] and not released and g.manual.set_offset()>=-.008 and g.flight_kind=="pass":
				call_play(g,JOY_BUTTON_B,false)
				released=true
			g.step_match(1./60.,page.ground)
			for b in g.blocks:
				if g.flight_kind=="pass": before[b]=g.lineup_role(b)
				else: after[b]=g.lineup_role(b)
			if g.flight_kind!="pass" and result=="":
				result=g.flight_kind
				if g.set_jumps[0].active!=(r not in [0,3]) or not g.net_hit.is_empty(): failures+=1
				print("RESULT ",r," ",result," ",g.stroke," from ",initial," contact ",g.origin," actor ",g.human.position," jump ",g.set_jumps[0].active," net ",g.net_hit," pre ",before)
			if g.phase==g.Phase.DEAD or g.flight_kind=="spike": break
		if result!=("dump" if r<5 else "set") or not before.is_empty(): failures+=1
		if r>=5 and (g.flight_kind!="spike" or after.is_empty()): failures+=1
		print("DONE ",r," ",result," ",g.flight_kind," ",g.human.position," blocks ",before," -> ",after)
	print("Setter drill failures ",failures)
	quit(1 if failures else 0)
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
	game.launch(Vector3(origin.x,1.2,origin.z-3.5),Vector3.UP*6.9+Vector3.BACK*(3.5/((6.9+sqrt(6.9*6.9-2.*game.Flight.GRAVITY*1.2))/game.Flight.GRAVITY)),"pass",1)
	game.rally_setter=0
