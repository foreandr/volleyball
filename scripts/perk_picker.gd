extends AcceptDialog

const Perks := preload("res://scripts/career_perks.gd")
var skill := ""
var slot := 0
var reserved_vp := 0
var refresh: Callable
var body := VBoxContainer.new()

func open(rating: String, index: int, reserved: int, on_changed: Callable) -> void:
	skill=rating
	slot=index
	reserved_vp=reserved
	refresh=on_changed
	title="%s perks  ·  Slot %d"%[CareerSession.Profile.rating_label(skill),slot+1]
	ok_button_text="Done"
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(550,415)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	add_child(scroll)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	render()
	popup_centered(Vector2i(590,480))
	get_ok_button().grab_focus()

func render() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var profile := CareerSession.Profile.clean(CareerSession.profile())
	var balance := CareerSession.balance()-reserved_vp
	MenuPresentation.wallet(body,balance)
	var slots: Array=profile.perk_slots.get(skill,[])
	for perk: Dictionary in Perks.choices(skill):
		var owned := int(profile.owned_perks.get(perk.id,0))
		var active_slot := slots.find(perk.id)
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel",MenuPresentation.box(Color("172c3e"),Color("538682"),2))
		body.add_child(plate)
		var card := HBoxContainer.new()
		card.add_theme_constant_override("separation",12)
		plate.add_child(card)
		var icon := TextureRect.new()
		icon.texture=MenuPresentation.ActionIcons.texture(perk.icon)
		icon.custom_minimum_size=Vector2(46,46)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.add_child(icon)
		var info := VBoxContainer.new()
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.add_child(info)
		MenuPresentation.section_label(info,perk.name)
		var description := Label.new()
		description.autowrap_mode=TextServer.AUTOWRAP_WORD
		description.text=perk.detail
		info.add_child(description)
		var rank := Label.new()
		if perk.kind=="rating":
			rank.text="Bronze → Diamond" if owned==0 else "%s  ·  +%s"%[Perks.TIERS[owned-1],
				("%d in"%owned if skill=="vertical_in" else str(2*owned))]
		else: rank.text="Legendary" if perk.kind=="legendary" else "Flat bonus"
		if active_slot>=0: rank.text+="  ·  Slot %d"%(active_slot+1)
		rank.modulate=Color("ffd185")
		info.add_child(rank)
		if perk.get("disabled",false):
			var pending := perk_button("Animation pending",Callable(),info)
			pending.disabled=true
			continue
		var options := HBoxContainer.new()
		info.add_child(options)
		if owned<perk.max:
			var cost := Perks.cost(perk,owned)
			var label_: String="Buy & equip" if owned==0 else "Upgrade to "+str(Perks.TIERS[owned])
			var buy := perk_button("%s  ·  %d"%[label_,cost],choose.bind(perk.id,"buy"),options)
			MenuPresentation.ActionIcons.apply(buy,"vp")
			buy.disabled=balance<cost
		if owned>0:
			var action := "deactivate" if active_slot==slot else "equip"
			perk_button("Deactivate" if action=="deactivate" else "Equip",choose.bind(perk.id,action),options)

func perk_button(text: String, callback: Callable, parent: Container) -> Button:
	var button := Button.new()
	button.text=text
	if callback.is_valid(): button.pressed.connect(callback)
	parent.add_child(button)
	return button

func choose(id: String, action: String) -> void:
	if not CareerSession.apply_perk(skill,slot,id,action,reserved_vp): return
	refresh.call()
	render()
	get_ok_button().grab_focus()
