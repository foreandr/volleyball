extends RefCounted

const CourtDimensions = preload("res://scripts/court_dimensions.gd")

const Net = preload("res://scripts/net_collision.gd")
const Flight = preload("res://scripts/pass_flight.gd")
const Palm = preload("res://scripts/spike_palm_contact.gd")

static func close_line_miss(contact:Vector3,motion:Vector3,gravity:float) -> bool:
	if motion.z<=0. or not clears_tape(contact,motion,gravity): return false
	var land:=contact+motion*Flight.landing_time(contact,motion,gravity)
	var outside:=maxf(absf(land.x)-CourtDimensions.HALF_WIDTH,land.z-Net.NET_Z-9.)-CourtDimensions.LINE_MARGIN
	return outside>0. and outside<=.22

static func plan(contact: Vector3, preferred: Vector3, speed: float, spin: float,
		defenders: Array[Vector3], walls: Array[Vector3], committed_motion:=Vector3.ZERO, high_pin_ball:=false, wipe_penalty:=0., forward_share:=0., read_seams:=false, c_ball:=false, shallow_seams:=true, diagonal_entry:=false, missed_wide:=0., palm: Dictionary = {}, allow_wipe := true, misread := false, read_right_pin:=false, drive_gravity:=INF, lane_input:=0.) -> Dictionary:
	if contact.z >= Net.NET_Z-0.04 or speed < 1.0:
		return {}
	var gravity := drive_gravity if is_finite(drive_gravity) else Flight.spike_gravity(spin)
	var best := {}
	var best_score := -INF
	var pressure_drive := {}
	var pressure_score := -INF
	var open_single_block_cross := false
	var formed_block := walls.size()>=2
	var open_line:=false
	if read_right_pin and not misread and contact.x< -2.5:
		var cross_closed:=false
		var line_closed:=false
		for wall in walls:
			if wall.y<Net.NET_TOP+.12: continue
			var inside:=wall.x-contact.x
			if inside>.83 and inside<2.1: cross_closed=true
			if absf(inside)<=.83: line_closed=true
		open_line=cross_closed and not line_closed
	var reaiming := not palm.is_empty()
	var committed := reaiming or not committed_motion.is_zero_approx()
	var intended_lane := (preferred-contact).slide(Vector3.UP).normalized()
	var edge_limit := CourtDimensions.HALF_WIDTH-(.65 if committed else .42)
	var line_limit := 3.65 if committed else 4.08
	var line := clampf(contact.x,-line_limit,line_limit)
	var lanes := [line,-edge_limit,-2.35,0.0,2.35,edge_limit]
	if read_seams: lanes.append_array([-1.20,1.20])
	var depths := [4.95,5.55,6.35,7.35,9.75,12.10 if committed else 12.35]
	if formed_block: depths.append(12.65)
	var palm_paces := [1.0,.78,.58,.42,.30,.22] if reaiming else []
	for x: float in lanes:
		for depth: float in depths:
			var target := Vector3(x,Flight.FLOOR,depth)
			var offset := target-contact
			if committed and not reaiming and read_seams and not intended_lane.is_zero_approx() and intended_lane.angle_to(offset.slide(Vector3.UP))>deg_to_rad(20.): continue
			var crosscourt := absf(contact.x)>2.5 and signf(x)!=signf(contact.x) and absf(x)>=2.
			var deep_cross := crosscourt and depth>=9.75
			var sharp_cross := crosscourt and depth<=7.35
			var line_shot := absf(contact.x)>2.5 and absf(x-line)<.40
			var seam := read_seams and absf(x)<=1.20 and (depth>7.35 or (shallow_seams and contact.y>=Net.NET_TOP+.85)) and seam_at(target,defenders)
			if absf(x)==1.20 and not seam: continue
			var high_cross := deep_cross and (high_pin_ball or not walls.is_empty())
			var paces := [1.0,.58]
			if reaiming: paces=palm_paces
			elif formed_block and (deep_cross or line_shot): paces=[1.0,.90,.78,.70,.58]
			elif high_cross or (c_ball and (line_shot or seam)): paces=[1.0,.78,.58]
			for pace: float in paces:
				var cut := pace<.65 and not high_cross and not (formed_block and line_shot and depth>=9.75)
				if cut and (depth>7.35 or absf(x-contact.x)<2.):
					if not reaiming: continue
					cut=false
				var duration := Flight.strike_time(offset,Vector3.DOWN*gravity,speed*pace)
				var motion := Flight.strike_velocity(offset,Vector3.DOWN*gravity,duration,speed*pace)
				if motion.normalized().z<forward_share: continue
				if not can_release(committed_motion,motion,palm): continue
				if path(contact,motion,gravity,duration).distance_to(target)>.05 or not clears_tape(contact,motion,gravity):
					continue
				var height_over_block := -INF
				var near_block := false
				var blocked := false
				var margin := INF
				for wall in walls:
					var time := (wall.z-contact.z)/motion.z
					if time <= 0.0 or time >= duration:
						continue
					var at_wall := path(contact,motion,gravity,time)
					if absf(at_wall.x-wall.x) > 0.83:
						continue
					near_block = true
					height_over_block = maxf(height_over_block,at_wall.y-wall.y)
					margin=minf(margin,maxf(absf(at_wall.x-wall.x)-.83,at_wall.y-wall.y-.23))
					blocked = blocked or at_wall.y < wall.y+0.23
				if blocked and not misread:
					# Keep the least covered legal drive in reserve for a sealed pin.
					if allow_wipe and absf(contact.x)>2.5 and margin+.2*pace>pressure_score and playable_drive(contact,motion,gravity):
						pressure_score=margin+.2*pace
						pressure_drive={"type":"Hard driven","target":target,"motion":motion}
					continue
				var gap := 5.0
				for defender in defenders:
					gap = minf(gap,(target-defender).slide(Vector3.UP).length())
				var reaction_margin := gap/6.5-duration
				var score: float = reaction_margin*3.0+0.35*pace
				var type := "Avoid block" if not walls.is_empty() else "Hard driven"
				var steepness := clampf(-motion.y/maxf(1.0,speed),0.0,1.3)
				var open_floor := smoothstep(1.0,2.7,gap)
				# Short in-court landings and downward launches reward a sharp available lane.
				var sharpness := (1.-smoothstep(Net.NET_Z+1.,Net.NET_Z+5.6,depth))*smoothstep(.05,.45,steepness)
				score+=sharpness*(.62+.85*open_floor)*smoothstep(1.5,3.0,absf(contact.x))
				if deep_cross and (high_pin_ball or committed or formed_block):
					score += .55+1.15*open_floor if high_pin_ball else .9+.40*open_floor
					type = "Deep crosscourt"
					if formed_block and pace>=.78: score+=.48+.45*open_floor
				if crosscourt and walls.size()==1 and not near_block and gap>=1.6 and pace>=.78:
					open_single_block_cross = true
					if not high_pin_ball and not near_block:
						score += lerpf(.75,1.95,open_floor)+(.85 if deep_cross and not committed else 0.)
					type = "Deep crosscourt" if deep_cross else "Sharp crosscourt"
				if diagonal_entry and deep_cross: score+=.95 if committed else .30
				if high_pin_ball and sharp_cross:
					score += 1.55*open_floor
					type = "Sharp crosscourt"
				if cut:
					score += 0.95*open_floor
					if walls.size()==1 and not high_pin_ball and crosscourt: score -= .95
					type = "Sharp crosscourt" if high_pin_ball and sharp_cross else "Sharp cut"
				elif not near_block and depth <= 6.35 and pace >= 0.8 and steepness >= 0.25:
					score += 1.6*open_floor+steepness*0.85
					if type!="Sharp crosscourt": type = "Steep drive"
				elif near_block and depth >= 9.75 and absf(x-line) < 0.40:
					score += (.20 if committed else .48)+minf(height_over_block,.55)*(.32 if committed else .48)
					if formed_block and pace>=.78: score+=.70+.55*open_floor
					type = "High line"
				if seam and gap>=1.5:
					score += smoothstep(1.45,2.4,gap)*(1.40 if c_ball else .90)
					type = "Shallow seam" if depth<=7.35 else "Deep seam"
				if c_ball and line_shot:
					score += 2.0*smoothstep(1.65 if diagonal_entry else 1.1,3.1 if diagonal_entry else 2.7,gap)
					if type!="High line": type="C ball line"
				if not committed and forward_share>.52 and absf(contact.x)<2.5 and depth>=9.75 and absf(x-line)<.40:
					score+=.65+.95*open_floor
					type="Deep straight drive"
				if missed_wide!=0.:
					var same_edge:=smoothstep(2.25,3.95,x*missed_wide)
					score-=2.3*same_edge
					if depth>=9.75 and x*missed_wide<=.5: score+=.65
				score -= (target-contact).slide(Vector3.UP).angle_to((preferred-contact).slide(Vector3.UP))*0.22
				if misread:
					# Favor the hitter's familiar drive and give less weight to the defensive read.
					score=.28*score+1.10*pace-(target-contact).slide(Vector3.UP).angle_to(intended_lane)*2.3
				# A readable inside wall leaves the antenna side clear. Reward
				# only a legal drive that passes outside the actual hand envelope.
				if open_line and line_shot and not near_block and depth>=7.35 and pace>=.78:
					score+=5.*smoothstep(.85,2.1,gap)
					type="Open line"
				if absf(lane_input)>.2: score-=3.*absf(x-lane_input*3.75)
				if score > best_score:
					best_score = score
					best = {"type":type,"target":target,"motion":motion}
	for wall in walls:
		if best.get("type","")=="Open line" or not allow_wipe or open_single_block_cross or wall.y<Net.NET_TOP+Net.RADIUS:
			continue
		if not formed_block and not reaiming and (c_ball or absf(wall.x)<3.25): continue
		var outside := signf(wall.x)
		if formed_block:
			var inside_wall := false
			for neighbor in walls:
				if (neighbor.x-wall.x)*outside>.18 and absf(neighbor.z-wall.z)<.65:
					inside_wall=true
					break
			if inside_wall: continue
		var offsets := [-.32,.32] if reaiming else [outside*(.25 if committed else .41)]
		if formed_block and not reaiming: offsets=[outside*.36,outside*.52]
		var paces := palm_paces if reaiming else [1.]
		for edge_offset: float in offsets:
			var edge := wall+Vector3(edge_offset,.04 if formed_block else -.05,0)
			var offset := edge-contact
			for pace: float in paces:
				var time := Flight.strike_time(offset,Vector3.DOWN*gravity,speed*pace)
				if time<.025 or time>.19 or offset.z<=.1: continue
				var motion := Flight.strike_velocity(offset,Vector3.DOWN*gravity,time,speed*pace)
				if reaiming and path(contact,motion,gravity,time).distance_to(edge)>.05: continue
				# The projected edge can move. Keep a legal landing if the hands pull away.
				if not can_release(committed_motion,motion,palm) or not playable_drive(contact,motion,gravity): continue
				var score := (.12 if committed else .30)+smoothstep(3.25,4.1,absf(wall.x))*(.38 if committed else .58)
				if formed_block: score+=.66
				score-=wipe_penalty/(1.+.65*wipe_penalty)+(.35 if high_pin_ball else 0.)+(1.-pace)*.25
				if score>best_score:
					best_score=score
					best={"type":"Wipe block","target":edge,"motion":motion}
	if best.is_empty() and not pressure_drive.is_empty(): return pressure_drive
	if reaiming or not best.is_empty(): return best
	# A low pipe can leave no driven lane. Lift a controlled ball into open court.
	var roll_spin:=2.
	gravity=Flight.spike_gravity(roll_spin)
	for x:float in [-3.,0.,3.]:
		var target:=Vector3(x,Flight.FLOOR,10.)
		for duration:float in [.9,1.15,1.4,1.7,2.]:
			var motion:=(target-contact)/duration+Vector3.UP*.5*gravity*duration
			if committed and read_seams and not intended_lane.is_zero_approx() and intended_lane.angle_to(motion.slide(Vector3.UP))>deg_to_rad(20.): continue
			if not accepts_release(committed_motion,motion) or not clears_tape(contact,motion,gravity): continue
			var blocked:=false
			for wall in walls:
				var at_wall:=path(contact,motion,gravity,(wall.z-contact.z)/motion.z)
				if absf(at_wall.x-wall.x)<.83 and at_wall.y<wall.y+.23: blocked=true
			var gap:=5.
			for defender in defenders: gap=minf(gap,(target-defender).slide(Vector3.UP).length())
			var score:=gap-duration-(20. if blocked else 0.)
			if score>best_score:
				best_score=score
				best={"type":"Roll shot","target":target,"motion":motion,"spin":roll_spin}
	return best

static func planned_roll(contact:Vector3, target:Vector3) -> Dictionary:
	# Refit the chosen landing spot from the actual hand contact. A roll
	# needs lift at release even when the set is descending steeply.
	if contact.z>=Net.NET_Z or target.z<=Net.NET_Z: return {}
	var spin:=2.
	var gravity:=Flight.spike_gravity(spin)
	for duration:float in [.9,1.02,1.15,1.4,1.7,2.]:
		var motion:=(target-contact)/duration+Vector3.UP*.5*gravity*duration
		if motion.length()<=14. and playable_drive(contact,motion,gravity):
			return {"type":"Roll shot","target":target,"motion":motion,"spin":spin,"change_of_pace":true}
	return {}

# Look for an open patch beyond the hands when a well-formed block takes away the hit.
static func change_of_pace(contact:Vector3, defenders:Array[Vector3], walls:Array[Vector3], tip:bool) -> Dictionary:
	if contact.z>=Net.NET_Z-.12 or contact.y<Net.NET_TOP+.18: return {}
	var spin := 0.0 if tip else 2.0
	var gravity := Flight.spike_gravity(spin)
	var best:Dictionary={}
	var best_gap:=1.8
	for x in [-3.0,0.0,3.0]:
		var target := Vector3(x,Flight.FLOOR,Net.NET_Z+(2.25 if tip else 4.5))
		var duration := .89 if tip else 1.02
		var motion := (target-contact)/duration+Vector3.UP*.5*gravity*duration
		if not clears_tape(contact,motion,gravity): continue
		var blocked:=false
		for wall in walls:
			var at_wall:=path(contact,motion,gravity,(wall.z-contact.z)/motion.z)
			if absf(at_wall.x-wall.x)<.83 and at_wall.y<wall.y+.23:
				blocked=true
				break
		if blocked: continue
		var gap:=5.0
		for defender in defenders:
			gap=minf(gap,(target-defender).slide(Vector3.UP).length())
		if gap>best_gap:
			best_gap=gap
			best={"type":"Tip" if tip else "Roll shot","target":target,"motion":motion,"spin":spin,"change_of_pace":true}
	return best

static func seam_at(target:Vector3,defenders:Array[Vector3]) -> bool:
	var left := false
	var right := false
	for defender in defenders:
		if absf(defender.z-target.z)>3.1: continue
		left = left or defender.x<target.x-.65
		right = right or defender.x>target.x+.65
	return left and right

static func can_release(committed: Vector3, motion: Vector3, palm: Dictionary) -> bool:
	if palm.is_empty(): return accepts_release(committed,motion)
	var intended := motion.normalized()*float(palm.speed)
	var possible := Palm.outgoing(palm.sample,intended)*float(palm.stamina)
	return possible.length_squared()>.0001 and accepts_release(possible,motion)

static func accepts_release(committed:Vector3,motion:Vector3) -> bool:
	return committed.is_zero_approx() or (committed.angle_to(motion)<=deg_to_rad(20.) and motion.length()<=committed.length()+.02)

static func path(contact: Vector3, motion: Vector3, gravity: float, time: float) -> Vector3:
	return contact+motion*time+Vector3.DOWN*0.5*gravity*time*time

# Preserve power and horizontal aim. A small change of elevation can rescue a clean
# drive when actual contact is lower or farther off the net than the predicted hit.
static func lift_over_tape(contact:Vector3,motion:Vector3,gravity:float,max_pitch_change:=15) -> Vector3:
	if motion.z<=0. or contact.z>=Net.NET_Z or clears_tape(contact,motion,gravity): return motion
	var horizontal:=motion.slide(Vector3.UP)
	var elevation:=atan2(motion.y,horizontal.length())
	var axis:=horizontal.normalized()
	for degrees in range(1,max_pitch_change+1):
		var pitch:=elevation+deg_to_rad(float(degrees))
		var lifted:=(axis*cos(pitch)+Vector3.UP*sin(pitch))*motion.length()
		if not clears_tape(contact,lifted,gravity): continue
		var time:=(lifted.y+sqrt(lifted.y*lifted.y+2.*gravity*(contact.y-Flight.FLOOR)))/gravity
		var land:=contact+lifted*time
		if absf(land.x)<=CourtDimensions.HALF_WIDTH and land.z<=Net.NET_Z+9.: return lifted
		break
	return motion

static func settle_middle_glance(contact:Vector3,motion:Vector3,gravity:float) -> Vector3:
	var time:=Flight.landing_time(contact,motion,gravity)
	if time<=0. or motion.z<=0.: return motion
	var landing:=contact+motion*time
	if absf(landing.x)<=CourtDimensions.HALF_WIDTH+CourtDimensions.LINE_MARGIN or landing.z<=Net.NET_Z or landing.z>Net.NET_Z+9.: return motion
	var corrected:=motion
	corrected.x=(signf(landing.x)*4.22-contact.x)/time
	# Absorb the sideways glance within the hitter's control. Keep the
	# measured forward speed and lift, and leave unrecoverable touches alone.
	if corrected.x*motion.x<=0. or absf(corrected.x)<absf(motion.x)*.70 or absf(corrected.x)>=absf(motion.x):
		return motion
	return corrected if clears_tape(contact,corrected,gravity) else motion

# A weak palm can send a short control ball if its measured speed can clear the tape.
static func short_palm_return(contact: Vector3, motion: Vector3, gravity: float, max_yaw := INF) -> Vector3:
	if contact.z>=Net.NET_Z-0.04 or motion.z<=0.: return Vector3.ZERO
	var speed_squared := motion.length_squared()
	for depth: float in [2.2,1.5,.85]:
		for x: float in [clampf(contact.x*.65,-3.4,3.4),clampf(contact.x,-3.9,3.9)]:
			var target := Vector3(x,Flight.FLOOR,Net.NET_Z+depth)
			if is_finite(max_yaw) and (target-contact).slide(Vector3.UP).angle_to(motion.slide(Vector3.UP))>max_yaw: continue
			for step in 17:
				var time := .60+step*.05
				var release := (target-contact)/time+Vector3.UP*.5*gravity*time
				if release.length_squared()<=speed_squared and clears_tape(contact,release,gravity): return release
	return Vector3.ZERO

static func weak_palm_return(contact: Vector3, motion: Vector3, sample: Dictionary, gravity: float) -> Vector3:
	if sample.is_empty() or sample.part!=Palm.PALM or sample.outward.y<.35 or sample.normal.y<.16: return Vector3.ZERO
	var lift := short_palm_return(contact,motion,gravity,deg_to_rad(20.))
	# An open palm can lift an off-center touch without adding speed or reversing the swing.
	return lift if not lift.is_zero_approx() and motion.angle_to(lift)<=deg_to_rad(44.) else Vector3.ZERO

static func playable_drive(contact: Vector3, motion: Vector3, gravity: float) -> bool:
	if not clears_tape(contact,motion,gravity): return false
	var landing := contact+motion*Flight.landing_time(contact,motion,gravity)
	return absf(landing.x)<=CourtDimensions.HALF_WIDTH and landing.z>Net.NET_Z and landing.z<=Net.NET_Z+CourtDimensions.HALF_LENGTH

static func clears_tape(contact: Vector3, motion: Vector3, gravity: float) -> bool:
	if motion.z<=.001: return false
	for depth in [Net.NET_Z-0.12,Net.NET_Z,Net.NET_Z+0.12]:
		var time: float = maxf(0.0,(depth-contact.z)/motion.z)
		var point := path(contact,motion,gravity,time)
		if point.y < Net.NET_TOP+Net.RADIUS+0.045 or absf(point.x) > CourtDimensions.HALF_WIDTH-Net.RADIUS-.16:
			return false
	return true
