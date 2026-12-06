extends Node3D

const Flight := preload("res://scripts/pass_flight.gd")
const SEGMENT_COUNT := 20
const TOSS_COLOR := Color("ffce77")

var segments := MultiMesh.new()
var last_path: Array = []
var height_inset := HeightInset.new()
var sampled_heights:PackedFloat32Array

class HeightInset extends Control:
	var heights:PackedFloat32Array
	var height:=0.
	var background:=StyleBoxFlat.new()

	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		z_index=4
		background.bg_color=Color("091927ed")
		background.border_color=Color("ffce77")
		background.border_width_left=2
		hide()

	func _draw() -> void:
		draw_style_box(background,Rect2(0,0,152,114))
		draw_line(Vector2(12,94),Vector2(140,94),Color("466172"),1.)
		var scale_y:=64./maxf(8.5,height+.15)
		var line:=PackedVector2Array()
		for i in heights.size():
			line.append(Vector2(15.+122.*i/maxi(1,heights.size()-1),94.-heights[i]*scale_y))
		if line.size()>1: draw_polyline(line,Color("ffce77"),2.5,true)
		draw_string(ThemeDB.fallback_font,Vector2(12,21),"Toss apex %.2f m"%height,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("ffce77"))


func _ready() -> void:
	var view:=MultiMeshInstance3D.new()
	var line:=CylinderMesh.new()
	line.top_radius=.028
	line.bottom_radius=.028
	line.height=1.
	line.radial_segments=8
	line.rings=1
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=TOSS_COLOR
	line.material=ink
	segments.transform_format=MultiMesh.TRANSFORM_3D
	segments.mesh=line
	segments.instance_count=SEGMENT_COUNT
	view.multimesh=segments
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	add_child(height_inset)
	hide()

func show_path(origin:Vector3, endpoint:Vector3, apex:float) -> void:
	var path:=[origin,endpoint,apex]
	show()
	if path==last_path: return
	last_path=path
	var up_time:=sqrt(2.*maxf(0.,apex-origin.y)/Flight.GRAVITY)
	var down_time:=sqrt(2.*maxf(0.,apex-endpoint.y)/Flight.GRAVITY)
	var duration:=maxf(.001,up_time+down_time)
	var launch:=(endpoint-origin).slide(Vector3.UP)/duration+Vector3.UP*Flight.GRAVITY*up_time
	sampled_heights.resize(SEGMENT_COUNT+1)
	sampled_heights[0]=origin.y
	var previous:=to_local(origin)
	for i in SEGMENT_COUNT:
		var t:=duration*(i+1)/float(SEGMENT_COUNT)
		var point:=origin+launch*t+Vector3.DOWN*.5*Flight.GRAVITY*t*t
		var local_point:=to_local(point)
		var segment:=local_point-previous
		var rotation:=Basis(Quaternion(Vector3.UP,segment.normalized()))
		segments.set_instance_transform(i,Transform3D(rotation.scaled_local(Vector3(1.,segment.length()+.025,1.)),previous.lerp(local_point,.5)))
		previous=local_point
		sampled_heights[i+1]=point.y

	height_inset.heights=sampled_heights
	height_inset.height=apex
	height_inset.queue_redraw()

func _process(_delta:float) -> void:
	if not visible or last_path.is_empty():
		height_inset.hide()
		return
	var viewport_size:=get_viewport().get_visible_rect().size
	height_inset.position=viewport_size-Vector2(168.,130.)
	height_inset.show()
