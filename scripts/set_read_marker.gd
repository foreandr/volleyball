extends MeshInstance3D

# Volleyball IQ sketches the opposing setter's committed set before release:
# one hairline, like the blue set preview, at half its strength.
const COLOR := Color("ffce6b",.5)
const FADE := .12
var line:=ImmediateMesh.new()
var ink:=StandardMaterial3D.new()
var drawn:=-1
var strength:=0.

func _ready() -> void:
	mesh=line
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.albedo_color=COLOR
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level=true
	hide()

func draw_path(points:PackedVector3Array,flight:int) -> void:
	if drawn==flight: return
	drawn=flight
	strength=0.
	line.clear_surfaces()
	line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,ink)
	for point in points: line.surface_add_vertex(point)
	line.surface_end()

func fade(shown:bool,delta:float) -> void:
	strength=move_toward(strength,1. if shown else 0.,delta/FADE)
	visible=strength>0.
	ink.albedo_color.a=COLOR.a*strength
