extends RefCounted

const CPU_SQUARE_RATE := 2.35

static func set_heading_for(stance:Vector3,travel:Vector3,forward:Vector3) -> Vector3:
	var flat:=travel.slide(Vector3.UP)
	if flat.dot(stance)<0. or flat.is_zero_approx(): return stance
	return forward.slide(Vector3.UP).normalized()
# Both positions are in the setter's own half-court coordinates.
static func zone_four_facing(stance:Vector3, left_pin:Vector3) -> Vector3:
	var direction := (left_pin-stance).slide(Vector3.UP)
	return direction.normalized() if direction.length_squared()>.01 else Vector3.RIGHT

const CPU_PREP_LEAD := .34
static func preparation_lead(gap: float, back_set: bool) -> float:
	var lead := absf(gap)/CPU_SQUARE_RATE+.30
	return maxf(CPU_PREP_LEAD,lead-(.14 if back_set else 0.))

const CPU_FOLLOW_TIME := .22

const CONTACT_HEIGHT := 1.83
const CONTACT_FORWARD := 0.23
const SET_CONTACT_FORWARD := 0.05
const CONTACT_RADIUS := 0.40
const GREEN_CONTACT_ALLOWANCE := 0.17
const RELEASE_TIME := 0.125
const GATHER_TIME := .075
const PALM_CLEARANCE := Contact.BALL_RADIUS*.6
static var contact_ms:=100.

static func contact_scale() -> float:
	return contact_ms/150.

static func gather_seconds() -> float:
	return contact_ms*.0005
const TUNING_PATH := "user://setter_catch.cfg"
static var palm_degrees:=15.
static var elbow_cm:=2.

static func _static_init() -> void:
	var cfg:=ConfigFile.new()
	if cfg.load(TUNING_PATH)==OK:
		contact_ms=clampf(float(cfg.get_value("catch","contact_ms",100.)),40.,225.)
		palm_degrees=clampf(float(cfg.get_value("catch","palms",15.)),0.,40.)
		elbow_cm=clampf(float(cfg.get_value("catch","bend",2.)),0.,8.)

static func save_catch() -> void:
	var cfg:=ConfigFile.new()
	cfg.set_value("catch","contact_ms",contact_ms)
	cfg.set_value("catch","palms",palm_degrees)
	cfg.set_value("catch","bend",elbow_cm)
	if cfg.save(TUNING_PATH)!=OK: push_warning("Could not save setter catch adjustments")

static func approach(actor:Node3D,ball:Vector3) -> float:
	return 1.-smoothstep(.13,.96,ball.distance_to(high_guard(actor)))
const Contact = preload("res://scripts/gym_physics.gd")

# Both hands share one reachable sphere. Solve wrist offsets from each rig's
# actual knuckles so long arms and mirrored setters keep the same grip.
static func cradle(actor:Node3D, target:Vector3, weight:=1., final_pose:=false, compression:=0.) -> Vector3:
	var rig:Skeleton3D=actor.skeleton
	var author:RefCounted=actor.get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.HAND_SET)
	if final_pose: compression=float(rig.get_meta("catch_compression",0.))
	else:
		rig.set_meta("catch_compression",compression)
		rig.set_meta("release_roll",Vector3.ZERO)
		target-=Vector3.UP*compression*elbow_cm*.01
	var tilt:=-deg_to_rad(palm_degrees)*compression
	var center:=rig.to_local(target)
	var axes:=rig.global_basis.get_scale().abs()
	var offsets:Array[Vector3]=[]
	var rotations:Array[Basis]=[]
	var anchors:Array[Vector3]=[]
	var lengths:Array[float]=[]
	for side:String in ["l","r"]:
		var s:=1. if side=="l" else -1.
		var wrist:Transform3D=author.world_pose(pose,rig.find_bone("hand_"+side))
		var along:Vector3=author.point(pose,"middle_01_"+side)-wrist.origin
		var across:Vector3=author.point(pose,"index_01_"+side)-author.point(pose,"pinky_01_"+side)
		var inward:=Vector3(-s*.8,.6,0.)
		var tangent:=(Vector3(-s*.28,.96,-.06).rotated(Vector3.RIGHT,tilt)/axes).normalized()
		var facing:=(inward+Vector3.BACK*1.18).rotated(Vector3.RIGHT,tilt)*axes
		var turn:=hand_basis(tangent,facing.cross(tangent)*s)*hand_basis(along,across).inverse()
		rotations.append(turn*wrist.basis)
		offsets.append(-inward*Contact.BALL_RADIUS/axes-turn*along*.8)
		var shoulder:Vector3=author.point(pose,"upperarm_"+side)
		var elbow:Vector3=author.point(pose,"lowerarm_"+side)
		anchors.append(shoulder-offsets.back())
		lengths.append(shoulder.distance_to(elbow)+elbow.distance_to(wrist.origin)-.004)
	for iteration in 3:
		for i in 2:
			center=anchors[i]+(center-anchors[i]).limit_length(lengths[i])
	for i in 2:
		var side:="l" if i==0 else "r"
		var upper:="upperarm_"+side
		var lower:="lowerarm_"+side
		var hand:="hand_"+side
		var pole:=Vector3(.94 if i==0 else -.94,.42,.40)
		author.limb(pose,upper,lower,hand,center+offsets[i],pole)
		author.set_world_basis(pose,hand,rotations[i])
		# Fan in hand space so each fingertip stays on its own side of its neighbours.
		var driven:=[upper,lower,hand]
		var knuckle:Vector3=author.point(pose,"middle_01_"+side)
		var along:Vector3=(knuckle-author.point(pose,hand)).normalized()
		var across:Vector3=(author.point(pose,"index_01_"+side)-author.point(pose,"pinky_01_"+side)).slide(along).normalized()
		var curl:Vector3=along.cross(across)*(1. if i==0 else -1.)
		for digit:String in ["index","middle","ring","pinky"]:
			var fan:float={"index":.27,"middle":.07,"ring":-.11,"pinky":-.32}[digit]
			for segment in [1,2,3]:
				var bone:="%s_0%d_%s"%[digit,segment,side]
				var id:=rig.find_bone(bone)
				pose[id].basis=rig.get_bone_rest(id).basis.orthonormalized()
				if segment<3:
					var child:="%s_0%d_%s"%[digit,segment+1,side]
					var direction:=along+across*fan+curl*(.05 if segment==1 else .23)
					var outward:=1. if i==0 else -1.
					direction.x=outward*((.27 if segment==1 else -.045)-fan*.95)
					direction.y=maxf(.78,direction.y)
					author.aim_joint(pose,bone,child,author.point(pose,bone)+direction)
				driven.append(bone)
		var thumb_goal:=center+Vector3(.037 if i==0 else -.037,-.091,.056)/axes
		shape_digit(author,pose,"thumb",side,thumb_goal)
		driven.append("thumb_01_"+side)
		driven.append("thumb_02_"+side)
		for name_ in driven:
			var id:=rig.find_bone(name_)
			var q:Quaternion=pose[id].basis.orthonormalized().get_rotation_quaternion()
			rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id).slerp(q,weight).normalized())
	if weight==1. and not final_pose:
		rig.set_meta("cradle_actor",actor)
		rig.set_meta("cradle_center",rig.to_global(center))
		rig.set_meta("cradle_frame",Engine.get_process_frames())
	if final_pose:
		var roll:Vector3=rig.get_meta("release_roll",Vector3.ZERO)
		if not roll.is_zero_approx(): roll_hands(rig,author,roll)
	return rig.to_global(center)

static func roll_hands(rig:Skeleton3D,author:RefCounted,roll:Vector3) -> void:
	if roll.is_zero_approx(): return
	var finish:Array=author.read_chains(author.PoseChains.HAND_SET)
	for side in ["l","r"]:
		var wrist:String="hand_"+side
		author.rotate_world(finish,wrist,roll.normalized(),roll.length())
		var id:=rig.find_bone(wrist)
		rig.set_bone_pose_rotation(id,finish[id].basis.get_rotation_quaternion())


static func palm_pocket(actor:Node3D) -> Vector3:
	return (Contact.palm(actor,"l")+Contact.palm(actor,"r"))*.5+Vector3.UP*PALM_CLEARANCE

# Follow the moving setter and absorb the descent before the push.
static func high_guard(actor:Node3D) -> Vector3:
	var shoulders:=(Contact.joint(actor,"upperarm_l")+Contact.joint(actor,"upperarm_r"))*.5
	return shoulders+Vector3.UP*.595+actor.global_basis.z.normalized()*.145

static func gather_target(actor:Node3D,entry:Vector3,age:float) -> Vector3:
	var forehead := high_guard(actor)
	var settle := 1.-pow(1.-clampf(age/gather_seconds(),0.,1.),2.)
	return entry.lerp(forehead,settle)
const FRONT_WRIST_FOLLOW_TIME := 0.14
const SET_WRIST_LOAD_PITCH := -16.0
const SET_PALM_LOAD_ANGLE := 48.0

static func release_cushion(follow: float, delay: float) -> float:
	var scale_ := delay/RELEASE_TIME
	return smoothstep(0.,GATHER_TIME*scale_,follow)*(1.-smoothstep(GATHER_TIME*scale_,delay,follow))

static func release_extension(follow: float, delay: float) -> float:
	return smoothstep(GATHER_TIME*delay/RELEASE_TIME,delay,follow)

static func follow_weight(follow: float) -> float:
	return 1.-smoothstep(.22,.32,follow)

static func standing_set(actor: Node3D, contact: Vector3, offset: Vector3, push: Vector3, follow: float, load_weight: float, facing := Vector3.ZERO, steady_torso := true) -> void:
	if follow<0.:
		apply(actor,contact,load_weight,Vector3.ZERO,0.,0.,false,Vector3.ZERO,0.,offset,load_weight,true,-1.,null,facing,steady_torso)
	elif follow<CPU_FOLLOW_TIME:
		var extension := smoothstep(0.,RELEASE_TIME,follow)
		var weight := 1.-smoothstep(RELEASE_TIME,CPU_FOLLOW_TIME,follow)
		apply(actor,contact,weight,push*.23*extension,0.,0.,false,Vector3.ZERO,extension,offset,1.,true,-1.,null,Vector3.ZERO,steady_torso)

# Lock the support arm in player space as the torso rotates under a tip.
static func keep_dump_guard(actor:Node3D,guard:Dictionary,weight:float) -> void:
	var rig:Skeleton3D=actor.skeleton
	rig.set_meta("dump_guard_frame",Engine.get_process_frames())
	rig.set_meta("dump_guard",guard)
	rig.set_meta("dump_guard_weight",weight)
	if guard.get("back",false):
		freeze_support_arm(actor,guard,weight)
		return
	var side:String=actor.animation_side("r")
	var arm:="upperarm_"+side
	var elbow:="lowerarm_"+side
	var wrist:="hand_"+side
	var author:RefCounted=actor.get_pose_author()
	var pose:Array=[]
	for i in rig.get_bone_count(): pose.append(rig.get_bone_pose(i))
	if not guard.has("wrist"):
		guard.wrist=actor.to_local(rig.to_global(author.point(pose,wrist)))
		guard.elbow=actor.to_local(rig.to_global(author.point(pose,elbow)))
		guard.rotation=pose[rig.find_bone(wrist)].basis.get_rotation_quaternion()
		return
	var pole:Vector3=rig.to_local(actor.to_global(guard.elbow))-author.point(pose,arm)
	author.limb(pose,arm,elbow,wrist,rig.to_local(actor.to_global(guard.wrist)),pole,weight,169.,true)
	for joint in [arm,elbow]:
		var idx:=rig.find_bone(joint)
		rig.set_bone_pose_rotation(idx,pose[idx].basis.orthonormalized().get_rotation_quaternion())
	var hand:=rig.find_bone(wrist)
	rig.set_bone_pose_rotation(hand,rig.get_bone_pose_rotation(hand).slerp(guard.rotation,weight))

# A player-space IK target moves relative to the chest during a jump.
# Keep the whole support chain, including fingers, in its raised local pose.
static func freeze_support_arm(actor:Node3D,guard:Dictionary,weight:float) -> void:
	var rig:Skeleton3D=actor.skeleton
	if not guard.has("support"):
		var side:String=actor.animation_side("l")
		var fore:="lowerarm_"+side
		var hand:="hand_"+side
		var pose:Array=[]
		for i in rig.get_bone_count(): pose.append(rig.get_bone_pose(i))
		var author:RefCounted=actor.get_pose_author()
		var w:Vector3=author.point(pose,hand)
		var direction:Vector3=w-author.point(pose,fore)
		author.aim_joint(pose,hand,"middle_01_"+side,w+direction)
		var support:Dictionary={}
		var chain:=[rig.find_bone("clavicle_"+side)]
		while not chain.is_empty():
			var bone:int=chain.pop_back()
			if bone<0: continue
			support[bone]=pose[bone]
			chain.append_array(rig.get_bone_children(bone))
		guard.support=support
	for bone:int in guard.support:
		var fixed:Transform3D=guard.support[bone]
		rig.set_bone_pose(bone,fixed if weight>=1. else rig.get_bone_pose(bone).interpolate_with(fixed,weight))

# Left tip by default. The manual back dump mirrors the guard and curls after contact.
static func left_dump_tip(actor: Node3D, contact: Vector3, push: Vector3, amount: float, final_pose:=false) -> Vector3:
	var rig: Skeleton3D = actor.skeleton
	if not final_pose:
		rig.set_meta("dump_frame",Engine.get_process_frames())
		rig.set_meta("dump_actor",actor)
		rig.set_meta("dump_point",contact)
		rig.set_meta("dump_push",push)
		# Lead with the left hand during the rise. The contact solver and
		# the last part of the reach use the original weight.
		var lead:=amount*.45*(1.-smoothstep(.24,.69,amount)) if rig.get_meta("dump_guard_frame",-1)==Engine.get_process_frames() else 0.
		if rig.get_meta("dump_guard",{}).get("back",false): lead=0.
		rig.set_meta("dump_weight",amount+lead)
	var author: RefCounted = actor.get_pose_author()
	var pose: Array = []
	for bone in rig.get_bone_count(): pose.append(rig.get_bone_pose(bone))
	var guard:Dictionary=rig.get_meta("dump_guard",{}) if rig.get_meta("dump_guard_frame",-1)==Engine.get_process_frames() else {}
	var back:bool=guard.get("back",false)
	var side: String = actor.animation_side("r" if back else "l")
	var upper := "upperarm_"+side
	var lower := "lowerarm_"+side
	var hand := "hand_"+side
	var wrist: Vector3 = author.point(pose,hand)
	var tip := "middle_03_"+side
	var forward := (rig.global_basis.inverse()*push).normalized()
	var fingers := (Vector3.UP+forward*.62).normalized()
	var surface := rig.to_local(contact-push.normalized()*.09)
	var length := clampf(wrist.distance_to(author.point(pose,tip)),.085,.19)
	var pole: Vector3 = author.point(pose,lower)-author.point(pose,upper)
	var goal:=surface-fingers*length
	if back:
		# Keep the existing gameplay contact window independent of cosmetic reach.
		if not final_pose and not guard.has("curl"):
			var probe:=pose.duplicate()
			var reach:=smoothstep(-.18,-.09,float(guard.get("offset",0.)))
			author.limb(probe,upper,lower,hand,goal,pole,reach,169.,true)
			var idx:=rig.find_bone(hand)
			var before:Basis=probe[idx].basis
			author.aim_joint(probe,hand,tip,author.point(probe,hand)+fingers)
			probe[idx].basis=before.slerp(probe[idx].basis,reach).orthonormalized()
			guard.probe=rig.to_global(author.point(probe,tip))
		return back_dump_reach(actor,pose,guard,contact,push,amount,side)
	author.limb(pose,upper,lower,hand,goal,pole,amount,169.,true)
	var hand_bone := rig.find_bone(hand)
	var wrist_rotation: Basis = pose[hand_bone].basis
	author.aim_joint(pose,hand,tip,author.point(pose,hand)+fingers)
	pose[hand_bone].basis = wrist_rotation.slerp(pose[hand_bone].basis,amount).orthonormalized()
	# Leave every support-arm joint in the two-hand guard.
	for joint: String in [upper,lower,hand]:
		var bone := rig.find_bone(joint)
		rig.set_bone_pose_rotation(bone,pose[bone].basis.get_rotation_quaternion())
	return rig.to_global(author.point(pose,tip))

# Solve shoulder to fingertip as two links, so the hand continues the
# forearm through the roll and the elbow folds only after the ball leaves.
static func back_dump_reach(actor:Node3D,pose:Array,guard:Dictionary,contact:Vector3,push:Vector3,amount:float,side:String) -> Vector3:
	var rig:Skeleton3D=actor.skeleton
	var author:RefCounted=actor.get_pose_author()
	var upper:="upperarm_"+side
	var lower:="lowerarm_"+side
	var hand:="hand_"+side
	var tip:="middle_03_"+side
	var clavicle:="clavicle_"+side
	var joints:=[upper,lower,hand,clavicle]
	var original:Array=[]
	for joint in joints: original.append(pose[rig.find_bone(joint)])
	if not guard.has("ready"): guard.ready=original.duplicate()
	for i in joints.size(): pose[rig.find_bone(joints[i])]=guard.ready[i]
	var shoulder:Vector3=author.point(pose,upper)
	var elbow:Vector3=author.point(pose,lower)
	var wrist:Vector3=author.point(pose,hand)
	var a:=shoulder.distance_to(elbow)
	var b:=elbow.distance_to(wrist)+wrist.distance_to(author.point(pose,tip))
	var follow:float=guard.get("curl",0.)
	var local:=rig.global_basis.inverse()*actor.global_basis
	# Match the head's forward axis, not the vector from the hand to the face.
	var head:=rig.find_bone("Head")
	var gaze:Vector3=(author.world_pose(pose,head).basis*rig.get_bone_global_rest(head).basis.inverse()*Vector3.BACK).normalized()
	var offset:float=guard.get("offset",0.)
	var load:=smoothstep(-.212,-.087,offset)
	# A limited shoulder shrug lets a straight forearm meet the ball while
	# staying perpendicular to the head direction. Never lengthen a bone.
	var delta:=rig.to_local(contact)-shoulder
	var flat:=delta.slide(gaze).normalized()
	var lift:Vector3=(delta-flat*b).normalized()
	if not guard.has("curl"): guard.lift=lift
	var rise:Vector3=guard.get("lift",lift)
	var base_point:Vector3=author.point(pose,clavicle)
	var span:=shoulder-base_point
	var raised:=span.normalized().slerp(rise,minf(1.,.41/maxf(.001,span.angle_to(rise)))*load*(1.-follow))
	author.aim_joint(pose,clavicle,upper,base_point+raised)
	shoulder=author.point(pose,upper)
	delta=rig.to_local(contact)-shoulder
	var reach:=delta.normalized()
	var planar:=reach.slide(gaze).normalized()
	if planar.is_zero_approx(): planar=(local*Vector3.UP).slide(gaze).normalized()
	# On an off-line pass, limit rotation to what still reaches the surface.
	var distance:=maxf(.001,delta.length())
	var radius:=(.10+maxf(0.,-.072-offset)*6.)/rig.global_basis.y.length()
	var limit:=acos(clampf((distance*distance+b*b-pow(a+radius,2.))/(2.*distance*b),-1.,1.))
	var turn:=maxf(.001,reach.angle_to(planar))
	var fore:=reach.slerp(planar,minf(load,maxf(.18,limit)/turn))
	var top:=(delta-fore*b).normalized()
	# Anchor the follow-through to the moving player, never the airborne ball.
	if guard.has("curl"):
		if not guard.has("release_axes"): guard.release_axes=[top,fore]
		top=guard.release_axes[0].slerp((local*Vector3(-.39,.91,-.18)).normalized(),follow)
		var finish:Vector3=(local*Vector3(.44,.32,-.87)).slide(gaze).normalized()
		fore=guard.release_axes[1].slerp(finish,follow)
		fore=fore.slerp(fore.slide(gaze).normalized(),smoothstep(0.,.5,follow))
	author.aim_joint(pose,upper,lower,shoulder+top)
	author.aim_joint(pose,lower,hand,author.point(pose,lower)+fore)
	author.aim_joint(pose,hand,"middle_01_"+side,author.point(pose,hand)+fore)
	var across:Vector3=author.point(pose,"index_01_"+side)-author.point(pose,"pinky_01_"+side)
	var palm:=across.cross(fore).normalized()*signf(rig.global_basis.determinant())
	var inward:Vector3=(-gaze).slide(fore).normalized()
	var angle:=palm.signed_angle_to(inward,fore)
	if guard.has("roll"): angle=guard.roll+angle_difference(guard.roll,angle)
	guard.roll=angle
	var roll:=smoothstep(.32,.78,amount) if not guard.has("curl") else 1.
	author.rotate_world(pose,lower,fore,angle*roll)
	for i in joints.size():
		var idx:=rig.find_bone(joints[i])
		var base:Transform3D=original[i]
		pose[idx].basis=base.basis.slerp(pose[idx].basis,amount).orthonormalized()
		rig.set_bone_pose_rotation(idx,pose[idx].basis.get_rotation_quaternion())
	return rig.to_global(author.point(pose,tip))

# A tight pass can be gathered anywhere in the raised hand pocket before it crosses.
static func tight_set_pocket(point:Vector3) -> bool:
	var net:=preload("res://scripts/net_collision.gd")
	return point.z>=net.NET_Z-.95 and point.z<=net.NET_Z+.03 and point.y>=net.NET_TOP-.45

static func contact_center(actor: Node3D) -> Vector3:
	var rig: Skeleton3D = actor.skeleton
	var center := Vector3.ZERO
	for side in ["l","r"]:
		center += rig.get_bone_global_pose(rig.find_bone("index_03_"+side)).origin
		center += rig.get_bone_global_pose(rig.find_bone("thumb_03_"+side)).origin
	return rig.to_global(center*0.25+Vector3(0,0.075,0.07))

# The same local joint poses drive the contact calculation and the rendered fingers.
static func setting_grip(rig: Skeleton3D) -> Dictionary:
	if rig.has_meta("setting_grip"): return rig.get_meta("setting_grip")
	var grip := {}
	var spread := {"thumb":20.,"index":18.,"middle":5.,"ring":-9.,"pinky":-25.}
	for side in ["l","r"]:
		var hand := rig.find_bone("hand_"+side)
		var rest := rig.get_bone_global_rest(hand)
		var along := (rig.get_bone_global_rest(rig.find_bone("middle_01_"+side)).origin-rest.origin).normalized()
		var across := (rig.get_bone_global_rest(rig.find_bone("index_01_"+side)).origin-rig.get_bone_global_rest(rig.find_bone("pinky_01_"+side)).origin).slide(along).normalized()
		var normal := along.cross(across).normalized()
		var palm := normal*(1. if side=="l" else -1.)
		var bend_axis := rest.basis.inverse()*(along.cross(-palm).normalized())
		var neutral := rig.get_bone_rest(hand).basis.orthonormalized().get_rotation_quaternion()
		grip[hand]=[neutral*Quaternion(bend_axis.normalized(),deg_to_rad(26.)),neutral*Quaternion(bend_axis.normalized(),deg_to_rad(-23.))]
		for digit in spread:
			for segment in range(1,4):
				var id := rig.find_bone("%s_%02d_%s"%[digit,segment,side])
				var q := rig.get_bone_rest(id).basis.orthonormalized().get_rotation_quaternion()
				if segment==1:
					var axis := rig.get_bone_global_rest(id).basis.inverse()*normal
					q=q*Quaternion(axis.normalized(),deg_to_rad(spread[digit]))
				grip[id]=[q,q]
	rig.set_meta("setting_grip",grip)
	return grip

static func apply(actor: Node3D, target: Vector3, blend: float, push := Vector3.ZERO, cushion := 0.0, torso_follow := 0.0, face_save := false, ball_direction := Vector3.ZERO, set_extension := -1.0, set_offset := Vector3.INF, arch_progress := 0.0, overhead_set := false, wrist_turn := -1.0, wrist_finish: Variant = null, receive_facing := Vector3.ZERO, steady_torso := false) -> void:
	if blend <= 0.0: return
	var rig: Skeleton3D = actor.skeleton
	var author: RefCounted = actor.get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.HAND_SET)
	var fixed_grip:bool=rig.get_meta("fixed_setting_hands",false)
	var original := pose.duplicate()
	var lean_weight := 0.0 if face_save or steady_torso else blend
	author.rotate_world(pose,"spine_01",Vector3.RIGHT,-0.18*lean_weight)
	author.rotate_world(pose,"spine_02",Vector3.RIGHT,-0.075*lean_weight)
	var target_local := rig.to_local(target)
	var head: Vector3 = author.point(pose,"Head")
	var offset := target_local-head
	var side_lean := clampf(offset.x/0.48,-1.0,1.0)
	var forward_lean := clampf((offset.z-0.24)/0.42,-1.0,1.0)
	author.rotate_world(pose,"spine_01",Vector3.BACK,-side_lean*0.17*lean_weight)
	author.rotate_world(pose,"spine_02",Vector3.BACK,-side_lean*0.13*lean_weight)
	author.rotate_world(pose,"spine_02",Vector3.RIGHT,forward_lean*0.19*lean_weight)
	head = author.point(pose,"Head")
	var aim := target_local-head
	var minimum_depth := 0.16 if face_save else (-0.055 if overhead_set else 0.09)
	var diamond := head+Vector3(clampf(aim.x,-0.28 if face_save else -0.22,0.28 if face_save else 0.22),clampf(aim.y-0.075,-0.10 if face_save else 0.12,0.20 if face_save else 0.27),clampf(aim.z-0.07,minimum_depth,0.35))
	var local_push := rig.global_basis.inverse()*push
	var horizontal_push := local_push.slide(Vector3.UP)
	var set_depth := horizontal_push.normalized().z
	var set_depth_m := 0.0
	if set_offset.is_finite():
		var travel := set_offset.slide(Vector3.UP)
		var body_forward := actor.global_basis.z.slide(Vector3.UP).normalized()
		set_depth_m = body_forward.dot(travel)
		# A side-on stance can leave the rig nearly perpendicular to the target.
		# Use the direction the setter is receiving from to resolve that case.
		var side_on := 1.0-smoothstep(0.10,0.35,absf(body_forward.dot(travel.normalized())))
		if not receive_facing.is_zero_approx():
			set_depth_m = lerpf(set_depth_m,receive_facing.dot(travel),side_on)
		set_depth = set_depth_m/maxf(0.001,travel.length())
	var backset := smoothstep(0.0,0.65,-set_depth)
	var wrist_direction := smoothstep(0.12,0.70,absf(set_depth_m))
	var wrist_distance := smoothstep(0.0,4.0,absf(set_depth_m))
	var frontset := smoothstep(0.12,0.70,set_depth_m)*maxf(set_extension,0.0)
	var back_arch := backset*lerpf(.35,1.,smoothstep(.8,9.,-set_depth_m))
	if arch_progress > 0.0 and back_arch > 0.0:
		var arch := deg_to_rad(37.0)*back_arch*arch_progress*blend
		var travel_local := rig.global_basis.inverse()*set_offset if set_offset.is_finite() else local_push
		var arch_axis := Vector3.UP.cross(travel_local.slide(Vector3.UP)).normalized()
		author.rotate_world(pose,"spine_01",arch_axis,arch*.40)
		author.rotate_world(pose,"spine_02",arch_axis,arch*.42)
		author.rotate_world(pose,"spine_03",arch_axis,arch*.18)
		# Lift the gaze with the chest throughout extension and recovery.
		var chin := deg_to_rad(27.)*backset*arch_progress*blend
		author.rotate_world(pose,"neck_01",arch_axis,chin*.55)
		author.rotate_world(pose,"Head",arch_axis,chin*.45)
	if overhead_set:
		# Elevate the shoulder girdle and look through the open hands on the lift.
		var lift:=smoothstep(.12,.9,blend)
		for side in ["l","r"]:
			author.rotate_world(pose,"clavicle_"+side,Vector3.BACK,(.39 if side=="l" else -.39)*lift)
		var look:=lift*(1.-backset*arch_progress)*(1.-smoothstep(0.,.65,set_extension))
		author.rotate_world(pose,"neck_01",Vector3.RIGHT,-.33*look)
		author.rotate_world(pose,"Head",Vector3.RIGHT,-.38*look)
	var shoulders: Vector3=(author.point(pose,"upperarm_l")+author.point(pose,"upperarm_r"))*.5
	var spine_axis: Vector3=(shoulders-author.point(pose,"pelvis")).normalized()
	var turn := 0.0
	torso_follow *= blend
	if torso_follow > 0.0 and horizontal_push.length_squared() > 0.0001:
		var set_yaw := atan2(horizontal_push.x,horizontal_push.z)
		var facing := PI if horizontal_push.z < -absf(horizontal_push.x) else 0.0
		turn = clampf(angle_difference(facing,set_yaw),-0.82,0.82)*torso_follow
		author.rotate_world(pose,"spine_02",Vector3.UP,turn*0.42)
		author.rotate_world(pose,"spine_03",Vector3.UP,turn*0.58)
		author.rotate_world(pose,"spine_02",Vector3.RIGHT,clampf(local_push.z,-0.17,0.17)*0.55*torso_follow)
	diamond += local_push-Vector3.UP*(.078 if overhead_set else .055)*cushion
	var catching := steady_torso and overhead_set and set_extension<=0. and push.is_zero_approx()
	var elbow_limit := lerpf(152.0,176.0,clampf(push.length()/0.24,0.0,1.0))-12.0*cushion
	if set_extension >= 0.0:
		elbow_limit = lerpf(143.0,178.0,set_extension)-8.0*cushion
	for side in ["l","r"]:
		var sign_ := 1.0 if side == "l" else -1.0
		var hand: String = "hand_"+side
		var cup := (1.-clampf(set_extension,0.,1.)) if overhead_set else 0.
		var wrist := diamond+Vector3(sign_*(lerpf(0.14,0.11,frontset)-.012*cup),-.08+.012*cup,-.015).rotated(Vector3.UP,turn*0.65)
		var upper: String = "upperarm_"+side
		var lower: String = "lowerarm_"+side
		var pole := Vector3(sign_*lerpf(0.9,0.45,frontset),-0.55,0.30)
		if not face_save and blend < 1.0:
			var shoulder: Vector3 = author.point(pose,upper)
			var elbow: Vector3 = author.point(pose,lower)
			var start: Vector3 = author.point(pose,hand)
			var start_pole := (elbow-shoulder).slide((start-shoulder).normalized())
			pole = start_pole.normalized().slerp(pole.normalized(),smoothstep(0.0,0.46,blend))
			# Lead with the hands through the space in front of the chest.
			wrist = start.lerp(wrist,blend)+Vector3.BACK*sin(PI*blend)*0.16/rig.global_basis.y.length()
		if set_extension > 0.0 and not local_push.is_zero_approx():
			var shoulder: Vector3 = author.point(pose,upper)
			var elbow: Vector3 = author.point(pose,lower)
			var hand_point: Vector3 = author.point(pose,hand)
			var length := shoulder.distance_to(elbow)+elbow.distance_to(hand_point)
			var aim_weight := smoothstep(0.0,1.0,set_extension)
			var release_direction := local_push.normalized()
			# Let the arms follow the launch tangent within a safe overhead reach.
			var angle := spine_axis.angle_to(release_direction)
			if backset>0. and angle>deg_to_rad(16.):
				release_direction=release_direction.slerp(spine_axis,backset*(1.-deg_to_rad(16.)/angle))
			var set_axis := release_direction
			set_axis = (set_axis-Vector3.RIGHT*sign_*(0.055*backset+0.24*frontset)).normalized()
			var direction := (wrist-shoulder).normalized().slerp(set_axis,lerpf(0.65,1.0,backset)*aim_weight)
			wrist = shoulder+direction*lerpf(wrist.distance_to(shoulder),length*0.997,aim_weight)
		if catching:
			var shoulder: Vector3=author.point(pose,upper)
			var elbow: Vector3=author.point(pose,lower)
			var upper_len := shoulder.distance_to(elbow)
			var lower_len := elbow.distance_to(author.point(pose,hand))
			# The hands pass in front of the chest while the elbows trail the wrists.
			var low := Vector3(-sign_*.10,-.94,.26).normalized()
			var chest := Vector3(sign_*.06,-.10,.99).normalized()
			var high := (wrist-shoulder).normalized()
			var axis := low.slerp(chest,blend).slerp(chest.slerp(high,blend),blend)
			wrist=shoulder+axis*sqrt(upper_len*upper_len+lower_len*lower_len)
			pole=Vector3(sign_*lerpf(.12,.42,smoothstep(.5,1.,blend)),-.90,lerpf(-1.,-.24,blend))
			elbow_limit=90.
		author.limb(pose,upper,lower,hand,wrist,pole,1.0,elbow_limit)
		if catching and blend<1.:
			var lift_clip := preload("res://assets/animations/setter_elbow_lift.tres")
			var weight := smoothstep(0.,.12,blend)*(1.-smoothstep(.78,1.,blend))
			for joint in [upper,lower]:
				var id := rig.find_bone(joint)
				var track := lift_clip.find_track(NodePath("Armature/Skeleton3D:"+joint),Animation.TYPE_ROTATION_3D)
				var saved := lift_clip.rotation_track_interpolate(track,lift_clip.length*blend)
				pose[id].basis=Basis(pose[id].basis.get_rotation_quaternion().slerp(saved,weight))
		if overhead_set and not catching:
			var skull: Vector3 = author.point(pose,"Head")+Vector3(0,0.095,0.025)/rig.global_basis.y.length()
			var shoulder: Vector3 = author.point(pose,upper)
			var clearance := 0.16/rig.global_basis.y.length()
			for attempt in 4:
				var elbow: Vector3 = author.point(pose,lower)
				var solved_wrist: Vector3 = author.point(pose,hand)
				var upper_gap := skull.distance_to(Geometry3D.get_closest_point_to_segment(skull,shoulder,elbow))
				var lower_gap := skull.distance_to(Geometry3D.get_closest_point_to_segment(skull,elbow,solved_wrist))
				var deficit := clearance-minf(upper_gap,lower_gap)
				if deficit <= 0.001: break
				if backset>.8 and set_extension>.9: break # Overhead extension already tracks the shoulder line.
				wrist.x += sign_*deficit*1.4
				author.limb(pose,upper,lower,hand,wrist,pole,1.0,elbow_limit)
		# Fixed hands get their complete wrist and finger pose below. Only the
		# optional front-set finish needs the intermediate orientation.
		if fixed_grip and (wrist_finish==null or frontset<=0.): continue
		for digit in ["thumb","index","middle","ring","pinky"]:
			for joint in ["01","02","03"]:
				var finger := rig.find_bone("%s_%s_%s" % [digit,joint,side])
				if finger >= 0: pose[finger].basis = rig.get_bone_rest(finger).basis
		var hand_bone := rig.find_bone(hand)
		var base: Transform3D = author.world_pose(pose,hand_bone)
		var fingers: Vector3 = author.point(pose,"middle_01_"+side)-base.origin
		var across: Vector3 = author.point(pose,"index_01_"+side)-author.point(pose,"pinky_01_"+side)
		var target_fingers := Vector3(-sign_*0.52,0.82,0.23)
		var follow := smoothstep(0.04,0.20,push.length())
		var target_across := Vector3(-sign_*0.72,-0.30,-0.54)
		var wrist_follow := wrist_direction*maxf(set_extension,0.0)
		if wrist_follow > 0.0:
			# Pitch the palm from the solved forearm so it follows the arm past the head.
			var forearm: Vector3 = base.origin-author.point(pose,lower)
			var forearm_pitch := atan2(forearm.z,forearm.y)
			var neutral_pitch := atan2(target_fingers.z,target_fingers.y)
			var flex := deg_to_rad(8.0+14.0*wrist_distance) if set_depth_m > 0.0 else -deg_to_rad(24.0+36.0*wrist_distance)
			var pitch := angle_difference(neutral_pitch,forearm_pitch+flex)*wrist_follow
			target_fingers = target_fingers.rotated(Vector3.RIGHT,pitch)
			target_across = target_across.rotated(Vector3.RIGHT,pitch)
		elif set_extension < 0.0:
			target_fingers = target_fingers.lerp(local_push.normalized(),0.46*follow)
		if overhead_set and set_extension >= 0.0:
			# Cock the wrists during the lift, then let the release pose take over.
			var load_pitch := deg_to_rad(SET_WRIST_LOAD_PITCH)*(1.0-set_extension)
			target_fingers = target_fingers.rotated(Vector3.RIGHT,load_pitch)
			target_across = target_across.rotated(Vector3.RIGHT,load_pitch)
		var palm_load := 1.0-clampf(set_extension,0.0,1.0) if overhead_set else 0.0
		if palm_load > 0.0:
			var palm_normal := target_fingers.cross(target_across).normalized()*sign_
			var lift_axis := palm_normal.cross(Vector3.UP)
			if not lift_axis.is_zero_approx():
				var lift := maxf(0.0,palm_normal.angle_to(Vector3.UP)-deg_to_rad(SET_PALM_LOAD_ANGLE))*palm_load
				target_fingers = target_fingers.rotated(lift_axis.normalized(),lift)
				target_across = target_across.rotated(lift_axis.normalized(),lift)
		var release_basis := Basis.IDENTITY
		if frontset > 0.0:
			var palm_normal := target_fingers.cross(target_across).normalized()*sign_
			var release_normal := (horizontal_push.normalized()+Vector3.DOWN*0.58).normalized()
			release_basis = Basis(Quaternion(palm_normal,release_normal))*hand_basis(target_fingers,target_across)
			# Start the turnover at the same palms-up pose used on the way in.
			var loaded_fingers := Vector3(-sign_*0.52,0.82,0.23).rotated(Vector3.RIGHT,deg_to_rad(SET_WRIST_LOAD_PITCH))
			var loaded_across := Vector3(-sign_*0.72,-0.30,-0.54).rotated(Vector3.RIGHT,deg_to_rad(SET_WRIST_LOAD_PITCH))
			var loaded_normal := loaded_fingers.cross(loaded_across).normalized()*sign_
			var lift_axis := loaded_normal.cross(Vector3.UP).normalized()
			var lift := loaded_normal.angle_to(Vector3.UP)-deg_to_rad(SET_PALM_LOAD_ANGLE)
			var loaded_basis := Basis(lift_axis,lift)*hand_basis(loaded_fingers,loaded_across)
			var hand_turn := loaded_basis.slerp(release_basis,wrist_direction*(wrist_turn if wrist_turn >= 0.0 else 1.0))
			target_fingers = hand_turn.x
			target_across = hand_turn.y
		if face_save and not ball_direction.is_zero_approx():
			var incoming := (rig.global_basis.inverse()*ball_direction).normalized()
			var palm_normal := Vector3(clampf(incoming.x,-0.45,0.45),clampf(incoming.y,-0.18,0.40),maxf(0.55,incoming.z)).normalized()
			target_fingers = target_fingers.slide(palm_normal).normalized()
			target_across = palm_normal.cross(target_fingers)*sign_
		if catching:
			target_fingers=(base.origin-author.point(pose,lower)).normalized()
			target_across=target_across.slide(target_fingers).normalized()
		var hand_orientation := hand_basis(target_fingers,target_across)*hand_basis(fingers,across).inverse()*base.basis
		author.set_world_basis(pose,hand,hand_orientation)
		if wrist_finish != null and frontset > 0.0:
			var current_basis: Basis = pose[hand_bone].basis
			author.set_world_basis(pose,hand,release_basis*hand_basis(fingers,across).inverse()*base.basis)
			wrist_finish[hand_bone] = pose[hand_bone].basis.get_rotation_quaternion()
			pose[hand_bone].basis = current_basis
		if fixed_grip: continue
		var thumb_tip := diamond+Vector3(sign_*0.009,-0.047,0.045)
		var finger_cup := diamond+Vector3(0,0.075,0.07)
		if wrist_follow > 0.0:
			thumb_tip = thumb_tip.lerp(author.point(pose,"thumb_03_"+side),wrist_follow)
			finger_cup = finger_cup.lerp(base.origin+target_fingers*0.16+target_across*0.06,wrist_follow)
		# The wrist carries the index finger. A fixed local spread avoids an IK
		# elbow flip when the opposite fingertip target crosses the knuckle.
		var grip:=setting_grip(rig)
		for segment in range(1,4):
			var finger:=rig.find_bone("index_%02d_%s"%[segment,side])
			pose[finger].basis=Basis(grip[finger][0])
		shape_digit(author,pose,"thumb",side,thumb_tip)
		shape_outer_fingers(author,pose,side,finger_cup)
	if fixed_grip:
		var grip:=setting_grip(rig)
		var follow_weight:float=rig.get_meta("wrist_follow",0.)
		for id in grip:
			var rotations:Array=grip[id]
			pose[id].basis=Basis(rotations[0].slerp(rotations[1],follow_weight) if rotations[0]!=rotations[1] else rotations[0])
	for bone:int in author.chain_ids[author.PoseChains.HAND_SET]:
		if original[bone].basis==pose[bone].basis: continue
		var before: Quaternion = original[bone].basis.orthonormalized().get_rotation_quaternion().normalized()
		var after: Quaternion = pose[bone].basis.orthonormalized().get_rotation_quaternion().normalized()
		var bone_name := rig.get_bone_name(bone)
		var solved := not face_save and (bone_name.begins_with("spine_") or bone_name.begins_with("upperarm_") or bone_name.begins_with("lowerarm_"))
		rig.set_bone_pose_rotation(bone,after if solved or (catching and bone_name.begins_with("hand_")) else before.slerp(after,blend).normalized())

	if overhead_set and blend>.45:
		var hold:=smoothstep(.45,.89,blend)
		var guard:=high_guard(actor)
		var travel:=push.slide(Vector3.UP).limit_length(.16)
		var raised:=guard+travel+Vector3.UP*(.045-.045*cushion+.10*maxf(0.,set_extension))
		cradle(actor,raised,hold,false,maxf(cushion,approach(actor,target))*(1.-clampf(set_extension,0.,1.)))
		if set_extension>0. and not push.is_zero_approx():
			var roll:=smoothstep(.12,1.,set_extension)*hold
			var axis:=Vector3.UP.cross(local_push.slide(Vector3.UP)).normalized()
			if not axis.is_zero_approx():
				# Keep both arms constrained together during final joint smoothing.
				var rotation:=axis*(.66*roll)
				if hold==1.: rig.set_meta("release_roll",rotation)
				roll_hands(rig,author,rotation)

static func shape_outer_fingers(author: RefCounted, pose: Array, side: String, ball_center: Vector3) -> void:
	var inside: Vector3 = author.point(pose,"index_01_"+side)
	var outside: Vector3 = author.point(pose,"pinky_01_"+side)
	var spread := (outside-inside).normalized()
	var digits := ["middle","ring","pinky"]
	var spacing := [0.009,0.019,0.030]
	for index in digits.size():
		var first: String = digits[index]+"_01_"+side
		var second: String = digits[index]+"_02_"+side
		var third: String = digits[index]+"_03_"+side
		var joint: Vector3 = author.point(pose,second)
		author.aim_joint(pose,first,second,joint+spread*spacing[index])
		joint = author.point(pose,second)
		var tip: Vector3 = author.point(pose,third)
		var direction := (tip-joint).normalized()
		var curl := (ball_center-tip).slide(direction).normalized()
		author.aim_joint(pose,second,third,tip+curl*0.014)

static func shape_digit(author: RefCounted, pose: Array, digit: String, side: String, tip: Vector3) -> void:
	var first := "%s_01_%s" % [digit,side]
	var second := "%s_02_%s" % [digit,side]
	var third := "%s_03_%s" % [digit,side]
	author.limb(pose,first,second,third,tip,Vector3(0,0,1),1.0,166.0)

static func hand_basis(fingers: Vector3, across: Vector3) -> Basis:
	var axis := fingers.normalized()
	var side := across.slide(axis).normalized()
	return Basis(axis,side,axis.cross(side))
