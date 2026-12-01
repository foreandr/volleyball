extends PanelContainer

var tracks:=OptionButton.new()
var included:=CheckButton.new()
var timeline:=HSlider.new()
var elapsed:=Label.new()
var duration:=Label.new()
var play_button:Button
var skips:Array[Button]=[]
var last_track:=-1
var dragging:=false
var updating_controls:=false
var refresh_in:=0.

func _ready() -> void:
	var player_style:=MenuPresentation.box(Color("102431"),Color("65d8bb"),2)
	player_style.content_margin_top=10
	player_style.content_margin_bottom=10
	add_theme_stylebox_override("panel",player_style)
	var panel:=VBoxContainer.new()
	panel.add_theme_constant_override("separation",7)
	add_child(panel)
	var header:=HBoxContainer.new()
	panel.add_child(header)
	tracks.name="Track"
	tracks.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tracks.custom_minimum_size.y=34
	header.add_child(tracks)
	included.text="In playlist"
	included.tooltip_text="Include this song in automatic playback."
	header.add_child(included)
	for i in MenuPresentation.MENU_PLAYLIST.size():
		tracks.add_item("")
		update_track_label(i)
	last_track=MenuPresentation.music_track
	tracks.select(maxi(0,last_track))
	tracks.item_selected.connect(func(index:int):
		MenuPresentation.select_music_track(index)
		update_controls())
	included.toggled.connect(func(on:bool):
		MenuPresentation.set_track_enabled(tracks.selected,on)
		update_track_label(tracks.selected)
		update_controls())
	var seek_row:=HBoxContainer.new()
	panel.add_child(seek_row)
	for label:Label in [elapsed,duration]:
		label.custom_minimum_size.x=48
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	seek_row.add_child(elapsed)
	timeline.name="Timeline"
	timeline.step=.1
	timeline.custom_minimum_size.y=24
	timeline.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	seek_row.add_child(timeline)
	seek_row.add_child(duration)
	timeline.drag_started.connect(func(): dragging=true)
	timeline.drag_ended.connect(func(changed:bool):
		dragging=false
		if changed: seek_selected(timeline.value))
	timeline.value_changed.connect(func(seconds:float):
		elapsed.text=format_time(seconds)
		if not dragging and not updating_controls: seek_selected(seconds))
	var transport:=HBoxContainer.new()
	transport.alignment=BoxContainer.ALIGNMENT_CENTER
	panel.add_child(transport)
	for seconds:int in [-100,-10]: add_skip(transport,seconds)
	play_button=add_button(transport,"Play",toggle_play)
	play_button.name="PlayPause"
	play_button.custom_minimum_size.x=105
	for seconds:int in [10,100]: add_skip(transport,seconds)
	update_controls()

func add_button(parent:Container,caption:String,action:Callable) -> Button:
	var item:=Button.new()
	item.custom_minimum_size=Vector2(72,34)
	item.text=caption
	item.pressed.connect(action)
	parent.add_child(item)
	return item

func add_skip(parent:Container,seconds:int) -> void:
	var button:=add_button(parent,"%+d s"%seconds,func():
		MenuPresentation.seek_music(MenuPresentation.music_position()+seconds)
		update_controls())
	skips.append(button)

func seek_selected(seconds:float) -> void:
	if not MenuPresentation.track_enabled(tracks.selected): return
	MenuPresentation.select_music_track(tracks.selected)
	MenuPresentation.seek_music(seconds)

func toggle_play() -> void:
	var current:=MenuPresentation.music_track==tracks.selected
	var playing:=current and MenuPresentation.music.playing and not MenuPresentation.music.stream_paused
	MenuPresentation.select_music_track(tracks.selected)
	MenuPresentation.set_music_user_paused(playing)
	update_controls()

func update_track_label(index:int) -> void:
	var title:String=MenuPresentation.MENU_PLAYLIST[index].title
	var suffix:="" if MenuPresentation.track_enabled(index) else "  ·  Off"
	tracks.set_item_text(index,"%d. %s%s"%[index+1,title,suffix])

func _process(delta:float) -> void:
	refresh_in-=delta
	if refresh_in>0.: return
	refresh_in=.1
	var active:=MenuPresentation.music_track
	if dragging: return
	if last_track!=active and tracks.selected==last_track and MenuPresentation.track_enabled(last_track) and active>=0:
		tracks.select(active)
	last_track=active
	update_controls()

func update_controls() -> void:
	var index:=tracks.selected
	var current:=index==MenuPresentation.music_track
	var on:=MenuPresentation.track_enabled(index)
	var length:=MenuPresentation.music_duration(index)
	included.set_pressed_no_signal(on)
	play_button.disabled=not on or not MenuPresentation.music_enabled
	play_button.tooltip_text="Turn on Menu soundtrack to play." if not MenuPresentation.music_enabled else ""
	var caption:="Pause" if current and MenuPresentation.music.playing and not MenuPresentation.music.stream_paused else "Play"
	if play_button.text!=caption:
		play_button.text=caption
		MenuPresentation.ActionIcons.apply(play_button)
	timeline.editable=current and on
	for button:Button in skips: button.disabled=not timeline.editable
	updating_controls=true
	timeline.max_value=maxf(1.,length)
	if not dragging:
		timeline.set_value_no_signal(MenuPresentation.music_position() if current else 0.)
	updating_controls=false
	elapsed.text=format_time(timeline.value)
	duration.text=format_time(length)

static func format_time(seconds:float) -> String:
	var whole:=maxi(0,floori(seconds))
	return "%d:%02d"%[whole/60,whole%60]
