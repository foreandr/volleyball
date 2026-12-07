extends RefCounted

const MAX_FOV := 48.
const Xbox = preload("res://scripts/xbox_controls.gd")

# Shared clear space in front of the bleachers and below the roof in either court orientation.
const MIN_EYE := Vector3(-10.,.75,-8.)
const MAX_EYE := Vector3(10.,8.,16.)

static func confine(camera:Camera3D) -> void:
	camera.global_position=camera.global_position.clamp(MIN_EYE,MAX_EYE)
	keep_above_floor(camera)

# The lowest replay eye still leaves the camera near plane clear of the court.
static func keep_above_floor(camera:Camera3D) -> void:
	camera.global_position.y=maxf(camera.global_position.y,.65+camera.near)

static func is_zoom_input(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_X,JOY_BUTTON_B]

static func scrub(pad_id:int) -> float:
	if pad_id<0: return 0.
	var axis:=Input.get_joy_axis(pad_id,Xbox.trigger(false))-Input.get_joy_axis(pad_id,Xbox.trigger(true))
	return axis*4. if absf(axis)>=.10 else 0.

static func move_camera(camera:Camera3D,pad_id:int,delta:float,restrict_to_court:=true) -> void:
	var direction := Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	if pad_id>=0:
		var move := replay_stick(pad_id,JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
		var look := replay_stick(pad_id,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		direction+=Vector3(move.x,0.,move.y)
		camera.rotation.y-=look.x*delta*2.
		camera.rotation.x=clampf(camera.rotation.x-look.y*delta*2.,-1.54,1.54)
		var zoom := float(Input.is_joy_button_pressed(pad_id,JOY_BUTTON_B))-float(Input.is_joy_button_pressed(pad_id,JOY_BUTTON_X))
		camera.fov=clampf(camera.fov+zoom*delta*45.,12.,MAX_FOV)
	var rise := float(Input.is_physical_key_pressed(KEY_E))-float(Input.is_physical_key_pressed(KEY_Q))
	if pad_id>=0: rise+=float(Input.is_joy_button_pressed(pad_id,JOY_BUTTON_RIGHT_SHOULDER))-float(Input.is_joy_button_pressed(pad_id,JOY_BUTTON_LEFT_SHOULDER))
	camera.global_position += (camera.global_basis*direction+Vector3.UP*rise).limit_length(1)*delta*5.0
	if restrict_to_court: confine(camera)
	else: keep_above_floor(camera)

static func replay_stick(id: int,x: JoyAxis,y: JoyAxis) -> Vector2:
	var stick := Vector2(Input.get_joy_axis(id,x),Input.get_joy_axis(id,y)).limit_length(1.)
	return stick.normalized()*maxf(0.,(stick.length()-.16)/.84)

static func mouse_camera(camera:Camera3D,event:InputEvent) -> bool:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		camera.rotation.y -= event.relative.x*0.004
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*0.004,-1.54,1.54)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		camera.fov = clampf(camera.fov+(-3 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 3),12.,MAX_FOV)
	else: return false
	return true

static func frame_replay_subjects(view:Camera3D,eye:Vector3,focus:Vector3,subjects:Array[Vector3],aspect:float,locked_low:=false) -> float:
	var max_slope:=tan(deg_to_rad(MAX_FOV*.5))
	var best:=INF
	var best_view:=Transform3D.IDENTITY
	# Prefer the requested shot. If it runs out of room, try each elevated corner.
	for candidate:Vector3 in [eye,Vector3(9.,6.5,-7.),Vector3(-9.,6.5,-7.),Vector3(9.,6.5,15.),Vector3(-9.,6.5,15.)]:
		view.global_position=candidate.clamp(MIN_EYE,MAX_EYE)
		view.look_at(focus)
		var inverse:=view.global_transform.affine_inverse()
		var setback:=0.
		for point in subjects:
			var local:=inverse*point
			var extent:=maxf(absf(local.x)/maxf(.1,aspect),absf(local.y))
			setback=maxf(setback,local.z+maxf(.3,extent*1.07/max_slope))
		# A low in-court shot is only eligible at its original, sightline-tested position.
		if locked_low and setback>0.: return 179.
		view.global_position+=view.global_basis.z*setback
		confine(view)
		view.look_at(focus)
		inverse=view.global_transform.affine_inverse()
		var slope:=0.
		for point in subjects:
			var local:=inverse*point
			slope=maxf(slope,maxf(absf(local.x)/maxf(.1,aspect),absf(local.y))/maxf(.001,-local.z))
		var required:=rad_to_deg(2.*atan(slope*1.07))
		if required<best:
			best=required
			best_view=view.global_transform
		if locked_low or best<=MAX_FOV+.001: break
	view.global_transform=best_view
	view.fov=clampf(best,32.,MAX_FOV)
	return best
