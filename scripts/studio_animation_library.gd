extends RefCounted

const Catalog = preload("res://scripts/volleyball_animations.gd")
const COURT_CLIPS := {
	"full_serve":{"name":"Baseline serve","category":"Serving","type":"Spin"},
	"full_attack":{"name":"Set and spike","category":"Attacking","type":"Line Hit"},
	"full_set":{"name":"Pass and set","category":"Setting","type":"Hand setting"},
	"full_receive":{"name":"Serve receive","category":"Forearm reception","type":"Forearm"},
}

const CLIPS := ["serve","left","middle","right"]
const TITLES := ["Serve","Left-side attack","Middle attack","Right-side attack"]

static func court_clip_entry(id:String) -> Dictionary:
	var data:Dictionary=COURT_CLIPS[id].duplicate()
	data.id=id
	data.path="res://assets/swing_studio/"+id+".res"
	return data

static func clip_entry(index:int) -> Dictionary:
	return {"id":"studio_"+CLIPS[index],"name":TITLES[index],"category":"Serving" if CLIPS[index]=="serve" else "Attacking","type":"Spin" if CLIPS[index]=="serve" else "Line Hit"}

static func clip_source(index:int) -> Animation:
	return load("res://assets/swing_studio/"+CLIPS[index]+".res") as Animation

static func entries() -> Dictionary:
	var catalog:Dictionary={}
	for title in ["Serving","Attacking","Setting","Forearm reception","Blocking","Chasing"]:catalog[title]=[]
	catalog.Serving.append(court_clip_entry("full_serve"))
	catalog.Serving.append({"id":"closed_hand_serve","name":"Closed-hand serve","source":"studio_serve","category":"Serving","type":"Spin","path":"res://assets/swing_studio/closed_hand_serve.res"})
	catalog.Attacking.append(court_clip_entry("full_attack"))
	for key in ["front_set","back_set"]:
		catalog.Setting.append({"id":key,"name":key.capitalize(),"category":"Setting","type":"Hand setting",
			"path":"res://assets/swing_studio/"+key+".res"})
	var original_serve:=clip_entry(0)
	original_serve.name="Original serve draft"
	catalog.Serving.append(original_serve)
	var original_attack:=clip_entry(1)
	original_attack.name="Original attack draft"
	catalog.Attacking.append(original_attack)
	catalog.Setting.push_front(court_clip_entry("full_set"))
	catalog["Forearm reception"].append(court_clip_entry("full_receive"))
	var seen:Dictionary={}
	for item:Dictionary in Catalog.entries("Forearm reception","Forearm")+Catalog.ENTRIES+Catalog.custom_entries():
		if seen.has(item.id):continue
		seen[item.id]=true
		var group:=Catalog.category_name(item.category)
		if not catalog.has(group):catalog[group]=[]
		catalog[group].append(item)
	return catalog

static func labels(catalog:Dictionary) -> Dictionary:
	var motion_labels:Dictionary={}
	var nouns:={"Serving":"Serve","Attacking":"Attack","Setting":"Set","Forearm reception":"Defense","Blocking":"Block","Chasing":"Chase"}
	for group:String in catalog:
		var number:=0
		for item:Dictionary in catalog[group]:
			number+=1
			var title:="%s %d" % [nouns.get(group,group),number]
			if not COURT_CLIPS.has(item.id):
				title+=" · "+str(item.name)
			motion_labels[item.id]=title
	return motion_labels
