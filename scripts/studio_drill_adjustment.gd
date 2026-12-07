extends RefCounted

var motion:Node
var actor:Node3D
var rotations:Dictionary
var positions:Dictionary
var contact:int
var set_time:float=INF

func configure(player:Node3D,driver:Node,key:String) -> void:
	var config:=ConfigFile.new()
	var path:="user://studio_active_"+key+".cfg"
	if key in ["left","middle","right"] and FileAccess.file_exists("user://studio_active_spike.cfg"):
		path="user://studio_active_spike.cfg"
	if config.load(path)!=OK:return
	actor=player
	motion=driver
	contact=int(config.get_value("pose","contact",85))
	rotations=config.get_value("pose","rotations",{})
	positions=config.get_value("pose","positions",{})
	if driver!=null and (not rotations.is_empty() or not positions.is_empty()):
		actor.skeleton.set_meta("studio_adjustment",self)

func apply(rig:Skeleton3D,remember:=false) -> Dictionary:
	var before:Dictionary={}
	var time:=set_time
	if motion!=null:
		if not motion.enabled or motion.setter!=actor:return before
		time=motion.clock-motion.stage_start
		if motion.stage==motion.Stage.SET:time-=motion.pin_arrival
		elif motion.stage!=motion.Stage.HIT:return before
	if not is_finite(time):return before
	var frame:=contact+time*60.
	var i:=floori(frame)
	var weight:=frame-i
	for joint:String in rotations:
		var keys:Dictionary=rotations[joint]
		if not keys.has(i) and not keys.has(i+1):continue
		var id:=rig.find_bone(joint)
		if id<0:continue
		if remember:before[id]=rig.get_bone_pose(id)
		var start:Quaternion=keys.get(i,Quaternion.IDENTITY)
		var offset:=start.slerp(keys.get(i+1,Quaternion.IDENTITY),weight)
		rig.set_bone_pose_rotation(id,(rig.get_bone_pose_rotation(id)*offset).normalized())
	for joint:String in positions:
		var keys:Dictionary=positions[joint]
		if not keys.has(i) and not keys.has(i+1):continue
		var id:=rig.find_bone(joint)
		if id<0:continue
		if remember and not before.has(id):before[id]=rig.get_bone_pose(id)
		var start:Vector3=keys.get(i,Vector3.ZERO)
		rig.set_bone_pose_position(id,rig.get_bone_pose_position(id)+start.lerp(keys.get(i+1,Vector3.ZERO),weight))
	return before
