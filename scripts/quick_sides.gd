extends VBoxContainer

const Icons=preload("res://scripts/menu_action_icons.gd")
const PAD=preload("res://assets/menu/controller.svg")
const Xbox=preload("res://scripts/xbox_controls.gd")
const KEYBOARD=-1
const EMPTY=-2
var seats=[EMPTY,EMPTY]
var devices=[]
var rows=[]
var held={}
var first_pad_seen=false
var instruction:Label
var advance=Button.new()
var next:Callable

func configure(on_next:Callable,back:Callable):
	next=on_next
	add_theme_constant_override("separation",16)
	var heads=HBoxContainer.new()
	add_child(heads)
	for title in ["Play left","Watch CPU vs CPU","Play right"]:
		var label=Label.new()
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.text=title
		heads.add_child(label)
	var host=VBoxContainer.new()
	host.name="Devices"
	add_child(host)
	instruction=Label.new()
	instruction.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	instruction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	add_child(instruction)
	var hints=HBoxContainer.new()
	hints.alignment=BoxContainer.ALIGNMENT_CENTER
	add_child(hints)
	if Xbox.keyboard_prompts():
		var keys=Label.new()
		keys.text="Left / Right: choose side     Enter: continue     Esc: back"
		hints.add_child(keys)
	else:
		Xbox.prompts(hints,[["D-pad Left/Right","Choose side"],["A","Continue"],["B","Back"]])
	add_child(advance)
	advance.name="Continue"
	advance.custom_minimum_size.y=48
	advance.pressed.connect(func():next.call(seats.duplicate(),devices.duplicate()))
	var cancel=Button.new()
	cancel.text="Back"
	cancel.pressed.connect(back)
	add_child(cancel)
	Input.joy_connection_changed.connect(refresh)
	refresh()
	advance.grab_focus()

func refresh(_id:=0,_connected:=true):
	var pads=Array(Input.get_connected_joypads())
	if pads.is_empty():pads.append(KEYBOARD)
	set_devices(pads.slice(0,2))

func set_devices(ids:Array):
	devices=ids
	for side in 2:
		if not seats[side] in devices:seats[side]=EMPTY
	# Default a solo controller to play rather than silently spectate.
	# A deliberate Watch selection stays selected for this screen, including reconnects.
	if devices.any(func(id):return id>=0) and not first_pad_seen:
		first_pad_seen=true
		if devices.size()==1 and seats==[EMPTY,EMPTY]:seats[0]=devices[0]
	held.clear()
	rows.clear()
	var host=get_node("Devices")
	for old in host.get_children():
		host.remove_child(old)
		old.queue_free()
	for id in devices:
		var row=HBoxContainer.new()
		host.add_child(row)
		rows.append(row)
		for slot in 3:
			var b=Button.new()
			b.focus_mode=Control.FOCUS_NONE
			b.custom_minimum_size.y=84
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_constant_override("icon_max_width",44)
			b.pressed.connect(assign.bind(id,slot))
			row.add_child(b)
	draw_seats()

func slot_for(id:int)->int:
	return [0,2][seats.find(id)] if id in seats else 1

func assign(id:int,slot:int):
	if not id in devices or slot<0 or slot>2:return
	if slot!=1 and seats[slot/2] not in [EMPTY,id]:return
	if id in seats:seats[seats.find(id)]=EMPTY
	if slot!=1:seats[slot/2]=id
	draw_seats()
	advance.grab_focus()

func draw_seats():
	for i in devices.size():
		var slot=slot_for(devices[i])
		for j in 3:
			var b:Button=rows[i].get_child(j)
			b.icon=PAD if j==slot else null
			b.text=("P%d"%(i+1) if devices[i]!=KEYBOARD else "Keyboard") if j==slot else ("‹" if j<slot else "›")
			b.add_theme_stylebox_override("normal",MenuPresentation.box(Color("225954" if j==slot else "112333"),Color("77e5ce" if j==slot else "284253"),2))
	var split=not EMPTY in seats
	var watching=seats==[EMPTY,EMPTY]
	instruction.text="Both teams are CPU-controlled. Choose left or right to play." if watching else ("Both teams have players." if split else "You control the selected team. Move to Watch for CPU vs CPU.")
	advance.text="Split screen" if split else "Continue"
	advance.icon=Icons.texture("split" if split else "play")

static func direction(event:InputEvent,latch:Dictionary)->int:
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_LEFT_X:
		if absf(event.axis_value)<.35:latch.erase(event.device)
		if absf(event.axis_value)>.65 and not latch.has(event.device):
			latch[event.device]=true
			return signi(int(signf(event.axis_value)))
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_DPAD_LEFT:return -1
		if event.button_index==JOY_BUTTON_DPAD_RIGHT:return 1
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_LEFT:return -1
		if event.keycode==KEY_RIGHT:return 1
	return 0

func _input(event):
	if is_instance_valid(MenuPresentation.loading_screen) or devices.is_empty():return
	var step=direction(event,held)
	if not step:return
	var id:int=devices[0] if event is InputEventKey else event.device
	if not id in devices:return
	assign(id,slot_for(id)+step)
	get_viewport().set_input_as_handled()
