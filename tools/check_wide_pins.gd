extends "res://tools/check_career_pin_swings.gd"

func run() -> void:
	var page=await load_career_match()
	var g=page.game
	g.external_point_reset=false
	g.spectator=true
	g.phase=g.Phase.LIVE
	g.flight_kind="pass"
	var checks:=0
	var narrow:=0
	var inside:=0
	for rotation in range(1,7):
		for serving in 2:
			g.service_team=serving
			for side in 2:g.setter_zones[side]=rotation
			for rally in 48:
				g.rallies=rally
				g.choose_opponent_pattern()
				for side in 2:
					for hitter in g.slots_for(side):
						var route:String=g.attack_route_for(hitter)
						if route not in ["left","right"] or g.is_back_row_opposite(hitter):continue
						var direction:=1. if route=="left" else -1.
						var lane:Vector3=g.attack_lane_for(hitter)
						for fast in [false,true]:
							var stage:Vector3=g.pin_staging(hitter,lane,fast)
							checks+=1
							if direction*lane.x<3.6:inside+=1
							if direction*stage.x<4.65 or stage.z>=lane.z:narrow+=1
	print("PINS checks=",checks," inside calls=",inside," narrow starts=",narrow)
	page.queue_free()
	await process_frame
	quit(int(checks==0 or inside+narrow!=0))
