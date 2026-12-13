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
	g.begin_point()
	var b=g.front_middle(1)
	var actor=g.players[b]
	actor.position=Vector3(0.,.04,3.42)
	actor.rotation.y=0.
	for i in g.players.size():
		if i!=b: g.players[i].hide()
	page.catch_panel.hide()
	page.rotations[0].get_parent().hide()
	var cam=root.get_camera_3d()
	root.size=Vector2i(800,500)
	var helper=g.players[g.wall[0]]
	var failures:=0
	var render:bool=DisplayServer.get_name()!="headless"
	for lane in [-1.,1.,0.,.95,2.4]:
		actor.set_animation_mirror(lane<0.)
		var occupied:bool=lane==.95
		helper.visible=occupied
		helper.global_position=actor.global_position+Vector3.RIGHT*.85
		var wall=load("res://scripts/match_block.gd").new()
		wall.jump_height=.68
		wall.square_block=true
		wall.aggressive_press=true
		wall.net_heading=0.
		wall.begin(actor)
		var best:=0.
		var reach:=0.
		var tilt:=0.
		for tick in 72:
			var pos=Vector3(lane,2.98,3.35)
			g.ball.global_position=pos
			wall.read_air_lane(pos,[actor,helper],Vector3.ZERO)
			wall.read_cpu_hands(pos,Vector3.ZERO,1./60.)
			if not wall.step(1./60.,pos): break
			if tick>=22 and tick<=37:
				if tick==30: tilt=((wall.shoulders[0]+wall.shoulders[1])*.5-actor.global_position).x*signf(lane)
				reach=maxf(reach,wall.reach.length())
				for tip in wall.hands:
					if tip.y>g.Net.NET_TOP: best=maxf(best,(tip.x-actor.global_position.x)*signf(lane))
			if render and lane==-1.:
				await process_frame
				if tick in [4,14,22,30,38,46,56]:
					for side in 2:
						cam.global_position=Vector3(3.,3.2,3.3) if side else Vector3(0.,3.2,1.1)
						cam.look_at(Vector3(0.,2.45,4.5))
						await RenderingServer.frame_post_draw
						root.get_texture().get_image().save_png("res://work/kong%d_%02d.png"%[side,tick])
		print("LANE ",lane," reach ",reach," extent ",best," tilt ",tilt)
		if absf(lane)==1.:
			if best<.80 or reach<.8 or tilt<.02: failures+=1
		elif reach>.05: failures+=1
	print("KONG failures ",failures)
	quit(1 if failures else 0)
