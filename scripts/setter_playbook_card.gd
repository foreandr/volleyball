extends PanelContainer

const Flight:=preload("res://scripts/pass_flight.gd")
const Plays := preload("res://scripts/setter_playbook.gd")

const RouteColors := [Color("ffd181"),Color("8cf2ca"),Color("8fbfff"),Color("e5abff")]

const Positions:=["X  Left","Y Middle","B  Right","A  Pipe"]
var cards: Array[Button]=[]
var last_zone:=-1
var court := Control.new()
var game: Node3D
var paths: Array[Dictionary]=[]
var origin := Plays.DefaultOrigin
var showing_release:=false
var pass_id:=-1
var jump_preview:=false
var contact_preview:=false
var refresh_in := 0.
var drawn_revision := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	z_index=15
	offset_left=-429
	offset_right=-10
	offset_top=-106
	offset_bottom=0
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	add_theme_stylebox_override("panel",MenuPresentation.box(Color("0c1b2c"),Color("68d7bd"),3))
	var column := VBoxContainer.new()
	add_child(column)
	var row := HBoxContainer.new()
	column.add_child(row)
	cards.resize(Plays.Routes.size())
	for i in Plays.DisplayOrder:
		var button := Button.new()
		button.clip_text=true
		button.text=Positions[i]
		button.add_theme_color_override("font_pressed_color",Color("0a1724"))
		button.add_theme_stylebox_override("pressed",MenuPresentation.box(RouteColors[i],RouteColors[i],2))
		button.custom_minimum_size=Vector2(92.,29.)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.focus_mode=Control.FOCUS_NONE
		button.toggle_mode=true
		button.add_theme_font_size_override("font_size",13)
		button.pressed.connect(select.bind(i))
		row.add_child(button)
		cards[i]=button
	court.custom_minimum_size.y=65.
	court.mouse_filter=Control.MOUSE_FILTER_IGNORE
	court.clip_contents=true
	column.add_child(court)
	court.draw.connect(draw_court)
	hide()

func select(choice: int) -> void:
	if is_instance_valid(game):
		game.manual.tempo_slot=choice
		game.manual.save_routes()
		game.manual.play_revision+=1

func update_view(match_game: Node3D, _delta: float) -> void:
	game=match_game
	var manual = game.manual
	var display:bool=not get_tree().paused and not game.replay.active and manual!=null and manual.playbook_enabled() and game.phase!=game.Phase.FINISHED
	if visible!=display: visible=display
	if not display:
		refresh_in=0.
		return
	# Freeze each pass forecast until the jump or contact changes.
	var next:=Plays.DefaultOrigin
	var released:Dictionary={}
	if game.phase==game.Phase.LIVE:
		if game.flight_kind=="pass" and game.rally_setter==0:
			var met:=is_finite(manual.set_met)
			var forecast:Vector3=manual.forecast_set_origin()
			if pass_id!=game.flight_number or jump_preview!=manual.set_jump or contact_preview!=met or refresh_in<=0. or Plays.in_system(forecast)!=Plays.in_system(origin) or forecast.distance_to(origin)>.08:
				pass_id=game.flight_number
				jump_preview=manual.set_jump
				contact_preview=met
				next=forecast
			else:
				next=origin
		elif game.flight_kind=="set" and game.replay.release_data.get("flight",-1)==game.flight_number:
			released=game.replay.release_data
			next=game.frames[0].to_local(released.start)
	var changed:=not origin.is_equal_approx(next) or showing_release!=(not released.is_empty())
	origin=next
	showing_release=not released.is_empty()
	if not changed and refresh_in>0. and drawn_revision==manual.play_revision and last_zone==game.setter_zones[0]: return
	refresh_in=1.
	drawn_revision=manual.play_revision
	last_zone=game.setter_zones[0]
	var slot:int=manual.tempo_slot
	var system:bool=Plays.in_system(origin)
	for i in cards.size():
		cards[i].text=Positions[i]+"  T"+str(manual.base_tempos[i])
		cards[i].set_pressed_no_signal(i==slot)
	paths.clear()
	for i in Plays.Routes.size():
		var stock:Vector3=[Vector3(4.25,0.,3.28),Vector3(origin.x+1.,0.,3.30),Vector3(-4.25,0.,3.2),Vector3(0.,0.,1.46)][i]
		var hitter:int=game.manual_play_hitter(Plays.Routes[i])
		var plan:Dictionary={}
		if hitter>=0:
			stock=game.manual_play_lane(hitter,origin)
			if i==slot: plan=game.manual_play_trajectory(hitter,origin)
		elif system: stock.x=manual.shifted_lane(i,stock.x)
		var start:Vector3=[Vector3(4.25,0.,-.8),Vector3(0.,0.,-.8),Vector3(-4.25,0.,-.8),Vector3(0.,0.,-4.)][i]
		if not plan.is_empty() and showing_release and game.attack_route_for(hitter)==released.get("route",""):
			plan.apex=released.apex
			plan.time=released.seconds
			plan.pin=game.frames[0].to_local(released.sent)
			stock=plan.pin
		paths.append({"plan":plan,"pin":stock,"from":start,"color":RouteColors[i] if i==slot else Color(RouteColors[i],.58),"selected":i==slot})
	court.queue_redraw()


func court_pixel(p: Vector3, rect: Rect2) -> Vector2:
	return rect.position+Vector2((5.-p.x)*rect.size.x/10.,(4.-p.z)*rect.size.y/9.)

func draw_court() -> void:
	var rect := Rect2(8,4,court.size.x*.55,57)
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
		if path.selected:
			court.draw_circle(target,5.,path.color,false,2.,true)
			court.draw_dashed_line(court_pixel(origin,rect),target,Color.WHITE,1.,4.)
			var plan:Dictionary=path.plan
			if plan.is_empty(): continue
			var graph:=Rect2(rect.end.x+10.,4.,court.size.x-rect.end.x-17.,57.)
			court.draw_rect(graph,Color("142e41"))
			var arc:=PackedVector2Array()
			for k in 25:
				var t:=k/24.
				var y:float=lerpf(origin.y,plan.pin.y,t)+.5*Flight.GRAVITY*plan.time*plan.time*t*(1.-t)
				arc.append(Vector2(graph.position.x+6.+t*(graph.size.x-12.),graph.end.y-4.-(graph.size.y-8.)*clampf((y-2.)/maxf(4.5,plan.apex-2.),0.,1.)))
			court.draw_polyline(arc,path.color,2.,true)
			court.draw_circle(arc[0],3.,Color.WHITE)
			court.draw_circle(arc[-1],4.,path.color)
