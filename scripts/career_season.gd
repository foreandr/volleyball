extends RefCounted
## Persistent career competition. All random decisions use the saved career seed
## and the event identity so a date produces the same results after reopening.

const Profile = preload("res://scripts/player_profile.gd")
const Day := 86400
const OPENING_YEAR := 2026
const HIGH_SCHOOL := 3
const LeagueNames := ["Challenger League","National League","Premier League","High School League"]
const Months := [3,6,8,3]
const TeamCounts := [18,22,26,8]
const ROSTER_SIZE := 12
const TIER_RATING := [59,69,78,59]
const PLAYOFF_SPOTS := 8
const ROSTER_VERSION := 1
const Salaries := [3600,9000,18000]
const LegacySalaryBases := [24000,78000,230000]
const SALARY_VERSION := 5
const LEFT_HAND_RATES := {"Opposite":.48,"P1":.19,"P2":.06,"M1":.02,"M2":.02,"Setter":.05,"Libero":.05}
const Roles := ["Setter","P1","M1","Opposite","P2","M2","Libero"]
const RoleGroups := {"Setter":"Setter","P1":"Outside","P2":"Outside","M1":"Middle","M2":"Middle","Opposite":"Opposite","Libero":"Libero"}
const Ratings := {
	"Setter":["Hand setting","Forearm setting","Volleyball IQ"],
	"Outside":["Arm swing","Spike placement","Forearm reception"],
	"Middle":["Blocking","Block jump","Attack jump"],
	"Opposite":["Arm swing","Spike placement","Attack jump"],
	"Libero":["Forearm defense","Forearm reception","Reflexes"],
}
const Clubs := ["Alder","Harbour","Lantern","Riverside","Brighton","Humber","Timberline","Oakridge","Bayview","Windsor","Summit","Seabrook","Sundale","Eastgate","Cedar","Kingston","Northshore","Briar","Lakeside","Ashford","Newport","Westfield","Pinecrest","Glendale","Redstone","Highland"]
const First := ["Kai","Maya","Noor","Luca","Sam","Imani","Rin","Alex","Jules","Ari","Leah","Sol","Milo","Tariq","Lena","Evan","Hugo","Leon","Nico","Amir","Rafael","Tomas","Jin","Theo","Dani","Jamal","Andre","Ilya","Lian","Mika","Omar","Ravi"]
const Last := ["Reyes","Park","Diallo","Costa","Singh","Chen","Silva","Ito","Martin","Aziz","Kim","Rivera","Hayes","Bennett","Cooper","Foster","Nguyen","Santos","Torres","Kobayashi","Roy","Patel","Green","Grant","Wright","Miller","Taylor","Sato","Rossi","Gomes","Reed","Baker"]
const ClubCities := [
	["Valparaiso","Tbilisi","Bilbao","Tangier","Recife","Brno","Sapporo","Guadalajara","Graz","Bergen","Bursa","Kaohsiung","Split","Puebla","Riga","Oaxaca","Granada","Salvador"],
	["Busan","Tallinn","Ljubljana","Marseille","Porto","Fukuoka","Izmir","Medellin","Gdansk","Catania","Antwerp","Valencia","Dakar","Helsinki","Kobe","Wroclaw","Lyon","Nagoya","Verona","Tampere","Toulouse","Ghent"],
	["Osaka","Rio","Istanbul","Warsaw","Milan","Buenos Aires","Lisbon","Seoul","Barcelona","Rotterdam","Naples","Seabrook","Belgrade","Cape Town","Havana","Montreal","Stockholm","Lima","Bogota","Monterrey","Athens","Zagreb","Kyoto","Prague","Santos","Nantes"],
	["Riverside","Namur","Andorra","Da Nang","Biarritz","Innsbruck","Calgary","Cordoba"],
]
const ClubNicknames := [
	["Pumas","Ibex","Corsairs","Caracals","Mangroves","Aurochs","Snow Cranes","Geckos","Marmots","Fjordrunners","Jackals","Lanternfish","Mariners","Axolotls","Amber Guard","Ocelots","Genets","Barracudas"],
	["Blue Dragons","Nightjars","Lynx","Mistral","Navigators","Kingfishers","Embers","Spectacled Bears","Amberwings","Firebirds","Diamondbacks","Peregrines","Teranga","Icebreakers","Thunder Drums","Bisons","Griffins","Shoguns","Vipers","Auroras","Meteorites","Belfry Guard"],
	["Red Kites","Jaguars","Janissaries","Winged Hussars","Basilisks","Condors","Tempest","White Tigers","Dragons","Sea Wolves","Vesuvius","Royals","Thunderbirds","Cape Leopards","Mantas","Voyageurs","Frost Giants","Sun Kings","Cloud Cats","Iron Bulls","Argonauts","Black Storks","Kitsune","Golems","Tritons","Harriers"],
	["Falcons","Fireflies","Chamois","Kites","Breakwater","Alpine Hares","Pronghorns","Crested Eagles"],
]
const MoreFirst := ["Amina","Zora","Nerea","Kacper","Renata","Inez","Cem","Darya","Linh","Saskia","Saoirse","Thabo","Zuri","Mireya","Ciro","Bojan","Anouk","Minseo","Aleksandar","Ximena","Riku","Esra","Mateus","Leilani","Nikos","Iskra","Javiera","Moussa","Oona","Kenji","Signe","Youssef","Davi","Ainhoa","Kofi","Vesa","Yuna","Giorgi","Isabel","Kenza","Milos","Mar","Teo","Nádia"]
const MoreLast := ["Okafor","Mensah","Tanaka","Dubois","Petrovic","Moreau","Kowalska","Bergström","Haddad","Ibrahim","Nunes","Azevedo","Stefanov","Velasquez","Bautista","Khalil","Schneider","Yilmaz","Demir","Machado","Gutiérrez","Fujimoto","Benali","Traoré","Jensen","Rasmussen","Rojas","Navarro","Mäkinen","Nowak","Szymanska","Stojanović","Adebayo","Duarte","Leclerc","Suleiman","Rahman","Carvalho","Jokic","Kovac","Cabrera","Correia","Bianchi","Da Silva"]
const Nations := ["CA","US","BR","JP","IT","FR","PL","DE","NL","AR","TR","KR","CN","SI","BE","CU"]
const Staff := ["Owner","General manager","Head coach","Assistant coach","Trainer","Medical lead"]
const Contests := ["Bounce-off","Target setting","Spin receive","Short court"]
static func milestones_crossed(before:int,after:int) -> Array[int]:
	var result:Array[int]=[]
	var count:=1
	while count<=after and count>0:
		if count>before: result.append(count)
		count=count<<1
	return result

static func milestone_reward(count:int,scale_:float=1.) -> int:
	return roundi((2.+3.*log(float(count))/log(2.))*scale_)
const LeaderStats := {"kills":"Kills","attack_attempts":"Attack attempts","digs":"Digs","blocks":"Point blocks","aces":"Service aces","assists":"Assists","perfect_pass":"Perfect passes","block_touch":"Block touches"}
const Accolades := {
	"kills":"Kills","line":"Line kills","cross":"Crosscourt kills","seam":"Kills into six",
	"recycles":"Recycled attacks","bounce":"Bounces","wipe":"Block-outs","back_right_kill":"Back-row right kills","right_kill":"Right-side kills","left_kill":"Left-side kills","middle_kill":"Middle kills","pipe_kill":"Pipe kills",
	"blocks":"Point blocks","block_touch":"Block touches","slowdown":"Block slowdowns","triple":"Triple point blocks",
	"aces":"Aces","spin_ace":"Spin aces","float_ace":"Float aces","serves_in":"Serves in","perfect_spin":"Perfect spin serves",
	"in_system_pass":"Great passes","passes":"Passes","perfect_pass":"Perfect passes","perfect_hands":"Perfect hand passes",
	"perfect_spin_receive":"Perfect fast-spin receptions","digs":"Digs","perfect_dig":"Perfect digs",
	"sets":"Sets","assists":"Assists","wins":"Match wins","great_grade":"Excellent teammate grades",
	"played":"Played matches","simmed":"Simulated matches","starts":"Starts","beach_wins":"Beach wins",
	"mvp":"MVP awards","all_star":"All-star selections","worlds":"World titles",
	"practice_targets":"Practice targets","cover":"Block covers",
}

# Personal records unlock once per scope. Thresholds double from the first listed count.
const PerformanceThresholds := {"kills":2,"aces":2,"blocks":2,"digs":2,"assists":4,"passes":4,
	"perfect_pass":2,"in_system_pass":4,"block_touch":4,"serves_in":4,"sets":8,"line":2,"cross":2,
	"perfect_dig":2,"pass_assists":2,"forced_attack_error":2,"cover":2}
const ExtraStatNames := {"pass_assists":"Passes to assist","forced_attack_error":"Forced attack errors"}

static func performance_awards(player:Dictionary,stats:Dictionary,scope:String,scale_:float,set_number:=0) -> Array:
	var awards: Array=[]
	var records: Dictionary=player.get_or_add("performance_records",{}).get_or_add(scope,{})
	for key:String in PerformanceThresholds:
		var count:=int(stats.get(key,0))
		var best:=int(records.get(key,0))
		if count<=best: continue
		records[key]=count
		var floor_:int=PerformanceThresholds[key]*(2 if scope=="Match" else 1)
		for threshold in milestones_crossed(best,count):
			if threshold<floor_: continue
			awards.append({"label":Accolades.get(key,ExtraStatNames.get(key,key)),"count":threshold,"scope":scope,
				"set_number":set_number,"vp":milestone_reward(threshold,scale_)})
	return awards

static func achievement_title(item:Dictionary) -> String:
	var scope:=str(item.get("scope","Career"))
	if scope=="Set": scope+=" %d"%int(item.set_number)
	return "%s  ·  %d %s"%[scope,int(item.count),str(item.label).to_lower()]

static func sets_to_win(tier: int) -> int:
	return 3 if tier in [1,2] else 2

static func date(year: int, month: int, day: int = 1) -> int:
	return Time.get_unix_time_from_datetime_dict({"year":year,"month":month,"day":day})

static func random_for(value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed=value
	return rng

static func person(rng: RandomNumberGenerator) -> String:
	var given := rng.randi_range(0,First.size()+MoreFirst.size()-1)
	var family := rng.randi_range(0,Last.size()+MoreLast.size()-1)
	return "%s %s"%[First[given] if given<First.size() else MoreFirst[given-First.size()],Last[family] if family<Last.size() else MoreLast[family-Last.size()]]

static func club_title(tier: int, index: int) -> String:
	return "%s %s" % [ClubCities[tier][index],ClubNicknames[tier][index]]

static func upgrade_club_names(world: Dictionary) -> void:
	for id: String in world.teams:
		var club: Dictionary = world.teams[id]
		var index := int(id.get_slice("-",1))
		var tier := int(club.tier)
		var previous := str(club.name)
		var title := club_title(tier,index)
		club.name=title
		club.arena.name=str(club.arena.name).replace(previous,title)
		club.training_gym=str(club.training_gym).replace(previous,title)
	world.club_names_version=1

static func create(seed_: int, profile: Dictionary, first_year: int) -> Dictionary:
	var rng := random_for(seed_)
	var world := {"seed":seed_,"year":first_year,"first_year":first_year,"day":date(first_year,9),
		"teams":{},"players":{},"agents":{},"brands":{},"schedule":{},"results":{},"honors":[],
		"salary_version":SALARY_VERSION,"club_names_version":1,"role_handedness":true,"pro_jump_ratings":true,"history":[],"cash":0,"user_team":"","offer":{},"milestones":[],"practice":{},"retired":{},"roster_version":ROSTER_VERSION,"club_standouts":true,"pro_agents_only":true,"unique_numbers":true}
	world.nations=Nations.duplicate()
	var nationality := str(profile.get("country","CA"))
	if not nationality.is_empty() and nationality not in world.nations: world.nations[-1]=nationality
	for i in 72:
		world.agents[str(i)]={"name":person(rng),"commission":rng.randf_range(.04,.115),"negotiation":rng.randi_range(40,99)}
	for i in 60:
		var family: String = ["Court","Air","Motion","Sand","Peak"][i/12]
		var title := "%s %s"%[Clubs[i%12],family]
		world.brands[str(i)]={"name":title,"mark":"B"+str(i),"color":Color.from_hsv(float(i)*.6180339-floorf(float(i)*.6180339),.54,.92),
			"annual":1400+i*850,"minimum":8+i*8,"kit":{"Shoe color":Profile.KIT_CHOICES["Shoe color"][i%Profile.KIT_CHOICES["Shoe color"].size()],"Jersey length":["Standard","Short","Long"][i%3]}}
	for tier in HIGH_SCHOOL:
		for i in TeamCounts[tier]:
			var id := club_id(tier,i)
			var title := club_title(tier,i)
			var color := Color.from_hsv(float(i)/TeamCounts[tier],.68,.74)
			var capacity: int = [720,1680,4800][tier]+120*(i%8)
			var staff := {}
			for role in Staff:
				staff[role]={"name":person(rng),"skill":rng.randi_range(42+14*tier,68+15*tier),"salary":LegacySalaryBases[tier]/2+rng.randi_range(500,9000)}
			world.teams[id]={"name":title,"mark":"C"+str(tier)+str(i),
				"tier":tier,"kit":color,"fans":roundi(capacity*.62),"market_value":capacity*LegacySalaryBases[tier]/12,
				"payroll_budget":Salaries[tier]*(16+i%4),"arena":{"name":title+" Arena","venue":0,"capacity":capacity},
				"training_gym":title+" Training Centre","staff":staff,"roster":[],"wins":0,"losses":0}
			for slot in ROSTER_SIZE: add_player(world,id,slot,rng)
			ensure_club_standout(world,id)
	var user := profile.duplicate(true)
	if user.get("position","Unassigned") not in Roles: user.position="P1"
	world.players.user={"profile":user,"age":int(user.get("age",17)),"role":user.position,"career":{},"season":{},"vp":0,
		"games":0,"fame":0,"form":50.,"agent":"","brand":"","gear":[],"contract":{}}
	offer(world)
	build_schedule(world)
	return world

static func enroll_high_school(world: Dictionary, profile: Dictionary, role: String) -> void:
	var rng := random_for(world.seed+317)
	for i in TeamCounts[HIGH_SCHOOL]:
		var id := club_id(HIGH_SCHOOL,i)
		var name := club_title(HIGH_SCHOOL,i)
		var staff := {}
		for title in ["Head coach","Assistant coach","Trainer"]:
			staff[title]={"name":"Ellis" if i==0 and title=="Head coach" else person(rng),"skill":rng.randi_range(40,68),"salary":0}
		world.teams[id]={"name":name,"mark":"HS"+str(i+1),"tier":HIGH_SCHOOL,
			"kit":Color.from_hsv(.58 if i==0 else float(i)/TeamCounts[HIGH_SCHOOL],.68,.74),
			"fans":48,"market_value":0,"payroll_budget":0,"arena":{"name":name+" Gym","venue":0,"capacity":96},
			"training_gym":name+" Gym","staff":staff,"roster":[],"wins":0,"losses":0}
		for slot in ROSTER_SIZE: add_player(world,id,slot,rng)
		ensure_club_standout(world,id)
	var team := club_id(HIGH_SCHOOL,0)
	var user: Dictionary=world.players.user
	user.profile=profile
	user.role=role
	user.team=team
	user.agent=""
	user.contract=contract_for(world,user,HIGH_SCHOOL,0)
	world.teams[team].roster.append("user")
	balance_roster(world,team)
	world.user_team=team
	world.offer={}
	build_league_schedule(world,HIGH_SCHOOL)
	advance(world,date(world.year,9,8))

static func role_handedness(role:String, roll:float) -> String:
	return "Left" if roll<float(LEFT_HAND_RATES.get(role,.05)) else "Right"

static func migrate_role_handedness(world:Dictionary) -> void:
	for id:String in world.players:
		if id=="user": continue
		var player:Dictionary=world.players[id]
		var rng:=random_for(int(world.seed)+("handedness:"+id).hash())
		player.profile.handedness=role_handedness(str(player.role),rng.randf())
	world.role_handedness=true

static func add_player(world: Dictionary, team_id: String, slot: int, rng: RandomNumberGenerator, assigned_role := "") -> void:
	var team: Dictionary = world.teams[team_id]
	var tier: int = team.tier
	var role: String = Roles[slot%Roles.size()] if assigned_role.is_empty() else assigned_role
	var group: String = RoleGroups[role]
	var nation: String = world.nations[(int(team_id.get_slice("-",1))+slot*3+int(world.year))%world.nations.size()]
	var school := tier==HIGH_SCHOOL
	var age := rng.randi_range(15,18) if school else (rng.randi_range(19,34) if world.year==world.first_year else rng.randi_range(19,22))
	var level := 0 if school else tier
	var height := rng.randf_range(174.,184.) if group=="Libero" else rng.randf_range(189.,204.) if group=="Middle" else rng.randf_range(180.,198.)
	var id := "%s-%d-%d"%[team_id,world.year,slot]
	while world.players.has(id) or world.retired.has(id): id+="-r"
	var taken := {}
	for member: String in team.roster:
		if world.players.has(member): taken[int(world.players[member].profile.get("jersey_number",0))]=true
	var jersey := slot+1
	while taken.has(jersey): jersey+=1
	var profile := {"name":person(rng),"country":nation,"position":role,"height_cm":height,"wingspan_in":height/2.54+rng.randf_range(-1.,4.),
		"vertical_in":rng.randf_range(23.+level*2.,36.+level*3.)*.8+(0. if school else 4.+tier*2.),"handedness":role_handedness(role,rng.randf()),
		"jersey_number":jersey,"scouting_id":"career-world:%d:%s"%[world.seed,id],"Skin tone":Profile.SKIN_TONES.keys()[rng.randi_range(0,Profile.SKIN_TONES.size()-1)]}
	var baseline: float=TIER_RATING[tier]+rng.randfn(0.,5.)
	if tier==2 and rng.randf()<.055: baseline=rng.randf_range(90.,94.)
	for key in Profile.RATINGS:
		profile[key]=clampi(roundi(baseline+rng.randfn(0.,2.8)+(5 if key in Ratings[group] else -1)),20,99)
	seed_perks(profile,group,level,rng)
	var fame := rng.randi_range(3,18) if school else rng.randi_range(3,45)+tier*35
	var player := {"profile":profile,"age":age,"role":role,"team":team_id,"career":{},"season":{},"vp":0,"games":0,"fame":fame,
		"form":50.,"agent":"" if school else str(rng.randi_range(0,world.agents.size()-1)),"brand":"","gear":[],"contract":{}}
	player.contract=contract_for(world,player,tier,rng.randi_range(1,3))
	update_sponsor(world,player,rng)
	world.players[id]=player
	team.roster.append(id)

static func ensure_club_standout(world:Dictionary,team_id:String) -> void:
	var club:Dictionary=world.teams[team_id]
	if club.roster.has(club.get("standout","")): return
	var strongest:=""
	var top:=-INF
	for id:String in club.roster:
		if id=="user": continue
		var candidate:Dictionary=world.players[id]
		var score:=quality(candidate)
		if score>top:
			top=score
			strongest=id
	if strongest.is_empty(): return
	club.standout=strongest
	var player:Dictionary=world.players[strongest]
	var profile:Dictionary=player.profile
	var rng:=random_for(world.seed+strongest.hash())
	var target:int=[81,88,95,81][club.tier]+rng.randi_range(0,2)
	var average:=0.
	for key:String in Profile.RATINGS: average+=float(profile.get(key,40))
	var lift:=maxi(0,ceili(target-average/Profile.RATINGS.size()))
	for key:String in Profile.RATINGS:
		profile[key]=mini(99,int(profile.get(key,40))+lift)

static func seed_perks(profile: Dictionary, group: String, tier: int, rng: RandomNumberGenerator) -> void:
	var owned := {}
	var equipped := {}
	for key: String in Ratings[group]:
		if int(profile[key]) < 60 or rng.randf()>[.35,.55,.78][tier]: continue
		var perk := key+"/rating"
		var rank := clampi(1+int((int(profile[key])-60)/9),1,tier+3)
		owned[perk]=rank
		equipped[key]=[perk]
	profile.owned_perks=owned
	profile.perk_slots=equipped

static func resolve_jersey_numbers(world:Dictionary,team_id:String) -> void:
	var taken:={}
	var duplicates:Array[Dictionary]=[]
	var roster:Array=world.teams[team_id].roster
	if "user" in roster:
		taken[int(world.players.user.profile.get("jersey_number",7))]=true
	for id:String in roster:
		if id=="user": continue
		var athlete:Dictionary=world.players[id].profile
		var number:=int(athlete.get("jersey_number",0))
		if taken.has(number): duplicates.append(athlete)
		else: taken[number]=true
	var available:=1
	for athlete in duplicates:
		while taken.has(available): available+=1
		athlete.jersey_number=available
		taken[available]=true

static func balance_roster(world: Dictionary, team_id: String) -> void:
	var team: Dictionary=world.teams[team_id]
	var counts := {}
	for id: String in team.roster:
		var role: String=world.players[id].role
		counts[role]=int(counts.get(role,0))+1
	while team.roster.size()>ROSTER_SIZE:
		var removable: Array=team.roster.filter(func(id): return id!="user" and counts[world.players[id].role]>1)
		removable.sort_custom(func(a,b): return selection(world.players[a])<selection(world.players[b]))
		var id: String=removable[0]
		var player: Dictionary=world.players[id]
		counts[player.role]-=1
		world.retired[id]={"name":player.profile.name,"career":player.career,"country":player.profile.country,"role":player.role,"year":world.year}
		team.roster.erase(id)
		world.players.erase(id)
	var rng := random_for(world.seed+world.year+team_id.hash())
	while team.roster.size()<ROSTER_SIZE:
		var role: String=Roles[0]
		for candidate: String in Roles:
			if int(counts.get(candidate,0))<int(counts.get(role,0)): role=candidate
		add_player(world,team_id,team.roster.size(),rng,role)
		counts[role]=int(counts.get(role,0))+1
	resolve_jersey_numbers(world,team_id)
	ensure_club_standout(world,team_id)

static func upgrade_rosters(world: Dictionary) -> void:
	for team_id: String in world.teams:
		var team: Dictionary=world.teams[team_id]
		var tier: int=team.tier
		var level := 0 if tier==HIGH_SCHOOL else tier
		for id: String in team.roster:
			if id=="user": continue
			var player: Dictionary=world.players[id]
			var profile: Dictionary=player.profile
			var rng := random_for(world.seed+id.hash())
			var centre: float=TIER_RATING[tier]+rng.randfn(0.,5.)
			if tier==2 and rng.randf()<.055: centre=rng.randf_range(90.,94.)
			var old_centre := 36.5+17.*level-(7. if tier==HIGH_SCHOOL else 0.)
			for key: String in Profile.RATINGS:
				var old := float(profile.get(key,old_centre))
				profile[key]=clampi(roundi(centre+(old-old_centre)*.52),20,99)
			if profile.get("owned_perks",{}).is_empty(): seed_perks(profile,RoleGroups[player.role],level,rng)
		balance_roster(world,team_id)
	world.roster_version=ROSTER_VERSION

static func club_id(tier: int, index: int) -> String:
	return "%d-%d"%[tier,index]

static func upgrade_pro_jump_ratings(world: Dictionary) -> void:
	for team: Dictionary in world.teams.values():
		var tier := int(team.tier)
		if tier not in [0,1,2]: continue
		for member: String in team.roster:
			if member == "user": continue
			var profile: Dictionary = world.players[member].profile
			profile.vertical_in = minf(Profile.MAX_VERTICAL,float(profile.vertical_in)+4.+tier*2.)
	world.pro_jump_ratings = true

static func migrate_salaries(world: Dictionary) -> void:
	if int(world.get("salary_version",1)) >= SALARY_VERSION: return
	var previous_bases := LegacySalaryBases
	match int(world.get("salary_version",1)):
		2: previous_bases = [120,300,600]
		3: previous_bases = [1200,3000,6000]
		4: previous_bases = Salaries
	for team: Dictionary in world.teams.values():
		if team.tier == HIGH_SCHOOL: continue
		var ratio: float = float(Salaries[team.tier]) / previous_bases[team.tier]
		team.payroll_budget = roundi(team.payroll_budget * ratio)
	for player: Dictionary in world.players.values():
		rescale_contract(world,player.team,player.contract,previous_bases)
	var offers: Array = world.get("offseason_offers",[]).duplicate()
	if not world.offer.is_empty(): offers.append(world.offer)
	for deal: Dictionary in offers:
		rescale_contract(world,deal.team,deal.contract,previous_bases)
		if deal.has("cap_room"):
			var tier: int = world.teams[deal.team].tier
			deal.cap_room = roundi(float(deal.cap_room)*Salaries[tier]/previous_bases[tier])
		deal.contract.annual = limit_recruit_salary(world,deal.team,deal.contract.annual)
	var user: Dictionary = world.players.user
	if user.contract.has("annual"):
		user.contract.annual = limit_recruit_salary(world,world.user_team,user.contract.annual)
	world.salary_version = SALARY_VERSION

static func overall_rating(player: Dictionary) -> int:
	var profile := Profile.clean(player.profile)
	var rules := Profile.build_rules(profile)
	var total := 0
	for skill: String in Profile.RATINGS:
		total += Profile.effective_skill(profile,skill,rules)
	return roundi(float(total)/Profile.RATINGS.size())

static func limit_recruit_salary(world: Dictionary, team_id: String, annual: int) -> int:
	if not world.teams.has(team_id) or annual <= 0: return annual
	var overall := overall_rating(world.players.user)
	var salary := annual
	for member: String in world.teams[team_id].roster:
		if member == "user": continue
		var teammate: Dictionary = world.players[member]
		var pay := int(teammate.contract.get("annual",0))
		var teammate_overall := overall_rating(teammate)
		if pay > 0 and teammate_overall > overall:
			salary = mini(salary,floori(float(pay)*overall/teammate_overall))
	return salary

static func club_captain(world: Dictionary, team_id: String) -> String:
	var starters := lineup(world,team_id)
	starters.sort_custom(func(a,b): return selection(world.players[a]) > selection(world.players[b]))
	return starters[0] if not starters.is_empty() else ""

static func rescale_contract(world: Dictionary, team_id: String, contract: Dictionary, previous_bases: Array) -> void:
	if not contract.has("annual") or not world.teams.has(team_id): return
	var tier: int = world.teams[team_id].tier
	if tier < 0 or tier >= HIGH_SCHOOL: return
	contract.annual = roundi(float(contract.annual) * Salaries[tier] / previous_bases[tier])

static func signing_bonus(contract: Dictionary) -> int:
	return roundi(float(contract.get("annual",0))*.05*(1.-float(contract.get("commission",0.))))

static func contract_for(world: Dictionary, player: Dictionary, tier: int, years: int) -> Dictionary:
	if tier==HIGH_SCHOOL: return {"annual":0,"years":years,"commission":0.}
	var agent: Dictionary = world.agents.get(player.agent,world.agents["0"])
	var value := float(Salaries[tier])*(.62+quality(player)*.005+float(player.fame)*.001+float(agent.negotiation)*.002)
	return {"annual":roundi(value),"years":years,"commission":agent.commission}

static func offer(world: Dictionary, preferred_tier := -1) -> void:
	var player: Dictionary = world.players.user
	var rating := quality(player)
	var tier := preferred_tier if preferred_tier>=0 else (2 if rating>=80. else 1 if rating>=64. else 0)
	var rng := random_for(world.seed+world.year*701+tier)
	var id := club_id(tier,rng.randi_range(0,TeamCounts[tier]-1))
	world.offer={"team":id,"contract":contract_for(world,player,tier,2)}

static func sign(world: Dictionary) -> bool:
	return sign_club_contract(world)

static func available_role(world: Dictionary, team_id: String, preferred: String) -> String:
	var partner := str({"P1":"P2","P2":"P1","M1":"M2","M2":"M1"}.get(preferred,""))
	if partner.is_empty(): return preferred
	var strength := {preferred:0.,partner:0.}
	for member: String in world.teams[team_id].roster:
		if member == "user": continue
		var athlete: Dictionary = world.players[member]
		if strength.has(athlete.role):
			strength[athlete.role]=maxf(strength[athlete.role],selection(athlete))
	return partner if strength[partner]<strength[preferred] else preferred

static func sign_club_contract(world: Dictionary) -> bool:
	if world.offer.is_empty(): return false
	var player: Dictionary = world.players.user
	var previous: String=world.user_team
	if world.teams.has(previous): world.teams[previous].roster.erase("user")
	world.user_team=world.offer.team
	player.team=world.user_team
	player.role=available_role(world,world.user_team,player.role)
	player.profile.position=player.role
	if world.teams[player.team].tier!=HIGH_SCHOOL and player.agent=="": player.agent="0"
	player.contract=world.offer.contract
	player.contract.annual = limit_recruit_salary(world,world.user_team,player.contract.annual)
	world.teams[world.user_team].roster.append("user")
	balance_roster(world,world.user_team)
	if previous!=world.user_team and world.teams.has(previous): balance_roster(world,previous)
	world.offer={}
	return true

## The playoff result is the trigger, including championships in older saves.
static func offseason_stage(world: Dictionary) -> String:
	var team: Dictionary = world.get("teams", {}).get(world.get("user_team", ""), {})
	if team.is_empty() or not world.results.has("playoffs-%d" % team.tier): return ""
	if int(world.get("representation_year", -1)) != int(world.year): return "agent"
	return "teams" if not world.get("offseason_offers", []).is_empty() else "beach"

static func representation_options(world: Dictionary, profile: Dictionary) -> Array:
	var athlete := Profile.clean(profile)
	var rules := Profile.build_rules(athlete)
	var total := 0
	for skill: String in Profile.RATINGS: total += Profile.effective_skill(athlete, skill, rules)
	var overall := roundi(float(total) / Profile.RATINGS.size())
	var options := []
	var levels := [0]
	for threshold in range(60, overall + 1, 5): levels.append(threshold)
	for level: int in levels:
		var step := 0 if level == 0 else 1 + (level - 60) / 5
		for specialty in 3:
			var id := "rep-%d-%d" % [level, specialty]
			var rng := random_for(world.seed + id.hash())
			var agent_name := person(rng)
			var experience := rng.randi_range(0, 4)
			var look := posmod(world.seed + step * 7 + specialty * 3, 1000)
			var portrait := {"name":agent_name, "Hair":Profile.HAIR_MESHES.keys()[look % Profile.HAIR_MESHES.size()],
				"Skin tone":Profile.SKIN_TONES.keys()[look % Profile.SKIN_TONES.size()],
				"Hair color":Profile.HAIR_COLORS.keys()[rng.randi_range(0,Profile.HAIR_COLORS.size()-1)]}
			options.append({"id":id, "name":agent_name, "level":level, "overall":mini(99,maxi(55,level)+experience),
				"portrait":portrait, "kit":Color.from_hsv(fposmod(float(look)*.173,1.),.57,.72),
				"specialty":["Publicity", "Match earnings", "Negotiation"][specialty],
				"commission":(.045 + step * .004 + [.005, .015, 0.0][specialty]),
				"fan_bonus": (30 + step * 4 if specialty == 0 else 5 + step),
				"vp_bonus": (16 + step * 2 if specialty == 1 else 3 + step),
				"negotiation": mini(99,experience + (78 + step * 2 if specialty == 2 else 45 + step * 2))})
	return options

static func appoint_agent(world: Dictionary, profile: Dictionary, id: String) -> bool:
	if offseason_stage(world) != "agent": return false
	for agent: Dictionary in representation_options(world, profile):
		if agent.id != id: continue
		world.agents[id] = agent
		world.players.user.agent = id
		world.representation_year = world.year
		world.offer = {}
		world.offseason_offers = interested_clubs(world)
		return true
	return false

static func recruiting_score(player: Dictionary, agent: Dictionary) -> float:
	return selection(player) + float(agent.negotiation) * .08

static func recruiting_cutoff(tier: int) -> int:
	return TIER_RATING[tier] - 6

static func interested_clubs(world: Dictionary) -> Array:
	var player: Dictionary = world.players.user
	var agent: Dictionary = world.agents[player.agent]
	var appeal := recruiting_score(player,agent)
	var offers := []
	for tier in HIGH_SCHOOL:
		if tier > 0 and appeal < recruiting_cutoff(tier): continue
		var candidates := []
		for team_id: String in world.teams:
			var club: Dictionary = world.teams[team_id]
			if club.tier != tier: continue
			var incumbent := INF
			for member: String in club.roster:
				if member != "user" and RoleGroups[world.players[member].role] == RoleGroups[player.role]:
					incumbent = minf(incumbent, selection(world.players[member]))
			if is_inf(incumbent): incumbent = TIER_RATING[tier] - 12.0
			var interest := appeal - incumbent + random_for(world.seed + world.year + team_id.hash()).randf_range(-4,4)
			if interest >= -12 or (tier == 0 and world.results["playoffs-%d" % world.teams[world.user_team].tier].champion == world.user_team):
				candidates.append({"team":team_id,"interest":interest})
		candidates.sort_custom(func(a,b): return a.interest > b.interest)
		var issued := 0
		for candidate: Dictionary in candidates:
			var club: Dictionary = world.teams[candidate.team]
			var payroll := 0
			for member: String in club.roster:
				if member != "user": payroll += int(world.players[member].contract.get("annual",0))
			var room := maxi(0,int(club.payroll_budget)-payroll)
			if room == 0: continue
			var contract := contract_for(world,player,tier,2)
			var premium := clampf(1. + float(candidate.interest)*.006 + .35*room/float(club.payroll_budget),.88,1.35)
			contract.annual = limit_recruit_salary(world,candidate.team,mini(room,roundi(contract.annual*premium)))
			offers.append({"team":candidate.team,"contract":contract,"cap_room":room})
			issued += 1
			if issued == 2: break
	return offers

static func sign_offseason_club(world: Dictionary, team_id: String) -> bool:
	if offseason_stage(world) != "teams": return false
	for deal: Dictionary in world.offseason_offers:
		if deal.team != team_id: continue
		# Finish the old league calendar before transferring the player.
		advance(world, date(world.year+1,9) - Day)
		rollover(world)
		world.offer = deal
		world.erase("offseason_offers")
		return sign_club_contract(world)
	return false

static func add_event(world: Dictionary, at: int, event: Dictionary) -> void:
	world.schedule.get_or_add(at,[]).append(event)

static func build_schedule(world: Dictionary) -> void:
	world.schedule={}
	world.results={}
	world.playoffs={}
	var year: int = world.year
	for tier in LeagueNames.size():
		if world.teams.has(club_id(tier,0)): build_league_schedule(world,tier)
	if (year-world.first_year+1)%4==0:
		add_event(world,date(year+1,5,10),{"id":"qualifiers","type":"qualifiers"})
		add_event(world,date(year+1,5,24),{"id":"worlds","type":"worlds"})
	for i in 9:
		add_event(world,date(year+1,6,9)+i*7*Day,{"id":"beach-%d"%i,"type":"beach","round":i})

static func build_league_schedule(world: Dictionary, tier: int) -> void:
	var year: int=world.year
	var start := date(year,9,8 if tier==HIGH_SCHOOL else 1)
	var clubs: Array[String]=[]
	for i in TeamCounts[tier]: clubs.append(club_id(tier,i))
	var end_month: int=9+Months[tier]
	var end := date(year+(end_month-1)/12,posmod(end_month-1,12)+1)
	var regular_days := float(end-start)/Day-9.
	var rounds := (clubs.size()-1)*2
	for round_ in rounds:
		var at := start+Day*(1+floori(regular_days*round_/rounds))
		for i in clubs.size()/2:
			var a: String=clubs[i]
			var b: String=clubs[clubs.size()-1-i]
			var reverse := (round_+i)%2==1
			add_event(world,at,{"id":"%d-%d-%d"%[tier,round_,i],"type":"match","tier":tier,"home":b if reverse else a,"away":a if reverse else b})
		clubs.insert(1,clubs.pop_back())
	add_event(world,start+Day*floori(float(end-start)/Day*.52),{"id":"all-star-%d"%tier,"type":"all_star","tier":tier})
	add_event(world,end-8*Day,{"id":"playoff-seed-%d"%tier,"type":"playoff_seed","tier":tier})

static func quality(player: Dictionary) -> float:
	var profile: Dictionary = player.profile
	var keys: Array = Ratings[RoleGroups[player.role]]
	return (float(profile.get(keys[0],40))+float(profile.get(keys[1],40))+float(profile.get(keys[2],40)))/3.

static func lineup(world: Dictionary, team_id: String) -> Array[String]:
	var roster: Array = world.teams[team_id].roster
	var result: Array[String]=[]
	for role in Roles:
		var candidates := roster.filter(func(id): return world.players[id].role==role)
		candidates.sort_custom(func(a,b): return selection(world.players[a])>selection(world.players[b]))
		if not candidates.is_empty(): result.append(candidates[0])
	return result

static func season_leaders(world:Dictionary,tier:int,stat:String) -> Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	if not LeaderStats.has(stat): return rows
	for club:Dictionary in world.teams.values():
		if club.tier!=tier: continue
		for id:String in club.roster:
			var player:Dictionary=world.players[id]
			var total:=int(player.season.get(stat,0))
			if total>0: rows.append({"id":id,"player":player.profile.name,"team":club.name,"total":total})
	rows.sort_custom(func(a,b): return a.total>b.total if a.total!=b.total else a.id<b.id)
	return rows

# Duties are scored independently so adding another serve style cannot outweigh passing.
const LineupDuties := {
	"Attack":["Arm swing","Spike placement","Attack jump","Strength"],
	"Receive":["Forearm reception","Hand reception"],
	"Defense":["Forearm defense","Hand defense","Reflexes"],
	"Block":["Block jump","Blocking"],
	"Set":["Hand setting","Forearm setting"],
	"Movement":["Speed","Athleticism","Stamina","Endurance"],
	"Reading":["Volleyball IQ","Confidence"],
	"Serve":["Standing float","Jump float","Spin serve","Hybrid float to spin","Hybrid spin to float","Underhand serve","Sky ball"]
}
const LineupWeights := {
	"Outside":{"Attack":30,"Receive":25,"Defense":12,"Block":10,"Movement":8,"Reading":8,"Serve":7},
	"Middle":{"Block":35,"Attack":30,"Movement":15,"Reading":10,"Serve":7,"Defense":3},
	"Opposite":{"Attack":40,"Block":20,"Defense":12,"Movement":10,"Reading":10,"Serve":8},
	"Setter":{"Set":40,"Reading":20,"Movement":10,"Defense":12,"Block":10,"Serve":8},
	"Libero":{"Receive":35,"Defense":35,"Movement":12,"Reading":10,"Set":8}
}

static func selection(player: Dictionary) -> float:
	var weights:Dictionary=LineupWeights[RoleGroups[player.role]]
	var ability:=0.
	for duty:String in weights:
		var ratings:Array=LineupDuties[duty]
		var score:=0.
		for rating:String in ratings:
			var value:=float(player.profile.get(rating,40))
			score=maxf(score,value) if duty=="Serve" else score+value
		if duty!="Serve": score/=ratings.size()
		ability+=score*float(weights[duty])*.01
	return lerpf(ability,float(player.form),.55)

static func lineup_status(world: Dictionary, team_id: String) -> String:
	return "You're starting" if "user" in lineup(world,team_id) else "You're coming off the bench"

static func games_on(world: Dictionary, day: int) -> Array:
	return world.schedule.get(day,[])

static func user_match(world: Dictionary, day: int) -> Dictionary:
	if world.user_team.is_empty(): return {}
	for event: Dictionary in games_on(world,day):
		if event.type in ["match","playoff"] and world.user_team in [event.home,event.away] and not world.results.has(event.id): return event
	return {}

static func next_match_day(world: Dictionary) -> int:
	var dates: Array = world.schedule.keys()
	dates.sort()
	for day: int in dates:
		if day>=int(world.day) and not user_match(world,day).is_empty(): return day
	return 0

static func next_playoff_draw(world: Dictionary) -> int:
	if world.user_team.is_empty(): return 0
	var id := "playoff-seed-%d"%int(world.teams[world.user_team].tier)
	if world.results.has(id): return 0
	for day: int in world.schedule:
		if day<int(world.day): continue
		for event: Dictionary in world.schedule[day]:
			if event.id==id: return day
	return 0

const DAILY_RECOVERY := 5

static func readiness(world:Dictionary) -> int:
	return clampi(int(world.get("readiness",100)),0,100)

static func advance(world: Dictionary, until: int) -> int:
	var awarded := 0
	while int(world.day)<=until:
		var day: int = world.day
		if day>=date(int(world.year)+1,9): rollover(world)
		for event: Dictionary in games_on(world,day):
			if world.results.has(event.id): continue
			var rng := random_for(world.seed+world.year*8191+str(event.id).hash())
			if event.type in ["match","playoff"]: awarded+=match_result(world,event,rng)
			else: special(world,event,rng)
		world.readiness=mini(100,readiness(world)+DAILY_RECOVERY)
		world.day=day+Day
	return awarded

static func match_result(world: Dictionary, event: Dictionary, rng: RandomNumberGenerator, live: Dictionary = {}) -> int:
	if world.results.has(event.id): return 0
	var home: String = event.home
	var away: String = event.away
	var starters := [lineup(world,home),lineup(world,away)]
	var participants := [starters[0].duplicate(),starters[1].duplicate()]
	var ratings := [0.,0.]
	for side in 2:
		var team_id: String = [home,away][side]
		for id in starters[side]:
			var condition:=lerpf(.75,1.,readiness(world)*.01) if id=="user" else 1.
			ratings[side]+=selection(world.players[id])*condition/maxi(1,starters[side].size())
		var bench: Array = world.teams[team_id].roster.filter(func(id): return id not in starters[side])
		bench.sort_custom(func(a,b): return selection(world.players[a])>selection(world.players[b]))
		for id in bench:
			if id=="user": continue
			if live.is_empty() and participants[side].size()<starters[side].size()+3 or live.get("players",{}).has(id):
				participants[side].append(id)
		if team_id==world.user_team and "user" not in participants[side]: participants[side].append("user")
	var winner := str(live.get("winner",home if rng.randf()<clampf(.54+(ratings[0]-ratings[1])*.022,.13,.9) else away))
	var loser := away if winner==home else home
	var postseason: bool=event.type=="playoff"
	if not postseason:
		world.teams[winner].wins+=1
		world.teams[loser].losses+=1
	var winning_club: Dictionary=world.teams[winner]
	winning_club.fans=mini(int(winning_club.arena.capacity),int(winning_club.fans)+4)
	var required := sets_to_win(world.teams[home].tier)
	var runner_up := rng.randi_range(0,required-1)
	world.results[event.id]={"winner":winner,"home":home,"away":away,"played":not live.is_empty(),
		"sets":live.get("sets",Vector2i(required,runner_up) if winner==home else Vector2i(runner_up,required))}
	var earned := 0
	for side in 2:
		var team_id: String = [home,away][side]
		for id in participants[side]:
			var player: Dictionary = world.players[id]
			var started: bool = id in starters[side]
			var actual: Dictionary = live.get("players",{}).get(id,{})
			if id=="user" and not live.is_empty(): actual=live.get("stats",{})
			var stats := performance(player,started,rng) if live.is_empty() else actual.duplicate()
			if live.is_empty(): record_simulated_scouting(player,stats,random_for(world.seed+str(event.id).hash()+str(id).hash()))
			var grade := float(live.get("grade",teammate_grade(stats))) if id=="user" and not live.is_empty() else teammate_grade(stats)
			stats["wins"]=int(team_id==winner)
			stats["starts"]=int(started)
			stats["played" if not live.is_empty() and id=="user" else "simmed"]=1
			var previous_fame := int(player.fame)
			var vp := develop(world,id,stats,grade,rng,id=="user" and live.is_empty(),int(live.get("reward",0)) if id=="user" else 0)
			if id=="user":
				var scale_:=.5 if live.is_empty() else 1.
				var records:=performance_awards(player,stats,"Match",scale_)
				var set_no:=0
				for line:Dictionary in live.get("user_set_stats",[]):
					set_no+=1
					records.append_array(performance_awards(player,line,"Set",scale_,set_no))
				for record:Dictionary in records:
					record.day=world.day
					world.milestones.push_front(record)
					vp+=int(record.vp)
					player.vp+=int(record.vp)
			var contract: Dictionary = player.contract
			var sponsorship: Dictionary = world.brands.get(player.brand,{})
			var deposits: int = (TeamCounts[event.tier]-1)*2
			var gross: float = float(contract.annual)/deposits
			var pay := roundi(gross*(1.-float(contract.commission))+float(sponsorship.get("annual",0))/deposits)
			if postseason: pay=roundi(pay*(.5 if team_id==winner else .25))
			player.cash=int(player.get("cash",0))+pay
			if id==live.get("mvp_id",""):
				var mvp_bonus:=vp+pay
				player.vp+=mvp_bonus
				vp+=mvp_bonus
				world.results[event.id]["mvp_bonus"]=mvp_bonus
			if id=="user":
				var representation: Dictionary = world.agents.get(player.agent,{})
				var bonus := roundi(vp * .01 * int(representation.get("vp_bonus",0)))
				var fee := roundi((vp + bonus) * float(representation.commission)) if representation.has("vp_bonus") else 0
				player.fame += roundi((player.fame - previous_fame) * .01 * int(representation.get("fan_bonus",0)))
				vp += bonus - fee
				player.vp += bonus - fee
				earned+=vp+pay
				world.cash+=pay
				world.readiness=clampi(int(live.get("end_readiness",readiness(world)-12)),0,readiness(world))
				world.last_match={"agent_bonus":bonus,"agent_fee":fee,"opponent":world.teams[away if side==0 else home].name,"won":team_id==winner,
					"grade":roundi(grade*100.),"vp":vp,"pay":pay,"played":not live.is_empty(),"day":world.day}
	if postseason: advance_playoff(world,event)
	return earned

static func schedule_playoff(world: Dictionary, tier: int, batch: Array, round_: int, at: int) -> void:
	var stage: Array=[]
	for i in batch.size()/2:
		var event := {"id":"playoff-%d-%d-%d"%[tier,round_,i],"type":"playoff","tier":tier,"round":round_,"home":batch[i*2],"away":batch[i*2+1]}
		event["game_number"]=1
		event["series_id"]=event.id
		stage.append(event)
		add_event(world,at,event)
	world.playoffs[tier].stage=stage

static func advance_playoff(world: Dictionary, event: Dictionary) -> void:
	var bracket: Dictionary=world.playoffs[event.tier]
	var stage: Array=bracket.stage
	var result_game: Dictionary=world.results[event.id]
	bracket.matches.append(result_game)
	var series_id: String=event.get("series_id",event.id)
	for fixture: Dictionary in stage:
		if fixture.id!=series_id: continue
		var wins: Dictionary=fixture.get_or_add("wins",{})
		var winner: String=result_game.winner
		wins[winner]=int(wins.get(winner,0))+1
		if wins[winner]>=2 or not event.has("series_id"):
			fixture["series_winner"]=winner
		else:
			var number:=int(event.game_number)+1
			var next:=event.duplicate()
			next.id="%s-g%d"%[series_id,number]
			next.game_number=number
			next.home=event.away
			next.away=event.home
			add_event(world,int(world.day)+Day,next)
			return
		break
	var winners := []
	for fixture: Dictionary in stage:
		if not fixture.has("series_winner"):
			if fixture.has("series_id") or not world.results.has(fixture.id): return
			fixture["series_winner"]=world.results[fixture.id].winner
		winners.append(fixture.series_winner)
		if world.user_team in [fixture.home,fixture.away] and world.user_team!=fixture.series_winner:
			bracket["eliminated_by"]=fixture.series_winner
	if winners.size()>1:
		schedule_playoff(world,event.tier,winners,int(event.round)+1,int(world.day)+Day)
		return
	var eliminated: String=bracket.get("eliminated_by","")
	var champion: String=winners[0]
	var result := {"type":"playoffs","day":world.day,"title":LeagueNames[event.tier]+" Championship","winner":world.teams[champion].name,
		"champion":champion,"mvp":bracket.mvp,"bracket":bracket.matches,"eliminated_by":eliminated,"standings":bracket.standings}
	world.results["playoffs-%d"%event.tier]=result
	world.honors.push_front(result)

const MATCH_START_GRADE := .50
const GRADE_STEPS:=["F","D−","D","D+","C−","C","C+","B−","B","B+","A−","A","A+"]
const GRADE_CUTOFFS:=[0.,30.,35.,40.,45.,50.,55.,60.,65.,70.,75.,85.,95.,100.]

static func grade_rank(points:float) -> int:
	var rank:=0
	while rank+1<GRADE_STEPS.size() and points>=GRADE_CUTOFFS[rank+1]: rank+=1
	return rank

static func grade_letter(points:float) -> String:
	return GRADE_STEPS[grade_rank(points)]

const GRADE_WEIGHTS := {
	"kills":2., "blocks":2., "bounce":1., "kong_block":1., "aces":2., "digs":1., "perfect_pass":1., "assists":1.,
	"errors":-4.5, "missed_assignments":-3., "excess_calls":-1.5, "serves_in":.35, "attacks_in":.5,
	"pass_assists":1., "cover":.75, "fast_dig":.5, "set_block":.4, "set_win":1., "set_loss":.25,
	"forced_attack_error":1., "cover_attempt":.3, "in_system_pass":.75, "block_touch":.5,
	"slowdown":.5, "triple_close":1., "middle_help":.55, "tip_kill":.5, "roll_kill":.5, "second_kill":.5,
	"nearby_drops":-1.5, "beaten_block":-1.5, "aced_against":-3., "shank":-1.5
}

static func teammate_grade(stats: Dictionary) -> float:
	if stats.has("live_grade"): return float(stats.live_grade)
	var weight := -float(clampi(int(stats.get("wipe",0)),0,int(stats.get("kills",0))))
	for key in stats:
		if GRADE_WEIGHTS.has(key): weight+=float(GRADE_WEIGHTS[key])*float(stats[key])
	return clampf(MATCH_START_GRADE+.022*weight,.05,1.)

static func count_graded_event(stats:Dictionary,event:String,block_out_kill:=false) -> void:
	var weight:float=1. if event=="kills" and block_out_kill else GRADE_WEIGHTS.get(event,0.)
	if weight!=0.:
		stats.live_grade=clampf(teammate_grade(stats)+.022*weight,.05,1.)
	stats[event]=int(stats.get(event,0))+1

static func record_simulated_scouting(player:Dictionary,stats:Dictionary,rng:RandomNumberGenerator) -> void:
	var group:String=RoleGroups[player.role]
	if group not in ["Outside","Middle","Opposite"]: return
	var scout:=preload("res://scripts/match_scouting.gd")
	var sheet:Dictionary=player.get_or_add("simulated_scouting",{})
	var kills:=int(stats.kills)
	var attempts:=int(stats.get("attack_attempts",roundi(kills/lerpf(.32,.58,quality(player)*.01))+int(stats.errors)))
	for i in attempts:
		var route:=0 if group=="Middle" else (2 if group=="Opposite" else 1)
		if group=="Outside" and i<int(stats.pipe_kill): route=3
		var pin:=3.55 if route==1 else (-3.55 if route==2 else 0.)
		var lane:=1 if pin>=0 else -1
		var x:float
		if i<kills:
			x=lane*3.35 if i<int(stats.line) else (0. if i<int(stats.line)+int(stats.seam) else -lane*3.35)
		else: x=rng.randf_range(-3.8,3.8)
		var hit:=Vector3(x+rng.randf_range(-.35,.35),0.,scout.Court.NET_Z+rng.randf_range(2.,8.7))
		var key:=Vector3i(0,route,scout.landing_zone(hit))
		scout.add_result(sheet,key,hit,0 if i<kills else (3 if i<kills+int(stats.errors) else 4))

static func performance(player: Dictionary, started: bool, rng: RandomNumberGenerator) -> Dictionary:
	var skill := quality(player)/100.
	var volume := 1. if started else .40
	var group: String = RoleGroups[player.role]
	var kills := roundi(rng.randf_range(3.,18.)*skill*volume) if group not in ["Setter","Libero"] else 0
	var passes := roundi(rng.randf_range(4.,20.)*volume) if group in ["Outside","Libero"] else 0
	var touches := roundi(rng.randf_range(1.,9.)*skill*volume) if group!="Libero" else 0
	var blocks := roundi(touches*skill*rng.randf_range(.0,.46))
	var perfect := roundi(passes*skill*rng.randf_range(.25,.75))
	var line := roundi(kills*rng.randf_range(.15,.38))
	var seam := roundi(kills*rng.randf_range(.12,.28))
	var digs := roundi(rng.randf_range(2.,14. if group=="Libero" else 8.)*skill*volume)
	var aces := roundi(rng.randf_range(0.,3.4)*skill*volume) if group!="Libero" else 0
	var sets := roundi(rng.randf_range(21.,65.)*volume) if group=="Setter" else roundi(rng.randf_range(0.,4.)*volume)
	var serves := roundi(rng.randf_range(3.,14.)*volume) if group!="Libero" else 0
	var spin_aces := roundi(aces*rng.randf())
	var line_stats:Dictionary={"kills":kills,"line":line,"seam":seam,"cross":kills-line-seam,"bounce":roundi(kills*skill*.22),
		"wipe":roundi(kills*.14),"middle_kill":kills if group=="Middle" else 0,"pipe_kill":roundi(kills*.12) if group=="Outside" else 0,
		"blocks":blocks,"block_touch":touches,"slowdown":maxi(0,touches-blocks),"triple":int(blocks>=2 and rng.randf()<.20),
		"passes":passes,"perfect_pass":perfect,"perfect_hands":roundi(perfect*.23),"perfect_spin_receive":roundi(perfect*.17),
		"digs":digs,"perfect_dig":roundi(digs*skill*.45),"aces":aces,"spin_ace":spin_aces,"float_ace":aces-spin_aces,"serves_in":maxi(serves,aces),
		"perfect_spin":roundi(serves*skill*.25),
		"sets":sets,"assists":roundi(sets*skill*.64),"errors":roundi(rng.randf_range(0.,4.)*(1.15-skill)*volume)}

	line_stats.attack_attempts=roundi(kills/lerpf(.32,.58,skill))+int(line_stats.errors) if group in ["Outside","Middle","Opposite"] else 0
	return line_stats

static func develop(world: Dictionary, id: String, stats: Dictionary, grade: float, rng: RandomNumberGenerator, simulated := false, live_reward := 0) -> int:
	var player: Dictionary = world.players[id]
	player.games+=1
	player.form=lerpf(player.form,grade*100.,.24)
	player.fame+=roundi(maxf(0.,grade-.48)*13.)+int(stats.get("bounce",0))+int(stats.get("aces",0))
	stats["great_grade"]=int(grade>=.90)
	var milestone_vp := credit(world,id,stats,.50 if simulated else 1.)
	var base := live_reward if live_reward>0 else roundi(38.+grade*94.)
	var vp := roundi(base*(.50 if simulated else 1.))+milestone_vp
	player.vp+=vp
	if id!="user":
		var skills: Array = Ratings[RoleGroups[player.role]]+["Speed","Athleticism","Endurance","Volleyball IQ"]
		var trainable := skills.filter(func(key): return int(player.profile[key])<99)
		if player.vp>=100 and not trainable.is_empty():
			var key: String = trainable[rng.randi_range(0,trainable.size()-1)]
			player.profile[key]+=1
			player.vp-=100
	update_sponsor(world,player,rng)
	return vp

static func credit(world: Dictionary, id: String, stats: Dictionary, reward_scale := 1.) -> int:
	var player: Dictionary = world.players[id]
	var reward := 0
	for key in stats:
		if key=="live_grade": continue
		var value := int(stats[key])
		if value<=0: continue
		var before := int(player.career.get(key,0))
		player.career[key]=before+value
		player.season[key]=int(player.season.get(key,0))+value
		if not Accolades.has(key): continue
		for milestone in milestones_crossed(before,before+value):
			if milestone>before and milestone<=before+value:
				var vp := milestone_reward(milestone,reward_scale)
				reward+=vp
				if id=="user": world.milestones.push_front({"label":Accolades[key],"count":milestone,"vp":vp,"day":world.day})
	return reward

static func update_sponsor(world: Dictionary, player: Dictionary, rng: RandomNumberGenerator) -> void:
	if world.teams.get(player.get("team",""),{}).get("tier",-1)==HIGH_SCHOOL: return
	var deal: Dictionary=world.brands.get(player.brand,{})
	if not deal.is_empty() and player.games>=6 and float(player.form)<42.:
		player.brand=""
		return
	if player.games>=6 and float(player.form)<46.: return
	if not deal.is_empty() and player.fame<int(deal.minimum)+70: return
	if player.fame<30 or rng.randf()>.35: return
	var choices: Array = world.brands.keys().filter(func(id): return int(world.brands[id].minimum)<=int(player.fame) and int(world.brands[id].minimum)>int(deal.get("minimum",0)))
	if choices.is_empty(): return
	var id: String = choices[rng.randi_range(maxi(0,choices.size()-8),choices.size()-1)]
	player.brand=id
	if id not in player.gear: player.gear.append(id)

static func match_profile(world: Dictionary, id: String) -> Dictionary:
	var player: Dictionary = world.players[id]
	var values:Dictionary=player.profile.duplicate(true)
	if id!="user":
		# Older rosters store only explicitly assigned gear. Derive the rest per athlete.
		var rng:=random_for(hash(str(world.seed)+"/kit/"+id))
		var options:={"Underlayer":["None","None","T-shirt","Long compression shirt","Custom sleeves"],"Left shoulder":["Bare","Short sleeve","Long sleeve"],"Right shoulder":["Bare","Short sleeve","Long sleeve"],"Jersey fit":["Tucked","Untucked"],"Jersey length":["Standard","Standard","Short","Long"],"Finger tape":["Team","None","Left","Right","Both"],"Sock height":["Ankle","Below calf","Calf","Knee"],"Left ankle":["Team","None","Brace"],"Right ankle":["Team","None","Brace"],"Left knee":["Team","Pad","Tape"],"Right knee":["Team","Pad","Tape"]}
		for field in options:
			var choices:Array=options[field]
			var choice=choices[rng.randi_range(0,choices.size()-1)]
			if not values.has(field): values[field]=choice
	var profile := Profile.clean(values)
	if id=="user": profile["career_readiness"]=readiness(world)
	apply_match_brand(profile,world,player)
	return profile

static func apply_match_brand(profile:Dictionary,world:Dictionary,player:Dictionary) -> void:
	var brand:Dictionary=world.get("brands",{}).get(player.get("brand",""),{})
	if not brand.is_empty():
		profile.merge(brand.kit,true)
		profile.sponsor_mark=brand.mark
		profile.sponsor_color=brand.color

static func season_rank(player: Dictionary) -> float:
	var s: Dictionary = player.season
	var weighted := float(s.get("kills",0))*1.3+float(s.get("blocks",0))*1.6+float(s.get("aces",0))*1.5
	weighted+=float(s.get("assists",0))*.55+float(s.get("perfect_pass",0))*.90+float(s.get("digs",0))*.85
	return weighted+selection(player)

static func best_by_role(world: Dictionary, pool: Array, count: int) -> Array:
	var best := []
	var ranked := pool.duplicate()
	ranked.sort_custom(func(a,b): return season_rank(world.players[a])>season_rank(world.players[b]))
	for role in Roles:
		var candidates := ranked.filter(func(id): return world.players[id].role==role)
		best.append_array(candidates.slice(0,count))
	return best

static func strength(world: Dictionary, ids: Array) -> float:
	var total := 0.
	for id in ids: total+=selection(world.players[id])
	return total/maxi(1,ids.size())

static func duel(a: float, b: float, rng: RandomNumberGenerator) -> bool:
	return rng.randf()<clampf(.5+(a-b)*.023,.12,.88)

static func standing(world: Dictionary, tier: int) -> Array:
	var clubs: Array = world.teams.keys().filter(func(id): return int(world.teams[id].tier)==tier)
	clubs.sort_custom(func(a,b):
		var wins_a: int = world.teams[a].wins
		var wins_b: int = world.teams[b].wins
		return wins_a>wins_b if wins_a!=wins_b else str(a)<str(b))
	return clubs

static func award(world: Dictionary, id: String, stat: String) -> void:
	var vp := credit(world,id,{stat:1})
	world.players[id].vp+=vp
	world.players[id].fame+=12

static func special(world: Dictionary, event: Dictionary, rng: RandomNumberGenerator) -> void:
	var result := {"type":event.type,"day":world.day,"title":"","winner":""}
	match event.type:
		"all_star":
			var pool := []
			for team in standing(world,event.tier): pool.append_array(world.teams[team].roster)
			pool=pool.filter(func(id): return world.players[id].games>0)
			var selected := best_by_role(world,pool,2)
			var winners := {}
			for contest in Contests:
				var candidates: Array=selected.duplicate()
				var category_candidates: Array = pool.duplicate()
				var keys: Array = {"Bounce-off":["bounce","Arm swing"],"Target setting":["sets","Hand setting"],
					"Spin receive":["perfect_spin_receive","Forearm reception"],"Short court":["digs","Reflexes"]}[contest]
				category_candidates.sort_custom(func(a,b): return int(world.players[a].season.get(keys[0],0))>int(world.players[b].season.get(keys[0],0)))
				candidates.append_array(category_candidates.slice(0,3))
				var top_score := -1.
				for id in candidates:
					var player: Dictionary=world.players[id]
					var score := float(player.profile.get(keys[1],40))+minf(30.,float(player.season.get(keys[0],0))*.20)+rng.randf_range(-14.,14.)
					if score>top_score:
						top_score=score
						winners[contest]=id
			var first := []
			var second := []
			for n in selected.size():
				(first if n%2==0 else second).append(selected[n])
				award(world,selected[n],"all_star")
			result.merge({"title":LeagueNames[event.tier]+" All-Star Game","selected":selected,
				"winner":"Team A" if duel(strength(world,first),strength(world,second),rng) else "Team B","contests":winners},true)
		"playoff_seed":
			var clubs := standing(world,event.tier)
			var pool := []
			for club in clubs: pool.append_array(world.teams[club].roster)
			pool.sort_custom(func(a,b): return season_rank(world.players[a])>season_rank(world.players[b]))
			var mvp: String = pool[0]
			award(world,mvp,"mvp")
			var seeds := clubs.slice(0,PLAYOFF_SPOTS)
			seeds=[seeds[0],seeds[7],seeds[3],seeds[4],seeds[1],seeds[6],seeds[2],seeds[5]]
			world.playoffs[event.tier]={"stage":[],"matches":[],"mvp":mvp,"standings":clubs}
			schedule_playoff(world,event.tier,seeds,0,int(world.day)+Day)
			result.title=LeagueNames[event.tier]+" Playoff Draw"
			result.mvp=mvp
		"qualifiers":
			var national := {}
			var nations: Array = world.nations
			for country in nations:
				var pool: Array = world.players.keys().filter(func(id): return world.players[id].profile.get("country","")==country)
				national[country]=national_lineup(world,pool)
			var qualified := []
			var matches := []
			for group in 4:
				var teams := [nations[group],nations[group+4],nations[group+8],nations[group+12]]
				var points := {}
				for i in teams.size():
					for j in range(i+1,teams.size()):
						var a: String=teams[i]
						var b: String=teams[j]
						var winner := a if duel(strength(world,national[a]),strength(world,national[b]),rng) else b
						points[winner]=int(points.get(winner,0))+1
						matches.append({"home":a,"away":b,"winner":winner})
				teams.sort_custom(func(a,b):
					return points.get(a,0)>points.get(b,0) if points.get(a,0)!=points.get(b,0) else strength(world,national[a])>strength(world,national[b]))
				qualified.append_array(teams.slice(0,2))
			result.merge({"title":"World Championship Qualifiers","winner":"%d teams qualify"%qualified.size(),"national":national,"qualified":qualified,"matches":matches},true)
		"worlds":
			var qualifiers: Dictionary = world.results.get("qualifiers",{})
			if qualifiers.is_empty(): return
			var national: Dictionary = qualifiers.national
			var field: Array=qualifiers.qualified.duplicate()
			var matches := []
			while field.size()>1:
				var next := []
				for n in field.size()/2:
					var a: String=field[n]
					var b: String=field[field.size()-1-n]
					var winner := a if duel(strength(world,national[a]),strength(world,national[b]),rng) else b
					next.append(winner)
					matches.append({"home":a,"away":b,"winner":winner})
				field=next
			for id in national[field[0]]: award(world,id,"worlds")
			result.merge({"title":"World Championship","winner":field[0],"national":national,"matches":matches},true)
		"beach":
			var pool: Array = world.players.keys().filter(func(id): return int(world.players[id].games)>0)
			pool.sort_custom(func(a,b): return selection(world.players[a])>selection(world.players[b]))
			var pairs := []
			for i in 16:
				if 2*i+1>=pool.size(): break
				var offset: int = (int(event.round)*9+i*2)%pool.size()
				pairs.append([pool[offset],pool[(offset+1)%pool.size()]])
			if not world.user_team.is_empty() and not pairs.is_empty() and not pairs.any(func(pair): return "user" in pair):
				pairs[-1][0]="user"
			var matches := []
			while pairs.size()>1:
				var next := []
				for n in range(0,pairs.size()-1,2):
					var a: Array=pairs[n]
					var b: Array=pairs[n+1]
					var winner := a if duel(strength(world,a),strength(world,b),rng) else b
					matches.append({"home":a,"away":b,"winner":winner})
					next.append(winner)
				if pairs.size()%2==1: next.append(pairs.back())
				pairs=next
			if not pairs.is_empty():
				for id in pairs[0]: award(world,id,"beach_wins")
				result.winner="%s / %s"%[world.players[pairs[0][0]].profile.name,world.players[pairs[0][1]].profile.name]
			result.merge({"title":"Summer Beach Tour · Stop %d"%(int(event.round)+1),"matches":matches},true)
	world.results[event.id]=result
	world.honors.push_front(result)
	if world.honors.size()>48: world.honors.resize(48)

static func national_lineup(world: Dictionary, pool: Array) -> Array:
	var result := []
	for group in Ratings:
		var candidates := pool.filter(func(id): return RoleGroups[world.players[id].role]==group)
		candidates.sort_custom(func(a,b): return .75*selection(world.players[a])+.25*minf(100.,season_rank(world.players[a]))>.75*selection(world.players[b])+.25*minf(100.,season_rank(world.players[b])))
		result.append_array(candidates.slice(0,2 if group in ["Outside","Middle"] else 1))
	return result

static func rollover(world: Dictionary) -> void:
	var summary := {"year":world.year,"champions":[],"events":[],"retirements":[],"recruits":[],"selections":[]}
	for tier in LeagueNames.size():
		var result: Dictionary = world.results.get("playoffs-%d"%tier,{})
		if not result.is_empty(): summary.champions.append(result)
	for event: Dictionary in world.results.values():
		if event.has("type"): summary.events.append(event)
	world.history.push_front(summary)
	world.year+=1
	var rng := random_for(world.seed+world.year*613)
	var free_agents := {}
	var openings := {}
	for team_id in world.teams:
		var team: Dictionary=world.teams[team_id]
		team.wins=0
		team.losses=0
		for slot in team.roster.size():
			var id: String = team.roster[slot]
			var player: Dictionary = world.players[id]
			if id=="user": continue
			player.age+=1
			var school: bool=team.tier==HIGH_SCHOOL
			if (school and player.age>18) or player.age>=39 or (player.age>=34 and rng.randf()<.19):
				world.retired[id]={"name":player.profile.name,"career":player.career,"country":player.profile.country,"role":player.role,"year":world.year}
				if not school: summary.retirements.append({"name":player.profile.name,"club":team.name})
				team.roster[slot]=""
				world.players.erase(id)
				var size: int=team.roster.size()
				add_player(world,team_id,slot,rng,player.role)
				team.roster[slot]=team.roster.pop_at(size)
				summary.recruits.append({"name":world.players[team.roster[slot]].profile.name,"club":team.name})
			else:
				var rank := selection(player)
				player.season={}
				if school: continue
				player.contract.years-=1
				if player.contract.years<=0:
					free_agents.get_or_add(player.role,[]).append({"id":id,"rank":rank})
					openings.get_or_add(player.role,[]).append({"team":team_id,"slot":slot,"tier":team.tier})
	for role in openings:
		var vacancies: Array=openings[role]
		var available: Array=free_agents[role]
		vacancies.sort_custom(func(a,b): return a.tier>b.tier)
		available.sort_custom(func(a,b): return a.rank>b.rank)
		for i in vacancies.size():
			var vacancy: Dictionary=vacancies[i]
			var id: String=available[i].id
			var player: Dictionary=world.players[id]
			var club: Dictionary=world.teams[vacancy.team]
			summary.selections.append({"name":player.profile.name,"club":club.name})
			club.roster[vacancy.slot]=id
			player.team=vacancy.team
			player.profile.jersey_number=vacancy.slot+1
			player.contract=contract_for(world,player,club.tier,rng.randi_range(1,3))
	for team_id:String in world.teams:
		resolve_jersey_numbers(world,team_id)
		ensure_club_standout(world,team_id)
	var user: Dictionary=world.players.user
	user.age+=1
	user.season={}
	if world.teams.get(world.user_team,{}).get("tier",-1)==HIGH_SCHOOL:
		build_schedule(world)
		return
	if not user.contract.is_empty():
		user.contract.years-=1
		if int(user.contract.years)<=0: offer(world)
	elif world.offer.is_empty(): offer(world)
	build_schedule(world)
