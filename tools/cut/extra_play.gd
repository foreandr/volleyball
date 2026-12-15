extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var dir=OS.get_environment("CUT")+"/"
	if OS.get_environment("CUT").is_empty() or not "qa_pipe" in OS.get_user_data_dir(): quit(2);return
	var size=int(OS.get_environment("TEAMCOUNT"))
	if size not in [2,4]:quit(2);return
	var session=root.get_node("StorySession")
	session.offline_controller=-1
	session.offline_size=size
	session.offline_away_size=size
	session.offline_roster.clear()
	session.offline_clubs.clear()
	session.match_preferences.set_value("match","exhibition",{"venue":3 if size==2 else 1,"crowd":0})
	seed(301+size)
	for i in range(size*2):
		var p=load("res://scripts/player_profile.gd").generate()
		p.position=["Setter","P1","M1","Opposite"][i%size]
		p.jersey_number=i+1
		session.offline_roster.append(load("res://scripts/career_cheats.gd").boost(p,true,false))
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var g=page.game
	g.spectator=true
	g.track_match_report=false
	g.between_sets=false
	g.win_score=99
	for p in g.players: print(p.base_attributes.name," ",p.base_attributes.Speed)
	for n in range(size*100,size*100+9):
		seed(1108+n)
		g.setter_zones.assign([1+n%6,6-n%6])
		g.service_team=n%2
		g.begin_point()
		g.start_serve()
		var seen=g.flight_number
		var frames=[]
		var events=[]
		for tick in 2400:
			g.tick_match(1./60.,page.ground)
			if tick%2==0:
				var s=g.replay.capture(g)
				for a in s.actors:
					if tick>0:a.erase("profile")
				frames.append(s)
			if g.flight_number!=seen:
				seen=g.flight_number
				events.append([tick/2,g.flight_kind,g.last_player,str(g.ball.global_position),g.velocity.length()])
			if g.phase in [g.Phase.DEAD,g.Phase.FINISHED]:
				events.append([tick/2,"end",g.last_player,str(g.ball.global_position),g.last_point.get("reason","")])
				break
		print("PLAY ",n," ",JSON.stringify(events))
		var f=FileAccess.open(dir+str(n)+".bin",FileAccess.WRITE)
		f.store_var(frames)
		f.close()
		var log_file=FileAccess.open(dir+str(n)+".json",FileAccess.WRITE)
		log_file.store_string(JSON.stringify(events))
		log_file.close()
		await process_frame
	quit()
