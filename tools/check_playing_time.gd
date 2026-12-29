extends SceneTree

# A struggling career athlete still plays, without starting over clearly better players.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var Season=load("res://scripts/career_season.gd")
	var world:={"players":{"user":{"role":"M1","form":12.,"profile":{}},"rival":{"role":"M1","form":55.,"profile":{}},"star":{"role":"M1","form":90.,"profile":{}}},"teams":{"t":{"roster":["user","rival"]}}}
	var gap:float=Season.selection(world.players.rival)-Season.selection(world.players.user)
	assert(gap>Season.COACH_PATIENCE)
	assert("user" in Season.lineup(world,"t"))
	world.teams.t.roster.append("star")
	assert(not "user" in Season.lineup(world,"t"))
	print("PASS playing time")
	quit()
