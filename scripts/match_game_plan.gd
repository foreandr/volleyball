extends PanelContainer

var match_game: Node3D
var athlete := OptionButton.new()
var pass_area := OptionButton.new()
var route := OptionButton.new()
var defending := OptionButton.new()
var rotation_picker := OptionButton.new()
var counts_toggle := CheckButton.new()
var diagram := preload("res://scripts/match_plan_court.gd").new()
var summary := RichTextLabel.new()
var table := GridContainer.new()
var player_ids: Array[String]=[]
var player_sides: Array[int]=[]
var rotations: Array[int]=[]
var reviewing := false
var shown_coverage := {}
var revision := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	offset_left=-510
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
	athlete.item_selected.connect(func(_index: int): select_athlete())
	var sides := HBoxContainer.new()
	column.add_child(sides)
	sides.add_child(defending)
	sides.add_child(rotation_picker)
	rotation_picker.add_item("Live rotation",7)
	rotation_picker.add_item("All rotation totals",0)
	for rotation in range(1,7): rotation_picker.add_item("Setter in %d"%rotation,rotation)
	rotation_picker.item_selected.connect(func(_index: int): refresh())
	var filters := HBoxContainer.new()
	column.add_child(filters)
	filters.add_child(pass_area)
	filters.add_child(route)
	defending.item_selected.connect(func(_index: int): refresh())
	pass_area.add_item("All pass locations",0)
	route.add_item("All attacks",0)
	pass_area.item_selected.connect(func(_index: int): refresh())
	route.item_selected.connect(func(_index: int): refresh())
	summary.fit_content=true
	summary.scroll_active=false
	summary.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(summary)
	column.add_child(diagram)
	counts_toggle.text="Shot totals"
	column.add_child(counts_toggle)
	counts_toggle.toggled.connect(func(_on: bool): refresh())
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
	athlete.add_item("Opponent routes")
	player_ids.assign([""])
	player_sides.assign([-1])
	defending.clear()
	rotation_picker.select(0)
	for side in 2: defending.add_item("Defend "+str(game.side_names[side]))
	for index in game.players.size():
		var actor: Node3D=game.players[index]
		var id: String=game.scouting_id(index)
		if id in player_ids: continue
		player_ids.append(id)
		player_sides.append(game.team(index))
		athlete.add_item("%s · #%s %s"%[game.side_names[game.team(index)],actor.get_meta("school_jersey_number",index),actor.display_name])
	for side in game.middle_profiles.size():
		for identity in game.middle_profiles[side]:
			var profile: Dictionary=game.middle_profiles[side][identity]
			var id: String=profile.get("scouting_id","")
			if id.is_empty(): id=game.scouting_profile_id(side,profile.name,profile.get("jersey_number",90+identity))
			if id in player_ids: continue
			player_ids.append(id)
			player_sides.append(side)
			athlete.add_item("%s · #%d %s"%[game.side_names[side],profile.get("jersey_number",90+identity),profile.name])
	for id: String in game.scouting.players:
		if id in player_ids or id.begins_with("career:"): continue
		player_ids.append(id)
		player_sides.append(-1)
		athlete.add_item(id)
	while pass_area.item_count>1: pass_area.remove_item(1)
	while route.item_count>1: route.remove_item(1)
	for caption: String in game.Scouting.PASS_LABELS: pass_area.add_item(caption)
	for caption: String in game.Scouting.ROUTES: route.add_item(caption)
	pass_area.select(0)
	route.select(0)
	counts_toggle.set_pressed_no_signal(false)
	athlete.select(0 if selected<0 else maxi(0,player_ids.find(game.scouting_id(selected))))
	select_athlete()
	show()
	athlete.grab_focus()

func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(match_game): return
	if revision!=match_game.scouting.revision or rotations!=match_game.setter_zones or reviewing!=match_game.replay.active or shown_coverage!=recorded_coverage():
		refresh()

func recorded_coverage() -> Dictionary:
	if not match_game.replay.active or match_game.replay.frames.is_empty(): return {}
	return match_game.replay.frames[match_game.replay.index].get("scouting_coverage",{})

func select_athlete() -> void:
	var side := player_sides[athlete.selected]
	defending.disabled=side>=0
	if side>=0: defending.select(1-side)
	refresh()

func refresh() -> void:
	if not is_instance_valid(match_game): return
	revision=match_game.scouting.revision
	reviewing=match_game.replay.active
	shown_coverage=recorded_coverage()
	rotations.assign(match_game.setter_zones)
	for label in table.get_children():
		table.remove_child(label)
		label.queue_free()
	var show_chart := athlete.selected>0
	var side := maxi(0,defending.selected)
	var rotation_filter := rotation_picker.get_selected_id()
	if rotation_filter==7: rotation_filter=-1
	var rotation: int=rotation_filter if rotation_filter>0 else rotations[1-side]
	var recorded: bool = rotation_filter==-1 and shown_coverage.get("side",-1)==side and (
		athlete.selected==0 or player_ids[athlete.selected]==shown_coverage.get("hitter",""))
	if recorded: rotation=shown_coverage.rotation
	var statistics_rotation := 0 if rotation_filter==0 else rotation
	var rotation_label := "All rotations" if rotation_filter==0 else "Opponent setter in %d"%rotation
	diagram.display(match_game,side,player_ids[athlete.selected],pass_area.selected-1,route.selected-1,rotation if recorded else rotation_filter)
	if recorded:
		diagram.positions.assign(shown_coverage.positions)
		diagram.queue_redraw()
	if reviewing:
		rotation_label+=" · %s"%("Recorded coverage" if recorded else "Current scouting")
	var show_totals := show_chart and counts_toggle.button_pressed
	table.get_parent().visible=show_totals
	diagram.visible=not show_totals
	counts_toggle.visible=show_chart
	if not show_chart:
		summary.text="%s · %s"%[match_game.side_names[1-side],rotation_label]
		return
	var records: Dictionary=match_game.scouting.rows(player_ids[athlete.selected],statistics_rotation)
	var count := 0
	var totals := []
	for zone in range(10): totals.append([0,0,0,0,0])
	for key: Vector3i in records:
		if pass_area.selected>0 and key.x!=pass_area.selected-1: continue
		if route.selected>0 and key.y!=route.selected-1: continue
		for result in 5:
			totals[key.z][result]+=int(records[key][result])
			count+=int(records[key][result])
	summary.text="%d swings · %s · %s"%[count,"Practice history" if match_game.external_point_reset else "Match history",rotation_label]
	if not show_totals: return
	for caption in ["Target","Kills","Wipes","Block","Error","In play"]: add_cell(str(caption))
	for zone in [1,2,3,4,5,6,7,8,9,0]:
		var label: String = "Out / Net" if zone==0 else ("Zone %d"%zone if zone<7 else ["Mid right","Mid six","Mid left"][zone-7])
		add_cell(label)
		for result in totals[zone]: add_cell(str(result))

func add_cell(caption: String) -> void:
	var label := Label.new()
	label.text=caption
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	table.add_child(label)
