extends RefCounted

# Boundaries are measured on the studio recordings at 60 Hz. The contact frame
# anchors them when reopening an older named take from another attack lane.
static func phases(source:Animation,serve:bool) -> Dictionary:
	if source.has_meta("studio_setting"):return {"Prepare hands":0,"Release":21,"Follow-through":29}
	if not source.has_meta("actor_frames"):return {}
	var hit:=int(source.get_meta("editor_initial_frame",85))
	var first:=0
	var starts:Dictionary={}
	var names:=["Toss and approach" if serve else "Approach feet","Backswing","Takeoff and arm lift","Pullback","Swing to contact","Follow-through"]
	var offsets:=[-85,-57,-41,-23,-7,1] if serve else [-85,-61,-39,-19,-5,1]
	for i in names.size():
		var start:=maxi(first,hit+int(offsets[i])) if i>0 else 0
		if start+1>=roundi(source.length*60.):break
		starts[names[i]]=start
		first=start+2
	return starts

static func slice(source:Animation,first:int,last:int) -> Animation:
	var part:=Animation.new()
	part.length=(last-first)/60.
	part.step=1./60.
	part.set_meta("editor_frame_count",last-first+1)
	for track in source.get_track_count():
		var kind:=source.track_get_type(track)
		if kind not in [Animation.TYPE_ROTATION_3D,Animation.TYPE_POSITION_3D]:continue
		var out:=part.add_track(kind)
		part.track_set_path(out,source.track_get_path(track))
		for f in range(first,last+1):
			var t:float=f/60.
			var local:float=(f-first)/60.
			if kind==Animation.TYPE_ROTATION_3D:part.rotation_track_insert_key(out,local,source.rotation_track_interpolate(track,t))
			else:part.position_track_insert_key(out,local,source.position_track_interpolate(track,t))
	return part

static func region(layer:Dictionary,first:int,last:int) -> Dictionary:
	var result:={}
	for joint in layer:
		var keys:={}
		for f:int in layer[joint]:
			if f>=first and f<=last:keys[f-first]=layer[joint][f]
		if not keys.is_empty():result[joint]=keys
	return result

static func replace_region(layer:Dictionary,local:Dictionary,first:int,last:int) -> void:
	for joint in layer.keys():
		for f:int in layer[joint].keys():
			if f>=first and f<=last:layer[joint].erase(f)
		if layer[joint].is_empty():layer.erase(joint)
	for joint in local:
		if not layer.has(joint):layer[joint]={}
		for f:int in local[joint]:layer[joint][first+f]=local[joint][f]

# Blend only the changes, leaving the original recorded arc and contact time intact.
static func stitched(layer:Dictionary,starts:Dictionary,rotation:bool) -> Dictionary:
	var result:=layer.duplicate(true)
	for joint in layer:
		var keys:Dictionary=layer[joint]
		for first:int in starts.values():
			if first==0 or (not keys.has(first-1) and not keys.has(first)):continue
			var neutral:Variant=Quaternion.IDENTITY if rotation else Vector3.ZERO
			var left:Variant=keys.get(first-1,neutral)
			var right:Variant=keys.get(first,neutral)
			for f in range(first,first+3):
				var t:=smoothstep(0.,4.,float(f-first+1))
				var current:Variant=keys.get(f,neutral)
				if rotation:result[joint][f]=(Quaternion.IDENTITY.slerp(left*right.inverse(),1.-t)*current).normalized()
				else:result[joint][f]=current+(left-right)*(1.-t)
	return result

# Apply a mirrored grip in hand space so the wrist and arm keep their authored path.
static func pullback_hands(source:Animation,base_clip:Animation,rig:Skeleton3D,closed:bool) -> Animation:
	var result:=source.duplicate(true) as Animation
	for side:String in ["l","r"]:
		var across:=rig.get_bone_global_rest(rig.find_bone("index_01_"+side)).origin-rig.get_bone_global_rest(rig.find_bone("pinky_01_"+side)).origin
		across=across.normalized()*(1. if side=="l" else -1.)
		for digit:String in ["index","middle","ring","pinky","thumb"]:
			for joint:String in ["01","02","03"]:
				var name_:=digit+"_"+joint+"_"+side
				var id:=rig.find_bone(name_)
				var rest:=rig.get_bone_rest(id).basis.get_rotation_quaternion()
				var axis:Vector3=rig.get_bone_global_rest(id).basis.inverse()*across
				var curl:=0. if not closed else (0.42 if digit=="thumb" else (0.83 if joint=="03" else 1.18))
				var target:Quaternion=(rest*Quaternion(axis.normalized(),curl)).normalized()
				var path:=NodePath("Armature/Skeleton3D:"+name_)
				var original:=base_clip.find_track(path,Animation.TYPE_ROTATION_3D)
				var track:=result.find_track(path,Animation.TYPE_ROTATION_3D)
				if track>=0:result.remove_track(track)
				track=result.add_track(Animation.TYPE_ROTATION_3D)
				result.track_set_path(track,path)
				for f in range(roundi(source.length*60.)+1):
					var time:=minf(source.length,f/60.)
					var base:=base_clip.rotation_track_interpolate(original,time) if original>=0 else rest
					var weight:=smoothstep(0.,.2,time/source.length)*(1.-smoothstep(.8,1.,time/source.length))
					result.rotation_track_insert_key(track,time,base.slerp(target,weight))
	return result
