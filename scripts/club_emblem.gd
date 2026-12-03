extends RefCounted

static var cache: Dictionary = {}

static func texture(code: String, color: Color) -> Texture2D:
	var key := code+color.to_html()
	if cache.has(key): return cache[key]
	var styles := [
		"M14 14H50V41L32 56L14 41Z",
		"M32 7L57 25L48 54H16L7 25Z",
		"M10 20L32 8L54 20V44L32 56L10 44Z",
		"M10 13H54L47 43L32 57L17 43Z",
		"M32 7L58 32L32 57L6 32Z",
	]
	var shape: String=styles[posmod(code.hash(),styles.size())]
	var accent := color.lightened(.7).to_html(false)
	var clean := code.to_upper().replace("&","").replace("<","").replace(">","").left(3)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><path d="%s" fill="#%s" stroke="#%s" stroke-width="2"/><path d="M20 36L30 25L36 30L44 19M20 44L30 33L36 38L44 27" stroke="#%s" stroke-width="4" fill="none" stroke-linecap="round"/></svg>'%[shape,color.to_html(false),accent,accent]
	if clean.length()==3:
		svg=svg.replace('M20 36L30 25L36 30L44 19M20 44L30 33L36 38L44 27','M20 34L32 22L44 34M20 45L32 33L44 45')
	var image := Image.new()
	if image.load_svg_from_string(svg)!=OK: return null
	image.generate_mipmaps()
	var texture_ := ImageTexture.create_from_image(image)
	cache[key]=texture_
	return texture_
