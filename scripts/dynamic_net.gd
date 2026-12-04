extends Node3D
const Net = preload("res://scripts/net_collision.gd")
const CELL_SIZE := .10
const CELLS := int(round(2.*Net.NET_HALF_WIDTH/CELL_SIZE))
const COLUMNS := CELLS+1
var mesh_node: MeshInstance3D
var tape_node: MeshInstance3D
var resting := false
var last_hit := -1

func _ready() -> void:
	name = "DynamicNet"
	mesh_node = MeshInstance3D.new()
	mesh_node.material_override=net_material(Color("25363a"))
	mesh_node.extra_cull_margin=2.
	add_child(mesh_node)
	tape_node = MeshInstance3D.new()
	tape_node.material_override=net_material(Color("f4eee1"))
	tape_node.extra_cull_margin=2.
	add_child(tape_node)
	build_mesh()

func sample(hit:Dictionary,time:float) -> void:
	var active:bool=not hit.is_empty() and hit.kind!="under" and time>=float(hit.time) and time<float(hit.release_time)+1.1
	if not active and resting: return
	resting=not active
	var material:=mesh_node.material_override as ShaderMaterial
	var tape:=tape_node.material_override as ShaderMaterial
	for surface:ShaderMaterial in [material,tape]:
		surface.set_shader_parameter("age",time-float(hit.time) if active else -1.)
	if not active: return
	var signature:=hash(hit)
	if signature==last_hit: return
	last_hit=signature
	var center:Vector3=hit.point
	for surface:ShaderMaterial in [material,tape]:
		surface.set_shader_parameter("center",Vector2(center.x,clampf(center.y,1.47,2.47)))
		surface.set_shader_parameter("contact_duration",hit.contact_duration)
		surface.set_shader_parameter("signed_stretch",float(hit.side)*float(hit.stretch))
		surface.set_shader_parameter("softness",hit.get("softness",0.))
		surface.set_shader_parameter("tape_hit",hit.kind=="tape")

func net_material(color:Color) -> ShaderMaterial:
	var result:=ShaderMaterial.new()
	result.shader=preload("res://assets/gym/net_ripple.gdshader")
	result.set_shader_parameter("net_color",color)
	result.set_shader_parameter("half_width",Net.NET_HALF_WIDTH)
	return result

func build_mesh() -> void:
	var points: Array[Vector3] = []
	for row in range(11):
		for column in COLUMNS: points.append(net_point(-Net.NET_HALF_WIDTH+column*CELL_SIZE,1.47+row*CELL_SIZE))
	var body := ImmediateMesh.new()
	body.surface_begin(Mesh.PRIMITIVE_LINES)
	for row in range(11):
		for column in COLUMNS:
			var index := row*COLUMNS+column
			if column<CELLS:
				body.surface_add_vertex(points[index])
				body.surface_add_vertex(points[index+1])
			if row<10:
				body.surface_add_vertex(points[index])
				body.surface_add_vertex(points[index+COLUMNS])
	body.surface_end()
	mesh_node.mesh = body
	var tapes := ImmediateMesh.new()
	tapes.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for tape in [Vector2(2.47,0.035),Vector2(1.47,0.02)]:
		for column in CELLS:
			var x := -Net.NET_HALF_WIDTH+column*CELL_SIZE
			var corners: Array[Vector3] = [net_point(x,tape.x-tape.y),net_point(x+0.1,tape.x-tape.y),net_point(x+0.1,tape.x+tape.y),net_point(x,tape.x+tape.y)]
			for index in [0,1,2,0,2,3]:
				tapes.surface_set_normal(Vector3.FORWARD)
				tapes.surface_add_vertex(corners[index])
	tapes.surface_end()
	tape_node.mesh = tapes

func net_point(x:float,y:float) -> Vector3:
	return Vector3(x,y,Net.NET_Z)
