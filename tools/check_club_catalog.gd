extends SceneTree

const Crest=preload("res://scripts/club_emblem.gd")
const Names=preload("res://scripts/athlete_names.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var session=root.get_node("CareerSession")
	for role in ["Setter","Libero","M1","M2","P1","P2","Opposite"]:
		var drills:=[]
		for i in 4:
			drills.append(session.training_drill({"players":{"user":{"role":role}},"sessions_completed":i}))
		print(role,drills)
		assert(drills.count(drills[0])==3)
	for n in [Names.Given,Names.Family]:
		var pool:={}
		for entry in n: pool[entry.to_lower()]=1
		print("Names ",pool.size())
		assert(pool.size()==10000)
	var sheet:=Image.create(720,576,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("192530"))
	var seen:={}
	var mascots:={}
	var codes:=[]
	for tier in 3:
		for i in [18,22,26][tier]: codes.append("C"+str(tier)+str(i))
	for i in 8: codes.append("HS"+str(i+1))
	for i in codes.size():
		var id:=Crest.variant(codes[i])
		assert(not seen.has(id%128))
		seen[id%128]=true
		var badge:=Image.new()
		var mascot:=preload("res://scripts/club_mascots.gd").path(codes[i])
		assert(not mascot.is_empty() and not mascots.has(mascot))
		mascots[mascot]=true
		var error:=badge.load_svg_from_string(Crest.artwork(id,Color("2483af"),codes[i]))
		assert(error==OK)
		sheet.blit_rect(badge,Rect2i(0,0,64,64),Vector2i(i%10*72+4,i/10*72+4))
	sheet.save_png("res://work/club_sheet.png")
	seen.clear()
	for i in Crest.COUNT:
		var badge:=Image.new()
		assert(badge.load_svg_from_string(Crest.artwork(i,Color("2483af")))==OK)
		seen[hash(badge.get_data())]=true
	print("Unique badge rasters ",seen.size())
	quit(0 if seen.size()>=10000 else 1)
