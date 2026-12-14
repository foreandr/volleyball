extends Control

const ENTRY := "MY CAREER"
const ATHLETE := "ATHLETE"
const LOAD := "LOAD ATHLETE"
var resolving_offseason := false
var offseason_overlay: ColorRect
var screen := ""
var column: VBoxContainer
var calendar: PanelContainer
var calendar_grid: GridContainer
var month_heading: Label
var day_heading: Label
var day_agenda: VBoxContainer
var agenda_scroll: ScrollContainer
var calendar_month: Dictionary
var back_action:Callable
var sim_shortcut:=preload("res://scripts/career_sim_shortcut.gd").new()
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
	add_child(sim_shortcut)
	sim_shortcut.completed.connect(show_sim_match_summary)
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
	if is_instance_valid(offseason_overlay):
		remove_child(offseason_overlay)
		offseason_overlay.queue_free()
		offseason_overlay=null
	back_action=Callable()
	sim_shortcut.inline_prompt=null
	sim_shortcut.enabled=title not in [ENTRY,LOAD,"LEGACY CAREERS"] and CareerSession.has_athlete()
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
	var compact:=screen==ATHLETE and (host==null or host==column or column.is_ancestor_of(host))
	result.add_theme_font_size_override("font_size",19 if compact else 20)
	result.custom_minimum_size.y=46 if compact else 52
	if action.is_valid(): result.pressed.connect(action)
	if symbol=="back": back_action=action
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

func show_offseason(world: Dictionary) -> void:
	clear_menu("Offseason")
	CareerSession.athlete_menu = true
	sim_shortcut.enabled = false
	offseason_overlay = ColorRect.new()
	offseason_overlay.color = Color("#081724ef")
	add_child(offseason_overlay)
	offseason_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	offseason_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = minf(530, get_viewport_rect().size.x * .85)
	box.add_theme_constant_override("separation",8)
	panel.add_child(box)
	var stage := CareerSession.Season.offseason_stage(world)
	var result: Dictionary = world.results["playoffs-%d" % world.teams[world.user_team].tier]
	MenuPresentation.section_label(box, "CHAMPIONS  ·  OFFSEASON" if result.champion == world.user_team else "SEASON COMPLETE  ·  OFFSEASON")
	if stage == "agent":
		season_text(box, "Choose your agent")
		var options := CareerSession.Season.representation_options(world,CareerSession.profile())
		var tier_scroll := ScrollContainer.new()
		tier_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tier_scroll.follow_focus = true
		box.add_child(tier_scroll)
		var tiers := HBoxContainer.new()
		tiers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tier_scroll.add_child(tiers)
		var list := ScrollContainer.new()
		list.custom_minimum_size.y = minf(360,get_viewport_rect().size.y * .46)
		list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		list.follow_focus = true
		box.add_child(list)
		var cards := VBoxContainer.new()
		cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(cards)
		var thresholds := [0,60,65,75,85,95,105]
		var refresh := func(index: int):
			list.scroll_vertical = 0
			for child in cards.get_children():
				cards.remove_child(child)
				child.queue_free()
			for agent: Dictionary in options:
				if agent.level < thresholds[index] or agent.level >= thresholds[index+1]: continue
				var row := HBoxContainer.new()
				cards.add_child(row)
				var face := TextureRect.new()
				face.custom_minimum_size = Vector2(64,64)
				face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				face.texture = SchoolHeadshots.request(agent.portrait,0,agent.kit,false,agent.kit.lightened(.4))
				row.add_child(face)
				var pick := add_button(str(agent.name),func(): offseason_choice("agent",agent.id),"",row)
				pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var rating := season_text(row,"%d OVR" % agent.overall)
				rating.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				rating.modulate = Color("ffcb70")
				season_text(cards,"Fans +%d%%   ·   Match  +%d%%   ·   Negotiation %d   ·   Fee %.1f%%" % [agent.fan_bonus,agent.vp_bonus,agent.negotiation,agent.commission*100])
		var group := ButtonGroup.new()
		var current := 0
		for index in thresholds.size()-1:
			var tab := Button.new()
			tab.text = "%s tier" % ["Entry","D","C","B","A","S"][index]
			tab.disabled = options.back().level < thresholds[index]
			if tab.disabled:
				tab.text += "\n%d OVR" % thresholds[index]
			else: current = index
			tab.custom_minimum_size = Vector2(93,52)
			tab.toggle_mode = true
			tab.button_group = group
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tiers.add_child(tab)
			tab.pressed.connect(refresh.bind(index))
		var selected: Button = tiers.get_child(current)
		selected.button_pressed = true
		refresh.call(current)
		selected.grab_focus()
	elif stage == "teams":
		season_text(box, "Choose your club")
		var agent: Dictionary = world.agents[world.players.user.agent]
		season_text(box,"Represented by %s" % agent.name)
		box.custom_minimum_size.x = minf(700, get_viewport_rect().size.x * .9)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size.y = minf(370,get_viewport_rect().size.y*.48)
		scroll.follow_focus = true
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		box.add_child(scroll)
		var offers := VBoxContainer.new()
		offers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(offers)
		var details := season_text(box,"")
		var first: Button
		var last_tier := -1
		for deal: Dictionary in world.offseason_offers:
			var team: Dictionary = world.teams[deal.team]
			var tier := int(team.tier)
			if tier != last_tier:
				MenuPresentation.section_label(offers,"★".repeat(tier+1)+"  "+CareerSession.Season.LeagueNames[tier])
				last_tier = tier
			var games: int = (CareerSession.Season.TeamCounts[tier]-1)*2
			var per_game := roundi(float(deal.contract.annual)/games*(1.-float(deal.contract.commission)))
			var terms := "%d years   ·   %s  × %d games = %s  / season" % [deal.contract.years,money(per_game),games,money(per_game*games)]
			var pick := add_button("",func(): offseason_choice("teams",deal.team),"",offers)
			pick.accessibility_name = "%s, %s, %d years, %s VP per regular-season game after agent fee" % [team.name,CareerSession.Season.LeagueNames[tier],deal.contract.years,money(per_game)]
			var row := HBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pick.add_child(row)
			row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			row.offset_left = 12
			row.offset_right = -12
			var badge := preload("res://scripts/editor_art.gd").logo(team,30.)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(badge)
			var club_name := season_text(row,team.name)
			club_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var salary := season_text(row,terms)
			salary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			salary.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var explain := func():
				var appeal := CareerSession.Season.recruiting_score(world.players.user,agent)
				var cutoff := "Open recruiting" if tier == 0 else "Recruiting cutoff %d" % CareerSession.Season.recruiting_cutoff(tier)
				details.text = "%s   ·   Your recruiting score %.1f\nRegular-season pay after %.1f%% agent fee   ·   %d games per season" % [cutoff,appeal,100.*deal.contract.commission,games]
				details.text += "\nSigning bonus  %s " % money(CareerSession.Season.signing_bonus(deal.contract))
				var role := CareerSession.Season.available_role(world,deal.team,world.players.user.role)
				details.text += "   ·   Roster role  %s" % role
				if deal.has("cap_room"): details.text += "\nClub cap room  %s " % money(deal.cap_room)
			pick.focus_entered.connect(explain)
			pick.mouse_entered.connect(explain)
			if not first: first = pick
		first.grab_focus()
	else:
		season_text(box,"Summer Beach Tour")
		season_text(box,"Your agent has no indoor offers. Compete in summer doubles.")
		if world.has("last_beach_stop"): season_text(box,world.last_beach_stop)
		add_button("Review next season offer" if world.day > CareerSession.Season.date(world.year+1,6,9)+56*DAY_SECONDS else "Sim next beach stop",func(): offseason_choice("beach",""),"play",box).grab_focus()

func offseason_choice(stage: String, id: String) -> void:
	if resolving_offseason: return
	var world := CareerSession.season_world().duplicate(true)
	if CareerSession.Season.offseason_stage(world) != stage: return
	CareerSession.sync_season_profile(world)
	var reward := 0
	match stage:
		"agent":
			if not CareerSession.Season.appoint_agent(world,CareerSession.profile(),id): return
		"teams":
			resolving_offseason = true
			reward = await advance_offseason_calendar(world,CareerSession.Season.date(world.year+1,9)-DAY_SECONDS)
			resolving_offseason = false
			if not CareerSession.Season.sign_offseason_club(world,id): return
			reward += CareerSession.Season.signing_bonus(world.players.user.contract)
		"beach":
			var stop := 0
			for n in 9:
				var day := CareerSession.Season.date(world.year+1,6,9) + n*7*DAY_SECONDS
				if day < world.day: continue
				stop = day
				resolving_offseason = true
				reward = await advance_offseason_calendar(world,day)
				resolving_offseason = false
				var result: Dictionary = world.results["beach-%d"%n]
				world.last_beach_stop = "%s  ·  Winners: %s" % [result.title,result.get("winner","—")]
				break
			if stop == 0:
				resolving_offseason = true
				reward = await advance_offseason_calendar(world,CareerSession.Season.date(world.year+1,9)-DAY_SECONDS)
				resolving_offseason = false
				CareerSession.Season.rollover(world)
				CareerSession.Season.offer(world,0)
	if CareerSession.save_season(world,reward): show_athlete()
	else: show_offseason(CareerSession.season_world())

func advance_offseason_calendar(world: Dictionary, until: int) -> int:
	var focused := get_viewport().gui_get_focus_owner()
	var status := Label.new()
	if focused: focused.release_focus()
	var center := offseason_overlay.get_child(0)
	for child in center.get_children(): child.hide()
	center.add_child(status)
	var earned := 0
	while world.day <= until:
		status.text = "Simulating offseason  ·  " + Time.get_date_string_from_unix_time(world.day)
		await get_tree().process_frame
		earned += CareerSession.Season.advance(world,mini(until,world.day + 6*DAY_SECONDS))
	return earned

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
	if CareerSession.league_started():
		var world := CareerSession.season_world()
		if not CareerSession.Season.offseason_stage(world).is_empty():
			show_offseason(world)
			return
	CareerSession.advance_completed_off_day()
	CareerSession.athlete_menu=true
	var saved:=CareerSession.profile()
	clear_menu(ATHLETE,str(saved.name))
	column.add_theme_constant_override("separation",4)
	MenuPresentation.highlights.set_career(CareerSession.athlete_id)
	var plate:=PanelContainer.new()
	column.add_child(plate)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	plate.add_child(row)
	var portrait:=TextureRect.new()
	var career_world:Dictionary=CareerSession.data.get_value("seasons",CareerSession.athlete_id,{})
	var club:Dictionary=career_world.get("teams",{}).get(career_world.get("user_team",""),{})
	portrait.texture=SchoolHeadshots.request_club(saved,club)
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size=Vector2(96,96)
	row.add_child(preload("res://scripts/match_loading_lineup.gd").portrait_frame(portrait,saved))
	var facts:=VBoxContainer.new()
	facts.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_child(facts)
	facts.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var edit_name:=add_button("",rename_current_athlete,"edit",row)
	edit_name.custom_minimum_size=Vector2(38,38)
	edit_name.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	edit_name.tooltip_text="Edit name"
	edit_name.accessibility_name="Edit athlete name"
	var city:=HBoxContainer.new()
	facts.add_child(city)
	var flag:=TextureRect.new()
	flag.texture=MenuPresentation.country_flag(str(saved.get("country","")))
	flag.visible=flag.texture!=null
	flag.custom_minimum_size=Vector2(22,16)
	flag.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	flag.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	city.add_child(flag)
	MenuPresentation.section_label(city,str(saved.hometown))

	season_text(facts,str(club.get("name","Unaffiliated")))
	var details:=Label.new()
	var age: int = CareerSession.season_world().players.user.age if CareerSession.league_started() else saved.age
	var stats:=preload("res://scripts/player_profile.gd")
	var athlete:=stats.clean(saved)
	var rules:=stats.build_rules(athlete)
	var total:=0
	for skill:String in stats.RATINGS: total+=stats.effective_skill(athlete,skill,rules)
	details.text="Age %d  ·  #%d  ·  %d OVR"%[age,int(saved.get("jersey_number",7)),roundi(float(total)/stats.RATINGS.size())]
	details.tooltip_text="Overall · Average attribute and volleyball skill rating"
	var overall_row:=HBoxContainer.new()
	facts.add_child(overall_row)
	overall_row.add_child(details)
	preload("res://scripts/match_loading_lineup.gd").add_perk_stars(overall_row,athlete)
	var balances:=HBoxContainer.new()
	balances.add_theme_constant_override("separation",10)
	facts.add_child(balances)
	resource_amount(balances,"fans",money(CareerSession.fans()))
	resource_amount(balances,"vp",money(CareerSession.balance()))
	var condition:=CareerSession.Season.readiness(CareerSession.data.get_value("seasons",CareerSession.athlete_id,{}))
	var build_profile:=preload("res://scripts/player_profile.gd").clean(saved)
	var rating:=preload("res://scripts/player_profile.gd").effective_skill(build_profile,"Stamina",preload("res://scripts/player_profile.gd").build_rules(build_profile))
	var maximum:=roundi(preload("res://scripts/player_stamina.gd").capacity_for_rating(rating))
	var current_stamina:=roundi(maximum*condition*.01)
	var stamina_label:=Label.new()
	stamina_label.text="%d / %d"%[current_stamina,maximum]
	stamina_label.add_theme_font_size_override("font_size",15)
	var stamina_row:=HBoxContainer.new()
	facts.add_child(stamina_row)
	resource_icon(stamina_row,"stamina")
	stamina_row.add_child(stamina_label)
	var stamina_bar:=ProgressBar.new()
	stamina_bar.custom_minimum_size=Vector2(32,9)
	stamina_bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	stamina_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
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
	stamina_row.add_child(stamina_bar)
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
			activity="Resume match" if FileAccess.file_exists(CareerSession.checkpoint_path(CareerSession.Season.user_match(world,world.day))) else "Play today"
			action=CareerSession.play_season_match
			icon="play"
		else:
			activity="Practice"
			action=off_day_choice.bind("Practice",maxi(25,condition-20),maximum,CareerSession.practice_season)
			icon="attacking"
	var date:=Time.get_date_dict_from_unix_time(current_day())
	var daily:=activity_dropdown(column,"Today · %s, %s %d"%[WEEKDAYS[date.weekday],MONTHS[date.month-1],date.day])
	var next_activity:=add_button(activity,action,icon,daily)
	var preferred:=next_activity
	next_activity.name="NextActivity"
	if pro and activity=="Practice":
		var world:=CareerSession.season_world()
		var available:=CareerSession.off_day_available(world)
		var today=world.practice.get(str(world.day),{})
		var drill:=CareerSession.training_drill(world)
		next_activity.disabled=not available
		next_activity.text="Off-day activity complete"
		if available:
			var career_hits:=int(world.players.user.career.get("practice_targets",0))
			var practice:=activity_dropdown(daily,CareerSession.TRAINING_NAMES[drill]+" practice",{"stamina":roundi(maximum*maxi(25,condition-20)*.01)-current_stamina})
			next_activity.reparent(practice,false)
			next_activity.text="Play"
			var best:Dictionary=world.get("practice_records",{}).get(drill,{})
			var sim:=add_button("Sim · Play once to unlock",Callable(),"forward",practice)
			sim.disabled=best.is_empty()
			if not best.is_empty():
				var grade:=CareerSession.practice_grade(best.hits,best.attempts,int(best.get("special",0)))
				sim.text="Sim · Best grade"
				activity_amounts(sim,{"grade":grade,"vp":CareerSession.practice_payout(best.hits,best.attempts,0,career_hits,CareerSession.training_quality(world))})
				var simulate:=func():
					if CareerSession.finish_practice_score(drill,best.hits,best.attempts,true): show_athlete()
				sim.pressed.connect(off_day_choice.bind("Sim practice",maxi(25,condition-20),maximum,simulate))
			var media:=activity_dropdown(daily,"Media")
			var choices:Dictionary={"Sim":sim if not sim.disabled else next_activity}
			for media_name:String in CareerSession.MEDIA_OPTIONS:
				var media_reward:=CareerSession.media_rewards(world,media_name)
				var after_media:=CareerSession.media_readiness(world,maximum,media_name)
				var do_media:=func():
					if CareerSession.media_activity(media_name): show_athlete()
				var media_button:=add_button(media_name,off_day_choice.bind(media_name,after_media,maximum,do_media),"mic",media)
				activity_amounts(media_button,{"stamina":roundi(maximum*after_media*.01)-current_stamina,"fans":media_reward.x,"vp":media_reward.y})
				choices[media_name]=media_button
			var rest:=add_button("Rest",func():
				if CareerSession.rest_activity(): show_athlete(),"rest",daily)
			choices["Rest"]=rest
			preferred=choices.get(world.get("last_off_day_choice","Play"),next_activity)
			activity_amounts(rest,{"stamina":roundi(maximum*(condition+CareerSession.rest_gain(world))*.01)-current_stamina})
		elif today is Dictionary and today.has("media"):
			season_text(daily,"Media interview · +%d fans · +%d "%[today.media.fans,today.media.get("vp",0)])
		elif today is Dictionary and not today.is_empty() and today.keys()[0] in CareerSession.TRAINING_NAMES:
			var last:Dictionary=today.values()[0]
			season_text(daily,"%s · Grade %s · +%d "%["Simulated practice" if last.get("simulated",false) else "Practice",CareerSession.practice_grade(last.hits,last.attempts,int(last.get("special",0))),last.get("vp",0)])
	for activity_button in daily.get_children():
		if activity_button is Button:
			activity_button.custom_minimum_size.y=43
			activity_button.add_theme_stylebox_override("normal",MenuPresentation.box(Color("102331"),Color("345163"),2))
	var wardrobe:=add_button("Wardrobe",func():
		CareerSession.outfitting=true
		MenuPresentation.load_scene("res://scenes/create.tscn"),"jersey")
	MenuPresentation.prepare_development()
	add_button("Player development",development,"growth")
	var extras:=HBoxContainer.new()
	column.add_child(extras)
	var animations:=add_button("Animations",Callable(),"profile",extras)
	animations.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var cheats:=add_button("Cheat Codes",show_cheats,"growth",extras)
	cheats.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cheats.disabled=not Cheats.unlocked(career_world)
	if cheats.disabled:
		cheats.text="Cheat Codes  ·  Locked"
		cheats.tooltip_text=Cheats.LOCK
	animations.disabled=true
	animations.tooltip_text="Planned: elbow bend and finger spread"
	var directories:=HBoxContainer.new()
	column.add_child(directories)
	var team_button:=add_button("Team",show_season_club.bind(career_world.get("user_team",""),true),"team",directories)
	team_button.disabled=club.is_empty()
	team_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var league:=add_button("League",show_league,"court",directories)
	league.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	league.disabled=not CareerSession.league_available()
	if league.disabled: league.tooltip_text="Available after joining a league"
	league.add_theme_stylebox_override("disabled",MenuPresentation.box(Color("0a111c"),Color("1c2b38"),2))
	if pro and not career_world.get("history",[]).is_empty():
		var latest: Dictionary = career_world.history[0]
		if latest.has("retirements"):
			add_button("Season roster changes",show_season_archive.bind(latest),"team")
	var honors := add_button("Honors & milestones",show_honors,"growth")
	honors.disabled=not pro
	add_button("Back",show_home,"back")
	show_calendar()
	(wardrobe if preferred.disabled else preferred).grab_focus()

const Cheats=preload("res://scripts/career_cheats.gd")

func show_cheats(focus_key:="arcade") -> void:
	var world:Dictionary=CareerSession.data.get_value("seasons",CareerSession.athlete_id,{})
	if not Cheats.unlocked(world): return
	clear_menu("CHEAT CODES","Cheat Codes")
	season_text(column,"Applies to played career matches. Your saved ratings stay unchanged.")
	season_text(column,"Arcade Mode gives both teams maximum stats and all available perks.")
	var options:Dictionary=world.get("cheats",{})
	for key:String in Cheats.OPTIONS:
		var label_:String=Cheats.OPTIONS[key]+"  ·  "+("On" if options.get(key,false) else "Off")
		var item:=add_button(label_,toggle_cheat.bind(key))
		item.disabled=key!="arcade" and options.get("arcade",false)
		if focus_key==key: item.grab_focus()
	add_button("Back",show_athlete,"back")

func toggle_cheat(key:String) -> void:
	var world:Dictionary=CareerSession.data.get_value("seasons",CareerSession.athlete_id,{}).duplicate()
	if not Cheats.unlocked(world) or not Cheats.OPTIONS.has(key): return
	var options:Dictionary=world.get("cheats",{}).duplicate()
	options[key]=not options.get(key,false)
	world.cheats=options
	if CareerSession.save_season(world): show_cheats(key)

func resource_icon(host:Container,key:String) -> void:
	var icon:=TextureRect.new()
	icon.texture=MenuPresentation.ActionIcons.texture(key)
	icon.custom_minimum_size=Vector2(20,20)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.add_child(icon)

func resource_amount(host:Container,key:String,amount:String) -> void:
	var pair:=HBoxContainer.new()
	pair.mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.add_child(pair)
	resource_icon(pair,key)
	var label:=Label.new()
	label.text=amount
	label.add_theme_font_size_override("font_size",16)
	pair.add_child(label)

func activity_amounts(button:Button,amounts:Dictionary) -> void:
	if amounts.is_empty(): return
	var row:=HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_right=-12
	row.alignment=BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation",12)
	var descriptions:=PackedStringArray()
	for key:String in amounts:
		if key=="grade":
			row.add_child(MenuPresentation.grade_badge(amounts[key],32))
			descriptions.append("Best grade "+str(amounts[key]))
			continue
		var value:="%+d"%int(amounts[key])
		resource_amount(row,key,value)
		descriptions.append("%s %s"%[value,key])
	button.tooltip_text=", ".join(descriptions)

func activity_dropdown(host:VBoxContainer,caption:String,amounts:Dictionary={}) -> VBoxContainer:
	var toggle:=add_button("▾  "+caption,Callable(),"",host)
	activity_amounts(toggle,amounts)
	toggle.toggle_mode=true
	toggle.button_pressed=true
	var inset:=MarginContainer.new()
	inset.add_theme_constant_override("margin_left",18)
	host.add_child(inset)
	var items:=VBoxContainer.new()
	items.add_theme_constant_override("separation",3)
	inset.add_child(items)
	toggle.toggled.connect(func(open:bool):
		inset.visible=open
		toggle.text=("▾  " if open else "▸  ")+caption)
	return items

func show_calendar() -> void:
	calendar=PanelContainer.new()
	calendar.name="CareerCalendar"
	calendar.anchor_left=.515
	calendar.anchor_top=.055
	calendar.anchor_right=.96
	calendar.anchor_bottom=.935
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
	if CareerSession.league_started():
		var world:=CareerSession.season_world()
		if world.teams.has(world.user_team): standings_strip(content,world)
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

	if CareerSession.league_started():
		var world:=CareerSession.season_world()
		var sim:=add_button("Sim to match",func():
			if CareerSession.sim_to_match(): show_sim_match_summary(),"forward",content)
		sim.disabled=not CareerSession.off_day_available(world) or (CareerSession.Season.next_match_day(world)==0 and CareerSession.Season.next_playoff_draw(world)==0)
		sim.tooltip_text="Schedule practice, media and rest until your next match"
		var sim_prompt:Control=preload("res://scripts/drill_entry_prompt.gd").new()
		sim_shortcut.inline_prompt=sim_prompt
		sim_prompt.glyph_override="Y"
		sim.add_child(sim_prompt)
		sim_prompt.caption.text="Hold"
		sim_prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE
		sim_prompt.caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
		sim_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		sim_prompt.offset_left=-92
		sim_prompt.offset_right=-10
		sim_prompt.offset_top=-20
		sim_prompt.offset_bottom=20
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

func standings_strip(host:Container,world:Dictionary) -> void:
	var club:Dictionary=world.teams[world.user_team]
	var tier:int=club.tier
	var bracket:Dictionary=world.playoffs.get(tier,{})
	var order:Array=bracket.standings if bracket.has("standings") else CareerSession.Season.standing(world,tier)
	var rank:=order.find(world.user_team)+1
	var status:="In playoff position" if rank<=CareerSession.Season.PLAYOFF_SPOTS else "Outside top 8"
	if club.wins+club.losses==0: status="Top 8 qualify"
	if not bracket.is_empty():
		status="In playoffs" if rank<=CareerSession.Season.PLAYOFF_SPOTS else "Missed playoffs"
		for series:Dictionary in bracket.stage:
			if world.user_team in [series.home,series.away] and series.has("series_winner") and series.series_winner!=world.user_team: status="Eliminated"
		if not str(bracket.get("eliminated_by","")).is_empty(): status="Eliminated"
		if world.results.get("playoffs-%d"%tier,{}).get("champion","")==world.user_team: status="Champion"
	var panel:=PanelContainer.new()
	var skin:=MenuPresentation.box(Color("122d3a"),club.kit,0)
	skin.border_width_left=3
	skin.content_margin_left=10.
	skin.content_margin_right=10.
	panel.add_theme_stylebox_override("panel",skin)
	host.add_child(panel)
	var row:=HBoxContainer.new()
	panel.add_child(row)
	var team_label:=season_text(row,"%s   %d W  %d L"%[club.name,club.wins,club.losses])
	team_label.add_theme_font_size_override("font_size",15)
	var standing:=Label.new()
	standing.text="#%d / %d   ·   %s"%[rank,order.size(),status]
	standing.add_theme_font_size_override("font_size",14)
	standing.add_theme_color_override("font_color",Color("ffce82"))
	row.add_child(standing)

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
	var world:=CareerSession.season_world() if CareerSession.league_started() else {}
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
		if not world.is_empty() and world.teams.has(world.user_team):
			for event:Dictionary in CareerSession.Season.games_on(world,date):
				if event.get("tier",-1)!=world.teams[world.user_team].tier: continue
				if event.type=="playoff_seed" or event.type=="playoff" and world.user_team in [event.home,event.away]:
					var phase: String = "DRAW" if event.type=="playoff_seed" else ["QF","SF","FINAL"][int(event.round)]
					month_heading.text="%s %d  ·  Playoffs"%[MONTHS[calendar_month.month-1],calendar_month.year]
					cell.text="%d  %s"%[data.day,phase]
					cell.add_theme_font_size_override("font_size",14)
					var playoff_style:=MenuPresentation.box(Color("473827"),Color("efb659"),3)
					cell.add_theme_stylebox_override("normal",playoff_style)
					for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color"]:
						cell.add_theme_color_override(state,Color("ffce82"))
					cell.tooltip_text="Playoffs\n"+cell.tooltip_text
					break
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
	day_heading.remove_theme_color_override("font_color")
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
	if event.is_action_pressed("ui_cancel") and back_action.is_valid() and not is_instance_valid(MenuPresentation.loading_screen):
		get_viewport().set_input_as_handled()
		back_action.call()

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
		var season:Dictionary=CareerSession.data.get_value("seasons",id,{})
		entry.icon=SchoolHeadshots.request_club(athlete,season.get("teams",{}).get(season.get("user_team",""),{}))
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

func off_day_choice(activity:String,after_activity:int,maximum:int,proceed:Callable) -> void:
	var world:=CareerSession.season_world()
	var tomorrow:=mini(100,after_activity+CareerSession.Season.DAILY_RECOVERY)
	if tomorrow==100 or CareerSession.Season.user_match(world,world.day+DAY_SECONDS).is_empty():
		proceed.call()
		return
	var notice:=ConfirmationDialog.new()
	notice.title="Match tomorrow"
	notice.dialog_text="%s today leaves you at %d / %d stamina for the match. Rest today to recover."%[activity,roundi(maximum*tomorrow*.01),maximum]
	notice.ok_button_text=activity+" anyway"
	notice.cancel_button_text="Back to activities"
	add_child(notice)
	notice.confirmed.connect(func():
		notice.queue_free()
		proceed.call())
	notice.canceled.connect(notice.queue_free)
	notice.popup_centered()
	notice.get_cancel_button().grab_focus()

func rename_current_athlete() -> void:
	var saved:=CareerSession.profile()
	var dialog:=ConfirmationDialog.new()
	dialog.title="Edit athlete name"
	dialog.ok_button_text="Save name"
	var fields:=VBoxContainer.new()
	dialog.add_child(fields)
	var inputs:Array[LineEdit]=[]
	for key in ["first_name","last_name"]:
		var label:=Label.new()
		label.text=str(key).capitalize()
		fields.add_child(label)
		var input:=LineEdit.new()
		input.max_length=32
		input.text=str(saved.get(key,""))
		input.custom_minimum_size.x=280
		fields.add_child(input)
		inputs.append(input)
	var validate:=func(_text:String):
		dialog.get_ok_button().disabled=inputs[0].text.strip_edges().is_empty() or inputs[1].text.strip_edges().is_empty()
	for input in inputs: input.text_changed.connect(validate)
	validate.call("")
	add_child(dialog)
	dialog.confirmed.connect(func():
		if CareerSession.rename_athlete(inputs[0].text,inputs[1].text): show_athlete()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	inputs[0].grab_focus()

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
		var displayed_contract: Dictionary = offer.contract.duplicate()
		displayed_contract.annual=CareerSession.Season.limit_recruit_salary(world,offer.team,offer.contract.annual)
		var take_home := roundi(displayed_contract.annual*(1.-float(displayed_contract.commission)))
		season_text(column,"%s  / year  ·  %s  after agent commission"%[money(displayed_contract.annual),money(take_home)])
		season_text(column,"Signing bonus  %s " % money(CareerSession.Season.signing_bonus(displayed_contract)))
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
			season_text(column,"%s  salary  ·  %s  earned  ·  %s"%[money(player.contract.annual),money(world.cash),player.role])
		var sponsor: Dictionary=world.brands.get(player.brand,{})
		if not sponsor.is_empty(): season_text(column,"%s  ·  %s  sponsorship"%[sponsor.name,money(sponsor.annual)])
		var result: Dictionary=world.get("last_match",{})
		if not result.is_empty():
			season_vp(column,"%s vs. %s  ·  Grade %s"%["Win" if result.won else "Loss",result.opponent,CareerSession.Season.grade_letter(result.grade)],"%+d"%result.vp)
	add_button("League leaders",show_leaders.bind(team_tier,"kills"),"team")
	var directory := add_button("League directory",show_competitions.bind(team_tier),"team")
	if world.offer.is_empty(): directory.grab_focus()
	add_button("Back",show_athlete,"back")

func show_sim_match_summary() -> void:
	show_athlete()
	var tally:=CareerSession.sim_match_summary
	if tally.is_empty() or not is_instance_valid(day_agenda): return
	CareerSession.sim_match_summary={}
	var summary:=VBoxContainer.new()
	day_agenda.add_child(summary)
	day_agenda.move_child(summary,0)
	MenuPresentation.section_label(summary,"SIM TO MATCH")
	season_text(summary,"%d interviews  |  %d other media  |  %d drills  |  %d rest days"%[tally.interviews,tally.other_media,tally.drills,tally.rest])
	season_text(summary,"+%d fans  |  %d%% stamina recovered across rest days"%[tally.fans,tally.stamina])
	season_vp(summary,"Points earned","+%d"%tally.vp)

func simulate_to(day: int) -> void:
	var before := CareerSession.fans()
	if CareerSession.simulate_season(day):
		show_athlete()
		var gained := CareerSession.fans()-before
		if gained>0 and screen == ATHLETE and is_instance_valid(day_agenda):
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
		"playoff_seed": return CareerSession.Season.LeagueNames[event.tier]+" Playoff Draw" if world.teams.get(world.user_team,{}).get("tier",-1)==event.tier else ""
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
		var home := season_club_card(versus,world.teams[event.home],true,"HOME")
		home.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var divider := Label.new()
		divider.text="VS"
		divider.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		versus.add_child(divider)
		var away := season_club_card(versus,world.teams[event.away],true,"AWAY")
		away.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if event.type=="playoff":
			day_heading.text+="   ·   PLAYOFFS   /   "+["QUARTERFINAL","SEMIFINAL","FINAL"][event.round]
			day_heading.add_theme_color_override("font_color",Color("ffce82"))
		var result: Dictionary=world.results.get(event.id,{})
		if not result.is_empty():
			season_text(day_agenda,"%s wins %d–%d"%[world.teams[result.winner].name,maxi(result.sets.x,result.sets.y),mini(result.sets.x,result.sets.y)])
		elif today and world.offer.is_empty():
			var club_card:=home if event.home==world.user_team else away
			var lineup:=MenuPresentation.section_label(club_card,"Starting" if "user" in CareerSession.Season.lineup(world,world.user_team) else "Off the bench")
			lineup.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if selected_date>world.day and world.offer.is_empty():
		add_button("Sim to this date",simulate_to.bind(selected_date- DAY_SECONDS),"calendar",day_agenda)
	elif today and season_events_on(world,selected_date).is_empty() and world.offer.is_empty():
		season_text(day_agenda,"Training day")

func season_club_card(host: Container, club: Dictionary, centered := false,venue_label:="" ) -> BoxContainer:
	var card: BoxContainer=VBoxContainer.new() if centered else HBoxContainer.new()
	host.add_child(card)
	if not venue_label.is_empty():
		var venue:=MenuPresentation.section_label(card,venue_label)
		venue.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var badge := TextureRect.new()
	badge.texture=preload("res://scripts/club_emblem.gd").texture(club.mark,club.kit)
	badge.custom_minimum_size=Vector2(34,34) if centered else Vector2(48,48)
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
	add_button("League leaders",show_leaders.bind(tier,"kills"),"team")
	add_button("Back",show_league,"back")
	var pane := league_pane("Standings")
	season_text(pane,"%d-month season  ·  %d clubs"%[CareerSession.Season.Months[tier],CareerSession.Season.TeamCounts[tier]])
	for id in CareerSession.Season.standing(world,tier):
		var team: Dictionary=world.teams[id]
		add_button("%s   %d–%d"%[team.name,team.wins,team.losses],show_season_club.bind(id),"team",pane)

func show_leaders(tier:int,stat:String) -> void:
	clear_menu("LEAGUE LEADERS","League leaders")
	var world:=CareerSession.season_world()
	for key:String in CareerSession.Season.LeaderStats:
		var tab:=add_button(CareerSession.Season.LeaderStats[key],show_leaders.bind(tier,key),"")
		if key==stat: tab.grab_focus()
	add_button("Back",show_competitions.bind(tier),"back")
	var pane:=league_pane("%s  ·  %s  ·  %d–%d"%[CareerSession.Season.LeagueNames[tier],CareerSession.Season.LeaderStats[stat],world.year,world.year+1])
	var rows:=CareerSession.Season.season_leaders(world,tier,stat)
	if rows.is_empty(): season_text(pane,"No recorded totals yet.")
	var rank:=0
	var previous:=-1
	for i in rows.size():
		var row:=rows[i]
		if row.total!=previous: rank=i+1
		previous=row.total
		add_button("%d.   %s   ·   %s   ·   %d"%[rank,row.player,row.team,row.total],show_season_player.bind(world.players[row.id].team,row.id,false,show_leaders.bind(tier,stat)),"jersey",pane)

func progression_summary(profile:Dictionary) -> Vector2i:
	var prestige_total:=0
	var equipped:=0
	for rank in profile.get("prestige",{}).values(): prestige_total+=int(rank)
	for slots in profile.get("perk_slots",{}).values():
		for id in slots:
			if not str(id).is_empty() and int(profile.owned_perks.get(id,0))>0: equipped+=1
	return Vector2i(prestige_total,equipped)

func player_perk_details(pane:Container,profile:Dictionary,badges:Array) -> void:
	MenuPresentation.section_label(pane,"OWNED PERKS")
	var owned:Dictionary=profile.owned_perks
	if owned.is_empty(): season_text(pane,"No perks owned")
	for skill:String in CareerSession.Profile.Perks.TRAINING:
		var equipped:Array=profile.perk_slots.get(skill,[])
		for perk:Dictionary in CareerSession.Profile.Perks.choices(skill):
			var tier:=int(owned.get(perk.id,0))
			if tier<=0: continue
			var rank:String=CareerSession.Profile.Perks.TIERS[tier-1] if perk.kind=="rating" else "Unlocked"
			var line:=season_text(pane,"%s  ·  %s  ·  %s"%[perk.name,rank,"Equipped" if perk.id in equipped else "Unequipped"])
			line.tooltip_text=perk.detail
	MenuPresentation.section_label(pane,"BADGES")
	if badges.is_empty(): season_text(pane,"No badges earned")
	for badge in badges: season_text(pane,str(badge))

func show_season_club(id: String,from_hub:=false) -> void:
	clear_menu("CLUB")
	var world := CareerSession.season_world()
	var team: Dictionary=world.teams[id]
	season_club_card(column,team)
	if id==world.user_team and world.agents.has(world.players.user.agent):
		var agent:Dictionary=world.agents.get(world.players.user.agent,{})
		season_text(column,"Your agent · "+str(agent.get("name","Unrepresented")))
	season_text(column,team.arena.name+"  ·  "+str(team.arena.capacity)+" seats")
	season_text(column,team.training_gym)
	var back := add_button("Back",show_athlete if from_hub else show_competitions.bind(team.tier),"back")
	var face := TextureRect.new()
	face.custom_minimum_size = Vector2(230,300)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(face)
	column.move_child(face,2)
	var pane := league_pane("ROSTER")
	var scroll := pane.get_parent() as ScrollContainer
	var frame := VBoxContainer.new()
	calendar.add_child(frame)
	scroll.reparent(frame)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pane.add_theme_constant_override("separation",0)
	var profile := season_text(frame,"")
	profile.add_theme_font_size_override("font_size",26)
	profile.modulate = Color("ffcd80")
	var bio := season_text(frame,"")
	var season_line := season_text(frame,"")
	var old_heading := pane.get_child(0)
	pane.remove_child(old_heading)
	old_heading.queue_free()
	var header := HBoxContainer.new()
	frame.add_child(header)
	frame.move_child(scroll,-1)
	fill_roster_cells(header,["PLAYER","POS","OVR","PRES","PERKS","CM","ATTR","OFF","DEF","SALARY / YR"],true)
	var captain := CareerSession.Season.club_captain(world,id)
	var active_row: Array[Button] = []
	var first: Button
	for member: String in team.roster:
		var player: Dictionary = world.players[member]
		var stats: Dictionary = player.season
		var totals := Vector3.ZERO
		var counts := Vector3.ZERO
		var roster_profile := CareerSession.Profile.clean(player.profile)
		var progression:=progression_summary(roster_profile)
		var rules := CareerSession.Profile.build_rules(roster_profile)
		for skill: String in CareerSession.Profile.RATINGS:
			var group_index := 0 if skill in CareerSession.Profile.ATTRIBUTES else (2 if skill in CareerSession.Profile.DEFENSIVE_SKILLS else 1)
			totals[group_index] += CareerSession.Profile.effective_skill(roster_profile,skill,rules)
			counts[group_index] += 1
		var averages := totals / counts
		var ovr := roundi((totals.x+totals.y+totals.z)/CareerSession.Profile.RATINGS.size())
		var salary := int(player.contract.get("annual",0))
		var name_number := "#%d  %s%s" % [player.profile.jersey_number,player.profile.name,"  [C]" if member == captain else ""]
		var pick := add_button("",show_season_player.bind(id,member,from_hub),"",pane)
		pick.accessibility_name = name_number
		pick.custom_minimum_size.y = 30
		pick.toggle_mode = true
		var stripe := Color("142736") if pick.get_index()%2 == 0 else Color("1c3544")
		pick.add_theme_stylebox_override("normal",MenuPresentation.box(stripe,stripe,0))
		var cells := HBoxContainer.new()
		pick.add_child(cells)
		cells.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fill_roster_cells(cells,[name_number,player.role,ovr,progression.x,progression.y,roundi(player.profile.get("height_cm",180)),roundi(averages.x),roundi(averages.y),roundi(averages.z),money(salary)+" "])
		var preview := func():
			if not active_row.is_empty() and is_instance_valid(active_row[0]): active_row[0].set_pressed_no_signal(false)
			active_row.assign([pick])
			pick.set_pressed_no_signal(true)
			face.texture = SchoolHeadshots.request(player.profile,0,team.kit,true,team.kit.lightened(.25))
			var hometown := str(player.profile.get("hometown",""))
			if hometown.is_empty(): hometown = str(player.profile.get("country",""))
			profile.text = "%s   /   %d OVR%s" % [name_number,ovr,"  ·  Captain" if member == captain else ""]
			bio.text = "%s  ·  %s  ·  Age %d  ·  %.0f cm  ·  Prestige %d  ·  %d perks equipped" % [player.role,hometown,player.age,player.profile.get("height_cm",180),progression.x,progression.y]
			season_line.text = "%d kills   ·   %d blocks   ·   %d aces   ·   %d digs" % [stats.get("kills",0),stats.get("blocks",0),stats.get("aces",0),stats.get("digs",0)]
		pick.mouse_entered.connect(preview)
		pick.focus_entered.connect(preview)
		if not first: first = pick
	if first: first.grab_focus()
	else: back.grab_focus()

func fill_roster_cells(row: HBoxContainer, values: Array, heading := false) -> void:
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",0)
	for index in values.size():
		var cell := Label.new()
		cell.text = ("  " if index == 0 else "") + str(values[index])
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_font_size_override("font_size",14 if heading else 16)
		if heading: cell.modulate = Color("91ded5")
		if index == 0:
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			cell.custom_minimum_size.x = 62 if index == 1 else (100 if index == values.size()-1 else (50 if index in [3,4] else 38))
			if heading and index in [3,4]: cell.tooltip_text="Total skill prestiges" if index==3 else "Equipped perks"
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cell)

func show_season_player(team: String, id: String,from_hub:=false,return_to:=Callable()) -> void:
	var world := CareerSession.season_world()
	var player: Dictionary=world.players[id]
	clear_menu("LEAGUE PLAYER",player.profile.name)
	var player_profile:=CareerSession.Profile.clean(player.profile)
	var progression:=progression_summary(player_profile)
	season_text(column,"%d OVR  ·  Prestige %d  ·  %d perks equipped"%[CareerSession.Season.overall_rating(player),progression.x,progression.y])
	season_text(column,"%s  ·  %s  ·  Age %d"%[player.role,player.profile.get("country",""),player.age])
	season_text(column,"%s  / year  ·  %d seasons left"%[money(player.contract.get("annual",0)),player.contract.get("years",0)])
	if world.agents.has(player.agent): season_text(column,"Agent  ·  "+world.agents[player.agent].name)
	var sponsor: Dictionary=world.brands.get(player.brand,{})
	if not sponsor.is_empty(): season_text(column,sponsor.name)
	season_text(column,"Fans  ·  %s"%money(player.fame))
	add_button("Back",return_to if return_to.is_valid() else show_season_club.bind(team,from_hub),"back").grab_focus()
	var pane := league_pane("Player profile")
	var badges:Array=CareerSession.earned_badges() if id=="user" else player.get("badges",[])
	player_perk_details(pane,player_profile,badges)
	MenuPresentation.section_label(pane,"Season  /  Career")
	if player.career.has("attack_attempts"): season_text(pane,"Attack attempts   %d  /  %d"%[player.season.get("attack_attempts",0),player.career.attack_attempts])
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
	for category in [["retirements","Season-end retirements"],["recruits","New season recruits"],["selections","New season signings"]]:
		var entries: Array = season.get(category[0],[])
		if entries.is_empty(): continue
		MenuPresentation.section_label(pane,category[1])
		for entry: Dictionary in entries:
			season_text(pane,"%s  ·  %s" % [entry.name,entry.club])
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
