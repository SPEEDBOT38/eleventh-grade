extends RefCounted
## Tiny shared menu drawing/nav for world screens (map, canteen, detention).

const Art = preload("res://scripts/art/art.gd")


static func backdrop(c: CanvasItem, t: float, tint := Color("3a2236")) -> void:
	c.draw_rect(Rect2(0, 0, 640, 360), tint)
	var Ink = load("res://scripts/art/ink.gd")
	Ink.halftone_fast(c, Rect2(0, 0, 640, 360), Color(tint.lightened(0.25), 0.5), 0.35)
	for i in 14:
		var x: float = fmod(i * 97.0 + t * (8.0 + i), 660.0) - 10.0
		var y: float = fmod(i * 53.0 + t * 14.0, 380.0) - 10.0
		c.draw_rect(Rect2(x, y, 2, 2), Color(1, 1, 0.9, 0.25))  # chalk dust
	c.draw_rect(Rect2(0, 330, 640, 30), Color(0, 0, 0, 0.35))


## Dark comic panel: slanted ink border, cream inner line, gold title tab.
static func panel(c: CanvasItem, r: Rect2, title := "", col := Art.CREAM) -> void:
	var Ink = load("res://scripts/art/ink.gd")
	var pts := PackedVector2Array([r.position + Vector2(4, 0), Vector2(r.end.x, r.position.y + 2), r.end - Vector2(4, 0), Vector2(r.position.x, r.end.y - 2)])
	Ink.poly(c, pts, Color(0.1, 0.07, 0.14, 0.95), 3.0)
	var inner := r.grow(-5)
	c.draw_rect(inner, col, false, 1.4)
	Ink.halftone_fast(c, Rect2(r.end.x - 120, r.position.y + 6, 114, 40), Color(0.88, 0.19, 0.16, 0.2), 0.5)
	if title != "":
		var w: float = Ink.text_w(title, 14.0, "display") + 24.0
		var tab := PackedVector2Array([Vector2(r.position.x + 10, r.position.y - 8), Vector2(r.position.x + 10 + w, r.position.y - 11), Vector2(r.position.x + 4 + w, r.position.y + 14), Vector2(r.position.x + 6, r.position.y + 15)])
		Ink.poly(c, tab, Art.GOLD, 2.2)
		Ink.letter(c, Vector2(r.position.x + 22, r.position.y + 9), title, 14, Art.OUTLINE, {"kind": "display", "skew": 0.15})


## Vertical list; returns y after last row. rows may be Strings. icons (optional) = prop names drawn left of each row.
static func list(c: CanvasItem, pos: Vector2, rows: Array, cur: int, size := 9, gap := 5, width := 0.0, icons := []) -> float:
	var Ink = load("res://scripts/art/ink.gd")
	var Paint = load("res://scripts/world/paint.gd")
	var y: float = pos.y
	for i in rows.size():
		var sel: bool = i == cur
		var w: float = width if width > 0.0 else Art.text_width(str(rows[i]), size) + 24
		if sel:
			var rr := Rect2(pos.x - 8, y - size - 2, w, size + 7)
			Ink.poly(c, [rr.position + Vector2(3, 0), Vector2(rr.end.x, rr.position.y), rr.end - Vector2(3, 0), Vector2(rr.position.x, rr.end.y)], Art.GOLD, 1.6)
		var ix := 6.0
		if i < icons.size():
			Paint.icon(c, str(icons[i]), Vector2(pos.x + 8, y - size * 0.4), size + 8.0, {"shadow": false})
			ix = 22.0
		if sel:
			Ink.letter(c, Vector2(pos.x + ix, y), str(rows[i]), size + 1.5, Art.OUTLINE, {"kind": "label"})
		else:
			Ink.letter(c, Vector2(pos.x + ix, y), str(rows[i]), size + 1.5, Art.CREAM, {"kind": "label", "outline": 1.5})
		y += size + gap + 3.0
	return y


## Handles up/down (and optionally left/right) press events, wrapping. Returns new index.
static func nav(e: InputEvent, cur: int, n: int, horiz := false) -> int:
	if n <= 0:
		return 0
	var d := 0
	if e.is_action_pressed("down") or (horiz and e.is_action_pressed("right")):
		d = 1
	elif e.is_action_pressed("up") or (horiz and e.is_action_pressed("left")):
		d = -1
	if d != 0:
		Sfx.play("select")
		return posmod(cur + d, n)
	return cur


static func confirm(e: InputEvent) -> bool:
	if e.is_action_pressed("confirm") and not (e is InputEventKey and e.echo):
		Sfx.play("confirm")
		return true
	return false


static func cancel(e: InputEvent) -> bool:
	return e.is_action_pressed("cancel") and not (e is InputEventKey and e.echo)
