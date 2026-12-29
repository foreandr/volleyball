extends Node3D

# Volleyball IQ shows the opposing setter's committed choice before release.
const COLOR := Color("ffb02e")
var arrow:=MeshInstance3D.new()
var lane:=MeshInstance3D.new()

func _ready() -> void:
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=COLOR
	ink.no_depth_test=true
	var cone:=CylinderMesh.new()
	cone.top_radius=.32
	cone.bottom_radius=0.
	cone.height=.55
	cone.radial_segments=16
	arrow.mesh=cone
	var bar:=BoxMesh.new()
	bar.size=Vector3(1.0,.17,.06)
	lane.mesh=bar
	for part in [arrow,lane]:
		part.material_override=ink
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.top_level=true
		add_child(part)
	hide()

func place(head:Vector3,net:Vector3,time:float) -> void:
	show()
	arrow.global_position=head+Vector3.UP*(.62+.06*sin(time*11.))
	lane.global_position=net
