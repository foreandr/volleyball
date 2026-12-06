extends ColorRect

const Xbox = preload("res://scripts/xbox_controls.gd")
const Profile = preload("res://scripts/player_profile.gd")
var game
var body := VBoxContainer.new()
var categories := HBoxContainer.new()
var home := VBoxContainer.new()
var attack_setup:VBoxContainer
var options := VBoxContainer.new()
var primary: Button
var options_button: Button
var practice := false
var section := "Camera"
var panel_was_visible := false
var tab_triggers := {}
var match_confirmation: ConfirmationDialog
var paused_court:TextureRect
var frozen_viewport:Viewport

func configure(host: Node, layer: Node = null) -> void:
	game = host
	practice = host.has_method("reset_drill")
	(layer if layer else host).add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	color = MenuPresentation.Dialogs.SCRIM
	var song := Label.new()
	add_child(song)
	song.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	song.offset_left = -360
	song.offset_right = -195 if host.has_method("toggle_match_replay") else -24
	song.offset_top = 24
	song.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	song.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	song.mouse_filter = Control.MOUSE_FILTER_IGNORE
	song.add_theme_color_override("font_color",Color("a8eee1"))
	song.add_theme_constant_override("outline_size",5)
	song.add_theme_color_override("font_outline_color",Color("09161f"))
	var update_song := func():
		if not visible: return
		var index := MenuPresentation.music_track
		song.visible = MenuPresentation.music_enabled and index >= 0
		if song.visible:
			var track: Dictionary = MenuPresentation.MENU_PLAYLIST[index]
			song.text = track.title + ("\n"+track.artist if not str(track.artist).is_empty() else "")
	visibility_changed.connect(update_song)
	var song_refresh := Timer.new()
	song_refresh.wait_time = .5
	song_refresh.autostart = true
	add_child(song_refresh)
	song_refresh.timeout.connect(update_song)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dock := PanelContainer.new()
	dock.add_theme_stylebox_override("panel",MenuPresentation.skin.get_stylebox("panel","AcceptDialog"))
	center.add_child(dock)
	if not host.has_method("toggle_match_replay"): MenuPresentation.menu_footer(self)
	dock.add_child(home)
	dock.add_child(options)
	home.custom_minimum_size.x = 370
	MenuPresentation.section_label(home,"Paused")
	home.add_theme_constant_override("separation",8)
	primary = bar(home,"Resume",hide)
	primary.theme_type_variation=MenuPresentation.Dialogs.PRIMARY
	if not practice and game.has_method("toggle_match_replay"):
		var replay_button:=bar(home,"Replay",func():
			hide()
			if game.has_method("open_match_replay"): game.open_match_replay()
			else: game.toggle_match_replay())
		if game.has_method("can_toggle_match_replay"):
			visibility_changed.connect(func(): if visible: replay_button.disabled=not game.can_toggle_match_replay())
		if game.has_method("can_skip_warmup"):
			var skip_warmup := bar(home,"Skip warm-up",func():
				hide()
				game.skip_warmup())
			skip_warmup.hide()
			visibility_changed.connect(func(): skip_warmup.visible=visible and game.can_skip_warmup())
	elif practice and game.has_method("toggle_practice_replay"):
		bar(home,"Replay",func():
			hide()
			game.toggle_practice_replay())
	if game.has_method("can_take_timeout"):
		var timeout_button:=bar(home,"Team timeout   /   30 sec",func(): game.take_timeout(); hide())
		visibility_changed.connect(func(): if visible: timeout_button.disabled=not game.can_take_timeout())
	if game.has_method("challenges_enabled") and game.challenges_enabled():
		var challenge:=bar(home,"Challenge line call",func(): hide(); game.challenge_line())
		visibility_changed.connect(func(): if visible: challenge.disabled=not game.can_challenge())
	if game.has_method("sim_to_end"):
		var simulate:=bar(home,"Sim to end",func():
			confirm_match_action("Sim to end",func(): hide(); game.sim_to_end()))
		visibility_changed.connect(func(): if visible: simulate.visible=game.can_sim_to_end())
	if game.has_method("toggle_serve_lab_controls"):
		bar(home,"Lab controls / controller serve",func():
			hide()
			game.toggle_serve_lab_controls())
	options_button = bar(home,"Options",open_options)
	if practice and game.scene_file_path.ends_with("_camp.tscn") and "solo_setting" in game and game.solo_setting:
		bar(home,"Sliders",open_sliders)
		if game.has_method("edit_approach_frames") and not game.has_method("frame_editor_blocker"):
			attack_setup=VBoxContainer.new()
			dock.add_child(attack_setup)
			attack_setup.hide()
			var map := preload("res://scripts/attack_setup_map.gd").new()
			map.game=game
			attack_setup.add_child(map)
			var play := bar(attack_setup,"Play",func():
				hide()
				game.play_attack_setup())
			bar(attack_setup,"Back",show_home)
			bar(home,"Attack setup",func():
				home.hide()
				attack_setup.show()
				play.grab_focus())
		if game.has_method("frame_editor_blocker") or not game.has_method("frame_editor_attacker"):
			bar(home,"Edit blocker frames" if game.has_method("frame_editor_blocker") else "Edit set frames",open_frame_editor)
	bar(home,"Restart",confirm_match_action.bind("Restart",restart))
	var quit_button := bar(home,"Save and leave" if game.has_method("save_and_leave_drill") else "Quit",confirm_match_action.bind("Quit",quit_gameplay))
	primary.focus_neighbor_top=primary.get_path_to(quit_button)
	quit_button.focus_neighbor_bottom=quit_button.get_path_to(primary)
	options.custom_minimum_size.x = 400
	MenuPresentation.section_label(options,"Options")
	options.add_child(categories)
	var sections := ["Camera","Graphics","Audio","Controls"]
	if practice and game.scene_file_path.ends_with("_camp.tscn") and "solo_setting" in game and game.solo_setting: sections.append("Sliders")
	if game.has_method("build_rotation_stats"): sections.append("Stats")
	for caption in sections:
		var tab := bar(categories,caption,show_section.bind(caption))
		tab.toggle_mode = true
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 240
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	options.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	if practice and game.scene_file_path.ends_with("_camp.tscn") and (not game.has_method("frame_editor_attacker") or game.has_method("frame_editor_blocker")):
		bar(options,"Animation Frames",open_frame_editor)
		StorySession.add_saved_frame_picker(options,leave_for_frame_editor)
	bar(options,"Back",show_home)
	if practice:
		for field in fields(): apply_field(field[0],saved(field),false)
	hide()
	visibility_changed.connect(func():
		MenuPresentation.set_pause_music(visible)
		if visible:
			if practice:
				panel_was_visible = game.panel.visible
				game.panel.hide()
			freeze_paused_court()
			get_tree().paused = true
			show_home()
		else:
			restore_paused_court()
			get_tree().paused = false
			if practice:
				game.panel.visible = panel_was_visible
				game.prompt_phase = ""
				game.update_prompts(game.phase)
				if game.phase == "complete":
					if game.finish.disabled: game.retry.grab_focus()
					else: game.finish.grab_focus())

# Keep the last court frame under the pause menu without redrawing the gym.
func freeze_paused_court() -> void:
	if practice or not game.has_method("leave_match") or DisplayServer.get_name()=="headless": return
	var view:=get_viewport()
	if view.disable_3d or not view.get_texture(): return
	var frame:=view.get_texture().get_image()
	if not frame or frame.is_empty(): return
	paused_court=TextureRect.new()
	paused_court.texture=ImageTexture.create_from_image(frame)
	paused_court.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	paused_court.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paused_court.modulate=Color.WHITE.lerp(Color.BLACK,color.a)
	add_child(paused_court)
	move_child(paused_court,0)
	paused_court.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frozen_viewport=view
	view.disable_3d=true

func restore_paused_court() -> void:
	if is_instance_valid(frozen_viewport): frozen_viewport.disable_3d=false
	frozen_viewport=null
	if is_instance_valid(paused_court):
		paused_court.hide()
		paused_court.queue_free()
	paused_court=null

func _exit_tree() -> void:
	restore_paused_court()

func bar(parent: Container, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	button.pressed.connect(action)
	return button

func show_home() -> void:
	if attack_setup: attack_setup.hide()
	options.hide()
	home.show()
	primary.grab_focus()

func open_sliders() -> void:
	home.hide()
	options.show()
	show_section("Sliders")
	for control in body.get_children():
		if control is HSlider:
			control.grab_focus()
			break

func attack_blocker_controls() -> void:
	if game.has_method("set_middle_commit_order"):
		var order := CheckButton.new()
		order.text="Middle commits to quick"
		order.button_pressed=game.middle_commit_order
		order.toggled.connect(game.set_middle_commit_order)
		body.add_child(order)
	if game.scene_file_path=="res://scenes/attacking_camp.tscn":
		var count := OptionButton.new()
		for text in ["No blockers","1 blocker (right side)","2 blockers (right side + middle)","3 blockers"]: count.add_item(text)
		count.select(game.attack_blocker_count)
		count.item_selected.connect(game.set_attack_blocker_count)
		body.add_child(count)
		for i in 3:
			var title: String=["Right-side vertical","Middle vertical","Left-side vertical"][i]

			var readout := Label.new()
			var vertical := HSlider.new()
			vertical.max_value=60
			vertical.step=1
			vertical.value=game.practice_vertical[i]
			readout.text="%s  %d in" % [title,vertical.value]
			body.add_child(readout)
			body.add_child(vertical)
			vertical.value_changed.connect(func(value):
				game.set_practice_vertical(i,value)
				readout.text="%s  %d in" % [title,value]
			)

func tuning_controls() -> void:
	if "block_vertical" in game:
		var caption := Label.new()
		var slider := HSlider.new()
		slider.min_value=0
		slider.max_value=60
		slider.step=1
		slider.value=game.block_vertical
		caption.text="Block vertical    %d in" % roundi(slider.value)
		body.add_child(caption)
		body.add_child(slider)
		slider.value_changed.connect(func(v):
			game.set_block_vertical(v)
			caption.text="Block vertical    %d in" % roundi(v))
		return
	var timing_label := Label.new()
	timing_label.text="CPU release timing"
	body.add_child(timing_label)
	var timing := OptionButton.new()
	for choice in game.CPU_TIMINGS:
		timing.add_item(choice)
	timing.select(game.cpu_timing_mode)
	timing.item_selected.connect(game.set_cpu_timing_mode)
	body.add_child(timing)
	var athlete = game.setter
	var range_label := Label.new()
	var refresh := func(): range_label.text="Set range    Medium %.1f m    High %.1f m" % [game.camp_range(0),game.camp_range(1)]
	var fields := [["Current stamina",0,100,athlete.stamina.fraction()*100.,"%"],["Stamina",0,100,athlete.stamina.rating,""],["Endurance",0,100,athlete.stamina.endurance,""],["Strength",1,100,athlete.attributes.Strength,""],["Hand setting",0,100,athlete.attributes["Hand setting"],""],["Speed",0,100,athlete.attributes.Speed,""],["Jump height",10,120,game.camp_jump_height*100," cm"],["Jump ability",0,100,game.camp_jump_ability,""]]
	if "set_arc_percent" in game: fields.push_front(["Bell set height",0,3,game.height_preset(),""])
	for field in fields:
		var caption := Label.new()
		body.add_child(caption)
		var slider := HSlider.new()
		slider.name=str(field[0]).replace(" ","")
		slider.min_value=field[1]
		slider.max_value=field[2]
		slider.step=1
		slider.value=field[3]
		slider.custom_minimum_size.y=28
		body.add_child(slider)
		var format_value := func(v: float): caption.text="%s    %d%s" % [Profile.rating_label(field[0]),roundi(v),field[4]]
		format_value.call(slider.value)
		slider.value_changed.connect(func(v):
			format_value.call(v)
			match field[0]:
				"Bell set height": game.save_set_height(game.SET_HEIGHTS[int(v)])
				"Current stamina":
					athlete.stamina.value=v*.01*athlete.stamina.capacity()
					athlete.stamina.rested_capacity=maxf(athlete.stamina.rested_capacity,athlete.stamina.value)
					athlete.stamina.exhausted=false
				"Stamina","Endurance":
					athlete.attributes[field[0]]=v
					athlete.stamina.set_ratings(athlete.attributes.Stamina,athlete.attributes.Endurance)
				"Jump height":
					game.camp_jump_height=v*.01
				"Jump ability": game.camp_jump_ability=v
				_: athlete.attributes[field[0]]=v
			refresh.call())
	var arc := OptionButton.new()
	for label_ in game.TEMPOS: arc.add_item(label_+" set")
	arc.select(game.selected_tempo)
	arc.item_selected.connect(func(index): game.selected_tempo=index)
	body.add_child(arc)
	body.add_child(range_label)
	refresh.call()

func open_options() -> void:
	restore_paused_court()
	home.hide()
	options.show()
	show_section("Camera")
	categories.get_child(0).grab_focus()

func open_frame_editor() -> void:
	if practice and game.has_method("frame_editor_attacker"):
		game.replay_inspector.edit_setter_frames()
	elif practice and "solo_setting" in game and game.solo_setting and (game.replay_inspector.setter_frames.size()>1 or not game.replay_inspector.previous_set.is_empty()):
		game.replay_inspector.edit_setter_frames()
	else:
		StorySession.prepare_ready_frame_editor()
	leave_for_frame_editor()
	MenuPresentation.load_scene("res://scenes/animation_editor.tscn")

func leave_for_frame_editor() -> void:
	StorySession.frame_editor_origin=get_tree().current_scene.scene_file_path
	hide()

func confirm_match_action(action: String, perform: Callable) -> void:
	if not game.has_method("leave_match") or not game.is_in_group("match_soundtrack_off"):
		perform.call()
		return
	var dialog := ConfirmationDialog.new()
	match_confirmation=dialog
	dialog.title=action+" match?"
	dialog.dialog_text="The current match will start over." if action=="Restart" else "Progress in this match will be lost."
	if action=="Quit" and "season_match" in game and game.season_match:
		dialog.dialog_text="Return to career? Progress since the last timeout or set ending will be lost."
	if action=="Sim to end": dialog.dialog_text="Simulate the remaining rallies and go to the match summary?"
	dialog.ok_button_text=action
	dialog.set_meta("destructive",true)
	add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		perform.call())
	dialog.canceled.connect(func():
		dialog.queue_free()
		primary.grab_focus())
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()

func restart() -> void:
	hide()
	if practice: game.reset_drill()
	elif game.has_method("open_setting_stage") and is_instance_valid(game.setting_stage):
		var drill_name: String = game.heading.text
		game.go_back()
		game.open_setting_stage(drill_name)
	elif game.has_method("restart_activity"): game.restart_activity()
	else: MenuPresentation.load_scene(game.scene_file_path)

func quit_gameplay() -> void:
	hide()
	if game.has_method("save_and_leave_drill"):
		game.save_and_leave_drill()
		return
	if not StorySession.career_lesson.is_empty():
		MenuPresentation.load_scene("res://scenes/story.tscn")
		return
	if game.has_method("leave_match"):
		game.leave_match()
		return
	MenuPresentation.load_scene("res://scenes/main.tscn")

func _input(event: InputEvent) -> void:
	if is_instance_valid(match_confirmation) and match_confirmation.visible: return
	if event is InputEventJoypadMotion and event.axis in [Xbox.trigger(true),Xbox.trigger(false)]:
		var trigger_key:=Vector2i(event.device,event.axis)
		if event.axis_value<.3: tab_triggers.erase(trigger_key)
		elif visible and options.visible and event.axis_value>.65 and not tab_triggers.has(trigger_key):
			tab_triggers[trigger_key]=true
			var tabs:=categories.get_children()
			var index:=0
			for i in tabs.size():
				if tabs[i].text==section: index=i
			var next:Button=tabs[posmod(index+(1 if event.axis==Xbox.trigger(false) else -1),tabs.size())]
			show_section(next.text)
			next.grab_focus()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.echo: return
	var menu: bool = event is InputEventJoypadButton and event.button_index == Xbox.physical(JOY_BUTTON_START) and event.pressed
	var escape: bool = event is InputEventKey and (event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE) and event.pressed
	if visible:
		if menu or escape or event.is_action_pressed("ui_cancel"):
			if (options.visible or (attack_setup and attack_setup.is_visible_in_tree())) and not menu: show_home()
			else: hide()
			get_viewport().set_input_as_handled()
	elif not practice and not get_tree().paused and (menu or escape):
		if game.has_method("open_setting_stage") and not is_instance_valid(game.setting_stage): return
		if game.has_method("leave_replay_for_pause"): game.leave_replay_for_pause()
		show()
		get_viewport().set_input_as_handled()

func active_camera() -> Camera3D:
	for key in ["setting_camera","preview_camera","camera"]:
		if key in game and is_instance_valid(game.get(key)): return game.get(key)
	return get_viewport().get_camera_3d()

func fields() -> Array:
	if game.has_method("match_camera_value"):
		return [["Field of view",35,85,55,"\u00b0"],["Camera orbit",-180,180,0,"\u00b0"],["Elevation",4,68,18,"\u00b0"],["Horizontal pan",-75,75,0,"\u00b0"],["Distance",6,26,16.5," m"],["Tilt",-24,24,0,"\u00b0"],["Master volume",0,100,80,"%"]]
	if not practice: return [["Field of view",35,85,50,"\u00b0"],["Master volume",0,100,80,"%"]]
	return [["Camera orbit",-180,180,12,"\u00b0"],["Elevation",-12,82,18,"\u00b0"],["Horizontal pan",-75,75,0,"\u00b0"],["Distance",2,26,10," m"],["Master volume",0,100,80,"%"]]

func saved(field: Array) -> float:
	if field[0]!="Master volume" and game.has_method("match_camera_value"): return game.match_camera_value(field[0])
	if field[0]=="Field of view" and active_camera(): return active_camera().fov
	if field[0]=="Master volume": return StorySession.master_volume
	return StorySession.game_options.get_value("tryout_camera",field[0],field[3])

func apply_field(key: String,value: float,save: bool) -> void:
	if key!="Master volume" and game.has_method("set_match_camera"):
		game.set_match_camera(key,value,save)
		return
	match key:
		"Field of view":
			if active_camera(): active_camera().fov = value
		"Camera orbit": game.yaw = deg_to_rad(value)
		"Elevation": game.elevation = value
		"Horizontal pan": game.camera_pan = deg_to_rad(value)
		"Distance": game.distance = value
		"Master volume": StorySession.set_master_volume(value)
	if practice: game.apply_camera()
	if save:
		StorySession.game_options.set_value("tryout_camera",key,value)
		StorySession.save_options()

func show_section(caption: String) -> void:
	section = caption
	for tab in categories.get_children(): tab.set_pressed_no_signal(tab.text==caption)
	for item in body.get_children():
		body.remove_child(item)
		item.queue_free()
	if caption=="Stats":
		game.build_rotation_stats(body)
		return
	if caption=="Graphics":
		preload("res://scripts/graphics_options.gd").build(body)
		return
	if caption=="Sliders":
		attack_blocker_controls()
		tuning_controls()
		return
	if caption=="Controls":
		if game.has_method("toggle_match_replay") and "game" in game:
			MenuPresentation.replay_frequency_option(body)
			if game.is_in_group("match_soundtrack_off"): MenuPresentation.warmup_option(body)
			var path_toggle:=CheckButton.new()
			path_toggle.text="Show pass trajectory"
			path_toggle.button_pressed=game.game.show_pass_trajectory
			body.add_child(path_toggle)
			path_toggle.toggled.connect(func(enabled):
				game.game.show_pass_trajectory=enabled
				StorySession.game_options.set_value("match","pass_trajectory",enabled)
				StorySession.save_options())
		Xbox.settings(body,show_section.bind(caption))
		return
	if caption=="Camera": ContactTiming.speed_options(body)
	if caption=="Audio": MenuPresentation.audio_options(body)
	for field in fields():
		if (field[0]=="Master volume") != (caption=="Audio"): continue
		var row := HBoxContainer.new()
		body.add_child(row)
		var label := Label.new()
		label.text = field[0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var value := Label.new()
		value.modulate = Color("8aebd5")
		row.add_child(value)
		var slider := HSlider.new()
		slider.min_value = field[1]
		slider.max_value = field[2]
		slider.step = .25 if field[0]=="Distance" else 1.
		slider.value = saved(field)
		slider.custom_minimum_size.y = 32
		body.add_child(slider)
		var rail := StyleBoxFlat.new()
		rail.bg_color = Color("344959")
		rail.content_margin_top = 2
		rail.content_margin_bottom = 2
		slider.add_theme_stylebox_override("slider",rail)
		var fill := rail.duplicate() as StyleBoxFlat
		fill.bg_color = Color("63cbb2")
		slider.add_theme_stylebox_override("grabber_area",fill)
		slider.add_theme_stylebox_override("grabber_area_highlight",fill)
		var format_value := func(v: float): value.text = ("%.2f" % v if field[0]=="Distance" else str(roundi(v)))+str(field[4])
		format_value.call(slider.value)
		slider.value_changed.connect(func(v):
			format_value.call(v)
			apply_field(field[0],v,true))
