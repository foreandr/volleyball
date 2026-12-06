extends RefCounted

const MAX_PRESTIGE := 10
const TIERS := ["Bronze","Silver","Gold","Platinum","Diamond"]
const TIER_COST := [1900,2700,3700,5000,6600]
const TRAINING := {
	"Speed":["Quickstep","move"],"Strength":["Heavy Lifter","growth"],"Athleticism":["Spring Loaded","attacking"],
	"Reflexes":["First Read","controls"],"Stamina":["Second Wind","growth"],"Endurance":["Long Haul","growth"],
	"Confidence":["Unshaken","check"],"Charisma":["Floor General","team"],"Volleyball IQ":["Film Study","replay"],
	"vertical_in":["Air Time","attacking"],"Attack jump":["Elevator","attacking"],"Block jump":["Top Shelf","blocking"],
	"Serve jump":["High Release","serving"],"Blocking":["Closed Door","blocking"],"Arm swing":["Heavy Hand","attacking"],
	"Spike placement":["Paint the Line","edit"],"Forearm reception":["Quiet Platform","passing"],
	"Hand reception":["Soft Catch","passing"],"Forearm defense":["Low Anchor","digging"],"Hand defense":["High Shield","blocking"],
	"Forearm setting":["Clean Platform","setting"],"Hand setting":["On a String","setting"],
	"Underhand serve":["Sneak Attack","serving"],"Standing float":["Dead Calm","serving"],"Jump float":["Cold Air","serving"],
	"Spin serve":["Heavy Top","serving"],"Hybrid spin to float":["Changeup","serving"],
	"Hybrid float to spin":["Late Break","serving"],"Sky ball":["Touch the Sky","serving"],
}
const SPECIAL := {
	"Spin serve":["Cyclone Toss","Double your spin-serve toss height for heavier topspin and sharper left or right break.","serving"],
	"Charisma":["Feed Me","Eligible calls for the ball are accepted by your CPU setter.","call_ball"],
	"Athleticism":["Body Save","Play a legal chest dig off a ball that physically reaches your chest.","body_save"],
	"Confidence":["Answer Back","Gain 4% swing pace per consecutive lost point, up to three.","answer_back"],
	"Endurance":["Inspirational","Teammates within 3 m recover stamina 15% faster.","team"],
	"Reflexes":["Split Second","A fast incoming attack briefly plays 18% slower within 2 m.","split_second"],
	"Volleyball IQ":["Court Vision","Reduces your CPU-controlled tactical misreads by half.","court"],
	"Hand setting":["One-Hand Rescue","A legal single hand can reach a second ball your two-hand target misses.","setting"],
	"Forearm setting":["Quick Platform","Unlocks an in-system forearm set to the front-row middle.","passing"],
	"Spike placement":["Snap Aim","Steer spike aim 35% faster.","move"],
	"Blocking":["Swing Block","Unlocks the swing-block animation.","blocking"],
}
const FLAT_NAMES := {
	"Speed":"Fast Feet","Strength":"Iron Grip","Athleticism":"All-Field Athlete","Reflexes":"Quick Eyes",
	"Stamina":"Extra Gear","Endurance":"Marathon Legs","Confidence":"Steady Nerve","Charisma":"Captain's Voice",
	"Volleyball IQ":"Study Hall","vertical_in":"Liftoff","Attack jump":"Big Step","Block jump":"Above the Tape",
	"Serve jump":"Skyline","Blocking":"Seal the Seam","Arm swing":"Fast Arm","Spike placement":"Fine Margin",
	"Forearm reception":"First Ball","Hand reception":"Quiet Hands","Forearm defense":"Floor Generalist",
	"Hand defense":"Safe Hands","Forearm setting":"High Outlet","Hand setting":"Clean Release",
	"Underhand serve":"Low Windup","Standing float":"Still Water","Jump float":"No Spin","Spin serve":"Dip Serve",
	"Hybrid spin to float":"Hold the Spin","Hybrid float to spin":"Late Turn","Sky ball":"Cloud Cover",
}

const BADGE_GLYPHS := {
 "Speed": "m4 12 6-7-2 6h8l-7 8 2-7z",
 "Strength": "M4 8v8m3-10v12m10-12v12m3-10v8M7 12h10",
 "Athleticism": "m4 17 5-6 4 2 6-8m-5 0h5v5",
 "Reflexes": "m5 16 5-7 3 5 6-9",
 "Stamina": "M4 12h4l2-5 3 10 2-5h5",
 "Endurance": "M12 5c-8 0-8 13 0 13s8-13 0-13zm0 4v4l3 1",
 "Confidence": "m5 13 4 4L19 7",
 "Charisma": "M5 6h14v9h-7l-5 4v-4H5z",
 "Volleyball IQ": "M6 17V8l4-3h5l4 5-3 3v4h-5m-1-8h4",
 "vertical_in": "M6 19h12m-6-3V5m-5 5 5-5 5 5",
 "Attack jump": "m5 18 7-13 6 7m-9 2 3-9",
 "Block jump": "M6 17V7m4 6V5m4 8V5m4 12V7",
 "Serve jump": "m5 17 8-7m-4 1 4-1-1 4 M15 5a2 2 0 1 0 .1 0",
 "Blocking": "M5 17h14m-12-3V8m4 6V5m4 9V6m3 8v-4",
 "Arm swing": "M5 6q13-3 14 11m-5-3 5 3-1-6",
 "Spike placement": "M5 6l10 9m-6 3h9v-9m-5 9v-4h5",
 "Forearm reception": "M4 17l12-7m-9 9 12-7m-5-6 2 2",
 "Hand reception": "m5 13 4 5 3-3 3 3 4-5m-7-8v6m-3-3 3 3 3-3",
 "Forearm defense": "m4 17 12-6 3 2-13 6zm3-9 2 2",
 "Hand defense": "M6 15 5 9l4 2 1-6 3 5 3-4 1 7-4 5z",
 "Forearm setting": "m4 16 10-5 5 1-12 6zm8-9 2-3 3 2",
 "Hand setting": "m4 14 4 4 1-6-3-3m14 5-4 4-1-6 3-3m-8-2 2-2 2 2",
 "Underhand serve": "M4 15q5 7 14-4m-4 0h4v4m-8-9h2",
 "Standing float": "M4 10q3-4 7 0t8 0M4 15q3-4 7 0t8 0",
 "Jump float": "M4 15q3-4 7 0t8 0m-7-4V5m-3 3 3-3 3 3",
 "Spin serve": "M5 13a7 7 0 1 1 7 6m0-4a3 3 0 1 0-3-3",
 "Hybrid spin to float": "M4 10a4 4 0 1 1 4 4q3-4 6 0t6 0",
 "Hybrid float to spin": "M4 10q3-4 6 0t5 0a4 4 0 1 1-2 6",
 "Sky ball": "M5 17q7-22 14 0m-5-8 2-3 2 3"
}
static var badge_textures:Dictionary={}

static func badge_texture(id:String) -> Texture2D:
	if badge_textures.has(id): return badge_textures[id]
	var parts:=id.split("/")
	var kind:=parts[1]
	var path:String=BADGE_GLYPHS[parts[0]]
	var frames:={"rating":"M4 1h16l3 4v13l-11 5-11-5V5z","flat":"M12 1 23 12 12 23 1 12z","special":"m12 1 3.5 5 6 1-2.5 6 1 7-8-2-8 2 1-7-2.5-6 6-1z"}
	var inks:={"rating":"#77dcce","flat":"#e4b461","special":"#bd9ef9"}
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path d="%s" fill="#152c39" stroke="%s"/><path d="%s" fill="none" stroke="%s" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>'%[frames[kind],inks[kind],path,inks[kind]]
	var image:=Image.new()
	image.load_svg_from_string(svg,2.)
	badge_textures[id]=ImageTexture.create_from_image(image)
	return badge_textures[id]

static func choices(skill: String) -> Array[Dictionary]:
	var entry: Array=TRAINING.get(skill,[])
	if entry.is_empty(): return []
	var special: Array=SPECIAL.get(skill,[])
	var result: Array[Dictionary]=[{"id":skill+"/rating","name":entry[0],"icon":entry[1],"kind":"rating","max":5,
		"detail":"Up to +10 effective rating." if skill!="vertical_in" else "Up to +5 inches of base vertical."}]
	result.append({"id":skill+"/flat","name":FLAT_NAMES[skill],"icon":"check","kind":"flat","max":1,
		"detail":"+3 effective rating." if skill!="vertical_in" else "+1.5 inches of base vertical."})
	if not special.is_empty():
		result.append({"id":skill+"/special","name":special[0],"icon":special[2],"kind":"legendary","max":1,
			"detail":special[1],"disabled":skill=="Blocking"})
	return result

static func cost(definition: Dictionary, owned_tier: int) -> int:
	if definition.kind=="rating": return TIER_COST[owned_tier]
	return 3200 if definition.kind=="legendary" else 2200

static func active(profile: Dictionary, skill: String) -> bool:
	var slots: Dictionary=profile.get("perk_slots",{})
	if slots.is_empty() or not slots.has(skill): return false
	var id := skill+"/special"
	return id in slots[skill] and int(profile.get("owned_perks",{}).get(id,0))>0

static func bonus(profile: Dictionary, skill: String) -> int:
	var equipped: Array=profile.get("perk_slots",{}).get(skill,[])
	if equipped.is_empty(): return 0
	var owned: Dictionary=profile.get("owned_perks",{})
	var ranked_id := skill+"/rating"
	var flat_id := skill+"/flat"
	return (2*int(owned.get(ranked_id,0)) if ranked_id in equipped else 0)+(3 if flat_id in equipped and int(owned.get(flat_id,0))>0 else 0)

static func clean(profile: Dictionary, prestige: Dictionary) -> Dictionary:
	var owned := {}
	var slots := {}
	var before_owned: Dictionary=profile.get("owned_perks",{}) if profile.get("owned_perks",{}) is Dictionary else {}
	if before_owned.is_empty(): return {"owned_perks":owned,"perk_slots":slots}
	var before_slots: Dictionary=profile.get("perk_slots",{}) if profile.get("perk_slots",{}) is Dictionary else {}
	for skill: String in TRAINING:
		var options := {}
		for perk in choices(skill):
			if not perk.get("disabled",false): options[perk.id]=perk.max
		for id: String in options:
			var tier := clampi(int(before_owned.get(id,0)),0,int(options[id]))
			if tier>0: owned[id]=tier
		var previous: Array=before_slots.get(skill,[]) if before_slots.get(skill,[]) is Array else []
		var active_slots := []
		for i in mini(previous.size(),1+int(prestige[skill])):
			var id := str(previous[i])
			active_slots.append(id if options.has(id) and owned.has(id) and id not in active_slots else "")
		if not active_slots.is_empty(): slots[skill]=active_slots
	return {"owned_perks":owned,"perk_slots":slots}
