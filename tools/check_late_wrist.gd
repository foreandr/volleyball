extends "res://tools/check_career_pin_swings.gd"

# 15:31:39, #9 on a high backup set. The read changes to line after takeoff.
func run() -> void:
	seed(153139)
	var page=await load_career_match()
	var g=page.game
	g.begin_point()
	var cpu:=1
	var actor=g.players[cpu]
	var build:Dictionary=actor.base_attributes.duplicate(true)
	build.merge({"position":"P1","height_cm":197.9353,"vertical_in":48.,"wingspan_in":79.13,"reach_in":101.,"weight_lb":179.},true)
	for key in ["Arm swing","Attack jump","Strength","Athleticism","Speed","Stamina","Spike placement","Volleyball IQ"]:
		build[key]=120
	actor.apply_build(build)
	actor.stamina.restore_full()
	g.phase=g.Phase.LIVE
	g.possession_team=0
	g.flight_kind="pass"
	g.last_player=2
	g.rally_setter=5
	g.touches=2
	actor.position=Vector3(5.664698,.04,1.344285)
	actor.rotation.y=.45
	g.launch(Vector3(.254251,1.631874,.787913),Vector3(2.50534,8.4758,1.386094),"set",5,0.,cpu,Vector3(4.05,.065,2.887913),Vector3.INF,Vector3.INF,true,false,1.515054)
	var a=g.attackers[0]
	a.cpu_pin_attack=true
	a.cpu_pipe_attack=false
	a.jump.plant_limit=INF
	for tick in 120:
		if tick>=69:
			a.swing_aim=Vector3(4.58,.145,9.75)
			a.shot_plan="Avoid block"
			if tick==69:a.align_attack_contact(a.approach_intercept)
		g.step_match(1./60.,page.ground)
		if a.stage!=a.Stage.SET: break
	var part:int=a.strike_sample.get("measured_part",-1)
	var ok:bool=g.flight_kind=="spike" and g.last_player==cpu and part in [a.StrikePalm.PALM,a.StrikePalm.FINGERTIP] and absf(a.ball_contact_offset)<.05
	print("PIN contact ",ok," part ",part," offset ",a.ball_contact_offset," height ",a.swing_contact.y)
	page.queue_free()
	await process_frame
	quit(int(not ok))
