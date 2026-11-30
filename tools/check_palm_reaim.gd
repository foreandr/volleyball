extends SceneTree

const Shots = preload("res://scripts/cpu_attack_shots.gd")
const Palm = preload("res://scripts/spike_palm_contact.gd")
const Flight = preload("res://scripts/pass_flight.gd")

func _initialize() -> void:
	check.call_deferred()

func contact_sample(direction: Vector3, speed: float) -> Dictionary:
	return {"part":Palm.PALM,"normal":direction,"outward":direction,"reach":direction*.42,
		"hand_velocity":direction*speed,"incoming":Vector3.DOWN*4.}

func check() -> void:
	var contact := Vector3(0.,3.25,2.75)
	var preferred := Vector3(-4.2,Flight.FLOOR,6.4)
	var gravity := Flight.spike_gravity(2.)
	var triple: Array[Vector3] = [Vector3(0.,3.78,4.42),Vector3(1.28,3.78,4.42),Vector3(-1.28,3.78,4.42)]
	for side: float in [-1.,1.]:
		var direction := Vector3(.75*side,-.18,sqrt(1.-.75*.75)).normalized()
		var sample := contact_sample(direction,7.5)
		var aim := Vector3(preferred.x*side,preferred.y,preferred.z)
		assert(Palm.transfer(sample,(aim-contact).normalized()*24.)<.25)
		var palm := {"sample":sample,"speed":24.,"stamina":.9}
		var defenders: Array[Vector3] = [Vector3(-2.35*side,0,7.35),Vector3(-4.35*side,0,9.75),Vector3(0,0,7.)]
		var plan := Shots.plan(contact,aim,21.6,2.,defenders,[],Vector3.ZERO,false,0.,0.,true,false,true,false,0.,palm)
		assert(not plan.is_empty() and plan.type!="Roll shot" and plan.target.x*side>3.)
		assert(Shots.clears_tape(contact,plan.motion,gravity) and Shots.can_release(Vector3.ZERO,plan.motion,palm))
		assert(not Shots.can_release(Vector3.ZERO,(aim-contact).normalized()*48.,palm))
		var wipe := Shots.plan(contact,aim,21.6,2.,defenders,triple,Vector3.ZERO,false,0.,0.,true,false,true,false,0.,palm)
		assert(wipe.get("type","")=="Wipe block" and Shots.can_release(Vector3.ZERO,wipe.motion,palm))
		print("PASS mirrored weak original aim: open corner ",plan.target," or triple-block edge ",wipe.target)
	var palm := {"sample":contact_sample(Vector3.BACK,1.),"speed":22.,"stamina":1.}
	palm.sample.incoming=Vector3.DOWN*2.
	assert(Shots.plan(contact,preferred,22.,2.,[],[],Vector3.ZERO,false,0.,0.,true,false,true,false,0.,palm).is_empty())
	print("PASS physically weak contact has no driven alternative")

	var page=load("res://scenes/block_defense_scenario.tscn").instantiate()
	page.roster_path="user://palm-reaim-test-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(page)
	page.set_process(false)
	await process_frame
	var game=page.game
	var hitter:int=game.front_middle(0)
	var frame: Node3D=game.frames[0]
	var driver=game.attackers[0]
	var sample := contact_sample(Vector3(.75,-.18,sqrt(1.-.75*.75)).normalized(),7.5)
	var intended := (preferred-contact).normalized()*24.
	driver.strike_sample=sample
	driver.release_transfer=Palm.transfer(sample,intended)
	driver.intended_release_speed=intended.length()
	driver.rally_shot="spike"
	driver.shot_plan="Hard driven"
	driver.swing_aim=preferred
	game.phase=game.Phase.LIVE
	game.flight_kind="set"
	game.possession_team=0
	game.receiving_team=0
	game.last_player=game.first_on(0)+game.lineup_roles[0].find(0)
	game.touches=2
	game.on_spike(game.players[hitter],frame.to_global(contact),frame.global_basis*Palm.outgoing(sample,intended),2.)
	assert(game.flight_kind=="spike" and game.last_player==hitter)
	assert(driver.shot_plan!="Roll shot" and game.velocity.length()>10.)
	assert(Shots.clears_tape(contact,frame.global_basis.inverse()*game.velocity,gravity))
	print("PASS real match release searched alternate lanes and crossed the net at ",snappedf(game.velocity.length()*3.6,.1)," km/h")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(page.roster_path))
	quit()
