extends Node

const Profile = preload("res://scripts/player_profile.gd")
const Season = preload("res://scripts/career_season.gd")
var store_path := "user://my_career.cfg"
const CHAPTER := "res://scenes/setter_tryout.tscn"
const BADGES := ["Pinpoint","Tempo Switch","Four Corners"]
var data := ConfigFile.new()
var athlete_id := ""
var athlete_menu := false
const CREATION_POOL_VP := 90
var developing := false
var outfitting := false
var creating := false
var enter_origin := false
var choose_start_position := false
var defense_finished := false
var prompt := ConfirmationDialog.new()
var command := LineEdit.new()
var paused_before := false
var show_commands := false
var season_fixture: Dictionary = {}
var season_substitute: Dictionary = {}
var season_practice := false
var season_return := false

func _ready() -> void:
	data.load(store_path)
	if not data.has_section("athletes"): data.set_value("schema","vertical_48",true)
	if data.has_section("athletes"):
		var changed := migrate_vertical_ratings()
		for id in data.get_section_keys("athletes"):
			var saved: Dictionary = data.get_value("athletes",id)
			var clean := Profile.clean(saved)
			for field in ["age","hometown","handedness","name"]:
				if not saved.has(field):
					saved[field] = clean[field]
					changed = true
			data.set_value("athletes",id,saved)
			SchoolHeadshots.request(saved)
		if changed: persist()
	athlete_id = data.get_value("selection","athlete","")
	process_mode = Node.PROCESS_MODE_ALWAYS
	prompt.title = "Career console"
	prompt.ok_button_text = "Run"
	var fields := VBoxContainer.new()
	prompt.add_child(fields)
	var commands := GridContainer.new()
	commands.columns = 2
	commands.add_theme_constant_override("h_separation",24)
	fields.add_child(commands)
	for entry in [
		["vison","Show each person's current command"],
		["visoff","Hide command bubbles"],
		["replay","Inspect recent indoor practice or return to live play"],
		["quest intro","Start the tryout introduction"],
		["quest tutorial","Start the setting tutorial"],
		["quest rep 1-32","Jump to a tutorial rep (for example, quest rep 5)"],
		["quest complete","Jump to tryout completion"]
	]:
		for value in entry:
			var label := Label.new()
			label.text = value
			commands.add_child(label)
	fields.add_child(command)
	command.placeholder_text = "Enter a command"
	command.custom_minimum_size.x = 480
	prompt.register_text_enter(command)
	prompt.confirmed.connect(run_command)
	prompt.visibility_changed.connect(func():
		if not prompt.visible: get_tree().paused = paused_before)
	add_child(prompt)

# Career saves can contain roster, retired and fixture copies of the same athlete.
func migrate_vertical_ratings() -> bool:
	if data.get_value("schema","vertical_48",false): return false
	for section in data.get_sections():
		for entry in data.get_section_keys(section):
			var value = data.get_value(section,entry)
			if value is Dictionary or value is Array:
				rescale_saved_vertical(value)
				data.set_value(section,entry,value)
	data.set_value("schema","vertical_48",true)
	return true

func rescale_saved_vertical(value:Variant) -> void:
	if value is Dictionary:
		if value.has("height_cm") and value.has("vertical_in"):
			var rank := int(value.get("prestige",{}).get("vertical_in",0))
			value.vertical_in=clampf(float(value.vertical_in)*Profile.MAX_VERTICAL/(60.+2.*rank),0.,Profile.MAX_VERTICAL)
		for child in value.values(): rescale_saved_vertical(child)
	elif value is Array:
		for child in value: rescale_saved_vertical(child)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_QUOTELEFT:
		get_viewport().set_input_as_handled()
		paused_before = get_tree().paused
		get_tree().paused = true
		command.clear()
		prompt.popup_centered()
		command.grab_focus()

func run_command() -> void:
	var parts := command.text.strip_edges().to_lower().split(" ",false)
	match "".join(parts):
		"replay":
			var scene := get_tree().current_scene
			if scene and scene.has_method("toggle_practice_replay"): scene.call_deferred("toggle_practice_replay")
			return
		"vison","vizon":
			show_commands = true
			return
		"visoff","vizoff":
			show_commands = false
			return
	if parts.size() < 2 or parts[0] != "quest": return
	var stage := str(parts[1])
	var rep := 0
	if stage == "rep":
		if parts.size() != 3 or not parts[2].is_valid_int() or int(parts[2]) not in range(1,33): return
		rep = int(parts[2])-1
		stage = "tutorial"
	elif stage not in ["intro","tutorial","complete"]: return
	if athlete_id.is_empty():
		var draft := base_profile()
		draft.name="Tryout athlete"
		if not create_athlete(draft): return
	creating = false
	data.set_value(key(),"tryout_scorecard",[])
	if not checkpoint(stage,32 if stage == "complete" else rep): return
	MenuPresentation.load_scene.call_deferred(CHAPTER)

func base_profile() -> Dictionary:
	var values := Profile.clean({"height_cm":74*2.54})
	values.age=17
	values.hometown="London"
	values.country="CA"
	values.name=""
	values.position="Unassigned"
	values.jersey_number=7
	for rating in Profile.RATINGS: values[rating] = 40
	return values

const PRICES := {"Charisma":1,"Spike placement":3,"Arm swing":3,"Athleticism":3,"Strength":3,"Stamina":3,"Endurance":3,"Speed":6,"vertical_in":5}

func price(key:String,value:float,prestige_rank:=0) -> int:
	var levels:=maxf(0.,(value-Profile.MIN_VERTICAL)/Profile.VERTICAL_STEP+.00001 if key=="vertical_in" else value-40.)
	return int(PRICES.get(key,2))*(1+floori(levels/15.))*(1<<prestige_rank)

func creation_budgets(values:Dictionary) -> Vector2i:
	var remaining:=Vector2i.ONE*CREATION_POOL_VP
	for key in ["vertical_in"]+Profile.RATINGS:
		var pool:=0 if key in Profile.ATTRIBUTES else 1
		var base:=Profile.MIN_VERTICAL if key=="vertical_in" else 40.
		var unit:=Profile.VERTICAL_STEP if key=="vertical_in" else 1.
		for i in maxi(0,roundi((float(values.get(key,base))-base)/unit)):
			remaining[pool]-=price(key,base+i*unit)
	return remaining

func balance() -> int:
	return data.get_value("points",athlete_id,0)

func gear_price(_key:String,_item:String,_owned:Array) -> int:
	return 0

func inventory() -> Array:
	return data.get_value("gear",athlete_id,[]).duplicate()

func gear_cost(values: Dictionary,owned: Array) -> int:
	var price := 0
	for field in Profile.KIT_CHOICES: price+=gear_price(field,values[field],owned)
	return price

func save_gear(values: Dictionary,owned: Array) -> void:
	for field in Profile.KIT_CHOICES:
		var item: String=field+"/"+str(values[field])
		if item not in owned: owned.append(item)
	data.set_value("gear",athlete_id,owned)

func equip(values: Dictionary) -> bool:
	var owned := inventory()
	var price := gear_cost(values,owned)
	if price>balance(): return false
	var before := data.encode_to_text()
	data.set_value("points",athlete_id,balance()-price)
	data.set_value("athletes",athlete_id,Profile.clean(values))
	save_gear(values,owned)
	if persist(): return true
	data.clear()
	data.parse(before)
	return false

func create_athlete(values: Dictionary) -> bool:
	values=Profile.clean(values)
	values.age=clampi(values.age,16,18)
	var budgets := creation_budgets(values)
	if budgets.x<0 or budgets.y<0 or str(values.name).strip_edges().is_empty(): return false
	var remaining := budgets.x+budgets.y-gear_cost(values,[])
	if remaining<0: return false
	var before := data.encode_to_text()
	var previous := athlete_id
	athlete_id=Crypto.new().generate_random_bytes(12).hex_encode()
	data.set_value("athletes",athlete_id,values)
	data.set_value("selection","athlete",athlete_id)
	data.set_value("points",athlete_id,remaining)
	data.set_value("seasons",athlete_id,Season.create(athlete_id.hash(),values,Season.OPENING_YEAR))
	save_gear(values,[])
	if checkpoint("origin",0):
		SchoolHeadshots.request(values)
		return true
	data.clear()
	data.parse(before)
	athlete_id=previous
	return false

func delete_athlete(id: String) -> bool:
	if not data.has_section_key("athletes",id): return false
	var snapshot := data.encode_to_text()
	var previous := athlete_id
	for section in ["athletes","badges","points","team_chemistry","gear","fans","signed","circuits","perk_xp","seasons","league_unlocked","warmup_secrets"]:
		if data.has_section_key(section,id): data.erase_section_key(section,id)
	var chapter := "indoor_setter_6v6_"+id
	if data.has_section(chapter): data.erase_section(chapter)
	if athlete_id==id:
		athlete_id=""
		data.set_value("selection","athlete","")
	if persist(): return true
	data.clear()
	data.parse(snapshot)
	athlete_id=previous
	return false

func has_athlete() -> bool:
	return not athlete_id.is_empty() and data.has_section_key("athletes",athlete_id)

func select(id:String) -> bool:
	if not data.has_section_key("athletes",id): return false
	var previous:=athlete_id
	athlete_id=id
	data.set_value("selection","athlete",id)
	if persist(): return true
	athlete_id=previous
	data.set_value("selection","athlete",previous)
	return false

func persist() -> bool:
	if saved_career_data!=null: return true
	var temp := store_path+".tmp"
	if data.save(temp) == OK and DirAccess.rename_absolute(temp,store_path) == OK: return true
	OS.alert("Could not save My Career progress.")
	return false

func profile() -> Dictionary:
	return data.get_value("athletes",athlete_id,{})

func rename_athlete(first:String,last:String) -> bool:
	first=first.strip_edges()
	last=last.strip_edges()
	if not has_athlete() or first.is_empty() or last.is_empty(): return false
	var old:=profile()
	var updated:=old.duplicate(true)
	updated.first_name=first
	updated.last_name=last
	updated.name=Profile.full_name(first,last)
	var before:Dictionary=data.get_value("seasons",athlete_id,{})
	data.set_value("athletes",athlete_id,updated)
	if not before.is_empty():
		var world:=before.duplicate(true)
		world.players.user.name=updated.name
		sync_season_profile(world)
		data.set_value("seasons",athlete_id,world)
	if persist(): return true
	data.set_value("athletes",athlete_id,old)
	if not before.is_empty(): data.set_value("seasons",athlete_id,before)
	return false

func league_available() -> bool:
	return league_started()

func league_started() -> bool:
	var world: Dictionary=data.get_value("seasons",athlete_id,{})
	if not str(world.get("user_team","")).is_empty(): return true
	if stage() in ["serving_complete","scrimmage"]: return false
	return data.get_value("league_unlocked",athlete_id,false) or stage() in ["after_tryout","complete"]

func season_world() -> Dictionary:
	var world: Dictionary = data.get_value("seasons",athlete_id,{})
	if world.is_empty() and has_athlete():
		world=Season.create(athlete_id.hash(),profile(),Season.OPENING_YEAR)
		save_season(world)
	elif not world.is_empty() and (int(world.get("roster_version",0))<Season.ROSTER_VERSION or not world.get("pro_agents_only",false) or not world.get("unique_numbers",false) or not world.get("club_standouts",false)):
		world=world.duplicate(true)
		if int(world.get("roster_version",0))<Season.ROSTER_VERSION: Season.upgrade_rosters(world)
		for player:Dictionary in world.players.values():
			var tier:int=world.teams.get(player.get("team",""),{}).get("tier",-1)
			if tier in [-1,Season.HIGH_SCHOOL]: player.agent=""
		for team_id:String in world.teams:
			Season.resolve_jersey_numbers(world,team_id)
			Season.ensure_club_standout(world,team_id)
		world.club_standouts=true
		world.unique_numbers=true
		world.pro_agents_only=true
		save_season(world)
	if not world.is_empty() and int(world.get("salary_version",1)) < Season.SALARY_VERSION:
		world=world.duplicate(true)
		Season.migrate_salaries(world)
		save_season(world)
	if not world.is_empty() and not world.get("pro_jump_ratings",false):
		world=world.duplicate(true)
		Season.upgrade_pro_jump_ratings(world)
		save_season(world)
	if not world.is_empty() and int(world.get("club_names_version",0))<1:
		world=world.duplicate(true)
		Season.upgrade_club_names(world)
		save_season(world)
	if not world.is_empty() and int(world.get("role_handedness",0))<2:
		world=world.duplicate(true)
		Season.migrate_role_handedness(world)
		save_season(world)
	return world

func match_mvp_id(summary:Dictionary) -> String:
	var id:=str(summary.get("mvp",""))
	if id=="0:career:"+athlete_id: return "user"
	if id.get_slice(":",1)=="career-world": return id.get_slice(":",3)
	return ""

func skip_tutorial(role:String) -> bool:
	if role not in SCRIMMAGE_ROLES or not has_athlete() or league_started() or saved_career_data!=null: return false
	var world:Dictionary=data.get_value("seasons",athlete_id,{})
	var athlete:=profile().duplicate(true)
	athlete.position=role
	athlete.scouting_id="career:"+athlete_id
	if world.is_empty() or int(world.get("first_year",-1))!=Season.OPENING_YEAR:
		world=Season.create(athlete_id.hash(),athlete,Season.OPENING_YEAR)
	else:
		world=world.duplicate(true)
	Season.enroll_high_school(world,athlete,role)
	# Save the roster and checkpoint together, without credit for unplayed drills.
	var original:=data
	data=ConfigFile.new()
	for section in original.get_sections():
		for field in original.get_section_keys(section):
			data.set_value(section,field,original.get_value(section,field))
	data.set_value("athletes",athlete_id,athlete)
	data.set_value("seasons",athlete_id,world)
	data.set_value("league_unlocked",athlete_id,true)
	if checkpoint("complete",0): return true
	data=original
	return false

func finish_opening_scrimmage(role: String, won: bool, rallies: int, seconds: float, grade: float, summary: Dictionary = {}, live_reward := 0) -> int:
	if not has_athlete() or role not in SCRIMMAGE_ROLES: return 0
	var world: Dictionary=data.get_value("seasons",athlete_id,{})
	if not str(world.get("user_team","")).is_empty(): return 0
	var previous := profile()
	var athlete := previous.duplicate(true)
	athlete.position=role
	athlete.scouting_id="career:"+athlete_id
	if world.is_empty() or int(world.first_year)!=Season.OPENING_YEAR:
		world=Season.create(athlete_id.hash(),athlete,Season.OPENING_YEAR)
	else:
		world=world.duplicate(true)
	Season.enroll_high_school(world,athlete,role)
	world.opening_scrimmage=summary
	var minutes:=minf(seconds/60.,rallies*.65)
	var award:=maxi(1,roundi(minutes*(12.+6.*grade+(3. if won else 0.))))
	if live_reward>0: award=live_reward
	if match_mvp_id(summary)=="user":
		if summary.has("vp"):
			summary.vp.rows.append({"label":"Match MVP · 2× match earnings","change":award})
			summary.vp.total+=award
		award*=2
	data.set_value("athletes",athlete_id,athlete)
	if save_season(world,award): return award
	data.set_value("athletes",athlete_id,previous)
	return 0

func save_season(world: Dictionary, vp := 0) -> bool:
	var before: Dictionary = data.get_value("seasons",athlete_id,{})
	var previous := balance()
	if preload("res://scripts/career_cheats.gd").unlocked(world): world.premier_champion=true
	data.set_value("seasons",athlete_id,world)
	data.set_value("points",athlete_id,previous+vp)
	if persist(): return true
	data.set_value("seasons",athlete_id,before)
	data.set_value("points",athlete_id,previous)
	return false

func sync_season_profile(world: Dictionary) -> void:
	var player: Dictionary=world.players.user
	var current := profile().duplicate(true)
	current.position=player.role
	current.scouting_id="career:"+athlete_id
	if str(current.get("country","")).is_empty(): current.country="CA"
	var changed_number:=int(current.get("jersey_number",7))!=int(player.profile.get("jersey_number",7))
	player.profile=current
	if changed_number and world.teams.has(world.user_team): Season.resolve_jersey_numbers(world,world.user_team)

# A match saved partway through keeps the lineup it started with.
func position_locked() -> bool:
	var world: Dictionary = data.get_value("seasons",athlete_id,{})
	if saved_career_data!=null or world.is_empty() or str(world.get("user_team","")).is_empty(): return true
	var fixture: Dictionary = Season.user_match(world,world.day)
	return not fixture.is_empty() and FileAccess.file_exists(checkpoint_path(fixture))

func switch_position(role: String) -> bool:
	if role not in SCRIMMAGE_ROLES or position_locked(): return false
	var world := season_world().duplicate(true)
	if world.players.user.role==role: return true
	sync_season_profile(world)
	Season.switch_position(world,role)
	var previous := profile()
	var athlete := previous.duplicate(true)
	athlete.position=role
	data.set_value("athletes",athlete_id,athlete)
	if save_season(world): return true
	data.set_value("athletes",athlete_id,previous)
	return false

func switch_handedness(hand: String) -> bool:
	if hand not in ["Left","Right"] or not has_athlete() or saved_career_data!=null: return false
	var previous := profile()
	if previous.get("handedness","Right")==hand: return true
	var athlete := previous.duplicate(true)
	athlete.handedness=hand
	data.set_value("athletes",athlete_id,athlete)
	var before: Dictionary = data.get_value("seasons",athlete_id,{})
	if not before.is_empty():
		var world := before.duplicate(true)
		sync_season_profile(world)
		data.set_value("seasons",athlete_id,world)
	if persist(): return true
	data.set_value("athletes",athlete_id,previous)
	if not before.is_empty(): data.set_value("seasons",athlete_id,before)
	return false

func sign_season_offer() -> bool:
	var world := season_world().duplicate(true)
	if world.is_empty(): return false
	sync_season_profile(world)
	if not Season.sign(world): return false
	return save_season(world,Season.signing_bonus(world.players.user.contract))

func simulate_season(until: int) -> bool:
	var world := season_world().duplicate(true)
	if world.is_empty() or until<world.day: return false
	sync_season_profile(world)
	if not Season.offseason_stage(world).is_empty(): return false
	var reward := 0
	while world.day <= until and Season.offseason_stage(world).is_empty():
		if off_day_available(world): reward+=simulate_off_day(world)
		reward += Season.advance(world,world.day)
	return save_season(world,reward)

func off_day_available(world: Dictionary) -> bool:
	return not world.is_empty() and Season.offseason_stage(world).is_empty() and world.offer.is_empty() and Season.user_match(world,world.day).is_empty() and not world.practice.has(str(world.day))

func rest_gain(world:Dictionary) -> int:
	var endurance:=clampf(float(profile().get("Endurance",40)),0.,100.)
	return mini(100-Season.readiness(world),roundi(20.+endurance*.25))

func rest_activity() -> bool:
	var world:=season_world().duplicate(true)
	if not off_day_available(world): return false
	apply_rest(world)
	world.last_off_day_choice="Rest"
	return finish_off_day(world)

func finish_off_day(world:Dictionary, reward:=0) -> bool:
	sync_season_profile(world)
	return save_season(world,reward+Season.advance(world,world.day))

func advance_completed_off_day() -> void:
	if not league_started(): return
	var world:=season_world()
	if world.practice.has(str(world.day)) and world.offer.is_empty() and Season.user_match(world,world.day).is_empty():
		finish_off_day(world.duplicate(true))

var sim_match_summary:Dictionary={}

func sim_to_match() -> bool:
	var world:=season_world().duplicate(true)
	if not off_day_available(world): return false
	var target:=Season.next_match_step(world)
	if target==0: return false
	sync_season_profile(world)
	var reward:=0
	var tally:={"interviews":0,"other_media":0,"drills":0,"rest":0,"stamina":0,"vp":0,"fans":0}
	var fans_before:int=world.players.user.fame
	while world.day<=target and off_day_available(world):
		var date_key:=str(world.day)
		tally.vp+=simulate_off_day(world)
		var activity:Dictionary=world.practice[date_key]
		if activity.has("media"):
			if activity.media.activity=="Interview": tally.interviews+=1
			else: tally.other_media+=1
		elif activity.has("rest"):
			tally.rest+=1
			tally.stamina+=int(activity.rest.gain)
		else: tally.drills+=1
		reward+=Season.advance(world,world.day)
		if world.day>target: target=Season.next_match_step(world)
	tally.fans=int(world.players.user.fame)-fans_before
	if not save_season(world,reward+tally.vp): return false
	sim_match_summary=tally
	return true

func coach_bonk_unlocked() -> bool:
	return bool(data.get_value("warmup_secrets",athlete_id,false))

func unlock_coach_bonk() -> bool:
	if not has_athlete() or coach_bonk_unlocked(): return false
	var points:=balance()
	data.set_value("warmup_secrets",athlete_id,true)
	data.set_value("points",athlete_id,points+1000)
	if persist(): return true
	data.erase_section_key("warmup_secrets",athlete_id)
	data.set_value("points",athlete_id,points)
	return false

func apply_rest(world:Dictionary) -> void:
	var before:=Season.readiness(world)
	world.readiness=before+rest_gain(world)
	world.practice[str(world.day)]={"rest":{"gain":world.readiness-before}}

const MEDIA_OPTIONS := {
	"Interview":Vector3i(3,5,10),
	"Fan Q&A":Vector3i(5,3,12),
	"Club promo":Vector3i(4,8,16),
}

func club_tier(world:Dictionary) -> int:
	return int(world.teams.get(world.user_team,{}).get("tier",Season.HIGH_SCHOOL))

func training_quality(world:Dictionary) -> float:
	var club:Dictionary=world.teams.get(world.user_team,{})
	return clampf(float(club.get("training_quality",[1.15,1.30,1.50,1.0][club_tier(world)])),1.0,1.75)

func media_rewards(world: Dictionary, activity:="Interview") -> Vector2i:
	var base:Vector3i=MEDIA_OPTIONS[activity]
	var tier:=club_tier(world)
	var reach:=float(tier+2 if tier in [0,1,2] else 1)
	var audience:=1.+.75*smoothstep(0.,3.,log(1.+float(world.players.user.fame))/log(10.))
	return Vector2i(roundi(base.x*reach*audience),roundi(base.y*reach*audience))

func media_readiness(world:Dictionary,maximum:int,activity:="Interview") -> int:
	var cost:Vector3i=MEDIA_OPTIONS[activity]
	return maxi(0,Season.readiness(world)-roundi(100.*cost.z/maxi(1,maximum)))

func media_stamina_capacity() -> int:
	var build:=Profile.clean(profile())
	var rating:=Profile.effective_skill(build,"Stamina",Profile.build_rules(build))
	return roundi(preload("res://scripts/player_stamina.gd").capacity_for_rating(rating))

func record_media(world:Dictionary, activity:String) -> int:
	world.readiness=media_readiness(world,media_stamina_capacity(),activity)
	var reward:=media_rewards(world,activity)
	world.practice[str(world.day)]={"media":{"activity":activity,"fans":reward.x,"vp":reward.y}}
	world.last_off_day_choice=activity
	world.players.user.fame+=reward.x
	return reward.y

func media_activity(activity:="Interview") -> bool:
	var world:=season_world().duplicate(true)
	if not MEDIA_OPTIONS.has(activity) or not off_day_available(world): return false
	return finish_off_day(world,record_media(world,activity))

const TRAINING_NAMES:={"setting_lesson":"Setting","hitting_lesson":"Hitting","blocking_lesson":"Blocking","defense_lesson":"Defense"}

static func training_drill(world:Dictionary) -> String:
	var role:String=world.players.user.get("role","P1")
	var cross_train:=int(world.get("sessions_completed",0))%4==3
	match role:
		"Setter": return "defense_lesson" if cross_train else "setting_lesson"
		"Libero": return "setting_lesson" if cross_train else "defense_lesson"
		"M1","M2": return "hitting_lesson" if cross_train else "blocking_lesson"
		"Opposite": return "blocking_lesson" if cross_train else "hitting_lesson"
	return "defense_lesson" if cross_train else "hitting_lesson"

func complete_training(hits:int,attempts:int) -> void:
	var lesson:=practice_stage
	exit_lesson_practice()
	finish_practice_score(lesson,hits,attempts)
	season_return=true
	MenuPresentation.load_scene("res://scenes/story.tscn")

func simulate_off_day(world:Dictionary) -> int:
	var readiness:=Season.readiness(world)
	var next_match:=Season.next_match_day(world)
	if readiness<55 or next_match==int(world.day)+Season.Day:
		apply_rest(world)
		return 0
	var drill:=training_drill(world)
	var best:Dictionary=world.get("practice_records",{}).get(drill,{})
	var cycle:=posmod(floori(float(world.day)/Season.Day),6)
	var media_day:=cycle%3==0
	if readiness>=75 and not best.is_empty() and not media_day:
		return record_practice_score(world,drill,best.hits,best.attempts,true,int(best.get("special",0))).vp
	return record_media(world,"Interview" if cycle==0 else ("Fan Q&A" if media_day else "Club promo"))

func practice_season() -> void:
	if not off_day_available(season_world()): return
	practice_lesson(training_drill(season_world()))
	season_practice=true

static func practice_grade(hits:int, attempts:int, special:=0) -> String:
	var pct:=float(hits)/maxi(1,attempts)
	if pct>=1. and special>=3: return "SSS"
	if pct>=.90 and special>=2: return "SS"
	if pct>=.85 and special>=1: return "S"
	if pct>=.85: return "A"
	if pct>=.70: return "B"
	if pct>=.50: return "C"
	if pct>=.30: return "D"
	return "F"

static func practice_payout(hits:int, attempts:int, credited:int, career_hits:int, quality:=1.0) -> int:
	var gain:=maxi(0,hits-credited)
	var vp:=roundi(15.*quality*(credited+gain)/attempts)-roundi(15.*quality*credited/attempts)
	for milestone in Season.milestones_crossed(career_hits,career_hits+gain):
		if milestone>career_hits and milestone<=career_hits+gain:
			vp+=Season.milestone_reward(milestone)
	return vp

var pending_practice_result:Dictionary={}

func finish_practice_score(drill:String,hits:int,attempts:int,simulated:=false,special:=0) -> bool:
	var world := season_world().duplicate(true)
	if not off_day_available(world) or attempts<=0 or hits<0 or hits>attempts: return false
	var records:Dictionary=world.get_or_add("practice_records",{})
	var best:Dictionary=records.get(drill,{})
	if simulated and (best.is_empty() or hits!=best.hits or attempts!=best.attempts): return false
	if simulated: special=int(best.get("special",0))
	var score:=record_practice_score(world,drill,hits,attempts,simulated,special)
	if not finish_off_day(world,score.vp): return false
	pending_practice_result=score.duplicate(true)
	return true

func record_practice_score(world:Dictionary,drill:String,hits:int,attempts:int,simulated:bool,special:int) -> Dictionary:
	var records:Dictionary=world.get_or_add("practice_records",{})
	var best:Dictionary=records.get(drill,{})
	var date_key:=str(world.day)
	var prior=world.practice.get(date_key,{})
	var old:Dictionary=prior.get(drill,{})
	if prior.is_empty(): world.sessions_completed=int(world.get("sessions_completed",0))+1
	var score:={"drill":drill,"hits":hits,"attempts":attempts,"special":special,"grade":practice_grade(hits,attempts,special)}
	var grades:=["F","D","C","B","A","S","SS","SSS"]
	var old_rank:=-1 if best.is_empty() else grades.find(practice_grade(best.hits,best.attempts,int(best.get("special",0))))
	var rank:=grades.find(score.grade)
	if rank>old_rank or (rank==old_rank and (hits*int(best.attempts)>int(best.hits)*attempts or (hits*int(best.attempts)==int(best.hits)*attempts and special>int(best.get("special",0))))):
		records[drill]=score.duplicate()
	var previous_hits:=int(old.get("credited_hits",0))
	var quality:=training_quality(world)
	var practice_possible_vp:=practice_payout(attempts,attempts,previous_hits,int(world.players.user.career.get("practice_targets",0)),quality)
	var earned:=maxi(0,hits-previous_hits)
	score["credited_hits"]=maxi(hits,int(old.get("credited_hits",0)))
	score["simulated"]=simulated
	prior[drill]=score
	world.practice[date_key]=prior
	world.readiness=maxi(0,Season.readiness(world)-20)
	var vp:=roundi(15.*quality*score.credited_hits/attempts)-roundi(15.*quality*previous_hits/attempts)
	vp+=Season.credit(world,"user",{"practice_targets":earned})
	score["vp"]=vp
	score["possible_vp"]=practice_possible_vp
	world.last_off_day_choice="Sim" if simulated else "Play"
	return score

func checkpoint_path(fixture:Dictionary) -> String:
	var world:Dictionary=data.get_value("seasons",athlete_id,{})
	var key:=str([athlete_id,world.get("seed"),world.get("year"),fixture.get("id"),fixture.get("home"),fixture.get("away")])
	return store_path+"."+key.sha256_text()+".match"

func play_season_match() -> void:
	var world := season_world().duplicate()
	if world.is_empty() or not world.offer.is_empty(): return
	var fixture := Season.user_match(world,world.day)
	if fixture.is_empty(): return
	# Only the selected athlete receives a temporary match profile.
	world.players=world.players.duplicate()
	world.players.user=world.players.user.duplicate()
	sync_season_profile(world)
	StorySession.career_scrimmage=false
	StorySession.offline_controller=0 if fixture.home==world.user_team else 1
	StorySession.offline_size=6
	StorySession.offline_away_size=6
	StorySession.club_match_points=11
	StorySession.club_best_of=2*Season.sets_to_win(world.teams[fixture.home].tier)-1
	StorySession.offline_roster.clear()
	StorySession.offline_clubs.clear()
	season_fixture=fixture.duplicate()
	season_substitute.clear()
	for club_id: String in [fixture.home,fixture.away]:
		var team: Dictionary = world.teams[club_id].duplicate(true)
		var supporters := 0
		for id: String in team.roster:
			supporters+=fans() if id=="user" else maxi(0,int(world.players[id].get("fame",0)))
		team["roster_fans"]=supporters
		var selected := Season.lineup(world,club_id)
		# Only the local roster copy receives boosts. Preserve the real lineup and season ratings.
		var max_stats := "--max-lobby-stats" in OS.get_cmdline_user_args()
		preload("res://scripts/career_cheats.gd").apply_match(world,club_id,max_stats)
		if max_stats:
			var maxed := 0
			for id in team.roster:
				var ratings:Dictionary=world.players[id].profile
				if ratings.vertical_in==Profile.MAX_VERTICAL and Profile.RATINGS.all(func(key): return ratings[key]==120):
					maxed+=1
			InteractionTrace.record("max_lobby_stats",{"club":club_id,"maxed":maxed,"total":team.roster.size()})
		var libero: String = selected.pop_back()
		var reserves: Array = team.roster.filter(func(id): return id not in selected and id!=libero)
		if club_id==world.user_team:
			var user: Dictionary=world.players.user
			var starter := selected.find("user")
			if user.role=="Libero":
				selected.pop_back()
				selected.push_front(libero)
				if libero!="user":
					season_substitute=Season.match_profile(world,"user")
					reserves.erase("user")
					reserves.push_front("user")
			elif starter>=0:
				selected.remove_at(starter)
				selected.push_front("user")
			else:
				var assigned := selected.find_custom(func(id): return world.players[id].role==user.role)
				if assigned>=0:
					selected.push_front(selected.pop_at(assigned))
					season_substitute=Season.match_profile(world,"user")
					reserves.erase("user")
					reserves.push_front("user")
		for id in selected: StorySession.offline_roster.append(Season.match_profile(world,id))
		team["libero"]=Season.match_profile(world,libero)
		team["reserves"]=[]
		for id: String in reserves: team.reserves.append(Season.match_profile(world,id))
		StorySession.register_match_club(team)
	athlete_menu=true
	StorySession.play_hand_contact(preload("res://assets/audio/tryout_made.wav"),-8.)
	MenuPresentation.load_scene("res://scenes/offline_match.tscn")

func finish_season_match(won: bool, sets: Vector2i, grade: float, stat_lines: Dictionary, summary: Dictionary = {}, live_reward := 0, warmup_fans := 0) -> int:
	if season_fixture.is_empty(): return 0
	var path:=checkpoint_path(season_fixture)
	var started:=Time.get_ticks_usec()
	var world := season_world().duplicate(true)
	var copied:=Time.get_ticks_usec()
	sync_season_profile(world)
	var match_: Dictionary=season_fixture
	var winner: String=world.user_team if won else (match_.away if match_.home==world.user_team else match_.home)
	var rng := Season.random_for(world.seed+world.year*8191+str(match_.id).hash())
	var stats: Dictionary=stat_lines.get("user",{})
	var previous_count:int=world.milestones.size()
	var set_lines:Array=[]
	for sheet:Dictionary in summary.get("sets",[]):
		set_lines.append(sheet.get("stats",{}).get("0:career:"+athlete_id,{}))
	var award := Season.match_result(world,match_,rng,{"winner":winner,"sets":sets if match_.home==world.user_team else Vector2i(sets.y,sets.x),
		"end_readiness":summary.get("end_readiness",Season.readiness(world)-12),"grade":grade,"stats":stats,"players":stat_lines,"reward":live_reward,"user_set_stats":set_lines,"mvp_id":match_mvp_id(summary)})
	if not summary.is_empty():
		var achievements:Array=world.milestones.slice(0,world.milestones.size()-previous_count)
		achievements.reverse()
		summary.achievements=achievements
		if summary.has("vp"):
			for item:Dictionary in achievements:
				summary.vp.rows.append({"label":Season.achievement_title(item),"change":item.vp})
				summary.vp.total+=int(item.vp)
			var pay:=int(world.last_match.get("pay",0))
			if pay>0:
				summary.vp.rows.append({"label":"Contract and sponsorship","change":pay})
				summary.vp.total+=pay
			if match_mvp_id(summary)=="user":
				var bonus:=int(world.results[match_.id].get("mvp_bonus",0))
				summary.vp.rows.append({"label":"Match MVP · 2× match earnings","change":bonus})
				summary.vp.total+=bonus
			for adjustment in [["Agent earnings bonus","agent_bonus",1],["Agent commission","agent_fee",-1]]:
				var change := int(world.last_match.get(adjustment[1],0)) * int(adjustment[2])
				if change != 0:
					summary.vp.rows.append({"label":adjustment[0],"change":change})
					summary.vp.total += change
		world.results[match_.id]["summary"]=summary
	world.players.user.fame+=clampi(warmup_fans,0,6)
	var scored:=Time.get_ticks_usec()
	award+=Season.advance(world,world.day)
	var advanced:=Time.get_ticks_usec()
	var previous_chemistry:=team_chemistry()
	data.set_value("team_chemistry",athlete_id,previous_chemistry+int(stats.get("cover_attempt",0)))
	if not save_season(world,award):
		data.set_value("team_chemistry",athlete_id,previous_chemistry)
		return 0
	InteractionTrace.record("career_match_save",{"copy_ms":(copied-started)*.001,"result_ms":(scored-copied)*.001,"league_sim_ms":(advanced-scored)*.001,"persist_ms":(Time.get_ticks_usec()-advanced)*.001})
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	season_fixture.clear()
	season_substitute.clear()
	return award

func scouting_identity(player: Dictionary) -> String:
	var matches := PackedStringArray()
	if data.has_section("athletes"):
		for id in data.get_section_keys("athletes"):
			var saved := Profile.clean(data.get_value("athletes",id))
			if saved.name==player.name and saved.hometown==player.hometown:
				matches.append(id)
	return "career:"+matches[0] if matches.size()==1 else ""

func key() -> String:
	return "indoor_setter_6v6_"+athlete_id

const LESSON_SCENES:={"moving_reception":"career_opening","setting_lesson":"career_setting_lesson","hitting_lesson":"career_hitting_lesson","blocking_lesson":"career_blocking_lesson","defense_lesson":"defense_lesson","serving_lesson":"career_serving_lesson"}
var saved_career_data:ConfigFile
var practice_stage:=""
var practice_progress:=0

func practice_lesson(lesson:String) -> void:
	if saved_career_data!=null: exit_lesson_practice()
	saved_career_data=data
	data=ConfigFile.new()
	data.parse(saved_career_data.encode_to_text())
	practice_stage=lesson
	practice_progress=0
	StorySession.career_lesson=lesson
	MenuPresentation.load_scene("res://scenes/"+str(LESSON_SCENES[lesson])+".tscn")

func exit_lesson_practice() -> void:
	if saved_career_data!=null:
		data=saved_career_data
		saved_career_data=null
	practice_stage=""
	practice_progress=0
	season_practice=false

const TUTORIAL_PLAYER_ROLES := ["Setter","P1","P2"]
const SCRIMMAGE_ROLES := ["Setter","P1","P2","Opposite","M1","M2","Libero"]

const SERVE_ZONES := [1,5,6]
const SERVES_PER_ZONE := 2

func completed_serve_zones(hits:Array) -> int:
	var complete:=0
	for zone in SERVE_ZONES:
		if hits.count(zone)>=SERVES_PER_ZONE: complete+=1
	return complete

func open_scrimmage(role:String,teammates:Array) -> void:
	if role not in TUTORIAL_PLAYER_ROLES or teammates.size()!=11 or not practice_stage.is_empty(): return
	if completed_serve_zones(data.get_value(key(),"serving_zones_156",[]))!=SERVE_ZONES.size(): return
	tournament=""
	StorySession.career_scrimmage=true
	StorySession.offline_controller=0
	StorySession.offline_size=6
	StorySession.offline_away_size=6
	var athlete:=profile().duplicate(true)
	athlete.scouting_id="career:"+athlete_id
	athlete.position=role
	var member:=0
	StorySession.offline_roster.clear()
	StorySession.offline_clubs.clear()
	for side in 2:
		var roles:=["Setter","P1","P2","M1","M2","Opposite"]
		if side==0:
			roles.erase(athlete.position if athlete.position in roles else "M2")
			StorySession.offline_roster.append(athlete)
		for assignment in roles:
			var teammate:Dictionary=teammates[member].duplicate(true)
			member+=1
			teammate.position=assignment
			StorySession.offline_roster.append(teammate)
	MenuPresentation.load_scene("res://scenes/offline_match.tscn")

func stage() -> String:
	if not practice_stage.is_empty(): return practice_stage
	return data.get_value(key(),"stage","origin")

func progress() -> int:
	if not practice_stage.is_empty(): return practice_progress
	return data.get_value(key(),"rep",0)

func checkpoint(at: String, rep: int) -> bool:
	if not practice_stage.is_empty():
		practice_progress=rep
		return true
	var completed:Array=data.get_value(key(),"completed_opening_drills",[])
	var cleared_drill:={"defense_lesson":"blocking_lesson","serving_lesson":"defense_lesson","serving_complete":"serving_lesson","blocking_lesson":"hitting_lesson","hitting_lesson":"setting_lesson","hitting_lesson_complete":"hitting_lesson","setting_lesson":"moving_reception","setting_lesson_complete":"setting_lesson","pepper":"footwork","pepper_complete":"pepper","moving_reception":"pepper","moving_reception_complete":"moving_reception"}
	if at=="position" and stage() in ["blocking_lesson","hitting_lesson_complete"]:
		cleared_drill[at]="blocking_lesson"
	if at in cleared_drill and cleared_drill[at] not in completed:
		completed.append(cleared_drill[at])
		data.set_value(key(),"completed_opening_drills",completed)
	data.set_value(key(),"stage",at)
	data.set_value(key(),"rep",rep)
	return persist()

func credit(rep: int) -> bool:
	var cleared: Array = data.get_value(key(),"cleared",[])
	if rep not in cleared:
		cleared.append(rep)
		data.set_value("fans",athlete_id,fans()+1+roundi(float(profile().get("Charisma",40))*.06))
		if (rep+1)%8 == 0:
			data.set_value("points",athlete_id,data.get_value("points",athlete_id,0)+3)
	data.set_value(key(),"cleared",cleared)
	var badges: Array = data.get_value("badges",athlete_id,[])
	for i in 3:
		var earned := true
		for required in [[0,1],[2,3,4,5],range(32)][i]:
			if required not in cleared: earned = false
		if earned and BADGES[i] not in badges: badges.append(BADGES[i])
	data.set_value("badges",athlete_id,badges)
	return checkpoint("tutorial",rep+1)


func earned_badges() -> Array:
	return data.get_value("badges",athlete_id,[])

func team_chemistry() -> int:
	return data.get_value("team_chemistry",athlete_id,0)

func credit_team_return() -> bool:
	if athlete_id.is_empty(): return false
	var previous := team_chemistry()
	data.set_value("team_chemistry",athlete_id,previous+1)
	if persist(): return true
	data.set_value("team_chemistry",athlete_id,previous)
	return false

func fans() -> int:
	var world: Dictionary=data.get_value("seasons",athlete_id,{})
	return int(data.get_value("fans",athlete_id,0))+int(world.get("players",{}).get("user",{}).get("fame",0))

func player_fans(player:Dictionary) -> int:
	var identity:=str(player.get("scouting_id",""))
	if not athlete_id.is_empty() and identity=="career:"+athlete_id: return fans()
	var world:Dictionary=data.get_value("seasons",athlete_id,{})
	if world.has("seed"):
		var prefix:="career-world:%d:"%int(world.seed)
		if identity.begins_with(prefix):
			var member:Dictionary=world.get("players",{}).get(identity.trim_prefix(prefix),{})
			return maxi(0,int(member.get("fame",0)))
	return maxi(0,int(player.get("fans",player.get("fame",0))))

func offer_value() -> int:
	return 10+fans()/3

func accept_offer() -> bool:
	if stage()!="after_tryout" or data.get_value("signed",athlete_id,false): return false
	var previous := balance()
	data.set_value("points",athlete_id,previous+offer_value())
	data.set_value("signed",athlete_id,true)
	if persist(): return true
	data.set_value("points",athlete_id,previous)
	data.set_value("signed",athlete_id,false)
	return false

func record_defense(did_dig: bool) -> bool:
	if athlete_id.is_empty(): return false
	var before := data.encode_to_text()
	var reps := int(data.get_value(key(),"defense_reps",0))+1
	var score := int(data.get_value(key(),"defense_score",0))+int(did_dig)
	if reps==5:
		var best := int(data.get_value(key(),"defense_best",0))
		data.set_value(key(),"defense_last",score)
		data.set_value(key(),"defense_best",maxi(score,best))
		data.set_value("points",athlete_id,balance()+maxi(0,score-best))
	data.set_value(key(),"defense_reps",reps%5)
	data.set_value(key(),"defense_score",0 if reps==5 else score)
	if persist():
		defense_finished=reps==5
		return true
	data.clear()
	data.parse(before)
	return false

const EVENTS := {"Grass doubles":[2,1],"Grass triples":[3,1],"Grass fours":[4,1],"Beach doubles":[2,3],"Indoor sixes":[6,0]}
const LEAGUES := ["Local","Regional","Elite"]
var tournament:=""

func circuit_record() -> Dictionary:
	return data.get_value("circuits",athlete_id,{}).duplicate(true)

func training_quote(upgrades: Dictionary) -> Dictionary:
	if not has_athlete(): return {}
	var athlete := Profile.clean(profile())
	var rules := Profile.build_rules(athlete)
	var total := 0
	for skill: String in upgrades:
		if skill not in Profile.RATINGS+["vertical_in"] or int(upgrades[skill])<1: return {}
		var rule: Vector2i=rules.get(skill,Vector2i(100,0))
		var ceiling: float=Profile.MAX_VERTICAL if skill=="vertical_in" else Profile.training_limit(rule)+2*int(athlete.prestige[skill])
		for point in int(upgrades[skill]):
			if athlete[skill]>=ceiling: return {}
			total+=price(skill,athlete[skill],int(athlete.prestige[skill]))
			if total>balance(): return {}
			athlete[skill]=minf(ceiling,float(athlete[skill])+(Profile.VERTICAL_STEP if skill=="vertical_in" else 1.))
	return {"profile":athlete,"cost":total}

func confirm_training(upgrades: Dictionary) -> bool:
	if upgrades.is_empty(): return false
	var quote := training_quote(upgrades)
	if quote.is_empty(): return false
	var before := profile()
	var previous := balance()
	data.set_value("points",athlete_id,previous-int(quote.cost))
	data.set_value("athletes",athlete_id,quote.profile)
	if persist(): return true
	data.set_value("points",athlete_id,previous)
	data.set_value("athletes",athlete_id,before)
	return false

func upgrade_skill(skill: String) -> bool:
	return confirm_training({skill:1})

func apply_perk(skill: String, slot: int, id: String, action: String, reserved_vp := 0) -> bool:
	if not has_athlete(): return false
	var previous := profile()
	var build := Profile.clean(previous)
	if not build.prestige.has(skill) or slot<0 or slot>int(build.prestige[skill]): return false
	var definition := {}
	for option in Profile.Perks.choices(skill):
		if option.id==id: definition=option
	if definition.is_empty() or definition.get("disabled",false): return false
	var tier := int(build.owned_perks.get(id,0))
	var available := balance()
	var price_ := 0
	if action=="buy":
		if tier>=definition.max: return false
		price_=Profile.Perks.cost(definition,tier)
		if price_>available-maxi(0,reserved_vp): return false
		build.owned_perks[id]=tier+1
	elif tier==0: return false
	var slots: Array=build.perk_slots.get_or_add(skill,[])
	while slots.size()<=slot: slots.append("")
	if action=="deactivate":
		if slots[slot]!=id: return false
		slots[slot]=""
	elif action in ["buy","equip"]:
		var previous_slot := slots.find(id)
		if previous_slot>=0: slots[previous_slot]=""
		slots[slot]=id
	else: return false
	data.set_value("points",athlete_id,available-price_)
	data.set_value("athletes",athlete_id,build)
	if persist(): return true
	data.set_value("points",athlete_id,available)
	data.set_value("athletes",athlete_id,previous)
	return false

func prestige_skill(key_name:String) -> bool:
	var p:=Profile.clean(profile())
	var rank:=int(p.prestige[key_name])
	var ceiling:float=Profile.MAX_VERTICAL if key_name=="vertical_in" else Profile.training_limit(Profile.build_rules(p).get(key_name,Vector2i(100,0)))+2*rank
	if rank>=Profile.Perks.MAX_PRESTIGE or p[key_name]<ceiling: return false
	var before:=data.encode_to_text()
	p.prestige[key_name]=rank+1
	p[key_name]=Profile.MAX_VERTICAL*.5 if key_name=="vertical_in" else 50
	data.set_value("athletes",athlete_id,p)
	if persist(): return true
	data.clear()
	data.parse(before)
	return false
