extends SceneTree

func _initialize(): run.call_deferred()
func run():
	seed(2400)
	var Camp=load("res://scripts/serving_camp.gd")
	var hand := Vector3.UP*1.8
	var contact := Vector3.UP*3.45
	var rise:float=Camp.jump_toss_apex(0,hand,contact)-hand.y
	assert(is_equal_approx(Camp.jump_toss_apex(0,hand,contact,true)-hand.y,2.*rise))
	assert(is_equal_approx(Camp.jump_toss_apex(1,hand,contact,true),Camp.jump_toss_apex(1,hand,contact)))
	var spin=Camp.TECHNIQUES[0].new()
	root.add_child(spin)
	spin.velocity=Vector3.BACK*20.
	for mode in [0,1,2]:
		Camp.configure_serve_curve(spin,contact,80.,0,mode,.2,0.)
		spin.begin_serve_curve()
		var normal:Vector3=spin.serve_curve_offset(.5,1.)
		Camp.configure_serve_curve(spin,contact,80.,0,mode,.2,0.,true)
		spin.begin_serve_curve()
		var boosted:Vector3=spin.serve_curve_offset(.5,1.)
		assert(is_equal_approx(boosted.x,4.*normal.x))
		assert(is_equal_approx(boosted.y,1.12*normal.y))
		assert(is_equal_approx(spin.reception_spin_rps(),spin.reception_spin_vector().length()))
		assert(spin.serve_curve_offset(1.,1.).is_zero_approx())
		assert(absf(boosted.x)>1. if mode!=0 else is_equal_approx(spin.reception_spin_rps(),16.))
	spin.compact_toss=true
	spin.use_spin_clearance=true
	spin.apply_spin_rating(100.)
	for mode in [0,1,2]:
		var high:=Vector3(0,4.05,-6.)
		Camp.configure_serve_curve(spin,high,135.,0,mode,.12,0.,true)
		Camp.strike_serve(spin,high,Vector3(0,.145,12.),0.,false,true,100.)
		var peak:=0.
		for i in 101: peak=maxf(peak,spin.flight_point(spin.planned_duration*i/100.).y)
		print("PASS serve mode ",mode," peak ",peak," speed ",spin.velocity.length()*3.6)
		assert(peak<=high.y+.12 and spin.net_hit.is_empty())
	var serve_origin:=Vector3(0,3.3,-7.8)
	var speeds:Array[float]=[]
	for rating in [40.,92.]:
		spin.apply_spin_rating(rating)
		Camp.configure_serve_curve(spin,serve_origin,20.+.6*rating+.4*40.,0,0,.2,0.)
		Camp.strike_serve(spin,serve_origin,Vector3(0,.145,12.),0.,true,true,100.)
		speeds.append(spin.velocity.length()*3.6)
		assert(spin.net_hit.is_empty())
	assert(speeds[1]>speeds[0]+15.)
	print("PASS jump-spin pace at 40/92, arm and strength 40: ",speeds)
	spin.apply_spin_rating(0.)
	for early in [true,false]:
		for lane in [-3.,0.,3.]:
			var destination:=Vector3(lane,.145,10.)
			Camp.configure_serve_curve(spin,serve_origin,80.,0,0,.2,0.)
			Camp.strike_serve(spin,serve_origin,destination,-.35 if early else .16,true,true)
			assert(is_equal_approx(spin.velocity.length(),spin.aimed_velocity(serve_origin,1.).length()))
			assert(spin.velocity.slide(Vector3.UP).normalized().dot((destination-serve_origin).slide(Vector3.UP).normalized())>.999)
			if early: assert(spin.velocity.normalized().y>.22)
	print("PASS mistimed serves preserve full pace and swing lane")
	spin.free()
	print("PASS Cyclone Toss height, break and spin")
	for mode in [0,3]:
		var shot=Camp.TECHNIQUES[1 if mode==3 else 0].new()
		root.add_child(shot)
		var origin:=Vector3(-1.56,3.82,-7.89)
		for speed in [45.,50.,60.,105.]:
			for depth in [4.21,11.5]:
				var previous:float=0.
				for clearance in [.03,.20,1.5]:
					Camp.configure_serve_curve(shot,origin,speed,0,mode,clearance,0.)
					Camp.strike_serve(shot,origin,Vector3(2.5,.145,depth),0.,false,true)
					var peak:float=0.
					for i in 180: peak=maxf(peak,shot.flight_point(shot.planned_duration*i/179.).y)
					assert(peak<7. and shot.velocity.length()<=speed/3.6+.001)
					if depth>10. and speed>=50. and clearance>=.20:
						assert(shot.net_hit.is_empty())
						assert(shot.flight_point(shot.planned_duration).distance_to(Vector3(2.5,.145,depth))<.38)
					assert(peak>=previous-(.22 if mode==3 else .01))
					previous=peak
					if speed==50. and depth>10.: print("50 km/h mode ",mode," clearance ",clearance," peak ",peak," landing ",shot.flight_point(shot.planned_duration))
		shot.free()
	print("PASS low-pace serve trajectories")
	quit()
