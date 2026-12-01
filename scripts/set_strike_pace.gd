extends RefCounted

const SPEED_FACTOR := .35
const ZONE_RADIUS := .34
const MAX_SIDE_TIME := .085

# Entry and exit are measured on the original ballistic path.
var entry := 0.
var exit := 0.

func clear() -> void:
	entry = 0.
	exit = 0.

func fit(sample: Callable, contact: float, flight_limit: float) -> void:
	clear()
	if contact<=.06 or contact>=flight_limit-.01: return
	var center: Vector3 = sample.call(contact)
	entry = edge(sample,center,contact,maxf(.04,contact-MAX_SIDE_TIME))
	exit = edge(sample,center,contact,minf(flight_limit,contact+MAX_SIDE_TIME))

func edge(sample: Callable, center: Vector3, inside: float, outside: float) -> float:
	for step in 8:
		var time := (inside+outside)*.5
		var point: Vector3 = sample.call(time)
		if point.distance_squared_to(center)<=ZONE_RADIUS*ZONE_RADIUS: inside=time
		else: outside=time
	return inside

func arc_time(time: float) -> float:
	var slowed := clampf(time-entry,0.,(exit-entry)/SPEED_FACTOR)
	return time-slowed*(1.-SPEED_FACTOR)

func clock_time(time: float) -> float:
	var slowed := clampf(time-entry,0.,exit-entry)
	return time+slowed*(1./SPEED_FACTOR-1.)
