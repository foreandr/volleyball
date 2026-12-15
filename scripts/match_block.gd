extends RefCounted

const Swing = preload("res://scripts/spike_arm_swing.gd")
const HandPose = preload("res://scripts/hand_setting_pose.gd")
const Net = preload("res://scripts/net_collision.gd")
const Jump = preload("res://scripts/setter_jump.gd")
const TOUCH_SPEED_RETENTION := 0.50
const MAX_CHEST_ABOVE_TAPE := .25

static func spread_block_fingers(pose: Array, rig: Skeleton3D, author: RefCounted, side: String, weight: float) -> void:
	var digits: Array[String] = ["index","middle","ring","pinky"]
	var fan: Array[float] = [0.38,0.09,-0.22,-0.58]
	var wrist: Vector3 = author.point(pose,"hand_"+side)
	var index_base: Vector3 = author.point(pose,"index_01_"+side)
	var pinky_base: Vector3 = author.point(pose,"pinky_01_"+side)
	var forward := (index_base.lerp(pinky_base,0.5)-wrist).normalized()
	var across := (index_base-pinky_base).slide(forward).normalized()
	for index in digits.size():
		var first := digits[index]+"_01_"+side
		var second := digits[index]+"_02_"+side
		var third := digits[index]+"_03_"+side
		var direction := (forward+across*fan[index]).normalized()
		var root: Vector3 = author.point(pose,first)
		var next: Vector3 = author.point(pose,second)
		author.aim_joint(pose,first,second,next.lerp(root+direction*root.distance_to(next),weight))
		var joint: Vector3 = author.point(pose,second)
		var tip: Vector3 = author.point(pose,third)
		author.aim_joint(pose,second,third,tip.lerp(joint+direction*joint.distance_to(tip),weight))
		var bone := rig.find_bone(third)
		pose[bone].basis = pose[bone].basis.slerp(rig.get_bone_rest(bone).basis,weight)
	var thumb := "thumb_01_"+side
	var thumb_joint := "thumb_02_"+side
	var root: Vector3 = author.point(pose,thumb)
	var next: Vector3 = author.point(pose,thumb_joint)
	var direction := (forward*0.52+across*0.85).normalized()
	author.aim_joint(pose,thumb,thumb_joint,next.lerp(root+direction*root.distance_to(next),weight))

static func maximum_block_lift(player: Node3D) -> float:
	var rig:Skeleton3D=player.skeleton
	var chest:=rig.to_global(rig.get_bone_global_rest(rig.find_bone("spine_03")).origin)
	var clearance := float(player.get_meta("block_chest_clearance_m",MAX_CHEST_ABOVE_TAPE))
	return maxf(0., Net.NET_TOP + clearance - chest.y)

static func loaded_height(full_height: float, depth: float) -> float:
	return full_height*lerpf(.60,1.,clampf(depth,0.,1.))

static func lateral_scale(seconds: float) -> float:
	var depth := clampf(seconds/preload("res://scripts/tryout_squat.gd").FULL_LOAD,0.,1.)
	return lerpf(.78,.42,depth)

static func bonus_height(player: Node3D, base_vertical: float) -> float:
	return base_vertical * 0.10 * clampf(player.effective_rating("Blocking") / 100.0, 0.0, 1.0)

const START := 0.16
const CPU_LEAD := .035
const AIR := 0.74
const BODY_RADII := [.18,.09,.13225,.205]
const BODY_PARTS := ["shoulder","neck","head","chest"]
var body_chains := []

static func body_geometry(left: Vector3,right: Vector3,neck: Vector3,head: Vector3,chest:=Vector3.INF) -> Array:
	var up := neck.direction_to(head)
	if not chest.is_finite(): chest=(left+right)*.5-up*.27
	return [[left,neck,head,head+up*.11],[right,neck,chest]]

# The second branch descends from the collar to the upper torso.
static func body_part(side:int,segment:int) -> int:
	return 3 if side==1 and segment==1 else segment

func body_hit(previous: Vector3,current: Vector3,ball_radius: float) -> Dictionary:
	var best := {}
	var nearest := INF
	for side in body_chains.size():
		var chain: Array=body_chains[side]
		for segment in chain.size()-1:
			var pair := Geometry3D.get_closest_points_between_segments(previous,current,chain[segment],chain[segment+1])
			var travel := previous.distance_squared_to(pair[0])
			if travel<nearest and pair[0].distance_to(pair[1])<=ball_radius+BODY_RADII[body_part(side,segment)]:
				nearest=travel
				best={"point":pair[0],"part":BODY_PARTS[body_part(side,segment)],"side":side if segment==0 else -1}
	return best

const ARM_RADII := [.125,.16,.175]
const HEIGHT := 1.16
var actor: Node3D
var age := 0.0
var tempo := 1.0
var upper_body_rate := 1.0
var jump_height := HEIGHT
var landing_recovery := 0.13
var overpass_swing := false
var spike_contact := Vector3.INF
var spike_motion := Vector3.ZERO
var committed_to_hitter := false
var last_ball_aim := Vector3.INF
var net_heading := INF
var swing_load := 0.
var square_block := false
var seal_angle := 0.
var edge_seal := 0.
var late_quick_x := INF
var aggressive_press := false
var track_near_ball := false
var kong_direction := 0.
var close_direction := 0.
var lean_input := 0.
var reach_input := Vector2.ZERO
var lean := 0.
var reach := Vector2.ZERO
var read_shift:=Vector2.ZERO
var high_press:=0.
var soft_read:=0.

# Estimate height at the tape from the visible set, then refine using the hit.
# Keep the same jump and arm lengths. High balls need vertical hands.
func read_height(ball_at:Vector3, motion:Vector3, attacking:bool, delta:float) -> void:
	if overpass_swing: return
	var skill:=clampf(actor.effective_rating("Blocking")/100.,0.,1.)
	var depth:=absf(ball_at.z-Net.NET_Z)
	var peak:float=actor.height_cm*.0123+jump_height*Jump.COURT_VERTICAL_SCALE
	var crossing:=ball_at.y-.23*depth
	if attacking and absf(motion.z)>1.:
		var t:=clampf((Net.NET_Z-ball_at.z)/motion.z,0.,.16)
		crossing=ball_at.y+motion.y*t-5.*t*t
	elif not attacking:
		var eta:=clampf((START+AIR*.36-age)/tempo,0.,.23)
		crossing+=minf(0.,motion.y)*eta-4.905*eta*eta
	var high:=smoothstep(peak-.42,peak-.12,crossing)
	var close:=1.-smoothstep(1.4,2.65,absf(ball_at.x-actor.global_position.x))
	var goal:=high*close*lerpf(.54,1.,skill)
	soft_read=lerpf(soft_read,goal,1.-exp(-delta*lerpf(9.,28.,skill)))


# A small adjustment to the existing wrist targets, after the square press.
# Read only the visible ball and observed flight. Keep partner seams intact.
func read_cpu_hands(ball_at:Vector3, motion:Vector3, delta:float) -> void:
	if overpass_swing or shoulders.size()!=2: return
	var skill:=clampf(actor.effective_rating("Blocking")/100.,0.,1.)
	var lead:=0.
	if absf(motion.z)>1.:
		lead=clampf((Net.NET_Z-ball_at.z)/motion.z,0.,.045*skill)
	var at:=ball_at+motion*lead
	var near:=1.-smoothstep(.65,2.35,absf(ball_at.z-Net.NET_Z))
	near*=smoothstep(Net.NET_TOP-.10,Net.NET_TOP+.28,ball_at.y)
	near*=1.-smoothstep(.85,1.60,absf(at.x-actor.global_position.x))
	# Read the height before contact. Hold that angle through the ball
	# crossing so the arms do not snap downward on a fast drive.
	if square_block and motion.is_zero_approx():
		var high:=smoothstep(Net.NET_TOP+.63,Net.NET_TOP+.86,ball_at.y)
		high_press=lerpf(high_press,high*skill,1.-exp(-18.*delta))
	var limit:=lerpf(.025,.23 if square_block else .14,skill*skill)
	for i in 2:
		var offset:=at.x-shoulders[i].x
		var same_side:=(shoulders[i].x-actor.global_position.x)*(at.x-actor.global_position.x)>=0.
		var goal:=clampf(offset*(.85 if square_block else .55),-limit,limit)*near*(1. if same_side else .35)
		read_shift[i]=lerpf(read_shift[i],goal,1.-exp(-lerpf(7.,24.,skill)*delta))

var court_aim := Vector3.INF
var elbows: Array[Vector3] = []
var shoulders: Array[Vector3] = []
var min_hand_x := -INF
var max_hand_x := INF
var base: Vector3
var previous_hands: Array[Vector3] = []
var hands: Array[Vector3] = []
var wrists: Array[Vector3] = []
var previous_wrists: Array[Vector3] = []

# Cache the current simulated pose before render-only skeleton modifiers.
var displayed_chains := []
var palm_faces: Array[Vector3]=[]

func capture_displayed_chains() -> void:
	var rig: Skeleton3D=actor.skeleton
	displayed_chains=[]
	palm_faces.clear()
	for side in ["l","r"]:
		var chain := []
		for bone in ["upperarm_","lowerarm_","hand_","middle_03_"]:
			chain.append(rig.get_bone_global_pose(rig.find_bone(bone+side)).origin)
		displayed_chains.append(chain)
		var across:=rig.get_bone_global_pose(rig.find_bone("index_01_"+side)).origin-rig.get_bone_global_pose(rig.find_bone("pinky_01_"+side)).origin
		var face:Vector3=(rig.global_basis*(chain[3]-chain[2]).cross(across)).normalized()
		if face.dot(actor.global_basis.z)<0.: face=-face
		palm_faces.append(face)
	displayed_chains.append([rig.get_bone_global_pose(rig.find_bone("neck_01")).origin,rig.get_bone_global_pose(rig.find_bone("Head")).origin,rig.get_bone_global_pose(rig.find_bone("spine_02")).origin])

func use_displayed_geometry() -> void:
	# Sample the current simulated pose, including net retreat. A render callback
	# would reuse stale hands when multiple simulation ticks share one frame.
	capture_displayed_chains()
	var rig: Skeleton3D=actor.skeleton
	if displayed_chains.size()==3 and hands.size()==2:
		for i in 2:
			shoulders[i]=rig.to_global(displayed_chains[i][0])
			elbows[i]=rig.to_global(displayed_chains[i][1])
			wrists[i]=rig.to_global(displayed_chains[i][2])
			hands[i]=rig.to_global(displayed_chains[i][3])
		body_chains=body_geometry(shoulders[0],shoulders[1],rig.to_global(displayed_chains[2][0]),rig.to_global(displayed_chains[2][1]),rig.to_global(displayed_chains[2][2]))

func first_block_touch(start:Vector3,finish:Vector3,ball_radius:float) -> Dictionary:
	var best:Dictionary={}
	for c in hands.size()+body_chains.size():
		var arm:=c<hands.size()
		var side:=c if arm else c-hands.size()
		var chain:Array=[shoulders[c],elbows[c],wrists[c],hands[c]] if arm else body_chains[side]
		for part in chain.size()-1:
			var radius:float=ARM_RADII[part] if arm else BODY_RADII[body_part(side,part)]
			var hit:=first_capsule_touch(start,finish,chain[part],chain[part+1],ball_radius+radius)
			if hit.is_empty() or (not best.is_empty() and hit.fraction>=best.fraction): continue
			best=hit
			best.merge({"arm":arm,"side":side,"segment":part,"part":["upper arm","forearm","hand"][part] if arm else BODY_PARTS[body_part(side,part)]})
			if arm and part==2:
				# Split along the wrist-to-tip axis, retaining a continuous swept collider.
				var hand_axis:Vector3=hands[side]-wrists[side]
				var upper:bool=(hit.point-wrists[side]).dot(hand_axis)>=hand_axis.length_squared()*.5
				best["upper_hand"]=upper
				if upper: best["part"]="fingertips"
	return best

func block_rebound(hit:Dictionary,incoming:Vector3,attack_direction:float,blocking_skill:=50.) -> Dictionary:
	var normal:Vector3=hit.normal
	if normal.is_zero_approx(): normal=-incoming.normalized()
	var travel := incoming.normalized()
	if soft_read>.52 and hit.get("arm",false) and hit.segment==2 and hit.surface.y>Net.NET_TOP and travel.z*attack_direction>0.:
		# Yield on real hand contact. Edge touches retain more of the drive.
		var square:=clampf(-travel.dot(normal),0.,1.)
		var give:=soft_read*clampf(blocking_skill/100.,0.,1.)*square
		var pace:=incoming.length()*lerpf(.42,.24,give)
		var deflected:=incoming.bounce(normal).normalized()
		var carry:=Vector3(lerpf(travel.x,deflected.x,.35),.46+.44*give,attack_direction*.77)
		return {"stuff":false,"velocity":carry.normalized()*pace}
	# A flush drive into a firm, penetrating hand can be roofed even
	# when the first point on the capsule is near the end of the fingers.
	var penetration:float=(Net.NET_Z-hit.get("surface",hit.point).z)*attack_direction
	var firm_press:=penetration>.09 and -travel.dot(normal)>lerpf(.94,.74,clampf(blocking_skill/100.,0.,1.)) and travel.y<-.22
	if hit.get("upper_hand",false) and incoming.dot(Vector3.BACK)*attack_direction>0. and not firm_press:
		var glance:=incoming.bounce(normal)
		var pace:=incoming.length()
		# Roll over the fingers with pace instead of forcing the palm's soft rebound.
		var carry:=Vector3(lerpf(incoming.x,glance.x,.70)*.57,maxf(pace*.29,glance.y*.56),attack_direction*maxf(pace*.22,absf(incoming.z)*.42))
		return {"stuff":false,"velocity":deep_rebound(hit.point,carry.normalized()*pace*.30,attack_direction)}
	var incidence := -travel.dot(normal)
	var skill_seal := smoothstep(50.,100.,blocking_skill)
	var palm_contact:bool=hit.arm and hit.segment==2 and palm_faces.size()==2
	if palm_contact:
		var face:=palm_faces[int(hit.side)]
		if face.dot(normal)>lerpf(.30,.04,edge_seal) and travel.dot(face)<-.18:
			normal=face
			# A square palm can hold its angle against a drive. A fingertip graze still tools it.
			if incidence>.72 and -travel.dot(face)>.28:
				var downcourt := Vector3(0.,-.8,-attack_direction).normalized()
				var seal_normal := (downcourt-travel).normalized()
				normal=normal.slerp(seal_normal,skill_seal*smoothstep(.72,.90,incidence)).normalized()
	var reflection:=incoming.bounce(normal)
	var distal:bool=hit.arm and (hit.segment==2 or hit.segment==1 and hit.surface.distance_to(wrists[hit.side])<.14)
	var net:=preload("res://scripts/net_collision.gd")
	# Preserve the swept contact angle when a trained hand meets the ball flush.
	var seal_incidence := -travel.dot(normal)
	if hit.arm and hit.segment==2:
		seal_incidence=maxf(seal_incidence,incidence*skill_seal)
	var stuff:bool=distal and seal_incidence>lerpf(.55,.45,skill_seal if hit.arm and hit.segment==2 else 0.) and hit.surface.y>net.NET_TOP+.10 and (hit.surface.z-net.NET_Z)*attack_direction<-.04
	var outgoing:=Vector3(reflection.x*.42,maxf(2.5,absf(reflection.y)*.48+1.),reflection.z*.42)
	if stuff:
		var down:=Vector3(reflection.x,-maxf(absf(reflection.y),incoming.length()*.65),-attack_direction*maxf(absf(reflection.z),2.))
		outgoing=down
	elif palm_contact and normal.y<-.2 and reflection.y<0.:
		outgoing=reflection*.42
	return {"stuff":stuff,"velocity":deep_rebound(hit.point,block_exit_velocity(outgoing,incoming,blocking_skill),attack_direction)}

# Preserve lateral deflection and lift while giving a block two metres of court depth.
static func deep_rebound(point:Vector3,velocity:Vector3,fallback_direction:float) -> Vector3:
	const Flight=preload("res://scripts/pass_flight.gd")
	const Net=preload("res://scripts/net_collision.gd")
	var direction:=signf(velocity.z) if absf(velocity.z)>.001 else (-1. if fallback_direction<0. else 1.)
	var offset:=point.z-Net.NET_Z
	var air_time:=maxf(.001,Flight.landing_time(point,velocity))
	var travel:=maxf(2.,2.-offset*direction)
	velocity.z=direction*maxf(absf(velocity.z),travel/air_time)
	if offset*direction<0.:
		var crossing:=-offset/velocity.z
		if point.y+velocity.y*crossing-.5*Flight.GRAVITY*crossing*crossing<Net.NET_TOP+Net.RADIUS:
			# A low touch stays on the near side when its exit would run into the mesh.
			velocity.z=-velocity.z
	return velocity

static func block_exit_velocity(direction: Vector3,incoming: Vector3,blocking_skill:=50.) -> Vector3:
	var retention := TOUCH_SPEED_RETENTION
	if direction.y>0.:
		retention=lerpf(.20,.10,clampf(blocking_skill/100.,0.,1.))
	return direction.normalized()*incoming.length()*retention

static func first_capsule_touch(start: Vector3,finish: Vector3,a: Vector3,b: Vector3,radius: float) -> Dictionary:
	var pair := Geometry3D.get_closest_points_between_segments(start,finish,a,b)
	if pair[0].distance_squared_to(pair[1])>radius*radius: return {}
	var lo := 0.
	var hi := clampf((pair[0]-start).dot(finish-start)/maxf(.00000001,start.distance_squared_to(finish)),0.,1.)
	for j in 10:
		var t := (lo+hi)*.5
		var p := start.lerp(finish,t)
		if p.distance_squared_to(Geometry3D.get_closest_point_to_segment(p,a,b))<=radius*radius: hi=t
		else: lo=t
	var point := start.lerp(finish,hi)
	var surface := Geometry3D.get_closest_point_to_segment(point,a,b)
	return {"fraction":hi,"point":point,"normal":surface.direction_to(point),"surface":surface}

static func manual_push_time(depth:float) -> float:
	return START*(1.-depth) if depth<=.05 else lerpf(START,.20,depth)

var takeoff_pose:Array[Transform3D]=[]
var takeoff_target:Array[Transform3D]=[]
var drive_elapsed:=0.
var drive_duration:=0.

func begin(player: Node3D, held_depth := 0., base_vertical := -1.) -> void:
	if held_depth>.05:
		drive_duration=manual_push_time(held_depth)
		for i in player.skeleton.get_bone_count():
			takeoff_pose.append(player.skeleton.get_bone_pose(i))
	actor = player
	if not overpass_swing:
		jump_height += bonus_height(player, jump_height if base_vertical < 0.0 else base_vertical)
		jump_height = minf(jump_height, maximum_block_lift(player)/Jump.COURT_VERTICAL_SCALE)
	upper_body_rate=1.+.5*clampf(player.effective_rating("Blocking")/100.,0.,1.)
	base = player.position
	swing_load=float(player.get_meta("swing_block_load",0.))
	player.set_meta("swing_block_load",0.)
	actor.play_action("idle",0.0)
	actor.animator.seek(0.0,true)
	for i in takeoff_pose.size():
		var end_pose:Transform3D=actor.skeleton.get_bone_pose(i)
		var bone_name:String=actor.skeleton.get_bone_name(i)
		if bone_name.begins_with("upperarm_") or bone_name.begins_with("lowerarm_") or bone_name.begins_with("hand_"):
			end_pose.basis=takeoff_pose[i].basis
		takeoff_target.append(end_pose)
		actor.skeleton.set_bone_pose(i,takeoff_pose[i])

func read_air_lane(ball_at: Vector3,partners: Array, motion:=Vector3.ZERO) -> void:
	if shoulders.size()!=2 or overpass_swing: return
	var gap := ball_at.x-actor.global_position.x
	if square_block and aggressive_press and absf(motion.z)>1.:
		gap+=motion.x*clampf((Net.NET_Z-ball_at.z)/motion.z,0.,.055)
	min_hand_x=-INF
	max_hand_x=INF
	for partner in partners:
		if partner==actor or not partner.visible: continue
		var offset: Vector3=partner.global_position-actor.global_position
		if absf(offset.z)>.8 or absf(offset.x)>1.35: continue
		var seam: float=actor.global_position.x+offset.x*.5
		if offset.x<0.: min_hand_x=maxf(min_hand_x,seam+.06)
		else: max_hand_x=minf(max_hand_x,seam-.06)
	var open := not is_finite(min_hand_x) if gap<0. else not is_finite(max_hand_x)
	var amount := smoothstep(.20,.78,absf(gap)) if open else 0.
	if square_block:
		# Read the exposed edge near contact. Ignore the path of a long set
		# across the court and never reach through a neighboring blocker.
		var skill:=clampf(actor.effective_rating("Blocking")*.01,0.,1.)
		var depth:=absf(ball_at.z-Net.NET_Z)
		var ready:=smoothstep(START-.08,START+.14,age)*smoothstep(Net.NET_TOP-.10,Net.NET_TOP+.18,ball_at.y)
		var outside:=smoothstep(lerpf(.58,.38,skill),.84,absf(gap))
		var reachable:=(1.-smoothstep(1.25,1.78,absf(gap)))*(1.-smoothstep(1.2,2.45,depth))
		amount=outside*reachable*ready if open and aggressive_press else 0.
	var left := (shoulders[0].x-shoulders[1].x)*gap>0.
	reach_input=Vector2(amount,0.) if left else Vector2(0.,amount)
	lean_input=signf(gap)*.72*amount if square_block else (clampf(gap,-.65,.65) if open else 0.)

var block_gaze:Node

func follow_ball(point:Vector3,delta:float) -> void:
	if overpass_swing: return
	if not is_instance_valid(block_gaze):
		block_gaze=actor.skeleton.get_node_or_null("BallGaze")
		if not block_gaze:
			block_gaze=preload("res://scripts/ball_gaze.gd").new()
			block_gaze.name="BallGaze"
			actor.skeleton.add_child(block_gaze)
	block_gaze.follow_block(actor.skeleton,point,delta)

# Keep the jump clock shared with the wall, but use the attacker's normal arm path.
func pose_overpass(pose: Array, author: RefCounted, rig: Skeleton3D) -> void:
	var apex := START+AIR*.5
	var weight := smoothstep(0.,.19,age)*(1.-smoothstep(.78,START+AIR,age))
	var draw := smoothstep(.09,.31,age)
	var extension := smoothstep(.325,apex-.012,age)
	var follow := smoothstep(apex,.825,age)
	var twist := (-.48*draw*(1.-extension)+.23*extension)*weight
	author.rotate_world(pose,"spine_02",Vector3.UP,twist)
	var target := rig.to_local(spike_contact)
	var direction := actor.global_basis.z if spike_motion.is_zero_approx() else spike_motion
	var axis := (rig.global_basis.inverse()*direction).normalized()
	Swing.apply(pose,author,target,weight,extension,follow,draw,1.,1.,
		Swing.DEFAULT_ELBOW_CLEARANCE,0.,INF,axis,0.,.10,true,true,false,
		smoothstep(.01,.25,follow),twist,true)
	Swing.apply_guide_arm(pose,author,target-author.point(pose,"upperarm_l"),
		Vector3(.8,.1,-.2),smoothstep(.26,.51,age),weight)
	rig.set_meta("spike_arm_frame",Engine.get_process_frames())

func step(delta: float, world_ball: Vector3, incoming_motion := Vector3.ZERO, gaze_point:=Vector3.INF) -> bool:
	if not gaze_point.is_finite(): gaze_point=world_ball
	if is_finite(net_heading): actor.rotation.y=rotate_toward(actor.rotation.y,net_heading,delta*9.)
	if drive_elapsed<drive_duration:
		drive_elapsed=minf(drive_duration,drive_elapsed+delta*tempo)
		var blend:=smoothstep(0.,drive_duration,drive_elapsed)
		var skeleton:Skeleton3D=actor.skeleton
		var drive_pose:Array[Transform3D]=[]
		for i in takeoff_pose.size():
			drive_pose.append(takeoff_pose[i].interpolate_with(takeoff_target[i],blend))
		var drive_author:RefCounted=actor.get_pose_author()
		for side in ["l","r"]:
			var hip:String="thigh_"+side
			var knee:String="calf_"+side
			var foot:String="foot_"+side
			var id:=skeleton.find_bone(foot)
			var planted:Transform3D=drive_author.world_pose(takeoff_pose,id)
			var push_end:Transform3D=drive_author.world_pose(takeoff_target,id)
			var ankle:=planted.interpolate_with(push_end,blend)
			var pole:Vector3=drive_author.point(drive_pose,knee)-drive_author.point(drive_pose,hip)
			drive_author.limb(drive_pose,hip,knee,foot,ankle.origin,pole)
			drive_author.set_world_basis(drive_pose,foot,ankle.basis)
		for i in drive_pose.size(): skeleton.set_bone_pose(i,drive_pose[i])
		follow_ball(gaze_point,delta)
		if drive_elapsed>=drive_duration: age=START
		return true
	age += delta*tempo
	var phase := clampf((age-START)/AIR,0.0,1.0)
	var lift := 4.0*jump_height*preload("res://scripts/setter_jump.gd").COURT_VERTICAL_SCALE*phase*(1.0-phase)
	var load := sin(PI*clampf(age/START,0.0,1.0))
	var since_landing := age-START-AIR
	var absorb := smoothstep(0.0,0.055,since_landing)*(1.0-smoothstep(0.055,0.145,since_landing))
	var load_depth := .20 if overpass_swing else .30
	var squat := load_depth*load*load+.14*absorb
	actor.position = base+Vector3.UP*(lift-squat)
	actor.animator.seek(0.0,true)
	var rig: Skeleton3D = actor.skeleton
	var author: RefCounted = actor.get_pose_author()
	var pose: Array = []
	for bone in rig.get_bone_count(): pose.append(rig.get_bone_pose(bone))
	var lower_start := 0.71 if overpass_swing else 0.79
	var lower_end := 0.97 if overpass_swing else 1.02
	var weight := smoothstep(0.04,START+(0.30-START)/upper_body_rate,age)*(1.0-smoothstep(lower_start,lower_end,age))
	var aim := rig.to_local(world_ball)
	var scale_: float = rig.global_basis.y.length()
	if squat > 0.00001:
		var drop := rig.global_basis.inverse()*(Vector3.UP*squat)
		for side in ["l","r"]:
			var thigh: String = "thigh_"+side
			var knee: String = "calf_"+side
			var foot: String = "foot_"+side
			var ankle: Transform3D = author.world_pose(pose,rig.find_bone(foot))
			var across: Vector3 = (author.feet["l"].origin-author.feet["r"].origin).slide(Vector3.UP).normalized()
			var bend := Vector3.BACK.slide(across)+across*(.95 if side=="l" else -.95)
			author.limb(pose,thigh,knee,foot,ankle.origin+drop,bend)
			author.set_world_basis(pose,foot,ankle.basis)
	if court_aim.is_finite() and phase>0. and phase<1.:
		var pike_weight := (1.-smoothstep(.52,.85,phase))*smoothstep(.30,.80,lift)
		var pike := smoothstep(.19,.50,phase)*pike_weight
		var torso_pike := smoothstep(.19,.19+.31/upper_body_rate,phase)*pike_weight
		var forward := actor.global_basis.z.normalized()
		actor.position-=forward*.19*pike
		author.rotate_world(pose,"spine_01",Vector3.RIGHT,.24*torso_pike)
		author.rotate_world(pose,"spine_02",Vector3.RIGHT,.13*torso_pike)
		for side in ["l","r"]:
			var thigh: String="thigh_"+side
			var calf: String="calf_"+side
			var foot: String="foot_"+side
			var hip: Vector3=author.point(pose,thigh)
			var leg_length := rig.to_global(hip).distance_to(rig.to_global(author.point(pose,calf)))+rig.to_global(author.point(pose,calf)).distance_to(rig.to_global(author.point(pose,foot)))
			var clearance := maxf(0.,rig.to_global(hip).z-preload("res://scripts/net_collision.gd").NET_Z-.19)
			var angle := minf(deg_to_rad(47.),asin(clampf(clearance/maxf(.01,leg_length),0.,1.)))
			var direction := Vector3(.10 if side=="l" else -.10,-cos(angle),sin(angle)).normalized()
			var leg: Vector3=(author.point(pose,calf)-hip).normalized()
			author.aim_joint(pose,thigh,calf,hip+leg.slerp(direction,pike))
			var knee: Vector3=author.point(pose,calf)
			var shin: Vector3=(author.point(pose,foot)-knee).normalized()
			author.aim_joint(pose,calf,foot,knee+shin.slerp(direction,pike*.96))
	var apex_press:=smoothstep(.24,.24+.24/upper_body_rate,phase)*(1.-smoothstep(.59,.88,phase))
	var high_hands:=soft_read*smoothstep(.04,.31,phase)*(1.-smoothstep(.66,.90,phase))
	apex_press*=1.-high_hands
	if not court_aim.is_finite() and not overpass_swing:
		author.rotate_world(pose,"spine_01",Vector3.RIGHT,.19*apex_press)
		author.rotate_world(pose,"spine_02",Vector3.RIGHT,.13*apex_press)
	var air_weight := smoothstep(0.,.12,phase)*(1.-smoothstep(.82,1.,phase))
	var seal:=seal_angle*apex_press
	var inward:=actor.global_basis.z.normalized().rotated(Vector3.UP,seal)
	if absf(seal)>.001:
		var up_axis:Vector3=(rig.global_basis.inverse()*Vector3.UP).normalized()*signf(rig.global_basis.determinant())
		author.rotate_world(pose,"spine_02",up_axis,seal*.34)
		author.rotate_world(pose,"spine_03",up_axis,seal*.22)
	lean=lerpf(lean,lean_input,1.-exp(-14.*delta*(upper_body_rate if phase>0. and phase<1. else 1.)))
	reach=reach.lerp(reach_input,1.-exp(-16.*delta*(upper_body_rate if phase>0. and phase<1. else 1.)))
	if absf(lean)*air_weight>.0001:
		var axis_local := (rig.global_basis.inverse()*Vector3.BACK).normalized()
		# A mirrored rig reverses the handedness of rotation axes.
		if square_block and aggressive_press and rig.global_basis.determinant()<0.: axis_local=-axis_local
		author.rotate_world(pose,"spine_01",axis_local,-lean*.20*air_weight)
		author.rotate_world(pose,"spine_02",axis_local,-lean*.15*air_weight)
	if close_direction!=0. and air_weight>0.:
		var yaw_axis := (rig.global_basis.inverse()*Vector3.UP).normalized()
		author.rotate_world(pose,"spine_02",yaw_axis,-close_direction*.14*air_weight)
	previous_hands = hands.duplicate()
	previous_wrists = wrists.duplicate()
	hands.clear()
	elbows.clear()
	shoulders.clear()
	wrists.clear()
	if overpass_swing:
		pose_overpass(pose,author,rig)
	for side in ["l","r"]:
		if overpass_swing: break
		var arm: String = "upperarm_"+side
		var shoulder: Vector3 = author.point(pose,arm)
		var outward := 1.0 if side == "l" else -1.0
		var press := smoothstep(0.32,0.70,lift) if aggressive_press else smoothstep(0.45,0.95,lift)
		if not overpass_swing:
			press=apex_press*smoothstep(Net.NET_TOP+.06,Net.NET_TOP+.34,rig.to_global(shoulder).y+.58)
		var below_tape := 1.0-smoothstep(2.50,2.80,rig.to_global(shoulder).y+0.62)
		var depth := lerpf(lerpf(0.20,0.55,press),0.17,below_tape)
		var forward_press := press*(1.-below_tape) if not overpass_swing else 0.
		depth+=(.21+.055*smoothstep(50.,100.,actor.effective_rating("Blocking")))*forward_press
		var lateral_limit := 0.24 if aggressive_press else 0.18
		var target := shoulder+Vector3(clampf(aim.x-shoulder.x,-lateral_limit,lateral_limit)-outward*0.06,0.62-.09*forward_press,depth)/scale_
		if square_block: target.x=shoulder.x
		var spread := (reach.x if side=="l" else reach.y)*air_weight
		var opposite := (reach.y if side=="l" else reach.x)*air_weight
		var shoulder_offset := rig.to_global(shoulder).x-rig.to_global(author.point(pose,"spine_03")).x
		var inside_arm := is_finite(min_hand_x) if shoulder_offset<0. else is_finite(max_hand_x)
		if inside_arm: spread=0.
		var direct := 0.
		if track_near_ball and not overpass_swing:
			var distance := rig.to_global(shoulder).distance_to(world_ball)
			direct=air_weight*(1.-smoothstep(.68,1.05,distance))*smoothstep(2.43,2.60,world_ball.y)
			spread*=1.-direct
			opposite*=1.-direct
		var balance := opposite*(1.-spread) if not inside_arm or kong_direction!=0. else 0.
		var spine: Vector3=author.point(pose,"spine_03")
		var side_sign := signf(shoulder.x-spine.x)
		var diagonal := Vector3(side_sign*.88,.36,.37)
		var counterweight := Vector3(side_sign*.48,-.47,.12)
		target=target.lerp(shoulder+counterweight/scale_,balance)
		target=target.lerp(shoulder+diagonal/scale_,spread)
		if is_finite(min_hand_x) or is_finite(max_hand_x):
			var world_target := rig.to_global(target)
			var forward := actor.global_basis.z.normalized()
			if court_aim.is_finite(): world_target.x+=clampf(court_aim.x-world_target.x,-1.,1.)*.09*press
			world_target+=forward*.18*press*(1.-below_tape)
			world_target.x=clampf(move_toward(world_target.x,world_ball.x,.12*press*(1.-maxf(spread,balance))),min_hand_x,max_hand_x)
			target=rig.to_local(world_target)
		if direct>0.:
			var hand_goal := world_ball+world_ball.direction_to(rig.to_global(shoulder))*.09
			hand_goal.x=clampf(hand_goal.x+shoulder_offset*.24,min_hand_x,max_hand_x)
			target=target.lerp(rig.to_local(hand_goal),direct)
		if square_block and not overpass_swing:
			# Each hand stays in its own shoulder lane. Reach vertically, then press at apex.
			var elbow_at:Vector3=author.point(pose,"lowerarm_"+side)
			var arm_length:=shoulder.distance_to(elbow_at)+elbow_at.distance_to(author.point(pose,"hand_"+side))
			var vertical:Vector3=(rig.global_basis.inverse()*Vector3.UP).normalized()
			var ahead:Vector3=(rig.global_basis.inverse()*inward).normalized()
			var angle:=deg_to_rad(lerpf(8.,65.-29.*high_press,press))
			var direction:=vertical*cos(angle)+ahead*sin(angle)
			if is_finite(late_quick_x):
				var gap:=late_quick_x-actor.global_position.x
				if signf(shoulder_offset)==signf(gap):
					var sideways:Vector3=(rig.global_basis.inverse()*Vector3.RIGHT).normalized()
					direction+=sideways*clampf(gap,-1.,1.)*.80
				else:
					arm_length*=.76
			var upright:=shoulder+direction.normalized()*arm_length*.99
			# Blend the existing one-arm reach and counterweight through
			# the square press instead of overriding both wrist targets.
			target=target.lerp(upright,air_weight*(1.-maxf(spread,balance)))
		if not read_shift.is_zero_approx() and air_weight>0.:
			var wrist_goal:=rig.to_global(target)
			var shift:=read_shift[0 if side=="l" else 1]*air_weight
			var adjusted:=clampf(wrist_goal.x+shift,min_hand_x,max_hand_x)
			if (adjusted-wrist_goal.x)*shift>0.:
				wrist_goal.x=move_toward(wrist_goal.x,adjusted,absf(shift))
				target=rig.to_local(wrist_goal)
		if high_hands>.001:
			var raised:=rig.to_global(shoulder)+Vector3.UP*.64+actor.global_basis.z.normalized()*.15
			raised.x=clampf(rig.to_global(target).x,min_hand_x,max_hand_x)
			target=target.lerp(rig.to_local(raised),high_hands)
		var pole := Vector3(outward*0.38,-0.55,0.30)
		if swing_load>.01 and not overpass_swing:
			var sweep := swing_load*(1.-smoothstep(.04,.28,age))
			target=target.lerp(shoulder+Vector3(outward*.13,-.38,-.32)/scale_,sweep)
			weight=maxf(weight,sweep)
		var extension := 174.
		var wrist_clearance := rig.to_global(target).y-Net.NET_TOP
		var press_weight := press*smoothstep(.02,.20,wrist_clearance)*(1.-balance) if not overpass_swing else 0.
		if not overpass_swing:
			var reach_weight:=smoothstep(.015,.17,phase)*(1.-smoothstep(.72,.94,phase))
			extension=lerpf(137.,177.,maxf(reach_weight,press_weight))
			weight=maxf(weight,reach_weight)
			extension=lerpf(extension,178.,spread*smoothstep(.0,.14,wrist_clearance))
			var elbow:Vector3=author.point(pose,"lowerarm_"+side)
			var length:=shoulder.distance_to(elbow)+elbow.distance_to(author.point(pose,"hand_"+side))
			target=target.lerp(shoulder+shoulder.direction_to(target)*length,maxf(reach_weight*(1.-balance),press_weight))
		author.limb(pose,arm,"lowerarm_"+side,"hand_"+side,target,pole,weight,extension)
		if spread>.001:
			var elbow: Vector3=author.point(pose,"lowerarm_"+side)
			var wrist_at: Vector3=author.point(pose,"hand_"+side)
			var upper_axis := shoulder.direction_to(target)
			var straight := shoulder+upper_axis*(shoulder.distance_to(elbow)+elbow.distance_to(wrist_at))
			var straight_world := rig.to_global(straight)
			var seam_room := minf(straight_world.x-min_hand_x,max_hand_x-straight_world.x)
			var clearance := minf(rig.to_global(elbow).y,straight_world.y)-preload("res://scripts/net_collision.gd").NET_TOP
			var own_side := minf(rig.to_global(elbow).z,straight_world.z)-preload("res://scripts/net_collision.gd").NET_Z
			var clear_path := maxf(smoothstep(.0,.10,clearance),smoothstep(.04,.10,own_side))
			var straighten := spread*clear_path*smoothstep(.0,.08,seam_room)
			author.aim_joint(pose,arm,"lowerarm_"+side,elbow.lerp(shoulder+upper_axis*shoulder.distance_to(elbow),straighten))
			elbow=author.point(pose,"lowerarm_"+side)
			wrist_at=author.point(pose,"hand_"+side)
			author.aim_joint(pose,"lowerarm_"+side,"hand_"+side,wrist_at.lerp(elbow+upper_axis*elbow.distance_to(wrist_at),.98*straighten))
		for digit in ["thumb","index","middle","ring","pinky"]:
			for segment in ["01","02","03"]:
				var bone := rig.find_bone("%s_%s_%s" % [digit,segment,side])
				pose[bone].basis = pose[bone].basis.slerp(rig.get_bone_rest(bone).basis,weight)
		var hand_name: String = "hand_"+side
		var wrist: Transform3D = author.world_pose(pose,rig.find_bone(hand_name))
		var finger_direction: Vector3 = author.point(pose,"middle_01_"+side)-wrist.origin
		var across: Vector3 = author.point(pose,"index_01_"+side)-author.point(pose,"pinky_01_"+side)
		var palm_normal := Vector3(clampf(aim.x-wrist.origin.x,-0.18,0.18),-0.45,1.0).normalized()
		if court_aim.is_finite():
			var incoming := world_ball.direction_to(rig.to_global(wrist.origin))
			var outgoing := rig.to_global(wrist.origin).direction_to(court_aim)
			var normal := (outgoing-incoming).normalized()
			if normal.length_squared()>.5: palm_normal=(rig.global_basis.inverse()*normal).normalized()
		var up := Vector3.UP.slide(palm_normal).normalized()
		if spread>.001:
			var forearm: Vector3=wrist.origin-author.point(pose,"lowerarm_"+side)
			var fingertips := forearm.slide(palm_normal)
			if fingertips.length_squared()>.0001: up=up.slerp(fingertips.normalized(),spread).normalized()
		var pitch_weight:=press_weight*(1.-.35*spread)
		if pitch_weight>0.:
			var forward_local:Vector3=(rig.global_basis.inverse()*inward).normalized()
			var over_tape:Vector3=(forward_local+Vector3.DOWN*.12).normalized()
			up=up.slerp(over_tape,pitch_weight).normalized()
			palm_normal=palm_normal.slerp((Vector3.DOWN-forward_local*.12).normalized(),pitch_weight).normalized()
		var edge_weight := smoothstep(0.,.4,edge_seal)*air_weight*smoothstep(-.10,.06,wrist_clearance)
		var trained_press := smoothstep(50.,100.,actor.effective_rating("Blocking"))*press_weight
		var seal_weight := maxf(maxf(pitch_weight*.82,edge_weight),trained_press)
		if seal_weight>.001 and (absf(seal)>.001 or edge_weight>0. or trained_press>.001):
			var incoming:=incoming_motion.normalized() if not incoming_motion.is_zero_approx() else world_ball.direction_to(rig.to_global(wrist.origin))
			# The palm bisects the incoming trajectory and the desired in-court rebound.
			if incoming.dot(actor.global_basis.z.normalized())<-.15:
				var normal:=((inward+Vector3.DOWN*.8).normalized()-incoming).normalized()
				palm_normal=palm_normal.slerp((rig.global_basis.inverse()*normal).normalized(),seal_weight).normalized()
				up=up.slide(palm_normal).normalized()
		if high_hands>.001:
			var yielding:Vector3=(rig.global_basis.inverse()*(inward+Vector3.UP*.32)).normalized()
			palm_normal=palm_normal.slerp(yielding,high_hands).normalized()
			up=(rig.global_basis.inverse()*Vector3.UP).slide(palm_normal).normalized()
		var edge := up.cross(palm_normal)*-outward
		var palm := HandPose.hand_basis(up,edge)*HandPose.hand_basis(finger_direction,across).inverse()*wrist.basis
		author.set_world_basis(pose,hand_name,wrist.basis.orthonormalized().slerp(palm.orthonormalized(),weight))
		if drive_duration>0. and phase<.18:
			var lift_blend:=smoothstep(0.,.18,phase)
			for joint:String in [arm,"lowerarm_"+side,hand_name]:
				var index:=rig.find_bone(joint)
				pose[index]=takeoff_target[index].interpolate_with(pose[index],lift_blend)
		if air_weight>.001: spread_block_fingers(pose,rig,author,side,weight*air_weight)
	for side in ["l","r"]:
		var shoulder: Vector3 = author.point(pose,"upperarm_"+side)
		var hand: Vector3 = author.point(pose,"hand_"+side)
		var tip: Vector3 = author.point(pose,"middle_03_"+side)
		shoulders.append(rig.to_global(shoulder))
		elbows.append(rig.to_global(author.point(pose,"lowerarm_"+side)))
		hands.append(rig.to_global(tip))
		wrists.append(rig.to_global(hand))
	body_chains=body_geometry(shoulders[0],shoulders[1],rig.to_global(author.point(pose,"neck_01")),rig.to_global(author.point(pose,"Head")),rig.to_global(author.point(pose,"spine_02")))
	if previous_hands.is_empty():
		previous_hands = hands.duplicate()
		previous_wrists = wrists.duplicate()
	for bone in rig.get_bone_count():
		rig.set_bone_pose_rotation(bone,pose[bone].basis.orthonormalized().get_rotation_quaternion())
	if court_aim.is_finite() or not overpass_swing:
		var own_side:=1. if actor.global_position.z>=Net.NET_Z else -1.
		var retreat := Net.pose_retreat(actor,own_side)
		if retreat>0.:
			var shift:=retreat*own_side
			actor.global_position.z+=shift
			for points in [shoulders,elbows,wrists,hands]:
				for i in points.size(): points[i].z+=shift
			for chain in body_chains:
				for i in chain.size(): chain[i].z+=shift
	if age < START+AIR+0.02+landing_recovery:
		follow_ball(gaze_point,delta)
		use_displayed_geometry()
		return true
	actor.position = base
	actor.animator.seek(0.0,true)
	return false
