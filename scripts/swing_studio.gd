extends "res://scripts/animation_editor.gd"

const CLIPS := ["serve","left","middle","right"]
const TITLES := ["Serve","Left-side attack","Middle attack","Right-side attack"]
var clip_index := 0
var library:=Tree.new()
var positions:=OptionButton.new()
var rebuilding:=false
var studio_window:Window
var previous_aspect:Window.ContentScaleAspect

var rotation_title:=Label.new()
var marked_clip:=""
var marked_frame:=-1
var marked_pose:Dictionary={}
var range_status:=Label.new()
var carry_button:Button
var blend_button:Button
enum Span { FRAME, NEARBY, ONWARD }
var edit_span:=Span.NEARBY
var active_button:Button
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
	studio_window=get_window()
	previous_aspect=studio_window.content_scale_aspect
	studio_window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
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
	switch_clip(clampi(int(returning.get("clip",0)),0,CLIPS.size()-1),returning.get("version",{}))
	rebuild_library()
	if returning.has("frame"):
		set_frame(returning.frame)
		select_bone(returning.bone)
		StorySession.remove_meta("studio_return")
	preview.grab_focus.call_deferred()
	get_window().title="Swing Studio"

func build_controls(controls:VBoxContainer) -> void:
	super.build_controls(controls)
	var column:=find_child("ScreenColumn",true,false) as VBoxContainer
	var header:=column.get_child(0)
	active_button=button("Use in drill",use_in_drill)
	active_button.tooltip_text="Make these edits active for this motion in the serve–pass–attack drill."
	active_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	active_button.custom_minimum_size.x=145
	active_button.add_theme_color_override("font_color",Color("80e5d3"))
	header.add_child(active_button)
	header.move_child(active_button,1)
	var split:=find_child("Workspace",true,false) as HSplitContainer
	split.move_child(split.get_child(1),0)
	split.split_offset=710
	var sidebar:=VBoxContainer.new()
	sidebar.name="AnimationLibrary"
	sidebar.custom_minimum_size.x=175
	var workspace:=split.get_parent()
	workspace.add_child(sidebar)
	workspace.move_child(sidebar,0)
	sidebar.add_child(label("Animation library",18))
	library.hide_root=true
	library.size_flags_vertical=Control.SIZE_EXPAND_FILL
	sidebar.add_child(library)
	library.item_selected.connect(on_library_selection)
	for i in range(1,CLIPS.size()):positions.add_item(TITLES[i],i)
	positions.tooltip_text="Spike position in the recorded drill"
	sidebar.add_child(positions)
	positions.item_selected.connect(func(index:int):switch_clip(positions.get_item_id(index)))
	var margin:=column.get_parent() as MarginContainer
	margin.add_theme_constant_override("margin_left",8)
	margin.add_theme_constant_override("margin_right",8)
	var inspector:=VBoxContainer.new()
	inspector.add_theme_constant_override("separation",8)
	controls.add_child(inspector)
	controls.move_child(inspector,0)
	inspector.add_child(label("Apply rotation change to",16))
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
	inspector.add_child(rotation_title)
	var axes:=HBoxContainer.new()
	inspector.add_child(axes)
	for field in rotation_fields:
		field.reparent(axes)
		field.suffix="°"
		field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.get_node("JointMarkers").free()
	group_picker.hide()
	bone_picker.hide()
	for child in controls.get_children():
		if child is Label and child.text=="Rotation":child.free()
	var transport:=play_button.get_parent()
	var slow:Button=transport.get_child(1)
	slow.text="¼ speed"
	undo_button.hide()
	redo_button.hide()
	var keys:=controls.get_node("JointFrameActions")
	var mark:Button=keys.get_child(0)
	var restore:Button=keys.get_child(1)
	mark.text="Mark frame"
	mark.tooltip_text="Add a timeline mark for this joint at the current frame. Edits save automatically."
	restore.free()
	keys.reparent(inspector)
	inspector.add_child(label("Freeze joint angle",16))
	next_pose_button.text="On next frame"
	later_pose_button.text="Through end of clip"
	next_pose_button.tooltip_text="Give this joint the same local pose on the next frame."
	later_pose_button.tooltip_text="Keep this joint in the same local pose on every remaining frame."
	next_pose_button.get_parent().reparent(inspector)
	inspector.add_child(label("Save a version",16))
	copy_name.reparent(inspector)
	copy_name.placeholder_text="Version name"
	copy_button.reparent(inspector)
	copy_button.text="Save to animation library"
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

func apply_world_turn(turn:Quaternion) -> void:
	var prior:Dictionary={}
	for bone in selected_roots():prior[bone]=session.offset_at(bone,frame)
	super.apply_world_turn(turn)
	if edit_span!=Span.FRAME:
		for bone:int in prior:
			var delta_q:Quaternion=prior[bone].inverse()*session.offset_at(bone,frame)
			var first:=maxi(0,frame-6) if edit_span==Span.NEARBY else frame+1
			var last:int=mini(session.last_frame,frame+6) if edit_span==Span.NEARBY else session.last_frame
			for f in range(first,last+1):
				if f==frame:continue
				var w:=1.-smoothstep(0.,7.,absf(f-frame)) if edit_span==Span.NEARBY else 1.
				session.set_offset(bone,f,(session.offset_at(bone,f)*Quaternion.IDENTITY.slerp(delta_q,w)).normalized())

func mark_start() -> void:
	set_playing(false)
	marked_clip=entry.id
	marked_frame=frame
	marked_pose.clear()
	for bone in scope_bones():
		var joint:=str(session.rig.get_bone_name(bone))
		marked_pose[joint]={}
	refresh_marked_pose()
	range_status.text="%s · %s · frame %d" % [entry.name,bone_label(str(session.rig.get_bone_name(selected_bone))) if selected_group=="Individual Joint" else selected_group,frame]
	range_status.tooltip_text=range_status.text
	refresh_interval()

func refresh_marked_pose() -> void:
	if entry.id!=marked_clip:return
	for joint:String in marked_pose:
		var bone:int=session.rig.find_bone(joint)
		var offset:Quaternion=session.offset_at(bone,marked_frame)
		var shift:Vector3=session.position_offset_at(bone,marked_frame)
		marked_pose[joint]={"offset":offset,"shift":shift,"rotation":session.source_rotation(bone,marked_frame)*offset,
			"position":session.source_position(bone,marked_frame)+shift}

func refresh_interval() -> void:
	if not is_instance_valid(carry_button):return
	var cross_clip:bool=marked_clip!=entry.id
	carry_button.disabled=marked_frame<0 or (not cross_clip and frame<=marked_frame)
	blend_button.disabled=marked_frame<0 or (frame<1 if cross_clip else frame<=marked_frame+1)

func apply_interval(blend:bool) -> void:
	if marked_pose.is_empty():return
	set_playing(false)
	var cross_clip:bool=marked_clip!=entry.id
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
	var rotations:Dictionary=session.edits
	var offsets:Dictionary=session.position_edits
	if not str(entry.id).begins_with("studio_"):
		var original:=EditSession.new(clip_source(clip_index),session.rig)
		rotations={}
		offsets={}
		for bone in session.rig.get_bone_count():
			var joint:=str(session.rig.get_bone_name(bone))
			for f in session.last_frame+1:
				var q:Quaternion=original.source_rotation(bone,f).inverse()*session.source_rotation(bone,f)*session.offset_at(bone,f)
				if not q.is_equal_approx(Quaternion.IDENTITY) and not q.is_equal_approx(-Quaternion.IDENTITY):
					if not rotations.has(joint):rotations[joint]={}
					rotations[joint][f]=q.normalized()
				var v:Vector3=session.source_position(bone,f)+session.position_offset_at(bone,f)-original.source_position(bone,f)
				if not v.is_zero_approx():
					if not offsets.has(joint):offsets[joint]={}
					offsets[joint][f]=v
	settings.set_value("pose","rotations",rotations)
	settings.set_value("pose","positions",offsets)
	settings.set_value("pose","contact",contact_frame())
	if settings.save("user://studio_active_"+CLIPS[clip_index]+".cfg")==OK:
		persist()
		StorySession.set_meta("studio_return",{"clip":clip_index,"frame":frame,"bone":selected_bone,"version":entry if not str(entry.id).begins_with("studio_") else {}})
		MenuPresentation.load_scene("res://scenes/serve_attack_lab.tscn")
	else:draft_status.text="Could not apply edits"

func select_bone(index:int) -> void:
	super.select_bone(index)
	bone_picker.hide()
	rotation_title.text="%s rotation" % bone_label(str(preview_player.skeleton.get_bone_name(index)))

func handle_points() -> Array[Dictionary]:
	var points:=super.handle_points()
	if selected_bone<0 or session==null:return points
	var rig:Skeleton3D=preview_player.skeleton
	var joint:=str(rig.get_bone_name(selected_bone))
	if not (joint.begins_with("hand_") or Groups.finger(joint)):return points
	for index in rig.get_bone_count():
		var candidate:=str(rig.get_bone_name(index))
		if index==selected_bone or not Groups.finger(candidate) or candidate.right(2)!=joint.right(2):continue
		var point:=endpoint_world(index)
		if not preview_camera.is_position_behind(point):
			points.append({"bone":index,"screen":preview_camera.unproject_position(point)})
	return points

func open_menu() -> void:
	if initialized:persist()
	MenuPresentation.load_scene("res://scenes/story_animations.tscn")

func rebuild_library() -> void:
	rebuilding=true
	library.clear()
	var root_item:=library.create_item()
	var categories:Dictionary={}
	for title in ["Serving","Attacking","Setting","Forearm reception","Blocking","Chasing"]:
		add_category(root_item,categories,title)
	add_library_entry(categories.Serving,clip_entry(0),"Official serve")
	add_library_entry(categories.Attacking,clip_entry(1),"Official spike")
	var known:Dictionary={}
	for item:Dictionary in Catalog.entries("Forearm reception","Forearm")+Catalog.ENTRIES+Catalog.custom_entries():
		if known.has(item.id):continue
		known[item.id]=true
		var category:=Catalog.category_name(item.category)
		if not categories.has(category):add_category(root_item,categories,category)
		add_library_entry(categories[category],item,item.name)
	for category:String in categories:
		var parent:TreeItem=categories[category]
		if parent.get_child_count()==0:
			var empty:=library.create_item(parent)
			empty.set_text(0,"No saved animations")
			empty.set_selectable(0,false)
		parent.collapsed=category!=Catalog.category_name(entry.category)
	rebuilding=false

func add_category(root_item:TreeItem,categories:Dictionary,title:String) -> void:
	var item:=library.create_item(root_item)
	item.set_text(0,"Spikes" if title=="Attacking" else title)
	categories[title]=item

func add_library_entry(parent:TreeItem,data:Dictionary,title:String) -> void:
	var item:=library.create_item(parent)
	item.set_text(0,title)
	item.set_tooltip_text(0,title)
	item.set_metadata(0,data)
	if data.id==entry.id or (data.id=="studio_left" and CLIPS.find(str(entry.id).trim_prefix("studio_"))>0):
		item.select(0)

func on_library_selection() -> void:
	if rebuilding:return
	var item:=library.get_selected()
	if item==null:return
	var data=item.get_metadata(0)
	if data==null:
		item.collapsed=not item.collapsed
		return
	var index:=CLIPS.find(str(data.id).trim_prefix("studio_"))
	if index>=0:switch_clip(index);return
	index=CLIPS.find(str(data.get("source","")).trim_prefix("studio_"))
	switch_clip(index,data)

func switch_clip(index:int,version:Dictionary={}) -> void:
	var source:Animation=clip_source(index) if version.is_empty() else Catalog.load_clip(version,preview_player)
	if source==null:
		draft_status.text="Could not open "+str(version.get("name","animation"))
		return
	if initialized and saved_revision>=0:
		refresh_marked_pose()
		persist()
	set_playing(false)
	clip_index=index
	entry=clip_entry(index) if version.is_empty() else version.duplicate()
	session.replace_source(source)
	positions.visible=index>0 and version.is_empty()
	if index>0:positions.select(index-1)
	active_button.visible=index>=0
	recorded_ball.visible=source.has_meta("actor_frames") and source.has_meta("ball_frames")
	if not recorded_ball.visible:preview_player.transform=Transform3D.IDENTITY
	ball_preview.configure(preview_player,source,session)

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
	copy_name.text=""
	copy_button.disabled=true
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
	if session.source.has_meta("actor_frames"):return int(session.source.get_meta("editor_initial_frame",0))
	return clampi(roundi(session.frame_at_time(float(session.source.get_meta("contact_time",0.)))),0,session.last_frame)

func refresh_contact_frame() -> void:
	refresh_interval()
	contact_frame_button.visible=session.source.has_meta("actor_frames") or session.source.has_meta("contact_time")
	var offset:=frame-contact_frame()
	contact_frame_button.text="At contact · frame %d" % frame if offset==0 else "Go to contact · %d frames %s" % [absi(offset),"before" if offset<0 else "after"]

func sample_editor_pose() -> void:
	session.sample(frame)
	if initialized and recorded_ball.visible: place_recording(float(frame))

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
	return "user://swing_studio_"+str(entry.id).trim_prefix("studio_").validate_filename()+".cfg"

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
	if playing and recorded_ball.visible: place_recording(playhead)
	persist()

func _exit_tree() -> void:
	if initialized:persist()
	if is_instance_valid(studio_window):studio_window.content_scale_aspect=previous_aspect

func save_copy() -> void:
	set_playing(false)
	for field in rotation_fields:
		if field.get_line_edit().has_focus():field.apply()
	var original:=entry.duplicate()
	if clip_index>=0:original.id=clip_entry(clip_index).id
	var saved:=Catalog.save_copy(session.bake(),original,copy_name.text)
	if not saved.is_empty():rebuild_library()
	draft_status.text="Saved "+str(saved.name) if not saved.is_empty() else "Could not save named copy"
