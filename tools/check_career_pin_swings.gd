extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var story = root.get_node("StorySession")
	var profile = load("res://scripts/player_profile.gd")
	var athlete: Dictionary = profile.clean({"name":"Reference hitter","position":"P1","height_cm":193.04,"vertical_in":30.,"wingspan_in":76.,"reach_in":98.,"weight_lb":172.,"Athleticism":64,"Arm swing":40,"Attack jump":40,"Strength":40,"Speed":40,"Stamina":40})
	story.career_scrimmage=true
	story.offline_controller=0
	story.offline_size=6
	story.offline_away_size=6
	story.offline_clubs.clear()
	story.offline_roster.clear()
	for side in 2:
		for role in ["P1","Setter","P2","M1","Opposite","M2"]:
			var player: Dictionary = athlete.duplicate()
			player.position=role
			story.offline_roster.append(player)
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var g=page.game
	g.external_point_reset=true
	var rig:Skeleton3D=g.human.skeleton
	var pose:Array=[]
	for i in rig.get_bone_count(): pose.append(rig.get_bone_pose(i))
	var author:RefCounted=g.human.get_pose_author()
	preload("res://scripts/spike_arm_swing.gd").apply_guide_arm(pose,author,Vector3.UP*.8,Vector3.RIGHT,1.,1.,165.)
	var shoulder:Vector3=author.point(pose,"upperarm_l")
	var elbow:Vector3=author.point(pose,"lowerarm_l")
	var wrist:Vector3=author.point(pose,"hand_l")
	var outside:Vector3=shoulder-Vector3(author.point(pose,"upperarm_r"))
	assert(elbow.y<shoulder.y and (wrist-elbow).dot(outside)<0.)
	print("PASS descending guide elbow with forearm folding inward")
	var tested:=0
	var clean:=0
	var playable:=0
	for row in [
		[Vector3(-1.31606,2.96874,2.61824),Vector3(5.08774,5.19521,-.84328),Vector3(4.06214,.065,1.72682),Vector3(5.11906,.04,.94448),-.88507,.218],
		[Vector3(-1.57152,2.89450,2.50435),Vector3(5.47684,5.26706,.47499),Vector3(4.22319,.065,3.00690),Vector3(4.99029,.04,.83682),-.71844,.167]
	]:
		for lane in 3:
			g.begin_point()
			g.phase=g.Phase.LIVE
			g.possession_team=0
			g.flight_kind="pass"
			g.touches=1
			g.last_player=2
			g.rally_setter=1
			g.human.position=row[3]
			g.human.rotation.y=row[4]
			var press := InputEventKey.new()
			press.physical_keycode=[KEY_J,KEY_I,KEY_L][lane]
			press.pressed=true
			g.manual.handle(press)
			g.touches=2
			g.launch(row[0],row[1],"set",1,0.,0,row[2])
			for tick in 180:
				if press.pressed and g.manual.attack_offset()>=row[5]:
					press.pressed=false
					g.manual.handle(press)
				g.step_match(1./60.,page.ground)
				if g.flight_kind!="set" or g.phase!=g.Phase.LIVE: break
			var transfer:float=g.attackers[0].release_transfer
			var hit:bool=g.flight_kind=="spike"
			var land:Vector3=g.path_point(g.duration)
			var fair:bool=hit and g.net_hit.is_empty() and absf(land.x)<5. and land.z>4. and land.z<13.
			tested+=1
			clean+=int(transfer>.48)
			playable+=int(fair)
			assert(fair and transfer>.48, "Lane %d, transfer %.2f, landing %s"%[lane,transfer,land])
	print("PASS trace-derived pin fixture, ",tested," cases, ",clean," clean, ",playable," cleared")
	page.queue_free()
	await process_frame
	quit()
