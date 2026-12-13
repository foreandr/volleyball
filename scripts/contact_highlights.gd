extends RefCounted

# Replace snapshots rather than mutating events already stored by replay.
var events:Dictionary={}
var lights:Dictionary={}
var time:=0.
var actors:Array=[]

func strike(actor:Node3D,point:Vector3) -> void:
	var rig:Skeleton3D=actor.skeleton
	var local:=rig.to_local(point)
	var left:=rig.get_bone_global_pose(rig.find_bone("hand_l")).origin
	var right:=rig.get_bone_global_pose(rig.find_bone("hand_r")).origin
	touch(actor,"hand",int(local.distance_squared_to(right)<local.distance_squared_to(left)))

func touch(actor:Node3D,part:String,side:=-1) -> void:
	if not actors.has(actor): actors.append(actor)
	record(actors,actors.find(actor),part,side,time)

func record(players:Array,index:int,part:String,side:int,now:float) -> void:
	if index<0 or index>=players.size(): return
	var recent:Array=[]
	for previous in events.get("contacts",[]):
		if previous.actor!=index and now-previous.time<.46: recent.append(previous)
	recent.append({"time":now,"actor":index,"part":part,"side":side})
	events={"time":now,"contacts":recent}
	display(players,events,now)

func advance(delta:float) -> void:
	time+=delta
	if events.is_empty() and lights.is_empty(): return
	display(actors,events,time)
	if time-events.get("time",time)>=.46: events={}

func display(players:Array,snapshot:Dictionary,now:float) -> void:
	var active:Dictionary={}
	if StorySession.game_options.get_value("video","block_highlight",true):
		# Old replays contain one block directly.
		var entries:Array=snapshot.get("contacts",[])
		if snapshot.has("actor"): entries=[snapshot]
		for event in entries:
			var index:int=event.actor
			if index<0 or index>=players.size() or not is_instance_valid(players[index]): continue
			var age:float=now-event.time
			if age<0. or age>=.46: continue
			active[index]=true
			if not lights.has(index): lights[index]=preload("res://scripts/block_contact_light.gd").new()
			lights[index].display(players,event,now)
	for index in lights.keys():
		if not active.has(index):
			lights[index].clear()
			lights.erase(index)
