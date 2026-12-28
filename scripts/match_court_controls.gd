extends Node3D

const ServeRules = preload("res://scripts/serve_rules.gd")

const Xbox=preload("res://scripts/xbox_controls.gd")
const Setting=preload("res://scripts/indoor_practice.gd")
const Attack=preload("res://scripts/attacking_camp.gd")
const Hands=preload("res://scripts/hand_setting_pose.gd")
const Perks=preload("res://scripts/career_perks.gd")
const GymContact=preload("res://scripts/gym_physics.gd")
const Flight=preload("res://scripts/pass_flight.gd")
const Ground=preload("res://scripts/player_ground_controls.gd")
const Playbook=preload("res://scripts/setter_playbook.gd")
var play_choice:=0
var tempo_slot:=0
# Positive offsets go right in the court diagram, opposite team-local X.
var route_steps:Array[int]=[0,0,0,0]
const WIDTH_STEP:=.25

func width_held() -> bool:
	var pads:=StorySession.match_pads()
	return JOY_BUTTON_LEFT_SHOULDER in modifiers or Input.is_physical_key_pressed(KEY_Z) or (not pads.is_empty() and Input.is_joy_button_pressed(pads[0],Xbox.physical(JOY_BUTTON_LEFT_SHOULDER)))

func shifted_lane(slot:int,x:float) -> float:
	var lo:float=[.5,-3.,-4.5,-3.][slot]
	var hi:float=[4.5,3.,-.5,3.][slot]
	return clampf(x-route_steps[slot]*WIDTH_STEP,lo,hi)

func edit_width(step:int) -> void:
	var route:String=Playbook.Routes[tempo_slot]
	var hitter:int=g.manual_play_hitter(route)
	if hitter<0 and route!="right": return
	var base:=Vector3(-g.CourtDimensions.HALF_WIDTH+.75,.065,3.2)
	if hitter>=0: base=Playbook.lane(route,g.stock_attack_lane(hitter),forecast_set_origin(),0,g.is_back_row_opposite(hitter))
	var old:=shifted_lane(tempo_slot,base.x)
	var previous:=route_steps[tempo_slot]
	route_steps[tempo_slot]=roundi((base.x-old)/WIDTH_STEP)+step
	if is_equal_approx(old,shifted_lane(tempo_slot,base.x)): route_steps[tempo_slot]=previous

var base_tempos:Array[int]=[1,0,1,1]
var play_signal_until:=-INF
var play_gesture_visible:=false
var play_revision:=0
var forecast_flight:=-1
var forecast_clock:=-INF
var forecast_jump:=false
var forecast_origin:=Playbook.DefaultOrigin
var g
var service:=preload("res://scripts/match_manual_serve.gd").new()
var reception:=preload("res://scripts/match_manual_reception.gd").new()
var load_block:=preload("res://scripts/tryout_squat.gd").new()
var block_buffer:=-1.
var net_block_stance:=preload("res://scripts/net_block_stance.gd").new()
enum BlockCall { AUTO, LEFT, RIGHT, COMMIT, OFF }
var block_call:=BlockCall.AUTO
var middle_blocker:=-1
var committed_flight:=-1
var call_notice:=""
var call_until:=-INF

func call_block(button:int) -> void:
	block_call={JOY_BUTTON_DPAD_LEFT:BlockCall.LEFT,JOY_BUTTON_DPAD_RIGHT:BlockCall.RIGHT,JOY_BUTTON_DPAD_UP:BlockCall.COMMIT,JOY_BUTTON_DPAD_DOWN:BlockCall.OFF}[button]
	g.block_lane_flight[0]=-1
	call_notice=["","Block left shoulder","Block right shoulder","Middle commit","No block"][block_call]
	call_until=g.match_clock+1.

func called_line(attacker_x:float) -> bool:
	return (attacker_x<=0.)==(block_call==BlockCall.RIGHT)

func middle_for_call() -> int:
	if middle_blocker>=0: return middle_blocker
	var best:=INF
	for i in range(1,g.team_size):
		var actor=g.players[i]
		var position:String=preload("res://scripts/player_profile.gd").natural_position(actor.attributes)
		var cost:=absf(actor.position.x)+.5*absf(3.42-actor.position.z)
		if position in ["M1","M2"]: cost-=12.
		if position=="Libero": cost+=15.
		if cost<best:
			best=cost
			middle_blocker=i
	return middle_blocker

var owners:={}
var modifiers:Array[int]=[]
var lane:=-1
var requested_tempo:=2
var height_requested:=false
const Locations=preload("res://scripts/hitter_set_locations.gd")
var requested_locations:Dictionary={}

func requested_pin(pin:Vector3,route:String,setter_x:float) -> Vector3:
	if pin.is_finite() and requested_locations.has(route):
		pin.x=Locations.target_x(Locations.ROUTES.find(route),requested_locations[route],setter_x)
	return pin

func location_label(route:String) -> String:
	if not requested_locations.has(route): return "Inside / outside"
	return Locations.LOCATION_NAMES[Locations.ROUTES.find(route)][requested_locations[route]]

var set_previews:Array[Control]=[]
var attack_lane:=-1
var spike_hold:=preload("res://scripts/spike_hold.gd").new()
var spike_error:=INF
var queued_swing_lane:=-1
var queued_swing_time:=0.
var aim:=Vector3.ZERO
var set_release:=INF
var pending_up:=INF
var pending_error:=0.
var pose_aim:=Vector3.INF
var set_stance:=Vector3.ZERO

func square_four() -> bool:
	return playbook_enabled() and Ground.focus(axis)

func zone_four_heading() -> Vector3:
	return Hands.zone_four_facing(g.human.position,g.ZONE_FOUR)

func setup_heading() -> Vector3:
	var actor:Node3D=g.human
	if square_four():
		set_stance=zone_four_heading()
		return set_stance
	if set_stance.is_zero_approx(): set_stance=actor.basis.z.slide(Vector3.UP).normalized()
	var to:=aim_set()-actor.position
	return Hands.set_heading_for(set_stance,to,to)

const SWITCH_GRACE:=.075
var set_met:=INF
var set_point:=Vector3.ZERO
var gather_entry:=Vector3.ZERO
var set_jump:=false
var standing_fallback:=false
var dump_call:=false
var fake_set:=false
var tip_guard:Dictionary={}
var bump_set:=false
var free_ball:=false
var bump_lateral:=0.
var bump_touch:=-INF
var bump_point:=Vector3.ZERO
var high:=false
var show_arc:=false
var feedback:={}
var feedback_until:=0.
var feedback_text:=""

const ROUTE_FILE:="user://setter_routes.cfg"

func load_routes() -> void:
	var cfg:=ConfigFile.new()
	if cfg.load(ROUTE_FILE)!=OK: return
	for i in Playbook.Routes.size():
		var key:String=Playbook.Routes[i]
		base_tempos[i]=clampi(int(cfg.get_value(key,"tempo",base_tempos[i])),0,3)
		route_steps[i]=clampi(int(cfg.get_value(key,"width",0)),-24,24)
	tempo_slot=clampi(int(cfg.get_value("selection","slot",0)),0,3)
	play_revision+=1

func save_routes() -> void:
	var cfg:=ConfigFile.new()
	for i in Playbook.Routes.size():
		var key:String=Playbook.Routes[i]
		cfg.set_value(key,"tempo",base_tempos[i])
		cfg.set_value(key,"width",route_steps[i])
	cfg.set_value("selection","slot",tempo_slot)
	if cfg.save(ROUTE_FILE)!=OK: push_warning("Unable to save setter routes")

func configure(game) -> void:
	g=game
	load_routes()
	height_requested=StorySession.game_options.has_section_key("match","incoming_set_tempo")
	requested_tempo=clampi(int(StorySession.game_options.get_value("match","incoming_set_tempo",2)),0,3)
	add_child(service)
	add_child(reception)
	load_block.configure(self)

func clear_input() -> void:
	fake_set=false
	dump_call=false
	tip_guard={}
	pending_up=INF
	set_stance=Vector3.ZERO
	pose_aim=Vector3.INF
	queued_swing_lane=-1
	owners.clear()
	modifiers.clear()
	service.pending=-1
	reception.held=false
	load_block.cancel()
	block_buffer=-1.
	lane=-1
	attack_lane=-1
	spike_hold.clear()
	bump_set=false
	free_ball=false
	set_jump=false
	standing_fallback=false

func new_point() -> void:
	net_block_stance.reset()
	block_call=BlockCall.AUTO
	call_until=-INF
	middle_blocker=-1
	committed_flight=-1
	clear_input()
	reception.landing_actor=null
	service.reset(g)
	spike_error=INF
	set_release=INF
	set_met=INF
	bump_touch=-INF
	feedback={}
	feedback_until=0.
	play_signal_until=-INF

func playbook_enabled() -> bool:
	return g.six_on_six() and g.lineup_roles.size()==2 and g.is_human(0) and g.lineup_role(0)==0

func can_call_play() -> bool:
	return playbook_enabled() and (g.phase==g.Phase.LIVE or (g.phase==g.Phase.READY and g.server_index()!=0))

func select_play(choice: int) -> void:
	if not can_call_play() or choice<0 or choice>=Playbook.Names.size(): return
	play_choice=choice
	play_revision+=1
	play_signal_until=g.match_clock+.58
	g.trace.write("setter_audible",g.match_clock,{"choice":Playbook.Names[choice],"live":g.phase==g.Phase.LIVE})

func handle_play_input(event: InputEvent) -> bool:
	if event.is_echo() or not (can_call_play() or (playbook_enabled() and g.phase==g.Phase.DEAD)): return false
	var button := -1
	if event is InputEventJoypadButton:
		var pads := StorySession.match_pads()
		if not pads.is_empty() and event.device!=pads[0]: return false
		button=event.button_index
	elif event is InputEventKey:
		match event.physical_keycode if event.physical_keycode else event.keycode:
			KEY_UP: button=JOY_BUTTON_DPAD_UP
			KEY_LEFT: button=JOY_BUTTON_DPAD_LEFT
			KEY_RIGHT: button=JOY_BUTTON_DPAD_RIGHT
			KEY_DOWN: button=JOY_BUTTON_DPAD_DOWN
	var choice := Playbook.Buttons.find(button)
	if choice<0: return false
	if event.is_pressed():
		if play_choice==0:
			if button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
				var step:=1 if button==JOY_BUTTON_DPAD_RIGHT else -1
				if width_held(): edit_width(step)
				else:
					var next_slot:=Playbook.adjacent_slot(tempo_slot,step)
					if next_slot==tempo_slot: return true
					tempo_slot=next_slot
			else:
				var next_tempo:=clampi(base_tempos[tempo_slot]+(1 if button==JOY_BUTTON_DPAD_UP else -1),0,3)
				if next_tempo==base_tempos[tempo_slot]: return true
				base_tempos[tempo_slot]=next_tempo
			play_revision+=1
			save_routes()
			play_signal_until=g.match_clock+.58
			return true
		select_play(choice)
		if button in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
			var origin:=forecast_set_origin()
			for i in Playbook.Routes.size():
				var hitter:int=g.manual_play_hitter(Playbook.Routes[i])
				if hitter<0: continue
				var plan:Dictionary=g.manual_play_trajectory(hitter,origin)
				preview_set(i,origin,plan.pin,plan.time,plan.tempo,Playbook.Names[choice])

	return true

func preview_set(slot:int,start:Vector3,end:Vector3,seconds:float,tempo:int,caption:String) -> void:
	var camera:=get_viewport().get_camera_3d()
	if not camera or not start.is_finite() or not end.is_finite() or seconds<=0.: return
	while set_previews.size()<=slot:
		var arc:=preload("res://scripts/attack_height_preview.gd").new()
		add_child(arc)
		arc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		set_previews.append(arc)
	set_previews[slot].show_arc(camera,g.frames[0].to_global(start),g.frames[0].to_global(end),seconds,tempo,caption,Flight.GRAVITY)
	set_previews[slot].notice.visible=slot==0

func preview_incoming_set() -> void:
	if not g.six_on_six(): return
	var pin:Vector3=g.attack_lane_for(0)
	if not pin.is_finite(): return
	var route:String="Back-row C" if g.is_back_row_opposite(0) else g.attack_route_for(0).capitalize()
	var start:Vector3=Playbook.DefaultOrigin
	if g.flight_kind=="pass" and g.possession_team==0:
		start=g.frames[0].to_local(g.path_point(clampf(g.arrival(2.5),g.elapsed,g.flight_end())))
	if g.flight_kind=="set" and g.expected_hitter==0:
		var driver=g.attackers[0]
		var seconds:float=driver.pin_arrival
		preview_set(0,driver.pass_origin,driver.flight_point(driver.pass_origin,driver.pass_motion,seconds),seconds,g.actual_tempo,route+" · Incoming set")
		return
	var route_key:String=g.attack_route_for(0)
	if requested_locations.has(route_key):
		pin=requested_pin(pin,route_key,start.x)
		route=location_label(route_key)
	var reach:float=g.manual_play_trajectory(0,start).pin.y
	var apex:float=g.six_set_apex(start.y,reach,requested_tempo)
	pin.y=reach
	var duration:float=g.Attack.set_flight_time(start.y,apex,reach)
	preview_set(0,start,pin,duration,requested_tempo,"%s · Requested height %d"%[route,requested_tempo])

func forecast_set_origin() -> Vector3:
	if g.phase==g.Phase.LIVE and g.flight_kind=="pass" and g.rally_setter==0 and g.receiving_team==0:
		if is_finite(set_met): return g.frames[0].to_local(set_point)
		if forecast_flight!=g.flight_number or forecast_clock!=g.match_clock or forecast_jump!=set_jump:
			forecast_flight=g.flight_number
			forecast_clock=g.match_clock
			forecast_jump=set_jump
			var at: float=g.arrival(2.4 if set_jump else g.human.height_cm*.0108)
			forecast_origin=g.frames[0].to_local(g.path_point(clampf(at,g.elapsed,g.flight_end())))
		return forecast_origin
	return Playbook.DefaultOrigin

func advance_audible_gesture() -> void:
	var preparing: bool=(lane>=0 or dump_call) and context()=="set" and (g.jump_set_started[0] or set_offset()>-.48)
	var free_hands: bool=not preparing and not reception.held and not g.owns_action(0) and not g.recoveries.has(0)
	if g.phase==g.Phase.LIVE and playbook_enabled() and g.match_clock<play_signal_until and free_hands:
		g.human.pose_setter_signal(Playbook.Signs[play_choice])
		play_gesture_visible=true
	elif play_gesture_visible:
		g.clear_service_signal(0)
		play_gesture_visible=false

func axis(which:int) -> float:
	var pads:=StorySession.match_pads()
	return Input.get_joy_axis(pads[0],which) if pads.size() else 0.

func overpass_block_window() -> bool:
	if g.phase!=g.Phase.LIVE or not g.six_on_six() or not g.is_human(0): return false
	if g.human.position.z<2.25 or g.Formation.zone(g.lineup_role(0),g.setter_zones[0]) not in [2,3,4]: return false
	if g.overpass_plan_flight==g.flight_number and g.overpass_action in ["spike","block"]: return true
	if g.flight_kind!="free" or g.overpass_flight!=g.flight_number: return false
	# A human may be the intended blocker, so there need not be a CPU plan.
	return absf(g.path_point(g.flight_end()).z-g.Net.NET_Z)<=1.85

func context() -> String:
	if g.warmup_control:
		if g.warmup_receiver==0 and (g.phase==g.Phase.READY or g.flight_kind=="free"): return "receive"
		if g.expected_hitter==0 or (g.warmup_hitter==0 and g.flight_kind=="pass" and g.possession_team==0): return "attack"
		return ""
	if g.phase==g.Phase.READY: return "serve" if g.is_human(g.server_index()) else "receive"
	if g.phase!=g.Phase.LIVE: return ""
	if overpass_block_window(): return "block"
	if g.flight_kind=="block" and g.receiving_team==0 and not g.blocks.has(0): return "receive"
	if g.six_on_six() and g.flight_kind=="free" and g.overpass_flight==g.flight_number: return "receive"
	if g.flight_kind=="pass" and g.human_can_set() and g.touches==1: return "set"
	if g.expected_hitter==0 or (not g.back_row_setter(0) and g.flight_kind=="pass" and g.possession_team==0 and g.touches==1): return "attack"
	var pre_set:bool=g.flight_kind=="pass" and g.possession_team==1 and g.touches==1
	var block_depth:=1.90 if pre_set else 2.25
	if g.human.position.z>=block_depth and (g.blocks.has(0) or g.possession_team==1 or g.expected_hitter>=g.team_size) and g.flight_kind!="serve": return "block"
	return "receive"

func can_send_free_ball() -> bool:
	if g.warmup_control: return false
	if not g.six_on_six() or g.phase!=g.Phase.LIVE or not g.is_human(0): return false
	if g.possession_team!=0 or g.receiving_team!=0 or g.last_player==0: return false
	return context()=="set" or (g.flight_kind=="set" and g.touches==2)

func handle(event:InputEvent) -> bool:
	if g.spectator: return false
	var button:=-1
	if event is InputEventJoypadButton:
		var pads:=StorySession.match_pads()
		if pads.size() and event.device!=pads[0]: return false
		for logical in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_LEFT_STICK,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]:
			if event.button_index==Xbox.physical(logical): button=logical
	elif event is InputEventKey and not event.echo:
		var key:int=event.physical_keycode if event.physical_keycode else event.keycode
		button={KEY_SPACE:JOY_BUTTON_A,KEY_Q:JOY_BUTTON_A,KEY_J:JOY_BUTTON_X,KEY_I:JOY_BUTTON_Y,KEY_L:JOY_BUTTON_B,KEY_Z:JOY_BUTTON_LEFT_SHOULDER,KEY_C:JOY_BUTTON_RIGHT_SHOULDER,KEY_V:JOY_BUTTON_LEFT_STICK,KEY_UP:JOY_BUTTON_DPAD_UP,KEY_DOWN:JOY_BUTTON_DPAD_DOWN,KEY_LEFT:JOY_BUTTON_DPAD_LEFT,KEY_RIGHT:JOY_BUTTON_DPAD_RIGHT}.get(key,-1)
		if key==KEY_Y: button=JOY_BUTTON_Y
		if key==KEY_B: button=JOY_BUTTON_B
		if key==KEY_SPACE and (context()=="attack" if event.pressed else owners.get(JOY_BUTTON_X)=="attack"): button=JOY_BUTTON_X
	if button<0: return false
	if handle_play_input(event): return true
	if event.is_pressed() and owners.has(button): return true
	var down:=event.is_pressed()
	var mode:=context() if down else str(owners.get(button,""))
	var pipe_button:=button==JOY_BUTTON_A and mode=="set" and playbook_enabled()
	if down and button==JOY_BUTTON_A and mode!="block" and not pipe_button and can_send_free_ball(): mode="free"
	# The entire chord can arrive between simulation ticks. Preserve the first
	# face release before erasing its owner, even if RB is released later.
	if not down and owners.has(button) and button in [JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_B] and queued_swing_lane<0 and not g.cpu_second_spike and wants_second_spike():
		queued_swing_lane=Setting.BUTTONS.find(button)
		queued_swing_time=g.elapsed
		owners.erase(button)
		return true
	if down: owners[button]=mode
	else: owners.erase(button)
	if down and mode in ["receive","attack"] and g.six_on_six() and g.is_human(0) and not playbook_enabled() and button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
		var route:String=g.attack_route_for(0)
		var idx:=Locations.ROUTES.find(route)
		if idx>=0 and g.stock_attack_lane(0).is_finite():
			var old:int=requested_locations.get(route,Locations.DEFAULTS[idx])
			requested_locations[route]=clampi(old+(1 if button==JOY_BUTTON_DPAD_RIGHT else -1),0,3)
			play_revision+=1
			preview_incoming_set()
			return true
	if down and mode in ["receive","attack"] and g.six_on_six() and g.is_human(0) and button in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN] and (g.phase==g.Phase.READY or g.phase==g.Phase.LIVE):
		requested_tempo=clampi(requested_tempo+(1 if button==JOY_BUTTON_DPAD_UP else -1),0,3)
		height_requested=true
		play_revision+=1
		StorySession.game_options.set_value("match","incoming_set_tempo",requested_tempo)
		StorySession.save_options()
		preview_incoming_set()
		return true
	if g.phase==g.Phase.LIVE and button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		if mode=="attack" and down:
			if button in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
				requested_tempo=clampi(requested_tempo+(1 if button==JOY_BUTTON_DPAD_UP else -1),0,3)
			else:
				g.attackers[0].cycle_spike_spin(1 if button==JOY_BUTTON_DPAD_RIGHT else -1)
		elif down and mode=="block": call_block(button)
		return true
	if mode=="serve":
		if button==JOY_BUTTON_A:
			var previous_release:float=service.release_at
			service.button(g,2 if service.spin==3 else 3,down)
			if not is_finite(previous_release) and is_finite(service.release_at) and not down and is_finite(service.contact_time):
				var error:=service.error()
				report("Serve",error,window_meter(error,ServeRules.SERVE_EARLY,ServeRules.SERVE_LATE,ServeRules.SERVE_PERFECT,true))
		if down and not g.serve_pending:
			var spin:int=ServeRules.flight_button(button)
			if spin>=0:
				service.spin=spin
				g.serve_style=2 if spin==3 else 3
				g.prepare_serve(g.serve_style,service.station)
			var toss:int=ServeRules.toss_button(button)
			if toss>=0:
				service.toss_hands=toss
				if g.serve_style>=2:
					g.serve.set_toss_carry_hand(toss)
					g.serve.hold_selected_toss_ball()
		if down and not g.serve_pending and button in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
			service.adjust_toss_height(1 if button==JOY_BUTTON_RIGHT_SHOULDER else -1)
		return true
	if button==JOY_BUTTON_A and not pipe_button:
		if mode=="free":
			if down:
				free_ball=true
				lane=1
				bump_set=true
				set_jump=false
				set_release=INF
				set_met=INF
				bump_touch=-INF
			elif free_ball and can_send_free_ball(): release_set()
		elif mode=="block":
			if down: load_block.begin(g.human)
			elif load_block.charging:
				block_buffer=clampf(load_block.seconds/load_block.FULL_LOAD,0.,1.)
				load_block.cancel()
				jump_if_ready()
		elif mode=="receive":
			reception.button(down,g)
			if not down: release_feedback()
		elif mode=="attack" and down: g.call_for_set()
		return true
	if button in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		modifiers.erase(button)
		if button==JOY_BUTTON_RIGHT_SHOULDER and not down and switch_spike_to_set(): return true
		if down: modifiers.append(button)
		if mode=="set":
			if down and button==JOY_BUTTON_RIGHT_SHOULDER and not playbook_enabled(): high=not high
			if down and button==JOY_BUTTON_RIGHT_SHOULDER and playbook_enabled() and not free_ball:
				arm_dump()
			if down and button==JOY_BUTTON_LEFT_SHOULDER and (lane>=0 or dump_call) and not is_finite(set_met): set_jump=true
		return true
	if mode=="set" and button==JOY_BUTTON_LEFT_STICK and down: show_arc=not show_arc
	var index:=3 if pipe_button else Setting.BUTTONS.find(button)
	if index<0: return true
	# A second-ball attack starts in set context, so the face button still
	# belongs to "set". Resolve the first release before normal set handling.
	if index<3 and second_swing_active():
		if is_finite(spike_error): return true
		if down:
			select_attack_lane(index)
		elif index==attack_lane:
			release_second_swing(g.elapsed)
		return true
	if mode=="set" and not free_ball:
		if down:
			dump_call=false
			# Retarget the airborne setter without restarting the jump or catch.
			pending_up=INF
			lane=index
			set_release=INF
			set_jump=set_jump or g.set_jumps[0].active or JOY_BUTTON_LEFT_SHOULDER in modifiers
			bump_set=false
		elif lane==index and context()=="set" and not fake_set:
			pending_up=g.elapsed
			pending_error=set_offset()
	elif mode=="attack":
		var driver=g.attackers[0]
		if down:
			spike_hold.press(index,attack_offset())
			select_attack_lane(index)
			spike_error=INF
			if feedback_text.begins_with("Attack release"): feedback_until=0.
			if g.expected_hitter==0: driver.queue_jump(Vector2.ZERO)
		elif index in spike_hold.buttons:
			spike_hold.release(index,attack_offset())
			if not spike_hold.buttons.is_empty():
				if attack_lane==index: select_attack_lane(spike_hold.buttons.back())
				return true
			if g.expected_hitter==0:
				spike_error=attack_offset()
				driver.release_approach_jump()
				var meter := attack_meter(spike_error,true)
				meter.value=attack_meter(spike_hold.meter_error(spike_error),true).value
				report("Attack release",spike_error,meter)
			else:
				attack_lane=-1
				spike_hold.clear()
	return true

func report(label:String,error:float,state:Dictionary) -> void:
	if not g.exhibition and not g.six_on_six() and state.get("released",false):
		var band:Vector2=state.contact
		var value:float=state.value
		ContactTiming.scored(label,error,state.grade=="Perfect",state.get("playable",value>=band.x and value<=band.y))
	g.record_action_timing(0,label,state)
	feedback=state.duplicate()
	feedback_until=g.match_clock+.7
	feedback_text="%s  /  %s  (%+d ms)"%[label,state.get("grade","Early" if error<0. else "Late"),roundi(error*1000.)]
	feedback["label"]=feedback_text
	feedback["offset"]=error

func jump_if_ready() -> void:
	var owner:String=owners.get(JOY_BUTTON_A,"")
	var early_hold:bool=owner=="attack" and g.flight_kind=="pass" and g.possession_team==1
	var take_over:bool=owner in ["receive","attack","set","free"] and overpass_block_window()
	if take_over or ((owner=="receive" or early_hold) and context()=="block" and g.flight_kind in ["pass","set"]):
		if take_over:
			free_ball=false
			lane=-1
			bump_set=false
			set_jump=false
		owners[JOY_BUTTON_A]="block"
		reception.held=false
		load_block.begin(g.human)
	if block_buffer<0. or g.blocks.has(0) or g.phase!=g.Phase.LIVE: return
	g.start_block(0)
	if g.blocks.has(0):
		var jump=g.blocks[0]
		jump.age=jump.START*block_buffer
		jump.net_heading=0.
		jump.aggressive_press=true
		jump.track_near_ball=false
		jump.jump_height=g.Block.loaded_height(maxf(.1,jump.jump_height),block_buffer)
		g.human.stamina.spend(5,"Block jump")
		block_buffer=-1.

# Stick directions are relative to the attacking team. Its +X is the
# opponent's right-front (zone 2), even after the teams switch ends.
func dump_zone() -> int:
	if not dump_call or not set_jump: return 0
	var stick:=Vector2(axis(JOY_AXIS_RIGHT_X),-axis(JOY_AXIS_RIGHT_Y))
	if stick.length()<.32 or stick.y<-.22: return 0
	if absf(stick.x)>.45*stick.y: return 2 if stick.x<0. else 4
	return 3

func back_dump() -> bool:
	if dump_zone()!=4: return false
	var rear:=Vector3(-3.85,0.,g.Net.NET_Z+2.8)
	return (rear-g.human.position).slide(Vector3.UP).dot(g.human.basis.z)<-.05

func aim_set() -> Vector3:
	if dump_call:
		var zone:=dump_zone()
		var x:float=(3-zone)*2.85 if zone else g.human.position.x*.65
		return Vector3(-3.85 if back_dump() else x,Flight.FLOOR,g.Net.NET_Z+2.8)
	if playbook_enabled() and not bump_set and lane>=0:
		var route: String=Playbook.Routes[lane]
		var hitter: int=g.manual_play_hitter(route)
		if hitter>=0: return g.manual_play_lane(hitter,forecast_set_origin())
	if lane==3: return Vector3(0.,.065,1.46)
	var x:float=-3.75*bump_lateral if bump_set else [3.75,0.,-3.75][maxi(0,lane)]
	return Vector3(x,.065,3.2)

func set_apex() -> float:
	var apex:=5.20 if high else 3.65
	if g.six_on_six() and absf(aim_set().x)>2.5:
		apex=g.manual_pin_apex(0,Hands.contact_center(g.human),apex)
	return apex

func draw_set_arc() -> void:
	var origin:=Hands.contact_center(g.human)
	var driver=g.attackers[0]
	var apex:=maxf(origin.y+.18,set_apex())
	var motion:Vector3=driver.set_toward_pin(origin,aim_set(),apex,driver.set_contact_height(apex))
	var duration:float=driver.descending_time(origin,motion,driver.set_contact_height(apex))
	if playbook_enabled() and not bump_set and lane>=0:
		var hitter: int=g.manual_play_hitter(Playbook.Routes[lane])
		if hitter>=0:
			var plan: Dictionary=g.manual_play_trajectory(hitter,g.frames[0].to_local(origin))
			duration=plan.time
			motion=(g.frames[0].to_global(plan.pin)-origin)/duration+Vector3.UP*.5*Flight.GRAVITY*duration
	g.trajectory.clear_surfaces()
	g.trajectory.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,g.trajectory_style)
	for i in 33:
		var t:=duration*i/32.
		g.trajectory.surface_add_vertex(origin+motion*t+Vector3.DOWN*Flight.GRAVITY*.5*t*t)
	g.trajectory.surface_end()
	g.trajectory_node.show()

func set_offset() -> float:
	if is_finite(set_met): return g.elapsed-set_met-.055+Setting.RELEASE_ADVANCE
	if bump_set: return g.elapsed-g.arrival(g.human.height_cm*.0055)
	return g.elapsed-g.arrival(2.4 if set_jump else g.human.height_cm*.0108)+Setting.RELEASE_ADVANCE

func setting_meter(error:float,released:bool) -> Dictionary:
	var window:=Setting.set_window(g.human,bump_set)
	var late:=window+.055 if bump_set else minf(window,Setting.HAND_CUSHION-.055+Setting.RELEASE_ADVANCE)
	return window_meter(error,-window-.065,late,Setting.BUMP_ON_TIME if bump_set else Setting.ON_TIME,released)

func release_set() -> void:
	set_release=pending_up if is_finite(pending_up) else g.elapsed
	var error:=pending_error if is_finite(pending_up) else set_offset()
	pending_up=INF
	report("Free ball" if free_ball else "Set",error,setting_meter(error,true))

func attack_offset() -> float:
	return g.elapsed-g.attackers[0].pin_arrival+Attack.RELEASE_LEAD+Attack.GRADE_ADVANCE

func select_attack_lane(index:int) -> void:
	attack_lane=index
	aim=Vector3([3.75,0.,-3.75][index],.065,9.)

func attack_release_valid() -> bool:
	return spike_error>=Attack.EARLY_LIMIT and spike_error<=Attack.LATE_LIMIT

func attack_meter(error:float,released:bool) -> Dictionary:
	var clean:=error>=-Attack.CLEAN_EARLY and error<=Attack.CLEAN_LATE
	return {"value":clampf(inverse_lerp(Attack.METER_START,Attack.METER_END,error),0.,1.),"perfect":Vector2(inverse_lerp(Attack.METER_START,Attack.METER_END,-Attack.CLEAN_EARLY),inverse_lerp(Attack.METER_START,Attack.METER_END,Attack.CLEAN_LATE)),"contact":Vector2(inverse_lerp(Attack.METER_START,Attack.METER_END,Attack.EARLY_LIMIT),inverse_lerp(Attack.METER_START,Attack.METER_END,Attack.LATE_LIMIT)),"released":released,"grade":"Perfect" if clean else ("Early" if error<0. else "Late")}

func window_meter(error:float,early:float,late:float,green:float,released:bool) -> Dictionary:
	return preload("res://scripts/tryout_player_ring.gd").window_meter(error,early,late,green,released)

func timing() -> Dictionary:
	if g.phase==g.Phase.READY and g.serve_pending and g.is_human(g.server_index()):
		return window_meter(service.error(),ServeRules.SERVE_EARLY,ServeRules.SERVE_LATE,ServeRules.SERVE_PERFECT,is_finite(service.release_at))
	if g.match_clock<feedback_until: return feedback
	if not reception.motion.is_empty():
		var result:=reception.meter(g,g.ball.global_position).duplicate()
		result.merge({"perfect":Vector2(.33,.67),"contact":Vector2(.08,.90),"released":not reception.held})
		return result
	if load_block.charging: return window_meter(load_block.seconds/load_block.FULL_LOAD-.65,-.65,.35,.11,false)
	if free_ball or (context()=="set" and lane>=0): return setting_meter(set_offset(),is_finite(set_release))
	if second_swing_active() and attack_lane>=0:
		return attack_meter(spike_error if is_finite(spike_error) else attack_offset(),is_finite(spike_error))
	if g.expected_hitter==0 and attack_lane>=0:
		var offset := attack_offset()
		var state := attack_meter(spike_error if is_finite(spike_error) else offset,is_finite(spike_error))
		state.value=attack_meter(spike_hold.meter_error(offset),false).value
		return state
	return {}

func release_feedback() -> void:
	if not reception.grade.is_empty():
		var state:=reception.grade.duplicate()
		state.merge({"perfect":Vector2(.33,.67),"contact":Vector2(.08,.90),"released":true})
		report("Dig" if g.defensive_ball() else "Pass",state.offset,state)

func flight_changed(kind:String,from:int,hitter:int=-1,set_pin:=Vector3.INF) -> void:
	queued_swing_lane=-1
	fake_set=false
	dump_call=false
	tip_guard={}
	var set_away:=kind=="set" and set_pin.is_finite() and absf(set_pin.x-g.human.global_position.x)>1.65
	if (owners.get(JOY_BUTTON_A)=="block" or block_buffer>=0.) and (kind!="pass" and kind!="set" or set_away or g.team(from)==0):
		load_block.cancel()
		block_buffer=-1.
		if owners.get(JOY_BUTTON_A)=="block": owners[JOY_BUTTON_A]="cancelled"
	reception.closest_receive_gap=INF
	reception.miss_offset=INF
	reception.miss_grade=""
	if from==0 and g.recoveries.has(0) and reception.owns_pose(g.human):
		g.finish_mapped_receive_pose(reception)
	else:
		reception.stop_pose()
	set_met=INF
	pending_up=INF
	set_stance=Vector3.ZERO
	pose_aim=Vector3.INF
	bump_touch=-INF
	set_release=INF
	set_jump=false
	standing_fallback=false
	lane=-1
	bump_set=false
	free_ball=false
	if kind!="set" or hitter!=0:
		attack_lane=-1
		spike_error=INF
		spike_hold.clear()

# A player can hold a target while moving into a set or approach.
# Preserve its release owner when the previous touch changes the rally role.
func second_swing_active() -> bool:
	if not g.cpu_second_spike or g.flight_kind!="pass": return false
	var driver=g.attackers[0]
	return driver.enabled and driver.setter==g.human and driver.stage==driver.Stage.SET

func switch_spike_to_set() -> bool:
	if is_finite(spike_error) or not second_swing_active() or context()!="set": return false
	var driver=g.attackers[0]
	var selected:=-1
	for button in owners:
		var slot:=Setting.BUTTONS.find(button)
		if slot in [0,1,2]: selected=slot
	if selected<0: return false
	# Hand the active jump to the setter so the same arc continues through release.
	if driver.jump.active:
		var spare=g.set_jumps[0]
		g.set_jumps[0]=driver.jump
		driver.jump=spare
		var jump=g.set_jumps[0]
		jump.attack_arm_lift=false
		var lead:float=driver.approach_expected_hit_at-driver.clock
		if jump.elapsed<jump.load_duration() and is_finite(lead):
			var target:Vector3=g.frames[0].to_local(g.path_point(g.elapsed+lead))
			jump.fit_spike_carry(target-Vector3.BACK*.16,lead+jump.elapsed-jump.load_duration(),true)
		g.jump_set_started[0]=true
	driver.enabled=false
	driver.approach_jump_queued=false
	driver.approach_space_held=false
	driver.swing_target.hide()
	g.cpu_second_spike=false
	attack_lane=-1
	lane=selected
	set_jump=true
	dump_call=false
	bump_set=false
	set_stance=Vector3.ZERO
	pose_aim=Vector3.INF
	pending_up=INF
	set_release=INF
	fake_set=true
	return true

func release_second_swing(at:float) -> void:
	spike_error=attack_offset()-(g.elapsed-at)
	g.attackers[0].release_approach_jump()
	report("Attack release",spike_error,attack_meter(spike_error,true))

func try_second_swing() -> void:
	if queued_swing_lane<0 and not wants_second_spike(): return
	if g.start_second_ball_spike(0) and queued_swing_lane>=0:
		select_attack_lane(queued_swing_lane)
		release_second_swing(queued_swing_time)
	queued_swing_lane=-1

func wants_second_spike() -> bool:
	if queued_swing_lane>=0: return true
	if not owners.has(JOY_BUTTON_RIGHT_SHOULDER) or free_ball or is_finite(set_met): return false
	if not (owners.has(JOY_BUTTON_X) or owners.has(JOY_BUTTON_Y) or owners.has(JOY_BUTTON_B)): return false
	return playbook_enabled() and context()=="set" and not g.set_jumps[0].active

func arm_dump() -> void:
	if is_finite(set_met): return
	dump_call=true
	lane=-1
	pending_up=INF
	set_release=INF
	bump_set=false
	set_jump=g.set_jumps[0].active or width_held()

func claim_held_target() -> void:
	var mode:=context()
	if free_ball or mode not in ["set","attack"]: return
	if mode=="set" and playbook_enabled() and owners.get(JOY_BUTTON_RIGHT_SHOULDER)=="receive" and JOY_BUTTON_RIGHT_SHOULDER in modifiers:
		owners[JOY_BUTTON_RIGHT_SHOULDER]="set"
		arm_dump()
		return
	for key in owners:
		var index:=Setting.BUTTONS.find(key)
		if index<0: continue
		var previous_mode: String=owners[key]
		# X/Y/B have no blocking action. Keep a shot held during coverage
		# available as the rally transitions back to our attack.
		if previous_mode not in ["receive","attack"] and not (mode=="attack" and previous_mode in ["block","set",""]): continue
		owners[key]=mode
		if mode=="set":
			lane=index
			set_jump=JOY_BUTTON_LEFT_SHOULDER in modifiers
		else:
			spike_hold.press(index,attack_offset())
			select_attack_lane(index)

func attack_step(dt:float) -> void:
	var driver=g.attackers[0]
	var second:=second_swing_active()
	if second and not is_finite(spike_error):
		var selected:=-1
		for button in owners:
			var slot:=Setting.BUTTONS.find(button)
			if slot in [0,1,2]: selected=slot
		if selected>=0 and selected!=attack_lane: select_attack_lane(selected)
	driver.swing_target.visible=second or (g.expected_hitter==0 and g.flight_kind=="set")
	if not driver.swing_target.visible: return
	if attack_lane<0:
		driver.swing_target.position=Vector3(driver.swing_aim.x,.065,driver.swing_aim.z)
		return
	var lane_x:float=[3.75,0.,-3.75][attack_lane]
	if second or driver.jump.active:
		var move:=Vector2(axis(JOY_AXIS_LEFT_X),axis(JOY_AXIS_LEFT_Y))
		var pace := 1.35 if Perks.active(g.human.attributes,"Spike placement") else 1.
		aim.x=clampf(aim.x-move.x*3.*dt*pace,lane_x-2.5,lane_x+2.5)
		aim.z=clampf(aim.z-move.y*10.*dt*pace,4.65,16.)
	if second:
		# The approach stick also steers the shot. Keep the marker inside the lines.
		var edge:float=g.CourtDimensions.HALF_WIDTH-.20
		aim.x=clampf(aim.x,-edge,edge)
		aim.z=minf(aim.z,g.Net.NET_Z+g.CourtDimensions.HALF_LENGTH-.20)
	driver.aim_swing(aim)
	if second:
		driver.rally_shot="spike"
		return
	var last:int=-1 if modifiers.is_empty() else modifiers.back()
	driver.rally_shot="roll" if last==JOY_BUTTON_LEFT_SHOULDER else ("tip" if last==JOY_BUTTON_RIGHT_SHOULDER else "spike")

func aim_bump(stick:Vector2) -> void:
	if stick.length()>.55 and (lane<0 or bump_set) and not is_finite(set_release):
		bump_set=true
		bump_lateral=stick.normalized().x
		lane=0 if stick.x<-.32 else (2 if stick.x>.32 else 1)
	elif bump_set and stick.length()<.25 and not is_finite(set_release): release_set()

static func jump_set_assist_radius(skill: float) -> float:
	return lerpf(.66,1.22,clampf(skill/100.,0.,1.))

# The jumping pocket reaches the descending pass above the release meter's
# reference height. Lead along the actual path, including lateral drift.
func jumping_pocket_time(at:float) -> float:
	return clampf(g.arrival(2.68),at-.10,at)

# Feed the existing acceleration and footwork controller, in camera space.
# The same projected foot position drives both the ring and ground assist.
func setting_spot() -> Vector3:
	var height:float=g.human.height_cm*.0108
	var at:float=g.arrival(height)
	if not is_finite(at) or at<g.elapsed: return Vector3.INF
	var point:Vector3=g.frames[0].to_local(g.path_point(at))
	if point.y<height-.25 or point.z>g.Net.NET_Z-g.Net.RADIUS: return Vector3.INF
	var heading:Vector3=zone_four_heading() if square_four() else g.human.basis.z.slide(Vector3.UP).normalized()
	return point.slide(Vector3.UP)-heading*.19

var guiding_set:=false

func jump_set_steps(stick:Vector2,controls:RefCounted) -> Vector2:
	guiding_set=false
	if bump_set or is_finite(set_met) or g.set_jumps[0].active or fake_set: return stick
	if not set_jump or (standing_fallback and not dump_call) or lane<0:
		if dump_call: return stick
		var spot:=setting_spot()
		if not spot.is_finite(): return stick
		var seconds:float=g.arrival(g.human.height_cm*.0108)-g.elapsed
		if seconds>.88: return stick
		var step:Vector3=(spot-g.human.position).slide(Vector3.UP)
		var distance:=step.length()
		var input:=Vector2(step.dot(controls.match_move_direction(Vector2.RIGHT)),step.dot(controls.match_move_direction(Vector2.DOWN)))
		var toward:=input.normalized()
		var alignment:=stick.dot(toward)
		if alignment<-.45 or (distance>1.12 and alignment<.32) or (lane<0 and stick.length()<.2): return stick
		if distance>2.8: return stick
		guiding_set=true
		var pace:=smoothstep(.04,.58,distance)
		var blend:=1.-smoothstep(.48,1.95,distance)*.65
		return stick.normalized().lerp(toward,blend).limit_length(1.)*pace
	var at:float=g.arrival(2.4)
	var left:float=at-g.elapsed
	if left<.39 or left>1.05: return stick
	var target:Vector3=g.frames[0].to_local(g.path_point(jumping_pocket_time(at)))
	var actor:Node3D=g.human
	var gap:Vector3=(target-actor.position-setup_heading()*.19).slide(Vector3.UP)
	var radius:=lerpf(1.5,2.,sqrt(clampf(actor.effective_rating("Hand setting")*.01,0.,1.)))
	if target.y<2.29 or target.z>g.Net.NET_Z-g.Net.RADIUS or (target-actor.position).slide(Vector3.UP).length()>radius: return stick
	var right:Vector3=controls.match_move_direction(Vector2.RIGHT)
	var forward:Vector3=controls.match_move_direction(Vector2.DOWN)
	var toward:=Vector2(gap.dot(right),gap.dot(forward))
	if stick.dot(toward.normalized())<-.55: return stick
	var pace:=clampf((gap.length()-.28)/maxf(.35,(left-.36)*4.),0.,1.)
	return (toward.normalized()*pace+stick*.12).limit_length(1.)

func start_manual_set_jump() -> void:
	if dump_call and not set_jump: return
	if bump_set or is_finite(set_met) or g.jump_set_started[0] or g.set_jumps[0].active: return
	if standing_fallback and not dump_call:
		set_jump=false
		return
	if not set_jump and not playbook_enabled(): return
	var hand_ball: float=g.arrival(2.4)
	var remaining: float=hand_ball-g.elapsed
	if remaining>.406: return
	var actor: Node3D=g.human
	var frame: Node3D=g.frames[0]
	var guide_at:=jumping_pocket_time(hand_ball) if set_jump else hand_ball
	var ball: Vector3=frame.to_local(g.path_point(guide_at))
	var facing:=setup_heading()
	if facing.is_zero_approx(): facing=actor.basis.z.normalized()
	var pocket := actor.position+facing*.19
	var offset := (ball-pocket).slide(Vector3.UP)
	var radius := jump_set_assist_radius(actor.effective_rating("Hand setting"))
	var guide: bool=remaining>=.19 and ball.y>=2.29 and ball.z<=g.Net.NET_Z-g.Net.RADIUS and offset.length()<=radius
	if not dump_call and not fake_set:
		# Check the same load, glide speed and net limit as the jump controller.
		var glide:=minf(.93,maxf(0.,guide_at-g.elapsed-.07)*3.4)
		var reachable:=offset.limit_length(glide)
		reachable.z=minf(reachable.z,maxf(0.,g.Net.NET_Z-.60-actor.position.z))
		if not guide or offset.distance_to(reachable)>.24:
			standing_fallback=true
			set_jump=false
			return
	if not set_jump:
		if not guide or offset.length()<.49: return
		var standing_at: float=g.arrival(actor.height_cm*.0108)
		var standing: Vector3=frame.to_local(g.path_point(standing_at))
		if (standing-pocket).slide(Vector3.UP).length()<.49: return
		if is_finite(set_release) and set_release<hand_ball-Setting.set_window(actor,false)-.065: return
		set_jump=true
	g.jump_set_started[0]=true
	var jump = g.set_jumps[0]
	jump.front_limit=maxf(actor.position.z,g.Net.NET_Z-.60)
	jump.begin_set_jump(actor,.07,.52)
	if guide and offset.length()>.08:
		var move := offset.move_toward(Vector3.ZERO,.045).limit_length(.93)
		move.z=minf(move.z,jump.front_limit-actor.position.z)
		jump.guide_set_jump(move,guide_at-g.elapsed-jump.load_duration())
		g.trace.write("jump_set_assist",g.match_clock,{"ball":ball,"offset":offset,"glide":jump.approach_lunge,"radius":radius})


func manual_set(previous:float) -> bool:
	if g.cpu_second_spike and g.attackers[0].setter==g.human: return false
	if wants_second_spike(): return false
	if free_ball: return can_send_free_ball() and g.can_play_forearms(0) and bump_step(previous)
	if context()!="set": return false
	if not dump_call and not fake_set: aim_bump(Vector2(axis(JOY_AXIS_RIGHT_X),axis(JOY_AXIS_RIGHT_Y)))
	if lane<0 and not dump_call: return false
	var actor=g.human
	var point:Vector3=g.ball.global_position
	var hands:=Hands.contact_center(actor)
	# Wait for a replacement button, never beyond the start of the throw.
	# Grade the original button-up time, independent of the wait.
	if is_finite(pending_up) and (g.elapsed-pending_up>=SWITCH_GRACE or g.elapsed-set_met>=Hands.gather_seconds()):
		release_set()
	start_manual_set_jump()
	var offset:=set_offset()
	g.animated[0]=true
	if not bump_set:
		if is_finite(set_met):
			point=Hands.gather_target(actor,actor.to_global(gather_entry),g.elapsed-set_met)
		var facing:=setup_heading() if not fake_set or square_four() else Vector3.BACK
		Ground.face(actor,facing,maxf(0.,g.elapsed-previous),7.5 if square_four() else 3.33)
		var forehead:Vector3=actor.global_position+Vector3.UP*actor.height_cm*.0108+actor.global_basis.z*.19
		var goal:Vector3=forehead+(point-forehead).limit_length(.43)*(1.-smoothstep(.12,.8,absf(offset)))
		var desired:Vector3=g.frames[0].to_global(aim_set())-point
		if not pose_aim.is_finite(): pose_aim=desired
		else: pose_aim=pose_aim.lerp(desired,1.-exp(-28.*maxf(0.,g.elapsed-previous)))
		var push:=pose_aim
		if dump_call and set_jump:
			# A neutral guard, never the back-set windup or two-hand release.
			goal=Hands.high_guard(actor)
			push=actor.global_basis.z
		Hands.standing_set(actor,goal,push,push.normalized(),-1.,smoothstep(-.53,-.16,offset))
		if dump_call and set_jump:
			if offset<-.26 or not g.set_jumps[0].active or actor.position.y<=g.PLAYER_GROUND_Y+.06: return false
			var back:=back_dump()
			if tip_guard.get("back",false)!=back: tip_guard={}
			tip_guard.back=back
			tip_guard.offset=offset
			Hands.keep_dump_guard(actor,tip_guard,1.)
			var brush:Vector3=desired.slide(Vector3.UP).normalized() if dump_zone()!=0 else g.frames[0].global_basis.z.normalized()
			var tip:=Hands.left_dump_tip(actor,point,brush,smoothstep(-.25,-.136,offset) if back else smoothstep(-.26,-.09,offset))
			var candidate:Vector3=tip_guard.probe if back else tip
			var touch:=Geometry3D.get_closest_point_to_segment(candidate,g.path_point(previous),point)
			if back and candidate.distance_to(touch)>g.Net.RADIUS+.035: return false
			if offset<-.145 or tip.distance_to(touch)>g.Net.RADIUS+.035 or g.frames[0].to_local(touch).z>=g.Net.NET_Z: return false
			g.platforms[0].touch_time=g.elapsed
			g.receive_contact(0,touch,Vector3.UP*6.,2)
			return true
		var proximity:=Hands.approach(actor,point)
		if proximity>0. and not is_finite(set_met):
			# A converted spike carries the shoulder past a normal setting pocket.
			# Reach for the ball through the existing arm solver on that jump.
			var reach:=.88 if fake_set else .55
			Hands.cradle(actor,Hands.high_guard(actor).lerp(point,reach*proximity),1.,false,proximity)
		hands=Hands.contact_center(actor)
		if not is_finite(set_met):
			if (set_jump or dump_call) and offset<-.40: return false
			var previous_ball: Vector3=g.path_point(previous)
			var closest:=Geometry3D.get_closest_point_to_segment(hands,previous_ball,point)
			var tight:=Hands.tight_set_pocket(g.frames[0].to_local(closest))
			if hands.distance_to(closest)<=(.68 if tight else .29):
				set_met=g.elapsed
				set_point=closest
			elif Perks.active(actor.attributes,"Hand setting") and absf(offset)<.15:
				var side := "l" if GymContact.palm(actor,"l").distance_squared_to(point)<GymContact.palm(actor,"r").distance_squared_to(point) else "r"
				GymContact.track_hands(actor,point,true,1.,159.,.36,side)
				var palm := GymContact.palm(actor,side)
				closest=Geometry3D.get_closest_point_to_segment(palm,previous_ball,point)
				if palm.distance_to(closest)<=g.Net.RADIUS+.065:
					set_met=g.elapsed
					set_point=closest
		if not is_finite(set_met): return false
		var age:float=g.elapsed-set_met
		if age>Setting.HAND_CUSHION and not is_finite(set_release): return false
		if age==0.:
			g.mark_contact(0,"hand")
			gather_entry=actor.to_local(set_point)
			if dump_call or fake_set: set_release=set_met
		if is_finite(set_release) and (set_release<set_met-Setting.set_window(actor,false)-.065 or set_release>set_met+Setting.HAND_CUSHION): return false
		var entry:Vector3=actor.to_global(gather_entry)
		var half:=Hands.gather_seconds()
		var start:=maxf(half,set_release-set_met)
		var throw_progress:=smoothstep(start,start+half,age+.000001) if is_finite(start) else 0.
		var pocket:=Hands.gather_target(actor,entry,age)
		var direction:Vector3=((g.frames[0].to_global(aim_set())-pocket).slide(Vector3.UP).normalized()*.52+Vector3.UP).normalized()
		var compression:=lerpf(Hands.approach(actor,entry),1.,smoothstep(0.,half,age))*(1.-throw_progress)
		set_point=Hands.cradle(actor,pocket+direction*.19*throw_progress,1.,false,compression)
		g.ball.global_position=set_point
		if throw_progress<1.:
			g.held_ball=true
			return true
	else: return bump_step(previous)
	g.platforms[0].height=set_apex()
	g.platforms[0].hand_setting=true
	g.platforms[0].release_time=set_release
	g.platforms[0].touch_time=g.elapsed
	var contact:=set_point
	g.receive_contact(0,contact,Vector3.UP*6.,2 if set_jump else 1)
	if g.recoveries.has(0):
		var target:Vector3=g.attackers[0].rally_set_target if g.flight_kind=="set" else aim_set()
		var push:Vector3=g.frames[0].to_global(target)-contact
		if g.flight_kind in ["free","dump"]: push=g.velocity
		g.recoveries[0]["set_push"]={"point":contact,"direction":push}
	return true

func bump_step(previous:float) -> bool:
	var actor=g.human
	var point:Vector3=g.ball.global_position
	var sampler=g.platforms[0]
	var height:float=actor.height_cm*.0055
	var at:float=g.arrival(height)
	var predicted:Vector3=g.path_point(at)
	var remaining:float=at-g.elapsed
	sampler.apply_pose(sampler.contact_frame,1.-smoothstep(.14,.48,remaining))
	sampler.pose_bump_receive(-remaining)
	predicted.y=clampf(predicted.y,actor.position.y+.27,actor.position.y+actor.height_cm*.0081)
	sampler.reach_platform(predicted-sampler.platform_center(),1.-smoothstep(.055,.38,remaining),.77,true,false)
	var before:Vector3=g.path_point(previous)
	var hit:=Setting.bump_overlap(actor,before,point)
	if before.y>point.y and hit.gap<=.36:
		bump_touch=g.elapsed
		bump_point=hit.point
	if not is_finite(set_release) or g.elapsed-bump_touch>Setting.BUMP_ON_TIME+.035: return false
	var timing:float=set_release-at
	if timing< -Setting.set_window(actor,true)-.065 or timing>Setting.set_window(actor,true)+.055: return false
	sampler.destination=Vector2(aim_set().x,aim_set().z)
	sampler.forearm_setting=true
	sampler.height=set_apex()
	sampler.touch_time=g.elapsed
	g.receive_contact(0,bump_point,Vector3.UP*6.,0,free_ball)
	return true
