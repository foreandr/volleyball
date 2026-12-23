extends SceneTree

var failures:Array[String]=[]
var issues:Dictionary={}
var steps:=0
var captures:=OS.get_environment("VOLLEY_UI_CAPTURES")
var mode:="mouse"
var perf:Dictionary={}

func _initialize() -> void:
	run.call_deferred()

func settle(frames:=3) -> void:
	for i in frames: await process_frame

func check(ok:bool, description:String) -> bool:
	steps+=1
	if not ok:
		failures.append(mode+" "+description)
		push_error(failures.back())
	return ok

func button(id:String) -> Button:
	for b:Button in current_scene.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and (b.name==id or b.text==id):return b
	return null

func tap(code:int, joy:bool) -> void:
	for down in [true,false]:
		var event:InputEvent
		if joy:
			var pad:=InputEventJoypadButton.new()
			pad.button_index=code
			pad.pressed=down
			event=pad
		else:
			var key:=InputEventKey.new()
			key.keycode=code
			key.physical_keycode=code
			key.pressed=down
			event=key
		root.push_input(event,true)
		await process_frame

func mouse_click(pos:Vector2,code:=MOUSE_BUTTON_LEFT) -> void:
	var hover:=InputEventMouseMotion.new()
	hover.position=pos
	root.push_input(hover,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=pos
		event.button_index=code
		event.pressed=down
		root.push_input(event,true)
	await settle()

func visible_area(c:Control) -> Rect2:
	var rect:=root.get_visible_rect()
	var parent:=c.get_parent()
	while parent:
		if parent is Control and parent.clip_contents:rect=rect.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return rect

func focus_button(target:Button) -> bool:
	var start:=root.gui_get_focus_owner()
	if not start:return false
	var pending:Array[Control]=[start]
	var paths:Dictionary={start:[]}
	while not pending.is_empty():
		var here:Control=pending.pop_front()
		if here==target:break
		var moves: Array=[KEY_TAB] if mode=="keyboard" else [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]
		for i in moves.size():
			var neighbor:=here.find_next_valid_focus() if mode=="keyboard" else here.find_valid_focus_neighbor(i)
			if neighbor and not paths.has(neighbor):
				paths[neighbor]=paths[here]+[moves[i]]
				pending.append(neighbor)
	if not paths.has(target):return false
	for code:int in paths[target]:await tap(code,mode=="controller")
	return root.gui_get_focus_owner()==target

func activate(id:String) -> bool:
	var b:=button(id)
	if not check(b!=null,"missing "+id):return false
	if mode=="mouse":
		for i in 22:
			var area:=visible_area(b)
			var center:=b.get_global_rect().get_center()
			if area.has_point(center):
				await mouse_click(center)
				return true
			await mouse_click(area.get_center(),MOUSE_BUTTON_WHEEL_DOWN if center.y>area.end.y else MOUSE_BUTTON_WHEEL_UP)
		return check(false,"cannot scroll to "+id)
	if not check(await focus_button(b),"cannot navigate to "+id):return false
	await tap(JOY_BUTTON_A if mode=="controller" else KEY_ENTER,mode=="controller")
	await settle()
	return true

func audit(page:String) -> void:
	for node:Control in current_scene.find_children("*","Control",true,false):
		if not node.is_visible_in_tree() or not (node is Label or node is Button):continue
		if node.text.strip_edges().is_empty():continue
		var rect:=node.get_global_rect()
		if not visible_area(node).intersects(rect):continue
		if node is Label and node.autowrap_mode==TextServer.AUTOWRAP_OFF and not node.clip_text and node.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING:
			var full:Vector2=node.get_theme_font("font").get_multiline_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,node.get_theme_font_size("font_size"))
			if full.x>node.size.x+2.:issues[page+" | "+node.text.left(75)]="text wider than label"
		if rect.end.x>visible_area(node).end.x+4. and rect.position.x<visible_area(node).end.x:
			issues[page+" | "+node.text.left(75)]="right edge clipped"
	if mode=="mouse" and not captures.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join(page+".png"))

func back() -> void:
	if mode=="mouse":await activate("Back")
	else:await tap(JOY_BUTTON_B if mode=="controller" else KEY_ESCAPE,mode=="controller")
	await settle()

func loaded(file:String) -> bool:
	var menu=root.get_node("MenuPresentation")
	var deadline:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		if current_scene and current_scene.scene_file_path.get_file()==file and not is_instance_valid(menu.loading_screen):
			await settle()
			return true
		await process_frame
	return check(false,"load "+file)

func entry_input(lineup:Control,down:bool) -> void:
	if mode=="mouse":
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		click.position=lineup.enter_button.get_global_rect().get_center()
		root.push_input(click,true)
	elif mode=="controller":
		var pad:=InputEventJoypadButton.new()
		pad.button_index=JOY_BUTTON_A
		pad.pressed=down
		root.push_input(pad,true)
	else:
		var key:=InputEventKey.new()
		key.keycode=KEY_ENTER
		key.pressed=down
		root.push_input(key,true)

func start_and_pause() -> void:
	var menu=root.get_node("MenuPresentation")
	if not await activate("Start match"):return
	var deadline:=Time.get_ticks_msec()+45000
	while Time.get_ticks_msec()<deadline and (not is_instance_valid(menu.match_lineup) or not menu.match_lineup.ready_to_enter):
		await process_frame
	if not check(is_instance_valid(menu.match_lineup) and menu.match_lineup.ready_to_enter,"Start opens ready lineup"):return
	var lineup:Control=menu.match_lineup
	await settle()
	entry_input(lineup,true)
	await process_frame
	entry_input(lineup,false)
	check(lineup.hold_source.is_empty() and not menu.dismiss_fact,"short press leaves lineup open")
	entry_input(lineup,true)
	if not check(not lineup.hold_source.is_empty(),"hold enters lineup"):return
	if not await loaded("offline_match.tscn"):return
	if mode=="controller":
		check(not current_scene.game.spectator,"controller enters as player, not spectator")
	await tap(JOY_BUTTON_START if mode=="controller" else KEY_ESCAPE, mode=="controller")
	if not check(current_scene.pause_menu.visible,"open pause menu"):return
	if mode=="mouse":
		await mouse_click(current_scene.pause_menu.primary.get_global_rect().get_center())
	else:await tap(JOY_BUTTON_B if mode=="controller" else KEY_ESCAPE,mode=="controller")
	check(not current_scene.pause_menu.visible,"resume gameplay")
	if mode=="controller" and DisplayServer.get_name()!="headless":
		var match_page=current_scene
		if match_page.warmup:match_page.skip_warmup()
		await settle(90)
		if not captures.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(captures.path_join("live-match.png"))
		var times:Array[float]=[]
		var total:=0.
		var previous:=Time.get_ticks_usec()
		var rallies:int=match_page.game.rallies
		for i in 900:
			await process_frame
			var now:=Time.get_ticks_usec()
			var ms:=(now-previous)*.001
			times.append(ms)
			total+=ms
			previous=now
		times.sort()
		perf={"fps":times.size()*1000./total,"p95_ms":times[855],"max_ms":times.back(),
			"frames":times.size(),"rallies_advanced":match_page.game.rallies-rallies,"six_on_six":match_page.game.six_on_six(),"focused_at_end":root.has_focus()}

func run_routes() -> void:
	await audit("home")
	for id in ["Animations","MyGym"]:
		var home_button:=current_scene.find_child(id,true,false) as Button
		check(is_instance_valid(home_button) and home_button.icon!=null,"home icon for "+id)
	check(button("Play")!=null and button("SplitScreen")==null,"Quick Play replaces separate split mode")
	for id in ["Drills","Animations"]:
		var locked:=current_scene.find_child(id,true,false) as Button
		check(locked.disabled and locked.focus_mode==Control.FOCUS_NONE,"Home "+id+" unavailable")
		if mode=="mouse":
			await mouse_click(locked.get_global_rect().get_center())
			check(current_scene.route=="Home","disabled "+id+" stays on Home")
	if not await activate("My Career") or not await loaded("story.tscn"):return
	await audit("career-entry")
	await back()
	if not await loaded("main.tscn"):return
	current_scene.go("drills") # Exercise drill menus independently of the disabled Home entry.
	if not await loaded("drills.tscn"):return
	if not await activate("Serving"):return
	check(current_scene.category=="Serving","open serving drills")
	await audit("serving-drills")
	await back()
	check(current_scene.category.is_empty(),"return to drill categories")
	await back()
	if not await loaded("main.tscn"):return
	for page in ["Settings","Create / Edit","Quick Play"]:
		if not await activate(page):return
		if not check(current_scene.route==page,"open "+page):return
		await audit(page.replace(" / ","-"))
		if page=="Create / Edit":
			var cards:=current_scene.find_child("Players",true,false).get_parent()
			for card:Button in cards.get_children():
				check(card.disabled==(card.name!=&"Players"),"editor availability "+str(card.name))
				if card.disabled: check(card.focus_mode==Control.FOCUS_NONE,"skip disabled "+str(card.name))
		if page=="Settings":
			for tab in ["Graphics","Controls","Sound"]:
				if not await activate(tab):return
				check(current_scene.SETTINGS[current_scene.tab_index]==tab,"select "+tab)
				await audit(tab)
		if page=="Quick Play":
			check(button("Custom match")==null,"custom match disabled")
			if not await activate("Continue"):return
			await audit("teams")
			if not await activate("Roster0"):return
			await audit("roster")
			await back()
			if not check(not is_instance_valid(current_scene.quick_browser.roster_page),"close roster"):return
			await back()
		await back()
		if not check(current_scene.route=="Home","back from "+page):return
	current_scene.show_quick_play()
	await settle()
	if mode=="controller":
		var side_picker:Control=button("Continue").get_parent()
		var pads=Input.get_connected_joypads()
		# An injected device lets the same route test work without attached hardware.
		var pad_id:int=pads[0] if pads.size()==1 else 0
		side_picker.first_pad_seen=false
		side_picker.seats=[side_picker.EMPTY,side_picker.EMPTY]
		side_picker.set_devices([pad_id])
		check(side_picker.slot_for(pad_id)==0,"single controller defaults to play")
		for expected in [1,2,1,0]:
			var event:=InputEventJoypadButton.new()
			event.device=pad_id
			event.button_index=JOY_BUTTON_DPAD_RIGHT if expected>side_picker.slot_for(pad_id) else JOY_BUTTON_DPAD_LEFT
			event.pressed=true
			root.push_input(event,true)
			await process_frame
			event=event.duplicate() as InputEventJoypadButton
			event.pressed=false
			root.push_input(event,true)
			await process_frame
			check(side_picker.slot_for(pad_id)==expected,"controller selects side %d"%expected)
			if expected==1:
				side_picker.set_devices([pad_id])
				check(side_picker.slot_for(pad_id)==1,"refresh preserves Watch selection")
	if not await activate("Continue"):return
	await settle()
	if mode=="mouse":
		if not await activate("Next"):return
	else:await tap(JOY_BUTTON_A if mode=="controller" else KEY_ENTER,mode=="controller")
	await settle()
	await audit("options")
	await start_and_pause()

func run() -> void:
	if OS.get_environment("VOLLEY_UI_PROFILE").replace("\\","/").simplify_path()!=OS.get_user_data_dir().simplify_path():
		push_error("Run through tools/test_release_ui.py to use an isolated profile")
		quit(1)
		return
	var dims:=OS.get_environment("VOLLEY_UI_SIZE").split("x")
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(int(dims[0]),int(dims[1]))
	root.get_node("StorySession").save_match_preference("exhibition",{"sizes":[6,6],"controller":-1})
	for device in ["mouse","keyboard","controller"]:
		mode=device
		root.get_node("MenuPresentation").return_page="Home"
		change_scene_to_file("res://scenes/main.tscn")
		await scene_changed
		await settle(8)
		await run_routes()
	print("RELEASE_UI ",JSON.stringify({"checks":steps,"failures":failures,"layout_findings":issues,"fps_sample":perf,"window_size":[root.size.x,root.size.y]}))
	quit(int(not failures.is_empty() or not issues.is_empty()))
