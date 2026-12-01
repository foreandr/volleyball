extends Control

const CareerIcon=preload("res://scripts/career_menu_icon.gd")
const ENTRY := "MY CAREER"
const ATHLETE := "ATHLETE"
const LOAD := "LOAD ATHLETE"
const DEVELOPMENT_TABS:=["Offense","Defense","Physical"]
const DEFENSE_RATINGS:=["Forearm reception","Hand reception","Forearm defense","Hand defense","Blocking","Reflexes"]
const PHYSICAL_RATINGS:=["vertical_in","Attack jump","Block jump","Serve jump","Athleticism","Strength","Speed","Stamina","Endurance","Willpower","Charisma","Confidence"]
var development_tab:=0
var trigger_down:=false
var screen := ""
var column: VBoxContainer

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
	(host if host else column).add_child(result)
	if not symbol.is_empty(): decorate(result,symbol)
	return result

func decorate(button:Button,symbol:String) -> void:
	var art:=CareerIcon.new()
	art.symbol=symbol
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.size=Vector2(28,28)
	button.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	art.offset_left=14
	art.offset_top=-14
	art.offset_right=art.offset_left+28
	art.offset_bottom=14
	for state:String in ["normal","hover","pressed","disabled"]:
		var style:=button.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_left=55.
		button.add_theme_stylebox_override(state,style)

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
	add_button("Play story",resume,"play").grab_focus()
	add_button("Wardrobe",func():
		CareerSession.outfitting=true
		MenuPresentation.load_scene("res://scenes/create.tscn"),"jersey")
	add_button("Player development",development,"growth")
	add_button("Delete player",confirm_delete.bind(CareerSession.athlete_id,saved.name),"delete")
	add_button("Back",show_home,"back")

func development(selected := "") -> void:
	clear_menu("PLAYER DEVELOPMENT")
	var id := CareerSession.athlete_id
	var points := int(CareerSession.data.get_value("points",id,0))
	var info := Label.new()
	var badges: Array = CareerSession.data.get_value("badges",id,[])
	MenuPresentation.wallet(column,points)
	info.text="%d fans    /    Team chemistry %d" % [CareerSession.fans(),CareerSession.team_chemistry()]
	if not badges.is_empty(): info.text+="    /    "+", ".join(badges)
	info.text+="    /    %d perk XP"%int(CareerSession.data.get_value("perk_xp",id,0))
	column.add_child(info)
	var tabs:=HBoxContainer.new()
	column.add_child(tabs)
	for i in DEVELOPMENT_TABS.size():
		var tab:=Button.new()
		tab.text=DEVELOPMENT_TABS[i]
		tab.toggle_mode=true
		tab.button_pressed=i==development_tab
		tab.pressed.connect(func(): select_development_tab(i))
		tabs.add_child(tab)
	var trigger:=TextureRect.new()
	trigger.texture=preload("res://assets/input/xbox/RT.png")
	trigger.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	trigger.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trigger.custom_minimum_size=Vector2(36,28)
	tabs.add_child(trigger)
	var active: Button
	for rating in CareerSession.Profile.ordered_ratings():
		var category:=2 if rating in PHYSICAL_RATINGS else (1 if rating in DEFENSE_RATINGS else 0)
		if category!=development_tab: continue
		var athlete := CareerSession.Profile.clean(CareerSession.profile())
		var value := float(athlete[rating])
		var cost:=CareerSession.price(rating,value)
		var rule:Vector2i=CareerSession.Profile.build_rules(athlete).get(rating,Vector2i(100,0))
		var vertical:bool=rating=="vertical_in"
		var title:String="Vertical jump" if vertical else str(rating)
		var rank:=int(athlete.prestige[rating])
		var ceiling:float=(60 if vertical else CareerSession.Profile.training_limit(rule))+rank*2
		var upgrade := add_button("%s   %s%s    %d VP" % [title,value if vertical else CareerSession.Profile.effective_skill(athlete,rating,{rating:rule})," in" if vertical else " / "+str(rule.x),cost],func():
			if value>=ceiling or points<cost: return
			athlete[rating] = value+(.25 if vertical else 1.)
			CareerSession.data.set_value("athletes",id,athlete)
			CareerSession.data.set_value("points",id,points-cost)
			CareerSession.persist()
			development(rating))
		MenuPresentation.rating_bar(column,null,value)
		if value>=ceiling:
			var tier:=int(athlete.perk_tiers[rating])
			if tier<4:
				var perk:=add_button("%s perk   %s   %d XP"%[title,["Bronze","Silver","Gold","Platinum"][tier],4+2*tier],func():
					if CareerSession.train_mastery(rating,false): development(rating))
				perk.disabled=int(CareerSession.data.get_value("perk_xp",id,0))<4+2*tier
			if rank<5: add_button("Prestige "+title,func(): confirm_prestige(rating,title))
		if rating==selected or active==null: active=upgrade
		MenuPresentation.stat_help(upgrade,upgrade,title,"Jump height on serves, attacks and blocks." if vertical else CareerSession.Profile.RATING_HELP[rating])
	add_button("Back",show_athlete,"back")
	if active: active.grab_focus()

func select_development_tab(index:int) -> void:
	development_tab=posmod(index,DEVELOPMENT_TABS.size())
	development()

func _input(event:InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not is_instance_valid(MenuPresentation.loading_screen):
		get_viewport().set_input_as_handled()
		match screen:
			ENTRY: open_menu()
			ATHLETE,LOAD: show_home()
			"LEGACY CAREERS": choose_athlete()
			_: show_athlete()
		return
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_RIGHT:
		if event.axis_value<.25: trigger_down=false
		elif event.axis_value>.65 and not trigger_down:
			trigger_down=true
			if screen=="PLAYER DEVELOPMENT" and get_viewport().gui_get_focus_owner()!=null and column.is_ancestor_of(get_viewport().gui_get_focus_owner()):
				select_development_tab(development_tab+1)
				get_viewport().set_input_as_handled()

func confirm_prestige(skill:String,title:String) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Prestige "+title
	dialog.dialog_text="Reset this skill to zero and raise its ceiling by two?"
	add_child(dialog)
	dialog.confirmed.connect(func():
		if CareerSession.train_mastery(skill,true): development(skill)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()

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
	var dim:=ColorRect.new()
	dim.color=Color("050d17bc")
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var dialog:=ConfirmationDialog.new()
	dialog.title="Delete player"
	dialog.dialog_text="Permanently delete %s and their career progress?"%athlete_name
	dialog.ok_button_text="Delete player"
	dialog.exclusive=true
	var palette:=MenuPresentation.skin.duplicate() as Theme
	var surface:=MenuPresentation.box(Color("112330"),Color("43616d"),1)
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(8)
	surface.content_margin_left=22
	surface.content_margin_right=22
	surface.content_margin_top=18
	surface.content_margin_bottom=18
	var border:=surface.duplicate() as StyleBoxFlat
	border.expand_margin_top=32.
	border.shadow_color=Color("00000091")
	border.shadow_size=12
	palette.set_stylebox("panel","AcceptDialog",surface)
	palette.set_stylebox("embedded_border","Window",border)
	palette.set_stylebox("embedded_unfocused_border","Window",border)
	palette.set_constant("title_height","Window",32)
	palette.set_font_size("title_font_size","Window",18)
	dialog.theme=palette
	add_child(dialog)
	dialog.get_label().autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	dialog.get_label().custom_minimum_size.x=380
	dialog.get_cancel_button().custom_minimum_size=Vector2(112,42)
	dialog.get_ok_button().custom_minimum_size=Vector2(132,42)
	style_delete(dialog.get_ok_button())
	var dismissed:=func():
		dim.queue_free()
		dialog.queue_free()
	dialog.confirmed.connect(func():
		dialog.hide()
		if CareerSession.delete_athlete(id):
			if CareerSession.data.has_section("athletes") or not StorySession.saved_stories().is_empty():
				choose_athlete()
			else: show_home()
		dismissed.call())
	dialog.canceled.connect(dismissed)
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
