extends SceneTree

const STEP := 1./60.
const FIRST_TOUCH := [Vector2(-3.45,-3.6),Vector2(0.,-4.05),Vector2(3.45,-3.6),Vector2(3.25,1.2),Vector2(0.,1.46),Vector2(-3.25,1.2)]
const WIDTHS := [-3.80,-1.90,0.,1.90,3.80]
const HEIGHTS := [3.55,4.15,4.85,5.55,6.55]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/block_defense_scenario.tscn")
	await scene_changed
	var page:=current_scene
	page.set_process(false)
	var game=page.game
	game.instructions.clear()
	game.lab_incidents=false
	game.trace.close(0.)
	var totals := {}
	var failures := 0
	var only := OS.get_cmdline_user_args()
	for tempo in 2:
		if ("0" in only or "1" in only) and str(tempo) not in only: continue
		for rep in 50:
			if "--cases" in only and "%d/%d"%[tempo,rep] not in only: continue
			var result := run_case(page,tempo,rep)
			totals[result.outcome]=int(totals.get(result.outcome,0))+1
			var released_middle: bool = result.get("pin","")=="middle"
			if released_middle and (result.outcome!="contact" or result.get("net","") in ["cloth","under"]):
				failures+=1
			elif result.control and released_middle:
				failures+=1
			print("CASE ",JSON.stringify(result))
	print("TOTAL ",JSON.stringify(totals))
	print("UNPLAYED_OR_ILLEGAL_MIDDLES ",failures)
	quit(int(failures>0))

func run_case(page:Node,tempo:int,rep:int) -> Dictionary:
	var game=page.game
	seed(5100+tempo*100+rep)
	var rotation:=1+(rep*5+tempo)%6
	var first_zone:=1+(rep+floori(rep/5.)*2+tempo*3)%6
	var depth_index:=floori(rep/10.)
	var expanded := "--expanded" in OS.get_cmdline_user_args()
	var deep_control := not expanded and rep%5==4
	var depth:float=[2.55,2.78,3.00,3.18,3.30][depth_index] if not deep_control else [1.65,1.10,.30,-.55,-1.55][depth_index]
	game.set_peaks={"middle/0":3.15} if tempo==0 and rep%2==0 else {}
	var choices:Dictionary={"middle":tempo,"left":2,"right":2} if deep_control or expanded else {"middle":tempo}
	# Start from defensive positions after a synthetic first touch, then let the CPU play the second and third contacts.
	game.start_feed(3,rotation,game.role_for_route("middle",rotation),not deep_control,tempo,choices)
	var hitter:int=game.feed_hitter
	var passer:int=game.first_on(1)
	for slot:int in game.slots_for(1):
		game.players[slot].position=game.formation_home(slot,true)
		if game.Formation.zone(game.lineup_role(slot),rotation)==first_zone: passer=slot
	if expanded and (passer==hitter or game.lineup_role(passer)==0):
		var nearest := INF
		for slot:int in game.slots_for(1):
			if slot==hitter or game.lineup_role(slot)==0: continue
			var spot:Vector3=game.players[slot].position
			var distance:=Vector2(spot.x,spot.z).distance_squared_to(FIRST_TOUCH[first_zone-1])
			if distance<nearest:
				nearest=distance
				passer=slot
	var x:float=WIDTHS[(rep+floori(rep/5.)*2)%WIDTHS.size()]
	var target:=Vector3(x,1.93 if deep_control else 2.53,depth)
	var apex:float=HEIGHTS[(rep*3+depth_index+tempo)%HEIGHTS.size()]
	var origin:Vector2=FIRST_TOUCH[first_zone-1]
	var from:=Vector3(origin.x,1.05+.14*((rep+tempo)%6),origin.y)
	var frame:Node3D=game.frames[1]
	var motion:Vector3=game.Flight.target_velocity(from,{"position":Vector2(target.x,target.z),"height":apex,"fit":"height","end_y":target.y},0.)
	game.pass_target=Vector3(x,.04,depth)
	game.pass_apex=apex
	game.players[passer].position=Vector3(from.x,.04,from.z)
	game.phase=game.Phase.LIVE
	game.possession_team=1
	game.touches=1
	var serve_receive := "--serve-receive" in OS.get_cmdline_user_args()
	game.first_ball_source="serve" if serve_receive else ("block" if rep%3==0 else "spike")
	game.transition_possession[1]=not serve_receive
	game.serve.moved_after_contact=true
	game.feed_number=-1
	game.planned_flight=game.flight_number+1
	game.launch(frame.to_global(from),frame.global_basis*motion,"pass",passer)
	game.feed_hitter=hitter
	game.feed_tempo=tempo
	game.select_receiver()
	var original_flight:int=game.flight_number
	var result:Dictionary={"case":rep,"requested":tempo,"rotation":rotation,"from_zone":first_zone,"passer_role":game.lineup_role(passer),"control":deep_control,"source":game.first_ball_source,"apex":apex,"target":str(target),"outcome":"second_ball_lost"}
	var attack_flight:=-1
	for tick in 335:
		game.tick_match(STEP,page.ground)
		if attack_flight<0 and game.flight_number!=original_flight:
			var release:=frame.to_local(game.origin)
			result.release=str(release)
			result.release_depth=release.z
			result.setter_role=game.lineup_role(game.last_player)
			result.released=game.actual_tempo
			result.decision=game.set_decision
			result.pin=game.released_route
			if game.flight_kind!="set" or game.expected_hitter!=hitter:
				result.outcome="redirect" if game.flight_kind=="set" else "no_set"
				result.other_flight=game.flight_kind
				break
			attack_flight=game.flight_number
			result.release_tick=tick
			result.eta=game.attackers[1].pin_arrival
			result.root=str(game.players[hitter].position)
			result.set_target=str(game.attackers[1].rally_set_target)
			result.inherited=game.attackers[1].inherited_quick_jump
		if attack_flight>=0:
			var attack=game.attackers[1]
			if game.flight_number!=attack_flight:
				if game.flight_kind=="spike" and game.last_player==hitter and not attack.strike_sample.is_empty():
					result.outcome="contact"
					result.speed_kmh=game.velocity.length()*3.6
					result.shot=attack.shot_plan
					result.hand=attack.strike_sample.get("part",-1)
					result.net=game.net_hit.get("kind","")
					if not result.net.is_empty():
						result.attack=game.attack_decision
						result.contact_seconds=STEP*(tick-int(result.release_tick))
						result.hand_motion=str(attack.strike_sample.get("hand_velocity"))
						result.shoulder_offset=str(attack.strike_sample.get("reach"))
				else: result.outcome="swing_miss" if is_finite(attack.swing_drive_started) else "no_swing"
				break
			result.outcome="swing_miss" if is_finite(attack.swing_drive_started) else ("no_swing" if attack.jump.active else "no_plant")
			if "--pads" in OS.get_cmdline_user_args() and absf(game.elapsed-attack.pin_arrival)<.13:
				print("PADS ",game.elapsed," ",game.players[hitter].position," ",frame.to_local(game.ball.global_position)," ",attack.previous_hand_sample.get("points",[])," drive ",attack.swing_drive_started)
		if game.phase==game.Phase.DEAD: break
	return result
