extends RefCounted
const ImportedWardrobe := preload("res://scripts/imported_wardrobe.gd")
const PATH := "user://player.cfg"
const COURT_VERTICAL_SCALE := 4.0/3.0
const MIN_VERTICAL := 24.0
const MAX_VERTICAL := 48.0
const VERTICAL_STEP := 0.20
const ATTACK_JUMP_PER_POINT := .0015
const DEFAULTS := {"name":"Player","height_cm":195.58,"handedness":"Right"}

static var KIT_CHOICES := {"Left hand": ["Team", "Bare", "Tape", "Custom tape"], "Left quad": ["Team", "Bare", "Compression"], "Left calf": ["Team", "Bare", "Compression"], "Left ankle": ["Team", "None", "Tape", "Brace"], "Right hand": ["Team", "Bare", "Tape", "Custom tape"], "Right quad": ["Team", "Bare", "Compression"], "Right calf": ["Team", "Bare", "Compression"], "Right ankle": ["Team", "None", "Tape", "Brace"],"Left shoulder":["Team","Bare","Short sleeve","Long sleeve"],"Right shoulder":["Team","Bare","Short sleeve","Long sleeve"],"Left knee":["Team","None","Pad","Tape","Brace"],"Right knee":["Team","None","Pad","Tape","Brace"],"Beard":["None","Stubble","Goatee","Short beard"]+ImportedWardrobe.BEARDS.keys(),"Moustache":["None","Trimmed","Full"]+ImportedWardrobe.MOUSTACHES.keys(),"Eyebrows":["Natural","Fine","Full","Straight","Arched"],"Facial hair":["Clean-shaven","Stubble","Moustache","Goatee","Short beard"],"Jersey length":["Standard","Short","Long"],"Jersey fit":["Untucked","Tucked"],"Ankle support":["None","Tape","Brace"],"Knee support":["None","Tape","Brace"],
	"Shoe cut":["Team","Low","Mid","High"],"Shoe design":["Team","Stripe","Twin stripe","Wave","Split"],
	"Shoe color":["Team","White","Black","Navy","Red","Gold","Teal"],"Sock height":["Team","Ankle","Below calf","Calf","Knee"],
	"Sock color":["Team","White","Black","Navy","Red","Gold","Teal"],"Leg sleeves":["Team","None","Three-quarter","Full"],
	"Underlayer":["Team","None","T-shirt","Long compression shirt","Custom sleeves"],"Headwear":["None","Headband","Cap"]+ImportedWardrobe.HATS.keys(),
	"Sunglasses":["None","Sport"]+ImportedWardrobe.GLASSES.keys(), "Shoe model":["Team"]+ImportedWardrobe.SHOES.keys(),
	"Top":["Team jersey","Training tee"],"Finger tape":["Team","None","Left","Right","Both"],
	"Shorts design":["Team","Solid","Side panels","Double stripe","Diagonal trim"]}

const HAIR_MESHES := {
	"Buzz cut":"Hair_Buzzed", "Close crop":"Hair_BuzzedFemale", "Side part":"Hair_SimpleParted",
	"Slick back":"Hair_SlickBack", "Dreads":"Hair_Dreads", "Mohawk":"Hair_Mohawk",
	"Ponytail":"Hair_Ponytail", "Long ponytail":"Hair_Ponytail_2", "Buns":"Hair_Buns",
	"Bob":"Hair_Bob", "Long hair":"Hair_Long", "Long dreads":"Hair_LongDreads", "Receding":"Hair_Balding"
}
const LEGACY_HAIR := {
	"Crop":"Close crop", "Side swept":"Side part", "Sweep":"Side part", "High top":"Dreads",
	"Curtains":"Side part", "Faux hawk":"Mohawk", "Top knot":"Ponytail", "Knot":"Ponytail",
	"Long crop":"Slick back", "Waves":"Buzz cut"
}
const TAPE_DIGITS := ["Thumb","Index","Middle","Ring","Pinky"]
const TAPE_PAIRS := {"Index + middle":["index","middle"],"Middle + ring":["middle","ring"],"Ring + pinky":["ring","pinky"]}
const TAPE_EXTRAS := ["Palm","Wrist"]
const EYE_SHAPE := {"eye_opening":"Eye opening","eye_tilt":"Outer corner tilt","lid_fold":"Upper lid fold"}
const SKIN_TONES := {"Porcelain":Color("fff9f4"),"Light":Color.WHITE,"Peach":Color("ffdfce"),"Golden":Color("edcc9f"),"Olive":Color("d0bf9b"),"Tan":Color("cfaa89"),"Copper":Color("bc906e"),"Brown":Color("9c7863"),"Deep brown":Color("795b50"),"Espresso":Color("5d453e")}
const HAIR_COLORS := {"Natural":Color("503d31"),"Black":Color("211c1d"),"Dark brown":Color("4f3328"),"Chestnut":Color("754c38"),"Auburn":Color("994c37"),"Blond":Color("c19a64"),"Platinum":Color("e1d6bd")}
const MEASUREMENTS := {
	"Weight (lb)":["weight_lb",90,300,165], "Standing reach (in)":["reach_in",65,120,96],
	"Hand length (in)":["hand_in",5,12,8], "Foot length (in)":["foot_in",7,15,10],
	"Head circumference (in)":["head_in",20,23,22]
}

const BUILD_HELP := {
	"height_cm":"Taller · higher contact, lower Speed cap",
	"wingspan_in":"Longer · more reach, lower Athleticism cap",
	"weight_lb":"Heavier · more Strength, less Speed",
	"reach_in":"Higher · better Blocking, lower Arm swing cap",
	"hand_in":"Larger · better overhead control, lower Arm swing cap",
	"foot_in":"Larger · better Blocking, lower Reflexes cap",
	"head_in":"Changes head size"
}

static func hair_style(choice: String) -> String:
	if choice=="Natural" or HAIR_MESHES.has(choice) or ImportedWardrobe.HAIR.has(choice): return choice
	return LEGACY_HAIR.get(choice.get_slice(" · ",0),"Natural")

static func natural_weight(inches:float) -> int:
	return roundi(165.+(inches-74.)*3.5)

static func natural_reach(inches:float,span:float) -> int:
	return roundi(inches+22.+(span-inches)*.5)

static func attack_standing_reach(profile:Dictionary) -> float:
	var height := float(profile.height_cm)/2.54
	var natural := natural_reach(height,float(profile.get("wingspan_in",height)))
	# The rig's measured reach correction can raise or lower the natural reach by 7.5 cm.
	return natural*.0254+clampf((float(profile.get("reach_in",natural))-natural)*.0254,-.075,.075)

static func trained_jump_inches(profile:Dictionary, skill:String) -> float:
	var factor := jump_rating_scale(skill,float(profile.get(skill,100)))
	return (float(profile.vertical_in)+.25*int(profile.get("perk_tiers",{}).get("vertical_in",0))+.5*Perks.bonus(profile,"vertical_in"))*factor

static func jump_rating_scale(skill: String, rating: float) -> float:
	if skill=="Attack jump": return 1.+ATTACK_JUMP_PER_POINT*clampf(rating,0.,100.)
	return lerpf(.88,1.,clampf((rating-40.)/60.,0.,1.25))

static func spike_touch(profile:Dictionary) -> float:
	return attack_standing_reach(profile)+trained_jump_inches(profile,"Attack jump")*.0254*COURT_VERTICAL_SCALE

# x is the effective ceiling, y is the build adjustment to the trained rating.
static func build_rules(p:Dictionary) -> Dictionary:
	var height:=float(p.height_cm)/2.54
	var mass:=clampf((float(p.weight_lb)-natural_weight(height))/70.,-1.,1.)
	var span:=clampf((float(p.wingspan_in)-height)/10.,-1.,1.)
	var reach:=clampf((float(p.reach_in)-natural_reach(height,p.wingspan_in))/10.,-1.,1.)
	var hand:=clampf((float(p.hand_in)-8.)/3.,-1.,1.)
	var foot:=clampf((float(p.foot_in)-10.)/4.,-1.,1.)
	return {"Speed":Vector2i(clampi(roundi(97.-(height-74.)*.75-9.*mass),72,100),roundi(-4.*mass)),
		"Strength":Vector2i(clampi(roundi(96.+5.*mass),84,100),roundi(8.*mass)),
		"Athleticism":Vector2i(clampi(roundi(97.-8.*span),84,100),0),
		"Arm swing":Vector2i(clampi(roundi(97.-4.*hand-3.*reach),86,100),0),
		"Hand reception":Vector2i(100,roundi(4.*hand)),"Hand setting":Vector2i(100,roundi(4.*hand)),
		"Blocking":Vector2i(100,roundi(4.*reach+3.*foot)),
		"Reflexes":Vector2i(clampi(roundi(97.-4.*foot),88,100),0)}

const Perks := preload("res://scripts/career_perks.gd")

static func effective_skill(p:Dictionary,rating:String,rules:Dictionary) -> int:
	var rule:Vector2i=rules.get(rating,Vector2i(100,0))
	var bonus := int(p.get("perk_tiers",{}).get(rating,0))+Perks.bonus(p,rating)
	return clampi(int(p.get(rating,DEFAULT_VOLLEYBALL_IQ if rating=="Volleyball IQ" else 65))+rule.y+bonus,0,rule.x+2*int(p.get("prestige",{}).get(rating,0))+bonus)

static func training_limit(rule:Vector2i) -> int:
	return mini(100,rule.x-rule.y)

static func build_note(field:String,p:Dictionary) -> String:
	if field=="head_in": return BUILD_HELP[field]
	var rules:=build_rules(p)
	var changes:Dictionary={"height_cm":["Speed"],"weight_lb":["Speed","Strength"],"wingspan_in":["Athleticism"],"reach_in":["Blocking","Arm swing"],"hand_in":["Hand reception","Hand setting","Arm swing"],"foot_in":["Blocking","Reflexes"]}
	var lines:=PackedStringArray()
	for skill in changes[field]:
		var rule:Vector2i=rules[skill]
		lines.append("%s  %d / %d"%[rating_label(skill),effective_skill(p,skill,rules),rule.x])
	return BUILD_HELP[field]+"\n"+ "\n".join(lines)

const DEFAULT_VOLLEYBALL_IQ := 80

# Warning a controlled defender gets before an opposing CPU set leaves the hands.
static func set_read_lead(iq:float) -> float:
	return .25+.004*clampf(iq,0.,100.)

const RATING_LABELS := {
	"vertical_in":"Vertical jump",
	"Forearm setting":"Setting forearms",
	"Hand setting":"Setting hands",
	"Forearm reception":"Pass forearms",
	"Hand reception":"Pass hands",
	"Spin serve":"Jump spin",
}

static func rating_label(rating: String) -> String:
	return RATING_LABELS.get(rating,rating)

static func rating_note(rating: String, profile: Dictionary) -> String:
	if rating=="vertical_in":
		return "Base court lift  %.1f in\nCourt lift scale  ×%.2f\nApplies before technique and fatigue"%[trained_jump_inches(profile,"Attack jump")/jump_rating_scale("Attack jump",profile["Attack jump"])*COURT_VERTICAL_SCALE,COURT_VERTICAL_SCALE]
	var score := effective_skill(profile,rating,build_rules(profile))
	var fraction := clampf(score/100.,0.,1.)
	match rating:
		"Attack jump","Block jump","Serve jump":
			var scale := jump_rating_scale(rating,score)
			var rated := profile.duplicate()
			rated[rating]=score
			var lift := trained_jump_inches(rated,rating)*COURT_VERTICAL_SCALE
			if rating=="Attack jump":
				return "Approach lift  %.1f in when fresh\nVertical bonus  +%.1f%%\n+%.2f%% per point · max +%.0f%%"%[lift,(scale-1.)*100.,ATTACK_JUMP_PER_POINT*100.,ATTACK_JUMP_PER_POINT*10000.]
			if rating=="Block jump":
				return "Uncapped block lift  %.1f in\nBase vertical used  %.1f%%\nCrouch charge and net limit apply"%[lift,scale*100.]
			return "Fresh serve lift  %.1f in\nBase vertical used  %.1f%%"%[lift,scale*100.]
		"Speed":
			return "CPU movement pace  ×%.2f\nFirst-touch speed limits apply"%lerpf(.78,1.18,score/100.)
		"Athleticism":
			return "CPU acceleration  ×%.2f\nAlso affects spike pike and build"%lerpf(.82,1.15,score/100.)
		"Reflexes":
			return "Fresh reaction delay  %.0f ms"%lerpf(240.,60.,fraction)
		"Stamina":
			return "Energy pool  %d\n+5 energy per point\nEnergy affects movement and contact"%[25+5*int(profile.Stamina)]
		"Endurance":
			return "Recovery  %.1f energy/s\nRest delay  0.7 s"%lerpf(1.,10.,float(profile.Endurance)/100.)
		"Volleyball IQ":
			return "Read the CPU set %.0f ms early\n+4 ms per point\nCPU misread chances\nAttack %.0f%%  ·  Set %.0f%%  ·  Block %.0f%%\nFloor defense %.0f%%  ·  Serve target %.0f%%"%[
				1000.*set_read_lead(score),100.*decision_error_rate(score,false),100.*decision_error_rate(score,true),100.*tactical_error_rate(score,0),
				100.*tactical_error_rate(score,1),100.*tactical_error_rate(score,2)]
		"Confidence":
			return "Spike and serve pace after lost points\n1 point %.1f%%  ·  2 points %.1f%%  ·  3+ points %.1f%%"%[
				100.*poise_pace(score,1),100.*poise_pace(score,2),100.*poise_pace(score,3)]
		"Charisma":
			return "Set-call acceptance when fresh  %.0f%%\nCareer checkpoint  +%d fans"%[100.*set_call_chance(score),1+roundi(float(profile.Charisma)*.06)]
		"Strength":
			var range_gain := 8.*score/100.
			var ground_range := 5.+range_gain
			return "Set distance  +%.0f%% vs. rating 0\nFresh set range  %.1f m ground / %.1f m air\nBase hit and serve speed  +%.1f km/h"%[100.*range_gain/5.,ground_range,.77*ground_range,.25*score]
		"Arm swing":
			return "Base hit and serve speed  +%.1f km/h\n+0.75 km/h per point"%(.75*score)
		"Blocking":
			return "Lateral movement  ×%.2f\nArm and torso speed  ×%.2f\nJump bonus  +%.1f%% before net limit\nAlso affects deflections and wipe reads"%[1.+.20*fraction+.50*fraction*fraction,1.+.50*fraction,10.*fraction]
		"Forearm reception","Hand reception":
			var timing := preload("res://scripts/reception_accuracy.gd").green_seconds(score)
			var note := "Early perfect window  %.0f ms\nLess scatter on off-timing passes"%(1000.*timing)
			return note+"\nImproves reads on balls going out" if rating=="Forearm reception" else note
		"Forearm defense","Hand defense":
			var bounds := preload("res://scripts/reception_accuracy.gd").dig_spread(100./3.6,score)
			return "CPU dig scatter at 100 km/h\nUp to %.1f m sideways · %.1f m in height"%[bounds.x,bounds.y]
		"Forearm setting","Hand setting":
			var note := "Set scatter  %.0f%% of maximum\nCPU set-depth range  %.2f m\nMore release timing leeway"%[100.*(1.-fraction),lerpf(.12,1.50,pow(fraction,1.5))]
			return note+"\nAirborne carry correction  %.0f%%"%(100.*fraction) if rating=="Hand setting" else note
		"Spike placement":
			return "Less aim error on spikes"
		"Sky ball":
			return "High-arc underhand float\nOff-timing landing drift  ×%.2f"%serve_drift(score)
		_:
			var note := "Off-timing landing drift  ×%.2f\nHigher rating keeps the serve closer to your aim"%serve_drift(score)
			if rating=="Spin serve": note+="\nContributes 60% of jump-spin pace ratings"
			if rating in ["Standing float","Jump float","Hybrid spin to float"]: note+="\nFloat stays low-spin"
			return note

const POSITIONS := ["Setter","P1","P2","M1","M2","Libero","Opposite"]

static func natural_position(profile:Dictionary) -> String:
	var position:=str(profile.get("position",""))
	if position=="Unassigned" or position in POSITIONS: return position
	var number:=int(profile.get("jersey_number",str(profile.get("name","")).hash()))
	var weights:=[profile.get("Hand setting",65),profile.get("Forearm reception",65),profile.get("Blocking",65),profile.get("Forearm defense",65),profile.get("Arm swing",65)]
	return ["Setter","P1" if number%2==0 else "P2","M1" if number%2==0 else "M2","Libero","Opposite"][weights.find(weights.max())]

static func ordered_ratings() -> Array:
	var keys:=RATINGS.duplicate()
	keys.append("vertical_in")
	keys.sort_custom(func(a,b): return rating_label(a).nocasecmp_to(rating_label(b))<0)
	return keys

const ATTRIBUTES := ["Speed","Strength","Athleticism","Reflexes","Stamina","Endurance","Confidence","Charisma","Volleyball IQ","vertical_in"]
const DEFENSIVE_SKILLS := ["Blocking","Block jump","Forearm reception","Hand reception","Forearm defense","Hand defense"]
const RATINGS := ["Attack jump","Block jump","Serve jump","Confidence","Charisma","Volleyball IQ", "Forearm reception", "Forearm setting", "Forearm defense", "Hand setting", "Hand reception", "Hand defense", "Blocking", "Spike placement", "Arm swing", "Athleticism", "Reflexes", "Strength", "Speed", "Stamina", "Endurance", "Underhand serve", "Standing float", "Jump float", "Spin serve", "Hybrid spin to float", "Hybrid float to spin", "Sky ball"]

static func generate() -> Dictionary:
	var values := {"name":preload("res://scripts/athlete_names.gd").person(), "height_cm":randf_range(152.4,213.36), "vertical_in":randi_range(int(MIN_VERTICAL),int(MAX_VERTICAL)), "wingspan_in":randi_range(58,90), "handedness":["Right","Left"].pick_random()}
	values.age = randi_range(14,18)
	values.hometown = ["Hamilton","Burlington","Toronto","Oshawa","Kingston"].pick_random()
	for rating in RATINGS:
		values[rating] = randi_range(20,99)
	for key in KIT_CHOICES:
		var choices: Array=KIT_CHOICES[key]
		match key:
			"Headwear", "Sunglasses": choices=choices.slice(0,3 if key=="Headwear" else 2)
			"Top", "Shoe model": choices=choices.slice(0,1)
		values[key]=choices.pick_random()
	return clean(values)

static func load_profile() -> Dictionary:
	var config := ConfigFile.new()
	config.load(PATH)
	var values := {}
	for key in config.get_section_keys("player") if config.has_section("player") else []:
		values[key] = config.get_value("player",key)
	return clean(values)

static func clean(profile: Dictionary) -> Dictionary:
	var first := str(profile.get("first_name","")).strip_edges().left(32)
	var last := str(profile.get("last_name","")).strip_edges().left(32)
	var combined := full_name(first,last)
	var name := str(profile.get("name",combined if profile.has("first_name") or profile.has("last_name") else DEFAULTS.name)).strip_edges().left(65)
	if name != combined:
		var parts := name.split(" ",false,1)
		first=parts[0].left(32) if not parts.is_empty() else ""
		last=parts[1].strip_edges().left(32) if parts.size()>1 else ""
	var result := {"name":name,"first_name":first,"last_name":last,"height_cm":clampf(float(profile.get("height_cm",DEFAULTS.height_cm)),152.4,213.36),"handedness":"Left" if profile.get("handedness","Right") == "Left" else "Right"}
	if profile.has("scouting_id"): result.scouting_id=str(profile.scouting_id).left(96)
	if profile.has("sponsor_mark"):
		result.sponsor_mark=str(profile.sponsor_mark).left(12)
		result.sponsor_color=profile.get("sponsor_color",Color.WHITE)
	result["Skin tone"]=profile.get("Skin tone","Light") if SKIN_TONES.has(profile.get("Skin tone","Light")) else "Light"
	for field in EYE_SHAPE:
		result[field]=clampi(int(profile.get(field,0)),-100,100)
	result.country=str(profile.get("country","")).to_upper().left(2)
	result.prestige={}
	result.perk_tiers={}
	for key in RATINGS+["vertical_in"]:
		result.prestige[key]=clampi(int(profile.get("prestige",{}).get(key,0)),0,Perks.MAX_PRESTIGE)
		result.perk_tiers[key]=clampi(int(profile.get("perk_tiers",{}).get(key,0)),0,4)
	result.merge(Perks.clean(profile,result.prestige),true)
	result.age = clampi(int(profile.get("age",16)),14,18)
	result.hometown = str(profile.get("hometown","Riverside")).strip_edges().left(64)
	if result.hometown.is_empty(): result.hometown = "Riverside"
	for key in KIT_CHOICES:
		var choice=profile.get(key,KIT_CHOICES[key][0])
		result[key]=choice if choice in KIT_CHOICES[key] else KIT_CHOICES[key][0]
	if result.Underlayer in ["Team","None"] and (result["Left shoulder"]!="Team" or result["Right shoulder"]!="Team"):
		result.Underlayer="Custom sleeves"
	result.hand_wraps={}
	var wraps: Variant=profile.get("hand_wraps",{})
	if not wraps is Dictionary: wraps={}
	for side in ["Left","Right"]:
		var source: Variant=wraps.get(side,{})
		if not source is Dictionary: source={}
		var items: Dictionary={}
		for digit in TAPE_DIGITS: items[digit]=clampi(int(source.get(digit,0)),0,2)
		for option in TAPE_PAIRS.keys()+TAPE_EXTRAS: items[option]=bool(source.get(option,false))
		result.hand_wraps[side]=items
	for field in MEASUREMENTS.values():
		result[field[0]]=clampf(float(profile.get(field[0],field[3])),field[1],field[2])
	if profile.has("jersey_number"): result.jersey_number=clampi(int(profile.jersey_number),-1,99)
	result["Hair"]=hair_style(str(profile.get("Hair","Natural")))
	result["Hair color"]=profile.get("Hair color","Natural") if HAIR_COLORS.has(profile.get("Hair color","Natural")) else "Natural"
	for field in ["Eyebrow color","Facial hair color"]:
		result[field]=profile.get(field,"Natural") if HAIR_COLORS.has(profile.get(field,"Natural")) else "Natural"
	if not profile.has("Beard"): result.Beard={"Short beard":"Short beard","Goatee":"Goatee","Stubble":"Stubble"}.get(result["Facial hair"],"None")
	if not profile.has("Moustache") and result["Facial hair"] in ["Moustache","Short beard","Goatee"]: result.Moustache="Full"
	if not profile.has("weight_lb"): result.weight_lb=natural_weight(result.height_cm/2.54)
	if not profile.has("reach_in"): result.reach_in=natural_reach(result.height_cm/2.54,profile.get("wingspan_in",result.height_cm/2.54))
	result.position=natural_position(profile)
	result.vertical_in = clampf(float(profile.get("vertical_in",MIN_VERTICAL)),0 if result.prestige.vertical_in else MIN_VERTICAL,MAX_VERTICAL)
	result.wingspan_in = clampf(float(profile.get("wingspan_in",result.height_cm / 2.54)),48,96)
	for rating in RATINGS:
		result[rating] = clampi(int(profile.get(rating,DEFAULT_VOLLEYBALL_IQ if rating=="Volleyball IQ" else 65)),0,100+2*int(result.prestige[rating]))
	return result

static func full_name(first: String, last: String) -> String:
	return (first.strip_edges()+" "+last.strip_edges()).strip_edges()

static func decision_error_rate(iq:float,setting:bool) -> float:
	return (1.-clampf(iq/100.,0.,1.))*(.10 if setting else .40)

static func tactical_error_rate(iq:float,kind:int) -> float:
	return (1.-clampf(iq/100.,0.,1.))*[.25,.22,.25][kind]

static func poise_pace(confidence: float, lost_points: int) -> float:
	return 1.-.04*clampi(lost_points,0,3)*(1.-clampf(confidence/100.,0.,1.))

static func serve_drift(skill: float) -> float:
	return lerpf(1.38,.55,clampf(skill/100.,0.,1.))

static func set_call_chance(charisma: float) -> float:
	return lerpf(.22,.88,clampf(charisma/100.,0.,1.))
static func save_profile(profile: Dictionary) -> Error:
	var config := ConfigFile.new()
	var values := clean(profile)
	for key in values: config.set_value("player",key,values[key])
	return config.save(PATH)
