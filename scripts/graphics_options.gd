extends RefCounted

static func build(sound_panel:Control) -> void:
	var presets:=video_choices(sound_panel,"Graphics quality",["Custom","Low","Mid","High"],0)
	var mode:=CheckButton.new()
	mode.text="Fullscreen"
	mode.button_pressed=sound_panel.get_window().mode in [Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]
	sound_panel.add_child(mode)
	var sizes:=video_choices(sound_panel,"Window resolution",["Maximized"],0)
	var available: Array[Vector2i]=[Vector2i.ZERO]
	var screen:=DisplayServer.window_get_current_screen()
	var usable:=DisplayServer.screen_get_usable_rect(screen).size
	for dimensions:Vector2i in StorySession.WINDOW_SIZES:
		if dimensions.x>usable.x or dimensions.y>usable.y-44: continue
		available.append(dimensions)
		sizes.add_item("%d × %d"%[dimensions.x,dimensions.y])
	sizes.select(maxi(0,available.find(StorySession.game_options.get_value("video","window_size",Vector2i.ZERO))))
	sizes.disabled=mode.button_pressed
	sizes.item_selected.connect(func(index:int):
		option("video","window_size",available[index])
		StorySession.apply_video_options())
	mode.toggled.connect(func(on:bool):
		option("video","fullscreen",on)
		sizes.disabled=on
		StorySession.apply_video_options())
	var render:=video_choices(sound_panel,"3D render resolution",["Automatic","80%","100% · Native","125% · Supersampled"],
		StorySession.RENDER_SCALES.find(StorySession.game_options.get_value("video","render_scale",0.)))
	render.item_selected.connect(func(index:int):
		option("video","render_scale",StorySession.RENDER_SCALES[index])
		StorySession.apply_render_quality(sound_panel.get_window()))
	var aliasing:=video_choices(sound_panel,"Anti-aliasing",["Automatic","Off","MSAA 2×","MSAA 4×"],
		StorySession.ANTIALIASING.find(StorySession.game_options.get_value("video","msaa",-1)))
	aliasing.item_selected.connect(func(index:int):
		option("video","msaa",StorySession.ANTIALIASING[index])
		StorySession.apply_render_quality(sound_panel.get_window()))
	var detail:=video_choices(sound_panel,"Distance detail",["Low","Mid","High"],2)
	var levels:=[4.,2.,1.]
	detail.select(maxi(0,levels.find(float(StorySession.game_options.get_value("video","lod_threshold",1.)))))
	var refresh:=func():
		var combinations:=[[1,1,0],[2,2,1],[2,3,2]]
		presets.select(combinations.find([render.selected,aliasing.selected,detail.selected])+1)
	refresh.call()
	detail.item_selected.connect(func(index:int):
		option("video","lod_threshold",levels[index])
		StorySession.apply_render_quality(sound_panel.get_window())
		refresh.call())
	render.item_selected.connect(func(_index:int): refresh.call())
	aliasing.item_selected.connect(func(_index:int): refresh.call())
	presets.item_selected.connect(func(index:int):
		if index==0:
			refresh.call()
			return
		render.select(1 if index==1 else 2)
		aliasing.select(index)
		detail.select(index-1)
		StorySession.game_options.set_value("video","render_scale",StorySession.RENDER_SCALES[render.selected])
		StorySession.game_options.set_value("video","msaa",StorySession.ANTIALIASING[aliasing.selected])
		option("video","lod_threshold",levels[detail.selected])
		StorySession.apply_render_quality(sound_panel.get_window()))
	presets.set_item_disabled(0,true)
	var sync:=CheckButton.new()
	sync.text="Vertical sync"
	sync.button_pressed=DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED
	sound_panel.add_child(sync)
	sync.toggled.connect(func(on:bool):
		option("video","vsync",on)
		StorySession.apply_video_options())
	display_toggle(sound_panel,"Show time","show_time")
	display_toggle(sound_panel,"Show FPS","show_fps")
	display_toggle(sound_panel,"Highlight ball contacts","block_highlight")

static func display_toggle(sound_panel:Control,caption:String,key:String) -> void:
	var toggle:=CheckButton.new()
	toggle.text=caption
	toggle.button_pressed=StorySession.game_options.get_value("video",key,true)
	toggle.toggled.connect(func(on:bool):
		option("video",key,on)
		GameRecording.apply_display_options())
	sound_panel.add_child(toggle)

static func video_choices(sound_panel:Control,caption:String,names:Array,index:int) -> OptionButton:
	var row:=HBoxContainer.new()
	sound_panel.add_child(row)
	var label:=Label.new()
	label.text=caption
	label.custom_minimum_size.x=206
	row.add_child(label)
	var choices:=OptionButton.new()
	for title:String in names: choices.add_item(title)
	choices.select(maxi(0,index))
	row.add_child(choices)
	return choices

static func option(group:String,key:String,value:Variant) -> void:
	StorySession.game_options.set_value(group,key,value)
	StorySession.save_options()

