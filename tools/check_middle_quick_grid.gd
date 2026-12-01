extends SceneTree

const REP_COUNT := 50
const STEP := 1. / 60.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://scenes/block_defense_scenario.tscn")
	await scene_changed
	var page := current_scene
	page.set_process(false)
	page.game.instructions.clear()
	var from_serve := "--from-serve" in OS.get_cmdline_user_args()
	var successes := [0,0]
	for tempo in 2:
		for rep in REP_COUNT:
			if run_rep(page,tempo,rep,from_serve): successes[tempo]+=1
	print("Middle quicks ", "from serve" if from_serve else "from pass", ": ",successes[0],"/50 zeros, ",successes[1],"/50 ones")
	quit(0 if successes==[REP_COUNT,REP_COUNT] else 1)

func run_rep(page: Node,tempo:int,rep:int,from_serve:bool) -> bool:
	var game = page.game
	seed(2000+rep)
	game.set_peaks={"middle/0":3.10} if rep%2==0 else {}
	game.start_attack_plan(3,1,{"middle":tempo},true)
	var hitter: int=game.feed_hitter
	var width := float(rep%10)/9.
	var depth := float(floori(rep/10.)%5)/4.
	game.pass_target=Vector3(lerpf(-4.10,4.10,width),.04,lerpf(2.75,3.35,depth))
	game.pass_apex=lerpf(3.60,6.80,float((rep*17)%REP_COUNT)/(REP_COUNT-1))
	if not from_serve: launch_pass(game,hitter)
	var received := false
	var set_flight := -1
	for tick in 570:
		game.tick_match(STEP,page.ground)
		received=received or game.flight_kind=="pass"
		if set_flight<0 and game.flight_kind=="set" and game.released_route=="middle" and game.released_tempo==tempo:
			set_flight=game.flight_number
		if set_flight>=0 and game.flight_number>set_flight:
			var contact: Dictionary=game.attackers[1].strike_sample
			if game.flight_number==set_flight+1 and game.flight_kind=="spike" and game.last_player==hitter and not contact.is_empty():
				print("PASS tempo ",tempo," rep ",rep+1," pass ",game.pass_target," ",game.set_decision)
				return true
			break
		if game.phase==game.Phase.DEAD or (received and game.flight_kind in ["free","dump"]): break
	printerr("FAIL tempo ",tempo," rep ",rep+1," pass ",game.pass_target," flight ",game.flight_kind," received ",received," set released ",set_flight>=0," decisions ",game.set_decision," ",game.attack_decision)
	return false

func launch_pass(game:Node,hitter:int) -> void:
	var setter:int=game.first_on(1)+game.lineup_roles[1].find(0)
	var passer:int=game.first_on(1)+game.lineup_roles[1].find(5)
	var frame:Node3D=game.frames[1]
	var target:Vector3=game.pass_target+Vector3.UP*2.66
	var source:=Vector3(target.x*.20,1.25,-1.15)
	var motion:Vector3=game.Flight.target_velocity(source,{"position":Vector2(target.x,target.z),"height":game.pass_apex,"fit":"height","end_y":target.y},0.)
	game.phase=game.Phase.LIVE
	game.possession_team=1
	game.touches=1
	game.serve.moved_after_contact=true
	game.players[setter].position=Vector3(target.x,.04,target.z-.46)
	var across := -2.15 if target.x>0. else 2.15
	var lane := Vector3(clampf(target.x+across,-2.75,2.75),.065,3.18)
	game.players[hitter].position=game.middle_runway_start(game.pass_target,lane,lane-Vector3.BACK*1.60)
	game.launch(frame.to_global(source),frame.global_basis*motion,"pass",passer)
	game.feed_number=game.flight_number
	game.rally_setter=setter
	game.select_receiver()
