extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(185)
	change_scene_to_file("res://scenes/block_defense_scenario.tscn")
	await scene_changed
	var page:=current_scene
	page.set_process(false)
	var g=page.game
	g.lab_incidents=false
	g.dig_incidents=false
	g.instructions.clear()
	var misses := 0
	for i in 15:
		if not test_pipe(page,i): misses+=1
	print("CROSSING PIPE GRID ",15-misses," / 15")
	quit(int(misses>0))

# The tracked #511 tempo-one set from 13:56:01.4, plus nearby release and runway variants.
func test_pipe(page:Node,i:int) -> bool:
	var profile := floori(i/5.)
	var g=page.game
	seed(185+i)
	g.start_feed(3,1,g.role_for_route("pipe",1),true,1,{"pipe":1})
	var hitter:int=g.feed_hitter
	var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
	var frame:Node3D=g.frames[1]
	g.phase=g.Phase.LIVE
	g.serve.moved_after_contact=true
	g.possession_team=1
	g.touches=2
	var height_offset: float = [0.,-.13,.12][profile]
	g.last_set_apex=4.07411276190476+height_offset
	g.actual_tempo=1
	g.players[hitter].position=Vector3(-.82578367+[-.22,-.11,0.,.11,.22][i%5],.04,-.64962006)
	g.players[hitter].rotation.y=-1.2941
	g.players[hitter].stamina.value=g.players[hitter].stamina.capacity()*.98015873
	var shift: float = [0.,-.15,.15][profile]
	var point := Vector3(3.695637+shift,1.8691+height_offset,3.016227)
	var motion := Vector3(-4.500435,6.5775,-1.729982)
	var target := Vector3(-.86941457+shift,.065,1.26140547)
	g.launch(frame.to_global(point),frame.global_basis*motion,"set",setter,1.,hitter,frame.to_global(target))
	var attack:Node3D=g.attackers[1]
	var flight:int=g.flight_number
	var legal_plant := true
	for t in 120:
		g.step_match(1./60.,page.ground)
		if g.flight_number!=flight or g.phase!=g.Phase.LIVE: break
		if attack.jump.active and attack.jump.elapsed<=attack.jump.load_duration():
			legal_plant=legal_plant and g.players[hitter].position.z<g.Net.NET_Z-3.
	var sample:Dictionary=attack.strike_sample
	var playable:bool=legal_plant and g.flight_kind=="spike" and g.last_player==hitter and not sample.is_empty() and g.net_hit.is_empty()
	playable=playable and (i!=2 or (sample.get("part",-1)==0 and g.velocity.length()*3.6>=40.))
	playable=playable and g.CpuShots.clears_tape(frame.to_local(g.origin),frame.global_basis.inverse()*g.velocity,g.Flight.spike_gravity(g.spin))
	print("CASE ",i," ",playable," ",g.flight_kind," ",g.attack_decision," ",g.net_hit.get("kind",""))
	return playable
