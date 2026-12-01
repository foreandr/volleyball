extends "res://scripts/offline_match.gd"

const ScenarioMatch=preload("res://scripts/block_scenario_match.gd")
var notes_path:="user://block_defense_positions.jsonl"
var defense:=OptionButton.new()
var offense:=OptionButton.new()
var quality:=OptionButton.new()
var settings:=VBoxContainer.new()
var actions:=HBoxContainer.new()
var run_button:=Button.new()
var reset_button:=Button.new()
var player_panel:=preload("res://scripts/scenario_player_panel.gd").new()
var roster_path:="user://block_defense_roster.cfg"
var options_button:=Button.new()
var resume_button:=Button.new()
var repeat_option:=CheckBox.new()
var selected_tempos:Dictionary={}
var preview_route := ""
var set_peaks := {}
var peak_row := HBoxContainer.new()
var peak_slider := HSlider.new()
var peak_auto := Button.new()
var set_preview := {}
var set_preview_age := 0.
var preview_path := MeshInstance3D.new()
var preview_ball := MeshInstance3D.new()
var preview_details := Label.new()
var result_label:=Label.new()
var decision_label:=Label.new()
var decision_toggle:=CheckButton.new()
var player_decision_toggle := CheckButton.new()
var inspected_player := -1
var decision_bubble := PanelContainer.new()
var decision_text := Label.new()
var spike_hand_toggle:=CheckButton.new()
var defense_hitbox_toggle := CheckButton.new()
var defense_hitbox_meshes: Array[MeshInstance3D] = []
var spike_hand_meshes: Array[MeshInstance3D] = []
const SpikeHand = preload("res://scripts/spike_palm_contact.gd")
var panel:=PanelContainer.new()
var replay_button:=Button.new()
var paused_replay_button := Button.new()
var replay_from_settings := false
var edit_button:=Button.new()
var note:=Label.new()
var running:=false
var editing:=false
var dragged:=-1
var drag_start:=Vector2.ZERO
var moved_player:=false
var originals:Array[Vector3]=[]
var setup:Dictionary={}
var session_before:Dictionary={}

func _ready() -> void:
	for key in ["offline_controller","offline_size","offline_away_size","career_scrimmage","offline_roster"]:
		session_before[key]=StorySession.get(key)
	StorySession.offline_controller=-1
	StorySession.offline_size=6
	StorySession.offline_away_size=6
	StorySession.career_scrimmage=false
	game.free()
	game=ScenarioMatch.new()
	game.external_point_reset=true
	game.lab_incidents=true
	game.roster.path=roster_path
	StorySession.offline_roster=game.roster.load_starters(CareerSession.profile())
	super._ready()
	game.instructions.load(game.rules_path)
	add_child(panel)
	panel.position=Vector2(18,112)
	panel.add_theme_stylebox_override("panel",MenuPresentation.box(Color("101c29ee"),Color("61cfb6"),2))
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	panel.add_child(column)
	var header:=HBoxContainer.new()
	column.add_child(header)
	var title:=Label.new()
	title.text="Block defense"
	title.add_theme_font_size_override("font_size",23)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(reset_button)
	reset_button.text="Reset"
	reset_button.tooltip_text="Restart this scenario from the serve"
	reset_button.pressed.connect(reset_scenario)
	reset_button.hide()
	column.add_child(settings)
	settings.add_theme_constant_override("separation",6)
	for zone in range(1,7):
		defense.add_item("Defense · S%d"%zone,zone)
		offense.add_item("Offense · S%d"%zone,zone)
	quality.add_item("In-system pass")
	quality.add_item("Out-of-system pass")
	var rotations:=HBoxContainer.new()
	settings.add_child(rotations)
	for control:OptionButton in [defense,offense]:
		control.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rotations.add_child(control)
	settings.add_child(quality)
	var saved:Dictionary=StorySession.game_options.get_value("block_defense","setup",{})
	defense.select(clampi(saved.get("defense",3),1,6)-1)
	offense.select(clampi(saved.get("offense",1),1,6)-1)
	quality.select(0 if saved.get("in_system",true) else 1)
	selected_tempos=restore_tempos(saved)
	set_peaks=ScenarioMatch.clean_set_peaks(saved.get("set_peaks",{}))
	var stored_attacks: Dictionary=saved.attacks if saved.get("attacks") is Dictionary else {}
	var previous_pipe: int=stored_attacks.get("pipe",1)
	var previous_peak: String=ScenarioMatch.set_peak_key("pipe",previous_pipe)
	if previous_pipe>=0 and previous_pipe!=1 and set_peaks.has(previous_peak) and not set_peaks.has("pipe/1"):
		set_peaks["pipe/1"]=set_peaks[previous_peak]
	MenuPresentation.section_label(settings,"Attack tempo   /   X = Off")
	var choices:=GridContainer.new()
	choices.columns=6
	choices.add_theme_constant_override("h_separation",5)
	choices.add_theme_constant_override("v_separation",5)
	settings.add_child(choices)
	for route:String in ScenarioMatch.ROUTES:
		var label:=Label.new()
		label.text=route_label(route)
		label.custom_minimum_size.x=87
		choices.add_child(label)
		var group:=ButtonGroup.new()
		for value:int in [0,1,2,3,-1]:
			var cell:=Button.new()
			cell.name=route+("_off" if value<0 else "_"+str(value))
			cell.text="X" if value<0 else str(value)
			cell.tooltip_text=label.text+(" off" if value<0 else " · Tempo %d"%value)
			cell.custom_minimum_size=Vector2(42,32)
			cell.toggle_mode=true
			cell.button_group=group
			cell.button_pressed=selected_tempos[route]==value
			if route=="pipe" and value>=0 and value!=1:
				cell.disabled=true
				cell.tooltip_text="Pipe uses tempo 1"
			var selected:=StyleBoxFlat.new()
			selected.bg_color=Color("32685f") if value>=0 else Color("774741")
			selected.set_corner_radius_all(4)
			cell.add_theme_stylebox_override("pressed",selected)
			cell.add_theme_stylebox_override("hover_pressed",selected)
			cell.pressed.connect(select_tempo.bind(route,value))
			choices.add_child(cell)
	settings.add_child(peak_row)
	peak_row.add_child(preview_details)
	preview_details.modulate=Color("8de8da")
	peak_slider.min_value=ScenarioMatch.MIN_SET_PEAK
	peak_slider.max_value=ScenarioMatch.MAX_SET_PEAK
	peak_slider.step=.05
	peak_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	peak_slider.custom_minimum_size.x=62
	peak_slider.tooltip_text="Change this route and tempo in the preview and in the rally."
	peak_slider.value_changed.connect(func(value:float):
		set_peaks[peak_key()]=value
		refresh_set_preview())
	peak_row.add_child(peak_slider)
	peak_auto.text="Auto"
	peak_auto.tooltip_text="Restore the automatic height for this route and tempo."
	peak_auto.pressed.connect(func():
		set_peaks.erase(peak_key())
		refresh_set_preview())
	peak_row.add_child(peak_auto)
	peak_row.hide()
	preview_details.tooltip_text="A clean reference set from 2½. Live sets adjust to the pass and hitter."
	preview_path.mesh=ImmediateMesh.new()
	preview_ball.mesh=game.ball.mesh
	preview_path.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preview_ball.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.frames[1].add_child(preview_path)
	game.frames[1].add_child(preview_ball)
	preview_path.hide()
	preview_ball.hide()
	offense.item_selected.connect(func(_index:int): refresh_set_preview())
	settings.add_child(repeat_option)
	repeat_option.text="Repeat scenario"
	repeat_option.button_pressed=saved.get("repeat",true)
	settings.add_child(run_button)
	run_button.text="Run scenario"
	run_button.pressed.connect(start_scenario)
	run_button.disabled=not has_enabled_route()
	settings.add_child(paused_replay_button)
	paused_replay_button.text = "Replay"
	paused_replay_button.hide()
	paused_replay_button.pressed.connect(toggle_match_replay)
	var highlights := Button.new()
	highlights.text="Saved highlights"
	settings.add_child(highlights)
	var picker := FileDialog.new()
	picker.title="Saved highlights"
	picker.access=FileDialog.ACCESS_USERDATA
	picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	picker.add_filter("*.vreplay","Editable match replay")
	add_child(picker)
	picker.file_selected.connect(open_highlight)
	highlights.pressed.connect(func() -> void:
		var directory: String = game.replay.saved_directory("Match")
		DirAccess.make_dir_recursive_absolute(directory)
		picker.current_dir=directory
		picker.popup_centered_ratio(.68))
	settings.add_child(resume_button)
	resume_button.text="Back to rally"
	resume_button.hide()
	resume_button.pressed.connect(resume_scenario)
	run_button.grab_focus()
	column.add_child(result_label)
	result_label.hide()
	column.add_child(actions)
	actions.hide()
	actions.add_child(options_button)
	options_button.text="Attack options"
	options_button.pressed.connect(show_settings.bind(true))
	actions.add_child(replay_button)
	replay_button.text="Replay"
	replay_button.disabled=true
	replay_button.pressed.connect(toggle_match_replay)
	actions.add_child(edit_button)
	edit_button.text="Pause & place · F2"
	edit_button.disabled=true
	edit_button.pressed.connect(toggle_edit)
	column.add_child(decision_toggle)
	decision_toggle.text="Show decisions"
	decision_toggle.button_pressed=StorySession.game_options.get_value("block_defense","show_decisions",true)
	decision_toggle.toggled.connect(func(on:bool):
		StorySession.game_options.set_value("block_defense","show_decisions",on)
		StorySession.save_options()
		decision_label.visible=on and running)
	column.add_child(spike_hand_toggle)
	spike_hand_toggle.text="Spike hand hitboxes"
	spike_hand_toggle.tooltip_text="Green palm · Gold fingertips · Blue wrist"
	spike_hand_toggle.button_pressed=StorySession.game_options.get_value("block_defense","spike_hand_hitboxes",false)
	spike_hand_toggle.toggled.connect(func(on:bool):
		StorySession.game_options.set_value("block_defense","spike_hand_hitboxes",on)
		StorySession.save_options()
		update_spike_hand_hitboxes())
	column.add_child(defense_hitbox_toggle)
	defense_hitbox_toggle.text="Defense hitboxes"
	defense_hitbox_toggle.button_pressed=StorySession.game_options.get_value("block_defense","defense_hitboxes",false)
	defense_hitbox_toggle.toggled.connect(func(on:bool):
		StorySession.game_options.set_value("block_defense","defense_hitboxes",on)
		StorySession.save_options()
		show_defense_hitboxes())
	column.add_child(player_decision_toggle)
	player_decision_toggle.text = "Player decisions"
	player_decision_toggle.button_pressed = StorySession.game_options.get_value("block_defense","player_decisions",true)
	player_decision_toggle.toggled.connect(func(on: bool):
		StorySession.game_options.set_value("block_defense","player_decisions",on)
		StorySession.save_options()
		update_player_decision())
	column.add_child(decision_label)
	decision_label.custom_minimum_size.x=300
	decision_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	decision_label.hide()
	column.add_child(note)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x=230
	note.hide()
	banner.hide()
	board.hide()
	status.hide()
	add_child(player_panel)
	add_child(decision_bubble)
	decision_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decision_bubble.z_index = 2
	decision_bubble.add_theme_stylebox_override("panel",MenuPresentation.box(Color("f8f3e8"),Color("355266"),2))
	decision_bubble.add_child(decision_text)
	decision_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decision_text.custom_minimum_size.x = 228
	decision_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	decision_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	decision_text.add_theme_color_override("font_color",Color("142836"))
	decision_bubble.hide()
	player_panel.changed.connect(change_player_stat)
	player_panel.chart_requested.connect(func(): open_game_plan(inspected_player))

static func route_label(route:String) -> String:
	return route.capitalize()+" side" if route in ["left","right"] else route.capitalize()

static func restore_tempos(saved:Dictionary) -> Dictionary:
	var choices:={"left":2,"middle":0,"pipe":1,"right":2}
	if saved.get("attacks") is Dictionary:
		for lane:String in choices:
			choices[lane]=clampi(int(saved.attacks.get(lane,-1)),-1,3)
	elif saved.has("role"):
		var lane:=ScenarioMatch.Formation.attack_route(int(saved.role),clampi(int(saved.get("offense",1)),1,6))
		if choices.has(lane): choices[lane]=clampi(int(saved.get("tempo",2)),0,3)
	if choices.pipe>=0: choices.pipe=1
	return choices

func has_enabled_route() -> bool:
	for value:int in selected_tempos.values():
		if value>=0: return true
	return false

func select_tempo(route:String,value:int) -> void:
	selected_tempos[route]=value
	preview_route=route
	refresh_set_preview()
	run_button.disabled=not has_enabled_route()
	resume_button.disabled=run_button.disabled
	note.text="" if not run_button.disabled else "Choose at least one attack."

func peak_key() -> String:
	return ScenarioMatch.set_peak_key(preview_route,selected_tempos.get(preview_route,-1))

func refresh_set_preview() -> void:
	var custom_peak:float=set_peaks.get(peak_key(),INF)
	set_preview=game.preview_set(preview_route,selected_tempos.get(preview_route,-1),offense.get_selected_id(),custom_peak) if settings.visible else {}
	var show_preview := not set_preview.is_empty()
	preview_path.visible=show_preview
	preview_ball.visible=show_preview
	peak_row.visible=show_preview
	if not show_preview: return
	peak_slider.set_value_no_signal(set_preview.apex)
	peak_auto.disabled=not is_finite(custom_peak)
	var mesh := preview_path.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,game.trajectory_style)
	for i in 41:
		mesh.surface_add_vertex(set_preview_position(set_preview.duration*i/40.))
	mesh.surface_end()
	preview_details.text="Peak %.2f m · %.2f s"%[set_preview.apex,set_preview.duration]
	panel.reset_size.call_deferred()
	set_preview_age=0.
	preview_ball.position=set_preview.release

func set_preview_position(time:float) -> Vector3:
	return set_preview.release+set_preview.motion*time+Vector3.DOWN*(.5*game.Flight.GRAVITY*time*time)

func show_settings(open:bool) -> void:
	settings.visible=open
	refresh_set_preview()
	actions.visible=not open
	result_label.visible=not open
	resume_button.visible=open and running
	paused_replay_button.visible=open and running
	panel.reset_size.call_deferred()
	if open:
		if running: paused_replay_button.grab_focus()
		else: run_button.grab_focus()
	else: options_button.grab_focus()

func selected_setup() -> Dictionary:
	return {"defense":defense.get_selected_id(),"offense":offense.get_selected_id(),"attacks":selected_tempos.duplicate(),"set_peaks":set_peaks.duplicate(),"in_system":quality.selected==0,"repeat":repeat_option.button_pressed}

func start_scenario() -> void:
	if not has_enabled_route(): return
	if editing: toggle_edit()
	if game.replay.active: toggle_match_replay()
	setup=selected_setup()
	StorySession.game_options.set_value("block_defense","setup",setup.duplicate())
	StorySession.save_options()
	show_settings(false)
	run_feed(false)

func resume_scenario() -> void:
	if not has_enabled_route(): return
	if selected_setup()==setup:
		show_settings(false)
	else:
		start_scenario()

func run_feed(repeating:bool) -> void:
	formation_spots.clear()
	game.set_peaks=setup.get("set_peaks",{}).duplicate()
	game.start_attack_plan(setup.defense,setup.offense,setup.attacks,setup.in_system,repeating)
	result_label.text="Waiting for set"
	greeting_rally=game.rallies
	signaled_rally=game.rallies
	authorized=true
	running=true
	reset_button.show()
	replay_button.disabled=false
	edit_button.disabled=false
	rally_end_menu.hide()
	note.text=""

func reset_scenario() -> void:
	if not running: return
	start_scenario()

func inspect_player(i:int) -> void:
	game_plan.hide()
	inspected_player = i
	var side:int=game.team(i)
	var identity:int=game.player_identity(i)
	player_panel.display(side,identity,game.players[i].get_meta("school_jersey_number"),game.roster.profile(side,identity))
	update_player_decision()

func open_game_plan(selected := -1) -> void:
	player_panel.hide()
	super.open_game_plan(selected)

static func recorded_player_decision(sample: Dictionary, index: int, jersey: int) -> Dictionary:
	var players: Array = sample.get("players",[])
	if index>=players.size(): return {}
	var player: Dictionary = players[index]
	if player.has("decision"):
		var read: Dictionary = player.decision
		if read.get("plan","")=="Roll shot" and not read.has("reason") and "diving outlet" in sample.get("set_decision",""):
			read = read.duplicate()
			read.reason = "Controlled return off a diving set"
		return read
	# Older captures have animation and contact, but did not store per-player reads.
	if sample.get("last_touch",-1)==index:
		var swing: String = sample.get("attack_decision","")
		if sample.get("flight","")=="spike" and swing.begins_with("#%d ·"%jersey):
			return {"action":"Attack contact","detail":swing}
		if sample.get("flight","")=="set" and not sample.get("set_decision","").is_empty():
			return {"action":"Set released","detail":sample.set_decision}
	var animation: String = player.get("animation","")
	return {"action":"Decision unavailable in this replay","detail":animation}

func update_player_decision() -> void:
	var i := inspected_player
	if not player_decision_toggle.button_pressed or i<0 or i>=game.players.size():
		decision_bubble.hide()
		return
	var actor: Node3D = game.players[i]
	var height: float = actor.height_cm*.01
	var head := actor.global_position+Vector3.UP*(height+.16)
	var visible_area := get_viewport_rect()
	var anchor := camera.unproject_position(head)
	if camera.is_position_behind(head) or not visible_area.has_point(anchor):
		decision_bubble.hide()
		return
	var jersey: int = actor.get_meta("school_jersey_number",i)
	var read: Dictionary
	if game.replay.active:
		var sample: Dictionary = game.replay.frames[game.replay.index].get("trace",{})
		read = recorded_player_decision(sample,i,jersey)
	else:
		read = game.player_decision(i)
	var action: String = read.get("action","Decision unavailable in this replay")
	var lines := PackedStringArray(["#%s · %s"%[jersey,action]])
	if not read.get("plan","").is_empty(): lines.append("Planned shot · "+str(read.plan))
	if not read.get("reason","").is_empty(): lines.append(read.reason)
	if not read.get("detail","").is_empty(): lines.append(read.detail)
	var options: Dictionary = read.get("options",{})
	var choice:Dictionary=read.get("set_choice",{})
	if not choice.is_empty():
		if choice.has("hitter"): lines.append("%s → #%d"%[str(choice.route).capitalize(),choice.hitter])
		lines.append(choice.reason)
		var candidates:Dictionary=choice.candidates
		for route:String in ["left","middle","pipe","right"]:
			if not candidates.has(route): continue
			var option:Dictionary=candidates[route]
			var label := "%s #%d"%[route.capitalize(),option.jersey]
			if option.has("score"):
				lines.append("%s %.2f · Run %.2f · Pace %.2f · Floor %.2f · Block −%.2f · Mix %.2f"%[label,option.score,option.runway,option.pace,option.floor,option.block,option.variety])
			else: lines.append("%s · %s"%[label,option.reason])
	elif not options.is_empty():
		var scores := PackedStringArray()
		for route: String in options: scores.append("%s %.2f"%[route.capitalize(),float(options[route])])
		lines.append("Set ratings · "+"  /  ".join(scores))
	var detail := "\n".join(lines)
	if decision_text.text!=detail:
		decision_text.custom_minimum_size.x=448. if not choice.is_empty() else 228.
		decision_text.text = detail
		decision_bubble.reset_size()
	decision_bubble.show()
	var half_width := decision_bubble.size.x*.5
	var x := clampf(anchor.x,half_width+8.,maxf(half_width+8.,visible_area.size.x-half_width-8.))
	decision_bubble.position = Vector2(x-half_width,maxf(8.,anchor.y-decision_bubble.size.y-8.))

func change_player_stat(side:int,identity:int,field:String,value:Variant,globally:bool) -> void:
	var result:Error
	if field==player_panel.ALL_SKILLS: result=game.set_roster_skill_level(side,identity,int(value),globally)
	elif globally: result=game.adjust_roster_skill(field,int(value))
	else: result=game.edit_player(side,identity,field,value)
	var profile:Dictionary=game.roster.profile(side,identity)
	var jersey:int=profile.get("jersey_number",502+side*6+posmod(identity-1,6))
	player_panel.display(side,identity,jersey,profile)
	if result!=OK:
		player_panel.message.text="Could not save · "+error_string(result)
		player_panel.message.show()

func toggle_edit() -> void:
	if not running: return
	editing=not editing
	timeline.editable=not editing
	dragged=-1
	if editing:
		if game.replay.active: game.replay.playing=false
		originals.clear()
		for actor in game.players: originals.append(actor.position)
		note.text="Drag a player to teach a position for this phase."
	else:
		for i in originals.size(): game.players[i].position=originals[i]
		note.text=""
	edit_button.text="Finish placement · F2" if editing else "Pause & place · F2"

var hitbox_replay_frame := -1

func _process(delta:float) -> void:
	if preview_ball.visible:
		var duration:float=set_preview.duration
		set_preview_age=fposmod(set_preview_age+delta,duration+.55)
		preview_ball.position=set_preview_position(minf(set_preview_age,duration))
	if note.visible==note.text.is_empty():
		note.visible=not note.text.is_empty()
		panel.reset_size.call_deferred()
	if (editing or not game.replay.active) and not get_viewport().gui_get_focus_owner() is LineEdit:
		ReplayControls.move_camera(camera,-1,delta)
	var frame:int=game.replay.index if game.replay.active else -1
	if frame<0 or frame!=hitbox_replay_frame:
		if spike_hand_toggle.button_pressed: update_spike_hand_hitboxes()
		if defense_hitbox_toggle.button_pressed: show_defense_hitboxes()
	hitbox_replay_frame=frame
	if (not running and not game.replay.active) or editing or settings.visible:
		update_player_decision()
		return
	if not game.replay.active and game.phase in [game.Phase.DEAD,game.Phase.FINISHED]:
		# Keep the physical flight and bounce running before the next serve.
		var holding:bool=(is_finite(game.dead_flight_from) and game.bounce_end<=0.) or game.dead_age<game.bounce_start+1.5
		if holding: game.tick_match(delta,ground)
		elif setup.get("repeat",false): run_feed(true)
		elif note.text.is_empty(): note.text="Point complete"
		update_decision_label()
		return
	super._process(delta)
	var route:String=game.released_route
	var set_tempo:int=game.released_tempo
	if game.replay.active:
		var trace:Dictionary=game.replay.frames[game.replay.index].get("trace",{})
		route=trace.get("lab_route","")
		set_tempo=trace.get("lab_tempo",-1)
	update_decision_label()
	result_label.text="Waiting for set" if route.is_empty() else "%s  ·  Tempo %d"%[route_label(route),set_tempo]

func show_defense_hitboxes() -> void:
	var shapes: Array = []
	if defense_hitbox_toggle.button_pressed:
		shapes=game.replay.frames[game.replay.index].get("defense_shapes",[]) if game.replay.active else game.defense_contact_shapes()
	while defense_hitbox_meshes.size()<shapes.size()/2:
		var marker := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radial_segments=10
		capsule.rings=5
		marker.mesh=capsule
		var ink := StandardMaterial3D.new()
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.no_depth_test=true
		ink.albedo_color=Color(.25,.92,1.,.43)
		marker.material_override=ink
		marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(marker)
		defense_hitbox_meshes.append(marker)
	for i in defense_hitbox_meshes.size():
		var marker := defense_hitbox_meshes[i]
		marker.visible=i*2<shapes.size()
		if not marker.visible: continue
		var start: Vector4=shapes[i*2]
		var finish: Vector4=shapes[i*2+1]
		var a := Vector3(start.x,start.y,start.z)
		var b := Vector3(finish.x,finish.y,finish.z)
		var axis := b-a
		var capsule := marker.mesh as CapsuleMesh
		var height := axis.length()+2.*start.w
		if not is_equal_approx(capsule.radius,start.w): capsule.radius=start.w
		if not is_equal_approx(capsule.height,height): capsule.height=height
		var basis := Basis(Quaternion(Vector3.UP,axis.normalized())) if axis.length_squared()>.000001 else Basis.IDENTITY
		marker.global_transform=Transform3D(basis,(a+b)*.5)

func update_spike_hand_hitboxes() -> void:
	var points: Array = []
	if spike_hand_toggle.button_pressed:
		points=game.replay.frames[game.replay.index].get("spike_hands",[]) if game.replay.active else game.spike_hand_points()
	while spike_hand_meshes.size()<points.size():
		var part := spike_hand_meshes.size()%SpikeHand.PAD_RADII.size()
		var marker := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius=SpikeHand.PAD_RADII[part]
		sphere.height=2.*sphere.radius
		sphere.radial_segments=12
		sphere.rings=6
		marker.mesh=sphere
		var ink := StandardMaterial3D.new()
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.no_depth_test=true
		ink.albedo_color=[Color("62ffaa"),Color("ffd05e"),Color("61b7ff")][part]
		marker.material_override=ink
		marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(marker)
		spike_hand_meshes.append(marker)
	for i in spike_hand_meshes.size():
		var marker := spike_hand_meshes[i]
		marker.visible=i<points.size()
		if marker.visible: marker.global_position=points[i]

func update_decision_label() -> void:
	update_player_decision()
	decision_label.visible=running and decision_toggle.button_pressed
	if not decision_label.visible:
		result_label.visible=running and not settings.visible
		return
	var set_read:String=game.set_decision
	var swing_read:String=game.attack_decision
	if game.replay.active:
		var sample:Dictionary=game.replay.frames[game.replay.index].get("trace",{})
		set_read=sample.get("set_decision","")
		swing_read=sample.get("attack_decision","")
	decision_label.text="\n".join(PackedStringArray([set_read,swing_read])).strip_edges()
	result_label.visible=not settings.visible and set_read.is_empty()

func _input(event:InputEvent) -> void:
	if get_tree().paused: return
	var escape: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE
	var start: bool = event is InputEventJoypadButton and event.pressed and event.button_index==Xbox.physical(JOY_BUTTON_START)
	if escape or start:
		if game.replay.active: toggle_match_replay()
		elif editing: toggle_edit()
		elif running:
			if settings.visible: resume_scenario()
			else: show_settings(true)
		else: leave_match()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse and player_panel.visible and player_panel.get_global_rect().has_point(event.position): return
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit: return
	if (editing or not game.replay.active) and ReplayControls.mouse_camera(camera,event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.keycode==KEY_F2 and event.pressed and not event.echo:
		toggle_edit()
		get_viewport().set_input_as_handled()
		return
	if running and settings.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_R:
		toggle_match_replay()
		get_viewport().set_input_as_handled()
		return
	if not running or editing or settings.visible: return
	super._input(event)

func toggle_match_replay() -> void:
	hitbox_replay_frame=-1
	if editing: toggle_edit()
	if not running and not game.replay.active: return
	if not game.replay.active: replay_from_settings = settings.visible
	super.toggle_match_replay()
	if game.replay.active and replay_from_settings: show_settings(false)
	if not game.replay.active:
		game.apply_replay_edits()
		if replay_from_settings: show_settings(true)
		replay_from_settings = false
	replay_button.text="Return to rally" if game.replay.active else "Replay"
	if game.replay.active: get_viewport().gui_release_focus()
	elif not settings.visible: options_button.grab_focus()

func open_highlight(path:String) -> void:
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null: return
	var record: Variant = file.get_var()
	if not record is Dictionary or record.get("schema")!=1 or not record.get("evidence") is Dictionary or record.get("team_size")!=6 or record.get("away_size")!=6:
		note.text="Choose a saved 6v6 replay."
		return
	live_camera=camera.global_transform
	live_fov=camera.fov
	if not game.replay.open_saved(game,record,camera): return
	replay_from_settings=true
	show_settings(false)
	timeline.show()
	replay_button.text="Return to rally"
	get_viewport().gui_release_focus()
	refresh_prompts()

func _unhandled_input(event:InputEvent) -> void:
	if event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit: return
	if not editing and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var i:=pick_player(event.position)
		if i>=0:
			inspect_player(i)
			get_viewport().set_input_as_handled()
			return
		inspected_player = -1
		update_player_decision()
	if settings.visible: return
	if editing and ((event is InputEventKey and event.keycode==KEY_R and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_BACK and event.pressed)):
		toggle_match_replay()
		get_viewport().set_input_as_handled()
		return
	if not editing:
		if running or game.replay.active: super._unhandled_input(event)
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragged=pick_player(event.position)
			drag_start=event.position
			moved_player=false
			if dragged>=0:
				var actor=game.players[dragged]
				var role:String="Libero" if game.active_identities.get(dragged,-1)==6 else ScenarioMatch.Formation.ROLES[game.lineup_role(dragged)]
				note.text="#%d %s · %s · Blocking %d"%[actor.get_meta("school_jersey_number",-1),actor.display_name,role,actor.attributes.Blocking]
		elif dragged>=0:
			if moved_player: save_placement(dragged)
			else: inspect_player(dragged)
			dragged=-1
	elif dragged>=0 and event is InputEventMouseMotion:
		if not moved_player and event.position.distance_to(drag_start)<4.: return
		var point=Plane(Vector3.UP,.04).intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
		if point!=null:
			moved_player=true
			var actor=game.players[dragged]
			var local:Vector3=game.frames[game.team(dragged)].to_local(point)
			actor.position=Vector3(clampf(local.x,-6.,6.),originals[dragged].y,clampf(local.z,-7.,3.9))

func save_placement(index:int) -> void:
	var record:=setup.duplicate()
	var section:String=game.phase_key()
	var clock:float=game.match_clock
	var flight:String=game.flight_kind
	if game.replay.active:
		var frame:Dictionary=game.replay.frames[game.replay.index]
		clock=game.replay.frames.front().time+game.replay.clock
		var trace:Dictionary=frame.get("trace",{})
		section=trace.get("scenario_phase","")
		flight=trace.get("flight",flight)
	record.merge({"time":Time.get_datetime_string_from_system(),"match_seconds":clock,"scenario_phase":section,"edited_slot":index,"flight":flight,"ball_world":[game.ball.global_position.x,game.ball.global_position.y,game.ball.global_position.z],"players":[]})
	for i in game.players.size():
		var actor=game.players[i]
		var at:Vector3=actor.position
		var was:=originals[i]
		record.players.append({"team":game.team(i),"role":("Libero" if game.active_identities.get(i,-1)==6 else ScenarioMatch.Formation.ROLES[game.lineup_role(i)]),"name":actor.display_name,"actual":[was.x,was.y,was.z],"intended":[at.x,at.y,at.z]})
	var file:=FileAccess.open(notes_path,FileAccess.READ_WRITE if FileAccess.file_exists(notes_path) else FileAccess.WRITE)
	if not file:
		note.text="Could not open position notes."
		return
	file.seek_end()
	file.store_line(JSON.stringify(record))
	file.flush()
	if section.is_empty():
		note.text="Saved position note for "+game.players[index].display_name
	elif game.teach(section,index,game.players[index].position)==OK:
		note.text="Taught %s · %s"%[game.players[index].display_name,flight]
	else:
		note.text="Position note saved. AI instruction could not be saved."

func leave_match() -> void:
	MenuPresentation.return_page="Play"
	StorySession.drill_menu_category="Blocking"
	MenuPresentation.load_scene("res://scenes/drills.tscn")

func _exit_tree() -> void:
	for key in session_before: StorySession.set(key,session_before[key])
