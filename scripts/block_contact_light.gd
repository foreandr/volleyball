extends RefCounted

var rig:Skeleton3D
var targets:Array[MeshInstance3D]=[]
var material:ShaderMaterial
var part:String
var side:String
var paired:=false

func clear() -> void:
	if is_instance_valid(rig) and rig.skeleton_updated.is_connected(locate):
		rig.skeleton_updated.disconnect(locate)
	for mesh in targets:
		if is_instance_valid(mesh) and mesh.material_overlay==material: mesh.material_overlay=null
	targets.clear()
	rig=null

func display(players:Array,event:Dictionary,now:float) -> void:
	var index:int=event.get("actor",-1)
	var age:float=now-event.get("time",now)
	if index<0 or index>=players.size() or age<0. or age>=.46 or not StorySession.game_options.get_value("video","block_highlight",true):
		if not targets.is_empty(): clear()
		return
	if not material:
		material=ShaderMaterial.new()
		material.shader=preload("res://assets/gym/block_contact.gdshader")
	if rig!=players[index].skeleton:
		clear()
		rig=players[index].skeleton
		for mesh:MeshInstance3D in players[index].model.find_children("*","MeshInstance3D",true,false):
			if mesh.skin and not mesh.material_overlay:
				mesh.material_overlay=material
				targets.append(mesh)
		rig.skeleton_updated.connect(locate)
	part=event.part
	paired=event.side==-1
	side="r" if event.side==1 else "l"
	material.set_shader_parameter("paired",paired)
	material.set_shader_parameter("strength",.9*smoothstep(-.012,.048,age)*(1.-smoothstep(.12,.46,age)))
	locate()

func joint(bone:String) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone(bone)).origin)

func locate() -> void:
	if not is_instance_valid(rig): return
	var a:Vector3
	var b:Vector3
	var radius:=.105
	match part:
		"hand","fingertips":
			a=joint("hand_"+side)
			b=joint("middle_03_"+side)
			if part=="fingertips":
				a=a.lerp(b,.65)
				radius=.075
		"forearm":
			a=joint("lowerarm_"+side)
			b=joint("hand_"+side)
		"body":
			a=joint("pelvis")
			b=joint("neck_01")
			radius=.23
		"thigh","calf","foot":
			a=joint(part+"_"+side)
			b=joint({"thigh":"calf","calf":"foot","foot":"ball"}[part]+"_"+side)
		"upper arm":
			a=joint("upperarm_"+side)
			b=joint("lowerarm_"+side)
			radius=.13
		"chest":
			a=joint("neck_01")
			b=joint("spine_02")
			radius=.205
		"shoulder":
			a=joint("upperarm_"+side)
			b=a.lerp(joint("neck_01"),.5)
			radius=.14
		"neck":
			a=joint("neck_01")
			b=joint("Head")
		_:
			a=joint("Head")
			b=a+Vector3.UP*.12
			radius=.155
	if paired:
		material.set_shader_parameter("other_start",joint("lowerarm_r" if part=="forearm" else "hand_r"))
		material.set_shader_parameter("other_end",joint("hand_r" if part=="forearm" else "middle_03_r"))
	material.set_shader_parameter("start_point",a)
	material.set_shader_parameter("end_point",b)
	material.set_shader_parameter("radius",radius)
