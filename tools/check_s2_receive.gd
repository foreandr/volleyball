extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var accuracy=preload("res://scripts/reception_accuracy.gd")
	for skill in [50.,96.,100.]:
		assert(accuracy.serve_receive_radius(125./3.6,skill)>accuracy.serve_receive_radius(85./3.6,skill))
	seed(110)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	page.set_process(false)
	page.swap_zone(2)
	var g=page.game
	var clean:=0
	var passes:=0
	var deep:=0
	var count:=24
	for i in count:
		seed(110+i)
		g.begin_point()
		g.start_serve()
		var speed:=0.
		for tick in 300:
			g.step_match(1./60.,page.ground)
			if g.phase==g.Phase.LIVE and g.flight_kind=="serve":
				speed=g.velocity.length()*3.6
			if g.flight_kind=="pass" and speed>0.:
				var at=g.path_point(g.arrival(2.2))
				var gap=(at-g.SETTER_BASE).slide(Vector3.UP).length()
				if gap<=1.25: clean+=1
				if at.z<g.Net.NET_Z-3.: deep+=1
				passes+=1
				print("RX ",i," speed ",speed," gap ",gap," at ",at)
				break
			if g.phase==g.Phase.DEAD or (speed>0. and g.flight_kind!="serve"): break
	print("TOTAL ",count," passes ",passes," on target ",clean," deep ",deep)
	quit(0 if passes>=12 and clean>0 and clean<passes*.6 and deep>=2 else 1)
