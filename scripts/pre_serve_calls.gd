extends PanelContainer

const Xbox = preload("res://scripts/xbox_controls.gd")
const ROUTES := ["Go 4","Quick 51","Gap 31","Pipe","Back 2"]
const TACTICS := ["Base","Take line","Take cross"]
const RouteCourt = preload("res://scripts/serve_routes_court.gd")
const ScoutCourt = preload("res://scripts/match_plan_court.gd")
const TossDiagram=preload("res://scripts/serve_toss_guide.gd").TossDiagram
var game:Node3D
var lower_card:Control
var remaining := 0.
var receiving := false
var scrimmage := false
var manual_call := false
var setter_only := false
var signal_side := 0
const SCRIMMAGE_FLASH := 2.1
const POST_SERVE_READ := 1.1
const HUD_BOTTOM_MARGIN := 24.
var post_serve_remaining := 0.
var selection := 0
var title := Label.new()
var count := Label.new()
var controls := HBoxContainer.new()
var prompts := HBoxContainer.new()
var diagram:Control
var column := VBoxContainer.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	resized.connect(func(): pivot_offset=size)
	offset_left=-352
	offset_right=-20
	offset_top=-HUD_BOTTOM_MARGIN-172.
	offset_bottom=-HUD_BOTTOM_MARGIN
	add_theme_stylebox_override("panel",MenuPresentation.box(Color("0c1b2cec"),Color("68d7bd"),3))
	add_child(column)
	var bar:=HBoxContainer.new()
	column.add_child(bar)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	bar.add_child(count)
	for label in [title,count]: label.add_theme_font_size_override("font_size",14)
	column.add_child(controls)
	column.add_child(prompts)
	hide()

func stack_above(card:Control) -> void:
	lower_card=card
	card.visibility_changed.connect(layout_call)
	card.item_rect_changed.connect(layout_call,CONNECT_DEFERRED)

func layout_call() -> void:
	if not is_instance_valid(game): return
	var serving:bool=game.service_team==0 and game.is_human(game.server_index())
	scale=Vector2.ONE*(.72 if serving else 1.)
	var bottom:=-(TossDiagram.EDGE+TossDiagram.CARD_SIZE.y*TossDiagram.CARD_SCALE+6.) if serving else -HUD_BOTTOM_MARGIN
	if is_instance_valid(lower_card) and lower_card.visible:
		bottom=minf(bottom,lower_card.offset_top-8.)
	offset_right=-TossDiagram.EDGE if serving else -20.
	offset_left=offset_right-332.
	offset_bottom=bottom
	offset_top=bottom-maxf(172.,get_combined_minimum_size().y)
	pivot_offset=size

var defense_seen:={}

func open_call(match_game:Node3D) -> void:
	game=match_game
	layout_call()
	manual_call=game.service_team==1 and game.manual!=null and game.manual.playbook_enabled()
	if manual_call:
		remaining=5.
		hide()
		return
	if setter_only:
		remaining=0.
		hide()
		return
	if scrimmage:
		remaining=SCRIMMAGE_FLASH
		post_serve_remaining=POST_SERVE_READ
		signal_side=1-game.service_team
		selection=game.club_default_call(signal_side)
		if selection<0: selection=game.announce_scrimmage_play()
		else:
			game.announced_service_side=signal_side
			game.call_service_play(selection,signal_side)
		receiving=signal_side==0
		count.hide()
		title.get_parent().visible=receiving
		var court := RouteCourt if receiving else ScoutCourt
		if not is_instance_valid(diagram) or diagram.get_script()!=court:
			if is_instance_valid(diagram):
				column.remove_child(diagram)
				diagram.queue_free()
			diagram=court.new()
			if not receiving: diagram.compact=true
			column.add_child(diagram)
		if receiving:
			title.text="Serve receive playbook  ·  S%d"%game.setter_zones[0]
			diagram.display(game,selection,0,true)
		else:
			title.text="Block defense  ·  %s S%d"%[game.side_names[signal_side],game.setter_zones[signal_side]]
			diagram.display_front_row(game,signal_side)
			var rotation:int=game.setter_zones[signal_side]
			if defense_seen.has(rotation):
				remaining=0.
				post_serve_remaining=0.
				hide()
				return
			defense_seen[rotation]=true
		modulate.a=0.
		show()
		return
	remaining=2.5 if game.spectator else 5.
	receiving=game.service_team==1
	title.visible=receiving
	selection=maxi(0,game.club_default_call(0)) if receiving else 0
	title.text=("%s offense"%game.side_names[0] if game.spectator else "Your serve receive") if receiving else "Block defense  ·  Setter in %d"%game.setter_zones[1]
	if is_instance_valid(diagram):
		column.remove_child(diagram)
		diagram.queue_free()
	if receiving:
		diagram=RouteCourt.new()
	else:
		diagram=ScoutCourt.new()
		diagram.compact=true
	column.add_child(diagram)
	for child in controls.get_children():
		controls.remove_child(child)
		child.queue_free()
	var entries:=ROUTES if receiving else TACTICS
	for i in entries.size():
		var button:=Button.new()
		button.text=entries[i]
		button.add_theme_font_size_override("font_size",13)
		button.focus_mode=Control.FOCUS_NONE
		button.toggle_mode=true
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		controls.add_child(button)
		button.pressed.connect(select.bind(i))
	if Xbox.keyboard_prompts():
		for child in prompts.get_children():
			prompts.remove_child(child)
			child.queue_free()
		var keys:=Label.new()
		keys.text="← / →  Select     Enter  Confirm"
		keys.add_theme_font_size_override("font_size",13)
		prompts.add_child(keys)
	else:
		Xbox.prompts(prompts,[[JOY_BUTTON_DPAD_LEFT,"Previous"],[JOY_BUTTON_DPAD_RIGHT,"Next"],["A","Confirm"]])
	controls.visible=not game.spectator
	prompts.visible=not game.spectator
	show()
	select(selection)

func select(choice:int) -> void:
	selection=posmod(choice,controls.get_child_count())
	for i in controls.get_child_count(): controls.get_child(i).set_pressed_no_signal(i==selection)
	if receiving:
		if not game.spectator: game.call_service_play(selection)
		diagram.display(game,selection)
	else:
		if not game.spectator: game.called_block_tactic=selection
		diagram.display_front_row(game,1)

func advance(delta:float) -> bool:
	remaining=maxf(0.,remaining-delta)
	if manual_call:
		if remaining>0.: game.pose_service_signal(game.manual.Playbook.Signs[game.manual.play_choice],0,delta)
		else: game.clear_service_signal(0)
		return remaining<=0.
	if scrimmage:
		modulate.a=smoothstep(0.,.20,SCRIMMAGE_FLASH-remaining)
		if remaining>0.: game.pose_service_signal(selection,signal_side,delta)
		else: game.clear_service_signal(signal_side)
		return remaining<=0.
	count.text="%.1f s"%remaining
	if receiving and not game.spectator:
		if remaining>0.: game.pose_service_signal(selection,0,delta)
		else: game.clear_service_signal(0)
	if remaining<=0.: hide()
	return not visible

func advance_after_serve(delta:float) -> void:
	post_serve_remaining=maxf(0.,post_serve_remaining-delta)
	modulate.a=smoothstep(0.,.32,post_serve_remaining)
	if post_serve_remaining<=0.: hide()

func _input(event:InputEvent) -> void:
	if handle_input(event): get_viewport().set_input_as_handled()

func handle_input(event:InputEvent) -> bool:
	if scrimmage or not visible: return false
	var previous:=event is InputEventKey and event.is_action_pressed("ui_left")
	var next:=event is InputEventKey and event.is_action_pressed("ui_right")
	var confirm:=event is InputEventKey and event.is_action_pressed("ui_accept")
	if event is InputEventJoypadButton and event.pressed:
		previous=previous or event.button_index==JOY_BUTTON_DPAD_LEFT
		next=next or event.button_index==JOY_BUTTON_DPAD_RIGHT
		confirm=confirm or event.button_index==Xbox.physical(JOY_BUTTON_A)
	if (previous or next) and not game.spectator:
		select(selection+(1 if next else -1))
	elif confirm:
		remaining=0.
	else:
		return false
	return true
