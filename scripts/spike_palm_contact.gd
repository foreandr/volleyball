extends RefCounted

const BALL_RADIUS := preload("res://scripts/gym_physics.gd").BALL_RADIUS
const PLAYER_DRIVE_PAD_RADIUS := .08
const PALM := 0
const FINGERTIP := 1
const WRIST := 2
const PAD_RADII := [.020,.010,.022]

# Samples live in the attack driver's court space, including on a mirrored rig.
static func sample(rig:Skeleton3D, court:Node3D, include_palm_edges:=false) -> Dictionary:
	var wrist:=rig.get_bone_global_pose(rig.find_bone("hand_r")).origin
	var knuckle:=rig.get_bone_global_pose(rig.find_bone("middle_01_r")).origin
	var index:=rig.get_bone_global_pose(rig.find_bone("index_01_r")).origin
	var pinky:=rig.get_bone_global_pose(rig.find_bone("pinky_01_r")).origin
	var tip:=rig.get_bone_global_pose(rig.find_bone("middle_03_r")).origin
	var normal:=(knuckle-wrist).cross(pinky-index).normalized()
	var transform:=court.global_transform.affine_inverse()*rig.global_transform
	var points:=[transform*(wrist.lerp(knuckle,.64)+normal*.014),transform*tip,transform*wrist]
	if include_palm_edges:
		points.append(transform*(wrist.lerp(index,.77)+normal*.014))
		points.append(transform*(wrist.lerp(pinky,.77)+normal*.014))
	return {"points":points,
		"normal":(transform.basis*normal).normalized(),
		"shoulder":transform*rig.get_bone_global_pose(rig.find_bone("upperarm_r")).origin}

static func serve_sample(rig:Skeleton3D,court:Node3D) -> Dictionary:
	var restore:Dictionary={}
	if rig.has_meta("studio_adjustment"):restore=rig.get_meta("studio_adjustment").apply(rig,true)
	var pads:=sample(rig,court,true)
	for id:int in restore:rig.set_bone_pose(id,restore[id])
	return pads

static func crossing(a:Vector3,b:Vector3,radius:float) -> float:
	var travel:=b-a
	var c:=a.length_squared()-radius*radius
	if c<=0.: return 0.
	var length_sq:=travel.length_squared()
	var along:=a.dot(travel)
	if length_sq<.0000001 or along>=0.: return INF
	var disc:=along*along-length_sq*c
	if disc<0.: return INF
	var t:=(-along-sqrt(disc))/length_sq
	return t if t<=1. else INF

static func sweep(before:Dictionary,after:Dictionary,ball_before:Vector3,ball_after:Vector3,delta:float,palm_only:=false,minimum_palm_face := -1., player_drive:=false) -> Dictionary:
	var first:=INF
	var part:=-1
	var pad_index:=-1
	for i in mini(before.points.size(),after.points.size()):
		var kind:=i if i<3 else PALM
		if palm_only and kind!=PALM: continue
		var radius := BALL_RADIUS+(PLAYER_DRIVE_PAD_RADIUS if player_drive else float(PAD_RADII[kind]))
		var start := ball_before-Vector3(before.points[i])
		var finish := ball_after-Vector3(after.points[i])
		var t:=crossing(start,finish,radius)
		if kind==PALM and is_finite(t) and minimum_palm_face>=0.:
			# Aiming to drive the ball requires overlap on the front of the pad.
			# A side overlap can occur earlier within the same physics step.
			var entry := t
			t=INF
			for sample in 9:
				var u := lerpf(entry,1.,sample/8.)
				var offset := start.lerp(finish,u)
				var face := Vector3(before.normal).lerp(after.normal,u).normalized()
				if offset.length_squared()<=radius*radius+.000001 and offset.normalized().dot(face)>=minimum_palm_face:
					t=u
					break
		if t<first:
			first=t
			part=kind
			pad_index=i
	if part<0: return {}
	var a:Vector3=before.points[pad_index]
	var b:Vector3=after.points[pad_index]
	var ball:=ball_before.lerp(ball_after,first)
	var outward:=a.lerp(b,first).direction_to(ball)
	var normal:=Vector3(before.normal).lerp(after.normal,first).normalized()
	var shoulder:=Vector3(before.shoulder).lerp(after.shoulder,first)
	var pads: Array[Vector3] = []
	for i in PAD_RADII.size():
		pads.append(Vector3(before.points[i]).lerp(after.points[i],first))
	return {"solid_player_drive":player_drive,"measured_part":part,"point":ball,"reach":ball-shoulder,"fraction":first,"part":PALM if player_drive else part,"outward":outward,"normal":normal,"pads":pads,
		"hand_velocity":(b-a)/delta,"incoming":(ball_after-ball_before)/delta}

static func transfer(contact:Dictionary,aim:Vector3,relative_drive:=false) -> float:
	if contact.get("solid_player_drive",false): return 1.
	if contact.part!=PALM: return 0.
	var normal:Vector3=contact.normal
	var velocity:Vector3=contact.hand_velocity
	# The palm is a flat striking surface. Its proxy sphere can register a
	# front-face hit off-center without the hand itself being misaligned.
	var facing:=smoothstep(.12,.54 if relative_drive else .72,normal.dot(contact.outward))
	var direction:=smoothstep(.05,.65,normal.dot(aim.normalized()))
	# Shot speed already scales with the athlete's power. Judge the speed of
	# the contacting hand against that swing so a slower clean swing can still connect cleanly.
	var full_drive:=clampf(aim.length()*.121,1.8,3.8) if relative_drive else 3.8
	var aim_direction := aim.normalized()
	var hand_drive := velocity.dot(aim_direction)
	# A square hit also gains impulse from the ball moving into the palm.
	if relative_drive and hand_drive>.35:
		var impact_drive := (velocity-Vector3(contact.incoming)).dot(normal)*maxf(0.,normal.dot(aim_direction))
		hand_drive=maxf(hand_drive,impact_drive)
	var drive:=smoothstep(.35,full_drive,hand_drive)
	var in_front:=smoothstep(-.12,.10,Vector3(contact.reach).dot(aim.slide(Vector3.UP).normalized()))
	return facing*direction*drive*in_front

static func outgoing(contact:Dictionary,intended:Vector3,controlled_roll:=false,drive_energy:=false) -> Vector3:
	var normal:Vector3=contact.outward
	if (controlled_roll or drive_energy) and contact.part==PALM:
		# The open palm redirects the descending set along its surface normal.
		var palm: Vector3 = contact.normal
		normal=normal.slerp(palm,smoothstep(.25,.60,normal.dot(palm)) if drive_energy else smoothstep(.42,.72,normal.dot(palm)))
	var arriving:Vector3=contact.incoming
	var hand:Vector3=contact.hand_velocity
	var closing:=maxf(0.,(hand-arriving).dot(normal))
	var glance:=arriving+normal*closing*1.17
	var soft_cap:=minf(intended.length(),clampf(arriving.length()*.65+hand.length()*.35,2.5,9.))
	var quality := transfer(contact,intended,drive_energy)
	# A clean drive transfers energy. Velocity scales with its square root.
	return glance.limit_length(soft_cap).lerp(intended,sqrt(quality) if drive_energy else quality)
