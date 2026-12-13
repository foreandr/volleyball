extends "res://scripts/volleyball_match.gd"

var practice_zone := 1
var reception_goal := SETTER_BASE

func begin_point() -> void:
	service_team=1
	setter_zones[0]=practice_zone
	server_slot[1]=rotation_server(1)
	# Vary the passer's aim before the serve. Actual contact, pace and error
	# still come from the shared reception and flight simulation.
	reception_goal=SETTER_BASE+Vector3(randf_range(-1.05,1.35),0.,randf_range(-1.4,.18))
	super.begin_point()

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
	return Vector3(randf_range(-2.35,2.35),Flight.FLOOR,randf_range(11.65,12.35))

func prepare_serve(style:int,station:=Vector3.INF) -> void:
	super.prepare_serve(style,Vector3(-2.45,.04,-8.95) if not station.is_finite() else station)
	serve.tape_clearance=.05

func award(side:int,reason:String) -> void:
	super.award(side,reason)
	service_team=1
	setter_zones[0]=practice_zone
	pending_highlight.clear()

func tick_receive(delta:float,previous:float) -> void:
	# Keep the real block and the floor bounce, stop before a transition dig.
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
