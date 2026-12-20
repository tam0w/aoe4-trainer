extends RefCounted
## Reuse the HUD artwork as native pointers. The hotspot is the point that
## receives the click, in cursor pixels independent of game zoom or text size.
const HOTSPOTS := {
	"deposit": Vector2(16,18), "harvest": Vector2(5,27),
	"swords": Vector2(5,5), "crosshair": Vector2(16,16), "route": Vector2(9,8),
	"plus": Vector2(16,16), "hammer": Vector2(26,15), "flag": Vector2(7,27), "garrison": Vector2(19,18),
}

var textures := {}
var installed := ""

func install(glyph: String, tint: Color, outline: Color) -> void:
	if installed==glyph: return
	if not textures.has(glyph):
		var source: Texture2D = load("res://assets/icons/"+glyph+".svg")
		var icon := source.get_image()
		icon.resize(28,28,Image.INTERPOLATE_LANCZOS)
		var shadow := Image.create_empty(28,28,false,Image.FORMAT_RGBA8)
		for y in 28:
			for x in 28:
				var alpha := icon.get_pixel(x,y).a
				icon.set_pixel(x,y,Color(tint,alpha))
				shadow.set_pixel(x,y,Color(outline,alpha))
		var cursor := Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
		var bounds := Rect2i(0,0,28,28)
		for dy in range(1,4):
			for dx in range(1,4):
				cursor.blend_rect(shadow,bounds,Vector2i(dx,dy))
		cursor.blend_rect(icon,bounds,Vector2i(2,2))
		textures[glyph] = ImageTexture.create_from_image(cursor)
	Input.set_custom_mouse_cursor(textures[glyph],Input.CURSOR_CROSS,HOTSPOTS[glyph])
	installed = glyph

func clear() -> void:
	if installed:
		Input.set_custom_mouse_cursor(null,Input.CURSOR_CROSS)
		installed = ""
