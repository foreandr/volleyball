extends Control

# Both ends use the same match clock, ball and athletes. Each pad calls a
# legal route and aims the serve and attack. Footwork and timing stay assisted.
const Profile=preload("res://scripts/player_profile.gd")
const Boost=preload("res://scripts/career_cheats.gd")
const ROUTES=["pipe","right","left","middle"]
const KEYS=[[KEY_S,KEY_D,KEY_A,KEY_W],[KEY_DOWN,KEY_RIGHT,KEY_LEFT,KEY_UP]]
const AIM=[[KEY_Q,KEY_E],[KEY_COMMA,KEY_PERIOD]]
var game=preload("res://scripts/volleyball_match.gd").new()
var preview_player=preload("res://scripts/volleyball_player.gd").new()
var preview=Control.new()
var ground
var labels:Array[Label]=[]
var cameras:Array[Camera3D]=[]
var ready_sides=[false,false]
var paused=false
var devices:Array=[]
var selected_clubs:=false
var hints:Array[Label]=[]
var score=Label.new()
var status=Label.new()

func _ready():
	selected_clubs=StorySession.quick_devices.size()==2 and StorySession.offline_clubs.size()==2 and StorySession.offline_roster.size()==12
	if selected_clubs:
		devices=StorySession.quick_devices.duplicate()
		ready_sides=[true,true]
	else:
		devices=Array(Input.get_connected_joypads()).slice(0,2)
		StorySession.offline_roster=[]
		StorySession.offline_clubs=[]
		StorySession.offline_controller=-1
		StorySession.offline_size=6
		StorySession.offline_away_size=6
		for i in 12:
			var p=Profile.generate()
			p.position=game.Formation.ROLES[i%6]
			p.jersey_number=i+1
			StorySession.offline_roster.append(Boost.boost(p,true,false))
	var world=Node3D.new()
	add_child(world)
	var arena:Dictionary={}
	var venue=0
	if selected_clubs:
		var home=StorySession.offline_clubs[0]
		arena=home.arena.duplicate()
		venue=arena.venue
		arena.merge({"club":home.name,"mark":home.get("mark",home.name),"color":home.kit},true)
	var court=preload("res://scripts/match_venue.gd").build(world,venue,48,true,arena)
	world.add_child(preview_player)
	add_child(preview)
	preview.hide()
	preview.add_child(status)
	ground=preload("res://scripts/preview_player_control.gd").new(self,true)
	game.gym_wall_contacts=venue==0
	game.spectator=true
	game.exhibition=true
	game.win_score=StorySession.club_match_points if selected_clubs else 11
	game.sets_to_win=(StorySession.club_best_of+1)/2 if selected_clubs else 1
	if selected_clubs:game.side_names=[StorySession.offline_clubs[0].name,StorySession.offline_clubs[1].name]
	else:game.side_names=["P1","P2"]
	game.team_calls=["",""]
	game.team_aim=[0.,0.]
	world.add_child(game)
	if court.has_method("set_match_score"):game.venue_scoreboard=court
	preview.add_child(score)
	game.held_input.hide()
	game.configure(preview_player,score,status,"Local duel",6,false,false,6)
	var row=HBoxContainer.new()
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation",3)
	for side in 2:
		var panel=SubViewportContainer.new()
		panel.stretch=true
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(panel)
		var view=SubViewport.new()
		view.world_3d=world.get_world_3d()
		panel.add_child(view)
		var cam=Camera3D.new()
		view.add_child(cam)
		cam.fov=62
		cameras.append(cam)
		var label=Label.new()
		panel.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		label.offset_top=40
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size",19)
		label.add_theme_constant_override("outline_size",5)
		labels.append(label)
		var hint=Label.new()
		panel.add_child(hint)
		hints.append(hint)
		hint.add_theme_font_size_override("font_size",14)
		hint.add_theme_constant_override("outline_size",4)
		hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		hint.offset_top=-56
	update_views()

func _exit_tree():
	StorySession.quick_devices.clear()

func _input(event):
	if (event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_BACK):
		get_viewport().set_input_as_handled()
		MenuPresentation.load_scene("res://scenes/main.tscn")
		return
	if game.phase==game.Phase.FINISHED and event.is_action_pressed("ui_accept"):
		game.reset_match()
		return
	if not event.is_pressed() or event.is_echo():return
	if (event is InputEventKey and event.keycode==KEY_SPACE) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START):
		paused=not paused
		return
	for side in 2:
		var choice=-1
		if event is InputEventKey:choice=KEYS[side].find(event.keycode)
		if event is InputEventJoypadButton and devices.find(event.device)==side:choice=event.button_index
		if choice<0 or choice>=4:continue
		game.team_calls[side]=ROUTES[choice]
		ready_sides[side]=true
		get_viewport().set_input_as_handled()
		return

func update_views():
	for side in 2:
		var frame=game.frames[side]
		var cam=cameras[side]
		var shift=0.
		if selected_clubs:
			var role=StorySession.offline_clubs[side].follow_role
			for index in range(side*6,side*6+6):
				if game.active_identities.get(index,game.lineup_role(index))==role:
					shift=clampf(game.players[index].position.x*.4,-1.6,1.6)
					break
		var target=frame.to_global(Vector3(shift,5.3,-9.8))
		cam.global_position=target if cam.global_position.is_zero_approx() else cam.global_position.lerp(target,1.-exp(-6.*get_process_delta_time()))
		cam.look_at(frame.to_global(Vector3(0,1.75,3.7)))
		var call=game.team_calls[side].to_upper()
		var pad=side<devices.size()
		var help="X Left   Y Middle   A Pipe   B Right   ·   LS Aim" if pad else ("A Left   W Middle   S Pipe   D Right   ·   Q/E Aim" if side==0 else "← Left   ↑ Middle   ↓ Pipe   → Right   ·   ,/. Aim")
		if not ready_sides[side]:call="Choose a hitter to join"
		elif paused:call="Paused"
		elif game.phase==game.Phase.FINISHED:call="Winner" if game.score[side]>game.score[1-side] else "Full time"
		elif absf(game.team_aim[side])>.2:call+="   ◀" if game.team_aim[side]>0 else "   ▶"
		if paused or game.phase==game.Phase.FINISHED or not ready_sides[side]:
			var action="A Rematch" if game.phase==game.Phase.FINISHED else "Start Pause"
			var keyboard="Enter Rematch" if game.phase==game.Phase.FINISHED else "Space Pause"
			help+="\n"+(action+"   ·   View Exit" if pad else keyboard+"   ·   Esc Exit")
		hints[side].text=help
		labels[side].text="%s    %d – %d    %s"%[game.side_names[side],game.score[side],game.score[1-side],call]
		if selected_clubs:labels[side].text+="\nSets    %d – %d"%[game.sets_won[side],game.sets_won[1-side]]

func _process(delta):
	var pads=devices
	for side in 2:
		var axis=Input.get_joy_axis(pads[side],JOY_AXIS_LEFT_X) if side<pads.size() else 0.
		if absf(axis)<.2:axis=float(Input.is_key_pressed(AIM[side][1]))-float(Input.is_key_pressed(AIM[side][0]))
		game.team_aim[side]=-axis
	if not paused and ready_sides.all(func(v):return v):
		game.tick_match(delta,ground)
	update_views()
