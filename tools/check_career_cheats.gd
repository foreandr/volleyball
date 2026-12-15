extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var c=root.get_node("CareerSession")
	var cheats=load("res://scripts/career_cheats.gd")
	assert(load("res://scripts/story.gd").can_instantiate())
	var w={"user_team":"a","results":{},"teams":{"a":{"roster":["user","p"]},"b":{"roster":["q"]}},"players":{},"cheats":{"arcade":true}}
	for id in ["user","p","q"]: w.players[id]={"profile":c.Profile.clean({"Speed":70})}
	for winner in ["b","a"]:
		w.results["playoffs-2"]={"champion":winner}
		var match_copy=w.duplicate()
		match_copy.players=w.players.duplicate()
		for club in ["a","b"]: cheats.apply_match(match_copy,club)
		for id in w.players:
			assert(w.players[id].profile.Speed==70)
			assert(match_copy.players[id].profile.Speed==(120 if winner=="a" else 70))
	w.results.clear()
	var lobby=w.duplicate(true)
	for club in ["a","b"]: cheats.apply_match(lobby,club,true)
	for id in lobby.players:
		var profile=lobby.players[id].profile
		for key in c.Profile.RATINGS: assert(profile[key]==120)
		assert(profile.vertical_in==48 and profile.owned_perks==w.players[id].profile.owned_perks)
		assert(w.players[id].profile.Speed==70)
	w.premier_champion=true
	w.cheats={"stats":true}
	cheats.apply_match(w,"a")
	assert(w.players.user.profile.Speed==120 and w.players.p.profile.Speed==70)
	print("PASS championship, arcade, roster isolation and stats")
	quit()
