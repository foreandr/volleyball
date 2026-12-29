extends "res://tools/check_career_pin_swings.gd"

func run():
	var role:="M2" if "--m2" in OS.get_cmdline_user_args() else "M1"
	var page=await load_career_match(role)
	var g=page.game
	g.external_point_reset=false
	g.set_spectator(false)
	var requests:=0
	var deliveries:=0
	var swings:=0
	var candidates:=0
	var staged:=0
	var trials:=0
	for zone in range(1,7):
		if g.Formation.zone(g.controlled_identity,zone) not in [2,3,4]: continue
		for attempt in 6:
			var button:int=[JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_B][attempt%3]
			seed(1729+zone*10+button)
			g.service_team=1
			g.setter_zones[0]=zone
			g.begin_point()
			assert(g.is_human(0) and g.front_middle(0)==0)
			g.phase=g.Phase.LIVE
			g.possession_team=0
			g.touches=1
			g.recoveries.clear()
			g.blocks.clear()
			var setter:int=g.lineup_roles[0].find(0)
			g.players[setter].position=Vector3(-1.35,.04,2.8)
			g.human.position=Vector3(.25,.04,1.25)
			var frame=g.frames[0]
			var start:=Vector3(0,1.35,-2.)
			var meet:=Vector3(-1.35,2.3,2.8)
			var t:=1.55
			var v:Vector3=(meet-start)/t+Vector3.UP*(t*.5*g.Flight.GRAVITY)
			g.launch(frame.to_global(start),frame.global_basis*v,"pass",g.lineup_roles[0].find(4))
			var event:=InputEventJoypadButton.new()
			event.button_index=g.manual.Xbox.physical(button)
			event.pressed=true
			g.manual.handle(event)
			assert(not g.called_this_pass and g.manual.attack_lane>=0)
			assert(not g.stage_human_attack(STEP,Vector2.RIGHT))
			assert(not g.can_set_to(setter,0,Vector3(-1.,2.,0.)))
			if attempt>=3:
				g.call_for_set()
			var accepted:bool=g.called_this_pass
			if g.set_call_used: requests+=1
			var options:Dictionary=g.rate_set_options(setter,meet)
			var candidate:Dictionary=options.get("candidates",{}).get("middle",{})
			if candidate.has("score"): candidates+=1
			assert(candidate.has("score")==g.set_call_used)
			var original:Vector3=g.human.position
			print("READ ",zone," ",button," human ",g.is_human(0)," role ",g.attack_route_for(0)," lane ",g.manual.attack_lane," setter ",g.rally_setter," middle ",candidate.get("reason","eligible"))
			for tick in 134:
				g.tick_match(STEP,page.ground)
				if g.flight_kind!="pass": break
			if original.distance_to(g.human.position)>.20: staged+=1
			if g.flight_kind=="set" and g.expected_hitter==0:
				if not g.set_call_used:
					push_error("Uncalled set")
					quit(1)
					return
				deliveries+=1
				var peak:float=g.human.position.y
				for tick in 120:
					if event.pressed and g.manual.attack_offset()>=-.008:
						event.pressed=false
						g.manual.handle(event)
						assert(g.manual.attack_release_valid())
					g.tick_match(STEP,page.ground)
					peak=maxf(peak,g.human.position.y)
					if g.flight_kind!="set" or g.phase!=g.Phase.LIVE: break
				if g.flight_kind=="spike" and g.last_player==0 and peak>.35 and not event.pressed and g.net_hit.is_empty(): swings+=1
				print("SWING peak ",peak," velocity ",g.velocity," net ",not g.net_hit.is_empty())
			print("RESULT ",g.flight_kind," ",g.expected_hitter," ",g.set_decision)
			event.pressed=false
			g.manual.handle(event)
			trials+=1
	print("SUMMARY ",trials," candidates ",candidates," staged ",staged," deliveries ",deliveries," swings ",swings)
	quit(int(trials!=18 or candidates!=requests or staged!=18 or deliveries==0 or swings!=deliveries))

const STEP:=1./60.
