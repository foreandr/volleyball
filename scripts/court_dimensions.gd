extends RefCounted

const WIDTH := 10.0
const HALF_WIDTH := WIDTH * .5
const HALF_LENGTH := 9.0
const NET_Z := 4.0
const LINE_MARGIN := .03

static func contains(point: Vector3, margin := 0.) -> bool:
	return absf(point.x)<=HALF_WIDTH+margin and absf(point.z-NET_Z)<=HALF_LENGTH+margin

static func grounded_service_foot_over_line(rig: Skeleton3D, court: Node3D) -> bool:
	var line := NET_Z-HALF_LENGTH-LINE_MARGIN
	for side in ["l","r"]:
		var ankle := court.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("foot_"+side)).origin))
		var toe := court.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("ball_"+side)).origin))
		var forward := (toe-ankle).slide(Vector3.UP).normalized()
		# Project the toe box and heel from their rig landmarks onto the sole.
		var tip := toe+forward*.055
		var heel := ankle-forward*.045
		if (toe.y<=.085 and tip.z>=line) or (ankle.y<=.125 and heel.z>=line): return true
	return false
