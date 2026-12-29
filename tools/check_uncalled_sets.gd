extends "res://tools/check_career_pin_swings.gd"

const STEP:=1./60.

# The controlled athlete never receives a CPU set without asking for that pass.
func run() -> void:
	var failed:=false
	for role in ["M1","M2","P1","Opposite"]:
		var page=await load_career_match(role)
		var g=page.game
		g.external_point_reset=false
		g.set_spectator(false)
		for calling in [false,true]:
			var human_sets:=0
			var uncalled:=0
			var requests:=0
			var sets:=0
			var stuck:=0
			for zone in range(1,7):
				for trial in 3:
					seed(9000+zone*100+trial)
					g.setter_zones.assign([zone,1+posmod(zone+trial,6)])
					g.service_team=1
					g.begin_point()
					g.start_serve()
					var flight:int=g.flight_number
					var done:=false
					for tick in 2400:
						g.tick_match(STEP,page.ground)
						if calling and not g.set_call_used:
							g.call_for_set()
							requests+=int(g.set_call_used)
						if g.flight_number!=flight:
							flight=g.flight_number
							if g.flight_kind=="set" and g.team(g.last_player)==0 and g.last_player!=0:
								sets+=1
								if g.expected_hitter==0:
									human_sets+=1
									uncalled+=int(not g.set_call_used)
						if g.phase in [g.Phase.DEAD,g.Phase.FINISHED]:
							done=true
							break
					stuck+=int(not done)
			print("CALLS ",role," calling ",calling," requests ",requests," team sets ",sets," to human ",human_sets," uncalled ",uncalled," unfinished ",stuck)
			failed=failed or uncalled>0 or sets==0 or (not calling and human_sets>0)
	print("FAIL uncalled sets" if failed else "PASS no uncalled sets")
	quit(int(failed))
