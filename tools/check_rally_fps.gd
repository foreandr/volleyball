extends "res://tools/check_career_pin_swings.gd"
func run():
	if not "qa_live_perf" in OS.get_user_data_dir(): quit(1);return
	seed(421)
	var page=await load_career_match()
	var g=page.game
	var fps=int(OS.get_cmdline_user_args()[0])
	print("TRACE_PATH ",ProjectSettings.globalize_path(g.trace.path))
	for n in 10:
		seed(491+n)
		g.service_team=0
		g.begin_point()
		g.phase=g.Phase.LIVE
		g.possession_team=1
		g.touches=1
		g.first_ball_source="serve"
		g.serve.moved_after_contact=true
		g.flight_number=10*n+n
		var f=g.frames[1]
		var source=Vector3(0,1.5,-3.)
		var v=g.Flight.target_velocity(source,{"position":Vector2(-1.+(n%3)*.75,2.9),"height":5.,"fit":"height","end_y":1.93},0.)
		g.launch(f.to_global(source),f.global_basis*v,"pass",g.first_on(1)+2)
		var start=g.match_clock
		var seen=g.flight_number
		var hitter=-1
		var jumped=-1.
		var peak=0.
		var last=Vector3.ZERO
		var last_time=0.
		var hit=false
		var received=false
		var tr=[]
		for frame in fps*7:
			await process_frame
			g.tick_match(1./fps,page.ground)
			var t=g.match_clock-start
			if g.flight_number!=seen:
				seen=g.flight_number
				tr.append([g.flight_kind,g.last_player,snapped(t-g.elapsed,.001),snapped(g.velocity.length()*3.6,.1),g.stroke,g.last_was_block,frame+1])
				if g.flight_kind=="set": hitter=g.expected_hitter
				if g.flight_kind=="spike": hit=true
				elif hit and not g.last_was_block: received=true
			if hitter>=0 and not hit:
				var pos=g.players[hitter].position
				if pos.y>.04 and jumped<0: jumped=t
				if last_time>0 and t>last_time: peak=max(peak,(pos-last).slide(Vector3.UP).length()/(t-last_time))
				last=pos
				last_time=t
			# Finish on a common 100 ms boundary after a dig. Otherwise a low-FPS
			# frame can advance extra ticks before we reset the next point.
			if g.phase!=g.Phase.LIVE: break
			if ((frame+1)*10)%fps==0 and (received or t>=4.49999): break
		print("GRID ",JSON.stringify([fps,n,jumped,peak,tr]))
	quit()
