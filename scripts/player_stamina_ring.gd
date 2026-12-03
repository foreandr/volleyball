extends MeshInstance3D

const SEGMENTS := 48
const INNER := 0.47
const OUTER := 0.54
const FLOOR_OFFSET := 0.031
static var percent_meshes: Dictionary[int, ImmediateMesh] = {}
var surface := ImmediateMesh.new()
var style := StandardMaterial3D.new()
var surface_is_shared := false
var shown_fraction := -1.0
const FILL_COLOR := Color.WHITE
const TRACK_COLOR := Color("080a0d")

func _ready() -> void:
	name = "StaminaRing"
	position.y = FLOOR_OFFSET
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	style.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	style.cull_mode = BaseMaterial3D.CULL_DISABLED
	style.vertex_color_use_as_albedo = true
	material_override = style
	mesh = surface
	set_fraction(1.0)

func set_airborne_lift(lift: float) -> void:
	position.y = FLOOR_OFFSET-lift/get_parent().scale.y

func set_opacity(value: float) -> void:
	if style.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and is_equal_approx(style.albedo_color.a, value): return
	style.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	style.albedo_color=Color(1.,1.,1.,value)

func set_fraction(fraction: float) -> void:
	if is_equal_approx(shown_fraction,fraction): return
	shown_fraction = fraction
	var percent := roundi(fraction * 100.0)
	var cacheable := percent >= 0 and percent <= 100 and absf(fraction - percent / 100.0) < 1e-12
	if cacheable and percent_meshes.has(percent):
		mesh = percent_meshes[percent]
		return
	if surface_is_shared:
		surface = ImmediateMesh.new()
	surface_is_shared = cacheable
	mesh = surface
	surface.clear_surfaces()
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	draw_arc(0.0,1.0,TRACK_COLOR,INNER-0.018,INNER)
	draw_arc(0.0,1.0,TRACK_COLOR,OUTER,OUTER+0.018)
	draw_arc(0.0,fraction,FILL_COLOR)
	draw_arc(fraction,1.0,TRACK_COLOR)
	surface.surface_end()
	if cacheable:
		percent_meshes[percent] = surface

func draw_arc(from: float, to: float, color: Color, inner := INNER, outer := OUTER) -> void:
	surface.surface_set_color(color)
	if to <= from: return
	for index in range(floori(from*SEGMENTS),ceili(to*SEGMENTS)):
		var a := TAU*maxf(from,float(index)/SEGMENTS)
		var b := TAU*minf(to,float(index+1)/SEGMENTS)
		var start := Vector3(sin(a),0,cos(a))
		var end := Vector3(sin(b),0,cos(b))
		for point in [start*inner,start*outer,end*outer,start*inner,end*outer,end*inner]:
			surface.surface_add_vertex(point)
