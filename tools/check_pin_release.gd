extends SceneTree

# Reconstruct #11's recorded right-pin contact at 20:24. The trajectory
# below is an in-bounds drive to isolate energy transfer from wipe selection.
const Palm = preload("res://scripts/spike_palm_contact.gd")
const Shots = preload("res://scripts/cpu_attack_shots.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var start := Vector3(-4.311276,3.141959,1.825065)
	var hand := Vector3(2.119818,-.700207,7.439274)
	var incoming := Vector3(-2.835531,-4.969482,-.147672)
	var pose := {"normal":Vector3(.54628,-.210042,.81084),"shoulder":start-Vector3(.218166,.794348,.060033),
		"points":[Vector3(-4.388293,2.936755,1.818512),Vector3(-4.384225,3.055522,1.804282),Vector3(-4.405603,2.861392,1.794405)]}
	var prior := pose.duplicate(true)
	for i in 3:
		prior.points[i]-=hand*.489288/60.
		pose.points[i]+=hand*.510712/60.
	var actor=load("res://scripts/match_attack.gd").new()
	actor.rally_shot="spike"
	actor.cpu_pin_attack=true
	var ok:=true
	for old in [true,false]:
		var impact:=Palm.sweep(prior,pose,start-incoming*.489288/60.,start+incoming*.510712/60.,1./60.,false,-1.,not old and actor.use_solid_drive_pad())
		if impact.is_empty():
			ok=false
			continue
		var motion:=Palm.outgoing(impact,Vector3(8.,-4.,21.),false,true)
		var playable:=Shots.playable_drive(impact.point,motion,14.)
		print("Old pad ",old," playable ",playable," km/h ",motion.length()*3.6)
		if playable==old: ok=false
	actor.free()
	quit(0 if ok else 1)
