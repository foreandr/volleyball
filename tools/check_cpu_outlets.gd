extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(2951)
	var story=root.get_node("StorySession")
	story.offline_size=6
	story.offline_away_size=6
	story.offline_controller=-1
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var game=page.game
	var failures:=0
	var hits:=0
	var sides:={}
	for side:int in [0,1]:
		for sample:Array in [[1.7,2.8],[2.5,3.0],[.9,2.45]]:
			seed(185)
			game.spectator=true
			game.reset_match()
			game.service_team=1-side
			game.setter_zones.assign([1,1])
			game.begin_point()
			game.phase=game.Phase.LIVE
			game.serve_pending=false
			game.possession_team=side
			game.receiving_team=side
			game.touches=1
			var passer:int=game.first_on(side)+game.lineup_roles[side].find(1)
			var setter:int=game.choose_setter(side,passer)
			var actor=game.players[setter]
			actor.position=Vector3(0,game.PLAYER_GROUND_Y,sample[0])
			actor.rotation.y=-PI*.5
			var frame:Node3D=game.frames[side]
			game.recent_routes[side].clear()
			for route in ["left","pipe","middle"]:
				for count in 4: game.record_outlet(side,route)
			var start:=Vector3(0,1.3,sample[1]-1.)
			var end:=Vector3(0,2.55,sample[1])
			var seconds:=1.2
			var velocity:Vector3=(end-start)/seconds+Vector3.UP*.5*game.Flight.GRAVITY*seconds
			game.launch(frame.to_global(start),frame.global_basis*velocity,"pass",passer)
			for tick in 120:
				game.step_match(1./60.,page.ground)
				if game.flight_kind!="pass" or game.phase!=game.Phase.LIVE: break
			var face:Vector3=game.Bump.HandPose.zone_four_facing(actor.position,game.ZONE_FOUR)
			var angle:=rad_to_deg(actor.basis.z.angle_to(face))
			var route:String=game.attack_route_for(game.expected_hitter) if game.expected_hitter>=0 else ""
			print("Setter ",side," expected ",setter," actual ",game.last_player," ",game.flight_kind," ",route," angle ",angle," ",game.stroke)
			if game.flight_kind=="set" and game.last_player==setter:
				if angle>8.: failures+=1
				if route=="right":
					hits+=1
					sides[side]=true
					for tick in 10:
						game.step_match(1./60.,page.ground)
					var follow:=rad_to_deg(actor.basis.z.angle_to(face))
					print("Follow angle ",follow)
					if follow>12.: failures+=1
	if hits!=6: failures+=1
	for hot in [false,true]:
		game.recent_routes[0].clear()
		game.scoring_run["right"]=4 if hot else 0
		var totals:={}
		for n in 120:
			var best:=""
			var top:=-INF
			for route in ["right","left","pipe","middle"]:
				var value:float=game.outlet_value(0,route,route,.65 if route=="right" else .55)
				if value>top:
					top=value
					best=route
			game.record_outlet(0,best)
			totals[best]=totals.get(best,0)+1
		print("Hot ",hot," totals ",totals)
		if totals.size()!=4 or (totals.right<42 if hot else totals.right>38): failures+=1
	print("Right sets ",hits," failures ",failures)
	quit(int(sides.size()!=2 or failures>0))
