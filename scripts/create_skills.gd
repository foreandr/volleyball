extends VBoxContainer

const Profile = preload("res://scripts/player_profile.gd")

var profile: Dictionary
var change_profile: Callable
var uses_points: bool
var rows: Dictionary = {}
var repeat_button:Button
var repeat_age:=0.
var next_repeat:=0.
var training := false
var request_upgrade: Callable
var request_prestige: Callable
var request_perk: Callable

func configure(values: Dictionary, category: String, career: bool, on_changed: Callable) -> void:
	profile=values
	uses_points=career
	change_profile=on_changed
	add_theme_constant_override("separation",4)
	var ratings := Profile.ordered_ratings()
	if category=="Attributes":
		for skill: String in ratings:
			if skill in Profile.ATTRIBUTES: add_skill(skill)
		return
	for group: String in ["Offense","Defense"]:
		if category!="Skills" and category!=group: continue
		if category=="Skills": MenuPresentation.section_label(self,group)
		for skill: String in ratings:
			if skill in Profile.ATTRIBUTES: continue
			if (skill in Profile.DEFENSIVE_SKILLS)==(group=="Defense"): add_skill(skill)

func add_skill(skill: String) -> void:
	var entry := VBoxContainer.new()
	entry.add_theme_constant_override("separation",1)
	add_child(entry)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation",6)
	entry.add_child(stats)
	var perk_slot: Button
	if training:
		perk_slot=make_slot(skill,0)
		stats.add_child(perk_slot)
	var caption := Label.new()
	caption.add_theme_font_size_override("font_size",15)
	caption.text = Profile.rating_label(skill)
	caption.autowrap_mode=TextServer.AUTOWRAP_WORD
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stats.add_child(caption)
	var value := Label.new()
	value.add_theme_font_size_override("font_size",15)
	stats.add_child(value)
	var extra_slots := HFlowContainer.new()
	entry.add_child(extra_slots)
	extra_slots.hide()

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation",6)
	entry.add_child(controls)
	var current := Range.new()
	var cap := Range.new()
	for amount: Range in [current,cap]:
		amount.step=.01
		amount.hide()
		controls.add_child(amount)
	var meter := MenuPresentation.rating_bar(controls,current,0,cap)
	meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL

	var decrease := adjustment("−", "Decrease "+caption.text, change_skill.bind(skill,-1))
	var increase := adjustment("+", "Increase "+caption.text, change_skill.bind(skill,1))
	if training:
		for button:Button in [decrease,increase]:
			button.action_mode=BaseButton.ACTION_MODE_BUTTON_PRESS
			button.button_down.connect(start_repeat.bind(button))
	controls.add_child(decrease)
	controls.add_child(increase)
	var cost := MenuPresentation.vp_amount(controls,"",13)
	cost.get_parent().visible=uses_points
	MenuPresentation.stat_help(decrease,caption,caption.text,func(): return Profile.rating_note(skill,profile),[increase,value])
	rows[skill]={"caption":caption,"value":value,"current":current,"cap":cap,"decrease":decrease,"increase":increase,
		"cost":cost,"perk":perk_slot,"extra":extra_slots}

func start_repeat(button:Button) -> void:
	repeat_button=button
	repeat_age=0.
	next_repeat=.40

func _process(delta:float) -> void:
	if not is_instance_valid(repeat_button): return
	if not repeat_button.is_pressed() or repeat_button.disabled or not repeat_button.has_focus() or not repeat_button.is_visible_in_tree() or repeat_button.text=="Prestige":
		repeat_button=null
		return
	repeat_age+=delta
	if repeat_age>=next_repeat:
		next_repeat=repeat_age+lerpf(.16,.055,smoothstep(.4,1.8,repeat_age))
		repeat_button.pressed.emit()

func make_slot(skill: String, slot: int) -> Button:
	var button := adjustment("+","Open "+Profile.rating_label(skill)+" perks",request_perk.bind(skill,slot))
	button.custom_minimum_size=Vector2(30,26)
	return button

func refresh_slots(skill: String, row: Dictionary) -> void:
	var slots: Array=profile.perk_slots.get(skill,[])
	var rank: int=profile.prestige[skill]
	var extra: HFlowContainer=row.extra
	while extra.get_child_count()>rank:
		var last := extra.get_child(extra.get_child_count()-1)
		extra.remove_child(last)
		last.queue_free()
	while extra.get_child_count()<rank:
		extra.add_child(make_slot(skill,extra.get_child_count()+1))
	extra.visible=rank>0
	var buttons := [row.perk]+extra.get_children()
	for slot in buttons.size():
		var button: Button=buttons[slot]
		var id: String=slots[slot] if slot<slots.size() else ""
		button.icon=null
		button.text="+"
		button.tooltip_text="%s perk slot %d"%[Profile.rating_label(skill),slot+1]
		for option in Profile.Perks.choices(skill):
			if option.id!=id: continue
			button.text=""
			button.icon=Profile.Perks.badge_texture(option.id)
			button.add_theme_constant_override("icon_max_width",20)
			button.tooltip_text=option.name+" · Equipped"

func adjustment(symbol: String, description: String, action: Callable) -> Button:
	var button := Button.new()
	button.text=symbol
	button.tooltip_text=description
	button.custom_minimum_size=Vector2(30,23)
	button.add_theme_font_size_override("font_size",14)
	button.pressed.connect(action)
	return button

func skill_bounds(skill: String, rules: Dictionary) -> Vector2:
	if skill=="vertical_in":
		return Vector2(0. if profile.prestige.vertical_in else Profile.MIN_VERTICAL,Profile.MAX_VERTICAL)
	var rule: Vector2i=rules.get(skill,Vector2i(100,0))
	return Vector2(40. if uses_points else 0.,Profile.training_limit(rule)+profile.prestige[skill]*2.)

func refresh(points: int, pending: Dictionary = {}) -> void:
	var rules := Profile.build_rules(profile)
	for skill: String in rows:
		var row: Dictionary=rows[skill]
		if training: refresh_slots(skill,row)
		var bounds := skill_bounds(skill,rules)
		var trained: float=profile[skill]
		if skill=="vertical_in":
			row.current.max_value=bounds.y
			row.cap.max_value=bounds.y
			row.current.value=trained
			row.cap.value=bounds.y
			var lift_bonus := Profile.Perks.bonus(profile,skill)*.5
			row.value.text="%.2f / %s in"%[trained+lift_bonus,str(bounds.y+lift_bonus)]
		else:
			var rule: Vector2i=rules.get(skill,Vector2i(100,0))
			var maximum: int=rule.x+2*profile.prestige[skill]+profile.perk_tiers[skill]+Profile.Perks.bonus(profile,skill)
			var current := Profile.effective_skill(profile,skill,rules)
			row.current.max_value=maxi(100,maximum)
			row.cap.max_value=row.current.max_value
			row.current.value=current
			row.cap.value=maximum
			row.value.text="%d / %d"%[current,maximum]
		var price := CareerSession.price(skill,trained,int(profile.prestige[skill]) if training else 0)
		row.decrease.disabled=int(pending.get(skill,0))==0 if training else trained<=bounds.x
		var capped:=trained>=bounds.y
		var prestige:=training and pending.is_empty() and capped and int(profile.prestige[skill])<Profile.Perks.MAX_PRESTIGE
		row.increase.text="Prestige" if prestige else "+"
		row.cost.text=str(price)
		row.cost.get_parent().visible=uses_points and not capped
		row.increase.disabled=(capped and not prestige) or (uses_points and not capped and points<price)
		row.increase.tooltip_text=("Prestige " if prestige else "Increase ")+row.caption.text


func highlight(changed_skills: Array) -> void:
	var first_affected: Control
	for skill: String in rows:
		var changed := skill in changed_skills
		rows[skill].value.modulate=Color("ffd185") if changed else Color.WHITE
		if changed and first_affected==null: first_affected=rows[skill].caption.get_parent().get_parent()
	if first_affected:
		(get_parent() as ScrollContainer).ensure_control_visible(first_affected)

func change_skill(skill: String, direction: int) -> void:
	var bounds := skill_bounds(skill,Profile.build_rules(profile))
	var current: float=profile[skill]
	if training:
		if direction>0 and current>=bounds.y: request_prestige.call(skill)
		else: request_upgrade.call(skill,direction)
		return
	var step:=Profile.VERTICAL_STEP if skill=="vertical_in" else 1.
	# Preserve points already invested when a body edit lowers the effective ceiling.
	profile[skill]=minf(current+step,bounds.y) if direction>0 else maxf(current-step,bounds.x)
	change_profile.call()
