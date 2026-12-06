extends RefCounted

const GLYPHS := {
	"A":preload("res://assets/input/xbox/A.png"),
	"Aim":preload("res://assets/input/xbox/Aim.png"),
	"B":preload("res://assets/input/xbox/B.png"),
	"LB":preload("res://assets/input/xbox/LB.png"),
	"LS":preload("res://assets/input/xbox/LS.png"),
	"LT":preload("res://assets/input/xbox/LT.png"),
	"Menu":preload("res://assets/input/xbox/Menu.png"),
	"Move":preload("res://assets/input/xbox/Move.png"),
	"RB":preload("res://assets/input/xbox/RB.png"),
	"RS":preload("res://assets/input/xbox/RS.png"),
	"RT":preload("res://assets/input/xbox/RT.png"),
	"X":preload("res://assets/input/xbox/X.png"),
	"Y":preload("res://assets/input/xbox/Y.png"),
}

const FACE := [JOY_BUTTON_A,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_B]
const AUX := [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_START,JOY_BUTTON_LEFT_STICK]
const NAMES := {JOY_BUTTON_A:"A",JOY_BUTTON_B:"B",JOY_BUTTON_X:"X",JOY_BUTTON_Y:"Y",JOY_BUTTON_LEFT_SHOULDER:"LB",JOY_BUTTON_RIGHT_SHOULDER:"RB",JOY_BUTTON_RIGHT_STICK:"RS",JOY_BUTTON_START:"Menu",JOY_BUTTON_LEFT_STICK:"LS"}
const CONTROLS := ["Primary action","Left action","Middle action","Right action","Left modifier","Right modifier","Serve aim height","Pause","Show / hide set arc"]

static func keyboard_prompts() -> bool:
	return StorySession.game_options.get_value("controls","keyboard_prompts",false)

static func hint(action: String, keyboard: String) -> String:
	return keyboard if keyboard_prompts() else action

static func auxiliary_bindings() -> Array:
	var mapping: Array=StorySession.game_options.get_value("xbox","aux",AUX).duplicate()
	if mapping.size()==4: mapping.append(JOY_BUTTON_LEFT_STICK)
	return mapping

static func physical(logical: int) -> int:
	var slot := FACE.find(logical)
	if slot>=0: return StorySession.pad_bindings[slot]
	var auxiliary := AUX.find(logical)
	return auxiliary_bindings()[auxiliary] if auxiliary>=0 else logical

static func trigger(left: bool) -> JoyAxis:
	var swapped := bool(StorySession.game_options.get_value("xbox","swap_triggers",false))
	return JOY_AXIS_TRIGGER_LEFT if left!=swapped else JOY_AXIS_TRIGGER_RIGHT

static var dpad_icons:Dictionary={}

static func dpad_icon(direction:int) -> Texture2D:
	if dpad_icons.has(direction): return dpad_icons[direction]
	var degrees:int={JOY_BUTTON_DPAD_UP:0,JOY_BUTTON_DPAD_RIGHT:90,JOY_BUTTON_DPAD_DOWN:180,JOY_BUTTON_DPAD_LEFT:270}[direction]
	var picture:=Image.new()
	picture.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="36" height="36"><path d="M12 2h12v10h10v12H24v10H12V24H2V12h10z" fill="#303b44" stroke="#dfe9eb"/><path d="m18 4 5 6H13z" fill="#fff" transform="rotate(%d 18 18)"/></svg>'%degrees)
	dpad_icons[direction]=ImageTexture.create_from_image(picture)
	return dpad_icons[direction]

static var view_icon: Texture2D
static var dpad_horizontal_icon: Texture2D
static var dpad_vertical_icon: Texture2D

static func glyph(control: Variant) -> Texture2D:
	if control is String and control=="D-pad Left/Right":
		if not dpad_horizontal_icon:
			var image := Image.new()
			image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="42" height="32"><path d="M16 3h10v8h10v10H26v8H16v-8H6V11h10z" fill="#303b44" stroke="#dfe9eb"/><path d="m9 16 5-3v6z M33 16l-5-3v6z" fill="white"/></svg>')
			dpad_horizontal_icon=ImageTexture.create_from_image(image)
		return dpad_horizontal_icon
	if control is String and control=="D-pad Up/Down":
		if not dpad_vertical_icon:
			var icon := Image.new()
			icon.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="42" height="32"><rect x="3" y="3" width="36" height="26" rx="12" fill="#303b44" stroke="#dfe9eb"/><path d="M21 7v18 M16 12l5-5 5 5 M16 20l5 5 5-5" fill="none" stroke="white" stroke-width="2"/></svg>')
			dpad_vertical_icon=ImageTexture.create_from_image(icon)
		return dpad_vertical_icon
	if control is String and control=="View":
		if not view_icon:
			var icon := Image.new()
			icon.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="42" height="32" viewBox="0 0 42 32"><rect x="3" y="3" width="36" height="26" rx="12" fill="#303b44" stroke="#dfe9eb"/><path d="M14 17h-3V9h12v3" fill="none" stroke="white" stroke-width="2"/><rect x="17" y="14" width="12" height="9" fill="none" stroke="white" stroke-width="2"/></svg>')
			view_icon=ImageTexture.create_from_image(icon)
		return view_icon
	var key: String
	if control is int and control in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]: return dpad_icon(control)
	if control is int: key = NAMES[physical(control)]
	elif control in ["LT","RT"]: key = "LT" if trigger(control=="LT")==JOY_AXIS_TRIGGER_LEFT else "RT"
	else: key = control
	return GLYPHS[key]

static func serve_prompts(parent: Container) -> void:
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()
	var rows:=VBoxContainer.new()
	rows.add_theme_constant_override("separation",2)
	parent.add_child(rows)
	for group in [
		["Toss",[[JOY_BUTTON_X,"Left"],[JOY_BUTTON_Y,"Both"],[JOY_BUTTON_B,"Right"],[JOY_BUTTON_LEFT_SHOULDER,"Lower"],[JOY_BUTTON_RIGHT_SHOULDER,"Raise"],[JOY_BUTTON_A,"Serve"]]],
		["Flight",[[JOY_BUTTON_DPAD_UP,"Topspin"],[JOY_BUTTON_DPAD_LEFT,"Right curve"],[JOY_BUTTON_DPAD_RIGHT,"Left curve"],[JOY_BUTTON_DPAD_DOWN,"Float"]]],
		["Move / aim",[["LS","Move"],["RS","Aim"]]]
	]:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		rows.add_child(row)
		var label:=Label.new()
		label.text=group[0]
		label.custom_minimum_size.x=72
		label.add_theme_font_size_override("font_size",14)
		label.add_theme_color_override("font_color",Color("74d7c7"))
		row.add_child(label)
		var buttons:=HBoxContainer.new()
		buttons.add_theme_constant_override("separation",6)
		row.add_child(buttons)
		prompts(buttons,group[1],true)

static func prompts(parent: Container,entries: Array,compact:=false) -> void:
	for node in parent.get_children():
		parent.remove_child(node)
		node.queue_free()
	for entry in entries:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation",1)
		parent.add_child(pair)
		var icon := TextureRect.new()
		icon.texture = glyph(entry[0])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(26,24) if compact else Vector2(37,28)
		pair.add_child(icon)
		var label := Label.new()
		label.text = entry[1]
		label.add_theme_font_size_override("font_size",13 if compact else 15)
		pair.add_child(label)

static func context_controls() -> Dictionary:
	return {
		"Serving":[[JOY_BUTTON_A,"Hold to toss, release to strike"],[JOY_BUTTON_X,"Left-hand toss"],[JOY_BUTTON_Y,"Two-hand toss"],[JOY_BUTTON_B,"Right-hand toss"],
			[JOY_BUTTON_DPAD_UP,"Straight topspin"],[JOY_BUTTON_DPAD_LEFT,"Right curve"],[JOY_BUTTON_DPAD_RIGHT,"Left curve"],[JOY_BUTTON_DPAD_DOWN,"Float"],
			[JOY_BUTTON_LEFT_SHOULDER,"Lower toss"],[JOY_BUTTON_RIGHT_SHOULDER,"Raise toss"],["LS","Move before the toss, aim after"],["RS","Aim before the toss"]],
		"Attacking":[[JOY_BUTTON_A,"Call for a set"],[JOY_BUTTON_X,"Hold and release to hit left"],[JOY_BUTTON_Y,"Hold and release to hit middle"],[JOY_BUTTON_B,"Hold and release to hit right"],
			["D-pad Up/Down","Adjust requested set height"],["D-pad Left/Right","Adjust set location or attack spin"]],
		"Setting":[[JOY_BUTTON_X,"Hold and release to set left"],[JOY_BUTTON_Y,"Hold and release to set middle"],[JOY_BUTTON_B,"Hold and release to set right"],
			[JOY_BUTTON_LEFT_SHOULDER,"Jump set"],[JOY_BUTTON_RIGHT_SHOULDER,"Toggle a high set"],[JOY_BUTTON_LEFT_STICK,"Show or hide the set trajectory"]],
		"Blocking":[[JOY_BUTTON_A,"Hold to load, release to jump"],[JOY_BUTTON_DPAD_LEFT,"Cover left shoulder"],[JOY_BUTTON_DPAD_RIGHT,"Cover right shoulder"],
			[JOY_BUTTON_DPAD_UP,"Commit to the middle"],[JOY_BUTTON_DPAD_DOWN,"Call off the block"]],
		"Defense":[[JOY_BUTTON_A,"Hold and release to pass or dig"],["LS","Move"],["LT","Focus / shuffle"],["RT","Sprint"]],
	}

static func draw_context_controls(parent:VBoxContainer,entries:Array) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	for entry in entries:
		var row:=HBoxContainer.new()
		parent.add_child(row)
		prompts(row,[entry])

static var controls_tab := 0

static func settings(parent: Container,refresh: Callable) -> void:
	var keyboard := CheckButton.new()
	keyboard.text = "Show keyboard prompts"
	keyboard.button_pressed = keyboard_prompts()
	keyboard.toggled.connect(func(enabled):
		StorySession.game_options.set_value("controls","keyboard_prompts",enabled)
		StorySession.save_options()
		refresh.call_deferred())
	parent.add_child(keyboard)
	var sections:=context_controls()
	var tabs:=OptionButton.new()
	for section in sections: tabs.add_item(section)
	tabs.add_item("Bindings")
	parent.add_child(tabs)
	var guide:=VBoxContainer.new()
	parent.add_child(guide)
	var bindings:=VBoxContainer.new()
	parent.add_child(bindings)
	var select_section:=func(index:int):
		controls_tab=index
		var show_bindings:=index==sections.size()
		bindings.visible=show_bindings
		guide.visible=not show_bindings
		if not show_bindings: draw_context_controls(guide,sections[sections.keys()[index]])
	tabs.select(controls_tab)
	tabs.item_selected.connect(select_section)
	select_section.call(controls_tab)
	for i in CONTROLS.size():
		# Keep the legacy auxiliary slot in saved maps for remapping other controls.
		if i in [FACE.size()+AUX.find(JOY_BUTTON_RIGHT_STICK),FACE.size()+AUX.find(JOY_BUTTON_RIGHT_SHOULDER)]: continue
		var choices: Array = FACE if i<4 else AUX
		var slot := i if i<4 else i-4
		var option := OptionButton.new()
		option.name = "Binding%d" % i
		option.add_theme_constant_override("icon_max_width",36)
		option.get_popup().add_theme_constant_override("icon_max_width",36)
		for button in choices:
			option.add_icon_item(GLYPHS[NAMES[button]],CONTROLS[i],button)
		option.select(choices.find(physical(choices[slot])))
		bindings.add_child(option)
		option.item_selected.connect(func(index: int):
			var mapping: Array = StorySession.pad_bindings if i<4 else auxiliary_bindings()
			var other := mapping.find(choices[index])
			mapping[other] = mapping[slot]
			mapping[slot] = choices[index]
			if i>=4: StorySession.game_options.set_value("xbox","aux",mapping)
			StorySession.save_options()
			MenuPresentation.refresh_menu_buttons()
			refresh.call()
			var current := parent.find_child("Binding%d" % i,true,false) as Control
			if current: current.grab_focus())
	var legend := HBoxContainer.new()
	bindings.add_child(legend)
	prompts(legend,[["LT","Focus / shuffle"],["RT","Sprint"]])
	var triggers := CheckButton.new()
	triggers.text = "Swap focus and sprint triggers"
	triggers.button_pressed = StorySession.game_options.get_value("xbox","swap_triggers",false)
	triggers.toggled.connect(func(on):
		StorySession.game_options.set_value("xbox","swap_triggers",on)
		StorySession.save_options()
		refresh.call_deferred())
	bindings.add_child(triggers)
