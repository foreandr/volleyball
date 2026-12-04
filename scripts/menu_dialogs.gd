extends RefCounted

const Icons = preload("res://scripts/menu_action_icons.gd")
const PRIMARY := &"DialogPrimary"
const DANGER := &"DialogDanger"
const SCRIM := Color("06111ac4")

static func build_theme(skin: Theme) -> void:
	var frame := surface("102431","588197")
	frame.expand_margin_top=34.
	frame.expand_margin_left=1.
	frame.expand_margin_right=1.
	frame.expand_margin_bottom=1.
	frame.shadow_size=12
	frame.shadow_color=Color("00000090")
	skin.set_stylebox("embedded_border","Window",frame)
	skin.set_stylebox("embedded_unfocused_border","Window",frame)
	skin.set_constant("title_height","Window",34)
	skin.set_constant("resize_margin","Window",5)
	skin.set_font_size("title_font_size","Window",19)
	skin.set_color("title_color","Window",Color("e3faf6"))
	var close_image := Icons.texture("close").get_image()
	close_image.resize(18,18,Image.INTERPOLATE_LANCZOS)
	var close_icon := ImageTexture.create_from_image(close_image)
	skin.set_icon("close","Window",close_icon)
	skin.set_icon("close_pressed","Window",close_icon)
	skin.set_constant("close_h_offset","Window",30)
	skin.set_constant("close_v_offset","Window",26)

	var panel := surface("102431","102431")
	panel.corner_radius_top_left=0
	panel.corner_radius_top_right=0
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
		panel.set_content_margin(side,16. if side in [SIDE_LEFT,SIDE_RIGHT] else 12.)
	for kind in ["AcceptDialog","ConfirmationDialog","FileDialog","PopupPanel"]:
		skin.set_stylebox("panel",kind,panel)
		skin.set_constant("buttons_separation",kind,12)
		skin.set_constant("buttons_min_width",kind,112)
		skin.set_constant("buttons_min_height",kind,40)

	var inset := surface("0b1c29","365867")
	inset.content_margin_left=9.
	inset.content_margin_right=9.
	inset.content_margin_top=5.
	inset.content_margin_bottom=5.
	var focus := surface("00000000","79d9c6")
	focus.draw_center=false
	var selection := surface("245950","427d73")
	selection.content_margin_left=8.
	selection.content_margin_right=8.
	for kind in ["ItemList","Tree"]:
		skin.set_stylebox("panel",kind,inset)
		skin.set_stylebox("focus",kind,focus)
		skin.set_stylebox("selected",kind,selection)
		skin.set_stylebox("selected_focus",kind,selection)
		skin.set_color("font_color",kind,Color("d6e7ec"))
		skin.set_color("font_selected_color",kind,Color("f0fffb"))
	skin.set_constant("v_separation","ItemList",6)
	skin.set_constant("button_margin","Tree",8)
	skin.set_stylebox("scroll","VScrollBar",surface("10202d","10202d"))
	for state in ["grabber","grabber_highlight","grabber_pressed"]:
		skin.set_stylebox(state,"VScrollBar",surface("507787","507787"))

	add_action_tone(skin,PRIMARY,["24655e","28766d","1c534c"],"76dec8")
	add_action_tone(skin,DANGER,["763c48","934b58","60313c"],"ee9aa4")

static func surface(fill: String, border: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=Color(fill)
	style.border_color=Color(border)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	return style

static func add_action_tone(skin: Theme, variant: StringName, fills: Array, accent: String) -> void:
	skin.set_type_variation(variant,&"Button")
	var states := ["normal","hover","pressed"]
	for i in states.size():
		var style := skin.get_stylebox(states[i],"Button").duplicate() as StyleBoxFlat
		style.bg_color=Color(fills[i])
		style.border_color=Color(accent)
		skin.set_stylebox(states[i],variant,style)

static func decorate(dialog: AcceptDialog) -> void:
	var confirm := dialog.get_ok_button()
	var destructive: bool = dialog.get_meta("destructive",false) == true
	confirm.theme_type_variation=DANGER if destructive else PRIMARY
	if not preload("res://scripts/xbox_controls.gd").keyboard_prompts():
		confirm.icon=preload("res://assets/input/xbox/A.png")
		confirm.add_theme_constant_override("icon_max_width",26)
	else: Icons.apply(confirm,"delete" if destructive else Icons.ACTIONS.get(confirm.text,"check"))
	if dialog is ConfirmationDialog:
		var cancel := (dialog as ConfirmationDialog).get_cancel_button()
		if not preload("res://scripts/xbox_controls.gd").keyboard_prompts():
			cancel.icon=preload("res://assets/input/xbox/B.png")
			cancel.add_theme_constant_override("icon_max_width",26)
		else: Icons.apply(cancel,"close")
	elif not dialog.has_meta("menu_cancel_button"):
		var back:=dialog.add_cancel_button("Back")
		dialog.set_meta("menu_cancel_button",true)
		if not preload("res://scripts/xbox_controls.gd").keyboard_prompts():
			back.icon=preload("res://assets/input/xbox/B.png")
			back.add_theme_constant_override("icon_max_width",26)
	if not dialog.dialog_text.is_empty():
		var message := dialog.get_label()
		message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		message.custom_minimum_size.x=maxf(message.custom_minimum_size.x,350.)
