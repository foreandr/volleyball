extends RefCounted
const PATH := "user://player.cfg"
const COURT_VERTICAL_SCALE := 4.0/3.0
const ATTACK_JUMP_PER_POINT := .004
const DEFAULTS := {"name":"Player","height_cm":195.58,"handedness":"Right"}

const KIT_CHOICES := {"Left hand": ["Team", "Bare", "Tape"], "Left quad": ["Team", "Bare", "Compression"], "Left calf": ["Team", "Bare", "Compression"], "Left ankle": ["Team", "None", "Tape", "Brace"], "Right hand": ["Team", "Bare", "Tape"], "Right quad": ["Team", "Bare", "Compression"], "Right calf": ["Team", "Bare", "Compression"], "Right ankle": ["Team", "None", "Tape", "Brace"],"Left shoulder":["Team","Bare","Short sleeve","Long sleeve"],"Right shoulder":["Team","Bare","Short sleeve","Long sleeve"],"Left knee":["Team","None","Pad","Tape","Brace"],"Right knee":["Team","None","Pad","Tape","Brace"],"Beard":["None","Stubble","Goatee","Short beard"],"Moustache":["None","Trimmed","Full"],"Eyebrows":["Natural","Fine","Full"],"Facial hair":["Clean-shaven","Stubble","Moustache","Goatee","Short beard"],"Jersey length":["Standard","Short","Long"],"Jersey fit":["Untucked","Tucked"],"Ankle support":["None","Tape","Brace"],"Knee support":["None","Tape","Brace"],
	"Shoe cut":["Team","Low","Mid","High"],"Shoe design":["Team","Stripe","Twin stripe","Wave","Split"],
	"Shoe color":["Team","White","Black","Navy","Red","Gold","Teal"],"Sock height":["Team","Ankle","Below calf","Calf","Knee"],
	"Sock color":["Team","White","Black","Navy","Red","Gold","Teal"],"Leg sleeves":["Team","None","Three-quarter","Full"],
	"Underlayer":["Team","None","T-shirt","Long compression shirt"],"Headwear":["None","Headband","Cap"],
	"Sunglasses":["None","Sport"],"Finger tape":["Team","None","Left","Right","Both"],
	"Shorts design":["Team","Solid","Side panels","Double stripe","Diagonal trim"]}

const HAIRSTYLES := ["Natural","Crop","Side swept","High top","Curtains","Faux hawk","Top knot","Long crop","Waves","Crop \u00b7 Low taper","Sweep \u00b7 Low taper","High top \u00b7 Low taper","Curtains \u00b7 Low taper","Faux hawk \u00b7 Low taper","Knot \u00b7 Low taper","Long crop \u00b7 Low taper","Crop \u00b7 Soft taper","Sweep \u00b7 Soft taper","High top \u00b7 Soft taper","Curtains \u00b7 Soft taper","Faux hawk \u00b7 Soft taper","Knot \u00b7 Soft taper","Long crop \u00b7 Soft taper","Crop \u00b7 Deep part","Sweep \u00b7 Deep part","High top \u00b7 Deep part","Curtains \u00b7 Deep part","Faux hawk \u00b7 Deep part","Knot \u00b7 Deep part","Long crop \u00b7 Deep part","Crop \u00b7 Close sides","Sweep \u00b7 Close sides","High top \u00b7 Close sides","Curtains \u00b7 Close sides","Faux hawk \u00b7 Close sides","Knot \u00b7 Close sides","Long crop \u00b7 Close sides","Crop \u00b7 Long crown","Sweep \u00b7 Long crown","High top \u00b7 Long crown","Curtains \u00b7 Long crown","Faux hawk \u00b7 Long crown","Knot \u00b7 Long crown","Long crop \u00b7 Long crown","Crop \u00b7 High fade","Sweep \u00b7 High fade","High top \u00b7 High fade","Curtains \u00b7 High fade","Faux hawk \u00b7 High fade","Knot \u00b7 High fade","Long crop \u00b7 High fade","Crop \u00b7 Textured","Sweep \u00b7 Textured","High top \u00b7 Textured","Curtains \u00b7 Textured","Faux hawk \u00b7 Textured","Knot \u00b7 Textured","Long crop \u00b7 Textured","Crop \u00b7 Full volume","Sweep \u00b7 Full volume","High top \u00b7 Full volume","Curtains \u00b7 Full volume","Faux hawk \u00b7 Full volume","Knot \u00b7 Full volume","Long crop \u00b7 Full volume"]
const SKIN_TONES := {"Porcelain":Color("fff9f4"),"Light":Color.WHITE,"Peach":Color("ffdfce"),"Golden":Color("edcc9f"),"Olive":Color("d0bf9b"),"Tan":Color("cfaa89"),"Copper":Color("bc906e"),"Brown":Color("9c7863"),"Deep brown":Color("795b50"),"Espresso":Color("5d453e")}
const HAIR_COLORS := {"Natural":Color("503d31"),"Black":Color("211c1d"),"Dark brown":Color("4f3328"),"Chestnut":Color("754c38"),"Auburn":Color("994c37"),"Blond":Color("c19a64"),"Platinum":Color("e1d6bd")}
const MEASUREMENTS := {
	"Weight (lb)":["weight_lb",90,300,165], "Standing reach (in)":["reach_in",65,120,96],
	"Hand length (in)":["hand_in",5,12,8], "Foot length (in)":["foot_in",7,15,10],
	"Head circumference (in)":["head_in",20,23,22]
}

const BUILD_HELP := {
	"height_cm":"Body height increases contact height. Taller athletes have a lower maximum speed.",
	"wingspan_in":"Fingertip to fingertip with both arms spread. A longer span covers more court but lowers maximum athleticism.",
	"weight_lb":"More mass adds strength for hitting and setting, with a lower maximum running speed.",
	"reach_in":"Floor to fingertips with one arm overhead and feet flat. Higher reach helps high contacts and blocking, with a small arm-speed trade-off.",
	"hand_in":"Larger hands improve overhead control. Smaller hands allow a faster maximum arm swing.",
	"foot_in":"Larger feet help stabilize the block. Smaller feet allow faster reaction ratings.",
	"head_in":"Changes the size of the head."
}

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
	return (float(profile.vertical_in)+.25*int(profile.get("perk_tiers",{}).get("vertical_in",0)))*factor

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

static func effective_skill(p:Dictionary,rating:String,rules:Dictionary) -> int:
	var rule:Vector2i=rules.get(rating,Vector2i(100,0))
	return clampi(int(p.get(rating,DEFAULT_VOLLEYBALL_IQ if rating=="Volleyball IQ" else 65))+rule.y+int(p.get("perk_tiers",{}).get(rating,0)),0,rule.x+2*int(p.get("prestige",{}).get(rating,0))+int(p.get("perk_tiers",{}).get(rating,0)))

static func training_limit(rule:Vector2i) -> int:
	return mini(100,rule.x-rule.y)

static func build_note(field:String,p:Dictionary) -> String:
	if field=="head_in": return BUILD_HELP[field]
	var rules:=build_rules(p)
	var changes:Dictionary={"height_cm":["Speed"],"weight_lb":["Speed","Strength"],"wingspan_in":["Athleticism"],"reach_in":["Blocking","Arm swing"],"hand_in":["Hand reception","Hand setting","Arm swing"],"foot_in":["Blocking","Reflexes"]}
	var lines:=PackedStringArray()
	for skill in changes[field]:
		var rule:Vector2i=rules[skill]
		lines.append("%s  %d / %d"%[skill,effective_skill(p,skill,rules),rule.x])
	return BUILD_HELP[field]+"\n\n"+ "\n".join(lines)

const DEFAULT_VOLLEYBALL_IQ := 80

const RATING_HELP := {
	"Volleyball IQ":"Helps CPU hitters recognize open shots and CPU setters choose between playable options.",
	"Attack jump":"Approach technique increases spike jump height.",
	"Block jump":"Improves jump height from a blocking stance.",
	"Serve jump":"Improves takeoff on airborne serves.",
	"Confidence":"Helps CPU servers maintain pace after losing a point on serve.",
	"Charisma":"Increases the fans you earn at career checkpoints.",
	"Forearm reception":"Control a serve with your platform and keep the first pass near the setter.",
	"Forearm setting":"Deliver a bump set to an attacker when the ball is too low for your hands.",
	"Forearm defense":"Lift attacked balls off your platform and give a teammate time to play the second contact.",
	"Hand setting":"Place overhead sets and compensate for your movement during a jump set.",
	"Hand reception":"Control a high serve with an overhead pass.",
	"Hand defense":"Keep a high attack playable with an overhead dig.",
	"Blocking":"Close laterally faster, jump higher on blocks, and move your arms and torso faster in the air.",
	"Spike placement":"Aim a swing into an open lane or attack the edges of a block.",
	"Arm swing":"Generate hand speed through contact to add pace to an attack.",
	"Athleticism":"Explosive movement for approaches, takeoffs and changes of direction.",
	"Reflexes":"Shorten the delay before reacting to the ball.",
	"Strength":"Drive a harder attack and push a set farther across the court.",
	"Speed":"Cover ground to get behind a pass or close a gap at the net.",
	"Stamina":"Increase the energy available for repeated sprints, jumps and dives.",
	"Endurance":"Recover stamina between efforts and during team timeouts.",
	"Underhand serve":"A serve struck below the waist.",
	"Standing float":"A low-spin serve from a planted stance.",
	"Jump float":"A low-spin serve struck in the air.",
	"Spin serve":"A jump serve driven with topspin.",
	"Hybrid spin to float":"A spinning toss followed by a float contact.",
	"Hybrid float to spin":"A float toss followed by a topspin contact.",
	"Sky ball":"A very high-arcing serve."
}

const SERVE_TECHNIQUES := ["Underhand serve","Standing float","Jump float","Spin serve","Hybrid spin to float","Hybrid float to spin","Sky ball"]

static func rating_note(rating: String, profile: Dictionary) -> String:
	if rating=="vertical_in":
		return "Base vertical for attacks, blocks, sets and serves. The court applies a ×%.2f lift scale. %.2f in on your profile gives %.1f in of base court lift before technique, charge or fatigue."%[COURT_VERTICAL_SCALE,profile.vertical_in,profile.vertical_in*COURT_VERTICAL_SCALE]
	var rules := build_rules(profile)
	var score := effective_skill(profile,rating,rules)
	var fraction := clampf(score/100.,0.,1.)
	var details: String
	match rating:
		"Attack jump","Block jump","Serve jump":
			var scale := jump_rating_scale(rating,score)
			var rated := profile.duplicate()
			rated[rating]=score
			var lift := trained_jump_inches(rated,rating)*COURT_VERTICAL_SCALE
			if rating=="Attack jump":
				details="+%.1f%% of your vertical per rating point, up to +40%% at 100. At %d, +%.1f%% gives %.1f in of court lift on a full, fresh approach."%[ATTACK_JUMP_PER_POINT*100.,score,(scale-1.)*100.,lift]
			else:
				details="40 uses 88%% of your base vertical and 100 uses 100%%. At %d, %.1f%% gives %.1f in of court lift before action-specific limits."%[score,scale*100.,lift]
				if rating=="Block jump": details+=" Blocking, crouch charge and the chest-over-net limit can change the actual lift."
		"Speed":
			details="CPU court pace in rostered matches ranges from ×0.78 at 0 to ×1.18 at 100. Your multiplier is ×%.2f before first-touch speed limits. Height and weight affect this rating."%lerpf(.78,1.18,score/100.)
		"Athleticism":
			details="CPU acceleration in rostered matches ranges from ×0.82 to ×1.15. Your multiplier is ×%.2f. Also changes spike pike, body definition and the build comparison used by CPU setters. Wingspan affects the cap."%lerpf(.82,1.15,score/100.)
		"Reflexes":
			details="Reaction delay falls from 240 ms at 0 to 60 ms at 100. Yours is %.0f ms when fresh. Foot length affects the cap."%lerpf(240.,60.,fraction)
		"Stamina":
			details="25 base energy plus 5 per rating point. Your full pool is %d. Remaining energy influences running, jumping and contact effectiveness."%(25+5*int(profile.Stamina))
		"Endurance":
			details="Rested recovery ranges from 1 to 10 energy per second at ratings 0–100. Yours is %.1f per second after a 0.7 s rest delay."%lerpf(1.,10.,float(profile.Endurance)/100.)
		"Volleyball IQ":
			details="In comparable CPU decisions, your chance of deviating from the top-scored option is %.1f%% on attacks and %.1f%% on sets."%[100.*decision_error_rate(score,false),100.*decision_error_rate(score,true)]
		"Confidence":
			details="After losing a service point, CPU topspin pace retains 84%% at 0 and 100%% at 100. Your multiplier there is %.1f%%."%(100.*lerpf(.84,1.,score/100.))
		"Charisma":
			details="Fan award at a qualifying checkpoint is 1 plus 6%% of Charisma, rounded. Your award is %d fans."%(1+roundi(float(profile.Charisma)*.06))
		"Strength":
			details="+0.25 km/h of base attack and serve pace per point. At %d that is +%.1f km/h before timing and fatigue. Set push range is %.1f m grounded and %.1f m airborne when fresh. Weight affects Strength."%[score,.25*score,lerpf(5.,13.,score/100.),.77*lerpf(5.,13.,score/100.)]
		"Arm swing":
			details="+0.75 km/h of base attack and serve pace per point. At %d that is +%.1f km/h before timing and fatigue. Hand length and standing reach affect the cap."%[score,.75*score]
		"Blocking":
			details="At %d and fresh, full sideways blocker movement is ×%.2f, arm and torso response is ×%.2f, and up to +%.1f%% of base vertical is added before the chest-over-net limit. Blocking also affects soft rebounds and wipe adjustments."%[score,1.+.20*fraction+.50*fraction*fraction,1.+.50*fraction,10.*fraction]
		"Forearm reception","Hand reception":
			var timing := preload("res://scripts/reception_accuracy.gd").green_seconds(score)
			details="Your fresh perfect-window allowance is %.0f ms on the early side, subject to contact reach. Lower ratings and harder, spinnier serves increase off-timing scatter."%(1000.*timing)
			if rating=="Forearm reception": details+=" This rating also influences out-ball reads."
		"Forearm defense","Hand defense":
			var bounds := preload("res://scripts/reception_accuracy.gd").dig_spread(100./3.6,score)
			details="On a 100 km/h attack your fresh CPU dig can spread up to %.1f m across the court and %.1f m in apex height around its target. Slower balls scatter less."%[bounds.x,bounds.y]
		"Forearm setting","Hand setting":
			details="Higher skill allows more release timing leeway. Your fresh set scatter is scaled to %.0f%% of the maximum, and a CPU setter can experiment inside a %.2f m range of set depths."%[100.*(1.-fraction),lerpf(.12,1.50,pow(fraction,1.5))]
			if rating=="Hand setting": details+=" You compensate for %.0f%% of movement carry on an airborne set."%(100.*fraction)
		"Spike placement":
			details="Improves the intended landing accuracy of the attacking drill and reduces aim error. Harder angles, timing and contact still affect the result."
		_:
			if rating in SERVE_TECHNIQUES:
				details="This rating is listed in serve feedback. Live serve pace and placement currently use arm swing, strength, toss style and contact timing." if rating!="Sky ball" else "The Sky ball rating has no live effect yet."
	return RATING_HELP.get(rating,"")+"\n\n"+details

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
	keys.sort_custom(func(a,b): return str(a).to_lower()<str(b).to_lower())
	return keys

const ATTRIBUTES := ["Speed","Strength","Athleticism","Reflexes","Stamina","Endurance","Confidence","Charisma","Volleyball IQ","vertical_in"]
const DEFENSIVE_SKILLS := ["Blocking","Block jump","Forearm reception","Hand reception","Forearm defense","Hand defense"]
const RATINGS := ["Attack jump","Block jump","Serve jump","Confidence","Charisma","Volleyball IQ", "Forearm reception", "Forearm setting", "Forearm defense", "Hand setting", "Hand reception", "Hand defense", "Blocking", "Spike placement", "Arm swing", "Athleticism", "Reflexes", "Strength", "Speed", "Stamina", "Endurance", "Underhand serve", "Standing float", "Jump float", "Spin serve", "Hybrid spin to float", "Hybrid float to spin", "Sky ball"]

static func generate() -> Dictionary:
	var values := {"name":"%s %s" % [["Kai","Maya","Noor","Luca","Sam","Imani","Rin","Alex","Jules","Ari","Leah","Sol"].pick_random(), ["Reyes","Park","Diallo","Costa","Singh","Chen","Silva","Ito","Martin","Aziz","Kim","Rivera"].pick_random()], "height_cm":randf_range(152.4,213.36), "vertical_in":randi_range(30,60), "wingspan_in":randi_range(58,90), "handedness":["Right","Left"].pick_random()}
	values.age = randi_range(14,18)
	values.hometown = ["Hamilton","Burlington","Toronto","Oshawa","Kingston"].pick_random()
	for rating in RATINGS:
		values[rating] = randi_range(20,99)
	for key in KIT_CHOICES: values[key]=KIT_CHOICES[key].pick_random()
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
	result["Skin tone"]=profile.get("Skin tone","Light") if SKIN_TONES.has(profile.get("Skin tone","Light")) else "Light"
	result.heritage=str(profile.get("heritage","")).left(64)
	result.country=str(profile.get("country","")).to_upper().left(2)
	result.prestige={}
	result.perk_tiers={}
	for key in RATINGS+["vertical_in"]:
		result.prestige[key]=clampi(int(profile.get("prestige",{}).get(key,0)),0,5)
		result.perk_tiers[key]=clampi(int(profile.get("perk_tiers",{}).get(key,0)),0,4)
	result.age = clampi(int(profile.get("age",16)),14,18)
	result.hometown = str(profile.get("hometown","Riverside")).strip_edges().left(64)
	if result.hometown.is_empty(): result.hometown = "Riverside"
	for key in KIT_CHOICES:
		var choice=profile.get(key,KIT_CHOICES[key][0])
		result[key]=choice if choice in KIT_CHOICES[key] else KIT_CHOICES[key][0]
	for field in MEASUREMENTS.values():
		result[field[0]]=clampf(float(profile.get(field[0],field[3])),field[1],field[2])
	if profile.has("jersey_number"): result.jersey_number=clampi(int(profile.jersey_number),-1,99)
	result["Hair"]=profile.get("Hair","Natural") if profile.get("Hair","Natural") in HAIRSTYLES else "Natural"
	result["Hair color"]=profile.get("Hair color","Natural") if HAIR_COLORS.has(profile.get("Hair color","Natural")) else "Natural"
	for field in ["Eyebrow color","Facial hair color"]:
		result[field]=profile.get(field,"Natural") if HAIR_COLORS.has(profile.get(field,"Natural")) else "Natural"
	if not profile.has("Beard"): result.Beard={"Short beard":"Short beard","Goatee":"Goatee","Stubble":"Stubble"}.get(result["Facial hair"],"None")
	if not profile.has("Moustache") and result["Facial hair"] in ["Moustache","Short beard","Goatee"]: result.Moustache="Full"
	if not profile.has("weight_lb"): result.weight_lb=natural_weight(result.height_cm/2.54)
	if not profile.has("reach_in"): result.reach_in=natural_reach(result.height_cm/2.54,profile.get("wingspan_in",result.height_cm/2.54))
	result.position=natural_position(profile)
	result.vertical_in = clampf(float(profile.get("vertical_in",30)),0 if result.prestige.vertical_in else 30,60+2*int(result.prestige.vertical_in))
	result.wingspan_in = clampf(float(profile.get("wingspan_in",result.height_cm / 2.54)),48,96)
	for rating in RATINGS:
		result[rating] = clampi(int(profile.get(rating,DEFAULT_VOLLEYBALL_IQ if rating=="Volleyball IQ" else 65)),0,100+2*int(result.prestige[rating]))
	return result

static func full_name(first: String, last: String) -> String:
	return (first.strip_edges()+" "+last.strip_edges()).strip_edges()

static func decision_error_rate(iq:float,setting:bool) -> float:
	return (1.-clampf(iq/100.,0.,1.))*(.10 if setting else .40)
static func save_profile(profile: Dictionary) -> Error:
	var config := ConfigFile.new()
	var values := clean(profile)
	for key in values: config.set_value("player",key,values[key])
	return config.save(PATH)
