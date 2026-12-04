extends "res://scripts/career_hitting_lesson.gd"

const JumpProfile = preload("res://scripts/player_profile.gd")
var readouts: Array[Label] = []
const SLIDER_PATH := "user://attack_lab_sliders.cfg"
var slider_values := ConfigFile.new()
const BODY_CONTROLS := {
	"height_cm":["Height",152.4,213.36,"cm"], "wingspan_in":["Wingspan",48.,96.,"in"],
	"reach_in":["Standing reach",65.,120.,"in"], "hand_in":["Hand length",5.,12.,"in"],
	"weight_lb":["Weight",90.,300.,"lb"]
}
var factors: Array[Label] = []
var peak := [0.0,0.0]
var in_air := [false,false]

func advance_demo_target() -> bool:
	return false

func cpu_attack_button() -> int:
	# Read the wall once on the pass, when the CPU presses its attack button.
	var best_clearance := -INF
	for slot in 3:
		var target_x := float([2.9,0.,-2.9][slot])
		var clearance := INF
		for i in mini(attack_blocker_count,practice_blockers.size()):
			var blocker := practice_blockers[i]
			var depth := clampf((blocker.position.z-active_set.z)/(BallNet.NET_Z+5.8-active_set.z),0.,1.)
			var crossing := lerpf(active_set.x,target_x,depth)
			clearance=minf(clearance,absf(crossing-blocker.position.x))
		if clearance>best_clearance:
			best_clearance=clearance
			demo_target=slot
	return demo_target

func attack_target_cue() -> Dictionary:
	return {}

func reset_feed() -> void:
	super.reset_feed()
	mark.hide()

func attack_drill_succeeded(point:Vector3,floor_hit:bool) -> bool:
	return floor_hit and drop_net_hit.is_empty() and absf(point.x)<=4.5 and point.z>BallNet.NET_Z and point.z<=BallNet.NET_Z+9.

func feed_attack_lane() -> int:
	return 0 # Left pin, position 4.

func practice_blocker_slots() -> int:
	return 2

func blocker_home_x(slot:int) -> float:
	return next_set.x-.68*slot

func camp_title() -> String:
	return "Attack vs. block - Position 4"

func update_prompts(_next:String) -> void:
	pass

func start_drill() -> void:
	slider_values.load(SLIDER_PATH)
	super.start_drill()
	attack_blocker_count=clampi(int(slider_values.get_value("court","blockers",2)),1,2)
	refresh_practice_blockers()
	hitter.attributes.vertical_in=43.8
	hitter.attributes["Attack jump"]=100
	hitter.attributes["Spike placement"]=100
	var blocker:Node3D=practice_blockers[0]
	blocker.attributes.vertical_in=60.0
	blocker.attributes["Block jump"]=100
	blocker.attributes.Blocking=100
	for athlete_node in [hitter,setter]+practice_blockers:
		athlete_node.stamina.enter_match(100.)
		athlete_node.stamina.unlimited=true
	var box:=PanelContainer.new()
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	box.offset_left=-325
	box.offset_right=-12
	box.offset_top=55
	box.anchor_bottom=1.
	box.offset_bottom=-18
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var column:=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	for index in 2:
		var athlete_node:Node3D=hitter if index==0 else practice_blockers[0]
		var heading:=Label.new()
		heading.text="Attacker" if index==0 else "Blockers"
		if index==0:
			column.add_child(heading)
		else:
			var row:=HBoxContainer.new()
			column.add_child(row)
			row.add_child(heading)
			var group:=ButtonGroup.new()
			for count in [1,2]:
				var button:=Button.new()
				button.text="%d" % count
				button.tooltip_text="Single block" if count==1 else "Double block"
				button.toggle_mode=true
				button.button_group=group
				button.button_pressed=count==attack_blocker_count
				button.pressed.connect(set_attack_blocker_count.bind(count))
				row.add_child(button)
		var height_readout:=Label.new()
		height_readout.add_theme_font_size_override("font_size",20)
		column.add_child(height_readout)
		readouts.append(height_readout)
		for skill in (["vertical_in","Attack jump","Arm swing","Strength","Spike placement","Athleticism"] if index==0 else ["vertical_in","Block jump","Blocking","Reflexes","Athleticism"]):
			add_rating(column,athlete_node,skill)
		for measurement in BODY_CONTROLS:
			add_rating(column,athlete_node,measurement)
		if index==1: add_rating(column,athlete_node,"Chest cap above net")
		var factor:=Label.new()
		column.add_child(factor)
		factors.append(factor)
	update_lifts()

func set_attack_blocker_count(count:int) -> void:
	var selected:=clampi(count,1,2)
	if selected==attack_blocker_count: return
	attack_blocker_count=selected
	refresh_practice_blockers()
	practice_attempted[1]=false
	var lead:RefCounted=practice_jumps[0]
	if lead!=null:
		lead.min_hand_x=-INF if selected==1 else (practice_blockers[0].position.x+practice_blockers[1].position.x)*.5+.06
	slider_values.set_value("court","blockers",selected)
	slider_values.save(SLIDER_PATH)

func add_rating(column:VBoxContainer,athlete_node:Node3D,skill:String) -> void:
	var chest_cap := skill=="Chest cap above net"
	var row:=HBoxContainer.new()
	column.add_child(row)
	var caption:=Label.new()
	caption.text="Vertical jump" if skill=="vertical_in" else skill
	if BODY_CONTROLS.has(skill): caption.text=BODY_CONTROLS[skill][0]
	row.add_child(caption)
	var slider:=HSlider.new()
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.x=80
	slider.scrollable=false
	slider.max_value=60 if skill=="vertical_in" else 100
	slider.step=0.01 if skill=="vertical_in" else 1
	if BODY_CONTROLS.has(skill):
		slider.min_value=BODY_CONTROLS[skill][1]
		slider.max_value=BODY_CONTROLS[skill][2]
		slider.step=.1
	var section := "attacker" if athlete_node==hitter else "blockers"
	slider.value=slider_values.get_value(section,skill,30.0 if chest_cap else athlete_node.attributes[skill])
	row.add_child(slider)
	var number:=Label.new()
	number.custom_minimum_size.x=48
	row.add_child(number)
	var apply:=func(value:float):
		var actors:Array=practice_blockers if athlete_node==practice_blockers[0] else [athlete_node]
		if chest_cap:
			for actor in actors: actor.set_meta("block_chest_clearance_m",value*.01)
			number.text="%d cm"%value
		else:
			for actor in actors:
				actor.attributes[skill]=value
				if skill=="height_cm": actor.set_height_cm(value)
				if BODY_CONTROLS.has(skill) or skill=="Athleticism":
					actor.set_meta("scenario_measurements",true)
					actor.apply_measurements()
			number.text=("%.1f in" if skill=="vertical_in" else "%d")%value
		if BODY_CONTROLS.has(skill): number.text="%.1f %s"%[value,BODY_CONTROLS[skill][3]]
		update_lifts()
	slider.value_changed.connect(apply)
	slider.value_changed.connect(func(value:float): slider_values.set_value(section,skill,value))
	slider.drag_ended.connect(func(changed:bool):
		if changed: slider_values.save(SLIDER_PATH))
	slider.focus_exited.connect(func(): slider_values.save(SLIDER_PATH))
	apply.call(slider.value)

func update_lifts() -> void:
	# The motion drivers scale their input internally. Supply physical inches once.
	jump_height=JumpProfile.trained_jump_inches(hitter.attributes,"Attack jump")*.0254/JumpProfile.COURT_VERTICAL_SCALE
	var blocker:Node3D=practice_blockers[0]
	for i in practice_blockers.size():
		practice_vertical[i]=JumpProfile.trained_jump_inches(practice_blockers[i].attributes,"Block jump")/JumpProfile.COURT_VERTICAL_SCALE
	if factors.size()!=2: return
	factors[0].text="Approach ×%.2f · expected %.1f in"%[JumpProfile.jump_rating_scale("Attack jump",hitter.attributes["Attack jump"]),jump_height*JumpProfile.COURT_VERTICAL_SCALE/.0254]
	factors[0].text+="\nBase swing %.1f km/h"%(attack_speed()*3.6)
	factors[1].text="Technique ×%.2f · blocking +%.0f%%\nExpected %.1f in (chest cap)"%[JumpProfile.jump_rating_scale("Block jump",blocker.attributes["Block jump"]),blocker.attributes.Blocking*.1,minf(practice_vertical[0]*(1.+blocker.attributes.Blocking*.001)*JumpProfile.COURT_VERTICAL_SCALE,(PracticeBlock.maximum_block_lift(blocker)+blocker.position.y-START.y)/.0254)]

func refresh_practice_athlete(actor:Node3D) -> void:
	super.refresh_practice_athlete(actor)
	if factors.size()==2: update_lifts()

func step_attack(delta:float) -> void:
	super.step_attack(delta)
	if readouts.size()!=2: return
	for i in 2:
		var actor:Node3D=hitter if i==0 else practice_blockers[0]
		var lift:=maxf(0.,actor.position.y-START.y)*100.
		if lift>.1:
			peak[i]=maxf(peak[i],lift) if in_air[i] else lift
		in_air[i]=lift>.1
		readouts[i].text="Lift %.1f in   ·   Peak %.1f in"%[lift/2.54,peak[i]/2.54]

func reset_drill() -> void:
	get_tree().reload_current_scene()

func save_and_leave_drill() -> void:
	leave()

func leave() -> void:
	MenuPresentation.load_scene("res://scenes/story.tscn")
