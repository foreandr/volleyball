extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var existing:=Node.get_orphan_node_ids()
	seed(1234)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	var g=page.game
	page.set_process(false)
	var pad=g.manual
	var fail:=0
	for end in 2:
		if end==1:
			g.court_ends_changed.emit(true)
			assert(page.ends_reversed)
		for j in 7:
			g.manual.clear_input()
			g.practice_zone=4 if j<6 else 1
			g.begin_point()
			var pos:=Vector3(-1.5,2.4,2.9)
			var rb=pad.Xbox.physical(JOY_BUTTON_RIGHT_SHOULDER)
			stage_pass(g,pos)
			g.human.position.z-=1.4 if j!=4 else 0.
			for step in (15 if j==5 else 0): g.step_match(1./60.,page.ground)
			var face=pad.Xbox.physical([JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_B][j%3])
			call_play(g,rb if j%2 else face)
			g.step_match(1./60.,page.ground)
			call_play(g,face if j%2 else rb)
			var queued=false
			var marker=false
			var released:=false
			for i in 150:
				if queued and not released and pad.attack_offset()>=-.01:
					var error:float=pad.attack_offset()
					call_play(g,face,false)
					released=true
					if pad.spike_error!=error or not is_finite(g.attackers[0].approach_released_at): fail+=1
					if j%2: call_play(g,rb,false)
					if pad.fake_set or pad.spike_error!=error or not g.cpu_second_spike: fail+=1
				g.step_match(1./60.,page.ground)
				var driver=g.attackers[0]
				if g.cpu_second_spike and driver.swing_target.is_visible_in_tree():
					marker=true
					if pad.attack_lane!=j%3 or driver.rally_shot!="spike":fail+=1
				queued=queued or g.cpu_second_spike
				if g.flight_kind!="pass" or g.phase==g.Phase.DEAD: break
			print("TWO ",end," ",j," ",queued," ",g.flight_kind," ",g.stroke," ",g.velocity," ",g.attackers[0].nearest_swing_palm)
			if g.flight_kind!="spike" or g.last_player!=0 or not queued or not marker or not released:fail+=1
			if not g.net_hit.is_empty(): fail+=1
			if j==6:
				print("PENDING ",g.pending_back_attack)
				if g.pending_back_attack!=0:fail+=1
				for tick in 30:
					g.step_match(1./60.,page.ground)
					if g.phase==g.Phase.DEAD:break
				if g.phase!=g.Phase.DEAD:fail+=1
			elif g.pending_back_attack>=0: fail+=1
	print("FAILURES ",fail)
	await finish_test(fail,existing)

# The drill builds spare actors and controls outside the scene tree. Only
# dispose detached nodes created by this isolated test after unloading it.
func finish_test(fail:int,existing:PackedInt64Array) -> void:
	unload_current_scene()
	await process_frame
	await process_frame
	for id in Node.get_orphan_node_ids():
		if id in existing: continue
		var orphan=instance_from_id(id)
		if is_instance_valid(orphan) and orphan.get_parent()==null:
			orphan.free()
	quit(int(fail!=0))
func call_play(game,physical: int, down:=true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index=physical
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty(): event.device=pads[0]
	event.pressed=down
	assert(game.manual.handle(event))

func stage_pass(game, origin: Vector3) -> void:
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=1
	game.human.position=Vector3(origin.x,.04,origin.z)
	var motion:Vector3=Vector3.UP*6.9+Vector3.BACK*(3.5/((6.9+sqrt(6.9*6.9-2.*game.Flight.GRAVITY*1.2))/game.Flight.GRAVITY))
	game.launch(game.frames[0].to_global(Vector3(origin.x,1.2,origin.z-3.5)),game.frames[0].global_basis*motion,"pass",1)
	game.rally_setter=0
