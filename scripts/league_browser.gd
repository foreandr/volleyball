extends VBoxContainer

const World = preload("res://scripts/volleyball_world.gd")
const Art = preload("res://scripts/editor_art.gd")
const Profile = preload("res://scripts/player_profile.gd")
var database: RefCounted
var format := 0
var league_id := ""
var club_ids: Array[String] = ["",""]
var managing := false
var editor_section := ""
var company_id := ""
var refocus_logo := false
var remember_selection := false
const CLUB_POINT_TARGETS := [7,11,15,21,25]
const CLUB_SET_FORMATS := [3,5]
var points_per_set := 11
var best_of := 3
var launch_match: Callable
const Sides=preload("res://scripts/quick_sides.gd")
var devices=[]
var seats=[Sides.EMPTY,Sides.EMPTY]
const Catalogue=preload("res://scripts/quick_clubs.gd")
# Quick Play IDs 1–4 are retired. Keep them reserved for older preferences.
const GYM=0
const PREMIER=5
const ARENAS={
	GYM:["Falcons Gym","res://assets/menu/match/venue0.jpg"],
	PREMIER:["Premier Arena","res://assets/menu/match/premier.res"],
}
var arena:=-1
var positions:=[0,0]
var options_page:VBoxContainer
var launch_button:Button
var start:Button
var selectors:Array[Button]=[]
var formats:OptionButton
var roster_page:VBoxContainer
var roster_origin:Button
const Table=preload("res://scripts/club_roster_table.gd")
var focus_side:=0
var held={}
var confirmed=[false,false]
var ratings_cache={}
var leaving:=false

func split()->bool:
	return not Sides.EMPTY in seats

func assigned()->int:
	return 0 if seats[0]!=Sides.EMPTY else (1 if seats[1]!=Sides.EMPTY else -1)

func step_club(side:int,step:int):
	var ids:Array=database.leagues[league_id].teams
	if ids.size()<2 or confirmed[side]:return
	var idx=ids.find(club_ids[side])
	for attempt in ids.size():
		idx=posmod(idx+step,ids.size())
		if ids[idx]!=club_ids[1-side]:break
	club_ids[side]=ids[idx]
	update_teams()
	choose_side(side)

func _input(event):
	if is_instance_valid(roster_page):
		if event.is_action_pressed("ui_cancel"):
			close_roster()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(options_page):
		if event.is_action_pressed("ui_cancel"):
			close_options()
			get_viewport().set_input_as_handled()
		return
	if managing or leaving or not is_instance_valid(start) or selectors.size()!=2:return
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_LEFT_X and absf(event.axis_value)<.35:
		held.erase(event.device)
	if not start.has_focus() and get_viewport().gui_get_focus_owner() not in selectors:return
	var step=Sides.direction(event,held)
	var pad=event is InputEventJoypadButton or event is InputEventJoypadMotion
	var side:int=seats.find(event.device) if pad and split() else focus_side
	if pad and ((assigned()>=0 and event.device not in seats) or side<0):
		get_viewport().set_input_as_handled()
		return
	if step:
		step_club(side,step)
	elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		if split():step_club(side,-1 if event.button_index==JOY_BUTTON_LEFT_SHOULDER else 1)
		else:choose_side(1-focus_side)
	elif split() and event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_A:
		confirmed[side]=not confirmed[side]
		if confirmed[0] and confirmed[1]:open_options()
		else:
			update_teams()
			choose_side(1-side if confirmed[side] else side)
	else:return
	get_viewport().set_input_as_handled()

func choose_side(side:int):
	selectors[side].grab_focus()

func mark_side(side:int):
	focus_side=side
	for i in selectors.size():
		var style=selectors[i].get_parent().get_parent().get_theme_stylebox("panel")
		style.border_color=Color("77e5ce" if i==side or split() else "284253")
		style.bg_color=Color("142f40" if i==side or split() else "112333")

func averages(id:String)->Array:
	if ratings_cache.has(id):return ratings_cache[id]
	var sums:=[0.,0.,0.]
	var counts:=[0,0,0]
	for raw in database.profiles(id):
		var p=Profile.clean(raw)
		var rules=Profile.build_rules(p)
		for skill in Profile.RATINGS:
			var group=0 if skill in Profile.ATTRIBUTES else (2 if skill in Profile.DEFENSIVE_SKILLS else 1)
			sums[group]+=Profile.effective_skill(p,skill,rules)
			counts[group]+=1
	var values=[]
	for i in [1,2,0]:values.append(roundi(sums[i]/maxi(1,counts[i])))
	ratings_cache[id]=values
	return values


func configure(admin:bool,launch:Callable,back:Callable,source:RefCounted=null, section:="") -> void:
	database=source if source else World.new()
	managing=admin
	if not managing:
		Input.joy_connection_changed.connect(func(id:int,connected:bool):
			if not connected and id in seats and is_inside_tree() and not leaving:back.call()
		)
	editor_section=section
	if editor_section=="Companies":
		var top:=HBoxContainer.new()
		add_child(top)
		button(top,"Back",back).grab_focus()
		add_child(body)
		add_child(feedback)
		build_companies()
		return
	launch_match=launch
	remember_selection=not managing and source==null
	if remember_selection:
		Catalogue.populate(database,CareerSession.data.get_value("seasons",CareerSession.athlete_id,{}))
		var recent:Dictionary=StorySession.match_preference("club_quick_play",{})
		format=clampi(recent.get("format",0),0,World.FORMATS.size()-1)
		league_id=recent.get("league","") if recent.has("arena") else ""
		arena=recent.get("arena",GYM)
		if not ARENAS.has(arena):arena=GYM
		points_per_set=int(recent.get("points",11))
		best_of=int(recent.get("best_of",3))
		if not points_per_set in CLUB_POINT_TARGETS: points_per_set=11
		if not best_of in CLUB_SET_FORMATS: best_of=3
		var previous:Array=recent.get("clubs",[])
		if previous.size()==2: club_ids.assign(previous)
	if editor_section=="Playbooks": format=0
	if split():format=0
	focus_side=maxi(0,assigned())
	var bar:=HBoxContainer.new()
	add_child(bar)
	formats=OptionButton.new()
	if managing: bar.add_child(formats)
	else: field_group(bar,"Format").add_child(formats)
	formats.visible=editor_section!="Playbooks"
	formats.disabled=split()
	for title in World.FORMATS: formats.add_item(title)
	formats.select(format)
	formats.item_selected.connect(func(index:int):
		format=index
		league_id=""
		update_leagues())
	leagues=OptionButton.new()
	if managing: bar.add_child(leagues)
	else: field_group(bar,"League").add_child(leagues)
	leagues.item_selected.connect(func(index:int):
		league_id=leagues.get_item_metadata(index)
		confirmed=[false,false]
		update_teams())
	if managing: button(bar,"Back",back)
	add_child(body)
	add_child(feedback)
	update_leagues()
	if not managing: button(self,"Back",back)
	if not managing and selectors.size()==2:choose_side(focus_side)
	elif formats.visible: formats.grab_focus()
	else: leagues.grab_focus()

var leagues:OptionButton
var body := VBoxContainer.new()
var feedback := Label.new()

func button(parent:Container,title:String,action:Callable) -> Button:
	var control:=Button.new()
	control.text=title
	control.custom_minimum_size.y=37
	parent.add_child(control)
	control.pressed.connect(action)
	return control

func field(parent:Container,value:String) -> LineEdit:
	var control:=LineEdit.new()
	control.placeholder_text=value
	control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(control)
	return control

func label(parent:Container,value:String) -> Label:
	var control:=Label.new()
	control.text=value
	control.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(control)
	return control

func update_leagues() -> void:
	confirmed=[false,false]
	leagues.clear()
	for id in database.leagues:
		if database.leagues[id].format!=format: continue
		leagues.add_item(database.leagues[id].name if managing else "%s  (%d)"%[database.leagues[id].name,database.leagues[id].teams.size()])
		leagues.set_item_metadata(leagues.item_count-1,id)
		if id==league_id: leagues.select(leagues.item_count-1)
	if leagues.selected>=0: league_id=leagues.get_item_metadata(leagues.selected)
	update_teams()

func update_teams() -> void:
	selectors.clear()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var ids: Array=database.leagues[league_id].teams
	if managing:
		build_management(ids)
		return
	if ids.size()<2:
		label(body,"This league needs two teams.")
		return
	for side in 2:
		if club_ids[side] not in ids: club_ids[side]=ids[side]
	if club_ids[0]==club_ids[1]:club_ids[1]=ids[1] if club_ids[0]==ids[0] else ids[0]
	var clubs:=HBoxContainer.new()
	body.add_child(clubs)
	clubs.add_theme_constant_override("separation",16)
	for side in 2:
		var team:Dictionary=database.teams[club_ids[side]]
		var panel:=PanelContainer.new()
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var crest:=Art.logo(team,104.) as Art
		var active=split() or side==focus_side
		var style=MenuPresentation.box(Color("142f40" if active else "112333"),Color("77e5ce" if active else "284253"),2)
		for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:style.set_content_margin(edge,12)
		panel.add_theme_stylebox_override("panel",style)
		clubs.add_child(panel)
		var column:=VBoxContainer.new()
		panel.add_child(column)
		var pad_id:int=seats[side]
		var owner="CPU" if pad_id==Sides.EMPTY else ("Keyboard" if pad_id==Sides.KEYBOARD else "P%d"%(devices.find(pad_id)+1))
		var header=Button.new()
		header.text="‹    %s    %d / %d    ›"%[owner+("   ✓" if confirmed[side] else ""),ids.find(club_ids[side])+1,ids.size()]
		header.custom_minimum_size.y=35
		column.add_child(header)
		selectors.append(header)
		header.focus_entered.connect(mark_side.bind(side))
		header.pressed.connect(open_options)
		var above=leagues if side==1 or split() else formats
		header.focus_neighbor_top=header.get_path_to(above)
		above.focus_neighbor_bottom=above.get_path_to(header)
		var pick=HBoxContainer.new()
		column.add_child(pick)
		for direction in [-1,1]:
			var arrow=button(pick,"‹" if direction<0 else "›",step_club.bind(side,direction))
			arrow.custom_minimum_size=Vector2(48,58)
			arrow.disabled=confirmed[side]
			arrow.focus_mode=Control.FOCUS_NONE
			arrow.add_theme_font_size_override("font_size",32)
			if direction<0:
				var center=CenterContainer.new()
				center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				pick.add_child(center)
				center.add_child(crest)
		var title=Label.new()
		title.text=team.name
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		title.add_theme_font_size_override("font_size",22)
		column.add_child(title)
		var stats=HBoxContainer.new()
		column.add_child(stats)
		var ratings=averages(club_ids[side])
		for j in 3:
			var stat=Label.new()
			stat.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			stat.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			stat.text=["OFF","DEF","ATH"][j]+"  "+str(ratings[j])
			stat.tooltip_text=["Offense","Defense","Athleticism"][j]
			stat.add_theme_color_override("font_color",Color("85e6d7"))
			stats.add_child(stat)
		var roster=button(column,"Roster",open_roster.bind(side))
		roster.name="Roster"+str(side)
		roster.focus_neighbor_top=roster.get_path_to(header)
		header.focus_neighbor_bottom=header.get_path_to(roster)
	start=button(body,"Next",open_options)
	if split():start.icon=preload("res://scripts/menu_action_icons.gd").texture("split")
	start.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	start.custom_minimum_size.y=46
	var primary:=StyleBoxFlat.new()
	primary.bg_color=Color("23665e")
	primary.content_margin_left=12
	start.add_theme_constant_override("icon_max_width",24)
	start.add_theme_stylebox_override("normal",primary)
	start.disabled=club_ids[0]==club_ids[1]
	if start.disabled: label(body,"Pick a different away team.")

func close_options():
	remove_child(options_page)
	options_page.queue_free()
	options_page=null
	for child in get_children():child.show()
	confirmed=[false,false]
	update_teams()
	choose_side(focus_side)

func open_options():
	if is_instance_valid(options_page):return
	for child in get_children():child.hide()
	options_page=VBoxContainer.new()
	add_child(options_page)
	options_page.add_theme_constant_override("separation",14)
	var roles=HBoxContainer.new()
	options_page.add_child(roles)
	var first:OptionButton
	for side in 2:
		if seats[side]==Sides.EMPTY:continue
		var choice=OptionButton.new()
		choice.name="Position"+str(side)
		var title="Follow" if split() else "Position"
		field_group(roles,title+"   ·   "+database.teams[club_ids[side]].name).add_child(choice)
		var profiles=database.profiles(club_ids[side])
		var count=7 if format==0 else World.SIZES[format]
		for i in count:
			var p=profiles[i]
			choice.add_item("%s    #%d  %s"%[p.position,p.jersey_number,p.name])
		positions[side]=clampi(positions[side],0,count-1)
		choice.select(positions[side])
		choice.item_selected.connect(func(i:int):positions[side]=i)
		if first==null:first=choice
	var rules=HBoxContainer.new()
	options_page.add_child(rules)
	var points=OptionButton.new()
	field_group(rules,"Scoring").add_child(points)
	for target in CLUB_POINT_TARGETS:points.add_item("%d points per set"%target)
	points.select(CLUB_POINT_TARGETS.find(points_per_set))
	points.item_selected.connect(func(i:int):points_per_set=CLUB_POINT_TARGETS[i])
	var series=OptionButton.new()
	field_group(rules,"Match length").add_child(series)
	for count in CLUB_SET_FORMATS:series.add_item("Best of %d"%count)
	series.select(CLUB_SET_FORMATS.find(best_of))
	series.item_selected.connect(func(i:int):best_of=CLUB_SET_FORMATS[i])
	MenuPresentation.section_label(options_page,"Arena")
	var venues=HBoxContainer.new()
	options_page.add_child(venues)
	if not ARENAS.has(arena):arena=GYM
	var group=ButtonGroup.new()
	for i in ARENAS:
		var tile=VBoxContainer.new()
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		venues.add_child(tile)
		var art=TextureRect.new()
		art.texture=load(ARENAS[i][1])
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.custom_minimum_size.y=184
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var pick=button(tile,ARENAS[i][0],func():arena=i)
		pick.name="Arena"+str(i)
		pick.toggle_mode=true
		pick.button_group=group
		pick.button_pressed=i==arena
		pick.add_theme_font_size_override("font_size",16)
		pick.custom_minimum_size.y=226
		pick.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		art.offset_bottom=184
		for state in ["normal","hover","pressed","hover_pressed"]:
			var style=MenuPresentation.box(Color("226559" if "pressed" in state else "152d3e"),Color("7aefd9" if "pressed" in state else "284253"),2)
			style.content_margin_top=184
			pick.add_theme_stylebox_override(state,style)
	launch_button=button(options_page,"Start match",func():start_club_match(-1 if split() else assigned()))
	launch_button.custom_minimum_size.y=48
	button(options_page,"Back",close_options)
	if first:first.grab_focus()
	else:points.grab_focus()

func field_group(row:Container,caption:String) -> VBoxContainer:
	var group:=VBoxContainer.new()
	group.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(group)
	MenuPresentation.section_label(group,caption)
	return group

func close_roster():
	remove_child(roster_page)
	roster_page.queue_free()
	roster_page=null
	for child in get_children():child.show()
	roster_origin.grab_focus()

func open_roster(side:int):
	roster_origin=body.find_child("Roster"+str(side),true,false)
	for child in get_children():child.hide()
	roster_page=VBoxContainer.new()
	add_child(roster_page)
	var team:Dictionary=database.teams[club_ids[side]]
	var title=Label.new()
	title.text=team.name
	title.add_theme_font_size_override("font_size",26)
	roster_page.add_child(title)
	var heading=HBoxContainer.new()
	roster_page.add_child(heading)
	Table.fill_roster_cells(heading,Table.COLUMNS,true)
	var list=VBoxContainer.new()
	list.add_theme_constant_override("separation",0)
	roster_page.add_child(list)
	for member in team.roster:
		var player:Dictionary=database.athletes[member]
		var p=Profile.clean(player.profile)
		var progression=Table.progression_summary(p)
		var rules=Profile.build_rules(p)
		var totals=Vector3.ZERO
		var counts=Vector3.ZERO
		for skill in Profile.RATINGS:
			var group=0 if skill in Profile.ATTRIBUTES else (2 if skill in Profile.DEFENSIVE_SKILLS else 1)
			totals[group]+=Profile.effective_skill(p,skill,rules)
			counts[group]+=1
		var avg=totals/counts
		var overall=roundi((totals.x+totals.y+totals.z)/Profile.RATINGS.size())
		var row=PanelContainer.new()
		list.add_child(row)
		var stripe=Color("142736" if row.get_index()%2==0 else "1c3544")
		row.add_theme_stylebox_override("panel",MenuPresentation.box(stripe,stripe,0))
		row.custom_minimum_size.y=32
		row.focus_mode=Control.FOCUS_ALL
		row.focus_entered.connect(func():row.self_modulate=Color("68e7cf");row.get_theme_stylebox("panel").bg_color=Color("336678"))
		row.focus_exited.connect(func():row.get_theme_stylebox("panel").bg_color=stripe;row.self_modulate=Color.WHITE)
		var cells=HBoxContainer.new()
		row.add_child(cells)
		Table.fill_roster_cells(cells,["#%d  %s"%[p.jersey_number,p.name],p.position,overall,progression.x,progression.y,roundi(p.height_cm),roundi(avg.x),roundi(avg.y),roundi(avg.z),Table.money(player.contract.annual)+" "])
	var back=button(roster_page,"Back",close_roster)
	if list.get_child_count():list.get_child(0).grab_focus()
	else:back.grab_focus()

func club_picker(parent:Container,ids:Array,side:int) -> void:
	var choices:=OptionButton.new()
	parent.add_child(choices)
	for id in ids:
		choices.add_item(database.teams[id].name)
		if id==club_ids[side]: choices.select(choices.item_count-1)
	choices.item_selected.connect(func(index:int):
		club_ids[side]=ids[index]
		update_teams()
		var pickers:=body.find_children("*","OptionButton",true,false)
		if side<pickers.size(): pickers[side].grab_focus())

func build_management(ids:Array) -> void:
	if editor_section in ["","Leagues"]:
		league_controls(ids)
		if editor_section=="Leagues": return
	if editor_section in ["","Teams"]:
		var add_club:=HBoxContainer.new()
		body.add_child(add_club)
		var new_club:=field(add_club,"Team name")
		button(add_club,"Create team",func():
			var id:String=database.create_team(league_id,new_club.text)
			if not id.is_empty():
				club_ids[0]=id
				commit_changes()
				update_teams())
	if ids.is_empty():
		label(body,"No teams in this league.")
		return
	if club_ids[0] not in ids: club_ids[0]=ids[0]
	if editor_section.is_empty(): club_picker(body,ids,0)
	else: logo_picker(ids,database.teams,club_ids[0],func(id:String):
		club_ids[0]=id
		refocus_logo=true
		update_teams())
	var team:Dictionary=database.teams[club_ids[0]]
	if editor_section=="Coaches":
		staff_controls(body,team)
		return
	if editor_section=="Playbooks":
		playbook_controls(body,team)
		return
	if editor_section=="Teams":
		edit_name(body,team,update_teams)
		logo_controls(body,team,update_teams)
	var tabs:=TabContainer.new()
	tabs.custom_minimum_size.y=275
	body.add_child(tabs)
	var roster:=VBoxContainer.new()
	roster.name="Roster"
	tabs.add_child(roster)
	var members:=OptionButton.new()
	roster.add_child(members)
	for id in team.roster: members.add_item(database.athletes[id].profile.name)
	var facts:=HBoxContainer.new()
	roster.add_child(facts)
	var portrait:TextureRect
	if editor_section=="Teams":
		portrait=TextureRect.new()
		portrait.custom_minimum_size=Vector2(92,92)
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		facts.add_child(portrait)
	var details:=label(facts,"")
	details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var show_player:=func(index:int):
		var member:Dictionary=database.athletes[team.roster[index]]
		if portrait: portrait.texture=SchoolHeadshots.request(member.profile,0,team.kit)
		var agent:Dictionary=World.AGENTS[member.agent]
		var sponsor:Dictionary=database.companies.get(member.sponsor,{})
		details.text="%s  ·  %d years  ·  %d  / year\n%s  ·  %d%% commission  ·  %d negotiation\n%s"%[
			member.profile.position,member.contract.years,member.contract.annual,agent.name,roundi(agent.commission*100),agent.negotiation,
			"Open sponsorship" if sponsor.is_empty() else "%s  ·  %d  / year  ·  %s"%[sponsor.name,sponsor.annual,sponsor.gear]]
	members.item_selected.connect(show_player)
	show_player.call(0)
	button(roster,"Start this player",func():
		var index:=members.selected
		var id:String=team.roster[index]
		var slot:=0
		if format==0:
			slot=World.ROLES.find(database.athletes[id].profile.position)
			if slot<0:
				feedback.text="Choose a player with an assigned position."
				return
		if index==slot: return
		team.roster[index]=team.roster[slot]
		team.roster[slot]=id
		commit_changes()
		update_teams())
	var club:=VBoxContainer.new()
	club.name="Club"
	tabs.add_child(club)
	label(club,"Merchandise sold  %d   /   Revenue  %d "%[int(team.get("merch_units",0)),int(team.get("merch_revenue",0))])
	label(club,"%s  ·  %d seats\n%s  ·  Grade %d\n%d fans  ·  %d  market value  ·  %d  / %d  player payroll"%[
		team.arena.name,team.arena.capacity,team.training_gym,team.training_grade,team.fans,team.market_value,database.payroll(club_ids[0]),team.payroll_budget])
	if editor_section.is_empty():
		staff_controls(club,team)
		if format==0: playbook_controls(club,team)
	var facilities:=VBoxContainer.new()
	facilities.name="Facilities"
	tabs.add_child(facilities)
	var arena_name:=field(facilities,"Arena name")
	arena_name.text=team.arena.name
	var gym_name:=field(facilities,"Training gym")
	gym_name.text=team.training_gym
	var seats:=number_field(facilities,"Seats",team.arena.capacity,10,50000)
	var fans:=number_field(facilities,"Fan base",team.fans,0,500000)
	var budget:=number_field(facilities,"Player payroll budget",team.payroll_budget,0,10000000)
	button(facilities,"Save facilities and budget",func():
		if arena_name.text.strip_edges().is_empty() or gym_name.text.strip_edges().is_empty(): return
		team.arena.name=arena_name.text.strip_edges().left(42)
		team.arena.capacity=int(seats.value)
		team.training_gym=gym_name.text.strip_edges().left(42)
		team.fans=int(fans.value)
		team.payroll_budget=int(budget.value)
		commit_changes()
		)
	var deal:=VBoxContainer.new()
	deal.name="Sign player"
	tabs.add_child(deal)
	var profile:=Profile.load_profile()
	label(deal,profile.name)
	var agents:=OptionButton.new()
	deal.add_child(agents)
	for member in World.AGENTS.values():
		agents.add_item("%s  ·  %d%%  ·  %d negotiation"%[member.name,roundi(member.commission*100),member.negotiation])
	var brands:=OptionButton.new()
	deal.add_child(brands)
	brands.add_item("No sponsor")
	for id:String in database.companies:
		var brand:Dictionary=database.companies[id]
		brands.add_item("%s  ·  %d   ·  %s"%[brand.name,brand.annual,brand.gear])
		brands.set_item_metadata(brands.item_count-1,id)
	var brand_mark:=CenterContainer.new()
	brand_mark.custom_minimum_size.y=62
	deal.add_child(brand_mark)
	var preview_brand:=func(index:int):
		for child in brand_mark.get_children():
			brand_mark.remove_child(child)
			child.queue_free()
		if index>0:
			brand_mark.add_child(Art.logo(database.companies[brands.get_item_metadata(index)],62.))
	brand_mark.hide()
	brands.item_selected.connect(func(index:int):
		brand_mark.visible=index>0
		preview_brand.call(index))
	var offer:=label(deal,"")
	var price:=func(_index:int):
		var agent_id:String=World.AGENTS.keys()[agents.selected]
		var salary:int=database.quote_salary(profile,agent_id)
		offer.text="%d  / year gross  ·  %d  after agent commission"%[salary,roundi(salary*(1.-World.AGENTS[agent_id].commission))]
	agents.item_selected.connect(price)
	price.call(0)
	button(deal,"Sign created player",func():
		var sponsor:String="" if brands.selected==0 else str(brands.get_selected_metadata())
		var error:String=database.sign_created_player(club_ids[0],profile,World.AGENTS.keys()[agents.selected],sponsor)
		if error.is_empty():
			commit_changes()
			update_teams()
		else: feedback.text=error)

func league_controls(ids:Array) -> void:
	var current:Dictionary=database.leagues[league_id]
	var add_league:=HBoxContainer.new()
	body.add_child(add_league)
	var new_league:=field(add_league,"League name")
	button(add_league,"Create league",func():
		var id:String=database.create_league(new_league.text,format)
		if not id.is_empty():
			league_id=id
			commit_changes()
			update_leagues())
	if editor_section=="Leagues":
		var photo:=TextureRect.new()
		photo.texture=preload("res://assets/menu/match/venue0.jpg") if format==0 else preload("res://assets/menu/match/venue1.jpg")
		photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.custom_minimum_size.y=145
		body.add_child(photo)
		edit_name(body,current,update_leagues)
		if not ids.is_empty(): logo_picker(ids,database.teams,"",Callable())

func edit_name(host:Container,record:Dictionary,refresh:Callable) -> void:
	var row:=HBoxContainer.new()
	host.add_child(row)
	var name_edit:=field(row,"Name")
	name_edit.text=record.name
	button(row,"Rename",func():
		var title:=name_edit.text.strip_edges().left(36)
		if title.is_empty(): return
		record.name=title
		commit_changes()
		refresh.call())

func logo_picker(ids:Array,records:Dictionary,selected:String,choose:Callable) -> void:
	var grid:=GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	body.add_child(grid)
	for id:String in ids:
		var record:Dictionary=records[id]
		var card:=Button.new()
		card.custom_minimum_size=Vector2(125,87)
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.tooltip_text=record.name
		card.toggle_mode=true
		card.button_pressed=id==selected
		grid.add_child(card)
		if choose.is_valid():
			card.pressed.connect(choose.bind(id))
			if id==selected and refocus_logo:
				card.grab_focus()
				refocus_logo=false
		else:
			card.focus_mode=Control.FOCUS_NONE
			card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var visual:=Art.logo(record)
		card.add_child(visual)
		visual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visual.offset_bottom=-25
		var title:=Label.new()
		title.text=record.name
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		title.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_child(title)
		title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		title.offset_left=4
		title.offset_right=-4
		title.offset_top=-25
		title.offset_bottom=-4

func logo_controls(host:Container,record:Dictionary,refresh:Callable) -> void:
	var browse:=button(host,"Import logo",func():
		var picker:=FileDialog.new()
		picker.access=FileDialog.ACCESS_FILESYSTEM
		picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
		picker.title="Choose a logo"
		picker.filters=PackedStringArray(["*.png, *.webp, *.jpg, *.jpeg ; Images"])
		add_child(picker)
		picker.file_selected.connect(func(path:String):
			picker.queue_free()
			var image:=Image.load_from_file(path)
			if image==null or image.is_empty():
				feedback.text="Could not open this image."
				return
			var longest:=maxi(image.get_width(),image.get_height())
			if longest>192:
				var fit:=Vector2(image.get_size())*(192./float(longest))
				image.resize(maxi(1,roundi(fit.x)),maxi(1,roundi(fit.y)),Image.INTERPOLATE_LANCZOS)
			record.logo=image.save_png_to_buffer()
			commit_changes()
			refresh.call())
		picker.canceled.connect(picker.queue_free)
		picker.popup_centered_ratio(.70))
	browse.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	browse.tooltip_text="Choose a PNG, WebP or JPEG."

func build_companies() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var add:=HBoxContainer.new()
	body.add_child(add)
	var new_name:=field(add,"Company name")
	button(add,"Create company",func():
		var id:String=database.create_company(new_name.text)
		if id.is_empty(): return
		company_id=id
		commit_changes()
		build_companies())
	if not database.companies.has(company_id): company_id=database.companies.keys()[0]
	logo_picker(database.companies.keys(),database.companies,company_id,func(id:String):
		company_id=id
		refocus_logo=true
		build_companies())
	var company:Dictionary=database.companies[company_id]
	edit_name(body,company,build_companies)
	logo_controls(body,company,build_companies)
	var amount:=number_field(body,"Annual sponsorship ($)",company.annual,0,10000000)
	var terms:=HBoxContainer.new()
	body.add_child(terms)
	var gear:=OptionButton.new()
	terms.add_child(gear)
	gear.add_item("No gear")
	for item:Dictionary in World.BRANDS.values():
		gear.add_item(item.gear)
		if item.gear==company.gear: gear.select(gear.item_count-1)
	if gear.selected<0: gear.select(0)
	button(terms,"Save deal",func():
		company.annual=int(amount.value)
		company.gear=gear.get_item_text(gear.selected)
		company.kit={} if gear.selected==0 else World.BRANDS.values()[gear.selected-1].kit.duplicate(true)
		commit_changes())

func staff_controls(host:Container,team:Dictionary) -> void:
	var staff:=OptionButton.new()
	host.add_child(staff)
	for role in World.STAFF: staff.add_item(role)
	var staff_details:=label(host,"")
	var staff_name:=field(host,"Staff name")
	var annual:SpinBox
	var term:SpinBox
	var skill:SpinBox
	if editor_section=="Coaches":
		annual=number_field(host,"Annual pay",0,0,10000000)
		term=number_field(host,"Years",2,1,20)
		skill=number_field(host,"Skill",60,0,100)
	var show_staff:=func(index:int):
		var member:Dictionary=team.staff[World.STAFF[index]]
		staff_details.text="%d  / year  ·  %d years  ·  %d skill"%[member.annual_pay,member.term_years,member.skill]
		staff_name.text=member.name
		if annual:
			staff_details.hide()
			annual.value=member.annual_pay
			term.value=member.term_years
			skill.value=member.skill
	staff.item_selected.connect(show_staff)
	show_staff.call(0)
	button(host,"Assign staff",func():
		if staff_name.text.strip_edges().is_empty(): return
		var member:Dictionary=team.staff[World.STAFF[staff.selected]]
		member.name=staff_name.text.strip_edges().left(32)
		if annual:
			member.annual_pay=int(annual.value)
			member.term_years=int(term.value)
			member.skill=int(skill.value)
		commit_changes())

func playbook_controls(host:Container,team:Dictionary) -> void:
	var tactics:Control
	if editor_section=="Playbooks":
		tactics=Art.new()
		tactics.play_call=int(team.rotation_calls[0])
		tactics.mark="Playbooks"
		tactics.custom_minimum_size.y=150
		host.add_child(tactics)
	MenuPresentation.section_label(host,"Serve-receive playbook")
	var calls:=HBoxContainer.new()
	host.add_child(calls)
	var rotation:=OptionButton.new()
	var route:=OptionButton.new()
	calls.add_child(rotation)
	calls.add_child(route)
	for i in 6: rotation.add_item("Setter in %d"%(i+1))
	for play in preload("res://scripts/pre_serve_calls.gd").ROUTES: route.add_item(play)
	route.select(int(team.rotation_calls[0]))
	rotation.item_selected.connect(func(i:int):
		route.select(int(team.rotation_calls[i]))
		if tactics:
			tactics.setter_zone=i+1
			tactics.play_call=route.selected
			tactics.queue_redraw())
	route.item_selected.connect(func(i:int):
		team.rotation_calls[rotation.selected]=i
		if tactics:
			tactics.play_call=i
			tactics.queue_redraw()
		commit_changes())

func number_field(parent:Container,caption:String,value:float,minimum:float,maximum:float) -> SpinBox:
	var row:=HBoxContainer.new()
	parent.add_child(row)
	label(row,caption).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var control:=SpinBox.new()
	control.min_value=minimum
	control.max_value=maximum
	control.value=value
	row.add_child(control)
	return control

func commit_changes() -> void:
	feedback.text="Saved" if database.save()==OK else "Could not save league changes."

func start_club_match(controller:int) -> void:
	if leaving or club_ids[0]==club_ids[1]:return
	leaving=remember_selection
	StorySession.quick_devices=seats.filter(func(id):return id>=0)
	var size_:int=World.SIZES[format]
	if remember_selection: StorySession.save_match_preference("club_quick_play",{"arena":arena,"format":format,"league":league_id,"clubs":club_ids.duplicate(),"points":points_per_set,"best_of":best_of})
	StorySession.career_scrimmage=false
	StorySession.offline_controller=controller
	StorySession.club_match_points=points_per_set
	StorySession.club_best_of=best_of
	StorySession.offline_size=size_
	StorySession.offline_away_size=size_
	StorySession.offline_roster.clear()
	StorySession.offline_clubs.clear()
	for side in 2:
		var team:Dictionary=database.teams[club_ids[side]].duplicate(true)
		team["id"]=club_ids[side]
		var roster:Array[Dictionary]=database.profiles(club_ids[side])
		for i in roster.size():roster[i]=Profile.clean(roster[i])
		if side==0 and ARENAS.has(arena):
			# Both indoor buildings use gym physics. Override only this match copy.
			team.arena.venue=0
			team.arena.tier=2 if arena==PREMIER else -1
			team.arena.name=ARENAS[arena][0]
			if arena==PREMIER:
				team.arena.capacity=5200
				team.arena.attendance=4600
		var starters=roster.slice(0,size_)
		if size_==6:team["libero"]=roster[6]
		team["reserves"]=roster.slice(size_+int(size_==6))
		if split():team["follow_role"]=positions[side]
		if controller==side:
			var index:int=positions[side]
			if index==6:
				team["reserve_middle"]=starters.pop_back()
				starters.push_front(roster[6])
			else:starters.push_front(starters.pop_at(index))
		StorySession.register_match_club(team)
		StorySession.offline_roster.append_array(starters)
	launch_match.call()
