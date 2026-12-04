extends Control

const Court := preload("res://scripts/court_dimensions.gd")
const Scouting := preload("res://scripts/match_scouting.gd")
const Formation := preload("res://scripts/six_rotations.gd")
const SET := Color("#f7cc79")
const KILL := Color("#ff7468")
const SHIFT := Color("#77e8d5")
const SERVE := Color("#c6aaff")
const INK := Color("#e2edf4")
enum Danger { LOW, MEDIUM, HIGH }
const DANGER_COLORS := [Color("#48d885"),Color("#ffdc48"),Color("#ff544f")]
var sets: Array[Dictionary]=[]
var kills: Array[Dictionary]=[]
var positions: Array[Dictionary]=[]
var court_box := Rect2()
var serve_target := Vector3.INF
var set_share_caption := "Set share"
var compact := false
var front_row: Array[Dictionary]=[]

func _ready() -> void:
	custom_minimum_size.y=188 if compact else 245
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func display_front_row(game: Node3D, side: int) -> void:
	front_row.assign([{}, {}, {}])
	var rotation: int=game.setter_zones[side]
	var setter := {}
	for index in game.slots_for(side):
		var role: int=game.lineup_role(index)
		if Formation.zone(role,rotation) not in [2,3,4]: continue
		var athlete := scouting_athlete(game,index,rotation)
		var route: String=game.attack_route_for(index,rotation)
		var column := ["right","middle","left"].find(route)
		if column<0:
			setter={"jersey":athlete.jersey,"targets":[],"source":Vector2.INF,"observed":false}
			continue
		var plan_route: int=[2,0,1][column]
		var targets := scoring_targets(game.scouting.route_rows(athlete.id,rotation,plan_route),plan_route)
		var source: Vector2=game.scouting.set_landmark(athlete.id,rotation,plan_route)
		var observed := source.is_finite()
		if not observed:
			var lane: Vector3=game.attack_lane_for(index,rotation)
			source=Vector2(lane.x,lane.z)
		front_row[column]={"jersey":athlete.jersey,"targets":targets,"source":source,"observed":observed,
			"season_tendency":game.scouting.season_tendency(athlete.id) if targets.is_empty() else ""}
		var slot:int=game.opponent_route_slot(route) if side==1 else -1
		if slot>=0:
			var call:Vector2i=game.opponent_pattern[slot]
			front_row[column]["play"]="#%d %s · T%d"%[athlete.jersey,game.HitterLocations.LOCATION_NAMES[slot][call.x],call.y]
	if not setter.is_empty():
		for i in front_row.size():
			if not front_row[i].is_empty(): continue
			front_row[i]=setter
			break
	queue_redraw()

static func scouting_athlete(game:Node3D,index:int,rotation:int) -> Dictionary:
	var actor: Node3D=game.players[index]
	var role: int=game.lineup_role(index)
	if role in [2,5] and game.active_identities.get(index,-1)==6 and Formation.zone(role,rotation) in [2,3,4]:
		var side: int=game.team(index)
		var profile: Dictionary=game.middle_profiles[side][role]
		var jersey: int=profile.get("jersey_number",90+role)
		var id: String=profile.get("scouting_id","")
		if id.is_empty(): id=game.scouting_profile_id(side,profile.name,jersey)
		return {"name":profile.name,"jersey":jersey,"id":id}
	return {"name":actor.display_name,"jersey":actor.get_meta("school_jersey_number",index),"id":game.scouting_id(index)}

static func scoring_targets(records:Dictionary,route:int) -> Array[Dictionary]:
	var attempts := PackedInt32Array()
	var points := PackedInt32Array()
	var kills := PackedInt32Array()
	var sums := PackedVector2Array()
	attempts.resize(10)
	points.resize(10)
	kills.resize(10)
	sums.resize(10)
	for key: Vector3i in records:
		if key.y!=route or key.z<=0 or key.z>=attempts.size(): continue
		var row: Array=records[key]
		for outcome in Scouting.OUTCOMES.size(): attempts[key.z]+=int(row[outcome])
		points[key.z]+=int(row[0])+int(row[1])
		kills[key.z]+=int(row[0])
		sums[key.z]+=Vector2(row[5])
	var ranked: Array[int]=[]
	for zone in range(1,attempts.size()):
		if attempts[zone]>0: ranked.append(zone)
	# Keep the most productive lane and the next most-used lane on the compact court.
	ranked.sort_custom(func(a:int,b:int): return points[a]>points[b] if points[a]!=points[b] else attempts[a]>attempts[b])
	var total:=0
	for count in attempts: total+=count
	var targets: Array[Dictionary]=[]
	for zone in ranked.slice(0,2):
		var average := sums[zone]/float(kills[zone]) if kills[zone]>0 else zone_center(zone)
		var risk := Danger.LOW
		if points[zone]>0:
			risk=Danger.HIGH if points[zone]>=2 and 2*points[zone]>=attempts[zone] else Danger.MEDIUM
		targets.append({"point":opponent_point(Vector3(average.x,0.,average.y)),
			"attempt_pct":roundi(100.*attempts[zone]/total),"score_pct":roundi(100.*points[zone]/attempts[zone]),"risk":risk})
	return targets

static func zone_center(zone:int) -> Vector2:
	var cell := [2,3,4,7,8,9,1,6,5].find(zone)
	var column := cell%3
	var row := floori(cell/3.)
	return Vector2((1-column)*Court.WIDTH/3.,Court.NET_Z+(row+.5)*Court.HALF_LENGTH/3.)

func draw_front_row() -> void:
	var font:=ThemeDB.fallback_font
	var legend:=["Danger","Med danger","Safe"]
	var legend_width:=ceilf(font.get_string_size("Med danger",HORIZONTAL_ALIGNMENT_LEFT,-1,11).x)+16.
	var top:=7.
	if front_row.any(func(row:Dictionary)->bool: return row.has("play")):
		var width:=(size.x-16.)/3.
		for i in front_row.size():
			draw_string(font,Vector2(8.+width*i,14.),front_row[i].get("play",""),HORIZONTAL_ALIGNMENT_CENTER,width,12,SET)
		top+=18.
	var court := Rect2(Vector2(8.,top),Vector2(size.x-24.-legend_width,size.y-23.-top))
	var captions:Array[Dictionary]=[]
	var occupied:Array[Rect2]=[]
	var front_depth := court.size.y*.22
	var net_y := court.position.y+front_depth
	var depth_pixels := court.end.y-net_y
	draw_rect(court,Color("#143140"))
	draw_rect(Rect2(court.position,Vector2(court.size.x,front_depth)),Color("#263947"))
	for i in front_row.size():
		var athlete := front_row[i]
		if athlete.is_empty(): continue
		var source: Vector2=athlete.source
		var across_start := clampf(.5+source.x/Court.WIDTH,.025,.975) if source.is_finite() else float([.15,.5,.85][i])
		var depth_start := clampf((Court.NET_Z-source.y)/3.,.12,.82) if source.is_finite() else .31
		var start := Vector2(court.position.x+court.size.x*across_start,net_y-front_depth*depth_start)
		for lane: Dictionary in athlete.targets:
			var target: Vector3=lane.point
			var depth := clampf((Court.NET_Z-target.z)/Court.HALF_LENGTH,0.,1.)
			var across := clampf(.5-target.x/Court.WIDTH,0.,1.)
			var finish := Vector2(court.position.x+across*court.size.x,net_y+depth*depth_pixels)
			var spread := start.direction_to(finish).orthogonal()*lerpf(9.,22.,depth)
			var a := (finish+spread).clamp(court.position, court.end)
			var b := (finish-spread).clamp(court.position, court.end)
			var color: Color=DANGER_COLORS[lane.risk]
			draw_colored_polygon(PackedVector2Array([start,a,b]),Color(color,.34 if lane.risk==Danger.HIGH else .19))
			draw_polyline(PackedVector2Array([start,a,b,start]),Color(color,.92),1.4,true)
			var base:=(a+b)*.5
			var axis:=start.direction_to(base)
			if axis.x<0.: axis=-axis
			var stats:="%d%% / %d%%"%[lane.attempt_pct,lane.score_pct]
			var placed:=false
			for pt in range(12,6,-1):
				var extent:=font.get_string_size(stats,HORIZONTAL_ALIGNMENT_LEFT,-1,pt)
				for fraction:float in [.74,.60,.84,.47]:
					var center:=start.lerp(base,fraction)
					var bounds:=Rect2(center,Vector2.ZERO)
					var fits:=true
					for x in [-.5,.5]:
						for y in [-.5,.5]:
							var corner:Vector2=center+axis*extent.x*x+axis.orthogonal()*extent.y*y
							bounds=bounds.expand(corner)
							if not Geometry2D.point_is_inside_triangle(corner,start,a,b): fits=false
					if not fits: continue
					for used in occupied:
						if used.intersects(bounds): fits=false
					if not fits: continue
					captions.append({"center":center,"angle":axis.angle(),"text":stats,"pt":pt,"width":extent.x})
					occupied.append(bounds)
					placed=true
					break
				if placed: break
			if not placed:
				captions.append({"center":start.lerp(base,.72),"angle":axis.angle(),"text":stats,"pt":7,"width":font.get_string_size(stats,HORIZONTAL_ALIGNMENT_LEFT,-1,7).x})
		var tendency:String=athlete.get("season_tendency","")
		if not tendency.is_empty():
			var area:=court.size.x/3.
			var caption:=Vector2(court.position.x+i*area,net_y+15.)
			draw_string_outline(font,caption,tendency,HORIZONTAL_ALIGNMENT_CENTER,area,10,3,Color.BLACK)
			draw_string(font,caption,tendency,HORIZONTAL_ALIGNMENT_CENTER,area,10,INK)
		var label:="#%d"%athlete.jersey
		var origin:=Vector2(clampf(start.x-16.,court.position.x,court.end.x-34.),start.y+2.)
		draw_string_outline(font,origin,label,HORIZONTAL_ALIGNMENT_CENTER,34,13,4,Color.BLACK)
		draw_string(font,origin,label,HORIZONTAL_ALIGNMENT_CENTER,34,13,INK)
	for caption in captions:
		draw_set_transform(caption.center,caption.angle,Vector2.ONE)
		var baseline:=Vector2(-float(caption.width)*.5,(font.get_ascent(caption.pt)-font.get_descent(caption.pt))*.5)
		draw_string_outline(font,baseline,caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.pt,3,Color.BLACK)
		draw_string(font,baseline,caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.pt,INK)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	for i in legend.size():
		var pos:=Vector2(court.end.x+10.,court.get_center().y+(i-1)*18.)
		var color:Color=DANGER_COLORS[2-i]
		draw_rect(Rect2(pos-Vector2(0.,7.),Vector2(6.,6.)),color)
		draw_string(font,pos+Vector2(10.,0.),legend[i],HORIZONTAL_ALIGNMENT_LEFT,-1,11,INK)
	draw_string(font,Vector2(0.,size.y-4.),"Attempt % / Scoring %",HORIZONTAL_ALIGNMENT_CENTER,size.x,12,INK)
	draw_rect(court,Color("#829da9"),false,1.)
	draw_line(Vector2(court.position.x,net_y),Vector2(court.end.x,net_y),Color(INK,.78),1.4,true)

func display(game: Node3D, side: int, player: String, area: int, route_filter: int, rotation_filter := -1) -> void:
	sets.clear()
	kills.clear()
	positions.clear()
	serve_target=Vector3.INF
	var serve_strength := .24
	var live_rotation: int=game.setter_zones[1-side]
	var rotation := rotation_filter if rotation_filter>0 else live_rotation
	var statistics_rotation := 0 if rotation_filter==0 else rotation
	set_share_caption="Set share S%d"%rotation if statistics_rotation==0 else "Set share"
	var candidates := {}
	var total_sets := 0
	var scripted_routes: Dictionary=game.attack_options if game.external_point_reset and side==0 else {}
	for index in game.slots_for(1-side):
		var athlete := scouting_athlete(game,index,rotation)
		var id: String=athlete.id
		if player.is_empty() or player==id:
			var serve: Vector3=game.scouting.serve_read(id)
			if serve.y>=serve_strength:
				serve_strength=serve.y
				serve_target=opponent_point(Vector3(serve.x,.04,serve.z))
		var route_name: String=game.attack_route_for(index,rotation)
		if route_name.is_empty() or (not scripted_routes.is_empty() and not scripted_routes.has(route_name)): continue
		var lane: Vector3=game.attack_lane_for(index,rotation)
		if not lane.is_finite(): continue
		var point := opponent_point(lane)
		var key: Vector3i=game.shot_coverage_key(side,index,point.x)
		var plan_route: int=game.scouting_attack_route(index,key,rotation)
		var count: int=game.scouting.sets_for(id,rotation,area,plan_route)
		total_sets+=count
		if id not in candidates: candidates[id]={}
		candidates[id][plan_route]=point
		if (player.is_empty() or id==player) and (route_filter<0 or route_filter==plan_route):
			var label := "#%d %s"%[athlete.jersey,route_name.capitalize()]
			if scripted_routes.has(route_name): label+=" T%d"%scripted_routes[route_name]
			sets.append({"point":point,"label":label,"count":count})
	for option in sets: option["total"]=total_sets
	var sheet_players: Array = candidates.keys() if player.is_empty() else [player]
	var strongest := 0.
	var focus := Vector3.INF
	var read := Vector3.ZERO
	var wipes := 0
	var scoring_lanes := {}
	var swings := {}
	for id: String in sheet_players:
		var contexts := {}
		var records: Dictionary=game.scouting.rows(id,statistics_rotation)
		for key: Vector3i in records:
			if (area>=0 and key.x!=area) or (route_filter>=0 and key.y!=route_filter): continue
			var lanes: Dictionary=candidates.get(id,{})
			var source: Vector3=lanes.get(key.y,route_point(key.y))
			var row: Array=records[key]
			for result in Scouting.OUTCOMES.size():
				swings[key.y]=int(swings.get(key.y,0))+int(row[result])
			if key.z>0 and row[0]>0:
				var scoring: Dictionary=scoring_lanes.get_or_add(Vector2i(key.y,key.z),
					{"from":source,"sum":Vector2.ZERO,"count":0,"route":key.y})
				scoring["sum"]+=row[5]
				scoring["count"]+=row[0]
			var context := Vector2i(key.x,key.y)
			if contexts.has(context) or not lanes.has(key.y): continue
			contexts[context]=true
			var learned: Vector3=game.scouting.read(id,key.x,key.y,statistics_rotation)
			var tools: int=game.scouting.wipes(id,key.x,key.y,statistics_rotation)
			var priority := maxf(learned.y, .22*tools)
			if priority<=strongest: continue
			strongest=priority
			focus=source
			var landing := opponent_point(Vector3(learned.x,.04,learned.z))
			read=Vector3(landing.x,learned.y,landing.z)
			wipes=tools
	var ranked := scoring_lanes.values()
	ranked.sort_custom(func(a: Dictionary,b: Dictionary): return a.count>b.count)
	for shot: Dictionary in ranked.slice(0,5):
		var average: Vector2=shot.sum/float(shot.count)
		kills.append({"from":shot.from,"to":opponent_point(Vector3(average.x,.04,average.y)),"count":shot.count,"total":swings[shot.route]})
	if not focus.is_finite() and sets.size()==1: focus=sets[0].point
	build_positions(game,side,focus,read,wipes)
	var setter_x := 1.4 if area<1 or area>5 else (3-area)*1.4
	set_meta("set_source",Vector3(setter_x,.04,Court.NET_Z+(1.9 if area==6 else .85)))
	queue_redraw()

func build_positions(game: Node3D, side: int, focus: Vector3, read: Vector3, wipes: int) -> void:
	var pin := focus.is_finite() and absf(focus.x)>=2.5
	var roles: Vector3i=game.pin_coverage_roles(side,focus.x) if pin else Vector3i(-1,-1,-1)
	var attack_x := focus.x if pin else 0.
	var primary: int=game.back_row_cover_player(side,read,roles.z,attack_x,true)
	var neighbor: int=game.adjacent_back_row(side,primary,roles.z,attack_x,true)
	var aim := 0.
	if pin and roles.x>=0:
		aim=game.pin_coverage_x(focus,read,game.block_tool_strength(roles.x,wipes),roles.x)
	for index in game.slots_for(side):
		var role: int=game.lineup_role(index)
		var base: Vector3=game.formation_home(index,true)
		var target := base
		var front: bool=Formation.zone(role,game.setter_zones[side]) in [2,3,4]
		if pin and index==roles.x: target=Vector3(aim,.04,3.42)
		elif pin and index==roles.y: target=Vector3(aim-signf(attack_x)*.68,.04,3.42)
		elif pin and front: target.z=minf(target.z,2.10)
		elif focus.is_finite() and front and index==game.front_middle(side):
			var shift:float=0. if game.is_human(index) else game.repeated_block_shift(index,focus,read)
			target=Vector3(focus.x+shift,.04,3.42)
		if not front:
			if index==roles.z: target=game.pin_line_cover(target,attack_x)
			target=game.shift_backcourt_cover(index,target,read,primary,roles.z,attack_x,neighbor)
		var label: String="L" if game.active_identities.get(index,-1)==6 else Formation.SHORT[role]
		positions.append({"base":base,"target":target,"label":label})

static func opponent_point(point: Vector3) -> Vector3:
	return Vector3(-point.x,point.y,2.*Court.NET_Z-point.z)

static func route_point(route: int) -> Vector3:
	var x := (Court.HALF_WIDTH-.75)*float([0,-1,1][route%3])
	return Vector3(x,.04,Court.NET_Z+(2.12 if route>=3 else .80))

func court_point(point: Vector3) -> Vector2:
	return court_box.position+Vector2((.5-point.x/Court.WIDTH)*court_box.size.x,
		(3.7+Court.NET_Z-point.z)/12.7*court_box.size.y)

func _draw() -> void:
	if compact:
		draw_front_row()
		return
	var font := ThemeDB.fallback_font
	court_box=Rect2(Vector2(12,9),Vector2(maxf(1.,size.x-24.),maxf(1.,size.y-37.)))
	var top := court_box.position
	var net := court_point(Vector3(Court.HALF_WIDTH,0.,Court.NET_Z)).y
	draw_rect(court_box,Color("#143140"))
	draw_rect(Rect2(top,Vector2(court_box.size.x,net-top.y)),Color("#263947"))
	for depth in [Court.NET_Z+3.,Court.NET_Z-3.]:
		var y := court_point(Vector3(0.,0.,depth)).y
		draw_line(Vector2(top.x,y),Vector2(court_box.end.x,y),Color("#63808d"),1.,true)
	draw_rect(court_box,Color("#adbfca"),false,1.5)
	for cell in [[Vector2(.83,.82),"1"],[Vector2(.83,.13),"2"],[Vector2(.5,.13),"3"],
			[Vector2(.17,.13),"4"],[Vector2(.17,.82),"5"],[Vector2(.5,.82),"6"]]:
		var at:=Vector2(top.x+float(cell[0].x)*court_box.size.x,net+float(cell[0].y)*(court_box.end.y-net))
		draw_string(font,at,str(cell[1]),HORIZONTAL_ALIGNMENT_CENTER,-1,14,Color("#7996a3"))
	for shot in kills:
		var start := court_point(shot.from)
		var finish := court_point(shot.to)
		var spread := 19.+minf(14.,shot.count*2.)
		var edge := (finish-start).normalized().orthogonal()*spread
		draw_colored_polygon(PackedVector2Array([start,finish+edge,finish-edge]),Color(KILL,.13))
		arrow(start,finish,Color(KILL,.75),true)
		draw_circle(finish,clampf(14.+sqrt(float(shot.count))*2.,16.,23.),Color(KILL,.94),true,-1.,true)
		caption(finish-Vector2(0.,4.),rate(shot.count,shot.total),Color("#29171b"))
		caption(finish+Vector2(0.,8.),"%d/%d"%[shot.count,shot.total],Color("#29171b"))
	draw_line(Vector2(top.x,net),Vector2(court_box.end.x,net),INK,2.,true)
	var source := court_point(get_meta("set_source",Vector3(1.4,.04,4.85)))
	for option in sets:
		var end := court_point(option.point)
		arrow(source,end,SET,option.count==0)
		var label: String=option.label
		var x := clampf(end.x,top.x+58.,court_box.end.x-58.)
		caption(Vector2(x,end.y-28.),label,SET)
		if option.total>0:
			caption(Vector2(x,end.y-15.),"%s · %d/%d"%[rate(option.count,option.total),option.count,option.total],SET)
	draw_circle(source,5.,SET,true,-1.,true)
	if serve_target.is_finite():
		var at := court_point(serve_target)
		draw_polyline(PackedVector2Array([at+Vector2.UP*8.,at+Vector2.RIGHT*8.,at+Vector2.DOWN*8.,at+Vector2.LEFT*8.,at+Vector2.UP*8.]),SERVE,2.,true)
	for position in positions:
		var base := court_point(position.base)
		var target := court_point(position.target)
		if base.distance_to(target)>2.:
			draw_circle(base,8.,Color(SHIFT,.45),false,1.5,true)
			arrow(base,target,SHIFT,false)
		draw_circle(target,12.,Color("#103843"),true,-1.,true)
		draw_circle(target,12.,SHIFT,false,1.4,true)
		caption(target,position.label,SHIFT)
	draw_string(font,Vector2(top.x,court_box.end.y+20.),set_share_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13,SET)
	draw_string(font,Vector2(top.x+94.,court_box.end.y+20.),"Kills per swing",HORIZONTAL_ALIGNMENT_LEFT,-1,13,KILL)
	draw_string(font,Vector2(top.x+233.,court_box.end.y+20.),"Block / defense",HORIZONTAL_ALIGNMENT_LEFT,-1,13,SHIFT)
	if serve_target.is_finite():
		draw_string(font,Vector2(top.x+350.,court_box.end.y+20.),"Serve pressure",HORIZONTAL_ALIGNMENT_LEFT,-1,13,SERVE)

func arrow(start: Vector2, finish: Vector2, color: Color, dashed: bool) -> void:
	if start.distance_squared_to(finish)<4.: return
	if dashed: draw_dashed_line(start,finish,color,1.4,6.)
	else: draw_line(start,finish,color,1.7,true)
	var head := finish.direction_to(start)*7.
	draw_line(finish,finish+head.rotated(.52),color,1.5,true)
	draw_line(finish,finish+head.rotated(-.52),color,1.5,true)

func caption(at: Vector2, value: String, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	draw_string(font,at+Vector2(-width*.5,4.),value,HORIZONTAL_ALIGNMENT_LEFT,-1,12,color)

static func rate(hits: int, samples: int) -> String:
	return "%d%%"%roundi(100.*hits/samples) if samples>0 else "—"
