extends "res://scripts/offline_match.gd"

const PracticeGame=preload("res://scripts/side_out_match.gd")
const Profile=preload("res://scripts/player_profile.gd")
const CatchPose=preload("res://scripts/hand_setting_pose.gd")
var catch_panel:=PanelContainer.new()
var saved_session := {}
var rotations: Array[Button]=[]
var stat_sliders:Dictionary={}
var original_stats:Dictionary={}

func set_stat(key:String,value:float,readout:Label) -> void:
	game.human.attributes[key]=roundi(value)
	if key=="Hand setting": game.platforms[0].setting_skill_override=value
	readout.text=str(roundi(value))

func restore_stats() -> void:
	for key in stat_sliders: stat_sliders[key].value=original_stats[key]

func add_stats(rows:VBoxContainer) -> void:
	for key:String in ["Hand setting","Strength"]:
		var row:=HBoxContainer.new()
		rows.add_child(row)
		var caption:=Label.new()
		caption.text="Setting" if key=="Hand setting" else key
		caption.custom_minimum_size.x=104
		row.add_child(caption)
		var slider:=HSlider.new()
		slider.focus_mode=Control.FOCUS_NONE
		slider.custom_minimum_size=Vector2(136,28)
		slider.min_value=1
		slider.max_value=100
		slider.step=1
		original_stats[key]=game.human.attributes[key]
		slider.value=original_stats[key]
		stat_sliders[key]=slider
		row.add_child(slider)
		var amount:=Label.new()
		amount.custom_minimum_size.x=64
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		amount.modulate=Color(.42,.94,.86)
		amount.text=str(roundi(slider.value))
		row.add_child(amount)
		slider.value_changed.connect(func(value:float): set_stat(key,value,amount))
	var reset:=Button.new()
	reset.focus_mode=Control.FOCUS_NONE
	reset.text="Restore player ratings"
	reset.pressed.connect(restore_stats)
	rows.add_child(reset)


func _ready() -> void:
	for field in ["offline_controller","offline_size","offline_away_size","career_scrimmage","offline_roster","offline_clubs"]:
		saved_session[field]=StorySession.get(field)
	StorySession.offline_controller=0
	StorySession.offline_size=6
	StorySession.offline_away_size=6
	StorySession.career_scrimmage=false
	StorySession.offline_clubs=[]
	var roster:Array[Dictionary]=[]
	for i in 12:
		var person:=Profile.generate()
		if i==0:
			person=CareerSession.profile().duplicate(true)
			if person.is_empty(): person=Profile.load_profile()
			person.handedness="Left"
		else:
			for skill in Profile.RATINGS: person[skill]=randi_range(79,92)
			person["Hand reception"]=96
			person["Forearm reception"]=96
			if i<6:
				var middle:=i in [2,5]
				if middle or i in [1,4]: person.handedness="Right"
				var build:=inverse_lerp(152.4,213.36,float(person.height_cm))
				person.height_cm=lerpf(200.,206.,build) if middle else lerpf(194.,201.,build)
				var inches:float=person.height_cm/2.54
				person.wingspan_in=inches+2.
				person.reach_in=Profile.natural_reach(inches,person.wingspan_in)
				person.weight_lb=Profile.natural_weight(inches)
				person.vertical_in=maxf(33.,float(person.vertical_in))
				for skill in Profile.RATINGS:
					person[skill]=mini(98,int(person[skill])+4)
			if i>6:
				person.height_cm=202. if i in [8,11] else 197.
				var height:float=person.height_cm/2.54
				person.wingspan_in=height+2.
				person.reach_in=Profile.natural_reach(height,person.wingspan_in)
				person.weight_lb=Profile.natural_weight(height)
				person.vertical_in=32.
				person["Blocking"]=85
				person["Block jump"]=84
				person["Volleyball IQ"]=86
			if i==6:
				person.height_cm=201.
				person.wingspan_in=81.
				person.reach_in=Profile.natural_reach(201./2.54,81.)
				person.vertical_in=39.
				for skill in ["Serve jump","Spin serve","Arm swing","Strength","Confidence"]:
					person[skill]=100
		person.position=PracticeGame.Formation.ROLES[i%6]
		roster.append(Profile.clean(person))
	StorySession.offline_roster=roster
	game.free()
	game=PracticeGame.new()
	game.opening_service_team=1
	game.opening_setter_zone=1
	game.cpu_serve_override=game.TOPSPIN_SERVE
	await super._ready()
	game.track_match_report=false
	get_node("MatchScoreCorner").hide()
	if is_instance_valid(game.venue_scoreboard) and "digits" in game.venue_scoreboard:
		var gym=game.venue_scoreboard
		for label in gym.board_headings+gym.suspended_scores: label.hide()
		for digit in gym.digits:
			for segment in digit: segment.hide()
	var strip:=HBoxContainer.new()
	add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	strip.grow_horizontal=Control.GROW_DIRECTION_BOTH
	strip.position.y=12
	for zone in range(1,7):
		var button:=Button.new()
		button.text="S%d"%zone
		button.custom_minimum_size=Vector2(58,40)
		button.focus_mode=Control.FOCUS_NONE
		button.toggle_mode=true
		button.button_group=rotations[0].button_group if zone>1 else ButtonGroup.new()
		button.pressed.connect(swap_zone.bind(zone))
		strip.add_child(button)
		rotations.append(button)
	rotations[0].button_pressed=true
	add_child(catch_panel)
	catch_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	catch_panel.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	catch_panel.offset_right=-16
	catch_panel.offset_top=14
	var card:=StyleBoxFlat.new()
	card.bg_color=Color(.04,.075,.12,.91)
	card.set_corner_radius_all(10)
	card.set_content_margin_all(12.)
	catch_panel.add_theme_stylebox_override("panel",card)
	var rows:=VBoxContainer.new()
	catch_panel.add_child(rows)
	for palms in [true,false]:
		var row:=HBoxContainer.new()
		rows.add_child(row)
		var title:=Label.new()
		title.text="Palms back" if palms else "Elbow bend"
		title.custom_minimum_size.x=104
		row.add_child(title)
		var slider:=HSlider.new()
		slider.name="PalmTilt" if palms else "ElbowBend"
		slider.focus_mode=Control.FOCUS_NONE
		slider.custom_minimum_size=Vector2(136,30)
		slider.max_value=40 if palms else 8
		slider.step=1 if palms else .5
		slider.value=CatchPose.palm_degrees if palms else CatchPose.elbow_cm
		row.add_child(slider)
		var amount:=Label.new()
		amount.custom_minimum_size.x=64
		amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		amount.modulate=Color(.42,.94,.86)
		row.add_child(amount)
		var update:=func(value:float):
			if palms: CatchPose.palm_degrees=value
			else: CatchPose.elbow_cm=value
			amount.text=("%d°" if palms else "%.1f cm")%value
		update.call(slider.value)
		slider.value_changed.connect(update)
		slider.drag_ended.connect(func(changed:bool):
			if changed: CatchPose.save_catch())

	var timing:=HBoxContainer.new()
	rows.add_child(timing)
	var label:=Label.new()
	label.text="Time in hands"
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	timing.add_child(label)
	var readout:=Label.new()
	readout.add_theme_font_size_override("font_size",21)
	readout.modulate=Color(.42,.94,.86)
	timing.add_child(readout)
	var duration:=HSlider.new()
	duration.name="ContactTime"
	duration.focus_mode=Control.FOCUS_NONE
	duration.custom_minimum_size=Vector2(310,42)
	duration.min_value=40
	duration.max_value=225
	duration.step=5
	duration.value=CatchPose.contact_ms
	duration.tooltip_text="Catch + push on a timed set. Previous speed: 150 ms."
	rows.add_child(duration)
	var update_time:=func(ms:float):
		CatchPose.contact_ms=ms
		readout.text="%d ms"%ms
	update_time.call(duration.value)
	duration.value_changed.connect(update_time)
	add_stats(rows)
	duration.drag_ended.connect(func(changed:bool):
		if changed: CatchPose.save_catch())

func swap_zone(zone:int) -> void:
	if game.replay.active: return
	game.practice_zone=zone
	signaled_rally=-1
	club_call_rally=-1
	authorized=false
	whistle.signal_time=-1.
	game.begin_point()
	setter_playbook.refresh_in=0.

func react_to_point() -> void:
	crowd_rally=game.rallies

func greet_between_points(_delta:float) -> bool:
	return false

func try_cinematic_replay() -> bool:
	return false

func step_match_view(delta:float) -> void:
	super.step_match_view(delta)
	if club_calls and club_calls.manual_call:
		club_calls.remaining=minf(club_calls.remaining,1.65)
	if not rotations.is_empty():
		rotations[0].get_parent().visible=not game.replay.active
		catch_panel.visible=not game.replay.active
		catch_panel.offset_top=64 if get_viewport_rect().size.x<1100 else 14

func _exit_tree() -> void:
	if catch_panel.is_inside_tree(): CatchPose.save_catch()
	super._exit_tree()
	for field in saved_session: StorySession.set(field,saved_session[field])
