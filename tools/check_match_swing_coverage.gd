extends "res://tools/check_pin_attack_grid.gd"

func run() -> void:
	# The scene creates its players before the first per-pass seed is applied.
	seed(9000)
	change_scene_to_file("res://scenes/block_defense_scenario.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	page.game.instructions.clear()
	page.game.lab_incidents=false
	page.game.trace.close(0.)
	if "--lab-placement" not in OS.get_cmdline_user_args():
		page.game.external_point_reset=false
	var totals:Dictionary={}
	var incomplete:=0
	var contacts_by_route:Dictionary={}
	var emergency_pin_contact:=false
	for route in ["left","right","pipe","middle"]:
		for phase in ["receive","transition"]:
			for system in [true,false]:
				for tempo in (2 if route=="middle" else 4):
					var rotation:=1+(tempo+int(system)+int(phase=="transition"))%6
					var start:=(rotation+tempo)%6
					var result:=run_case(page,route,system,tempo,rotation,start,phase)
					print("SWING ",route," ",JSON.stringify(result))
					totals[result.outcome]=totals.get(result.outcome,0)+1
					if result.outcome=="contact":
						contacts_by_route[route]=true
						if result.swing_phases!=[0,1,2,3]:incomplete+=1
						if route=="right" and phase=="receive" and system and tempo==3:
							emergency_pin_contact=true
	print("COVERAGE ",JSON.stringify(totals)," contacts without four recorded phases=",incomplete)
	page.queue_free()
	await process_frame
	var completed:int=totals.get("contact",0)+totals.get("no_pin_set",0)
	quit(int(completed!=56 or contacts_by_route.size()!=4 or incomplete>0 or not emergency_pin_contact))
