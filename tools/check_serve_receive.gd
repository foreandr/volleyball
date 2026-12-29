extends "res://tools/check_career_pin_swings.gd"

const STEP:=1./60.

# Every rotation passes with both outsides and the libero, in legal order.
func run() -> void:
	var page=await load_career_match("M1")
	var g=page.game
	g.external_point_reset=false
	g.set_spectator(true)
	clear_saved_formations()
	var failed:=false
	for zone in range(1,7):
		var first:={}
		var passes:=0
		var aces:=0
		var good:=0
		var sets:=0
		var spikes:=0
		for trial in 24:
			seed(40000+zone*1000+trial)
			var side:=trial%2
			g.setter_zones.assign([zone,zone])
			g.service_team=1-side
			g.begin_point()
			var marks:PackedVector2Array=g.receive_marks[side]
			for edge in g.Formation.receive_edges(zone):
				failed=failed or marks[edge.x][edge.z]>marks[edge.y][edge.z]+.00001
			g.start_serve()
			var flight:int=g.flight_number
			for tick in 900:
				g.tick_match(STEP,page.ground)
				if g.flight_number!=flight:
					flight=g.flight_number
					if g.team(g.last_player)==side:
						if g.flight_kind=="pass" and g.touches==1:
							passes+=1
							var role:String="L" if g.active_identities.get(g.last_player,-1)==6 else g.Formation.SHORT[g.lineup_role(g.last_player)]
							first[role]=first.get(role,0)+1
							var at:Vector3=g.frames[side].to_local(g.path_point(g.arrival(2.2)))
							good+=int(at.z>1.2)
						elif g.flight_kind=="set": sets+=1
						elif g.flight_kind in ["spike","dump"]:
							spikes+=1
							break
					elif g.flight_kind!="serve": break
				if g.phase in [g.Phase.DEAD,g.Phase.FINISHED]:
					aces+=int(passes==0 or g.touches==0)
					break
		print("S",zone," passes ",passes," by ",first," near net ",good," sets ",sets," attacks ",spikes," dead before pass ",aces)
		failed=failed or first.has("RS") or first.has("S")
	print("FAIL serve receive" if failed else "PASS three passers in all six rotations")
	quit(int(failed))

func clear_saved_formations() -> void:
	root.get_node("StorySession").game_options=ConfigFile.new()
