extends "res://scripts/volleyball_match.gd"

var wall:Array[int]=[]
var practice_zone := 1
var reception_goal := SETTER_BASE

func build_six_lineups() -> void:
	super.build_six_lineups()
	# The libero is a separate reserve, outside the drill's six starters.
	var libero:Dictionary=middle_profiles[0][6]
	var inches:=190./2.54
	libero.height_cm=190.
	libero.wingspan_in=inches+2.
	libero.reach_in=Player.Profile.natural_reach(inches,libero.wingspan_in)
	libero.weight_lb=Player.Profile.natural_weight(inches)

func begin_point() -> void:
	drive_only=true
	service_team=1
	setter_zones[0]=practice_zone
	server_slot[1]=rotation_server(1)
	# Vary the passer's aim before the serve. Actual contact, pace and error
	# still come from the shared reception and flight simulation.
	reception_goal=SETTER_BASE+Vector3(randf_range(-1.40,1.75),0.,randf_range(-1.85,.18))
	wall.clear()
	super.begin_point()
	# Keep six formation slots for the match read planner. Only the front
	# row can move or touch the attack, and the server leaves after serving.
	for i in slots_for(1):
		if Formation.zone(lineup_role(i),setter_zones[1]) in [2,3,4]:
			wall.append(i)
		players[i].visible=i in wall or i==server_index()
		if not players[i].visible: players[i].position=Vector3(20.+i,PLAYER_GROUND_Y,-5.)

func position_defense(delta:float) -> void:
	if flight_kind=="serve" and serve.can_run_after_contact(): players[server_index()].hide()
	if flight_kind=="pass" or flight_kind=="set": players[server_index()].hide()
	if receiving_team==0 and flight_kind in ["serve","pass","set"]:
		super.position_defense(delta)

func start_block(index:int, remaining:=INF, reads_second:=false, overpass_swing:=false, partner_push:=false) -> void:
	if index in wall:
		super.start_block(index,remaining,reads_second,false,partner_push)

func move_cpu(index: int, target: Vector3, delta: float, speed := 5.3, receive_facing := Vector3.INF, chase := false, turn_to_travel := false, turn_rate := 12.5, paced_run := false, run_cadence := 0.0, shuffle_pace := 0., outside_direction := 0., shoulder_x := 0., backpedal := false, plant_at_side := false) -> void:
	if team(index)==1 and not wall.is_empty():
		if index not in wall: return
		var mark:=frames[1].to_local(target)
		var read:Dictionary=pin_defense_plans[1]
		var tip:bool=read.get("flight",-1)==flight_number and read.has("tip_cover") and index==read.roles.y
		mark.z=maxf(mark.z,1.85 if tip else 3.10)
		target=frames[1].to_global(mark)
	super.move_cpu(index,target,delta,speed,receive_facing,chase,turn_to_travel,turn_rate,paced_run,run_cadence,shuffle_pace,outside_direction,shoulder_x,backpedal,plant_at_side)

func present_wall_score(_points:Vector2i) -> void:
	pass

func cpu_pass_target(index:int) -> Vector3:
	if flight_kind=="serve" and team(index)==0: return reception_goal
	return super.cpu_pass_target(index)

func receive_contact(index:int,world_point:Vector3,world_motion:Vector3,technique:int,send_free_ball:=false) -> void:
	# Use the practice reception target for first contact only. No extra
	# match-pressure scatter on top of the variable aim and platform timing.
	if flight_kind=="serve":
		drill_pass_target=frames[0].to_global(reception_goal+Vector3.UP*2.12)
	super.receive_contact(index,world_point,world_motion,technique,send_free_ball)
	drill_pass_target=Vector3.INF

func pick_serve_lane(server:int, fallback:Vector3, preferred_lane:int) -> Vector3:
	# Drive through the passing lanes instead of hunting the sidelines.
	return Vector3(randf_range(-2.85,2.85),Flight.FLOOR,randf_range(10.95,12.65))

func prepare_serve(style:int,station:=Vector3.INF) -> void:
	super.prepare_serve(style,Vector3(-2.45,.04,-8.95) if not station.is_finite() else station)
	serve.tape_clearance=.12
	if style==TOPSPIN_SERVE:
		# The topspin curve already accounts for net clearance.
		serve.use_spin_clearance=true
		# Use the manual jump-spin power curve even when the drill forces the serve type.
		var index:=server_index()
		serve.test_speed_mps=preload("res://scripts/swing_speed.gd").jump_spin_launch_kmh(players[index])*poise_multiplier(index)/3.6

func award(side:int,reason:String) -> void:
	if phase!=Phase.LIVE: return
	# Feed the same rotation and shot memory as a match without running scoring.
	if not scouted_attack.is_empty():
		if last_was_block and reason in ["Out","Outside the antenna","Block out"] and side==0:
			remember_pin_tool(last_player,previous_attacker,origin)
			finish_scouted_attack(1)
		elif scouted_attack.blocked: finish_scouted_attack(2)
		elif side==0 and reason in ["Ball down","Wall"]: finish_scouted_attack(0,bounce_origin if bounce_end>0. else Vector3.INF)
		else: finish_scouted_attack(3 if side!=0 else 4)
	# Complete the live flight and bounce without awarding a match point.
	if bounce_end<=0. and elapsed<flight_end(): dead_flight_from=elapsed
	for driver in attackers:
		if driver.enabled and driver.stage==driver.Stage.SET: driver.stage=driver.Stage.MISS
	if manual: attackers[0].swing_target.hide()
	last_point={"reason":reason,"flight":flight_kind,"time":match_clock}
	rallies+=1
	dead_age=0.
	phase=Phase.DEAD

func tick_receive(delta:float,previous:float) -> void:
	# Let the attack travel to the floor.
	if finishing_attack(): return
	super.tick_receive(delta,previous)

func deflect_defender_body(previous:float) -> void:
	if finishing_attack(): return
	super.deflect_defender_body(previous)

func finishing_attack() -> bool:
	return flight_kind in ["spike","dump","block","free"]

func step_backup_digger(delta:float,previous:float) -> void:
	if not finishing_attack(): super.step_backup_digger(delta,previous)

func try_foot_save(previous:float) -> void:
	if not finishing_attack(): super.try_foot_save(previous)
