extends RefCounted

var rig:Skeleton3D
var targets:Array[MeshInstance3D]=[]
var material:ShaderMaterial
var part:String
var side:String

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
	side="l" if event.side==0 else "r"
	material.set_shader_parameter("strength",.83*(1.-smoothstep(.12,.46,age)))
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
		"upper arm":
			a=joint("upperarm_"+side)
			b=joint("lowerarm_"+side)
			radius=.13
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
	material.set_shader_parameter("start_point",a)
	material.set_shader_parameter("end_point",b)
	material.set_shader_parameter("radius",radius)
