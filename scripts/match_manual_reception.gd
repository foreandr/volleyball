extends Node3D

const Map=preload("res://scripts/mapped_reception.gd")
const Contact=preload("res://scripts/gym_physics.gd")
const Accuracy=preload("res://scripts/reception_accuracy.gd")
const CPU_DIVE_WINDUP := .22
var mapper:=Map.new()
var anchor:=Node3D.new()
var boxes:Array[Dictionary]
var motion:={}
var closest_receive_gap:=INF
var miss_offset:=INF
var miss_grade:=""
var held:=false
var released:=INF
var grade:={}
var contact_at:=INF
var axis:=Vector3.FORWARD
var speed:=1.
var next_check:=0.
var prepare_weight:=0.
var steering:=Vector3.ZERO
var mapped_shift:=Vector3.ZERO
var dive_goal:=Vector3.INF
var dive_start:=Vector3.ZERO
var cpu_dive_started:=INF
var landing_actor:Node3D
var fall_speed:=0.

func _ready() -> void:
	add_child(mapper)
	add_child(anchor)
	mapper.pose_origin=anchor
	mapper.defenders.append(anchor)
	mapper.clips=JSON.parse_string(FileAccess.get_file_as_string("res://assets/reception_studio.json"))
	boxes=mapper.assigned_boxes()

func owns_pose(actor: Node3D) -> bool:
	return not motion.is_empty() and mapper.player==actor

func stop_pose(keep_reflection:=false, play_idle:=true) -> void:
	if not motion.is_empty():
		var actor:Node3D=mapper.player
		var facing:=actor.global_basis.z
		if not keep_reflection:
			actor.global_basis=Basis(Vector3.UP,atan2(facing.x,facing.z))*Basis.from_scale(mapper.athlete_scale)
		if actor.position.y>.05:
			landing_actor=actor
			fall_speed=0.
		else: actor.position.y=.04
		for modifier in actor.skeleton.get_children():
			if modifier.has_method("resume_from_current_pose"): modifier.resume_from_current_pose()
			if modifier is SkeletonModifier3D: modifier.active=true
		if play_idle: actor.play_action("idle",.16)
		mapper.player=null
	motion={}
	grade={}
	released=INF
	next_check=0.
	cpu_dive_started=INF
	dive_goal=Vector3.INF

func land(dt:float) -> void:
	if not is_instance_valid(landing_actor): return
	fall_speed+=9.81*dt
	landing_actor.position.y=maxf(.04,landing_actor.position.y-fall_speed*dt)
	if landing_actor.position.y<=.04: landing_actor=null

func button(down:bool,g) -> void:
	if down and not held:
		released=INF
		grade={}
		next_check=0.
	elif not down and held and g.phase==g.Phase.LIVE:
		released=g.elapsed
		if not motion.is_empty():
			grade=meter(g,g.path_point(released))
			miss_offset=grade.offset
			miss_grade=grade.grade
	held=down

func eligible(g) -> bool:
	var warmup_toss: bool=g.warmup_control and g.warmup_receiver==0 and g.flight_kind=="free"
	return g.phase==g.Phase.LIVE and not g.setter_skips_serve_receive(0) and g.receiving_team==0 and (g.last_player!=0 or g.last_was_block) and (warmup_toss or g.flight_kind=="serve" or g.defensive_ball()) and not g.blocks.has(0)

func meter(g,point:Vector3) -> Dictionary:
	if not grade.is_empty(): return grade
	var face:=Contact.joint(g.human,"Head").dot(axis)-.09
	return Map.release_grade(point.dot(axis),face,mapper.set_intercept.dot(axis),speed,mapper.segment_touch(motion,point-axis*.001,point),mapper.player.effective_rating(("Hand" if motion.get("kind","")=="overhead" else "Forearm")+(" defense" if g.defensive_ball() else " reception")))

func plan(g,previous:float,index:=0) -> void:
	var actor:Node3D=g.players[index]
	var home:=actor.global_position
	home.y=.04
	var source:Vector3=g.players[g.last_player].global_position
	if g.warmup_control and g.flight_kind=="free": source=g.origin
	if g.last_player==index: source=g.path_point(previous)
	if not g.is_human(index) or g.defensive_ball():
		# Map digs in the runner's current stance, including a chase away from the net.
		source=home+actor.global_basis.z.slide(Vector3.UP).normalized()
	var yaw:=atan2(source.x-home.x,source.z-home.z)
	# A steep drive can enter the high front cell well before reaching the defender.
	# Choose the arm platform if it will be below the chest at normal reach.
	var low_drive:=false
	if g.defensive_ball():
		var chest_time:float=g.arrival(1.38)
		if chest_time>previous and chest_time<g.flight_end():
			var crossing:Vector3=(g.path_point(chest_time)-home).rotated(Vector3.UP,-yaw)
			low_drive=crossing.z>.58 and absf(crossing.x)<1.65
	var finish:=minf(g.flight_end(),previous+.40)
	var p:Vector3=g.path_point(previous)
	var t:=previous
	while t<finish:
		var end:=minf(finish,t+.04)
		var q:Vector3=g.path_point(end)
		var a:=(p-home).rotated(Vector3.UP,-yaw)
		var b:=(q-home).rotated(Vector3.UP,-yaw)
		if AABB(mapper.MAP_ORIGIN,mapper.CELL_SIZE*3.).intersects_segment(a,b)!=null:
			var first:=INF
			var best:={}
			for box in boxes:
				var span:=mapper.zone_interval(a,b,box.bounds)
				if span.y>span.x and span.x<first:
					if low_drive and mapper.clips[int(box.id)-1].kind=="overhead": continue
					first=span.x
					best=box
			if not best.is_empty():
				contact_at=lerpf(t,end,first)
				var velocity:Vector3=(q-p)/maxf(.001,end-t)
				speed=maxf(.1,velocity.slide(Vector3.UP).length())
				axis=velocity.slide(Vector3.UP).normalized()
				if mapper.early_platform(best.cell): contact_at=maxf(previous,contact_at-.55/speed)
				var cpu_dive: bool = not g.is_human(index) and mapper.clips[int(best.id)-1].kind in ["dive","wide_dive","pancake"]
				if cpu_dive and contact_at-previous>CPU_DIVE_WINDUP: return
				mapper.set_intercept=g.path_point(contact_at)
				mapper.incoming_lead_seconds=contact_at-previous
				mapper.feed_kmh=velocity.length()*3.6
				mapper.pass_goal=g.frames[g.team(index)].to_global(g.SETTER_BASE)
				if g.six_on_six():
					if g.flight_kind in ["spike","dump"] or (g.defensive_ball() and g.lineup_role(index)==0):
						mapper.pass_goal=g.frames[g.team(index)].to_global(g.dig_target(index))
					else:
						mapper.pass_goal=g.players[g.choose_setter(g.team(index),index)].global_position
				mapper.pass_rise=3.4 if g.defensive_ball() else 3.05
				landing_actor=null
				motion=mapper.begin_mapped_motion(anchor,actor,home,source,best,.12 if g.defensive_ball() else 0.)
				var alignment_end: float = minf(g.flight_end(),previous+CPU_DIVE_WINDUP) if cpu_dive else g.flight_end()
				contact_at=mapper.align_contact(motion,g.path_point,contact_at,previous,alignment_end)
				mapper.incoming_lead_seconds=contact_at-previous
				if cpu_dive:
					cpu_dive_started=previous
					mapper.entry_frame=5.
				else:
					mapper.entry_frame=clampf(motion.contact-mapper.incoming_lead_seconds*60.,minf(6.,motion.contact),motion.contact)
				mapper.entry_duration=clampf(motion.contact-mapper.entry_frame,3.,12.)
				if g.defensive_ball() and motion.kind not in ["dive","wide_dive","pancake"]:
					mapper.intercept_shift=mapper.intercept_shift.limit_length(.55 if motion.kind!="overhead" else .16)
				mapped_shift=mapper.intercept_shift
				steering=Vector3.ZERO
				return
		p=q
		t=end

static func cpu_dig_frame(contact_frame: float, now: float, contact: float, dive_started: float) -> float:
	if is_finite(dive_started) and now<contact:
		return lerpf(5.,contact_frame,clampf(Map.Dive.LUNGE_RATE*inverse_lerp(dive_started,contact,now),0.,1.))
	return contact_frame+(now-contact)*60.

# CPU first contacts use the same authored cells, playback and swept limb shapes.
func chase_low_drive(g,index:int,previous:float) -> bool:
	if g.flight_kind not in ["spike","dump","block"]: return false
	var actor:Node3D=g.players[index]
	var at:float=g.arrival(0.4)
	var left:float=at-previous
	if left<.075 or at>=g.flight_end() or g.frames[g.team(index)].to_local(g.path_point(at)).z>g.Net.NET_Z: return false
	var target:Vector3=g.path_point(at)
	var delta:Vector3=(target-actor.global_position).slide(Vector3.UP)
	var gap:=delta.length()
	var heading:=delta.normalized()
	if gap<1.25 or heading.dot(actor.global_basis.z)<.20: return false
	if g.is_human(index) and (gap>1.65+g.FIRST_TOUCH_SPEED_LIMIT*left or heading.dot(actor.global_basis.z)<.52): return false
	var upright:Vector3=g.path_point(g.arrival(.94))
	if (upright-actor.global_position).slide(Vector3.UP).length()<1.13: return false
	# Keep running on short reads. Long reaches need time to carry momentum into the fall.
	var windup:=lerpf(CPU_DIVE_WINDUP,.37,smoothstep(1.85,3.12,gap))
	if left>windup or gap>3.7:
		if g.is_human(index): return false
		var facing:Vector3=g.frames[g.team(index)].global_basis.inverse()*heading
		g.move_cpu(index,target,g.elapsed-previous,g.FIRST_TOUCH_SPEED_LIMIT,facing,true,true,g.GymPaths.TURN_RATE,true)
		return true
	# A low ball outside the standing cells needs the authored two-arm dive.
	var home:=actor.global_position
	home.y=.04
	contact_at=at
	mapper.set_intercept=target
	mapper.incoming_lead_seconds=left
	mapper.feed_kmh=target.distance_to(g.path_point(at-.02))/.02*3.6
	mapper.pass_goal=g.frames[g.team(index)].to_global(g.dig_target(index))
	mapper.pass_rise=3.4
	landing_actor=null
	var box:={"cell":Vector3i(1,0,2),"part":0,"id":11}
	motion=mapper.begin_mapped_motion(anchor,actor,home,home+heading,box,.0)
	var incoming:Vector3=target-g.path_point(maxf(0.,at-.02))
	axis=incoming.slide(Vector3.UP).normalized()
	speed=maxf(.1,incoming.slide(Vector3.UP).length()/.02)
	cpu_dive_started=previous
	# Solve the root endpoint once against the authored platform. The ball can
	# still miss, since normal movement caps and swept contact checks apply.
	dive_start=home
	mapper.sample_receiver(motion,motion.contact,true,mapper.legs)
	dive_goal=actor.global_position+(target-mapper.platform_center(motion)).slide(Vector3.UP)
	actor.global_position=home
	mapper.entry_frame=5.
	mapper.entry_duration=10.
	mapped_shift=mapper.intercept_shift
	steering=Vector3.ZERO
	return true

# Both control paths fit the same authored reach, then sweep the actual limbs.
func fit_defensive_reach(g,actor:Node3D,before:Vector3,dt:float,offset:float,incoming:Vector3) -> void:
	var stride:=(actor.global_position-before).slide(Vector3.UP)
	var limit:=2.4
	if motion.kind in ["dive","wide_dive","pancake"]:
		limit=g.FIRST_TOUCH_SPEED_LIMIT*(Map.Dive.LUNGE_RATE if offset<0. else 1.)
		if dive_goal.is_finite() and motion.kind=="dive":
			var t:=clampf(inverse_lerp(cpu_dive_started,contact_at,g.elapsed),0.,1.)
			stride=(dive_start.lerp(dive_goal,t)-before).slide(Vector3.UP)
	elif motion.kind!="overhead" and offset<=.055:
		var correction:Vector3=(mapper.set_intercept-mapper.platform_center(motion)).slide(Vector3.UP)
		stride+=correction*smoothstep(-.22,-.035,offset)
		limit=g.FIRST_TOUCH_SPEED_LIMIT
	elif motion.kind=="overhead" and offset<=.09:
		stride+=(g.path_point(maxf(contact_at,g.elapsed))-mapper.platform_center(motion)).slide(Vector3.UP)
		limit=g.FIRST_TOUCH_SPEED_LIMIT
	var height:=actor.global_position.y
	actor.global_position=before+stride.limit_length(limit*dt)
	actor.global_position.y=height
	mapper.lean_into_dig(motion,mapper.set_intercept if offset<0. else g.ball.global_position,offset)
	if motion.kind=="overhead" and absf(offset)<.10:
		var next:Vector3=g.path_point(minf(g.flight_end(),g.elapsed+.018))
		mapper.guide_overhead_hands(incoming,next,1.-smoothstep(.035,.10,absf(offset)))

func cpu_dig(g,index:int,previous:float) -> bool:
	mapper.defensive_contact=true
	var actor:Node3D=g.players[index]
	var before := actor.global_position
	var before_facing := actor.global_basis.z
	var before_yaw := atan2(before_facing.x,before_facing.z)
	var step: float = g.elapsed-previous
	var read_at:float=g.defense_read_time(index)
	if g.elapsed<=read_at: return false
	previous=maxf(previous,read_at)
	if not motion.is_empty() and mapper.player!=actor: g.finish_mapped_receive_pose(self)
	if motion.is_empty():
		if g.cpu_dig_attempts.get(index,-1)==g.flight_number: return false
		if chase_low_drive(g,index,previous):
			if motion.is_empty(): return true
		else:
			if g.elapsed<next_check: return false
			next_check=g.elapsed+.035
			plan(g,previous,index)
		if motion.is_empty(): return false
		g.cpu_dig_attempts[index]=g.flight_number
		g.platforms[index].reset()
		g.trace.write("mapped_dig",g.match_clock,{"player":index,"clip":motion.id})
	var offset:float=g.elapsed-contact_at
	var follow_window := lerpf(.22,.12,smoothstep(30.,70.,mapper.feed_kmh))
	if offset>follow_window:
		g.finish_mapped_receive_pose(self)
		return false
	var frame := cpu_dig_frame(motion.contact,g.elapsed,contact_at,cpu_dive_started)
	mapper.sample_receiver(motion,clampf(frame,0.,motion.frames),true,mapper.legs)
	var facing := actor.global_basis.z
	var target_yaw := atan2(facing.x,facing.z)
	var forward:Vector3=g.frames[g.team(index)].global_basis.z
	var net_yaw:=atan2(forward.x,forward.z)
	var yaw_limit:float=g.cpu_dig_turn_limit(index) if not dive_goal.is_finite() else PI
	var guide_yaw:=net_yaw+clampf(angle_difference(net_yaw,target_yaw),-yaw_limit,yaw_limit)
	var yaw := rotate_toward(before_yaw,guide_yaw,g.GymPaths.TURN_RATE*step)
	var pose := actor.global_transform
	pose.basis=Basis(Vector3.UP,angle_difference(target_yaw,yaw))*pose.basis
	actor.global_transform=pose
	g.animated[index]=true
	var a:Vector3=g.path_point(previous)
	var b:Vector3=g.ball.global_position
	fit_defensive_reach(g,actor,before,step,offset,a)
	if mapper.segment_touch(motion,a,b):
		for refinement in 7:
			var mid:=a.lerp(b,.5)
			if mapper.segment_touch(motion,a,mid): b=mid
			else: a=mid
		var hands:bool=motion.kind=="overhead"
		var rating:float=actor.effective_rating("Hand defense" if hands else "Forearm defense")
		var miss:=Accuracy.sample_offset(Accuracy.spread(absf(offset)/.25,mapper.feed_kmh/3.6,g.spin,rating,false))
		var goal:Vector3=mapper.pass_goal+miss.slide(Vector3.UP)
		var lift:=sqrt(19.62*mapper.pass_rise)
		var duration:float=(lift+sqrt(19.62*maxf(.05,b.y+mapper.pass_rise-1.8)))/9.81
		g.platforms[index].hand_setting=hands
		g.platforms[index].touch_time=g.elapsed
		g.receive_contact(index,b,(goal-b).slide(Vector3.UP)/duration+Vector3.UP*lift,int(hands))
		return true
	return true

func step(g,previous:float,delta:float,controls) -> bool:
	var before: Vector3=g.human.global_position
	mapper.defensive_contact=g.defensive_ball()
	if not eligible(g):
		prepare_weight=0.
		return false
	if motion.is_empty():
		prepare_weight=move_toward(prepare_weight,1. if held else 0.,delta*5.)
		if prepare_weight>0.:
			var platform_pose=g.platforms[0]
			platform_pose.knee_bend_depth=.12*prepare_weight
			platform_pose.apply_knee_bend()
			platform_pose.knee_bend_depth=0.
	if motion.is_empty():
		if held or is_finite(released):
			closest_receive_gap=minf(closest_receive_gap,mapper.segment_gap(g.human,{},g.path_point(previous),g.ball.global_position))
		if not held or g.elapsed<next_check: return false
		next_check=g.elapsed+.035
		if not chase_low_drive(g,0,previous): plan(g,previous)
		if motion.is_empty(): return false
	else:
		controls.read_pace_input()
		var stick:Vector2=controls.movement_input()
		if dive_goal.is_finite(): stick=Vector2.ZERO
		var shift:Vector3=controls.match_move_direction(stick)*delta*preload("res://scripts/player_ground_controls.gd").speed(controls.focus_requested,controls.sprint_requested)
		anchor.position+=shift
		steering+=shift
		mapper.intercept_shift=mapped_shift-steering.limit_length(.45)
	var rate:=1.+.8*smoothstep(40.,110.,mapper.feed_kmh) if g.defensive_ball() else 1.
	if motion.kind in ["dive","wide_dive","pancake"]: rate*=Map.Dive.LUNGE_RATE
	var offset:float=g.elapsed-contact_at
	var frame:=float(motion.contact)+offset*60.
	if offset<0.: frame=motion.contact+minf(0.,(mapper.incoming_lead_seconds+offset)*rate-mapper.incoming_lead_seconds)*60.
	if dive_goal.is_finite(): frame=cpu_dig_frame(motion.contact,g.elapsed,contact_at,cpu_dive_started)
	mapper.sample_receiver(motion,clampf(frame,0.,motion.frames),true,mapper.legs)
	g.animated[0]=true
	var a:Vector3=g.path_point(previous)
	var b:Vector3=g.ball.global_position
	if mapper.defensive_contact: fit_defensive_reach(g,g.human,before,delta,offset,a)
	var cutoff:=INF if mapper.defensive_contact else Contact.joint(g.human,"Head").dot(axis)-.09+.20
	if a.dot(axis)>cutoff or g.elapsed>contact_at+.25:
		g.finish_mapped_receive_pose(self)
		next_check=g.flight_end()
		return false
	var advance:=(b-a).dot(axis)
	if advance>.0001 and b.dot(axis)>cutoff: b=a.lerp(b,clampf((cutoff-a.dot(axis))/advance,0.,1.))
	var gap:=mapper.segment_gap(g.human,motion,a,b)
	closest_receive_gap=minf(closest_receive_gap,gap)
	if gap>0.: return false
	if not held and not grade.get("playable",false): return false
	for i in 7:
		var mid:=a.lerp(b,.5)
		if mapper.segment_touch(motion,a,mid): b=mid
		else: a=mid
	var hands:bool=motion.kind=="overhead"
	var timing:=.8 if held else clampf(absf(grade.offset)/.21,0.,1.)
	var stat:=("Hand" if hands else "Forearm")+(" defense" if g.defensive_ball() else " reception")
	var miss:=Accuracy.sample_offset(Accuracy.spread(timing,mapper.feed_kmh/3.6,g.spin,g.human.effective_rating(stat),false))
	var goal:=mapper.pass_goal+miss.slide(Vector3.UP)
	var rise:=mapper.pass_rise
	var lift:=sqrt(19.62*rise)
	var duration:=(lift+sqrt(19.62*maxf(.05,b.y+rise-1.8)))/9.81
	var outgoing:=(goal-b).slide(Vector3.UP)/duration+Vector3.UP*lift
	g.platforms[0].hand_setting=hands
	g.platforms[0].touch_time=g.elapsed
	if held:
		var state:=meter(g,b).duplicate()
		state.merge({"perfect":Vector2(.33,.67),"contact":Vector2(.08,.90),"released":false,"grade":"Held at contact"},true)
		g.manual.report("Dig" if g.defensive_ball() else "Pass",0.,state)
	var flight: int = g.flight_number
	g.receive_contact(0,b,outgoing,1 if hands else 0)
	if g.flight_number!=flight: stop_pose()
	return true
