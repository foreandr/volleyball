extends SceneTree

# The kit shaders mask in bind-space UV2. Keep boundary triangles intact.
func _initialize() -> void:
	var source:=preload("res://assets/characters/volleyball/jersey_bind.res")
	var arrays:=source.surface_get_arrays(0)
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	for layer:String in ["sleeves","legs","face","forearms"]:
		var kept:=PackedInt32Array()
		var vertices:=PackedInt32Array()
		var remap:=PackedInt32Array()
		remap.resize(uv.size())
		remap.fill(-1)
		for tri in range(0,indices.size(),3):
			var a:=uv[indices[tri]]
			var b:=uv[indices[tri+1]]
			var c:=uv[indices[tri+2]]
			var lo:=a.min(b).min(c)
			var hi:=a.max(b).max(c)
			if layer=="sleeves" and (hi.y<1.275 or lo.x>.68 or hi.x<-.68): continue
			if layer=="legs" and (hi.y<.065 or lo.y>1.05): continue
			if layer=="forearms" and (hi.y<1.1 or (lo.x>-.25 and hi.x<.25)): continue
			if layer=="face" and (hi.y<1.54 or lo.x>.10 or hi.x<-.10): continue
			for j in 3:
				var original:=indices[tri+j]
				if remap[original]<0:
					remap[original]=vertices.size()
					vertices.append(original)
				kept.append(remap[original])
		var out:=arrays.duplicate()
		out[Mesh.ARRAY_INDEX]=kept
		for slot in Mesh.ARRAY_INDEX:
			if arrays[slot]==null: continue
			var stride:int=arrays[slot].size()/uv.size()
			assert(stride>0 and stride*uv.size()==arrays[slot].size())
			var stream=arrays[slot].slice(0,0)
			stream.resize(vertices.size()*stride)
			for i in vertices.size():
				for j in stride: stream[i*stride+j]=arrays[slot][vertices[i]*stride+j]
			out[slot]=stream
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out,[],{},source.surface_get_format(0))
		var path:="res://assets/characters/volleyball/"+layer+"_bind.res"
		if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
		print(layer," ",kept.size()/3," / ",indices.size()/3," triangles; ",vertices.size()," / ",uv.size()," vertices")
	quit()
