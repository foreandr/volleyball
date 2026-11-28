# Regenerate with Godot --headless --path . --script res://tools/bake_attack_camp_approach.gd
extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var camp: Node = load("res://scenes/attacking_camp.tscn").instantiate()
	root.add_child(camp)
	camp.set_process(false)
	var result: Dictionary = await camp.sample_attack_clip(true,true,false,true,{"x":-3.4})
	var source: Animation = result.clip
	var takeoff: float = camp.attack_jump.load_duration()
	var clip := Animation.new()
	clip.resource_name = "Attack Camp three-step approach"
	clip.length = takeoff
	for i in source.get_track_count():
		if source.track_get_type(i)!=Animation.TYPE_ROTATION_3D: continue
		var path := source.track_get_path(i)
		var bone := String(path.get_concatenated_subnames())
		if not (bone.begins_with("spine_") or bone in ["clavicle_l","clavicle_r","upperarm_l","upperarm_r","lowerarm_l","lowerarm_r","hand_l","hand_r"]): continue
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track,path)
		for frame in range(floori(takeoff*60.)+1):
			var time := frame/60.
			clip.rotation_track_insert_key(track,time,source.rotation_track_interpolate(i,time))
		clip.rotation_track_insert_key(track,takeoff,source.rotation_track_interpolate(i,takeoff))
	camp.free()
	quit(ResourceSaver.save(clip,"res://assets/animations/attack_camp_approach.res"))
