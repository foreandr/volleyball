extends SceneTree
class Server extends Node:
	var height_cm=185
	func effective_rating(_key): return 65.

func _initialize():
	run.call_deferred()

func run():
	var Rules=load("res://scripts/serve_rules.gd")
	var Flight=load("res://scripts/pass_flight.gd")
	var Net=load("res://scripts/net_collision.gd")
	var Policy=load("res://scripts/cpu_policy.gd")
	seed(4217)
	var policy=Policy.new()
	var player=Server.new()
	var failures=0
	for style in [1,2]:
		var camp=load("res://scripts/receive_cpu_serves.gd").new()
		camp.cpu_serve=style
		camp.spin_selection=3
		var shot=load("res://scripts/jump_float_serve.gd").new()
		var counts=[0,0,0,0]
		for i in 500:
			var aim:Vector3
			if style==1:
				aim=camp.cpu_serve_target()
			else:
				var choice=policy.choose_jump_serve("test",player)
				for attempt in 100:
					if choice.flight==3:break
					choice=policy.choose_jump_serve("test",player)
				aim=Vector3(randf_range(-3.6,3.6),Flight.FLOOR,Rules.cpu_float_target_z(choice.short))
				policy.observe_jump_serve(1. if choice.short else .45)
			shot.origin=Vector3(0,2.95,-4.6)
			shot.target=aim
			shot.test_speed_mps=randf_range(15.,19.)*Rules.float_depth_power(aim)
			shot.velocity=shot.aimed_velocity(shot.origin)
			shot.planned_duration=Flight.landing_time(shot.origin,shot.velocity)
			shot.begin_serve_curve()
			var depth=shot.flight_point(shot.planned_duration).z-Net.NET_Z
			var at_net=shot.flight_point((Net.NET_Z-shot.origin.z)/shot.velocity.z)
			if at_net.y<Net.NET_TOP+Net.RADIUS or depth>9. or depth<0.: counts[3]+=1
			elif depth<3.5:counts[0]+=1
			elif depth<6.5: counts[1]+=1
			else:counts[2]+=1
		print("FLOAT ",style," short/mid/deep/net or long ",counts)
		if counts[0]<10 or counts[0]>135 or counts[2]<220:failures+=1
		shot.free()
		camp.free()
	player.free()
	print("DEPTH FAILURES ",failures)
	quit(int(failures>0))
