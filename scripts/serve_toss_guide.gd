extends Node3D

const Flight := preload("res://scripts/pass_flight.gd")
const SEGMENT_COUNT := 24

var last_path:Array=[]
var diagram:=TossDiagram.new()
var contact_world:=Vector3.ZERO

class TossDiagram extends Control:
	const CARD_SIZE := Vector2(236,156)
	const CARD_SCALE := .72
	const EDGE := 12.
	const GOLD := Color("ffce77")
	const CONTACT := Color("8aefd8")
	const INK := Color("091927")
	var heights:PackedFloat32Array
	var apex:=0.
	var apex_progress:=0.
	var contact_screen:=Vector2.INF
	var background:=StyleBoxFlat.new()

	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		z_index=4
		background.bg_color=Color("091927ef")
		background.border_color=Color("33566a")
		background.set_border_width_all(1)
		background.set_corner_radius_all(8)
		hide()

	func _draw() -> void:
		var viewport_size:=get_viewport_rect().size
		var origin:=viewport_size-CARD_SIZE*CARD_SCALE-Vector2.ONE*EDGE
		draw_set_transform(origin,0.,Vector2.ONE*CARD_SCALE)
		var card:=Vector2.ZERO
		draw_style_box(background,Rect2(card,CARD_SIZE))
		var font:=ThemeDB.fallback_font
		draw_string(font,card+Vector2(14,24),"Toss",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
		draw_string(font,card+Vector2(108,24),"%.2f m apex"%apex,HORIZONTAL_ALIGNMENT_RIGHT,113,16,GOLD)
		var baseline:=card.y+124.
		var elevation_scale:=84./maxf(8.5,apex+.4)
		draw_line(Vector2(card.x+18.,baseline),Vector2(card.x+218.,baseline),Color("426071"),1.)
		for height in [2.,4.,6.,8.]:
			var y:float=baseline-height*elevation_scale
			draw_line(Vector2(card.x+18.,y),Vector2(card.x+218.,y),Color("294351"),1.)
		var line:=PackedVector2Array()
		for i in heights.size():
			line.append(Vector2(card.x+30.+176.*i/maxi(1,heights.size()-1),baseline-heights[i]*elevation_scale))
		if line.size()>1:
			draw_polyline(line,GOLD,2.,true)
			var peak:=Vector2(card.x+30.+176.*apex_progress,baseline-apex*elevation_scale)
			draw_circle(peak,4.,GOLD,true,-1.,true)
			draw_arc(line[0],4.,0.,TAU,20,GOLD,1.5,true)
			draw_circle(line[-1],4.,CONTACT,true,-1.,true)
		draw_string(font,card+Vector2(14,145),"Release",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("c8dce5"))
		draw_string(font,card+Vector2(157,145),"Contact",HORIZONTAL_ALIGNMENT_RIGHT,64,13,CONTACT)
		draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
		if contact_screen.is_finite():
			draw_arc(contact_screen,8.,0.,TAU,28,INK,4.,true)
			draw_arc(contact_screen,8.,0.,TAU,28,CONTACT,1.6,true)
			draw_circle(contact_screen,1.7,CONTACT,true,-1.,true)

func _ready() -> void:
	add_child(diagram)
	hide()

func show_path(origin:Vector3, endpoint:Vector3, apex:float) -> void:
	var path:=[origin,endpoint,apex]
	show()
	if path==last_path: return
	last_path=path
	contact_world=endpoint
	var up_time:=sqrt(2.*maxf(0.,apex-origin.y)/Flight.GRAVITY)
	var down_time:=sqrt(2.*maxf(0.,apex-endpoint.y)/Flight.GRAVITY)
	var duration:=maxf(.001,up_time+down_time)
	var heights:=PackedFloat32Array()
	for i in SEGMENT_COUNT+1:
		var t:=duration*i/float(SEGMENT_COUNT)
		heights.append(origin.y+Flight.GRAVITY*t*(up_time-.5*t))
	diagram.heights=heights
	diagram.apex=apex
	diagram.apex_progress=up_time/duration
	diagram.queue_redraw()

func _process(_delta:float) -> void:
	if not visible or last_path.is_empty():
		diagram.hide()
		return
	diagram.show()
	var camera:=get_viewport().get_camera_3d()
	var projected:=Vector2.INF
	if camera and not camera.is_position_behind(contact_world):
		var at:=camera.unproject_position(contact_world)
		if get_viewport().get_visible_rect().grow(-12.).has_point(at): projected=at
	if diagram.contact_screen==projected: return
	diagram.contact_screen=projected
	diagram.queue_redraw()
