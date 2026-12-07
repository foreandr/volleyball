extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var Ball=load("res://scripts/animation_ball_preview.gd")
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(1250,320)
	viewport.world_3d=World3D.new()
	root.add_child(viewport)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("222b35")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.55
	viewport.world_3d.environment=env
	var camera:=Camera3D.new()
	viewport.add_child(camera)
	camera.position=Vector3(0,0,1.4)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.32
	var light:=DirectionalLight3D.new()
	viewport.add_child(light)
	light.rotation_degrees=Vector3(-32,-30,0)
	light.light_energy=1.1
	var i:=0
	for brand in ["Mikasa","Molten","Tachikara","Baden","Wilson"]:
		var ball:=MeshInstance3D.new()
		viewport.add_child(ball)
		ball.mesh=Ball.make_ball(brand)
		assert(ball.mesh==Ball.make_ball(brand) and is_equal_approx(ball.mesh.get_aabb().size.y,.21))
		assert(ball.get_active_material(0) is ShaderMaterial)
		ball.position.x=(i-2)*.248
		ball.rotation_degrees=Vector3(-14,25,-20)
		i+=1
	var path:=OS.get_environment("VOLLEY_BALL_PREVIEW")
	if not path.is_empty():
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if viewport.get_texture().get_image().save_png(path)!=OK:
			quit(1)
			return
	print("PASS five shared volleyball covers, 21 cm diameter")
	quit()
