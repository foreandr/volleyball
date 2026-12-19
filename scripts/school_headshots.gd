extends Node

const Profile = preload("res://scripts/player_profile.gd")
const Kit = preload("res://scripts/practice_kit.gd")
const DIRECTORY := "user://school_headshots"
var textures := {}
var jobs: Array[Dictionary] = []
var busy := false
var lineup_studio:SubViewport
var lineup_actor:Node3D
var lineup_camera:Camera3D

func request_club(profile: Dictionary, club: Dictionary) -> Texture2D:
	if club.is_empty(): return request(profile)
	var jersey: Color = club.get("home_jersey",club.kit)
	return request(profile,0,jersey,false,StorySession.club_kit_accent(club.kit,jersey),str(club.get("mark","")),club.kit)

func request_agent(profile:Dictionary) -> Texture2D:
	var palette:=[Color("203249"),Color("363940"),Color("224742"),Color("492c3c")]
	return request(profile,0,palette[posmod(str(profile.name).hash(),palette.size())],false,Color.TRANSPARENT,"",Color.TRANSPARENT,true)

func request(values: Dictionary, variant := 0, color := Color("e97937"), full_length := false, accent:=Color.TRANSPARENT, mark:="", primary:=Color.TRANSPARENT, jacket:=false) -> Texture2D:
	var profile := Profile.clean(values)
	var key := (JSON.stringify(profile) + ("-jacket-v2" if jacket else "") + ("" if full_length else str(variant)) + color.to_html() + (mark+primary.to_html() if primary.a>0. else "") + (accent.to_html() if accent.a>0. else "") + ("-lineup-v3" if full_length else ("-club-v4" if not mark.is_empty() else "-build-v3")) + ("-captain" if not full_length and variant==Kit.SCHOOL_CAPTAIN_VARIANT else "")).sha256_text()
	if textures.has(key): return textures[key]
	var path := DIRECTORY.path_join(key + ".png")
	var texture := ImageTexture.new()
	textures[key] = texture
	if FileAccess.file_exists(path):
		var saved := Image.load_from_file(path)
		if saved != null and not saved.is_empty():
			texture.set_image(saved)
			return texture
	if DisplayServer.get_name() != "headless":
		jobs.append({"jacket":jacket,"mark":mark,"primary":primary,"accent":accent,"full_length":full_length,"profile":profile,"variant":variant,"color":color,"path":path,"texture":texture})
		if not busy:
			busy = true
			render_queue.call_deferred()
	return texture

func render_queue() -> void:
	DirAccess.make_dir_recursive_absolute(DIRECTORY)
	while not jobs.is_empty():
		var job: Dictionary = jobs.pop_front()
		if job.full_length:
			await render_lineup(job)
			continue
		var studio := SubViewport.new()
		studio.world_3d = World3D.new()
		studio.size = Vector2i(256,256)
		studio.transparent_bg = true
		add_child(studio)
		var environment := Environment.new()
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color("556978")
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color.WHITE
		environment.ambient_light_energy = 0.85
		studio.world_3d.environment = environment
		var actor := preload("res://scripts/volleyball_player.gd").new()
		actor.team_color = job.color
		studio.add_child(actor)
		actor.apply_profile(job.profile)
		Kit.apply(actor,job.jacket,job.variant,job.primary.a<=0.)
		actor.shirt_fabric.set_shader_parameter("club_accent",job.accent)
		if job.jacket: actor.shirt_fabric.set_shader_parameter("club_staff",true)
		if job.jacket or job.accent.a>0.: actor.shirt_fabric.set_shader_parameter("fabric",job.color)
		if job.primary.a>0.:
			Kit.match_uniform(actor,job.color,job.accent)
			if not job.mark.is_empty(): actor.shirt_fabric.set_shader_parameter("team_crest",preload("res://scripts/club_emblem.gd").texture(job.mark,job.primary))
		actor.play_action("base/Idle",0)
		actor.animator.advance(0)
		actor.animator.pause()
		var rig := actor.skeleton
		var head := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)
		var center := head - Vector3.UP * (.025 if job.jacket else .07)
		var camera := Camera3D.new()
		studio.add_child(camera)
		camera.position = center + Vector3.BACK * 1.4
		camera.look_at(center)
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = (.49 if job.jacket else .74) * actor.height_cm / 180.0
		var light := DirectionalLight3D.new()
		studio.add_child(light)
		light.rotation_degrees = Vector3(-22,18,0)
		studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var image:Image
		for frame in 45:
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if frame<2: continue
			image=studio.get_texture().get_image()
			if headshot_ready(image): break
		if not headshot_ready(image):
			studio.queue_free()
			if not job.get("retried",false):
				job.retried=true
				jobs.append(job)
			continue
		var backdrop:=Image.create_empty(256,256,false,Image.FORMAT_RGBA8)
		backdrop.fill(Color("556978"))
		image.convert(Image.FORMAT_RGBA8)
		backdrop.blend_rect(image,Rect2i(0,0,256,256),Vector2i.ZERO)
		image=backdrop
		job.texture.set_image(image)
		if image.save_png(job.path) != OK: push_error("Could not save school headshot.")
		studio.queue_free()
		await get_tree().process_frame
	busy = false


func headshot_ready(image:Image) -> bool:
	if image==null or image.is_empty(): return false
	for y in [100,180,224]:
		var filled:=0
		for x in range(64,192,4):
			if image.get_pixel(x,y).a>.5: filled+=1
		if filled<9: return false
	return true

func render_lineup(job:Dictionary) -> void:
	if not lineup_studio:
		lineup_studio=SubViewport.new()
		lineup_studio.world_3d=World3D.new()
		lineup_studio.size=Vector2i(160,224)
		lineup_studio.transparent_bg=true
		add_child(lineup_studio)
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-22,18,0)
		lineup_studio.add_child(light)
		var ambient:=Environment.new()
		ambient.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		ambient.ambient_light_color=Color.WHITE
		ambient.ambient_light_energy=.85
		lineup_studio.world_3d.environment=ambient
		lineup_actor=preload("res://scripts/volleyball_player.gd").new()
		lineup_studio.add_child(lineup_actor)
		Kit.apply(lineup_actor,false,0,false)
		lineup_actor.get_node("DirectionArrows").hide()
		lineup_camera=Camera3D.new()
		lineup_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		lineup_studio.add_child(lineup_camera)
	lineup_actor.team_color=job.color
	lineup_actor.apply_profile(job.profile)
	lineup_actor.shirt_fabric.set_shader_parameter("fabric",job.color)
	lineup_actor.shirt_fabric.set_shader_parameter("club_accent",job.accent)
	lineup_actor.play_action("base/Idle",0)
	lineup_actor.animator.advance(0)
	lineup_actor.animator.pause()
	var center:Vector3=Vector3.UP*lineup_actor.height_cm/200.
	lineup_camera.position=center+Vector3(.27,.04,3.)
	lineup_camera.look_at(center)
	lineup_camera.size=lineup_actor.height_cm/100.+.27
	# The first draw may contain only the rigid kit while skinned meshes and
	# shader pipelines finish preparing. Publish the assembled figure.
	lineup_studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var image:Image
	for frame in 45:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if frame<2: continue
		image=lineup_studio.get_texture().get_image()
		if complete_figure(image): break
	lineup_studio.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if not complete_figure(image):
		push_warning("Lineup portrait still loading for "+str(job.profile.name))
		if not job.get("retried",false):
			job.retried=true
			jobs.append(job)
		else:
			for key in textures:
				if textures[key]==job.texture:
					textures.erase(key)
					break
		return
	job.texture.set_image(image)
	if image.save_png(job.path)!=OK: push_error("Could not save lineup portrait.")
	await get_tree().process_frame

func complete_figure(image:Image) -> bool:
	if image==null or image.is_empty(): return false
	# Require a head, a filled upper torso, and legs within the fitted camera.
	for band in [Vector3i(21,52,14),Vector3i(61,100,27),Vector3i(137,192,14)]:
		var widest:=0
		for y in range(band.x,band.y,4):
			var filled:=0
			for x in range(24,136,2):
				if image.get_pixel(x,y).a>.50: filled+=2
			widest=maxi(widest,filled)
		if widest<band.z: return false
	return true
