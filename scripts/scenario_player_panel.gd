extends PanelContainer

const ALL_SKILLS := "all_skills"
const Profile = preload("res://scripts/player_profile.gd")
signal changed(side:int, identity:int, field:String, value:Variant, globally:bool)
signal chart_requested

var side := -1
var identity := -1
var heading := Label.new()
var subtitle := Label.new()
var spike_reach := Label.new()
var tabs := TabContainer.new()
var controls := {}
var effective_labels := {}
var hand := OptionButton.new()
var message := Label.new()
var updating := false
var global_scope := CheckBox.new()
var all_skills := HSlider.new()
var apply_skills := Button.new()
var current_profile := {}
var practice_only := false
var close_button:Button
var decision_label:Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	offset_left=-328
	offset_right=-16
	offset_top=68
	offset_bottom=-88
	if practice_only:
		anchor_left=.72
		anchor_right=.72
		anchor_top=.08
		anchor_bottom=.83
		offset_left=-346
		offset_right=8
		offset_top=0
		offset_bottom=0
	add_theme_stylebox_override("panel",MenuPresentation.box(Color("101c29f5"),Color("61cfb6"),2))
	var column:=VBoxContainer.new()
	add_child(column)
	if practice_only:
		MenuPresentation.section_label(column,"Developer console  /  F3")
	var header:=HBoxContainer.new()
	column.add_child(header)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_theme_font_size_override("font_size",20)
	header.add_child(heading)
	var close:=Button.new()
	close_button=close
	close.text="Resume" if practice_only else "Close"
	close.pressed.connect(hide)
	header.add_child(close)
	column.add_child(subtitle)
	if practice_only:
		decision_label=Label.new()
		decision_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		column.add_child(decision_label)
	var chart := Button.new()
	chart.text="Shot chart"
	chart.pressed.connect(func(): chart_requested.emit())
	column.add_child(chart)
	chart.visible=not practice_only
	global_scope.text="Global · both teams"
	global_scope.tooltip_text="Apply skill edits to both teams, including both liberos."
	var skill_tools := VBoxContainer.new()
	column.add_child(skill_tools)
	skill_tools.add_child(global_scope)
	global_scope.visible=not practice_only
	var skill_row := HBoxContainer.new()
	skill_tools.add_child(skill_row)
	var skill_value := Label.new()
	skill_value.text = "All skills 50"
	skill_value.custom_minimum_size.x = 82
	skill_row.add_child(skill_value)
	all_skills.max_value = 100
	all_skills.step = 1
	all_skills.value = 50
	all_skills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all_skills.custom_minimum_size.x = 60
	all_skills.tooltip_text = "Set the base rating of every skill from 0 to 100."
	skill_row.add_child(all_skills)
	all_skills.value_changed.connect(func(value:float): skill_value.text = "All skills %d" % int(value))
	apply_skills.text = "Apply"
	skill_row.add_child(apply_skills)
	apply_skills.pressed.connect(func():
		changed.emit(side,identity,ALL_SKILLS,int(all_skills.value),global_scope.button_pressed))
	skill_tools.hide()
	global_scope.toggled.connect(func(globally:bool):
		apply_skills.text = "Apply to both" if globally else "Apply"
		refresh_skill_controls())
	column.add_child(tabs)
	tabs.tab_changed.connect(func(tab:int): skill_tools.visible=tab==1)
	tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var body:=make_tab("Body")
	add_number(body,"Height (in)","height_cm",60,84)
	add_number(body,"Vertical (in)","vertical_in",Profile.MIN_VERTICAL,Profile.MAX_VERTICAL)
	add_number(body,"Wingspan (in)","wingspan_in",48,96)
	row_label(body,"Spike touch")
	body.add_child(spike_reach)
	spike_reach.tooltip_text="Full-stamina reach in a maximum approach jump."
	for label:String in Profile.MEASUREMENTS:
		var spec:Array=Profile.MEASUREMENTS[label]
		add_number(body,label,spec[0],spec[1],spec[2],1. if spec[0]=="weight_lb" else .25)
	row_label(body,"Hitting hand")
	body.add_child(hand)
	hand.add_item("Right")
	hand.add_item("Left")
	hand.item_selected.connect(func(i:int): changed.emit(side,identity,"handedness",hand.get_item_text(i),false))
	var skills:=make_tab("Skills")
	for field:String in Profile.ordered_ratings():
		if field!="vertical_in": add_number(skills,Profile.rating_label(field),field,0,100)
	column.add_child(message)
	message.hide()
	hide()

func make_tab(caption:String) -> GridContainer:
	var scroll:=ScrollContainer.new()
	scroll.name=caption
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var grid:=GridContainer.new()
	grid.columns=2
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("v_separation",6)
	scroll.add_child(grid)
	return grid

func row_label(grid:GridContainer,caption:String) -> Label:
	var label:=Label.new()
	label.text=caption
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_child(label)
	return label

func add_number(grid:GridContainer,caption:String,field:String,low:float,high:float,step_size:=1.) -> void:
	var label:=row_label(grid,caption)
	label.tooltip_text=Profile.BUILD_HELP.get(field,"")
	label.mouse_filter=Control.MOUSE_FILTER_PASS
	if field in Profile.RATINGS: effective_labels[field]=label
	var spin:=SpinBox.new()
	spin.min_value=low
	spin.max_value=high
	spin.step=step_size
	spin.custom_minimum_size.x=78
	var field_edit := spin.get_line_edit()
	field_edit.select_all_on_focus=true
	field_edit.text_changed.connect(func(value:String):
		filter_number(value,field_edit,step_size<1.,low<0. or (global_scope.button_pressed and field in Profile.RATINGS)))
	grid.add_child(spin)
	controls[field]=spin
	spin.value_changed.connect(func(v:float):
		if updating: return
		var globally := global_scope.button_pressed and field in Profile.RATINGS
		if globally and is_zero_approx(v): return
		changed.emit(side,identity,field,v*2.54 if field=="height_cm" else v,globally))

static func filter_number(value:String,field_edit:LineEdit,decimal:bool,negative:bool) -> void:
	var valid := ""
	var caret := 0
	for i in value.length():
		var character := value[i]
		if character in "0123456789" or (decimal and character=="." and not valid.contains(".")) or (negative and character=="-" and valid.is_empty()):
			valid += character
			if i<field_edit.caret_column: caret+=1
	if valid!=value:
		field_edit.text=valid
		field_edit.caret_column=caret

func display(team_side:int,athlete:int,number:int,profile:Dictionary) -> void:
	side=team_side
	identity=athlete
	heading.text="#%d  %s"%[number,profile.name]
	var height:=roundi(profile.height_cm/2.54)
	subtitle.text="%s  ·  %d′%d″"%["Practice" if practice_only else "%s  ·  %s"%[["Home","Away"][side],profile.position],floori(height/12.),height%12]
	var metres := Profile.spike_touch(profile)
	var inches := roundi(metres/.0254)
	spike_reach.text="%d′%d″  ·  %.2f m"%[floori(inches/12.),inches%12,metres]
	current_profile=profile
	updating=true
	for field:String in controls:
		if effective_labels.has(field): continue
		var spin:SpinBox=controls[field]
		if field=="vertical_in":
			spin.min_value=0 if profile.prestige.vertical_in else Profile.MIN_VERTICAL
			spin.max_value=Profile.MAX_VERTICAL
			spin.tooltip_text=Profile.rating_note(field,profile)
		spin.set_value_no_signal(float(profile.height_cm)/2.54 if field=="height_cm" else float(profile[field]))
	hand.select(1 if profile.handedness=="Left" else 0)
	updating=false
	refresh_skill_controls()
	message.hide()
	show()

func refresh_skill_controls() -> void:
	if current_profile.is_empty(): return
	updating=true
	var globally := global_scope.button_pressed
	var rules := Profile.build_rules(current_profile)
	for field:String in effective_labels:
		var spin:SpinBox=controls[field]
		spin.min_value=-110 if globally else 0
		spin.max_value=110 if globally else 100+2*int(current_profile.prestige.get(field,0))
		spin.suffix="pts" if globally else ""
		var effective:=Profile.effective_skill(current_profile,field,rules)
		var caption:=Profile.rating_label(field)
		effective_labels[field].text=caption if globally or effective==int(current_profile[field]) else "%s (%d in play)"%[caption,effective]
		var note:=Profile.rating_note(field,current_profile)
		effective_labels[field].tooltip_text=note
		spin.tooltip_text=note
		spin.set_value_no_signal(0. if globally else float(current_profile[field]))
	updating=false

func show_decision(text:String) -> void:
	if not practice_only: return
	decision_label.text=text
	decision_label.visible=not text.is_empty()
