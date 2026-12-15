extends "res://tools/check_second_spike.gd"
func run():
	var existing:=Node.get_orphan_node_ids()
	seed(1234)
	change_scene_to_file("res://scenes/setting_from_one.tscn")
	await scene_changed
	var page=current_scene
	var g=page.game
	page.set_process(false)
	var pad=g.manual
	var fail:=0
	for rb_first in [false,true]:
		for release_rb in [false,true]:
			pad.clear_input()
			g.practice_zone=4
			g.begin_point()
			stage_pass(g,Vector3(-1.5,2.4,2.9))
			g.human.position.z-=1.4
			for i in 15:g.step_match(1./60.,page.ground)
			var rb=pad.Xbox.physical(JOY_BUTTON_RIGHT_SHOULDER)
			var x=pad.Xbox.physical(JOY_BUTTON_X)
			call_play(g,rb if rb_first else x)
			call_play(g,x if rb_first else rb)
			# The release and both presses can land between two simulation ticks.
			var released_at:float=g.elapsed
			call_play(g,x,false)
			if release_rb:call_play(g,rb,false)
			g.step_match(1./60.,page.ground)
			var driver=g.attackers[0]
			var expected:float=released_at-driver.pin_arrival+pad.Attack.RELEASE_LEAD+pad.Attack.GRADE_ADVANCE
			if not g.cpu_second_spike or pad.fake_set or pad.dump_call or not is_equal_approx(pad.spike_error,expected) or not is_finite(driver.approach_released_at):fail+=1
	print("FAILURES ",fail)
	await finish_test(fail,existing)
