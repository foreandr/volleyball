extends "res://tools/check_career_pin_swings.gd"

# Isolate control after a clean, stationary CPU forearm contact. Supply the
# same ideal outgoing pass every time, then sample the actual match flight.
func run():
	var page=await load_career_match()
	var g=page.game
	g.spectator=true
	g.service_team=0
	g.begin_point()
	var i:int=g.first_on(1)+g.lineup_roles[1].find(1)
	var frame:Node3D=g.frames[1]
	var contact:=Vector3(0.,1.,-2.)
	var center:Vector3=g.SETTER_BASE
	center.y=2.2
	var lift:=sqrt(2.*9.81*4.)
	var duration:float=(lift+sqrt(lift*lift-2.*9.81*1.2))/9.81
	var ideal:Vector3=(center-contact)/duration+Vector3.UP*4.905*duration
	var failures:=0
	for skill in [60,85,100]:
		g.players[i].attributes["Forearm reception"]=skill
		var last_clean:=121
		for speed in [80,110,135]:
			var clean:=0
			var off:=0
			var over:=0
			for n in 120:
				g.players[i].stamina.value=g.players[i].stamina.capacity()
				g.phase=g.Phase.LIVE
				g.possession_team=0
				g.touches=0
				g.players[i].position=Vector3(0.,.04,-2.2)
				var velocity:=Vector3(0.,-.24,-1.).normalized()*float(speed)/3.6
				g.launch(frame.to_global(contact-velocity*.12),frame.global_basis*velocity,"serve",0,0.,-1,Vector3.ZERO,Vector3.ZERO,Vector3.INF,true)
				if absf(g.velocity.length()*3.6-speed)>.01: failures+=1
				g.elapsed=.12
				g.ball.global_position=frame.to_global(contact)
				g.platforms[i].touch_time=.12
				seed(2351+n)
				g.receive_contact(i,g.ball.global_position,frame.global_basis*ideal,0)
				if g.flight_kind=="free": over+=1
				elif g.flight_kind=="pass":
					var p:Vector3=frame.to_local(g.path_point(g.arrival(2.2)))
					if (p-center).slide(Vector3.UP).length()<=1.25: clean+=1
					if p.z<g.Net.NET_Z-3.: off+=1
				else: failures+=1
				if g.recoveries.has(i): g.end_recovery(i)
			if clean>=last_clean or clean==0 or over>6: failures+=1
			last_clean=clean
			print("PRESSURE ",g.players[i].effective_rating("Forearm reception")," ",speed," clean ",clean," deep ",off," over ",over)
	print("Failures ",failures)
	quit(int(failures>0))
