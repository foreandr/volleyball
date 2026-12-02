extends VBoxContainer

const Profile = preload("res://scripts/player_profile.gd")
const BUILD_SKILLS := ["Speed","Strength","Athleticism","Arm swing","Blocking","Hand reception","Hand setting","Reflexes"]

var profile: Dictionary
var change_profile: Callable
var uses_points: bool
var rows: Dictionary = {}

func configure(values: Dictionary, general: bool, career: bool, on_changed: Callable) -> void:
	profile=values
	uses_points=career
	change_profile=on_changed
	add_theme_constant_override("separation",4)
	if general:
		add_ratings(Profile.ATTRIBUTES)
		return
	var offense := Profile.ordered_ratings().filter(func(skill): return skill not in Profile.ATTRIBUTES and skill not in Profile.DEFENSIVE_SKILLS)
	for group: Array in [["Offense",offense],["Defense",Profile.DEFENSIVE_SKILLS]]:
		MenuPresentation.section_label(self,group[0])
		add_ratings(group[1])

func add_ratings(ratings: Array) -> void:
	for skill: String in ratings:
		if skill in BUILD_SKILLS: add_skill(skill)
	for skill: String in ratings:
		if skill not in BUILD_SKILLS: add_skill(skill)

func add_skill(skill: String) -> void:
	var entry := VBoxContainer.new()
	entry.add_theme_constant_override("separation",1)
	add_child(entry)
	var stats := HBoxContainer.new()
	entry.add_child(stats)
	var caption := Label.new()
	caption.add_theme_font_size_override("font_size",15)
	caption.text = "Vertical jump" if skill=="vertical_in" else skill
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stats.add_child(caption)
	var value := Label.new()
	value.add_theme_font_size_override("font_size",15)
	stats.add_child(value)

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
	controls.add_child(decrease)
	controls.add_child(increase)
	MenuPresentation.stat_help(decrease,caption,caption.text,func(): return Profile.rating_note(skill,profile),[increase,value])
	rows[skill]={"caption":caption,"value":value,"current":current,"cap":cap,"decrease":decrease,"increase":increase}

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
		return Vector2(0. if profile.prestige.vertical_in else 30.,60.+profile.prestige.vertical_in*2.)
	var rule: Vector2i=rules.get(skill,Vector2i(100,0))
	return Vector2(40. if uses_points else 0.,Profile.training_limit(rule)+profile.prestige[skill]*2.)

func refresh(points: int) -> void:
	var rules := Profile.build_rules(profile)
	for skill: String in rows:
		var row: Dictionary=rows[skill]
		var bounds := skill_bounds(skill,rules)
		var trained: float=profile[skill]
		if skill=="vertical_in":
			row.current.max_value=bounds.y
			row.cap.max_value=bounds.y
			row.current.value=trained
			row.cap.value=bounds.y
			row.value.text="%.2f / %d in"%[trained,int(bounds.y)]
		else:
			var rule: Vector2i=rules.get(skill,Vector2i(100,0))
			var maximum: int=rule.x+2*profile.prestige[skill]+profile.perk_tiers[skill]
			var current := Profile.effective_skill(profile,skill,rules)
			row.current.max_value=maxi(100,maximum)
			row.cap.max_value=row.current.max_value
			row.current.value=current
			row.cap.value=maximum
			row.value.text="%d / %d"%[current,maximum]
		var price := CareerSession.price(skill,trained)
		row.decrease.disabled=trained<=bounds.x
		row.increase.disabled=trained>=bounds.y or (uses_points and points<price)
		row.increase.tooltip_text=("Increase %s (%d VP)"%[row.caption.text,price]) if uses_points else "Increase "+row.caption.text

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
	var step:=.25 if skill=="vertical_in" else 1.
	# Preserve points already invested when a body edit lowers the effective ceiling.
	profile[skill]=minf(current+step,bounds.y) if direction>0 else maxf(current-step,bounds.x)
	change_profile.call()
