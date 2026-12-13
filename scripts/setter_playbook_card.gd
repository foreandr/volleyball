extends PanelContainer

const Plays := preload("res://scripts/setter_playbook.gd")
const Flight := preload("res://scripts/pass_flight.gd")
const RouteColors := [Color("ffd181"),Color("8cf2ca"),Color("8fbfff"),Color("e5abff")]

var editor := Label.new()
var title := Label.new()
var labels: Array[Label]=[]
var cards: Array[Button]=[]
var profile := Control.new()
var court := Control.new()
var game: Node3D
var paths: Array[Dictionary]=[]
var origin := Plays.DefaultOrigin
var refresh_in := 0.
var drawn_revision := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left=-382
	offset_right=-20
	offset_top=-282
	offset_bottom=-67
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	add_theme_stylebox_override("panel",MenuPresentation.box(Color("0c1b2cec"),Color("68d7bd"),3))
	var column := VBoxContainer.new()
	add_child(column)
	title.add_theme_font_size_override("font_size",16)
	column.add_child(title)
	var row := HBoxContainer.new()
	column.add_child(row)
	for i in Plays.Names.size():
		var button := Button.new()
		button.text=Plays.Names[i]
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.focus_mode=Control.FOCUS_NONE
		button.toggle_mode=true
		button.add_theme_font_size_override("font_size",13)
		button.pressed.connect(select.bind(i))
		row.add_child(button)
		cards.append(button)
	editor.add_theme_font_size_override("font_size",14)
	column.add_child(editor)
	court.custom_minimum_size.y=65.
	court.mouse_filter=Control.MOUSE_FILTER_IGNORE
	court.clip_contents=true
	column.add_child(court)
	court.draw.connect(draw_court)
	profile.custom_minimum_size.y=68.
	profile.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(profile)
	profile.draw.connect(draw_profile)
	var speeds := GridContainer.new()
	speeds.columns=2
	speeds.add_theme_constant_override("h_separation",8)
	column.add_child(speeds)
	for ink in RouteColors:
		var label := Label.new()
		label.add_theme_font_size_override("font_size",12)
		label.add_theme_color_override("font_color",ink)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		speeds.add_child(label)
		labels.append(label)
	hide()

func select(choice: int) -> void:
	if is_instance_valid(game): game.manual.select_play(choice)

func update_view(match_game: Node3D, delta: float) -> void:
	game=match_game
	var manual = game.manual
	var ready: bool = game.phase==game.Phase.READY and game.service_team==1
	var possession: bool = game.phase==game.Phase.LIVE and game.receiving_team==0 and game.flight_kind in ["serve","free","pass"]
	var audible: bool=manual!=null and game.match_clock<manual.play_signal_until+1.6
	var display: bool = not game.replay.active and manual!=null and manual.can_call_play() and (ready or possession or audible)
	visible=display
	if not display:
		refresh_in=0.
		return
	refresh_in-=delta
	if refresh_in>0. and drawn_revision==manual.play_revision: return
	refresh_in=.12
	drawn_revision=manual.play_revision
	origin=manual.forecast_set_origin()
	var in_system := Plays.in_system(origin)
	title.text="%s   ·   %s"%[Plays.Names[manual.play_choice],"In system" if in_system else "Out of system"]
	for i in cards.size(): cards[i].set_pressed_no_signal(i==manual.play_choice)
	editor.visible=manual.play_choice==0
	if editor.visible:
		var slot:int=manual.tempo_slot
		editor.text="← →  %s      ↑ ↓  T%d   ·   %s"%[["X Left","Y Middle","B Right","A Pipe"][slot],manual.base_tempos[slot],"Tempo" if in_system else "Next in system"]
		editor.add_theme_color_override("font_color",RouteColors[slot])
	paths.clear()
	for i in Plays.Routes.size():
		var hitter: int=game.manual_play_hitter(Plays.Routes[i])
		var label: String=["X · 4","Y · Middle","B · 2","A · Pipe"][i]
		if in_system and i==0 and manual.play_choice==1: label="X · Inside 4"
		if in_system and i==2 and manual.play_choice==2 and hitter>=0 and not game.is_back_row_opposite(hitter): label="B · 61"
		var selected:bool=editor.visible and manual.tempo_slot==i
		if selected: label="▶ "+label
		if hitter<0:
			labels[i].text=label+"  ·  —"
			continue
		var path: Dictionary=game.manual_play_trajectory(hitter,origin)
		path["color"]=RouteColors[i] if selected or not editor.visible else Color(RouteColors[i],.56)
		path["selected"]=selected
		path["from"]=game.players[hitter].position
		paths.append(path)
		var pace := (Vector3(path.pin)-origin).slide(Vector3.UP).length()/float(path.time)*3.6
		labels[i].text="%s   T%d · %d km/h"%[label,path.tempo,roundi(pace)]
	court.queue_redraw()
	profile.queue_redraw()

func court_pixel(p: Vector3, rect: Rect2) -> Vector2:
	return rect.position+Vector2((5.-p.x)*rect.size.x/10.,(4.-p.z)*rect.size.y/9.)

func draw_court() -> void:
	var rect := Rect2(8,4,court.size.x-16,57)
	var ink := Color("a0b9bd")
	court.draw_rect(rect,Color("682e28"))
	court.draw_rect(rect,ink,false,1.)
	court.draw_line(court_pixel(Vector3(5.,0.,1.),rect),court_pixel(Vector3(-5.,0.,1.),rect),ink,1.)
	court.draw_circle(court_pixel(origin,rect),3.,Color.WHITE)
	for path in paths:
		var target := court_pixel(path.pin,rect)
		var start := court_pixel(Vector3(path.from).clamp(Vector3(-5,0,-5),Vector3(5,9,4)),rect)
		var line := start.direction_to(target)
		court.draw_line(start,target,path.color,3.5 if path.selected else 2.,true)
		court.draw_polyline(PackedVector2Array([target-line.rotated(.48)*7.,target,target-line.rotated(-.48)*7.]),path.color,2.,true)
		court.draw_circle(start,2.,path.color)

func draw_profile() -> void:
	var rect := Rect2(8,3,profile.size.x-16,60)
	var upper := 4.8
	var extent := 7.
	for path in paths:
		upper=maxf(upper,float(path.apex)+.2)
		extent=maxf(extent,(Vector3(path.pin)-origin).slide(Vector3.UP).length()+.3)
	profile.draw_rect(rect,Color("112431"))
	for elevation: float in [2.5,3.5,4.5,5.5]:
		if elevation>=upper: continue
		var y := rect.end.y-(elevation-1.4)/(upper-1.4)*rect.size.y
		profile.draw_line(Vector2(rect.position.x,y),Vector2(rect.end.x,y),Color("304652"),1.)
	for path in paths:
		var end: Vector3=path.pin
		var duration: float=path.time
		var velocity := (end-origin)/duration+Vector3.UP*.5*Flight.GRAVITY*duration
		var distance := (end-origin).slide(Vector3.UP).length()
		var curve := PackedVector2Array()
		for i in 21:
			var fraction := i/20.
			var time := duration*fraction
			var height := origin.y+velocity.y*time-.5*Flight.GRAVITY*time*time
			curve.append(Vector2(rect.position.x+fraction*distance/extent*rect.size.x,rect.end.y-clampf((height-1.4)/(upper-1.4),0.,1.)*rect.size.y))
		profile.draw_polyline(curve,path.color,3.5 if path.selected else 2.,true)
		profile.draw_circle(curve[-1],3.,path.color)
