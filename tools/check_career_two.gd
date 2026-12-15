extends "res://tools/check_second_spike.gd"

# Three career passes from the 16:37 session. Ball start, velocity, setter,
# elapsed pass time when approach queued, X hold, swing aim and passer.
const PLAYS:=[
	[Vector3(-4.07719,2.79961,-1.25852),Vector3(.454054,8.167497,1.987717),Vector3(-2.9255,.04,2.63595),.25,58,Vector3(3.803,.065,9.076),3],
	[Vector3(.943403,1.243257,-.640127),Vector3(1.488223,10.155653,1.481231),Vector3(2.55989,.04,1.89134),23./60.,65,Vector3(3.966,.065,8.434),1],
	[Vector3(-4.160825,.26359,.749076),Vector3(2.961335,8.764881,1.645792),Vector3(-1.9072,.04,2.95279),10./60.,49,Vector3(5.334,.065,9.672),1]
]
func run():
	if OS.get_environment("PIPE_QA")!="isolated":
		quit(2)
		return
	seed(1234)
	root.get_node("CareerSession").play_season_match()
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var g=page.game
	var pad=g.manual
	var count:=0
	for rate in [30,60,120]:
		for p in PLAYS:
			g.between_sets=false
			g.service_team=1
			g.setter_zones[0]=2
			g.begin_point()
			g.phase=g.Phase.LIVE
			g.serve_pending=false
			g.human.position=p[2]
			g.human.stamina.restore_full()
			var f=g.frames[0]
			g.launch(f.to_global(p[0]),f.global_basis*p[1],"pass",p[6])
			g.possession_team=0
			g.receiving_team=0
			g.touches=1
			g.rally_setter=0
			g.cpu_choice=0
			g.elapsed=p[3]-1./rate
			var rb=pad.Xbox.physical(JOY_BUTTON_RIGHT_SHOULDER)
			var x=pad.Xbox.physical(JOY_BUTTON_X)
			call_play(g,rb)
			call_play(g,x)
			var driver=g.attackers[0]
			var error:=INF
			for i in rate*3:
				if i==roundi(p[4]*rate/60.):
					call_play(g,x,false)
					error=pad.spike_error
				g.tick_match_step(1./rate,page.ground,false)
				pad.aim=p[5]
				if g.flight_kind!="pass" or g.phase==g.Phase.DEAD:break
			var landed:Vector3=f.to_local(g.path_point(g.flight_end()))
			var ok:bool=g.flight_kind=="spike" and g.last_player==0 and g.net_hit.is_empty() and not driver.strike_sample.is_empty() and g.velocity.length()>15. and landed.z>g.Net.NET_Z and g.CourtDimensions.contains(landed) and is_finite(error)
			print("CASE ",rate," ",ok," ",g.flight_kind," ",driver.rally_set_target," release=",snappedf(error,.001)," lands=",landed," speed=",roundi(g.velocity.length()*3.6))
			if ok:count+=1
	print("CASE passed ",count)
	quit(int(count!=PLAYS.size()*3))
