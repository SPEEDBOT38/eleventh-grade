extends RefCounted
## Shared comic-menu drawing helpers (static). Everything is Ink.* primitives. 640x360 logical canvas.
const Ink = preload("res://scripts/art/ink.gd")
const Sprites = preload("res://scripts/art/sprites.gd")

const GOLD := Color("ffd24a")
const RED := Color("e0302a")
const PAPER := Color("f6efdc")
const DARK := Color("1e1630")


## Dark comic backdrop: indigo gradient, rotating halftone sunburst in `accent`, vignette.
static func backdrop(c: CanvasItem, t: float, accent := Color("ffd24a"), top := Color("2a1c48"), bot := Color("120b22")) -> void:
	Ink.gradient_rect(c, Rect2(0, 0, 640, 360), top, bot)
	Ink.speed_lines(c, Vector2(320, 190), 60.0, 520.0, 22, Color(accent, 0.10), int(t * 0.5), 3.0)
	Ink.halftone_grad(c, Rect2(0, 0, 640, 360), Color(accent, 0.22), 7.0, 0.0, 0.7, true)
	Ink.halftone_grad(c, Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.5), 9.0, 0.5, 0.0, true)


## Slanted title banner at top-left.
static func header(c: CanvasItem, text: String, sub := "", col := Color("ffd24a")) -> void:
	Ink.poly(c, [Vector2(-10, 10), Vector2(300, 10), Vector2(284, 52), Vector2(-10, 52)], Ink.INK, 3.0)
	Ink.poly(c, [Vector2(-6, 14), Vector2(292, 14), Vector2(279, 48), Vector2(-6, 48)], col, 0.0)
	Ink.letter(c, Vector2(16, 44), text, 36, Ink.INK, {"skew": 0.2})
	if sub != "":
		Ink.letter(c, Vector2(300, 38), sub, 12, Color(1, 1, 1, 0.75), {"kind": "body"})


## Menu strip: slanted parallelogram. `k` 0..1 selection slam progress.
static func strip(c: CanvasItem, pos: Vector2, w: float, text: String, on: bool, k := 1.0, col := Color("ffd24a"), h := 26.0) -> void:
	var sl := 12.0
	var ex := 0.0
	var sc := 1.0
	if on:
		ex = (1.0 - k) * -28.0 + 10.0
		sc = 1.0 + 0.12 * sin(clampf(k, 0, 1) * PI)
	var p := pos + Vector2(ex, 0)
	var pts := PackedVector2Array([p + Vector2(sl, 0), p + Vector2(w + sl, 0), p + Vector2(w, h), p + Vector2(0, h)])
	if on:
		Ink.poly(c, [p + Vector2(sl + 4, 4), p + Vector2(w + sl + 4, 4), p + Vector2(w + 4, h + 4), p + Vector2(4, h + 4)], Color(0, 0, 0, 0.45), 0.0)
	Ink.poly(c, pts, col if on else Color("2c2244"), 2.5)
	if on:
		Ink.halftone(c, Rect2(p.x + w * 0.55, p.y, w * 0.45, h), Color(0.8, 0.5, 0.0, 0.5), 4.0, 0.45)
	Ink.letter(c, p + Vector2(18, h - maxf(5.0, h * 0.24)), text, minf(22.0, h - 2.0), Ink.INK if on else Color("f6efdc"), {"skew": 0.18, "scale": sc, "outline": 0.0})
	if on:
		Ink.poly(c, [p + Vector2(-14, h * 0.5 - 7), p + Vector2(-2, h * 0.5), p + Vector2(-14, h * 0.5 + 7)], RED, 1.5)


## Dark slanted info panel with gold edge.
static func panel(c: CanvasItem, rect: Rect2, col := Color("241a3a"), edge := Color("ffd24a")) -> void:
	var s := 8.0
	var pts := PackedVector2Array([rect.position + Vector2(s, 0), Vector2(rect.end.x, rect.position.y), rect.end - Vector2(s, 0), Vector2(rect.position.x, rect.end.y)])
	Ink.poly(c, pts, col, 3.0)
	Ink.stroke(c, [rect.position + Vector2(s + 4, 4), Vector2(rect.end.x - 4, rect.position.y + 4)], 2.0, 2.0, edge)
	Ink.halftone(c, Rect2(rect.position.x, rect.end.y - 18, rect.size.x, 18), Color(1, 1, 1, 0.12), 4.0, 0.35)


## Stars for chemistry rank 0..3.
static func stars(c: CanvasItem, pos: Vector2, rank: int, col := Color("ffd24a")) -> void:
	for i in 3:
		Ink.star(c, pos + Vector2(i * 22.0, 0), 9.0, col if i < rank else Color("463a5e"), 1.5)


## Draws the title key art (assets/ui/title_key.png) cover-fit into 640x360, if present. Returns true when drawn.
static func key_art(c: CanvasItem, path: String, zoom := 1.0, pan := Vector2.ZERO) -> bool:
	var tex := Sprites.image(path)
	if tex == null:
		return false
	var sz := Vector2(640, 360) * zoom
	c.draw_texture_rect(tex, Rect2((Vector2(640, 360) - sz) * 0.5 + pan, sz), false)
	return true
