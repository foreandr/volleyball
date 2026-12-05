extends RefCounted

# One shared, unskinned mesh per outfit. The pivot sits on the seat surface.
static var meshes:Dictionary={}
static var fabric:StandardMaterial3D
static var sphere:SphereMesh
static var reactions:Dictionary={}

static func reaction_material(roof:bool, group:int) -> ShaderMaterial:
	var key:=group+(7 if roof else 0)
	if not reactions.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://scripts/crowd_applause.gdshader")
		mat.set_shader_parameter("roof",roof)
		mat.set_shader_parameter("offset",group*.79)
		reactions[key]=mat
	return reactions[key]

static func part(surface:SurfaceTool,center:Vector3,radii:Vector3,color:Color,axis:=Vector3.UP) -> void:
	var basis:=Basis(Quaternion(Vector3.UP,axis.normalized()))*Basis.from_scale(radii)
	var arrays:=sphere.get_mesh_arrays()
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var normal_basis:=basis.inverse().transposed()
	for i in arrays[Mesh.ARRAY_INDEX]:
		surface.set_color(color.srgb_to_linear())
		surface.set_normal((normal_basis*normals[i]).normalized())
		surface.add_vertex(center+basis*vertices[i])

static func limb(surface:SurfaceTool,a:Vector3,b:Vector3,width:float,color:Color) -> void:
	part(surface,(a+b)*.5,Vector3(width,a.distance_to(b)*.5+width*.35,width),color,b-a)

static func horn(surface:SurfaceTool) -> void:
	var bell:=CylinderMesh.new()
	bell.top_radius=.115
	bell.bottom_radius=.018
	bell.height=.43
	bell.radial_segments=12
	bell.rings=1
	bell.cap_top=false
	var direction:=Vector3(.17,.04,1.).normalized()
	var base:=Vector3(0,.73,.16)
	var transform:=Transform3D(Basis(Quaternion(Vector3.UP,direction)),base+direction*.215)
	var arrays:=bell.get_mesh_arrays()
	for index in arrays[Mesh.ARRAY_INDEX]:
		surface.set_color(Color("f5b741").srgb_to_linear())
		surface.set_normal(transform.basis*arrays[Mesh.ARRAY_NORMAL][index])
		surface.add_vertex(transform*arrays[Mesh.ARRAY_VERTEX][index])
	part(surface,base+direction*.396,Vector3(.092,.092,.012),Color("80501d"),Vector3.UP)

static func for_seat(seat:int, distant := false) -> ArrayMesh:
	var variant:=posmod(seat,12)
	var key := variant+12 if distant else variant
	if meshes.has(key): return meshes[key]
	if not fabric:
		sphere=SphereMesh.new()
		sphere.radius=1.
		sphere.height=2.
		
		fabric=StandardMaterial3D.new()
		fabric.vertex_color_use_as_albedo=true
	sphere.radial_segments=4 if distant else 10
	sphere.rings=1 if distant else 4
	var shirt:=Color(["748da2","567c78","ad625d","c9b692","526b98","85748b"][variant%6])
	var skin:=Color(["e5b99b","ac7654","754e3c","f0ccb1","b9876c"][variant%5])
	var pants:=Color(["384766","4a4140","536070"][variant%3])
	var hair:=Color(["382b26","2d292a","6b4933","a1835d"][variant%4])
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	var chest:=Vector3(0,.36,.02)
	part(st,chest,Vector3(.21,.33,.14),shirt)
	part(st,Vector3(0,.11,0),Vector3(.19,.13,.14),pants)
	limb(st,Vector3(0,.59,.03),Vector3(0,.70,.05),.068,skin)
	part(st,Vector3(0,.78,.05),Vector3(.115,.151,.115),skin)
	part(st,Vector3(0,.85,.025),Vector3(.119,.099,.117),hair)
	if not distant: part(st,Vector3(0,.77,.15),Vector3(.026,.034,.03),skin)
	if not distant and variant%3==0: part(st,Vector3(0,.73,-.065),Vector3(.089,.135,.062),hair)
	for side:float in [-1.,1.]:
		st.set_uv(Vector2.ZERO)
		var knee:=Vector3(side*.132,.055,.36)
		var ankle:=Vector3(side*.14,-.40,.39)
		limb(st,Vector3(side*.11,.105,.0),knee,.105,pants)
		limb(st,knee,ankle,.076,pants)
		part(st,ankle+Vector3(0,-.035,.053),Vector3(.077,.057,.14),Color("55545b"))
		var elbow:=Vector3(side*.205,.29,.145)
		var wrist:=Vector3(side*.13,.18,.30)
		if variant==2:
			elbow=Vector3(side*.20,.42,.17)
			wrist=Vector3(side*.035,.72,.26+side*.065)
		st.set_uv(Vector2.ZERO if variant==2 else Vector2(side,1))
		limb(st,Vector3(side*.157,.55,.03),elbow,.073,shirt)
		st.set_uv(Vector2.ZERO if variant==2 else Vector2(side,2))
		limb(st,elbow,wrist,.047,skin)
		st.set_uv(Vector2.ZERO if variant==2 else Vector2(side,3))
		part(st,wrist,Vector3(.049,.039,.058),skin)
	if variant==2 and not distant: horn(st)
	st.index()
	st.set_material(fabric)
	var mesh:=st.commit()
	meshes[key]=mesh
	return mesh
