extends RefCounted

# Replay samples stop at the whistle. Finish the last partial tick to the
# logged ground contact, then continue the rebound in world space.
static func finish(g, frames, tick, landing:Vector3, restitution:float, carry:float):
	var elapsed=tick-(frames.size()-1)
	if elapsed<=0.:return
	var last:Vector3=frames[-1].ball.origin
	var step:Vector3=frames[-2].ball.origin-frames[-3].ball.origin
	var remaining=last.distance_to(landing)/maxf(.001,step.length())
	g.ball.show()
	if elapsed<remaining:
		g.ball.global_position=last.lerp(landing,elapsed/remaining)
	else:
		var dt=(elapsed-remaining)/30.
		var velocity=Vector3(step.x*carry,-step.y*restitution,step.z*carry)*30.
		g.ball.global_position=landing+velocity*dt+Vector3.DOWN*4.9*dt*dt
	g.ball.rotate_y(elapsed*.34)
	for j in g.players.size():
		var p=g.players[j]
		var delta:Vector3=frames[-1].actors[j].root.origin-frames[-2].actors[j].root.origin
		p.position+=delta.limit_length(.24)*elapsed
		p.position.y=maxf(.04,p.position.y-.00545*elapsed*elapsed)
