extends RefCounted

const PRESS := .25
const RELEASE := .16
const NET_RANGE := 1.75

var latched := false
var trigger_down := false
var pressed_on_ground := false

func ground(near_net:bool,trigger:float) -> bool:
	if not near_net: latched=false
	if trigger<=RELEASE:
		release_trigger()
	elif trigger>PRESS and not trigger_down:
		trigger_down=true
		pressed_on_ground=near_net
		if near_net: latched=not latched
	return latched

func air_left_reach(trigger:float) -> float:
	if trigger<=RELEASE:
		release_trigger()
	elif trigger>PRESS:
		trigger_down=true
	# A trigger press used for the ground stance belongs to that action.
	return 0. if pressed_on_ground else trigger

func release_trigger() -> void:
	trigger_down=false
	pressed_on_ground=false

func reset() -> void:
	latched=false
	release_trigger()
