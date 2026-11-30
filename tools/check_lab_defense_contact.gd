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
	DirAccess.remove_absolute(ProjectSettings.globalize_path(page.roster_path))
	quit()
