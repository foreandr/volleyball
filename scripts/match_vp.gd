extends RefCounted

const ACTIONS := [
	["kills","Attack kills",3],["errors","Contact errors",-3],["blocks","Point blocks",4],
	["block_touch","Block touches",1],["block_misses","Missed block assignments",-3],["aces","Aces",4],
	["assists","Assists",2],["excess_calls","Extra calls",-1],["digs","Digs",2],["perfect_pass","Perfect passes",2],
]

static func grade_multiplier(grade: float) -> float:
	if grade <= .50: return lerpf(.80,1.025,clampf(grade*2.,0.,1.))
	return lerpf(1.025,1.50,clampf((grade-.50)/.45,0.,1.))

static func breakdown(stats: Dictionary, grade: float, fans: int, sets: int, won: bool) -> Dictionary:
	var rows: Array[Dictionary]=[]
	var total := 16+clampi(sets-1,0,4)*6
	rows.append({"label":"Match played","change":total})
	# Keep individual rallies worthwhile without making long deuce sets a source of unlimited VP.
	var limit := 24+clampi(sets,1,5)*12
	var positives := 0
	for action in ACTIONS:
		var count := int(stats.get(action[0],0))
		if count<=0: continue
		var change: int=count*int(action[2])
		positives+=maxi(0,change)
		total+=change
		rows.append({"label":"%d  %s"%[count,action[1]],"change":change})
	if positives>limit:
		total-=positives-limit
		rows.append({"label":"Match action cap · %d"%limit,"change":limit-positives})
	if won:
		rows.append({"label":"Match win","change":6})
		total+=6
	if total<10:
		rows.append({"label":"Participation minimum","change":10-total})
		total=10
	var grade_factor := grade_multiplier(grade)
	var graded := roundi(total*grade_factor)
	rows.append({"label":"Teammate grade  %s  ·  ×%.2f"%[preload("res://scripts/career_season.gd").grade_letter(grade*100.),grade_factor],"change":graded-total})
	var crowd_factor := 1.+.10*clampf(fans/96.,0.,1.)
	var rewarded := roundi(graded*crowd_factor)
	rows.append({"label":"%d fans  ·  ×%.2f"%[fans,crowd_factor],"change":rewarded-graded})
	return {"rows":rows,"total":rewarded}
