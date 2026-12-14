extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	seed(110)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	page.swap_zone(2)
	var g=page.game
	var hard:=0
	for i in 10:
		seed(110+i)
		g.begin_point()
		var actor=g.players[g.server_index()]
		var goal=g.serve.test_speed_mps*3.6
		g.start_serve()
		for tick in 300:
			g.step_match(1./60.,page.ground)
			if g.phase==g.Phase.LIVE and g.flight_kind=="serve":
				var speed=g.velocity.length()*3.6
				var landing=g.path_point(g.flight_end())
				print("SERVE ",i," server ",g.server_index()," arm ",actor.attributes["Arm swing"]," goal ",goal," kmh ",speed," net ",g.net_hit," landing ",landing)
				if speed>120. and g.net_hit.is_empty() and landing.z<g.Net.NET_Z and g.CourtDimensions.contains(landing): hard+=1
				break
	print("HARD ",hard)
	quit(0 if hard>=7 else 1)
