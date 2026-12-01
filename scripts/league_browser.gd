extends VBoxContainer

const World = preload("res://scripts/volleyball_world.gd")
const Profile = preload("res://scripts/player_profile.gd")
var database: RefCounted
var format := 0
var league_id := ""
var club_ids: Array[String] = ["",""]
var managing := false
var remember_selection := false
const CLUB_POINT_TARGETS := [7,11,15,21,25]
const CLUB_SET_FORMATS := [3,5]
var points_per_set := 11
var best_of := 3
var launch_match: Callable

func configure(admin:bool,launch:Callable,back:Callable,source:RefCounted=null) -> void:
	database=source if source else World.new()
	managing=admin
	launch_match=launch
	remember_selection=not managing and source==null
	if remember_selection:
		var recent:Dictionary=StorySession.match_preference("club_quick_play",{})
		format=clampi(recent.get("format",0),0,World.FORMATS.size()-1)
		league_id=recent.get("league","")
		points_per_set=int(recent.get("points",11))
		best_of=int(recent.get("best_of",3))
		if not points_per_set in CLUB_POINT_TARGETS: points_per_set=11
		if not best_of in CLUB_SET_FORMATS: best_of=3
		var previous:Array=recent.get("clubs",[])
		if previous.size()==2: club_ids.assign(previous)
	var bar:=HBoxContainer.new()
	add_child(bar)
	var formats:=OptionButton.new()
	bar.add_child(formats)
	for title in World.FORMATS: formats.add_item(title)
	formats.select(format)
	formats.item_selected.connect(func(index:int):
		format=index
		league_id=""
		update_leagues())
	bar.add_child(leagues)
	leagues.item_selected.connect(func(index:int):
		league_id=leagues.get_item_metadata(index)
		update_teams())
	button(bar,"Back",back)
	add_child(body)
	add_child(feedback)
	update_leagues()
	formats.grab_focus()

var leagues := OptionButton.new()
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
	leagues.clear()
	for id in database.leagues:
		if database.leagues[id].format!=format: continue
		leagues.add_item(database.leagues[id].name)
		leagues.set_item_metadata(leagues.item_count-1,id)
		if id==league_id: leagues.select(leagues.item_count-1)
	if leagues.selected>=0: league_id=leagues.get_item_metadata(leagues.selected)
	update_teams()

func update_teams() -> void:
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
	var clubs:=HBoxContainer.new()
	body.add_child(clubs)
	for side in 2:
		var column:=VBoxContainer.new()
		column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		clubs.add_child(column)
		MenuPresentation.section_label(column,"Home" if side==0 else "Away")
		club_picker(column,ids,side)
		var team:Dictionary=database.teams[club_ids[side]]
		label(column,team.arena.name+"  ·  "+str(mini(team.arena.capacity,preload("res://scripts/match_venue.gd").CLUB_SEATS))+" seats")
		label(column,"Coach "+team.staff["Head coach"].name)
		label(column," · ".join(database.profiles(club_ids[side]).map(func(p): return p.name)))
	var rules:=HBoxContainer.new()
	body.add_child(rules)
	var points:=OptionButton.new()
	rules.add_child(points)
	for target in CLUB_POINT_TARGETS: points.add_item("%d points per set"%target)
	points.select(CLUB_POINT_TARGETS.find(points_per_set))
	points.item_selected.connect(func(i:int): points_per_set=CLUB_POINT_TARGETS[i])
	var series:=OptionButton.new()
	rules.add_child(series)
	for count in CLUB_SET_FORMATS: series.add_item("Best of %d"%count)
	series.select(CLUB_SET_FORMATS.find(best_of))
	series.item_selected.connect(func(i:int): best_of=CLUB_SET_FORMATS[i])
	var controls:=HBoxContainer.new()
	body.add_child(controls)
	var controller:=OptionButton.new()
	controls.add_child(controller)
	for title in ["Play home","Watch CPU vs CPU","Play away"]: controller.add_item(title)
	var start:=button(controls,"Start match",func(): start_club_match([0,-1,1][controller.selected]))
	start.disabled=club_ids[0]==club_ids[1]
	if start.disabled: label(body,"Pick a different away team.")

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
	var add_league:=HBoxContainer.new()
	body.add_child(add_league)
	var new_league:=field(add_league,"League name")
	button(add_league,"Create league",func():
		var id:String=database.create_league(new_league.text,format)
		if not id.is_empty():
			league_id=id
			commit_changes()
			update_leagues())
	var add_club:=HBoxContainer.new()
	body.add_child(add_club)
	var new_club:=field(add_club,"Team name")
	button(add_club,"Create team",func():
		var id:String=database.create_team(league_id,new_club.text)
		if not id.is_empty():
			club_ids[0]=id
			commit_changes()
			update_teams())
	if ids.is_empty(): return
	if club_ids[0] not in ids: club_ids[0]=ids[0]
	club_picker(body,ids,0)
	var team:Dictionary=database.teams[club_ids[0]]
	var tabs:=TabContainer.new()
	tabs.custom_minimum_size.y=275
	body.add_child(tabs)
	var roster:=VBoxContainer.new()
	roster.name="Roster"
	tabs.add_child(roster)
	var members:=OptionButton.new()
	roster.add_child(members)
	for id in team.roster: members.add_item(database.athletes[id].profile.name)
	var details:=label(roster,"")
	var show_player:=func(index:int):
		var member:Dictionary=database.athletes[team.roster[index]]
		var agent:Dictionary=World.AGENTS[member.agent]
		var sponsor:Dictionary=World.BRANDS.get(member.sponsor,{})
		details.text="%s  ·  %d years  ·  $%d / year\n%s  ·  %d%% commission  ·  %d negotiation\n%s"%[
			member.profile.position,member.contract.years,member.contract.annual,agent.name,roundi(agent.commission*100),agent.negotiation,
			"Open sponsorship" if sponsor.is_empty() else "%s  ·  $%d / year  ·  %s"%[sponsor.name,sponsor.annual,sponsor.gear]]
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
	label(club,"Merchandise sold  %d   /   Revenue  $%d"%[int(team.get("merch_units",0)),int(team.get("merch_revenue",0))])
	label(club,"%s  ·  %d seats\n%s  ·  Grade %d\n%d fans  ·  $%d market value  ·  $%d / $%d player payroll"%[
		team.arena.name,team.arena.capacity,team.training_gym,team.training_grade,team.fans,team.market_value,database.payroll(club_ids[0]),team.payroll_budget])
	var staff:=OptionButton.new()
	club.add_child(staff)
	for role in World.STAFF: staff.add_item(role)
	var staff_details:=label(club,"")
	var staff_name:=field(club,"Staff name")
	var show_staff:=func(index:int):
		var member:Dictionary=team.staff[World.STAFF[index]]
		staff_details.text="$%d / year  ·  %d years  ·  %d skill"%[member.annual_pay,member.term_years,member.skill]
		staff_name.text=member.name
	staff.item_selected.connect(show_staff)
	show_staff.call(0)
	button(club,"Assign staff",func():
		if staff_name.text.strip_edges().is_empty(): return
		team.staff[World.STAFF[staff.selected]].name=staff_name.text.strip_edges().left(32)
		commit_changes())
	if format==0:
		MenuPresentation.section_label(club,"Serve-receive playbook")
		var calls:=HBoxContainer.new()
		club.add_child(calls)
		var rotation:=OptionButton.new()
		var route:=OptionButton.new()
		calls.add_child(rotation)
		calls.add_child(route)
		for i in 6: rotation.add_item("Setter in %d"%(i+1))
		for play in preload("res://scripts/pre_serve_calls.gd").ROUTES: route.add_item(play)
		route.select(int(team.rotation_calls[0]))
		rotation.item_selected.connect(func(i:int): route.select(int(team.rotation_calls[i])))
		route.item_selected.connect(func(i:int):
			team.rotation_calls[rotation.selected]=i
			commit_changes())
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
	for brand in World.BRANDS.values():
		brands.add_item("%s  ·  $%d  ·  %s"%[brand.name,brand.annual,brand.gear])
	var offer:=label(deal,"")
	var price:=func(_index:int):
		var agent_id:String=World.AGENTS.keys()[agents.selected]
		var salary:int=database.quote_salary(profile,agent_id)
		offer.text="$%d / year gross  ·  $%d after agent commission"%[salary,roundi(salary*(1.-World.AGENTS[agent_id].commission))]
	agents.item_selected.connect(price)
	price.call(0)
	button(deal,"Sign created player",func():
		var sponsor:String="" if brands.selected==0 else World.BRANDS.keys()[brands.selected-1]
		var error:String=database.sign_created_player(club_ids[0],profile,World.AGENTS.keys()[agents.selected],sponsor)
		if error.is_empty():
			commit_changes()
			update_teams()
		else: feedback.text=error)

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
	if club_ids[0]==club_ids[1]: return
	var size_:int=World.SIZES[format]
	if remember_selection: StorySession.save_match_preference("club_quick_play",{"format":format,"league":league_id,"clubs":club_ids.duplicate(),"points":points_per_set,"best_of":best_of})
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
		StorySession.offline_clubs.append(team)
		StorySession.kit_colors[side]=team.kit
		for player in roster.slice(0,size_): StorySession.offline_roster.append(player)
		if size_==6: team["libero"]=roster[6]
		team["reserves"]=roster.slice(size_+int(size_==6))
	launch_match.call()
