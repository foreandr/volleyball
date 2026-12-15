extends RefCounted

static func money(amount: int) -> String:
	var value := str(amount)
	for i in range(value.length()-3,0,-3): value=value.insert(i,",")
	return value

static func progression_summary(profile:Dictionary) -> Vector2i:
	var prestige_total:=0
	var equipped:=0
	for rank in profile.get("prestige",{}).values(): prestige_total+=int(rank)
	for slots in profile.get("perk_slots",{}).values():
		for id in slots:
			if not str(id).is_empty() and int(profile.owned_perks.get(id,0))>0: equipped+=1
	return Vector2i(prestige_total,equipped)

static func fill_roster_cells(row: HBoxContainer, values: Array, heading := false) -> void:
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",0)
	for index in values.size():
		var cell := Label.new()
		cell.text = ("  " if index == 0 else "") + str(values[index])
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_font_size_override("font_size",14 if heading else 16)
		if heading: cell.modulate = Color("91ded5")
		if index == 0:
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		else:
			cell.custom_minimum_size.x = 62 if index == 1 else (100 if index == values.size()-1 else (50 if index in [3,4] else 38))
			if heading and index in [3,4]: cell.tooltip_text="Total skill prestiges" if index==3 else "Equipped perks"
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(cell)

const COLUMNS=["PLAYER","POS","OVR","PRES","PERKS","CM","ATTR","OFF","DEF","SALARY / YR"]
