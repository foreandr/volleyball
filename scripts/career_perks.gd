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
