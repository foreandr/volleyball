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
		serve.advance_serve_curve(serve.planned_duration)
		assert(serve.net_hit.is_empty() and Net.CourtDimensions.contains(serve.flight_point(serve.planned_duration)))
		assert(serve.player.position.z>before_z+1.)
		assert(peak<serve.origin.y+.75 and is_zero_approx(serve.reception_spin_rps()),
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
	for i in 460:
		if service.airborne and not is_finite(service.release_at) and service.clock>=service.contact_time-.13:
			service.release_at=service.clock
		service.step(game,1./120.)
		if game.phase!=game.Phase.READY: break
	assert(service.launched and game.flight_kind=="serve", "manual float failed at %.3f with fault %s"%[service.clock,game.last_point])
	assert(game.net_hit.is_empty() and Net.CourtDimensions.contains(game.flight_point(game.duration)))
	print("PASS player jump float releases at real palm contact")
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
