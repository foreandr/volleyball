extends SceneTree

# Regenerate the first athlete build when changing the uniform fit or bind meshes.
func _initialize() -> void:
	var kit = preload("res://scripts/practice_kit.gd")
	for mesh: ArrayMesh in [kit.JERSEY_BIND,kit.SLEEVE_BIND,kit.LEG_BIND,kit.FACE_BIND,preload("res://assets/characters/volleyball/body.res"),preload("res://assets/characters/volleyball/outfit.res")]:
		var fitted: ArrayMesh=kit.fit_mesh(mesh,false,0,.77)
		var path: String=kit.default_fit_path(mesh)
		var err:=ResourceSaver.save(fitted,path,ResourceSaver.FLAG_COMPRESS)
		if err!=OK:
			push_error("Could not save "+path)
			quit(1)
			return
		print("BAKED ",path)
	quit()
