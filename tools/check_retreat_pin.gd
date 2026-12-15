extends "res://tools/check_career_pin_swings.gd"

# 15:41:32, #5 retreats from the net for a low emergency outlet.
func run() -> void:
	seed(154132)
	var page=await load_career_match()
	var g=page.game
	g.begin_point()
	var cpu:=1
	var actor=g.players[cpu]
	var build:Dictionary=actor.base_attributes.duplicate(true)
	build.merge({"position":"P1","height_cm":195.24747,"vertical_in":24.,"wingspan_in":76.26,"reach_in":99.,"weight_lb":179.},true)
	for key in ["Arm swing","Attack jump","Strength","Athleticism","Speed","Stamina","Spike placement","Volleyball IQ"]:
		build[key]=65
	actor.apply_build(build)
	actor.stamina.restore_full()
	g.phase=g.Phase.LIVE
	g.possession_team=0
	g.flight_kind="pass"
	g.last_player=2
	g.rally_setter=5
	g.touches=2
	actor.position=Vector3(3.72242,.04,3.408833)
	actor.rotation.y=-.62
	g.launch(Vector3(2.092518,.54,.904744),Vector3(1.747387,7.53575,1.203227),"set",5,0.,cpu,Vector3(4.05,.065,2.252638),Vector3.INF,Vector3.INF,true,false,1.120234)
	var a=g.attackers[0]
	a.cpu_pin_attack=true
	a.cpu_pipe_attack=false
	a.jump.plant_limit=INF
	var largest_step:=0.
	for tick in 120:
		var before:Vector3=actor.position
		if tick>=45:
			a.swing_aim=Vector3(-4.58,.145,12.35)
			a.shot_plan="Deep crosscourt"
			if tick==45:a.align_attack_contact(a.approach_intercept)
		g.step_match(1./60.,page.ground)
		largest_step=maxf(largest_step,before.distance_to(actor.position))
		if a.stage!=a.Stage.SET: break
	var part:int=a.strike_sample.get("measured_part",-1)
	var landing:Vector3=g.path_point(g.duration)
	var ok:bool=g.flight_kind=="spike" and g.last_player==cpu and g.net_hit.is_empty() \
		and part in [a.StrikePalm.PALM,a.StrikePalm.FINGERTIP] and largest_step<.18 \
		and absf(landing.x)<5. and landing.z>4. and landing.z<13.
	print("RETREAT contact ",ok," part ",part," largest step ",largest_step," landing ",landing)
	page.queue_free()
	await process_frame
	quit(int(not ok))
