extends RefCounted

const DIVE_COST := 28.0
const SPRINT_DRAIN := 25.0 / 3.0
const RECOVERY_DELAY := 0.7

var action := ""
var action_cost := 0.0
var action_linger := 0.0
var rating := 65.0
var endurance := 65.0
var rested_capacity := 350.0
var spent_total := 0.0
var value := 350.0
var delay := 0.0
var unlimited := false
var exhausted := false

func capacity() -> float:
	return capacity_for_rating(rating)

static func capacity_for_rating(skill:float) -> float:
	return 25.+5.*clampf(skill,0.,137.)

func fraction() -> float:
	return clampf(value/capacity(),0.,1.)

func set_ratings(pool: float, recovery: float) -> void:
	var previous := capacity()
	rating=clampf(pool,0.,137.)
	endurance=clampf(recovery,0.,137.)
	rested_capacity=clampf(rested_capacity/previous,0.,1.)*capacity()
	value=clampf(value/previous*capacity(),0.,rested_capacity)
	exhausted=value<=0.

var match_capacity_fraction:=1.

func enter_match(percent:float) -> void:
	match_capacity_fraction=clampf(percent*.01,0.,1.)
	restore_full()

func restore_full() -> void:
	rested_capacity = capacity()*match_capacity_fraction
	value = rested_capacity
	spent_total = 0.
	delay = 0.
	action = ""
	action_cost = 0.
	action_linger = 0.
	exhausted = false

func effectiveness() -> float:
	return lerpf(.75,1.,fraction())

# Heights use the same metres as the athlete's trained vertical stat.
func jump_effectiveness(rested_height:float) -> float:
	if rested_height<=0.: return 1.
	var minimum:=minf(rested_height,.0254*25.)
	return lerpf(maxf(.75,minimum/rested_height),1.,fraction())

func jump_height(rested_height:float) -> float:
	return rested_height*jump_effectiveness(rested_height)

func can_sprint() -> bool:
	return not exhausted and value>0.

func spend(amount: float, cause := "") -> void:
	if unlimited: return
	var used := clampf(amount,0.,value)
	if used<=0.: return
	if cause!="":
		if cause!=action or action_linger<=0.: action_cost=0.
		action=cause
		action_linger=.45
		action_cost+=used
	spent_total+=used
	rested_capacity=maxf(0.,rested_capacity-used*.20)
	value-=used
	delay = RECOVERY_DELAY
	if value<=0.: exhausted=true

func recover(delta: float, boost := 1.) -> void:
	action_linger=maxf(0.,action_linger-delta)
	if action_linger==0.:
		action=""
		action_cost=0.
	var rest := maxf(0.0,delta-delay)
	delay = maxf(0.0,delay-delta)
	var recovery := lerpf(1.,10.,endurance/100.)*boost
	rested_capacity=minf(capacity()*match_capacity_fraction,rested_capacity+rest*.02*recovery)
	value=minf(rested_capacity,value+rest*recovery)
	if value>=capacity()*.05: exhausted=false
