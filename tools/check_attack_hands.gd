extends "res://tools/check_pin_attack_grid.gd"

# Run with -- direct for 40 fixed attacks, -- full for 240 pass-to-hit plays,
# or -- pipes with the swing_coverage_roster fixture for the off-shoulder feeds.
func equip(actor,hand:String) -> void:
	var profile=actor.base_attributes.duplicate(true)
	profile.handedness=hand
	actor.apply_profile(profile)

func run() -> void:
	seed(9000)
	change_scene_to_file("res://scenes/block_defense_scenario.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	var g=page.game
	g.instructions.clear()
	g.lab_incidents=false
	g.trace.close(0.)
	g.external_point_reset=false
	var totals:={}
	var failures:=0
	var args=OS.get_cmdline_user_args()
	if "pipes" in args:
		for tempo in 2:
			for hand in ["Right","Left"]:
				var r=run_case(page,"pipe",true,tempo,3+tempo,3+2*tempo,"transition",equip.bind(hand))
				grade(g,r)
				r.route="pipe"
				r.hand=hand
				print("TRIAL ",JSON.stringify(r))
				if r.outcome!="contact": failures+=1
		print("PIPE failures ",failures)
		quit(int(failures>0))
		return
	for rep in (6 if "full" in args else 1):
		for tempo in 4:
			for route in ["left","middle","pipe","right","C"]:
				var rotation:=1+(rep+tempo)%6
				if route=="C" or route=="right":
					rotation=([2,3,4] if route=="C" else [1,5,6])[(rep+tempo)%3]
				for hand in ["Left","Right"]:
					if "net_cases" in args and str(rep)+route+str(tempo)+hand not in ["0left0Left", "0left0Right", "0pipe0Right", "1C0Left", "1C3Left", "2left3Right", "3left0Left", "3left1Left", "3right1Right", "3C1Left", "3left2Right", "3right3Right", "4right0Right", "4left1Left", "4left2Left", "4left2Right", "4C3Left", "5C3Left"]: continue
					if "retreat" in args and not (route=="right" and rep==1 and tempo==1): continue
					if "outlets" in args and (route not in ["left","right"] or rep%2==0): continue
					if "trace" in args and (hand=="Right" or not ((route=="left" and rotation==1 and rep==0) or (route=="middle" and tempo==0 and rotation==4))): continue
					if "focus" in args and not ((route=="left" and rotation==1) or (route=="middle" and tempo==0)): continue
					var r=direct(page,route,tempo,rotation,hand) if "direct" in args else run_case(page,"right" if route=="C" else route,true,tempo,rotation,(rep+2)%6,"receive" if rep%2==0 else "transition",equip.bind(hand))
					grade(g,r)
					r.route=route
					r.part=r.get("hand",-1)
					r.hand=hand
					totals[r.outcome]=totals.get(r.outcome,0)+1
					if hand!=r.actual_hand or r.outcome in ["fault","miss","swing_miss","plant_no_swing","no_plant","no_swing"]:
						failures+=1
					elif ("direct" in args or "retreat" in args) and (r.outcome!="contact" or r.carry<=.10):
						failures+=1
					print("TRIAL ",JSON.stringify(r))
	if totals.get("contact",0)==0: failures+=1
	print("TOTAL ",totals," failures ",failures)
	quit(int(failures>0))

# Force each requested tempo separately from the match AI's outlet substitutions.
func direct(page,route:String,tempo:int,rotation:int,hand:String) -> Dictionary:
	var g=page.game
	seed(909+rotation+tempo*10)
	var lane:="right" if route=="C" else route
	g.start_attack_plan(3,rotation,{lane:tempo},true)
	var i:int=g.feed_hitter
	var actor=g.players[i]
	equip(actor,hand)
	var f=g.frames[1]
	var setter:int=g.first_on(1)+g.lineup_roles[1].find(0)
	var pin:Vector3=g.attack_lane_for(i,rotation)
	var source:=Vector3(-1.25,2.72,2.8)
	if route=="middle": pin=Vector3(.25,.065,3.05)
	if route=="pipe": pin.z=1.37
	if route=="C": pin.z=1.55
	var reach:=3.15
	var peak:float=g.six_set_apex(source.y,reach,tempo)
	var motion:Vector3=g.attackers[1].set_toward_pin(source,pin,peak,minf(reach,peak-.15))
	actor.position=Vector3(pin.x+signf(pin.x)*(.66 if absf(pin.x)>2.5 else .18),.04,pin.z-(1.55 if tempo==0 else 2.3))
	actor.rotation.y=0.
	g.phase=g.Phase.LIVE
	g.serve.moved_after_contact=true
	g.possession_team=1
	g.flight_kind="pass"
	g.last_player=g.first_on(1)+2
	g.rally_setter=setter
	g.touches=2
	g.actual_tempo=tempo
	g.launch(f.to_global(source),f.global_basis*motion,"set",setter,0.,i,f.to_global(pin))
	var a=g.attackers[1]
	var takeoff:float=actor.position.z
	for tick in 200:
		if actor.position.y<=.055: takeoff=actor.position.z
		g.tick_match_step(STEP,page.ground,false)
		if g.flight_kind!="set" or g.phase!=g.Phase.LIVE: break
	var result:="contact" if g.flight_kind=="spike" and g.last_player==i and not a.strike_sample.is_empty() else "miss"
	return {"hand":a.strike_sample.get("part",-1),"actual_hand":actor.handedness,"rotation":rotation,"from_zone":0,"requested":tempo,"released":tempo,"outcome":result,"closest_hand_m":a.nearest_swing_palm if is_finite(a.nearest_swing_palm) else -1.,"carry":actor.position.z-takeoff,"apex":peak,"eta":a.pin_arrival}

func grade(g,r:Dictionary) -> void:
	if r.outcome!="contact": return
	var frame=g.frames[1]
	var end:Vector3=frame.to_local(g.flight_point(g.duration))
	r.landing=str(end)
	r.net=g.net_hit.get("kind","")
	r.info=g.attack_decision
	r.start=str(frame.to_local(g.origin))
	r.motion=str(frame.global_basis.inverse()*g.velocity)
	if r.net!="" or absf(end.x)>4.5 or end.z<=4. or end.z>13.:
		r.outcome="fault"
