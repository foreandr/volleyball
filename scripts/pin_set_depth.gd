extends RefCounted

const Profile = preload("res://scripts/player_profile.gd")
const Policy = preload("res://scripts/cpu_policy.gd")
const PATH := "user://iteration_lab/pin-set-depth.json"
const HISTORY := 18
const MAX_GROUPS := 64

var individuals := {}
var profiles := {}
var attempts := {}
var changed := 0

static func reach_key(player: Dictionary, diagonal: bool) -> String:
	return "%d/%d/%d/%d" % [roundi(Profile.spike_touch(player)/.40),
		roundi(float(player.get("Arm swing",65))/25.),
		roundi(float(player.get("Athleticism",65))/25.),int(diagonal)]

static func range_width(setting: float) -> float:
	return lerpf(.12,1.50,pow(clampf(setting/100.,0.,1.),1.5))

func load_reads() -> void:
	var data := Policy.read_json(PATH)
	if data.get("schema")==1 and data.get("profiles") is Dictionary:
		profiles=data.profiles

func flush() -> void:
	if changed<=0 or DisplayServer.get_name()=="headless": return
	if Policy.write_json(PATH,{"schema":1,"profiles":profiles})==OK: changed=0

func reset_players() -> void:
	individuals.clear()
	attempts.clear()

func remember(hitter: int, group: String, depth: float, outcome: float) -> void:
	var observation := [depth,clampf(outcome,0.,1.)]
	for records: Array in [individuals.get_or_add(hitter,[]),profiles.get_or_add(group,[])]:
		records.append(observation)
		if records.size()>HISTORY: records.pop_front()
	if profiles.size()>MAX_GROUPS: profiles.erase(profiles.keys().front())
	changed+=1
	if changed>=12: flush()

func suggest(hitter:int, group:String, lower:float, upper:float, skill:float) -> float:
	var seen: Array = individuals.get(hitter,[])
	var similar: Array = profiles.get(group,[])
	var trials: int = attempts.get(hitter,0)
	attempts[hitter]=trials+1
	var trust := clampf(skill/100.,0.,1.)
	var learning_threshold := roundi(lerpf(5.,2.,trust))
	if seen.is_empty() and similar.size()<learning_threshold: return 0.
	if trials>=learning_threshold and (trials<learning_threshold+3 or trials%5==4):
		return randf_range(lower,upper)
	var best := 0.
	var best_score := -INF
	for sample in 13:
		var candidate := lerpf(lower,upper,sample/12.)
		var total := .50
		var mass := 1.
		for source: Array in [similar,seen]:
			var weight := lerpf(.50,1.25,trust) if is_same(source,seen) else .42
			for result: Array in source:
				var nearby := maxf(0.,1.-absf(candidate-float(result[0]))/.22)
				total+=nearby*weight*float(result[1])
				mass+=nearby*weight
		var score := total/mass-absf(candidate)*.02
		if score>best_score:
			best_score=score
			best=candidate
	return clampf(best+randf_range(-.050,.050),lower,upper)
