extends Node3D

const Profile = preload("res://scripts/player_profile.gd")
const FOREARM_PLATFORM := "straight_pass_02"
var reception_steps: RefCounted
const ForearmReach = preload("res://scripts/forearm_reach_pose.gd")
const ForwardDive = preload("res://scripts/forward_reception_dive.gd")
const SideKneeSlide = preload("res://scripts/side_knee_slide.gd")
const PassRecipes = preload("res://scripts/pass_recipe_library.gd")

var stamina := preload("res://scripts/player_stamina.gd").new()
var attributes: Dictionary = Profile.clean({})
var base_attributes: Dictionary = attributes.duplicate(true)
var kit_material: StandardMaterial3D
var pose_author: RefCounted
@export var team_color := Color("2c8fe5")
@export var player_number := 1
var display_name := "Player"
var body_skin:StandardMaterial3D
static var eye_material: ShaderMaterial
var height_cm: float = Profile.DEFAULTS.height_cm
var handedness := "Right"
var mirror_animation := false
var reflection := Node3D.new()
var model_rest_scale := Vector3.ONE
var model: Node3D
var skeleton: Skeleton3D
var animator: AnimationPlayer
var animation_slots := {"idle":"volleyball/goalkeeper_idle","run":"base/Jog_Fwd","jump":"base/Jump_Start","land":"base/Jump_Land"}

func watch_ball(target: Node3D) -> void:
	var gaze := skeleton.get_node_or_null("BallGaze")
	if gaze == null:
		gaze=preload("res://scripts/ball_gaze.gd").new()
		gaze.name="BallGaze"
		skeleton.add_child(gaze)
	gaze.target=target

func _ready() -> void:
	set_height_cm(height_cm)
	add_child(preload("res://scripts/player_direction_arrows.gd").new())
	model = preload("res://assets/characters/base/Superhero_Male_FullBody.gltf").instantiate()
	reflection.name = "AnimationReflection"
	add_child(reflection)
	reflection.add_child(model)
	set_animation_mirror(mirror_animation)
	model_rest_scale=model.scale
	skeleton = model.find_child("Skeleton3D",true,false)
	apply_measurements()
	for side in ["l","r"]:
		visual_arm_bones.append(Vector2i(skeleton.find_bone("upperarm_"+side),skeleton.find_bone("lowerarm_"+side)))
		var leg := Vector4i(skeleton.find_bone("thigh_"+side),skeleton.find_bone("calf_"+side),skeleton.find_bone("foot_"+side),skeleton.find_bone("ball_"+side))
		visual_leg_bones.append(leg)
		if leg.w>=0:
			var ankle := skeleton.get_bone_global_rest(leg.z).origin
			neutral_calf_angle[visual_leg_bones.size()-1]=(skeleton.get_bone_global_rest(leg.y).origin-ankle).angle_to(skeleton.get_bone_global_rest(leg.w).origin-ankle)
	skeleton.add_child(preload("res://scripts/player_arm_clearance.gd").new())
	for mesh: MeshInstance3D in skeleton.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(surface)
			if original == null: continue
			var skin := original.duplicate() as StandardMaterial3D
			if mirror_animation: skin.cull_mode = BaseMaterial3D.CULL_DISABLED
			skin.roughness = 0.85
			skin.metallic_specular = 0.2
			if skin.resource_name=="MI_Hair_1":
				skin.albedo_color=Color("503d31")
			if skin.resource_name=="MI_Eyes":
				if eye_material==null:
					eye_material=ShaderMaterial.new()
					eye_material.shader=preload("res://assets/gym/athlete_eye.gdshader")
					eye_material.set_shader_parameter("eye_atlas",preload("res://assets/characters/base/T_Eye_Brown.png"))
				mesh.set_surface_override_material(surface,eye_material)
				continue
			if skin.resource_name.begins_with("MI_Superhero"):
				skin.normal_enabled=true
				skin.normal_texture=preload("res://assets/characters/base/T_Superhero_Male_Normal.png")
				body_skin=skin
				skin.normal_scale=.65
				skin.roughness_texture=preload("res://assets/characters/base/T_Superhero_Male_Roughness.png")
				# The imported ORM map packs roughness into green; red is solid white.
				skin.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
				skin.roughness=.88
				skin.metallic_specular=.43
				skin.subsurf_scatter_enabled=true
				skin.subsurf_scatter_skin_mode=true
				skin.subsurf_scatter_strength=.18
				mesh.mesh = preload("res://assets/characters/volleyball/body.res")
				skin.albedo_texture = preload("res://assets/characters/base/T_Superhero_Male_Light.png")
				var outfit := MeshInstance3D.new()
				outfit.mesh = preload("res://assets/characters/volleyball/outfit.res")
				outfit.skin = mesh.skin
				skeleton.add_child(outfit)
				outfit.skeleton = outfit.get_path_to(skeleton)
				for slot in outfit.mesh.get_surface_count():
					var cloth := StandardMaterial3D.new()
					cloth.albedo_color = team_color if slot == 0 else Color("26333e")
					if slot == 2: cloth.albedo_color = Color("c5c9cc")
					if slot == 0: kit_material = cloth
					cloth.roughness = 0.9
					cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
					outfit.set_surface_override_material(slot,cloth)
			mesh.set_surface_override_material(surface,skin)
	animator = AnimationPlayer.new()
	animator.name = "AnimationPlayer"
	model.add_child(animator)
	# Playback state lives on the player. Only edited tracks need a private copy.
	animator.add_animation_library("base",preload("res://assets/animations/UAL1_Standard.glb"))
	var volleyball := AnimationLibrary.new()
	volleyball.add_animation("goalkeeper_idle",preload("res://assets/animations/goalkeeper_idle.tres"))
	volleyball.add_animation("slow_jog",preload("res://assets/animations/slow_jog.tres"))
	animator.add_animation_library("volleyball",volleyball)
	play_action("idle")
	animator.advance(float(player_number)*0.31)

func editable_animation(path: String) -> Animation:
	var library_name := path.get_slice("/",0)
	var clip_name := path.get_slice("/",1)
	var library := animator.get_animation_library(library_name)
	if library == preload("res://assets/animations/UAL1_Standard.glb"):
		var private_library := AnimationLibrary.new()
		for clip in library.get_animation_list():
			private_library.add_animation(clip,library.get_animation(clip))
		animator.remove_animation_library(library_name)
		animator.add_animation_library(library_name,private_library)
		library=private_library
	var copy:Animation=library.get_animation(clip_name).duplicate(true)
	library.remove_animation(clip_name)
	library.add_animation(clip_name,copy)
	return copy

var blocker_reads := {}

func block_read(opponent: Node3D) -> RefCounted:
	var id := opponent.get_instance_id()
	if not blocker_reads.has(id): blocker_reads[id]=preload("res://scripts/block_shot_read.gd").new()
	return blocker_reads[id]

func backpedaling(velocity: Vector3) -> bool:
	var travel := velocity.slide(Vector3.UP)
	return travel.length()>.22 and travel.normalized().dot(basis.z.normalized())<-.5

func play_travel_gait(velocity: Vector3) -> void:
	if backpedaling(velocity):
		var speed := velocity.slide(Vector3.UP).length()
		var jogging := animator.current_animation=="volleyball/slow_jog"
		var walking := speed<(1.60 if jogging else 1.95)
		var clip := "base/Walk" if walking else "volleyball/slow_jog"
		animator.play(clip,.13,-clampf(speed/(1.45 if walking else 2.65),.45,1.8),true)
	else: play_ground_gait(velocity.length())

func play_ground_gait(speed: float) -> void:
	var walking := animator.current_animation=="base/Walk"
	var jogging := animator.current_animation=="volleyball/slow_jog"
	if speed<(.035 if walking else .075): play_action("idle")
	elif speed<(1.55 if jogging else 1.95):
		animator.play("base/Walk",.20,clampf(speed/1.45,.24,1.25))
	elif speed<(3.05 if animator.current_animation==animation_slots.get("run","run") else 3.35):
		play_action("volleyball/slow_jog",.22)
	elif speed<(4.55 if animator.current_animation=="base/Sprint" else 4.85):
		play_action("run",.22)
	else: play_action("base/Sprint",.20)

func reset_ready_idle() -> void:
	animator.stop(true)
	animator.speed_scale = 1.
	play_action("idle",0.)
	animator.seek(0.,true)

func effective_rating(skill: String) -> float:
	return float(attributes.get(skill,65))*stamina.effectiveness()

func reaction_seconds() -> float:
	return lerpf(.24,.06,clampf(effective_rating("Reflexes")/100.,0.,1.))

func reachable_set(origin: Vector3, requested: Vector3, airborne := false, velocity_at_contact := Vector3.ZERO, flight_seconds := 0., range_scale := 1.) -> Vector3:
	var distance_limit := lerpf(5.,13.,float(attributes.get("Strength",65))/100.)*stamina.effectiveness()
	if airborne: distance_limit*=.77
	var carry := velocity_at_contact.slide(Vector3.UP)*.22*flight_seconds if airborne else Vector3.ZERO
	var correction := carry*clampf(effective_rating("Hand setting")/100.,0.,1.)
	# Only the push supplied by the arms is strength-limited.
	var horizontal := ((requested-origin).slide(Vector3.UP)-correction).limit_length(distance_limit*range_scale)+carry
	return Vector3(origin.x+horizontal.x,requested.y,origin.z+horizontal.z)

func play_action(action: String, blend := 0.15) -> void:
	if action == "forearm" and not animation_slots.has(action):
		PassRecipes.refresh()
		var platform := PassRecipes.clip(self,FOREARM_PLATFORM)
		if platform != null: install_custom(platform,action,false)
		return
	var clip: String = animation_slots.get(action,action)
	if animator.current_animation==clip and animator.is_playing(): return
	if animator.has_animation(clip): animator.play(clip,blend)

func install_custom(resource: Resource, slot := "idle", save := true) -> bool:
	var library := AnimationLibrary.new()
	if resource is Animation:
		library.add_animation("clip",resource.duplicate(true))
	elif resource is AnimationLibrary:
		library = resource.duplicate(true)
	else: return false
	if library.get_animation_list().is_empty(): return false
	var key := "custom_"+slot
	if animator.has_animation_library(key): animator.remove_animation_library(key)
	animator.add_animation_library(key,library)
	animation_slots[slot] = key+"/"+str(library.get_animation_list()[0])
	if save:
		DirAccess.make_dir_recursive_absolute("user://animations")
		ResourceSaver.save(library,"user://animations/%s_%s.tres" % [name,slot])
	play_action(slot)
	return true

func apply_profile(profile: Dictionary) -> void:
	var values := Profile.clean(profile)
	apply_build(values)
	refresh_kit()
	display_name = values.name

var inspires_teammates:=false
var reflex_slowdown:=false
var chest_dig_enabled:=false

func apply_build(values: Dictionary) -> void:
	base_attributes=values.duplicate(true)
	attributes = values.duplicate()
	inspires_teammates=Profile.Perks.active(attributes,"Endurance")
	reflex_slowdown=Profile.Perks.active(attributes,"Reflexes")
	chest_dig_enabled=Profile.Perks.active(attributes,"Athleticism")
	var rules:=Profile.build_rules(values)
	for stat in Profile.RATINGS: attributes[stat]=Profile.effective_skill(values,stat,rules)
	if body_skin:
		body_skin.normal_scale=lerpf(.24,.80,smoothstep(30.,95.,float(values.Athleticism)))
		if has_meta("underlayer_material"):
			get_meta("underlayer_material").set_shader_parameter("skin_normal_strength",body_skin.normal_scale)
	stamina.set_ratings(attributes.Stamina,attributes.Endurance)
	set_height_cm(values.height_cm)
	apply_measurements()
	handedness = values.handedness
	set_animation_mirror(handedness=="Left")

func set_animation_mirror(left:bool) -> void:
	mirror_animation=left
	reflection.basis=Basis.from_scale(Vector3(-1. if left else 1.,1.,1.))
	if shirt_fabric: shirt_fabric.set_shader_parameter("mirror_print",left)
	if shorts_fabric: shorts_fabric.set_shader_parameter("mirror_print",left)

var surname_print:SubViewport
var surname_label:Label

func refresh_surname_print() -> void:
	var surname:=str(attributes.get("last_name","")).strip_edges()
	if surname.is_empty():
		var words:=str(attributes.get("name","")).split(" ",false)
		if not words.is_empty(): surname=words[-1]
	surname=surname.to_upper()
	if surname.is_empty():
		shirt_fabric.set_shader_parameter("has_surname",false)
		return
	if not surname_print:
		surname_print=SubViewport.new()
		surname_print.size=Vector2i(384,64)
		surname_print.disable_3d=true
		surname_print.transparent_bg=true
		surname_print.gui_disable_input=true
		add_child(surname_print)
		surname_label=Label.new()
		surname_print.add_child(surname_label)
		surname_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		surname_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		surname_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if surname_label.text!=surname:
		var font:=surname_label.get_theme_font("font")
		var width:=font.get_string_size(surname,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x
		surname_label.add_theme_font_size_override("font_size",clampi(floori(48.*368./maxf(width,1.)),1,48))
		surname_label.text=surname
		surname_print.render_target_update_mode=SubViewport.UPDATE_ONCE
	shirt_fabric.set_shader_parameter("surname_print",surname_print.get_texture())
	shirt_fabric.set_shader_parameter("has_surname",true)

func refresh_kit() -> void:
	preload("res://scripts/player_face.gd").apply(self)
	var tint:Color=Profile.SKIN_TONES[attributes.get("Skin tone","Light")]
	if body_skin: body_skin.albedo_color=tint
	if leg_skin: leg_skin.set_shader_parameter("skin_tint",tint)
	if has_meta("underlayer_material"): get_meta("underlayer_material").set_shader_parameter("skin_tint",tint)
	if has_meta("kit_scalp"):
		preload("res://scripts/practice_kit.gd").style_hair(self,get_meta("kit_scalp"),get_meta("kit_variant",0))
		preload("res://scripts/practice_kit.gd").apply_team_middle_tape(self)
		preload("res://scripts/player_kit_choices.gd").apply(self)
		preload("res://scripts/practice_kit.gd").apply_hand_tape(self)
	if beard_material:
		beard_material.set_shader_parameter("beard_style",{"Stubble":1,"Goatee":3,"Short beard":4}.get(attributes.Beard,0))
		beard_material.set_shader_parameter("stache",{"Trimmed":1,"Full":2}.get(attributes.Moustache,0))
		beard_material.set_shader_parameter("beard_tone",Profile.HAIR_COLORS[attributes["Facial hair color"]])
	var number:=int(attributes.get("jersey_number",502+int(get_meta("kit_variant",0))))
	if shirt_fabric and number!=get_meta("school_jersey_number",-1):
		set_meta("school_jersey_number",number)
		var print_number := preload("res://scripts/practice_kit.gd").number_texture(number)
		shirt_fabric.set_shader_parameter("lettering",print_number)
		if shorts_fabric: shorts_fabric.set_shader_parameter("leg_number",print_number)
	if shirt_fabric:
		if not shirt_fabric.get_shader_parameter("jacket"): refresh_surname_print()
		var old_match_fit:bool=has_meta("match_uniform") and not CareerSession.athlete_id.is_empty() and attributes.get("scouting_id","")=="career:"+CareerSession.athlete_id
		shirt_fabric.set_shader_parameter("hem_shift",0. if old_match_fit else {"Short":.052,"Long":-.065}.get(attributes["Jersey length"],0.))
		shirt_fabric.set_shader_parameter("tucked",not old_match_fit and attributes["Jersey fit"]=="Tucked")
		var sponsored := attributes.has("sponsor_mark")
		shirt_fabric.set_shader_parameter("has_sponsor",sponsored)
		if sponsored:
			var mark := preload("res://scripts/club_emblem.gd").texture(attributes.sponsor_mark,attributes.sponsor_color)
			shirt_fabric.set_shader_parameter("sponsor_crest",mark)
	if leg_skin:
		for key in ["Ankle support","Knee support"]:
			leg_skin.set_shader_parameter("ankle_support" if key=="Ankle support" else "knee_support",Profile.KIT_CHOICES[key].find(attributes[key]))

func set_height_cm(value: float) -> void:
	height_cm = value
	scale = Vector3.ONE*(height_cm/180.0)

func apply_measurements() -> void:
	if skeleton==null: return
	var shape := skeleton.get_node_or_null("Measurements")
	if not attributes.has("jersey_number") and not has_meta("scenario_measurements"):
		if shape: shape.active=false
		model.scale=model_rest_scale
		return
	if shape==null:
		shape=preload("res://scripts/athlete_measurements.gd").new()
		shape.name="Measurements"
		skeleton.add_child(shape)
		skeleton.move_child(shape,0)
	var build := clampf(pow(float(attributes.weight_lb)/165.,.30),.84,1.18)
	var muscle:=lerpf(.83,1.04,smoothstep(30.,95.,float(attributes.Athleticism)))
	model.scale=model_rest_scale*Vector3(build*muscle,1.,build*muscle)
	shape.configure(attributes)

func get_pose_author() -> RefCounted:
	if pose_author == null:
		pose_author = preload("res://tools/animation_author.gd").new(skeleton,preload("res://assets/animations/goalkeeper_idle.tres"))
	return pose_author

func animation_side(side: String) -> String:
	return ("r" if side == "l" else "l") if mirror_animation else side

func pose_leave_ball(seconds: float) -> void:
	var weight := smoothstep(0.,.22,seconds)
	if weight<=0.: return
	var author := get_pose_author()
	var pose: Array=[]
	for i in skeleton.get_bone_count(): pose.append(skeleton.get_bone_pose(i))
	for side in ["l","r"]:
		var upper := "upperarm_"+str(side)
		var lower := "lowerarm_"+str(side)
		var hand := "hand_"+str(side)
		var shoulder: Vector3=author.point(pose,upper)
		var elbow: Vector3=author.point(pose,lower)
		var length := shoulder.distance_to(elbow)+elbow.distance_to(author.point(pose,hand))
		var outward := signf(shoulder.x-author.point(pose,"pelvis").x)
		var direction := Vector3(outward,.19,.13).normalized()
		author.limb(pose,upper,lower,hand,shoulder+direction*length*.96,Vector3(0,-1,0),weight)
		for joint in [upper,lower]:
			var bone := skeleton.find_bone(joint)
			skeleton.set_bone_pose_rotation(bone,pose[bone].basis.get_rotation_quaternion())

func pose_set_call(option: int, middle_31: bool, weight: float) -> void:
	var author := get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.ARMS)
	var waist: Vector3=author.point(pose,"pelvis")
	var unit := 1./skeleton.global_basis.y.length()
	for side in ["l","r"]:
		var across := 1. if side=="l" else -1.
		var at := waist+Vector3(across*.085,.12 if side=="l" else .07,.17)*unit
		author.limb(pose,"upperarm_"+side,"lowerarm_"+side,"hand_"+side,at,Vector3(across,-.45,-.35),weight)
		for joint in ["upperarm_","lowerarm_","hand_"]:
			var bone := skeleton.find_bone(joint+side)
			skeleton.set_bone_pose_rotation(bone,pose[bone].basis.get_rotation_quaternion())
	var fingers := ["index","middle","ring","pinky"]
	for i in fingers.size():
		var extended := i<option+1
		for segment in ["01","02","03"]:
			var bone := skeleton.find_bone(fingers[i]+"_"+segment+"_r")
			if bone<0: continue
			var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			var curl := .08 if extended else .95
			skeleton.set_bone_pose_rotation(bone,skeleton.get_bone_pose_rotation(bone).slerp(rest*Quaternion(Vector3.RIGHT,curl),weight))
	var thumb := skeleton.find_bone("thumb_02_r")
	if thumb>=0: skeleton.set_bone_pose_rotation(thumb,skeleton.get_bone_rest(thumb).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,(.12 if middle_31 else .85)*weight))
	if shirt_fabric: shirt_fabric.set_shader_parameter("signal_lift",weight)

func pose_pin_draw(weight: float) -> void:
	var rig: Skeleton3D=skeleton
	var author := get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.ARMS)
	for arm in ["upperarm_l","upperarm_r"]:
		author.rotate_world(pose,arm,Vector3.RIGHT,.95*weight)
		var bone := rig.find_bone(arm)
		rig.set_bone_pose_rotation(bone,pose[bone].basis.get_rotation_quaternion())

func pose_high_five(world_point:Vector3,weight:float) -> void:
	var author:=get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.RIGHT_ARM)
	author.limb(pose,"upperarm_r","lowerarm_r","hand_r",skeleton.to_local(world_point),Vector3(-.65,-.3,0.),weight)
	for joint in ["upperarm_r","lowerarm_r","hand_r"]:
		var bone:=skeleton.find_bone(joint)
		skeleton.set_bone_pose_rotation(bone,pose[bone].basis.get_rotation_quaternion())

func pose_setter_signal(call:int) -> void:
	if shirt_fabric: shirt_fabric.set_shader_parameter("signal_lift",1.)
	var rig:=skeleton
	if animator.current_animation!="": animator.seek(animator.current_animation_position,true)
	var author:=get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.ARMS)
	var chest: Vector3=author.point(pose,"spine_02")
	var scale_:float=rig.global_basis.y.length()
	var shirt := chest+Vector3(-.18,-.13,.19)/scale_
	var signal_hand := chest+Vector3(.08,-.16,.15)/scale_
	author.limb(pose,"upperarm_l","lowerarm_l","hand_l",shirt,Vector3(.7,-.65,0.),1.)
	author.limb(pose,"upperarm_r","lowerarm_r","hand_r",signal_hand,Vector3(-.7,-.65,0.),1.)
	for part in ["upperarm_l","lowerarm_l","hand_l","upperarm_r","lowerarm_r","hand_r"]:
		var bone:=rig.find_bone(part)
		rig.set_bone_pose_rotation(bone,pose[bone].basis.get_rotation_quaternion())
	var extended: Array = [["index","middle","ring","pinky"],["index"],["index","middle","ring"],["thumb","pinky"],["index","middle"]][call]
	for digit in ["thumb","index","middle","ring","pinky"]:
		for joint in 3:
			var bone:=rig.find_bone("%s_%02d_r"%[digit,joint+1])
			if bone<0: continue
			var angle:=.06 if digit in extended else lerpf(.92,.65,float(joint)/2.)
			var rest:=rig.get_bone_rest(bone).basis.get_rotation_quaternion()
			rig.set_bone_pose_rotation(bone,rest*Quaternion(Vector3.RIGHT,angle))

func pose_hands_on_knees(weight: float) -> void:
	var rig: Skeleton3D = skeleton
	var author: RefCounted = get_pose_author()
	var pose:Array=author.read_chains(author.PoseChains.ARMS_AND_LEGS)
	var scale_: float = rig.global_basis.y.length()
	for side in ["l","r"]:
		var thigh: Vector3 = author.point(pose,"thigh_"+side)
		var knee: Vector3 = author.point(pose,"calf_"+side)
		var outward := 1.0 if side == "l" else -1.0
		var target := thigh.lerp(knee,0.82)+Vector3(outward*0.04,0.035,0.075)/scale_
		author.limb(pose,"upperarm_"+side,"lowerarm_"+side,"hand_"+side,target,
			Vector3(outward*0.6,-0.4,-0.2),weight*0.85)
		for name_ in ["upperarm_","lowerarm_","hand_"]:
			var bone := rig.find_bone(name_+side)
			rig.set_bone_pose_rotation(bone,pose[bone].basis.get_rotation_quaternion())

func pose_reception_reach(step: Vector3, travel: Vector3, weight: float, progress: float, ready: Array[Transform3D], reach: Dictionary, knee_slide: bool, direction: int, contact: Vector3) -> void:
	if knee_slide:
		if mirror_animation:
			step.x = -step.x
			travel.x = -travel.x
			reach = reach.duplicate()
			reach.lead = animation_side(reach.lead)
		ForearmReach.sample(skeleton,get_pose_author(),step,travel,weight,progress,ready,reach,true,direction,contact)
		return
	if reception_steps == null:
		reception_steps = preload("res://scripts/right_side_steps.gd").new(self)
	var lateral := bool(reach.get("side_lunge",false)) or absf(step.x)>absf(step.z)
	var left: bool = step.x>0.0 if lateral else reach.get("lead","r")=="l"
	reception_steps.apply_reception_plant(lateral,reach.get("tier",1)>=2,left!=mirror_animation,progress,weight)

func pose_reception_dive(ready: Array[Transform3D], clasp: Array[Transform3D], start: Vector3, heading: Vector3, time: float, ball_point: Vector3, release_time: float, pancake := false, travel_scale := 1.0, track_platform := false, wide_arm := "", slide_heading := Vector3.ZERO, yaw_limit := Vector2.INF) -> void:
	ForwardDive.sample(self,get_pose_author(),ready,clasp,start,heading,time,ball_point,release_time,pancake,travel_scale,track_platform,wide_arm,slide_heading,yaw_limit)

func pose_reception_knee_slide(from_pose: Array[Transform3D], ready: Array[Transform3D], start: Vector3, side: String, time: float, contact: Dictionary) -> void:
	SideKneeSlide.sample(self,get_pose_author(),from_pose,ready,start,side,time,contact)

var shorts_fabric: ShaderMaterial
var hair_material: ShaderMaterial
var hair_mount: Node3D
const HAIR_GUIDES := [Vector3(-.08,.18,0),Vector3(.08,.18,0),Vector3(0,.18,.08),Vector3(0,.18,-.09)]
var hair_anchors := PackedVector3Array()
var hair_offsets := PackedVector3Array()
var hair_speeds := PackedVector3Array()
var hair_length := .04

func update_hair(dt: float) -> void:
	if hair_anchors.is_empty():
		hair_offsets.resize(4)
		hair_speeds.resize(4)
		hair_offsets.fill(Vector3.ZERO)
		hair_speeds.fill(Vector3.ZERO)
		for guide: Vector3 in HAIR_GUIDES: hair_anchors.append(hair_mount.to_global(guide))
	var local_basis := hair_mount.global_basis.inverse()
	# Longer cuts swing farther and settle more slowly after a plant.
	var length_mix := smoothstep(.022,.076,hair_length)
	var stiffness := lerpf(540.,175.,length_mix)
	var damping := lerpf(33.,14.,length_mix)
	var steps := maxi(1,ceili(minf(dt,.12)*120.))
	var h := minf(dt,.12)/steps
	for i in HAIR_GUIDES.size():
		var anchor := hair_mount.to_global(HAIR_GUIDES[i])
		var shift := anchor-hair_anchors[i]
		hair_anchors[i]=anchor
		if shift.length()>.45:
			hair_offsets[i]=Vector3.ZERO
			hair_speeds[i]=Vector3.ZERO
		else:
			var wind_force := fabric_airflow*hair_length*(12.+3.*sin(fabric_time*2.2+i))
			for j in steps:
				# The head moves the roots immediately. Unsupported tips
				# retain world-space inertia before the lock springs back.
				hair_offsets[i]-=shift/steps
				hair_speeds[i]+=wind_force*h
				hair_speeds[i]+=(-hair_offsets[i]*(stiffness+i*9.)-hair_speeds[i]*damping)*h
				hair_offsets[i]=(hair_offsets[i]+hair_speeds[i]*h).limit_length(hair_length*.58)
		hair_material.set_shader_parameter("guide_"+str(i),local_basis*hair_offsets[i])

var jersey_materials: Array[ShaderMaterial]=[]
var jersey_origin := Vector3.ZERO
var jersey_speed := 0.
var dressed_surface := preload("res://scripts/dressed_contact.gd").new()
var hem_cloth: RefCounted
var beard_material: ShaderMaterial
var shirt_fabric: ShaderMaterial
var leg_skin: ShaderMaterial
var exertion_total := 0.0
var exertion_sample := 0.0
var dampness := 0.0
@export var fabric_airflow := Vector3(.48,0,.15)
var fabric_interval := 0.
var fabric_elapsed := 0.
var fabric_until_update := 0.
var visual_arm_bones: Array[Vector2i] = []
var visual_leg_bones: Array[Vector4i] = []
var neutral_calf_angle := Vector2.ZERO
var fabric_time := 0.
var cloth_offset := Vector3.ZERO
var cloth_velocity := Vector3.ZERO
var cloth_root_velocity := Vector3.ZERO
var cloth_sampled := false

const MAX_LIVE_TURN := 5.24 # radians per second (300 degrees)
var turn_replay: Object
var last_live_yaw := INF
var last_live_reflected := false
var turn_goal := 0.
var fabric_replay_clock := -INF
var replay_cloth := Vector4(0.,0.,0.,-1.)

func limit_live_turns(replay_controller: Object) -> void:
	turn_replay=replay_controller
	process_priority=49 # after gameplay steering, before replay capture

func step_live_turn(dt: float) -> void:
	if is_instance_valid(turn_replay):
		if turn_replay.active or not is_visible_in_tree():
			last_live_yaw=INF
		else:
			# A mirrored receive has a negative basis determinant. Euler yaw can
			# describe its backward axis, so follow the actual forward column.
			var pose_basis := basis
			var facing := pose_basis.z
			var yaw := atan2(facing.x,facing.z)
			var reflected := pose_basis.determinant()<0.
			if not is_finite(last_live_yaw):
				last_live_yaw=yaw
				turn_goal=yaw
			else:
				if reflected!=last_live_reflected or absf(angle_difference(last_live_yaw,yaw))>.00001: turn_goal=yaw
				last_live_yaw=rotate_toward(last_live_yaw,turn_goal,MAX_LIVE_TURN*minf(dt,1./30.))
				var correction := angle_difference(yaw,last_live_yaw)
				if absf(correction)>.00001: basis=Basis(Vector3.UP,correction)*pose_basis
			last_live_reflected=reflected

func _process(dt: float) -> void:
	InteractionTrace.begin_work()
	measured_player_visuals(dt)
	InteractionTrace.end_work("player_visuals")

func measured_player_visuals(dt: float) -> void:
	if jersey_materials.is_empty() or dt<=0. or not is_visible_in_tree(): return
	if is_instance_valid(turn_replay) and turn_replay.active:
		var replay_time:float=turn_replay.clock
		if is_equal_approx(fabric_replay_clock,replay_time): return
		if not is_finite(fabric_replay_clock) or replay_time<fabric_replay_clock or replay_time-fabric_replay_clock>.10:
			reset_fabric_history()
		fabric_replay_clock=replay_time
		if not turn_replay.playing: fabric_until_update=0.
	else:
		if is_finite(fabric_replay_clock): reset_fabric_history()
		fabric_replay_clock=-INF
	fabric_elapsed+=dt
	fabric_until_update-=dt
	if fabric_until_update>0.: return
	var interval := fabric_interval
	var detailed:=true
	var camera:=get_viewport().get_camera_3d()
	if camera and not is_finite(fabric_replay_clock):
		var center:=global_position+Vector3.UP
		var distance:=camera.global_position.distance_squared_to(center)
		var visible_to_camera:=camera.is_position_in_frustum(center)
		if is_instance_valid(turn_replay):
			detailed=visible_to_camera and distance<36.
			interval=maxf(interval,.07 if detailed else .14)
		if not visible_to_camera: interval=maxf(interval,.25)
		elif distance>100.: interval=maxf(interval,.08)
		elif distance>25.: interval=maxf(interval,.04)
	if interval>0.:
		fabric_until_update=maxf(0.,interval+maxf(-dt,fabric_until_update))
	dt=fabric_elapsed
	fabric_elapsed=0.
	fabric_time+=dt
	var gust := .77+.23*sin(fabric_time*1.7+global_position.x*.6)
	var air := fabric_airflow*gust
	if detailed and hem_cloth and (not camera or camera.global_position.distance_squared_to(global_position+Vector3.UP)<20.): hem_cloth.update(skeleton,shirt_fabric,dt,air)
	if detailed and shirt_fabric:
		var tension := Vector2.ZERO
		for i in 2:
			var arm := visual_arm_bones[i]
			var shoulder := skeleton.get_bone_global_pose(arm.x).origin
			var elbow := skeleton.get_bone_global_pose(arm.y).origin
			tension[i]=smoothstep(-.82,.20,(elbow-shoulder).normalized().y)
		shirt_fabric.set_shader_parameter("arm_lift",tension)
	if detailed and leg_skin:
		var flex := Vector2.ZERO
		var calf_load := Vector2.ZERO
		var stride := Vector2.ZERO
		for i in 2:
			var leg := visual_leg_bones[i]
			var hip := skeleton.get_bone_global_pose(leg.x).origin
			var knee := skeleton.get_bone_global_pose(leg.y).origin
			var ankle := skeleton.get_bone_global_pose(leg.z).origin
			stride[i]=smoothstep(.08,.85,absf((knee-hip).normalized().z))
			flex[i]=smoothstep(.12,1.65,(knee-hip).angle_to(ankle-knee))
			if leg.w>=0:
				var toe := skeleton.get_bone_global_pose(leg.w).origin
				calf_load[i]=smoothstep(.025,.53,(knee-ankle).angle_to(toe-ankle)-neutral_calf_angle[i])
		if shorts_fabric: shorts_fabric.set_shader_parameter("stride",stride)
		leg_skin.set_shader_parameter("calf_load",calf_load)
		leg_skin.set_shader_parameter("knee_flex",flex)
	if detailed and hair_material and hair_mount:
		update_hair(dt)
	var displacement := global_position-jersey_origin
	var travel := displacement.length()
	if shirt_fabric:
		var work := maxf(0.,exertion_total-exertion_sample)*.004
		if travel<1.: work+=travel*.0017
		exertion_sample=exertion_total
		dampness=clampf(dampness+work-dt*.00012,0.,1.)
		shirt_fabric.set_shader_parameter("dampness",dampness)
	var speed := clampf(travel/dt/6.2,0.,1.) if travel<1. else 0.
	if is_finite(fabric_replay_clock) and replay_cloth.w>=0.:
		cloth_offset=Vector3(replay_cloth.x,replay_cloth.y,replay_cloth.z)
		jersey_speed=replay_cloth.w
	else:
		update_cloth_motion(dt,air,displacement)
		jersey_speed=lerpf(jersey_speed,speed,1.-exp(-dt*(12. if speed>jersey_speed else 5.)))
	jersey_origin=global_position
	for material in jersey_materials:
		material.set_shader_parameter("motion",jersey_speed)
		material.set_shader_parameter("inertia",cloth_offset)

func reset_fabric_history() -> void:
	jersey_origin=global_position
	cloth_sampled=false
	fabric_elapsed=0.
	hair_anchors.clear()
	if hem_cloth: hem_cloth.last_center=Vector3.INF

func update_cloth_motion(dt:float,air:Vector3,displacement:Vector3) -> void:
	# Live motion and replay share this visual spring. A discontinuous sample
	# starts it at rest instead of throwing fabric on a reset or a replay seek.
	if not cloth_sampled or dt>.15 or displacement.length()>maxf(.18,14.*dt):
		cloth_sampled=true
		cloth_root_velocity=Vector3.ZERO
		cloth_velocity=Vector3.ZERO
		cloth_offset=Vector3.ZERO
		return
	var measured:=displacement/dt
	var previous:=cloth_root_velocity
	cloth_root_velocity=previous.lerp(measured,1.-exp(-18.*dt))
	var acceleration:=((cloth_root_velocity-previous)/dt).limit_length(38.)
	# A plant changes the pull before the player has stopped moving. Landing
	# drives a short vertical compression with less travel than side sway.
	var drag_world:=(air-cloth_root_velocity)*.009-acceleration*.0019
	drag_world.y=clampf(drag_world.y*.58,-.033,.033)
	var drag:=(global_basis.orthonormalized().inverse()*drag_world).limit_length(.061)
	var steps := maxi(1,ceili(minf(dt,.10)*120.))
	var h := minf(dt,.10)/steps
	for i in steps:
		cloth_velocity+=((drag-cloth_offset)*190.-cloth_velocity*16.)*h
		cloth_offset=(cloth_offset+cloth_velocity*h).limit_length(.061)
