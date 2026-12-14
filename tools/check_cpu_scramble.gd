extends "res://tools/check_career_pin_swings.gd"
func run() -> void:
	var page=await load_career_match()
	var g=page.game
	var dives:=0
	var saved:=0
	var hits:=0
	var runs:=0
	var playable:=0
	var elite:="--elite" in OS.get_cmdline_user_args()
	var varied:="--varied" in OS.get_cmdline_user_args()
	var count:=120 if varied else 30
	for r in count:
		seed((2800 if varied else 200)+r)
		g.service_team=1
		g.begin_point()
		g.phase=g.Phase.LIVE
		var i=2
		var actor=g.players[i]
		if elite:
			for skill in load("res://scripts/player_profile.gd").RATINGS:
				actor.attributes[skill]=99
		var start=Vector3(0.,.04,-3.6)
		g.finish_mapped_receive_pose()
		g.platforms[i].reset()
		g.recoveries.clear()
		g.court_velocities.clear()
		g.cpu_reception.next_check=0.
		if varied:
			actor.stamina.recover(100.)
			actor.reset_ready_idle()
			actor.animator.advance(.2)
		actor.position=start
		actor.basis=Basis.IDENTITY.scaled(actor.basis.get_scale().abs())
		var time=randf_range(.42,.72) if varied else [.42,.56,.72][r%3]
		var distance=1.3+floor((r%30)/6.)*.5
		var angle=randf_range(-1.35,1.35) if varied else [0.,.72,-.72,1.3,-1.3][(r/3)%5]
		var target=start+Vector3(sin(angle)*distance,.105,cos(angle)*distance)
		var source=Vector3(0.,3.25,4.8)
		g.launch(source,(target-source)/time+Vector3.UP*4.905*time,"spike",g.first_on(1))
		g.receiving_team=0
		g.cpu_choice=i
		g.cpu_technique=0
		g.blocks.clear()
		var dive=false
		var kind=""
		var run=0.
		for tick in 65:
			g.animated.fill(false)
			g.match_clock+=1./60.
			var prev=g.elapsed
			g.elapsed+=1./60.
			g.ball.global_position=g.path_point(g.elapsed)
			g.tick_receive(1./60.,prev)
			if g.mapped_dive_active(i) or g.platforms[i].low_save.active: dive=true
			if not dive: run=start.distance_to(actor.position)
			if not g.cpu_reception.motion.is_empty(): kind=g.cpu_reception.motion.kind
			if g.flight_kind!="spike" or g.elapsed>=g.flight_end(): break
		var ok=g.flight_kind=="pass"
		if dive: dives+=1
		if dive and ok: saved+=1
		if ok: hits+=1
		if dive and ok:
			if run>.45: runs+=1
			var next=g.path_point(g.arrival(1.9))
			if next.y>1.8 and absf(next.x)<5. and next.z<4. and next.z> -5.: playable+=1
		print("CASE ",r," ",kind," dive ",dive," run ",snapped(run,.01)," ",g.flight_kind)
	print("TOTAL dive ",dives," saved ",saved," passes ",hits," runs ",runs," playable ",playable)
	if varied:
		quit(0 if elite and hits>=95 and playable==saved else 1)
	elif elite:
		quit(0 if hits>=27 and saved*10>=dives*9 and playable==saved and runs>=1 else 1)
	else:
		quit(0 if saved>=8 and runs>=1 and playable>=8 and hits>=13 else 1)
