extends RefCounted

const Swing := preload("res://scripts/match_attack.gd")
const HandPose := preload("res://scripts/hand_setting_pose.gd")
const Flight := preload("res://scripts/pass_flight.gd")

signal ranked_bounce(speed:float,depth:float,rise:float)

var game
var frame: Node3D
var setter: Node3D
var hitter: Node3D
var passer: Node3D
var swing: Node3D
var hidden_actor: Node3D
var ball: MeshInstance3D
var age := 0.
var phase := ""
var origin := Vector3.ZERO
var velocity := Vector3.ZERO
var contact := Vector3.ZERO
var pin := Vector3.ZERO
var arrival := 0.
var elapsed := 0.
var middle := false
var net_contact := {}
var released_at := -INF
var strikes := 0
var step_debt := 0.
var spin_rate := 0.

func configure(view: Control) -> void:
	game=view.game
	setter=view.team_benches.actor(Color.WHITE,false)
	hitter=view.team_benches.actor(Color.WHITE,false)
	swing=Swing.new()
	game.frames[0].add_child(swing)
	var status := Label.new()
	swing.add_child(status)
	status.hide()
	swing.configure_for_match(hitter,status)
	swing.struck.connect(on_struck)
	ball=MeshInstance3D.new()
	ball.mesh=game.ball.mesh
	ball.material_override=game.ball.material_override
	game.frames[0].add_child(ball)
	ball.hide()

func prepare(side: int, actor: Node3D, receiver: Node3D, setting_profile: Dictionary, setting_x: float, middle_: bool, lane_x: float, hitter_profile: Dictionary={}) -> void:
	clear_rep()
	frame=game.frames[side]
	for node: Node3D in [setter,hitter,swing,ball]:
		if node.get_parent()!=frame: node.reparent(frame,false)
		node.transform=Transform3D.IDENTITY
	hidden_actor=actor
	actor.hide()
	for player: Node3D in [setter,hitter]:
		player.team_color=actor.team_color
		player.shirt_fabric.set_shader_parameter("club_accent",actor.shirt_fabric.get_shader_parameter("club_accent"))
		player.shirt_fabric.set_shader_parameter("fabric",actor.team_color)
	setter.apply_profile(setting_profile)
	hitter.apply_profile(actor.base_attributes if hitter_profile.is_empty() else hitter_profile)
	middle=middle_
	setter.position=Vector3(setting_x,game.PLAYER_GROUND_Y,3.12)
	setter.rotation.y=PI*.5
	setter.reset_ready_idle()
	hitter.position=Vector3(lane_x+(.34*signf(lane_x) if not middle else -.75),game.PLAYER_GROUND_Y,1.35)
	hitter.reset_ready_idle()
	passer=hitter if receiver==actor else receiver
	if passer!=hitter:
		passer.position=Vector3(lane_x*.73,game.PLAYER_GROUND_Y,1.06)
	contact=setter.position+Vector3(.18,setter.height_cm*.0109,-.08)
	pin=Vector3(lane_x,0.,game.Net.NET_Z-.68)
	age=0.
	elapsed=0.
	step_debt=0.
	spin_rate=0.
	released_at=-INF
	phase="load"
	ball.show()

func lob(from: Vector3, to: Vector3, time: float) -> void:
	origin=from
	velocity=(to-from)/time+Vector3.UP*.5*Flight.GRAVITY*time
	elapsed=0.
	arrival=time

func advance(delta: float, coach: Node3D, toss: RefCounted) -> bool:
	const STEP := 1./60.
	step_debt=minf(step_debt+delta,STEP*5.)
	while step_debt+.000001>=STEP:
		step_debt=maxf(0.,step_debt-STEP)
		if not step(STEP,coach,toss): return false
	return true

func step(delta: float, coach: Node3D, toss: RefCounted) -> bool:
	age+=delta
	if phase=="load":
		var at: Vector3=toss.toss(coach,clampf((age-.15)/.65,0.,1.))
		ball.position=frame.to_local(at)
		if age>=.80:
			phase="toss"
			var direction := (ball.position-passer.position).slide(Vector3.UP).normalized()
			lob(ball.position,passer.position+direction*.39+Vector3.UP*(passer.height_cm*.006),1.12)
		return true
	if phase=="set":
		var push: Vector3=frame.global_basis*(pin-contact).slide(Vector3.UP).normalized()
		HandPose.standing_set(setter,frame.to_global(contact),Vector3.ZERO,push,age-released_at,1.)
		swing.tick_attack(delta)
		if phase=="set":
			ball.position=swing.ball.position
			ball.rotation=swing.ball.rotation
			if swing.stage==swing.Stage.MISS or not swing.enabled:
				ball.hide()
				phase="done"
		return true
	if phase=="done":
		if swing.enabled: swing.tick_attack(delta)
		return swing.enabled
	elapsed+=delta
	ball.position=origin+velocity*minf(elapsed,arrival)+Vector3.DOWN*.5*Flight.GRAVITY*pow(minf(elapsed,arrival),2.)
	if phase in ["hit","bounce"]:
		var axis := Vector3.UP.cross(velocity).normalized()
		if not axis.is_zero_approx(): ball.rotate(axis,TAU*spin_rate*delta)
	if phase=="toss":
		var direction := (ball.position-passer.position).slide(Vector3.UP)
		passer.rotation.y=atan2(direction.x,direction.z)
		var index: int=game.players.find(passer)
		var platform = game.platforms[index] if index>=0 else swing.bump
		platform.setter=passer
		var weight := smoothstep(-.33,-.06,elapsed-arrival)
		platform.apply_pose(platform.contact_frame,weight)
		if elapsed>=arrival:
			phase="pass"
			game.play_touch()
			lob(ball.position,contact,1.04)
		return true
	if phase=="pass":
		var push: Vector3=frame.global_basis*(pin-contact).slide(Vector3.UP).normalized()
		HandPose.standing_set(setter,frame.to_global(contact),Vector3.ZERO,push,elapsed-arrival,smoothstep(-.34,-.08,elapsed-arrival))
		if elapsed>=arrival:
			game.play_touch()
			start_set()
		return true
	if phase=="hit" and elapsed>=arrival:
		if net_contact.is_empty():
			game.play_floor_impact(velocity.length())
			var bounce := velocity.slide(Vector3.UP)*.27+Vector3.UP*clampf(-velocity.y*.58,2.0,7.3)
			var depth:float=ball.position.z-game.Net.NET_Z
			if absf(ball.position.x)<=4.5 and depth>=0. and depth<=3.5 and velocity.length()>=18. and bounce.y>=3.8:
				ranked_bounce.emit(velocity.length(),depth,bounce.y)
			origin=ball.position
			velocity=bounce
			spin_rate*=.55
			elapsed=0.
			arrival=Flight.landing_time(origin,velocity)
			phase="bounce"
		else:
			game.play_ball_impact(&"net")
			phase="done"
			ball.hide()
	elif phase=="bounce" and elapsed>=arrival:
		ball.hide()
		phase="done"
	if swing.enabled: swing.tick_attack(delta)
	return true

func start_set() -> void:
	var vertical: float=game.Player.Profile.trained_jump_inches(hitter.attributes,"Attack jump")
	swing.jump.max_height=vertical*.0254+.2032
	swing.personalized_contact=true
	swing.standing_contact=maxf(1.75,game.Player.Profile.attack_standing_reach(hitter.attributes)-.14)
	swing.chase_late_sets=true
	swing.cpu_pin_attack=not middle
	swing.cpu_middle_attack=middle
	swing.middle_zero=middle
	swing.diagonal_entry=not middle
	swing.timing_at_player=true
	swing.spike_strength=.94
	var apex: float=maxf(contact.y+.63,swing.set_contact_height()+(.20 if middle else 1.14))
	var high: float=sqrt(2.*Flight.GRAVITY*(apex-contact.y))
	var hit_at: float=maxf(.44,(high+sqrt(maxf(0.,2.*Flight.GRAVITY*(apex-swing.set_contact_height(apex)))))/Flight.GRAVITY)
	var set_motion := (pin-contact).slide(Vector3.UP)/hit_at+Vector3.UP*high
	var target := Vector3(signf(pin.x)*maxf(1.,absf(pin.x)*.66),Flight.FLOOR,game.Net.NET_Z+4.0)
	swing.start_set(hitter,contact,set_motion,pin,target,0.,false)
	swing.ball.hide()
	released_at=age
	phase="set"

func on_struck(_actor: Node3D, point: Vector3, motion: Vector3, spin: float) -> void:
	origin=frame.to_local(point)
	velocity=frame.global_basis.inverse()*motion
	spin_rate=spin
	elapsed=0.
	arrival=Flight.landing_time(origin,velocity)
	net_contact=game.Net.first_hit(func(time: float): return origin+velocity*time+Vector3.DOWN*.5*Flight.GRAVITY*time*time,0.,arrival)
	if not net_contact.is_empty(): arrival=net_contact.time
	strikes+=1
	game.play_ball_impact(&"spike")
	phase="hit"

func clear_rep() -> void:
	if is_instance_valid(hidden_actor): hidden_actor.show()
	hidden_actor=null
	if is_instance_valid(swing): swing.enabled=false

func close() -> void:
	clear_rep()
	if is_instance_valid(swing): swing.struck.disconnect(on_struck)
	for node: Node in [setter,hitter,swing,ball]:
		if is_instance_valid(node): node.queue_free()
