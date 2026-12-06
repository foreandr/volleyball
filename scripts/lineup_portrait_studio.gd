extends SubViewport

const Player=preload("res://scripts/volleyball_player.gd")
const Kit=preload("res://scripts/practice_kit.gd")
const CELL:=Vector2i(160,232)
const HEIGHT:=2.42
var actors:Array[Node3D]=[]
var pending:Array[Dictionary]=[]
var elapsed:=0.0

func configure(count:int) -> void:
	size=Vector2i(CELL.x*count,CELL.y)
	world_3d=World3D.new()
	gui_disable_input=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("203747")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.85
	world_3d.environment=env
	var light:=DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees=Vector3(-32,-18,0)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=HEIGHT
	add_child(camera)
	camera.position=Vector3((count-1)*spacing()*.5,1.08,4.)
	camera.look_at(camera.position+Vector3.FORWARD)

func spacing() -> float:
	return HEIGHT*CELL.x/CELL.y

func portrait(profile:Dictionary,club:Dictionary,slot:int,variant:int) -> AtlasTexture:
	pending.append({"profile":profile,"club":club,"slot":slot,"variant":variant})
	var tile:=AtlasTexture.new()
	tile.atlas=get_texture()
	tile.region=Rect2(slot*CELL.x,0,CELL.x,CELL.y)
	tile.filter_clip=true
	return tile

func _process(delta:float) -> void:
	if not pending.is_empty():
		var job:Dictionary=pending.pop_front()
		var actor:=Player.new()
		var club:Dictionary=job.club
		actor.team_color=club.get("match_jersey",club.get("home_jersey",club.get("kit",Color("287fda"))))
		add_child(actor)
		actor.set_meta("match_uniform",true)
		actor.apply_profile(job.profile)
		Kit.apply(actor,false,job.variant,false)
		Kit.match_uniform(actor,actor.team_color,club.get("match_accent",StorySession.club_kit_accent(club.get("kit",actor.team_color),actor.team_color)))
		if club.has("mark"):
			actor.shirt_fabric.set_shader_parameter("team_crest",preload("res://scripts/club_emblem.gd").texture(club.mark,club.kit))
		actor.get_node("DirectionArrows").hide()
		actor.position.x=job.slot*spacing()
		actor.animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		actor.play_action("idle",0.)
		if actor.animator.current_animation_length>0.:
			actor.animator.seek(fmod(job.slot*.37,actor.animator.current_animation_length),true)
		actors.append(actor)
	elapsed+=delta
	if elapsed<1./24.: return
	for actor in actors:
		if not actor.animator.is_playing(): actor.play_action("idle",0.)
		actor.animator.advance(elapsed)
	elapsed=0.
	render_target_update_mode=SubViewport.UPDATE_ONCE
