extends "res://scripts/indoor_practice.gd"

# Scenario only. Keep input, jump, hand pose, contact and recovery in shared play.
const CART_SPOT := Vector3(-.58,0.,9.0)
var opening := true

func camp_title() -> String:
	return "SETTING FROM ONE   /   CPU" if cpu_setting else "SETTING FROM ONE"

func reset_feed() -> void:
	if opening:
		opening=false
		cpu_setting=false
		var shift := CART_SPOT-rotation_drill.basket.position
		rotation_drill.basket.position=CART_SPOT
		for body in rotation_drill.stock: body.position+=shift
		coach.position=CART_SPOT+rotation_drill.FEED_SPOT
		distance=15.
		camera.fov=57.
	setter.position=GroundControls.BACK_RIGHT
	ground_velocity.erase(setter)
	rotation_drill.routes.velocities.erase(setter)
	coach_windup=0.
	next_release=maxf(next_release,clock+.85)
	super.reset_feed()
	catch_point.x=camp_receive_spot.x
	catch_point.z=camp_receive_spot.z
	var aim := camp_receive_spot-coach.position
	coach.rotation.y=atan2(aim.x,aim.z)
	var facing := coach.position-setter.position
	setter.rotation.y=atan2(facing.x,facing.z)

func choose_camp_toss() -> Vector3:
	var rng := rotation_drill.random
	var reach := clampf(6.2*camp_speed_scale()*1.43,5.,8.)
	for attempt in 48:
		var spot := Vector3(rng.randf_range(-4.,3.9),BASE.y,rng.randf_range(-1.1,2.22))
		var run := spot.distance_to(GroundControls.BACK_RIGHT)
		if run>=2.6 and run<=reach and spot.distance_to(last_camp_toss)>1.25:
			return spot
	return BASE

func camp_toss_rise(air_time: float) -> float:
	return clampf(super.camp_toss_rise(air_time),4.85,5.65)+rotation_drill.random.randf_range(0.,.35)

func apply_camera() -> void:
	place_practice_camera(gym.transform*Vector3(0.,2.75,1.)+camera_lead,distance)
