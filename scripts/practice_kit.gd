extends RefCounted

const SCHOOL_CAPTAIN_VARIANT := 8
const Profile := preload("res://scripts/player_profile.gd")
const ImportedWardrobe := preload("res://scripts/imported_wardrobe.gd")
const PLAYER_HAIR := preload("res://assets/characters/hair/quaternius.res")
const NATURAL_HAIR := ["Side part","Buzz cut","Slick back","Dreads","Close crop","Ponytail"]
const NATURAL_HAIR_COLORS := ["503d31","211c1d","4f3328","2d211d","754c38","382a22"]
const SHORTER_BASE_HAIR := ["Close crop","Long ponytail","Buns","Bob","Long hair","Long dreads"]
const WOMEN_CROWD_HAIR := ["Bob","Long ponytail","Buns","Long hair","Close crop","Long dreads"]
enum Uniform { CASUAL, REFEREE, LINE_JUDGE }
static var hair_templates: Dictionary

const FABRIC := preload("res://assets/gym/practice_kit.gdshader")
const COURT_LEG_SHADER := preload("res://assets/gym/court_leg_skin.gdshader")
const COURT_SHORT_SHADER := preload("res://assets/gym/court_shorts.gdshader")
const COACH_TROUSER_SHADER := preload("res://assets/gym/coach_trousers.gdshader")
static var jersey_source: ArrayMesh
static var jacket_source: ArrayMesh
static var woman_surface: ArrayMesh
static var woman_body: ArrayMesh

static func woman_spectator(seat:int) -> bool:
	return seat%4 in [0,3]

static func shape_woman(source:ArrayMesh) -> ArrayMesh:
	var mesh:=ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays:=source.surface_get_arrays(surface)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var point:=vertices[i]
			var width:=absf(point.x)
			var shoulder:=exp(-pow((point.y-1.46)/.125,2.))*(1.-smoothstep(.22,.48,width))
			var waist:=exp(-pow((point.y-1.16)/.13,2.))*(1.-smoothstep(.18,.27,width))
			var hip:=exp(-pow((point.y-.99)/.115,2.))*(1.-smoothstep(.19,.34,width))
			var arm:=smoothstep(.20,.32,width)*(1.-smoothstep(.60,.72,width))*smoothstep(1.25,1.40,point.y)
			var jaw:=exp(-pow((point.y-1.655)/.037,2.))*(1.-smoothstep(.095,.13,width))
			point.x*=1.-.155*shoulder-.105*waist+.105*hip-.17*jaw
			point.y=lerpf(point.y,1.485,arm*.25)
			point.z=lerpf(point.z,-.028,arm*.27)
			point.z+=.023*exp(-pow((point.y-1.355)/.095,2.))*smoothstep(.045,.15,point.z)*(1.-smoothstep(.15,.24,width))
			vertices[i]=point
		arrays[Mesh.ARRAY_VERTEX]=vertices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.surface_get_format(surface)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(surface,source.surface_get_material(surface))
	return mesh

static func apply_spectator(actor:Node3D,variant:int) -> void:
	var woman:=woman_spectator(variant)
	actor.set_meta("woman_spectator",woman)
	var clothes := street_clothes(actor,woman)
	if not clothes: return
	var tops:=["657c8a","56716d","8b5762","bdbaaa","57789c","555058","72623d","9d6454"]
	var pants:=["344863","383538","685846","38485f","353d3d"]
	clothes.set_shader_parameter("top_color",Color(tops[variant%tops.size()]))
	clothes.set_shader_parameter("pants_color",Color(pants[variant%pants.size()]))
	clothes.set_shader_parameter("sleeve_end",[.47,.625,.57,.47][variant%4])
	actor.body_skin.albedo_color=Color(["fff0e2","b98a65","f1d2b8","906655","dac5ac"][variant%5])
	for side in ["l","r"]: court_shoe(actor.skeleton,side,true,variant)
	var style: String=WOMEN_CROWD_HAIR[(variant/2)%WOMEN_CROWD_HAIR.size()] if woman else NATURAL_HAIR[(variant/2)%NATURAL_HAIR.size()]
	style_hair(actor,make_scalp_mount(actor.skeleton),variant,style)

static func apply_official(actor:Node3D,line_judge:bool,variant:int) -> void:
	actor.set_height_cm([178.,182.,175.,183.][variant])
	var clothes := street_clothes(actor,false)
	if not clothes: return
	clothes.set_shader_parameter("uniform_role",Uniform.LINE_JUDGE if line_judge else Uniform.REFEREE)
	clothes.set_shader_parameter("top_color",Color("142c45") if line_judge else Color("f1f2ed"))
	clothes.set_shader_parameter("pants_color",Color("212936"))
	clothes.set_shader_parameter("sleeve_end",.42)
	for side in ["l","r"]: court_shoe(actor.skeleton,side,true,variant)
	style_hair(actor,make_scalp_mount(actor.skeleton),variant)

static func street_clothes(actor:Node3D,woman:bool) -> ShaderMaterial:
	var rig:Skeleton3D=actor.skeleton
	var body:MeshInstance3D
	var body_mesh=preload("res://assets/characters/volleyball/body.res")
	var uniform=preload("res://assets/characters/volleyball/outfit.res")
	for part:MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		if part.mesh==body_mesh: body=part
		if part.mesh==uniform: part.hide()
	if not body: return null
	var spectator_surface:=source_tailoring(false)
	if woman:
		if not woman_surface: woman_surface=shape_woman(spectator_surface)
		if not woman_body: woman_body=shape_woman(body_mesh)
		body.mesh=woman_body
	var shell:=MeshInstance3D.new()
	shell.mesh=woman_surface if woman else spectator_surface
	shell.skin=body.skin
	rig.add_child(shell)
	shell.skeleton=shell.get_path_to(rig)
	var clothes:=ShaderMaterial.new()
	clothes.shader=preload("res://assets/gym/spectator_clothes.gdshader")
	shell.material_override=clothes
	return clothes

static func make_scalp_mount(rig:Skeleton3D) -> Node3D:
	var head:=rig.find_bone("Head")
	var mount:=BoneAttachment3D.new()
	mount.bone_name=rig.get_bone_name(head)
	rig.add_child(mount)
	var scalp:=Node3D.new()
	mount.add_child(scalp)
	var rest:=rig.get_bone_global_rest(head)
	scalp.transform=rest.affine_inverse()*Transform3D(Basis.IDENTITY,rest.origin)
	return scalp

static func add_spectator_hair(scalp:Node3D,color:Color,style:int) -> void:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps:=32
	var rows:=9
	for ring in rows:
		for section in steps:
			for corner in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var angle:float=float(section+corner.x)*TAU/steps
				var t:float=float(ring+corner.y)/rows
				var front:=maxf(0.,cos(angle))
				var temples:=smoothstep(.28,.83,absf(sin(angle)))
				var drop:=lerpf(.045,-.104 if style%2==0 else -.065,temples*(1.-front*.63))
				if cos(angle)<0.: drop=-.113 if style%2==0 else -.080
				var roundness:=sin(lerpf(.006,PI*.63,t))
				var ridges:=1.+.035*cos(17.*angle+2.8*t)
				var width:=roundness*ridges*(.092+.014*temples*t)
				var height:=lerpf(.217,drop,1.-cos(t*PI*.5))
				var depth:=roundness*(.093+.015*t*temples)*cos(angle)-.012
				tool.set_color(Color.WHITE.lerp(Color(.65,.62,.60),.5+.5*cos(angle*17.+t*2.8)))
				tool.add_vertex(Vector3(sin(angle)*width,height,depth))
	tool.generate_normals()
	var locks:=MeshInstance3D.new()
	locks.mesh=tool.commit()
	var material:=StandardMaterial3D.new()
	material.albedo_color=color
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.60
	locks.material_override=material
	scalp.add_child(locks)

# Skinning transforms VERTEX before the material runs. Store bind-pose garment
# coordinates separately so piping and screen printing follow the fabric.
# These meshes contain only bind-space data. The per-athlete fit pass
# creates its own geometry, and uniforms remain on individual materials.
static func source_tailoring(jacket:bool) -> ArrayMesh:
	if not jersey_source or not jacket_source:
		var source:=preload("res://assets/characters/base/Superhero_Male_FullBody.gltf").instantiate()
		var torso:MeshInstance3D=source.find_child("SuperHero_Male",true,false)
		jersey_source=tailored_surface(torso.mesh,0)
		jacket_source=tailored_surface(torso.mesh,0,true)
		source.free()
	return jacket_source if jacket else jersey_source

static func tailored_surface(source: ArrayMesh,surface: int,jacket := false) -> ArrayMesh:
	var arrays := source.surface_get_arrays(surface)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var coords := PackedVector2Array()
	var depths := PackedColorArray()
	coords.resize(vertices.size())
	depths.resize(vertices.size())
	for i in vertices.size():
		var p := vertices[i]
		if jacket:
			# A rounded lower abdomen and fuller flanks continue into the trouser waist.
			var belly := exp(-pow((p.y-1.075)/.205,2.))*smoothstep(.31,.18,absf(p.x))
			var flank := exp(-pow((p.y-1.05)/.23,2.))
			vertices[i].x+=p.x*.31*flank*smoothstep(.32,.19,absf(p.x))
			vertices[i].z+=belly*(.095*smoothstep(-.095,.085,p.z)-.032*(1.-smoothstep(-.13,0.,p.z)))
			vertices[i].y-=.035*belly*smoothstep(.01,.10,p.z)
		if jacket and p.y>.99 and p.y<1.57:
			var ease := smoothstep(.99,1.10,p.y)*(1.-smoothstep(1.48,1.57,p.y))
			vertices[i]+=Vector3(arrays[Mesh.ARRAY_NORMAL][i])*(.01+.021*ease)
			if absf(p.x)<.20: vertices[i].z+=.039*ease*smoothstep(0,.11,p.z)
		if jacket and surface==0:
			var panel := (1.-smoothstep(.15,.25,absf(p.x)))*(1.-smoothstep(-.10,-.035,p.z))*smoothstep(.98,1.08,p.y)*(1.-smoothstep(1.45,1.55,p.y))
			var back := -.186+.048*pow(absf(p.x)/.22,2.)
			vertices[i].z=lerpf(vertices[i].z,minf(vertices[i].z,back),panel)
			normals[i]=normals[i].lerp(Vector3(p.x*2.8,.05,-1.).normalized(),panel*.95).normalized()
		coords[i] = Vector2(p.x,p.y)
		depths[i] = Color(clampf((p.z+0.3)/0.6,0,1),0,0,1)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV2] = coords
	arrays[Mesh.ARRAY_COLOR] = depths
	var shaped := ArrayMesh.new()
	shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},source.surface_get_format(surface)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return shaped

static func apply(actor: Node3D,coach: bool,variant := 0,vary_build := true) -> void:
	var rig: Skeleton3D = actor.skeleton
	actor.set_meta("kit_variant",variant)
	var outer_shirt: MeshInstance3D
	var player_skin: MeshInstance3D
	if coach:
		actor.set_height_cm(174)
		actor.scale*=Vector3(1.01,1,1.01)
	elif vary_build and variant>0:
		if variant<20: actor.set_height_cm(166+(variant*13)%36)
		actor.scale*=Vector3(.88+.036*(variant%7),1,.90+.045*((variant*3)%6))
	if vary_build and variant>0 and variant<20:
		var build := float((variant*5)%9)/8.
		for side in ["l","r"]:
			var thigh := rig.find_bone("thigh_"+side)
			rig.set_bone_pose_scale(thigh,Vector3(.94+.12*build,.96+.08*build,.94+.12*build))
			var arm := rig.find_bone("upperarm_"+side)
			rig.set_bone_pose_scale(arm,Vector3(.9+.23*build,1,.9+.23*build))
		var spine := rig.find_bone("spine_01")
		rig.set_bone_pose_scale(spine,Vector3(1,1.045-.09*build,1))
	var number := int(actor.attributes.get("jersey_number",502+variant))
	if not coach: actor.set_meta("school_jersey_number",number)
	var print_texture: Texture2D=preload("res://assets/gym/practice_502.svg") if number==502 else number_texture(number)
	for side in ["l","r"]: court_shoe(rig,side,coach,variant)
	for node: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		var shirt := node.mesh == preload("res://assets/characters/volleyball/outfit.res")
		var sleeves := node.mesh == preload("res://assets/characters/volleyball/body.res")
		if not shirt and not sleeves: continue
		if sleeves:
			player_skin=node
			var kit := ShaderMaterial.new()
			kit.shader=FABRIC
			kit.set_shader_parameter("knit_surface",preload("res://assets/gym/training_knit.png"))
			actor.shirt_fabric=kit
			if not coach: actor.hem_cloth=preload("res://scripts/jersey_hem.gd").new()
			actor.jersey_origin=actor.global_position
			actor.jersey_materials.append(kit)
			kit.set_shader_parameter("phase",variant*1.79)
			kit.set_shader_parameter("fabric",Color("672031") if coach else Color("a4293c"))
			kit.set_shader_parameter("trim",Color("cad4bf") if coach else Color("591a29"))
			kit.set_shader_parameter("lettering",print_texture)
			kit.set_shader_parameter("captain",not coach and variant==SCHOOL_CAPTAIN_VARIANT)
			kit.set_shader_parameter("team_crest",preload("res://assets/gym/falcon.svg"))
			kit.set_shader_parameter("jacket",coach)
			var shell := MeshInstance3D.new()
			var skin_surface := source_tailoring(coach)
			shell.mesh=skin_surface
			shell.skin=node.skin
			rig.add_child(shell)
			shell.skeleton=shell.get_path_to(rig)
			shell.material_override=kit
			outer_shirt=shell
			actor.set_meta("kit_top",shell)
			actor.set_meta("kit_team_jersey",skin_surface)
			if not coach:
				var arms := MeshInstance3D.new()
				arms.mesh=skin_surface
				arms.skin=node.skin
				rig.add_child(arms)
				arms.skeleton=arms.get_path_to(rig)
				var layer := ShaderMaterial.new()
				layer.shader=preload("res://assets/gym/practice_underlayer.gdshader")
				layer.set_shader_parameter("skin_map",node.get_surface_override_material(0).albedo_texture)
				layer.set_shader_parameter("skin_normal",preload("res://assets/characters/base/T_Superhero_Male_Normal.png"))
				layer.set_shader_parameter("skin_roughness",preload("res://assets/characters/base/T_Superhero_Male_Roughness.png"))
				layer.set_shader_parameter("skin_normal_strength",actor.body_skin.normal_scale)
				layer.set_shader_parameter("sleeve_end",[0.,.42,.66,0.,0.][variant%5])
				arms.material_override=layer
				actor.set_meta("underlayer_material",layer)
			if not coach and variant%3==2: compression(rig,node,skin_surface)
			var grooming := face_hair(rig,node,skin_surface,coach,variant)
			if coach: actor.set_meta("coach_face",grooming)
			if not coach:
				actor.beard_material=grooming
				actor.refresh_kit()
			if not coach:
				actor.set_meta("tape_skin_source",[node,skin_surface])
				if variant%4==1 and variant%5!=4:
					var palm_side:="l" if variant%2==0 else "r"
					actor.set_meta("legacy_palm_"+palm_side,palm_tape(rig,node,skin_surface,palm_side))
		if shirt:
			# The skinned print replaces only the jersey. Keep shoes and trousers.
			var invisible := StandardMaterial3D.new()
			invisible.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			invisible.albedo_color = Color.TRANSPARENT
			node.set_surface_override_material(0,invisible)
			node.set_surface_override_material(2,invisible)
			if not coach: shorts(rig,node,variant,actor,print_texture)
			else:
				var pants := MeshInstance3D.new()
				pants.mesh=source_tailoring(true)
				pants.skin=node.skin
				rig.add_child(pants)
				pants.skeleton=pants.get_path_to(rig)
				var shell_fabric := ShaderMaterial.new()
				shell_fabric.shader=COACH_TROUSER_SHADER
				pants.material_override=shell_fabric
				actor.jersey_materials.append(shell_fabric)
				node.set_surface_override_material(1,invisible)
	if not coach:
		var scalp := make_scalp_mount(rig)
		for side in ["l","r"]:
			tape_hand(rig,side,1+variant%3)
		apply_team_middle_tape(actor)
		actor.set_meta("kit_scalp",scalp)
		style_hair(actor,scalp,variant)
		preload("res://scripts/player_kit_choices.gd").apply(actor)

	if not coach:
		actor.refresh_kit()
		actor.set_animation_mirror(actor.mirror_animation)
	reshape_build(rig,coach,variant)
	if not coach and player_skin:
		var face_parts: Array[MeshInstance3D]=[player_skin,rig.find_child("Eyes",true,false),rig.find_child("Eyebrows",true,false)]
		for part in face_parts: part.set_meta("neutral_mesh",part.mesh)
		actor.set_meta("face_meshes",face_parts)
		preload("res://scripts/player_face.gd").apply(actor)
	if outer_shirt: actor.dressed_surface.configure(outer_shirt,rig)

# Taper upper arms in bind space, before joints pose them, so bare skin and
# fabric follow the same silhouette. Leave wrists, ankles and face registered.
static func reshape_build(rig: Skeleton3D,coach: bool,variant: int) -> void:
	var factor := [.77,.64,.91,.69,.82,.73][variant%6] as float
	if coach: factor=.72
	for part: MeshInstance3D in rig.get_children().filter(func(n): return n is MeshInstance3D):
		if not part.skin or not part.mesh is ArrayMesh: continue
		var original := part.mesh
		var shaped := ArrayMesh.new()
		var covered_skin := not coach and original==preload("res://assets/characters/volleyball/body.res")
		for i in original.get_surface_count():
			var arrays := original.surface_get_arrays(i)
			var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			for j in verts.size():
				var v := verts[j]
				if covered_skin:
					v.z=lerpf(v.z,-.025,(1.-smoothstep(.14,.21,absf(v.x)))*smoothstep(1.1,1.22,v.y)*(1.-smoothstep(1.47,1.57,v.y))*.32)
					# Tuck the skin inside the upper sleeve. Fade out before
					# the cuff so the exposed arm keeps its actual silhouette.
					var covered := smoothstep(.09,.18,absf(v.x))*(1.-smoothstep(.32,.37,absf(v.x)))*smoothstep(1.19,1.34,v.y)
					v.y=lerpf(v.y,1.48,covered*.46)
					v.z=lerpf(v.z,-.035,covered*.46)
				var arm := smoothstep(.17,.30,absf(v.x))*(1.-smoothstep(.51,.73,absf(v.x)))*smoothstep(1.18,1.35,v.y)
				var thickness := lerpf(1.,factor,arm)
				v.y=1.48+(v.y-1.48)*thickness
				v.z=-.035+(v.z+.035)*thickness
				if not coach:
					var torso := (1.-smoothstep(.15,.27,absf(v.x)))*exp(-pow((v.y-1.35)/.15,2.))
					v.z*=lerpf(1.,factor,torso)
					v.x*=1.+(.035+.065*(variant%4))*exp(-pow((v.y-1.06)/.14,2.))
				verts[j]=v
			arrays[Mesh.ARRAY_VERTEX]=verts
			shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},original.surface_get_format(i))
			shaped.surface_set_material(i,original.surface_get_material(i))
		part.mesh=shaped

static func shorts(rig: Skeleton3D,outfit: MeshInstance3D,variant: int,actor: Node3D,number: Texture2D) -> void:
	var material := ShaderMaterial.new()
	material.shader = COURT_SHORT_SHADER
	material.set_shader_parameter("knit_surface",preload("res://assets/gym/training_knit.png"))
	actor.jersey_materials.append(material)
	var hem := .69+.019*(variant%7)
	material.set_shader_parameter("hem_y",hem)
	material.set_shader_parameter("cloth",Color.from_hsv(fmod(.55+.147*variant,1.),.32,.24+.045*(variant%4)))
	material.set_shader_parameter("accent",[Color("415565"),Color("713e32"),Color("42584c"),Color("555063")][variant%4])
	var part := MeshInstance3D.new()
	var template := preload("res://assets/characters/volleyball/practice_shorts.res")
	var arrays := template.surface_get_arrays(0)
	var positions: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var pattern: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var depths := PackedColorArray()
	depths.resize(positions.size())
	for i in positions.size():
		depths[i]=Color(clampf((positions[i].z+.3)/.6,0.,1.),0.,0.)
		# Taper the covered waistband toward the hips so a forward bend
		# keeps the rear shorts panel underneath the loose practice shirt.
		var waist := smoothstep(.92,1.035,pattern[i].y)
		positions[i].z=lerpf(positions[i].z,-.025,waist*.24)
		positions[i].x*=1.-waist*.075
		var shortening := (hem-.69)*(1.-smoothstep(.69,.96,pattern[i].y))
		positions[i].y+=shortening
		pattern[i].y+=shortening
	arrays[Mesh.ARRAY_COLOR]=depths
	arrays[Mesh.ARRAY_VERTEX]=positions
	arrays[Mesh.ARRAY_TEX_UV2]=pattern
	var tailored := ArrayMesh.new()
	tailored.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},template.surface_get_format(0))
	part.mesh=tailored
	material.set_shader_parameter("leg_number",number)
	actor.shorts_fabric=material
	actor.shirt_fabric.set_shader_parameter("waist_color",material.get_shader_parameter("cloth"))
	part.skin = outfit.skin
	rig.add_child(part)
	part.skeleton = part.get_path_to(rig)
	part.material_override = material
	outfit.set_surface_override_material(1,outfit.get_surface_override_material(0))
	# Restore the underlying skinned legs from the source character.
	var legs := MeshInstance3D.new()
	legs.mesh = source_tailoring(false)
	legs.skin = outfit.skin
	rig.add_child(legs)
	legs.skeleton = legs.get_path_to(rig)
	var skin := ShaderMaterial.new()
	skin.shader = COURT_LEG_SHADER
	var both := variant>=20 or variant==0 or variant%4==1
	skin.set_shader_parameter("padded",Vector2(float(both or variant%4==2),float(both or variant%4==3)))
	skin.set_shader_parameter("pad_color",Color("dfdfd7") if variant%3==1 else Color("343d44"))
	skin.set_shader_parameter("striped",float(variant%3!=0))
	skin.set_shader_parameter("sock_trim",[Color("5c674f"),Color("844238"),Color("384c62")][variant%3])
	skin.set_shader_parameter("tights_hem",[2.,.30,.075,2.,.33,2.,.29][variant%7])
	skin.set_shader_parameter("sock_color",[Color("f1eee6"),Color("fafafa"),Color("313947"),Color("892f38"),Color("f5f2e8"),Color("284661"),Color("36393a"),Color("33635b")][variant%8])
	skin.set_shader_parameter("sock_top",[.32,.12,.21,.42,.17,.28,.48][variant%7])
	var knee := rig.get_bone_global_rest(rig.find_bone("calf_l")).origin
	skin.set_shader_parameter("knee_depth",knee.z)
	skin.set_shader_parameter("knee_height",knee.y)
	skin.set_shader_parameter("knee_center",absf(knee.x))
	skin.set_shader_parameter("open_back",float(variant%3!=2))
	skin.set_shader_parameter("muscles",preload("res://assets/characters/base/T_Superhero_Male_Normal.png"))
	skin.set_shader_parameter("roughness_map",preload("res://assets/characters/base/T_Superhero_Male_Roughness.png"))
	skin.set_shader_parameter("hem_y",hem)
	skin.set_shader_parameter("skin_map",preload("res://assets/characters/base/T_Superhero_Male_Light.png"))
	actor.leg_skin=skin
	if variant==0: actor.refresh_kit()
	else:
		actor.shirt_fabric.set_shader_parameter("hem_shift",[0.,-.055,.045][variant%3])
		actor.shirt_fabric.set_shader_parameter("tucked",variant%4==1)
		skin.set_shader_parameter("ankle_support",[0,1,0,2,0][variant%5])
		skin.set_shader_parameter("knee_support",[0,0,1,0,2,0,0][variant%7])
	legs.material_override = skin

static func number_texture(number: int) -> Texture2D:
	var digits := "00" if number==-1 else str(number)
	var sheet := preload("res://assets/gym/jersey_digits.png").get_image()
	var img := Image.create(96*digits.length(),144,false,Image.FORMAT_RGBA8)
	for i in digits.length():
		img.blit_rect(sheet,Rect2i(int(digits[i])*96,0,96,144),Vector2i(i*96,0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Separate wraps follow their own finger bones, leaving the joints free.
static func apply_team_middle_tape(actor: Node3D) -> void:
	if actor.has_meta("middle_tape_added") or actor.attributes.get("position","") not in ["M1","M2"]: return
	var count := 1+int(actor.get_meta("kit_variant",0))%3
	for side in ["l","r"]:
		tape_hand(actor.skeleton,side,3,count)
	actor.set_meta("middle_tape_added",true)

static func tape_hand(rig: Skeleton3D,side: String,count: int,first:=0) -> void:
	var cloth := ShaderMaterial.new()
	cloth.shader=preload("res://assets/gym/athletic_tape.gdshader")
	for i in range(first,count):
		var digit: String=["index","middle","ring"][i]
		var bone := digit+"_01_"+side
		var joint := rig.get_bone_rest(rig.find_bone(digit+"_02_"+side)).origin
		var radius := clampf(joint.length()*.37,.0115,.0165)
		var band := tape_band(rig,bone,joint*.52,joint.normalized(),radius,radius,joint.length()*.60,cloth)
		if first>0: band.add_to_group("middle_default_tape")

static func apply_hand_tape(actor: Node3D) -> void:
	var rig: Skeleton3D=actor.skeleton
	for hand in ["Left","Right"]:
		var side:="l" if hand=="Left" else "r"
		var choice: String=actor.attributes[hand+" hand"]
		var custom:=choice=="Custom tape"
		var legacy: MeshInstance3D=actor.get_meta("legacy_palm_"+side,null) if actor.has_meta("legacy_palm_"+side) else null
		if legacy: legacy.visible=choice=="Team" or choice=="Tape"
		var wraps: Dictionary=actor.attributes.hand_wraps[hand] if custom else {}
		var key:="hand_wraps_"+side
		if actor.get_meta(key,{})==wraps: continue
		for old: Node3D in actor.get_meta(key+"_nodes",[]):
			rig.remove_child(old)
			old.queue_free()
		actor.set_meta(key,wraps.duplicate())
		var nodes: Array[Node3D]=[]
		actor.set_meta(key+"_nodes",nodes)
		if not custom: continue
		var cloth:=ShaderMaterial.new()
		cloth.shader=preload("res://assets/gym/athletic_tape.gdshader")
		for digit in Profile.TAPE_DIGITS:
			var count: int=wraps[digit]
			for index in count:
				var segment:=2 if digit=="Thumb" or index==1 else 1
				if digit=="Thumb" and index==1: segment=3
				var bone: String="%s_%02d_%s"%[digit.to_lower(),segment,side]
				var next: String="%s_%02d_%s"%[digit.to_lower(),segment+1,side]
				if segment==3: next="thumb_04_leaf_"+side
				var joint:=rig.get_bone_rest(rig.find_bone(next)).origin
				var radius:=clampf(joint.length()*.40,.011,.017)
				nodes.append(tape_band(rig,bone,joint*.50,joint.normalized(),radius,radius,joint.length()*.58,cloth,Vector3.ZERO,false))
		for pair in Profile.TAPE_PAIRS:
			if not wraps[pair]: continue
			var digits: Array=Profile.TAPE_PAIRS[pair]
			var first_name: String=digits[0]+"_01_"+side
			var first:=rig.get_bone_global_rest(rig.find_bone(first_name))
			var second:=rig.get_bone_global_rest(rig.find_bone(digits[1]+"_01_"+side))
			var joint:=rig.get_bone_rest(rig.find_bone(digits[0]+"_02_"+side)).origin
			var along:=joint.normalized()
			var across:=(first.affine_inverse()*second.origin).slide(along)
			var center:=across*.5+joint*.47
			nodes.append(tape_band(rig,first_name,center,along,across.length()*.5+.012,.014,.016,cloth,across.normalized(),false))
		if wraps.Palm or wraps.Wrist:
			var source: Array=actor.get_meta("tape_skin_source")
			if wraps.Palm: nodes.append(palm_tape(rig,source[0],source[1],side))
			if wraps.Wrist: nodes.append(palm_tape(rig,source[0],source[1],side,true))

static func palm_tape(rig: Skeleton3D,body: MeshInstance3D,skin_surface: ArrayMesh,side: String,wrist_wrap:=false) -> MeshInstance3D:
	var wrist := rig.get_bone_global_rest(rig.find_bone("hand_"+side)).origin
	var index := rig.get_bone_global_rest(rig.find_bone("index_01_"+side)).origin
	var pinky := rig.get_bone_global_rest(rig.find_bone("pinky_01_"+side)).origin
	var knuckles := (index+pinky)*.5
	var material := ShaderMaterial.new()
	material.shader=preload("res://assets/gym/palm_tape.gdshader")
	material.set_shader_parameter("center",wrist-(knuckles-wrist).normalized()*.012 if wrist_wrap else wrist.lerp(knuckles,.59))
	material.set_shader_parameter("wrist_wrap",wrist_wrap)
	material.set_shader_parameter("axis",(knuckles-wrist).normalized())
	material.set_shader_parameter("across",(index-pinky).slide((knuckles-wrist).normalized()).normalized())
	var wrap := MeshInstance3D.new()
	wrap.mesh=skin_surface
	wrap.skin=body.skin
	wrap.material_override=material
	rig.add_child(wrap)
	wrap.skeleton=wrap.get_path_to(rig)
	return wrap

static func tape_band(rig: Skeleton3D,bone: String,center: Vector3,axis: Vector3,width: float,depth: float,height: float,cloth: Material,across := Vector3.ZERO,legacy:=true) -> BoneAttachment3D:
	var mount := BoneAttachment3D.new()
	mount.bone_name=bone
	rig.add_child(mount)
	if legacy: mount.add_to_group("finger_tape_"+bone.right(1))
	var band := CylinderMesh.new()
	band.top_radius=1.
	band.bottom_radius=1.04
	band.height=1.
	band.cap_top=false
	band.cap_bottom=false
	band.radial_segments=36
	var part := MeshInstance3D.new()
	part.mesh=band
	part.material_override=cloth
	mount.add_child(part)
	var basis_ := Basis(Quaternion(Vector3.UP,axis)) if across.is_zero_approx() else Basis(across,axis,across.cross(axis))
	part.transform=Transform3D(basis_*Basis.from_scale(Vector3(width,height,depth)),center)
	return mount

static func compression(rig: Skeleton3D,body: MeshInstance3D,surface: ArrayMesh) -> void:
	var elbow := rig.get_bone_global_rest(rig.find_bone("lowerarm_r")).origin
	var wrist := rig.get_bone_global_rest(rig.find_bone("hand_r")).origin
	var fabric := ShaderMaterial.new()
	fabric.shader=preload("res://assets/gym/compression_sleeve.gdshader")
	fabric.set_shader_parameter("elbow",elbow)
	fabric.set_shader_parameter("forearm",wrist-elbow)
	var part := MeshInstance3D.new()
	part.mesh=surface
	part.skin=body.skin
	part.material_override=fabric
	rig.add_child(part)
	part.skeleton=part.get_path_to(rig)

# Build the shoe in rig rest space, then inherit the ankle's animated transform.
static func court_shoe(rig: Skeleton3D,side: String,coach: bool,variant: int) -> void:
	var name_ := "foot_"+side
	var rest := rig.get_bone_global_rest(rig.find_bone(name_))
	var toe := rig.get_bone_global_rest(rig.find_bone("ball_"+side)).origin
	var mount := BoneAttachment3D.new()
	mount.bone_name = name_
	rig.add_child(mount)
	var last := Node3D.new()
	mount.add_child(last)
	var forward := (toe-rest.origin).slide(Vector3.UP).normalized()
	var center := rest.origin.lerp(toe,0.54)
	center.y = 0.0
	last.transform = rest.affine_inverse()*Transform3D(Basis.looking_at(forward,Vector3.UP,true),center)
	var trainer := MeshInstance3D.new()
	trainer.mesh=preload("res://assets/characters/footwear/running_l.obj") if side=="l" else preload("res://assets/characters/footwear/running_r.obj")
	var textile := ShaderMaterial.new()
	textile.shader=preload("res://assets/gym/court_shoe.gdshader")
	textile.set_shader_parameter("shoe_atlas",preload("res://assets/characters/footwear/running_shoes.png"))
	var uppers := ["eceee9","192e48","f2eee6","b64136","35414b","f1cc60","416864","405da1","ded8d0"]
	var accents := ["284538","efaa41","bf4654","fff2c9","60c9be","423647","f4c39a","ecf0ee"]
	textile.set_shader_parameter("tint",Color.WHITE if coach else Color(uppers[variant%uppers.size()]))
	textile.set_shader_parameter("counter_color",Color("414947") if coach else Color(accents[variant%accents.size()]))
	textile.set_shader_parameter("collar_rise",0. if coach else [0.,.038,.082][variant%3])
	textile.set_shader_parameter("design",0 if coach else variant%4)
	trainer.material_override=textile
	last.add_child(trainer)
	rig.set_meta("sole_"+side,last)

static func face_hair(rig: Skeleton3D,body: MeshInstance3D,mesh: ArrayMesh,coach: bool,variant: int) -> ShaderMaterial:
	# Follow the jaw and scalp vertices so stubble and hairlines inherit the face shape.
	var part := MeshInstance3D.new()
	part.mesh=mesh
	part.skin=body.skin
	rig.add_child(part)
	part.skeleton=part.get_path_to(rig)
	var shader := Shader.new()
	shader.code="""shader_type spatial;
	uniform bool gray; uniform float shout; uniform int beard_style; uniform int stache=-1; uniform vec4 beard_tone:source_color; uniform float temple_recess;
	uniform vec4 tone:source_color;
	varying vec3 p;
	void vertex(){p=vec3(UV2,COLOR.r*.6-.3);VERTEX+=NORMAL*.002;}
	void fragment(){
		float grain=fract(sin(dot(floor(p.xy*2100.)+floor(p.z*1900.),vec2(12.9898,78.233)))*43758.54);
		float line=1.685+.065*smoothstep(-.055,.075,p.z)+.01*abs(sin(p.x*32.));
		float temple=smoothstep(.035,.077,abs(p.x))*smoothstep(-.008,.058,p.z);
		line+=temple*temple_recess;
		// Crop above the ear and leave a narrow tapered sideburn in front of it.
		float side=smoothstep(.055,.077,abs(p.x));
		float ear_arch=exp(-pow(abs(p.z+.017)/.028,2.));
		float sideburn=exp(-pow(abs(p.z-.025)/.012,2.));
		line+=side*(.017*ear_arch-(.027+.38*temple_recess)*sideburn);
		// Short growth blends the hairline into the longer moving locks.
		float comb=p.x*2100.+p.z*540.+sin(p.y*55.+p.x*33.)*4.;
		float fibers=cos(comb)*(1.-smoothstep(.9,3.,fwidth(comb)));
		float edge_height=p.y-line+.0028*fibers;
		float growth=smoothstep(-.006,.020,edge_height);
		bool scalp=gray && growth>grain;
		float edge=1.632+.020*smoothstep(.04,.078,abs(p.x));
		float cheek=smoothstep(-.005,.009,edge-p.y);
		float taper=smoothstep(1.551,1.566,p.y)*smoothstep(.005,.018,p.z);
		float lip=exp(-dot(vec2(p.x/.031,(p.y-1.624)/.009),vec2(p.x/.031,(p.y-1.624)/.009)));
		float density=cheek*taper*(1.-lip)*(.78+.18*(1.-smoothstep(1.58,1.62,p.y)));
		// Sweep the moustache down toward the corners, leaving the lip and philtrum visible.
		float wing=abs(p.x)/.033;
		float lip_line=1.637-.009*wing*wing;
		float moustache=(1.-smoothstep(.78,1.,wing))*(1.-smoothstep(.002,.006,abs(p.y-lip_line)))
			*smoothstep(.045,.068,p.z)*(.62+.38*smoothstep(.001,.007,abs(p.x)));
		density=max(density,.91*moustache);
		if(!gray){
			if(beard_style==1) density*=.43;
			if(beard_style==2) density=moustache;
			if(beard_style==3) density=max(moustache,density*(1.-smoothstep(.024,.039,abs(p.x))));
		}
		if(stache>=0 && !gray){density=beard_style==0 ? 0. : density*(1.-smoothstep(1.628,1.635,p.y)); density=max(density,moustache*float(stache)*.5);}
		bool jaw=(gray || beard_style>0 || stache>0) && abs(p.x)<.092 && density>grain;
		vec2 mouth=vec2(p.x/.028,(p.y-1.625+.010*shout)/(.002+.014*shout));
		bool open_mouth=gray && shout>.035 && p.z>.04 && dot(mouth,mouth)<1.;
		if(!scalp && !jaw && !open_mouth) discard;
		float strand=.5+.5*cos(p.y*620.+abs(p.x)*390.+p.z*160.);
		float silver=gray ? smoothstep(.37,.88,grain)*(.26+.32*strand) : 0.;
		ALBEDO=mix(tone.rgb,tone.rgb*1.65,silver)*(.72+.47*grain);
		if(scalp){
			float root_light=1.-smoothstep(.018,.055,edge_height);
			ALBEDO*=(1.+.34*fibers)*(1.+.36*root_light);
			// Group short silver fibers into locks combed toward the nape.
			float flow=p.x*810.+3.2*sin(p.y*48.+p.z*18.)+.7*sin(p.x*135.);
			float lock=.5+.5*cos(flow)*(1.-smoothstep(.85,3.,fwidth(flow)));
			float salt=smoothstep(.35,.76,.58*lock+.42*grain);
			ALBEDO=tone.rgb*mix(.36,1.20,salt)*(.88+.18*fibers);
		}
		if(jaw){
			if(stache>=0 && !gray) ALBEDO=beard_tone.rgb*(.72+.47*grain);
			float whisker=p.y*1850.+abs(p.x)*mix(820.,350.,moustache)+p.z*460.;
			float fiber=cos(whisker)*(1.-smoothstep(.7,2.8,fwidth(whisker)));
			ALBEDO*= (.70+.30*strand)*(.92+.20*fiber-.19*moustache);
		}
		if(open_mouth){
			float teeth=smoothstep(.40,.62,mouth.y)*(1.-smoothstep(.78,.98,abs(mouth.x)));
			float tongue=(1.-smoothstep(-.72,-.32,mouth.y))*(1.-smoothstep(.32,.92,abs(mouth.x)));
			ALBEDO=mix(vec3(.039,.008,.012),vec3(.28,.056,.068),tongue);
			ALBEDO=mix(ALBEDO,vec3(.71,.66,.55),teeth);
		}
		ROUGHNESS=.94;
	}"""
	var mat := ShaderMaterial.new()
	mat.shader=shader
	mat.set_shader_parameter("gray",coach)
	mat.set_shader_parameter("beard_style",[0,4,1,2,3,0,1][variant%7])
	mat.set_shader_parameter("temple_recess",.021 if coach else .003+.013*(.5+.5*sin(variant*2.39996)))
	mat.set_shader_parameter("tone",Color("929087") if coach else Color.from_hsv(.065+.004*variant,.42,.13+.065*(variant%6)))
	part.material_override=mat
	return mat

static func style_hair(actor:Node3D,scalp:Node3D,variant:int,crowd_style:="") -> void:
	var style := Profile.hair_style(actor.attributes.get("Hair","Natural")) if crowd_style.is_empty() else crowd_style
	if style=="Natural": style=NATURAL_HAIR[variant%NATURAL_HAIR.size()]
	var tone: String=actor.attributes.get("Hair color","Natural")
	var natural_tint: String=NATURAL_HAIR_COLORS[variant%NATURAL_HAIR_COLORS.size()]
	var key := style+"/"+(natural_tint if tone=="Natural" else tone)
	if scalp.get_meta("groom","")==key: return
	var previous := scalp.get_node_or_null("Haircut")
	if previous:
		scalp.remove_child(previous)
		previous.queue_free()

	var rig: Skeleton3D=actor.skeleton
	var head := rig.get_bone_global_rest(rig.find_bone("Head")).origin
	var tint: Color=Color(natural_tint) if tone=="Natural" else Profile.HAIR_COLORS[tone]
	if ImportedWardrobe.HAIR.has(style):
		var imported := ImportedWardrobe.add_mesh(scalp,ImportedWardrobe.HAIR[style],-head,ImportedWardrobe.tint_hair(tint))
		imported.name="Haircut"
		scalp.set_meta("groom",key)
		return

	if hair_templates.is_empty():
		var library := PLAYER_HAIR.instantiate()
		for part: MeshInstance3D in library.find_children("*","MeshInstance3D",true,false):
			hair_templates[String(part.name)]={"mesh":part.mesh,"transform":part.transform}
		library.free()

	var template: Dictionary=hair_templates[Profile.HAIR_MESHES[style]]
	var haircut_mesh := MeshInstance3D.new()
	haircut_mesh.name="Haircut"
	haircut_mesh.mesh=template.mesh
	haircut_mesh.transform=template.transform
	# The imported meshes and our body share Quaternius bind-space coordinates.
	if style in SHORTER_BASE_HAIR:
		# These source cuts were modelled on the shorter Quaternius base head.
		var fit := Transform3D(Basis.from_scale(Vector3(1.065,1.,1.)),Vector3(0.,.048,.007))
		haircut_mesh.transform=fit*haircut_mesh.transform
	haircut_mesh.position-=head
	for surface in haircut_mesh.mesh.get_surface_count():
		var source := haircut_mesh.mesh.surface_get_material(surface) as StandardMaterial3D
		if source==null: continue
		if source.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
			var strands := ShaderMaterial.new()
			strands.shader=preload("res://assets/gym/athlete_hair.gdshader")
			strands.set_shader_parameter("tint",ImportedWardrobe.tint_hair(tint))
			strands.set_shader_parameter("crown",haircut_mesh.transform.affine_inverse()*Vector3(0.,.105,0.))
			if source.albedo_texture:
				strands.set_shader_parameter("has_atlas",true)
				strands.set_shader_parameter("hair_atlas",source.albedo_texture)
			haircut_mesh.set_surface_override_material(surface,strands)
		else:
			var material := source.duplicate() as StandardMaterial3D
			material.albedo_color=ImportedWardrobe.tint_hair(tint)
			material.roughness=maxf(material.roughness,.72)
			haircut_mesh.set_surface_override_material(surface,material)
	scalp.add_child(haircut_mesh)
	scalp.set_meta("groom",key)

static var skull_surface:TriangleMesh

static func scalp_surface() -> TriangleMesh:
	if skull_surface==null:
		var faces:=preload("res://assets/characters/volleyball/body.res").get_faces()
		var crown:=PackedVector3Array()
		for i in range(0,faces.size(),3):
			if minf(faces[i].y,minf(faces[i+1].y,faces[i+2].y))>1.66:
				crown.append(faces[i])
				crown.append(faces[i+1])
				crown.append(faces[i+2])
		skull_surface=TriangleMesh.new()
		skull_surface.create_from_faces(crown)
	return skull_surface

static func haircut(scalp: Node3D,color: Color,variant: int,actor: Node3D) -> void:
	var surface:=scalp_surface()
	var rig:Skeleton3D=actor.skeleton
	var head:=rig.get_bone_global_rest(rig.find_bone("Head")).origin
	var skull_center:=head+Vector3(0,.13,-.012)
	var style := variant%7
	var parting := sin(variant*2.39996)*.46
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed=217+variant
	actor.hair_length=.022+.009*style
	var family:=clampi(variant/7-1,1,8)
	var waved_crop := style==0 and variant>=7
	var lock_count := 3600 if style==1 or waved_crop else 1080
	for i in lock_count:
		var y := rng.randf()
		var a := rng.randf()*TAU
		var radial := sqrt(1.-y*y)
		var normal := Vector3(radial*cos(a),y,radial*sin(a))
		var root := Vector3(.081*normal.x,.130+.071*y,-.012+.089*normal.z)
		var contact:=surface.intersect_segment(skull_center+normal*.16,skull_center)
		if not contact.is_empty(): root=Vector3(contact.position)-head-normal*.003
		var comb := Vector3(parting,-.35,-.95)
		var length_factor := 1.
		var crown := smoothstep(.22,.86,y)
		match style:
			0:
				length_factor=.48+.54*crown
				if waved_crop:
					# Lay short locks outward from a slightly off-centre crown.
					var pole := Vector3(parting,.94,-.24).normalized()
					comb=(normal-pole).slide(normal)+.26*pole.cross(normal)
			1:
				# Sweep the longer forelock across the crown above cropped sides.
				var fringe := smoothstep(-.45,.42,normal.z)*smoothstep(.16,.68,y)
				length_factor=.42+.65*crown+1.05*fringe
				comb=Vector3(.9,.08,-.52)
			2: length_factor=.38+1.35*crown
			3:
				# Parted curtains sweep out at the brow and tuck back over each ear.
				var fringe := smoothstep(-.24,.66,normal.z)*smoothstep(.10,.66,y)
				var temple := smoothstep(.38,.86,absf(normal.x))
				var side := 1. if normal.x>parting else -1.
				comb=Vector3(side*(.58+.35*fringe),-.48-.45*temple,.48*fringe-.72*temple)
				length_factor=.55+.62*crown+.48*fringe
			4:
				length_factor=.25+1.24*(1.-smoothstep(.22,.68,absf(normal.x-parting*.4)))
				comb=Vector3(parting,.70,-.85)
			5:
				# Draw the side hair up and back into the knot at the occiput.
				var tie := Vector3(parting*.025,.196+.005*(variant%3),-.092)
				comb=(tie-root).normalized()
				length_factor=.38+.34*smoothstep(-.8,.65,normal.z)
			6: length_factor=.62+.68*crown
		if variant>=7:
			var side_length:float=[1.,.45,.7,.84,.24,.55,.19,.77,1.25][family]
			length_factor*=lerpf(side_length,.85+.105*family,crown)
			comb.x+=.25*sin(float(family)*1.7)*(1.-crown)
		# Let the crown grow out of a whorl before it joins the combed sides.
		var crown_axis := Vector3(parting*.62,.95,-.28).normalized()
		var outward := (normal-crown_axis).slide(normal)
		var swirl := crown_axis.cross(normal)
		var handed := 1. if variant%2==0 else -1.
		var whorl := (outward*.78+swirl*handed).normalized()
		var influence := 0. if style==5 else smoothstep(.68,.97,normal.dot(crown_axis))
		var sweep := comb.slide(normal).normalized().lerp(whorl,influence*.92).normalized()
		if style in [1,3]:
			var part_line := absf(normal.x-parting-.16*normal.z)
			length_factor*=lerpf(.38,1.,smoothstep(.01,.12,part_line)*crown+1.-crown)
		var across := normal.cross(sweep).normalized()
		var length: float = actor.hair_length*length_factor*rng.randf_range(.75,1.25)
		var width := rng.randf_range(.005,.011)
		var pigment := rng.randf_range(.65,1.)
		if style==1:
			# Interleave short underlayers with fine surface locks so daylight
			# cannot reveal the lattice beneath a lifted forelock.
			var layer := rng.randf()
			length*=lerpf(.62,1.,layer)
			width*=lerpf(1.05,.42,layer)
			pigment*=lerpf(.72,1.,layer)
		# The green channel stores compliance relative to the simulated guide length.
		# Cropped sides track the scalp while long tips lag behind a head turn.
		var compliance := clampf(length/actor.hair_length,.12,1.6)/1.6
		if style==5: compliance*=.45
		var wave_ridge := 0.
		if waved_crop:
			var pole := Vector3(parting,.94,-.24).normalized()
			var arc := acos(clampf(normal.dot(pole),-1.,1.))
			wave_ridge=.5+.5*cos(arc*32.+.65*sin(a*2.))
			length*=.65+.40*wave_ridge
			pigment*=.74+.26*wave_ridge
		var coiled := style in [2,6]
		var lift := .10 if style==5 else .28
		if style==3: lift+=.22*crown*smoothstep(-.24,.66,normal.z)
		if waved_crop: lift=.10+.42*wave_ridge
		if style==1: lift+=.27*smoothstep(-.45,.42,normal.z)*crown
		# Neighboring ringlets share a direction, while the pitch changes across the crown.
		var patch := sin(normal.x*9.+normal.z*6.+variant)
		var turns := TAU*((1.4 if style==2 else 1.9)+.28*patch)
		var start_angle := 1.3*sin(normal.z*8.-normal.x*5.+variant)
		var winding := -1. if patch<-.2 else 1.
		var rows := 16 if coiled else (8 if style==1 else 4)
		for row in rows:
			for uv: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var t := (row+uv.y)/float(rows)
				var curl := sin(t*PI)*length*lift
				var lateral := 0.
				if coiled:
					var twist := start_angle+t*turns
					curl=length*(.55*t+.12*(cos(start_angle)-cos(twist)))
					lateral=length*.17*winding*(sin(twist)-sin(start_angle))
				# Orient the material tangent along the curved lock so reflected
				# gym lights follow its length, including the turn of a coil.
				var tangent := sweep
				if coiled:
					var twist := start_angle+t*turns
					tangent+=normal*(.55+.12*turns*sin(twist))+across*.17*winding*turns*cos(twist)
				else: tangent+=normal*lift*PI*cos(t*PI)
				tangent=tangent.normalized()
				var surface_normal := across.cross(tangent).normalized()
				if surface_normal.dot(normal)<0.: surface_normal=-surface_normal
				var cross_section := across.slide(tangent).normalized()
				var edge_slope := (uv.x*2.-1.)*(.85 if coiled else .62)
				tool.set_normal((surface_normal+cross_section*edge_slope).normalized())
				tool.set_tangent(Plane(tangent,1.))
				tool.set_uv(Vector2(uv.x,t))
				tool.set_uv2(Vector2(normal.x,normal.z)*.5+Vector2.ONE*.5)
				tool.set_color(Color(pigment,compliance,clampf(length/.20,0.,1.)))
				tool.add_vertex(root+sweep*length*t+normal*(curl+.002+.003*t)+across*(lateral+(uv.x-.5)*width*(1.-.87*t)))
	# Gather longer cuts into a wrapped knot at the back of the crown.
	# Each ribbon coils around the tie; overlap keeps the interior opaque.
	if style==5 or (style==3 and variant>=7):
		var radius := .037+.003*(variant%4)
		var center := Vector3(parting*.025,.196+.005*(variant%3),-.092)
		# The densely wound interior blocks daylight between the surface locks.
		var core := MeshInstance3D.new()
		var interior := SphereMesh.new()
		interior.radius=radius*.94
		interior.height=interior.radius*2.
		core.mesh=interior
		core.position=center
		var inner_hair := StandardMaterial3D.new()
		inner_hair.albedo_color=color.darkened(.28)
		inner_hair.roughness=.91
		core.material_override=inner_hair
		scalp.add_child(core)
		var band := MeshInstance3D.new()
		var elastic := TorusMesh.new()
		elastic.inner_radius=radius*.80
		elastic.outer_radius=radius*.95
		band.mesh=elastic
		band.rotation.x=PI*.5
		band.position=center+Vector3.BACK*radius*.51
		var binding := StandardMaterial3D.new()
		binding.albedo_color=Color("30282c")
		binding.roughness=.86
		band.material_override=binding
		scalp.add_child(band)
		for strand in 144:
			var latitude := asin(rng.randf_range(-1.,1.))
			var longitude := rng.randf()*TAU
			var pigment := rng.randf_range(.62,1.)
			for row in 8:
				for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
					var t := (row+corner.y)/8.
					var lat := clampf(latitude+(corner.x-.5)*.16+.14*sin(t*PI),-1.55,1.55)
					var lon := longitude+t*2.4
					var n := Vector3(cos(lat)*cos(lon),sin(lat),cos(lat)*sin(lon))
					var tangent := Vector3(-sin(lon),0,cos(lon))
					tool.set_normal(n)
					tool.set_tangent(Plane(tangent,1.))
					tool.set_color(Color(pigment,.06,0))
					tool.set_uv(Vector2(corner.x,t*.38))
					tool.set_uv2(Vector2(.5,.05))
					tool.add_vertex(center+n*radius*(1.+.06*sin(PI*t)))
	var locks := MeshInstance3D.new()
	locks.mesh=tool.commit()
	scalp.add_child(locks)
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://assets/gym/practice_hair.gdshader")
	mat.set_shader_parameter("tone",color)
	mat.set_shader_parameter("phase",variant*1.79)
	locks.material_override=mat
	actor.hair_mount=scalp
	actor.hair_material=mat
