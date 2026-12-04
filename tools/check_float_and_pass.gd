extends SceneTree

# Run with Godot --headless --fixed-fps 60 --path . --script tools/check_float_and_pass.gd.

const Net := preload("res://scripts/net_collision.gd")
const Flight := preload("res://scripts/pass_flight.gd")

func _initialize() -> void:
	ProjectSettings.set_setting("application/config/custom_user_dir_name","VolleyballFloatAndPassQA")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"))
	check.call_deferred()

func check() -> void:
	check_float_range()
	var story = root.get_node("StorySession")
	story.offline_controller=0
	story.offline_size=6
	story.offline_away_size=6
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page = current_scene
	page.set_process(false)
	var game = page.game
	game.phase=game.Phase.LIVE
	game.flight_kind="serve"
	var human: Node3D=game.human
	var basis_before:=human.global_basis
	basis_before.x=-basis_before.x
	human.global_basis=basis_before
	var contact_before:=human.global_position
	var reception=game.manual.reception
	reception.mapper.player=human
	reception.mapper.athlete_scale=basis_before.get_scale().abs()
	reception.motion={"id":1}
	game.begin_recovery(0)
	game.launch(Vector3(0.,1.12,1.),Vector3(.5,6.,1.6),"pass",0)
	assert(game.recoveries[0].mapped_mirror and human.global_basis.is_equal_approx(basis_before))
	assert(human.global_position.distance_to(contact_before)<.02 and reception.motion.is_empty())
	game.match_clock+=.15
	game.advance_recoveries(.15)
	assert(human.global_basis.determinant()<0.)
	game.match_clock+=.60
	game.advance_recoveries(.60)
	assert(human.global_basis.determinant()>0. and not game.recoveries.has(0))
	print("PASS mapped pass holds reflected pose through contact and releases it after recovery")

	for side in 2:
		game.service_team=side
		game.begin_point()
		game.prepare_serve(2)
		var serve=game.serve
		serve.aim(Vector3(0.,.145,11.))
		serve.serve()
		assert(not serve.approach_poses.is_empty() and serve.approach.lead_step_duration>0.)
		var release_basis:Basis=serve.ball.basis
		var peak:=0.
		var before_z:float=serve.player.position.z
		for i in 400:
			serve.step(1./120.)
			if serve.swing_time>=serve.toss_release_time() and not is_finite(serve.contact_clock):
				assert(serve.ball.basis.is_equal_approx(release_basis))
				peak=maxf(peak,serve.ball.position.y)
			if is_finite(serve.contact_clock): break
		assert(is_finite(serve.contact_clock) and serve.velocity.is_finite())
		var rig:Skeleton3D=serve.player.skeleton
		var shoulder:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin)
		var palm:Vector3=game.manual.service.Contact.palm(serve.player,"r")
		assert(palm.y-shoulder.y>.30,"CPU float contact must clear the shoulder")
		assert(serve.to_global(serve.origin).distance_to(palm)<.21,"Float must leave the striking hand")
		serve.advance_serve_curve(serve.planned_duration)
		assert(serve.net_hit.is_empty() and Net.CourtDimensions.contains(serve.flight_point(serve.planned_duration)))
		assert(serve.player.position.z>before_z+1.)
		assert(absf(peak-maxf(serve.toss_origin.y,serve.origin.y)-game.SERVES[2].TOSS_CLEARANCE)<.02 and is_zero_approx(serve.reception_spin_rps()),
			"Float toss peak %.2f, contact %.2f, spin %.2f"%[peak,serve.origin.y,serve.reception_spin_rps()])
		print("PASS jump float side %d: toss peak %.2f, strike %.2f, no spin"%[side,peak,serve.origin.y])

	game.service_team=0
	game.begin_point()
	game.server_slot[0]=0
	game.serve_style=2
	game.prepare_serve(2)
	var service=game.manual.service
	service.reset(game)
	service.spin=3
	game.start_serve()
	var manual_peak := 0.
	for i in 460:
		if service.airborne and not is_finite(service.release_at) and service.clock>=service.contact_time-.13:
			service.release_at=service.clock
		service.step(game,1./120.)
		if game.phase!=game.Phase.READY: break
		if service.airborne: manual_peak=maxf(manual_peak,game.serve.ball.position.y)
	assert(service.launched and game.flight_kind=="serve", "manual float failed at %.3f with fault %s"%[service.clock,game.last_point])
	assert(absf(manual_peak-maxf(service.toss_origin.y,service.endpoint.y)-game.SERVES[2].TOSS_CLEARANCE)<.02)
	assert(game.net_hit.is_empty() and Net.CourtDimensions.contains(game.flight_point(game.duration)))
	print("PASS player jump float peaks at %.2f m and releases at real palm contact"%manual_peak)
	check_attack_hold(game)
	check_replay_zoom(page)
	page.queue_free()
	await process_frame
	quit()

func check_float_range() -> void:
	var camp = load("res://scripts/serving_camp.gd")
	var shot = camp.TECHNIQUES[2].new()
	var passed := [0,0]
	var total := 0
	for height in [2.45,2.70,3.15]:
		for kmh in [38.,42.,47.,55.,65.]:
			for depth in [7.,9.2,11.,12.4]:
				for lane in [-2.5,2.5]:
					var start := Vector3(-1.6,height,-5.4)
					var goal := Vector3(lane,Flight.FLOOR,depth)
					shot.test_speed_mps=kmh/3.6
					for recovery in 2:
						seed(total)
						shot.recover_jump_float_range = recovery==1
						camp.strike_serve(shot,start,goal,0.,false,true)
						assert(shot.velocity.length()<=shot.test_speed_mps+.001)
						var landing: Vector3 = shot.flight_point(shot.planned_duration)
						if shot.net_hit.is_empty() and landing.z>Net.NET_Z and Net.CourtDimensions.contains(landing):
							passed[recovery]+=1
					total+=1
	assert(passed[0]<total and passed[1]==total)
	print("PASS jump float range: %d/%d in before recovery, %d/%d in after recovery"%[passed[0],total,passed[1],total])
	shot.free()

func check_attack_hold(game) -> void:
	game.begin_point()
	game.phase=game.Phase.LIVE
	game.possession_team=1
	game.flight_kind="spike"
	game.human.position.z=3.
	var button := InputEventJoypadButton.new()
	button.button_index=game.manual.Xbox.physical(JOY_BUTTON_B)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty(): button.device=pads[0]
	button.pressed=true
	assert(game.manual.context()=="block")
	game.manual.handle(button)
	assert(game.manual.owners.get(JOY_BUTTON_B)=="block" and game.manual.attack_lane<0,
		"Block input owners %s"%str(game.manual.owners))

	var roles: PackedInt32Array = game.lineup_roles[0]
	var pin := roles.find(1)
	roles[pin]=roles[0]
	roles[0]=1
	game.lineup_roles[0]=roles
	game.possession_team=0
	game.touches=1
	var setter: int = roles.find(0)
	game.launch(Vector3(0.,1.1,1.),Vector3(0.,5.,1.),"pass",2)
	game.launch(Vector3(0.,2.7,3.),Vector3(4.,5.,0.),"set",setter,0.,0,Vector3(4.2,.065,3.))
	assert(game.manual.owners.get(JOY_BUTTON_B)=="attack" and game.manual.attack_lane==2,
		"Input owners %s, context %s, lane %s"%[game.manual.owners,game.manual.context(),game.manual.attack_lane])
	assert(game.attackers[0].approach_space_held and game.manual.spike_hold.buttons==[2])
	game.elapsed-=game.manual.attack_offset()
	button.pressed=false
	game.manual.handle(button)
	assert(game.manual.attack_release_valid() and is_zero_approx(game.manual.spike_error))
	print("PASS held B carries from block coverage into attack, then registers the timed release")

func check_replay_zoom(page) -> void:
	var pause = page.pause_menu
	var replay_button: Button = pause.home.get_child(pause.primary.get_index()+1)
	assert(replay_button.text=="Replay")
	var game = page.game
	game.replay.current.clear()
	game.replay.current.append(game.replay.capture(game))
	game.match_clock+=.05
	game.replay.current.append(game.replay.capture(game))
	pause.show()
	replay_button.pressed.emit()
	assert(game.replay.active and not paused)
	var button := InputEventJoypadButton.new()
	button.button_index=JOY_BUTTON_B
	button.pressed=true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	var start: float = page.camera.fov
	page.ReplayControls.move_camera(page.camera,button.device,.1)
	assert(game.replay.active and current_scene==page and page.camera.fov>start)
	var button_up := button.duplicate() as InputEventJoypadButton
	button_up.pressed=false
	Input.parse_input_event(button_up)
	Input.flush_buffered_events()
	page.toggle_match_replay()
	assert(not game.replay.active and is_equal_approx(page.camera.fov,start))
	print("PASS Replay follows Resume, B zooms out, and Return restores the live camera")
