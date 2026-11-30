extends PanelContainer

var match_game: Node3D
var athlete := OptionButton.new()
var pass_area := OptionButton.new()
var route := OptionButton.new()
var summary := RichTextLabel.new()
var table := GridContainer.new()
var player_ids: Array[String]=[]
var lineup_count := 0
var revision := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	offset_left=-440
	offset_right=-16
	offset_top=74
	offset_bottom=-95
	add_theme_stylebox_override("panel",MenuPresentation.box(Color("101c29f5"),Color("61cfb6"),2))
	var column := VBoxContainer.new()
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text="Game plan"
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text="Close"
	close.pressed.connect(hide)
	header.add_child(close)
	column.add_child(athlete)
	athlete.item_selected.connect(func(_index: int): refresh())
	var filters := HBoxContainer.new()
	column.add_child(filters)
	filters.add_child(pass_area)
	filters.add_child(route)
	pass_area.add_item("All pass locations",0)
	route.add_item("All attacks",0)
	pass_area.item_selected.connect(func(_index: int): refresh())
	route.item_selected.connect(func(_index: int): refresh())
	summary.fit_content=true
	summary.scroll_active=false
	summary.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(summary)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	table.columns=6
	table.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("h_separation",10)
	scroll.add_child(table)
	hide()

func display(game: Node3D, selected := -1) -> void:
	match_game=game
	athlete.clear()
	athlete.add_item("Both teams · Game plan")
	player_ids.assign([""])
	for index in game.players.size():
		var actor: Node3D=game.players[index]
		var id: String=game.scouting_id(index)
		if id in player_ids: continue
		player_ids.append(id)
		athlete.add_item("%s · #%s %s"%[game.side_names[game.team(index)],actor.get_meta("school_jersey_number",index),actor.display_name])
	for side in game.middle_profiles.size():
		for identity in game.middle_profiles[side]:
			var profile: Dictionary=game.middle_profiles[side][identity]
			var id: String=game.scouting_profile_id(side,profile.name,profile.get("jersey_number",90+identity))
			if id in player_ids: continue
			player_ids.append(id)
			athlete.add_item("%s · #%d %s"%[game.side_names[side],profile.get("jersey_number",90+identity),profile.name])
	lineup_count=player_ids.size()
	for id: String in game.scouting.players:
		if id in player_ids or id.begins_with("career:"): continue
		player_ids.append(id)
		athlete.add_item(id)
	while pass_area.item_count>1: pass_area.remove_item(1)
	while route.item_count>1: route.remove_item(1)
	for caption: String in game.Scouting.PASS_LABELS: pass_area.add_item(caption)
	for caption: String in game.Scouting.ROUTES: route.add_item(caption)
	pass_area.select(0)
	route.select(0)
	athlete.select(0 if selected<0 else maxi(0,player_ids.find(game.scouting_id(selected))))
	refresh()
	show()
	athlete.grab_focus()

func _process(_delta: float) -> void:
	if visible and is_instance_valid(match_game) and revision!=match_game.scouting.revision: refresh()

func refresh() -> void:
	if not is_instance_valid(match_game): return
	revision=match_game.scouting.revision
	for label in table.get_children():
		table.remove_child(label)
		label.queue_free()
	var show_chart := athlete.selected>0
	summary.fit_content=show_chart
	summary.scroll_active=not show_chart
	summary.size_flags_vertical=Control.SIZE_FILL if show_chart else Control.SIZE_EXPAND_FILL
	table.get_parent().visible=show_chart
	pass_area.get_parent().visible=show_chart
	table.visible=show_chart
	if not show_chart:
		var notes := PackedStringArray(["Base coverage","The pin takes the hitter, the middle closes, and the back row covers its assigned lanes."])
		for index in range(1,lineup_count):
			var read := plan_entry(player_ids[index])
			if not read.is_empty(): notes.append(athlete.get_item_text(index)+"\n"+read)
		if notes.size()==2: notes.append("No established attack tendencies.")
		summary.text="\n\n".join(notes)
		return
	var records: Dictionary=match_game.scouting.rows(player_ids[athlete.selected])
	var count := 0
	var totals := []
	for zone in range(10): totals.append([0,0,0,0,0])
	for key: Vector3i in records:
		if pass_area.selected>0 and key.x!=pass_area.selected-1: continue
		if route.selected>0 and key.y!=route.selected-1: continue
		for result in 5:
			totals[key.z][result]+=int(records[key][result])
			count+=int(records[key][result])
	summary.text="%d swings · %s"%[count,"Practice history" if match_game.external_point_reset else "Match history"]
	for caption in ["Target","Kills","Wipes","Block","Error","In play"]: add_cell(str(caption))
	for zone in [1,2,3,4,5,6,7,8,9,0]:
		var label: String = "Out / Net" if zone==0 else ("Zone %d"%zone if zone<7 else ["Mid right","Mid six","Mid left"][zone-7])
		add_cell(label)
		for result in totals[zone]: add_cell(str(result))

func plan_entry(id: String) -> String:
	var strongest := 0.
	var description := ""
	var checked := {}
	for key: Vector3i in match_game.scouting.rows(id):
		var context := Vector2i(key.x,key.y)
		if checked.has(context): continue
		checked[context]=true
		var read: Vector3=match_game.scouting.read(id,key.x,key.y)
		if read.y<=strongest: continue
		strongest=read.y
		var zone: int=match_game.Scouting.landing_zone(Vector3(read.x,.15,read.z))
		description="%s · %s → %s"%[match_game.Scouting.PASS_LABELS[key.x],match_game.Scouting.ROUTES[key.y], "zone %d"%zone if zone<=6 else "midcourt"]
	var serve: Vector3=match_game.scouting.serve_read(id)
	if serve.y>=.24:
		var zone: int=match_game.Scouting.landing_zone(Vector3(serve.x,.145,serve.z))
		if zone>0:
			if not description.is_empty(): description+="\n"
			description+="Serve receive → %s"%("zone %d"%zone if zone<=6 else "midcourt")
	return description

func add_cell(caption: String) -> void:
	var label := Label.new()
	label.text=caption
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	table.add_child(label)
