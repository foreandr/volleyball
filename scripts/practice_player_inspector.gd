extends CanvasLayer

const Player := preload("res://scripts/volleyball_player.gd")
const Sheet := preload("res://scripts/scenario_player_panel.gd")
const Profile := preload("res://scripts/player_profile.gd")
var practice:Node
var panel:PanelContainer
var selected:Node3D

func _ready() -> void:
	layer=70
	process_mode=Node.PROCESS_MODE_ALWAYS

func _input(event:InputEvent) -> void:
	var shortcut:bool=event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F3
	if is_instance_valid(panel) and panel.visible:
		if shortcut or event.is_action_pressed("ui_cancel"):
			panel.hide()
			get_viewport().set_input_as_handled()
	elif shortcut and not get_tree().paused and not practice.replay_inspector.active:
		inspect_active_player()
		get_viewport().set_input_as_handled()

func inspect_active_player() -> void:
	inspect(practice.hitter if "hitter" in practice and is_instance_valid(practice.hitter) else practice.setter)

func _unhandled_input(event:InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT: return
	if not is_instance_valid(panel) or not panel.visible: return
	if practice.replay_inspector.active: return
	var picked := pick_player(event.position)
	if picked:
		inspect(picked)
		get_viewport().set_input_as_handled()

func pick_player(mouse:Vector2) -> Node3D:
	var camera:Camera3D=practice.camera
	var picked:Node3D
	var best := INF
	var front := INF
	for actor in practice.world.get_children():
		if not actor is Player or not actor.is_visible_in_tree() or actor==practice.coach: continue
		var feet:Vector3=actor.global_position
		if camera.is_position_behind(feet): continue
		var base := camera.unproject_position(feet)
		var head := camera.unproject_position(feet+Vector3.UP*actor.height_cm*.01)
		var radius := clampf(head.distance_to(base)*.19,10.,36.)
		var gap := Geometry2D.get_closest_point_to_segment(mouse,base,head).distance_to(mouse)/radius
		var depth := camera.global_position.distance_to(feet)
		if gap<=1. and (gap<best-.08 or (absf(gap-best)<=.08 and depth<front)):
			picked=actor
			best=gap
			front=depth
	return picked

func inspect(actor:Node3D) -> void:
	if not is_instance_valid(actor): return
	if not is_instance_valid(panel):
		panel=Sheet.new()
		panel.practice_only=true
		add_child(panel)
		panel.changed.connect(change_stat)
		panel.visibility_changed.connect(func(): get_tree().paused=panel.visible)
	selected=actor
	show_profile(live_profile())
	panel.close_button.grab_focus()

func live_profile() -> Dictionary:
	var profile:Dictionary=selected.base_attributes.duplicate(true)
	profile.height_cm=selected.height_cm
	return profile

func show_profile(profile:Dictionary) -> void:
	panel.display(0,0,selected.get_meta("school_jersey_number",profile.get("jersey_number",0)),profile)
	var decision:String=practice.practice_player_decision(selected) if practice.has_method("practice_player_decision") else ""
	panel.show_decision(decision)

func change_stat(_side:int,_identity:int,field:String,value:Variant,_global:bool) -> void:
	if not is_instance_valid(selected): return
	var profile:=live_profile()
	if field==Sheet.ALL_SKILLS:
		for rating in Profile.RATINGS: profile[rating]=value
	else:
		profile[field]=value
	var updated:=Profile.clean(profile)
	var kit_scale:Vector3=selected.scale/(selected.height_cm/180.)
	if field in ["reach_in","wingspan_in","weight_lb","head_in","hand_in","foot_in"]:
		selected.set_meta("scenario_measurements",true)
	selected.apply_build(updated)
	selected.scale*=kit_scale
	if practice.has_method("refresh_practice_athlete"): practice.refresh_practice_athlete(selected)
	show_profile(updated)
