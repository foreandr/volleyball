extends RefCounted

const Season=preload("res://scripts/career_season.gd")
const ALL="all-indoor"
static var fallback:Dictionary={}

# Build a disposable catalogue. Nothing here is written to a career or the editor.
static func populate(db,world:Dictionary):
	if world.get("teams",{}).is_empty():
		if fallback.is_empty():
			fallback=Season.create(2026,{"position":"Setter","name":"Guest"},Season.OPENING_YEAR)
			Season.create_school_clubs(fallback)
		world=fallback
	var all=[]
	var groups={}
	for tier in [2,1,0,3]:
		var ids=[]
		for key in world.teams:
			var source:Dictionary=world.teams[key]
			if source.tier!=tier:continue
			var lineup=Season.lineup(world,key)
			if lineup.size()!=7:continue
			for id in source.roster:
				if id not in lineup:lineup.append(id)
			var club=source.duplicate(false)
			club.roster=[]
			club.format=0
			for id in lineup:
				var member:Dictionary=world.players[id]
				var uid="season/"+id
				var profile=member.profile.duplicate(false)
				profile.position=member.role
				db.athletes[uid]={"profile":profile,"contract":{"annual":member.get("contract",{}).get("annual",0)}}
				club.roster.append(uid)
			var code="season/"+key
			db.teams[code]=club
			ids.append(code)
		if ids.size()>=2:
			groups["tier-"+str(tier)]={"format":0,"name":Season.LeagueNames[tier],"teams":ids}
			all.append_array(ids)
	for league in db.leagues.values():
		if league.format==0:all.append_array(league.teams)
	var leagues={ALL:{"name":"All clubs","format":0,"teams":all}}
	leagues.merge(groups)
	leagues.merge(db.leagues)
	db.leagues=leagues
