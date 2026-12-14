extends RefCounted

const Net := preload("res://scripts/net_collision.gd")
const Names := ["Base","Inside 4","61","Fast"]
const Signs := [0,2,4,1]
const Buttons := [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]
const Routes := ["left","middle","right","pipe"]
# Visual order only. Keep route IDs stable for saved plays and face buttons.
const DisplayOrder := [0,1,3,2]

static func adjacent_slot(slot:int, step:int) -> int:
	return DisplayOrder[clampi(DisplayOrder.find(slot)+step,0,DisplayOrder.size()-1)]

const DefaultOrigin := Vector3(-1.4,2.65,3.0)

const SYSTEM_DEPTH:=3.+Net.CourtDimensions.LINE_MARGIN+.000001

static func in_system(contact: Vector3) -> bool:
	return absf(contact.z-Net.NET_Z)<=SYSTEM_DEPTH

static func lane(route: String, stock: Vector3, contact: Vector3, choice: int, back_row := false) -> Vector3:
	if not stock.is_finite(): return stock
	if route=="middle":
		if not in_system(contact): return Vector3(clampf(contact.x*.45,-1.1,1.1),.065,2.73)
		var x := contact.x+1.
		if x>2.65: x=contact.x-1.
		return Vector3(clampf(x,-2.65,2.65),.065,minf(3.30,contact.z+.75))
	if not in_system(contact) or back_row: return stock
	if route=="left" and choice==1: return Vector3(2.81,stock.y,3.11)
	if route=="right" and choice==2: return Vector3(-2.78,stock.y,3.15)
	return stock

static func tempo(route: String, contact: Vector3, choice: int, airborne_middle: bool, needs_time: bool, back_row := false) -> int:
	if not in_system(contact):
		var depth:=absf(contact.z-Net.NET_Z)
		if route=="middle": return 3 if depth>Net.NET_Z-.5 else 2
		return 2 if needs_time or depth>Net.NET_Z-.8 else 1
	if route=="middle": return 0 if airborne_middle else 1
	return 0 if choice==3 and not back_row else 1
