extends RefCounted

const CourtDimensions = preload("res://scripts/court_dimensions.gd")
const BLOCKER_SPACING := .62

# Role order is the starting lineup in zones 1 through 6.
const ROLES := ["Setter","P1","M1","Opposite","P2","M2"]
const SHORT := ["S","OH1","M1","RS","OH2","M2"]

# Rotation, serving side and role are the only inputs. Build the 72 answers
# once for the playbook, CPU movement and blocking reads across all rallies.
static var routes: Array[String]=[]

static func _static_init() -> void:
	for serving in [false,true]:
		for rotation in range(1,7):
			for role in 6:
				routes.append(resolve_route(role,rotation,serving))

static func attack_route(role:int, rotation:int, serving_team:=false) -> String:
	if role<0 or role>=6 or rotation<1 or rotation>6: return resolve_route(role,rotation,serving_team)
	return routes[(36 if serving_team else 0)+(rotation-1)*6+role]

# The back-row opposite uses the right-side lane from behind the attack line.
static func resolve_route(role:int, rotation:int, serving_team:bool) -> String:
	var front:=zone(role,rotation) in [2,3,4]
	if role in [1,4]:
		if not front: return "pipe"
		return "right" if rotation==1 and not serving_team else "left"
	if role==3: return "left" if rotation==1 and not serving_team else "right"
	if front and role in [2,5]: return "middle"
	return ""
# Serve-receive marks, viewed looking toward the net. Each pair is horizontal
# position and depth as tenths of the half court. P1, P2 and the libero pass in
# every rotation. The setter and opposite stay out of the passing lanes.
const RECEIVE := [
	# S1: OH1 passes right with the setter behind that shoulder.
	[Vector2(9.35,8.3),Vector2(8,6.6),Vector2(2.3,.8),Vector2(1.1,.9),Vector2(2,7),Vector2(5,7)],
	# S2: the middle and opposite stack at the left pin. OH1 passes left.
	[Vector2(7.2,.9),Vector2(2.2,6.5),Vector2(1.2,.8),Vector2(1.1,1.9),Vector2(5.1,7),Vector2(8.1,7)],
	# S3: OH1 passes left and the opposite waits behind the right seam.
	[Vector2(6.2,.9),Vector2(2,6.6),Vector2(5,7),Vector2(6.6,9.2),Vector2(8,7),Vector2(7.6,1.2)],
	# S4: setter and middle stack left so OH2 can pass and hit left. Opposite deep right.
	[Vector2(1.1,.8),Vector2(5,7),Vector2(8,7),Vector2(9.3,8.8),Vector2(2.2,6.6),Vector2(2.1,2.3)],
	# S5: the setter hides behind the left-front middle. OH2 passes left.
	[Vector2(1.2,2.8),Vector2(5,7),Vector2(8,7),Vector2(9,.9),Vector2(2.3,6.6),Vector2(2.2,2.3)],
	# S6: OH2 passes left and OH1 right. The middle starts off the net with room to approach.
	[Vector2(6,2.5),Vector2(8,7),Vector2(8.4,2.3),Vector2(4.7,1.3),Vector2(2,7),Vector2(5.3,7)]
]

# A custom formation can still use the opposite as a passer. They stay out only
# when both outsides and the libero already cover the back court.
static func opposite_hidden(marks:PackedVector2Array,rotation:int) -> bool:
	var libero:=2 if back_row_libero(2,rotation) else 5
	for role in [1,4,libero]:
		if marks[role].y<.5: return false
	return true

# Saved setter-in-one defense. Each role uses its counterpart's spot when
# the other member of the pair rotates to the same row.
const BLOCK_DEFENSE := [
	Vector2(.8412067,.46990514), Vector2(.2904119,.035), Vector2(.52932805,.035),
	Vector2(.7567991,.035), Vector2(.48354766,.76305836), Vector2(.17309974,.46132505)
]

static func lineup(players:Array) -> PackedInt32Array:
	var roles:=PackedInt32Array([-1,-1,-1,-1,-1,-1])
	var remaining: Array = range(6)
	for i in 6:
		var role:String=players[i].attributes.get("position","")
		var index:=ROLES.find(role)
		if remaining.has(index):
			roles[i]=index
			remaining.erase(index)
	for i in 6:
		if players[i].attributes.get("position","")=="Libero":
			for middle in [5,2]:
				if remaining.has(middle):
					roles[i]=middle
					remaining.erase(middle)
					break
	for i in 6:
		if roles[i]<0: roles[i]=remaining.pop_front()
	return roles

static func zone(role:int,setter_zone:int) -> int:
	return posmod(role+setter_zone-1,6)+1

static func back_row_libero(role:int,setter_zone:int) -> bool:
	return role in [2,5] and zone(role,setter_zone) in [1,6,5]

static func key(setter_zone:int,defense:bool) -> String:
	return ("block_" if defense else "receive_")+str(setter_zone)

static func layout(options:ConfigFile,setter_zone:int,defense:bool) -> PackedVector2Array:
	var saved=options.get_value("six_rotations",key(setter_zone,defense),[])
	if saved is PackedVector2Array and saved.size()==6: return saved.duplicate() if defense else legal_receive(saved,setter_zone)
	var marks:=PackedVector2Array()
	for role in 6:
		var spot:Vector2=RECEIVE[setter_zone-1][role]/10.
		if defense:
			var front:=zone(role,setter_zone) in [2,3,4]
			var template_front:=zone(role,1) in [2,3,4]
			spot=BLOCK_DEFENSE[role if front==template_front else (role+3)%6]
		marks.append(spot)
	return marks if defense else legal_receive(marks,setter_zone)

static func on_court(mark:Vector2) -> Vector3:
	return Vector3((.5-mark.x)*CourtDimensions.WIDTH,.04,CourtDimensions.NET_Z-CourtDimensions.HALF_LENGTH*mark.y)

# Each edge orders two rotational slots along x (sideline) or y (net depth).
static func receive_edges(rotation:int, serving := false) -> Array[Vector3i]:
	var edges:Array[Vector3i]=[]
	for pair in [Vector3i(4,3,0),Vector3i(3,2,0),Vector3i(5,6,0),Vector3i(6,1,0),
			Vector3i(4,5,1),Vector3i(3,6,1),Vector3i(2,1,1),
			Vector3i(4,1,1),Vector3i(2,5,1)]:
		if serving and (pair.x==1 or pair.y==1): continue
		var edge:=Vector3i(posmod(pair.x-rotation,6),posmod(pair.y-rotation,6),pair.z)
		edges.append(edge)
	return edges

static func service_layout(defense: PackedVector2Array, rotation: int) -> PackedVector2Array:
	# Project each role's defensive target into legal order with room for two bodies.
	var marks:=defense.duplicate()
	var edges:=receive_edges(rotation,true)
	for iteration in 32:
		var done:=true
		for edge in edges:
			var axis:=edge.z
			var gap:=BLOCKER_SPACING/(CourtDimensions.WIDTH if axis==0 else CourtDimensions.HALF_LENGTH)
			var overlap:=marks[edge.x][axis]+gap-marks[edge.y][axis]
			if overlap<=.0001: continue
			var low:=marks[edge.x]
			var high:=marks[edge.y]
			low[axis]=clampf(low[axis]-overlap*.5,.035,.965-gap)
			high[axis]=maxf(high[axis],low[axis]+gap)
			marks[edge.x]=low
			marks[edge.y]=high
			done=false
		if done: break
	return marks

static func stage_blocking_middle(marks:PackedVector2Array,defense:PackedVector2Array,rotation:int) -> PackedVector2Array:
	var middle:=2 if zone(2,rotation) in [2,3,4] else 5
	if on_court(marks[middle]).z<2.25: return marks
	var middle_zone:=zone(middle,rotation)
	var point:=marks[middle]
	var goal:=defense[middle].x
	var gap:=BLOCKER_SPACING/CourtDimensions.WIDTH
	for slot in [4,3,2]:
		var neighbor:=posmod(slot-rotation,6)
		if neighbor==middle: continue
		var neighbor_x:=marks[neighbor].x
		if slot>middle_zone:
			goal=maxf(goal,minf(point.x,neighbor_x+gap))
		else:
			goal=minf(goal,maxf(point.x,neighbor_x-gap))
	point.x=goal
	marks[middle]=point
	return marks

static func legal_receive(source:PackedVector2Array,rotation:int,serving := false) -> PackedVector2Array:
	var marks:=source.duplicate()
	for i in marks.size(): marks[i]=marks[i].clamp(Vector2.ONE*.035,Vector2.ONE*.965)
	var edges:=receive_edges(rotation,serving)
	# Repair old formations locally, splitting each overlap between the two feet.
	for iteration in 32:
		var changed:=false
		for e in edges:
			var near:=marks[e.x]
			var far:=marks[e.y]
			if near[e.z]<=far[e.z]: continue
			var midpoint:float=(near[e.z]+far[e.z])*.5
			near[e.z]=midpoint
			far[e.z]=midpoint
			marks[e.x]=near
			marks[e.y]=far
			changed=true
		if not changed: break
	# Eliminate any remaining floating-point residual in topological order.
	for e in edges:
		var far:=marks[e.y]
		far[e.z]=maxf(far[e.z],marks[e.x][e.z])
		marks[e.y]=far
	return marks

static func receive_bounds(marks:PackedVector2Array,role:int,edges:Array[Vector3i]) -> Rect2:
	var low:=Vector2.ONE*.035
	var high:=Vector2.ONE*.965
	for e in edges:
		if role==e.x: high[e.z]=minf(high[e.z],marks[e.y][e.z])
		elif role==e.y: low[e.z]=maxf(low[e.z],marks[e.x][e.z])
	return Rect2(low,high-low)

static func from_court(point:Vector3) -> Vector2:
	return Vector2(.5-point.x/CourtDimensions.WIDTH,(CourtDimensions.NET_Z-point.z)/CourtDimensions.HALF_LENGTH)
