extends Node3D

const Flight := preload("res://scripts/pass_flight.gd")
const DOT_COUNT := 20
const TOSS_COLOR := Color("ffce77")

var dots := MultiMesh.new()
var apex_label := Label3D.new()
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
		for i in heights.size():
			var at:=Vector2(15.+122.*i/maxi(1,heights.size()-1),94.-heights[i]*scale_y)
			draw_circle(at,2.4,Color("ffce77"))
		draw_string(ThemeDB.fallback_font,Vector2(12,21),"Toss apex %.2f m"%height,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("ffce77"))


func _ready() -> void:
	var view:=MultiMeshInstance3D.new()
	var dot:=SphereMesh.new()
	dot.radius=.042
	dot.height=.084
	dot.radial_segments=8
	dot.rings=4
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=TOSS_COLOR
	dot.material=ink
	dots.transform_format=MultiMesh.TRANSFORM_3D
	dots.mesh=dot
	dots.instance_count=DOT_COUNT
	view.multimesh=dots
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	apex_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	apex_label.modulate=TOSS_COLOR
	apex_label.outline_modulate=Color("10191f")
	apex_label.font_size=36
	apex_label.outline_size=10
	apex_label.pixel_size=.0035
	add_child(apex_label)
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
	sampled_heights.resize(DOT_COUNT+1)
	sampled_heights[0]=origin.y
	for i in DOT_COUNT:
		var t:=duration*(i+1)/float(DOT_COUNT)
		var point:=origin+launch*t+Vector3.DOWN*.5*Flight.GRAVITY*t*t
		dots.set_instance_transform(i,Transform3D(Basis.IDENTITY,to_local(point)))
		sampled_heights[i+1]=point.y
	apex_label.global_position=origin+launch.slide(Vector3.UP)*up_time+Vector3.UP*(apex-origin.y+.18)
	apex_label.text="Toss apex %.2f m"%apex

	height_inset.heights=sampled_heights
	height_inset.height=apex
	height_inset.queue_redraw()

func _process(_delta:float) -> void:
	if not visible or last_path.is_empty():
		height_inset.hide()
		return
	var camera:=get_viewport().get_camera_3d()
	if not camera:
		height_inset.hide()
		return
	var view:=get_viewport().get_visible_rect()
	var projected:=camera.unproject_position(apex_label.global_position)
	var clipped:=camera.is_position_behind(apex_label.global_position) or not view.grow(-28.).has_point(projected)
	height_inset.visible=clipped
	if clipped:
		height_inset.position=Vector2(clampf(projected.x+24.,16.,maxf(16.,view.size.x-172.)),64.)
