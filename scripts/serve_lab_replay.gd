extends Control

const MatchReplay := preload("res://scripts/match_replay.gd")
const CameraControls := preload("res://scripts/replay_controls.gd")
const Xbox := preload("res://scripts/xbox_controls.gd")
const MAX_FRAMES := 480

signal return_to_pause

var frames:Array[Dictionary]=[]
var previous:Array[Dictionary]=[]
var clip:Array[Dictionary]=[]
var capture_clock:=0.
var rep_finished:=false
var clock:=0.
var active:=false
var playing:=false
var frame_meter:Dictionary={}
var speed:=.25
var reader:=MatchReplay.new()
var actor:Node3D
var teammates:Array[Node3D]=[]
var ball:Node3D
var camera:Camera3D
var restore:Dictionary={}
var original_camera:Transform3D
var original_fov:float
var modifiers:Array[SkeletonModifier3D]=[]
var rail:Control
var timeline:=HSlider.new()
var caption:=Label.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var footer:=HFlowContainer.new()
	var stack:VBoxContainer=MenuPresentation.match_prompt_rail(self,footer)
	rail=stack.get_parent()
	Xbox.prompts(footer,[["LT","Rewind"],["RT","Advance"],[JOY_BUTTON_A,"Play / pause"],["D-pad Left/Right","Frame"],["LS","Move"],["RS","Look"],[JOY_BUTTON_RIGHT_STICK,"Speed"],[JOY_BUTTON_B,"Return"]])
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(caption)
	stack.move_child(caption,0)
	timeline.focus_mode=Control.FOCUS_NONE
	timeline.step=.001
	stack.add_child(timeline)
	timeline.value_changed.connect(func(time:float):
		playing=false
		seek(time))
	hide()

func next_rep() -> void:
	if frames.size()>1 and (rep_finished or previous.is_empty()): previous=frames
	frames=[]
	rep_finished=false
	capture_clock=0.

func capture(player:Node3D,volleyball:Node3D,meter:Dictionary,rendered:=false) -> Dictionary:
	var snapshot:=capture_player(player,rendered)
	snapshot.time=capture_clock
	snapshot.ball=volleyball.global_transform
	snapshot.meter=meter
	snapshot.team=[]
	for teammate in teammates: snapshot.team.append(capture_player(teammate,rendered))
	return snapshot

func capture_player(player:Node3D,rendered:bool) -> Dictionary:
	var bones:=reader.capture_bones(player.skeleton)
	if rendered:
		for modifier in player.skeleton.get_children():
			if modifier is SkeletonModifier3D and modifier.active and "replay_bones" in modifier:
				modifier.replay_bones=bones
				break
	return {"actor":player.transform,"left":player.mirror_animation,"bones":bones,"visible":player.visible}

func record(player:Node3D,volleyball:Node3D,meter:Dictionary,delta:float) -> void:
	capture_clock+=delta
	if not frames.is_empty() and capture_clock-float(frames.back().time)<1./60.-.0001: return
	frames.append(capture(player,volleyball,meter,true))
	if frames.size()>MAX_FRAMES: frames.pop_front()

func can_open() -> bool:
	return previous.size()>1 or frames.size()>1

func open(player:Node3D,volleyball:Node3D,view:Camera3D) -> void:
	if active or not can_open(): return
	var use_current:=frames.size()>1 and (rep_finished or previous.size()<2)
	clip=frames if use_current else previous
	actor=player
	ball=volleyball
	camera=view
	original_camera=camera.global_transform
	original_fov=camera.fov
	restore=capture(actor,ball,{})
	modifiers.clear()
	for participant in [actor]+teammates:
		for child in participant.skeleton.get_children():
			if child is SkeletonModifier3D and child.active:
				modifiers.append(child)
				child.active=false
	active=true
	playing=true
	timeline.max_value=float(clip.back().time)-float(clip.front().time)
	seek(0.)
	show()

func close() -> void:
	if not active: return
	apply_pose(restore,restore,0.)
	for modifier in modifiers: modifier.active=true
	modifiers.clear()
	camera.global_transform=original_camera
	camera.fov=original_fov
	active=false
	playing=false
	clip=[]
	frame_meter={}
	hide()

func seek(time:float) -> void:
	if not active: return
	clock=clampf(time,0.,timeline.max_value)
	var absolute:=clock+float(clip.front().time)
	var upper:=0
	while upper<clip.size()-1 and float(clip[upper].time)<absolute: upper+=1
	var first:=clip[maxi(0,upper-1)]
	var second:=clip[upper]
	var fraction:=clampf(inverse_lerp(float(first.time),float(second.time),absolute),0.,1.) if upper>0 else 0.
	apply_pose(first,second,fraction)
	frame_meter=first.meter if fraction<.5 else second.meter
	timeline.set_value_no_signal(clock)
	caption.text="Serve replay  /  %.2fx  /  Frame %d of %d"%[speed,upper+1,clip.size()]

func apply_pose(first:Dictionary,second:Dictionary,weight:float) -> void:
	ball.global_transform=first.ball.interpolate_with(second.ball,weight)
	apply_player(actor,first,second,weight)
	for i in teammates.size(): apply_player(teammates[i],first.team[i],second.team[i],weight)

func apply_player(player:Node3D,first:Dictionary,second:Dictionary,weight:float) -> void:
	player.visible=first.visible
	if player.mirror_animation!=first.left: player.set_animation_mirror(first.left)
	player.transform=MatchReplay.interpolate_actor_root(first.actor,second.actor,weight)
	var rig:Skeleton3D=player.skeleton
	for i in first.bones.size():
		var pose:Transform3D=first.bones[i]
		rig.set_bone_pose(i,pose.interpolate_with(second.bones[i],weight))

func _process(delta:float) -> void:
	if not active: return
	var pads:=Input.get_connected_joypads()
	var pad:int=pads[0] if not pads.is_empty() else -1
	CameraControls.move_camera(camera,pad,delta,false)
	var scrub:=CameraControls.scrub(pad)
	if scrub!=0.:
		playing=false
		seek(clock+delta*scrub)
	elif playing:
		seek(clock+delta*speed)
		if clock>=timeline.max_value: playing=false

func toggle_playing() -> void:
	if not playing and clock>=timeline.max_value: seek(0.)
	playing=not playing

func _input(event:InputEvent) -> void:
	if not active: return
	if event is InputEventJoypadButton and event.pressed:
		var button:int=event.button_index
		if button==Xbox.physical(JOY_BUTTON_A): toggle_playing()
		elif button==Xbox.physical(JOY_BUTTON_B): return_to_pause.emit()
		elif button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			playing=false
			seek(clock+(-1. if button==JOY_BUTTON_DPAD_LEFT else 1.)/60.)
		elif button==Xbox.physical(JOY_BUTTON_RIGHT_STICK):
			speed=1. if speed<1. else .25
			seek(clock)
		else: return
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: toggle_playing()
			KEY_LEFT,KEY_RIGHT:
				playing=false
				seek(clock+(-1. if event.physical_keycode==KEY_LEFT else 1.)/60.)
			_: return
		get_viewport().set_input_as_handled()
	elif CameraControls.mouse_camera(camera,event):
		get_viewport().set_input_as_handled()
