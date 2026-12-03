extends "res://scripts/career_hitting_lesson.gd"

const JumpProfile = preload("res://scripts/player_profile.gd")
var readouts: Array[Label] = []
var factors: Array[Label] = []
var peak := [0.0,0.0]
var in_air := [false,false]

func practice_blocker_slots() -> int:
	return 1

func camp_title() -> String:
	return "Pass to attack"

func update_prompts(_next:String) -> void:
	pass

func start_drill() -> void:
	super.start_drill()
	attack_blocker_count=1
	refresh_practice_blockers()
	for athlete_node in [hitter,practice_blockers[0],setter]:
		athlete_node.stamina.enter_match(100.)
		athlete_node.stamina.unlimited=true
	var box:=PanelContainer.new()
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	box.offset_left=-325
	box.offset_right=-12
	box.offset_top=55
	var column:=VBoxContainer.new()
	box.add_child(column)
	for index in 2:
		var athlete_node:Node3D=hitter if index==0 else practice_blockers[0]
		var heading:=Label.new()
		heading.text="Attacker" if index==0 else "Blocker"
		column.add_child(heading)
		var height_readout:=Label.new()
		height_readout.add_theme_font_size_override("font_size",20)
		column.add_child(height_readout)
		readouts.append(height_readout)
		for skill in (["vertical_in","Attack jump","Spike placement"] if index==0 else ["vertical_in","Block jump","Blocking"]):
			add_rating(column,athlete_node,skill)
		var factor:=Label.new()
		column.add_child(factor)
		factors.append(factor)
	update_lifts()

func add_rating(column:VBoxContainer,athlete_node:Node3D,skill:String) -> void:
	var row:=HBoxContainer.new()
	column.add_child(row)
	var caption:=Label.new()
	caption.text="Vertical jump" if skill=="vertical_in" else skill
	row.add_child(caption)
	var slider:=HSlider.new()
	slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.x=80
	slider.scrollable=false
	slider.max_value=60 if skill=="vertical_in" else 100
	slider.step=1
	slider.value=athlete_node.attributes[skill]
	row.add_child(slider)
	var number:=Label.new()
	number.custom_minimum_size.x=48
	row.add_child(number)
	var apply:=func(value:float):
		athlete_node.attributes[skill]=value
		number.text=("%d in" if skill=="vertical_in" else "%d")%value
		update_lifts()
	slider.value_changed.connect(apply)
	apply.call(slider.value)

func update_lifts() -> void:
	jump_height=JumpProfile.trained_jump_inches(hitter.attributes,"Attack jump")*.0254
	var blocker:Node3D=practice_blockers[0]
	practice_vertical[0]=JumpProfile.trained_jump_inches(blocker.attributes,"Block jump")
	if factors.size()!=2: return
	factors[0].text="Approach ×%.2f · court ×%.2f"%[JumpProfile.jump_rating_scale("Attack jump",hitter.attributes["Attack jump"]),JumpProfile.COURT_VERTICAL_SCALE]
	factors[1].text="Technique ×%.2f · blocking +%.0f%%\nCourt ×%.2f · chest height capped at net"%[JumpProfile.jump_rating_scale("Block jump",blocker.attributes["Block jump"]),blocker.attributes.Blocking*.1,JumpProfile.COURT_VERTICAL_SCALE]

func step_attack(delta:float) -> void:
	super.step_attack(delta)
	if readouts.size()!=2: return
	for i in 2:
		var actor:Node3D=hitter if i==0 else practice_blockers[0]
		var lift:=maxf(0.,actor.position.y-START.y)*100.
		if lift>.1:
			peak[i]=maxf(peak[i],lift) if in_air[i] else lift
		in_air[i]=lift>.1
		readouts[i].text="Lift %.1f cm   ·   Peak %.1f cm"%[lift,peak[i]]

func reset_drill() -> void:
	get_tree().reload_current_scene()

func save_and_leave_drill() -> void:
	leave()

func leave() -> void:
	MenuPresentation.load_scene("res://scenes/story.tscn")
