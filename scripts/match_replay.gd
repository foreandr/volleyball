extends RefCounted

const SAVED_DIRECTORY := "user://saved-replays"

var current: Array[Dictionary] = []
var previous: Array[Dictionary] = []
var frames: Array[Dictionary] = []
var restore := {}
var active := false
var playing := false
var clock := 0.0
var speed := 0.5
var index := 0
var ball_offset := Vector3.ZERO
var actor_offsets := {}
var saved_evidence := {}
var pending_ball_sounds: Array[Dictionary] = []
var suspended_modifiers: Array[SkeletonModifier3D] = []
var pose_modifiers := {}

var show_hands:=false
var hand_overlay:Node3D
var hand_material:ShaderMaterial

func toggle_hands(match_:Node3D) -> void:
	if not active: return
	show_hands=not show_hands
	seek(match_,clock)

func display_hands(match_:Node3D, first:Dictionary, second:Dictionary, blend:float) -> void:
	if is_instance_valid(hand_overlay): hand_overlay.hide()
	if not active or not show_hands or not first.has("block_hands"): return
	if not is_instance_valid(hand_overlay):
		hand_overlay=Node3D.new()
		hand_overlay.name="ReplayBlockHands"
		match_.add_child(hand_overlay)
		hand_material=ShaderMaterial.new()
		hand_material.shader=Shader.new()
		hand_material.shader.code="""
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment() {
	float rim = 1.0 - smoothstep(0.0, 0.48, abs(dot(NORMAL, VIEW)));
	ALBEDO = vec3(0.02, 0.92, 1.0);
	ALPHA = 0.13 + 0.68 * rim;
}
"""
	hand_overlay.show()
	var count:=0
	var next:Dictionary=second.get("block_hands",{})
	for slot in first.block_hands:
		var a:PackedVector3Array=first.block_hands[slot]
		var b:PackedVector3Array=next.get(slot,a)
		# Older saves only recorded the two hand segments.
		var radii:PackedFloat32Array=first.get("block_radii",PackedFloat32Array([.133,.133]))
		if b.size()!=a.size(): b=a
		for i in range(0,a.size(),2):
			var wrist:=a[i].lerp(b[i],blend)
			var tip:=a[i+1].lerp(b[i+1],blend)
			if count==hand_overlay.get_child_count():
				var node:=MeshInstance3D.new()
				var capsule:=CapsuleMesh.new()
				node.mesh=capsule
				node.material_override=hand_material
				node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				hand_overlay.add_child(node)
			var shape:MeshInstance3D=hand_overlay.get_child(count)
			var mesh:CapsuleMesh=shape.mesh
			mesh.radius=radii[i/2]
			mesh.height=2.*mesh.radius+wrist.distance_to(tip)
			var axis:=wrist.direction_to(tip)
			var rotation:=Quaternion(Vector3.UP,axis) if not axis.is_zero_approx() else Quaternion.IDENTITY
			shape.global_transform=Transform3D(Basis(rotation),(wrist+tip)*.5)
			shape.show()
			count+=1
	for i in range(count,hand_overlay.get_child_count()): hand_overlay.get_child(i).hide()

var show_analysis:=true
var lines
var release_data: Dictionary={}
var preview: Dictionary={}

func set_plan(g,h:int,p:Vector3,plan:Dictionary) -> Dictionary:
	var m=g.manual
	var slot:int=m.Playbook.Routes.find(plan.route)
	var width:float=m.route_steps[slot]*m.WIDTH_STEP if slot>=0 and m.play_choice==0 else 0.
	var target:Vector3=plan.pin
	var speed:Vector3=(target-p)/plan.time+Vector3.UP*4.905*plan.time
	return {"flight":g.flight_number,"route":plan.route,"start":g.frames[0].to_global(p),"pin":g.frames[0].to_global(target),
		"runner":g.players[h].global_position,"title":"%s · %s · %s"%[m.Playbook.Names[m.play_choice],plan.route.capitalize(),g.players[h].display_name],
		"width":width,"tempo":plan.tempo,"peak":plan.apex,"duration":plan.time,
		"pitch":rad_to_deg(speed.angle_to(speed.slide(Vector3.UP)))*signf(speed.y),
		"configured":m.base_tempos[slot] if slot>=0 and m.play_choice==0 else plan.tempo,
		"depth":absf(m.Playbook.Net.NET_Z-p.z),"in_system":m.Playbook.in_system(p),"revision":m.play_revision,"lane":m.lane,"jump":m.set_jump}

func record_call(g,sample:Dictionary) -> void:
	if g.flight_kind=="set" and release_data.get("flight",-1)==g.flight_number:
		sample.setter_call=release_data
	elif g.flight_kind=="pass" and g.manual and g.rally_setter==0 and g.manual.lane>=0 and g.manual.playbook_enabled():
		var m=g.manual
		if preview.get("flight",-1)!=g.flight_number or preview.revision!=m.play_revision or preview.lane!=m.lane or preview.jump!=m.set_jump or preview.get("met")!=m.set_met or preview.in_system!=m.Playbook.in_system(m.forecast_set_origin()):
			var h:int=g.manual_play_hitter(m.Playbook.Routes[m.lane])
			if h<0:
				preview={}
				return
			var p:Vector3=m.forecast_set_origin()
			preview=set_plan(g,h,p,g.manual_play_trajectory(h,p))
			preview.met=m.set_met
		sample.setter_call=preview
	if g.flight_kind=="pass" and g.middle_phase_flight==g.flight_number:
		sample.middle_read=g.middle_phase
		sample.middle_goal=g.middle_goal
	elif sample.has("setter_call") and g.flight_kind=="set" and g.middle_phase_flight==g.flight_number-1:
		sample.middle_read=g.middle_phase
		sample.middle_goal=g.middle_goal

func capture_bones(rig:Skeleton3D) -> Array[Transform3D]:
	var bones:Array[Transform3D]=[]
	bones.resize(rig.get_bone_count())
	for i in bones.size():
		bones[i]=rig.get_bone_pose(i)
	return bones

func capture(match_: Node3D, rendered_pose := false) -> Dictionary:
	var actors := []
	for actor in match_.players:
		var bones:=capture_bones(actor.skeleton)
		if rendered_pose:
			var rig: Skeleton3D = actor.skeleton
			var id := rig.get_instance_id()
			var modifier: SkeletonModifier3D = pose_modifiers.get(id)
			if not is_instance_valid(modifier) or not modifier.active:
				for candidate in rig.get_children():
					if "replay_bones" in candidate and candidate.active:
						modifier=candidate
						pose_modifiers[id]=modifier
						break
			if is_instance_valid(modifier) and modifier.active: modifier.replay_bones=bones
		var inertia:Vector3=actor.cloth_offset
		actors.append({"profile":actor.base_attributes,"fabric":actor.shirt_fabric.get_shader_parameter("fabric") if actor.shirt_fabric else actor.team_color,"root":actor.transform,"model":actor.model.transform,"bones":bones,"mirrored":actor.mirror_animation,"visible":actor.visible,
			"cloth":Vector4(inertia.x,inertia.y,inertia.z,actor.jersey_speed)})
	var shown: Node3D = match_.ball if match_.ball.visible else match_.serve.ball
	var keys := []
	for i in match_.key_labels.size():
		var key: Label3D = match_.key_labels[i]
		var animation_label: Label3D = match_.animation_labels[i]
		keys.append([key.text,key.visible,animation_label.text,animation_label.visible])
	var sample := {"meter":match_.manual.timing() if match_.manual else {},"action_stamina":match_.action_stamina_state(),
		"stamina_name":match_.stamina_name,"attack_block_stamina":match_.attack_block_stamina_state(),"scouting_coverage":match_.scouting_coverage,
		"held_buttons":match_.held_input.read_buttons(),"time":match_.match_clock,"recorded_at":preload("res://scripts/game_recording.gd").local_clock(),"actors":actors,"ball":shown.global_transform,"visible":shown.visible,
		"match_ball":match_.ball.global_transform,"match_visible":match_.ball.visible,"serve_visible":match_.serve.ball.visible,
		"score":match_.score_label.text,"timeout_counts":match_.match_report.current.timeouts,"point_score":Vector2i(match_.score[0],match_.score[1]),"sets_score":match_.sets_won,"info":match_.info.text,"keys":keys,"aim":match_.aim_ring.visible,"guide":match_.trajectory_node.visible}
	# Save the collision endpoints actually tested, including any pose corrections.
	for slot in match_.blocks:
		var wall=match_.blocks[slot]
		if wall.overpass_swing or wall.hands.size()!=2 or wall.wrists.size()!=2: continue
		if not sample.has("block_hands"): sample.block_hands={}
		var points:=PackedVector3Array()
		var radii:=PackedFloat32Array()
		for segment in [2,1,0]:
			for side in 2:
				var arm:=[wall.shoulders[side],wall.elbows[side],wall.wrists[side],wall.hands[side]]
				points.append(arm[segment])
				points.append(arm[segment+1])
				radii.append(wall.ARM_RADII[segment])
		for side in wall.body_chains.size():
			var chain:Array=wall.body_chains[side]
			for segment in chain.size()-1:
				points.append(chain[segment])
				points.append(chain[segment+1])
				radii.append(wall.BODY_RADII[wall.body_part(side,segment)])
		sample.block_hands[slot]=points
		sample.block_radii=radii
	if not match_.block_impact.is_empty(): sample["block_impact"]=match_.block_impact
	if match_.ball.visible:
		sample.ball_spin=Vector3.ZERO if match_.held_ball else match_.ball_spin
		sample.ball_flight=match_.flight_number
	if not match_.attackers.is_empty():
		var target:Node3D=match_.attackers[0].swing_target
		if is_instance_valid(target) and target.visible: sample.attack_aim=target.position
	if not match_.net_ripple.is_empty(): sample.net_ripple=match_.net_ripple.duplicate()
	if not match_.replay_extras.is_empty():
		var props := []
		for node: Node3D in match_.replay_extras:
			var pose: Array[Transform3D] = []
			if node.visible and "base_attributes" in node:
				pose=capture_bones(node.skeleton)
			var prop := {"root":node.global_transform,"visible":node.visible,"bones":pose}
			if node.visible and "base_attributes" in node and not node.has_meta("warmup_team"):
				prop.profile=node.base_attributes
				prop.kit=node.team_color
			props.append(prop)
		sample.props=props
	record_call(match_,sample)
	return sample

func record(match_: Node3D) -> void:
	var sample := capture(match_,true)
	sample["trace"] = match_.trace_snapshot()
	var hands: Array[Vector3] = match_.spike_hand_points()
	if not hands.is_empty(): sample["spike_hands"] = hands
	var defense: Array[Vector4] = match_.defense_contact_shapes()
	if not defense.is_empty(): sample["defense_shapes"] = defense
	if not pending_ball_sounds.is_empty():
		sample["ball_sounds"]=pending_ball_sounds
		pending_ball_sounds=[]
	if match_.exhibition and match_.phase in [match_.Phase.DEAD,match_.Phase.FINISHED]:
		sample["point_over"]=true
	current.append(sample)

var service_authorized:=false

func service_whistle(match_:Node3D) -> void:
	service_authorized=true
	current=[]
	pending_ball_sounds.clear()
	record(match_)

func finish_point() -> void:
	service_authorized=false
	if not current.is_empty(): previous = current
	current = []

func reset() -> void:
	service_authorized=false
	if is_instance_valid(hand_overlay): hand_overlay.hide()
	release_data={}
	preview={}
	pose_modifiers.clear()
	pending_ball_sounds.clear()
	current = []
	previous = []

func duration() -> float:
	return frames.back().time-frames.front().time if frames.size() > 1 else 0.0

func toggle(match_: Node3D, current_finished: bool, rep_frames: Array[Dictionary] = []) -> void:
	if active:
		active = false
		show_hands=false
		playing = false
		ball_offset = Vector3.ZERO
		actor_offsets.clear()
		saved_evidence.clear()
		apply(match_,restore,restore,0.0)
		for modifier in suspended_modifiers:
			if is_instance_valid(modifier): modifier.active=true
		suspended_modifiers.clear()
		match_.ball.global_transform = restore.match_ball
		match_.ball.visible = restore.match_visible
		match_.serve.ball.visible = restore.serve_visible
		match_.aim_ring.visible = restore.aim
		match_.trajectory_node.visible = restore.guide
		match_.update_flight_guide()
		restore.clear()
		frames = []
		return
	frames = rep_frames if not rep_frames.is_empty() else (current if (current_finished or previous.is_empty()) and not current.is_empty() else previous)
	if frames.size() < 2: return
	restore = capture(match_)
	for actor in match_.players + match_.replay_extras:
		if not "base_attributes" in actor: continue
		for modifier in actor.skeleton.get_children():
			if modifier is SkeletonModifier3D and modifier.active:
				suspended_modifiers.append(modifier)
				modifier.active=false
	index = 0
	active = true
	match_.flight_guide.hide()
	playing = true
	match_.serve.ball.hide()
	match_.aim_ring.hide()
	match_.trajectory_node.hide()
	seek(match_,0.0)

func freeze_here(match_:Node3D) -> void:
	if active:
		toggle(match_,false)
		return
	var recent:=recent_through_now(match_)
	if recent.size()<2: return
	toggle(match_,true,recent)
	playing=false
	seek(match_,duration())

static func through_whistle(samples:Array[Dictionary]) -> Array[Dictionary]:
	var end:=samples.size()
	while end>1 and samples[end-2].get("point_over",false): end-=1
	return samples.slice(0,end)

func recent_through_now(match_: Node3D) -> Array[Dictionary]:
	# Never splice two rallies together when opening pause replay.
	if not service_authorized and match_.phase==match_.Phase.READY and not match_.serve_pending and not previous.is_empty():
		return through_whistle(previous)
	var recent:=through_whistle(current)
	if not recent.is_empty() and recent.back().get("point_over",false): return recent
	if recent.is_empty() or recent.back().time<match_.match_clock:
		var now:=capture(match_)
		now["trace"]=match_.trace_snapshot()
		recent.append(now)
	return recent

func seek(match_: Node3D, value: float) -> void:
	if not active: return
	clock = clampf(value,0.0,duration())
	var sample: float = frames.front().time+clock
	if frames[index].time > sample: index = 0
	while index+1 < frames.size() and float(frames[index+1].time) <= sample+0.000001: index += 1
	var first := frames[index]
	var second := frames[mini(index+1,frames.size()-1)]
	var blend := clampf((sample-float(first.time))/maxf(0.00001,float(second.time)-float(first.time)),0.0,1.0)
	apply(match_,first,second,blend)

func seek_frame(match_: Node3D, frame: int) -> void:
	if not active: return
	seek(match_,float(frames[clampi(frame,0,frames.size()-1)].time)-float(frames.front().time))

func step_frame(match_: Node3D, direction: int) -> void:
	if not active: return
	playing = false
	var sample: float = frames.front().time+clock
	var next := index+direction
	# Between captures, stepping back lands on the earlier capture first.
	if direction < 0 and sample > float(frames[index].time)+0.000001: next = index
	seek_frame(match_,next)

func step(match_: Node3D, delta: float) -> void:
	if not playing or delta<=0.: return
	var first_sound := 0 if clock==0. else index+1
	seek(match_,clock+delta*speed)
	for frame in range(first_sound,index+1):
		for sound in frames[frame].get("ball_sounds",[]):
			match_.play_ball_impact(sound.kind,sound.gain)
	if clock >= duration(): playing = false

static func interpolate_actor_root(first: Transform3D, second: Transform3D, weight: float) -> Transform3D:
	if weight>=1.: return second
	# Quaternion interpolation needs proper rotations. Hold the first frame's
	# reflection separately, even when both frames have a mirrored pose.
	var mirrored := first.basis.determinant()<0.
	if mirrored: first.basis.x=-first.basis.x
	if second.basis.determinant()<0.: second.basis.x=-second.basis.x
	var result := first.interpolate_with(second,weight)
	if mirrored: result.basis.x=-result.basis.x
	return result

func apply(match_: Node3D, first: Dictionary, second: Dictionary, blend: float) -> void:
	if not match_.attackers.is_empty():
		var target:Node3D=match_.attackers[0].swing_target
		if is_instance_valid(target):
			target.visible=(show_analysis or not active) and first.has("attack_aim")
			if target.visible: target.position=first.attack_aim.lerp(second.get("attack_aim",first.attack_aim),blend)
	var mesh:=match_.get_parent().get_node_or_null("VolleyballCourt/DynamicNet")
	if mesh: mesh.sample(first.get("net_ripple",{}),lerpf(first.time,second.time,blend))
	match_.replay_meter=first.get("meter",{}) if show_analysis else {}
	var first_ring: Vector3=first.get("action_stamina",Vector3(-1,0,0))
	var next_ring: Vector3=second.get("action_stamina",first_ring)
	match_.replay_action_stamina=first_ring.lerp(next_ring,blend) if first_ring.x==next_ring.x else first_ring
	match_.replay_stamina_name=first.get("stamina_name","")
	match_.replay_attack_block_stamina=first.get("attack_block_stamina",{})
	match_.held_input.reviewing=active
	match_.held_input.display(first.get("held_buttons",-1))
	for i in match_.players.size():
		var actor: Node3D = match_.players[i]
		var a: Dictionary = first.actors[i]
		var b: Dictionary = second.actors[i]
		if a.has("profile") and not is_same(actor.base_attributes,a.profile) and actor.base_attributes!=a.profile:
			actor.apply_profile(a.profile)
		if a.has("fabric") and actor.shirt_fabric and actor.shirt_fabric.get_shader_parameter("fabric")!=a.fabric:
			actor.shirt_fabric.set_shader_parameter("fabric",a.fabric)
		if a.has("visible"): actor.visible=a.visible
		var cloth:Vector4=a.get("cloth",Vector4(0.,0.,0.,-1.))
		actor.replay_cloth=cloth.lerp(b.get("cloth",cloth),blend) if active else Vector4(0.,0.,0.,-1.)
		var mirrored:bool=a.get("mirrored",actor.mirror_animation)
		if actor.mirror_animation!=mirrored: actor.set_animation_mirror(mirrored)
		actor.transform = interpolate_actor_root(a.root,b.root,blend)
		if actor_offsets.has(i): actor.global_position += Vector3(actor_offsets[i])
		actor.model.transform = a.model.interpolate_with(b.model,blend)
		var rig: Skeleton3D=actor.skeleton
		var from_bones: Array=a.bones
		var to_bones: Array=b.bones
		for bone in rig.get_bone_count():
			var pose: Transform3D=from_bones[bone]
			var next_pose: Transform3D=to_bones[bone]
			if pose!=next_pose and blend>0.:
				pose=next_pose if blend>=1. else pose.interpolate_with(next_pose,blend)
			rig.set_bone_pose(bone,pose)
		var key: Label3D = match_.key_labels[i]
		key.text = first.keys[i][0]
		key.visible = first.keys[i][1]
		key.global_position = actor.global_position+Vector3.UP*2.18
		var animation_label: Label3D = match_.animation_labels[i]
		animation_label.text = first.keys[i][2] if first.keys[i].size() > 2 else ""
		animation_label.visible = (show_analysis or not active) and first.keys[i].size() > 3 and first.keys[i][3]
		animation_label.global_position = key.global_position+Vector3.UP*0.32
	var props: Array=first.get("props",[])
	var following: Array=second.get("props",props)
	for i in match_.replay_extras.size():
		var node: Node3D=match_.replay_extras[i]
		if i>=props.size():
			node.hide()
			continue
		var a: Dictionary=props[i]
		var b: Dictionary=following[i] if i<following.size() else a
		node.visible=a.visible
		if a.has("profile") and (a.profile!=node.base_attributes or a.kit!=node.team_color):
			node.team_color=a.kit
			node.apply_profile(a.profile)
			node.shirt_fabric.set_shader_parameter("fabric",a.kit)
		node.global_transform=interpolate_actor_root(a.root,b.root,blend)
		if node.visible and "base_attributes" in node:
			for bone in a.bones.size():
				var pose: Transform3D=a.bones[bone]
				if bone<b.bones.size(): pose=pose.interpolate_with(b.bones[bone],blend)
				node.skeleton.set_bone_pose(bone,pose)
	match_.ball.global_transform = interpolate_ball(first,second,blend)
	match_.ball.global_position += ball_offset
	if active and show_analysis and match_.six_on_six():
		if not is_instance_valid(lines):
			lines=preload("res://scripts/replay_set_lines.gd").new()
			match_.add_child(lines)
		lines.display(frames,index)
	elif is_instance_valid(lines):
		lines.clear_view()
	display_hands(match_,first,second,blend)
	match_.show_block_impact(first.get("block_impact",{}),lerpf(first.time,second.time,blend))
	match_.ball.visible = first.visible
	match_.score_label.text = first.score
	match_.present_sets(first.get("sets_score",match_.sets_won))
	if is_instance_valid(match_.venue_scoreboard):
		if first.has("point_score"):
			match_.present_wall_score(first.point_score)
		else:
			var halves:PackedStringArray=first.score.split("   -   ",false,1)
			if halves.size()==2:
				var home:=halves[0].get_slice("   ",halves[0].get_slice_count("   ")-1)
				var away:=halves[1].get_slice("   ",0)
				if home.is_valid_int() and away.is_valid_int(): match_.present_wall_score(Vector2i(home.to_int(),away.to_int()))
	match_.info.text = first.info if show_analysis or not active else ""
	match_.player_label.global_position = match_.human.global_position+Vector3.UP*2.17

static func interpolate_ball(first: Dictionary, second: Dictionary, weight: float) -> Transform3D:
	var start: Transform3D = first.ball
	var finish: Transform3D = second.ball
	var result := start.interpolate_with(finish,weight)
	var spin: Vector3 = first.get("ball_spin",Vector3.ZERO)
	if spin.is_zero_approx() or not second.has("ball_spin") or first.get("ball_flight")!=second.get("ball_flight"):
		return result
	var axis := spin.normalized()
	var angle := TAU*spin.length()*maxf(0.,float(second.time)-float(first.time))
	if angle <= PI: return result
	# Recover full turns from the recorded spin, then blend the small endpoint correction.
	var predicted := Basis(axis,angle)*start.basis
	var correction := finish.basis*predicted.inverse()
	result.basis = Basis.IDENTITY.slerp(correction.orthonormalized(),weight)*Basis(axis,angle*weight)*start.basis
	return result

static func saved_directory(title: String) -> String:
	return SAVED_DIRECTORY.path_join(title.to_snake_case())

static func latest_saved(title: String) -> Dictionary:
	var directory := saved_directory(title)
	if not DirAccess.dir_exists_absolute(directory): return {}
	var names := DirAccess.get_files_at(directory)
	names.sort()
	for i in range(names.size()-1,-1,-1):
		if not names[i].ends_with(".vreplay"): continue
		var file := FileAccess.open(directory.path_join(names[i]),FileAccess.READ)
		if file == null: continue
		var record: Variant = file.get_var()
		if record is Dictionary and record.get("schema") == 1 and record.get("evidence",{}).get("drill") == title:
			return record
	return {}

func open_saved(match_: Node3D, record: Dictionary, camera: Camera3D) -> bool:
	var selected: Array[Dictionary] = []
	selected.assign(record.get("frames",[]))
	if selected.size() < 2: return false
	if active: toggle(match_,true)
	toggle(match_,true,selected)
	restore_saved_view(match_,record.evidence,camera)
	return true

func restore_saved_view(match_: Node3D, evidence: Dictionary, camera: Camera3D) -> void:
	saved_evidence = evidence.duplicate()
	playing = false
	ball_offset = evidence.get("ball_offset",Vector3.ZERO)
	actor_offsets = evidence.get("actor_offsets",{}).duplicate()
	speed = float(evidence.get("speed",speed))
	camera.global_transform = evidence.get("camera",camera.global_transform)
	var saved_eye:=camera.global_position
	var controls:=preload("res://scripts/replay_controls.gd")
	controls.confine(camera)
	if not camera.global_position.is_equal_approx(saved_eye):
		var target:=Vector3(0,1.6,4)
		if (camera.global_position-target).slide(Vector3.UP).length_squared()<.01: target.z+=1.
		camera.look_at(target)
	camera.fov=clampf(float(evidence.get("fov",camera.fov)),12.,controls.MAX_FOV)
	seek(match_,float(evidence.get("clock",0.0)))

func drill_rep_count(history: Array) -> int:
	return history.size()+int(current.size() >= 2)

func open_drill_rep(match_: Node3D, history: Array, rep: int, autoplay: bool) -> bool:
	if rep < 0 or rep >= drill_rep_count(history): return false
	var selected: Array[Dictionary] = history[rep] if rep < history.size() else current
	if active: toggle(match_,true)
	toggle(match_,true,selected)
	if not active: return false
	playing = autoplay
	if not autoplay: seek(match_,duration())
	return true

func bake_actor(match_: Node3D, actor_index: int, title: String, contact_frame := -1, include_ball := false) -> Animation:
	return bake_recorded_actor(match_.players[actor_index],actor_index,title,contact_frame,include_ball)

func bake_recorded_actor(actor: Node3D, actor_index: int, title: String, contact_frame: int, include_ball: bool) -> Animation:
	var start: Transform3D = frames[0].actors[actor_index].root
	var rig_to_actor: Transform3D = actor.global_transform.affine_inverse()*actor.skeleton.global_transform
	var root_bone: int = actor.skeleton.find_bone("root")
	var sample := func(time: float) -> Array[Transform3D]:
		var capture: Dictionary = frames[mini(roundi(time*60.0),frames.size()-1)].actors[actor_index]
		var pose: Array[Transform3D] = []
		pose.assign(capture.bones)
		pose[root_bone] = rig_to_actor.affine_inverse()*start.affine_inverse()*capture.root*rig_to_actor*pose[root_bone]
		return pose
	var clip: Animation = actor.get_pose_author().bake({"name":title,"duration":duration(),
		"contact_time":float(frames[index if contact_frame < 0 else contact_frame].time)-float(frames[0].time)},sample)
	clip.loop_mode = Animation.LOOP_NONE
	clip.set_meta("editor_group","Both Arms")
	clip.set_meta("editor_start",actor.get_parent().to_global(start.origin))
	clip.set_meta("editor_initial_frame",index)
	if include_ball:
		var world_start: Transform3D = actor.get_parent().global_transform*start
		clip.set_meta("editor_rig_world",world_start*rig_to_actor)
		clip.set_meta("editor_yaw",world_start.basis.get_euler().y)
		clip.set_meta("editor_height_cm",actor.height_cm)
		var samples: Array[Transform3D] = []
		for frame in frames: samples.append(frame.ball)
		clip.set_meta("editor_ball_frames",samples)
	return clip
