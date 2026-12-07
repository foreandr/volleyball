extends RefCounted

var motion:Node
var actor:Node3D
var rotations:Dictionary
var positions:Dictionary
var contact:int

func configure(player:Node3D,driver:Node,key:String) -> void:
	var config:=ConfigFile.new()
	if config.load("user://studio_active_"+key+".cfg")!=OK:return
	actor=player
	motion=driver
	contact=int(config.get_value("pose","contact",85))
	rotations=config.get_value("pose","rotations",{})
	positions=config.get_value("pose","positions",{})
	if not rotations.is_empty() or not positions.is_empty():
		actor.skeleton.set_meta("studio_adjustment",self)

func apply(rig:Skeleton3D,remember:=false) -> Dictionary:
	var before:Dictionary={}
	if not motion.enabled or motion.setter!=actor:return before
	var time:float=motion.clock-motion.stage_start
	if motion.stage==motion.Stage.SET:time-=motion.pin_arrival
	elif motion.stage!=motion.Stage.HIT:return before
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
