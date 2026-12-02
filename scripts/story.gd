extends Control

const ENTRY := "MY CAREER"
const ATHLETE := "ATHLETE"
const LOAD := "LOAD ATHLETE"
var screen := ""
var column: VBoxContainer
var calendar: PanelContainer
const TRYOUT_EVENTS := [
	["Tryouts", "", ["","origin","welcome","footwork","pepper","pepper_complete"]],
	["Reception", "moving_reception", ["moving_reception"]],
	["Setting", "setting_lesson", ["moving_reception_complete","setting_lesson"]],
	["Hitting", "hitting_lesson", ["setting_lesson_complete","hitting_lesson"]],
	["Blocking", "blocking_lesson", ["hitting_lesson_complete","blocking_lesson"]],
	["Defense", "defense_lesson", ["position","defense_lesson"]],
	["Serving", "serving_lesson", ["serving_lesson"]],
	["Scrimmage", "", ["serving_complete","scrimmage"]],
	["Tryout results", "", ["after_tryout","tutorial","complete"]]
]

func _ready() -> void:
	column = VBoxContainer.new()
	MenuPresentation.mount_menu(self,column)
	if CareerSession.defense_finished:
		CareerSession.defense_finished=false
		defense_score()
	elif not StorySession.career_lesson.is_empty():
		StorySession.career_lesson=""
		CareerSession.exit_lesson_practice()
		show_athlete()
	elif CareerSession.enter_origin:
		CareerSession.enter_origin = false
		origin()
	elif CareerSession.athlete_menu:
		show_athlete()
	else: show_home()

func clear_menu(title: String, heading_text:="") -> void:
	screen = title
	if is_instance_valid(calendar):
		remove_child(calendar)
		calendar.queue_free()
		calendar=null
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	MenuPresentation.heading(column,"Career" if title==ENTRY else "Load career",title if heading_text.is_empty() else heading_text)

func add_button(text:String, action:Callable, symbol:="", host:Container=null) -> Button:
	var result:=Button.new()
	if not text.is_empty(): result.name=text.replace(" ","")
	result.text=text
	result.alignment=HORIZONTAL_ALIGNMENT_LEFT
	result.add_theme_font_size_override("font_size",20)
	result.custom_minimum_size.y=52
	result.pressed.connect(action)
	if not symbol.is_empty(): MenuPresentation.ActionIcons.apply(result,symbol)
	(host if host else column).add_child(result)
	return result

func show_home() -> void:
	CareerSession.athlete_menu=false
	clear_menu(ENTRY)
	var continue_button:=add_button("Continue",show_athlete,"play")
	continue_button.disabled=not CareerSession.has_athlete()
	if not continue_button.disabled: continue_button.grab_focus()
	var load_button:=add_button("Load",choose_athlete,"load")
	load_button.disabled=not CareerSession.data.has_section("athletes") and StorySession.saved_stories().is_empty()
	var create:=add_button("Create",func():
		CareerSession.creating=true
		MenuPresentation.load_scene("res://scenes/create.tscn"),"create")
	if continue_button.disabled: create.grab_focus()
	add_button("Back",open_menu,"back")

func show_athlete() -> void:
	if not CareerSession.has_athlete():
		show_home()
		return
	CareerSession.athlete_menu=true
	var saved:=CareerSession.profile()
	clear_menu(ATHLETE,str(saved.name))
	var plate:=PanelContainer.new()
	column.add_child(plate)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	plate.add_child(row)
	var portrait:=TextureRect.new()
	portrait.texture=SchoolHeadshots.request(saved)
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size=Vector2(104,104)
	row.add_child(portrait)
	var facts:=VBoxContainer.new()
	facts.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_child(facts)
	MenuPresentation.section_label(facts,str(saved.hometown))
	var details:=Label.new()
	details.text="Age %d  ·  #%d"%[saved.age,saved.jersey_number]
	facts.add_child(details)
	add_button("Wardrobe",func():
		CareerSession.outfitting=true
		MenuPresentation.load_scene("res://scenes/create.tscn"),"jersey")
	add_button("Player development",development,"growth")
	add_button("Delete player",confirm_delete.bind(CareerSession.athlete_id,saved.name),"delete")
	add_button("Back",show_home,"back")
	show_calendar()

func show_calendar() -> void:
	calendar=PanelContainer.new()
	calendar.name="CareerCalendar"
	calendar.anchor_left=.53
	calendar.anchor_top=.11
	calendar.anchor_right=.96
	calendar.anchor_bottom=.89
	calendar.add_theme_stylebox_override("panel",MenuPresentation.box(Color("122330f5"),Color("73e1d2"),2))
	add_child(calendar)
	var padding:=MarginContainer.new()
	for edge in ["left","right","top","bottom"]: padding.add_theme_constant_override("margin_"+edge,14)
	calendar.add_child(padding)
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",7)
	padding.add_child(content)
	MenuPresentation.section_label(content,"Career calendar")
	var scroll:=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	var events:=VBoxContainer.new()
	events.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(events)
	var stage:=CareerSession.stage()
	var current := TRYOUT_EVENTS.size()-1
	for i in TRYOUT_EVENTS.size():
		if stage in TRYOUT_EVENTS[i][2]:
			current=i
			break
	for i in TRYOUT_EVENTS.size():
		var entry: Array=TRYOUT_EVENTS[i]
		var playable:=i==current or (i<current and not str(entry[1]).is_empty())
		var action:=resume if i==current else CareerSession.practice_lesson.bind(entry[1])
		var row:=HBoxContainer.new()
		events.add_child(row)
		var event:=add_button(entry[0],action,"play" if playable else "",row)
		event.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		event.disabled=not playable
		var status:=Label.new()
		status.text="Next" if i==current else ("Replay" if playable else ("Complete" if i<current else "Upcoming"))
		status.custom_minimum_size.x=70
		status.modulate=Color("73e1d2") if i==current else Color("adbeca")
		status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(status)
		if i==current: event.grab_focus()

func development() -> void:
	CareerSession.developing=true
	MenuPresentation.load_scene("res://scenes/create.tscn")

func _input(event:InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not is_instance_valid(MenuPresentation.loading_screen):
		get_viewport().set_input_as_handled()
		match screen:
			ENTRY: open_menu()
			ATHLETE,LOAD: show_home()
			"LEGACY CAREERS": choose_athlete()
			_: show_athlete()
		return

func choose_athlete() -> void:
	clear_menu(LOAD)
	var first:Button
	for id:String in CareerSession.data.get_section_keys("athletes") if CareerSession.data.has_section("athletes") else []:
		var athlete:Dictionary=CareerSession.data.get_value("athletes",id)
		var row:=HBoxContainer.new()
		column.add_child(row)
		var entry:=add_button(str(athlete.name),func():
			if CareerSession.select(id): show_athlete(),"",row)
		entry.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		entry.icon=SchoolHeadshots.request(athlete)
		entry.add_theme_constant_override("icon_max_width",48)
		entry.add_theme_constant_override("h_separation",12)
		entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		entry.tooltip_text="%s · Age %d"%[athlete.hometown,athlete.age]
		if not first: first=entry
		var remove:=add_button("Delete",confirm_delete.bind(id,athlete.name),"delete",row)
		remove.name="Delete_"+id
		style_delete(remove)
		remove.tooltip_text="Delete "+str(athlete.name)
	if not StorySession.saved_stories().is_empty():
		var legacy:=add_button("Legacy careers",show_load,"load")
		if not first: first=legacy
	var back:=add_button("Back",show_home,"back")
	(first if first else back).grab_focus()

func style_delete(button:Button) -> void:
	var fills:=[Color("362832"),Color("53313b"),Color("743c45")]
	for i in fills.size():
		var state:String=["normal","hover","pressed"][i]
		var style:=button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.bg_color=fills[i]
		style.border_color=Color("ea8590")
		button.add_theme_stylebox_override(state,style)

func confirm_delete(id:String,athlete_name:String) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Delete player"
	dialog.dialog_text="Permanently delete %s and their career progress?"%athlete_name
	dialog.ok_button_text="Delete player"
	dialog.set_meta("destructive",true)
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.hide()
		if CareerSession.delete_athlete(id):
			if CareerSession.data.has_section("athletes") or not StorySession.saved_stories().is_empty():
				choose_athlete()
			else: show_home()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()

func resume() -> void:
	if not CareerSession.has_athlete(): return
	CareerSession.athlete_menu=true
	match CareerSession.stage():
		"origin","welcome","footwork","pepper","pepper_complete","moving_reception": origin()
		"moving_reception_complete","setting_lesson": MenuPresentation.load_scene("res://scenes/career_setting_lesson.tscn")
		"setting_lesson_complete","hitting_lesson": MenuPresentation.load_scene("res://scenes/career_hitting_lesson.tscn")
		"hitting_lesson_complete","blocking_lesson": MenuPresentation.load_scene("res://scenes/career_blocking_lesson.tscn")
		"position","defense_lesson": MenuPresentation.load_scene("res://scenes/defense_lesson.tscn")
		"scrimmage","serving_complete","serving_lesson": MenuPresentation.load_scene("res://scenes/career_serving_lesson.tscn")
		"after_tryout": after_tryout()
		_: MenuPresentation.load_scene(CareerSession.CHAPTER)

func after_tryout() -> void:
	if CareerSession.data.get_value(CareerSession.key(),"tryout_place",-1)==2:
		MenuPresentation.load_scene(CareerSession.CHAPTER)
		return
	clear_menu("AFTER TRYOUTS")
	if not CareerSession.data.get_value("signed",CareerSession.athlete_id,false):
		add_button("Accept club exhibition offer    %d VP" % CareerSession.offer_value(),func():
			if CareerSession.accept_offer(): after_tryout())
	var place := clampi(CareerSession.data.get_value(CareerSession.key(),"tryout_place",2),0,2)
	var coach := Label.new()
	coach.text=["Coach Ellis: You earned the starting spot. See you at practice.","Coach Ellis: You're our backup setter. Stay ready.","Coach Ellis: You didn't make this roster. You can try out again."][place]
	column.add_child(coach)
	add_button("Player development",development).grab_focus()
	add_button("Repeat tryout",func():
		CareerSession.data.set_value(CareerSession.key(),"tryout_scorecard",[])
		if CareerSession.checkpoint("tutorial",0): MenuPresentation.load_scene(CareerSession.CHAPTER))
	add_button("Back to athlete",show_athlete,"back")

func defense_tryout() -> void:
	MenuPresentation.load_scene("res://scenes/defense_tryout.tscn")

func defense_score() -> void:
	clear_menu("DEFENSE EVALUATION")
	var score := int(CareerSession.data.get_value(CareerSession.key(),"defense_last",0))
	var result := Label.new()
	result.text="%d / 5 attacks dug" % score
	result.add_theme_font_size_override("font_size",28)
	column.add_child(result)
	var coach := Label.new()
	coach.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	coach.text="Coach Ellis: That's a playable first touch. Take that into the next scrimmage." if score>=3 else "Coach Ellis: Get behind the swing and hold your platform through contact."
	column.add_child(coach)
	add_button("Back to athlete",show_athlete,"back").grab_focus()
	add_button("Run it again",defense_tryout)

func origin() -> void:
	MenuPresentation.load_scene("res://scenes/career_opening.tscn")

func show_load() -> void:
	clear_menu("LEGACY CAREERS")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440,330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var saves := VBoxContainer.new()
	saves.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saves.add_theme_constant_override("separation",10)
	scroll.add_child(saves)
	for record in StorySession.saved_stories():
		var entry := Button.new()
		entry.text = record.profile.name
		entry.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		entry.tooltip_text = entry.text
		entry.name = "Slot_"+record.id
		entry.custom_minimum_size.y = 52
		entry.pressed.connect(func():
			if not StorySession.load_story(record.id): show_load())
		saves.add_child(entry)
	add_button("Back",choose_athlete,"back")
	if saves.get_child_count() > 0: saves.get_child(0).grab_focus()

func open_menu() -> void:
	CareerSession.athlete_menu=false
	MenuPresentation.return_page="Home"
	MenuPresentation.load_scene("res://scenes/main.tscn")
