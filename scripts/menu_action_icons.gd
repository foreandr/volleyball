extends RefCounted

const ACTIONS := {
	"Play":"play", "Quick Play":"play", "Start match":"play", "Continue":"play", "Resume":"play",
	"Pause":"pause", "Replay":"replay", "Restart":"restart", "Reset":"restart", "Rematch":"restart",
	"Back":"back", "Close":"close", "Done":"check", "Apply":"check",
	"Save":"save", "Save and leave":"save", "Save for montage":"save",
	"Team timeout   /   30 sec":"timeout", "Sim to end":"skip", "Skip warm-up":"skip",
	"Challenge line call":"report", "Sliders":"settings", "Attack setup":"court",
	"Edit blocker frames":"edit", "Edit set frames":"edit",
	"Report replay":"report", "Roster":"team",
	"Load":"load", "Delete":"delete", "Quit":"exit", "Cancel":"close",
	"Open":"load", "Run":"play", "Select country":"check", "Create athlete":"add",
	"Create":"add", "Create / Edit":"edit", "Edit":"edit", "Settings":"settings", "Options":"settings",
	"My GM":"team", "Animations":"animation", "My Career":"profile", "Wardrobe":"jersey", "Player development":"growth",
	"Sound":"sound", "Audio":"sound", "Test spike sound":"sound", "Test navigation sound":"sound",
	"Video":"video", "Camera":"video", "Clips":"video", "Controls":"controls", "Online":"online",
	"Club teams":"team", "Custom match":"settings", "Drills":"court", "Move player":"move",
	"Passing":"passing", "Forearm reception":"passing", "Setting":"setting", "Attacking":"attacking", "Spikes":"attacking",
	"Serving":"serving", "Digging":"digging", "Blocking":"blocking", "Chasing":"move", "Movement parts":"edit",
}

static var textures: Dictionary = {}

static func apply(button: Button, symbol := "") -> void:
	if symbol.is_empty():
		symbol = ACTIONS.get(button.text, "")
	if symbol.is_empty(): return
	var art := texture(symbol)
	if not art: return
	button.icon = art
	button.add_theme_constant_override("icon_max_width",20)
	button.add_theme_constant_override("h_separation",8)

static func texture(symbol: String) -> Texture2D:
	if not textures.has(symbol): textures[symbol] = make_icon(symbol)
	return textures[symbol]

static func make_icon(symbol: String) -> Texture2D:
	var drawing: String
	match symbol:
		"split": drawing='<rect x="2" y="4" width="20" height="15" rx="2"/><path d="M12 4v15M5 12h4m-2-2v4m8-1h.2m2.8-3h.2"/>'
		"play": drawing = '<path fill="#9de5d7" stroke="none" d="M9 5l11 7-11 7z"/>'
		"pause": drawing = '<path d="M9 6v12m6-12v12"/>'
		"replay": drawing = '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="m10 9 5 3-5 3z"/>'
		"timeout": drawing = '<circle cx="12" cy="14" r="7.5"/><path d="M10 3h4m-2 0v3m0 4v4l3 2m3-9 2-2"/>'
		"skip": drawing = '<path d="m4 6 7 6-7 6zm8 0 7 6-7 6zm9 0v12"/>'
		"restart": drawing = '<path d="M5 11a7 7 0 1 1 3 7M5 6v5h5"/>'
		"back": drawing = '<path d="M11 6l-6 6 6 6M5 12h14"/>'
		"forward": drawing = '<path d="m13 6 6 6-6 6M19 12H5"/>'
		"close": drawing = '<path d="m6 6 12 12M18 6 6 18"/>'
		"check": drawing = '<path d="m5 12 5 5 9-10"/>'
		"save": drawing = '<path d="M5 4h12l3 3v13H4V4zm3 0v6h8V4m0 16v-6H8v6"/>'
		"report": drawing = '<path d="M5 21V4m0 1q4-3 8 0t7 0v10q-4 3-8 0t-7 0"/>'
		"load": drawing = '<path d="M3 19V5h7l2 3h8m-17 11 4-8h14l-3 8z"/>'
		"delete": drawing = '<path d="M5 7h14m-12 3 1 10h8l1-10M9 7V4h6v3m-5 4v5m4-5v5"/>'
		"exit": drawing = '<path d="M12 5H5v14h7m-1-7h10m-4-4 4 4-4 4"/>'
		"create", "profile":
			drawing = '<circle cx="10" cy="7" r="3"/><path d="M4 19v-2a6 6 0 0 1 12 0v2z"/>'
			if symbol == "create": drawing += '<path d="M18 8h5m-2.5-2.5v5"/>'
		"add": drawing = '<path d="M12 5v14M5 12h14"/>'
		"edit": drawing = '<path d="m5 15-1 5 5-1L20 8l-4-4zM14 6l4 4"/>'
		"settings": drawing = '<path d="M4 7h16M4 12h16M4 17h16M8 5v4m8 1v4m-5 1v4"/>'
		"stamina": drawing = '<path fill="#ffc96c" stroke="none" d="M14 1 4 14h7l-1 9 11-15h-8z"/>'
		"fans": drawing = '<g stroke="none" fill="#579c9a"><circle cx="6" cy="7" r="3"/><circle cx="18" cy="7" r="3"/><circle cx="6" cy="15" r="5"/><circle cx="18" cy="15" r="5"/></g><g stroke="none" fill="#9ce2d4"><circle cx="12" cy="9" r="3"/><circle cx="12" cy="17" r="5"/></g>'
		"rest": drawing = '<path d="M3 5v15m0-4h18v4m0-4v-5q0-2-3-2h-6v5H3"/><circle cx="7" cy="10" r="2"/>'
		"jersey": drawing = '<path d="m8 4 4 3 4-3 6 4-3 4-3-2v10H8V10l-3 2-3-4z"/>'
		"growth": drawing = '<path d="M4 4v16h16M7 15l4-4 3 2 6-7m-5 0h5v5"/>'
		"mic", "mic_muted":
			drawing = '<rect x="9" y="3" width="6" height="12" rx="3"/><path d="M5 10v2a7 7 0 0 0 14 0v-2m-7 9v3m-4 0h8"/>'
			if symbol=="mic_muted": drawing += '<path stroke="#ef9b9b" stroke-width="2.4" d="m4 4 16 16"/>'
		"sound": drawing = '<path d="M4 9h4l5-5v16l-5-5H4zm12-1a6 6 0 0 1 0 8m3-11a10 10 0 0 1 0 14"/>'
		"animation": drawing = '<path d="M3 10h18v10H3zM3 10 2 6l17-4 1 4zM7 5l3 3m3-5 3 3m-6 7 5 2-5 3z"/>'
		"video": drawing = '<rect x="3" y="6" width="12" height="12" rx="2"/><path d="m15 10 6-4v12l-6-4"/>'
		"controls": drawing = '<path d="M8 7h8a5 5 0 0 1 5 4l1 4q0 4-3 2l-3-3H8l-3 3q-3 2-3-2l1-4a5 5 0 0 1 5-4Zm-1 3v4m-2-2h4m7-1h.1m3 2h.1"/>'
		"online": drawing = '<circle cx="12" cy="12" r="8"/><path d="M4 12h16m-8-8a19 19 0 0 0 0 16m0-16a19 19 0 0 1 0 16"/>'
		"team": drawing = '<circle cx="10" cy="7" r="3"/><path d="M4 19v-2a6 6 0 0 1 12 0v2zm13-15a3 3 0 0 1 0 6m1 2a5 5 0 0 1 3 5v2"/>'
		"calendar": drawing = '<rect x="4" y="6" width="16" height="14" rx="1"/><path d="M8 4v4m8-4v4M4 10h16m-11 4h.1m5 0h.1m-5 3h.1"/>'
		"vp": drawing = '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="6.8"/><path d="m9 9 3 6 3-6"/>'
		"call_ball": drawing = '<path d="M4 10h4l8-5v14l-8-5H4zM7 14l2 5m10-9 2-2m-2 6 2 2"/><circle cx="20" cy="12" r="1"/>'
		"body_save": drawing = '<path d="m4 7 5-2 3 3 3-3 5 2-2 5v7H6v-7z"/><circle cx="12" cy="12" r="2.4"/>'
		"answer_back": drawing = '<path d="m13 3-8 11h6l-1 7 9-11h-6z"/>'
		"split_second": drawing = '<circle cx="12" cy="13" r="8"/><path d="M10 3h4m-2 7v4l3 2m5-10 1 2"/>'
		"court": drawing = '<rect x="3" y="5" width="18" height="14" rx="1"/><path d="M12 5v14M8 5v14m8-14v14"/>'
		"move": drawing = '<path d="M12 3v18M3 12h18m-12-6 3-3 3 3m-6 12 3 3 3-3m-9-9-3 3 3 3m12-6 3 3-3 3"/>'
		"passing": drawing = '<circle cx="16" cy="6" r="2.5"/><path d="m4 17 5 1 10-6M5 20l5 1 10-6"/>'
		"setting": drawing = '<circle cx="12" cy="5" r="2.5"/><path d="M7 19 5 11l2-2 3 5m7 5 2-8-2-2-3 5"/>'
		"attacking": drawing = '<circle cx="16" cy="6" r="2.5"/><path d="m5 6 5 4-2 5 5 5m-3-10 6 1 4 4m-12 0-5 4"/>'
		"serving": drawing = '<circle cx="16" cy="7" r="2.5"/><path d="M4 17a13 13 0 0 1 7-12m1 11 7-4m-4 8 7-4"/>'
		"digging": drawing = '<circle cx="17" cy="7" r="2.5"/><path d="M4 20h16M3 15l5-4 5 5 6-4"/>'
		"blocking": drawing = '<path d="M4 15h16m-16 4h16m-10-4V5m4 10V5M7 9l3-4 3 4m-2 0 3-4 3 4"/>'
		_: return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><g stroke="#9de5d7" fill="none" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % drawing
	var source := Image.new()
	if source.load_svg_from_string(svg, 2.) != OK: return null
	return ImageTexture.create_from_image(source)
