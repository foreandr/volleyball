extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	seed(1234)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	var g=page.game
	page.set_process(false)
	await process_frame
	# S2, the saved route widths, fully rated setter.
	var stats=g.human.base_attributes.duplicate(true)
	for key in page.Profile.RATINGS: stats[key]=100
	stats.vertical_in=page.Profile.MAX_VERTICAL
	g.human.apply_build(stats)
	for key in page.Profile.RATINGS: g.human.attributes[key]=100
	g.human.stamina.set_ratings(100,100)
	g.human.stamina.restore_full()
	g.size_attack_jump(g.attackers[0],0)
	page.swap_zone(2)
	g.manual.base_tempos.assign([0,0,1,0])
	g.manual.route_steps.assign([-1,-5,1,1])
	g.manual.tempo_slot=1
	var swings=[0,0]
	var valid:=true
	var low=[0.,0.]
	for r in 12:
		var lane=r%2
		g.manual.clear_input()
		g.begin_point()
		seed(444+r)
		# Isolate the wall after the serve switch.
		g.pending_pin_exchange.clear()
		for b in g.wall: g.players[b].position=g.formation_home(b,true)
		stage_pass(g,Vector3(-1.35+.27*(r%5),2.4,2.85-.21*(r%3)))
		var hitter=g.manual_play_hitter("pipe" if lane==0 else "right")
		var actor=g.players[hitter]
		var skill=35 if r%4<2 else 99
		actor.attributes["Attack jump"]=skill
		var target=g.stock_attack_lane(hitter)
		var stage=g.pin_staging(hitter,target)
		if skill==35: low[lane]=target.z
		else: valid=valid and target.z>low[lane]+.20
		valid=valid and stage.z<=g.Net.NET_Z-5.
		var start:=INF
		var plant:=INF
		var key=JOY_BUTTON_A if lane==0 else JOY_BUTTON_B
		call_play(g,key)
		var released=false
		for i in 250:
			if not released and g.manual.set_offset()>=-.008 and g.flight_kind=="pass":
				call_play(g,key,false)
				released=true
			g.step_match(1./60.,page.ground)
			if g.flight_kind=="set":
				if not is_finite(start): start=actor.position.z
				if actor.position.y<.10: plant=actor.position.z
			if g.flight_kind=="spike" or g.phase==g.Phase.DEAD: break
		var hit=g.flight_kind=="spike" and g.last_player==hitter
		if hit:
			swings[lane]+=1
			valid=valid and start<g.Net.NET_Z-3.8 and plant<g.Net.NET_Z-3. and actor.position.z>plant+.70
		print("REP ",r," skill ",skill," lane ",target.z," stage ",stage.z," start ",start," plant ",plant," body ",actor.position.z," hit ",hit," ",g.flight_kind)
	print("Pipe / C ",swings)
	quit(0 if valid and swings.min()>=5 else 1)

func call_play(game,physical: int, down:=true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index=physical
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty(): event.device=pads[0]
	event.pressed=down
	var accepted=game.manual.handle(event)
	assert(accepted)

func stage_pass(game, origin: Vector3) -> void:
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=1
	game.human.position=Vector3(origin.x,.04,origin.z)
	game.launch(Vector3(origin.x,1.2,origin.z-3.5),Vector3.UP*6.9+Vector3.BACK*(3.5/((6.9+sqrt(6.9*6.9-2.*game.Flight.GRAVITY*1.2))/game.Flight.GRAVITY)),"pass",1)
	game.rally_setter=0
