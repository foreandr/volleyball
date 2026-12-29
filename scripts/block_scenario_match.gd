extends "res://scripts/volleyball_match.gd"

var feed_number := -1
var feed_hitter := -1
var feed_tempo := 2
const ROUTES := ["left","middle","pipe","right"]
var attack_options:Dictionary={}
const MIN_SET_PEAK := 2.75
const MAX_SET_PEAK := 8.50
var set_peaks := {}
var planned_flight:=-1
var released_route:=""
var released_tempo:=-1
var pass_target := Vector3.ZERO
var pass_apex := INF
var pass_random := RandomNumberGenerator.new()
var instructions := ConfigFile.new()
var rules_path := "user://block_defense_ai.cfg"
var situation := ""
var teaching_moves := {}
var applying_instructions := false
var roster := preload("res://scripts/block_scenario_roster.gd").new()
var replay_edits:Dictionary={}

func build_six_lineups() -> void:
	super.build_six_lineups()
	for side in 2:
		for identity in [2,5,6]:
			middle_profiles[side][identity]=roster.profile(side,identity)
		for i in slots_for(side):
			players[i].set_meta("scenario_measurements",true)
			players[i].apply_measurements()

func player_identity(index:int) -> int:
	return active_identities.get(index,lineup_role(index))

func edit_player(side:int,identity:int,field:String,value:Variant) -> Error:
	var values:=roster.profile(side,identity).duplicate(true)
	var old_natural:=Player.Profile.natural_reach(float(values.height_cm)/2.54,values.wingspan_in)
	values[field]=value
	if field in ["height_cm","wingspan_in"]:
		var new_natural:=Player.Profile.natural_reach(float(values.height_cm)/2.54,values.wingspan_in)
		values.reach_in=float(values.reach_in)+new_natural-old_natural
	values=Player.Profile.clean(values)
	return commit_roster_edits({side:{identity:values}})

func adjust_roster_skill(field: String, points: int) -> Error:
	if field not in Player.Profile.RATINGS: return ERR_INVALID_PARAMETER
	if points==0: return OK
	var edits := {}
	for side in 2:
		var team_edits := {}
		for identity in 7:
			var values := roster.profile(side,identity).duplicate(true)
			var rating := clampi(int(values[field])+points,0,100+2*int(values.prestige.get(field,0)))
			if rating==int(values[field]): continue
			values[field]=rating
			team_edits[identity]=values
		if not team_edits.is_empty(): edits[side]=team_edits
	return commit_roster_edits(edits)

func set_roster_skill_level(side: int, identity: int, level: int, globally: bool) -> Error:
	var edits := {}
	var rating := clampi(level,0,100)
	for team_side: int in (range(2) if globally else [side]):
		var team_edits := {}
		for athlete: int in (range(7) if globally else [identity]):
			var profile := roster.profile(team_side,athlete)
			var values := profile.duplicate()
			for field: String in Player.Profile.RATINGS: values[field]=rating
			if values!=profile: team_edits[athlete]=values
		if not team_edits.is_empty(): edits[team_side]=team_edits
	return commit_roster_edits(edits)

func commit_roster_edits(edits: Dictionary) -> Error:
	if edits.is_empty(): return OK
	var result := roster.save_players(edits)
	if result!=OK: return result
	for side:int in edits:
		var team_edits: Dictionary=edits[side]
		for identity:int in [2,5,6]:
			if team_edits.has(identity): middle_profiles[side][identity]=team_edits[identity]
		for i in slots_for(side):
			var identity := player_identity(i)
			if not team_edits.has(identity): continue
			if replay.active: replay_edits[i]=true
			else: players[i].apply_build(team_edits[identity])
	return OK

func apply_replay_edits() -> void:
	for i:int in replay_edits:
		players[i].apply_build(roster.profile(team(i),player_identity(i)))
	replay_edits.clear()

func phase_key() -> String:
	if phase!=Phase.LIVE or situation.is_empty(): return ""
	var offset:=flight_number-feed_number
	if offset < -1 or offset>2 or flight_kind!=["serve","pass","set","spike"][offset+1]: return ""
	var third:=clampi(floori(3.*elapsed/maxf(.001,flight_end())),0,2)
	var lesson:=situation
	if offset<=0 and attack_options.size()>1:
		lesson="%d/%d/mixed/%s"%[setter_zones[0],setter_zones[1],situation.get_slice("/",3)]
	return "%s/%s/%d"%[lesson,flight_kind,third]

func trace_snapshot() -> Dictionary:
	var snapshot:=super.trace_snapshot()
	for index in players.size():
		var player: Dictionary = snapshot.players[index]
		player["decision"] = player_decision(index)
		player["jersey"] = players[index].get_meta("school_jersey_number",index)
	snapshot["scenario_phase"]=phase_key()
	snapshot["lab_route"]=released_route
	snapshot["lab_tempo"]=released_tempo
	return snapshot

func teach(section:String,index:int,point:Vector3) -> Error:
	if section.is_empty(): return ERR_INVALID_PARAMETER
	var slot:="%d/%d"%[team(index),lineup_role(index)]
	instructions.set_value(section,slot,Vector2(point.x,point.z))
	return instructions.save(rules_path)

func step_match(delta:float,controls:RefCounted,record_rendered_frame:=true) -> void:
	teaching_moves.clear()
	var opening_quick := feed_tempo in [0,1] and feed_hitter==front_middle(1) and pass_target.z>=Net.NET_Z-MIDDLE_SET_DEPTH
	var opening_serve := phase==Phase.LIVE and flight_kind=="serve" and flight_number+1==feed_number
	if (phase==Phase.READY and opening_quick) or (opening_serve and cpu_choice>=0 and team(cpu_choice)==1):
		var setter := first_on(1)+lineup_roles[1].find(0) if phase==Phase.READY else choose_setter(1,cpu_choice)
		if setter!=cpu_choice:
			var ready := pass_target-Vector3.BACK*.46
			if opening_quick:
				var facing := Bump.HandPose.zone_four_facing(ready,ZONE_FOUR)
				ready=pass_target-facing*.41-Vector3.BACK*.16
			release_cpu_setter(setter,ready,delta,true)
			if opening_quick and feed_hitter!=cpu_choice:
				var lane:=middle_set_lane(1,pass_target)
				var runway:=middle_runway_start(pass_target,lane,lane-Vector3.BACK*1.55)
				move_cpu_to_approach(feed_hitter,runway,delta,5.8)
				teaching_moves[feed_hitter]=true
			teaching_moves[setter]=true
	var section:=phase_key()
	if phase==Phase.LIVE and instructions.has_section(section):
		applying_instructions=true
		for slot in instructions.get_section_keys(section):
			var parts:=slot.split("/")
			if parts.size()!=2: continue
			var side:=parts[0].to_int()
			if side not in [0,1]: continue
			var local:=lineup_roles[side].find(parts[1].to_int())
			if local<0: continue
			var i:=first_on(side)+local
			if teaching_moves.has(i) or is_human(i) or owns_action(i) or recoveries.has(i) or blocks.has(i): continue
			if i==cpu_choice or i==expected_hitter or (flight_kind=="pass" and i in [rally_setter,rally_hitter]): continue
			var mark:Vector2=instructions.get_value(section,slot)
			var target:=frames[side].to_global(Vector3(mark.x,PLAYER_GROUND_Y,mark.y))
			move_cpu(i,target,delta,5.,toward_incoming(i,target),true,true)
			teaching_moves[i]=true
		applying_instructions=false
	super.step_match(delta,controls,record_rendered_frame)

func move_cpu(index:int,target:Vector3,delta:float,speed:=5.3,receive_facing:=Vector3.INF,chase:=false,turn_to_travel:=false,turn_rate:=12.5,paced_run:=false,run_cadence:=0.,shuffle_pace:=0.,outside_direction:=0.,shoulder_x:=0.,backpedal:=false,approach_shuffle:=false) -> void:
	if not applying_instructions and teaching_moves.has(index): return
	super.move_cpu(index,target,delta,speed,receive_facing,chase,turn_to_travel,turn_rate,paced_run,run_cadence,shuffle_pace,outside_direction,shoulder_x,backpedal,approach_shuffle)

func scripted_pass() -> bool:
	return flight_number==feed_number and flight_kind=="pass"

func planned_pass() -> bool:
	return scripted_pass() or (flight_kind=="pass" and planned_flight==flight_number)

func set_height_error(error:float) -> float:
	if scripted_pass(): return clampf(error,-.04,.04)
	return super.set_height_error(error)

func six_set_tempo(hitter:int,point:Vector3) -> int:
	if planned_pass() and team(hitter)==1:
		var route := Formation.attack_route(lineup_role(hitter),setter_zones[1])
		if attack_options.has(route): return attack_options[route]
		if hitter==feed_hitter: return feed_tempo
	return super.six_set_tempo(hitter,point)

func attack_route_allowed(setter:int,hitter:int) -> bool:
	if not super.attack_route_allowed(setter,hitter): return false
	if team(setter)!=1 or not planned_pass() or attack_options.is_empty(): return true
	var route := Formation.attack_route(lineup_role(hitter),setter_zones[1])
	return attack_options.has(route)

func cpu_set_apex(index:int,point:Vector3,pin:Vector3,pace:float,tempo:=-1) -> float:
	var apex := super.cpu_set_apex(index,point,pin,pace,tempo)
	return apex+lab_tempo_lift(tempo) if team(index)==1 and planned_pass() else apex

static func lab_tempo_lift(tempo:int) -> float:
	return .15 if tempo==1 else (.58 if tempo==2 else 0.)

static func set_peak_key(route:String,tempo:int) -> String:
	return "%s/%d"%[route,tempo]

static func clean_set_peaks(saved:Variant) -> Dictionary:
	var peaks := {}
	if not saved is Dictionary: return peaks
	for route:String in ROUTES:
		for tempo in 4:
			var key := set_peak_key(route,tempo)
			var peak:Variant=saved.get(key)
			if (peak is float or peak is int) and is_finite(float(peak)):
				peaks[key]=clampf(float(peak),MIN_SET_PEAK,MAX_SET_PEAK)
	return peaks

func pin_tempo(setter:int,hitter:int,point:Vector3,requested_tempo:int) -> int:
	if team(hitter)==1 and planned_pass() and requested_tempo in [0,1] and short_pin_feed(hitter,point):
		var runner := players[hitter]
		var toward := (attack_lane_for(hitter)-runner.position).slide(Vector3.UP)
		if runner.position.y<=PLAYER_GROUND_Y+.12 and toward.z>=.65 and toward.length()<=2.35 and runner.basis.z.dot(toward.normalized())>=.30:
			set_decision="short pin · hitter ready"
			return requested_tempo
		set_decision="short pin · hitter needs approach time"
		return 2
	return super.pin_tempo(setter,hitter,point,requested_tempo)

func requested_set_peak(setter:int,hitter:int,tempo:int,point:Vector3,pin:Vector3) -> float:
	if team(setter)!=1 or not planned_pass(): return INF
	var route := Formation.attack_route(lineup_role(hitter),setter_zones[1])
	var peak:float=set_peaks.get(set_peak_key(route,tempo),INF)
	if tempo not in [0,1] or not short_pin_feed(hitter,point): return peak
	var reference := preview_set(route,tempo,setter_zones[1],peak)
	var span := (pin-point).slide(Vector3.UP).length()
	var reference_span:float=Vector3(reference.motion).slide(Vector3.UP).length()*float(reference.duration)
	var ratio := clampf(span/maxf(.25,reference_span),0.,1.)
	var lift:float=reference.apex-maxf(reference.release.y,reference.contact)
	# A shorter trip uses less of the reference arc's vertical clearance.
	var driver := attackers[1]
	var reach:float=driver.set_contact_height()
	var apex := maxf(point.y+.18,maxf(point.y,minf(reach,reference.contact))+lift*ratio*ratio)
	var runner := players[hitter]
	var rise:float=driver.jump.flight_duration(runner.stamina.jump_height(driver.jump.max_height-.2032),true)*.41
	var gap := (pin-runner.position).slide(Vector3.UP).length()
	var minimum_time := .21+rise+maxf(0.,gap-SHORT_PIN_RUNWAY)/6.2+(.08 if tempo==1 else 0.)
	return Attack.apex_for_contact_time(point.y,apex,reach,minimum_time)

func preview_set(route:String,tempo:int,rotation:int,custom_peak:=INF) -> Dictionary:
	var role := role_for_route(route,rotation)
	if role<0 or tempo<0: return {}
	if route=="pipe": tempo=1
	var hitter := first_on(1)+lineup_roles[1].find(role)
	var pin := attack_lane_for(hitter,rotation)
	var profile := roster.profile(1,role)
	var jump_height := Player.Profile.trained_jump_inches(profile,"Attack jump")*.0254
	var standing := maxf(1.75,Player.Profile.attack_standing_reach(profile)-.14)
	var extra := maxf(0.,standing+jump_height*Jump.COURT_VERTICAL_SCALE-3.78)
	var reach := Attack.set_contact_band(standing+jump_height*.91+.40*extra,extra)
	# A clean overhead release and a hitter staged for the approach.
	var release := Vector3(SETTER_BASE.x,2.55,SETTER_BASE.z)
	if route=="middle" and tempo<2: pin=setter_relative_quick(release,false)
	var apex := six_set_apex(release.y,reach,tempo)+lab_tempo_lift(tempo)
	if absf(pin.x)>2.5:
		const HIGH_PIN_RUNWAY := 2.75
		var budget := high_pin_flight_budget(pin.x,HIGH_PIN_RUNWAY,0.)
		if role==3 and Formation.zone(role,rotation) in [1,5,6]:
			pin.z=clampf(pin.z,Net.NET_Z-2.48,Net.NET_Z-1.88)
			apex=maxf(apex,maxf(reach+1.65+.65*smoothstep(3.60,4.07,reach),release.y+1.45))
		if tempo in [0,1]:
			var rise:float=attackers[1].jump.flight_duration(jump_height,true)*.46
			budget=fast_pin_flight_budget(2.28,rise,tempo)
		elif tempo==2:
			budget+=.12
		apex=Attack.apex_for_contact_time(release.y,apex,reach,budget)
	if is_finite(custom_peak): apex=maxf(release.y+.18,custom_peak)
	var contact := minf(reach,maxf(2.62,apex-.22))
	var motion:Vector3=attackers[1].set_toward_pin(release,pin,apex,contact)
	var duration := Attack.set_flight_time(release.y,apex,reach)
	return {"release":release,"motion":motion,"apex":apex,"duration":duration,"contact":contact}

func prepare_fast_pin(hitter:int) -> bool:
	if team(hitter)==1 and planned_pass():
		if hitter!=feed_hitter or feed_tempo>1: return false
		return short_pin_feed(hitter,projected_pin_release(1)) or super.prepare_fast_pin(hitter)
	return super.prepare_fast_pin(hitter)

func middle_set_lane(side:int,meet:Vector3) -> Vector3:
	if planned_middle_tempo(side) not in [0,1] and not (side==1 and (phase==Phase.READY or flight_kind=="serve") and feed_hitter==front_middle(side)):
		return super.middle_set_lane(side,meet)
	var anchor_x := pass_target.x if flight_number<=feed_number else meet.x
	if flight_kind=="pass" and transition_possession[side] and not scripted_pass():
		# The hand cue and release may straddle center. Keep the approach on the same side.
		anchor_x=frames[side].to_local(path_point(arrival(hand_contact_height(1)))).x
	var across := -1. if anchor_x>0. else 1.
	return Vector3(clampf(meet.x+across*2.15,-2.75,2.75),.065,clampf(meet.z+.60,2.75,3.24))

func assign_emergency_setter() -> void:
	if scripted_pass() and feed_hitter==front_middle(1) and feed_tempo in [0,1] and pass_target.z>=Net.NET_Z-MIDDLE_SET_DEPTH and elapsed<flight_end()-.42:
		return
	super.assign_emergency_setter()
func middle_in_setter_lane(setter:int,opportunities:Array[Vector2]) -> int:
	# The scripted middle rep gives the runner a lane away from the setter's chase.
	if team(setter)==1 and scripted_pass() and feed_hitter==front_middle(1) and feed_tempo in [0,1]:
		return -1
	return super.middle_in_setter_lane(setter,opportunities)

func planned_middle_tempo(side:int) -> int:
	if side==1 and planned_pass() and feed_hitter==front_middle(side):
		return feed_tempo
	return -1

func planned_middle_peak(side:int,tempo:int) -> float:
	if side==1 and planned_pass() and feed_hitter==front_middle(side):
		return set_peaks.get(set_peak_key("middle",tempo),INF)
	return INF

func prepare_middle_quick(side:int,delta:float) -> void:
	if planned_pass() and side==1 and feed_hitter==front_middle(side):
		if feed_tempo>=1:
			var cue := next_touch_cue if is_finite(next_touch_cue) else arrival(hand_contact_height(2))
			stage_grounded_middle(feed_hitter,delta,frames[side].to_local(path_point(cue)))
			return
	super.prepare_middle_quick(side,delta)

func hitter_for_set(setter:int,allow_quick:bool=true) -> int:
	if active_identities.get(setter,-1)==6:
		var outlet:=super.hitter_for_set(setter,allow_quick)
		if outlet>=0 and team(setter)==1 and planned_pass():
			var route:=Formation.attack_route(lineup_role(outlet),setter_zones[1])
			feed_hitter=outlet
			feed_tempo=attack_options.get(route,2)
		return outlet
	if team(setter)==1 and planned_pass(): return feed_hitter
	return super.hitter_for_set(setter,allow_quick)

func scenario_set_choice(setter:int,hitter:int) -> Dictionary:
	if team(setter)!=1 or not planned_pass() or attack_options.is_empty(): return {}
	var candidates := {}
	for route:String in ROUTES:
		var slot:int=lineup_roles[1].find(role_for_route(route,setter_zones[1]))
		if slot<0: continue
		var jersey_index := first_on(1)+slot
		var choice := {"jersey":players[jersey_index].get_meta("school_jersey_number",jersey_index)}
		if not attack_options.has(route): choice.reason="Disabled in Attack options"
		elif jersey_index==hitter: choice.reason="Selected · requested tempo %d"%attack_options[route]
		else: choice.reason="Enabled · requested tempo %d"%attack_options[route]
		candidates[route]=choice
	var reason := "Only enabled route" if attack_options.size()==1 else "Drawn from the enabled routes"
	if hitter<0: reason="No enabled route was playable"
	elif hitter!=feed_hitter or active_identities.get(setter,-1)==6: reason="Used an enabled route reachable on second contact"
	return {"reason":reason,"candidates":candidates}

func forecast_set_hitter(setter:int,point:Vector3) -> int:
	if planned_pass() and team(setter)==1 and active_identities.get(setter,-1)!=6: return feed_hitter
	return super.forecast_set_hitter(setter,point)

func choose_at_set_contact(setter:int,point:Vector3,pins_only:=false) -> void:
	if active_identities.get(setter,-1)==6:
		super.choose_at_set_contact(setter,point,pins_only)
		return
	if planned_pass() and team(setter)==1:
		rally_hitter=feed_hitter
		return
	super.choose_at_set_contact(setter,point,pins_only)

func select_receiver() -> void:
	super.select_receiver()
	if planned_pass():
		cpu_dump=false
		cpu_fake_dump=false

func start_second_ball_spike(index:int,require_open_lane:=false) -> bool:
	if planned_pass(): return false
	return super.start_second_ball_spike(index,require_open_lane)

static func role_for_route(route:String,rotation:int) -> int:
	for role in range(1,6):
		if Formation.attack_route(role,rotation)==route: return role
	return -1

func start_attack_plan(defense:int,offense:int,choices:Dictionary,in_system:bool,repeat_feed:=false) -> bool:
	var enabled:Dictionary={}
	for route:String in ROUTES:
		var value:int=choices.get(route,-1)
		if value>=0 and value<=3: enabled[route]=value
	if enabled.is_empty(): return false
	var route:String=enabled.keys().pick_random()
	start_feed(defense,offense,role_for_route(route,offense),in_system,enabled[route],enabled,repeat_feed)
	return true

func start_feed(defense:int,offense:int,role:int,in_system:bool,tempo:int=2,choices:Dictionary={},repeat_feed:=false) -> void:
	attack_options=choices.duplicate()
	planned_flight=-1
	released_route=""
	released_tempo=-1
	feed_tempo=clampi(tempo,0,3)
	situation="%d/%d/%d/%d"%[defense,offense,role,int(in_system)]
	feed_number=-1
	cpu_serve_override=1
	if not repeat_feed: reset_match()
	court_velocities.clear()
	movement_times.clear()
	service_team=0
	setter_zones.assign([defense,offense])
	begin_point()
	if not repeat_feed:
		for side in middle_stamina:
			for pool in side.values(): pool.restore_full()
		for actor in players: actor.stamina.restore_full()
	feed_hitter=first_on(1)+lineup_roles[1].find(role)
	pass_target=scenario_pass_target(in_system,repeat_feed)
	pass_apex=scenario_pass_apex(in_system) if repeat_feed else INF
	feed_number=flight_number+2
	serve.test_speed_mps=0.
	serve.tape_clearance=1.
	for i in slots_for(1):
		if active_identities.get(i,-1)==6:
			var target:=frames[0].to_local(players[i].global_position)
			serve.aim(Vector3(clampf(target.x,-3.7,3.7),Flight.FLOOR,clampf(target.z+1.4,9.2,12.4)))
			break
	var roster:=[]
	for i in players.size():
		var actor:=players[i]
		roster.append({"team":team(i),"slot":i,"jersey":actor.get_meta("school_jersey_number",-1),"role":lineup_role(i),"libero":active_identities.get(i,-1)==6,"blocking":actor.attributes.Blocking})
	trace.write("scenario_roster",match_clock,{"players":roster},true)
	start_serve()
	replay.record(self)

func scenario_pass_target(in_system: bool, repeat_feed: bool) -> Vector3:
	if not repeat_feed:
		return SETTER_BASE if in_system else Vector3(-.8,PLAYER_GROUND_Y,.25)
	var depth := pass_random.randf_range(2.70,3.35) if in_system else pass_random.randf_range(-.55,.70)
	var pin := CourtDimensions.HALF_WIDTH-.75
	return Vector3(pass_random.randf_range(-pin,pin),PLAYER_GROUND_Y,depth)

func scenario_pass_apex(in_system: bool) -> float:
	return pass_random.randf_range(3.6,6.8) if in_system else pass_random.randf_range(4.1,8.5)

func award(side:int,reason:String) -> void:
	var scored := phase==Phase.LIVE
	super.award(side,reason)
	if scored: ContactTiming.drill_result(side==0)

func receive_contact(index:int,point:Vector3,motion:Vector3,technique:int,send_free_ball := false) -> void:
	var setting_contact:=flight_kind=="pass"
	var opening:=team(index)==1 and planned_pass()
	if flight_kind=="serve" and flight_number+1==feed_number and team(index)==1:
		var target_height := minf(2.70,pass_apex-.42) if is_finite(pass_apex) and feed_hitter==front_middle(1) and feed_tempo in [0,1] and pass_target.z>=Net.NET_Z-MIDDLE_SET_DEPTH else 1.94
		var target:=frames[1].to_global(Vector3(pass_target.x,target_height,pass_target.z))
		if is_finite(pass_apex):
			motion=Flight.target_velocity(point,{"position":Vector2(target.x,target.z),"fit":"height","height":pass_apex,"end_y":target.y},0.)
		else:
			var setter:=choose_setter(1,index)
			var distance:=players[setter].global_position.slide(Vector3.UP).distance_to(target.slide(Vector3.UP))
			var seconds:=clampf(.85+distance/3.,1.65,2.65)
			motion=(target-point)/seconds+Vector3.UP*(.5*Flight.GRAVITY*seconds)
	super.receive_contact(index,point,motion,technique,send_free_ball)
	if setting_contact and flight_kind=="set" and expected_hitter>=0:
		released_route=attack_route_for(expected_hitter)
		released_tempo=actual_tempo
		if opening:
			var requested: int=attack_options.get(released_route,feed_tempo)
			if actual_tempo==requested: set_decision+=" · lab selection"
			else: set_decision+=" · requested %d"%requested
		set_decision+=" · %.2f s to hitter"%attackers[1].pin_arrival
