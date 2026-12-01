extends Control

const INK:=Color("9de5d7")
var symbol:=""

func _draw() -> void:
	draw_circle(Vector2(14,14),13.,Color("244653"),true,-1.,true)
	match symbol:
		"play":
			draw_colored_polygon(PackedVector2Array([Vector2(10,7),Vector2(21,14),Vector2(10,21)]),INK)
		"load":
			stroke([Vector2(5,20),Vector2(5,9),Vector2(12,9),Vector2(14,11),Vector2(23,11),Vector2(21,20),Vector2(5,20),Vector2(8,14),Vector2(21,14)])
		"create":
			draw_arc(Vector2(11,9),3.2,0.,TAU,18,INK,1.5,true)
			draw_arc(Vector2(11,20),6.,PI,TAU,18,INK,1.5,true)
			draw_line(Vector2(17,17),Vector2(24,17),INK,1.6,true)
			draw_line(Vector2(20.5,13.5),Vector2(20.5,20.5),INK,1.6,true)
		"jersey":
			stroke([Vector2(10,6),Vector2(14,9),Vector2(18,6),Vector2(24,10),Vector2(21,15),Vector2(18,13),Vector2(18,22),Vector2(10,22),Vector2(10,13),Vector2(7,15),Vector2(4,10),Vector2(10,6)])
		"growth":
			stroke([Vector2(6,6),Vector2(6,22),Vector2(23,22)])
			stroke([Vector2(9,17),Vector2(13,13),Vector2(16,15),Vector2(22,8),Vector2(17,8)])
			draw_line(Vector2(22,8),Vector2(22,13),INK,1.6,true)
		"back":
			stroke([Vector2(13,7),Vector2(6,14),Vector2(13,21)])
			draw_line(Vector2(6,14),Vector2(22,14),INK,1.6,true)
		"delete":
			stroke([Vector2(8,11),Vector2(9,22),Vector2(19,22),Vector2(20,11)])
			stroke([Vector2(7,9),Vector2(21,9)])
			stroke([Vector2(11,9),Vector2(11,6),Vector2(17,6),Vector2(17,9)])

func stroke(points:Array) -> void:
	draw_polyline(PackedVector2Array(points),INK,1.6,true)
