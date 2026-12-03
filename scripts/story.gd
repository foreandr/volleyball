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
	if CareerSession.season_return and CareerSession.has_athlete():
		CareerSession.season_return=false
		show_athlete()
	elif CareerSession.defense_finished:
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

func _exit_tree() -> void:
	MenuPresentation.highlights.set_career("")

func show_home() -> void:
	MenuPresentation.highlights.set_career("")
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
	if not CareerSession.pending_practice_result.is_empty():
		var result:=CareerSession.pending_practice_result
		CareerSession.pending_practice_result={}
		var overlay:=CanvasLayer.new()
		overlay.layer=100
		add_child(overlay)
		var summary:=preload("res://scripts/match_summary.gd").new()
		overlay.add_child(summary)
		summary.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await summary.reveal_drill(result)
		overlay.queue_free()
	if not CareerSession.has_athlete():
		show_home()
		return
	CareerSession.athlete_menu=true
	var saved:=CareerSession.profile()
	clear_menu(ATHLETE,str(saved.name))
	MenuPresentation.highlights.set_career(CareerSession.athlete_id)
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
	var age: int = CareerSession.season_world().players.user.age if CareerSession.league_started() else saved.age
	details.text="Age %d  ·  #%d"%[age,int(saved.get("jersey_number",7))]
	facts.add_child(details)
	var balances:=HBoxContainer.new()
	balances.add_theme_constant_override("separation",10)
	facts.add_child(balances)
	var people:=Control.new()
	people.custom_minimum_size=Vector2(24,24)
	balances.add_child(people)
	people.draw.connect(func():
		for x:float in [6.,18.,12.]:
			var y:=8. if x==12. else 6.
			var ink:=Color("9ce2d4") if x==12. else Color("579c9a")
			people.draw_circle(Vector2(x,y),3.,ink,true,-1.,true)
			people.draw_circle(Vector2(x,y+8.),5.,ink,true,-1.,true))
	season_text(balances,"%s fans"%money(CareerSession.fans())).autowrap_mode=TextServer.AUTOWRAP_OFF
	MenuPresentation.vp_amount(balances,"%s VP"%money(CareerSession.balance()),16)
	var condition:=CareerSession.Season.readiness(CareerSession.data.get_value("seasons",CareerSession.athlete_id,{}))
	var build_profile:=preload("res://scripts/player_profile.gd").clean(saved)
	var rating:=preload("res://scripts/player_profile.gd").effective_skill(build_profile,"Stamina",preload("res://scripts/player_profile.gd").build_rules(build_profile))
	var maximum:=roundi(preload("res://scripts/player_stamina.gd").capacity_for_rating(rating))
	var current_stamina:=roundi(maximum*condition*.01)
	var stamina_label:=Label.new()
	var state:="Full" if condition==100 else "%d missing"%(maximum-current_stamina)
	stamina_label.text="Stamina  %d / %d  ·  %s"%[current_stamina,maximum,state]
	stamina_label.add_theme_font_size_override("font_size",15)
	facts.add_child(stamina_label)
	var stamina_bar:=ProgressBar.new()
	stamina_bar.custom_minimum_size=Vector2(180,9)
	stamina_bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	stamina_bar.show_percentage=false
	stamina_bar.value=condition
	var track:=StyleBoxFlat.new()
	track.bg_color=Color("394e60")
	track.set_border_width_all(1)
	track.border_color=Color("78939e")
	stamina_bar.add_theme_stylebox_override("background",track)
	var fill:=StyleBoxFlat.new()
	fill.bg_color=Color("57d6ba")
	stamina_bar.add_theme_stylebox_override("fill",fill)
	facts.add_child(stamina_bar)
	var next_event: Array=TRYOUT_EVENTS[current_event()]
	var pro := CareerSession.league_started()
	var activity := str(next_event[0])
	var action := Callable(self,"resume")
	var icon := str(next_event[3])
	if pro:
		var world := CareerSession.season_world()
		if not world.offer.is_empty():
			activity="Review offer"
			action=show_league
			icon="check"
		elif not CareerSession.Season.user_match(world,world.day).is_empty():
			activity="Play today"
			action=CareerSession.play_season_match
			icon="play"
		else:
			activity="Practice"
			action=CareerSession.practice_season
			icon="attacking"
	MenuPresentation.section_label(column,"Today")
	var inset:=MarginContainer.new()
	inset.add_theme_constant_override("margin_left",18)
	inset.add_theme_constant_override("margin_bottom",8)
	column.add_child(inset)
	var daily:=VBoxContainer.new()
	daily.add_theme_constant_override("separation",3)
	inset.add_child(daily)
	var next_activity:=add_button(activity,action,icon,daily)
	next_activity.name="NextActivity"
	if pro and activity=="Practice":
		var world:=CareerSession.season_world()
		var available:=CareerSession.off_day_available(world)
		var today=world.practice.get(str(world.day),{})
		next_activity.disabled=not available
		next_activity.text="Off-day activity complete"
		if available:
			var career_hits:=int(world.players.user.career.get("practice_targets",0))
			var heading:=MenuPresentation.section_label(daily,"Hitting practice · −%d stamina"%(current_stamina-roundi(maximum*maxi(25,condition-20)*.01)))
			daily.move_child(heading,0)
			next_activity.text="Play practice · up to %d VP"%CareerSession.practice_payout(9,9,0,career_hits)
			var best:Dictionary=world.get("practice_records",{}).get("hitting_lesson",{})
			var sim:=add_button("Sim practice · Play once to unlock",Callable(),"forward",daily)
			sim.disabled=best.is_empty()
			if not best.is_empty():
				var grade:=CareerSession.practice_grade(best.hits,best.attempts,int(best.get("special",0)))
				sim.text="Sim practice · Best grade %s · +%d VP"%[grade,CareerSession.practice_payout(best.hits,best.attempts,0,career_hits)]
				sim.pressed.connect(func():
					if CareerSession.finish_practice_score("hitting_lesson",best.hits,best.attempts,true): show_athlete())
			add_button("Rest · +%d stamina"%(roundi(maximum*(condition+CareerSession.rest_gain(world))*.01)-current_stamina),func():
				if CareerSession.rest_activity(): show_athlete(),"rest",daily)
			add_button("Media interview · +%d fans · +%d VP"%[CareerSession.MEDIA_FANS,CareerSession.MEDIA_VP],func():
				if CareerSession.media_activity(): show_athlete(),"mic",daily)
		elif today is Dictionary and today.has("media"):
			season_text(daily,"Media interview · +%d fans · +%d VP"%[today.media.fans,today.media.get("vp",0)])
		elif today is Dictionary and today.has("hitting_lesson"):
			var last:Dictionary=today.hitting_lesson
			season_text(daily,"%s · Grade %s · +%d VP"%["Simulated practice" if last.get("simulated",false) else "Practice",CareerSession.practice_grade(last.hits,last.attempts,int(last.get("special",0))),last.get("vp",0)])
	for activity_button in daily.get_children():
		if activity_button is Button:
			activity_button.custom_minimum_size.y=42
			activity_button.add_theme_stylebox_override("normal",MenuPresentation.box(Color("102331"),Color("345163"),2))
	var wardrobe:=add_button("Wardrobe",func():
		CareerSession.outfitting=true
		MenuPresentation.load_scene("res://scenes/create.tscn"),"jersey")
	add_button("Player development",development,"growth")
	var league:=add_button("League",show_league,"court")
	league.disabled=not CareerSession.league_available()
	if league.disabled: league.tooltip_text="Available after joining a league"
	league.add_theme_stylebox_override("disabled",MenuPresentation.box(Color("0a111c"),Color("1c2b38"),2))
	var honors := add_button("Honors & milestones",show_honors,"growth")
	honors.disabled=not pro
	add_button("Back",show_home,"back")
	show_calendar()
	(wardrobe if next_activity.disabled else next_activity).grab_focus()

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
	if screen=="LEAGUE" or CareerSession.league_started(): return CareerSession.season_world().day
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
	if screen=="LEAGUE" or CareerSession.league_started():
		return season_events_on(CareerSession.season_world(),date)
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
	if screen=="LEAGUE" or CareerSession.league_started():
		render_season_agenda()
		return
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
	if CareerSession.league_started():
		show_league()
		return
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
		add_button("Accept club exhibition offer  ·  %d" % CareerSession.offer_value(),func():
			if CareerSession.accept_offer(): after_tryout(),"vp")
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

func show_league() -> void:
	clear_menu("LEAGUE","League")
	var world := CareerSession.season_world()
	CareerSession.sync_season_profile(world)
	var player: Dictionary = world.players.user
	var team_tier := 0
	if not world.offer.is_empty():
		var offer: Dictionary = world.offer
		var club: Dictionary = world.teams[offer.team]
		season_club_card(column,club)
		MenuPresentation.section_label(column,"%s  ·  %s"%["Recruitment" if world.user_team.is_empty() else "Contract offer",CareerSession.Season.LeagueNames[club.tier]])
		var take_home := roundi(offer.contract.annual*(1.-float(offer.contract.commission)))
		season_text(column,"%s VP / year  ·  %s VP after agent commission"%[money(offer.contract.annual),money(take_home)])
		add_button("Sign for %d seasons"%offer.contract.years,func():
			if CareerSession.sign_season_offer(): show_league(),"check").grab_focus()
	else:
		var club: Dictionary=world.teams[world.user_team]
		team_tier=club.tier
		season_club_card(column,club)
		season_text(column,"%s  ·  Season %d"%[CareerSession.Season.LeagueNames[club.tier],world.year-world.first_year+1])
		if team_tier==CareerSession.Season.HIGH_SCHOOL:
			season_vp(column,player.role,str(CareerSession.balance()))
		else:
			season_text(column,"%s VP salary  ·  %s VP earned  ·  %s"%[money(player.contract.annual),money(world.cash),player.role])
		var sponsor: Dictionary=world.brands.get(player.brand,{})
		if not sponsor.is_empty(): season_text(column,"%s  ·  %s VP sponsorship"%[sponsor.name,money(sponsor.annual)])
		var result: Dictionary=world.get("last_match",{})
		if not result.is_empty():
			season_vp(column,"%s vs. %s  ·  Grade %d"%["Win" if result.won else "Loss",result.opponent,result.grade],"%+d"%result.vp)
	var directory := add_button("League directory",show_competitions.bind(team_tier),"team")
	if world.offer.is_empty(): directory.grab_focus()
	add_button("Back",show_athlete,"back")

func simulate_to(day: int) -> void:
	var before := CareerSession.fans()
	if CareerSession.simulate_season(day):
		show_athlete()
		var gained := CareerSession.fans()-before
		if gained>0:
			var notice := MenuPresentation.section_label(day_agenda,"+%d fans"%gained)
			day_agenda.move_child(notice,0)

func season_events_on(world: Dictionary, day: int) -> PackedStringArray:
	var events := PackedStringArray()
	for event: Dictionary in CareerSession.Season.games_on(world,day):
		var title := season_event_title(world,event)
		if not title.is_empty(): events.append(title)
	return events

func season_event_title(world: Dictionary, event: Dictionary) -> String:
	match event.type:
		"match","playoff":
			if world.user_team in [event.home,event.away]:
				var round_title: String=["Quarterfinal · ","Semifinal · ","Final · "][event.round] if event.type=="playoff" else ""
				var location := "Home" if event.home==world.user_team else "Away"
				var game_number := "Game %d · "%event.game_number if event.has("game_number") else ""
				return "%s%s%s · %s vs. %s · %s"%[round_title,game_number,location,world.teams[event.home].name,world.teams[event.away].name,world.teams[event.home].arena.name]
		"all_star": return CareerSession.Season.LeagueNames[event.tier]+" All-Star Game"
		"playoff_seed": return CareerSession.Season.LeagueNames[event.tier]+" Playoff Draw"
		"qualifiers": return "World Championship Qualifiers"
		"worlds": return "World Championship"
		"beach": return "Summer Beach Tour · Stop %d"%(event.round+1)
	return ""

func render_season_agenda() -> void:
	var world := CareerSession.season_world()
	var today: bool = selected_date==world.day
	for event: Dictionary in CareerSession.Season.games_on(world,selected_date):
		if event.type not in ["match","playoff"]:
			var title := season_event_title(world,event)
			if not title.is_empty(): season_text(day_agenda,title)
			var result: Dictionary=world.results.get(event.id,{})
			if result.has("winner") and not str(result.winner).is_empty(): season_text(day_agenda,str(result.winner))
			continue
		if world.user_team.is_empty() or world.user_team not in [event.home,event.away]: continue
		var versus := HBoxContainer.new()
		versus.add_theme_constant_override("separation",14)
		day_agenda.add_child(versus)
		var home := season_club_card(versus,world.teams[event.home],true)
		home.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var divider := Label.new()
		divider.text="VS"
		divider.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		versus.add_child(divider)
		var away := season_club_card(versus,world.teams[event.away],true)
		away.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if event.type=="playoff": season_text(day_agenda,["Quarterfinal","Semifinal","Final"][event.round])
		var result: Dictionary=world.results.get(event.id,{})
		if not result.is_empty():
			season_text(day_agenda,"%s wins %d–%d"%[world.teams[result.winner].name,maxi(result.sets.x,result.sets.y),mini(result.sets.x,result.sets.y)])
		elif today and world.offer.is_empty():
			season_text(day_agenda,CareerSession.Season.lineup_status(world,world.user_team))
	if selected_date>world.day and world.offer.is_empty():
		add_button("Sim to this date",simulate_to.bind(selected_date- DAY_SECONDS),"calendar",day_agenda)
	elif today and season_events_on(world,selected_date).is_empty() and world.offer.is_empty():
		season_text(day_agenda,"Training day")

func season_club_card(host: Container, club: Dictionary, centered := false) -> BoxContainer:
	var card: BoxContainer=VBoxContainer.new() if centered else HBoxContainer.new()
	host.add_child(card)
	var badge := TextureRect.new()
	badge.texture=preload("res://scripts/club_emblem.gd").texture(club.mark,club.kit)
	badge.custom_minimum_size=Vector2(48,48)
	badge.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if centered: badge.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	card.add_child(badge)
	var title := season_text(card,club.name)
	if centered:
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		title.autowrap_mode=TextServer.AUTOWRAP_OFF
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		title.tooltip_text=club.name
	return card

func season_text(host: Container, value: String) -> Label:
	var text := Label.new()
	text.text=value
	text.add_theme_font_size_override("font_size",17)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	host.add_child(text)
	return text

func season_vp(host: Container, description: String, amount: String) -> void:
	var row := HBoxContainer.new()
	host.add_child(row)
	season_text(row,description)
	MenuPresentation.vp_amount(row,amount,17)

func money(amount: int) -> String:
	var value := str(amount)
	for i in range(value.length()-3,0,-3): value=value.insert(i,",")
	return value

func league_pane(title: String) -> VBoxContainer:
	calendar=PanelContainer.new()
	calendar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	calendar.anchor_left=.48
	calendar.anchor_top=.12
	calendar.anchor_right=.95
	calendar.anchor_bottom=.88
	calendar.add_theme_stylebox_override("panel",MenuPresentation.box(Color("122330f5"),Color("73e1d2"),2))
	add_child(calendar)
	var scroll := ScrollContainer.new()
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	calendar.add_child(scroll)
	var pane := VBoxContainer.new()
	pane.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(pane)
	MenuPresentation.section_label(pane,title)
	return pane

func show_competitions(tier: int) -> void:
	clear_menu("LEAGUE DIRECTORY")
	var world := CareerSession.season_world()
	for i in CareerSession.Season.LeagueNames.size():
		if not world.teams.has(CareerSession.Season.club_id(i,0)): continue
		var tab := add_button(CareerSession.Season.LeagueNames[i],show_competitions.bind(i),"court")
		if i==tier: tab.grab_focus()
	add_button("Back",show_league,"back")
	var pane := league_pane("Standings")
	season_text(pane,"%d-month season  ·  %d clubs"%[CareerSession.Season.Months[tier],CareerSession.Season.TeamCounts[tier]])
	for id in CareerSession.Season.standing(world,tier):
		var team: Dictionary=world.teams[id]
		add_button("%s   %d–%d"%[team.name,team.wins,team.losses],show_season_club.bind(id),"team",pane)

func show_season_club(id: String) -> void:
	clear_menu("CLUB")
	var world := CareerSession.season_world()
	var team: Dictionary=world.teams[id]
	season_club_card(column,team)
	season_text(column,team.arena.name+"  ·  "+str(team.arena.capacity)+" seats")
	season_text(column,team.training_gym)
	for role in team.staff: season_text(column,"%s  ·  %s"%[role,team.staff[role].name])
	add_button("Back",show_competitions.bind(team.tier),"back").grab_focus()
	var pane := league_pane("Roster")
	for member: String in team.roster:
		var player: Dictionary=world.players[member]
		add_button("%s  ·  %s"%[player.profile.name,player.role],show_season_player.bind(id,member),"jersey",pane)

func show_season_player(team: String, id: String) -> void:
	var world := CareerSession.season_world()
	var player: Dictionary=world.players[id]
	clear_menu("LEAGUE PLAYER",player.profile.name)
	season_text(column,"%s  ·  %s  ·  Age %d"%[player.role,player.profile.get("country",""),player.age])
	season_text(column,"%s VP / year  ·  %d seasons left"%[money(player.contract.get("annual",0)),player.contract.get("years",0)])
	season_text(column,"Agent  ·  "+world.agents[player.agent].name)
	var sponsor: Dictionary=world.brands.get(player.brand,{})
	if not sponsor.is_empty(): season_text(column,sponsor.name)
	season_text(column,"Fans  ·  %s"%money(player.fame))
	add_button("Back",show_season_club.bind(team),"back").grab_focus()
	var pane := league_pane("Season  /  Career")
	for stat in CareerSession.Season.Accolades:
		if not player.career.has(stat): continue
		season_text(pane,"%s   %d  /  %d"%[CareerSession.Season.Accolades[stat],player.season.get(stat,0),player.career[stat]])
	MenuPresentation.section_label(pane,"Attributes & skills")
	for skill in CareerSession.Profile.RATINGS:
		season_text(pane,"%s   %d"%[CareerSession.Profile.rating_label(skill),player.profile.get(skill,40)])

func season_player_name(world: Dictionary, id: String) -> String:
	if world.players.has(id): return world.players[id].profile.name
	return world.retired.get(id,{}).get("name",id)

func show_honors() -> void:
	clear_menu("HONORS & MILESTONES")
	var world := CareerSession.season_world()
	var player: Dictionary=world.players.user
	season_text(column,"Played  %d  ·  Simulated  %d"%[player.career.get("played",0),player.career.get("simmed",0)])
	season_text(column,"Starts  %d  ·  Fans  %s"%[player.career.get("starts",0),money(player.fame)])
	add_button("Back",show_athlete,"back").grab_focus()
	var pane := league_pane("Recent milestones")
	for reward: Dictionary in world.milestones.slice(0,14):
		season_vp(pane,"%s  ·  %d"%[reward.label,reward.count],"%+d"%reward.vp)
	MenuPresentation.section_label(pane,"Season honors")
	for honor: Dictionary in world.honors:
		add_button("%s  ·  %s"%[honor.title,honor.winner],show_honor.bind(honor),"court",pane)
		if honor.has("mvp"): season_text(pane,"MVP  ·  "+season_player_name(world,honor.mvp))
		for contest in honor.get("contests",{}): season_text(pane,"%s  ·  %s"%[contest,season_player_name(world,honor.contests[contest])])
	if not world.history.is_empty():
		MenuPresentation.section_label(pane,"Past seasons")
		for season: Dictionary in world.history:
			add_button("%d–%d"%[season.year,season.year+1],show_season_archive.bind(season),"calendar",pane)

func show_season_archive(season: Dictionary) -> void:
	clear_menu("SEASON HISTORY","%d–%d"%[season.year,season.year+1])
	add_button("Back",show_honors,"back").grab_focus()
	var pane := league_pane("Results")
	for event: Dictionary in season.events:
		add_button("%s  ·  %s"%[event.title,event.winner],show_honor.bind(event),"court",pane)

func show_honor(event: Dictionary) -> void:
	clear_menu("EVENT RESULTS",event.title)
	var world := CareerSession.season_world()
	season_text(column,str(event.winner))
	if event.has("mvp"): season_text(column,"MVP  ·  "+season_player_name(world,event.mvp))
	add_button("Back",show_honors,"back").grab_focus()
	var pane := league_pane("Results")
	for id: String in event.get("selected",[]):
		season_text(pane,season_player_name(world,id))
	for contest in event.get("contests",{}):
		season_text(pane,"%s  ·  %s"%[contest,season_player_name(world,event.contests[contest])])
	for match_: Dictionary in event.get("bracket",event.get("matches",[])):
		var home := competition_name(world,match_.home)
		var away := competition_name(world,match_.away)
		season_text(pane,"%s  vs.  %s   ·   %s"%( [home,away,competition_name(world,match_.winner)] ))
	if not str(event.get("eliminated_by","")).is_empty():
		season_text(pane,"Eliminated by "+world.teams[event.eliminated_by].name)

func competition_name(world: Dictionary, id: Variant) -> String:
	if id is Array: return " / ".join(id.map(func(player): return season_player_name(world,player)))
	if world.teams.has(id): return world.teams[id].name
	return str(id)
