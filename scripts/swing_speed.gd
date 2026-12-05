extends RefCounted

static func fatigue(actor: Node3D) -> float:
	return actor.stamina.effectiveness()

static func arm(actor: Node3D) -> float:
	return float(actor.attributes.get("Arm swing",65))*fatigue(actor)/100.

static func kmh(actor: Node3D) -> float:
	return rested_kmh(actor)*fatigue(actor)

static func serve_kmh(actor:Node3D, jump_spin:bool) -> float:
	if not jump_spin: return kmh(actor)
	var technique:=float(actor.attributes.get("Spin serve",65))
	return (20.+.60*technique+.40*(rested_kmh(actor)-20.))*fatigue(actor)

static func jump_spin_launch_kmh(actor: Node3D) -> float:
	var arm_rating:=clampf(float(actor.attributes["Arm swing"])/100.,0.,1.)
	var kmh:=lerpf(45.,85.,arm_rating*2.) if arm_rating<=.5 else 85.+45.*pow((arm_rating-.5)*2.,1.30)
	var support:=lerpf(.85,1.,(.7*float(actor.attributes["Spin serve"])+.3*float(actor.attributes.Strength))/100.)
	return kmh*support*fatigue(actor)

static func rested_kmh(actor:Node3D) -> float:
	return 20.+.75*float(actor.attributes.get("Arm swing",65))+.25*float(actor.attributes.get("Strength",65))

static func rating_terms(actor:Node3D) -> String:
	return "(20 + arm %d × 0.75 + strength %d × 0.25) × %.1f%% stamina"%[
		actor.attributes.get("Arm swing",65),actor.attributes.get("Strength",65),fatigue(actor)*100.]

static func ratings(actor:Node3D) -> String:
	return rating_terms(actor)+" = %.1f km/h"%kmh(actor)
