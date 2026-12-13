extends "res://scripts/offline_match.gd"

const PracticeGame=preload("res://scripts/side_out_match.gd")
const Profile=preload("res://scripts/player_profile.gd")
var saved_session := {}
var rotations: Array[Button]=[]

func _ready() -> void:
	for field in ["offline_controller","offline_size","offline_away_size","career_scrimmage","offline_roster","offline_clubs"]:
		saved_session[field]=StorySession.get(field)
	StorySession.offline_controller=0
	StorySession.offline_size=6
	StorySession.offline_away_size=6
	StorySession.career_scrimmage=false
	StorySession.offline_clubs=[]
	var roster:Array[Dictionary]=[]
	for i in 12:
		var person:=Profile.generate()
		if i==0:
			person=CareerSession.profile().duplicate(true)
			if person.is_empty(): person=Profile.load_profile()
			person.handedness="Left"
		else:
			for skill in Profile.RATINGS: person[skill]=randi_range(79,92)
			person["Hand reception"]=96
			person["Forearm reception"]=96
			if i==6:
				person.height_cm=201.
				person.wingspan_in=81.
				person.reach_in=Profile.natural_reach(201./2.54,81.)
				person.vertical_in=39.
				person["Serve jump"]=98
				person["Spin serve"]=94
				person["Arm swing"]=91
		person.position=PracticeGame.Formation.ROLES[i%6]
		roster.append(Profile.clean(person))
	StorySession.offline_roster=roster
	game.free()
	game=PracticeGame.new()
	game.opening_service_team=1
	game.opening_setter_zone=1
	game.cpu_serve_override=game.TOPSPIN_SERVE
	await super._ready()
	game.track_match_report=false
	get_node("MatchScoreCorner").hide()
	if is_instance_valid(game.venue_scoreboard) and "digits" in game.venue_scoreboard:
		var gym=game.venue_scoreboard
		for label in gym.board_headings+gym.suspended_scores: label.hide()
		for digit in gym.digits:
			for segment in digit: segment.hide()
	var strip:=HBoxContainer.new()
	add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	strip.grow_horizontal=Control.GROW_DIRECTION_BOTH
	strip.position.y=12
	for zone in range(1,7):
		var button:=Button.new()
		button.text="S%d"%zone
		button.custom_minimum_size=Vector2(58,40)
		button.focus_mode=Control.FOCUS_NONE
		button.toggle_mode=true
		button.button_group=rotations[0].button_group if zone>1 else ButtonGroup.new()
		button.pressed.connect(swap_zone.bind(zone))
		strip.add_child(button)
		rotations.append(button)
	rotations[0].button_pressed=true

func swap_zone(zone:int) -> void:
	if game.replay.active: return
	game.practice_zone=zone
	signaled_rally=-1
	club_call_rally=-1
	authorized=false
	whistle.signal_time=-1.
	game.begin_point()
	setter_playbook.refresh_in=0.

func react_to_point() -> void:
	crowd_rally=game.rallies

func greet_between_points(_delta:float) -> bool:
	return false

func try_cinematic_replay() -> bool:
	return false

func step_match_view(delta:float) -> void:
	super.step_match_view(delta)
	if club_calls and club_calls.manual_call:
		club_calls.remaining=minf(club_calls.remaining,1.65)
	if not rotations.is_empty(): rotations[0].get_parent().visible=not game.replay.active

func _exit_tree() -> void:
	super._exit_tree()
	for field in saved_session: StorySession.set(field,saved_session[field])
