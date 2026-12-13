extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	seed(1234)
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
	var page=current_scene
	var g=page.game
	page.set_process(false)
	var bad:=0
	for side in 2:
		for zone in range(1,7):
			g.service_team=1-side
			g.setter_zones[side]=zone
			g.begin_point()
			var setter:int=g.first_on(side)+g.lineup_roles[side].find(0)
			var frame=g.frames[side]
			var back:bool=zone in [1,5,6]
			for delta in [-.01,0.,.01]:
				for height in [-.01,0.,.01]:
					var expected:bool=back and delta>=0. and height>0.
					if g.back_attack_candidate(setter,g.Net.NET_TOP+g.Net.RADIUS+height,g.Net.NET_Z-3.+delta)!=expected: bad+=1
			g.phase=g.Phase.LIVE
			g.players[setter].position=Vector3(0,.04,2.8)
			var score=g.score.duplicate()
			# A back-row setter can drift over the line after a legal takeoff.
			g.set_jumps[setter].active=true
			g.setter_plants[setter]=g.Net.NET_Z-3.05
			var point:Vector3=frame.to_global(Vector3(0.,2.9,2.8))
			var outgoing:Vector3=frame.global_basis*Vector3(0,1,5)
			g.launch(point,outgoing,"dump",setter)
			if g.pending_back_attack>=0: bad+=1
			g.set_jumps[setter].active=false
			g.launch(point,outgoing,"dump",setter)
			if g.complete_back_attack(setter): bad+=1
			g.ball.global_position=frame.to_global(Vector3(0,3,g.Net.NET_Z+g.Net.RADIUS-.01))
			if g.complete_back_attack() or g.score!=score: bad+=1
			if zone!=5: g.ball.global_position=frame.to_global(Vector3(0,3,g.Net.NET_Z+g.Net.RADIUS+.01))
			var contact:int=g.first_on(1-side) if zone==5 else -1
			var fault:bool=g.complete_back_attack(contact)
			if fault!=back or g.complete_back_attack(contact) or g.score[1-side]!=score[1-side]+int(back): bad+=1
			print("RULE ",side," S",zone," ",fault," score ",score," -> ",g.score," failures ",bad)
	print("TOTAL FAILURES ",bad)
	quit(int(bad!=0))
