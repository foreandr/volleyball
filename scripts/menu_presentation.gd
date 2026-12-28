extends Node

const BACKDROP = preload("res://assets/menu/court_identity.gdshader")
const ActionIcons = preload("res://scripts/menu_action_icons.gd")
const Dialogs = preload("res://scripts/menu_dialogs.gd")
const DEFAULT_MENU_CLICKS := 25.
const MENU_PLAYLIST := [
	{"title":"Acid House","artist":"Rare Audio","stream":preload("res://assets/menu/acid-house.mp3"),"end":176.37,"gain":-1.6,"bpm":128.,"beat_in":.12},
	{"title":"Cyberacid","artist":"Infraction","stream":preload("res://assets/menu/cyberacid.ogg"),"end":335.73,"gain":-8.1,"bpm":128.,"beat_in":.105},
	{"title":"4 AM","artist":"Infraction","stream":preload("res://assets/menu/four-am.ogg"),"end":189.23,"gain":-9.2,"bpm":135.,"beat_in":.015},
	{"title":"Acid House Mix","artist":"VSA","stream":preload("res://assets/menu/vsa-acid-house.mp3"),"end":0.,"gain":-1.3,"bpm":126.,"beat_in":.065},
	{"title":"EDM Party","artist":"","stream":preload("res://assets/menu/edm-party.mp3"),"end":0.,"gain":-4.,"bpm":118.,"beat_in":0.245},
	{"title":"Hard Techno","artist":"","stream":preload("res://assets/menu/hard-techno.mp3"),"end":0.,"gain":-4.,"bpm":160.,"beat_in":0.335},
	{"title":"Seeping Acid","artist":"","stream":preload("res://assets/menu/seeping-acid.mp3"),"end":0.,"gain":-4.,"bpm":130.,"beat_in":0.030},
	{"title":"Acid","artist":"Infraction","stream":preload("res://assets/menu/sport-acid.mp3"),"end":0.,"gain":-4.,"bpm":130.,"beat_in":0.205},
]
const CROSSFADE_BEATS := 16.
const PRACTICE_MUSIC_LEVEL := .60
const PRACTICE_MUSIC_FADE := .65
const SERVICE_WHISTLE_FADE := 3.0
const SERVICE_FADE_DELAY := .35
const MENU_SCENES := ["main","story","create","drills","formation_editor","iteration_lab"]
const PARENTS := {"Play":"Home","Offline":"Quick Play","Quick Play":"Home","Match setup":"Quick Play","Settings":"Home","Career":"Home","Load career":"Career","Create / Edit":"Home","Create player":"Create / Edit","Leagues":"Create / Edit","Teams":"Create / Edit","Coaches":"Create / Edit","Playbooks":"Create / Edit","Companies":"Create / Edit","Training camp":"Home","Iteration Lab":"Settings"}
var return_page := "Home"
var music := AudioStreamPlayer.new()
var incoming_music := AudioStreamPlayer.new()
var navigation := AudioStreamPlayer.new()
var current_help: PanelContainer
var reel_view := SubViewport.new()
var reel := VideoStreamPlayer.new()
var reel_surfaces := 0
var reel_slow_seconds := 0.
var reel_recovery_seconds := 0.
var highlights := preload("res://scripts/menu_highlights.gd").new()
var last_click := -100
var music_enabled := true
var menu_music_requested := false
var pause_music_requested := false
var music_track := -1
var incoming_music_track := -1
var disabled_music_tracks := PackedStringArray()
var music_user_paused := false
var music_cue := 0.
var soundtrack_audible:=false
var music_gain_db := -10.
var music_blend := 0.
var music_crossfading := false
var practice_music_mix := 0.
var practice_music_target := 0.
var break_music_gain:=1.
var break_music_active:=false
var point_music_active:=false
var point_music_fading:=false
var whistle_delay_left:=0.
var whistle_start_gain:=1.
var music_bus := -1
var speaker_bass_cut := AudioEffectHighPassFilter.new()
var speaker_filter := AudioEffectLowPassFilter.new()
var active_tweens := {}
var skin := Theme.new()
var overlay := CanvasLayer.new()
var ribbon := Polygon2D.new()
var wipe_tween: Tween
var dialog_scrim := ColorRect.new()
var visible_dialogs: Array[AcceptDialog] = []

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	refresh_menu_buttons()
	build_theme()
	reel_view.size=Vector2i(1280,720)
	reel_view.disable_3d=true
	reel_view.transparent_bg=true
	reel_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(reel_view)
	reel.expand=true
	reel.loop=false
	reel.volume_db=-80.
	reel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	reel_view.add_child(reel)
	add_child(highlights)
	highlights.configure(reel)
	reel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.theme=skin
	var dialog_layer := CanvasLayer.new()
	dialog_layer.layer=90
	add_child(dialog_layer)
	dialog_layer.add_child(dialog_scrim)
	dialog_scrim.color=Dialogs.SCRIM
	dialog_scrim.mouse_filter=Control.MOUSE_FILTER_IGNORE
	dialog_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog_scrim.hide()
	overlay.layer = 20
	add_child(overlay)
	overlay.add_child(ribbon)
	ribbon.color = Color("6df3ceaa")
	ribbon.hide()
	AudioServer.add_bus()
	music_bus=AudioServer.bus_count-1
	AudioServer.set_bus_name(music_bus,"Soundtrack")
	AudioServer.set_bus_send(music_bus,"Master")
	speaker_bass_cut.cutoff_hz=115.
	AudioServer.add_bus_effect(music_bus,speaker_filter)
	AudioServer.add_bus_effect(music_bus,speaker_bass_cut)
	AudioServer.set_bus_effect_enabled(music_bus,0,false)
	AudioServer.set_bus_effect_enabled(music_bus,1,false)
	for deck:AudioStreamPlayer in [music,incoming_music]:
		deck.bus=&"Soundtrack"
		add_child(deck)
		deck.finished.connect(advance_music.bind(deck))
	disabled_music_tracks=StorySession.game_options.get_value("audio","disabled_tracks",PackedStringArray())
	music_track=next_music_track(-1)
	if music_track>=0: load_music_track(music,music_track)
	add_child(navigation)
	navigation.stream=preload("res://assets/menu/navigation.wav")
	navigation.max_polyphony = 3
	set_navigation_level(StorySession.game_options.get_value("audio","menu_clicks",DEFAULT_MENU_CLICKS))
	get_viewport().gui_focus_changed.connect(menu_click)
	get_tree().node_added.connect(watch_control)
	set_music_level(StorySession.game_options.get_value("audio","music_level",65))
	music_enabled = StorySession.game_options.get_value("audio","menu_music",true)
	get_tree().scene_changed.connect(scene_entered)
	# The initial scene is installed at startup without a scene_changed signal.
	sync_scene_music.call_deferred()

func watch_control(node: Node) -> void:
	if node is AcceptDialog:
		node.theme=skin
		node.transparent_bg=true
		node.about_to_popup.connect(Dialogs.decorate.bind(node))
		node.visibility_changed.connect(dialog_visibility.bind(node))
		node.tree_exiting.connect(remove_visible_dialog.bind(node))
	elif node is PopupPanel:
		node.theme=skin
	if node is Control and not node.get_parent() is Control and node.theme==null:
		node.theme=skin
	if node is BaseButton:
		if node.get_class()=="Button" and not node.icon and not node.flat:
			ActionIcons.apply(node)
		if not node.mouse_entered.is_connected(menu_click.bind(node)): node.mouse_entered.connect(menu_click.bind(node))
		if not node.button_down.is_connected(menu_click.bind(node)): node.button_down.connect(menu_click.bind(node))

func dialog_visibility(dialog: AcceptDialog) -> void:
	if dialog.visible:
		if dialog not in visible_dialogs: visible_dialogs.append(dialog)
		dialog_scrim.show()
	else: remove_visible_dialog(dialog)

func remove_visible_dialog(dialog: AcceptDialog) -> void:
	visible_dialogs.erase(dialog)
	dialog_scrim.visible=not visible_dialogs.is_empty()

func menu_click(control: Control) -> void:
	if not control or not control.is_visible_in_tree(): return
	var now := Time.get_ticks_msec()
	if now-last_click<45: return
	last_click=now
	navigation.play()

func set_navigation_level(percent: float) -> void:
	navigation.volume_db = linear_to_db(percent/100.)

func set_music_level(percent: float) -> void:
	music_gain_db=-10.0+linear_to_db(percent/100.)
	update_music_mix()

func stat_help(control: Control,heading_control: Control,title: String,description: Variant,other_controls: Array[Control] = []) -> void:
	var card := PanelContainer.new()
	card.hide()
	card.z_index=100
	card.top_level=true
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style := box(Color("102330"),Color("73e1d2"),1)
	for edge in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]: style.set_content_margin(edge,14.)
	card.add_theme_stylebox_override("panel",style)
	overlay.add_child(card)
	control.tree_exiting.connect(card.queue_free,CONNECT_ONE_SHOT)
	control.visibility_changed.connect(card.hide)
	var body := Label.new()
	body.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x=250
	var refresh:=func():
		var copy:String=description.call() if description is Callable else str(description)
		body.text=title+"\n"+copy
	if control is Range: control.value_changed.connect(func(_v):
		if card.visible: refresh.call_deferred())
	card.add_child(body)
	var show_help := func():
		refresh.call()
		if is_instance_valid(current_help): current_help.hide()
		current_help=card
		card.reset_size()
		var bounds := control.get_viewport_rect().size-card.size-Vector2(8,8)
		var position := control.global_position+Vector2(control.size.x+12,-12)
		if position.x>bounds.x: position.x=heading_control.global_position.x-card.size.x-12.
		card.global_position=position.clamp(Vector2(8,8),bounds)
		card.show()
	control.item_rect_changed.connect(func():
		if card.visible and current_help==card: show_help.call_deferred())
	var targets: Array[Control]=[control]
	if heading_control!=control: targets.append(heading_control)
	targets.append_array(other_controls)
	for target in targets:
		if target is Label: target.mouse_filter=Control.MOUSE_FILTER_PASS
		if target.focus_mode!=Control.FOCUS_NONE:
			target.focus_entered.connect(show_help)
			target.focus_exited.connect(card.hide)
		if target is BaseButton:
			target.pressed.connect(func():
				if card.visible: show_help.call_deferred())
		target.mouse_entered.connect(show_help)
		target.mouse_exited.connect(card.hide)

func refresh_menu_buttons() -> void:
	for binding in [["ui_accept",JOY_BUTTON_A],["ui_cancel",JOY_BUTTON_B],["ui_close_dialog",JOY_BUTTON_B]]:
		for previous in InputMap.action_get_events(binding[0]):
			if previous is InputEventJoypadButton: InputMap.action_erase_event(binding[0],previous)
		bind_menu_button(binding[0],binding[1])

func bind_menu_button(action: StringName, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	if not InputMap.action_has_event(action,event):
		InputMap.action_add_event(action,event)

func attach_pause(host:Node) -> Control:
	var existing:=host.get_node_or_null("GameplayPause/Menu")
	if existing: return existing
	var layer:=CanvasLayer.new()
	layer.name="GameplayPause"
	layer.layer=15
	host.add_child(layer)
	var menu:=preload("res://scripts/tryout_pause.gd").new()
	menu.name="Menu"
	menu.configure(host,layer)
	return menu

func scene_entered() -> void:
	var current := get_tree().current_scene
	pause_music_requested=false
	if current and current.is_in_group("gameplay_pause"):
		attach_pause(current)
	var scene := current as Control
	if scene:
		scene.theme=skin
		reveal(scene)
		sweep()
	sync_scene_music()

func sync_scene_music() -> void:
	var current:=get_tree().current_scene
	var key := current.scene_file_path.get_file().get_basename() if current else ""
	if key!="story_animations":
		menu_music_requested=key in MENU_SCENES
	refresh_music()

func set_music(in_menu:bool) -> void:
	menu_music_requested=in_menu
	refresh_music()

func set_pause_music(paused:bool) -> void:
	pause_music_requested=paused
	refresh_music()

func refresh_music() -> void:
	var scene:=get_tree().current_scene
	var practice:=scene!=null and scene.is_in_group("practice_soundtrack")
	var gym_break:=scene!=null and scene.is_in_group("gym_break_soundtrack")
	break_music_active=gym_break
	point_music_active=scene!=null and scene.is_in_group("point_break_soundtrack") and not gym_break
	if not point_music_active: point_music_fading=false

	practice_music_target=1. if practice or gym_break or point_music_active else 0.
	var match_court:=scene!=null and scene.is_in_group("match_soundtrack_off")
	var replay_music := scene!=null and scene.is_in_group("replay_soundtrack")
	var postmatch:bool=scene!=null and scene.has_method("open_match_summary") and is_instance_valid(scene.match_summary) and scene.match_summary.visible
	match_court=match_court and not pause_music_requested and not postmatch and not replay_music and not gym_break and not point_music_active
	if music_bus>=0: AudioServer.set_bus_mute(music_bus,match_court)
	var audible:=not match_court and music_enabled and not music_user_paused and music_track>=0 and (postmatch or replay_music or practice or gym_break or point_music_active or menu_music_requested or pause_music_requested)
	if audible and (not soundtrack_audible or not music.playing or replay_music):
		break_music_gain=0.
		AudioServer.set_bus_volume_db(music_bus,-80.)
	soundtrack_audible=audible
	music.stream_paused=not audible
	incoming_music.stream_paused=not audible
	if audible and not music.playing:
		music.play(music_cue)
		if not point_music_active and announced_track!=music_track: announce_track(music_track)
		music_cue=0.

func step_practice_music(delta:float) -> void:
	if point_music_fading:
		var held:=minf(delta,whistle_delay_left)
		whistle_delay_left-=held
		break_music_gain=move_toward(break_music_gain,0.,whistle_start_gain*(delta-held)/SERVICE_WHISTLE_FADE)
		if break_music_gain<=0.:
			stop_point_music(get_tree().current_scene)
			return
	else:
		if practice_music_mix==practice_music_target and break_music_gain>=1.: return
		break_music_gain=move_toward(break_music_gain,1.,delta/1.5)
	var was_filtered:=practice_music_mix>0.
	practice_music_mix=move_toward(practice_music_mix,practice_music_target,delta/PRACTICE_MUSIC_FADE)
	var mix:=smoothstep(0.,1.,practice_music_mix)
	var replay_music:=get_tree().current_scene!=null and get_tree().current_scene.is_in_group("replay_soundtrack")
	var filtered:=practice_music_mix>0.
	speaker_filter.cutoff_hz=18000.*pow(3000./18000.,mix)
	speaker_bass_cut.cutoff_hz=lerpf(20.,115.,mix)
	AudioServer.set_bus_volume_db(music_bus,linear_to_db(maxf(.0001,smoothstep(0.,1.,break_music_gain))*(.78 if replay_music else (.35 if point_music_active else lerpf(1.,PRACTICE_MUSIC_LEVEL,mix)))))
	if filtered!=was_filtered:
		AudioServer.set_bus_effect_enabled(music_bus,0,filtered)
		AudioServer.set_bus_effect_enabled(music_bus,1,filtered)

func start_point_music(scene:Node) -> void:
	if scene!=get_tree().current_scene: return
	if not scene.is_in_group("point_break_soundtrack"): scene.add_to_group("point_break_soundtrack")
	if not music_enabled or music_user_paused:
		refresh_music()
		return
	# The paused deck already holds the next break. Seeking deep into a compressed
	# track here can stall the first dead-ball frame by hundreds of milliseconds.
	point_music_fading=false
	if not track_enabled(music_track):
		replace_music(next_music_track(music_track))
	else:
		refresh_music()

func fade_point_music() -> void:
	if point_music_active and not point_music_fading:
		whistle_delay_left=SERVICE_FADE_DELAY
		whistle_start_gain=break_music_gain
		point_music_fading=true

func stop_point_music(scene:Node) -> void:
	if scene and scene.is_in_group("point_break_soundtrack"):
		scene.remove_from_group("point_break_soundtrack")
		refresh_music()

func track_key(index:int) -> String:
	return MENU_PLAYLIST[index].stream.resource_path.get_file()

func track_enabled(index:int) -> bool:
	return index>=0 and index<MENU_PLAYLIST.size() and track_key(index) not in disabled_music_tracks

func next_music_track(index:int) -> int:
	var choices:Array[int]=[]
	for candidate in MENU_PLAYLIST.size():
		if candidate!=index and track_enabled(candidate): choices.append(candidate)
	if choices.is_empty(): return index if track_enabled(index) else -1
	return choices.pick_random()

var song_card:PanelContainer
var song_fade:Tween
var announced_track:=-1

func announce_track(index:int) -> void:
	if index<0: return
	if is_instance_valid(song_card): song_card.queue_free()
	if song_fade: song_fade.kill()
	announced_track=index
	song_card=PanelContainer.new()
	song_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.add_child(song_card)
	song_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	song_card.offset_left=-212
	song_card.offset_right=-20
	song_card.offset_top=18
	song_card.add_theme_stylebox_override("panel",box(Color("112635ef"),Color("6fdccb"),3))
	var lines:=VBoxContainer.new()
	song_card.add_child(lines)
	for key in ["title","artist"]:
		if str(MENU_PLAYLIST[index][key]).is_empty(): continue
		var line:=Label.new()
		line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		line.text=MENU_PLAYLIST[index][key]
		line.add_theme_font_size_override("font_size",17 if key=="title" else 14)
		lines.add_child(line)
	song_card.modulate.a=0.
	song_fade=create_tween()
	song_fade.tween_property(song_card,"modulate:a",1.,.35)
	song_fade.tween_interval(2.)
	song_fade.tween_property(song_card,"modulate:a",0.,.65)
	song_fade.tween_callback(song_card.queue_free)

func set_track_enabled(index:int, enabled:bool) -> void:
	if index<0 or index>=MENU_PLAYLIST.size() or track_enabled(index)==enabled: return
	var key:=track_key(index)
	if enabled: disabled_music_tracks.remove_at(disabled_music_tracks.find(key))
	else: disabled_music_tracks.append(key)
	StorySession.game_options.set_value("audio","disabled_tracks",disabled_music_tracks)
	StorySession.save_options()
	if music_track==index and not enabled: replace_music(next_music_track(index))
	elif index==incoming_music_track and not enabled: clear_crossfade()
	elif music_track<0 and enabled: replace_music(index)

func music_duration(index:int) -> float:
	if index<0 or index>=MENU_PLAYLIST.size(): return 0.
	var entry:Dictionary=MENU_PLAYLIST[index]
	var length:float=entry.stream.get_length()
	return minf(length,entry.end) if entry.end>0. else length

func music_position() -> float:
	return music.get_playback_position() if music.playing else music_cue

func select_music_track(index:int) -> void:
	if index!=music_track and track_enabled(index): replace_music(index)

func set_music_user_paused(paused:bool) -> void:
	music_user_paused=paused
	refresh_music()

func seek_music(seconds:float) -> void:
	if music_track<0: return
	clear_crossfade()
	var target:=clampf(seconds,0.,maxf(0.,music_duration(music_track)-.05))
	if music.playing and not music.stream_paused:
		break_music_gain=0.
		AudioServer.set_bus_volume_db(music_bus,-80.)
		music.seek(target)
	else:
		music.stop()
		music_cue=target
	refresh_music()

func replace_music(index:int,cue:=0.) -> void:
	announced_track=-1
	music.stop()
	clear_crossfade()
	music_track=index
	music_cue=cue
	if index>=0: load_music_track(music,index)
	else: music.stream=null
	update_music_mix()
	refresh_music()

func clear_crossfade() -> void:
	if not music_crossfading: return
	incoming_music.stop()
	music_crossfading=false
	incoming_music_track=-1
	music_blend=0.
	music.pitch_scale=1.
	incoming_music.pitch_scale=1.
	update_music_mix()

func load_music_track(deck:AudioStreamPlayer, index:int) -> void:
	deck.stream=MENU_PLAYLIST[index].stream

func step_music() -> void:
	if music_track<0 or not music.playing or music.stream_paused: return
	var remaining:=music_duration(music_track)-music.get_playback_position()
	if remaining<=0.:
		advance_music(music)
		return
	var outgoing_bpm:float=MENU_PLAYLIST[music_track].bpm
	var fade_length:=CROSSFADE_BEATS*60./outgoing_bpm
	var fade_elapsed:=fade_length-remaining
	if not music_crossfading:
		if fade_elapsed<0.: return
		incoming_music_track=next_music_track(music_track)
		if incoming_music_track<0: return
		music_crossfading=true
		load_music_track(incoming_music,incoming_music_track)
		update_music_mix()
		var next:Dictionary=MENU_PLAYLIST[incoming_music_track]
		incoming_music.play(next.beat_in+fade_elapsed)
	music_blend=clampf(fade_elapsed/fade_length,0.,1.)
	update_music_mix()

func update_music_mix() -> void:
	var angle:=music_blend*PI*.5
	var outgoing_gain:float=0. if music_track<0 else MENU_PLAYLIST[music_track].gain
	var incoming_gain:float=0. if incoming_music_track<0 else MENU_PLAYLIST[incoming_music_track].gain
	music.volume_db=music_gain_db+outgoing_gain+linear_to_db(maxf(.0001,cos(angle)))
	incoming_music.volume_db=music_gain_db+incoming_gain+linear_to_db(maxf(.0001,sin(angle)))

func advance_music(finished:AudioStreamPlayer) -> void:
	if finished!=music or music_track<0: return
	if not music_crossfading:
		replace_music(next_music_track(music_track))
		return
	var previous:=music
	music=incoming_music
	incoming_music=previous
	music_track=incoming_music_track
	announce_track(music_track)
	clear_crossfade()
	refresh_music()

const REPLAY_FREQUENCIES := ["Off","Rare","Standard","Frequent"]

func replay_frequency() -> int:
	return clampi(int(StorySession.game_options.get_value("match","replay_frequency",2)),0,REPLAY_FREQUENCIES.size()-1)

func warmup_option(host: Container) -> void:
	if not StorySession.CAREER_MATCH_WARMUP_ENABLED: return
	var skip := CheckButton.new()
	skip.text="Skip career match warm-up"
	skip.button_pressed=bool(StorySession.match_preference("skip_warmup",false))
	host.add_child(skip)
	skip.toggled.connect(func(value: bool): StorySession.save_match_preference("skip_warmup",value))

func replay_frequency_option(host:Container) -> void:
	var row:=HBoxContainer.new()
	host.add_child(row)
	var label:=Label.new()
	label.text="Automatic instant replay"
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var choices:=OptionButton.new()
	for title in REPLAY_FREQUENCIES: choices.add_item(title)
	choices.select(replay_frequency())
	choices.item_selected.connect(func(index:int):
		StorySession.game_options.set_value("match","replay_frequency",index)
		StorySession.save_options())
	row.add_child(choices)

func audio_options(host: Container) -> void:
	var feedback:=CheckButton.new()
	feedback.text="Coach feedback"
	feedback.button_pressed=StorySession.game_options.get_value("presentation","coach_feedback",true)
	feedback.toggled.connect(func(enabled):
		StorySession.game_options.set_value("presentation","coach_feedback",enabled)
		StorySession.save_options())
	host.add_child(feedback)
	var mute := CheckButton.new()
	mute.text="Mute game audio"
	mute.button_pressed=AudioServer.is_bus_mute(0)
	mute.toggled.connect(StorySession.set_game_muted)
	StorySession.game_mute_changed.connect(mute.set_pressed_no_signal)
	host.add_child(mute)
	var soundtrack := CheckButton.new()
	soundtrack.text="Soundtrack"
	soundtrack.button_pressed=music_enabled
	soundtrack.toggled.connect(func(enabled):
		music_enabled=enabled
		StorySession.game_options.set_value("audio","menu_music",enabled)
		StorySession.save_options()
		refresh_music())
	host.add_child(soundtrack)
	var tests:=[["Test spike sound",StorySession.play_hand_contact],["Test navigation sound",navigation.play]]
	for entry:Array in tests:
		var test:=Button.new()
		test.text=entry[0]
		test.pressed.connect(StorySession.play_audio_test.bind(entry[1]))
		host.add_child(test)

func attach_highlights(parent: Control) -> void:
	var film := TextureRect.new()
	film.add_to_group("menu_reel_surface")
	film.texture=reel_view.get_texture()
	film.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	film.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	film.mouse_filter=Control.MOUSE_FILTER_IGNORE
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(film)
	film.visibility_changed.connect(func():
		var visible_now:=film.is_visible_in_tree()
		if visible_now==bool(film.get_meta("counted",true)): return
		film.set_meta("counted",visible_now)
		if visible_now:
			reel_surfaces+=1
			refresh_reel_view()
			highlights.activate(true)
		else: release_highlights())
	reel_surfaces+=1
	if reel_surfaces==1:
		refresh_reel_view()
		highlights.activate(true)
	film.tree_exiting.connect(func():
		if film.get_meta("counted",true): release_highlights(),CONNECT_ONE_SHOT)

func refresh_reel_view() -> void:
	reel_view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE if reel_surfaces>0 and not reel.paused else SubViewport.UPDATE_DISABLED

func step_reel(delta:float) -> void:
	if reel_surfaces==0 or not highlights.running or (not reel.paused and not reel.is_playing()): return
	var fps:=InteractionTrace.display_fps
	if reel.paused:
		reel_recovery_seconds=reel_recovery_seconds+delta if fps>=56 else 0.
		if reel_recovery_seconds<5.: return
		reel_recovery_seconds=0.
		reel.paused=false
	else:
		reel_slow_seconds=reel_slow_seconds+delta if fps<50 else 0.
		if reel_slow_seconds<.65: return
		reel_slow_seconds=0.
		reel.paused=true
	refresh_reel_view()

func release_highlights() -> void:
	reel_surfaces -= 1
	if reel_surfaces == 0:
		highlights.activate(false)
		reel_view.render_target_update_mode = SubViewport.UPDATE_DISABLED

static func color_chip(color:Color) -> Texture2D:
	var sample:=Gradient.new()
	sample.colors=PackedColorArray([color,color])
	var chip:=GradientTexture2D.new()
	chip.gradient=sample
	chip.width=22
	chip.height=22
	return chip

func backdrop(parent: Control, hero: bool) -> void:
	parent.theme = skin
	if hero:
		var cover := TextureRect.new()
		cover.texture=preload("res://assets/menu/falcons_contact.jpg") if parent==loading_screen else preload("res://assets/menu/falcons_spike_windup.jpg")
		cover.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		cover.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		cover.mouse_filter=Control.MOUSE_FILTER_IGNORE
		cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		parent.add_child(cover)
		if parent!=loading_screen: attach_highlights(parent)
		var shade := ColorRect.new()
		shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var grade := ShaderMaterial.new()
		grade.shader=preload("res://assets/menu/court_scrim.gdshader")
		shade.material=grade
		parent.add_child(shade)
		return
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = BACKDROP
	material.set_shader_parameter("hero",hero)
	rect.material = material
	parent.add_child(rect)
	rect.resized.connect(func(): material.set_shader_parameter("viewport_size",rect.size))
	material.set_shader_parameter("viewport_size",rect.size)

func mount_menu(parent: Control, column: VBoxContainer) -> void:
	backdrop(parent,true)
	var center := CenterContainer.new()
	center.anchor_right = 0.56
	center.anchor_bottom = 1
	center.offset_left = 24
	center.offset_right = -12
	center.offset_top = 42
	center.name="MenuColumn"
	center.offset_bottom=-40
	parent.add_child(center)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	center.add_child(scroll)
	var fit := func():
		scroll.custom_minimum_size = Vector2(minf(float(center.get_meta("max_width",510)),center.size.x-20),maxf(180,center.size.y-34))
	center.resized.connect(fit)
	fit.call_deferred()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var align := MarginContainer.new()
	align.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	align.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(align)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation",7)
	align.add_child(column)
	column.set_meta("prompts",menu_footer(parent))
	column.set_meta("dock",center)
	column.set_meta("scroll",scroll)

func match_prompt_rail(parent: Control, footer: HFlowContainer) -> VBoxContainer:
	var rail:=PanelContainer.new()
	parent.add_child(rail)
	rail.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var fit_rail:=func(): fit_match_prompt_rail(rail,bool(rail.get_meta("serve_layout",false)))
	fit_rail.call()
	parent.resized.connect(fit_rail)
	rail.grow_vertical=Control.GROW_DIRECTION_BEGIN
	rail.offset_top=-55
	rail.offset_bottom=-14
	rail.add_theme_stylebox_override("panel",box(Color("091927e8"),Color("61cfb6"),2))
	var content:=VBoxContainer.new()
	rail.add_child(content)
	content.add_child(footer)
	footer.alignment=FlowContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("h_separation",13)
	return content

func fit_match_prompt_rail(rail:Control,serving:bool) -> void:
	var width:float=rail.get_parent().size.x
	rail.set_meta("serve_layout",serving)
	rail.anchor_right=0. if serving else 1.
	var inset:=maxf(12.,(width-980.)*.5)
	rail.offset_left=16. if serving else inset
	rail.offset_right=minf(465.,width-16.) if serving else -inset

func menu_footer(parent: Control, select_text:="Select", back_text:="Back") -> HBoxContainer:
	var strip := PanelContainer.new()
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top=-42
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel",box(Color("0a1623ed"),Color("63debd"),0))
	parent.add_child(strip)
	var prompts := HBoxContainer.new()
	prompts.add_theme_constant_override("separation",20)
	prompts.name="MenuPrompts"
	strip.add_child(prompts)
	menu_actions(prompts,select_text,back_text)
	return prompts

func menu_actions(prompts:HBoxContainer, select_text:String, back_text:String) -> void:
	for child in prompts.get_children():
		prompts.remove_child(child)
		child.queue_free()
	var xbox:=preload("res://scripts/xbox_controls.gd")
	for action in [[JOY_BUTTON_A,"Enter",select_text],[JOY_BUTTON_B,"Esc",back_text]]:
		var button:=Button.new()
		button.flat=true
		button.focus_mode=Control.FOCUS_NONE
		button.text=action[2]
		if xbox.keyboard_prompts(): button.text="%s   %s"%[action[1],action[2]]
		else: button.icon=xbox.GLYPHS["A" if action[0]==JOY_BUTTON_A else "B"]
		button.add_theme_constant_override("icon_max_width",28)
		prompts.add_child(button)
		button.pressed.connect(send_menu_input.bind(prompts,action[0]))

func send_menu_input(source:Control, key:JoyButton) -> void:
	var viewport:=source.get_viewport()
	var event:=InputEventJoypadButton.new()
	event.button_index=key
	event.pressed=true
	viewport.push_input(event)
	var released:=event.duplicate() as InputEventJoypadButton
	released.pressed=false
	viewport.push_input(released)

func section_label(host: Container, caption: String) -> Label:
	var label := Label.new()
	label.text=caption.to_upper()
	label.add_theme_font_size_override("font_size",14)
	label.add_theme_color_override("font_color",Color("76e4ca"))
	host.add_child(label)
	return label

func heading(column: VBoxContainer, route: String, title: String) -> void:
	var trail := PackedStringArray()
	var parent: String = PARENTS.get(route,"")
	while not parent.is_empty():
		trail.insert(0,parent.to_upper())
		parent = PARENTS.get(parent,"")
	if column.has_meta("dock"):
		var dock: Control=column.get_meta("dock")
		var wide := route in ["Quick Play","Match setup","Settings","Create / Edit","Leagues","Teams","Coaches","Playbooks","Companies"]
		dock.set_meta("max_width",1180 if wide else 510)
		dock.anchor_right=.96 if wide else .56
		var scroll: ScrollContainer=column.get_meta("scroll")
		scroll.set_deferred("scroll_vertical",0)
		var prompts: HBoxContainer=column.get_meta("prompts")
		menu_actions(prompts,"Select","Quit menu" if route=="Home" else "Back")
	var overline := Label.new()
	overline.text = "ANDRE FOREMAN'S" if route=="Home" else "   /   ".join(trail) if not trail.is_empty() else route.to_upper()
	overline.add_theme_font_size_override("font_size",14)
	overline.add_theme_color_override("font_color",Color("6de4d1"))
	column.add_child(overline)
	var label := Label.new()
	label.text = "VOLLEYBALL" if route=="Home" else title
	label.add_theme_font_override("font",skin.get_font("font","Button"))
	label.add_theme_font_size_override("font_size",68 if route=="Home" else 42)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	reveal(column)
	sweep()

func sweep(reverse := false) -> void:
	var area := get_viewport().get_visible_rect().size
	var lean := area.y*0.23
	ribbon.polygon = PackedVector2Array([Vector2(lean,0),Vector2(lean+8,0),Vector2(8,area.y),Vector2(0,area.y)])
	if wipe_tween: wipe_tween.kill()
	var start := -lean-10
	var finish := area.x+10
	ribbon.position.x = finish if reverse else start
	ribbon.show()
	wipe_tween = create_tween()
	wipe_tween.tween_property(ribbon,"position:x",start if reverse else finish,0.29).set_trans(Tween.TRANS_SINE)
	wipe_tween.tween_callback(ribbon.hide)

func reveal(item: Control) -> void:
	var id := item.get_instance_id()
	if active_tweens.has(id): active_tweens[id].kill()
	item.modulate.a = 0.30
	var tween := item.create_tween()
	active_tweens[id] = tween
	tween.tween_property(item,"modulate:a",1.,0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): active_tweens.erase(id))
	if not item.has_meta("menu_cleanup"):
		item.set_meta("menu_cleanup",true)
		item.tree_exiting.connect(func(): active_tweens.erase(id))

func box(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.border_width_left = width
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style

var country_flags:Dictionary={}

func country_flag(code:String) -> Texture2D:
	code=code.to_upper()
	if not country_flags.has(code):
		var archive:=ZIPReader.new()
		if archive.open("res://assets/countries/flags.zip")!=OK: return null
		var path:=code+".svg"
		if archive.file_exists(path):
			var img:=Image.new()
			if img.load_svg_from_string(archive.read_file(path).get_string_from_utf8(),.125)==OK:
				img.resize(36,27,Image.INTERPOLATE_LANCZOS)
				country_flags[code]=ImageTexture.create_from_image(img)
		archive.close()
	return country_flags.get(code)

func grade_color(grade:String) -> Color:
	match grade:
		"S","SS","SSS": return Color("ce96ff")
		"A": return Color("ffbc49")
		"B": return Color("80dfae")
		"C": return Color("f3ec70")
		"D": return Color("ff888c")
		"F": return Color.BLACK
	return Color.WHITE

func grade_badge(grade:String,diameter:int) -> Control:
	var mark:=preload("res://scripts/school_grade_mark.gd").new()
	mark.custom_minimum_size=Vector2.ONE*diameter
	mark.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mark.set_grade(grade)
	return mark

func vp_amount(host: Container, amount: String, font_size: int) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",5 if font_size < 24 else 10)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.add_child(row)
	var coin := TextureRect.new()
	coin.texture=ActionIcons.texture("vp")
	var icon_size := font_size + (8 if font_size >= 24 else 1)
	coin.custom_minimum_size=Vector2(icon_size,icon_size)
	coin.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	coin.modulate=Color("ffc96c")
	row.add_child(coin)
	var value := Label.new()
	value.text=amount
	value.add_theme_font_size_override("font_size",font_size)
	row.add_child(value)
	return value

func wallet(host: Container,amount: int) -> Label:
	var plate := PanelContainer.new()
	plate.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	plate.add_theme_stylebox_override("panel",box(Color("34291a"),Color("f3bb63"),4))
	host.add_child(plate)
	var balance := vp_amount(plate,str(amount),34)
	balance.modulate=Color("ffe1a0")
	return balance

func rating_bar(host: Control,slider: Range,value := 0,ceiling: Range = null) -> Control:
	var meter := Control.new()
	meter.custom_minimum_size.y=8
	meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.add_child(meter)
	meter.draw.connect(func():
		var amount := slider.ratio*20. if is_instance_valid(slider) else value/5.
		var limit := ceiling.ratio*20. if is_instance_valid(ceiling) else 20.
		var top := (meter.size.y-7.)*.5
		for i in 20:
			var unit := meter.size.x/20.
			var track := Rect2(i*unit,top,maxf(0.,unit-2.),7.)
			meter.draw_rect(track,Color("0e1a24") if ceiling else Color("29404c"))
			var available := track
			available.size.x*=clampf(limit-i,0.,1.)
			if ceiling: meter.draw_rect(available,Color("345766"))
			track.size.x*=clampf(amount-i,0.,1.)
			meter.draw_rect(track,Color("66d9bf").lerp(Color("ffd185"),i/19.))
		if ceiling:
			var mark:=clampf(meter.size.x*limit/20.,1.,meter.size.x-2.)
			meter.draw_line(Vector2(mark,top-2.),Vector2(mark,top+9.),Color("f4c574"),2.))
	if slider: slider.value_changed.connect(func(_v): meter.queue_redraw())
	if ceiling: ceiling.value_changed.connect(func(_v): meter.queue_redraw())
	return meter

func build_theme() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift","Segoe UI","sans-serif"])
	font.fallbacks=[preload("res://assets/menu/vp-glyph.fnt")]
	skin.default_font = font
	skin.default_font_size = 17
	var headline := SystemFont.new()
	headline.font_names=PackedStringArray(["Bahnschrift SemiCondensed","Bahnschrift","Segoe UI"])
	headline.fallbacks=font.fallbacks
	headline.font_weight=700
	skin.set_font("font","Button",headline)
	skin.set_stylebox("panel","PanelContainer",box(Color("10202cf5"),Color("43606d"),2))
	skin.set_stylebox("panel","Panel",box(Color("0d1925f5"),Color("43606d"),2))
	skin.set_stylebox("background","ProgressBar",box(Color("263742"),Color("344650"),0))
	skin.set_stylebox("fill","ProgressBar",box(Color("4cc8b0"),Color("8bead3"),0))
	for state in ["grabber_area","grabber_area_highlight"]:
		skin.set_stylebox(state,"HSlider",box(Color("4cc8b0"),Color("4cc8b0"),0))
	skin.set_stylebox("slider","HSlider",box(Color("273a46"),Color("273a46"),0))
	skin.set_color("font_focus_color","Button",Color("ffcf82"))
	skin.set_color("font_hover_color","Button",Color("ffcf82"))
	for kind in ["Button","OptionButton","CheckButton","MenuButton","ColorPickerButton"]:
		for state in ["normal","hover","pressed","disabled"]:
			var colors: Array = {"normal":["172e40","375268"],"hover":["24515a","61e4ce"],"pressed":["24655e","ffd285"],"disabled":["15212d","2b3843"]}[state]
			skin.set_stylebox(state,kind,box(Color(colors[0]),Color(colors[1]),3))
		var focus := StyleBoxFlat.new()
		focus.draw_center = false
		focus.border_color = Color("7cf4d8")
		focus.set_border_width_all(2)
		skin.set_stylebox("focus",kind,focus)
	skin.set_stylebox("panel","PopupMenu",box(Color("142c3d"),Color("59d7c4"),2))
	skin.set_stylebox("normal","LineEdit",box(Color("102331"),Color("43727a"),2))
	Dialogs.build_theme(skin)

# Sources: FIVB indoor and beach rules and histories, and Volleyball World serve and venue guides.
const FACTS := [
	"Volleyball was first called Mintonette.",
	"Indoor volleyball joined the Olympic programme at Tokyo 1964.",
	"Beach volleyball made its Olympic debut at Atlanta 1996.",
	"At Paris 2024, the beach volleyball court sat at the foot of the Eiffel Tower.",
	"At London 2012, beach volleyball was played on Horse Guards Parade.",
	"The six-player rule dates back to 1918.",
	"Volleyball's three-contact limit was introduced in 1922.",
	"The first volleyball World Championships were held in 1949 for men and 1952 for women.",
	"The first Snow Volleyball World Tour took place in 2019.",
	"A yellow, blue and white ball debuted at the 1998 indoor World Championships.",
	"An official indoor court measures 18 by 9 metres. The net divides it into two squares.",
	"A doubles beach court measures 16 by 8 metres, smaller in both directions than an indoor court.",
	"The indoor attack line is three metres from the centre line.",
	"On an indoor court, the back-right rotation spot is zone 1.",
	"When a receiving team wins the right to serve indoors, its rotation moves clockwise.",
	"A back-row attacker can take off behind the attack line and land in front of it.",
	"When a served ball brushes the net and crosses legally, the rally continues.",
	"A ball landing on a boundary line is in.",
	"A foot save is legal. The ball can rebound off any part of the body.",
	"A block touch leaves an indoor team with three more contacts.",
	"A block touch in beach doubles leaves just two more contacts.",
	"Blocking a serve is a fault.",
	"The antennas mark the sides of the normal crossing space above the net.",
	"The libero wears a contrasting jersey so officials can identify the defensive specialist.",
	"An indoor deciding fifth set is played to 15, with a two-point lead needed to win.",
	"In beach doubles, the first two sets go to 21 and the deciding set goes to 15.",
	"Beach doubles teams change ends every seven points in the first two sets and every five in the third.",
	"An official indoor volleyball weighs between 260 and 280 grams.",
	"Beach volleyballs use lower air pressure than indoor volleyballs.",
	"A float serve gets its unpredictable movement from striking the ball with little spin.",
	"An indoor server can move along the serving zone behind the end line to change the angle of the serve.",
	"Rally scoring awards a point on every rally, regardless of which side served."
]
const FACT_ART := {FACTS[3]:"res://assets/menu/paris_beach_court.svg"}
var fact_order := []
var last_fact := ""
var fact_history := ConfigFile.new()
var facts_loaded := false

func next_fact() -> String:
	if not facts_loaded:
		facts_loaded=true
		if fact_history.load("user://loading_facts.cfg")==OK:
			last_fact=fact_history.get_value("facts","last","")
			if fact_history.get_value("facts","size",0)==FACTS.size(): fact_order=fact_history.get_value("facts","indices",[])
	if fact_order.is_empty():
		fact_order = range(FACTS.size())
		fact_order.shuffle()
		if FACTS[fact_order.back()] == last_fact: fact_order.reverse()
	last_fact = FACTS[fact_order.pop_back()]
	fact_history.set_value("facts","last",last_fact)
	fact_history.set_value("facts","size",FACTS.size())
	fact_history.set_value("facts","indices",fact_order)
	fact_history.save("user://loading_facts.cfg")
	return last_fact

var match_lineup: VBoxContainer
var loading_screen: ColorRect
var loading_detail: Label
var fact_started_ms := 0
var dismiss_fact := false

func show_loading(destination: String, hold_court:=false) -> void:
	fact_started_ms = Time.get_ticks_msec()
	dismiss_fact = false
	var court_frame: Texture2D
	if hold_court and destination!="Match court": court_frame = capture_court_frame()
	loading_screen = ColorRect.new()
	loading_screen.modulate.a = 1.
	loading_screen.color = Color("112433")
	loading_screen.process_mode = Node.PROCESS_MODE_ALWAYS
	if destination=="Match court": overlay.layer=110
	overlay.add_child(loading_screen)
	loading_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if destination=="Match court":
		match_lineup=preload("res://scripts/match_loading_lineup.gd").new()
		loading_screen.add_child(match_lineup)
		loading_detail=match_lineup.status
		show_selected_match_rosters()
		return
	if hold_court:
		var cover := TextureRect.new()
		cover.texture = court_frame
		cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		loading_screen.add_child(cover)
		cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		backdrop(loading_screen,true)
	var center := CenterContainer.new()
	loading_screen.add_child(center)
	center.anchor_right=.55
	center.anchor_bottom=1.
	center.offset_left=24
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	center.add_child(column)
	section_label(column,"Up next")
	var title := Label.new()
	title.text = destination
	title.add_theme_font_size_override("font_size",48)
	column.add_child(title)
	var status_row:=HBoxContainer.new()
	status_row.add_theme_constant_override("separation",10)
	column.add_child(status_row)
	var wheel:=ColorRect.new()
	wheel.custom_minimum_size=Vector2(32,32)
	wheel.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	wheel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var material:=ShaderMaterial.new()
	material.shader=preload("res://scripts/loading_wheel.gdshader")
	wheel.material=material
	status_row.add_child(wheel)
	loading_detail = Label.new()
	loading_detail.text = "Loading…"
	loading_detail.add_theme_color_override("font_color",Color("73e1d2"))
	status_row.add_child(loading_detail)
	if hold_court: return
	var fact := Label.new()
	fact.text = next_fact()
	if FACT_ART.has(fact.text):
		var illustration := TextureRect.new()
		illustration.texture = load(FACT_ART[fact.text])
		illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		illustration.custom_minimum_size.y = clampf(center.size.y*0.24,70,190)
		column.add_child(illustration)
	fact.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fact.add_theme_font_size_override("font_size",21)
	column.add_child(fact)
	var fit := func(): fact.custom_minimum_size.x = clampf(center.size.x - 56,120,580)
	center.resized.connect(fit)
	fit.call()

func show_selected_match_rosters() -> void:
	var sizes:=[StorySession.offline_size,StorySession.offline_away_size]
	var roster:=StorySession.offline_roster
	var saved_sides:Array=[]
	if not CareerSession.season_fixture.is_empty():
		var path:=CareerSession.checkpoint_path(CareerSession.season_fixture)
		if FileAccess.file_exists(path):
			var checkpoint:=ConfigFile.new()
			if checkpoint.load(path)==OK:
				saved_sides=checkpoint.get_value("match","v1",{}).get("loading_rosters",[])
				# Older checkpoints get their cards from the restored court actors.
				if saved_sides.size()!=2: return
	if roster.size()!=sizes[0]+sizes[1]: return
	var rosters:=[[],[]]
	var clubs:=[{},{}]
	for side in 2:
		var venue_side:=1-side if StorySession.offline_controller==1 else side
		var club:Dictionary=StorySession.offline_clubs[venue_side].duplicate() if StorySession.offline_clubs.size()==2 else {}
		if not club.has("name"): club.name="Home" if venue_side==0 else "Away"
		if not club.has("kit"): club.kit=StorySession.kit_colors[venue_side]
		clubs[side]=club
		var start:int=0 if venue_side==0 else sizes[0]
		for slot in int(sizes[venue_side]):
			var profile:Dictionary=roster[start+slot].duplicate()
			profile.lineup_variant=venue_side*6+slot
			rosters[side].append(profile)
		if saved_sides.size()==2: rosters[side]=saved_sides[side]
	match_lineup.fill(rosters,clubs)

func populate_match_lineup(game:Node) -> void:
	if not is_instance_valid(match_lineup) or match_lineup.teams.get_child_count()>0: return
	var clubs:=[{},{}]
	for side in 2:
		var venue_side:int=side if game.venue_home_side==0 else 1-side
		if StorySession.offline_clubs.size()==2: clubs[side]=StorySession.offline_clubs[venue_side].duplicate()
		clubs[side]["name"]=game.side_names[side]
		if not clubs[side].has("kit"): clubs[side]["kit"]=game.players[game.first_on(side)].team_color
	match_lineup.fill(active_loading_rosters(game),clubs)

func active_loading_rosters(game:Node) -> Array:
	var rosters:=[[],[]]
	for side in 2:
		var venue_side:int=side if game.venue_home_side==0 else 1-side
		for offset in game.count_for(side):
			var index:int=game.first_on(side)+offset
			var actor=game.players[index]
			var profile:Dictionary=actor.base_attributes.duplicate()
			profile.lineup_variant=actor.get_meta("kit_variant",venue_side*6+offset)
			profile.name=actor.display_name
			if game.count_for(side)==6:
				profile.loading_position="L" if game.active_identities.get(index,-1)==6 else game.Formation.SHORT[game.lineup_role(index)]
			rosters[side].append(profile)
	return rosters

func court_load_stage(_value: float, caption: String) -> void:
	if not is_instance_valid(loading_screen): return
	loading_detail.text = caption
	if DisplayServer.get_name() != "headless": RenderingServer.force_draw(false)

func capture_court_frame() -> Texture2D:
	if DisplayServer.get_name() != "headless" and get_tree().root.is_visible():
		var frame := get_tree().root.get_texture().get_image()
		if frame != null and not frame.is_empty():
			return ImageTexture.create_from_image(frame)
	return preload("res://assets/menu/falcons_contact.jpg")

var repeat_direction := 0
var repeat_at := 0

func _process(_delta: float) -> void:
	step_practice_music(_delta)
	step_music()
	step_reel(_delta)
	var focus := get_viewport().gui_get_focus_owner()
	var direction := 0
	if focus and focus.is_visible_in_tree() and not is_instance_valid(loading_screen):
		for device in Input.get_connected_joypads():
			var axis := Input.get_joy_axis(device,JOY_AXIS_LEFT_Y)
			if Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_DOWN) or axis>.65: direction=1
			elif Input.is_joy_button_pressed(device,JOY_BUTTON_DPAD_UP) or axis<-.65: direction=-1
			if direction!=0: break
	var now := Time.get_ticks_msec()
	if direction!=repeat_direction:
		repeat_direction=direction
		repeat_at=now+360
	elif direction!=0 and now>=repeat_at:
		repeat_at=now+125
		var event := InputEventAction.new()
		event.action="ui_down" if direction>0 else "ui_up"
		event.pressed=true
		get_viewport().push_input(event)
		event.pressed=false
		get_viewport().push_input(event)

func _input(event: InputEvent) -> void:
	if is_instance_valid(loading_screen):
		if is_instance_valid(match_lineup):
			if event is InputEventMouseMotion: return
			if event is InputEventJoypadButton and event.button_index==preload("res://scripts/xbox_controls.gd").physical(JOY_BUTTON_A):
				match_lineup.hold_input("pad_%d"%event.device,event.pressed)
			if event is InputEventKey and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
				match_lineup.hold_input("key_%d"%event.keycode,event.pressed)
			if event.is_action_pressed("ui_down"): match_lineup.scroll.scroll_vertical+=80
			if event.is_action_pressed("ui_up"): match_lineup.scroll.scroll_vertical-=80
			if event is InputEventMouseButton:
				if event.button_index==MOUSE_BUTTON_LEFT and (not event.pressed or match_lineup.enter_button.get_global_rect().has_point(event.position)):
					match_lineup.hold_input("mouse",event.pressed)
				elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN: match_lineup.scroll.scroll_vertical+=60
				elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP: match_lineup.scroll.scroll_vertical-=60
		elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"): dismiss_fact = true
		get_viewport().set_input_as_handled()

func painted() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

func close_loading() -> void:
	loading_screen.hide()
	loading_screen.queue_free()
	loading_screen = null
	overlay.layer=20
	match_lineup=null

func load_stage(destination: String, build: Callable) -> void:
	if is_instance_valid(loading_screen): return
	show_loading(destination)
	await painted()
	if build.is_valid(): build.call()
	await painted()
	close_loading()

const DEVELOPMENT_SCENE:="res://scenes/create.tscn"
var development_requested:=false

func prepare_development() -> void:
	if not development_requested:
		development_requested=ResourceLoader.load_threaded_request(DEVELOPMENT_SCENE,"PackedScene")==OK

func load_scene(path: String) -> void:
	if StorySession.drill_preset.get("scene","") != path: StorySession.drill_preset.clear()
	if is_instance_valid(loading_screen): return
	if not CareerSession.practice_stage.is_empty():
		var lesson_path:="res://scenes/"+str(CareerSession.LESSON_SCENES[CareerSession.practice_stage])+".tscn"
		if path!=lesson_path: path="res://scenes/story.tscn"
	var key := path.get_file().get_basename()
	var names := {"offline_match":"Match court","main":"Main menu","story":"My Career","drills":"Drills","create":"Create player","setter_tryout":"Setter tryout","story_animations":"Court session","career_setting_lesson":"Setting drill"}
	if key=="create":
		if CareerSession.developing: names[key]="Player development"
		elif CareerSession.outfitting: names[key]="Wardrobe"
		elif CareerSession.creating: names[key]="Create athlete"
	var current:=get_tree().current_scene
	var chapters:Array=CareerSession.LESSON_SCENES.values()
	var from:=current.scene_file_path.get_file().get_basename() if current else ""
	var hold_court:=from in chapters and (key in chapters or key=="offline_match")
	show_loading(names.get(key,key.capitalize()),hold_court)
	var error:=OK
	if path==DEVELOPMENT_SCENE and development_requested:
		development_requested=false
	else:
		error=ResourceLoader.load_threaded_request(path,"PackedScene")
	await painted()
	if error == OK:
		var status := ResourceLoader.load_threaded_get_status(path)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			loading_detail.text = "Preparing court…" if key in chapters or key in ["offline_match","setter_tryout","story_animations","court"] else "Opening menu…"
			error = get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(path))
			if error == OK:
				await get_tree().scene_changed
				var opened:=get_tree().current_scene
				if opened and opened.has_signal("court_ready") and opened.building_court:
					await opened.court_ready
				loading_detail.text="Ready"
				if is_instance_valid(match_lineup):
					var previously_paused:=get_tree().paused
					get_tree().paused=true
					match_lineup.mark_ready()
					while not dismiss_fact: await get_tree().process_frame
					get_tree().paused=previously_paused
		else: error = ERR_CANT_OPEN
	if error != OK:
		push_error("Could not open "+path+": "+error_string(error))
		loading_detail.text = "Could not open this destination"
		if not hold_court: await get_tree().create_timer(1.5).timeout
	close_loading()
