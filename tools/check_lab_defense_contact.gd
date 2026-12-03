extends SceneTree

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var page=load("res://scenes/block_defense_scenario.tscn").instantiate()
	page.roster_path="user://defense-contact-test-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(page)
	page.set_process(false)
	await process_frame
	var game=page.game
	var contact := Vector3(4.315915,3.1474,2.305021)
	var weak_drive := Vector3(-3.688631,-2.215612,5.141398)
	var spin := 2.
	var gravity:float=game.Flight.spike_gravity(spin)
	assert(not game.CpuShots.clears_tape(contact,weak_drive,gravity))
	var controlled:Vector3=game.CpuShots.short_palm_return(contact,weak_drive,gravity)
	assert(not controlled.is_zero_approx())
	assert(game.CpuShots.clears_tape(contact,controlled,gravity))
	assert(controlled.length()<=weak_drive.length())
	assert(game.CpuShots.short_palm_return(contact,weak_drive.normalized(),gravity)==Vector3.ZERO)
	var land:Vector3=contact+controlled*game.Flight.landing_time(contact,controlled,gravity)
	assert(absf(land.x)<game.CourtDimensions.HALF_WIDTH and land.z>game.Net.NET_Z)
	print("PASS recorded #9 contact: %.1f km/h into net -> %.1f km/h controlled into court"%[weak_drive.length()*3.6,controlled.length()*3.6])

	var actor:Node3D=game.players[0]
	var mapper=game.cpu_reception.mapper
	var forearms: Array[Vector4]=mapper.defense_shapes(actor,{})
	mapper.defensive_contact=true
	var limbs: Array[Vector4]=mapper.defense_shapes(actor,{})
	assert(limbs.size()==forearms.size() and limbs[0].w<forearms[0].w)
	var hands: Array[Vector4]=mapper.defense_shapes(actor,{"kind":"overhead"})
	assert(hands.size()==6 and is_equal_approx(hands[0].w,mapper.DIG_HAND_RADIUS))
	var start:=Vector3(hands[0].x,hands[0].y,hands[0].z)+Vector3.UP*.31
	assert(mapper.segment_gap(actor,{"kind":"overhead"},start,start)>0.)
	mapper.defensive_contact=false
	assert(mapper.segment_gap(actor,{"kind":"overhead"},start,start)==0.)

	var receiver=game.cpu_reception
	var overhead: Dictionary=receiver.boxes.filter(func(box): return mapper.clips[int(box.id)-1].kind=="overhead").front()
	var home := actor.global_position
	mapper.set_intercept=home+Vector3.UP*1.9+actor.global_basis.z.normalized()*.45
	mapper.incoming_lead_seconds=.18
	var motion: Dictionary=mapper.begin_mapped_motion(receiver.anchor,actor,home,home+actor.global_basis.z,overhead,0.)
	receiver.motion=motion
	mapper.sample_receiver(motion,motion.contact,true,mapper.legs)
	var platform: Vector3=mapper.platform_center(motion)
	var across := actor.global_basis.x.normalized()
	var body := actor.global_transform
	var target := platform+across*.28
	mapper.lean_into_dig(motion,target,0.)
	assert((mapper.platform_center(motion)-platform).dot(across)>.02)
	assert(actor.global_transform.is_equal_approx(body))
	var shapes_before_far: Array[Vector4]=mapper.defense_shapes(actor,motion)
	mapper.lean_into_dig(motion,platform+across*.90,0.)
	assert(mapper.defense_shapes(actor,motion)==shapes_before_far)
	receiver.stop_pose()
	for side in 2:
		for wing: float in [-1.,1.]:
			var roles: Vector3i=game.pin_coverage_roles(side,wing*3.6)
			var cross: int=game.pin_cross_defender(side,roles.z,wing*3.6)
			assert(cross!=roles.z and game.Formation.zone(game.lineup_role(cross),game.setter_zones[side]) in [1,5,6])
			var base: Vector3=game.formation_home(cross,true)
			var deep: Vector3=game.pin_cross_cover(base,wing*3.6,false)
			assert(deep.z<base.z and wing*deep.x<=wing*base.x and deep.distance_to(base)<=1.851 and deep.z<=maxf(base.z-1.,game.Net.NET_Z-game.CourtDimensions.HALF_LENGTH+.35)+.001)
			var shallow: Vector3=game.pin_cross_cover(Vector3(-wing,.04,3.42),wing*3.6,true)
			assert(shallow.z<=2.10 and wing*shallow.x<-1.)
	print("PASS grounded dig reaches through the torso and both teams cover deep and short crosscourt on either pin")

	game.replay.frames=[{"defense_shapes":limbs}] as Array[Dictionary]
	game.replay.active=true
	page.defense_hitbox_toggle.set_pressed_no_signal(true)
	page.show_defense_hitboxes()
	assert(page.defense_hitbox_meshes.size()==limbs.size()/2)
	var overlay:MeshInstance3D=page.defense_hitbox_meshes[0]
	assert(overlay.visible and is_equal_approx(overlay.mesh.radius,limbs[0].w))
	page.defense_hitbox_toggle.set_pressed_no_signal(false)
	page.show_defense_hitboxes()
	assert(not overlay.visible)
	game.replay.active=false
	print("PASS defensive hand and arm shapes are smaller, serve receive retains its radius, and replay displays the recorded radii")
	var build: Dictionary=actor.base_attributes.duplicate(true)
	build.Reflexes=100
	actor.apply_profile(build)
	actor.position.y=game.PLAYER_GROUND_Y
	game.spectator=true
	game.phase=game.Phase.LIVE
	var front := actor.global_basis.z.normalized()
	var chest := preload("res://scripts/gym_physics.gd").joint(actor,"spine_03")+front*.09
	game.launch(chest+front*3.+Vector3.UP*.12,-front*20.,"spike",game.first_on(1))
	game.elapsed=.15
	game.ball.global_position=game.path_point(game.elapsed)
	assert(game.reflex_pace()==1. and not game.try_chest_dig(0,.13))
	build.owned_perks={"Athleticism/special":1,"Reflexes/special":1}
	build.perk_slots={"Athleticism":["Athleticism/special"],"Reflexes":["Reflexes/special"]}
	actor.apply_profile(build)
	assert(is_equal_approx(game.reflex_pace(),.82))
	var saved: bool=game.try_chest_dig(0,.13)
	assert(saved and game.last_player==0 and game.flight_kind=="pass",
		"chest=%s ball=%s y=%s reaction=%s served=%s last=%s flight=%s"%[chest,game.ball.global_position,actor.position.y,
			game.defense_read_time(0),saved,game.last_player,game.flight_kind])
	print("PASS equipped Body Save plays a swept chest contact and Split Second activates on a close fast attack")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(page.roster_path))
	quit()
