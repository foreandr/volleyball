extends SceneTree

const Formation := preload("res://scripts/six_rotations.gd")
const Profile := preload("res://scripts/player_profile.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var formations:=Formation
	var session=root.get_node("StorySession")
	session.career_scrimmage=true
	session.offline_size=6
	session.offline_away_size=6
	for i in 12:
		var profile:=Profile.generate()
		profile.position=formations.ROLES[i%6]
		session.offline_roster.append(profile)
	session.offline_controller=0
	for chosen: String in formations.ROLES:
		session.offline_roster[0].position=chosen
		var teammates: Array=formations.ROLES.duplicate()
		teammates.erase(chosen)
		for j in teammates.size(): session.offline_roster[j+1].position=teammates[j]
		change_scene_to_file("res://scenes/offline_match.tscn")
		await scene_changed
		var g=current_scene.game
		var role: int=formations.ROLES.find(chosen)
		for zone in [4,3,2,1]:
			assert(g.lineup_role(0)==role)
			assert(formations.zone(role,g.setter_zones[0])==zone)
			if zone!=1: assert(g.is_human(0) and g.server_index()!=0)
			for winner in [1,0]:
				g.phase=g.Phase.LIVE
				g.award(winner,"Side out")
				g.begin_point()
		g.reset_match()
		assert(formations.zone(g.lineup_role(0),g.setter_zones[0])==4)
	print("PASS: all six career positions open in four, rotate through three and two, and restart in four")
	session.offline_roster[0].position="Libero"
	var teammates: Array=formations.ROLES.duplicate()
	teammates.erase("M2")
	for j in teammates.size(): session.offline_roster[j+1].position=teammates[j]
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var game=current_scene.game
	assert(game.is_human(0) and game.players[0].attributes.position=="Libero")
	assert(formations.zone(game.lineup_role(0),game.setter_zones[0]) in [1,5,6])
	print("PASS: the career libero opens in the back row")
	quit()
