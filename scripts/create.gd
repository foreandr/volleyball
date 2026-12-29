extends Control
const Profile = preload("res://scripts/player_profile.gd")
const Skills = preload("res://scripts/create_skills.gd")
var profile: Dictionary
var first_name_field: LineEdit
var skill_lists: Array[Skills]=[]
var skill_budgets: Array[Label]=[]
var developing := false
var creator_footer: VBoxContainer
var back_button: Button
var rating_panels: Array[PanelContainer]=[]
var save_button: Button
var preview: SubViewportContainer
var preview_camera: Camera3D
var preview_player: Node3D
var orbit_yaw := 0.0
var orbit_pitch := 0.12
var view_distance := 3.8
var view_focus := Vector3(0,0.98,0)
var max_view_distance := 8.0
var pan_limits := Vector3(1.5,2.4,1.5)
var stage_camera := {}
var dragging := false
var panning := false
var ball_controls_host: VBoxContainer
var right_panel: PanelContainer
var player_controls: RefCounted
var staged_training: Dictionary = {}
var training_cost := 0
var development_wallet: Label
var confirm_training_button: Button

func _ready() -> void:
	developing=CareerSession.developing
	if developing or CareerSession.outfitting:
		var shortcut:=preload("res://scripts/career_sim_shortcut.gd").new()
		add_child(shortcut)
		shortcut.enabled=true
		if developing:
			shortcut.completed.connect(refresh_development)
			shortcut.has_edits=func(): return not staged_training.is_empty()
			shortcut.confirm_edits=commit_training
		shortcut.completed.connect(shortcut.show_summary)
	profile = initial_profile()
	MenuPresentation.backdrop(self,false)
	var show_skills := not has_ball_controls() and not CareerSession.outfitting
	if show_skills: view_distance=4.15
	if developing: view_distance=6.25
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,24)
	if not has_ball_controls(): margin.add_theme_constant_override("margin_top",48)
	margin.add_theme_constant_override("margin_bottom",46)
	add_child(margin)
	MenuPresentation.menu_footer(self)
	var column := VBoxContainer.new()
	column.name = "ScreenColumn"
	column.add_theme_constant_override("separation",18)
	margin.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title_block := VBoxContainer.new()
	title_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_block)
	var title := label(screen_title(),30 if show_skills else 32)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.name = "ScreenTitle"
	title.add_theme_color_override("font_color",Color("73e1d2"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_block.add_child(title)
	var subtitle := screen_subtitle()
	if not subtitle.is_empty():
		var build := label(subtitle,14)
		build.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		build.tooltip_text = subtitle
		title_block.add_child(build)
	if developing:
		development_wallet=MenuPresentation.wallet(header,CareerSession.balance())
		build_hand_picker(header)
		if CareerSession.league_started(): build_position_picker(header)
		confirm_training_button=button("Confirm",commit_training)
		confirm_training_button.custom_minimum_size=Vector2(150,44)
		confirm_training_button.size_flags_horizontal=Control.SIZE_SHRINK_END
		header.add_child(confirm_training_button)
	back_button=button("Back",open_menu)
	back_button.custom_minimum_size = Vector2(110,44)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	header.add_child(back_button)
	var workspace_row := HBoxContainer.new()
	workspace_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workspace_row.add_theme_constant_override("separation",12)
	column.add_child(workspace_row)
	var split := HSplitContainer.new()
	split.name = "Workspace"
	split.split_offset = 320
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if developing: split.size_flags_stretch_ratio=.70
	workspace_row.add_child(split)
	var tools := panel()
	tools.name = "LeftPanel"
	tools.custom_minimum_size.x = 280 if show_skills else 300
	split.add_child(tools)
	tools.visible=not developing
	var tool_margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]: tool_margin.add_theme_constant_override("margin_"+edge,20)
	tools.add_child(tool_margin)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation",10)
	var tool_scroll := ScrollContainer.new()
	tool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tool_scroll.follow_focus = true
	if has_ball_controls(): tool_margin.add_child(tool_scroll)
	else:
		var tool_column := VBoxContainer.new()
		tool_margin.add_child(tool_column)
		tool_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		tool_column.add_child(tool_scroll)
		creator_footer=VBoxContainer.new()
		tool_column.add_child(creator_footer)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tool_scroll.add_child(controls)
	var stage := panel()
	stage.name = "RightPreview"
	stage.custom_minimum_size.x = 160 if developing else (270 if show_skills else 400)
	split.add_child(stage)
	preview = SubViewportContainer.new()
	preview.name = "CharacterPreview"
	preview.stretch = true
	preview.focus_mode = Control.FOCUS_ALL
	preview.mouse_default_cursor_shape = Control.CURSOR_DRAG
	preview.gui_input.connect(handle_preview_input)
	stage.add_child(preview)
	var viewport := SubViewport.new()
	viewport.name = "CharacterViewport"
	viewport.own_world_3d = true
	viewport.size = Vector2i(880,600)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview.add_child(viewport)
	if developing: build_development_preview(viewport)
	else: build_preview(viewport)
	if not has_ball_controls():
		play_toggle=button("Pause",func(): pause_preview(not preview_paused))
		preview.add_child(play_toggle)
		play_toggle.position=Vector2(12,12)
	if has_ball_controls():
		right_panel = panel()
		right_panel.name = "BallPanel"
		right_panel.custom_minimum_size.x = 300
		workspace_row.add_child(right_panel)
		var inset := MarginContainer.new()
		for edge in ["left","right","top","bottom"]: inset.add_theme_constant_override("margin_"+edge,16)
		right_panel.add_child(inset)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		inset.add_child(scroll)
		ball_controls_host = VBoxContainer.new()
		ball_controls_host.name = "BallControls"
		ball_controls_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ball_controls_host.add_theme_constant_override("separation",12)
		scroll.add_child(ball_controls_host)
		build_ball_controls(ball_controls_host)
	if not developing: build_controls(controls)
	if show_skills:
		build_skills_panel(workspace_row,"Attributes")
		if developing:
			build_skills_panel(workspace_row,"Offense")
			build_skills_panel(workspace_row,"Defense")
		else:
			build_skills_panel(workspace_row,"Skills")
		refresh_skills()
	if has_ball_controls(): player_controls = preload("res://scripts/preview_player_control.gd").new(self)
	if is_instance_valid(first_name_field): first_name_field.grab_focus()
	else: preview.grab_focus()

func build_skills_panel(workspace_row: HBoxContainer, caption: String) -> void:
	var skills := panel()
	skills.name=caption+"Panel"
	skills.custom_minimum_size.x=218 if developing else 254
	if developing: skills.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	workspace_row.add_child(skills)
	rating_panels.append(skills)
	var inset := MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		inset.add_theme_constant_override("margin_"+side,14)
	skills.add_child(inset)
	var column := VBoxContainer.new()
	inset.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := label(caption,21)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if CareerSession.creating:
		var budget:=MenuPresentation.vp_amount(header,"",16)
		budget.modulate=Color("ffd185")
		skill_budgets.append(budget)
	var guide := MenuPresentation.section_label(column,"Rating / Max")
	guide.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var skill_scroll:=ScrollContainer.new()
	skill_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	skill_scroll.follow_focus=true
	skill_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(skill_scroll)
	if developing:
		var bar := skill_scroll.get_v_scroll_bar()
		for item in [["scroll","253b48"],["grabber","68b9b2"],["grabber_highlight","91e2d4"],["grabber_pressed","d5fff4"]]:
			var style := StyleBoxFlat.new()
			style.bg_color=Color(item[1])
			style.set_content_margin(SIDE_LEFT,4.5)
			style.set_content_margin(SIDE_RIGHT,4.5)
			bar.add_theme_stylebox_override(item[0],style)
	var skill_list:=Skills.new()
	skill_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if developing:
		var scroll_inset := MarginContainer.new()
		scroll_inset.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		scroll_inset.add_theme_constant_override("margin_right",8)
		skill_scroll.add_child(scroll_inset)
		scroll_inset.add_child(skill_list)
	else:
		skill_scroll.add_child(skill_list)
	skill_list.training=developing
	skill_list.request_upgrade=stage_rating
	skill_list.request_prestige=confirm_prestige
	skill_list.request_perk=open_perks
	skill_list.configure(profile,caption,CareerSession.creating or developing,update_profile)
	skill_lists.append(skill_list)

func has_ball_controls() -> bool:
	return false

func build_ball_controls(_host: VBoxContainer) -> void:
	pass

func screen_title() -> String:
	if developing: return "PLAYER DEVELOPMENT"
	return "WARDROBE" if CareerSession.outfitting else "CREATE ATHLETE" if CareerSession.creating else "CREATE PLAYER"

func screen_subtitle() -> String:
	if not developing: return ""
	var details: Array[String]=[str(profile.name),"%d fans"%CareerSession.fans(),"Team chemistry %d"%CareerSession.team_chemistry()]
	for badge: String in CareerSession.data.get_value("badges",CareerSession.athlete_id,[]): details.append(badge)
	return "    /    ".join(details)

func initial_profile() -> Dictionary:
	if CareerSession.outfitting or developing: return Profile.clean(CareerSession.profile())
	if CareerSession.creating: return CareerSession.base_profile()
	return StorySession.draft.duplicate(true) if StorySession.creating_story else Profile.load_profile()

const SLOTS := {"Head": ["Headwear", "Sunglasses"], "Chest": ["Top", "Jersey length", "Jersey fit", "Underlayer", "Left shoulder", "Right shoulder"], "Shorts": ["Shorts design", "Leg sleeves"], "Shoes": ["Shoe model", "Shoe cut", "Shoe design", "Shoe color","Sock height","Sock color"], "Left shoulder": ["Left shoulder"], "Left hand": ["Left hand"], "Left quad": ["Left quad"], "Left knee": ["Left knee"], "Left calf": ["Left calf"], "Left ankle": ["Left ankle", "Sock height", "Sock color"], "Right shoulder": ["Right shoulder"], "Right hand": ["Right hand"], "Right quad": ["Right quad"], "Right knee": ["Right knee"], "Right calf": ["Right calf"], "Right ankle": ["Right ankle", "Sock height", "Sock color"]}
const SLOT_BONES := ["Head", "spine_03", "pelvis", "ball_r", "upperarm_l", "hand_l", "thigh_l", "calf_l", "calf_l", "foot_l", "upperarm_r", "hand_r", "thigh_r", "calf_r", "calf_r", "foot_r"]
var step := 0
var wardrobe_slot := ""
var creator_controls: VBoxContainer
var measurement_sliders:Dictionary={}
var syncing_measurements:=false
var pad_keyboard:ConfirmationDialog
var preview_paused:=false
var play_toggle:Button
var hotspots:Array[Button]=[]
var grooming:=""
var body_view:Dictionary={}
var camera_blend:Tween

func build_controls(controls: VBoxContainer) -> void:
	creator_controls=controls
	profile=Profile.clean(profile)
	profile.age=clampi(profile.age,16,18)
	if not profile.has("jersey_number"): profile.jersey_number=7
	if CareerSession.outfitting: step=1
	render_step()

func render_step() -> void:
	var controls := creator_controls
	var editing_build := step==0 and grooming.is_empty()
	for pane in rating_panels: pane.visible=editing_build
	back_button.text="Back to attributes" if not grooming.is_empty() else ("Wardrobe overview" if step==1 and not wardrobe_slot.is_empty() else ("Back to hair and face" if step==1 and not CareerSession.outfitting else "Back"))
	for child in controls.get_children():
		controls.remove_child(child)
		child.queue_free()
	for child in creator_footer.get_children():
		creator_footer.remove_child(child)
		child.queue_free()
	for marker in hotspots:
		preview.remove_child(marker)
		marker.queue_free()
	hotspots.clear()
	if step==1 and grooming.is_empty():
		for region in SLOTS:
			var marker:=button(region,change_slot.bind(region))
			preview.add_child(marker)
			marker.custom_minimum_size=Vector2.ZERO
			marker.add_theme_font_size_override("font_size",13)
			marker.size=marker.get_combined_minimum_size()
			hotspots.append(marker)
	measurement_sliders.clear()
	first_name_field=null
	save_button=null
	if not grooming.is_empty():
		render_grooming(controls)
		return
	if not CareerSession.outfitting: MenuPresentation.section_label(controls,"%d of 3"%([1,3][step]))
	controls.add_child(label("Wardrobe" if step==1 else "Physical traits",26))
	match step:
		0: build_traits(controls)
		1:
			add_attribute(controls,"Jersey number","jersey_number",-1,99,profile.jersey_number)
			if wardrobe_slot.is_empty():
				var regions:=GridContainer.new()
				regions.columns=2
				controls.add_child(regions)
				for region in SLOTS:
					if region.ends_with("shoulder"): continue
					var region_button:=button(region,change_slot.bind(region))
					regions.add_child(region_button)
				regions.get_child(0).grab_focus()
			else:
				wardrobe_options(controls)

	var advance := button("Equip wardrobe" if CareerSession.outfitting else ("Create athlete" if step==1 else "Next   /   Hair and face"),advance_step)
	MenuPresentation.ActionIcons.apply(advance,"check" if step==1 else "forward")
	creator_footer.add_child(advance)
	save_button=advance
	save_button.disabled=str(profile.name).strip_edges().is_empty() or ((CareerSession.creating or CareerSession.outfitting) and remaining_points()<0)
	if step==0: first_name_field.grab_focus()

func build_traits(controls: VBoxContainer) -> void:
	if step==0:
		first_name_field=add_text(controls,"First name","first_name",32)
		add_text(controls,"Last name","last_name",32)
		add_attribute(controls,"Age","age",16,18,profile.age)
		add_text(controls,"Hometown","hometown",64)
		add_country(controls)
	controls.add_child(label("Hitting hand",16))
	var hands := HBoxContainer.new()
	var choices := ButtonGroup.new()
	controls.add_child(hands)
	for hand in ["Left","Right"]:
		var choice:=button(hand,func():
			profile.handedness=hand
			update_profile())
		choice.toggle_mode=true
		choice.button_group=choices
		choice.accessibility_name=hand+" hitting hand"
		choice.add_theme_constant_override("icon_max_width",18)
		choice.toggled.connect(func(selected:bool):
			choice.icon=MenuPresentation.ActionIcons.texture("check") if selected else null)
		hands.add_child(choice)
		choice.set_pressed_no_signal(profile.handedness==hand)
		if choice.button_pressed: choice.icon=MenuPresentation.ActionIcons.texture("check")
	add_attribute(controls,"Height","height_cm",60,84,profile.height_cm/2.54)
	add_attribute(controls,"Wingspan (in)","wingspan_in",48,96,profile.wingspan_in)
	for caption in Profile.MEASUREMENTS:
		var field: Array=Profile.MEASUREMENTS[caption]
		add_attribute(controls,caption,field[0],field[1],field[2],profile[field[0]])
	if step==0 and not CareerSession.creating:
		add_choice(controls,"Natural position","position",Profile.POSITIONS)

func pause_preview(paused:bool) -> void:
	preview_paused=paused
	if preview_player: preview_player.animator.speed_scale=0. if paused else 1.
	if play_toggle: play_toggle.text="Play" if paused else "Pause"

func open_grooming() -> void:
	body_view={"focus":view_focus,"distance":view_distance,"yaw":orbit_yaw,"pitch":orbit_pitch,"paused":preview_paused}
	grooming="Hair"
	pause_preview(true)
	var rig:Skeleton3D=preview_player.skeleton
	var head:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)
	shift_camera(head+Vector3.UP*.09,.76,.13,.04)
	render_step()

func shift_camera(focus:Vector3,distance:float,yaw:float,pitch:float) -> void:
	if camera_blend: camera_blend.kill()
	camera_blend=create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	camera_blend.tween_property(self,"view_focus",focus,.25)
	camera_blend.tween_property(self,"view_distance",distance,.25)
	camera_blend.tween_property(self,"orbit_yaw",yaw,.25)
	camera_blend.tween_property(self,"orbit_pitch",pitch,.25)
	camera_blend.chain().tween_callback(update_camera)

func close_grooming() -> void:
	preview_player.apply_profile(preview_profile())
	grooming=""
	pause_preview(body_view.paused)
	shift_camera(body_view.focus,body_view.distance,body_view.yaw,body_view.pitch)
	render_step()
	if step==0: save_button.grab_focus()

func render_grooming(controls:VBoxContainer) -> void:
	MenuPresentation.section_label(controls,"2 of 3")
	controls.add_child(label("Hair and face",27))
	var advance:=button("Next   /   Wardrobe",func(): step=1; close_grooming())
	MenuPresentation.ActionIcons.apply(advance,"forward")
	creator_footer.add_child(advance)
	var categories:=GridContainer.new()
	categories.columns=2
	controls.add_child(categories)
	for category in ["Skin tone","Eyes","Hair","Hair color","Eyebrows","Eyebrow color","Beard","Moustache","Facial hair color"]:
		var tab:=button(category,func():
			grooming=category
			render_step())
		tab.toggle_mode=true
		tab.set_pressed_no_signal(category==grooming)
		categories.add_child(tab)
	controls.add_child(HSeparator.new())
	var grid:=GridContainer.new()
	grid.columns=1 if grooming=="Hair" else 2
	controls.add_child(grid)
	if grooming=="Eyes":
		for field in Profile.EYE_SHAPE:
			add_attribute(controls,Profile.EYE_SHAPE[field],field,-100,100,profile[field])
		measurement_sliders["eye_opening"].grab_focus()
		return
	var choices:Array=Profile.SKIN_TONES.keys() if grooming=="Skin tone" else ["Natural"]+Profile.HAIR_MESHES.keys()+Profile.ImportedWardrobe.HAIR.keys() if grooming=="Hair" else (Profile.HAIR_COLORS.keys() if grooming.ends_with("color") else Profile.KIT_CHOICES[grooming])
	var group:=ButtonGroup.new()
	for choice in choices:
		var tile:=button(str(choice),func():
			profile[grooming]=choice
			update_profile())
		var show_choice:=func():
			if not is_instance_valid(preview_player) or not tile.is_inside_tree() or grooming.is_empty(): return
			var sample:=profile.duplicate()
			sample[grooming]=choice
			preview_player.apply_profile(sample)
		tile.focus_entered.connect(show_choice)
		tile.mouse_entered.connect(show_choice)
		tile.button_group=group
		tile.toggle_mode=true
		tile.custom_minimum_size.y=43
		if grooming=="Skin tone": tile.icon=MenuPresentation.color_chip(Profile.SKIN_TONES[choice])
		if grooming.ends_with("color"):
			tile.icon=MenuPresentation.color_chip(Profile.HAIR_COLORS[choice])
		grid.add_child(tile)
		tile.set_pressed_no_signal(choice==profile[grooming])
		if tile.button_pressed: tile.grab_focus()

func wardrobe_options(controls: VBoxContainer) -> void:
	controls.add_child(label(wardrobe_slot,22))
	for key in SLOTS[wardrobe_slot]:
		if key in ["Shoe cut","Shoe design"] and profile["Shoe model"]!="Team": continue
		if key.ends_with("shoulder") and profile.Underlayer!="Custom sleeves": continue
		controls.add_child(label("Eyewear" if key=="Sunglasses" else key,16))
		var grid:=GridContainer.new()
		grid.columns=2
		controls.add_child(grid)
		for choice in Profile.KIT_CHOICES[key]:
			var item:=button(str(choice),func():
				profile[key]=choice
				if key=="Underlayer" and choice!="Custom sleeves":
					profile["Left shoulder"]="Team"
					profile["Right shoulder"]="Team"
				update_profile()
				render_step()
				for tile in controls.find_children("*","Button",true,false):
					if tile.get_meta("choice","")==str(key)+"/"+str(choice): tile.grab_focus())
			item.set_meta("choice",str(key)+"/"+str(choice))
			item.toggle_mode=true
			item.set_pressed_no_signal(profile[key]==choice)
			grid.add_child(item)
	if wardrobe_slot.ends_with(" hand") and profile[wardrobe_slot]=="Custom tape":
		var wraps: Dictionary=profile.hand_wraps[wardrobe_slot.get_slice(" ",0)]
		for digit in Profile.TAPE_DIGITS:
			var row:=HBoxContainer.new()
			controls.add_child(row)
			var caption:=label(digit,15)
			caption.custom_minimum_size.x=70
			row.add_child(caption)
			var shared:=ButtonGroup.new()
			for amount in 3:
				var choice:=button(["Off","Single","Double"][amount],func():
					wraps[digit]=amount
					update_profile())
				choice.custom_minimum_size.x=47
				choice.toggle_mode=true
				choice.button_group=shared
				row.add_child(choice)
				choice.set_pressed_no_signal(wraps[digit]==amount)
		for option in Profile.TAPE_PAIRS.keys()+Profile.TAPE_EXTRAS:
			var toggle:=CheckButton.new()
			toggle.text=option
			toggle.button_pressed=wraps[option]
			toggle.toggled.connect(func(enabled: bool):
				wraps[option]=enabled
				update_profile())
			controls.add_child(toggle)

func change_slot(slot: String) -> void:
	wardrobe_slot="Chest" if slot.ends_with("shoulder") else slot
	render_step()
	for tile in creator_controls.find_children("*","Button",true,false):
		if tile.has_meta("choice"): tile.grab_focus(); break

func advance_step() -> void:
	if CareerSession.outfitting:
		if CareerSession.equip(profile): open_menu()
	elif step==0: open_grooming()
	else: confirm_save()

var countries:Dictionary={}
func add_country(host:VBoxContainer) -> void:
	if countries.is_empty():
		var file:=FileAccess.open("res://assets/countries/countries.txt",FileAccess.READ)
		file.get_csv_line()
		while not file.eof_reached():
			var row:=file.get_csv_line()
			if row.size()==2: countries[row[0]]=row[1]
	host.add_child(label("Country",16))
	var choose:=button(countries.get(profile.country,"Choose country"),func(): pick_country())
	host.add_child(choose)
	if countries.has(profile.country):
		choose.icon=MenuPresentation.country_flag(profile.country)

func pick_country() -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title="Choose country"
	dialog.ok_button_text="Select country"
	add_child(dialog)
	var list:=ItemList.new()
	list.custom_minimum_size=Vector2(360,350)
	dialog.add_child(list)
	var codes:=countries.keys()
	for code in codes: list.add_item(countries[code])
	list.select(maxi(0,codes.find(profile.country)))
	dialog.confirmed.connect(func():
		profile.country=codes[list.get_selected_items()[0]]
		update_profile()
		render_step()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	list.item_activated.connect(func(_i): dialog.confirmed.emit(); dialog.hide())
	dialog.popup_centered()
	list.ensure_current_is_visible.call_deferred()
	list.grab_focus()

func add_text(host: VBoxContainer,caption: String,key: String,limit: int) -> LineEdit:
	host.add_child(label(caption,16))
	var field := LineEdit.new()
	field.text=profile[key]
	field.max_length=limit
	field.set_meta("field_title",caption.to_lower())
	host.add_child(field)
	field.text_changed.connect(func(value):
		profile[key]=value
		if key=="first_name" or key=="last_name":
			profile.name=Profile.full_name(profile.first_name,profile.last_name)
		update_profile())
	return field

func add_choice(host: VBoxContainer,caption: String,key: String,choices: Array) -> void:
	host.add_child(label(caption,16))
	var picker := OptionButton.new()
	for choice in choices:
		var price := 0
		if key in Profile.KIT_CHOICES and (CareerSession.creating or CareerSession.outfitting):
			var owned := CareerSession.inventory() if CareerSession.outfitting else []
			price=CareerSession.gear_price(key,choice,owned)
		if price:
			picker.add_icon_item(MenuPresentation.ActionIcons.texture("vp"),"%s   %d"%[choice,price])
		else:
			picker.add_item(str(choice))
	picker.select(choices.find(profile[key]))
	host.add_child(picker)
	picker.item_selected.connect(func(i):
		var previous: Variant=profile[key]
		profile[key]=choices[i]
		if (CareerSession.creating or CareerSession.outfitting) and remaining_points()<0:
			profile[key]=previous
			picker.select(choices.find(previous))
		update_profile())
	if key in Profile.KIT_CHOICES and (CareerSession.creating or CareerSession.outfitting):
		picker.get_popup().about_to_popup.connect(func():
			var owned := CareerSession.inventory() if CareerSession.outfitting else []
			var budget := remaining_points()+CareerSession.gear_price(key,profile[key],owned)
			for i in choices.size(): picker.set_item_disabled(i,CareerSession.gear_price(key,choices[i],owned)>budget))

func measurement(caption: String,key: String,value: int) -> String:
	if key=="jersey_number" and value==-1: return "Jersey number   00"
	if key=="height_cm": return "Height   %d in   (%d ft %d in)" % [value,value/12,value%12]
	return "%s   %d" % [caption,value]

func add_attribute(parent: VBoxContainer, caption: String, key: String, minimum: int, maximum: int, initial: float) -> void:
	var heading := label(measurement(caption,key,roundi(initial)),16)
	parent.add_child(heading)
	var slider := HSlider.new()
	slider.scrollable=false
	slider.min_value=minimum
	slider.max_value=maximum
	slider.step=1
	slider.value=initial
	parent.add_child(slider)
	measurement_sliders[key]=slider
	if Profile.BUILD_HELP.has(key):
		slider.accessibility_name=caption
		slider.custom_minimum_size.y=23
		var transparent := StyleBoxEmpty.new()
		for style in ["slider","grabber_area","grabber_area_highlight"]:
			slider.add_theme_stylebox_override(style,transparent)
		var bar := MenuPresentation.rating_bar(slider,slider)
		bar.show_behind_parent=true
		bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		MenuPresentation.stat_help(slider,heading,caption,func(): return Profile.build_note(key,profile))
	slider.value_changed.connect(func(value: float):
		heading.text=measurement(caption,key,int(value))
		change_measurement(key,value))

func change_measurement(key: String, value: float) -> void:
	var stored := value*2.54 if key=="height_cm" else value
	if syncing_measurements:
		profile[key]=stored
		return
	var old_inches:=float(profile.height_cm)/2.54
	var follow_span:=absf(profile.wingspan_in-old_inches)<.51
	var follow_mass:=absf(profile.weight_lb-Profile.natural_weight(old_inches))<.51
	var follow_reach:=absf(profile.reach_in-Profile.natural_reach(old_inches,profile.wingspan_in))<.51
	var previous_rules:=Profile.build_rules(profile) if not skill_lists.is_empty() and Profile.BUILD_HELP.has(key) else {}
	profile[key]=stored
	syncing_measurements=true
	if key=="height_cm":
		if follow_mass: measurement_sliders.weight_lb.value=Profile.natural_weight(value)
		if follow_span: measurement_sliders.wingspan_in.value=value
	if key in ["height_cm","wingspan_in"] and follow_reach:
		measurement_sliders.reach_in.value=Profile.natural_reach(profile.height_cm/2.54,profile.wingspan_in)
	syncing_measurements=false
	if not previous_rules.is_empty():
		var current_rules := Profile.build_rules(profile)
		var affected := previous_rules.keys().filter(func(skill): return previous_rules[skill]!=current_rules[skill])
		for skill_list in skill_lists: skill_list.highlight(affected)
	update_profile()

func confirm_save() -> void:
	if not CareerSession.creating or remaining_points()<=0:
		save_player()
		return
	var dialog:=ConfirmationDialog.new()
	dialog.title="Unspent volleyball points"
	dialog.dialog_text="Create this athlete and keep the remaining balance?"
	var remaining := HBoxContainer.new()
	remaining.alignment=BoxContainer.ALIGNMENT_CENTER
	dialog.add_child(remaining)
	MenuPresentation.vp_amount(remaining,str(remaining_points()),20)
	dialog.ok_button_text="Create athlete"
	add_child(dialog)
	dialog.confirmed.connect(func():
		save_player()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()

func save_player() -> void:
	SchoolHeadshots.request(profile)
	if CareerSession.creating:
		if CareerSession.create_athlete(profile):
			CareerSession.enter_origin = false
			CareerSession.choose_start_position = true
			CareerSession.creating = false
			CareerSession.athlete_menu = true
			MenuPresentation.load_scene("res://scenes/story.tscn")
		return
	if StorySession.creating_story:
		if StorySession.save_new(profile) == OK:
			MenuPresentation.load_scene("res://scenes/story_animations.tscn")
		else: show_save_error()
	else:
		if Profile.save_profile(profile) == OK: open_menu()
		else: show_save_error()

func show_save_error() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Player save failed"
	dialog.dialog_text = "Unable to save player."
	dialog.ok_button_text = "Close"
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func build_development_preview(viewport:SubViewport) -> void:
	# Present the editable ratings before constructing the animated player.
	await get_tree().process_frame
	await MenuPresentation.painted()
	if not viewport.is_inside_tree(): return
	build_preview(viewport)
	if preview_paused: pause_preview(true)

func build_preview(viewport: SubViewport) -> void:
	var started:=Time.get_ticks_usec()
	var world := Node3D.new()
	viewport.add_child(world)
	light_preview_stage(world)
	build_preview_stage(world)
	var stage_ready:=Time.get_ticks_usec()
	preview_player = preload("res://scripts/volleyball_player.gd").new()
	preview_player.name = "PreviewPlayer"
	preview_player.position.y = 0.04
	preview_player.apply_profile(preview_profile())
	world.add_child(preview_player)
	var actor_ready:=Time.get_ticks_usec()
	apply_preview_kit()
	preview_camera = Camera3D.new()
	preview_camera.name = "PreviewCamera"
	preview_camera.fov = 38.0
	preview_camera.near = 0.05
	preview_camera.far = 50
	stage_camera = {"yaw":orbit_yaw,"pitch":orbit_pitch,"distance":view_distance,"focus":view_focus}
	preview_camera.current = true
	world.add_child(preview_camera)
	update_camera()
	if developing:
		InteractionTrace.record("development_preview",{"stage_ms":(stage_ready-started)*.001,"athlete_ms":(actor_ready-stage_ready)*.001,"kit_ms":(Time.get_ticks_usec()-actor_ready)*.001})

func preview_profile() -> Dictionary:
	if not developing: return profile
	var appearance:=profile.duplicate()
	var world:Dictionary=CareerSession.data.get_value("seasons",CareerSession.athlete_id,{})
	CareerSession.Season.apply_match_brand(appearance,world,world.get("players",{}).get("user",{}))
	appearance.scouting_id="career:"+CareerSession.athlete_id
	return appearance

func apply_preview_kit() -> void:
	const Kit=preload("res://scripts/practice_kit.gd")
	if developing:
		var season:Dictionary=CareerSession.data.get_value("seasons",CareerSession.athlete_id,{})
		var club:Dictionary=season.get("teams",{}).get(season.get("user_team",""),{})
		if club.has("kit"):
			var jersey:Color=club.get("home_jersey",club.kit)
			preview_player.team_color=jersey
			Kit.apply(preview_player,false,0,false)
			Kit.match_uniform(preview_player,jersey,StorySession.club_kit_accent(club.kit,jersey))
			if not str(club.get("mark","")).is_empty():
				preview_player.shirt_fabric.set_shader_parameter("team_crest",preload("res://scripts/club_emblem.gd").texture(club.mark,club.kit))
			return
	Kit.apply(preview_player,false)

func light_preview_stage(world: Node3D) -> void:
	preload("res://scripts/preview_court.gd").add_preview_lighting(world)

func build_preview_stage(world: Node3D) -> void:
	var platform := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.8
	cylinder.bottom_radius = 0.8
	cylinder.height = 0.08
	platform.mesh = cylinder
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("304654")
	material.roughness = 0.9
	platform.material_override = material
	world.add_child(platform)

func handle_preview_input(event: InputEvent) -> void:
	if player_controls!=null and player_controls.active and not event is InputEventKey: return
	if event is InputEventKey and event.pressed:
		handle_keyboard(event)
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT: dragging=event.pressed
		if event.button_index == MOUSE_BUTTON_RIGHT: panning = event.pressed
		if event.pressed:
			preview.grab_focus()
			if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_view(0.9)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_view(1.1)
		preview.accept_event()
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			orbit_yaw-=event.relative.x*.008
			orbit_pitch=clampf(orbit_pitch+event.relative.y*.006,-.65,1.25)
			update_camera()
		elif panning:
			pan_view(event.relative)
		elif dragging:
			orbit_yaw -= event.relative.x*0.008
			orbit_pitch = clampf(orbit_pitch+event.relative.y*0.006,-0.15,1.35)
			update_camera()
		if panning or dragging: preview.accept_event()

func _process(delta: float) -> void:
	for i in hotspots.size():
		var rig:Skeleton3D=preview_player.skeleton
		var idx:=rig.find_bone(SLOT_BONES[i])
		if idx<0: continue
		var marker:=hotspots[i]
		var anchor:=rig.get_bone_global_pose(idx).origin
		var region:String=SLOTS.keys()[i]
		if region.ends_with("calf") or region.ends_with("quad"):
			var child:=rig.get_bone_children(idx)
			if not child.is_empty(): anchor=anchor.lerp(rig.get_bone_global_pose(child[0]).origin,.52)
		var pt:=preview_camera.unproject_position(rig.to_global(anchor))
		marker.position=pt-marker.size*.5+Vector2(-marker.size.x*.55 if region.begins_with("Right") else marker.size.x*.55 if region.begins_with("Left") else 0.,16 if region=="Shoes" else 0.)
	if not grooming.is_empty() and not Input.get_connected_joypads().is_empty():
		var device:int=Input.get_connected_joypads()[0]
		var stick:=Vector2(Input.get_joy_axis(device,JOY_AXIS_RIGHT_X),Input.get_joy_axis(device,JOY_AXIS_RIGHT_Y))
		if stick.length()>.18:
			orbit_yaw-=stick.x*delta*2.8
			orbit_pitch=clampf(orbit_pitch+stick.y*delta*1.8,-.65,1.25)
			update_camera()
	if camera_blend and camera_blend.is_running(): update_camera()
	if player_controls!=null:
		player_controls.step(delta)
		if player_controls.active: return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return
	if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_META): return
	var direction := Vector2(
		float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)))
	pan_camera(direction,delta)

func camera_pan_delta(direction: Vector2, delta: float, speed: float) -> Vector3:
	var right := preview_camera.global_basis.x
	var forward := -preview_camera.global_basis.z
	right.y = 0
	forward.y = 0
	return (right.normalized()*direction.x+forward.normalized()*direction.y)*speed*delta

func pan_camera(direction: Vector2, delta: float) -> void:
	if direction.length_squared()<0.001: return
	var speed := clampf(view_distance*0.45,1.0,30.0)
	view_focus += camera_pan_delta(direction.normalized(),delta,speed)
	view_focus.x = clampf(view_focus.x,-pan_limits.x,pan_limits.x)
	view_focus.z = clampf(view_focus.z,-pan_limits.z,pan_limits.z)
	update_camera()

func pan_view(pixels: Vector2) -> void:
	view_focus += (-preview_camera.global_basis.x*pixels.x+preview_camera.global_basis.y*pixels.y)*view_distance*0.0015
	view_focus.x = clampf(view_focus.x,-pan_limits.x,pan_limits.x)
	view_focus.y = clampf(view_focus.y,-0.2,pan_limits.y)
	view_focus.z = clampf(view_focus.z,-pan_limits.z,pan_limits.z)
	update_camera()

func zoom_view(factor: float) -> void:
	view_distance = clampf(view_distance*factor,.22,max_view_distance)
	if creator_controls and preview_player:
		var rig:Skeleton3D=preview_player.skeleton
		var face:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)+Vector3.UP*.085
		view_focus=face.lerp(Vector3(0,.98,0),smoothstep(.6,3.8,view_distance))
	update_camera()

func set_view(yaw: float) -> void:
	reset_view()
	orbit_yaw = yaw
	update_camera()

func reset_view() -> void:
	orbit_yaw = stage_camera.get("yaw",0.0)
	orbit_pitch = stage_camera.get("pitch",0.12)
	view_distance = stage_camera.get("distance",3.8)
	view_focus = stage_camera.get("focus",Vector3(0,0.98,0))
	update_camera()

func update_camera() -> void:
	if not preview_camera: return
	preview_camera.position = view_focus+Vector3(sin(orbit_yaw)*cos(orbit_pitch),sin(orbit_pitch),cos(orbit_yaw)*cos(orbit_pitch))*view_distance
	preview_camera.look_at(view_focus)

func panel() -> PanelContainer:
	var result := PanelContainer.new()
	var style := MenuPresentation.box(Color("122330"),Color("407370"),2)
	for edge in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: style.set_content_margin(edge,1)
	result.add_theme_stylebox_override("panel",style)
	return result

func label(text: String, size: int) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size",size)
	return result

func button(text: String, action: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size = Vector2(80,38)
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.pressed.connect(action)
	return result

func remaining_points() -> int:
	if CareerSession.outfitting: return CareerSession.balance()-CareerSession.gear_cost(profile,CareerSession.inventory())
	var budgets := CareerSession.creation_budgets(profile)
	if budgets.x<0 or budgets.y<0: return mini(budgets.x,budgets.y)
	return budgets.x+budgets.y-CareerSession.gear_cost(profile,[])

func update_profile() -> void:
	var uses_points := CareerSession.creating or CareerSession.outfitting or developing
	var points := remaining_points() if uses_points else 0
	if not uses_points:
		if StorySession.creating_story: StorySession.draft = Profile.clean(profile)
		elif not creator_controls: Profile.save_profile(profile)
	if is_instance_valid(save_button): save_button.disabled = profile.name.strip_edges().is_empty() or points<0
	refresh_skills()
	if is_instance_valid(preview_player): preview_player.apply_profile(preview_profile())

func refresh_skills() -> void:
	var budgets:=CareerSession.creation_budgets(profile) if CareerSession.creating else Vector2i.ZERO
	var wallet:=CareerSession.balance()-training_cost if developing else 0
	for i in skill_lists.size(): skill_lists[i].refresh(wallet if developing else budgets[i],staged_training)
	for i in skill_budgets.size(): skill_budgets[i].text=str(wallet if developing else budgets[i])
	if developing:
		development_wallet.text=str(wallet)
		confirm_training_button.text="Hold to confirm  ·  %d"%training_cost if training_cost>0 else "Confirm"
		confirm_training_button.icon=preload("res://scripts/xbox_controls.gd").glyph("Y") if training_cost>0 else null
		confirm_training_button.add_theme_constant_override("icon_max_width",20)
		confirm_training_button.disabled=staged_training.is_empty()

func stage_rating(skill: String, direction: int) -> void:
	var edits := staged_training.duplicate()
	var level := int(edits.get(skill,0))+direction
	if level<=0: edits.erase(skill)
	else: edits[skill]=level
	var quote := CareerSession.training_quote(edits)
	if quote.is_empty(): return
	staged_training=edits
	training_cost=quote.cost
	profile.merge(quote.profile,true)
	update_profile()

func commit_training() -> void:
	if not CareerSession.confirm_training(staged_training): return
	staged_training.clear()
	training_cost=0
	refresh_development()

const POSITION_LABELS := ["Setter","Outside hitter 1","Outside hitter 2","Opposite","Middle blocker 1","Middle blocker 2","Libero"]

func build_hand_picker(header: HBoxContainer) -> void:
	var picker := OptionButton.new()
	picker.name="HandPicker"
	picker.accessibility_name="Hitting hand"
	picker.tooltip_text="Hitting hand"
	picker.custom_minimum_size=Vector2(150,44)
	picker.size_flags_horizontal=Control.SIZE_SHRINK_END
	const HANDS := ["Right","Left"]
	for hand in HANDS: picker.add_item(hand+"-handed")
	picker.select(HANDS.find(str(profile.handedness)))
	picker.disabled=CareerSession.saved_career_data!=null
	header.add_child(picker)
	picker.item_selected.connect(func(index: int):
		if CareerSession.switch_handedness(HANDS[index]):
			profile.handedness=HANDS[index]
			update_profile()
		else: picker.select(HANDS.find(str(profile.handedness))))

func build_position_picker(header: HBoxContainer) -> void:
	var picker := OptionButton.new()
	picker.name="PositionPicker"
	picker.accessibility_name="Position"
	picker.custom_minimum_size=Vector2(190,44)
	picker.size_flags_horizontal=Control.SIZE_SHRINK_END
	for text in POSITION_LABELS: picker.add_item(text)
	picker.select(CareerSession.SCRIMMAGE_ROLES.find(str(CareerSession.season_world().players.user.role)))
	picker.disabled=CareerSession.position_locked()
	picker.tooltip_text="Finish your saved match to change position" if picker.disabled else "Position"
	header.add_child(picker)
	picker.item_selected.connect(func(index: int):
		if CareerSession.switch_position(CareerSession.SCRIMMAGE_ROLES[index]):
			profile.position=CareerSession.SCRIMMAGE_ROLES[index]
		else:
			picker.select(CareerSession.SCRIMMAGE_ROLES.find(str(CareerSession.season_world().players.user.role))))

func open_perks(skill: String, slot: int) -> void:
	var picker := preload("res://scripts/perk_picker.gd").new()
	add_child(picker)
	picker.open(skill,slot,training_cost,refresh_development)

func refresh_development() -> void:
	var quote := CareerSession.training_quote(staged_training)
	profile.merge(quote.get("profile",Profile.clean(CareerSession.profile())),true)
	update_profile()

func confirm_prestige(skill: String) -> void:
	if not staged_training.is_empty(): return
	var dialog:=ConfirmationDialog.new()
	dialog.title="Prestige "+Profile.rating_label(skill)
	dialog.dialog_text=("Restart vertical jump at %.0f inches?"%(Profile.MAX_VERTICAL*.5) if skill=="vertical_in" else "Restart this skill at 50?")+ "\n\n+1 equipped perk slot for this skill"
	if skill!="vertical_in":
		dialog.dialog_text+="\n+2 skill cap"
	else:
		dialog.dialog_text+="\nVertical jump cap stays at %d inches."%Profile.MAX_VERTICAL
	dialog.ok_button_text="Prestige"
	add_child(dialog)
	dialog.confirmed.connect(func():
		if CareerSession.prestige_skill(skill):
			refresh_development()
			var sound:=AudioStreamPlayer.new()
			sound.stream=preload("res://assets/audio/achievement_chime.wav")
			sound.volume_db=-8.
			add_child(sound)
			sound.finished.connect(sound.queue_free)
			sound.play()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()

func open_menu() -> void:
	if developing:
		CareerSession.developing=false
		MenuPresentation.load_scene("res://scenes/story.tscn")
		return
	if not grooming.is_empty():
		close_grooming()
		return
	if step==1 and not wardrobe_slot.is_empty():
		change_slot("")
		return
	if CareerSession.outfitting:
		CareerSession.outfitting=false
		MenuPresentation.load_scene("res://scenes/story.tscn")
		return
	if creator_controls and step==1:
		step=0
		open_grooming()
		return
	if CareerSession.creating:
		CareerSession.creating = false
		MenuPresentation.load_scene("res://scenes/story.tscn")
		return
	if StorySession.creating_story:
		StorySession.cancel_creation()
		MenuPresentation.load_scene("res://scenes/story.tscn")
	else: MenuPresentation.load_scene("res://scenes/main.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed: handle_keyboard(event)

func handle_keyboard(event: InputEventKey) -> void:
	if player_controls!=null and player_controls.handle_key(event):
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_ESCAPE: open_menu()
		KEY_R,KEY_F: reset_view()
		KEY_PLUS,KEY_EQUAL,KEY_KP_ADD: zoom_view(0.9)
		KEY_MINUS,KEY_KP_SUBTRACT: zoom_view(1.1)
		KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
			var direction := Vector2.ZERO
			if event.keycode == KEY_LEFT: direction.x = -1
			if event.keycode == KEY_RIGHT: direction.x = 1
			if event.keycode == KEY_UP: direction.y = -1
			if event.keycode == KEY_DOWN: direction.y = 1
			if event.shift_pressed: pan_view(direction*20)
			else:
				orbit_yaw -= direction.x*0.12
				orbit_pitch = clampf(orbit_pitch+direction.y*0.08,-0.15,1.35)
				update_camera()
		_: return
	get_viewport().set_input_as_handled()

func edit_draft(action:String,draft:Label,letters:Array[Button],limit:int) -> void:
	match action:
		"Shift":
			var lower:=letters[0].text=="A"
			for letter in letters: letter.text=letter.text.to_lower() if lower else letter.text.to_upper()
		"Space": draft.text=(draft.text+" ").left(limit)
		"Backspace": draft.text=draft.text.left(maxi(0,draft.text.length()-1))
		"Clear": draft.text=""

func edit_with_controller(field:LineEdit) -> void:
	if is_instance_valid(pad_keyboard): return
	var dialog:=ConfirmationDialog.new()
	pad_keyboard=dialog
	dialog.title="Edit "+str(field.get_meta("field_title","text"))
	dialog.ok_button_text="Done"
	dialog.get_cancel_button().text="Cancel"
	add_child(dialog)
	var content:=VBoxContainer.new()
	dialog.add_child(content)
	var draft:=Label.new()
	draft.text=field.text
	content.add_child(draft)
	var grid:=GridContainer.new()
	grid.columns=10
	content.add_child(grid)
	var letters:Array[Button]=[]
	for character in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-'.":
		var key:=Button.new()
		key.text=character
		key.custom_minimum_size=Vector2(42,38)
		grid.add_child(key)
		letters.append(key)
		key.pressed.connect(func(): draft.text=(draft.text+key.text).left(field.max_length))
	var actions:=HBoxContainer.new()
	content.add_child(actions)
	for caption in ["Shift","Space","Backspace","Clear"]:
		var key:=Button.new()
		key.text=caption
		actions.add_child(key)
		key.pressed.connect(edit_draft.bind(caption,draft,letters,field.max_length))
	for i in letters.size():
		var below:=letters[i+10] if i+10<letters.size() else actions.get_child(mini(i%10*4/10,3)) as Button
		letters[i].focus_neighbor_bottom=letters[i].get_path_to(below)
	for key in actions.get_children():
		key.focus_neighbor_bottom=key.get_path_to(dialog.get_ok_button())
	dialog.get_ok_button().focus_neighbor_top=dialog.get_ok_button().get_path_to(actions.get_child(0))
	dialog.confirmed.connect(func():
		field.text=draft.text
		field.text_changed.emit(field.text))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
			field.grab_focus())
	dialog.window_input.connect(func(event:InputEvent):
		if event is InputEventJoypadButton and event.pressed and event.button_index==preload("res://scripts/xbox_controls.gd").physical(JOY_BUTTON_START):
			dialog.set_input_as_handled()
			dialog.confirmed.emit()
			dialog.hide())
	dialog.popup_centered()
	letters[0].grab_focus()

func _input(event: InputEvent) -> void:
	if is_instance_valid(pad_keyboard): return
	if event is InputEventJoypadButton and event.is_action_pressed("ui_cancel"):
		open_menu()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.is_action_pressed("ui_accept"):
		var field:=get_viewport().gui_get_focus_owner() as LineEdit
		if field and creator_controls and creator_controls.is_ancestor_of(field) and not (field.get_parent() is SpinBox):
			get_viewport().set_input_as_handled()
			edit_with_controller(field)
			return
	if event is InputEventKey and event.keycode in [KEY_F1,KEY_F2] and player_controls!=null:
		handle_keyboard(event)
