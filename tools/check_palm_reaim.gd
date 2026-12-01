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
	check_formed_blocks()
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
	check_retreating_palm(driver)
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


func check_formed_blocks() -> void:
	var gravity := Flight.spike_gravity(8.)
	for blockers in [2,3]:
		for side:float in [-1.,1.]:
			for shot in ["High line","Deep crosscourt","Wipe block"]:
				var width := 3.75 if shot=="High line" else 4.40
				var height := 3.04 if shot=="Wipe block" and blockers==2 else (3.42 if shot=="Wipe block" else 3.75)
				var depth := 3.45 if shot=="Wipe block" else 2.65
				var contact := Vector3(width*side,height,depth)
				var walls: Array[Vector3] = []
				for i in blockers:
					walls.append(Vector3(side*(width-.12-.73*i),3.27,4.17))
				var defenders: Array[Vector3] = [Vector3(0.,0.,8.),Vector3(side*3.3,0.,9.6),Vector3(-side*3.7,0.,9.5)]
				defenders[1 if shot=="High line" else 2]=Vector3(0.,0.,5.6)
				var plan := Shots.plan(contact,Vector3(side*3.8,Flight.FLOOR,12.5),30.,8.,defenders,walls)
				assert(plan.get("type")==shot and Shots.clears_tape(contact,plan.motion,gravity),str(plan))
				if shot=="Wipe block":
					assert(plan.target.x*side>walls[0].x*side and plan.target.y>=walls[0].y)
				elif shot=="Deep crosscourt":
					assert(plan.target.x*side<0. and plan.motion.length()>=23.4-.001)
	print("PASS mirrored high line, hard deep crosscourt and high hands against double and triple blocks")

func check_retreating_palm(driver: Node3D) -> void:
	# Captured from #509 at 13:12:51. The ball hits the palm while it is moving backward.
	driver.cpu_middle_attack=true
	driver.personalized_contact=true
	driver.inherited_quick_jump=true
	driver.pin_arrival=.478
	driver.clock=.416
	driver.stage_start=0.
	driver.swing_aim=Vector3(-4.58,.145,12.35)
	var contact := {"part":Palm.PALM,"point":Vector3(-1.87335,3.50809,3.25033),
		"reach":Vector3(-.16931,.66842,-.01560),"normal":Vector3(-.86610,.01982,.49947),
		"outward":Vector3(-.54621,.78040,.30436),"hand_velocity":Vector3(.47165,1.47557,-4.98715),
		"incoming":Vector3(2.83321,-1.57574,.41332)}
	assert(not driver.accepts_swing_contact(contact))
	var forward: Vector3 = driver.swing_aim-contact.point
	contact.normal=forward.normalized()
	contact.outward=contact.normal
	contact.hand_velocity=contact.normal*6.
	contact.reach=Vector3(0.,.55,.25)
	assert(driver.accepts_swing_contact(contact))
	driver.inherited_quick_jump=false
	print("PASS rejected #509's recorded retreating palm contact and accepted a forward drive")
