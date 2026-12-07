extends "res://tools/check_career_pin_swings.gd"

# Replay-derived pin set in each team's court coordinates, on a fresh career
# match for each case. Change the hitter's Arm swing rating alone.
const SET_ORIGIN := Vector3(-1.31606,2.96874,2.61824)
const SET_VELOCITY := Vector3(5.08774,5.19521,-.84328)
const SET_TARGET := Vector3(4.06214,.065,1.72682)
const STEP := 1./60.

func run() -> void:
	var failures:=0
	for rating in [0,10,25,50,90]:
		var player_chamber:=0.
		for side in [0,1]:
			seed(2302)
			var page=await load_career_match()
			var report=sample_swing(page,rating,side)
			if report.has("chamber_open_deg"):
				if side==0: player_chamber=report.chamber_open_deg
				elif absf(report.chamber_open_deg-player_chamber)>1.:
					report.errors.append("CPU and player pullbacks differ by more than one degree")
			print("SWING_CASE ",JSON.stringify(report))
			if not report.errors.is_empty(): failures+=1
			page.queue_free()
			await process_frame
	print("Career Arm swing sweep: ",10-failures,"/10 passed")
	quit(int(failures>0))

func sample_swing(page:Node,rating:int,side:int) -> Dictionary:
	var game=page.game
	game.begin_point()
	var hitter:int=game.first_on(side)
	var actor=game.players[hitter]
	var build:Dictionary=actor.base_attributes.duplicate(true)
	build["Arm swing"]=rating
	actor.apply_build(build)
	actor.stamina.restore_full()
	var frame:Node3D=game.frames[side]
	game.phase=game.Phase.LIVE
	game.possession_team=side
	game.flight_kind="pass"
	game.touches=1
	game.last_player=hitter+2
	game.rally_setter=hitter+1
	actor.position=Vector3(5.11906,.04,.94448)
	actor.rotation.y=-.88507
	var press:=InputEventKey.new()
	press.physical_keycode=KEY_I
	press.pressed=true
	if side==0: game.manual.handle(press)
	game.touches=2
	game.launch(frame.to_global(SET_ORIGIN),frame.global_basis*SET_VELOCITY,"set",hitter+1,0.,hitter,frame.to_global(SET_TARGET))
	var attack=game.attackers[side]
	var phases:Array[int]=[]
	var rig:Skeleton3D=actor.skeleton
	var bones:Dictionary={}
	for joint in ["upperarm_r","lowerarm_r","hand_r","middle_01_r","hand_l","Head","upperarm_l","neck_01"]:
		var id:=rig.find_bone(joint)
		if id<0:return {"errors":["Missing rig landmark "+joint]}
		bones[joint]=id
	var previous:=Vector3.INF
	var max_speed:=0.
	var max_rear:=-INF
	var max_lift:=-INF
	var chamber_min:=180.
	var samples:=[0,0,0,0]
	var errors:Array[String]=[]
	for tick in 160:
		if side==0 and press.pressed and game.manual.attack_offset()>=.218:
			press.pressed=false
			game.manual.handle(press)
		game.step_match(STEP,page.ground)
		if attack.jump.active:
			record_phase(attack,phases)
			var phase:int=phases.back()
			samples[phase]+=1
			var p:Dictionary={}
			for joint in bones:
				p[joint]=rig.to_global(rig.get_bone_global_pose(bones[joint]).origin)
			var palm:Vector3=p.hand_r.lerp(p.middle_01_r,.64)
			var offset:Vector3=actor.global_basis.orthonormalized().inverse()*(palm-p.upperarm_r)
			if not offset.is_finite():
				errors.append("Nonfinite hitting hand")
				break
			if phase==0:
				var guide_offset:Vector3=actor.global_basis.orthonormalized().inverse()*(p.hand_l-p.upperarm_l)
				max_rear=maxf(max_rear,minf(-offset.z,-guide_offset.z))
			elif phase==1 or phase==2:
				var head_axis:Vector3=p.neck_01.direction_to(p.Head)
				var crown:Vector3=p.Head+head_axis*p.upperarm_l.distance_to(p.upperarm_r)*.18
				max_lift=maxf(max_lift,minf(p.hand_r.y,p.hand_l.y)-crown.y)
				if phase==2:chamber_min=minf(chamber_min,rad_to_deg(p.lowerarm_r.direction_to(p.upperarm_r).angle_to(p.lowerarm_r.direction_to(p.hand_r))))
			elif previous.is_finite():
				max_speed=maxf(max_speed,offset.distance_to(previous)/STEP)
			previous=offset
		if game.flight_kind!="set" or game.phase!=game.Phase.LIVE:break
	if int(actor.attributes["Arm swing"])!=rating:errors.append("Effective rating changed")
	if phases!=[0,1,2,3]:errors.append("Skipped or repeated phase")
	var contact:bool=game.flight_kind=="spike" and game.last_player==hitter and not attack.strike_sample.is_empty()
	if not contact:errors.append("No swept hand contact")
	if max_rear<=0.:errors.append("Both arms never went behind the shoulders together")
	if max_lift<=0.:errors.append("Both wrists never cleared the rig crown landmark together before the drive")
	return {"rating":rating,"side":"player" if side==0 else "CPU","errors":errors,"phase_frames":samples,
		"rear_m":snappedf(max_rear,.001),"head_clearance_m":snappedf(max_lift,.001),"chamber_open_deg":snappedf(chamber_min,.1),
		"peak_drive_palm_mps":snappedf(max_speed,.01),"hand_part":attack.strike_sample.get("part",-1),"contact":contact}
