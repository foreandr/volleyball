extends "res://tools/check_career_pin_swings.gd"

func press(m,down:bool):
	var event:=InputEventJoypadButton.new()
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty(): event.device=pads[0]
	event.button_index=m.Xbox.physical(JOY_BUTTON_A)
	event.pressed=down
	m.handle(event)

func run():
	var page=await load_career_match()
	var g=page.game
	var m=g.manual
	var failures:=0
	for zone in [2,3,4,1,5,6]:
		for mode in ["own","incoming","held","approach","deep","pipe"]:
			g.setter_zones[0]=zone
			g.service_team=1
			g.begin_point()
			var setter=g.lineup_roles[0].find(0)
			g.lineup_roles[0][setter]=g.lineup_roles[0][0]
			g.lineup_roles[0][0]=0
			g.phase=g.Phase.LIVE
			g.blocks.clear()
			g.recoveries.clear()
			g.human.position=Vector3(0,.04,3.45)
			g.possession_team=0
			g.touches=1
			var side:=0 if mode=="incoming" else 1
			var frame=g.frames[side]
			var start=frame.to_global(Vector3(0,1.2,6. if mode=="deep" else 5.))
			var end=frame.to_global(Vector3(0,3.15,4.))
			var from=1 if side==1 else g.first_on(1)
			if mode=="held":
				g.flight_kind="serve"
				press(m,true)
			if mode=="pipe":
				g.launch(Vector3(0,1,1),Vector3(0,6,2),"pass",1)
				g.rally_setter=0
				g.cpu_choice=0
			else:
				g.launch(start,(end-start)/.65+Vector3.UP*4.905*.65,"free",from)
				g.overpass_flight=g.flight_number
				g.possession_team=1-side
				g.players[g.front_middle(1)].position=Vector3(0,.04,3.55)
				g.position_overpass(1./60.)
			if mode=="approach": g.human.position.z=1.
			if mode!="held": press(m,true)
			g.human.position.z=3.45
			m.jump_if_ready()
			var charged:bool=m.load_block.charging
			var role=m.owners.get(JOY_BUTTON_A,"")
			if charged: m.load_block.update(g.human,.16,1.,true)
			press(m,false)
			var want:bool=zone in [2,3,4] and mode not in ["pipe","deep"]
			if charged!=want or g.blocks.has(0)!=want or (mode=="pipe" and role!="set"):
				print("FAIL ",zone," ",mode," ",role," ",charged," ",g.blocks.has(0))
				failures+=1
	print("Manual overpass failures ",failures)
	quit(int(failures>0))
