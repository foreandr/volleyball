extends "res://tools/check_career_pin_swings.gd"

func run():
	var page=await load_career_match()
	var g=page.game
	var failures:=0
	var checks:=0
	g.setter_zones.assign([1,1])
	for server in 2:
		g.service_team=server
		g.begin_point()
		g.phase=g.Phase.LIVE
		for side in 2:
			for role in [1,3]:
				var i:int=g.first_on(side)+g.lineup_roles[side].find(role)
				var left:bool=(role==1)==(server==side)
				if g.pending_pin_exchange.has(i)!=(side==server): failures+=1
				if (g.formation_home(i,true).x>0.)!=left: failures+=1
				for possession in 2:
					g.receiving_team=possession
					for flight in ["serve","pass","set"]:
						g.flight_kind=flight
						for n in 5:
							g.rallies=n
							var lane:Vector3=g.attack_lane_for(i)
							var stage:Vector3=g.pin_staging(i,lane)
							checks+=1
							if (g.attack_route_for(i)=="left")!=left or (lane.x>0.)!=left or (stage.x>0.)!=left:
								print("S1 wrong ",server,side,role,flight,n,lane,stage)
								failures+=1
	var calls=page.club_calls
	var card=page.setter_playbook
	g.phase=g.Phase.READY
	g.service_team=0
	g.begin_point()
	calls.open_call(g)
	for height in [108.,132.]:
		card.show()
		card.offset_top=-height
		await process_frame
		await process_frame
		print("HUD ",calls.get_global_rect()," ",card.get_global_rect())
		if not calls.visible or calls.get_global_rect().end.y>card.get_global_rect().position.y-7.: failures+=1
		card.hide()
		if calls.offset_bottom!= -calls.HUD_BOTTOM_MARGIN: failures+=1
	print("S1 checks ",checks," Failures ",failures)
	quit(int(failures>0))
