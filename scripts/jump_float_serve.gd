extends "res://scripts/spike_approach_serve.gd"

const FLOAT_TOSS := .62
const FLOAT_APPROACH := .67
const FLOAT_TAKEOFF := FLOAT_APPROACH+.74
const FLOAT_STRIKE := FLOAT_TAKEOFF+.31
const TOSS_CLEARANCE := .60

func _init() -> void:
	recover_jump_float_range = true

func toss_release_time() -> float:
	return FLOAT_TOSS

func approach_start_time() -> float:
	return FLOAT_APPROACH

func takeoff_time() -> float:
	return FLOAT_TAKEOFF

func contact_time() -> float:
	return FLOAT_STRIKE

func front_start_limit() -> float:
	return -7.12

func strike_spin_mode() -> int:
	return 3

func begin_serve_curve() -> void:
	super.begin_serve_curve()
	advance_serve_curve(planned_duration)

func toss_curve_height() -> float:
	var apex := maxf(toss_origin.y,preview_origin.y)+TOSS_CLEARANCE
	return pow(sqrt(apex-toss_origin.y)+sqrt(apex-preview_origin.y),2.)*.25
