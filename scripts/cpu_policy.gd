extends RefCounted

const DIRECTORY := "user://iteration_lab"
const PATH := DIRECTORY+"/cpu-policy.json"
const DEMO_DIRECTORY := DIRECTORY+"/demo-matches"
const SCHEMA := 1
var table := {}
var matches := 0
var shot_history: Array = []
var training := false
var demo_recording := false
var demo_exploring := false
var demo_table := {}
var demo_pending := {}
var demo_matches := 0
var demo_shot_history: Array = []
var live_serves: Array[Dictionary] = [{},{}]
var decisions: Array[Dictionary] = [{},{}]
var applied: Array[Dictionary] = [{},{}]

func load_profile() -> void:
	var data := read_json(PATH)
	if data.is_empty(): data = read_json(PATH+".bak")
	if int(data.get("schema",0)) != SCHEMA: return
	var saved: Variant = data.get("tactics",{})
	if saved is Dictionary: table = saved
	matches = maxi(0,int(data.get("matches",0)))
	var history: Variant = data.get("shot_history",[])
	if history is Array: shot_history = history

static func read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null: return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary: return {}
	return json.data

func load_demo(team_size: int, spectator: bool) -> void:
	demo_table.clear()
	demo_pending.clear()
	demo_matches = 0
	demo_shot_history.clear()
	var directory := DEMO_DIRECTORY.path_join(str(team_size))
	if not DirAccess.dir_exists_absolute(directory): return
	var files := DirAccess.get_files_at(directory)
	files.sort()
	for file in files:
		if not file.ends_with(".json"): continue
		var data := read_json(directory.path_join(file))
		if int(data.get("schema",0)) != SCHEMA or not data.get("tactics") is Dictionary: continue
		for context in data.tactics:
			var options: Dictionary = demo_table.get_or_add(context,{})
			for option in data.tactics[context]:
				var sample: Array = data.tactics[context][option]
				var total: Array = options.get_or_add(option,[0.0,0.0])
				total[0] += float(sample[0])
				total[1] += float(sample[1])
		if bool(data.get("spectator",false)) == spectator and data.get("shot_history") is Array:
			demo_matches += 1
			demo_shot_history = data.shot_history

func save_demo(team_size: int, spectator: bool, reads: Array) -> Error:
	var file := "%d-%d-%d.json" % [int(Time.get_unix_time_from_system()*1000000),OS.get_process_id(),Time.get_ticks_usec()]
	var path := DEMO_DIRECTORY.path_join(str(team_size)).path_join(file)
	return write_json(path,{"schema":SCHEMA,"spectator":spectator,"tactics":demo_pending,"shot_history":encode_reads(reads)})

func choose(side: int, context: String, options: Array[int], fallback: int) -> int:
	if decisions[side].has(context): return int(decisions[side][context])
	var selected := fallback
	var samples: Dictionary = table.get(context,{})
	var demo_samples: Dictionary = demo_table.get(context,{})
	var best := 0.0
	for option in options:
		var result: Array = samples.get(str(option),[0,0])
		var demo_result: Array = demo_samples.get(str(option),[0,0])
		var count := float(result[0])+float(demo_result[0])
		if count < 12: continue
		var value := (float(result[1])+float(demo_result[1])+6.0)/(count+12.0)-0.50
		if option == fallback: value += 0.035
		if value > best:
			best = value
			selected = option
	var exploration := 0.18 if training else (0.08 if demo_exploring else 0.0)
	if exploration > 0.0 and randf() < exploration:
		selected = options[randi_range(0,options.size()-1)]
	decisions[side][context] = selected
	return selected

func choose_serve(side: int, athlete: Node = null) -> int:
	var context := "serve type"
	var history: Dictionary = table.get(context,{})
	var demonstrations: Dictionary = demo_table.get(context,{})
	var selected := 2
	var best := -INF
	for option in [2,3,1,0]:
		var prior: Vector2 = {0:Vector2(0.35,16),1:Vector2(0.47,8),2:Vector2(0.54,8),3:Vector2(0.52,8)}[option]
		var sample: Vector2 = live_serves[side].get(option,Vector2.ZERO)
		var past: Array = history.get(str(option),[0.0,0.0])
		var demo: Array = demonstrations.get(str(option),[0.0,0.0])
		var historical_count := float(past[0])+float(demo[0])
		var historical_weight := minf(historical_count,36.0)/maxf(historical_count,1.0)
		var count := sample.x+historical_count*historical_weight
		var wins := sample.y+(float(past[1])+float(demo[1]))*historical_weight
		if option == 0 and count < 24.0: continue
		var value := (wins+prior.x*prior.y)/(count+prior.y)
		# Explore competitive serves; experience narrows the uncertainty.
		if athlete and option!=0: value+=randf_range(-.12,.12)/sqrt(1.+count*.10)
		if athlete:
			var skill: float=athlete.effective_rating(["Underhand serve","Standing float","Jump float","Spin serve"][option])
			value+=(skill-50.)*.003
		if option == 0: value -= 0.045
		else: value += 0.14/sqrt(count+1.0)
		if value > best:
			best = value
			selected = option
	if training and randf() < 0.18:
		selected = randi_range(0,3)
	decisions[side][context] = selected
	return selected

var jump_serve_history: Dictionary = {}
var current_jump_serve: Dictionary = {}

func choose_jump_serve(identity: String, athlete: Node) -> Dictionary:
	var spin:float=athlete.effective_rating("Spin serve")
	var float_skill:float=athlete.effective_rating("Jump float")
	var power:float=.55*athlete.effective_rating("Arm swing")+.45*athlete.effective_rating("Strength")
	var reach:=clampf((float(athlete.height_cm)-185.)*.002,-.04,.06)
	var spin_prior:=.49+.065*smoothstep(60.,95.,minf(spin,power))+(spin-float_skill)*.005+(power-60.)*.002+reach
	var history:Dictionary=jump_serve_history.get_or_add(identity,{})
	var hybrid_float:float=athlete.effective_rating("Hybrid spin to float")
	var hybrid_spin:float=athlete.effective_rating("Hybrid float to spin")
	var technique:=best_serve_option(history,"technique",[spin_prior,.52,.50+(hybrid_float-float_skill)*.012,.48+(hybrid_spin-float_skill)*.012])
	var float_contact:=technique in [1,2]
	var flight:=3 if float_contact else best_serve_option(history,"flight",[.55,.50,.50])
	var spin_toss:=technique in [0,2]
	var preferred_hand:=int(posmod(hash(identity),3))
	var toss_priors:Array[float]=[.50,.50,.50]
	toss_priors[preferred_hand]+=.13
	var toss:=best_serve_option(history,"toss_%d"%flight,toss_priors)
	var distance_bias:=clampf((power-65.)*.002,-.07,.07)
	var long_toss:=best_serve_option(history,"toss_distance_%d"%flight,[.55-distance_bias,.53+distance_bias])==1
	var depth:=0
	if flight==3:
		# Let successful short serves earn more attempts without taking over.
		var preferred:=best_serve_option(history,"float_depth",[.57,.50+clampf((70.-power)*.002,-.04,.06)])
		depth=int(randf()<(.20 if preferred==1 else .10))
	current_jump_serve={"identity":identity,"technique":technique,"spin_toss":spin_toss,"flight":flight,"toss":toss,"long_toss":long_toss,"short":depth==1}
	return current_jump_serve

func best_serve_option(history: Dictionary, group: String, priors: Array[float]) -> int:
	var samples:Dictionary=history.get(group,{})
	var best:=-INF
	var selected:=0
	for option in priors.size():
		var result:Vector2=samples.get(option,Vector2.ZERO)
		var value:float=(result.y+4.*priors[option])/(result.x+4.)
		value+=randf_range(-.12,.12)/sqrt(1.+result.x*.2)+.07/sqrt(result.x+1.)
		if value>best:
			best=value
			selected=option
	return selected

func observe_jump_serve(reward: float) -> void:
	if current_jump_serve.is_empty(): return
	var choice:=current_jump_serve
	var history:Dictionary=jump_serve_history[choice.identity]
	record_serve_sample(history,"technique",choice.technique,reward)
	if choice.flight!=3: record_serve_sample(history,"flight",choice.flight,reward)
	record_serve_sample(history,"toss_%d"%choice.flight,choice.toss,reward)
	record_serve_sample(history,"toss_distance_%d"%choice.flight,int(choice.long_toss),reward)
	if choice.flight==3: record_serve_sample(history,"float_depth",int(choice.short),reward)
	current_jump_serve={}

func record_serve_sample(history: Dictionary, group: String, option: int, reward: float) -> void:
	var samples:Dictionary=history.get_or_add(group,{})
	var previous:Vector2=samples.get(option,Vector2.ZERO)
	samples[option]=previous*.97+Vector2(1.,reward)

func used(side: int, context: String) -> void:
	if (context == "serve type" or training or demo_recording) and decisions[side].has(context): applied[side][context] = decisions[side][context]

func begin_point() -> void:
	current_jump_serve={}
	for side in decisions.size():
		decisions[side].clear()
		applied[side].clear()

func finish_point(winner: int) -> void:
	if not training:
		for side in applied.size():
			if not applied[side].has("serve type"): continue
			var style: int = applied[side]["serve type"]
			var recent: Vector2 = live_serves[side].get(style,Vector2.ZERO)
			live_serves[side][style] = recent*0.97+Vector2(1.0,1.0 if side == winner else 0.0)
	if not training and not demo_recording: return
	var outcomes := table if training else demo_pending
	for side in applied.size():
		for context in applied[side]:
			var options: Dictionary = outcomes.get_or_add(context,{})
			var key := str(applied[side][context])
			var result: Array = options.get_or_add(key,[0.0,0.0])
			if float(result[0]) >= 600.0:
				result[0] = float(result[0])*0.97
				result[1] = float(result[1])*0.97
			result[0] += 1.0
			if side == winner: result[1] += 1.0

func save_match(reads: Array) -> Error:
	matches += 1
	shot_history = encode_reads(reads)
	return write_json(PATH,{"schema":SCHEMA,"matches":matches,"tactics":table,"shot_history":shot_history})

static func encode_reads(reads: Array) -> Array:
	var history := []
	for side in reads:
		var observations := {}
		for zone in side:
			var read: Vector2 = side[zone]
			observations[str(zone)] = [read.x,read.y]
		history.append(observations)
	return history

static func write_json(path: String, data: Dictionary) -> Error:
	var absolute := ProjectSettings.globalize_path(path)
	var directory := absolute.get_base_dir()
	var result := DirAccess.make_dir_recursive_absolute(directory)
	if result != OK: return result
	var temporary := absolute+".tmp"
	var backup := absolute+".bak"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file == null: return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data,"  "))
	file.flush()
	file.close()
	if FileAccess.file_exists(absolute):
		if FileAccess.file_exists(backup): DirAccess.remove_absolute(backup)
		result = DirAccess.rename_absolute(absolute,backup)
		if result != OK: return result
	result = DirAccess.rename_absolute(temporary,absolute)
	if result != OK and FileAccess.file_exists(backup): DirAccess.rename_absolute(backup,absolute)
	return result
