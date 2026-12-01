extends Control

const Formation=preload("res://scripts/six_rotations.gd")

var picture:Texture2D
var mark:="logo"
var caption:=""
var tint:=Color("43827b")
var setter_zone:=1
var play_call:=-1

func _draw() -> void:
	if picture:
		var ratio:=minf(size.x/picture.get_width(),size.y/picture.get_height())
		var dimensions:=Vector2(picture.get_size())*ratio
		draw_texture_rect(picture,Rect2((size-dimensions)*.5,dimensions),false)
		return
	if play_call>=0:
		draw_play()
	elif mark in ["Playbooks","Formations"]:
		draw_court()
	elif mark=="Coaches":
		draw_clipboard()
	elif mark=="Companies":
		for i in 3:
			var pin:=Vector2(size.x*(.28+i*.22),size.y*(.59 if i!=1 else .43))
			draw_mark(pin,minf(size.x*.093,size.y*.26),["S","T","B"][i],[Color("4c8276"),Color("455e91"),Color("936749")][i])
	else:
		var letters:=PackedStringArray()
		for word:String in caption.split(" ",false):
			letters.append(word.left(1).to_upper())
			if letters.size()==3: break
		draw_mark(size*.5,minf(size.x,size.y)*.41,"".join(letters),tint)

func draw_mark(at:Vector2,radius:float,letters:String,color:Color) -> void:
	var shape:=PackedVector2Array()
	for step:Vector2 in [Vector2(-.88,-.75),Vector2(.88,-.75),Vector2(.82,.29),Vector2(0,1.),Vector2(-.82,.29)]:
		shape.append(at+radius*step)
	draw_colored_polygon(shape,color.darkened(.30))
	shape.append(shape[0])
	draw_polyline(shape,color.lightened(.48),2.,true)
	var font:=get_theme_default_font()
	var font_size:=maxi(10,roundi(radius*.62))
	var title_width:=font.get_string_size(letters,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	draw_string(font,at+Vector2(-title_width*.5,radius*.12),letters,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("eef5f3"))

func draw_court() -> void:
	var width:=minf(size.x*.69,size.y*1.55)
	var court:=Rect2((size-Vector2(width,width*.49))*.5,Vector2(width,width*.49))
	draw_rect(court,Color("254f5e"))
	draw_rect(court,Color("8bb8b5"),false,2.)
	for fraction:float in [.33,.5,.67]:
		var x:=court.position.x+court.size.x*fraction
		draw_line(Vector2(x,court.position.y),Vector2(x,court.end.y),Color("8bb8b5"),2. if fraction==.5 else 1.,true)
	for i in 6:
		var start:=court.position+court.size*Vector2(.15+(i%3)*.13,.24+(i/3)*.38)
		draw_circle(start,5.5,Color("e7b875"),true,-1.,true)
		if mark=="Playbooks":
			var tip:=court.position+court.size*Vector2(.46,.13+(i%3)*.34)
			draw_line(start,tip,Color("7ee2cb"),2.,true)
			var along:=start.direction_to(tip)
			draw_polyline(PackedVector2Array([tip-along.rotated(.46)*7.,tip,tip-along.rotated(-.46)*7.]),Color("7ee2cb"),2.,true)

func draw_play() -> void:
	var extent:=Vector2(minf(size.x-24.,size.y*2.1),size.y-20.)
	var court:=Rect2((size-extent)*.5,extent)
	var lines:=Color("8bb8b5")
	draw_rect(court,Color("254f5e"))
	draw_rect(court,lines,false,2.)
	draw_line(court.position+Vector2(0.,extent.y/3.),court.position+Vector2(extent.x,extent.y/3.),lines,1.,true)
	var positions:=Formation.layout(StorySession.game_options,setter_zone,false)
	var primary:String=["left","middle","middle","pipe","right"][play_call]
	var target:Vector2=[Vector2(.13,.12),Vector2(.51,.11),Vector2(.35,.11),Vector2(.5,.36),Vector2(.89,.12)][play_call]
	for role in positions.size():
		var at:=court.position+positions[role]*extent
		var kit:=Color("7ee2cb") if role==0 else Color("e7b875")
		if Formation.attack_route(role,setter_zone)==primary:
			var finish:=court.position+target*extent
			draw_line(at,finish,Color("7ee2cb"),3.,true)
			var axis:=at.direction_to(finish)
			draw_polyline(PackedVector2Array([finish-axis.rotated(.46)*9.,finish,finish-axis.rotated(-.46)*9.]),Color("7ee2cb"),2.,true)
		draw_circle(at,7.,kit,true,-1.,true)
		var short_name:String="L" if Formation.back_row_libero(role,setter_zone) else Formation.SHORT[role]
		draw_string(get_theme_default_font(),at+Vector2(10.,4.),short_name,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("eef5f3"))

func draw_clipboard() -> void:
	var area:=Rect2(size*.5-Vector2(43,52),Vector2(86,104))
	draw_rect(area,Color("376c71"))
	draw_rect(area,Color("99c4bb"),false,2.)
	draw_rect(Rect2(area.position+Vector2(23,-4),Vector2(40,13)),Color("e7b875"))
	for i in 3:
		var at:=area.position+Vector2(19,34+i*19)
		draw_circle(at,3.5,Color("e7b875"),true,-1.,true)
		draw_line(at+Vector2(10,0),at+Vector2(47,0),Color("c9e4df"),2.,true)

static func logo(record:Dictionary, extent:=54.) -> Control:
	var image_control:Control=load("res://scripts/editor_art.gd").new()
	image_control.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image_control.custom_minimum_size=Vector2.ONE*extent
	image_control.caption=record.get("name","")
	image_control.tint=record.get("kit") if record.get("kit") is Color else Color.from_hsv(float(posmod(image_control.caption.hash(),360))/360.,.52,.62)
	var bytes:PackedByteArray=record.get("logo",PackedByteArray())
	if not bytes.is_empty():
		var source:=Image.new()
		if source.load_png_from_buffer(bytes)==OK:
			image_control.picture=ImageTexture.create_from_image(source)
	return image_control
