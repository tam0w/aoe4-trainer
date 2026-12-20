extends Control
## Shared immediate-mode drawing and hit targets. All coordinates are in canvas units.
const BG := Color("0d181e")
const PANEL := Color("14242c")
const RAISED := Color("1c3039")
const STROKE := Color("30424a")
const INK := Color("f6f4e9")
const MUTED := Color("a4b5bb")
const GOLD := Color("efbf73")
const MINT := Color("82d5bf")
const WARN := Color("ffa88a")
const FACE := preload("res://assets/fonts/manrope.ttf")
const BOOK := preload("res://assets/fonts/sourceserif4.ttf")
const SCENARIOS := [
	["Switching between Sacred Sites","focus"],
	["Queuing units","castle"],
	["Controlling knights","chess-knight"],
	["Fighting on two fronts","swords"],
	["Placing buildings","hammer"],
	["Researching upgrades","anvil"],
	["Aging up","crown"],
	["Managing control groups","users"],
	["Free practice","compass"],
	["Adding reinforcements","group"],
	["Protecting siege units","shield"],
	["Managing two Town Centers","castle"],
	["Changing army composition","layers"],
	["Clearing a population block","users"],
	["Moving villagers","route"],
	["Scouting while producing","scan-eye"],
	["Splitting an army","swords"]]
var screen_state := "windowed"

func fullscreen_label() -> String:
	return "Enter fullscreen" if screen_state in ["windowed","limited","failed"] else "Exit fullscreen"

func screen_button(r: Rect2, inline_action := false) -> void:
	var over := hit(r,"screen")
	if not inline_action: box(r,RAISED if over else PANEL,GOLD if over else STROKE)
	var label := fullscreen_label()
	var color := GOLD if over else INK
	var gap := font_pixels(28)
	var width := 0.0 if inline_action else semibold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_pixels(16)).x+gap
	var x := r.get_center().x-width*0.5
	var y := r.get_center().y
	var radius := font_pixels(8)
	var origin := r.get_center() if inline_action else Vector2(x+radius,y)
	var exiting := label=="Exit fullscreen"
	for dx in [-1,1]:
		for dy in [-1,1]:
			var corner := origin+Vector2(dx,dy)*radius*(0.35 if exiting else 1.0)
			var arm := radius*(-0.65 if exiting else 0.65)
			draw_polyline(PackedVector2Array([corner-Vector2(dx*arm,0),corner,corner-Vector2(0,dy*arm)]),color,1.8,true)
	if not inline_action: txt(Vector2(x+gap,y+5.6),label,16,color,semibold)

var targets: Array = []
var icons: Dictionary = {}
var pointer := Vector2(-100,-100)
var regular := FontVariation.new()
var semibold := FontVariation.new()
var body_ink := INK
var font_sampling := 2.0
const DEFAULT_TEXT_SIZE := 90
var text_percent := DEFAULT_TEXT_SIZE

func _init() -> void:
	regular.base_font = FACE
	regular.variation_opentype = {"weight": 480}
	semibold.base_font = FACE
	semibold.variation_opentype = { "weight": 620 }

func box(r: Rect2, fill: Color, edge := Color.TRANSPARENT, radius := 6, width := 1) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(width if edge.a > 0 else 0)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = radius > 1
	draw_style_box(sb, r)

func font_pixels(px: int) -> int:
	return roundi(px*text_percent/100.0)

func txt(pos: Vector2, value: String, px := 18, col := INK, face: Font = FACE, length := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	# Keep each line centered within the row chosen by its layout.
	var actual_px := font_pixels(px)
	pos.y += (actual_px-px)*0.35
	# Supersample fractional canvas scales without changing layout metrics.
	var ratio := get_viewport().get_final_transform().x.x
	var sampling := minf(3.0,ratio*font_sampling) if ratio<2.0 else 0.0
	if col==INK and face!=BOOK: col = body_ink
	draw_string(regular if face==FACE else face,pos,value,align,length,actual_px,col,
		TextServer.JUSTIFICATION_WORD_BOUND | TextServer.JUSTIFICATION_KASHIDA,
		TextServer.DIRECTION_AUTO,TextServer.ORIENTATION_HORIZONTAL,sampling)

func center(r: Rect2, value: String, px := 17, col := INK, face: Font = null) -> void:
	var f := face if face != null else semibold
	txt(Vector2(r.position.x,r.get_center().y + px*0.35),value,px,col,f,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func para(pos: Vector2, s: String, w: float, px := 18, col := MUTED, leading := 26, lines := 4) -> float:
	var y := pos.y
	var line := ""
	var count := 0
	for word in s.split(" "):
		if regular.get_string_size(line + " " + word, HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > w and not line.is_empty():
			txt(Vector2(pos.x,y),line,px,col,FACE,w)
			count += 1
			y += leading
			if count >= lines: return y
			line = ""
		line += (" " if line != "" else "") + word
	txt(Vector2(pos.x,y),line,px,col,FACE,w)
	return y + leading

func icon(key: String, pos: Vector2, side := 22.0, color := GOLD) -> void:
	if key.is_empty(): return
	if not icons.has(key):
		icons[key] = load("res://assets/icons/"+key+".svg")
	if icons[key]:
		draw_texture_rect(icons[key],Rect2(pos-Vector2.ONE*side/2,Vector2.ONE*side),false,color)

func hit(r: Rect2, action: String) -> bool:
	targets.append([r,action])
	return r.has_point(pointer)

func action_at(pos: Vector2) -> String:
	for i in range(targets.size()-1,-1,-1):
		if targets[i][0].has_point(pos): return targets[i][1]
	return ""

func btn(r: Rect2, title: String, action: String, glyph := "", primary := false, px := 17) -> void:
	var over := hit(r,action)
	var c := BG if primary else (GOLD if over else INK)
	box(r,(GOLD.lightened(0.15) if over else GOLD) if primary else (RAISED if over else PANEL),GOLD if over or primary else STROKE,6)
	if glyph != "":
		var offset := minf((semibold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x + 30)/2, r.size.x/2-8)
		icon(glyph,r.get_center() - Vector2(offset-11,0),21,c)
		r.position.x += 29
		r.size.x -= 29
	center(r,title,px,c)

func line_at(x: float, y: float, w: float, col := STROKE) -> void:
	draw_line(Vector2(x,y),Vector2(x+w,y),col,1)

func time_label(seconds: float) -> String:
	return "%02d:%02d.%d" % [int(seconds/60),int(seconds)%60,int(seconds*10)%10]

func unit_name(kind: String) -> String:
	return {"manatarms":"Man-at-arms","siege":"Trebuchet","ram":"Battering ram"}.get(kind,kind.replace("_"," ").capitalize())
