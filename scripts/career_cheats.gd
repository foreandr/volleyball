extends RefCounted

const Profile=preload("res://scripts/player_profile.gd")
const OPTIONS={"arcade":"Arcade Mode","stats":"Max player stats","perks":"All player perks","team":"Max teammates and perks"}
const LOCK="Win the Premier League championship to unlock cheats."

static func unlocked(world:Dictionary) -> bool:
	if world.get("premier_champion",false): return true
	var club:String=world.get("user_team","")
	return not club.is_empty() and world.get("results",{}).get("playoffs-2",{}).get("champion","")==club

static func boost(source:Dictionary,stats:bool,perks:bool) -> Dictionary:
	var p:=Profile.clean(source)
	for skill in Profile.RATINGS+["vertical_in"]:
		if stats:
			p.prestige[skill]=Profile.Perks.MAX_PRESTIGE
			p[skill]=Profile.MAX_VERTICAL if skill=="vertical_in" else 100+2*Profile.Perks.MAX_PRESTIGE
		if perks:
			var slots:=[]
			for perk in Profile.Perks.choices(skill):
				if perk.get("disabled",false): continue
				p.owned_perks[perk.id]=perk.max
				slots.append(perk.id)
			p.perk_slots[skill]=slots
			p.prestige[skill]=maxi(p.prestige[skill],slots.size()-1)
	var result:=source.duplicate(true)
	result.merge(p,true)
	return result

static func apply_match(world:Dictionary,club:String,max_lobby_stats:=false) -> void:
	var options:Dictionary=world.get("cheats",{}) if unlocked(world) else {}
	if options.is_empty() and not max_lobby_stats: return
	for id in world.teams[club].roster:
		var player:Dictionary=world.players[id]
		var arcade:bool=options.get("arcade",false)
		var home_club:bool=club==world.user_team
		var stats:bool=max_lobby_stats or arcade or (home_club and options.get("stats" if id=="user" else "team",false))
		var perks:bool=arcade or (home_club and options.get("perks" if id=="user" else "team",false))
		if not stats and not perks: continue
		world.players[id]=player.duplicate()
		world.players[id].profile=boost(player.profile,stats,perks)
