extends SceneTree

const Block=preload("res://scripts/match_block.gd")
const Shots=preload("res://scripts/cpu_attack_shots.gd")
const Season=preload("res://scripts/career_season.gd")
const Awards=preload("res://scripts/career_performance.gd")
const Scout=preload("res://scripts/match_scouting.gd")

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var replay=load("res://scripts/match_replay.gd")
	var incoming:=Vector3.BACK*30.
	assert(is_equal_approx(Block.block_exit_velocity(Vector3.DOWN,incoming).length(),11.7))
	assert(is_equal_approx(Block.block_exit_velocity(Vector3.UP,incoming,100.).length(),2.7))
	var samples:Array[Dictionary]=[{"time":1.},{"time":2.,"point_over":true},{"time":3.,"point_over":true}]
	assert(replay.through_whistle(samples).size()==2 and samples.size()==3)
	var scout:=Scout.new()
	for i in 4: scout.record_serve("server",Vector3(2.,.145,10.),false)
	assert(scout.serve_read("server").y>0.)
	for role in ["P1","P2","M1","M2","Setter","Opposite"]:
		var count:=0
		for i in 100:
			if Season.role_handedness(role,i*.01)=="Left": count+=1
		assert(count==(50 if role in ["Setter","Opposite"] else (5 if role in ["M1","M2"] else 4)))
	var scale_:=Season.contract_scale({"contract":{"annual":100000}})
	assert(scale_>1. and Awards.set_goals({"second_kill":1},1,scale_).is_empty())
	assert(Awards.set_goals({"second_kill":2},1,scale_)[0].vp>12)
	var world:={"players":{},"teams":{}}
	for id in ["a","b"]:
		world.players[id]={"role":"Setter","team":id,"form":90. if id=="a" else 50.,"profile":{"name":id},"contract":{"annual":50 if id=="a" else 25,"years":1}}
		world.teams[id]={"name":id,"roster":[id],"tier":1,"payroll_budget":50 if id=="a" else 100}
	var summary:={}
	Season.trade_contracts(world,summary)
	assert(summary.trades.size()==1 and world.players.a.team=="b" and world.teams.a.roster==["b"])
	var origin:=Vector3(0.,3.5,3.)
	var time:=Shots.Flight.landing_time(origin,Vector3.BACK*10.,9.81)
	for x in [-1.,0.,1.]:
		var target:=Vector3(0.,0.,13.12) if x==0. else Vector3(x*(Shots.CourtDimensions.HALF_WIDTH+.12),0.,11.)
		target.y=origin.y
		assert(Shots.close_line_miss(origin,(target-origin)/time,9.81))
	assert(not Shots.close_line_miss(origin,Vector3.BACK*9.,9.81))
	print("PASS block pace, replay whistle, serve history, roster mix, contract goals, shot margins")
	quit()
