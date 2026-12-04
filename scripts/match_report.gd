extends RefCounted

const Season := preload("res://scripts/career_season.gd")

var players: Dictionary = {}
var sets: Array[Dictionary] = []
var current := new_set()
var highlights: Array[Dictionary] = []
var candidates: Dictionary = {}
var winner := -1

func new_set() -> Dictionary:
	return {"score":Vector2i.ZERO,"timeouts":Vector2i.ZERO,"stats":{},"landings":{}}

func register(id: String, athlete: String, number: int, side: int) -> void:
	if not players.has(id):
		players[id]={"name":athlete,"number":number,"side":side,"stats":{},"landings":[]}
	current.stats.get_or_add(id,{})

func count(id: String, event: String, block_out_kill:=false) -> void:
	for stats: Dictionary in [players[id].stats,current.stats[id]]:
		Season.count_graded_event(stats,event,block_out_kill)

func landing(id: String, point: Vector2, kind: String) -> void:
	var mark := {"point":point,"kind":kind}
	players[id].landings.append(mark)
	current.landings.get_or_add(id,[]).append(mark)

func timeout(side: int) -> void:
	var totals: Vector2i=current.timeouts
	totals[side]+=1
	current.timeouts=totals

func finish_set(score: Array) -> void:
	current.score=Vector2i(score[0],score[1])
	sets.append(current)
	current=new_set()

func mvp() -> String:
	var best := ""
	var best_score := -INF
	for id in players:
		var player: Dictionary=players[id]
		var stats: Dictionary=player.stats
		var impact := float(stats.get("kills",0))+1.25*float(stats.get("blocks",0))+1.25*float(stats.get("aces",0))
		impact+=.50*float(stats.get("assists",0))+.55*float(stats.get("digs",0))+.30*float(stats.get("perfect_pass",0))
		impact-=.55*float(stats.get("errors",0))
		var rank := impact+(.15 if player.side==winner else 0.)
		if rank>best_score:
			best_score=rank
			best=id
	return best if best_score>0.15 else ""

func offer_highlight(category: String, title: String, athlete: String, time: float, point: int, quality: float) -> void:
	if quality<=float(candidates.get(category,{}).get("quality",-INF)): return
	candidates[category]={"category":category,"title":title,"athlete":athlete,"time":time,"point":point,
		"set":sets.size()+1,"quality":quality}

func collect_highlights(samples: Array[Dictionary]) -> void:
	for entry: Dictionary in candidates.values():
		var matching := highlights.filter(func(saved): return saved.category==entry.category)
		matching.sort_custom(func(a,b): return a.quality<b.quality)
		if matching.size()>=3 and entry.quality<=matching[0].quality: continue
		var clip: Array[Dictionary]=[]
		for sample in samples:
			if sample.time<entry.time-3.2 or sample.time>entry.time+1.8: continue
			if clip.is_empty() or sample.time-clip.back().time>=.029: clip.append(sample)
		if clip.size()<2: continue
		if matching.size()>=3: highlights.erase(matching[0])
		entry.frames=clip
		highlights.append(entry)
	candidates.clear()

func timeouts() -> Vector2i:
	var total := Vector2i.ZERO
	for set_: Dictionary in sets: total+=set_.timeouts
	return total

func save_data() -> Dictionary:
	var metadata: Array[Dictionary]=[]
	for highlight in highlights:
		var clip := highlight.duplicate()
		clip.erase("frames")
		metadata.append(clip)
	return {"players":players,"sets":sets,"winner":winner,"mvp":mvp(),"highlights":metadata}.duplicate(true)
