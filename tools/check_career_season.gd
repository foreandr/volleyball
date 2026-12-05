extends SceneTree

const Season := preload("res://scripts/career_season.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var profile := {"name":"QA Hitter","jersey_number":1,"position":"P1","country":"CA","age":17,"Arm swing":46,"Spike placement":49,"Forearm reception":45}
	var world := Season.create(41238,profile,2027)
	assert(world.teams.size()==66 and world.players.size()==793)
	for club:Dictionary in world.teams.values():
		assert(club.standout in club.roster)
		var star:Dictionary=world.players[club.standout]
		assert(Season.quality(star)>=[80.,87.,94.][club.tier])
	assert(world.agents.size()==72 and world.brands.size()==60)
	for tier in Season.HIGH_SCHOOL:
		var schedule_count := 0
		for day: int in world.schedule:
			for game: Dictionary in world.schedule[day]:
				if game.type!="match" or game.tier!=tier: continue
				var end_month: int=9+Season.Months[tier]
				assert(day>=Season.date(2027,9) and day<Season.date(2027+(end_month-1)/12,posmod(end_month-1,12)+1))
				schedule_count+=1
		assert(schedule_count==Season.TeamCounts[tier]*(Season.TeamCounts[tier]-1))
	assert(Season.sign(world))
	var numbers:={}
	for id:String in world.teams[world.user_team].roster:
		var number:int=world.players[id].profile.jersey_number
		assert(not numbers.has(number))
		numbers[number]=true
	assert(world.players.user.profile.jersey_number==1)
	var first := Season.next_match_day(world)
	var game := Season.user_match(world,first)
	assert(not game.is_empty())
	var replay := world.duplicate(true)
	var first_vp := Season.advance(world,first)
	assert(first_vp>0 and first_vp==Season.advance(replay,first))
	assert(world.results==replay.results and world.cash==replay.cash and world.cash>0)
	assert(Season.advance(world,first)==0)
	assert(world.players.user.career.simmed==1)
	var day := Season.next_match_day(world)
	var live := Season.user_match(world,day)
	Season.advance(world,day-Season.Day)
	var actual := {"kills":10,"line":4,"cross":4,"seam":2,"digs":4,"assists":3}
	assert(Season.teammate_grade(actual)>Season.teammate_grade({"errors":5,"excess_calls":2}))
	var mvp_world:=world.duplicate(true)
	var played := Season.match_result(world,live,Season.random_for(77),{"winner":world.user_team,"sets":Vector2i(2,1),"stats":actual,"grade":.90,"reward":120})
	var doubled:=Season.match_result(mvp_world,live,Season.random_for(77),{"winner":world.user_team,"sets":Vector2i(2,1),"stats":actual,"grade":.90,"reward":120,"mvp_id":"user"})
	assert(doubled==2*played and mvp_world.results[live.id].mvp_bonus==played)
	assert(Season.match_result(mvp_world,live,Season.random_for(77))==0)
	print("PASS MVP payout ",played," -> ",doubled," and duplicate settlement rejected")
	assert(played>first_vp and world.players.user.career.played==1)
	assert(world.players.user.career.kills>=10)
	assert(Season.match_result(world,live,Season.random_for(77))==0)
	world.teams[world.user_team].wins=80
	var draw := Season.next_playoff_draw(world)
	Season.advance(world,draw)
	var quarterfinal := Season.user_match(world,world.day)
	assert(quarterfinal.type=="playoff")
	assert(Season.match_result(world,quarterfinal,Season.random_for(77),{"winner":world.user_team,"sets":Vector2i(2,1),"stats":actual,"grade":.90})>0)
	Season.advance(world,world.day)
	assert(Season.next_match_day(world)==world.day)
	var return_leg := Season.user_match(world,world.day)
	assert(return_leg.home==quarterfinal.away and return_leg.away==quarterfinal.home and return_leg.game_number==2)
	Season.advance(world,Season.date(2031,5,24))
	assert(world.year==2030 and world.players.user.age==20)
	assert(world.retired.size()>0 and world.players.size()==792)
	assert(world.results["qualifiers"].qualified.size()==8 and world.results["worlds"].matches.size()==7)
	for id in world.teams:
		assert(world.teams[id].roster.size()==Season.ROSTER_SIZE)
		assert(Season.lineup(world,id).size()==Season.Roles.size())
		for member in world.teams[id].roster:
			assert(world.players[member].team==id)
	for tier in Season.HIGH_SCHOOL:
		var event: Dictionary=world.results["all-star-%d"%tier]
		assert(event.selected.size()==14 and event.contests.size()==4)
		var games: Array=world.results["playoffs-%d"%tier].bracket
		assert(games.size()>=14 and games.size()<=21)
	for roster in world.results.qualifiers.national.values():
		assert(roster.size()==7)
	var config := ConfigFile.new()
	config.set_value("tests","world",world)
	var reopened := ConfigFile.new()
	assert(reopened.parse(config.encode_to_text())==OK)
	var restored: Dictionary=reopened.get_value("tests","world")
	assert(restored.day==world.day and restored.results==world.results and restored.players.size()==world.players.size())
	assert(restored.players.user.career==world.players.user.career and restored.cash==world.cash)
	print("PASS 66 clubs with 12 players each, 72 agents, 60 brands, three schedule lengths")
	print("PASS playable-result credit, half-VP simulation, payout, deterministic replay, and duplicate protection")
	print("PASS four seasons, retirements, all-star contests, playoffs, qualifiers, world finals and save round-trip")
	quit()
