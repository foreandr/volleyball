extends "res://tools/check_transition_attacks.gd"

func run() -> void:
	seed(508)
	var page=load("res://scenes/block_defense_scenario.tscn").instantiate()
	var test_path := "user://scouting-check-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	page.roster_path=test_path+"-roster.cfg"
	root.add_child(page)
	page.set_process(false)
	await process_frame
	var game=page.game
	game.lab_incidents=false
	game.dig_incidents=false
	game.scouting.open(test_path+".cfg")
	var failures := check_adaptive_floor_defense(page)
	var hitter: int=game.feed_hitter
	var identity: String=game.scouting_id(hitter)
	var history: Dictionary=game.scouting.rows(identity)
	var reloaded=game.Scouting.new()
	reloaded.open(test_path+".cfg")
	if history.is_empty() or reloaded.rows(identity)!=history: failures+=1
	var entry: Vector3i=history.keys()[0] if not history.is_empty() else Vector3i.ZERO
	if entry.x!=2 or entry.y!=2 or history.is_empty(): failures+=1
	print("SCOUTING rows ",history," reload ",reloaded.rows(identity)==history)

	game.start_attack_plan(3,1,{"right":2},true,true)
	var attack_side: int=game.team(hitter)
	var court: Node3D=game.frames[attack_side]
	var lane: Vector3=game.attack_lane_for(hitter)
	var contact:=court.to_global(Vector3(lane.x,3.8,lane.z))
	var wipe_target:=court.to_global(Vector3(-3.0,.145,10.2))
	game.phase=game.Phase.LIVE
	game.flight_kind="set"
	game.origin=court.to_global(Vector3(-1.4,2.1,3.10))
	game.expected_hitter=hitter
	game.attackers[attack_side].rally_set_target=lane
	game.launch(contact,(wipe_target-contact)/.7+Vector3.UP*.35*game.Flight.GRAVITY,"spike",hitter)
	var blocker: int=game.front_middle(1-attack_side)
	if not game.can_touch(blocker,true): failures+=1
	game.launch(contact,Vector3.RIGHT*4.+Vector3.UP,"block",blocker)
	game.award(attack_side,"Out")
	if game.scouting.wipes(identity,2,2)!=1: failures+=1

	game.reset_match()
	var server: int=game.server_index()
	var player_id: String=game.scouting_id(server)
	var receivers: Array[int]=[]
	var starts: Array[Vector3]=[]
	for i in game.slots_for(1-game.team(server)):
		receivers.append(i)
		starts.append(game.players[i].position)
	var target:=Vector3(-3.2,.145,11.8)
	game.scouting.record_serve(player_id,target,true)
	game.scouting.record_serve(player_id,target,true)
	game.begin_point()
	var changed := 0
	for i in receivers.size():
		var index:=receivers[i]
		var moved: float=starts[i].distance_to(game.players[index].position)
		if moved>.001: changed+=1
		if moved>.65: failures+=1
	if changed==0: failures+=1
	print("SIXES PASSERS SHADED ",changed)

	game.match_clock+=.20
	var server_ring: Vector3=game.action_stamina_state()
	if int(server_ring.x)!=server or server_ring.y<.95: failures+=1
	var contact_player:=receivers[0]
	game.phase=game.Phase.LIVE
	game.launch(game.players[contact_player].global_position+Vector3.UP,Vector3.UP*3.,"pass",contact_player)
	game.match_clock+=.25
	var held: Vector3=game.action_stamina_state()
	var replay: Dictionary=game.replay.capture(game)
	var surname: String=game.PlayerRing.surname(game.players[contact_player])
	if int(held.x)!=contact_player or held.y<.95 or replay.action_stamina!=held or replay.stamina_name!=surname: failures+=1
	game.match_clock+=1.10
	if game.action_stamina_state().y<.99: failures+=1
	game.match_clock+=.50
	var fading: float=game.action_stamina_state().y
	if fading<=0. or fading>=1.: failures+=1
	game.match_clock+=.35
	if game.action_stamina_state().y!=0.: failures+=1
	page.open_game_plan(hitter)
	if not page.game_plan.visible or page.game_plan.athlete.selected<=0 or not page.game_plan.summary.text.contains("swings"): failures+=1
	var diagram=page.game_plan.diagram
	if diagram.kills.size()!=2 or diagram.positions.size()!=6 or diagram.sets.size()!=1: failures+=1
	else:
		if diagram.kills[0].count!=2 or diagram.kills[0].to.x>-4.30: failures+=1
		if not diagram.positions.any(func(spot: Dictionary): return spot.base.distance_to(spot.target)>.15): failures+=1
	game.scouting.record_set(identity,1,2,2)
	game.scouting.record(identity,2,2,Vector3.INF,3,1)
	game.scouting.record(identity,2,2,Vector3(-2.5,.145,11.5),0,2)
	page.game_plan._process(0.)
	if diagram.sets[0].count!=1 or diagram.sets[0].total!=1 or diagram.rate(diagram.sets[0].count,diagram.sets[0].total)!="100%": failures+=1
	if diagram.kills[0].count!=2 or diagram.kills[0].total!=5 or diagram.rate(2,5)!="40%": failures+=1
	var separate: Dictionary=game.scouting.rows(identity,2)
	if separate.size()!=1 or game.scouting.rows(identity,1)==separate: failures+=1
	page.game_plan.counts_toggle.button_pressed=true
	if diagram.visible or not page.game_plan.table.is_visible_in_tree(): failures+=1
	print("ACTION STAMINA after pass ",held," faded ",game.action_stamina_state().y," chart ",page.game_plan.summary.text)
	game.start_attack_plan(3,1,{"right":1},true,true)
	for attempt in 3: game.scouting.record_set(identity,1,2,2)
	game.phase=game.Phase.LIVE
	game.receiving_team=attack_side
	game.possession_team=attack_side
	game.touches=1
	var passer: int=game.first_on(attack_side)
	game.launch(court.to_global(Vector3(-1.4,1.2,3.10)),Vector3.UP*7.,"pass",passer)
	var defense := 1-attack_side
	for i in game.slots_for(defense): game.players[i].position=game.formation_home(i,true)
	for step in 55: game.position_defense(1./60.)
	var plan: Dictionary=game.scouting_coverage
	if not plan.get("predicted",false) or plan.get("hitter","")!=identity or plan.get("primary",-1)<0:
		failures+=1
	else:
		var pin_x: float=game.frames[defense].to_local(court.to_global(lane)).x
		var roles: Vector3i=game.pin_coverage_roles(defense,pin_x)
		for i in [roles.x,plan.primary]:
			var marker: Dictionary=plan.positions[i-game.first_on(defense)]
			var actual: Vector3=game.players[i].position
			if actual.distance_to(marker.target)>=actual.distance_to(marker.base): failures+=1
	if game.replay.capture(game).scouting_coverage!=plan: failures+=1
	print("PRE-SET SCOUTING forecast ",plan.get("predicted",false)," hitter ",plan.get("hitter","")," primary ",plan.get("primary",-1)," total failures ",failures)
	game.scouting.flush()
	for file in [page.roster_path,test_path+".cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit(failures)
