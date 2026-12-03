extends RefCounted

const Ring = preload("res://scripts/tryout_player_ring.gd")
const Setting = preload("res://scripts/indoor_practice.gd")
const Accuracy = preload("res://scripts/reception_accuracy.gd")

static func window(offset: float, early: float, late: float, green_early: float, green_late: float, released: bool) -> Dictionary:
	var low := early-.025
	var high := late+.025
	var grade := ""
	if released:
		if offset>=green_early and offset<=green_late: grade="Perfect"
		elif offset>=green_early-.025 and offset<=green_late+.025: grade="Good"
		else: grade="Early" if offset<0. else "Late"
	return {
		"value":clampf(inverse_lerp(low,high,offset),0.,1.),
		"perfect":Vector2(inverse_lerp(low,high,green_early),inverse_lerp(low,high,green_late)),
		"contact":Vector2(inverse_lerp(low,high,early),inverse_lerp(low,high,late)),
		"released":released,
		"grade":grade,
	}

static func serve_label(serve) -> String:
	match serve.get_script().resource_path.get_file():
		"spin_serve.gd": return "Spin serve"
		"jump_float_serve.gd": return "Jump float"
		"standing_float_serve.gd": return "Standing float"
	return "Underhand serve"

static func attack_label(driver) -> String:
	match driver.rally_shot:
		"roll": return "Roll shot"
		"tip": return "Tip shot"
	match driver.shot_plan:
		"Roll shot", "Controlled touch": return "Roll shot"
		"Sharp crosscourt", "Sharp cut": return "Cut shot"
		"Deep crosscourt": return "Crosscourt spike"
		"Line", "High line", "Deep line", "C ball line": return "Line spike"
		"Wipe block": return "Block wipe"
		"High hands": return "High hands"
	return "Spike drive"

static func attack_meter(offset: float, released: bool) -> Dictionary:
	return window(offset,-.18,.18,-.055,.055,released)

static func receive_label(g, index: int, technique: int, free_ball := false) -> String:
	if free_ball: return "Free ball"
	if g.possession_team==g.team(index) and g.touches==1 and g.flight_kind=="pass":
		if g.cpu_dump and index==g.cpu_choice: return "Setter tip"
		return ["Bump set","Hand set","Jump set"][technique]
	return ("Forearm dig" if technique==0 else "Overhead dig") if g.defensive_ball() else ("Forearm pass" if technique==0 else "Overhead pass")

static func receive_meter(g, index: int, technique: int, offset: float, released: bool) -> Dictionary:
	var setting: bool=g.flight_kind=="pass" and g.touches==1 and g.possession_team==g.team(index)
	var skill: String=("Forearm" if technique==0 else "Hand")+(" defense" if g.defensive_ball() else " reception")
	var green := (Setting.BUMP_ON_TIME if technique==0 else Setting.ON_TIME) if setting else Accuracy.green_seconds(g.players[index].effective_rating(skill))
	return window(offset,-.21,.17,-green,green,released)

static func active(g) -> Dictionary:
	var views := {}
	if g.phase==g.Phase.READY and not g.warmup_control and is_instance_valid(g.serve):
		var index: int=g.server_index()
		var state: Dictionary=g.manual.timing() if g.manual and g.is_human(index) else {}
		if state.is_empty() and g.serve_pending:
			state=window(g.serve.swing_time-g.serve.contact_time(),-.28,.20,-.055,.055,false)
		state=state.duplicate()
		state["action"]=serve_label(g.serve)
		views[index]=state
	if g.phase!=g.Phase.LIVE: return views
	if g.manual and g.is_human(0) and g.manual.feedback_until<=g.match_clock:
		var state: Dictionary=g.manual.timing()
		if not state.is_empty():
			var action := ""
			match g.manual.context():
				"receive": action=receive_label(g,0,int(g.manual.reception.motion.get("kind","")=="overhead"))
				"set": action="Bump set" if g.manual.bump_set else ("Jump set" if g.manual.set_jump else "Hand set")
				"block": action="Block jump"
			if g.manual.free_ball: action="Free ball"
			if not action.is_empty():
				state=state.duplicate()
				state["action"]=action
				state["grade"]=""
				views[0]=state
	if g.flight_kind=="set" and g.expected_hitter>=0:
		var index: int=g.expected_hitter
		var driver: Node3D=g.attackers[g.team(index)]
		var offset: float=g.elapsed-driver.pin_arrival
		if driver.enabled and (offset>=-.60 or driver.jump.active):
			var state: Dictionary=g.manual.timing() if g.manual and g.is_human(index) else attack_meter(offset,false)
			state=state.duplicate()
			state["action"]=attack_label(driver)
			views[index]=state
	for index in g.blocks:
		var block=g.blocks[index]
		var offset: float=(block.age-block.START-block.AIR*.5)/block.tempo
		var state:=window(offset,-.24,.24,-.085,.085,false)
		state["action"]="Block jump"
		views[index]=state
	for receiver in [g.cpu_reception,g.backup_reception]:
		if receiver.motion.is_empty() or not is_instance_valid(receiver.mapper.player): continue
		var index: int=g.players.find(receiver.mapper.player)
		if index<0: continue
		var technique := int(receiver.motion.kind=="overhead")
		var state:=receive_meter(g,index,technique,g.elapsed-receiver.contact_at,false)
		state["action"]="Dive dig" if is_finite(receiver.cpu_dive_started) else receive_label(g,index,technique)
		views[index]=state
	var receiver: int=g.cpu_choice
	if receiver>=0 and not views.has(receiver) and not g.is_human(receiver) and is_finite(g.next_touch_cue) and g.elapsed>=g.next_touch_cue-.46:
		var state:=receive_meter(g,receiver,g.cpu_technique,g.elapsed-g.next_touch_cue,false)
		state["action"]=receive_label(g,receiver,g.cpu_technique)
		views[receiver]=state
	return views
