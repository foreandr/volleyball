extends RefCounted
## Match grades, personal records and the rewards they grant.

static func milestones_crossed(before:int,after:int) -> Array[int]:
	var result:Array[int]=[]
	var count:=1
	while count<=after and count>0:
		if count>before: result.append(count)
		count=count<<1
	return result

static func milestone_reward(count:int,scale_:float=1.) -> int:
	return roundi((2.+3.*log(float(count))/log(2.))*scale_)
const LeaderStats := {"kills":"Kills","attack_attempts":"Attack attempts","digs":"Digs","blocks":"Point blocks","aces":"Service aces","assists":"Assists","perfect_pass":"Perfect passes","block_touch":"Block touches"}
const Accolades := {
	"kills":"Kills","line":"Line kills","cross":"Crosscourt kills","seam":"Kills into six",
	"recycles":"Recycled attacks","bounce":"Bounces","wipe":"Block-outs","back_right_kill":"Back-row right kills","right_kill":"Right-side kills","left_kill":"Left-side kills","middle_kill":"Middle kills","pipe_kill":"Pipe kills",
	"blocks":"Point blocks","block_touch":"Block touches","slowdown":"Block slowdowns","triple":"Triple point blocks",
	"aces":"Aces","spin_ace":"Spin aces","float_ace":"Float aces","serves_in":"Serves in","perfect_spin":"Perfect spin serves",
	"in_system_pass":"Great passes","passes":"Passes","perfect_pass":"Perfect passes","perfect_hands":"Perfect hand passes",
	"perfect_spin_receive":"Perfect fast-spin receptions","digs":"Digs","perfect_dig":"Perfect digs",
	"sets":"Sets","assists":"Assists","wins":"Match wins","great_grade":"Excellent teammate grades",
	"played":"Played matches","simmed":"Simulated matches","starts":"Starts","beach_wins":"Beach wins",
	"mvp":"MVP awards","all_star":"All-star selections","worlds":"World titles",
	"practice_targets":"Practice targets","cover":"Block covers",
	"second_kill":"Second-ball kills","roll_kill":"Roll-shot kills","tip_kill":"Tip kills",
	"kong_block":"Kong blocks","pass_assists":"Passes to assist","forced_attack_error":"Forced attack errors",
}

# Personal records unlock once per scope. Thresholds double from the first listed count.
const PerformanceThresholds := {"kills":2,"aces":2,"blocks":2,"digs":2,"assists":4,"passes":4,
	"perfect_pass":2,"in_system_pass":4,"block_touch":4,"serves_in":4,"sets":8,"line":2,"cross":2,
	"perfect_dig":2,"pass_assists":2,"forced_attack_error":2,"cover":2,
	"second_kill":2,"bounce":2,"wipe":2,"slowdown":2,"spin_ace":2,"float_ace":2,
	"tip_kill":2,"roll_kill":2,"pipe_kill":2,"left_kill":2,"right_kill":2,"middle_kill":2,
	"perfect_spin_receive":2,"perfect_hands":2,"perfect_spin":2,"back_right_kill":2}
const ExtraStatNames := {"pass_assists":"Passes to assist","forced_attack_error":"Forced attack errors"}

static func performance_awards(player:Dictionary,stats:Dictionary,scope:String,scale_:float,set_number:=0) -> Array:
	var awards: Array=[]
	var records: Dictionary=player.get_or_add("performance_records",{}).get_or_add(scope,{})
	for key:String in PerformanceThresholds:
		var count:=int(stats.get(key,0))
		var best:=int(records.get(key,0))
		if count<=best: continue
		records[key]=count
		var floor_:int=PerformanceThresholds[key]*(2 if scope=="Match" else 1)
		for threshold in milestones_crossed(best,count):
			if threshold<floor_: continue
			awards.append({"label":Accolades.get(key,ExtraStatNames.get(key,key)),"count":threshold,"scope":scope,
				"set_number":set_number,"vp":milestone_reward(threshold,scale_)})
	return awards

# Unlike personal bests, these goals can be earned again each set.
const SET_GOALS := {"second_kill":2,"digs":3,"aces":2,"blocks":2,"assists":6,"kills":5,"in_system_pass":4,"cover":2}

static func set_goals(stats:Dictionary,number:int,scale_:float) -> Array:
	var rewards:=[]
	for key in SET_GOALS:
		var target:int=SET_GOALS[key]
		if int(stats.get(key,0))>=target:
			rewards.append({"scope":"Set goal","set_number":number,"label":Accolades[key],"count":target,"vp":roundi(12.*scale_)})
	return rewards

static func achievement_title(item:Dictionary) -> String:
	var scope:=str(item.get("scope","Career"))
	if scope in ["Set","Set goal"]: scope+=" %d"%int(item.set_number)
	return "%s  ·  %d %s"%[scope,int(item.count),str(item.label).to_lower()]

const MATCH_START_GRADE := .50
const GRADE_STEPS:=["F","D−","D","D+","C−","C","C+","B−","B","B+","A−","A","A+"]
const GRADE_CUTOFFS:=[0.,30.,35.,40.,45.,50.,55.,60.,65.,70.,75.,85.,95.,100.]

static func grade_rank(points:float) -> int:
	var rank:=0
	while rank+1<GRADE_STEPS.size() and points>=GRADE_CUTOFFS[rank+1]: rank+=1
	return rank

static func grade_letter(points:float) -> String:
	return GRADE_STEPS[grade_rank(points)]

const GRADE_WEIGHTS := {
	"set_single":.20,"set_open":.35,"set_rescue":.25,
	"set_off_target":-.45,"set_stuffed":-.85,"set_unreachable":-1.25,
	"kills":2., "blocks":2., "bounce":1., "kong_block":1., "aces":2., "digs":1., "perfect_pass":1., "assists":1.,
	"errors":-4.5, "missed_assignments":-3., "excess_calls":-1.5, "serves_in":.35, "attacks_in":.5,
	"pass_assists":1., "cover":.75, "fast_dig":.5, "set_block":.4, "set_win":1., "set_loss":.25,
	"forced_attack_error":1., "cover_attempt":.3, "in_system_pass":.75, "block_touch":.5,
	"slowdown":.5, "triple_close":1., "middle_help":.55, "tip_kill":.5, "roll_kill":.5, "second_kill":.5,
	"nearby_drops":-1.5, "beaten_block":-1.5, "aced_against":-3., "shank":-1.5
}

static func teammate_grade(stats: Dictionary) -> float:
	if stats.has("live_grade"): return float(stats.live_grade)
	var weight := -float(clampi(int(stats.get("wipe",0)),0,int(stats.get("kills",0))))
	for key in stats:
		if GRADE_WEIGHTS.has(key): weight+=float(GRADE_WEIGHTS[key])*float(stats[key])
	return clampf(MATCH_START_GRADE+.022*weight,.05,1.)

static func count_graded_event(stats:Dictionary,event:String,block_out_kill:=false) -> void:
	var weight:float=1. if event=="kills" and block_out_kill else GRADE_WEIGHTS.get(event,0.)
	if weight!=0.:
		stats.live_grade=clampf(teammate_grade(stats)+.022*weight,.05,1.)
	stats[event]=int(stats.get(event,0))+1
