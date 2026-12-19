extends RefCounted
## Grey-box pixel art drawn in code. `const Art = preload("res://scripts/art/art.gd")`.
## Chunky, bold dark outline, flat fills, big heads (1:3). Placeholder until the PixelLab sprite pass (M3).

const Ink = preload("res://scripts/art/ink.gd")
const OUTLINE := Color("17121f")
const SKIN := Color("c68a5a")
const HAIR := Color("231a1a")
const SHIRT := Color("ece6d6")
const PANTS := Color("3b4766")
const MUSTARD := Color("d9a53a")
const CREAM := Color("f2e6c4")
const BOARD := Color("2f5d3a")
const DESK := Color("7a4a2a")
const FLOOR := Color("b5563a")
const GOLD := Color("ffd24a")
const RED := Color("e0302a")


## kind "" = auto: Patrick Hand ("body") for size <= 10, Anton ("label") above. Or pass "display"/"label"/"body"/"hindi".
static func _kind(size: int, kind: String) -> String:
	if kind != "":
		return kind
	return "body" if size <= 10 else "label"


## Patrick Hand is thin at 8-10px: render it 15% larger so it stays legible on the 640x360 canvas.
static func _fs(size: int, kind: String) -> int:
	return int(round(size * 1.15)) if _kind(size, kind) == "body" else size


static func font(kind := "body") -> Font:
	return Ink.font(kind)


## Outlined box; negative w/h allowed (mirrors).
static func box(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color, ol := true) -> void:
	var r := Rect2(x, y, w, h).abs()
	if ol:
		c.draw_rect(r.grow(1.0), OUTLINE)
	c.draw_rect(r, col)


## align: 0 left, 1 center, 2 right. pos.y is the baseline. kind "" = auto by size (see _kind).
static func text(c: CanvasItem, pos: Vector2, s: String, size := 8, col := Color.WHITE, align := 0, outline := 2, kind := "") -> void:
	var k := _kind(size, kind)
	var f := Ink.font(k)
	var fs := _fs(size, kind)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := pos
	if align == 1:
		p.x -= w / 2.0
	elif align == 2:
		p.x -= w
	if outline > 0:
		c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, OUTLINE)
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


static func text_width(s: String, size := 8, kind := "") -> float:
	return Ink.font(_kind(size, kind)).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(size, kind)).x


## Word-wrapped text block, returns height used.
static func paragraph(c: CanvasItem, pos: Vector2, s: String, width: float, size := 8, col := Color.WHITE, line_h := 11.0, kind := "") -> float:
	var y := pos.y
	var line := ""
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if text_width(t, size, kind) > width and line != "":
			text(c, Vector2(pos.x, y), line, size, col, 0, 2, kind)
			y += line_h
			line = word
		else:
			line = t
	if line != "":
		text(c, Vector2(pos.x, y), line, size, col, 0, 2, kind)
		y += line_h
	return y - pos.y


const Rig = preload("res://scripts/art/rig.gd")
const Looks = preload("res://scripts/art/looks.gd")
static var _rigs := {}


static func _rig_for(accent: Color, o: Dictionary) -> Rig:
	var key: String
	var look
	if o.has("look"):
		look = o["look"]
		key = "L:" + (str(look) if look is String else str(look.hash()))
	else:
		var id := Looks.for_color(accent)
		if id != "":
			look = id
			key = "L:" + id
		else:
			var seed: int = absi(hash([accent.to_html(), o.get("wide", 1.0)]))
			look = Looks.npc(seed, "kid")
			key = "N:%d" % seed
	if not _rigs.has(key):
		_rigs[key] = Rig.new(look)
	return _rigs[key]


## A school kid, now drawn through the sprite Rig. p = feet center, f = facing (1 right / -1 left), s = scale (1.0 = 50 units tall).
## pose: idle walk jump crouch attack block hit ko. o: "look" (id or look dict) else accent colour -> character, else a seeded NPC.
## Returns anchors {"fist": Vector2, "head": Rect2, "torso": Rect2, "hand": Vector2} in the same space as p.
static func kid(c: CanvasItem, p: Vector2, accent: Color, f: int, pose: String, t: float, s := 1.0, o := {}) -> Dictionary:
	var r := _rig_for(accent, o)
	match pose:
		"attack": r.attack("punch", "active", 0.5)
		"hit": r.pose("hit_high", t)
		"ko": r.pose("knockdown", t + 1.0)
		"walk", "jump", "crouch", "block", "idle": r.pose(pose, t)
		_: r.pose("idle", t)
	var a := r.draw(c, p, f, s, {"shadow": o.get("shadow", true)})
	var h: Vector2 = a["head"]
	var ch: Vector2 = a["chest"]
	var hip: Vector2 = a["hip"]
	var u := 50.0 * s
	return {
		"fist": a["hand_f"], "hand": a["hand_f"],
		"head": Rect2(h.x - 0.1 * u, h.y - 0.05 * u, 0.2 * u, 0.2 * u),
		"torso": Rect2(ch.x - 0.12 * u, ch.y - 0.05 * u, 0.24 * u, hip.y - ch.y + 0.1 * u),
	}


static func _xeye(c: CanvasItem, p: Vector2, s: float) -> void:
	c.draw_line(p + Vector2(-1.5, -1.5) * s, p + Vector2(1.5, 1.5) * s, OUTLINE, s)
	c.draw_line(p + Vector2(-1.5, 1.5) * s, p + Vector2(1.5, -1.5) * s, OUTLINE, s)


## Hit spark: tier 0 block, 1 light, 2 heavy, 3 super. k = 0..1 progress.
static func spark(c: CanvasItem, p: Vector2, tier: int, k: float, col := Color.WHITE) -> void:
	var n := 4 + tier * 2
	var r := (6.0 + tier * 6.0) * (0.4 + k)
	var a := 1.0 - k
	for i in n:
		var ang := TAU * i / n + tier
		var d := Vector2.from_angle(ang)
		c.draw_line(p + d * r * 0.3, p + d * r, Color(col, a), 2.0 if tier < 2 else 3.0)
	Ink.dot(c, p, r * 0.35 * (1.0 - k), Color(1, 1, 1, a))


## Report-card stamp (KO "ABSENT", FULL MARKS, etc). k: 0..1 slam progress.
static func stamp(c: CanvasItem, p: Vector2, s: String, k: float, col := RED, size := 16) -> void:
	var sc := 1.0 + 2.0 * maxf(0.0, 1.0 - k * 4.0)
	var w := text_width(s, size) + 14
	var h := size + 10.0
	c.draw_set_transform(p, -0.15, Vector2(sc, sc))
	c.draw_rect(Rect2(-w / 2, -h / 2, w, h), Color(col, 0.15))
	c.draw_rect(Rect2(-w / 2, -h / 2, w, h), col, false, 2.0)
	text(c, Vector2(0, size * 0.35), s, size, col, 1, 0)
	c.draw_set_transform(Vector2.ZERO)
