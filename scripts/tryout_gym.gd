extends "res://scripts/preview_court.gd"

var club_name := "F A L C O N S"
var league_tier:=-1
var club_mark:Texture2D
var arena_attendance := 0
var club_color := Color("8b2035")

const Contacts = preload("res://scripts/gym_physics.gd")
const CEILING_HEIGHT := 12.0
const FRONT_BENCH_X := 11.8
# Group identical static pieces per side so the renderer can still cull a whole bank.
var static_batches := {}
var rear_extension := 0.0
var camera_interior:=AABB()
var stand_overhang:=Rect2()

# Pieces on and in front of each end wall, plus the stepped corner stands beside
# the serving area. Rendering layers hide them so seats, collisions and the
# scoreboard's own visibility are untouched.
const END_NEAR := -13.5
const END_FAR := 17.3
var end_parts := {-1:[],1:[]}
var corner_parts := {-1:[],1:[]}
var hidden_layers := {}
var opened_end := 0
var opened_corner := 0

# The far wall and its pads stand closer to the court, and switching ends puts them behind the player.
func back_wall_limit() -> float:
	return 2.*CourtDimensions.NET_Z-18.9 if transform.basis.z.z<0. and camera_interior.has_volume() else -15.1

static func wall_end(z:float) -> int:
	return int(z>END_FAR)-int(z<END_NEAR)

func collect_end_parts() -> void:
	for part in get_children():
		if not part is Node3D: continue
		var z:float=part.position.z
		if part is MultiMeshInstance3D and part.multimesh.instance_count>0: z=part.multimesh.get_instance_transform(0).origin.z
		if part.name.begins_with("End terrace") or part.get_meta("corner_stand",false): corner_parts[-1 if z<4. else 1].append(part)
		elif wall_end(z)!=0 and not part is ReflectionProbe: end_parts[wall_end(z)].append(part)

func show_parts(parts:Array,shown:bool) -> void:
	for part:Node3D in parts:
		var visuals:Array=part.find_children("*","GeometryInstance3D",true,false)
		if part is GeometryInstance3D: visuals.append(part)
		for visual:GeometryInstance3D in visuals:
			if not shown and visual.layers!=0:
				hidden_layers[visual]=visual.layers
				visual.layers=0
			elif shown and hidden_layers.has(visual):
				visual.layers=hidden_layers[visual]
				hidden_layers.erase(visual)

# Drop the end wall once the camera has moved out through it.
func open_for_camera(eye:Vector3) -> void:
	if not camera_interior.has_volume(): return
	var z:=to_local(eye).z
	var end:=int(z>camera_interior.end.z+.05)-int(z<camera_interior.position.z-.05)
	if end==opened_end: return
	if opened_end!=0: show_parts(end_parts[opened_end],true)
	opened_end=end
	if end!=0: show_parts(end_parts[end],false)

# Clear the corner stands while someone serves from beside or behind them.
func open_corner(server:Vector3,serving:bool) -> void:
	var at:=to_local(server)
	var end:=0
	if serving and (absf(at.x)>6.4 or absf(at.z-4.)>14.5): end=-1 if at.z<4. else 1
	if end==opened_corner: return
	if opened_corner!=0: show_parts(corner_parts[opened_corner],true)
	opened_corner=end
	if end!=0: show_parts(corner_parts[end],false)

# Clip along the viewing ray to retain orbit and elevation, including after a side change.
func indoor_eye(focus:Vector3,eye:Vector3) -> Vector3:
	var origin:=to_local(focus)
	var desired:=to_local(eye)
	if not camera_interior.has_point(origin): return eye
	if not camera_interior.has_point(desired):
		var edge=camera_interior.intersects_segment(desired,origin)
		if edge==null: return focus
		desired=edge
	elif not inside_stands(desired): return eye
	# A low side view can end up under a bench or behind a spectator.
	for step in 96:
		var point:=desired.lerp(origin,step/96.)
		if not inside_stands(point): return to_global(point)
	return focus

func inside_stands(point:Vector3) -> bool:
	if absf(point.z-3.)>14.: return false
	var side:=absf(point.x)
	var row:=(side-FRONT_BENCH_X+.6)/.69
	# Clear the seat and a seated spectator's head in that row.
	if row>=0. and point.y<.48+row*.37+1.15: return true
	return stand_overhang.has_area() and stand_overhang.has_point(Vector2(side,point.y))

var brace_transforms: Array[Transform3D]=[]
var digits: Array[Array] = []
var suspended_scores:Array[Label3D]=[]
var board_headings: Array[Label3D] = []
var board_values := Vector2i(-1,-1)
var stand_rows := 4
var benches: Array[MeshInstance3D] = []
var spectator_seats: Array = []

func box(label_: String,size_: Vector3,center: Vector3,style: Material) -> MeshInstance3D:
	var part := super.box(label_,size_,center,style)
	var is_wall := label_ in ["North wall","South wall","Side masonry","Wall pad","Bleacher bench"]
	if is_wall: part.add_to_group("gym_wall")
	if label_ in ["Wall pad","Runoff","North wall","South wall","Side masonry","Ceiling","Bleacher bench","Folding support","LeftPostPadding","RightPostPadding"]:
		var shape := BoxShape3D.new()
		shape.size = size_
		Contacts.solid(part,shape,Contacts.GYM|Contacts.GYM_WALL if is_wall else Contacts.GYM)
	if label_ in ["Terrace riser","Tier seat back","Glulam ridge span","Glulam column","Bleacher bench","Seat front lip","Seat underframe","Bleacher foot plate","Folding support","Fixture suspension","Daylight glazing","Clerestory frame","Roof steel","Truss lower chord","Truss chord","Wall pad","Fixture diffuser","Championship felt","Backboard square"]:
		var key := [label_,size_,signf(center.x),style.get_instance_id(),wall_end(center.z)]
		if not static_batches.has(key): static_batches[key]=[]
		static_batches[key].append(part)
	if label_=="Bleacher bench": benches.append(part)
	return part

func build_enclosure() -> void:
	# This gym builds its own masonry enclosure around the stands.
	pass

func _ready() -> void:
	floorboard_count=1 # The maple shader draws the boards continuously across one deck.
	super()
	# One continuous collider matches the visible maple instead of leaving a
	# six-centimetre gap above the lower runoff collider.
	var deck := Node3D.new()
	add_child(deck)
	deck.position = Vector3(0,0.01,4)
	var deck_shape := BoxShape3D.new()
	deck_shape.size = Vector3(CourtDimensions.WIDTH,0.06,2.*CourtDimensions.HALF_LENGTH)
	Contacts.solid(deck,deck_shape,Contacts.GYM)
	var maple := ShaderMaterial.new()
	maple.shader = preload("res://assets/gym/maple.gdshader")
	maple.set_shader_parameter("court_half_size",Vector2(CourtDimensions.HALF_WIDTH,CourtDimensions.HALF_LENGTH))
	var emblem:=club_mark if club_mark else preload("res://assets/gym/falcon.svg")
	maple.set_shader_parameter("crest",emblem)
	maple.set_shader_parameter("perimeter",club_color)
	get_node("Runoff").material_override = maple
	get_node("Floorboard0").material_override = maple
	if league_tier == 2:
		build_premier_bowl()
		return
	var block := ShaderMaterial.new()
	block.shader = preload("res://assets/gym/masonry.gdshader")
	var venue_key := 0 if club_name=="F A L C O N S" else club_name.hash()
	stand_rows = 4 + venue_key % 3
	var bench_length := 8. + .20 * (venue_key % 5)
	var paint := material("a12b40" if venue_key==0 else club_color.to_html(false))
	var wood := ShaderMaterial.new()
	wood.shader=preload("res://assets/gym/bleacher_wood.gdshader")
	var summit:=club_name.to_lower().contains("summit")
	var gallery_style:=2 if summit else (0 if club_name.to_lower().contains("falcon") else venue_key%4)
	var arena_bowl:=league_tier in [0,1,2]
	if arena_bowl:
		gallery_style=3
		stand_rows = [7,12,17][league_tier]
	var half_width: float = [19.,24.,31.][league_tier] if arena_bowl else 16.3
	var roof: float = [14.,20.,29.][league_tier] if arena_bowl else CEILING_HEIGHT
	maple.set_shader_parameter("sport_surface",gallery_style in [2,3])
	maple.set_shader_parameter("seam_strength",.16 if gallery_style==2 else 0.)
	var timber_tones := ["d8a870","b88756","e0c297","c6966c"]
	wood.set_shader_parameter("timber",Color(timber_tones[gallery_style]))
	var steel := material("779099" if summit else "666e70")
	var white := material("e7dfc9")
	var seats:Material=material(club_color.lightened(.23).to_html(false)) if arena_bowl else wood
	# Leave space for the near plane, wall pads and roof trusses.
	camera_interior=AABB(Vector3(-half_width,0.,-16.-rear_extension),Vector3(half_width*2.,roof,35.8+rear_extension)).grow(-.85)
	stand_overhang=Rect2()
	if arena_bowl and league_tier>0:
		var bowl_rows:=8+league_tier*2
		var inner:=half_width-1.6-bowl_rows*.72
		stand_overhang=Rect2(inner,7.5,half_width-inner,(league_tier-1)*6.+bowl_rows*.47+2.)
	box("North wall",Vector3(half_width*2.+.4,roof,.3),Vector3(0,roof*.5,19.8),block)
	box("South wall",Vector3(half_width*2.+.4,roof,.3),Vector3(0,roof*.5,-16-rear_extension),block)
	box("Ceiling",Vector3(half_width*2.+.4,.2,36+rear_extension),Vector3(0,roof,2-rear_extension*.5),white)
	for side in [-1,1]:
		box("Side masonry",Vector3(.25,roof,36+rear_extension),Vector3(side*half_width,roof*.5,2-rear_extension*.5),block)
		for row in stand_rows:
			var x: float = side*(FRONT_BENCH_X+row*0.69)
			var height := .48+row*.37
			for center in [-6.,3.,12.]:
				box("Bleacher bench",Vector3(.65,.15,bench_length),Vector3(x,height,center),seats)
				if arena_bowl:
					box("Terrace riser",Vector3(.68,height-.10,bench_length),Vector3(x,(height-.10)*.5,center),steel)
					box("Tier seat back",Vector3(.08,.29,bench_length),Vector3(x+side*.27,height+.20,center),seats)
				box("Seat front lip",Vector3(.037,.036,bench_length-.02),Vector3(x-side*.312,height+.048,center),wood)
				box("Seat underframe",Vector3(.06,.085,bench_length-.04),Vector3(x,height-.115,center),steel)
			for z in [-9,-5,-1,3,7,11,15]:
				box("Bleacher foot plate",Vector3(.30,.028,.22),Vector3(x,.018,z),steel)
				brace(Vector3(x,.10,z),Vector3(x,height-.1,z+.75),.045,steel)
				box("Folding support",Vector3(0.1,0.45+row*0.37,0.1),Vector3(x,(0.45+row*0.37)/2,z),steel)
		if arena_bowl:
			for upper_level in league_tier:
				var rows := 8 + league_tier * 2
				for row in rows:
					var distance := half_width - 1. - (rows-row)*.72
					var y := 8. + upper_level*6. + row*.47
					box("Upper bowl tread",Vector3(.74,.48,33.),Vector3(side*distance,y,1.8),steel)
					box("Upper bowl seating",Vector3(.39,.33,32.),Vector3(side*(distance+.12),y+.38,1.8),seats)
	for dir in [-1,1]:
		var z := 19.57 if dir==1 else -15.8-rear_extension
		box("Painted stripe",Vector3(32.5,0.42,0.08),Vector3(0,3.1,z),paint)
		var banners := 5 - venue_key % 3
		for i in banners:
			var x := (i-(banners-1)*.5)*(3.4 if gallery_style==0 else 1.68)
			if gallery_style!=0: x+=(-6.5 if i<banners/2 else 6.5)
			var banner_y:=6.9 if gallery_style!=0 else 5.5
			box("Championship felt",Vector3(1.5,2.3,0.07),Vector3(x,banner_y,z-dir*0.10),paint)
			var label := Label3D.new()
			label.text = "VARSITY\n\u25c6\n%d" % (2006+i*3-venue_key%11)
			label.font_size = 40
			label.pixel_size = 0.0068
			label.position = Vector3(x,banner_y,z-dir*0.16)
			if dir==1: label.rotation.y = PI
			add_child(label)
	for z in [-13,-8,-3,2,7,12,17]:
		if gallery_style==2:
			for side in [-1,1]:
				var rib:=box("Laminated haunch",Vector3(8.8,.58,.4),Vector3(side*12.25,9.7,z),wood)
				rib.rotation.z=-side*.36
				box("Glulam column",Vector3(.40,8.26,.40),Vector3(side*16.15,4.13,z),wood)
			box("Glulam ridge span",Vector3(16.5,.50,.40),Vector3(0,11.20,z),wood)
		box("Roof steel",Vector3(32.6,0.2,0.18),Vector3(0,11.55,z),steel)
		box("Truss lower chord",Vector3(32.4,.09,.10),Vector3(0,10.91,z),steel)
		for bay in 10:
			var x := -16.2+bay*3.24
			brace(Vector3(x,11.52,z),Vector3(x+1.62,10.94,z),.06,steel)
			brace(Vector3(x+1.62,10.94,z),Vector3(x+3.24,11.52,z),.06,steel)
		for x in [-5,5]:
			box("Fixture suspension",Vector3(.035,.14,.035),Vector3(x,11.46,z),steel)
			box("Fluorescent bank",Vector3(2.8,0.1,0.32),Vector3(x,11.38,z),material("fff3cc"))


	var padding := material(club_color.lightened(.13).to_html(false))
	for end in [-1,1]:
		var face:=19.32 if end==1 else -15.62-rear_extension
		for wing in [-1,1]:
			match gallery_style:
				1:
					box("Gallery balcony",Vector3(7,.32,1.2),Vector3(wing*10,4.6,face-end*.6),wood)
					box("Gallery balustrade",Vector3(7,.84,.14),Vector3(wing*10,5.16,face-end*1.12),paint)
				2:
					box("Timber gallery plinth",Vector3(8.6,.35,1.8),Vector3(wing*10.4,3.35,face-end*.94),wood)
					box("Gallery handrail",Vector3(8.6,.065,.065),Vector3(wing*10.4,4.45,face-end*1.78),steel)
					for bay in 5:
						box("Gallery baluster",Vector3(.055,1.08,.055),Vector3(wing*(6.3+bay*2.05),3.92,face-end*1.78),steel)
					box("Gallery glazing",Vector3(8.6,1.60,.09),Vector3(wing*10.4,4.55,face),material("88a9b0"))
				3:
					for bay in 3:
						box("Viewing suite glass",Vector3(2.4,1.75,.16),Vector3(wing*(7.+bay*2.7),5.7,face),material("7295a0"))
					box("Suite fascia",Vector3(8.4,.55,.5),Vector3(wing*9.7,4.55,face),paint)

	for i in 12:
		box("Wall pad",Vector3(0.88,1.95,0.16),Vector3((i-5.5)*0.92,1.0,19.43),padding)
	box("Scoreboard",Vector3(3.8,1.45,0.18),Vector3(0,3.85,19.41),material("35262a"))
	board_headings.append(wall_text("SETS",Vector3(.91,4.19,19.29),.003,Color.FLORAL_WHITE))
	board_headings.append(wall_text("GOAL",Vector3(-.91,4.19,19.29),.003,Color.FLORAL_WHITE))
	for x in [1.52,1.11,.70,-.36,-.77,-1.18]: add_digit(float(x))
	update_board(0)
	for x in [-8.2,8.2]:
		box("Gym exit",Vector3(2.1,2.4,0.14),Vector3(x,1.2,19.42),material("656f61"))
		box("Door rail",Vector3(1.8,0.06,0.12),Vector3(x,1.1,19.3),steel)
		wall_text("EXIT",Vector3(x,2.67,19.32),0.003,Color.PALE_GREEN)
	if arena_bowl:
		var fascia:=material(club_color.darkened(.38).to_html(false))
		var shell:=material("899297")
		for end in [-1,1]:
			for wing in [-1,1]:
				for row in 4:
					var h:=.4+row*.42
					box("End terrace",Vector3(6.8,h,.73),Vector3(wing*10.8,h*.5,4.+end*(12.3+row*.74)),shell).set_meta("corner_stand",true)
				box("Suite ribbon",Vector3(7.4,.36,.16),Vector3(wing*10.8,4.62,4.+end*14.7),fascia).set_meta("corner_stand",true)
		box("Suspended arena display",Vector3(3.5,1.42,2.1),Vector3(0,9.87,4.),material("172e3b"))
		box("Display ribbon",Vector3(3.56,.20,2.16),Vector3(0,9.17,4.),paint)
		for end in [-1,1]:
			wall_text(club_name.to_upper(),Vector3(0,10.15,4.+end*1.07),.004,Color.WHITE).rotation.y=PI if end<0 else 0.
			var panel:=wall_text("",Vector3(0,9.65,4.+end*1.07),.004,Color.FLORAL_WHITE)
			panel.rotation.y=PI if end<0 else 0.
			suspended_scores.append(panel)
	build_gallery(steel,paint,gallery_style)
	batch_static_geometry()
	var steel_web := MultiMesh.new()
	steel_web.transform_format=MultiMesh.TRANSFORM_3D
	steel_web.mesh=BoxMesh.new()
	steel_web.instance_count=brace_transforms.size()
	for i in brace_transforms.size(): steel_web.set_instance_transform(i,brace_transforms[i])
	var webs := MultiMeshInstance3D.new()
	webs.multimesh=steel_web
	webs.material_override=steel
	add_child(webs)
	brace_transforms.clear()
	for side in [-1,1]:
		var crest := Sprite3D.new()
		crest.texture = emblem
		crest.pixel_size = 3.1/maxi(1,emblem.get_width())
		crest.position = Vector3(side*16.02,4.35,2.1)
		crest.rotation.y = -side*PI*.5
		crest.shaded = true
		add_child(crest)
	wall_text(club_name.to_upper(),Vector3(0,7.47,19.45),.010,club_color)
	collect_end_parts()
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0,5,2)
	probe.size = Vector3(33,14,38+rear_extension)
	probe.box_projection = true
	probe.interior = true
	probe.intensity = 0.65
	add_child(probe)

func add_bowl_ball_stop(body:StaticBody3D,center:Vector3,facing:Basis,size_:Vector3) -> void:
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size_
	collider.shape=shape
	collider.transform=Transform3D(facing,center)
	body.add_child(collider)

func add_bowl_tier_collision(body:StaticBody3D,front:Vector3,back:Vector3,tangent:Vector3,width:float,outer_width:float) -> void:
	# One solid ramp per seating section catches balls above the front railing.
	var vertices:=PackedVector3Array()
	for edge:float in [-1.,1.]:
		var near_corner:=front+tangent*width*.58*edge
		var far_corner:=back+tangent*outer_width*.58*edge
		vertices.append(near_corner)
		vertices.append(far_corner)
		vertices.append(Vector3(near_corner.x,0.,near_corner.z))
		vertices.append(Vector3(far_corner.x,0.,far_corner.z))
	var shape:=ConvexPolygonShape3D.new()
	shape.points=vertices
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	body.add_child(collider)

func build_premier_bowl() -> void:
	var structure := material("263447")
	var seating := material(club_color.darkened(.30).to_html(false))
	var ribbon := StandardMaterial3D.new()
	ribbon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ribbon.albedo_color = club_color.lightened(.30)
	var center := Vector3(0,0,4)
	box("Arena apron",Vector3(92,.24,102),center+Vector3.DOWN*.22,structure)
	box("Arena roof",Vector3(116,.8,128),center+Vector3.UP*36.,structure)

	var terraces: Array[Transform3D] = []
	var seat_backs: Array[Transform3D] = []
	var ribbons: Array[Transform3D] = []
	var shell: Array[Transform3D] = []
	var bowl_contacts:=StaticBody3D.new()
	bowl_contacts.collision_layer=Contacts.GYM_WALL
	bowl_contacts.collision_mask=0
	add_child(bowl_contacts)
	const SECTIONS := 36
	for section in SECTIONS:
		var angle := TAU*(section+.5)/SECTIONS
		var radial := Vector3(cos(angle),0,sin(angle))
		var facing := Basis(Vector3.UP,-angle)
		var wall_origin := center+radial*Vector3(52,0,57)+Vector3.UP*18.
		shell.append(Transform3D(facing.scaled_local(Vector3(1.,36.,10.4)),wall_origin))
		add_bowl_ball_stop(bowl_contacts,wall_origin,facing,Vector3(1.,36.,10.4))
		for level in 3:
			for row: int in range(12+level):
				var radius := 16.+level*10.+row*.72
				var height := 1.6+level*6.8+row*.45
				var origin := center+radial*Vector3(radius,0,radius+5.)+Vector3.UP*height
				var width := TAU*radius/SECTIONS
				terraces.append(Transform3D(facing.scaled_local(Vector3(.80,.48,width*1.06)),origin))
				for seat in maxi(1,int(width/.55)-1):
					var along := (seat+.5)*.55-width*.5
					var seat_at := origin+facing.z*along+Vector3(.0,.38,.0)
					seat_backs.append(Transform3D(facing.scaled_local(Vector3(.25,.34,.45)),seat_at))

				if row == 0:
					var front:=origin-radial*.48+Vector3.UP*.24
					var row_span:=float(11+level)*.72
					var back:=origin+radial*Vector3(row_span,0.,row_span)+radial*.40+Vector3.UP*(float(11+level)*.45+.24)
					var rim_tangent:=Vector3(-radial.z*radius,0.,radial.x*(radius+5.))
					var back_tangent:=Vector3(-radial.z*(radius+row_span),0.,radial.x*(radius+row_span+5.))
					add_bowl_tier_collision(bowl_contacts,front,back,rim_tangent.normalized(),TAU*rim_tangent.length()/SECTIONS,TAU*back_tangent.length()/SECTIONS)
					ribbons.append(Transform3D(facing.scaled_local(Vector3(.16,.62,width*1.10)),origin-radial*.48+Vector3.DOWN*.54))
	arena_batch("Oval enclosure",shell,structure)
	arena_batch("Bowl terraces",terraces,structure)
	arena_batch("Individual seats",seat_backs,seating)
	arena_batch("Concourse ribbons",ribbons,ribbon)
	var occupied := mini(arena_attendance,seat_backs.size())
	seat_backs.sort_custom(func(a: Transform3D,b: Transform3D): return a.origin.y < b.origin.y)
	var fan_mesh = preload("res://scripts/seated_fan_mesh.gd")
	# Separate sectors let the camera cull the bowl behind it.
	var groups := {}
	for fan in occupied:
		var seat := seat_backs[fan]
		var facing := seat.basis.orthonormalized()
		var position := seat.origin-facing.x*.26
		var inward := -facing.x
		var yaw := atan2(inward.x,inward.z)
		var variant := posmod(fan*37+int(position.z*13.),12)
		var sector := posmod(floori((atan2(position.z-center.z,position.x)+PI)*4./TAU),4)
		var detailed := fan < 1344 and fan%7 == 0
		var key := Vector3i(sector,variant,int(detailed))
		if not groups.has(key): groups[key]=[]
		groups[key].append(Transform3D(Basis(Vector3.UP,yaw),position))
	var crowd_batches: Array[MultiMeshInstance3D] = []
	var variants := PackedInt32Array()
	for key: Vector3i in groups:
		var transforms: Array = groups[key]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = fan_mesh.for_seat(key.y,key.z==0)
		mesh.instance_count = transforms.size()
		for index in mesh.instance_count: mesh.set_instance_transform(index,transforms[index])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mesh
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		crowd_batches.append(batch)
		variants.append(key.y)
	set_meta("bowl_crowd_batches",crowd_batches)
	set_meta("bowl_crowd_variants",variants)
	set_meta("bowl_attendance",occupied)
	box("Center video board",Vector3(8.,3.8,8.),center+Vector3.UP*14.,structure)
	box("Video board ribbon",Vector3(8.15,.32,8.15),center+Vector3.UP*12.2,ribbon)
	for side in 4:
		var angle := side*PI*.5
		var outward := Vector3(sin(angle),0,cos(angle))
		var screen := center+outward*4.04
		wall_text(club_name.to_upper(),screen+Vector3.UP*15.,.009,Color.WHITE).rotation.y=angle
		var scores := wall_text("",screen+Vector3.UP*13.65,.008,Color.WHITE)
		scores.rotation.y=angle
		suspended_scores.append(scores)
	set_match_score(Vector2i.ZERO)

func arena_batch(title: String, transforms: Array[Transform3D], surface: Material) -> void:
	if transforms.is_empty(): return
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = BoxMesh.new()
	mesh.instance_count = transforms.size()
	for i in transforms.size(): mesh.set_instance_transform(i,transforms[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = title
	batch.multimesh = mesh
	batch.material_override = surface
	add_child(batch)

func seat_teammates(create_player: Callable, profile: Callable = Callable(), limit := 10, partners := false, seat_plan:Array = [], spectators:=false) -> Array:
	var occupied := []
	var seats := [[-1,1,-3.0],[1,0,-.6],[-1,1,0.9],[1,0,1.4],[-1,2,3.3],[1,1,4.2],[-1,0,5.5],[1,2,6.0],[-1,2,8.6],[1,1,8.8]]
	if partners:
		seats = [[-1,0,2.1],[-1,0,3.1],[1,0,2.1],[1,0,3.1],[-1,1,8.1],[-1,1,9.1],[1,1,8.1],[1,1,9.1],[-1,1,-4.8],[-1,1,-3.8]]
	if not seat_plan.is_empty(): seats=seat_plan
	for i in mini(limit,seats.size()):
		var seat: Array = seats[i]
		var side := int(seat[0])
		var row := int(seat[1])
		var seat_world:=to_global(Vector3(side*(FRONT_BENCH_X+row*.69),0,float(seat[2])))
		var athlete_: Node3D = create_player.call(get_parent_node_3d().to_local(seat_world),["892b3b","a34d31","334357"][i%3])
		if profile.is_valid(): profile.call(athlete_,20+i)
		athlete_.set_height_cm(172+(i*7)%29)
		var kit=preload("res://scripts/practice_kit.gd")
		if spectators:
			if kit.woman_spectator(i): athlete_.set_height_cm(158+(i*7)%21)
			kit.apply_spectator(athlete_,i)
		else: kit.apply(athlete_,false,20+i)
		var inward:=global_basis*Vector3(-side,0,0)
		athlete_.look_at(athlete_.global_position+inward,Vector3.UP,true)
		athlete_.play_action("base/Sitting_Talking",0)
		athlete_.animator.seek(i*.31,true)
		var section := clampi(roundi((float(seat[2])+6.)/9.),0,2)
		var idx := ((stand_rows if side==1 else 0)+row)*3+section
		var constraint := preload("res://scripts/bleacher_seat.gd").new()
		constraint.configure(athlete_,benches[idx],benches[idx-3] if row>0 else null,-signi(roundi(inward.x)),seat_world.z)
		occupied.append(constraint)
	return occupied

func brace(a: Vector3,b: Vector3,width: float,_style: Material) -> void:
	var basis := Basis(Quaternion(Vector3.UP,(b-a).normalized()))*Basis.from_scale(Vector3(width,a.distance_to(b),width))
	brace_transforms.append(Transform3D(basis,(a+b)*.5))

func build_gallery(steel: Material,paint: Material,gallery_style:int) -> void:
	var glass := material("bacece")
	glass.emission_enabled = true
	glass.emission = Color("bbdde9")
	glass.emission_energy_multiplier = 0.55
	var tube := material("f9eed4")
	tube.emission_enabled = true
	tube.emission = Color("fff1d6")
	tube.emission_energy_multiplier = 2.3
	for side in [-1,1]:
		for bay in 10:
			var z := -12.0+bay*3.15
			box("Clerestory frame",Vector3(0.15,1.9,2.9),Vector3(side*16.09,9.65,z),steel)
			for pane in 3:
				box("Daylight glazing",Vector3(0.06,1.72,0.86),Vector3(side*15.98,9.65,z+(pane-1)*0.93),glass)
	for z in [-13,-8,-3,2,7,12,17]:
		box("Truss chord",Vector3(32.5,.08,.08),Vector3(0,10.85,z),steel)
		for i in 18:
			var x := -16.2+i*1.8
			brace(Vector3(x,10.85,z),Vector3(x+.9,11.55,z),.055,steel)
			brace(Vector3(x+.9,11.55,z),Vector3(x+1.8,10.85,z),.055,steel)
		for x in [-5,5]:
			box("Fixture diffuser",Vector3(.85,.075,.85) if gallery_style==3 else Vector3(2.66,.045,.26),Vector3(x,11.30,z),tube)
	for i in 2:
		var x := -6.4 if i==0 else 6.4
		box("Backboard",Vector3(1.8,1.05,.12),Vector3(x,3.45,18.95),material("d7d3bd"))
		for side in [-1,1]:
			box("Backboard square",Vector3(.045,.42,.025),Vector3(x+side*.29,3.46,18.86),paint)
		box("Backboard square",Vector3(.62,.045,.025),Vector3(x,3.66,18.86),paint)
		var rim := MeshInstance3D.new()
		var hoop := TorusMesh.new()
		hoop.inner_radius = .215
		hoop.outer_radius = .237
		rim.mesh = hoop
		rim.material_override = material("db633a")
		rim.position = Vector3(x,3.05,18.6)
		add_child(rim)

static func light_gym(world: Node3D, match_lighting := false) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("34434c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d3deeb")
	env.ambient_light_energy = .78
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var cinematic := RenderingServer.get_current_rendering_method()=="forward_plus"
	if cinematic:
		env.tonemap_exposure = 0.96
		env.ssao_enabled = true
		env.ssao_radius = 0.62
		env.ssao_intensity = 1.18
		env.ssil_enabled = not match_lighting
		env.ssil_radius = 2.2
		env.ssil_intensity = 0.7
		env.ssr_enabled = not match_lighting
		env.ssr_max_steps = 48
		env.glow_enabled = true
		env.glow_intensity = 0.28
		env.glow_strength = 0.7
		env.volumetric_fog_enabled = not match_lighting
		env.volumetric_fog_density = 0.0025
		env.volumetric_fog_length = 32
		env.volumetric_fog_anisotropy = 0.55
		env.volumetric_fog_albedo = Color("ecdbc3")
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = env
	world.add_child(atmosphere)
	for z in [-4.0,4.0,11.0]:
		for x in [-5.0,5.0]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x,10.65,z)
			lamp.light_color = Color("fff3e1") if x>0 else Color("e5effb")
			lamp.omni_range = 16.5
			lamp.omni_attenuation = 1.35
			lamp.light_energy = 2.65
			lamp.light_specular=.45
			lamp.light_size=.32
			# Ceiling fixtures fill the gym. Daylight and window projectors cast the shadows.
			world.add_child(lamp)
	# Low, diffuse fill from both halves keeps faces readable from either side.
	# Suppress specular on these lights so they don't make spots on the maple.
	for depth in [-3.,11.]:
		var bounce := OmniLight3D.new()
		bounce.position = Vector3(1.6,2.35,depth)
		bounce.light_color = Color("fff0df")
		bounce.light_energy = .74
		bounce.light_specular=0.
		bounce.omni_range = 15.
		bounce.omni_attenuation=1.3
		world.add_child(bounce)
	var daylight := SpotLight3D.new()
	daylight.position = Vector3(-10.6,9.5,-1)
	daylight.light_energy = 3.9
	daylight.light_color = Color("f1f6ff")
	daylight.light_specular = .72
	daylight.spot_angle = 51
	daylight.spot_range = 24
	daylight.shadow_enabled = true
	world.add_child(daylight)
	daylight.look_at(Vector3(2,0,3))

	if cinematic:
		for z in [-3.1,3.2,9.5]:
			var sun := SpotLight3D.new()
			sun.position = Vector3(-10.3,9.7,z)
			sun.spot_angle = 21
			sun.spot_range = 23
			sun.spot_attenuation = 0.25
			sun.light_color = Color("fff0d9")
			sun.light_energy = 2.05
			sun.light_specular = .50
			sun.light_volumetric_fog_energy = 1.1
			sun.light_projector = preload("res://assets/gym/window_light.svg")
			# Keep the daylight shadows and draw the window projectors as fill in sixes.
			sun.shadow_enabled = not match_lighting
			world.add_child(sun)
			sun.look_at(Vector3(2.5,0.2,z+3.8))

func batch_static_geometry() -> void:
	for parts: Array in static_batches.values():
		var first: MeshInstance3D=parts[0]
		var copies := MultiMesh.new()
		copies.transform_format=MultiMesh.TRANSFORM_3D
		copies.mesh=first.mesh
		copies.instance_count=parts.size()
		for index in parts.size():
			copies.set_instance_transform(index,parts[index].transform)
			# Keep the original seat references and collision bodies.
			parts[index].layers=0
		var batch := MultiMeshInstance3D.new()
		batch.multimesh=copies
		batch.material_override=first.material_override
		add_child(batch)
	static_batches.clear()

func wall_text(text: String,at: Vector3,scale_: float,color: Color) -> Label3D:
	var letters := Label3D.new()
	letters.text = text
	letters.font_size = 64
	letters.pixel_size = scale_
	letters.modulate = color
	letters.position = at
	letters.rotation.y = PI
	add_child(letters)
	return letters

func add_digit(x: float) -> void:
	var lit := material("ffc968")
	lit.emission_enabled = true
	lit.emission = Color("ffc15c")
	lit.emission_energy_multiplier = 1.8
	var digit := []
	for i in 7:
		var centers := [Vector2(0,.23),Vector2(.13,.115),Vector2(.13,-.115),Vector2(0,-.23),Vector2(-.13,-.115),Vector2(-.13,.115),Vector2.ZERO]
		var at: Vector2 = centers[i]
		var horizontal := i in [0,3,6]
		digit.append(box("LED segment",Vector3(.22 if horizontal else .037,.035 if horizontal else .18,.016),Vector3(x-at.x,3.64+at.y,19.28),lit))
	digits.append(digit)

func update_board(made: int) -> void:
	board_headings[0].text="SETS"
	board_headings[1].text="GOAL"
	display_board(Vector2i(made,9))

func set_match_score(points:Vector2i) -> void:
	if board_headings.size() >= 2:
		board_headings[0].text="HOME"
		board_headings[1].text="AWAY"
	for panel in suspended_scores:
		panel.text="HOME  %02d     %02d  AWAY"%[points.x,points.y]
	if not digits.is_empty(): display_board(points)
	else: board_values = points

func display_board(points:Vector2i) -> void:
	if points==board_values: return
	board_values=points
	var patterns := [63,6,91,79,102,109,125,7,127,111]
	for side in 2:
		var value:=clampi(points[side],0,999)
		var masks:=[patterns[value/100] if value>=100 else 0,patterns[(value/10)%10],patterns[value%10]]
		for n in 3:
			for segment in 7:
				digits[side*3+n][segment].visible = (int(masks[n]) & (1<<segment))!=0
