extends SceneTree

func _initialize():
	var wall=load("res://scripts/match_block.gd").new()
	var radius=preload("res://scripts/net_collision.gd").RADIUS
	# Side-view reconstruction of frame 428. The ball crosses between
	# the arms below the collar and above the tape.
	for sign_x in [-1.,1.]:
		wall.shoulders.append(Vector3(sign_x*.28,2.9,4.4))
		wall.elbows.append(Vector3(sign_x*.34,2.94,4.08))
		wall.wrists.append(Vector3(sign_x*.34,3.02,3.76))
		wall.hands.append(Vector3(sign_x*.34,3.02,3.56))
	wall.body_chains=wall.body_geometry(wall.shoulders[0],wall.shoulders[1],Vector3(0,2.96,4.35),Vector3(0,3.12,4.32))
	var failures:=0
	for row in [[0.,2.65,4.0,"chest"],[.6,2.94,3.84,"forearm"],[.61,3.02,3.28,"fingertips"],[.69,3.02,3.28,"miss"],[.32,2.66,4.1,"shoulder"]]:
		var start=Vector3(row[0],row[1],row[2])
		var hit=wall.first_block_touch(start,start+Vector3.BACK*.55,radius)
		print(row[3]," -> ",hit.get("part","miss"))
		if hit.get("part","miss")!=row[3]: failures+=1
	print("Block coverage failures ",failures)
	quit(1 if failures else 0)
