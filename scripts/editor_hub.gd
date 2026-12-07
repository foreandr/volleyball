extends GridContainer

const Art = preload("res://scripts/editor_art.gd")
const PHOTOS := {
	"Players":preload("res://assets/menu/falcons_spike_windup.jpg"),
	"Leagues":preload("res://assets/menu/match/venue0.jpg"),
	"Teams":preload("res://assets/menu/highlights/menu-montage.jpg"),
}

func add_editor(title:String, open:=Callable()) -> Button:
	var card:=Button.new()
	card.name=title
	card.custom_minimum_size=Vector2(175,166)
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if open.is_valid():
		card.pressed.connect(open)
	else:
		card.disabled=true
		card.focus_mode=Control.FOCUS_NONE
		card.modulate=Color(.55,.55,.55,1.)
	add_child(card)
	var art:Control
	if PHOTOS.has(title):
		var photo:=TextureRect.new()
		photo.texture=PHOTOS[title]
		photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art=photo
	else:
		art=Art.new()
		art.mark=title
	card.add_child(art)
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left=4
	art.offset_top=4
	art.offset_right=-4
	art.offset_bottom=-35
	var label:=Label.new()
	label.text=title
	label.add_theme_font_size_override("font_size",20)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_left=12
	label.offset_top=-34
	label.offset_bottom=-4
	return card
