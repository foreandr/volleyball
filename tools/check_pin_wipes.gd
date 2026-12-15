extends SceneTree

const Shots = preload("res://scripts/cpu_attack_shots.gd")

func _initialize():
	var failures:=0
	# Two position-four releases that missed the block and carried long.
	for sample in [
		[Vector3(4.17304,3.02746,3.18114),Vector3(-5.11501,-4.00510,34.75583),Vector3(4.03487,2.91456,4.12)],
		[Vector3(4.21065,2.96747,3.20073),Vector3(-7.75238,-5.23011,33.88731),Vector3(4.00034,2.82074,4.12)]
	]:
		var contact:Vector3=sample[0]
		var motion:Vector3=sample[1]
		var edge:Vector3=sample[2]
		for scale_:float in [.86,.94,1.,1.06]:
			var gravity:=Shots.Flight.GRAVITY+(Shots.Flight.spike_gravity(6.)-Shots.Flight.GRAVITY)*scale_
			if Shots.playable_drive(contact,motion,gravity): failures+=1
			for offset:float in [.36,.52]:
				var walls:Array[Vector3]=[edge-Vector3(offset,.04,0.),edge-Vector3(1.15,.04,0.)]
				for committed:Vector3 in [Vector3.ZERO,motion]:
					var plan:=Shots.plan(contact,edge,motion.length(),6.,[],walls,committed,false,0.,0.,true,false,true,false,0.,{},true,false,false,gravity)
					if plan.is_empty() or not Shots.playable_drive(contact,plan.motion,gravity):
						print("UNSAFE ",contact," ",plan)
						failures+=1
	print("PIN failures ",failures)
	quit(int(failures>0))
