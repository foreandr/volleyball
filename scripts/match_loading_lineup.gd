extends VBoxContainer

const Profile = preload("res://scripts/player_profile.gd")
const Perks = preload("res://scripts/career_perks.gd")
const Controls = preload("res://scripts/xbox_controls.gd")
var teams := VBoxContainer.new()
var scroll := ScrollContainer.new()
var status := Label.new()
var prompt := HBoxContainer.new()
var enter_button:=Button.new()
var ready_to_enter := false
var hold_source := ""
var held_seconds := 0.0
var hold_meter := ProgressBar.new()
const HOLD_SECONDS := 0.7

static func add_perk_stars(row: Container, profile: Dictionary) -> void:
	var count:=0
	for rank in profile.get("owned_perks",{}).values(): count+=int(rank)
	var names:=["Bronze","Silver","Gold"]
	var max_stars:=names.size()*3
	var milestones:=mini(max_stars,floori(count/5.0))
	var tier:=floori(maxi(0,milestones-1)/3.0)
	var stars:=0 if milestones==0 else 1+(milestones-1)%3
	var colors:=["cd946e","c3cbd4","f6c855"]
	var badge:=Label.new()
	badge.text="☆" if stars==0 else "★".repeat(stars)
	badge.add_theme_color_override("font_color",Color("88949d") if stars==0 else Color(colors[tier]))
	badge.tooltip_text="%d perk ranks earned"%count
	if stars>0: badge.tooltip_text+=" · %s %s"%[names[tier],str(stars)+"★"]
	if milestones<max_stars: badge.tooltip_text+=" · Next star at %d"%((milestones+1)*5)
	badge.accessibility_name=badge.tooltip_text
	badge.mouse_filter=Control.MOUSE_FILTER_PASS
	row.add_child(badge)

static func portrait_frame(picture: TextureRect, profile: Dictionary) -> PanelContainer:
	var frame:=PanelContainer.new()
	var highest:=0
	var summary:=PackedStringArray()
	for skill in profile.get("prestige",{}):
		var level:=int(profile.prestige[skill])
		if level<=0: continue
		highest=maxi(highest,level)
		summary.append("%s · Prestige %d"%[skill,level])
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("21313f")
	var colors:=[Color("a8764b"),Color("bdc9da"),Color("e4b651"),Color("abdbce"),Color("83dafa")]
	style.border_color=colors[clampi(floori((highest-1)/2.),0,4)] if highest>0 else Color("344655")
	style.set_border_width_all(3 if highest>0 else 1)
	frame.add_theme_stylebox_override("panel",style)
	frame.tooltip_text="\n".join(summary) if highest>0 else "No skill prestige yet"
	frame.accessibility_name=frame.tooltip_text
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	return frame

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left=24
	offset_right=-24
	offset_top=44
	offset_bottom=-15
	add_theme_constant_override("separation",8)
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_child(scroll)
	teams.size_flags_vertical=Control.SIZE_EXPAND_FILL
	teams.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	teams.add_theme_constant_override("separation",16)
	scroll.add_child(teams)
	add_child(status)
	status.text="Loading match…"
	add_child(prompt)
	prompt.hide()

func fill(rosters: Array, clubs: Array) -> void:
	if teams.get_child_count()>0: return
	for side in 2:
		var column:=VBoxContainer.new()
		column.size_flags_vertical=Control.SIZE_EXPAND_FILL
		teams.add_child(column)
		var club:Dictionary=clubs[side]
		var title:=Label.new()
		title.text=club.get("name","Home" if side==0 else "Away")
		title.add_theme_font_size_override("font_size",22)
		column.add_child(title)
		var cards:=HBoxContainer.new()
		cards.size_flags_vertical=Control.SIZE_EXPAND_FILL
		cards.alignment=BoxContainer.ALIGNMENT_CENTER
		column.add_child(cards)
		for athlete in rosters[side]:
			player_card(cards,athlete,club,int(athlete.get("lineup_variant",side*6+cards.get_child_count())))

func player_card(column: Container, values: Dictionary, club: Dictionary, variant:int) -> void:
	var p:=Profile.clean(values)
	var rules:=Profile.build_rules(p)
	var sums:=[0,0,0]
	var counts:=[0,0,0]
	for skill in Profile.RATINGS:
		var value:=Profile.effective_skill(p,skill,rules)
		var group:=0 if skill in Profile.ATTRIBUTES else (2 if skill in Profile.DEFENSIVE_SKILLS else 1)
		sums[group]+=value
		counts[group]+=1
	var panel:=PanelContainer.new()

	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_child(panel)
	var row:=VBoxContainer.new()
	panel.add_child(row)
	var pic:=TextureRect.new()
	pic.custom_minimum_size=Vector2(54,100)
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Let the complete card layout paint before any uncached portrait work.
	load_portrait.call_deferred(pic,values,club,variant)
	var framed:=portrait_frame(pic,p)
	framed.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var edge:StyleBoxFlat=framed.get_theme_stylebox("panel").duplicate()
	edge.bg_color=Color("162b39")
	panel.add_theme_stylebox_override("panel",edge)
	row.add_child(framed)
	var role:=str(values.get("position",""))
	const Formation=preload("res://scripts/six_rotations.gd")
	var role_index:int=Formation.ROLES.find(role)
	var badge:=Label.new()
	badge.text=str(values.get("loading_position",Formation.SHORT[role_index] if role_index>=0 else ("L" if role=="Libero" else role)))
	badge.position=Vector2(4,2)
	badge.add_theme_constant_override("outline_size",4)
	badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pic.add_child(badge)
	var support:=HBoxContainer.new()
	support.alignment=BoxContainer.ALIGNMENT_END
	support.tooltip_text="Fans"
	pic.add_child(support)
	support.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	support.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	support.offset_right=-3
	support.offset_top=2
	support.add_theme_constant_override("separation",2)
	var people:=TextureRect.new()
	people.texture=preload("res://scripts/menu_action_icons.gd").texture("fans")
	people.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	people.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	people.custom_minimum_size=Vector2(15,15)
	support.add_child(people)
	var count:=Label.new()
	count.add_theme_font_size_override("font_size",13)
	var total:=CareerSession.player_fans(values)
	count.text=str(total) if total<10000 else ("%.1fM"%(total/1000000.) if total>=1000000 else "%.0fK"%(total/1000.))
	count.add_theme_constant_override("outline_size",4)
	support.tooltip_text="%d fans"%total
	support.add_child(count)
	var info:=VBoxContainer.new()
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation",0)
	row.add_child(info)
	var nameplate:=Label.new()
	nameplate.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	nameplate.text=str(values.get("name","Player"))
	nameplate.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var identity:=HBoxContainer.new()
	identity.alignment=BoxContainer.ALIGNMENT_CENTER
	info.add_child(identity)
	nameplate.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_child(nameplate)
	add_perk_stars(identity,p)
	var ratings:=Label.new()
	ratings.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	ratings.add_theme_font_size_override("font_size",13)
	ratings.text="OFF %d  DEF %d  ATH %d"%[roundi(float(sums[1])/counts[1]),roundi(float(sums[2])/counts[2]),roundi(float(sums[0])/counts[0])]
	ratings.add_theme_color_override("font_color",Color("8bddd2"))
	info.add_child(ratings)
	var strip:=ScrollContainer.new()
	strip.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	strip.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	strip.custom_minimum_size.y=29+strip.get_h_scroll_bar().get_combined_minimum_size().y
	strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info.add_child(strip)
	var icons:=HBoxContainer.new()
	icons.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	icons.alignment=BoxContainer.ALIGNMENT_CENTER
	strip.add_child(icons)
	for skill in p.get("perk_slots",{}):
		for option in Perks.choices(skill):
			if option.id not in p.perk_slots[skill] or int(p.owned_perks.get(option.id,0))<=0: continue
			var icon:=TextureRect.new()
			icon.texture=Perks.badge_texture(option.id)
			icon.custom_minimum_size=Vector2(25,25)
			icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.tooltip_text=str(option.name)+"\n"+str(option.detail)
			icon.accessibility_name=icon.tooltip_text
			icon.mouse_filter=Control.MOUSE_FILTER_PASS
			icons.add_child(icon)

func load_portrait(pic:TextureRect, profile:Dictionary, club:Dictionary, variant:int) -> void:
	await get_tree().process_frame
	if not is_instance_valid(pic) or not pic.is_inside_tree(): return
	var primary:Color=club.get("kit",Color("287fda"))
	var jersey:Color=club.get("match_jersey",club.get("home_jersey",primary))
	pic.self_modulate.a=0.0
	var photo:=SchoolHeadshots.request(profile,variant,jersey,false,club.get("match_accent",StorySession.club_kit_accent(primary,jersey)),str(club.get("mark","")),primary)
	pic.texture=photo
	if photo.get_width()>0:
		reveal_portrait(pic)
	else:
		photo.changed.connect(reveal_portrait.bind(pic),CONNECT_ONE_SHOT)

func reveal_portrait(pic:TextureRect) -> void:
	if not is_instance_valid(pic) or not pic.is_inside_tree(): return
	pic.create_tween().tween_property(pic,"self_modulate:a",1.0,.15)

func hold_input(source:String, pressed:bool) -> void:
	if not ready_to_enter: return
	if pressed and hold_source.is_empty(): hold_source=source
	elif not pressed and source==hold_source: reset_hold()

func reset_hold() -> void:
	hold_source=""
	held_seconds=0.
	hold_meter.value=0.

func _process(delta:float) -> void:
	if hold_source.is_empty(): return
	held_seconds+=delta
	hold_meter.value=held_seconds/HOLD_SECONDS
	if held_seconds>=HOLD_SECONDS:
		hold_source=""
		MenuPresentation.dismiss_fact=true

func mark_ready() -> void:
	status.hide()
	get_window().focus_exited.connect(reset_hold)
	Controls.prompts(prompt,[[JOY_BUTTON_A,"Hold to enter match"]])
	enter_button.text="Hold to enter"
	enter_button.tooltip_text="Hold the left mouse button to enter the match"
	enter_button.focus_mode=Control.FOCUS_NONE
	prompt.add_child(enter_button)
	if Controls.keyboard_prompts():
		var hint:=Label.new()
		hint.text="Hold Enter"
		prompt.add_child(hint)
	hold_meter.custom_minimum_size=Vector2(100,10)
	hold_meter.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	hold_meter.max_value=1.
	hold_meter.show_percentage=false
	prompt.add_child(hold_meter)
	prompt.alignment=BoxContainer.ALIGNMENT_CENTER
	prompt.show()
	ready_to_enter=true
