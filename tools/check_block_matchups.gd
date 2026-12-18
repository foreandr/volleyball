extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(129)
	var story = root.get_node("StorySession")
	var profiles = load("res://scripts/player_profile.gd")
	story.offline_size=6
	story.offline_away_size=6
	story.offline_controller=0
	story.career_scrimmage=true
	story.offline_clubs.clear()
	story.offline_roster.clear()
	for side in 2:
		for role in ["Setter","P1","M1","Opposite","P2","M2"]:
			var athlete: Dictionary=profiles.clean({"name":"Test "+role,"position":role,"Hand setting":95,"height_cm":190.,"vertical_in":35.})
			story.offline_roster.append(athlete)
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page = current_scene
	page.set_process(false)
	var game = page.game
	game.service_team=0
	var point:=Vector3(-1.,2.6,2.85)
	var original=game.lineup_roles[0].duplicate()
	var checked:=0
	for role in 6:
		game.lineup_roles[0]=original.duplicate()
		var slot:int=original.find(role)
		game.lineup_roles[0][slot]=original[0]
		game.lineup_roles[0][0]=role
		for rotation in range(1,7):
			game.setter_zones[0]=rotation
			var front:bool=game.Formation.zone(role,rotation) in [2,3,4]
			var expected: String=["left","right","middle","left","right","middle"][role] if front else ""
			var actual:String=game.player_block_matchup(1,point)
			if actual!=expected: print("DIFF ",role," ",rotation," ",expected," ",actual)
			assert(actual==expected)
			assert(game.player_block_matchup(0,point)=="")
			assert(game.player_block_matchup(1,Vector3.ZERO)=="")
			checked+=1
	print("ASSIGNMENTS ",checked)
	game.lineup_roles[0]=original
	game.setter_zones.assign([2,3])
	game.begin_point()
	game.first_ball_source="serve"
	var setter:int=game.first_on(1)+game.lineup_roles[1].find(0)
	game.rally_setter=setter
	game.setter_can_run_middle[1]=true
	for i in game.slots_for(1):
		var lane:Vector3=game.attack_lane_for(i)
		if lane.is_finite(): game.players[i].position=lane-Vector3.BACK*2.
	for role in [0,1,2]:
		game.lineup_roles[0]=original.duplicate()
		game.lineup_roles[0][original.find(role)]=original[0]
		game.lineup_roles[0][0]=role
		for rotation in range(1,7):
			if game.Formation.zone(role,rotation) in [2,3,4]:
				game.setter_zones[0]=rotation
				break
		var route:String=["left","right","middle"][role]
		var totals:=[]
		for watch in [true,false]:
			game.spectator=watch
			game.recent_routes[1].clear()
			var count:=0
			for n in 120:
				seed(3000+n)
				var read:Dictionary=game.rate_set_options(setter,point)
				assert(read.options.has(route))
				assert(read.candidates[route].has("matchup_bonus")==(not watch))
				if read.route==route: count+=1
				game.record_outlet(1,read.route)
			totals.append(count)
		print(route," out of 120 ",totals)
		assert(totals[1]>=totals[0] and totals[1]-totals[0]<=18)
	print("PASS matchup")
	quit()
