extends RefCounted

const Profile = preload("res://scripts/player_profile.gd")
const SAVE_PATH := "user://volleyball_world.cfg"
const FORMATS := ["6v6 Indoor","2v2 Beach","3v3 Beach","4v4 Beach"]
const SIZES := [6,2,3,4]
const ROLES := ["Setter","P1","M1","Opposite","P2","M2","Libero"]
const STAFF := ["Owner","General manager","Head coach","Assistant coach","Trainer","Medical lead"]
const CLUBS := ["Alder Falcons","Harbour Foundry","Lantern Breakers"]
const KITS := [Color("b43b43"),Color("1f76a2"),Color("4f7857")]
const AGENTS := {
	"meridian":{"name":"Meridian Athlete Group","commission":.06,"negotiation":57},
	"cornerstone":{"name":"Cornerstone Sport","commission":.09,"negotiation":75},
	"northline":{"name":"Northline Representation","commission":.12,"negotiation":92},
}
const BRANDS := {
	"stridewell":{"name":"Stridewell","gear":"Court shorts","annual":2800,"kit":{"Shorts design":"Side panels"}},
	"tidecut":{"name":"Tidecut Athletics","gear":"Sand jersey","annual":4200,"kit":{"Jersey length":"Short","Left shoulder":"Bare","Right shoulder":"Bare"}},
	"brightside":{"name":"Brightside Sport","gear":"Performance shoes","annual":6200,"kit":{"Shoe cut":"Low","Shoe design":"Wave","Shoe color":"Teal"}},
}

var leagues: Dictionary = {}
var teams: Dictionary = {}
var athletes: Dictionary = {}
var companies: Dictionary = BRANDS.duplicate(true)
var path: String

func _init(save_path := SAVE_PATH) -> void:
	path = save_path
	var config := ConfigFile.new()
	if config.load(path)==OK:
		leagues=config.get_value("world","leagues",{})
		teams=config.get_value("world","teams",{})
		athletes=config.get_value("world","athletes",{})
		companies.merge(config.get_value("world","companies",{}),true)
	if leagues.is_empty():
		seed_world()
		save()
	else:
		var changed:=false
		for id in teams:
			if teams[id].format==0 and teams[id].roster.size()==7:
				add_roster_player(id,7,0)
				changed=true
		if changed: save()

func save() -> Error:
	var config := ConfigFile.new()
	config.set_value("world","leagues",leagues)
	config.set_value("world","teams",teams)
	config.set_value("world","athletes",athletes)
	config.set_value("world","companies",companies)
	return config.save(path)

func seed_world() -> void:
	for format in FORMATS.size():
		var id := "league-%d"%format
		leagues[id]={"name":["Great Lakes Indoor League","Dune Doubles League","Breakwater Triples League","Sandbank Fours League"][format],"format":format,"teams":[]}
		for club in CLUBS.size():
			create_team(id,CLUBS[club],club)

func next_id(records:Dictionary, prefix:String) -> String:
	var index:=records.size()
	while records.has("%s-%d"%[prefix,index]): index+=1
	return "%s-%d"%[prefix,index]

func create_league(name:String,format:int) -> String:
	if name.strip_edges().is_empty() or format<0 or format>=FORMATS.size(): return ""
	var id:=next_id(leagues,"league")
	leagues[id]={"name":name.strip_edges().left(36),"format":format,"teams":[]}
	return id

func create_company(name:String) -> String:
	var title:=name.strip_edges().left(36)
	if title.is_empty(): return ""
	var id:=next_id(companies,"company")
	companies[id]={"name":title,"annual":2500,"gear":"No gear","kit":{}}
	return id

func create_team(league_id:String,name:String,seed_index:=-1) -> String:
	if not leagues.has(league_id) or name.strip_edges().is_empty(): return ""
	var id:=next_id(teams,"club")
	var format:int=leagues[league_id].format
	var variant:=seed_index if seed_index>=0 else teams.size()%3
	var title:=name.strip_edges().left(32)
	var capacity:int= [960,1680,2400][variant] if format==0 else [240,480,720][variant]
	var staff:={}
	for i in STAFF.size():
		staff[STAFF[i]]={"name":Profile.generate().name,"annual_pay":18000+7000*(STAFF.size()-i),"term_years":2,"skill":60+4*variant+3*(i%3)}
	var team:={
		"name":title,"league":league_id,"format":format,"kit":KITS[variant],"training_grade":68+variant*11,
		"fans":roundi(capacity*.72),"market_value":capacity*1800,"payroll_budget":76000+SIZES[format]*30000+variant*24000,
		"arena":{"name":title+(" Hall" if format==0 else " Sandcourt"),"capacity":capacity,"venue":0 if format==0 else 3},
		"training_gym":title+" Training Centre","staff":staff,"roster":[],"rotation_calls":[[1,0,2,4,1,3],[2,4,1,0,3,2],[0,2,4,3,0,1]][variant]
	}
	teams[id]=team
	leagues[league_id].teams.append(id)
	for slot in SIZES[format]+(2 if format==0 else 0):
		add_roster_player(id,slot,variant)
	return id

func add_roster_player(id:String,slot:int,variant:int) -> void:
	var team:Dictionary=teams[id]
	var format:int=team.format
	var profile:=Profile.generate()
	profile.age=19+(slot+variant)%9
	profile.jersey_number=slot+1
	profile.position=(ROLES[slot] if slot<ROLES.size() else "P1") if format==0 else ["P1","Opposite","Setter","P2"][slot]
	profile.height_cm=183.+variant*3.+slot*2.
	if format==0 and profile.position in ["M1","M2"]: profile.height_cm+=8.
	var player_id:=next_id(athletes,"athlete")
	profile.scouting_id="league:"+player_id
	athletes[player_id]={"profile":Profile.clean(profile),"team":id,"agent":AGENTS.keys()[slot%AGENTS.size()],"sponsor":"","contract":{"annual":11000+variant*1200+slot*550,"years":2}}
	team.roster.append(player_id)

func profiles(team_id:String) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for id in teams[team_id].roster: result.append(athletes[id].profile.duplicate(true))
	return result

func payroll(team_id:String) -> int:
	var total:=0
	for id in teams[team_id].roster: total+=int(athletes[id].contract.annual)
	return total

func quote_salary(profile:Dictionary,agent_id:String) -> int:
	var rating := (float(profile.get("Volleyball IQ",80))+float(profile.get("Arm swing",65))+float(profile.get("Forearm reception",65)))/3.
	return roundi(9500.+rating*145.+float(AGENTS.get(agent_id,{}).get("negotiation",40))*90.)

func sign_created_player(team_id:String,profile:Dictionary,agent_id:String,sponsor_id:String) -> String:
	if not teams.has(team_id) or not AGENTS.has(agent_id): return "Select a club and agent."
	if not sponsor_id.is_empty() and not companies.has(sponsor_id): return "Select a listed sponsor."
	var player_id:="created-player"
	if athletes.has(player_id) and athletes[player_id].team==team_id: return "Already on this roster."
	var salary:=quote_salary(profile,agent_id)
	if payroll(team_id)+salary>int(teams[team_id].payroll_budget): return "Offer exceeds the club payroll budget."
	if athletes.has(player_id):
		var previous:String=athletes[player_id].team
		if teams.has(previous):
			var old:Dictionary=teams[previous]
			var index:int=old.roster.find(player_id)
			var first_reserve:int=SIZES[old.format]+int(old.format==0)
			if index>=0 and index<first_reserve:
				var replacement:=first_reserve
				for slot in range(first_reserve,old.roster.size()):
					var reserve:Dictionary=athletes[old.roster[slot]].profile
					if reserve.position==athletes[player_id].profile.position:
						replacement=slot
						break
				if replacement<old.roster.size(): old.roster[index]=old.roster.pop_at(replacement)
			else: old.roster.erase(player_id)
	profile=Profile.clean(profile)
	profile.scouting_id=CareerSession.scouting_identity(profile)
	if profile.position=="Unassigned": profile.position="P1"
	if not sponsor_id.is_empty():
		for slot in companies[sponsor_id].kit: profile[slot]=companies[sponsor_id].kit[slot]
	athletes[player_id]={"profile":profile,"team":team_id,"agent":agent_id,"sponsor":sponsor_id,"contract":{"annual":salary,"years":2}}
	teams[team_id].roster.append(player_id)
	return ""

func sell_match_merch(club_id:String,attendance:int,excitement:int) -> int:
	if not teams.has(club_id): return 0
	var club:Dictionary=teams[club_id]
	var fans_in_seats:=clampi(attendance,0,int(club.arena.capacity))
	var conversion:=.05+.012*clampi(excitement,0,15)
	var sold:=roundi(fans_in_seats*conversion)
	club["merch_units"]=int(club.get("merch_units",0))+sold
	club["merch_revenue"]=int(club.get("merch_revenue",0))+sold*28
	return sold
