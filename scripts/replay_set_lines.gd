extends Control

const PLAN:=Color("58efff")
const PATH:=Color("ffbd50")
var planned:=PackedVector3Array()
var actual:=PackedVector3Array()
var header:=""
var detail:=""
var sent:=""
var middle:=""
var first:=-1
var last:=-1
var source:Array=[]

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	z_index=12
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func clear_view() -> void:
	hide()
	first=-1
	last=-1
	source=[]

func _process(_dt:float) -> void:
	if visible: queue_redraw()

func display(samples:Array,i:int) -> void:
	if is_same(source,samples) and i>=first and i<=last:
		show()
		return
	var row:Dictionary=samples[i]
	middle=""
	if row.has("middle_read"):
		middle="Middle   ·   "+row.middle_read
		var goal:Vector3=row.middle_goal
		if goal.is_finite(): middle+="   ·   %.2f m %s"%[absf(goal.x),"left of centre" if goal.x>0 else "right of centre"]
	var trace:Dictionary=row.get("trace",{})
	var data:Dictionary=row.get("setter_call",{})
	var released:bool=trace.get("flight")=="set"
	if not released and data.is_empty() and middle.is_empty():
		hide()
		return
	source=samples
	first=i
	last=i
	planned.clear()
	actual.clear()
	header="Set · "+str(trace.get("set_decision",""))
	detail="Original target unavailable in this recording"
	sent="Recorded ball path"
	if not released and data.is_empty():
		header="Pass · Middle approach"
		detail="No recorded set selection yet"
		sent=""
	if not data.is_empty():
		var d:=data
		var width:float=d.width
		var side:="%.2f m %s"%[absf(width),"left" if width<0 else "right"] if width else "standard width"
		header="%s · T%d · %s"%[d.title,d.configured,side]
		if d.has("depth"): header+=" · %.2f m from net"%d.depth
		if not d.in_system:
			header+=" · out of system"
			if width: header+=" (width skipped)"
		detail="%s T%d   %.1f°   %.2f m peak   %.2f s"%["Plan" if released else "Preview",d.tempo,d.pitch,d.peak,d.duration]
		planned.append(d.runner)
		planned.append(d.pin)
		for j in range(1,33):
			var t:=1.-j/32.
			planned.append(d.start.lerp(d.pin,t)+Vector3.UP*4.905*d.duration*d.duration*t*(1.-t))
		sent="Awaiting release"
		if d.has("sent"):
			actual.append(d.start)
			sent="Sent   %.1f°   %.2f m projected peak   %.2f s   %.2f m off target"%[d.angle,d.apex,d.seconds,d.pin.slide(Vector3.UP).distance_to(d.sent.slide(Vector3.UP))]
	if released:
		var flight=row.get("ball_flight")
		while first>0 and same_set(samples[first-1],flight): first-=1
		while last+1<samples.size() and same_set(samples[last+1],flight): last+=1
		for k in range(first,last+1): actual.append(samples[k].ball.origin)
		var peak:float=-INF
		for p in actual: peak=maxf(peak,p.y)
		sent+=" · %.2f m sampled"%peak
	show()
	queue_redraw()

func same_set(row:Dictionary,flight) -> bool:
	return row.get("trace",{}).get("flight")=="set" and row.get("ball_flight")==flight

func _draw() -> void:
	var cam:=get_viewport().get_camera_3d()
	if cam:
		stroke(cam,planned,PLAN,true)
		stroke(cam,actual,PATH,false)
	var font:=ThemeDB.fallback_font
	var w:=minf(size.x-24.,maxf(480.,maxf(font.get_string_size(header,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x,font.get_string_size(sent,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+32.))
	draw_rect(Rect2(12,14,w,84 if middle.is_empty() else 107),Color(.025,.06,.11,.91))
	if not middle.is_empty(): draw_string(font,Vector2(24,108),middle,HORIZONTAL_ALIGNMENT_LEFT,w-20,15,PLAN)
	draw_string(font,Vector2(24,38),header,HORIZONTAL_ALIGNMENT_LEFT,w-20,17)
	draw_string(font,Vector2(24,62),detail,HORIZONTAL_ALIGNMENT_LEFT,w-20,15,PLAN)
	draw_string(font,Vector2(24,85),sent,HORIZONTAL_ALIGNMENT_LEFT,w-20,15,PATH)

func stroke(cam:Camera3D,points:PackedVector3Array,color:Color,dashed:bool) -> void:
	for n in range(1,points.size()):
		if dashed and n%2==0: continue
		if cam.is_position_behind(points[n-1]) or cam.is_position_behind(points[n]): continue
		var a:=cam.unproject_position(points[n-1])
		var b:=cam.unproject_position(points[n])
		draw_line(a,b,Color(0,0,0,.6),5.,true)
		draw_line(a,b,color,3.,true)
		if dashed and n==1: draw_circle(b,5.,color)
