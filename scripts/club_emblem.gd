extends RefCounted

const Symbols=preload("res://scripts/club_symbols.gd")
const Shapes:=[
	"M5 6H59V31Q59 50 32 62Q5 50 5 31Z",
	"M32 2L59 17V47L32 62L5 47V17Z",
	"M32 2A30 30 0 1 1 32 62A30 30 0 1 1 32 2Z",
	"M2 10L32 4L62 10L54 48L32 60L10 48Z",
	"M32 1L63 32L32 63L1 32Z",
	"M1 9L15 14L32 4L49 14L63 9L56 39L32 61L8 39Z",
	"M3 3L32 9L61 3V59L32 53L3 59Z",
	"M4 19L19 4H45L60 19V45L45 60H19L4 45Z",
	"M2 24L12 20L9 6L24 10L32 2L40 10L55 6L52 20L62 24L54 40L57 54L40 52L32 62L24 52L7 54L10 40Z",
	"M32 4Q60 4 60 31V56H4V31Q4 4 32 4Z"
]
const Trim:=[
	"M12 32L7 27V37ZM52 32L57 27V37Z",
	"M8 15L23 9L12 20ZM56 49L41 55L52 44Z",
	"M22 52H42L32 58ZM22 12H42L32 6Z",
	"M5 22L11 27V42L5 37ZM59 22L53 27V42L59 37Z",
	"M17 6L25 10L32 4L39 10L47 6L43 13H21Z",
	"M4 43L20 53L12 52L17 60L4 54ZM60 43L44 53L52 52L47 60L60 54Z",
	"M1 17H16L11 22H3ZM63 17H48L53 22H61ZM4 24H11V28H6ZM60 24H53V28H58Z",
	"M12 46L20 54H44L52 46L46 58H18Z",
	"M24 8H29V13H24ZM35 8H40V13H35ZM30 51H35V56H30Z",
	"M2 30L12 21L9 32L12 43ZM62 30L52 21L55 32L52 43Z"
]
const COUNT=12800
static var cache:Dictionary={}

static func variant(code:String) -> int:
	var ordinal:=code.hash()
	if code.begins_with("HS") and code.substr(2).is_valid_int():
		ordinal=77+int(code.substr(2))
	elif code.begins_with("C") and code.length()>=3 and code.substr(1).is_valid_int():
		ordinal=int(code[1])*26+int(code.substr(2))
	elif code.begins_with("B") and code.substr(1).is_valid_int():
		ordinal=86+int(code.substr(1))
	return posmod(ordinal*3749+173,COUNT)

static func artwork(index:int,color:Color,code:="") -> String:
	var shape:String=Shapes[(index/128)%10]
	var style:=index/1280
	var dark:=color.lerp(Color("08132b"),.57).to_html(false)
	var light:=color.lightened(.83).to_html(false)
	var accent:=color.lightened(.34).to_html(false)
	var base:=light if style in [2,5,8] else dark
	var ink:=dark if base==light else light
	var path:=preload("res://scripts/club_mascots.gd").path(code)
	var symbol:String=Symbols.Art[index%128].replace("@","#"+ink) if path.is_empty() else '<path fill="#%s" fill-rule="evenodd" d="%s"/>'%[ink,path]
	return '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><path d="%s" fill="#%s" stroke="#%s" stroke-width="2"/><path d="%s" fill="#%s" stroke="#%s" stroke-width="1"/><g transform="translate(12.8 12.8) scale(1.6)">%s</g></svg>'%[shape,base,accent,Trim[style],accent,ink,symbol]

static func texture(code:String,color:Color) -> Texture2D:
	var key:=code+color.to_html()
	if cache.has(key): return cache[key]
	var image:=Image.new()
	if image.load_svg_from_string(artwork(variant(code),color,code))!=OK: return null
	image.generate_mipmaps()
	var result:=ImageTexture.create_from_image(image)
	if cache.size()>=256: cache.erase(cache.keys()[0])
	cache[key]=result
	return result
