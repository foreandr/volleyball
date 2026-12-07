extends RefCounted

const SPIN_SERVE = preload("res://scripts/spin_serve.gd")
const JUMP_FLOAT_SERVE = preload("res://scripts/jump_float_serve.gd")
const STANDING_FLOAT_SERVE = preload("res://scripts/standing_float_serve.gd")
const UNDERHAND_SERVE = preload("res://scripts/underhand_serve.gd")

const CAMP_ORDER := [SPIN_SERVE, JUMP_FLOAT_SERVE, STANDING_FLOAT_SERVE, UNDERHAND_SERVE]
const MATCH_ORDER := [UNDERHAND_SERVE, STANDING_FLOAT_SERVE, JUMP_FLOAT_SERVE, SPIN_SERVE]
const BY_NAME := {
	"Spin": SPIN_SERVE,
	"Jump Float": JUMP_FLOAT_SERVE,
	"Standing Float": STANDING_FLOAT_SERVE,
	"Underhand": UNDERHAND_SERVE,
}
