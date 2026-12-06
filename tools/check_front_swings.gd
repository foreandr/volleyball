extends "res://tools/check_pin_attack_grid.gd"

func palm_depth(actor:Node3D) -> float:
	var rig=actor.skeleton
	var r=rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin
	var l=rig.get_bone_global_pose(rig.find_bone("upperarm_l")).origin
	var up=rig.get_bone_global_pose(rig.find_bone("neck_01")).origin-rig.get_bone_global_pose(rig.find_bone("spine_03")).origin
	var palm=rig.get_bone_global_pose(rig.find_bone("middle_01_r")).origin
	return (palm-r).dot((l-r).cross(up).normalized())*rig.global_basis.y.length()
func dress(actor:Node3D,i:int) -> void:
	var p=actor.base_attributes.duplicate(true)
	p.name="QA %d"%i
	p.scouting_id="qa:%d"%i
	p.height_cm=170+i%37
	p.handedness="Left" if i%4<2 else "Right"
	p["Arm swing"]=40+i%56
	actor.apply_profile(p)

var minimum_attack_depth:=INF

func sample_attack(page:Node,actor:Node3D) -> void:
	for tick in 10:
		var depth:=palm_depth(actor)
		if depth<0.: print("Behind chest ",actor.display_name," frame ",tick," depth ",depth," shot ",page.game.attackers[1].rally_shot)
		minimum_attack_depth=minf(minimum_attack_depth,depth)
		page.game.tick_match_step(STEP,page.ground,false)

func run() -> void:
	change_scene_to_file("res://scenes/block_defense_scenario.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var game=page.game
	game.instructions.clear()
	game.lab_incidents=false
	game.trace.close(0.)
	var minimum_serve_depth:=INF
	for i in 100:
		seed(1357+i)
		game.service_team=(i/2)%2
		var actor=game.players[game.server_index()]
		dress(actor,i)
		game.prepare_serve(2+i%2,Vector3(0,.04,-8))
		var driver=game.serve
		for tick in range(-12,13):
			driver.pose(driver.contact_time()+tick*.012)
			if tick>=0: minimum_serve_depth=minf(minimum_serve_depth,palm_depth(actor))
	print("100 jump serves, minimum forward depth in metres ",minimum_serve_depth)
	var contacts:=0
	for i in 1200:
		var result:=run_case(page,"right" if i%2 else "left",true,2,1+i%6,(i/6)%6,"receive",dress.bind(i),sample_attack)
		if result.outcome=="contact":
			contacts+=1
			if contacts==100: break
	print(contacts," attacks, minimum forward depth in metres ",minimum_attack_depth)
	quit(0 if contacts==100 and minf(minimum_serve_depth,minimum_attack_depth)>0. else 1)
