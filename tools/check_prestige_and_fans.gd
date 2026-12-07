extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var career=root.get_node("CareerSession")
	career.data=ConfigFile.new()
	career.store_path="user://qa-feedback.cfg"
	career.athlete_id="sample"
	career.data.set_value("fans","sample",20)
	career.data.set_value("seasons","sample",{"seed":42,"players":{"user":{"fame":8},"p1":{"fame":117}}})
	assert(career.player_fans({"scouting_id":"career:sample"})==28)
	assert(career.player_fans({"scouting_id":"career-world:42:p1"})==117)
	var profile:Dictionary=career.Profile.clean({"Arm swing":100})
	career.data.set_value("athletes","sample",profile)
	assert(career.prestige_skill("Arm swing"))
	assert(career.profile()["Arm swing"]==50)
	assert(career.profile().prestige["Arm swing"]==1)
	assert(career.persist())
	print("PASS individual fan counts and new prestige reset")
	quit()
