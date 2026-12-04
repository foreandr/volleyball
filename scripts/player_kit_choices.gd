extends RefCounted
const Profile = preload("res://scripts/player_profile.gd")
const Imported := Profile.ImportedWardrobe
const TRAINING_TEE := preload("res://assets/characters/volleyball/training_tee/fitted.res")
static var fitted_bands: Dictionary
const COLORS := ["f2eee6","292d31","233952","aa343b","e6bf54","32685e"]

static func pick(actor: Node3D, field: String) -> int:
	return Profile.KIT_CHOICES[field].find(actor.attributes[field])

static func apply(actor: Node3D) -> void:
	var v: int=actor.get_meta("kit_variant",0)
	var rig: Skeleton3D=actor.skeleton
	var middle: bool=actor.attributes.get("position","") in ["M1","M2"]
	for side in ["l","r"]:

		var sole: Node3D=rig.get_meta("sole_"+side)
		var trainer: MeshInstance3D=sole.get_child(0)
		var shoe: ShaderMaterial=trainer.material_override
		var model: String=actor.attributes["Shoe model"]
		var alt_key := model+"/"+str(actor.attributes["Shoe color"])
		var alt := sole.get_node_or_null("ImportedShoe")
		if sole.get_meta("shoe_model","")!=alt_key:
			if alt:
				sole.remove_child(alt)
				alt.queue_free()
			if Imported.SHOES.has(model):
				var shoe_tint := Color.WHITE if actor.attributes["Shoe color"]=="Team" else Color(COLORS[pick(actor,"Shoe color")-1])
				var piece:=Imported.add_mesh(sole,Imported.SHOES[model]+"_"+side,Vector3.ZERO,shoe_tint)
				piece.name="ImportedShoe"
			sole.set_meta("shoe_model",alt_key)
		trainer.visible=not Imported.SHOES.has(model)
		var cut := pick(actor,"Shoe cut")
		shoe.set_shader_parameter("collar_rise",[0.,.038,.082][v%3 if cut==0 else cut-1])
		var design := pick(actor,"Shoe design")
		shoe.set_shader_parameter("design",v%4 if design==0 else design-1)
		var tint := pick(actor,"Shoe color")
		var palette := ["eceee9","192e48","f2eee6","b64136","35414b","f1cc60","416864","405da1","ded8d0"]
		shoe.set_shader_parameter("tint",Color(palette[v%9] if tint==0 else COLORS[tint-1]))
		var tape: String=actor.attributes["Finger tape"]
		var hand_key:="Left hand" if side=="l" else "Right hand"
		var hand: String=actor.attributes[hand_key]
		for item in rig.get_children():
			if item.is_in_group("finger_tape_"+side):
				var team_tape: bool = middle or (v%5!=4 and side==("l" if v%2==0 else "r"))
				var enabled: bool = team_tape if tape=="Team" else (tape=="Both" or tape==("Left" if side=="l" else "Right"))
				if hand!="Team": enabled=hand=="Tape"
				item.visible=enabled and (not item.is_in_group("middle_default_tape") or (middle and hand=="Team" and tape=="Team"))
	if actor.leg_skin:
		for region in ["ankle","calf","quad"]:
			actor.leg_skin.set_shader_parameter(region+"_options",Vector2i(pick(actor,"Left "+region),pick(actor,"Right "+region)))
		actor.leg_skin.set_shader_parameter("knee_override",Vector2i(pick(actor,"Left knee"),pick(actor,"Right knee")))
		var height := pick(actor,"Sock height")
		actor.leg_skin.set_shader_parameter("sock_top",[.32,.12,.21,.42,.17,.28,.48][v%7] if height==0 else [.12,.21,.32,.48][height-1])
		var tint := pick(actor,"Sock color")
		var palette := ["f1eee6","fafafa","313947","892f38","f5f2e8","284661","36393a","33635b"]
		actor.leg_skin.set_shader_parameter("sock_color",Color(palette[v%8] if tint==0 else COLORS[tint-1]))
		var sleeve := pick(actor,"Leg sleeves")
		actor.leg_skin.set_shader_parameter("tights_hem",[2.,.30,.075,2.,.33,2.,.29][v%7] if sleeve==0 else [2.,.30,.075][sleeve-1])
	if actor.shorts_fabric: actor.shorts_fabric.set_shader_parameter("print_style",2 if actor.has_meta("match_uniform") else pick(actor,"Shorts design"))
	if actor.has_meta("underlayer_material"):
		var tips:=[-1.,0.,.42,.66]
		var shirt := pick(actor,"Underlayer")
		var shoulders:=Vector2(tips[pick(actor,"Left shoulder")],tips[pick(actor,"Right shoulder")]) if actor.attributes.Underlayer=="Custom sleeves" else Vector2(-1.,-1.)
		actor.get_meta("underlayer_material").set_shader_parameter("shoulder_ends",shoulders)
		actor.get_meta("underlayer_material").set_shader_parameter("sleeve_end",[0.,.42,.66,0.,0.][v%5] if shirt==0 else [0.,.42,.66,0.][shirt-1])

	var top: MeshInstance3D=actor.get_meta("kit_top")
	var is_tee: bool=not actor.has_meta("match_uniform") and actor.attributes.Top=="Training tee"
	var top_mesh: Mesh=TRAINING_TEE if is_tee else actor.get_meta("kit_team_jersey")
	if top.mesh!=top_mesh:
		top.mesh=top_mesh
		top.material_override.set_shader_parameter("imported_tee",is_tee)
		actor.dressed_surface.configure(top,rig)
	var scalp: Node3D=actor.get_meta("kit_scalp")

	var hat: String=actor.attributes.Headwear
	var glasses: String=actor.attributes.Sunglasses
	var beard: String=actor.attributes.Beard
	var moustache: String=actor.attributes.Moustache
	var tone: String=actor.attributes["Facial hair color"]
	var cut := scalp.get_node_or_null("Haircut") as MeshInstance3D
	if cut: cut.visible=hat!="Cap" and not Imported.HATS.has(hat)
	var band_fit: String=scalp.get_meta("groom","").get_slice("/",0) if hat=="Headband" else ""
	var style := "/".join([hat,glasses,beard,moustache,tone,band_fit])
	if scalp.get_meta("accessory_style","")==style: return
	scalp.set_meta("accessory_style",style)
	var pieces := scalp.get_node_or_null("Accessories")
	if pieces:
		scalp.remove_child(pieces)
		pieces.queue_free()
	pieces=Node3D.new()
	pieces.name="Accessories"
	scalp.add_child(pieces)

	var anchor := -rig.get_bone_global_rest(rig.find_bone("Head")).origin
	var facial_tint := Imported.tint_hair(Profile.HAIR_COLORS[tone])
	if Imported.BEARDS.has(beard): Imported.add_mesh(pieces,Imported.BEARDS[beard],anchor,facial_tint)
	if Imported.MOUSTACHES.has(moustache): Imported.add_mesh(pieces,Imported.MOUSTACHES[moustache],anchor,facial_tint)
	if Imported.HATS.has(hat): Imported.add_mesh(pieces,Imported.HATS[hat],anchor)
	if Imported.GLASSES.has(glasses): Imported.add_mesh(pieces,Imported.GLASSES[glasses],anchor)
	if hat=="Headband":
		part(pieces,headband(cut,anchor,band_fit),anchor,Vector3.ONE,Color("f3f0e8"))
	if actor.attributes.Headwear=="Cap":
		part(pieces,headband(null,anchor,"cap-rim"),anchor,Vector3.ONE,Color("283c49"))
		part(pieces,SphereMesh.new(),anchor+Vector3(0,1.777,-.006),Vector3(.188,.109,.228),Color("283c49"))
		part(pieces,SphereMesh.new(),anchor+Vector3(0,1.741,.105),Vector3(.154,.012,.142),Color("283c49"))
	if glasses=="Sport":
		for sign_ in [-1.,1.]:
			part(pieces,SphereMesh.new(),anchor+Vector3(sign_*.036,1.697,.084),Vector3(.073,.034,.014),Color("192a35"))
			part(pieces,BoxMesh.new(),anchor+Vector3(sign_*.072,1.701,.037),Vector3(.006,.006,.093),Color("263139"))
		part(pieces,BoxMesh.new(),anchor+Vector3(0,1.702,.087),Vector3(.023,.006,.006),Color("263139"))

static func headband(cut: MeshInstance3D,anchor: Vector3,key: String) -> ArrayMesh:
	if fitted_bands.has(key): return fitted_bands[key]
	var skin := preload("res://assets/characters/volleyball/body.res")
	var surface := TriangleMesh.new()
	surface.create_from_faces(skin.get_faces())
	var hair := TriangleMesh.new()
	if cut:
		var bind := Transform3D(Basis.IDENTITY,-anchor)*cut.transform
		var hair_faces := cut.mesh.get_faces()
		for i in hair_faces.size(): hair_faces[i]=bind*hair_faces[i]
		hair.create_from_faces(hair_faces)
	var rows: Array[PackedVector3Array]=[PackedVector3Array(),PackedVector3Array()]
	const SIDES := 48
	for row in 2:
		for i in SIDES:
			var angle := TAU*float(i)/SIDES
			var out := Vector3(sin(angle),0.,cos(angle))
			var center:=Vector3(0.,1.726+.011*cos(angle)+.024*row,-.008)
			var hit:=surface.intersect_segment(center+out*.16,center)
			var point: Vector3=hit.get("position",center+out*.08)
			if cut:
				var cover:=hair.intersect_segment(center+out*.16,center)
				if not cover.is_empty():
					var cover_point: Vector3=cover.position
					var thickness:=clampf((cover_point-point).dot(out),0.,.021)
					point+=out*thickness
			rows[row].append(point+out*.0055)
		var raw:=rows[row].duplicate()
		for i in SIDES:
			rows[row][i]=raw[i]*.60+(raw[posmod(i-1,SIDES)]+raw[(i+1)%SIDES])*.20
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SIDES:
		var next:=(i+1)%SIDES
		for slot:Vector2i in [Vector2i(0,i),Vector2i(1,i),Vector2i(0,next),Vector2i(0,next),Vector2i(1,i),Vector2i(1,next)]:
			mesh.add_vertex(rows[slot.x][slot.y])
	mesh.generate_normals()
	var fitted:=mesh.commit()
	fitted_bands[key]=fitted
	return fitted

static func part(parent: Node3D,mesh: Mesh,point: Vector3,size_: Vector3,color: Color) -> void:
	var node := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color=color
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	node.mesh=mesh
	node.material_override=material
	node.position=point
	node.scale=size_
	parent.add_child(node)
