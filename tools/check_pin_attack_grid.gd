extends SceneTree

# Start at first-pass release and use the match's setter, approach and swept hand contact.
const STEP := 1./60.
const ORIGINS := [Vector2(-3.45,-3.6),Vector2(0.,-4.05),Vector2(3.45,-3.6),Vector2(3.25,1.2),Vector2(0.,1.46),Vector2(-3.25,1.2)]
const PASS_WIDTH := [-3.50,-2.05,-.65,.75,2.05,3.55]
const PASS_HEIGHT := [3.95,5.7,4.55,6.75,5.08,7.35]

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
	game.set_peaks.clear()
	var totals := {}
	var only := OS.get_cmdline_user_args()
	if "--match-placement" in only: game.external_point_reset=false
	for route in ["left","right"]:
		if ("left" in only or "right" in only) and route not in only: continue
		for phase in ["receive","transition"]:
			if ("receive" in only or "transition" in only) and phase not in only: continue
			for system in [true,false]:
				if ("in" in only or "out" in only) and ("in" if system else "out") not in only: continue
				for tempo in 4:
					for rotation in range(1,7):
						for start in 6:
							if "--case" in only and "%d/%d/%d"%[tempo,rotation,start+1] not in only: continue
							var result := run_case(page,route,system,tempo,rotation,start,phase)
							var key := "%s/%s/%s/%d"%[phase,route,"in" if system else "out",tempo]
							if not totals.has(key): totals[key]={}
							totals[key][result.outcome]=int(totals[key].get(result.outcome,0))+1
							print("CASE ",JSON.stringify(result))
	print("TOTAL ",JSON.stringify(totals))
	quit()

func run_case(page:Node,route:String,system:bool,tempo:int,rotation:int,start:int,phase:String, prepare_hitter:=Callable(), observe_contact:=Callable()) -> Dictionary:
	var game=page.game
	seed(9000+rotation*10+start)
	game.start_attack_plan(3,rotation,{route:tempo},system)
	game.set_peaks.clear()
	var hitter:int=game.feed_hitter
	if prepare_hitter.is_valid(): prepare_hitter.call(game.players[hitter])
	var passer:int=game.first_on(1)
	for slot:int in game.slots_for(1):
		if game.Formation.zone(game.lineup_role(slot),rotation)==start+1:
			passer=slot
			break
	var index := (start+rotation-1)%6
	var origin:Vector2=ORIGINS[start]
	var source := Vector3(origin.x,1.10+.16*((start+2*rotation)%6),origin.y)
	var depth:=lerpf(2.62,3.22,float((start*3+rotation)%7)/6.) if system else lerpf(-2.90,1.33,float((start*3+rotation)%7)/6.)
	var target:=Vector3(PASS_WIDTH[index],1.93,depth)
	var apex:float=PASS_HEIGHT[(start*5+rotation-1)%6]
	var motion:Vector3=game.Flight.target_velocity(source,{"position":Vector2(target.x,target.z),"height":apex,"fit":"height","end_y":target.y},0.)
	game.phase=game.Phase.LIVE
	game.possession_team=1
	game.touches=1
	game.first_ball_source="spike" if phase=="transition" else "serve"
	game.transition_possession[1]=phase=="transition"
	game.serve.moved_after_contact=true
	if phase=="transition":
		for slot:int in game.slots_for(1):
			game.players[slot].position=game.formation_home(slot,true)
	game.players[passer].position=Vector3(source.x,.04,source.z)
	var frame:Node3D=game.frames[1]
	game.launch(frame.to_global(source),frame.global_basis*motion,"pass",passer)
	game.feed_number=game.flight_number
	game.select_receiver()
	var result := {"pin":4 if route=="left" else 2,"system":system,"phase":phase,"requested":tempo,"rotation":rotation,"from_zone":start+1,
		"pass":[target.x,target.z,apex],"source_height":source.y,"second":-1,"released":-1,"outcome":"second_ball_lost"}
	var takeoff_z:=INF
	var first_flight:int=game.flight_number
	var set_flight := -1
	var phases:Array[int]=[]
	result.swing_phases=phases
	result.c_ball=game.is_back_row_opposite(hitter)
	for tick in 375:
		if game.players[hitter].position.y<=.055: takeoff_z=game.players[hitter].position.z
		game.tick_match_step(STEP,page.ground,false)
		if is_finite(takeoff_z):
			result.carry=game.players[hitter].position.z-takeoff_z
		result.actual_hand=game.players[hitter].handedness
		if set_flight<0 and game.quick_actor[1]==hitter and game.set_jumps[hitter].active:
			result.started_before_set=true
			var quick_phase:int=game.quick_plant[1].camp_swing.attack_phase
			if phases.is_empty() or phases.back()!=quick_phase:phases.append(quick_phase)
		if set_flight<0 and game.flight_number>first_flight:
			result.second=game.lineup_role(game.last_player) if game.last_player>=0 else -1
			result.decision=game.set_decision
			if game.flight_kind!="set" or game.expected_hitter!=hitter:
				result.outcome="no_pin_set"
				result.pin_took_second=game.last_player==hitter
				result.last_kind=game.flight_kind
				result.rejection=game.set_decision
				break
			set_flight=game.flight_number
			result.released=game.actual_tempo
			result.eta=game.attackers[1].pin_arrival
			result.apex=game.last_set_apex
			result.release=Array([game.frames[1].to_local(game.origin).x,game.origin.y,game.frames[1].to_local(game.origin).z])
			result.target=Array([game.attackers[1].rally_set_target.x,game.attackers[1].rally_set_target.y,game.attackers[1].rally_set_target.z])
			result.hitter_start=Array([game.players[hitter].position.x,game.players[hitter].position.y,game.players[hitter].position.z])
			result.ready=game.pin_contact_window(game.last_player,hitter,game.frames[1].to_local(game.origin),game.attackers[1].rally_set_target).ready
		if set_flight>=0:
			var attack=game.attackers[1]
			if "trace" in OS.get_cmdline_user_args() and tick%6==0:
				print("FRAME ",route,rotation," ",snappedf(game.elapsed,.01)," ",game.players[hitter].position," ",frame.to_local(game.ball.global_position)," ",attack.approach_jump_queued," ",attack.jump.active," ",game.players[hitter].rotation.y)
			result.closest_hand_m=attack.nearest_swing_palm if is_finite(attack.nearest_swing_palm) else -1.
			if attack.jump.active:
				var current:int=attack.camp_swing.attack_phase
				if phases.is_empty() or phases.back()!=current:phases.append(current)
			if "--pads" in OS.get_cmdline_user_args() and absf(game.elapsed-attack.pin_arrival)<.14:
				print("PADS ",game.elapsed," ",game.players[hitter].position," ",frame.to_local(game.ball.global_position)," ",attack.previous_hand_sample.get("points",[])," ",attack.swing_drive_started," jump ",attack.jump.elapsed)
			if game.flight_number>set_flight:
				if game.flight_kind=="spike" and game.last_player==hitter and not attack.strike_sample.is_empty():
					result.outcome="contact"
					if observe_contact.is_valid(): observe_contact.call(page,game.players[hitter])
					result.hand=attack.strike_sample.get("part",-1)
					result.net=game.net_hit.get("kind","")
				else:
					result.outcome="swing_miss" if is_finite(attack.swing_drive_started) else "no_swing"
				break
			result.outcome="swing_miss" if is_finite(attack.swing_drive_started) else ("plant_no_swing" if attack.jump.active else "no_plant")
		if game.phase==game.Phase.DEAD: break
	return result
