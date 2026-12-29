extends "res://tools/check_career_serve_contact.gd"

# A well-timed serve works from every part of the floor behind the end line.
func run() -> void:
	var page=await load_career_match()
	var g=page.game
	var bad:=0
	var total:=0
	for style in [1,2,3]:
		for x in [-10.5,-7.,0.,7.,10.5]:
			for z in [-7.8 if style==1 else -9.,-11.5,-15.1]:
				g.service_team=0
				g.setter_zones[0]=6
				g.begin_point()
				g.setter_zones[0]=6
				g.server_slot[0]=g.rotation_server(0)
				g.serve_style=style
				g.cpu_policy.current_jump_serve.clear()
				g.prepare_serve(style,Vector3(x,.04,z))
				var manual=g.manual.service
				manual.reset(g)
				manual.station=Vector3(x,.04,z)
				manual.spin=0 if style==3 else 3
				g.human.position=manual.station
				manual.button(g,style,true)
				var released:=false
				var note:="timeout"
				var jump:=0.
				var previous:Vector3=g.human.global_position
				for frame in 600:
					if not released and g.serve_pending and manual.clock>=manual.contact_time-.075 and (style<2 or manual.airborne):
						manual.button(g,style,false)
						released=true
					g.tick_match_step(1./60.,page.ground,false)
					jump=maxf(jump,previous.distance_to(g.human.global_position))
					previous=g.human.global_position
					if g.phase==g.Phase.LIVE and g.flight_kind=="serve":
						var land:Vector3=g.path_point(g.flight_end())
						var cross:=0.
						for i in 60:
							var p:Vector3=g.path_point(g.flight_end()*i/59.)
							if p.z<=g.Net.NET_Z: cross=p.x
						note="served net %s land (%.1f, %.1f) cross x %.1f"%[g.net_hit.get("kind","clear"),land.x,land.z,cross]
						for k in 60:
							g.tick_match_step(1./60.,page.ground,false)
							jump=maxf(jump,previous.distance_to(g.human.global_position))
							previous=g.human.global_position
						break
					if g.phase in [g.Phase.DEAD,g.Phase.FINISHED]:
						note="FAULT "+str(g.last_point.get("reason",""))
						break
				total+=1
				var fine:=note.begins_with("served net clear") and jump<.35
				bad+=int(not fine)
				print("SERVE ",style," from (%.1f, %.1f) "%[x,z],note," biggest step %.2f"%jump,"" if fine else "  <<<")
	# A foot fault lets the serve finish: whistle, contact, then a dead ball in flight.
	var whistles:=[0]
	g.foot_fault_called.connect(func(): whistles[0]+=1)
	for style in [1,2,3]:
		g.service_team=0
		g.setter_zones[0]=6
		g.begin_point()
		g.setter_zones[0]=6
		g.server_slot[0]=g.rotation_server(0)
		g.serve_style=style
		var at:=Vector3(0,.04,-5.1 if style==1 else -6.2)
		g.prepare_serve(style,at)
		var manual=g.manual.service
		manual.reset(g)
		manual.station=at
		g.human.position=at
		manual.button(g,style,true)
		var before:int=g.score[1]
		var released:=false
		whistles[0]=0
		var whistle_at:=-1
		var over_at:=-1
		var travelled:=0.
		var lowest:=INF
		for frame in 500:
			if not released and g.serve_pending and manual.clock>=manual.contact_time-.075 and (style<2 or manual.airborne):
				manual.button(g,style,false)
				released=true
			g.tick_match_step(1./60.,page.ground,false)
			if whistle_at<0 and whistles[0]>0: whistle_at=frame
			if over_at<0 and g.phase==g.Phase.DEAD:
				over_at=frame
			if over_at>=0:
				travelled=maxf(travelled,g.ball.global_position.distance_to(manual.struck_point if style>=2 else g.origin))
				var rig:Skeleton3D=g.human.skeleton
				lowest=minf(lowest,rig.get_bone_global_pose(rig.find_bone("hand_r")).origin.y-rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin.y)
				if frame>=over_at+50: break
		total+=1
		var fine:bool=whistles[0]==1 and whistle_at<over_at and manual.launched and g.last_point.get("reason")=="Foot fault" and g.score[1]==before+1 and travelled>6. and lowest<0. and g.human.position.y<.3
		bad+=int(not fine)
		print("SERVE foot fault ",style," whistle ",whistle_at," over ",over_at," launched ",manual.launched," ",g.last_point.get("reason")," ball went %.1f arm finished %.2f feet %.2f"%[travelled,lowest,g.human.position.y],"" if fine else "  <<<")
	# The wall behind the server stays solid from either end, even while it is hidden.
	for reversed in [false,true]:
		g.service_team=0
		g.setter_zones[0]=6
		g.begin_point()
		g.setter_zones[0]=6
		g.server_slot[0]=g.rotation_server(0)
		g.prepare_serve(3,Vector3(0,.04,-9.))
		g.manual.service.reset(g)
		page.set_court_ends(reversed)
		g.manual.service.station=Vector3(0,.04,-30.)
		g.tick_match_step(1./60.,page.ground,false)
		var body:Vector3=page.crowd_court.to_local(g.human.global_position)
		var clear:bool=page.ends_reversed==reversed and body.z>-15.85+.3 and body.z<19.35-.3
		total+=1
		bad+=int(not clear)
		print("SERVE wall switched ",reversed," stands at %.2f in the gym"%body.z,"" if clear else "  <<<")
	page.set_court_ends(false)
	# The drawn off arm swings back in the run-up, including right after another swing.
	var rig_:Skeleton3D=g.human.skeleton
	for style in [2,3]:
		rig_.set_meta("off_elbow_pull",.75)
		g.service_team=0
		g.setter_zones[0]=6
		g.begin_point()
		g.setter_zones[0]=6
		g.server_slot[0]=g.rotation_server(0)
		g.serve_style=style
		g.prepare_serve(style,Vector3(0,.04,-9.))
		var service=g.manual.service
		service.reset(g)
		service.station=Vector3(0,.04,-9.)
		g.human.position=service.station
		service.button(g,style,true)
		var furthest:=INF
		for frame in 400:
			g.tick_match_step(1./60.,page.ground,false)
			rig_.get_node("PracticeJointLimits")._process_modification()
			if service.plant.active and service.plant.elapsed<service.plant.load_duration():
				var reach:Vector3=rig_.global_basis*(rig_.get_bone_global_pose(rig_.find_bone("hand_l")).origin-rig_.get_bone_global_pose(rig_.find_bone("upperarm_l")).origin)
				furthest=minf(furthest,reach.dot(g.human.global_basis.z.normalized()))
			await process_frame
			if service.plant.active and service.plant.elapsed>=service.plant.load_duration(): break
		total+=1
		bad+=int(furthest>-.3)
		print("SERVE backswing ",style," left hand %.2f m behind the shoulder"%-furthest,"" if furthest<=-.3 else "  <<<")
	print("FAIL " if bad>0 else "PASS ",total-bad,"/",total," serves from anywhere")
	quit(int(bad>0))
