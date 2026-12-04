extends RefCounted

const Profile := preload("res://scripts/player_profile.gd")
static var forehead: TriangleMesh
const FACE_CACHE_LIMIT := 24
static var face_variants := {}

static func apply(actor: Node3D) -> void:
	if not actor.has_meta("face_meshes"): return
	var parts: Array=actor.get_meta("face_meshes")
	var values: Dictionary=actor.attributes
	var eye_shape := Vector3(values.eye_opening,values.eye_tilt,values.lid_fold)/100.
	var brow: String=values.Eyebrows
	var key := [eye_shape,brow]
	if actor.get_meta("face_shape",[])!=key:
		for i in parts.size():
			var part: MeshInstance3D=parts[i]
			var source: ArrayMesh=part.get_meta("neutral_mesh")
			if (i<2 and eye_shape.is_zero_approx()) or (i==2 and brow=="Natural"):
				part.mesh=source
				continue
			part.mesh=shaped_mesh(source,i,eye_shape,brow)
		actor.set_meta("face_shape",key)
	var eyebrow: MeshInstance3D=parts[2]
	var material: StandardMaterial3D=eyebrow.get_surface_override_material(0)
	material.albedo_color=Profile.HAIR_COLORS[values["Eyebrow color"]]

static func shaped_mesh(source: ArrayMesh,part: int,eye_shape: Vector3,brow: String) -> ArrayMesh:
	# Neutral meshes are immutable. A brow ignores eye settings and the eyeball
	# uses only tilt, so roster swaps can share the exact same shaped surface.
	var shape_key: Variant = brow if part==2 else (Vector3(0.,eye_shape.y,0.) if part==1 else eye_shape)
	var key := [source,part,shape_key]
	if face_variants.has(key): return face_variants[key]
	var shaped := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array
		if part==0:
			var mask_name := "eyelid_vertices_%d"%surface
			if not source.has_meta(mask_name):
				for i in vertices.size():
					var v := vertices[i]
					var x := absf(v.x)
					if x>.010 and x<.070 and v.z>.044 and absf(v.y-(1.695+.16*(x-.032)))<.026:
						indices.append(i)
				source.set_meta(mask_name,indices)
			else:
				indices=source.get_meta(mask_name)
			for i in indices: vertices[i]=eye_point(vertices[i],eye_shape,false)
		else:
			for i in vertices.size(): vertices[i]=brow_point(vertices[i],brow) if part==2 else eye_point(vertices[i],eye_shape,part==1)
		arrays[Mesh.ARRAY_VERTEX]=vertices
		shaped.add_surface_from_arrays(source.surface_get_primitive_type(surface),arrays,[],{},source.surface_get_format(surface))
		shaped.surface_set_material(surface,source.surface_get_material(surface))
	if face_variants.size()>=FACE_CACHE_LIMIT: face_variants.erase(face_variants.keys()[0])
	face_variants[key]=shaped
	return shaped

static func eye_point(p: Vector3,shape: Vector3,eyeball: bool) -> Vector3:
	var x:=absf(p.x)
	var corner:=clampf((x-.033)/.017,-1.,1.)
	var tilt:=corner*.0042*shape.y
	if eyeball:
		p.y+=tilt
		return p
	var local:=smoothstep(.010,.022,x)*(1.-smoothstep(.052,.070,x))*smoothstep(.044,.065,p.z)
	var center:=1.695+.16*(x-.032)
	var dy:=p.y-center
	var eyelid:=1.-smoothstep(.008,.026,absf(dy))
	# The lower lid travels less. A narrow opening mostly lowers the upper lid.
	var opening:=dy*(.35 if dy>0. else .18)*shape.x
	var fold:=smoothstep(.006,.010,dy)*(1.-smoothstep(.014,.024,dy))
	p.y+=local*(eyelid*(tilt+opening)-.002*shape.z*fold)
	p.z+=local*.003*shape.z*fold
	return p

static func brow_point(p: Vector3,brow: String) -> Vector3:
	var x:=absf(p.x)
	var t:=clampf((x-.015)/.045,0.,1.)
	var arch:=sin(t*PI)
	var baseline:=1.709+.003*arch-.002*t
	var neutral:=p
	match brow:
		"Fine":
			p.y=baseline+(p.y-baseline)*.46+.001
		"Full":
			p.y=baseline+(p.y-baseline)*1.35-.001
		"Straight":
			p.y=1.710+.002*t+(p.y-baseline)*.72
		"Arched":
			p.y+=.007*arch-.003*t
	# Follow the brow ridge when the shape moves vertically.
	var old_surface := brow_surface(neutral)
	var new_surface := brow_surface(p)
	if old_surface>0. and new_surface>0.:
		p.z=new_surface+clampf(neutral.z-old_surface,.0012,.009)
	return p

static func brow_surface(p: Vector3) -> float:
	if forehead==null:
		var body := preload("res://assets/characters/volleyball/body.res")
		var source := body.get_faces()
		var faces := PackedVector3Array()
		for i in range(0,source.size(),3):
			if source[i].y<1.68 or source[i+1].y<1.68 or source[i+2].y<1.68: continue
			if source[i].z<.038 or source[i+1].z<.038 or source[i+2].z<.038: continue
			for j in 3: faces.append(source[i+j])
		forehead=TriangleMesh.new()
		forehead.create_from_faces(faces)
	var hit := forehead.intersect_segment(Vector3(p.x,p.y,.15),Vector3(p.x,p.y,.041))
	if hit.is_empty(): return 0.
	var point: Vector3=hit.position
	return point.z
