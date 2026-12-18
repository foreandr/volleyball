extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var story = root.get_node("StorySession")
	var profiles = load("res://scripts/player_profile.gd")
	story.offline_size=6
	story.offline_away_size=6
	story.offline_controller=0
	story.career_scrimmage=true
	story.offline_clubs.clear()
	story.offline_roster.clear()
	for side in 2:
		for role in ["Setter","P1","M1","Opposite","P2","M2"]:
			var athlete: Dictionary=profiles.clean({"name":"Test "+role,"position":role,"Hand setting":95,"height_cm":190.,"vertical_in":35.})
			story.offline_roster.append(athlete)
	change_scene_to_file("res://scenes/offline_match.tscn")
	await scene_changed
	var page = current_scene
	page.set_process(false)
	var game = page.game
	game.service_team=1
	game.begin_point()
	assert(game.manual.playbook_enabled() and game.manual.play_choice==0)
	var left: int=game.manual_play_hitter("left")
	var middle: int=game.front_middle(0)
	var right: int=game.manual_play_hitter("right")
	assert(left>=0 and middle>=0 and right>=0)
	game.manual.tempo_slot=0
	game.manual.base_tempos.assign([1,0,1,1])
	game.manual.route_steps.assign([0,0,0,0])
	var origin: Vector3=game.manual.Playbook.DefaultOrigin
	var base: Dictionary=game.manual_play_trajectory(left,origin)
	assert(base.tempo==1)
	var initial=game.manual.base_tempos.duplicate()
	for slot in game.manual.Playbook.DisplayOrder:
		var hitter:int=game.manual_play_hitter(game.manual.Playbook.Routes[slot])
		assert(hitter>=0 and game.manual.tempo_slot==slot)
		var before:Vector3=game.manual_play_lane(hitter,origin)
		call_play(game,game.manual.Xbox.physical(JOY_BUTTON_LEFT_SHOULDER))
		call_play(game,JOY_BUTTON_DPAD_RIGHT)
		assert(game.manual.tempo_slot==slot and game.manual.base_tempos==initial)
		assert(is_equal_approx(game.manual_play_lane(hitter,origin).x,before.x-.25))
		call_play(game,JOY_BUTTON_DPAD_LEFT)
		call_play(game,game.manual.Xbox.physical(JOY_BUTTON_LEFT_SHOULDER),false)
		assert(game.manual_play_lane(hitter,origin).is_equal_approx(before))
		var peaks:={}
		for n in 5: call_play(game,JOY_BUTTON_DPAD_DOWN)
		for n in 4:
			var plan:Dictionary=game.manual_play_trajectory(hitter,origin)
			assert(plan.tempo==n)
			peaks[n]=plan.apex
			if slot==1: assert(game.planned_middle_tempo(0)==plan.tempo)
			call_play(game,JOY_BUTTON_DPAD_UP)
		for n in 3: call_play(game,JOY_BUTTON_DPAD_UP)
		assert(game.manual.base_tempos[slot]==3)
		for n in range(3-initial[slot]): call_play(game,JOY_BUTTON_DPAD_DOWN)
		assert(game.manual.base_tempos==initial)
		assert(peaks[3]>peaks[2] and peaks[2]>peaks[1] and peaks[1]>peaks[0])
		call_play(game,JOY_BUTTON_DPAD_RIGHT)
	for n in 3: call_play(game,JOY_BUTTON_DPAD_RIGHT)
	assert(game.manual.tempo_slot==2)
	for slot in [3,1,0,0,0]:
		call_play(game,JOY_BUTTON_DPAD_LEFT)
		assert(game.manual.tempo_slot==slot)
	for key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var event:=InputEventKey.new()
		event.pressed=true
		event.physical_keycode=key
		for n in 6: assert(game.manual.handle_play_input(event))
		if key==KEY_LEFT: assert(game.manual.tempo_slot==0)
		if key==KEY_RIGHT: assert(game.manual.tempo_slot==2)
		if key==KEY_UP: assert(game.manual.base_tempos[2]==3)
		if key==KEY_DOWN: assert(game.manual.base_tempos[2]==0)
	call_play(game,JOY_BUTTON_DPAD_UP)
	game.manual.load_routes()
	assert(game.manual.tempo_slot==2 and game.manual.base_tempos==initial)
	print("PASS controller and keyboard boundaries, reverse steps, width and reload")
	page.club_calls.open_call(game)
	page.club_calls.advance(.1)
	var rig: Skeleton3D=game.human.skeleton
	var knuckle:=rig.find_bone("pinky_01_r")
	var base_sign:=rig.get_bone_pose_rotation(knuckle)
	game.manual.select_play(1)
	page.club_calls.advance(.1)
	assert(not base_sign.is_equal_approx(rig.get_bone_pose_rotation(knuckle)))
	assert(game.attack_lane_for(left).x<base.pin.x-1.)
	page.setter_playbook.update_view(game,.2)
	assert(page.setter_playbook.visible and page.setter_playbook.paths.size()==4 and page.setter_playbook.cards[2].button_pressed)
	assert(page.setter_playbook.anchor_left==0. and page.setter_playbook.anchor_top==1.)
	print("PASS pre-serve audible changes the hand signal, route arrows, and trajectory card")

	stage_pass(game,origin)
	game.manual.select_play(0)
	assert(game.attack_lane_for(left).x>4.)
	game.manual.select_play(1)
	var inside: Dictionary=game.manual_play_trajectory(left,origin)
	assert(absf(inside.pin.x-2.81)<.01 and inside.tempo==1)
	game.manual.advance_audible_gesture()
	assert(game.manual.play_gesture_visible)
	game.manual.lane=0
	assert(game.hitter_for_set(0)==left and absf(game.set_pin_for(0).x-2.81)<.01)
	var start: Vector3=game.players[left].position
	game.position_attack(.1)
	assert(not game.players[left].position.is_equal_approx(start))
	seed(7713)
	game.receive_contact(0,origin,Vector3.UP*6.,1)
	assert(game.flight_kind=="set" and game.expected_hitter==left and game.actual_tempo==1)
	assert(absf(game.attackers[0].rally_set_target.x-2.81)<.70)
	print("PASS live Inside 4 changes the CPU hitter's run and the actual set landing")

	stage_pass(game,origin)
	game.manual.select_play(2)
	if not game.is_back_row_opposite(right):
		assert(absf(game.manual_play_trajectory(right,origin).pin.x+2.78)<.01)
	game.manual.select_play(3)
	assert(game.manual_play_trajectory(left,origin).tempo==0)
	assert(game.manual_play_trajectory(middle,origin).tempo==1)
	game.quick_flight[0]=game.flight_number
	game.players[middle].position.y=.90
	assert(game.manual_play_trajectory(middle,origin).tempo==0)
	var off_net := Vector3(-1.4,2.6,.90)
	assert(game.manual_play_trajectory(left,off_net).tempo in [1,2])
	assert(game.manual_play_trajectory(middle,off_net).tempo==2)
	game.manual.lane=1
	game.receive_contact(0,off_net,Vector3.UP*6.,1)
	assert(game.flight_kind=="set" and game.expected_hitter==middle and game.actual_tempo==2)
	print("PASS Fast and 61, grounded/airborne middle, and a legal high out-of-system middle option")
	check_jump_set_assist(game)
	check_pipe_calls(game)
	page.queue_free()
	await process_frame
	quit()

func call_play(game,physical: int, down:=true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index=physical
	var pads:=Input.get_connected_joypads()
	if not pads.is_empty(): event.device=pads[0]
	event.pressed=down
	assert(game.manual.handle(event))

func stage_pass(game, origin: Vector3) -> void:
	game.phase=game.Phase.LIVE
	game.possession_team=0
	game.touches=1
	game.human.position=Vector3(origin.x,.04,origin.z)
	game.launch(Vector3(origin.x,1.2,origin.z),Vector3.UP*6.9,"pass",1)
	game.rally_setter=0

func check_jump_set_assist(game) -> void:
	assert(game.manual.jump_set_assist_radius(95.)>game.manual.jump_set_assist_radius(20.))
	game.begin_point()
	var meet := Vector3(-1.4,2.4,2.18)
	stage_pass(game,meet)
	game.human.position.z=3.16
	var start: Vector3=game.human.position
	game.manual.lane=0
	var touched:=false
	var launched:=false
	for tick in 180:
		var dt:=1./120.
		var previous: float=game.elapsed
		game.elapsed+=dt
		game.advance_set_jumps(dt)
		game.ball.global_position=game.path_point(game.elapsed)
		assert(game.flight_kind=="pass")
		game.manual.manual_set(previous)
		launched=game.flight_kind=="set"
		if launched: break
		if is_finite(game.manual.set_met) and not touched:
			assert(not is_finite(game.manual.set_release) and game.flight_kind=="pass")
			assert(game.manual.set_jump and game.human.position.z<start.z-.25 and game.human.position.y>start.y+.20)
			touched=true
			game.manual.release_set()
	assert(touched and launched and game.flight_kind=="set")

	game.begin_point()
	stage_pass(game,meet)
	game.human.position.x=meet.x+2.0
	game.manual.lane=0
	game.elapsed=game.arrival(2.4)-.32
	game.manual.start_manual_set_jump()
	assert(not game.set_jumps[0].active)
	game.begin_point()
	stage_pass(game,meet)
	game.manual.lane=0
	game.manual.set_jump=true
	game.human.position.x+=.95
	game.elapsed=game.arrival(2.4)-.21
	game.manual.start_manual_set_jump()
	assert(not game.manual.set_jump and not game.set_jumps[0].active)
	var controls=game.get_tree().current_scene.ground
	game.elapsed=game.arrival(game.human.height_cm*.0108)-.40
	for direction in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		game.human.position=Vector3(meet.x,.04,meet.z)-direction*.90
		var input:Vector2=game.manual.jump_set_steps(Vector2.ZERO,controls)
		assert(controls.match_move_direction(input).dot(direction)>.4)
	print("PASS late jump falls back and standing steps follow all four directions")
	print("PASS nearby off-position jump set moves into real hand contact, requires release, and ignores distant balls")

func check_pipe_calls(game) -> void:
	game.begin_point()
	var middle:int=game.front_middle(0)
	var pipe:int=game.manual_play_hitter("pipe")
	assert(middle>=0 and pipe>=0)
	game.called_this_pass=true
	var tight:=Vector3(0,2.4,2.5)
	var deep:=Vector3(0,2.4,.65)
	assert(not game.set_pattern_available(0,pipe,tight))
	game.quick_actor[0]=middle
	game.quick_flight[0]=game.flight_number
	game.set_jumps[middle].active=true
	assert(game.set_pattern_available(0,pipe,tight))
	assert(not game.set_pattern_available(0,pipe,deep))
	game.quick_flight[0]-=1
	assert(not game.set_pattern_available(0,pipe,tight))
	game.set_jumps[middle].active=false
	print("PASS pipe requires a current middle approach and an in-system release")
