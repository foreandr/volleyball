extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func load_career_match() -> Node:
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
	return page

func run() -> void:
	var page=await load_career_match()
	var g=page.game
	var rig:Skeleton3D=g.human.skeleton
	var pose:Array=[]
	for i in rig.get_bone_count(): pose.append(rig.get_bone_pose(i))
	var author:RefCounted=g.human.get_pose_author()
	var swing=preload("res://scripts/spike_arm_swing.gd")
	for flexion in [50.,80.,95.]:
		var chamber=pose.duplicate()
		var shoulder_r:Vector3=author.point(chamber,"upperarm_r")
		swing.apply(chamber,author,shoulder_r+Vector3.UP*.8,1.,0.,0.,1.,0.,0.,swing.DEFAULT_ELBOW_CLEARANCE,0.,INF,Vector3.BACK,0.,.23,false,true,false,0.,0.,true,0.,true,180.,flexion,true)
		var elbow_r:Vector3=author.point(chamber,"lowerarm_r")
		var wrist_r:Vector3=author.point(chamber,"hand_r")
		var opening:=rad_to_deg(elbow_r.direction_to(shoulder_r).angle_to(elbow_r.direction_to(wrist_r)))
		if opening<180.-flexion-1.:
			push_error("CPU chamber overfolded at %d degrees: %.1f opening"%[flexion,opening])
			quit(1)
			return
		print("PASS CPU chamber at ",flexion," degrees flexion: ",opening," degrees opening")
	preload("res://scripts/spike_arm_swing.gd").apply_guide_arm(pose,author,Vector3.UP*.8,Vector3.RIGHT,1.,1.)
	var shoulder:Vector3=author.point(pose,"upperarm_l")
	var elbow:Vector3=author.point(pose,"lowerarm_l")
	var wrist:Vector3=author.point(pose,"hand_l")
	var outside:Vector3=shoulder-Vector3(author.point(pose,"upperarm_r"))
	var angle:=rad_to_deg(elbow.direction_to(shoulder).angle_to(elbow.direction_to(wrist)))
	assert(elbow.y<shoulder.y and absf(angle-90.)<1.)
	assert(absf(elbow.direction_to(wrist).dot(outside.normalized()))<.20)
	print("PASS guide elbow descends beside ribs at %.1f degrees"%angle)
	# Sample the manual spin-serve pose through takeoff, contact and follow-through.
	var actor:Node3D=g.human
	var saved_transform:=actor.transform
	var service=g.manual.service
	service.spin=0
	service.endpoint=actor.position+Vector3(0,3.1,1.9)
	service.toss_origin=actor.position+Vector3.UP*1.6
	service.target=actor.position+Vector3.BACK*17.
	service.plant.begin(actor,Vector2.DOWN,service.endpoint,.282,.75,3,false,.94,false,.38)
	service.plant.release()
	var contact_time:float=service.plant.load_duration()+service.plant.flight_duration(.75,true)*.48
	var samples:=0
	for tick in ceili((contact_time+.11)*120.):
		var age:float=tick/120.
		if age>=contact_time-.20 and service.swing_age<0.: service.swing_age=0.
		g.serve.ball.global_position=service.endpoint
		var after:=age>=contact_time
		if after and service.struck_point==Vector3.ZERO:
			service.struck_phase=service.swing_age
			service.struck_point=service.endpoint
		service.jump_pose(g,1./120.,after)
		if after and age-contact_time<=.10:
			var upper:=rig.get_bone_global_pose(rig.find_bone("upperarm_l")).origin
			var lower:=rig.get_bone_global_pose(rig.find_bone("lowerarm_l")).origin
			var hand:=rig.get_bone_global_pose(rig.find_bone("hand_l")).origin
			var right:=rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin
			var up:=rig.get_bone_global_pose(rig.find_bone("neck_01")).origin-rig.get_bone_global_pose(rig.find_bone("spine_03")).origin
			assert(lower.direction_to(hand).dot((upper-right).cross(up).normalized())>.80)
			assert(absf(rad_to_deg(lower.direction_to(hand).angle_to(lower.direction_to(upper)))-90.)<12.)
			assert((lower-upper).dot(up)<0.)
			samples+=1
	assert(samples>=10)
	print("PASS spin serve guide arm stays bent and faces forward through contact")
	service.reset(g)
	actor.transform=saved_transform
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
			var phases:Array[int]=[]
			for tick in 180:
				if press.pressed and g.manual.attack_offset()>=row[5]:
					press.pressed=false
					g.manual.handle(press)
				g.step_match(1./60.,page.ground)
				record_phase(g.attackers[0],phases)
				if g.flight_kind!="set" or g.phase!=g.Phase.LIVE: break
			if not has_full_swing(phases): return
			var transfer:float=g.attackers[0].release_transfer
			var hit:bool=g.flight_kind=="spike"
			var land:Vector3=g.path_point(g.duration)
			var fair:bool=hit and g.net_hit.is_empty() and absf(land.x)<5. and land.z>4. and land.z<13.
			tested+=1
			clean+=int(transfer>.48)
			playable+=int(fair)
			assert(fair and transfer>.48, "Lane %d, transfer %.2f, landing %s"%[lane,transfer,land])
	print("PASS trace-derived pin fixture, ",tested," cases, ",clean," clean, ",playable," cleared")
	# Feed the same descending set to the other team in the career scene.
	g.begin_point()
	var cpu:int=g.first_on(1)
	var court:Node3D=g.frames[1]
	g.phase=g.Phase.LIVE
	g.possession_team=1
	g.flight_kind="pass"
	g.last_player=cpu+2
	g.rally_setter=cpu+1
	g.touches=2
	g.players[cpu].position=Vector3(5.11906,.04,.94448)
	g.players[cpu].rotation.y=-.88507
	g.launch(court.to_global(Vector3(-1.31606,2.96874,2.61824)),court.global_basis*Vector3(5.08774,5.19521,-.84328),"set",cpu+1,0.,cpu,court.to_global(Vector3(4.06214,.065,1.72682)))
	var cpu_phases:Array[int]=[]
	for tick in 180:
		g.step_match(1./60.,page.ground)
		record_phase(g.attackers[1],cpu_phases)
		if g.flight_kind!="set" or g.phase!=g.Phase.LIVE: break
	if not has_full_swing(cpu_phases): return
	if g.flight_kind!="spike" or g.last_player!=cpu:
		push_error("CPU phase sequence ended without spike contact")
		quit(1)
		return
	print("PASS career player and CPU used all four phases through contact")
	page.queue_free()
	await process_frame
	quit()

func record_phase(attack:Node,phases:Array[int]) -> void:
	if not attack.jump.active: return
	var current:int=attack.camp_swing.attack_phase
	if phases.is_empty() or phases.back()!=current: phases.append(current)

func has_full_swing(phases:Array[int]) -> bool:
	var Phase=load("res://scripts/camp_spike_pose.gd").AttackPhase
	if phases==[Phase.BACKSWING,Phase.LIFT,Phase.PULLBACK,Phase.SWING]: return true
	push_error("Career attack skipped or repeated a phase: %s"%str(phases))
	quit(1)
	return false
