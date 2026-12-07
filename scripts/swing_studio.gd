extends "res://scripts/animation_editor.gd"

const CLIPS := ["serve","left","middle","right"]
const TITLES := ["Serve","Left-side attack","Middle attack","Right-side attack"]
var clip_index := 0
const Parts=preload("res://scripts/studio_motion_parts.gd")
const PAGE_SIZE:=10
var library:=VBoxContainer.new()
const PARTS_ROOT := "Movement parts"
const PART_GROUPS := {"Approach and toss":["Toss and approach","Approach feet"], "Jump and swing":["Backswing","Takeoff and arm lift","Pullback","Swing to contact","Follow-through"], "Setting parts":["Prepare hands","Release","Set follow-through"]}
const FINISHES := ["Unspecified","Down the hitting side","Across the body","Straight ahead"]
const PART_DIR := "user://studio_parts/"
var save_part:Button
var finish_style:=OptionButton.new()
var rows:=VBoxContainer.new()
var search:=LineEdit.new()
var category_button:=Button.new()
var page_label:=Label.new()
var previous_page:Button
var next_page:Button
var pager:=HBoxContainer.new()
var catalog:Dictionary={}
var motion_labels:Dictionary={}
var category:=""
var page:=0
const ASSEMBLY := "@assembly"
var browsing_motion := false
var selections:Dictionary={}
var sidebar:=VBoxContainer.new()
var preview_full:Button
var mark_contact:Button
var marked_contact:=-1
var mark_frame_button:Button
var inspector:VBoxContainer
var range_row:HBoxContainer
var full_source:Animation
var full_rotations:Dictionary={}
var full_positions:Dictionary={}
var starts:Dictionary={}
var phase_name:=""
var first_frame:=0
var last_frame:=0
var assembled:=false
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
var court_partners:Array[Node3D]=[]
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
	recorded_ball.material_override=ball_preview.ball.material_override
	preview_player.get_parent().add_child(recorded_ball)
	initialized=true
	var returning:Dictionary=StorySession.get_meta("studio_return",{})
	if returning.is_empty() and "--preview-spike" in OS.get_cmdline_user_args():returning={"clip":1,"preview":true}
	if returning.is_empty():
		switch_clip(-1,{"id":"full_serve","name":"Baseline serve","category":"Serving","type":"Spin","path":"res://assets/swing_studio/full_serve.res"})
	else:switch_clip(clampi(int(returning.get("clip",0)),-1,CLIPS.size()-1),returning.get("version",{}))
	browsing_motion=false
	category=Catalog.category_name(entry.category) if not returning.is_empty() else ""
	rebuild_library()
	
	if returning.has("frame"):
		set_frame(returning.frame)
		select_bone(returning.bone)
		StorySession.remove_meta("studio_return")
	
	if not returning.is_empty():preview.grab_focus.call_deferred()
	elif rows.get_child_count():rows.get_child(0).grab_focus.call_deferred()
	get_window().title="Swing Studio"

func family() -> String:
	if phase_name=="Follow-through" and full_source.has_meta("studio_setting"):return "Set follow-through"
	return phase_name

func part_group(slot:String) -> String:
	for group:String in PART_GROUPS:
		if slot in PART_GROUPS[group]:return group
	return ""

func library_back() -> void:
	if browsing_motion and category==ASSEMBLY:
		browsing_motion=false
		open_category(Catalog.category_name(entry.category))
	elif browsing_motion:open_category(ASSEMBLY)
	elif PART_GROUPS.has(category):open_category(PARTS_ROOT)
	elif not part_group(category).is_empty():open_category(part_group(category))
	else:open_category("")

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
	sidebar.name="AnimationLibrary"
	sidebar.custom_minimum_size.x=175
	var workspace:=split.get_parent()
	workspace.add_child(sidebar)
	workspace.move_child(sidebar,0)
	sidebar.add_child(label("Animation library",18))
	sidebar.add_child(library)
	category_button.text="Categories"
	category_button.pressed.connect(library_back)
	library.add_child(category_button)
	search.placeholder_text="Find animation"
	search.text_changed.connect(func(_query:String):page=0;render_page())
	library.add_child(search)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	library.size_flags_vertical=Control.SIZE_EXPAND_FILL
	library.add_child(scroll)
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	library.add_child(pager)
	previous_page=button("‹",func():page-=1;render_page())
	next_page=button("›",func():page+=1;render_page())
	for control in [previous_page,next_page]:control.custom_minimum_size.x=35
	pager.add_child(previous_page)
	pager.add_child(page_label)
	pager.add_child(next_page)
	var margin:=column.get_parent() as MarginContainer
	margin.add_theme_constant_override("margin_left",8)
	margin.add_theme_constant_override("margin_right",8)
	inspector=VBoxContainer.new()
	inspector.add_theme_constant_override("separation",8)
	controls.add_child(inspector)
	controls.move_child(inspector,0)
	inspector.add_child(label("Apply change to",16))
	var scopes:=VBoxContainer.new()
	scopes.name="EditScope"
	inspector.add_child(scopes)
	var scope_group:=ButtonGroup.new()
	for title:String in ["This frame","Nearby frames","From here onward"]:
		var index:=scopes.get_child_count()
		var choice:=CheckBox.new()
		choice.text=title
		choice.button_group=scope_group
		scopes.add_child(choice)
		choice.add_theme_icon_override("radio_checked",choice.get_theme_icon("checked","CheckBox"))
		choice.add_theme_icon_override("radio_unchecked",choice.get_theme_icon("unchecked","CheckBox"))
		choice.set_pressed_no_signal(edit_span==index)
		choice.pressed.connect(func():edit_span=index)

	inspector.add_child(rotation_title)
	var axes:=HBoxContainer.new()
	inspector.add_child(axes)
	for field in rotation_fields:
		field.reparent(axes)
		field.suffix="°"
		field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var joint_dots:=controls.get_node("JointMarkers") as CheckButton
	joint_dots.text="Joint dots"
	joint_dots.reparent(header)
	header.move_child(joint_dots,1)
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
	mark_frame_button=mark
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
	save_part=button("Save part",save_current_part)
	for style:String in FINISHES:finish_style.add_item("Finish path · "+style)
	finish_style.tooltip_text="Hand path after contact"
	inspector.add_child(finish_style)
	inspector.add_child(save_part)
	inspector.move_child(save_part,copy_button.get_index())
	copy_name.text_changed.connect(func(value:String):save_part.disabled=value.strip_edges().is_empty())
	var dock:=VBoxContainer.new()
	preview_full=button("Preview full motion",toggle_assembled)
	header.add_child(preview_full)
	header.move_child(preview_full,2)
	column.add_child(dock)
	column.move_child(dock,column.get_child_count()-1)
	timeline.reparent(dock)
	transport.reparent(dock)
	frame_field.custom_minimum_size.x=118
	frame_field.get_parent().reparent(transport)
	contact_frame_button.reparent(transport)
	mark_contact=button("Mark contact here",mark_contact_here)
	transport.add_child(mark_contact)
	range_row=HBoxContainer.new()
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
	marked_clip=str(entry.id)+"/"+phase_name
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
	if str(entry.id)+"/"+phase_name!=marked_clip:return
	for joint:String in marked_pose:
		var bone:int=session.rig.find_bone(joint)
		var offset:Quaternion=session.offset_at(bone,marked_frame)
		var shift:Vector3=session.position_offset_at(bone,marked_frame)
		marked_pose[joint]={"offset":offset,"shift":shift,"rotation":session.source_rotation(bone,marked_frame)*offset,
			"position":session.source_position(bone,marked_frame)+shift}

func refresh_interval() -> void:
	if not is_instance_valid(carry_button):return
	var cross_clip:bool=marked_clip!=str(entry.id)+"/"+phase_name
	carry_button.disabled=marked_frame<0 or (not cross_clip and frame<=marked_frame)
	blend_button.disabled=marked_frame<0 or (frame<1 if cross_clip else frame<=marked_frame+1)

func apply_interval(blend:bool) -> void:
	if marked_pose.is_empty():return
	set_playing(false)
	var cross_clip:bool=marked_clip!=str(entry.id)+"/"+phase_name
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
	var composed:=composed_session()
	var rotations:Dictionary=composed.edits
	var offsets:Dictionary=composed.position_edits
	var key:String=full_source.get_meta("studio_setting","spike" if clip_index>0 else "serve")
	if not str(entry.id).begins_with("studio_") and str(entry.id)!=key:
		var reference:Animation=clip_source(clip_index) if clip_index>=0 else load("res://assets/swing_studio/"+key+".res")
		var original:=EditSession.new(reference,session.rig)
		rotations={}
		offsets={}
		for bone in session.rig.get_bone_count():
			var joint:=str(session.rig.get_bone_name(bone))
			for f in composed.last_frame+1:
				var q:Quaternion=original.source_rotation(bone,f).inverse()*composed.source_rotation(bone,f)*composed.offset_at(bone,f)
				if not q.is_equal_approx(Quaternion.IDENTITY) and not q.is_equal_approx(-Quaternion.IDENTITY):
					if not rotations.has(joint):rotations[joint]={}
					rotations[joint][f]=q.normalized()
				var v:Vector3=composed.source_position(bone,f)+composed.position_offset_at(bone,f)-original.source_position(bone,f)
				if not v.is_zero_approx():
					if not offsets.has(joint):offsets[joint]={}
					offsets[joint][f]=v
	settings.set_value("pose","rotations",rotations)
	settings.set_value("pose","positions",offsets)
	settings.set_value("pose","contact",recorded_contact_frame())
	if settings.save("user://studio_active_"+key+".cfg")==OK:
		persist()
		StorySession.set_meta("studio_return",{"clip":clip_index,"phase":phase_name,"preview":assembled,"set_type":key,"frame":frame if not assembled else 0,"bone":selected_bone,"version":entry if not str(entry.id).begins_with("studio_") else {}})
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
	catalog={}
	motion_labels.clear()
	for title in ["Serving","Attacking","Setting","Forearm reception","Blocking","Chasing"]:catalog[title]=[]
	catalog.Serving.append({"id":"full_serve","name":"Baseline serve","category":"Serving","type":"Spin","path":"res://assets/swing_studio/full_serve.res"})
	catalog.Serving.append({"id":"closed_hand_serve","name":"Closed-hand serve","source":"studio_serve","category":"Serving","type":"Spin","path":"res://assets/swing_studio/closed_hand_serve.res"})
	catalog.Attacking.append({"id":"full_attack","name":"Set and spike","category":"Attacking","type":"Line Hit","path":"res://assets/swing_studio/full_attack.res"})
	for key in ["front_set","back_set"]:
		catalog.Setting.append({"id":key,"name":key.capitalize(),"category":"Setting","type":"Hand setting",
			"path":"res://assets/swing_studio/"+key+".res"})
	var original_serve:=clip_entry(0)
	original_serve.name="Original serve draft"
	catalog.Serving.append(original_serve)
	var original_attack:=clip_entry(1)
	original_attack.name="Original attack draft"
	catalog.Attacking.append(original_attack)
	catalog.Setting.push_front({"id":"full_set","name":"Pass and set","category":"Setting","type":"Hand setting","path":"res://assets/swing_studio/full_set.res"})
	catalog["Forearm reception"].append({"id":"full_receive","name":"Serve receive","category":"Forearm reception","type":"Forearm","path":"res://assets/swing_studio/full_receive.res"})
	var seen:Dictionary={}
	for item:Dictionary in Catalog.entries("Forearm reception","Forearm")+Catalog.ENTRIES+Catalog.custom_entries():
		if seen.has(item.id):continue
		seen[item.id]=true
		var group:=Catalog.category_name(item.category)
		if not catalog.has(group):catalog[group]=[]
		catalog[group].append(item)
	var nouns:={"Serving":"Serve","Attacking":"Attack","Setting":"Set","Forearm reception":"Defense","Blocking":"Block","Chasing":"Chase"}
	for group:String in catalog:
		var number:=0
		for item:Dictionary in catalog[group]:
			number+=1
			var title:="%s %d" % [nouns.get(group,group),number]
			if item.id not in ["full_serve","full_attack","full_set","full_receive"]:
				title+=" · "+str(item.name)
			motion_labels[item.id]=title
	render_page()

func render_page() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	active_button.visible=clip_index>=0 or full_source.has_meta("studio_setting")
	preview_full.hide()
	sidebar.custom_minimum_size.x=220
	var browsing:=not category.is_empty()
	var slot:=not part_group(category).is_empty()
	var branch:=category==PARTS_ROOT or PART_GROUPS.has(category)
	category_button.visible=browsing
	search.visible=browsing and not branch
	pager.visible=browsing and not branch
	if category==ASSEMBLY:
		search.hide()
		pager.hide()
		category_button.text="‹  "+str(motion_labels.get(entry.id,entry.name))
		category_button.tooltip_text="Return to "+Catalog.category_name(entry.category)
		for phase:String in starts:
			var row:=button(phase+"  ›",browse_phase.bind(phase))
			rows.add_child(row)
		return
	if not browsing:
		
		for name_ in catalog:
			var title:String="Spikes" if name_=="Attacking" else str(name_)
			rows.add_child(button(title,open_category.bind(name_)))
		return
	category_button.text="‹  "+("Spikes" if category=="Attacking" else category)
	category_button.tooltip_text="Return to "+str(entry.name) if browsing_motion else "Back to animation categories"
	if branch:
		var children:Array=PART_GROUPS.keys() if category==PARTS_ROOT else PART_GROUPS[category]
		for child:String in children:rows.add_child(button(child,open_category.bind(child)))
		return
	var matches:Array=[]
	for item:Dictionary in part_entries(category) if slot else catalog.get(category,[]):
		var title:String=item.name if slot else motion_labels.get(item.id,item.name)
		if search.text.is_empty() or title.containsn(search.text):matches.append(item)
	var pages:=maxi(1,ceili(matches.size()/float(PAGE_SIZE)))
	pager.visible=pages>1
	page=clampi(page,0,pages-1)
	page_label.text="%d / %d" % [page+1,pages]
	previous_page.disabled=page==0
	next_page.disabled=page+1==pages
	if matches.is_empty():rows.add_child(label("No animations found",15))
	for i in range(page*PAGE_SIZE,mini(matches.size(),(page+1)*PAGE_SIZE)):
		var data:Dictionary=matches[i]
		var title:String=data.name if slot else motion_labels.get(data.id,data.name)
		var btn:=button(title,install_part.bind(data) if slot else open_motion.bind(data))
		btn.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.tooltip_text=("Use "+str(data.name)+" in "+motion_noun()) if slot and starts.has(str(data.get("phase",category))) else title
		btn.toggle_mode=true
		var chosen:bool=slot and starts.has(str(data.get("phase",category))) and data.id==selected_id(category)
		btn.set_pressed_no_signal(chosen if slot else data.id==entry.id)
		if chosen:btn.text="✓ "+str(data.name)
		rows.add_child(btn)

func part_entries(slot:String) -> Array:
	var items:Array=[]
	for source_id:String in ["serve","left","front_set","back_set"]:
		var clip:Animation=load("res://assets/swing_studio/"+source_id+".res")
		var phase:="Follow-through" if slot=="Set follow-through" else slot
		if phase=="Follow-through" and source_id.ends_with("_set")!=(slot=="Set follow-through"):continue
		if Parts.phases(clip,source_id=="serve").has(phase):
			var title:="Spike" if source_id=="left" else source_id.capitalize()
			items.append({"id":source_id,"name":title+" · "+phase,"source":source_id,"phase":phase,"slot":slot})
	if slot=="Pullback":
		for style:String in ["Open hands","Closed hands"]:
			items.append({"id":"hands_"+style.to_snake_case(),"name":style,"hands":style,"phase":slot,"slot":slot})
	var directory:=PART_DIR+slot.to_snake_case()
	for file:String in DirAccess.get_files_at(directory) if DirAccess.dir_exists_absolute(directory) else []:
		if file.ends_with(".res"):
			var fields:=file.get_basename().split("~",true,2)
			if fields.size()!=3:continue
			var name_:=fields[2].uri_decode()
			if fields[1]!="0":name_+=" · "+str(FINISHES[int(fields[1])])
			items.append({"id":file,"name":name_,"path":directory+"/"+file,"slot":slot})
	return items

func save_current_part() -> void:
	var title:=copy_name.text.strip_edges()
	if assembled or family().is_empty() or title.is_empty():return
	var slot:=family()
	var directory:=PART_DIR+slot.to_snake_case()
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		draft_status.text="Could not create part library"
		return
	var clip:Animation=session.bake()
	clip.set_meta("part_source",str(full_source.get_meta("studio_setting",CLIPS[maxi(clip_index,0)])))
	var style:=finish_style.selected if slot=="Follow-through" else 0
	var file:="%s/%s~%d~%s.res" % [directory,ResourceUID.create_id(),style,title.uri_encode()]
	if ResourceSaver.save(clip,file)!=OK:
		draft_status.text="Could not save part"
		return
	open_category(slot)
	draft_status.text="Saved "+title

func install_part(item:Dictionary) -> void:
	var clip:Animation
	var source_id:String=item.get("source","")
	var slot:String=item.slot
	var phase:="Follow-through" if slot=="Set follow-through" else slot
	if item.has("hands"):
		if not starts.has(phase):switch_clip(0)
		if assembled or phase_name!=phase:edit_part(phase)
		clip=Parts.pullback_hands(session.bake(),session.source,session.rig,item.hands=="Closed hands")
	elif item.has("path"):
		clip=load(item.path) as Animation
		if clip==null:return
		source_id=clip.get_meta("part_source","serve")
	else:
		var recording:Animation=load("res://assets/swing_studio/"+source_id+".res")
		var boundaries:=Parts.phases(recording,source_id=="serve")
		var at:=boundaries.keys().find(phase)
		var end:=int(boundaries.values()[at+1])-1 if at+1<boundaries.size() else roundi(recording.length*60.)
		clip=Parts.slice(recording,boundaries[phase],end)
	if not starts.has(phase) or (phase=="Follow-through" and full_source.has_meta("studio_setting")!=(slot=="Set follow-through")):
		if source_id.ends_with("_set"):
			for data:Dictionary in catalog.Setting:
				if data.id==source_id:open_motion(data);break
		else:switch_clip(CLIPS.find(source_id))
	if assembled or phase_name!=phase:edit_part(phase)
	remember_undo()
	selections[slot]=item.id
	var sampled:=EditSession.new(clip,session.rig)
	session.edits={}
	session.position_edits={}
	for bone in session.rig.get_bone_count():
		var joint:=str(session.rig.get_bone_name(bone))
		for f in session.last_frame+1:
			var t:=float(f)*sampled.last_frame/maxi(1,session.last_frame)
			var delta:Quaternion=session.source_rotation(bone,f).inverse()*sampled.source_rotation(bone,t)
			if delta.angle_to(Quaternion.IDENTITY)>0.0001:
				if not session.edits.has(joint):session.edits[joint]={}
				session.edits[joint][f]=delta.normalized()
			var shift:Vector3=sampled.source_position(bone,t)-session.source_position(bone,f)
			if not shift.is_zero_approx():
				if not session.position_edits.has(joint):session.position_edits[joint]={}
				session.position_edits[joint][f]=shift
	session.revision+=1
	set_frame(roundi(session.last_frame*0.5) if item.has("hands") else 0)
	persist()
	render_page()
	draft_status.text="Using "+str(item.name)+" in "+motion_noun()

func selected_id(slot:String) -> String:
	return selections.get(slot,full_source.get_meta("studio_setting",CLIPS[maxi(0,clip_index)]))

func browse_phase(phase:String) -> void:
	edit_part(phase)
	browsing_motion=true
	open_category(family())

func open_category(value:String) -> void:
	category=value
	if value!=ASSEMBLY and part_group(value).is_empty():browsing_motion=false
	if value==ASSEMBLY:
		set_playing(false)
		if not assembled:
			persist()
			assembled=true
			configure_part()
		set_frame(0)
	page=0
	search.clear()
	render_page()

func remember_undo() -> void:
	super.remember_undo()
	undo_history.back()["selections"]=selections.duplicate()

func undo() -> void:
	if undo_history.is_empty():return
	var previous:Dictionary=undo_history.back().get("selections",selections)
	var current:=selections.duplicate()
	super.undo()
	redo_history.back()["selections"]=current
	selections=previous
	render_page()

func redo() -> void:
	if redo_history.is_empty():return
	var next:Dictionary=redo_history.back().get("selections",selections)
	var current:=selections.duplicate()
	super.redo()
	undo_history.back()["selections"]=current
	selections=next
	render_page()

func open_motion(data:Dictionary) -> void:
	var index:=CLIPS.find(str(data.id).trim_prefix("studio_"))
	if index>=0:switch_clip(index)
	else:switch_clip(CLIPS.find(str(data.get("source","")).trim_prefix("studio_")),data)
	render_page()

func motion_noun() -> String:
	if full_source!=null and full_source.has_meta("studio_setting"):return str(full_source.get_meta("studio_setting")).replace("_"," ")
	return {"Serving":"serve","Attacking":"spike","Setting":"set","Forearm reception":"pass","Blocking":"block"}.get(Catalog.category_name(entry.category),"animation")

func switch_clip(index:int,version:Dictionary={}) -> void:
	if version.get("id","") in ["full_serve","full_attack"]:index=-1
	var source:Animation=clip_source(index) if version.is_empty() else Catalog.load_clip(version,preview_player)
	if source==null:
		draft_status.text="Could not open "+str(version.get("name","animation"))
		return
	if full_source!=null:
		refresh_marked_pose()
		persist()
	set_playing(false)
	clip_index=index
	entry=clip_entry(index) if version.is_empty() else version.duplicate()
	if version.is_empty() and index>0:entry.name="Official spike"
	full_source=source
	starts=Parts.phases(source,index==0)
	var draft:=ConfigFile.new()
	full_rotations={}
	marked_contact=int(source.get_meta("studio_marked_contact",-1))
	selections=source.get_meta("part_selections",{}).duplicate()
	full_positions={}
	if draft.load(draft_path())==OK:
		marked_contact=int(draft.get_value("pose","marked_contact",marked_contact))
		full_rotations=draft.get_value("pose","rotations",{})
		selections=draft.get_value("pose","parts",selections)
		full_positions=draft.get_value("pose","positions",{})
	saved_revision=-1
	phase_name=""
	assembled=false
	configure_part()
	active_button.visible=index>=0 or source.has_meta("studio_setting")
	preview_full.hide()
	copy_name.text=""
	copy_button.disabled=true
	copy_name.placeholder_text=motion_noun().capitalize()+" name"
	copy_button.text="Save "+motion_noun()
	draft_status.text="Draft restored" if not full_rotations.is_empty() or not full_positions.is_empty() else entry.name
	focus_wrist("l")
	orbit_yaw=-1.0
	orbit_pitch=.10
	view_distance=4.1
	view_focus=preview_player.position+Vector3.UP*1.18
	if source.has_meta("studio_court_play"):
		orbit_yaw=1.4
		orbit_pitch=.29
		view_distance=22.
		view_focus=Vector3(0.,2.5,0.)
	update_camera()

func configure_part() -> void:
	for partner in court_partners:partner.hide()
	var slot:=family()
	save_part.visible=not assembled and not slot.is_empty()
	save_part.disabled=copy_name.text.strip_edges().is_empty()
	save_part.text="Save "+slot.to_lower()
	finish_style.visible=save_part.visible and slot=="Follow-through"
	var keys:=starts.keys()
	first_frame=int(starts.get(phase_name,0)) if not assembled else 0
	last_frame=roundi(full_source.length*60.)
	var index:=keys.find(phase_name)
	if not assembled and index>=0 and index+1<keys.size():last_frame=int(starts[keys[index+1]])-1
	var part:=not assembled and starts.has(phase_name)
	session.replace_source(Parts.slice(full_source,first_frame,last_frame) if part else full_source)
	session.edits=Parts.stitched(full_rotations,starts,true) if assembled else Parts.region(full_rotations,first_frame,last_frame)
	session.position_edits=Parts.stitched(full_positions,starts,false) if assembled else Parts.region(full_positions,first_frame,last_frame)
	saved_revision=session.revision
	recorded_ball.visible=full_source.has_meta("actor_frames") and full_source.has_meta("ball_frames")
	frame_field.max_value=session.last_frame
	timeline.max_value=session.last_frame
	if not recorded_ball.visible:preview_player.transform=Transform3D.IDENTITY
	ball_preview.configure(preview_player,session.source,session)
	if recorded_ball.visible:ball_preview.stop()
	undo_history.clear()
	redo_history.clear()
	refresh_history()
	for field in rotation_fields:field.editable=not assembled
	mark_frame_button.disabled=assembled
	range_row.visible=not assembled
	preview_full.text="Return to part" if assembled else "Preview full "+motion_noun()
	set_frame(clampi(contact_frame(),0,session.last_frame) if part else 0)
	if clip_index==0 and recorded_ball.visible and (not part or phase_name=="Toss and approach"):
		var ball_samples:PackedVector3Array=full_source.get_meta("ball_frames")
		var apex:=0.
		for point in ball_samples:apex=maxf(apex,point.y)
		view_focus=Vector3.UP*(apex*.5)
		view_distance=maxf(view_distance,apex*1.45)
		update_camera()

func set_frame(value:int) -> void:
	super.set_frame(value)
	if assembled:
		next_pose_button.disabled=true
		later_pose_button.disabled=true

func edit_part(value:String) -> void:
	set_playing(false)
	if not assembled:persist()
	assembled=false
	phase_name=value
	configure_part()

func toggle_assembled() -> void:
	if assembled:edit_part(phase_name);return
	persist()
	assembled=true
	configure_part()
	set_playing(true)

func store_part() -> void:
	if assembled or saved_revision==session.revision:return
	Parts.replace_region(full_rotations,session.edits,first_frame,last_frame)
	Parts.replace_region(full_positions,session.position_edits,first_frame,last_frame)

func composed_session() -> RefCounted:
	store_part()
	var result:=EditSession.new(full_source,session.rig)
	result.edits=Parts.stitched(full_rotations,starts,true)
	result.position_edits=Parts.stitched(full_positions,starts,false)
	return result

func focus_wrist(side:String) -> void:
	select_bone(preview_player.skeleton.find_bone("hand_"+side))

func pick_handle(position:Vector2) -> int:
	return -1 if assembled else super.pick_handle(position)

func handle_keyboard(event:InputEventKey) -> void:
	if assembled and (event.ctrl_pressed or event.keycode in [KEY_K,KEY_P]):return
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

func mark_contact_here() -> void:
	set_playing(false)
	marked_contact=first_frame+frame
	persist(true)
	refresh_contact_frame()
	draft_status.text="Contact marked at frame %d" % frame

func contact_frame() -> int:
	return (marked_contact if marked_contact>=0 else recorded_contact_frame())-first_frame

func recorded_contact_frame() -> int:
	var source:Animation=full_source if full_source!=null else session.source
	var contact:=int(source.get_meta("editor_initial_frame",0)) if source.has_meta("actor_frames") else roundi(float(source.get_meta("contact_time",0.))*60.)
	return contact

func refresh_contact_frame() -> void:
	refresh_interval()
	contact_frame_button.visible=full_source!=null and (full_source.has_meta("actor_frames") or full_source.has_meta("contact_time")) and contact_frame()>=0 and contact_frame()<=session.last_frame
	mark_contact.visible=full_source!=null and (full_source.has_meta("actor_frames") or full_source.has_meta("contact_time"))
	var offset:=frame-contact_frame()
	contact_frame_button.text="At contact · frame %d" % frame if offset==0 else "Go to contact · %d frames %s" % [absi(offset),"before" if offset<0 else "after"]

func sample_editor_pose() -> void:
	session.sample(frame)
	if initialized and recorded_ball.visible: place_recording(float(frame))

func place_recording(at:float) -> void:
	at+=first_frame
	var roots:Array=full_source.get_meta("actor_frames")
	var balls:PackedVector3Array=full_source.get_meta("ball_frames")
	var i:=clampi(floori(at),0,roots.size()-1)
	var j:=mini(i+1,roots.size()-1)
	var blend:=clampf(at-i,0.,1.)
	var origin:Transform3D=Transform3D.IDENTITY if full_source.has_meta("studio_court_play") else roots[recorded_contact_frame()]
	origin.origin.y=0.
	preview_player.transform=origin.affine_inverse()*Transform3D(roots[i]).interpolate_with(roots[j],blend)
	recorded_ball.position=origin.affine_inverse()*balls[i].lerp(balls[j],blend)
	var tracks:=[full_source.get_meta("studio_setter_frames",[]),full_source.get_meta("studio_passer_frames",[])]
	for slot in tracks.size():
		var snapshots:Array=tracks[slot]
		if snapshots.is_empty():continue
		if court_partners.size()<=slot:
			var athlete:=preload("res://scripts/volleyball_player.gd").new()
			preview_player.get_parent().add_child(athlete)
			athlete.animator.active=false
			preload("res://scripts/practice_kit.gd").apply(athlete,false,slot+5,false)
			court_partners.append(athlete)
		var partner= court_partners[slot]
		partner.show()
		var a:Dictionary=snapshots[i]
		var b:Dictionary=snapshots[j]
		partner.transform=Transform3D(a.actor).interpolate_with(b.actor,blend)
		for bone in partner.skeleton.get_bone_count():
			partner.skeleton.set_bone_pose(bone,Transform3D(a.bones[bone]).interpolate_with(b.bones[bone],blend))

func draft_path() -> String:
	return "user://swing_studio_"+str(entry.id).trim_prefix("studio_").validate_filename()+".cfg"

func persist(marker_changed:=false) -> void:
	if not marker_changed and (assembled or saved_revision==session.revision): return
	store_part()
	var draft:=ConfigFile.new()
	draft.set_value("pose","rotations",full_rotations)
	draft.set_value("pose","positions",full_positions)
	draft.set_value("pose","parts",selections)
	draft.set_value("pose","marked_contact",marked_contact)
	if draft.save(draft_path())==OK:
		saved_revision=session.revision
		draft_status.text="Draft saved locally"
	else: draft_status.text="Could not save draft"

func _process(delta:float) -> void:
	var previous:=playhead
	super._process(delta)
	if not initialized:return
	if playing and recorded_ball.visible:
		place_recording(playhead)
		var hit:=recorded_contact_frame()-first_frame
		if previous<hit and playhead>=hit:
			var sound:AudioStream=StorySession.SPIKE_SOUND
			if entry.category in ["Setting","Forearm reception"]:sound=ball_preview.audio.stream
			StorySession.play_hand_contact(sound,-6.)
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
	var baked:Animation=composed_session().bake()
	baked.set_meta("part_selections",selections.duplicate())
	baked.set_meta("studio_marked_contact",marked_contact)
	var saved:=Catalog.save_copy(baked,original,copy_name.text)
	if not saved.is_empty():
		open_category(Catalog.category_name(saved.category))
		rebuild_library()
		for i in catalog[category].size():
			if catalog[category][i].id==saved.id:page=floori(i/float(PAGE_SIZE));break
		render_page()
	draft_status.text="Saved "+str(saved.name) if not saved.is_empty() else "Could not save named copy"
