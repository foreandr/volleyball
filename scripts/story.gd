extends Control

const ENTRY := "MY CAREER"
const ATHLETE := "ATHLETE"
const LOAD := "LOAD ATHLETE"
var screen := ""
var column: VBoxContainer
var calendar: PanelContainer
var calendar_grid: GridContainer
var month_heading: Label
var day_heading: Label
var day_agenda: VBoxContainer
var agenda_scroll: ScrollContainer
var calendar_month: Dictionary
var selected_date: int
var day_buttons: Dictionary
const DAY_SECONDS := 86400
const TRYOUT_MONDAY := {"year":2026,"month":9,"day":7}
const MONTHS := ["January","February","March","April","May","June","July","August","September","October","November","December"]
const WEEKDAYS := ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
const TRYOUT_EVENTS := [
	["Tryouts", "", ["","origin","welcome","footwork","pepper","pepper_complete"], "team"],
	["Reception", "moving_reception", ["moving_reception"], "passing"],
	["Setting", "setting_lesson", ["moving_reception_complete","setting_lesson"], "setting"],
	["Hitting", "hitting_lesson", ["setting_lesson_complete","hitting_lesson"], "attacking"],
	["Blocking", "blocking_lesson", ["hitting_lesson_complete","blocking_lesson"], "blocking"],
	["Defense", "defense_lesson", ["position","defense_lesson"], "digging"],
	["Serving", "serving_lesson", ["serving_lesson"], "serving"],
	["Scrimmage", "", ["serving_complete","scrimmage"], "court"],
	["Tryout results", "", ["after_tryout","tutorial","complete"], "check"]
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
	if action.is_valid(): result.pressed.connect(action)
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
	details.text="Age %d  ·  #%d"%[saved.age,int(saved.get("jersey_number",7))]
	facts.add_child(details)
	var next_event: Array=TRYOUT_EVENTS[current_event()]
	var next_activity:=add_button("Next Activity  ·  "+str(next_event[0]),resume,next_event[3])
	next_activity.name="NextActivity"
	add_button("Wardrobe",func():
		CareerSession.outfitting=true
		MenuPresentation.load_scene("res://scenes/create.tscn"),"jersey")
	add_button("Player development",development,"growth")
	var league:=add_button("League",Callable(),"court")
	league.disabled=true
	league.tooltip_text="Available after joining a league"
	league.add_theme_stylebox_override("disabled",MenuPresentation.box(Color("0a111c"),Color("1c2b38"),2))
	add_button("Back",show_home,"back")
	show_calendar()
	next_activity.grab_focus()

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
	var header:=HBoxContainer.new()
	content.add_child(header)
	var title:=MenuPresentation.section_label(header,"Career calendar")
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var today:=Time.get_date_dict_from_unix_time(current_day())
	var today_text:="%s, %s %d, %d"%[WEEKDAYS[today.weekday].left(3),MONTHS[today.month-1].left(3),today.day,today.year]
	var today_button:=add_button("Current day  ·  "+today_text,go_to_current_day,"calendar",header)
	today_button.name="CurrentDay"
	today_button.custom_minimum_size.y=32
	today_button.add_theme_font_size_override("font_size",14)
	var navigation:=HBoxContainer.new()
	content.add_child(navigation)
	var previous:=add_button("‹",move_month.bind(-1),"",navigation)
	previous.tooltip_text="Previous month"
	previous.accessibility_name="Previous month"
	month_heading=Label.new()
	month_heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	month_heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	month_heading.add_theme_font_size_override("font_size",24)
	navigation.add_child(month_heading)
	var next:=add_button("›",move_month.bind(1),"",navigation)
	next.tooltip_text="Next month"
	next.accessibility_name="Next month"
	for control in [previous,next]:
		control.custom_minimum_size=Vector2(44,36)
		control.alignment=HORIZONTAL_ALIGNMENT_CENTER

	calendar_grid=GridContainer.new()
	calendar_grid.columns=7
	content.add_child(calendar_grid)
	day_heading=MenuPresentation.section_label(content,"")
	agenda_scroll=ScrollContainer.new()
	agenda_scroll.follow_focus=true
	agenda_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	agenda_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_child(agenda_scroll)
	day_agenda=VBoxContainer.new()
	day_agenda.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	agenda_scroll.add_child(day_agenda)

	selected_date=current_day()
	set_calendar_month(selected_date)
	render_month()
	render_agenda()

func current_day() -> int:
	return event_date(current_event())

func go_to_current_day() -> void:
	selected_date=current_day()
	set_calendar_month(selected_date)
	render_month()
	render_agenda()
	day_buttons[selected_date].grab_focus()

func current_event() -> int:
	var stage:=CareerSession.stage()
	for i in TRYOUT_EVENTS.size():
		if stage in TRYOUT_EVENTS[i][2]: return i
	return TRYOUT_EVENTS.size()-1

func event_date(index: int) -> int:
	# The triad sessions share Monday's agenda. The scrimmage and results are Tuesday.
	return Time.get_unix_time_from_datetime_dict(TRYOUT_MONDAY)+(0 if index<7 else DAY_SECONDS)

func set_calendar_month(date: int) -> void:
	var month:=Time.get_date_dict_from_unix_time(date)
	calendar_month={"year":month.year,"month":month.month,"day":1}

func move_month(direction: int) -> void:
	var index:int=calendar_month.year*12+calendar_month.month-1+direction
	var target:={"year":floori(index/12.),"month":posmod(index,12)+1,"day":1}
	var date:=Time.get_unix_time_from_datetime_dict(target)
	set_calendar_month(date)
	selected_date=date
	render_month()
	render_agenda()

func render_month() -> void:
	for child in calendar_grid.get_children():
		calendar_grid.remove_child(child)
		child.queue_free()
	day_buttons.clear()
	month_heading.text="%s %d"%[MONTHS[calendar_month.month-1],calendar_month.year]
	var first:=Time.get_unix_time_from_datetime_dict(calendar_month)
	var weekday:int=Time.get_date_dict_from_unix_time(first).weekday
	var start:=first-posmod(weekday-1,7)*DAY_SECONDS
	var group:=ButtonGroup.new()
	var today:=current_day()
	for heading in ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]:
		var label:=MenuPresentation.section_label(calendar_grid,heading)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for i in 42:
		var date:=start+i*DAY_SECONDS
		var data:=Time.get_date_dict_from_unix_time(date)
		if i>0 and i%7==0 and data.month!=calendar_month.month: break
		var cell:=Button.new()
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size.y=29
		cell.flat=data.month!=calendar_month.month
		cell.disabled=cell.flat
		cell.text=str(data.day)
		cell.add_theme_font_size_override("font_size",16)
		calendar_grid.add_child(cell)
		if cell.disabled: continue
		var events:=events_on(date)
		if not events.is_empty():
			cell.text+=" ·"
			cell.tooltip_text="\n".join(events)
			cell.add_theme_color_override("font_color",Color("73e1d2"))
		cell.accessibility_name="%s %s %d, %d"%[WEEKDAYS[data.weekday],MONTHS[data.month-1],data.day,data.year]
		if date==today:
			cell.accessibility_name+=" · Current day"
			cell.tooltip_text="Current day\n"+cell.tooltip_text
			for state in ["normal","pressed","hover"]:
				var style:=cell.get_theme_stylebox(state).duplicate() as StyleBoxFlat
				style.border_color=Color("ffd185")
				style.border_width_bottom=2
				cell.add_theme_stylebox_override(state,style)
		cell.toggle_mode=true
		cell.button_group=group
		cell.set_pressed_no_signal(date==selected_date)
		cell.pressed.connect(select_calendar_day.bind(date))
		day_buttons[date]=cell

func events_on(date: int) -> PackedStringArray:
	var result:=PackedStringArray()
	for i in TRYOUT_EVENTS.size():
		if event_date(i)==date: result.append(TRYOUT_EVENTS[i][0])
	return result

func select_calendar_day(date: int) -> void:
	selected_date=date
	render_agenda()

func render_agenda() -> void:
	for child in day_agenda.get_children():
		day_agenda.remove_child(child)
		child.queue_free()
	agenda_scroll.set_deferred("scroll_vertical",0)
	var date:=Time.get_date_dict_from_unix_time(selected_date)
	day_heading.text="%s, %s %d, %d"%[WEEKDAYS[date.weekday],MONTHS[date.month-1],date.day,date.year]
	if events_on(selected_date).is_empty():
		var empty:=Label.new()
		empty.text="No events scheduled"
		day_agenda.add_child(empty)
		return
	var current:=current_event()
	for i in TRYOUT_EVENTS.size():
		if event_date(i)!=selected_date: continue
		if i==1: MenuPresentation.section_label(day_agenda,"Triad practice")
		var entry: Array=TRYOUT_EVENTS[i]
		var playable:=i==current or (i<current and not str(entry[1]).is_empty())
		var action:=resume if i==current else CareerSession.practice_lesson.bind(entry[1])
		var row:=HBoxContainer.new()
		day_agenda.add_child(row)
		var event:=add_button(entry[0],action,entry[3],row)
		event.custom_minimum_size.y=35
		event.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		event.disabled=not playable
		var status:=Label.new()
		status.text="Next" if i==current else ("Replay" if playable else ("Complete" if i<current else "Upcoming"))
		status.custom_minimum_size.x=70
		status.modulate=Color("73e1d2") if i==current else Color("adbeca")
		status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(status)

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
