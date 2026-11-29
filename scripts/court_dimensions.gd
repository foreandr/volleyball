extends RefCounted

const WIDTH := 10.0
const HALF_WIDTH := WIDTH * .5
const HALF_LENGTH := 9.0
const NET_Z := 4.0
const LINE_MARGIN := .03

static func contains(point: Vector3, margin := 0.) -> bool:
	return absf(point.x)<=HALF_WIDTH+margin and absf(point.z-NET_Z)<=HALF_LENGTH+margin
