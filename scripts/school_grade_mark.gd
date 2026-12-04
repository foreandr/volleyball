extends Control

static var pen_font:SystemFont
var letter:=""

func set_grade(value:String) -> void:
	if value==letter: return
	letter=value
	tooltip_text="Grade "+value
	queue_redraw()

func _draw() -> void:
	if not pen_font:
		pen_font=SystemFont.new()
		pen_font.font_names=PackedStringArray(["Segoe Print","Bradley Hand","Comic Sans MS","cursive"])
		pen_font.font_weight=700
	var ink:=MenuPresentation.grade_color(letter.left(1))
	var d:=minf(size.x,size.y)
	var center:=size*.5
	draw_set_transform(center,deg_to_rad(-7.))
	draw_circle(Vector2.ZERO,d*.46,Color("d6e1dc") if letter=="F" else Color("10212f"),true,-1,true)
	var stroke:=PackedVector2Array()
	for i in 87:
		var t:=i*TAU/80.
		var r:=d*(.43+.008*sin(3.*t)+.003*cos(5.*t))
		stroke.append(Vector2(cos(t)*r*1.05,sin(t)*r))
	draw_polyline(stroke,ink,maxf(1.3,d*.028),true)
	var font_size:=maxi(8,roundi(d*.58))
	while font_size>8 and pen_font.get_string_size(letter,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>d*.76:
		font_size-=1
	var width:=pen_font.get_string_size(letter,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var baseline:=(pen_font.get_ascent(font_size)-pen_font.get_descent(font_size))*.5
	draw_string(pen_font,Vector2(-width*.5,baseline),letter,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,ink)
