extends "res://tools/check_career_pin_swings.gd"

const Adjustment = preload("res://scripts/studio_drill_adjustment.gd")
const OFFSET := Vector3(.004,.002,0.)
var failures:=0

class ObserveAdjustment extends RefCounted:
	var source
	var arm_before:Quaternion
	var sampled:=false

	func apply(rig:Skeleton3D,remember:=false) -> Dictionary:
		arm_before=rig.get_bone_pose_rotation(rig.find_bone("upperarm_r"))
		sampled=true
		return source.apply(rig,remember)

# Inject a recognizable edit without writing to the player's equipped animation.
func check_pose(actor:Node3D, at:float, serving:bool) -> void:
	var rig:Skeleton3D=actor.skeleton
	failures+=1
	assert(rig.has_meta("studio_adjustment"))
	var edit=rig.get_meta("studio_adjustment")
	assert(is_equal_approx(edit.set_time,at))
	var id:=rig.find_bone("hand_r")
	var arm:=rig.find_bone("upperarm_r")
	var original:=rig.get_bone_pose(id)
	var arm_rotation:=rig.get_bone_pose_rotation(arm)
	var restore:Dictionary=edit.apply(rig,true)
	assert(restore.has(id))
	assert(rig.get_bone_pose_position(id).is_equal_approx(original.origin+OFFSET))
	var frame:=clampf(85.+at*60.,-300.,299.)
	var expected:=Quaternion(Vector3.RIGHT,deg_to_rad((8. if serving else -8.)+frame*.02))
	assert((arm_rotation.inverse()*rig.get_bone_pose_rotation(arm)).angle_to(expected)<.001)
	rig.set_bone_pose_rotation(arm,arm_rotation)
	rig.set_bone_pose(id,original)
	var saved:Array[Transform3D]=[]
	for bone in rig.get_bone_count():saved.append(rig.get_bone_pose(bone))
	var limits=rig.get_node("PracticeJointLimits")
	var observer:=ObserveAdjustment.new()
	observer.source=edit
	rig.set_meta("studio_adjustment",observer)
	limits.measured_joint_constraints()
	rig.set_meta("studio_adjustment",edit)
	assert(observer.sampled)
	assert((observer.arm_before*expected).normalized().angle_to(rig.get_bone_pose_rotation(arm).normalized())<.001)
	assert(rig.get_bone_pose_position(id).is_equal_approx(original.origin+OFFSET))
	for bone in saved.size():rig.set_bone_pose(bone,saved[bone])
	failures-=1

func run() -> void:
	if not OS.is_debug_build():
		push_error("Animation regression checks require a Godot editor or debug build with assertions enabled")
		quit(1)
		return
	var page=await load_career_match()
	var g=page.game
	var disk_mode:="--isolated-equipped-edit" in OS.get_cmdline_user_args()
	if disk_mode and OS.get_user_data_dir().simplify_path()!=OS.get_environment("SWING_TEST_USER_DIR").replace("\\","/").simplify_path():
		push_error("Refusing to modify animation files outside the test profile")
		quit(1)
		return
	Adjustment.active_curves.clear()
	for serving in [false,true]:
		var fixture=Adjustment.new()
		fixture.contact=85
		fixture.positions={"hand_r":{}}
		fixture.rotations={"upperarm_r":{}}
		for frame in range(-300,301):
			fixture.positions.hand_r[frame]=OFFSET
			fixture.rotations.upperarm_r[frame]=Quaternion(Vector3.RIGHT,deg_to_rad((8. if serving else -8.)+frame*.02))
		if disk_mode:
			var config:=ConfigFile.new()
			for field in ["contact","positions","rotations"]:config.set_value("pose",field,fixture.get(field))
			assert(config.save("user://studio_active_%s.cfg"%("serve" if serving else "spike"))==OK)
		else:
			for key in (["serve"] if serving else ["left","middle","right"]):Adjustment.active_curves[key]=fixture
	for side in 2:
		g.service_team=side
		g.cpu_policy.current_jump_serve.clear()
		for style in [2,3]:
			g.prepare_serve(style,Vector3(0,.04,-8))
			var driver=g.serve
			for dt in [-.45,-.08,0.,.08]:
				driver.pose(driver.contact_time()+dt)
				check_pose(driver.player,dt,true)
	var manual=g.manual.service
	manual.clock=.9
	manual.contact_time=1.
	manual.plant.begin(g.human,Vector2.DOWN,g.human.position,.282,.75,3,false,.94,false,.38)
	manual.plant.release()
	manual.jump_pose(g,1./60.,false)
	check_pose(g.human,-.1,true)
	for side in 2:
		var attack=g.attackers[side]
		var actor=g.players[g.first_on(side)]
		for x in [-3.,0.,3.]:
			var pin:=Vector3(x,2.85,3.)
			attack.start_set(actor,Vector3(0,2.,1.),Vector3(x,4.,2.),pin,Vector3(0,0,12.),0.,false)
			attack.tick_attack(1./60.)
			check_pose(actor,attack.clock-attack.stage_start-attack.pin_arrival,false)
	change_scene_to_file("res://scenes/serve_attack_lab.tscn")
	await scene_changed
	var lab=current_scene
	lab.set_process(false)
	var serve_seen:=false
	var attack_seen:=false
	for tick in 1200:
		lab._process(1./60.)
		for driver in [lab.attack,lab.spike]:
			if driver.enabled and driver.stage==driver.Stage.HIT and driver.clock-driver.stage_start<.15:
				check_pose(driver.setter,driver.clock-driver.stage_start,driver==lab.attack)
				if driver==lab.attack:serve_seen=true
				else:attack_seen=true
		if serve_seen and attack_seen:break
	assert(serve_seen and attack_seen)
	Adjustment.active_curves.clear()
	if failures==0:print("PASS drill and career final wrist poses include the equipped offset")
	quit(0 if failures==0 else 1)
