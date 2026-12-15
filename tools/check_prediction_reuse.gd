extends SceneTree

# Run with --headless --script res://tools/check_prediction_reuse.gd
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var rotation_rules=load("res://scripts/six_rotations.gd")
	for serving in [false,true]:
		for rotation in range(1,7):
			for role in 6:
				if rotation_rules.attack_route(role,rotation,serving)!=rotation_rules.resolve_route(role,rotation,serving):
					push_error("Rotation lookup changed")
					quit(1)
					return
	# This test never enters the scene tree. Track only the fixture's new nodes,
	# including the children normally attached by the match setup.
	var existing:=Node.get_orphan_node_ids()
	var game=load("res://scripts/volleyball_match.gd").new()
	var checks:=0
	for kind in ["pass","set","spike","serve","free"]:
		game.flight_number+=1
		game.flight_kind=kind
		game.origin=Vector3(0.,2.,float(game.flight_number))
		game.velocity=Vector3(2.,5.,-6.)
		game.spin=3.
		game.duration=1.35
		game.set_strike_pace.clear()
		if kind=="set": game.set_strike_pace.fit(game.flight_point,.86,game.duration)
		for tick in 81:
			game.elapsed=tick/60.
			game.begin_flight_reads()
			if kind=="serve" and game.reusable_arc:
				push_error("Serve curve reused across ticks")
				quit(1)
				return
			for i in 16:
				var height:=i*.25
				var predicted:float=game.arrival(height)
				var sample_time:=i*.08
				var position:Vector3=game.path_point(sample_time)
				game.sharing_flight_reads=false
				var reference:float=game.calculate_arrival(height)
				var direct:Vector3=game.calculate_path_point(sample_time)
				game.sharing_flight_reads=true
				if predicted!=reference or position!=direct:
					push_error("Flight prediction changed at %s tick %d height %s" % [kind,tick,height])
					quit(1)
					return
				checks+=1
			game.sharing_flight_reads=false
	for id in Node.get_orphan_node_ids():
		if id in existing or not is_instance_id_valid(id): continue
		var node:=instance_from_id(id) as Node
		if node and not node.get_parent(): node.free()
	print("PASS 72 route lookups and ",checks," arrival/position comparisons")
	quit()
