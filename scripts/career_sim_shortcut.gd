extends CanvasLayer

signal completed
const HOLD_SECONDS:=.7
var enabled:=false
var inline_prompt:Control
var floating:=preload("res://scripts/drill_entry_prompt.gd").new()
var match_button:Button
var pad:=-1
var elapsed:=0.
var has_edits:Callable
var confirm_edits:Callable
var confirming:=false

func _ready() -> void:
	get_window().focus_exited.connect(reset_hold)
	layer=50
	floating.glyph_override="Y"
	add_child(floating)
	floating.caption.text="Sim to match"
	floating.mouse_filter=Control.MOUSE_FILTER_IGNORE
	floating.caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	floating.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	floating.offset_top=-86
	floating.hide()
	set_process(false)

func _input(event:InputEvent) -> void:
	if not event is InputEventJoypadButton or event.button_index!=JOY_BUTTON_Y: return
	if not event.pressed:
		if event.device==pad: reset_hold()
		return
	if pad>=0 or not enabled or is_instance_valid(MenuPresentation.loading_screen): return
	if not MenuPresentation.visible_dialogs.is_empty(): return
	confirming=has_edits.is_valid() and has_edits.call()
	if not confirming and not is_instance_valid(match_button):
		if not CareerSession.league_started(): return
		var world:=CareerSession.season_world()
		if not CareerSession.off_day_available(world): return
		if CareerSession.Season.next_match_step(world)==0: return
	floating.caption.text="Confirm changes" if confirming else "Sim to match"
	pad=event.device
	floating.visible=not is_instance_valid(inline_prompt)
	get_viewport().set_input_as_handled()
	set_process(true)

func _process(delta:float) -> void:
	if not enabled or is_instance_valid(MenuPresentation.loading_screen) or not MenuPresentation.visible_dialogs.is_empty() or (confirming and not has_edits.call()):
		reset_hold()
		return
	elapsed+=delta
	var prompt:=inline_prompt if is_instance_valid(inline_prompt) else floating
	prompt.set_fraction(elapsed/HOLD_SECONDS)
	if elapsed>=HOLD_SECONDS:
		reset_hold()
		if confirming: confirm_edits.call()
		elif is_instance_valid(match_button):
			if not match_button.disabled: match_button.pressed.emit()
		elif CareerSession.sim_to_match(): completed.emit()

func show_summary() -> void:
	var tally:=CareerSession.sim_match_summary
	if tally.is_empty(): return
	CareerSession.sim_match_summary={}
	var dialog:=AcceptDialog.new()
	dialog.title="Sim to Match"
	dialog.ok_button_text="Continue"
	dialog.dialog_text="Interviews  %d     Other media  %d\nDrills  %d     Rest days  %d\n\nFans  +%d     Stamina recovered  %d%%\nPoints earned  +%d"%[tally.interviews,tally.other_media,tally.drills,tally.rest,tally.fans,tally.stamina,tally.vp]
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
	dialog.get_ok_button().grab_focus()

func reset_hold() -> void:
	pad=-1
	elapsed=0.
	if is_instance_valid(inline_prompt): inline_prompt.set_fraction(0.)
	floating.set_fraction(0.)
	floating.hide()
	set_process(false)
