extends RefCounted

const LIBRARY_PATH := "res://assets/characters/wardrobe/imported.res"
const HAIR := {
	"Tousled":"Tousled", "Straight bangs":"StraightBangs", "Twin braids":"TwinBraids",
	"Braided bun":"BraidedBun", "High bun":"HighBun"
}
const BEARDS := {
	"Full beard":"Hair_Beard", "Mutton chops":"Hair_MuttonChops",
	"Scruffy beard":"ScruffyBeard", "Pointed beard":"PointedBeard", "Rounded beard":"RoundedBeard"
}
const MOUSTACHES := {"Classic":"Hair_Moustache", "Handlebar":"Handlebar"}
const HATS := {"Newsboy cap":"NewsboyCap", "Winter cap":"WinterCap"}
const GLASSES := {
	"Library frames":"LibraryFrames", "Optical frames":"OpticalFrames", "Square frames":"SquareFrames",
	"Wraparound":"SportFrames", "Round frames":"RoundFrames"
}
const SHOES := {"Street sneakers":"StreetSneakers", "High tops":"HighTopSneakers", "Court tennis":"CourtTennis",
	"Flat court shoes":"FlatCourt", "Low-profile shoes":"LowProfile"}

static var meshes: Dictionary

static func find_mesh(id: String) -> Mesh:
	if meshes.is_empty():
		var library := load(LIBRARY_PATH) as PackedScene
		var parts := library.instantiate()
		for part: MeshInstance3D in parts.find_children("*","MeshInstance3D",true,false):
			meshes[String(part.name)]=part.mesh
		parts.free()
	return meshes[id]

static func add_mesh(parent: Node3D,id: String,offset: Vector3,tint:=Color.WHITE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh=find_mesh(id)
	part.position=offset
	if tint!=Color.WHITE:
		for surface in part.mesh.get_surface_count():
			var material: StandardMaterial3D=part.mesh.surface_get_material(surface).duplicate()
			material.albedo_color=tint
			part.set_surface_override_material(surface,material)
	parent.add_child(part)
	return part

static func tint_hair(tint: Color) -> Color:
	return Color(tint.r*1.8,tint.g*1.8,tint.b*1.8)
