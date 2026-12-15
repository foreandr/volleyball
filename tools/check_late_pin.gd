extends Node
# Run the scene with APPDATA pointing at qa_live_perf containing an isolated
# copy of the career checkpoint. Recreates the T3 falling pin at 20:41:47.
# The aim change timings are reconstructed from airborne_attack_read.
var packed
func _ready():
	if not "qa_live_perf" in OS.get_user_data_dir():
		get_tree().quit(2)
		return
	packed=load("res://scenes/offline_match.tscn")
	CareerSession.athlete_menu=true
	CareerSession.play_season_match()
	get_tree().scene_changed.connect(ready_match.bind(get_tree()),CONNECT_ONE_SHOT)
static func ready_match(tree):
	var page=tree.current_scene
	for i in 80: await tree.process_frame
	print("Career resumed ",page.season_match," rallies ",page.game.rallies," fps ",Engine.get_frames_per_second())

	page.set_process(false)
	var g=page.game
	var i:=9
	var f=g.frames[1]
	var a=g.players[i]
	if a.handedness!="Left":
		tree.quit(2)
		return
	print("PLAYER ",a.handedness," ",a.get_meta("school_jersey_number",0)," ",g.setter_zones)
	g.phase=g.Phase.LIVE
	g.serve.moved_after_contact=true
	g.possession_team=1
	g.flight_kind="pass"
	g.last_player=8
	g.rally_setter=6
	g.touches=2
	g.setter_zones[1]=6
	g.actual_tempo=3
	g.last_set_apex=6.052125
	a.position=Vector3(-4.98812,.04,1.136588)
	a.rotation.y=.34832
	g.launch(Vector3(2.072315,2.79257,8.202298),Vector3(1.21605,7.99703,-1.717782),"set",6,0.,i,f.to_global(Vector3(-4.05,2.825,2.59136)),Vector3.INF,Vector3.INF,false,false,1.626318)
	var driver=g.attackers[1]
	for j in 125:
		if j==75 or j==83:
			g.final_pin_read=g.flight_number
			g.attack_aim_flight=g.flight_number
			driver.deferred_shot_read=false
			driver.swing_aim=Vector3(3.6,.145,7.3) if j==75 else Vector3(-3.95,.145,11.5)
			driver.align_attack_contact(driver.approach_intercept)
			driver.shot_plan="Sharp crosscourt" if j==75 else "Open line"
		g.tick_match_step(1./60.,page.ground,false)
		if j>90 and j<105: print("FRAME ",j," ",a.position," ",f.to_local(g.ball.global_position)," ",driver.previous_hand_sample.get("points",[])," ",driver.pin_arrival)
		if g.flight_kind!="set" or g.phase!=g.Phase.LIVE: break
	print("RESULT ",g.flight_kind," ",driver.nearest_swing_palm," ",g.attack_decision)
	var end=f.to_local(g.flight_point(g.duration))
	print("LAND ",end," ",g.net_hit)
	tree.quit(int(g.flight_kind!="spike" or g.last_player!=i or driver.strike_sample.is_empty() or not g.net_hit.is_empty() or absf(end.x)>4.5 or end.z<=4 or end.z>13))
