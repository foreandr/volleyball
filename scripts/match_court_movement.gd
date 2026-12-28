extends Node3D
## Shared court positioning and travel calculations for live matches and scenario drills.

const CourtDimensions = preload("res://scripts/court_dimensions.gd")
const Jump = preload("res://scripts/setter_jump.gd")
const Net = preload("res://scripts/net_collision.gd")
const PLAYER_GROUND_Y := 0.04
const FIRST_TOUCH_SPEED_LIMIT := 4.2
const MIDDLE_RUNWAY_DISTANCE := 2.0

static func setter_relative_quick(meet: Vector3, slide: bool) -> Vector3:
	var spacing := 2.30 if slide else 1.
	var lead_x := meet.x+spacing
	if lead_x>2.75: lead_x=meet.x-spacing
	return Vector3(clampf(lead_x,-2.75,2.75),.065,clampf(meet.z+.90,1.65,3.30))

static func middle_runway_start(meet: Vector3, lane: Vector3, plant: Vector3) -> Vector3:
	var offset := (plant-meet).slide(Vector3.UP)
	if offset.length()>=MIDDLE_RUNWAY_DISTANCE and offset.z<-.25: return plant
	offset.x = signf(lane.x-meet.x)*maxf(.80,absf(offset.x))
	offset.z = minf(offset.z,-.95)
	var start := meet+offset.normalized()*maxf(MIDDLE_RUNWAY_DISTANCE+.10,offset.length())
	start.y = PLAYER_GROUND_Y
	return start

static func approach_run_time(distance:float,initial_speed:float,speed:float) -> float:
	if distance<=0.: return 0.
	const ACCELERATION := 8.
	var start := clampf(initial_speed,-speed,speed)
	var acceleration_time := (speed-start)/ACCELERATION
	var acceleration_distance := start*acceleration_time+.5*ACCELERATION*acceleration_time**2
	if distance>=acceleration_distance:
		return acceleration_time+(distance-acceleration_distance)/speed
	return (sqrt(start*start+2.*ACCELERATION*distance)-start)/ACCELERATION

static func needs_high_pin_outlet(point:Vector3) -> bool:
	return point.z<Net.NET_Z-5. or absf(point.x)>CourtDimensions.HALF_WIDTH-.10

static func six_set_apex(release_height:float,reach:float,tempo:int) -> float:
	return maxf(release_height,reach)+[.18,.47,1.12,2.65][tempo]

static func fast_pin_flight_budget(gap:float,rise:float,tempo:int) -> float:
	return maxf(.05,(gap-1.55)/5.2)+Jump.LEAD_STEP_TIME+.17+rise+(.17 if tempo==1 else .05)

static func high_pin_flight_budget(pin_x:float,runway:float,outlet_delay:float) -> float:
	var approach_time := .77 if pin_x>0. else .64
	return clampf(approach_time+outlet_delay+runway/6.8,(1.02 if pin_x>0. else .91)+outlet_delay,1.68)

static func tube_pin_flight_budget(point:Vector3,pin:Vector3,ready_time:float) -> float:
	# Budget the crossing and the approach together. A regular two stays distinct from a high ball.
	var span := (pin-point).slide(Vector3.UP).length()
	return clampf(maxf(span/6.5,ready_time),1.04,1.40)

static func zone_four_flight_time(span:float) -> float:
	return clampf(span/3.45,0.,1.70)

static func setter_gait(distance:float) -> int:
	if distance>2.5: return 2
	if distance>.9: return 1
	return 0

static func preserve_dig_heading(actor:Node3D,yaw:float) -> void:
	var forward:=actor.basis.z
	actor.basis=Basis(Vector3.UP,angle_difference(atan2(forward.x,forward.z),yaw))*actor.basis

static func dig_needs_turn(offset: Vector3, lead: float) -> bool:
	var distance := offset.length()
	# Take small retreats square, but turn and run on a deep ball even when directly overhead.
	return offset.z<-.95 and distance>1.65 and (distance>2.25 or absf(offset.x)>=-.65*offset.z) and lead>=maxf(.32,.17+(distance-1.65)/FIRST_TOUCH_SPEED_LIMIT)

static func defensive_ready_yaw(sight: Vector3, current_yaw: float) -> float:
	# Track the ball within a ready stance. Let a committed chase own a full turn.
	if sight.slide(Vector3.UP).length_squared()<.42*.42: return clampf(current_yaw,-.62,.62)
	return clampf(atan2(sight.x,maxf(.55,sight.z)),-.62,.62)

static func block_seal_strength(tools:float) -> float:
	return minf(1.,.18*tools+.30*smoothstep(0.,1.,tools))

static func pin_line_cover(home:Vector3,attack_x:float) -> Vector3:
	var outward:=signf(attack_x)
	# Track the line outside the hitter's lane even from a narrow saved base.
	var line_x:=clampf(absf(attack_x)+.42,CourtDimensions.HALF_WIDTH-1.08,CourtDimensions.HALF_WIDTH-.34)
	home.x=outward*maxf(clampf(outward*home.x,0.,CourtDimensions.HALF_WIDTH-.34),line_x)
	home.z=maxf(-4.94,home.z-2.95)
	return home

static func pin_cross_cover(home: Vector3, attack_x: float, short: bool) -> Vector3:
	var diagonal := -signf(attack_x)
	if short:
		home.x=diagonal*(CourtDimensions.HALF_WIDTH-.85)
		home.z=Net.NET_Z-2.65
		return home
	var depth := minf(home.z,Net.NET_Z-CourtDimensions.HALF_LENGTH+.35)
	var corner := Vector3(diagonal*(CourtDimensions.HALF_WIDTH-.35),home.y,depth)
	var cover := home.move_toward(corner,.85)
	cover.z=maxf(depth,cover.z-1.)
	return cover
