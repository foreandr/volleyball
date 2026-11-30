extends RefCounted

const Court := preload("res://scripts/court_dimensions.gd")
const OUTCOMES := ["Kills","Wipes","Blocked","Errors","Kept in play"]
const PASS_LABELS := ["Other ball","Zone 2","2.5","Zone 3","3.5","Zone 4","Off net"]
const ROUTES := ["Middle","Net left","Net right","Pipe","Back left","Back right"]
var path := ""
var players := {}
var serves := {}
var dirty := false
var revision := 0

func open(file: String) -> void:
	path=file
	var data:=ConfigFile.new()
	if not path.is_empty() and data.load(path)==OK:
		players=data.get_value("scouting","players",{})
		serves=data.get_value("scouting","serves",{})

func flush() -> void:
	if not dirty or path.is_empty(): return
	var data:=ConfigFile.new()
	data.set_value("scouting","players",players)
	data.set_value("scouting","serves",serves)
	var temporary:=path+".tmp"
	if data.save(temporary)==OK and DirAccess.rename_absolute(temporary,path)==OK: dirty=false

static func pass_zone(set_point: Vector3) -> int:
	if not set_point.is_finite(): return 0
	if set_point.z<Court.NET_Z-1.6: return 6
	return clampi(roundi(set_point.x/1.4)+3,1,5)

static func route(lane: Vector3i) -> int:
	var pin := 0 if lane.y==0 else (1 if lane.y<0 else 2)
	return pin+3*lane.z

static func landing_zone(point: Vector3) -> int:
	if not point.is_finite() or point.z<Court.NET_Z or not Court.contains(point,Court.LINE_MARGIN): return 0
	var lane := 0 if point.x>Court.HALF_WIDTH/3. else (2 if point.x<-Court.HALF_WIDTH/3. else 1)
	var depth := 0 if point.z<Court.NET_Z+3. else (2 if point.z>Court.NET_Z+6. else 1)
	return [2,3,4,7,8,9,1,6,5][depth*3+lane]

func record(player: String, pass_area: int, attack_route: int, landing: Vector3, result: int) -> void:
	var zone := landing_zone(landing)
	var sheet: Dictionary=players.get_or_add(player,{})
	var key := Vector3i(pass_area,attack_route,zone)
	var row: Array=sheet.get_or_add(key,[0,0,0,0,0,Vector2.ZERO])
	row[result]+=1
	if result==0 and zone>0: row[5]+=Vector2(landing.x,landing.z)
	dirty=true
	revision+=1

func rows(player: String) -> Dictionary:
	return players.get(player,{})

func read(player: String, pass_area: int, attack_route: int) -> Vector3:
	var sheet:=rows(player)
	var strongest := 1
	var attempts := 0
	var landing := Vector2.ZERO
	for zone in range(10):
		var row: Array=sheet.get(Vector3i(pass_area,attack_route,zone),[])
		if row.is_empty(): continue
		for outcome in OUTCOMES.size(): attempts+=row[outcome]
		if zone>0 and row[0]>strongest:
			strongest=row[0]
			landing=row[5]/float(strongest)
	if strongest<2: return Vector3.ZERO
	var share := minf(1.,2.*strongest/maxi(1,attempts))
	return Vector3(landing.x,minf(1.,.65+.175*(strongest-2))*share,landing.y)

func wipes(player: String, pass_area: int, attack_route: int) -> int:
	var total := 0
	for zone in range(10):
		var row: Array=rows(player).get(Vector3i(pass_area,attack_route,zone),[])
		if not row.is_empty(): total+=row[1]
	return mini(total,4)

func record_serve(server: String, point: Vector3, missed: bool) -> void:
	if not missed and not serves.has(server): return
	var row: Array=serves.get_or_add(server,[Vector2.ZERO,0.,0])
	if missed:
		var at:=Vector2(point.x,point.z)
		row[0]=row[0].lerp(at,.32) if row[2]>0 else at
		row[1]=minf(1.,row[1]+.32)
		row[2]+=1
	else:
		row[1]*=.82
	dirty=true
	revision+=1

func serve_read(server: String) -> Vector3:
	var row: Array=serves.get(server,[])
	return Vector3.ZERO if row.is_empty() else Vector3(row[0].x,row[1],row[0].y)
