extends Node3D

const Court = preload("res://scripts/court_dimensions.gd")
const Player = preload("res://scripts/volleyball_player.gd")
const Kit = preload("res://scripts/practice_kit.gd")
const Seat = preload("res://scripts/bleacher_seat.gd")
const Physics=preload("res://scripts/gym_physics.gd")

static func obstacle(node:Node3D,size:Vector3,center:Vector3) -> void:
	var box:=BoxShape3D.new()
	box.size=size
	var anchor:=Node3D.new()
	node.add_child(anchor)
	anchor.position=center
	Physics.solid(anchor,box,Physics.EQUIPMENT)

var game:Node3D
var teams: Array[Dictionary]=[]
var exchange: Dictionary = {}

func configure(court:Node3D,match_game:Node3D,clubs:Array[Dictionary]) -> void:
	game=match_game
	var runout:=Court.HALF_WIDTH+3.25
	for side in 2:
		var club:Dictionary=clubs[1-side if game.venue_home_side==1 else side]
		var jersey:Color=club.get("match_jersey",club.kit)
		var accent:Color=club.get("match_accent",Color.TRANSPARENT)
		var depth:=.8 if side==0 else 7.2
		var box_depth:=-6.7 if side==0 else 14.7
		var wood:Material=court.material("453d37")
		var steel:Material=court.material("29313c")
		var paint:Material=court.material("e1dccf")
		var padded:bool=court.get_meta("padded_equipment",false)
		if padded: wood=court.material(jersey.darkened(.23).to_html(false))
		var bench:MeshInstance3D=court.box("Team bench %d"%side,Vector3(.68,.11,3.9),Vector3(runout,.46,depth),wood)
		court.box("Team bench back",Vector3(.10,.40,3.9),Vector3(runout+.31,.78,depth),wood)
		if padded:
			for seat in 3:
				court.box("Upholstered seat back",Vector3(.13,.53,.94),Vector3(runout+.28,.78,depth+(seat-1)*1.10),wood)
		for end in [-1.58,1.58]:
			court.box("Team bench base",Vector3(.55,.44,.12),Vector3(runout,.219,depth+end),steel)
		for offset in [-1.18,1.18]:
			court.box("Warm-up box line",Vector3(2.4,.009,.045),Vector3(runout,.014,box_depth+offset),paint)
			court.box("Warm-up box line",Vector3(.045,.009,2.4),Vector3(runout+offset,.014,box_depth),paint)
		var label:=Label3D.new()
		label.text=String(club.name)+"\nWarm-up"
		label.font_size=33
		label.pixel_size=.004
		label.position=Vector3(runout-.14,.025,box_depth)
		label.rotation=Vector3(-PI*.5,0.,-PI*.5)
		court.add_child(label)
		obstacle(self,Vector3(1.32,1.34,4.05),Vector3(runout-.29,.67,depth))
		var seat_z:=depth+1.10
		var staff_trainer: Node3D
		var assistant: Node3D
		for role in ["Assistant coach","Trainer"]:
			var staff:=actor(club.kit,true)
			staff.display_name=club.staff[role].name
			staff.shirt_fabric.set_shader_parameter("team_crest",preload("res://scripts/club_emblem.gd").texture(str(club.get("mark",club.name)),club.kit))
			if role=="Assistant coach": assistant=staff
			else: staff_trainer=staff
			staff.set_meta("bench_role",role)
			sit(staff,bench,seat_z)
			seat_z-=1.10
		var entry:=Vector3(Court.HALF_WIDTH+.55,.045,depth-1.2)
		var incoming:Node3D
		if game.six_on_six():
			incoming=actor(jersey,false,accent)
			incoming.set_meta("bench_role","Next substitution")
		teams.append({"coach":assistant,"trainer":staff_trainer,"box_label":label,"bench":bench,"player":incoming,"identity":-1,"target":Vector3(runout-.42,.04,seat_z),
			"entry":entry,"accent":accent,"color":jersey,"moving":false,"reserves":[]})
		var reserves:Array=club.get("reserves",[])
		for i in reserves.size():
			var standby:=actor(jersey,false,accent)
			teams[side].reserves.append(standby)
			standby.set_meta("bench_role","Warm-up")
			obstacle(standby,Vector3(.55,1.76,.55),Vector3.UP*.88)
			if i==0: teams[side]["reserve"]=standby
			standby.apply_profile(reserves[i])
			standby.position=Vector3(runout-.42+(i%2)*.86,.045,box_depth-.78+floori(i/2.)*.78)
			standby.rotation.y=-PI*.5
			standby.play_action("base/Idle",0.)
			standby.animator.seek(.36+i*.62,true)
	update_lineup(true)

static func build_commentary_desk(court:Node3D) -> Array[MeshInstance3D]:
	var material:Material=court.material("161b22")
	var x:=-Court.HALF_WIDTH-3.2
	court.box("Commentary desk",Vector3(.85,1.02,3.0),Vector3(x,.51,4.),material)
	court.box("Commentary desk top",Vector3(1.03,.09,3.2),Vector3(x,1.06,4.),material)
	var sign_:=Label3D.new()
	sign_.text="BROADCAST"
	sign_.font_size=48
	sign_.pixel_size=.006
	sign_.modulate=Color("deeff6")
	sign_.position=Vector3(x+.435,.70,4.)
	sign_.rotation.y=PI*.5
	court.add_child(sign_)
	var seats:Array[MeshInstance3D]=[]
	for index in 2:
		var z:=3.35+index*1.3
		seats.append(court.box("Commentator chair",Vector3(.48,.11,.48),Vector3(x-.85,.46,z),material))
		court.box("Broadcast monitor",Vector3(.07,.24,.36),Vector3(x-.18,1.22,z),material)
	return seats

func add_commentary_desk(court: Node3D) -> void:
	var material:Material=court.material("161b22")
	for seat in build_commentary_desk(court):
		var z:=seat.position.z
		var announcer := actor(Color("252c39"),true)
		sit(announcer,seat,z)
		announcer.rotation.y = PI*.5
		var head := BoneAttachment3D.new()
		head.bone_idx = announcer.skeleton.find_bone("Head")
		if head.bone_idx < 0: continue
		announcer.skeleton.add_child(head)
		for ear in [-1.,1.]:
			var earpiece := MeshInstance3D.new()
			var pad := SphereMesh.new()
			pad.radius = .035
			pad.height = .065
			earpiece.mesh = pad
			earpiece.material_override = material
			earpiece.position = Vector3(ear*.087,.045,0.)
			head.add_child(earpiece)


func switch_ends(venue_pose:Transform3D) -> void:
	transform=venue_pose
	for key in ["bench","target","entry"]:
		var first:Variant=teams[0][key]
		teams[0][key]=teams[1][key]
		teams[1][key]=first
	var box_z:float=teams[0].box_label.position.z
	teams[0].box_label.position.z=teams[1].box_label.position.z
	teams[1].box_label.position.z=box_z
	for row in teams:
		var bench:MeshInstance3D=row.bench
		sit(row.coach,bench,bench.position.z+1.1)
		sit(row.trainer,bench,bench.position.z)
		if row.player:
			row.moving=false
			sit(row.player,bench,row.target.z)
		for i in row.reserves.size():
			row.reserves[i].position.z=row.box_label.position.z-.78+floori(i/2.)*.78

func actor(kit_color:Color,staff:bool,accent:=Color.TRANSPARENT) -> Node3D:
	var person:=Player.new()
	person.background_actor=true
	person.team_color=kit_color
	add_child(person)
	person.animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	person.get_node("DirectionArrows").hide()
	if staff:
		Kit.apply(person,true)
		person.shirt_fabric.set_shader_parameter("club_staff",true)
	else:
		Kit.apply(person,false,0,false)
		Kit.match_uniform(person,kit_color,accent)
	person.shirt_fabric.set_shader_parameter("club_accent",accent)
	person.shirt_fabric.set_shader_parameter("fabric",kit_color)
	return person

func sit(person:Node3D,bench:MeshInstance3D,depth:float) -> void:
	person.position=Vector3(bench.position.x,.04,depth)
	person.rotation.y=-PI*.5
	person.play_action("base/Sitting_Talking",0.)
	person.animator.seek(.54,true)
	var constraint:=Seat.new()
	constraint.configure(person,bench,null,1 if global_basis.x.x>0. else -1,to_global(Vector3(0,0,depth)).z)

func update_lineup(initial:=false) -> void:
	if not game.six_on_six(): return
	for side in teams.size():
		var row:=teams[side]
		var identity:=6
		for index in game.slots_for(side):
			if game.active_identities.get(index,-1)==6:
				identity=game.lineup_role(index)
				break
		if row.identity==identity: continue
		row.identity=identity
		var player:Node3D=row.player
		player.apply_profile(game.middle_profiles[side][identity])
		player.shirt_fabric.set_shader_parameter("fabric",(Color("f9f1cb") if row.color.get_luminance()<.52 else Color("172c48")) if identity==6 else row.color)
		if initial:
			sit(player,row.bench,row.target.z)
		else:
			player.position=row.entry
			player.rotation.y=PI*.5
			player.play_action("run",.10)
			row.moving=true

var challenging_side := -1

func stand_for_challenge(side: int) -> void:
	if side >= teams.size(): return
	challenging_side = side
	var row: Dictionary = teams[side]
	var coach: Node3D = row.coach
	coach.position = Vector3(row.bench.position.x-.75,.04,row.bench.position.z+1.1)
	coach.play_action("base/Idle",.18)
	coach.animator.advance(.2)
	gesture_to_huddle(coach,.6)

func end_challenge_stand() -> void:
	if challenging_side < 0: return
	var row: Dictionary = teams[challenging_side]
	challenging_side = -1
	sit(row.coach,row.bench,row.bench.position.z+1.1)

func advance(delta:float) -> void:
	for row in teams:
		if not row.moving: continue
		var person:Node3D=row.player
		var target:Vector3=row.target
		person.position=person.position.move_toward(target,delta*3.6)
		person.animator.advance(delta*1.25)
		if person.position.distance_squared_to(target)<.016:
			row.moving=false
			sit(person,row.bench,target.z)

func start_exchange(outgoing: Node3D, profile: Dictionary) -> void:
	var row: Dictionary=teams[0]
	var reserve: Node3D=row.get("reserve")
	if not is_instance_valid(reserve):
		reserve=actor(row.color,false,row.accent)
		reserve.position=Vector3(Court.HALF_WIDTH+3.25,.045,-6.7)
	reserve.apply_profile(profile)
	var marker := to_global(Vector3(Court.HALF_WIDTH+.56,.045,row.entry.z))
	exchange={"reserve":reserve,"vacating":outgoing,"profile":profile,"old_profile":outgoing.base_attributes.duplicate(true),
		"formation":outgoing.global_position,"warmup":reserve.global_position,"marker":marker,"crossed":false,"elapsed":0.}

func step_exchange(delta: float) -> bool:
	var reserve: Node3D=exchange.reserve
	var player: Node3D=exchange.vacating
	var marker: Vector3=exchange.marker
	if not exchange.crossed:
		var arriving := walk_exchange(reserve,marker+Vector3(.35,0,-.23),delta)
		var leaving := walk_exchange(player,marker+Vector3(-.35,0,.23),delta)
		if not arriving or not leaving: return false
		exchange.elapsed+=delta
		var palm := reserve.global_position.lerp(player.global_position,.5)+Vector3.UP*1.33
		var gesture := sin(clampf(exchange.elapsed/.33,0.,1.)*PI)
		reserve.pose_high_five(palm,gesture)
		player.pose_high_five(palm,gesture)
		if exchange.elapsed<.33: return false
		var at := reserve.global_position
		reserve.global_position=player.global_position
		player.global_position=at
		reserve.apply_profile(exchange.old_profile)
		player.apply_profile(exchange.profile)
		player.stamina.enter_match(exchange.profile.get("career_readiness",100))
		exchange.crossed=true
		return false
	var seated := walk_exchange(reserve,exchange.warmup,delta)
	var ready := walk_exchange(player,exchange.formation,delta)
	if seated and ready:
		player.reset_ready_idle()
		reserve.play_action("base/Idle",.15)
		exchange.clear()
		return true
	return false

func walk_exchange(person: Node3D, target: Vector3, delta: float) -> bool:
	var travel := target-person.global_position
	if travel.length_squared()<.002:
		person.play_ground_gait(0.)
		return true
	person.global_rotation.y=rotate_toward(person.global_rotation.y,atan2(travel.x,travel.z),delta*9.)
	person.global_position=person.global_position.move_toward(target,delta*3.8)
	person.play_ground_gait(3.8)
	person.animator.advance(delta)
	return false

var huddle_origins := {}

func gather(side:int, center:Vector3, delta:float, age:float) -> void:
	var row:=teams[side]
	var members:Array=[row.coach]
	if row.player: members.append(row.player)
	members.append_array(row.reserves)
	for i in members.size():
		var person:Node3D=members[i]
		if not huddle_origins.has(person):
			huddle_origins[person]=person.transform
			person.play_action("base/Idle",.16)
		var angle:=lerpf(-1.5,1.5,float(i-1)/maxf(1.,members.size()-2))
		var target:=center if i==0 else center+global_basis*Vector3(-cos(angle)*2.55,0.,sin(angle)*2.55)
		target.y=.045
		if walk_exchange(person,target,delta):
			var facing:=Vector3.LEFT if i==0 else global_basis.inverse()*(center-person.global_position)
			person.rotation.y=rotate_toward(person.rotation.y,atan2(facing.x,facing.z),delta*6.)
			person.animator.advance(delta)

			if i==0: gesture_to_huddle(person,age+side*.7)

# Bake the wide and pointed arm poses once per huddle. Only four joints blend per frame.
var coach_gestures:Dictionary={}
func gesture_to_huddle(coach:Node3D,age:float) -> void:
	var rig:Skeleton3D=coach.skeleton
	if not coach_gestures.has(coach):
		var author:RefCounted=coach.get_pose_author()
		var keys:Dictionary={}
		for emphasis in [false,true]:
			var pose:Array=[]
			for bone in rig.get_bone_count(): pose.append(rig.get_bone_pose(bone))
			for arm in ["l","r"]:
				var upper:String="upperarm_"+arm
				var lower:String="lowerarm_"+arm
				var shoulder:Vector3=author.point(pose,upper)
				var sign_:=signf(shoulder.x)
				var reach:=Vector3(sign_*.32,.10,.28)
				if emphasis: reach=Vector3(sign_*.08,.16,.50) if arm=="r" else Vector3(sign_*.12,-.19,.15)
				author.limb(pose,upper,lower,"hand_"+arm,shoulder+reach,Vector3(sign_,-.55,0.))
				for joint in [upper,lower]:
					var id:=rig.find_bone(joint)
					keys.get_or_add(id,[]).append(pose[id].basis.orthonormalized().get_rotation_quaternion())
		coach_gestures[coach]=keys
	var blend:=smoothstep(-.65,.65,sin(age*2.7))
	for id:int in coach_gestures[coach]:
		var keys:Array=coach_gestures[coach][id]
		rig.set_bone_pose_rotation(id,keys[0].slerp(keys[1],blend))

func dismiss_huddle() -> void:
	for row in teams:
		for person in [row.coach,row.player]+row.reserves:
			if not huddle_origins.has(person): continue
			person.transform=huddle_origins[person]
			if person==row.coach or (person==row.player and not row.moving):
				sit(person,row.bench,row.bench.position.z+1.10 if person==row.coach else row.target.z)
			else: person.play_action("base/Idle",.12)
	huddle_origins.clear()
	coach_gestures.clear()
