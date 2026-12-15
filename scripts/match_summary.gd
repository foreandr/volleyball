extends Control

signal action_requested(action: String)
signal clips_requested(clips: Array)

const Stats := preload("res://scripts/career_season.gd")
const COLUMNS := [["K","Kills","kills"],["B","Point blocks","blocks"],["A","Aces","aces"],
	["AST","Assists","assists"],["DIG","Digs","digs"],["ERR","Errors","errors"],["GRADE","Teammate grade","grade"]]
var report
var teams: Array
var body := VBoxContainer.new()
var tab_strip := HBoxContainer.new()
var save_progress := ProgressBar.new()
var save_status := Label.new()
var actions := HBoxContainer.new()
var continue_button: Button
var dismiss_vp: Button
var selected_set := -1
var selected_player := ""
var presented_mvp:=false
var portraits:Dictionary={}
var court: CourtChart
var court_title: Label
var tally_scroll:ScrollContainer
var manual_scroll:=false
var tally_active:=false
var finish_tally:=false
var menu_hints:HBoxContainer

func build(data, names: Array, sets_won: Vector2i, achievements:Array=[]) -> void:
	report=data
	teams=names
	selected_player=report.mvp()
	var layout:=summary_layout()
	var title := label(layout,"FINAL  /  MATCH SUMMARY",16)
	title.add_theme_color_override("font_color",Color("93eadd"))
	var scores:=HBoxContainer.new()
	scores.add_theme_constant_override("separation",16)
	layout.add_child(scores)
	for side in 2:
		var club:Dictionary={"name":teams[side]}
		for record in StorySession.offline_clubs:
			if record.name==teams[side]: club=record
		var plate:=PanelContainer.new()
		plate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		plate.add_theme_stylebox_override("panel",MenuPresentation.box(Color("1b3545"),club.get("kit",Color("79cdbf")),4))
		scores.add_child(plate)
		var line:=HBoxContainer.new()
		line.add_theme_constant_override("separation",12)
		plate.add_child(line)
		line.add_child(preload("res://scripts/editor_art.gd").logo(club,42.))
		var team_name:=label(line,teams[side],24)
		team_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		label(line,str(sets_won[side]),34)
	layout.add_child(tab_strip)
	add_button(tab_strip,"Match",show_stats.bind(-1))
	for i in report.sets.size(): add_button(tab_strip,"Set %d"%[i+1],show_stats.bind(i))
	add_button(tab_strip,"Highlights",show_highlights,"replay")
	if not achievements.is_empty():
		var bonus:=0
		for item:Dictionary in achievements: bonus+=int(item.vp)
		add_button(tab_strip,"Achievements (%d)"%achievements.size(),show_achievements.bind(achievements,bonus))
	layout.add_child(body)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var footer := HBoxContainer.new()
	layout.add_child(footer)
	footer.add_child(actions)
	continue_button=add_button(actions,"Continue",action_requested.emit.bind("continue"),"play")
	add_button(actions,"Restart",action_requested.emit.bind("restart"),"restart")
	add_button(actions,"Main menu",action_requested.emit.bind("menu"),"exit")
	var spacer := Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	footer.add_child(save_status)
	footer.add_child(save_progress)
	save_progress.custom_minimum_size=Vector2(116,8)
	save_progress.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	save_progress.show_percentage=false
	save_progress.indeterminate=true
	save_progress.hide()
	show_stats(-1)

func summary_layout() -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color=Color("091420")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left=52
	panel.offset_right=-52
	panel.offset_top=64
	panel.offset_bottom=-55
	panel.add_theme_stylebox_override("panel",MenuPresentation.box(Color("10212ff5"),Color("71d4c5"),3))
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation",10)
	panel.add_child(layout)
	menu_hints=MenuPresentation.menu_footer(self)
	return layout

func reveal_drill(score:Dictionary) -> void:
	var layout:=summary_layout()
	for unused in [actions,save_progress,tab_strip]:
		add_child(unused)
		unused.hide()
	label(layout,"FINAL  /  PRACTICE",16).modulate=Color("93eadd")
	var grade_card:=PanelContainer.new()
	grade_card.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	grade_card.custom_minimum_size.x=250
	grade_card.add_theme_stylebox_override("panel",MenuPresentation.box(Color("1c3541"),Color("ffc970"),4))
	layout.add_child(grade_card)
	var stack:=VBoxContainer.new()
	grade_card.add_child(stack)
	var caption:=label(stack,"FINAL PRACTICE GRADE",17)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(MenuPresentation.grade_badge(score.grade,108))
	grade_card.modulate.a=0.
	await get_tree().process_frame
	grade_card.pivot_offset=grade_card.size*.5
	grade_card.scale=Vector2.ONE*.70
	var reveal:=grade_card.create_tween().set_parallel(true)
	reveal.tween_property(grade_card,"modulate:a",1.,.14)
	reveal.tween_property(grade_card,"scale",Vector2.ONE,.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await reveal.finished
	if score.get("drill","hitting_lesson")!="hitting_lesson":
		label(layout,"%s   ·   %d/%d successful   ·   %d VP possible"%[CareerSession.TRAINING_NAMES[score.drill],score.hits,score.attempts,score.possible_vp],21)
	else:
		label(layout,"%d/%d targets   ·   %d precision drives   ·   %d  possible"%[score.hits,score.attempts,score.special,score.possible_vp],21)
	layout.add_child(body)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	layout.add_child(save_status)
	var base:=roundi(15.*int(score.hits)/int(score.attempts))
	var rows:=[{"label":"Target hits · %d/%d"%[score.hits,score.attempts],"change":base}]
	await reveal_vp({"rows":rows,"total":base},score.vp,"continue")

func show_stats(set_index: int) -> void:
	selected_set=set_index
	clear_body()
	var match_total := set_index<0
	var set_: Dictionary={} if match_total else report.sets[set_index]
	var timeouts: Vector2i=report.timeouts() if match_total else set_.timeouts
	var subhead := HBoxContainer.new()
	body.add_child(subhead)
	var headline := ""
	if match_total:
		headline="Match results"
	else:
		headline="Set %d  ·  %d – %d"%[set_index+1,set_.score.x,set_.score.y]
	var heading := label(subhead,headline,21)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(subhead,"Timeouts  %d – %d"%[timeouts.x,timeouts.y],16)
	if match_total:
		var set_scores := HBoxContainer.new()
		set_scores.add_theme_constant_override("separation",18)
		body.add_child(set_scores)
		for i in report.sets.size():
			var points: Vector2i=report.sets[i].score
			label(set_scores,"Set %d   %d–%d"%[i+1,points.x,points.y],16)
	var stats_panel := HBoxContainer.new()
	stats_panel.add_theme_constant_override("separation",20)
	stats_panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(stats_panel)
	var table:=VBoxContainer.new()
	table.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stats_panel.add_child(table)
	var header := HBoxContainer.new()
	table.add_child(header)
	var athlete := label(header,"Athlete",16)
	athlete.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for column in COLUMNS:
		var item := number_label(header,column[0])
		item.tooltip_text=column[1]
	var list:=scroll_column(table)
	for side in 2:
		var team := label(list,str(teams[side]),17)
		team.add_theme_color_override("font_color",Color("93eadd"))
		for id: String in report.players:
			var player: Dictionary=report.players[id]
			if player.side!=side or (not match_total and not set_.stats.has(id)): continue
			var stats: Dictionary=player.stats if match_total else set_.stats[id]
			var row := HBoxContainer.new()
			list.add_child(row)
			var name_button := add_button(row,"#%d  %s"%[player.number,player.name],pick_player.bind(id))
			name_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
			name_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			name_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			var grade := Stats.grade_letter(Stats.teammate_grade(stats)*100.)
			for column in COLUMNS:
				if column[2]=="grade":
					var cell:=CenterContainer.new()
					cell.custom_minimum_size.x=54
					row.add_child(cell)
					cell.add_child(MenuPresentation.grade_badge(grade,28))
					continue
				var value := number_label(row,str(stats.get(column[2],0)))
				value.tooltip_text=column[1]
	var chart_panel := VBoxContainer.new()
	chart_panel.custom_minimum_size.x=230
	stats_panel.add_child(chart_panel)
	if match_total and not report.mvp().is_empty(): add_mvp_card(chart_panel)
	court_title=label(chart_panel,"Scoring locations",19)
	court_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	court=CourtChart.new()
	court.custom_minimum_size=Vector2(210,182)
	chart_panel.add_child(court)
	var key := HBoxContainer.new()
	chart_panel.add_child(key)
	for kind: String in CourtChart.Ink:
		var item := label(key,"● "+kind,15)
		item.modulate=CourtChart.Ink[kind]
	if selected_player.is_empty() and not report.players.is_empty(): selected_player=report.players.keys()[0]
	pick_player(selected_player)

func add_mvp_card(parent:Control) -> void:
	var winner:Dictionary=report.players[report.mvp()]
	var card:=PanelContainer.new()
	card.add_theme_stylebox_override("panel",MenuPresentation.box(Color("293038"),Color("ffc570"),4))
	parent.add_child(card)
	var stack:=VBoxContainer.new()
	card.add_child(stack)
	var caption:=label(stack,"MATCH MVP",16)
	caption.modulate=Color("ffcb70")
	var reveal:=MarginContainer.new()
	stack.add_child(reveal)
	var profile:=HBoxContainer.new()
	reveal.add_child(profile)
	var face:=TextureRect.new()
	face.custom_minimum_size=Vector2(52,62)
	face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var portrait:Dictionary=portraits.get(report.mvp(),{})
	if not portrait.is_empty():
		var club:Dictionary=portrait.get("club",{})
		if club.is_empty(): club={"kit":portrait.get("kit",Color("287fda"))}
		face.texture=SchoolHeadshots.request_club(portrait.profile,club)
		profile.add_child(face)
	else: face.free()
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	profile.add_child(info)
	var name_label:=label(info,winner.name,19)
	name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label(info,"#%d · %s"%[winner.number,teams[winner.side]],14).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label(info,"2×  ",18).modulate=Color("ffcb70")
	if presented_mvp: return
	presented_mvp=true
	var intro:=label(reveal,"And the winner is…",19)
	intro.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	profile.modulate.a=0.
	var tween:=card.create_tween()
	tween.tween_interval(.85)
	tween.tween_property(intro,"modulate:a",0.,.3)
	tween.tween_property(profile,"modulate:a",1.,.85)

func pick_player(id: String) -> void:
	selected_player=id
	var player: Dictionary=report.players.get(id,{})
	if player.is_empty(): return
	court_title.text="Scoring locations" if selected_set<0 and id==report.mvp() else str(player.name)
	var set_: Dictionary={} if selected_set<0 else report.sets[selected_set]
	var points: Array=player.landings if selected_set<0 else set_.landings.get(id,[])
	court.load_points(points)
	court.tooltip_text="Scoring locations on the opposing court"

func show_achievements(achievements:Array,bonus:int) -> void:
	selected_set=-3
	clear_body()
	var heading:=HBoxContainer.new()
	body.add_child(heading)
	label(heading,"New achievements",24)
	MenuPresentation.vp_amount(heading,"+%d"%bonus,24)
	var list:=scroll_column(body)
	for item:Dictionary in achievements:
		var row:=HBoxContainer.new()
		list.add_child(row)
		label(row,Stats.achievement_title(item),19).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		MenuPresentation.vp_amount(row,"+%d"%int(item.vp),19)

func show_highlights() -> void:
	selected_set=-2
	clear_body()
	var clips: Array=report.highlights.duplicate()
	clips.sort_custom(func(a,b): return a.time<b.time)
	if clips.is_empty():
		label(body,"No highlights recorded",20)
		return
	var playlist := scroll_column(body)
	var header := HBoxContainer.new()
	playlist.add_child(header)
	add_button(header,"Play all",clips_requested.emit.bind(clips),"play")
	for entry: Dictionary in clips:
		var clip := add_button(playlist,"%s  ·  %s  ·  Set %d"%[entry.title,entry.athlete,entry.set],
			clips_requested.emit.bind([entry]),"play")
		clip.alignment=HORIZONTAL_ALIGNMENT_LEFT

func saving(active: bool, message: String) -> void:
	save_status.text=message
	save_progress.visible=active
	for button: Button in actions.get_children(): button.disabled=active
	for button: Button in tab_strip.get_children(): button.disabled=active
	body.mouse_filter=Control.MOUSE_FILTER_IGNORE if active else Control.MOUSE_FILTER_PASS
	if not active: continue_button.grab_focus()

func reveal_vp(breakdown: Dictionary, earned: int, action: String, fans := 0) -> void:
	tally_active=true
	finish_tally=false
	MenuPresentation.menu_actions(menu_hints,"Finish tally","Finish tally")
	clear_body()
	save_progress.hide()
	save_status.text="Career saved"
	actions.hide()
	var rail := HBoxContainer.new()
	rail.alignment=BoxContainer.ALIGNMENT_CENTER
	rail.add_theme_constant_override("separation",28)
	rail.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(rail)
	var list := scroll_column(rail)
	var scroll := list.get_parent() as ScrollContainer
	tally_scroll=scroll
	manual_scroll=false
	add_scroll_hint()
	scroll.custom_minimum_size.x=570
	scroll.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	var total_card := VBoxContainer.new()
	total_card.custom_minimum_size.x=204
	total_card.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	rail.add_child(total_card)
	label(total_card,"Points earned",26)
	var wallet: Label=MenuPresentation.wallet(total_card,0)
	if fans>0:
		var gained := label(total_card,"+%d fans"%fans,22)
		gained.modulate=Color("91e4b9")
	var rows: Array=breakdown.rows.duplicate()
	if earned!=int(breakdown.total):
		rows.append({"label":"Other rewards","change":earned-int(breakdown.total)})
	var total := 0
	for item: Dictionary in rows:
		var strip := PanelContainer.new()
		strip.add_theme_stylebox_override("panel",MenuPresentation.box(Color("172d3d"),Color("375467"),2))
		list.add_child(strip)
		var entry := HBoxContainer.new()
		strip.add_child(entry)
		var title := label(entry,item.label,20)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var change: int=item.change
		var amount := MenuPresentation.vp_amount(entry,"%+d"%change,20)
		amount.modulate=Color("91e4b9") if change>=0 else Color("ffa095")
		var age := 0.
		while age<.55 and not finish_tally:
			await get_tree().process_frame
			if age==0. and not manual_scroll: scroll.ensure_control_visible(entry)
			age+=get_process_delta_time()*(5. if Input.is_action_pressed("ui_accept") else 1.)
			wallet.text=str(total+roundi(change*smoothstep(0.,.55,age)))
		total+=change
		wallet.text=str(total)
	dismiss_vp=add_button(body,"Main menu" if action=="menu" else "Continue",Callable(),"play")
	dismiss_vp.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	dismiss_vp.disabled=true
	while Input.is_action_pressed("ui_accept"): await get_tree().process_frame
	tally_active=false
	MenuPresentation.menu_actions(menu_hints,"Continue","Return")
	add_scroll_hint()
	dismiss_vp.disabled=false
	dismiss_vp.grab_focus()
	await dismiss_vp.pressed

func add_scroll_hint() -> void:
	var hint:=HBoxContainer.new()
	menu_hints.add_child(hint)
	preload("res://scripts/xbox_controls.gd").prompts(hint,[["RS","Scroll"]])

func _process(delta:float) -> void:
	if not is_instance_valid(tally_scroll) or not is_visible_in_tree(): return
	for device in Input.get_connected_joypads():
		var axis:=Input.get_joy_axis(device,JOY_AXIS_RIGHT_Y)
		if absf(axis)>.2:
			scroll_tally(signf(axis)*remap(absf(axis),.2,1.,90.,660.)*delta)
			return

func scroll_tally(amount:float) -> void:
	manual_scroll=true
	var bar:=tally_scroll.get_v_scroll_bar()
	bar.value+=amount

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree(): return
	if is_instance_valid(tally_scroll) and event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		if event.pressed: scroll_tally(-40. if event.button_index==JOY_BUTTON_DPAD_UP else 40.)
		get_viewport().set_input_as_handled()
		return
	if tally_active and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		finish_tally=true
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("ui_cancel"): return
	get_viewport().set_input_as_handled()
	if is_instance_valid(dismiss_vp) and not dismiss_vp.disabled:
		dismiss_vp.pressed.emit()
	elif actions.is_visible_in_tree() and not continue_button.disabled:
		if selected_set!=-1:
			show_stats(-1)
			continue_button.grab_focus()
		else: action_requested.emit("continue")

func clear_body() -> void:
	tally_scroll=null
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()

func number_label(parent: Container, text: String) -> Label:
	var value := label(parent,text,16)
	value.custom_minimum_size.x=54
	value.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	value.mouse_filter=Control.MOUSE_FILTER_PASS
	return value

func label(parent: Container, text: String, font_size: int) -> Label:
	var item := Label.new()
	item.text=text
	item.add_theme_font_size_override("font_size",font_size)
	parent.add_child(item)
	return item

func add_button(parent: Container, text: String, callback: Callable, icon := "") -> Button:
	var button := Button.new()
	button.text=text
	button.custom_minimum_size.y=34
	if not icon.is_empty(): MenuPresentation.ActionIcons.apply(button,icon)
	if callback.is_valid(): button.pressed.connect(callback)
	parent.add_child(button)
	return button

func scroll_column(parent: Container) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	parent.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	return content

class CourtChart extends Control:
	const Ink := {"Kill":Color("ffbf69"),"Ace":Color("96efc3"),"Block":Color("9cc8ff")}
	var locations: Array

	func load_points(points: Array) -> void:
		locations=points
		queue_redraw()

	func _draw() -> void:
		var area := Rect2(Vector2(8,12),size-Vector2(16,24))
		draw_rect(area,Color("183d48"))
		draw_rect(area,Color("8ab4b9"),false,1.5)
		draw_line(area.position,Vector2(area.end.x,area.position.y),Color.WHITE,3.)
		var attack_line := area.position.y+area.size.y/3.
		draw_line(Vector2(area.position.x,attack_line),Vector2(area.end.x,attack_line),Color("63919b"),1.)
		for mark: Dictionary in locations:
			var at := area.position+area.size*Vector2(mark.point)
			draw_circle(at,4.,Ink[mark.kind])
