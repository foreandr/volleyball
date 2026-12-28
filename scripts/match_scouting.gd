extends RefCounted

const Court := preload("res://scripts/court_dimensions.gd")
const OUTCOMES := ["Kills","Wipes","Blocked","Errors","Kept in play"]
const PASS_LABELS := ["Other ball","Zone 2","2.5","Zone 3","3.5","Zone 4","Off net"]
const ROUTES := ["Middle","Net left","Net right","Pipe","Back left","Back right"]
var path := ""
var players := {}
var rotations := {}
var league_history:Dictionary={}
var season_kills:Dictionary={}

func season_tendency(player:String) -> String:
	var line:Dictionary=season_kills.get(player,{})
	var total:=int(line.get("kills",0))
	if total<=0: return ""
	var strongest:=0
	var label:=""
	for direction:String in ["cross","line","seam"]:
		var count:=int(line.get(direction,0))
		if count>strongest:
			strongest=count
			label=direction
	return "%d%% %s kills"%[roundi(100.*strongest/total),label] if strongest>0 else ""

var set_counts := {}
var set_landmarks := {}
var imports := []
var serves := {}
var dirty := false
var revision := 0
var coverage_cache := {}
var wipe_cache := {}

func open(file: String) -> void:
	path=file
	coverage_cache.clear()
	wipe_cache.clear()
	var data:=ConfigFile.new()
	if not path.is_empty() and data.load(path)==OK:
		players=data.get_value("scouting","players",{})
		rotations=data.get_value("scouting","rotations",{})
		set_counts=data.get_value("scouting","sets",{})
		set_landmarks=data.get_value("scouting","set_landmarks",{})
		imports=data.get_value("scouting","imports",[])
		serves=data.get_value("scouting","serves",{})

func import_previous(file: String) -> void:
	if file in imports: return
	var old:=ConfigFile.new()
	if old.load(file)!=OK: return
	var history: Dictionary=old.get_value("scouting","players",{})
	for athlete: String in history:
		var sheet: Dictionary=players.get_or_add(athlete,{})
		for key: Vector3i in history[athlete]:
			var row: Array=sheet.get_or_add(key,[0,0,0,0,0,Vector2.ZERO])
			for column in row.size(): row[column]+=history[athlete][key][column]
	var old_serves: Dictionary=old.get_value("scouting","serves",{})
	for athlete: String in old_serves:
		if not serves.has(athlete) or old_serves[athlete][2]>serves[athlete][2]:
			serves[athlete]=old_serves[athlete]
	coverage_cache.clear()
	wipe_cache.clear()
	imports.append(file)
	dirty=true

func flush() -> void:
	if not dirty or path.is_empty(): return
	var data:=ConfigFile.new()
	data.set_value("scouting","players",players)
	data.set_value("scouting","rotations",rotations)
	data.set_value("scouting","sets",set_counts)
	data.set_value("scouting","set_landmarks",set_landmarks)
	data.set_value("scouting","imports",imports)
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

func record(player: String, pass_area: int, attack_route: int, landing: Vector3, result: int, rotation := 0) -> void:
	var zone := landing_zone(landing)
	var sheet: Dictionary=players.get_or_add(player,{})
	var key := Vector3i(pass_area,attack_route,zone)
	add_result(sheet,key,landing,result)
	if rotation>0:
		var by_rotation: Dictionary=rotations.get_or_add(rotation,{})
		add_result(by_rotation.get_or_add(player,{}),key,landing,result)
	coverage_cache.erase(player)
	if result==1: wipe_cache.erase(player)
	dirty=true
	revision+=1

static func add_result(sheet: Dictionary, key: Vector3i, landing: Vector3, result: int) -> void:
	var row: Array=sheet.get_or_add(key,[0,0,0,0,0,Vector2.ZERO])
	row[result]+=1
	if result==0 and key.z>0: row[5]+=Vector2(landing.x,landing.z)

func record_set(player: String, rotation: int, pass_area: int, route: int, target := Vector3.INF) -> void:
	var sheet: Dictionary=set_counts.get_or_add(player,{})
	var key := Vector3i(rotation,pass_area,route)
	sheet[key]=int(sheet.get(key,0))+1
	if target.is_finite():
		var landmarks: Dictionary=set_landmarks.get_or_add(player,{})
		var lane := Vector2i(rotation,route)
		landmarks[lane]=Vector3(landmarks.get(lane,Vector3.ZERO))+Vector3(target.x,1.,target.z)
	dirty=true
	revision+=1

func set_landmark(player:String,rotation:int,route:int) -> Vector2:
	var samples: Dictionary=set_landmarks.get(player,{})
	var total: Vector3=samples.get(Vector2i(rotation,route),Vector3.ZERO)
	return Vector2(total.x,total.z)/total.y if total.y>0. else Vector2.INF

func sets_for(player: String, rotation: int, pass_area: int, route: int) -> int:
	var sheet: Dictionary=set_counts.get(player,{})
	if pass_area>=0: return int(sheet.get(Vector3i(rotation,pass_area,route),0))
	var total := 0
	for area in PASS_LABELS.size(): total+=int(sheet.get(Vector3i(rotation,area,route),0))
	return total

func rows(player: String, rotation := 0) -> Dictionary:
	if rotation>0:
		var by_rotation: Dictionary=rotations.get(rotation,{})
		return by_rotation.get(player,{})
	return players.get(player,{})

func route_rows(player:String,rotation:int,route_id:int) -> Dictionary:
	var rotated:=rows(player,rotation)
	for key:Vector3i in rotated:
		if key.y==route_id and key.z>0: return rotated
	var pooled:=rows(player) if rotation==0 or not has_rotation_history(player) else {}
	for key:Vector3i in pooled:
		if key.y==route_id and key.z>0: return pooled
	return league_history.get(player,{})

func has_rotation_history(player: String) -> bool:
	for by_rotation: Dictionary in rotations.values():
		if by_rotation.has(player): return true
	return false

func read(player: String, pass_area: int, attack_route: int, rotation := 0) -> Vector3:
	var sheet:=rows(player,rotation)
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

func coverage_read(player: String, pass_area: int, attack_route: int, rotation: int) -> Vector3:
	var cache: Dictionary=coverage_cache.get_or_add(player,{})
	var key := Vector3i(pass_area,attack_route,rotation)
	if not cache.has(key): cache[key]=calculate_coverage(player,pass_area,attack_route,rotation)
	return cache[key]

func calculate_coverage(player: String, pass_area: int, attack_route: int, rotation: int) -> Vector3:
	var age_rotation := rotation if has_rotation_history(player) else 0
	var exact := read(player,pass_area,attack_route,age_rotation)
	if exact.y>=.995: return exact
	var pooled := route_coverage_read(route_rows(player,age_rotation,attack_route),attack_route)
	if exact.y>0.:
		var same_landing := Vector2(exact.x,exact.z).distance_squared_to(Vector2(pooled.x,pooled.z))<=1.65*1.65
		return pooled if same_landing and pooled.y>exact.y else exact
	# A nearby pass can inherit a weaker read for the same hitter and route.
	var best := Vector3.ZERO
	for area in range(1,PASS_LABELS.size()):
		if area==pass_area: continue
		var sample := read(player,area,attack_route,age_rotation)
		var distance := absi(area-pass_area)
		sample.y*=.76 if area<6 and pass_area>0 and pass_area<6 and distance==1 else .58
		if sample.y>best.y: best=sample
	if pooled.y>best.y: best=pooled
	return best

static func route_coverage_read(sheet: Dictionary, attack_route: int) -> Vector3:
	var kills := PackedInt32Array()
	var sums := PackedVector2Array()
	kills.resize(10)
	sums.resize(10)
	var attempts := 0
	for key: Vector3i in sheet:
		if key.y!=attack_route: continue
		var row: Array=sheet[key]
		for outcome in OUTCOMES.size(): attempts+=row[outcome]
		kills[key.z]+=row[0]
		sums[key.z]+=row[5]
	var strongest := 0
	var zone := 0
	for candidate in range(1,10):
		if kills[candidate]<=strongest: continue
		strongest=kills[candidate]
		zone=candidate
	if strongest<2: return Vector3.ZERO
	var share := float(strongest)/maxi(1,attempts)
	var confidence := minf(.76,.65+.10*(strongest-2))*smoothstep(.20,.72,share)
	var landing := sums[zone]/float(strongest)
	return Vector3(landing.x,confidence,landing.y)

func wipes(player: String, pass_area: int, attack_route: int, rotation := 0) -> int:
	var cached:Dictionary=wipe_cache.get_or_add(player,{})
	var key:=Vector3i(pass_area,attack_route,rotation)
	if cached.has(key): return cached[key]
	var sheet:=rows(player,rotation)
	var total := 0
	for zone in range(10):
		var row: Array=sheet.get(Vector3i(pass_area,attack_route,zone),[])
		if not row.is_empty(): total+=row[1]
	cached[key]=mini(total,4)
	return cached[key]

func record_serve(server: String, point: Vector3, missed: bool) -> void:
	if not missed and point==Vector3.ZERO and not serves.has(server): return
	var row: Array=serves.get_or_add(server,[Vector2.ZERO,0.,0])
	if missed:
		var at:=Vector2(point.x,point.z)
		row[0]=row[0].lerp(at,.32) if row[2]>0 else at
		row[1]=minf(1.,row[1]+.32)
		row[2]+=1
	else:
		# Remember ordinary serves too. Repeated targeting builds a weaker read than an ace.
		if point!=Vector3.ZERO:
			var at:=Vector2(point.x,point.z)
			var repeated:bool=row[2]>0 and row[0].distance_to(at)<2.
			row[0]=row[0].lerp(at,.25) if row[2]>0 else at
			row[2]+=1
			row[1]=minf(.85,row[1]*.92+.10) if repeated else row[1]*.72
		else: row[1]*=.82
	dirty=true
	revision+=1

func serve_read(server: String) -> Vector3:
	var row: Array=serves.get(server,[])
	return Vector3.ZERO if row.is_empty() else Vector3(row[0].x,row[1],row[0].y)
