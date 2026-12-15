extends "res://tools/check_career_pin_swings.gd"

const BALL_RADIUS:=.105

func run() -> void:
	var page=await load_career_match()
	var g=page.game
	var successes:=0
	for style in [2,3]:
		for hand in [0,2]:
			for rate in [30,60,120]:
				g.service_team=1
				g.begin_point()
				g.external_point_reset=false
				g.cpu_policy.current_jump_serve={"toss":hand,"spin_toss":int(style==3),"short":false,"long_toss":false,"flight":0 if style==3 else 3}
				g.prepare_serve(style,Vector3(0,.04,-9.))
				g.external_point_reset=true
				g.start_serve()
				var actor=g.serve.player
				var rig:Skeleton3D=actor.skeleton
				var early_ticks:=0
				var first_overlap:=INF
				for tick in rate*8:
					g.tick_match_step(1./rate,page.ground,false)
					if g.phase==g.Phase.READY:
						assert(g.serve.ball.global_position.y<=6.52)
						var left:float=g.serve.contact_time()-g.serve.swing_time
						if left>=0. and left<.22:
							var distance:=hand_distance(rig,g.serve.ball.global_position)
							if distance<=BALL_RADIUS+.012:
								if not is_finite(first_overlap):first_overlap=tick
						continue
					if g.phase==g.Phase.LIVE and g.flight_kind=="serve":
						var center:Vector3=g.origin
						var gap:=hand_distance(rig,center)
						var crossed:bool=g.net_hit.is_empty() and g.frames[1].to_local(g.path_point(g.flight_end())).z>g.Net.NET_Z
						early_ticks=tick-int(first_overlap) if is_finite(first_overlap) else 0
						print("SERVE style=",style," toss=",hand," Hz=",rate," surface_gap_m=",gap-BALL_RADIUS," crossed=",crossed," lead_ms=",1000.*early_ticks/rate)
						if gap<=BALL_RADIUS+.025 and crossed and early_ticks<=1:successes+=1
					else:print("Serve ended before launch: ",g.last_point)
					break
	print("SERVE_CONTACT ",successes,"/12")
	page.queue_free()
	await process_frame
	quit(int(successes!=12))

func hand_distance(rig:Skeleton3D,center:Vector3) -> float:
	var before:Array[Transform3D]=[]
	for id in rig.get_bone_count():before.append(rig.get_bone_pose(id))
	rig.get_node("PracticeJointLimits").measured_joint_constraints()
	var wrist:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("hand_r")).origin)
	var gap:=INF
	for finger in ["index","middle","ring","pinky"]:
		var knuckle:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(finger+"_01_r")).origin)
		var tip:=rig.to_global(rig.get_bone_global_pose(rig.find_bone(finger+"_03_r")).origin)
		for start_end in [[wrist,knuckle],[knuckle,tip]]:
			gap=minf(gap,center.distance_to(Geometry3D.get_closest_point_to_segment(center,start_end[0],start_end[1])))
	for id in before.size():rig.set_bone_pose(id,before[id])
	return gap
