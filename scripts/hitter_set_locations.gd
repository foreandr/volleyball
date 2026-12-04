extends RefCounted

const ROUTES:=["left","middle","right"]
const DEFAULTS:=[1,2,2]
# In this court frame +X is the hitter's left. Entries run left to right.
const LOCATION_NAMES := [
	["Left pin","Outside","Inside","31 gap"],
	["31 gap","41","51","61"],
	["61","Short back","Right side","Right pin"]
]
const LOCATION_X := [
	[4.15,3.65,2.8,1.75],
	[1.75,.85,0.,-1.5],
	[-1.5,-2.45,-3.65,-4.15]
]

static func target_x(lane:int,slot:int,setter_x:float) -> float:
	if LOCATION_NAMES[lane][slot]=="61": return clampf(setter_x,-4.15,4.15)
	return LOCATION_X[lane][slot]

# Change the run-up angle while preserving the distance available for the approach.
static func angled_start(contact:Vector3,ordinary_start:Vector3,angle:float) -> Vector3:
	var length:=minf(2.4,(ordinary_start-contact).slide(Vector3.UP).length())
	var across:=clampf(sin(angle)*length,-5.65-contact.x,5.65-contact.x)
	return Vector3(contact.x+across,ordinary_start.y,contact.z-sqrt(maxf(0.,length*length-across*across)))
