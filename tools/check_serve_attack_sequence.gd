extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	change_scene_to_file("res://scenes/serve_attack_lab.tscn")
	await scene_changed
	var p=current_scene
	p.set_process(false)
	var routes={}
	for hitter in p.hitters:
		if hitter.animator.callback_mode_process!=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			push_error("Idle playback can overwrite the attack pose before rendering")
			quit(1)
			return
	var hits=0
	var passes=0
	for tick in 6000:
		var before=p.phase
		var n=p.rep
		p._process(1./60.)
		if before!=p.phase:
			if p.phase=="hit":
				hits+=1
				routes[Vector2i(p.lane,p.zone)]=true
				if p.receiving_side.to_global(p.hit_from).distance_to(p.driver.ball.global_position)>.01:
					push_error("Ball jumped at attack contact")
					quit(1)
					return
			var offset:Vector3=p.receiving_side.to_local(p.driver.ball.global_position)-p.target
			if p.phase=="reset": print("Landing ",p.receiving_side.to_local(p.driver.ball.global_position))
			if p.phase=="reset" and (absf(offset.x)>p.Net.CourtDimensions.WIDTH/6. or absf(offset.z)>p.Net.CourtDimensions.HALF_LENGTH/6.):
				print("Target offset ",offset," lane ",p.lane," zone ",p.zone)
				push_error("Shot missed called target")
				quit(1)
				return
			if p.phase=="pass": passes+=1
			print("REP ",n," ",before," -> ",p.phase," ",p.readout.text)
		if n!=p.rep and p.rep>=10: break
	print("HITS ",hits," PASSES ",passes)
	quit(0 if hits==9 and passes==9 and routes.size()==9 else 1)
