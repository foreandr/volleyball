extends "res://tools/check_career_pin_swings.gd"

const STEP:=1./60.

# The read must arrive on time, and match the ball the CPU actually sets.
func run() -> void:
	var page=await load_career_match("M1")
	var g=page.game
	root.get_node("StorySession").game_options=ConfigFile.new()
	g.external_point_reset=false
	g.set_spectator(false)
	var failed:=false
	var all_sets:=0
	var all_right:=0
	for iq in [0,40,80,100]:
		g.players[0].attributes["Volleyball IQ"]=iq
		var sets:=0
		var right:=0
		var early:=0.
		var routes:={}
		var misses:={}
		for trial in 60:
			seed(81000+trial)
			g.setter_zones.assign([[1,2,6][trial%3],1+trial%6])
			g.service_team=0
			g.begin_point()
			g.start_serve()
			var flight:int=g.flight_number
			var seen:=-1.
			var pick:=-1
			for tick in 900:
				g.tick_match(STEP,page.ground)
				if not g.set_read.is_empty() and g.flight_kind=="pass" and seen<0.:
					seen=g.match_clock
					pick=g.set_read.hitter
				if g.flight_number!=flight:
					flight=g.flight_number
					if g.team(g.last_player)==1 and g.flight_kind in ["set","dump"]:
						sets+=1
						var actual:int=g.expected_hitter if g.flight_kind=="set" else g.last_player
						var route:String=g.attack_route_for(actual) if g.flight_kind=="set" else "dump"
						routes[route]=routes.get(route,0)+1
						if seen>=0.:
							early+=g.match_clock-seen
							if pick==actual: right+=1
							else:
								var miss:String=str(g.attack_route_for(pick))+">"+route
								misses[miss]=misses.get(miss,0)+1
						else: misses["none>"+route]=misses.get("none>"+route,0)+1
						break
					if g.flight_kind!="serve" and g.flight_kind!="pass": break
				if g.phase==g.Phase.DEAD: break
		print("IQ ",iq," sets ",sets," read right ",right," early %.2f s"%(early/maxi(1,sets))," routes ",routes," misses ",misses)
		all_sets+=sets
		all_right+=right
		failed=failed or sets<30 or right<sets*.75
	print("ALL sets ",all_sets," read right ",all_right)
	failed=failed or all_right<all_sets*.9
	print("FAIL set read" if failed else "PASS set reads match the released ball")
	quit(int(failed))
