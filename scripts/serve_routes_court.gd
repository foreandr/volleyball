extends Control

const Formation = preload("res://scripts/six_rotations.gd")
const PlayerRing = preload("res://scripts/tryout_player_ring.gd")
const INK := Color("deebef")
const SELECTED := Color("ffca76")
const ROUTES := ["left","middle","middle","pipe","right"]
var game:Node3D
var chosen := 0
var side := 0
var show_tempos := false

func _ready() -> void:
	custom_minimum_size.y=130
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func display(match_game:Node3D,selection:int,team_index:=0,tempos:=false) -> void:
	game=match_game
	chosen=selection
	side=team_index
	show_tempos=tempos
	custom_minimum_size.y=184. if tempos else 130.
	queue_redraw()

func map(at:Vector3,court:Rect2) -> Vector2:
	return court.position+Vector2((5.-at.x)*court.size.x/10.,(4.-at.z)*court.size.y/9.)

func _draw() -> void:
	if not is_instance_valid(game): return
	var court:=Rect2(25,13,size.x-50,96)
	draw_rect(court,Color("812e26"))
	draw_rect(court,INK,false,2)
	draw_line(map(Vector3(-5,0,1),court),map(Vector3(5,0,1),court),INK,1.)
	var font:=ThemeDB.fallback_font
	var active:String=ROUTES[chosen]
	var calls := PackedStringArray()
	for i in game.slots_for(side):
		var home:Vector3=game.formation_home(i,false)
		var spot:=map(home,court)
		var role:int=game.lineup_role(i)
		draw_circle(spot,9.,Color("172d3f"))
		var label: String = "L" if game.active_identities.get(i,-1)==6 else Formation.SHORT[role]
		draw_string(font,spot+Vector2(11,4),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,INK)
		var route:=Formation.attack_route(role,game.setter_zones[side])
		var lane:Vector3=game.attack_lane_for(i)
		if not lane.is_finite() or route not in ROUTES: continue
		if show_tempos:
			var route_name: String={"left":"4","right":"2","pipe":"Pipe","middle":"31" if game.middle_31[side] else "51"}[route]
			var surname := PlayerRing.surname(game.players[i])
			calls.append("%s  %s · T%d"%[surname,route_name,game.scrimmage_route_tempo(i)])
		var end:=map(lane,court)
		var ink:=SELECTED if route==active else Color("85bcbd")
		var elbow:=Vector2(spot.x,end.y+maxf(13.,absf(spot.y-end.y)*.32))
		if route=="left" or route=="right": elbow.x=end.x+(-20. if route=="left" else 20.)
		draw_polyline(PackedVector2Array([spot,elbow,end]),ink,3. if route==active else 1.4,true)
		var axis:=elbow.direction_to(end)
		draw_polyline(PackedVector2Array([end-axis.rotated(.55)*9.,end,end-axis.rotated(-.55)*9.]),ink,2.,true)
	if show_tempos:
		for i in calls.size():
			var at:=Vector2(18.+(size.x*.49 if i%2 else 0.),132.+22.*floori(i*.5))
			draw_string(font,at,calls[i],HORIZONTAL_ALIGNMENT_LEFT,size.x*.46,13,INK)
	else:
		draw_string(font,Vector2(24,126),"In-system routes  ·  Off-net outlets use tempo 2 or 3",HORIZONTAL_ALIGNMENT_LEFT,-1,12,INK)
