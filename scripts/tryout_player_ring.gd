extends Control

const PromptControls = preload("res://scripts/xbox_controls.gd")
var game: Control
var participants: Array = []
var extra_jumps := {}
var setting_cues := true
var persistent_player_stamina := false
var floor_rings := {}
var displayed_timing := {}
var match_meter:Callable
var match_action_ring:Callable
var match_role_rings:Callable
var role_rings := {}
var active_action_ring: MeshInstance3D
var action_label := {}
var named_actors := {}
var pulse_actor: Node3D
var pulse_at := 0
var ring_mesh := ImmediateMesh.new()

func make_ring_mesh() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	for band in [[.561,.582,Color("10171d")],[.582,.622,Color.WHITE],[.622,.644,Color("10171d")]]:
		ring_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,material)
		ring_mesh.surface_set_color(band[2])
		for i in 65:
			var direction := Vector3(cos(TAU*i/64.),0.,sin(TAU*i/64.))
			ring_mesh.surface_set_uv(Vector2(i/64.,0.))
			ring_mesh.surface_add_vertex(direction*float(band[0]))
			ring_mesh.surface_set_uv(Vector2(i/64.,1.))
			ring_mesh.surface_add_vertex(direction*float(band[1]))
		ring_mesh.surface_end()

func position_floor_ring(actor: Node3D, show_stamina := true) -> void:
	if not floor_rings.has(actor):
		var ring := MeshInstance3D.new()
		ring.mesh=ring_mesh
		var fill := ShaderMaterial.new()
		fill.shader=preload("res://assets/gym/court_stamina.gdshader")
		ring.set_surface_override_material(1,fill)
		ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(ring)
		ring.top_level=true
		floor_rings[actor]=ring
	var ring: MeshInstance3D=floor_rings[actor]
	var fill: ShaderMaterial=ring.get_surface_override_material(1)
	fill.set_shader_parameter("remaining",clampf(actor.stamina.fraction(),0.,1.))
	ring.global_transform=Transform3D(Basis.IDENTITY,Vector3(actor.global_position.x,.055,actor.global_position.z))
	ring.layers=1 if show_stamina else 0
	ring.show()
	if ring.get_child_count()>0: ring.get_child(0).hide()


func _ready() -> void:
	make_ring_mesh()
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index=2

func _process(delta: float) -> void:
	queue_redraw()

func pulse_stamina(actor: Node3D) -> void:
	pulse_actor=actor
	pulse_at=Time.get_ticks_msec()

static func window_meter(error:float,early:float,late:float,green:float,released:bool) -> Dictionary:
	var lo:=early-.08
	var hi:=late+.025
	return {"value":clampf(inverse_lerp(lo,hi,error),0.,1.),"perfect":Vector2(inverse_lerp(lo,hi,-green),inverse_lerp(lo,hi,green)),"contact":Vector2(inverse_lerp(lo,hi,early),inverse_lerp(lo,hi,late)),"released":released,"grade":"Perfect" if absf(error)<=green else ("Early" if error<0. else "Late")}

static func action_opacity(age: float, held := false) -> float:
	var fade_in := smoothstep(0.,.12,age)
	return fade_in if held else fade_in*(1.-smoothstep(1.55,2.15,age))

static func surname(actor: Node3D) -> String:
	var full_name: String=actor.display_name.strip_edges()
	return full_name.get_slice(" ",full_name.count(" ")).to_upper()

func draw_action_stamina(state: Dictionary) -> void:
	if state.is_empty() or state.alpha<=.01 or not is_instance_valid(state.actor): return
	if not is_instance_valid(active_action_ring):
		active_action_ring=preload("res://scripts/player_stamina_ring.gd").new()
		add_child(active_action_ring)
	var at: Vector3=state.actor.global_position
	active_action_ring.global_position=Vector3(at.x,.058,at.z)
	active_action_ring.set_fraction(snappedf(state.fraction,.01))
	active_action_ring.set_opacity(state.alpha)
	active_action_ring.show()
	action_label=state

func _draw() -> void:
	if is_instance_valid(active_action_ring): active_action_ring.hide()
	action_label={}
	for ring in role_rings.values():
		if is_instance_valid(ring): ring.hide()
	named_actors.clear()
	draw_indicators()
	if match_role_rings.is_valid():
		for state in match_role_rings.call():
			var actor: Node3D=state.actor
			var timing: Dictionary=state.get("timing",{})
			if not timing.is_empty(): draw_match_timing(actor,timing)
			if named_actors.has(actor): continue
			if action_label.get("actor")==actor:
				if not state.get("persistent",false): continue
				active_action_ring.hide()
				action_label={}
			if not role_rings.has(actor):
				var ring:=preload("res://scripts/player_stamina_ring.gd").new()
				add_child(ring)
				role_rings[actor]=ring
			var ring: Node3D=role_rings[actor]
			var at:=actor.global_position
			ring.global_position=Vector3(at.x,.058,at.z)
			ring.set_fraction(snappedf(state.fraction,.01))
			ring.set_opacity(state.alpha)
			ring.show()
			draw_player_name(actor,state.surname,Color.WHITE,state.alpha)
	if not action_label.is_empty() and active_action_ring.visible and not named_actors.has(action_label.actor):
		var label: String=action_label.get("surname","")
		if label.is_empty(): label=surname(action_label.actor)
		draw_player_name(action_label.actor,label,Color.WHITE,action_label.alpha)

func draw_indicators() -> void:
	if game!=null and "replay_inspector" in game and game.replay_inspector.active: return
	displayed_timing.clear()
	for ring in floor_rings.values():
		if is_instance_valid(ring): ring.hide()
	if game==null:
		if match_action_ring.is_valid():
			var action: Dictionary=match_action_ring.call()
			draw_action_stamina(action)
			if match_meter.is_valid() and not participants.is_empty() and not match_meter.call().is_empty():
				draw_player(participants[0],true)
				if action.get("actor")==participants[0] and is_instance_valid(active_action_ring): active_action_ring.hide()
			return
		for actor in participants:
			if is_instance_valid(actor) and actor.is_visible_in_tree(): draw_player(actor,true)
		return
	if not game.is_node_ready() or game.settings.visible or game.phase in ["intro","net_guide","complete"]: return
	var age := (Time.get_ticks_msec()-pulse_at)*.001
	if is_instance_valid(pulse_actor):
		draw_action_stamina({"actor":pulse_actor,"fraction":pulse_actor.stamina.fraction(),
			"alpha":action_opacity(age)})
	if "receive_held" in game and not game.passers.is_empty():
		var passer: Node3D=game.controlled_passer()
		draw_player(passer,true,true)
		if not game.reception_release.is_empty() or (game.phase==("serve_return" if game.control_digger else "serve_flight") and game.pass_timing_ready):
			var meter: Dictionary=game.pass_meter()
			timing_arc(passer,meter.value,.33,.67,Vector2(.08,.90),Color("14191d"),not game.reception_release.is_empty(),not game.receive_held)
			floor_rings[passer].show()
			if pulse_actor==passer and is_instance_valid(active_action_ring): active_action_ring.hide()
		return
	var human: Node3D=game.rotation_drill.roster[0]
	if "automatic_block" in game:
		if not game.automatic_block and game.blockers.size()>game.manual_slot:
			draw_player(game.blockers[game.manual_slot],true,true)
		return
	for actor in extra_jumps: draw_player(actor,true,true)
	draw_player(human,true,not persistent_player_stamina)
	if not setting_cues:
		if game.has_method("attack_target_cue"):
			var cue:Dictionary=game.attack_target_cue()
			if not cue.is_empty(): draw_hold_cue(cue.anchor,cue.button,cue.key)
		if not extra_jumps.is_empty() and not game.cpu_hitter and game.phase=="set" and game.aim_center.is_finite() and game.manual_shot>=0:
			var center := Vector3(game.aim_center.x,.06,game.aim_center.y)
			var points := PackedVector2Array()
			for i in 49:
				var angle := TAU*i/48.
				var ground := center+Vector3(cos(angle),0.,sin(angle))*float(game.aim_radius())
				if game.camera.is_position_behind(ground): return
				points.append(game.camera.unproject_position(ground))
			draw_polyline(points,Color("10171dc0"),4.,true)
			var tint: Color=game.predicted_shot_color(game.predicted_attack_origin(),Vector3(center.x,game.Contact.BALL_RADIUS,center.z))
			draw_polyline(points,tint,2.5,true)
			draw_circle(game.camera.unproject_position(center),3.,tint)
		return
	if not game.bump_aim.is_zero_approx() and game.phase in ["feed","pass"]:
		var aim: Vector3=game.bump_destination()
		if not game.camera.is_position_behind(aim):
			var dot: Vector2=game.camera.unproject_position(aim)
			draw_circle(dot,6.,Color("182329"))
			draw_circle(dot,4.,Color.WHITE)
	elif game.preview_enabled or game.clock<game.preview_until: draw_set_path(human)
	if game.phase in ["feed","pass"]:
		var called: int=game.called()
		var anchor: Vector3=game.targets[called].global_position+Vector3.UP*.43
		draw_hold_cue(anchor,game.BUTTONS[called],game.KEYS[called],game.TARGETS[called])

func draw_hold_cue(anchor:Vector3,button:Variant,key:Key,label := "") -> void:
	if game.camera.is_position_behind(anchor): return
	var point:Vector2=game.camera.unproject_position(anchor)
	var font := ThemeDB.fallback_font
	var keyboard := PromptControls.keyboard_prompts()
	var key_text := "[" + OS.get_keycode_string(key) + "]" if keyboard else ""
	var key_width := maxf(27.,font.get_string_size(key_text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	var width := key_width+42.
	if not label.is_empty(): width+=5.+font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	draw_rect(Rect2(point-Vector2(width*.5,18),Vector2(width,32)),Color("14242eee"))
	var left := point+Vector2(-width*.5+6,5)
	draw_string(font,left,"Hold",HORIZONTAL_ALIGNMENT_LEFT,-1,16)
	if keyboard:
		draw_string(font,left+Vector2(33,0),key_text,HORIZONTAL_ALIGNMENT_CENTER,key_width,16)
	else:
		draw_texture_rect(PromptControls.glyph(button),Rect2(left+Vector2(33,-19),Vector2(27,24)),false)
	if not label.is_empty(): draw_string(font,left+Vector2(35.+key_width,0),label,HORIZONTAL_ALIGNMENT_LEFT,-1,16)


func draw_set_path(actor: Node3D) -> void:
	var active: bool=actor==game.setter
	var target: int=game.held if active else game.free_target
	if target<0 and game.clock<game.preview_until: target=game.called()
	if target<0: return
	var a: Vector3=game.catch_point if active else (game.Contact.palm(actor,"l")+game.Contact.palm(actor,"r"))*.5
	var b: Vector3=game.PINS[target]
	var tempo: int=game.chosen_tempo()
	if game.solo_setting and active:
		b=game.set_destination(a,b,tempo)
	if game.clock<game.preview_until and not game.camera.is_position_behind(b):
		draw_string(ThemeDB.fallback_font,game.camera.unproject_position(b)+Vector2(8,-14),game.TEMPOS[tempo],HORIZONTAL_ALIGNMENT_LEFT,-1,16)
	var height: float=game.APEX[tempo] if active else 9.81*pow(game.DURATION[tempo],2)/8.
	for i in 41:
		var pos: Vector3=game.arc(a,b,i/40.,height)
		if not game.camera.is_position_behind(pos):
			var pt: Vector2=game.camera.unproject_position(pos)
			draw_circle(pt,2.9,Color("122420aa"))
			draw_circle(pt,1.8,Color("87f4ddee"))

func draw_player(actor: Node3D,human: bool,action_only := false) -> void:
	var camera: Camera3D=actor.get_viewport().get_camera_3d()
	if not camera: return
	var foot := Vector3(actor.global_position.x,.08,actor.global_position.z)
	if camera.is_position_behind(foot): return
	var is_setter: bool=game!=null and actor==game.setter
	position_floor_ring(actor)
	if game and game.has_method("attacking_receive_meter") and actor==game.hitter:
		var reception:Dictionary=game.attacking_receive_meter()
		if not reception.is_empty(): timing_arc(actor,reception.value,.375,.625,Vector2(.1,.9),Color("14191d"),reception.released,reception.released)
	if match_meter.is_valid() and actor==participants[0]:
		var state:Dictionary=match_meter.call()
		if not state.is_empty():
			timing_arc(actor,state.value,state.perfect.x,state.perfect.y,state.contact,Color("14191d"),state.released,state.released)
	if (is_setter or human) and not (is_setter and game!=null and "automatic_block" in game):
		if is_setter and game!=null and game.has_method("serve_meter_error") and (game.phase=="serve_toss" or (game.phase in ["serve_flight","serve_miss"] and game.flight_age<.4)):
			var contact := Vector2(game.serve_meter_position(game.SERVE_EARLY),game.serve_meter_position(game.SERVE_LATE))
			timing_arc(actor,game.serve_meter_position(game.serve_meter_error()),game.serve_meter_position(-game.SERVE_PERFECT),game.serve_meter_position(game.SERVE_PERFECT),contact,Color("14191d"),is_finite(game.release_time))
		draw_defense_timing(actor,is_setter)
		if extra_jumps.has(actor) and not game.cpu_hitter and game.manual_shot>=0 and (game.phase in ["cart","feed","pass","set_contact","set"] or (game.phase=="spike" and game.elapsed<.45)):
			var cursor: float=game.attack_meter_position(game.attack_meter_error())
			var contact_window:=Vector2(game.attack_meter_position(game.EARLY_LIMIT),game.attack_meter_position(game.LATE_LIMIT))
			timing_arc(actor,cursor,game.attack_meter_position(-game.CLEAN_EARLY),game.attack_meter_position(game.CLEAN_LATE),contact_window,Color("14191d"),is_finite(game.release_grade))
		if game!=null and setting_cues:
			if actor!=game.setter and game.free_target>=0:
				timing_arc(actor,clampf((game.clock-game.free_press)/.43,0,1),.47,.76)
			var pressing: bool=(game.held>=0 or (not game.bump_aim.is_zero_approx() and not game.bump_released)) and game.phase in ["cart","walk","feed","pass"] and not game.pending_release
			var result: bool=game.clock<game.set_grade_until or game.pending_release
			if is_setter and (pressing or result):
				var timing_fill: float=game.set_fill() if pressing else game.graded_fill
				var band: Vector2=game.timing_band() if pressing else game.grade_band
				var contact: Vector2=game.contact_band() if pressing else game.grade_contact
				timing_arc(actor,timing_fill,band.x,band.y,contact)
	if game!=null and "automatic_block" in game and not game.automatic_block and actor==game.blockers[game.manual_slot]:
		if game.block_held or game.clock<game.meter_until:
			timing_arc(actor,game.block_meter(),.38,.62,Vector2(.10,.90),Color("14191d"),not game.block_held)
	if action_only:
		if not displayed_timing.has(actor): floor_rings[actor].hide()
	if floor_rings[actor].visible and pulse_actor==actor and is_instance_valid(active_action_ring): active_action_ring.hide()
	draw_player_name(actor,surname(actor),Color("ffce75") if is_setter else Color.WHITE,1.)

func draw_match_timing(actor: Node3D, timing: Dictionary) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or not actor.is_visible_in_tree(): return
	var foot := Vector3(actor.global_position.x,.08,actor.global_position.z)
	if camera.is_position_behind(foot): return
	var alpha: float=timing.get("alpha",1.)
	if timing.has("value") and not displayed_timing.has(actor):
		position_floor_ring(actor,false)
		paint_arc(actor,timing.value,timing.perfect.x,timing.perfect.y,timing.contact,Color("14191d"),timing.released,false,alpha)
	var grade: String=timing.get("grade","")
	var caption: String=timing.action
	if not grade.is_empty(): caption+=" · "+grade
	var detail: String=timing.get("detail","")
	if not detail.is_empty(): caption+=" · "+detail
	var tint := Color("ff998a") if timing.get("missed",false) else (Color("82eab2") if grade=="Perfect" else (Color("ffd571") if grade in ["Early","Late"] else Color.WHITE))
	var at := camera.unproject_position(foot)
	var radius := clampf(at.distance_to(camera.unproject_position(foot+camera.global_basis.x*.67)),25.,77.)
	var label_at := at+Vector2(-105.,radius*.35+34.)
	draw_string_outline(ThemeDB.fallback_font,label_at,caption,HORIZONTAL_ALIGNMENT_CENTER,210,13,4,Color(Color("#10191f"),alpha))
	draw_string(ThemeDB.fallback_font,label_at,caption,HORIZONTAL_ALIGNMENT_CENTER,210,13,Color(tint,alpha))

func draw_player_name(actor: Node3D, label: String, tint: Color, opacity: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or label.is_empty() or named_actors.has(actor): return
	var foot := Vector3(actor.global_position.x,.08,actor.global_position.z)
	if camera.is_position_behind(foot): return
	var at := camera.unproject_position(foot)
	var radius := clampf(at.distance_to(camera.unproject_position(foot+camera.global_basis.x*.67)),25.,77.)
	var origin := at+Vector2(-80.,radius*.35+19.)
	draw_string_outline(ThemeDB.fallback_font,origin,label,HORIZONTAL_ALIGNMENT_CENTER,160,14,4,Color(Color("#10191f"),opacity))
	draw_string(ThemeDB.fallback_font,origin,label,HORIZONTAL_ALIGNMENT_CENTER,160,14,Color(tint,opacity))
	named_actors[actor]=true

func draw_defense_timing(actor:Node3D,is_setter:bool) -> void:
	if is_setter and "defense_at" in game and game.phase in ["serve_return","server_dig"] and is_finite(game.defense_at) and (not "dig_held" in game or game.dig_held or is_finite(game.dig_platforms[actor].pressed_at)):
		var release: float=game.dig_platforms[actor].pressed_at
		var elapsed: float=(release if is_finite(release) else game.dig_clock)-game.defense_at+game.PASS_RELEASE_LEAD
		timing_arc(actor,clampf(.5+elapsed/.5,0.,1.),.5-game.DIG_PERFECT/.5,.5+game.DIG_PERFECT/.5,Vector2(.5-game.DIG_WINDOW/.5,.5+game.DIG_WINDOW/.5),Color("14191d"),is_finite(release))

func timing_arc(actor: Node3D,value: float,low: float,high: float,contact := Vector2(0,1),miss_color := Color("778088"),highlight_release := false,black_cursor := false) -> void:
	displayed_timing[actor]={"position":floor_rings[actor].global_position,"value":value,"perfect":Vector2(low,high),"contact":contact,"miss":miss_color,"highlight":highlight_release,"black_cursor":black_cursor,"stamina":actor.stamina.fraction()}
	paint_arc(actor,value,low,high,contact,miss_color,highlight_release,black_cursor)

func replay_timing(sample: Dictionary) -> void:
	for ring in floor_rings.values(): ring.hide()
	for actor in sample:
		if not is_instance_valid(actor): continue
		var state: Dictionary=sample[actor]
		position_floor_ring(actor)
		var ring: MeshInstance3D=floor_rings[actor]
		ring.global_position=state.position
		ring.get_surface_override_material(1).set_shader_parameter("remaining",state.stamina)
		paint_arc(actor,state.value,state.perfect.x,state.perfect.y,state.contact,state.miss,state.highlight,state.get("black_cursor",false))

func paint_arc(actor: Node3D,value: float,low: float,high: float,contact: Vector2,miss_color: Color,highlight_release: bool,black_cursor: bool,opacity := 1.) -> void:
	var ring: MeshInstance3D=floor_rings[actor]
	var band: MeshInstance3D
	if ring.get_child_count()==0:
		band=MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size=Vector2(2.0,2.0)
		band.mesh=plane
		var material := ShaderMaterial.new()
		material.shader=preload("res://assets/gym/court_timing.gdshader")
		band.material_override=material
		band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.add_child(band)
		band.position.y=.005
	else: band=ring.get_child(0)
	band.show()
	band.rotation.y=actor.get_viewport().get_camera_3d().global_rotation.y
	var material: ShaderMaterial=band.material_override
	material.set_shader_parameter("cursor",value)
	material.set_shader_parameter("perfect",Vector2(low,high))
	material.set_shader_parameter("contact",contact)
	material.set_shader_parameter("miss",miss_color)
	material.set_shader_parameter("highlight",highlight_release)
	material.set_shader_parameter("black_cursor",black_cursor)
	material.set_shader_parameter("opacity",opacity)
