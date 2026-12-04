extends SceneTree

# Run after changes to the bind mesh or tailoring formulas.
func _initialize() -> void:
	var model:=preload("res://assets/characters/base/Superhero_Male_FullBody.gltf").instantiate()
	var torso:MeshInstance3D=model.find_child("SuperHero_Male",true,false)
	for jacket:bool in [false,true]:
		var mesh:=tailored_surface(torso.mesh,0,jacket)
		var name:="jacket_bind" if jacket else "jersey_bind"
		var error:=ResourceSaver.save(mesh,"res://assets/characters/volleyball/"+name+".res",ResourceSaver.FLAG_COMPRESS)
		if error!=OK:
			model.free()
			quit(1)
			return
	model.free()
	quit()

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
