extends "res://tools/check_career_pin_swings.gd"

func run():
	var page=await load_career_match()
	var g=page.game
	var failures:=0
	var cam=page.camera
	var base:float=page.camera_settings["Field of view"]
	var a:Vector3=cam.to_global(Vector3(-1.,0.,-10.))
	var b:Vector3=cam.to_global(Vector3(1.,0.,-10.))
	if page.toss_fov_extra(a,b,1.)!=0.: failures+=1
	if page.toss_fov_extra(a,b,18.)<=0.: failures+=1
	g.service_team=0
	for rotation in [1,6]:
		g.setter_zones[0]=rotation
		g.begin_point()
		for style in [2,3]:
			g.serve_style=style
			g.prepare_serve(style)
			if g.is_human(g.server_index()): g.manual.service.reset(g)
			g.start_serve()
			page.set_match_camera("Field of view",8.,false)
			for tick in 90: page.follow_home_toss(1./60.)
			print("LENS narrow ",rotation," ",style," human ",g.is_human(g.server_index())," ",cam.fov)
			if cam.fov<=8.: failures+=1
			g.serve_pending=false
			for tick in 80: page.follow_home_toss(1./60.)
			page.set_match_camera("Field of view",base,false)
			g.serve_pending=true
			var extra:float=page.home_toss_extra()
			for tick in 90: page.follow_home_toss(1./60.)
			print("LENS ",rotation," ",style," extra ",extra," fov ",cam.fov)
			if not is_equal_approx(cam.fov,base+extra): failures+=1
			g.serve_pending=false
			for tick in 80: page.follow_home_toss(1./60.)
			if not is_equal_approx(cam.fov,base): failures+=1
	print("FAILURES ",failures)
	quit(int(failures>0))
