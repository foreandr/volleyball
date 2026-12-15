extends "res://scripts/preview_court.gd"

const CLUB_SEATS := 96
# Full matches use the seated mesh and applause shader for every fan.
const NEAR_SPECTATORS := 0
const OUTDOOR_SKY_ENERGY := 1.35
const NAMES := ["Falcons Gym", "Grass Park", "City Stadium", "Beach Court", "Indoor Sand Hall"]
const Gym = preload("res://scripts/tryout_gym.gd")
var venue_seed:=0
var accent:=Color("418eaf")
var covered_sand:=false
var sand:=false
var stadium := false

static func build(world: Node3D, venue: int, attendance: int, full_indoor_match := false, arena := {}) -> Node3D:
	var court
	if venue == 0:
		var match_rendering := full_indoor_match and RenderingServer.get_current_rendering_method()=="forward_plus"
		Gym.light_gym(world,match_rendering)
		if match_rendering:
			var viewport := world.get_viewport()
			var original_mode := viewport.scaling_3d_mode
			var original_scale := viewport.scaling_3d_scale
			var original_aa := viewport.msaa_3d
			StorySession.apply_render_quality(viewport,.8)
			world.tree_exiting.connect(func() -> void:
				viewport.scaling_3d_mode = original_mode
				viewport.scaling_3d_scale = original_scale
				StorySession.apply_render_quality(viewport,original_scale,original_aa))
		court = Gym.new()
		if arena.has("club"):
			court.league_tier=arena.get("tier",-1)
			court.arena_attendance=int(arena.get("attendance",attendance))
			court.club_name=arena.club
			court.club_color=arena.color
			court.club_mark=preload("res://scripts/club_emblem.gd").texture(str(arena.get("mark",arena.club)),arena.color)
	else:
		court = new()
		court.covered_sand=venue==4
		court.sand=venue in [3,4]
		court.accent=arena.get("color",Color("418eaf"))
		court.venue_seed=str(arena.get("name",NAMES[venue])).hash()
		court.stadium = venue == 2
		if not court.stadium: court.floorboard_count=1
		add_preview_lighting(world)
		if court.stadium:
			for node in world.get_children():
				if node is WorldEnvironment:
					var sky := Sky.new()
					var palette := ProceduralSkyMaterial.new()
					palette.sky_top_color = Color("162744")
					palette.sky_horizon_color = Color("748ca6")
					sky.sky_material = palette
					node.environment.sky = sky
					node.environment.background_mode = Environment.BG_SKY
					node.environment.ambient_light_energy = .8
					break
		else:
			light_park(world,court.sand)
	world.add_child(court)
	if arena.has("color"):
		var trim:Color=arena.color
		court.set_meta("equipment_color",trim.darkened(.24))
		court.set_meta("padded_equipment",venue==2 or int(arena.get("tier",-1)) in [1,2] or str(arena.get("club","")).hash()%2==0)
		for pole_name in ["LeftPostPadding","RightPostPadding"]:
			court.get_node(pole_name).material_override=court.material(trim.to_html(false))
		var net=court.get_node("DynamicNet")
		net.tape_node.material_override.set_shader_parameter("net_color",Color.WHITE.lerp(trim,.25))
		net.mesh_node.material_override.set_shader_parameter("net_color",trim.darkened(.76))
	if attendance > 0 and not (venue == 0 and int(arena.get("tier",-1)) == 2):
		var budget:=NEAR_SPECTATORS if full_indoor_match or arena.has("club") else attendance
		populate(court,venue,attendance,mini(budget,attendance))
	return court

static func light_park(world:Node3D,beach:bool) -> void:
	var compatibility := RenderingServer.get_current_rendering_method()=="gl_compatibility"
	# Equirectangular coordinates measured at the center of the photographed sun.
	var sun_uv := Vector2(.642,.322) if beach else Vector2(.600,.403)
	var azimuth := sun_uv.x*TAU
	var inclination := sun_uv.y*PI
	var sun := Vector3(sin(azimuth)*sin(inclination),cos(inclination),-cos(azimuth)*sin(inclination))
	for child in world.get_children():
		if child is WorldEnvironment:
			var palette := ShaderMaterial.new()
			palette.shader = preload("res://assets/gym/outdoor/photographic_sky.gdshader")
			palette.set_shader_parameter("panorama",outdoor_panorama(beach))
			palette.set_shader_parameter("exposure",OUTDOOR_SKY_ENERGY)
			palette.set_shader_parameter("compatibility",compatibility)
			var sky := Sky.new()
			sky.radiance_size = Sky.RADIANCE_SIZE_128
			sky.sky_material = palette
			child.environment.sky = sky
			child.environment.background_mode = Environment.BG_SKY
			child.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
			child.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR if compatibility else Environment.TONE_MAPPER_FILMIC
			child.environment.ambient_light_color = Color("eff2f5") if compatibility else (Color("f4ebda") if beach else Color("e5ecd8"))
			child.environment.ambient_light_energy = (.43 if beach else .50) if compatibility else (.69 if beach else .61)
		elif child is DirectionalLight3D and child.shadow_enabled:
			child.look_at_from_position(Vector3.ZERO,-sun)
			child.directional_shadow_max_distance = 55.
			child.light_color = Color("fffdf7") if compatibility else (Color("ffefdb") if beach else Color("fff2db"))
			child.light_energy = (.68 if beach else .83) if compatibility else (1.10 if beach else .98)
		elif child is DirectionalLight3D:
			child.light_color = Color("c3daf1")
			child.light_energy = .13 if compatibility else .20

static func outdoor_panorama(beach:bool) -> Texture2D:
	var filename := "secluded_beach" if beach else "je_gray_park"
	return load("res://assets/gym/outdoor/"+filename+".hdr") as Texture2D

func build_enclosure() -> void:
	if stadium:
		var surface:=material(accent.lerp(Color("408d96"),.62).to_html(false))
		get_node("Runoff").material_override=material("364956")
		for i in floorboard_count: get_node("Floorboard%d" % i).material_override=surface
	else:
		var surface:=ShaderMaterial.new()
		surface.shader=preload("res://assets/gym/outdoor_surface.gdshader")
		surface.set_shader_parameter("sand",sand)
		surface.set_shader_parameter("court_half_size",Vector2(CourtDimensions.HALF_WIDTH,CourtDimensions.HALF_LENGTH))
		surface.set_shader_parameter("panorama",outdoor_panorama(sand))
		surface.set_shader_parameter("panorama_energy",OUTDOOR_SKY_ENERGY)
		var material_path := "res://assets/gym/outdoor/" + ("sand_03" if sand else "grass_ground")
		surface.set_shader_parameter("surface_color",load(material_path+"_diff.jpg"))
		surface.set_shader_parameter("surface_normal",load(material_path+"_nor_gl.jpg"))
		box("Park grounds",Vector3(96,.08,96),Vector3(0,-.22,4),surface)
		if sand:
			var tape: StandardMaterial3D = get_node("Sideline").material_override
			tape.albedo_color = Color("22597a")
		get_node("Runoff").material_override=surface
		get_node("Floorboard0").material_override=surface
	var seat:=material(accent.lightened(.32).to_html(false)) if stadium else material("c49a72")
	var trim:=material(accent.to_html(false))
	var span:=30.+venue_seed%5
	var bays:=4+venue_seed%3
	for side in [-1,1]:
		if covered_sand:
			box("Sand hall side wall",Vector3(.24,12.,38.),Vector3(side*17.,6.,4.),material("d4c6aa"))
			for bay in bays:
				var z:=4.+span*(float(bay)/(bays-1)-.5)
				box("Glulam portal",Vector3(.4,12.,.52),Vector3(side*16.5,6.,z),seat)
				var beam:=box("Pitched roof beam",Vector3(17.,.5,.52),Vector3(side*8.25,12.7,z),seat)
				beam.rotation.z=-side*.14
				box("Pendant light bank",Vector3(2.4,.15,.46),Vector3(side*7.8,11.65,z),material("fff5d9"))
			var roof:=box("Sand hall roof",Vector3(17.5,.24,39.),Vector3(side*8.5,13.15,4.),material("e1ded4"))
			roof.rotation.z=-side*.14
			box("Sand hall gable",Vector3(34.,12.,.24),Vector3(0,6.,4.+side*19.),material("bdb4a6"))
		elif sand or stadium:
			var height:=7.4 if stadium else 3.5
			var x:=18.4 if stadium else 14.2
			for bay in bays:
				box("Canopy column",Vector3(.15,height,.15),Vector3(side*x,height*.5,4.+span*(float(bay)/(bays-1)-.5)),seat)
			var canopy:=box("Grandstand canopy",Vector3(4.6,.12,span),Vector3(side*(x-1.4),height,4.),trim)
			canopy.rotation.z=side*.10
		else:
			for bay in bays:
				box("Park timber post",Vector3(.16,1.2,.16),Vector3(side*15.,.6,4.+span*(float(bay)/(bays-1)-.5)),seat)
			box("Park perimeter rail",Vector3(.12,.18,span),Vector3(side*15.,1.,4.),seat)
	for side in [-1,1]:
		for row in (8+venue_seed%3 if stadium else 3):
			var x: float = side*(11.8+row*.78)
			var top := .49+row*.39
			box("Terrace",Vector3(.74,top,32),Vector3(x,top*.5,4),seat)
		if stadium:
			for end in [-1,1]:
				var z: float = 4+end*14.6
				box("Floodlight mast",Vector3(.18,9,.18),Vector3(side*12.6,4.5,z),material("788997"))
				var lamp := material("fff6d5")
				lamp.emission_enabled=true
				lamp.emission=Color("fff4ce")
				box("Floodlights",Vector3(2.4,.64,.3),Vector3(side*12.6,9,z),lamp)
	if stadium:
		for side in [-1,1]:
			box("Club level fascia",Vector3(.20,.62,32.),Vector3(side*17.6,4.05,4.),trim)
			for row in 3:
				box("Upper deck",Vector3(.80,.32,31.),Vector3(side*(18.2+row*.82),4.65+row*.48,4.),seat)
		for end in [-1,1]:
			for row in 5:
				var top := .6+row*.45
				box("End stand",Vector3(22,top,.85),Vector3(0,top*.5,4+end*(14.8+row*.86)),seat)

static func populate(court: Node3D, venue: int, count: int, posed_limit: int) -> void:
	var cards: Array[MeshInstance3D]=[]
	court.set_meta("crowd_fans",cards)
	if venue==0:
		var seats: Array=[]
		for i in count:
			var side: int=1 if i%2 else -1
			var seat:int=i/2*29%48
			var lane:int=seat%12
			seats.append([side,seat/12,[-6.,3.,12.][lane/4]+(lane%4-1.5)*1.55])
		if posed_limit<count:
			# Keep real skinned spectators where their silhouettes and reaction
			# motion are visible from the normal baseline gameplay camera.
			seats.sort_custom(func(a:Array,b:Array) -> bool:
				return float(a[1])*4.+float(a[2])*.45<float(b[1])*4.+float(b[2])*.45)
		var spawn:=func(at:Vector3,color:String) -> Node3D:
			var actor:=preload("res://scripts/volleyball_player.gd").new()
			actor.background_actor=true
			actor.position=at
			actor.team_color=Color(color)
			court.get_parent().add_child(actor)
			actor.animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			actor.get_node("DirectionArrows").hide()
			return actor
		court.spectator_seats=court.seat_teammates(spawn,Callable(),posed_limit,false,seats,true)
		# The pose solver seats actors in world space. Keep that pose when the gym changes ends.
		for occupied in court.spectator_seats:
			occupied.actor.reparent(court,true)
		for i in range(posed_limit,seats.size()):
			var seat:Array=seats[i]
			var side:int=seat[0]
			var row:int=seat[1]
			var at:=Vector3(side*(Gym.FRONT_BENCH_X+row*.69-.12),.555+row*.37,seat[2])
			add_seated_fan(court,cards,i,side,at)
		return
	# Use the same seated crowd renderings in outdoor venues.
	for i in count:
		var side := -1 if i%2==0 else 1
		var seat: int = i/2
		var row := (seat / 16) % (4 if venue == 0 else 3)
		var z := -8.5 + ((seat*7+row*3)%16)*1.48
		var at:=Vector3(side*(11.8+row*.78-.12),.49+row*.39,z)
		add_seated_fan(court,cards,i,side,at)

# Reuse the stadium applause shader and one draw per seated fan variant.
static func batch_seated_fans(court:Node3D) -> void:
	var cards:Array=court.get_meta("crowd_fans",[])
	if cards.size()<=12 or court.has_meta("bowl_crowd_batches"): return
	var batches:Array[MultiMeshInstance3D]=[]
	var variants:=PackedInt32Array()
	for variant in 12:
		var seats:=MultiMesh.new()
		seats.transform_format=MultiMesh.TRANSFORM_3D
		seats.mesh=cards[variant].mesh
		seats.instance_count=ceili((cards.size()-variant)/12.)
		for slot in seats.instance_count:
			var person:MeshInstance3D=cards[slot*12+variant]
			seats.set_instance_transform(slot,person.transform)
			person.queue_free()
		var batch:=MultiMeshInstance3D.new()
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.multimesh=seats
		court.add_child(batch)
		batches.append(batch)
		variants.append(variant)
	court.set_meta("crowd_fans",[])
	court.set_meta("bowl_crowd_batches",batches)
	court.set_meta("bowl_crowd_variants",variants)

static func add_seated_fan(court:Node3D,fans:Array,index:int,side:int,at:Vector3) -> void:
	var person:=MeshInstance3D.new()
	person.name="SeatedFan%d"%index
	person.mesh=preload("res://scripts/seated_fan_mesh.gd").for_seat(index)
	person.rotation.y=-side*PI*.5
	person.position=at
	person.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	court.add_child(person)
	fans.append(person)

static func watch_crowd(court:Node3D,ball:Vector3,motion_delta:float,reaction_delta := -1.,group := 0,group_count := 1, closure:float=-1., audio_driven:=false) -> void:
	if not is_instance_valid(court): return
	if "spectator_seats" in court:
		for i in range(group,court.spectator_seats.size(),group_count):
			var seat=court.spectator_seats[i]
			seat.watch(ball,motion_delta)
			if closure>=0. and seat.duration<=0. and i%6<int(court.get_meta("crowd_participation",4)):
				seat.celebrate(i,false)
			if seat.duration>0.:
				seat.update()
				if audio_driven and closure<0.: seat.duration=0.
				else: seat.applause(motion_delta,closure)
	var decay:=motion_delta if reaction_delta<0. else reaction_delta
	var reaction := maxf(0.,float(court.get_meta("crowd_reaction",0.))-decay)
	court.set_meta("crowd_reaction",reaction)
	var idle: float=fmod(float(court.get_meta("crowd_idle",0.))+decay,TAU)
	court.set_meta("crowd_idle",idle)
	if group == 0:
		var batches: Array = court.get_meta("bowl_crowd_batches",[])
		var variants: PackedInt32Array = court.get_meta("bowl_crowd_variants",PackedInt32Array())
		var reacting := closure>=0. if audio_driven else reaction>.05
		var participation := int(court.get_meta("crowd_participation",4))
		var roof_reaction := bool(court.get_meta("crowd_roof",false))
		for i in batches.size():
			var variant := variants[i]
			var active := reacting and variant%6<participation
			var roof := roof_reaction and variant%4!=0
			var applause: Material = preload("res://scripts/seated_fan_mesh.gd").reaction_material(roof,6 if audio_driven else variant%6) if active else null
			if batches[i].material_override != applause: batches[i].material_override = applause
	var cards:Array=court.get_meta("crowd_fans",[])
	for i in range(group,cards.size(),group_count):
		var fan:MeshInstance3D=cards[i]
		var cheer:=.042*sin(reaction*13.+i*.8)*minf(1.,reaction) if i%3!=0 else 0.
		var reacting:=closure>=0. if audio_driven else reaction>.05+fmod(i*.137,.31)
		var active:=reacting and i%6<int(court.get_meta("crowd_participation",4))
		var mat:Material=preload("res://scripts/seated_fan_mesh.gd").reaction_material(reaction>0. and bool(court.get_meta("crowd_roof",false)) and i%4!=0,6 if audio_driven else i%6) if active else null
		if fan.material_override!=mat: fan.material_override=mat
		fan.rotation.x=.008*sin(idle*2.+i*.8)+cheer

static func react_crowd(court:Node3D,featured:bool,roof:=false) -> void:
	if not is_instance_valid(court): return
	court.set_meta("crowd_reaction",7.0 if featured else 4.5)
	court.set_meta("crowd_participation",6 if featured else 4)
	court.set_meta("crowd_roof",roof)
	if "spectator_seats" in court:
		for i in court.spectator_seats.size():
			if featured or i%2==0:
				court.spectator_seats[i].celebrate(i,featured,roof and i%4!=0)
