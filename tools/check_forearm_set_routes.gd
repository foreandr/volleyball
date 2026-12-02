extends SceneTree

const LAB := "res://scenes/block_defense_scenario.tscn"
const MATCH := "res://scenes/offline_match.tscn"
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(129)
	change_scene_to_file(LAB)
	await scene_changed
	current_scene.set_process(false)
	var lab=current_scene.game
	for rotation in range(1,7):
		for route: String in ["middle","pipe"]:
			var role:int=lab.role_for_route(route,rotation)
			for technique in [0,1]:
				lab.start_feed(1,rotation,role,true,1,{route:1,"left":2})
				var setter: int = lab.first_on(1)+lab.lineup_roles[1].find(0)
				var result:=release(lab,1,setter,technique)
				expect(result,"left" if technique==0 else route,"rotation %d, %s, technique %d"%[rotation,route,technique])
			lab.start_feed(1,rotation,role,true,1,{route:1})
			var setter: int = lab.first_on(1)+lab.lineup_roles[1].find(0)
			expect(release(lab,1,setter,0),"free","rotation %d, %s with pins disabled"%[rotation,route])
	change_scene_to_file(MATCH)
	var story := root.get_node("StorySession")
	story.offline_size=6
	story.offline_away_size=6
	story.offline_controller=0
	await scene_changed
	current_scene.set_process(false)
	var match_game=current_scene.game
	match_game.manual.lane=1
	expect(release(match_game,0,0,0),"pin","player aiming a forearm set at middle")
	var options: Dictionary=match_game.rate_set_options(match_game.first_on(1),Vector3(0.,2.5,2.9),true)
	expect(options.candidates.middle.reason,"Requires a hand set","CPU middle rating")
	expect(options.candidates.pipe.reason,"Requires a hand set","CPU pipe rating")
	print("%d forearm-set route checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func release(game,side:int,setter:int,technique:int) -> String:
	var passer: int = game.first_on(side)+(1 if setter==game.first_on(side) else 0)
	var frame: Node3D = game.frames[side]
	var point := Vector3(.7,2.65,2.9)
	game.phase=game.Phase.LIVE
	game.serve_pending=false
	game.launch(frame.to_global(point-Vector3(0.,.4,.8)),frame.global_basis*Vector3(0.,3.,1.),"pass",passer)
	game.possession_team=side
	game.touches=1
	game.rally_setter=setter
	game.cpu_choice=setter
	game.cpu_dump=false
	if game.external_point_reset: game.feed_number=game.flight_number
	for i: int in game.slots_for(side):
		var lane: Vector3 = game.attack_lane_for(i)
		if lane.is_finite():
			game.players[i].position=lane-Vector3(0.,0.,.95)
	game.players[setter].position=Vector3(point.x,game.PLAYER_GROUND_Y,point.z)
	var middle: int = game.front_middle(side)
	if middle>=0 and middle!=setter:
		game.quick_flight[side]=game.flight_number
		game.players[middle].position.y=game.PLAYER_GROUND_Y+.30
	game.platforms[setter].destination=Vector2(0.,3.)
	game.receive_contact(setter,frame.to_global(point),frame.global_basis*Vector3(0.,4.,5.),technique)
	if game.flight_kind!="set": return game.flight_kind
	var route: String=game.Formation.attack_route(game.lineup_role(game.expected_hitter),game.setter_zones[side])
	if not game.external_point_reset and route in ["left","right"]: return "pin"
	return route

func expect(actual:String,expected:String,label:String) -> void:
	checks+=1
	if actual==expected: return
	failures+=1
	push_error("%s: expected %s, got %s"%[label,expected,actual])
