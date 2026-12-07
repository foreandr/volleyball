extends "res://scripts/animation_editor.gd"

const CLIPS := ["serve","left","middle","right"]
const TITLES := ["Serve","Left-side attack","Middle attack","Right-side attack"]
var clip_index := 0

var part_picker:=OptionButton.new()
var part_bones:=["hand_l","hand_r","spine_03","spine_02","calf_l","calf_r","lowerarm_l","lowerarm_r","upperarm_l","upperarm_r"]
var part_names:=["Left wrist","Right wrist","Chest","Back","Left knee","Right knee","Left elbow","Right elbow","Left shoulder","Right shoulder"]
var precise:=VBoxContainer.new()
var marked_clip:=-1
var marked_frame:=-1
var marked_pose:Dictionary={}
var range_status:=Label.new()
var carry_button:Button
var blend_button:Button
enum Span { FRAME, NEARBY, ONWARD }
var edit_span:=Span.NEARBY
var step_size:=OptionButton.new()
var active_button:Button
var change_amount:=Label.new()
var draft_status := Label.new()
var recorded_ball := MeshInstance3D.new()
var saved_revision := -1
var initialized := false

func clip_entry(index:int) -> Dictionary:
	return {"id":"studio_"+CLIPS[index],"name":TITLES[index],"category":"Serving" if CLIPS[index]=="serve" else "Attacking","type":"Spin" if CLIPS[index]=="serve" else "Line Hit"}

func clip_source(index:int) -> Animation:
	return load("res://assets/swing_studio/"+CLIPS[index]+".res") as Animation

func screen_title() -> String:
	return "ANIMATION EDITOR"

func _ready() -> void:
	StorySession.edit_entry=clip_entry(0)
	StorySession.edit_animation=clip_source(0)
	super._ready()
	StorySession.edit_animation=null
	StorySession.edit_entry={}
	angle_control.hide()
	reception_controls.hide()
	recorded_ball.mesh=ball_preview.ball.mesh
	preview_player.get_parent().add_child(recorded_ball)
	initialized=true
	var returning:Dictionary=StorySession.get_meta("studio_return",{})
	switch_clip(clampi(int(returning.get("clip",0)),0,CLIPS.size()-1))
	if returning.has("frame"):
		set_frame(returning.frame)
		select_bone(returning.bone)
		StorySession.remove_meta("studio_return")
	part_picker.grab_focus.call_deferred()
	get_window().title="Swing Studio"

func build_controls(controls:VBoxContainer) -> void:
	super.build_controls(controls)
	var column:=find_child("ScreenColumn",true,false) as VBoxContainer
	var header:=column.get_child(0)
	var motion_picker:=OptionButton.new()
	motion_picker.name="Motion"
	for title in TITLES:motion_picker.add_item(title)
	header.add_child(motion_picker)
	header.move_child(motion_picker,1)
	motion_picker.item_selected.connect(switch_clip)
	active_button=button("Use in drill",use_in_drill)
	active_button.tooltip_text="Make these edits active for this motion in the serve–pass–attack drill."
	active_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	active_button.custom_minimum_size.x=145
	active_button.add_theme_color_override("font_color",Color("80e5d3"))
	header.add_child(active_button)
	header.move_child(active_button,2)
	var split:=find_child("Workspace",true,false) as HSplitContainer
	split.move_child(split.get_child(1),0)
	split.split_offset=825
	var inspector:=VBoxContainer.new()
	inspector.add_theme_constant_override("separation",8)
	controls.add_child(inspector)
	controls.move_child(inspector,0)
	inspector.add_child(label("Body part",18))
	for title in part_names:part_picker.add_item(title)
	part_picker.tooltip_text="Choose here or click a joint on the player."
	inspector.add_child(part_picker)
	part_picker.item_selected.connect(func(index:int):
		if index<part_bones.size():select_bone(preview_player.skeleton.find_bone(part_bones[index])))
	var views:=HBoxContainer.new()
	inspector.add_child(views)
	views.add_child(button("Close-up",zoom_joint))
	views.add_child(button("Full body",full_pose))
	var amount:=HBoxContainer.new()
	inspector.add_child(amount)
	amount.add_child(label("Adjust by",16))
	for size in ["0.5°","1°","5°"]:step_size.add_item(size)
	step_size.select(1)
	amount.add_child(step_size)
	for pair in [["Tilt","Down","Up"],["Turn","Left","Right"],["Twist","−","+"]]:
		var row:=HBoxContainer.new()
		inspector.add_child(row)
		var caption:=label(pair[0],16)
		caption.custom_minimum_size.x=50
		row.add_child(caption)
		row.add_child(button(pair[1],nudge.bind(pair[0],-1)))
		row.add_child(button(pair[2],nudge.bind(pair[0],1)))
	inspector.add_child(label("Apply to",16))
	var scopes:=HFlowContainer.new()
	inspector.add_child(scopes)
	var choices:=ButtonGroup.new()
	var titles:=["This frame","Nearby frames","From here onward"]
	for index in titles.size():
		var choice:=button(titles[index],func():edit_span=index)
		choice.toggle_mode=true
		choice.button_group=choices
		choice.button_pressed=index==edit_span
		scopes.add_child(choice)
	inspector.add_child(change_amount)
	var transport:=play_button.get_parent()
	var slow:Button=transport.get_child(1)
	slow.text="¼ speed"
	undo_button.hide()
	redo_button.hide()
	var advanced:=button("More editing tools ▸",func():
		precise.visible=not precise.visible)
	inspector.add_child(advanced)
	inspector.add_child(precise)
	var dock:=VBoxContainer.new()
	column.add_child(dock)
	column.move_child(dock,column.get_child_count()-1)
	timeline.reparent(dock)
	transport.reparent(dock)
	frame_field.custom_minimum_size.x=118
	frame_field.get_parent().reparent(transport)
	contact_frame_button.reparent(transport)
	var range_row:=HBoxContainer.new()
	dock.add_child(range_row)
	range_row.add_child(button("Mark start",mark_start))
	carry_button=button("Carry edit to here",apply_interval.bind(false))
	blend_button=button("Blend poses to here",apply_interval.bind(true))
	range_row.add_child(carry_button)
	range_row.add_child(blend_button)
	range_row.add_child(range_status)
	range_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	range_status.add_theme_font_size_override("font_size",14)
	range_status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	carry_button.tooltip_text="Keep the marked adjustment through the current frame while the recorded body motion continues."
	blend_button.tooltip_text="Ease the selected body part from its marked pose to its current pose."
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	transport.add_child(spacer)
	transport.add_child(draft_status)
	for node in controls.get_children():
		if node!=inspector:node.reparent(precise)
	precise.hide()
	precise.visibility_changed.connect(func():advanced.text="More editing tools ▾" if precise.visible else "More editing tools ▸")

func nudge(kind:String,direction:int) -> void:
	set_playing(false)
	var degrees:float=[.5,1.,5.][step_size.selected]
	var axis:=preview_camera.global_basis.x
	if kind=="Turn":axis=Vector3.UP
	elif kind=="Twist":axis=bone_world(selected_bone).direction_to(endpoint_world(selected_bone))
	else:
		var limb:=bone_world(selected_bone).direction_to(endpoint_world(selected_bone))
		axis=limb.cross(Vector3.UP)
		if axis.length_squared()<.00001:axis=preview_camera.global_basis.x
	if axis.length_squared()<.00001:return
	remember_undo()
	var prior:Dictionary={}
	for bone in selected_roots():prior[bone]=session.offset_at(bone,frame)
	apply_world_turn(Quaternion(axis.normalized(),deg_to_rad(degrees*direction)))
	if edit_span!=Span.FRAME:
		for bone:int in prior:
			var delta_q:Quaternion=prior[bone].inverse()*session.offset_at(bone,frame)
			var first:=maxi(0,frame-6) if edit_span==Span.NEARBY else frame+1
			var last:int=mini(session.last_frame,frame+6) if edit_span==Span.NEARBY else session.last_frame
			for f in range(first,last+1):
				if f==frame:continue
				var w:=1.-smoothstep(0.,7.,absf(f-frame)) if edit_span==Span.NEARBY else 1.
				session.set_offset(bone,f,(session.offset_at(bone,f)*Quaternion.IDENTITY.slerp(delta_q,w)).normalized())
	sample_editor_pose()
	refresh_rotation()
	change_amount.text="%s · %s %+.1f°" % [part_picker.get_item_text(part_picker.selected),kind,degrees*direction]

func mark_start() -> void:
	set_playing(false)
	marked_clip=clip_index
	marked_frame=frame
	marked_pose.clear()
	for bone in scope_bones():
		var joint:=str(session.rig.get_bone_name(bone))
		marked_pose[joint]={}
	refresh_marked_pose()
	range_status.text="%s · %s · frame %d" % [TITLES[clip_index],bone_label(str(session.rig.get_bone_name(selected_bone))) if selected_group=="Individual Joint" else selected_group,frame]
	range_status.tooltip_text=range_status.text
	refresh_interval()

func refresh_marked_pose() -> void:
	if clip_index!=marked_clip:return
	for joint:String in marked_pose:
		var bone:int=session.rig.find_bone(joint)
		var offset:Quaternion=session.offset_at(bone,marked_frame)
		var shift:Vector3=session.position_offset_at(bone,marked_frame)
		marked_pose[joint]={"offset":offset,"shift":shift,"rotation":session.source_rotation(bone,marked_frame)*offset,
			"position":session.source_position(bone,marked_frame)+shift}

func refresh_interval() -> void:
	if not is_instance_valid(carry_button):return
	var cross_clip:=marked_clip!=clip_index
	carry_button.disabled=marked_frame<0 or (not cross_clip and frame<=marked_frame)
	blend_button.disabled=marked_frame<0 or (frame<1 if cross_clip else frame<=marked_frame+1)

func apply_interval(blend:bool) -> void:
	if marked_pose.is_empty():return
	set_playing(false)
	var cross_clip:=marked_clip!=clip_index
	refresh_marked_pose()
	var first:=0 if cross_clip else marked_frame
	if frame<first or (blend and frame-first<(1 if cross_clip else 2)):return
	remember_undo()
	for joint:String in marked_pose:
		var bone:int=session.rig.find_bone(joint)
		if bone<0:continue
		var start:Dictionary=marked_pose[joint]
		var end_rotation:Quaternion=session.source_rotation(bone,frame)*session.offset_at(bone,frame)
		var end_position:Vector3=session.source_position(bone,frame)+session.position_offset_at(bone,frame)
		# Both endpoints stay authoritative. A different clip starts at the marked pose.
		var begin:=first if cross_clip else first+1
		var stop:=frame if blend else frame+1
		for f in range(begin,stop):
			var offset:Quaternion=start.offset
			var shift:Vector3=start.shift
			if blend:
				var t:=smoothstep(float(first),float(frame),float(f))
				var rotation:Quaternion=start.rotation.slerp(end_rotation,t)
				offset=session.source_rotation(bone,f).inverse()*rotation
				shift=Vector3(start.position).lerp(end_position,t)-Vector3(session.source_position(bone,f))
			session.set_offset(bone,f,offset)
			if not shift.is_zero_approx() or session.position_edits.has(joint):
				if not session.position_edits.has(joint):session.position_edits[joint]={}
				session.position_edits[joint][f]=shift
	sample_editor_pose()
	refresh_rotation()
	draft_status.text="Blended frames %d–%d" % [first,frame] if blend else "Carried edit through frame %d" % frame

func use_in_drill() -> void:
	set_playing(false)
	var settings:=ConfigFile.new()
	settings.set_value("pose","rotations",session.edits)
	settings.set_value("pose","positions",session.position_edits)
	settings.set_value("pose","contact",contact_frame())
	if settings.save("user://studio_active_"+CLIPS[clip_index]+".cfg")==OK:
		persist()
		StorySession.set_meta("studio_return",{"clip":clip_index,"frame":frame,"bone":selected_bone})
		MenuPresentation.load_scene("res://scenes/serve_attack_lab.tscn")
	else:draft_status.text="Could not apply edits"

func zoom_joint() -> void:
	view_focus=bone_world(selected_bone)
	view_distance=1.15
	update_camera()

func full_pose() -> void:
	view_focus=preview_player.position+Vector3.UP*1.40
	view_distance=3.8
	update_camera()

func select_bone(index:int) -> void:
	super.select_bone(index)
	var joint:=str(preview_player.skeleton.get_bone_name(index))
	var pos:=part_bones.find(joint)
	if part_picker.item_count>part_names.size():part_picker.remove_item(part_names.size())
	if pos<0:
		part_picker.add_item(bone_label(joint))
		pos=part_names.size()
	part_picker.select(pos)
	change_amount.text=""

func open_menu() -> void:
	if initialized:persist()
	MenuPresentation.load_scene("res://scenes/story_animations.tscn")

func switch_clip(index:int) -> void:
	if initialized and saved_revision>=0:
		refresh_marked_pose()
		persist()
	set_playing(false)
	clip_index=index
	(find_child("Motion",true,false) as OptionButton).select(index)
	change_amount.text=""
	entry=clip_entry(index)
	session.replace_source(clip_source(index))
	var draft:=ConfigFile.new()
	if draft.load(draft_path())==OK:
		session.edits=draft.get_value("pose","rotations",{})
		session.position_edits=draft.get_value("pose","positions",{})
	saved_revision=session.revision
	draft_status.text="Draft restored" if not session.edits.is_empty() or not session.position_edits.is_empty() else "Recorded drill pose"
	frame_field.max_value=session.last_frame
	timeline.max_value=session.last_frame
	undo_history.clear()
	redo_history.clear()
	refresh_history()
	copy_name.text=TITLES[index]+" Copy"
	set_frame(contact_frame())
	focus_wrist("l")
	orbit_yaw=-1.0
	orbit_pitch=.10
	view_distance=4.1
	view_focus=preview_player.position+Vector3.UP*1.18
	update_camera()

func focus_wrist(side:String) -> void:
	select_bone(preview_player.skeleton.find_bone("hand_"+side))

func handle_keyboard(event:InputEventKey) -> void:
	if event.alt_pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		shift_joint_keys(-1 if event.keycode==KEY_LEFT else 1)
		get_viewport().set_input_as_handled()
	else: super.handle_keyboard(event)

func shift_joint_keys(amount:int) -> void:
	if playing: set_playing(false)
	var selected:=scope_bones()
	var affected:=false
	for bone in selected:
		var joint:=str(session.rig.get_bone_name(bone))
		for layer:Dictionary in [session.edits,session.position_edits]:
			for key:int in layer.get(joint,{}):
				if key+amount<0 or key+amount>session.last_frame:
					draft_status.text="An edited frame is at the clip boundary"
					return
				affected=true
	if not affected:
		draft_status.text="Edit a joint before shifting its timing"
		return
	remember_undo()
	for bone in selected:
		var joint:=str(session.rig.get_bone_name(bone))
		for layer:Dictionary in [session.edits,session.position_edits]:
			if not layer.has(joint): continue
			var moved:={}
			for key:int in layer[joint]: moved[key+amount]=layer[joint][key]
			layer[joint]=moved
	session.revision+=1
	set_frame(frame+amount)

func contact_frame() -> int:
	return int(session.source.get_meta("editor_initial_frame",0))

func refresh_contact_frame() -> void:
	refresh_interval()
	contact_frame_button.show()
	var offset:=frame-contact_frame()
	contact_frame_button.text="At contact · frame %d" % frame if offset==0 else "Go to contact · %d frames %s" % [absi(offset),"before" if offset<0 else "after"]

func sample_editor_pose() -> void:
	session.sample(frame)
	if initialized: place_recording(float(frame))

func place_recording(at:float) -> void:
	var roots:Array=session.source.get_meta("actor_frames")
	var balls:PackedVector3Array=session.source.get_meta("ball_frames")
	var i:=clampi(floori(at),0,roots.size()-1)
	var j:=mini(i+1,roots.size()-1)
	var blend:=clampf(at-i,0.,1.)
	var origin:Transform3D=roots[contact_frame()]
	origin.origin.y=0.
	preview_player.transform=origin.affine_inverse()*Transform3D(roots[i]).interpolate_with(roots[j],blend)
	recorded_ball.position=origin.affine_inverse()*balls[i].lerp(balls[j],blend)

func draft_path() -> String:
	return "user://swing_studio_"+CLIPS[clip_index]+".cfg"

func persist() -> void:
	if saved_revision==session.revision: return
	var draft:=ConfigFile.new()
	draft.set_value("pose","rotations",session.edits)
	draft.set_value("pose","positions",session.position_edits)
	if draft.save(draft_path())==OK:
		saved_revision=session.revision
		draft_status.text="Draft saved locally"
	else: draft_status.text="Could not save draft"

func _process(delta:float) -> void:
	super._process(delta)
	if not initialized:return
	if playing: place_recording(playhead)
	persist()

func _exit_tree() -> void:
	if initialized:persist()

func save_copy() -> void:
	set_playing(false)
	for field in rotation_fields:
		if field.get_line_edit().has_focus():field.apply()
	var saved:=Catalog.save_copy(session.bake(),entry,copy_name.text)
	draft_status.text="Saved "+str(saved.name) if not saved.is_empty() else "Could not save named copy"
