extends RefCounted
const InkD = preload("res://scripts/art/ink.gd")
## Arena backgrounds (640x360, floor at y=320). draw(c, id, t, arena) + platforms(id).
## OWNER: world agent. One function per stage id, shared helpers below.

const Art = preload("res://scripts/art/art.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const Rig = preload("res://scripts/art/rig.gd")

const IDS := ["classroom", "corridor", "chem_lab", "physics_lab", "staff_room", "exam_hall", "assembly", "terrace",
	"canteen", "bike_shed", "library", "store_room", "banyan", "principal_office", "sports_room", "gate"]
## Painted backdrops: assets/stages/<id>.png (16:9). FLOOR_FRAC = where the painting's walkable floor line sits (fraction of image height;
## default 0.89 -> y 320). Override per stage if a painting's floor differs.
const FLOOR_FRAC := {}
const PAINT_MARGIN := 1.06   ## painting is drawn this much larger than the stage (room for parallax / shake)
const PARALLAX := 0.8        ## background follows 80% of the world zoom
## Rig.light per stage: shadow / rim colours (key_dir 1 = light from the right).
const LIGHT := {
	"terrace": {"shadow": Color("5a2a4a"), "rim": Color("ff9a4a"), "key_dir": -1},
	"exam_hall": {"shadow": Color("1f3a40"), "rim": Color("9af0c0"), "key_dir": 1},
	"assembly": {"shadow": Color("4a3a50"), "rim": Color("ffe2a0"), "key_dir": 1},
	"assembly_final": {"shadow": Color("12333a"), "rim": Color("ffd24a"), "key_dir": 1},
	"store_room": {"shadow": Color("0f2a30"), "rim": Color("4adcc8"), "key_dir": 1},
	"banyan": {"shadow": Color("2a1f48"), "rim": Color("f0b050"), "key_dir": -1},
	"canteen": {"shadow": Color("4a2a22"), "rim": Color("ffb060"), "key_dir": 1},
	"bike_shed": {"shadow": Color("5a3422"), "rim": Color("ffc070"), "key_dir": -1},
	"gate": {"shadow": Color("2f3a4a"), "rim": Color("fff0c0"), "key_dir": 1},
	"library": {"shadow": Color("3a2a30"), "rim": Color("ffe6a0"), "key_dir": 1},
	"chem_lab": {"shadow": Color("2b3a3a"), "rim": Color("c0ffd8"), "key_dir": 1},
	"physics_lab": {"shadow": Color("2b3050"), "rim": Color("d0e0ff"), "key_dir": 1},
	"principal_office": {"shadow": Color("3a1f2a"), "rim": Color("ffc880"), "key_dir": -1},
}
const MYTH := ["assembly_final", "banyan", "store_room"]
const TRANSITIONS := {"classroom": "corridor", "corridor": "staff_room", "chem_lab": "physics_lab", "physics_lab": "corridor",
	"canteen": "corridor", "library": "banyan", "terrace": "assembly", "bike_shed": "gate", "staff_room": "corridor"}
const WOOD2 := Color("5a3418")
const TILE := Color("a24a30")


static func has_painting(id: String) -> bool:
	return FileAccess.file_exists("res://assets/stages/%s.png" % id)


## Stage the wall-splat smashes the loser into ("" = none).
static func transition(stage: String) -> String:
	return TRANSITIONS.get(stage, "")


## Hazard ids auto-added to a stage: the stage interactables (scripts/fight/stage_objects.gd -> hazards/obj_*.gd).
static func objects(_stage: String) -> Array:
	return preload("res://scripts/fight/stage_objects.gd").ids(_stage)


## Sets Rig.light + Post tone for an arena stage. fear = fear-tone override.
static func apply_light(id: String, fear := false) -> void:
	Rig.light = LIGHT.get(id, {"shadow": Color("3a2a48"), "rim": Color("fff1c9"), "key_dir": 1}).duplicate()
	var post = Engine.get_main_loop().root.get_node_or_null("Post")
	if post:
		post.tone("fear" if fear else ("myth" if id in MYTH else "comedy"))


static func _draw_painted(c: CanvasItem, tex: Texture2D, id: String, arena) -> void:
	if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := PAINT_MARGIN
	var h := 360.0 * m
	var r := Rect2(320.0 - 320.0 * m, 320.0 - float(FLOOR_FRAC.get(id, 0.89)) * h, 640.0 * m, h)
	var z := 1.0
	var fc := Vector2(320, 180)
	if arena != null:
		z = float(arena.cam["zoom"])
		fc = arena.cam["focus"]
	var s := (1.0 + PARALLAX * (z - 1.0)) / z
	s = maxf(s, 326.0 / (z * (fc.x - r.position.x)))
	s = maxf(s, 326.0 / (z * (r.end.x - fc.x)))
	s = maxf(s, 186.0 / (z * (fc.y - r.position.y)))
	s = maxf(s, 186.0 / (z * (r.end.y - fc.y)))
	s = minf(s, 1.0)
	c.draw_texture_rect(tex, Rect2(fc + (r.position - fc) * s, r.size * s), false)


static func draw(c: CanvasItem, id: String, t: float, _arena = null) -> void:
	if _arena != null:  # arena only: scrolling rooms / cutscenes keep the code-drawn sets
		var tex := Sprites.image("res://assets/stages/%s.png" % id)
		if tex != null:
			_draw_painted(c, tex, id, _arena)
			return
	match id:
		"classroom": classroom(c, t)
		"corridor": corridor(c, t)
		"chem_lab": chem_lab(c, t)
		"physics_lab": physics_lab(c, t)
		"staff_room": staff_room(c, t)
		"exam_hall": exam_hall(c, t)
		"assembly": assembly(c, t)
		"terrace": terrace(c, t)
		"canteen": canteen(c, t)
		"bike_shed": bike_shed(c, t)
		"library": library(c, t)
		"store_room": store_room(c, t)
		"banyan": banyan(c, t)
		"principal_office": principal_office(c, t)
		"sports_room": sports_room(c, t)
		"gate": gate(c, t)
		_: classroom(c, t)
	if _arena != null:  # arena only: scrolling rooms pass null and draw their own platforms
		for p in platforms(id):
			plat(c, p, id)


static func platforms(id: String) -> Array:
	if has_painting(id):  # painted stages show no platforms
		return []
	match id:
		"classroom": return [Rect2(60, 270, 110, 8), Rect2(470, 270, 110, 8)]
		"corridor": return [Rect2(240, 280, 160, 7)]
		"chem_lab": return [Rect2(70, 272, 120, 8), Rect2(450, 272, 120, 8)]
		"physics_lab": return [Rect2(250, 268, 140, 8)]
		"staff_room": return [Rect2(60, 276, 120, 8)]
		"assembly": return [Rect2(230, 290, 180, 30)]
		"terrace": return [Rect2(60, 276, 100, 8), Rect2(480, 276, 100, 8)]
		"canteen": return [Rect2(80, 274, 110, 8), Rect2(450, 274, 110, 8)]
		"bike_shed": return [Rect2(250, 270, 140, 6)]
		"library": return [Rect2(40, 268, 100, 7), Rect2(500, 268, 100, 7)]
		"store_room": return [Rect2(200, 272, 100, 8), Rect2(350, 244, 90, 8)]
		"banyan": return [Rect2(190, 270, 100, 8), Rect2(360, 244, 100, 8)]
		"sports_room": return [Rect2(260, 276, 120, 7)]
		"gate": return [Rect2(30, 280, 90, 7)]
	return []


static func plat(c: CanvasItem, r: Rect2, id: String) -> void:
	if id == "assembly":
		Art.box(c, r.position.x, r.position.y, r.size.x, r.size.y, Color("8a6a4a"))
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 4), Art.CREAM)
		Art.text(c, Vector2(r.position.x + r.size.x / 2, r.position.y + 20), "STAGE", 8, Art.CREAM, 1, 1)
		return
	var wood := Art.DESK
	Art.box(c, r.position.x, r.position.y, r.size.x, r.size.y, wood)
	c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2), Color(1, 1, 1, 0.25))
	for lx in [r.position.x + 6, r.end.x - 10]:
		c.draw_rect(Rect2(lx, r.end.y, 4, 320 - r.end.y), Art.OUTLINE)
		c.draw_rect(Rect2(lx + 1, r.end.y, 2, 320 - r.end.y), WOOD2)


# ------------------------------------------------------------------ helpers
static func _room(c: CanvasItem, wall: Color, dado: Color, floor_col: Color, tile_line := true) -> void:
	c.draw_rect(Rect2(-20, -20, 680, 345), wall)
	c.draw_rect(Rect2(-20, 236, 680, 84), dado)
	c.draw_rect(Rect2(-20, 232, 680, 5), Art.CREAM)
	c.draw_rect(Rect2(-20, 237, 680, 2), Color(0, 0, 0, 0.2))
	c.draw_rect(Rect2(-20, 320, 680, 60), floor_col)
	c.draw_rect(Rect2(-20, 320, 680, 3), Color(0, 0, 0, 0.3))
	if tile_line:
		for x in range(-20, 660, 40):
			c.draw_line(Vector2(x, 322), Vector2(x - 24, 360), Color(0, 0, 0, 0.16), 1.0)
		c.draw_line(Vector2(0, 340), Vector2(640, 340), Color(0, 0, 0, 0.12), 1.0)
	c.draw_rect(Rect2(-20, 0, 680, 14), Color(0, 0, 0, 0.18))


static func _fan(c: CanvasItem, x: float, y: float, t: float, spd := 9.0) -> void:
	c.draw_line(Vector2(x, 0), Vector2(x, y), Art.OUTLINE, 2.0)
	for i in 3:
		var a: float = t * spd + i * TAU / 3.0
		var tip := Vector2(x + cos(a) * 34.0, y + sin(a) * 5.0)
		c.draw_line(Vector2(x, y), tip, Art.OUTLINE, 5.0)
		c.draw_line(Vector2(x, y), tip, Color("c8c0a8"), 3.0)
	InkD.dot(c, Vector2(x, y), 4.0, Art.OUTLINE)
	InkD.dot(c, Vector2(x, y), 2.5, Art.GOLD)


static func _window(c: CanvasItem, x: float, y: float, w: float, h: float, t: float, sky := Color("8fd0e8")) -> void:
	Art.box(c, x, y, w, h, sky)
	var cx: float = x + 4.0 + fmod(t * 3.0, w - 20.0)
	c.draw_rect(Rect2(cx, y + 8, 14, 5), Color(1, 1, 1, 0.8))
	c.draw_rect(Rect2(x + w / 2 - 1, y, 2, h), Art.OUTLINE)
	c.draw_rect(Rect2(x, y + h / 2 - 1, w, 2), Art.OUTLINE)
	for i in range(0, int(h), 8):
		c.draw_line(Vector2(x, y + i), Vector2(x + w, y + i), Color(0, 0, 0, 0.1), 1.0)


static func _board(c: CanvasItem, r: Rect2, lines: Array, size := 12) -> void:
	Art.box(c, r.position.x - 4, r.position.y - 4, r.size.x + 8, r.size.y + 8, Art.DESK)
	c.draw_rect(r, Art.BOARD)
	c.draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x, 3), Color(0, 0, 0, 0.25))
	var y: float = r.position.y + size + 6
	for l in lines:
		Art.text(c, Vector2(r.position.x + r.size.x / 2, y), str(l), size, Color(1, 1, 1, 0.85), 1, 0)
		y += size + 4
	c.draw_rect(Rect2(r.position.x + 6, r.end.y + 4, r.size.x - 12, 3), Art.OUTLINE)  # chalk tray
	c.draw_rect(Rect2(r.end.x - 30, r.end.y + 1, 10, 4), Color("f4f0e0"))


static func _clock(c: CanvasItem, p: Vector2, r: float, t: float) -> void:
	InkD.dot(c, p, r + 2, Art.OUTLINE)
	InkD.dot(c, p, r, Color("f4f0e0"))
	for i in 12:
		var a: float = i * TAU / 12.0
		c.draw_line(p + Vector2.from_angle(a) * (r - 3), p + Vector2.from_angle(a) * (r - 1), Art.OUTLINE, 1.0)
	c.draw_line(p, p + Vector2.from_angle(t * 0.5 - 1.2) * (r - 3), Art.OUTLINE, 2.0)
	c.draw_line(p, p + Vector2.from_angle(t * 0.04 - 0.5) * (r - 6), Art.OUTLINE, 2.0)
	c.draw_line(p, p + Vector2.from_angle(t * 6.2832) * (r - 2), Art.RED, 1.0)


static func _desk(c: CanvasItem, x: float, base_y: float, w := 44.0, h := 22.0, col := Art.DESK) -> void:
	Art.box(c, x, base_y - h, w, 5, col)
	c.draw_rect(Rect2(x + 4, base_y - h + 5, 3, h - 5), Art.OUTLINE)
	c.draw_rect(Rect2(x + w - 7, base_y - h + 5, 3, h - 5), Art.OUTLINE)
	Art.box(c, x + 6, base_y - h + 7, w - 12, 5, WOOD2)


static func _poster(c: CanvasItem, r: Rect2, col: Color, s: String, size := 7, tilt := 0.0) -> void:
	c.draw_set_transform(r.get_center(), tilt, Vector2.ONE)
	var rr := Rect2(-r.size / 2, r.size)
	c.draw_rect(rr.grow(1), Art.OUTLINE)
	c.draw_rect(rr, col)
	var ls := s.split("\n")
	for i in ls.size():
		Art.text(c, Vector2(0, 3 + (i - (ls.size() - 1) / 2.0) * (size + 2)), ls[i], size, Art.OUTLINE, 1, 0)
	c.draw_set_transform(Vector2.ZERO)


static func _notice_board(c: CanvasItem, x: float, y: float, w: float, h: float, t: float) -> void:
	Art.box(c, x, y, w, h, Color("b98a52"))
	c.draw_rect(Rect2(x + 3, y + 3, w - 6, h - 6), Color("d9b06a"))
	var cols := [Art.CREAM, Color("f2a0a0"), Color("a0d0f2"), Color("f2e070")]
	var i := 0
	for px in range(int(x) + 8, int(x + w) - 20, 22):
		var r := Rect2(px, y + 8 + (i % 2) * 14, 16, 18)
		c.draw_rect(r, cols[i % 4])
		c.draw_rect(Rect2(px + 7, r.position.y - 1, 2, 2), Art.RED)
		for k in 3:
			c.draw_line(Vector2(px + 3, r.position.y + 5 + k * 4), Vector2(px + 13, r.position.y + 5 + k * 4), Color(0, 0, 0, 0.35), 1.0)
		i += 1
	c.draw_rect(Rect2(x + w - 22, y + h - 22 + sin(t * 2.0) * 0.5, 14, 16), Color.WHITE)


static func _cooler(c: CanvasItem, x: float, base_y: float, t: float) -> void:
	Art.box(c, x, base_y - 38, 22, 38, Color("c8d4d8"))
	Art.box(c, x + 3, base_y - 58, 16, 20, Color("7ac8f0"))
	c.draw_rect(Rect2(x + 5, base_y - 56, 3, 14), Color(1, 1, 1, 0.5))
	c.draw_rect(Rect2(x + 8, base_y - 28, 6, 3), Art.RED)
	c.draw_rect(Rect2(x + 10, base_y - 25, 2, 4 + int(t * 6) % 3), Color("7ac8f0"))


static func _shelf(c: CanvasItem, r: Rect2, seed_i: int) -> void:
	Art.box(c, r.position.x, r.position.y, r.size.x, r.size.y, Art.DESK)
	var cols := [Color("8a2a2a"), Color("2a5a8a"), Color("c8a030"), Color("3a7a4a"), Color("6a3a7a"), Color("d8d0b0")]
	var rows: int = int(r.size.y / 28)
	for row in rows:
		var by: float = r.position.y + 4 + row * 28
		var x: float = r.position.x + 3
		var k: int = seed_i + row * 3
		while x < r.end.x - 8:
			var bw: float = 4.0 + (k * 7 % 5)
			var bh: float = 16.0 + (k * 5 % 8)
			c.draw_rect(Rect2(x, by + 24 - bh, bw, bh), cols[k % 6])
			c.draw_rect(Rect2(x, by + 24 - bh, 1, bh), Color(0, 0, 0, 0.3))
			x += bw + 1
			k += 1
		c.draw_rect(Rect2(r.position.x + 2, by + 24, r.size.x - 4, 3), WOOD2)


static func _banner(c: CanvasItem, x: float, y: float, w: float, s: String, col: Color, t: float) -> void:
	var sw: float = sin(t * 1.5 + x) * 1.5
	c.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y + sw), Vector2(x + w, y + 22 + sw), Vector2(x, y + 22)]), col)
	c.draw_polyline(PackedVector2Array([Vector2(x, y), Vector2(x + w, y + sw), Vector2(x + w, y + 22 + sw), Vector2(x, y + 22), Vector2(x, y)]), Art.OUTLINE, 1.5)
	Art.text(c, Vector2(x + w / 2, y + 15 + sw), s, 9, Color.WHITE, 1, 1)


static func _pillar(c: CanvasItem, x: float, w := 26.0, col := Art.CREAM) -> void:
	Art.box(c, x, 0, w, 320, col)
	c.draw_rect(Rect2(x, 0, 3, 320), Color(1, 1, 1, 0.25))
	c.draw_rect(Rect2(x + w - 4, 0, 4, 320), Color(0, 0, 0, 0.15))
	c.draw_rect(Rect2(x - 3, 300, w + 6, 20), col)
	c.draw_rect(Rect2(x - 3, 300, w + 6, 2), Art.OUTLINE)


# ------------------------------------------------------------------ stages
static func classroom(c: CanvasItem, t: float) -> void:
	_room(c, Art.MUSTARD, Color("c8922e"), Art.FLOOR)
	_board(c, Rect2(160, 52, 320, 118), ["DO NOT FIGHT IN CORRIDOR", "(corridor: noted. classroom: ???)", "HW: pg 47-212. tomorrow."], 13)
	Art.text(c, Vector2(176, 160), "x = ? (nobody knows)", 8, Color(1, 1, 1, 0.5), 0, 0)
	_window(c, 40, 70, 80, 90, t)
	_window(c, 520, 70, 80, 90, t)
	_fan(c, 200, 22, t)
	_fan(c, 440, 22, t, 8.0)
	_clock(c, Vector2(320, 30), 12, t)
	_poster(c, Rect2(8, 180, 26, 36), Color("e07a5a"), "11-A", 7, -0.05)
	_poster(c, Rect2(606, 176, 28, 40), Color("7ab0e0"), "TIME\nTABLE", 6, 0.06)
	# teacher table + register + chalk
	_desk(c, 290, 320, 60, 34)
	Art.box(c, 300, 276, 18, 4, Color("f4f0e0"))
	Art.text(c, Vector2(309, 279), "REG", 4, Art.OUTLINE, 1, 0)
	for x in [20, 90, 470, 540]:
		_desk(c, float(x), 320, 44, 20)
	for x in [60, 120]:
		_desk(c, float(x), 320, 40, 14, Color("6a3e20"))


static func corridor(c: CanvasItem, t: float) -> void:
	_room(c, Color("d9a53a"), Color("b8802a"), Art.FLOOR)
	for i in 4:
		var x: float = 30.0 + i * 160.0
		Art.box(c, x, 100, 70, 130, Color("7a5a3a"))
		c.draw_rect(Rect2(x + 4, 104, 62, 122), Color("a07a4a"))
		Art.text(c, Vector2(x + 35, 90), ["6-A", "7-B", "8-C", "8-D"][i], 9, Art.CREAM, 1, 1)
		InkD.dot(c, Vector2(x + 60, 170), 2.5, Art.GOLD)
	_notice_board(c, 270, 90, 100, 70, t)
	_banner(c, 250, 62, 140, "DO NOT RUN. (RUN.)", Color("a82020"), t)
	for x in [120, 280, 440, 560]:
		_fan(c, float(x), 18, t, 7.0)
	_cooler(c, 590, 320, t)
	for i in 6:
		Art.box(c, 14 + i * 100, 262, 20, 58, Color("6a8a9a"))
		c.draw_rect(Rect2(18 + i * 100, 270, 12, 2), Color(0, 0, 0, 0.4))
	_poster(c, Rect2(440, 172, 36, 24), Color("f2e070"), "NO RUNNING", 5, 0.04)
	# plat = bench
	c.draw_rect(Rect2(232, 252, 6, 28), Color(0, 0, 0, 0))


static func chem_lab(c: CanvasItem, t: float) -> void:
	_room(c, Color("a8b890"), Color("587a60"), Color("8a8a7a"))
	_board(c, Rect2(200, 44, 240, 80), ["H2O + HW = H2O NO", "NaCl = salt (like my results)"], 11)
	# periodic table
	Art.box(c, 20, 60, 110, 70, Color("f2e6c4"))
	for r in 4:
		for k in 8:
			c.draw_rect(Rect2(24 + k * 13, 64 + r * 15, 11, 12), [Color("e8a0a0"), Color("a0d0e8"), Color("e8d890"), Color("a8e0a8")][(r + k) % 4])
	for x in [500, 560]:
		Art.box(c, float(x), 150, 50, 60, Color("7a5a3a"))
		for k in 3:
			c.draw_rect(Rect2(x + 6 + k * 14, 158, 8, 20), [Color("e04040"), Color("40c040"), Color("4080e0")][k])
	# fume hood + skeleton
	Art.box(c, 150, 150, 40, 80, Color("e8e8d8"))
	Art.text(c, Vector2(170, 196), "OK", 8, Art.OUTLINE, 1, 0)
	_fan(c, 320, 20, t, 6.0)
	# benches
	for x in [20, 230, 400]:
		Art.box(c, float(x), 272, 100, 8, Color("2a3a3a"))
		c.draw_rect(Rect2(x + 6, 280, 6, 40), Art.OUTLINE)
		c.draw_rect(Rect2(x + 88, 280, 6, 40), Art.OUTLINE)
	# bubbling flask
	var fx: float = 260.0
	Art.box(c, fx, 246, 22, 26, Color(0.4, 1.0, 0.4, 0.8))
	for i in 3:
		var by: float = 246.0 - fmod(t * 20.0 + i * 11.0, 26.0)
		InkD.dot(c, Vector2(fx + 6 + i * 5, by + 10), 2.0, Color(0.7, 1, 0.7, 0.8))
	Art.text(c, Vector2(320, 300), "ACID. DO NOT LICK.", 8, Art.RED, 1, 1)
	# acid puddle on floor
	c.draw_rect(Rect2(480, 321, 70, 6), Color(0.4, 1.0, 0.3, 0.55 + sin(t * 3.0) * 0.15))


static func physics_lab(c: CanvasItem, t: float) -> void:
	_room(c, Color("9ab0c0"), Color("4a6078"), Color("8a8a8a"))
	_board(c, Rect2(210, 40, 220, 80), ["F = m a", "F = fine, I'll fight"], 12)
	# pendulums
	for i in 5:
		var px: float = 120.0 + i * 20.0
		var ang: float = sin(t * 2.6) * 0.5 if i == 0 else (-sin(t * 2.6) * 0.5 if i == 4 else 0.0)
		ang = clampf(ang, -0.5, 0.0) if i == 0 else clampf(ang, 0.0, 0.5)
		var bob := Vector2(px + sin(ang) * 54, 160 + cos(ang) * 54)
		c.draw_line(Vector2(px, 160), bob, Art.OUTLINE, 1.5)
		InkD.dot(c, bob, 8, Art.OUTLINE)
		InkD.dot(c, bob, 6.5, Color("c0c8d0"))
	c.draw_rect(Rect2(100, 156, 120, 5), Art.OUTLINE)
	# magnet
	c.draw_rect(Rect2(500, 90, 24, 14), Art.OUTLINE)
	c.draw_rect(Rect2(502, 92, 10, 10), Art.RED)
	c.draw_rect(Rect2(512, 92, 10, 10), Color("4060d0"))
	for k in 4:
		var rr: float = 10.0 + k * 6.0 + fmod(t * 8.0, 6.0)
		c.draw_arc(Vector2(512, 104), rr, 0.2, PI - 0.2, 8, Color(1, 1, 1, 0.25 - k * 0.05), 1.0)
	_fan(c, 320, 20, t, 6.0)
	for x in [30, 540]:
		Art.box(c, float(x), 256, 70, 8, Color("3a3a40"))
		c.draw_rect(Rect2(x + 6, 264, 6, 56), Art.OUTLINE)
		c.draw_rect(Rect2(x + 58, 264, 6, 56), Art.OUTLINE)
	_poster(c, Rect2(40, 90, 50, 36), Color("f2e6c4"), "g = 9.8\n(ish)", 7, -0.05)
	# tesla spark
	var a: float = fmod(t, 1.2)
	if a < 0.1:
		c.draw_line(Vector2(560, 250), Vector2(572, 220), Color("a0f0ff"), 2.0)
		c.draw_line(Vector2(572, 220), Vector2(564, 200), Color("a0f0ff"), 2.0)


static func staff_room(c: CanvasItem, t: float) -> void:
	_room(c, Color("c9b38a"), Color("8a6a4a"), Color("9a5a3a"))
	_fan(c, 160, 20, t, 8.0)
	_fan(c, 480, 20, t, 8.0)
	_board(c, Rect2(230, 48, 180, 70), ["TEA-TIME: 4:00", "MARKS: CONFIDENTIAL", "(ask Maths sir)"], 10)
	_clock(c, Vector2(320, 140), 10, t)
	# staff desks with piles of copies
	for x in [20, 470]:
		_desk(c, float(x), 320, 120, 30)
		for k in 4:
			Art.box(c, x + 10 + k * 10, 258 - k * 3, 28, 6, Color("f4f0e0"))
		Art.box(c, x + 80, 286, 14, 14, Color("e07a2a"))  # chai glass
	# almirah
	Art.box(c, 560, 120, 60, 112, Color("5a6a7a"))
	c.draw_line(Vector2(590, 124), Vector2(590, 228), Art.OUTLINE, 2.0)
	_poster(c, Rect2(40, 90, 62, 40), Color("f2a0a0"), "STAFF ONLY\n(YOU)", 6, -0.03)
	Art.text(c, Vector2(320, 300), "PAPER-CHECKING IN PROGRESS", 7, Art.CREAM, 1, 1)


static func exam_hall(c: CanvasItem, t: float) -> void:
	_room(c, Color("cdbf9a"), Color("9a8a6a"), Color("8a5a3a"))
	for x in [100, 220, 420, 540]:
		_window(c, float(x), 40, 50, 90, t, Color("a8c8d8"))
	_clock(c, Vector2(320, 62), 22, t)
	_board(c, Rect2(250, 100, 140, 36), ["SILENCE. EXAM IN PROGRESS", ""], 7)
	_banner(c, 240, 144, 160, "ALL THE BEST (YOU'LL NEED IT)", Color("a82020"), t)
	# desk rows in perspective (empty)
	for row in 3:
		var y: float = 320.0 - row * 26.0
		var sc: float = 1.0 - row * 0.2
		for k in range(-1, 8):
			var x: float = 10.0 + k * 86.0 * sc + row * 18.0
			Art.box(c, x, y - 16 * sc, 40 * sc, 5 * sc, Color("7a4a2a"))
			c.draw_rect(Rect2(x + 3, y - 11 * sc, 3, 11 * sc), Art.OUTLINE)
			c.draw_rect(Rect2(x + 34 * sc, y - 11 * sc, 3, 11 * sc), Art.OUTLINE)
			c.draw_rect(Rect2(x + 14 * sc, y - 28 * sc, 12 * sc, 7 * sc), Color("f4f0e0"))  # answer sheet
	_fan(c, 130, 22, t, 5.0)
	_fan(c, 510, 22, t, 5.0)
	Art.text(c, Vector2(320, 190), "ROLL NO.  ______", 8, Art.OUTLINE, 1, 0)


static func assembly(c: CanvasItem, t: float) -> void:
	for y in range(0, 232, 8):
		c.draw_rect(Rect2(-20, y, 680, 8), Color("e8a860").lerp(Color("f8d890"), y / 232.0))
	InkD.dot(c, Vector2(520, 70), 28, Color(1, 0.95, 0.7, 0.9))
	# school building behind
	Art.box(c, -10, 120, 660, 120, Color("d9a53a"))
	for i in 12:
		Art.box(c, 10 + i * 54, 140, 30, 34, Color("5a7a8a"))
		c.draw_rect(Rect2(25 + i * 54, 140, 2, 34), Art.OUTLINE)
		Art.box(c, 10 + i * 54, 190, 30, 34, Color("5a7a8a"))
	c.draw_rect(Rect2(-10, 118, 660, 6), Art.CREAM)
	# PT banner
	_banner(c, 120, 90, 400, "PT SIR IS WATCHING. ALWAYS.", Color("2a5a9a"), t)
	# flag pole + flag
	c.draw_rect(Rect2(578, 40, 5, 290), Art.OUTLINE)
	c.draw_rect(Rect2(579, 40, 3, 290), Color("c8c8c8"))
	for i in 3:
		var col: Color = [Color("ff9933"), Color.WHITE, Color("138808")][i]
		var pts := PackedVector2Array()
		for k in 11:
			pts.append(Vector2(583 + k * 4.0, 42 + i * 8.0 + sin(t * 4.0 + k * 0.6 + i) * 2.0 * (k / 10.0)))
		var poly := PackedVector2Array(pts)
		for k in range(10, -1, -1):
			poly.append(Vector2(583 + k * 4.0, 50 + i * 8.0 + sin(t * 4.0 + k * 0.6 + i) * 2.0 * (k / 10.0)))
		c.draw_colored_polygon(poly, col)
	InkD.dot(c, Vector2(603, 57), 3.0, Color("2a3a9a"))
	# ground with painted assembly lines
	c.draw_rect(Rect2(-20, 232, 680, 88), Color("b49a6a"))
	c.draw_rect(Rect2(-20, 320, 680, 60), Color("a08a5a"))
	for x in range(0, 640, 32):
		c.draw_line(Vector2(x, 322), Vector2(x - 12, 360), Color(1, 1, 1, 0.12), 1.0)
	for i in 5:
		c.draw_line(Vector2(0, 250 + i * 14), Vector2(640, 250 + i * 14), Color(1, 1, 1, 0.1), 2.0)
	# crack in the ground (Act 0)
	c.draw_polyline(PackedVector2Array([Vector2(300, 324), Vector2(318, 332), Vector2(310, 342), Vector2(336, 354)]), Color(0, 0, 0, 0.45), 2.0)
	c.draw_rect(Rect2(40, 296, 4, 24), Art.OUTLINE)  # mic stand
	InkD.dot(c, Vector2(42, 294), 3.0, Art.OUTLINE)


static func terrace(c: CanvasItem, t: float) -> void:
	for y in range(0, 250, 8):
		c.draw_rect(Rect2(-20, y, 680, 8), Color("78c0e8").lerp(Color("f8d8a0"), y / 250.0))
	for i in 3:
		var cx: float = fmod(i * 230.0 + t * (6.0 + i * 2.0), 760.0) - 60.0
		c.draw_rect(Rect2(cx, 40 + i * 30, 70, 14), Color(1, 1, 1, 0.8))
		c.draw_rect(Rect2(cx + 12, 32 + i * 30, 40, 14), Color(1, 1, 1, 0.8))
	# skyline
	for i in 14:
		var h: float = 40.0 + (i * 37 % 60)
		c.draw_rect(Rect2(i * 50 - 10, 240 - h, 36, h), Color("7a8aa0"))
	# water tanks
	for x in [300, 430, 540]:
		Art.box(c, float(x), 180, 60, 70, Color("2a2a3a"))
		c.draw_rect(Rect2(x + 4, 184, 8, 62), Color(1, 1, 1, 0.1))
		Art.text(c, Vector2(x + 30, 222), "WATER", 7, Art.CREAM, 1, 1)
		c.draw_rect(Rect2(x + 8, 250, 4, 70), Art.OUTLINE)
		c.draw_rect(Rect2(x + 48, 250, 4, 70), Art.OUTLINE)
	# badminton net
	c.draw_rect(Rect2(150, 244, 3, 76), Art.OUTLINE)
	c.draw_rect(Rect2(250, 244, 3, 76), Art.OUTLINE)
	for i in range(0, 100, 6):
		c.draw_line(Vector2(152 + i, 248), Vector2(152 + i, 270), Color(1, 1, 1, 0.5), 1.0)
	for j in 4:
		c.draw_line(Vector2(152, 248 + j * 6), Vector2(252, 248 + j * 6 + sin(t * 2.0) * 0.8), Color(1, 1, 1, 0.5), 1.0)
	c.draw_rect(Rect2(-20, 320, 680, 60), Color("9a8a78"))
	c.draw_rect(Rect2(-20, 306, 680, 14), Color("b0a08a"))
	for x in range(0, 640, 32):
		c.draw_line(Vector2(x, 322), Vector2(x - 12, 360), Color(0, 0, 0, 0.15), 1.0)
	# shuttlecock
	var sp := Vector2(200 + sin(t * 1.3) * 40, 200 + cos(t * 2.6) * 20)
	InkD.dot(c, sp, 3, Color.WHITE)
	c.draw_rect(Rect2(-20, 296, 680, 6), Art.CREAM)


static func canteen(c: CanvasItem, t: float) -> void:
	_room(c, Color("e0b050"), Color("b06a3a"), Color("c0704a"))
	_fan(c, 150, 20, t, 8.0)
	_fan(c, 480, 20, t, 8.0)
	# menu board
	Art.box(c, 230, 34, 180, 100, Color("2a2a2a"))
	Art.text(c, Vector2(320, 52), "TODAY'S MENU", 10, Art.GOLD, 1, 1)
	var menu := ["SAMOSA ........ Rs 10", "SAMOSA (LARGE)  Rs 10", "SAMOSA (EXTRA)  Rs 10", "PRICES: NON-NEGOTIABLE"]
	for i in menu.size():
		Art.text(c, Vector2(240, 70 + i * 14), menu[i], 7, Color("f4f0e0"), 0, 0)
	# counter + steaming kadhai
	Art.box(c, 220, 262, 200, 20, Color("8a4a2a"))
	Art.box(c, 220, 282, 200, 38, Color("6a3a20"))
	Art.box(c, 250, 240, 60, 22, Color("2a2a2a"))
	for i in 3:
		var sy: float = 236.0 - fmod(t * 14.0 + i * 8.0, 26.0)
		InkD.dot(c, Vector2(268 + i * 12 + sin(t * 3.0 + i) * 3, sy), 3.0, Color(1, 1, 1, 0.35))
	Art.box(c, 340, 250, 40, 12, Color("f2b030"))  # samosa tray
	for k in 4:
		c.draw_colored_polygon(PackedVector2Array([Vector2(344 + k * 9, 250), Vector2(352 + k * 9, 250), Vector2(348 + k * 9, 240)]), Color("c8802a"))
	# tables on the sides
	for x in [60, 500]:
		_desk(c, float(x), 320, 90, 36, Color("a06a3a"))
		Art.box(c, x + 10, 276, 10, 8, Color("e04040"))
		Art.box(c, x + 40, 276, 10, 8, Color("f4f0e0"))
	_poster(c, Rect2(40, 120, 46, 30), Color("f2e070"), "NO CREDIT\n(SERIOUSLY)", 6, -0.05)
	_poster(c, Rect2(560, 130, 50, 32), Color("e07a5a"), "SAMOSA\nBHAI", 7, 0.05)


static func bike_shed(c: CanvasItem, t: float) -> void:
	_room(c, Color("8a7a60"), Color("5a4a38"), Color("7a6a5a"), false)
	c.draw_rect(Rect2(-20, 90, 680, 8), Color("6a8a9a"))  # tin roof
	for x in range(-20, 660, 24):
		c.draw_line(Vector2(x, 90), Vector2(x + 8, 98), Color(0, 0, 0, 0.3), 1.0)
	for x in [30, 610]:
		c.draw_rect(Rect2(x, 98, 6, 222), Art.OUTLINE)
	# bikes in rows
	for i in 9:
		var bx: float = 20.0 + i * 70.0
		var by: float = 320.0
		c.draw_arc(Vector2(bx, by - 14), 12, 0, TAU, 16, Art.OUTLINE, 2.0)
		c.draw_arc(Vector2(bx + 30, by - 14), 12, 0, TAU, 16, Art.OUTLINE, 2.0)
		c.draw_line(Vector2(bx, by - 14), Vector2(bx + 14, by - 30), [Art.RED, Color("4060d0"), Color("40a060")][i % 3], 3.0)
		c.draw_line(Vector2(bx + 14, by - 30), Vector2(bx + 30, by - 14), [Art.RED, Color("4060d0"), Color("40a060")][i % 3], 3.0)
		c.draw_line(Vector2(bx + 24, by - 30), Vector2(bx + 30, by - 34), Art.OUTLINE, 2.0)
		c.draw_line(Vector2(bx + 8, by - 30), Vector2(bx + 16, by - 30), Art.OUTLINE, 3.0)
	_banner(c, 220, 110, 200, "CYCLE STAND - PARK AT OWN RISK", Color("2a5a9a"), t)
	Art.text(c, Vector2(320, 160), "AUTHORISED PERSONNEL (AND DUELS)", 8, Art.CREAM, 1, 1)
	# dangling bulb
	c.draw_line(Vector2(320, 98), Vector2(320, 190), Art.OUTLINE, 1.0)
	InkD.dot(c, Vector2(320, 196), 6, Color(1, 0.9, 0.5, 0.6 + sin(t * 12.0) * 0.05))
	InkD.dot(c, Vector2(320, 196), 24, Color(1, 0.9, 0.5, 0.08))


static func library(c: CanvasItem, t: float) -> void:
	_room(c, Color("8a6a4a"), Color("5a3a22"), Color("7a4a30"))
	for i in 5:
		_shelf(c, Rect2(-4 + i * 130, 40, 112, 190), i * 2)
	Art.text(c, Vector2(320, 30), "SILENCE PLEASE", 12, Art.CREAM, 1, 1)
	_banner(c, 250, 250, 140, "BACK SHELF: DO NOT PUSH", Color("a82020"), t)
	# lamp glow
	for x in [150, 500]:
		InkD.dot(c, Vector2(x, 236), 40, Color(1, 0.85, 0.4, 0.07 + sin(t * 2.0 + x) * 0.01))
		Art.box(c, float(x) - 3, 222, 6, 14, Color("2a6a3a"))
	for k in 5:
		var px: float = fmod(k * 131.0 + t * 7.0, 640.0)
		InkD.dot(c, Vector2(px, 120 + k * 22 + sin(t + k) * 6), 1.0, Color(1, 1, 0.8, 0.6))
	for x in [250, 360]:
		_desk(c, float(x), 320, 60, 26, Color("a07040"))
		Art.box(c, x + 12, 290, 14, 4, Color("e0d0a0"))


static func store_room(c: CanvasItem, t: float) -> void:
	_room(c, Color("4a4a50"), Color("2e2e36"), Color("3a3430"), false)
	c.draw_rect(Rect2(-20, 0, 680, 360), Color(0, 0, 0.1, 0.25))
	# stacked boxes and old desks
	for i in 7:
		var x: float = 10.0 + i * 95.0
		var h: float = 30.0 + (i * 17 % 40)
		Art.box(c, x, 320 - h, 50, h, Color("8a6a40"))
		c.draw_line(Vector2(x + 25, 320 - h), Vector2(x + 25, 320), Color(0, 0, 0, 0.3), 1.0)
	for x in [160, 440]:
		_desk(c, float(x), 252, 60, 30, Color("5a3a22"))
	# runes on wall pulse (curse origin)
	for i in 5:
		var rx: float = 120.0 + i * 90.0
		var a: float = 0.35 + 0.35 * sin(t * 1.5 + i)
		InkD.dot(c, Vector2(rx, 120), 18, Color(1.0, 0.4, 0.2, a * 0.2))
		c.draw_arc(Vector2(rx, 120), 14, 0, TAU, 12, Color(1.0, 0.5, 0.2, a), 2.0)
		c.draw_line(Vector2(rx - 8, 114), Vector2(rx + 8, 126), Color(1.0, 0.5, 0.2, a), 2.0)
	Art.text(c, Vector2(320, 70), "STORE ROOM - UNAUTHORISED", 10, Color("ff9a60"), 1, 1)
	# hanging bulb
	c.draw_line(Vector2(320, 0), Vector2(320, 60), Art.OUTLINE, 1.0)
	InkD.dot(c, Vector2(320, 64), 5, Color(1, 0.85, 0.5, 0.7 + sin(t * 20.0) * 0.1 * float(int(t * 2) % 5 == 0)))
	# cobweb
	c.draw_line(Vector2(0, 0), Vector2(40, 40), Color(1, 1, 1, 0.3), 1.0)
	c.draw_line(Vector2(0, 0), Vector2(10, 50), Color(1, 1, 1, 0.3), 1.0)
	c.draw_arc(Vector2(0, 0), 30, 0, PI / 2, 8, Color(1, 1, 1, 0.3), 1.0)


static func banyan(c: CanvasItem, t: float) -> void:
	for y in range(0, 320, 8):
		c.draw_rect(Rect2(-20, y, 680, 8), Color("e8c070").lerp(Color("7ab060"), y / 320.0))
	c.draw_rect(Rect2(-20, 320, 680, 60), Color("6a5a3a"))
	c.draw_rect(Rect2(-20, 316, 680, 8), Color("5a8a3a"))
	# trunk
	Art.box(c, 270, 90, 100, 232, Color("5a3a22"))
	for i in 8:
		c.draw_line(Vector2(280 + i * 12, 100), Vector2(276 + i * 12 + (i % 3) * 3, 320), Color(0, 0, 0, 0.25), 2.0)
	# carved names
	var names := ["ASHU + ???", "RAM WAS HERE 1947", "FAIL 1923", "DRONA SIR", "11-A 2K24", "A.K.A. 3000 YRS"]
	for i in names.size():
		Art.text(c, Vector2(320, 120 + i * 24), names[i], 7, Color("d8b080"), 1, 0)
	# canopy
	for i in 14:
		var cx: float = i * 50.0
		var cy: float = 40.0 + (i * 23 % 40) + sin(t * 0.8 + i) * 2.0
		InkD.dot(c, Vector2(cx, cy), 46, Color("2a6a2a"))
		InkD.dot(c, Vector2(cx + 14, cy + 10), 34, Color("3a8a34"))
	# hanging aerial roots
	for i in 16:
		var rx: float = 40.0 + i * 38.0
		var sway: float = sin(t * 1.2 + i) * 3.0
		c.draw_line(Vector2(rx, 80), Vector2(rx + sway, 150 + (i * 31 % 90)), Color("6a4a2a"), 2.0)
	# sleeping spot (Ashwatthama's mat)
	c.draw_rect(Rect2(400, 308, 70, 8), Color("c04a30"))
	c.draw_rect(Rect2(400, 308, 70, 2), Color(1, 1, 1, 0.2))
	Art.text(c, Vector2(436, 304), "Zzz", 8 + int(sin(t * 2) + 1), Color(1, 1, 1, 0.5 + 0.3 * sin(t * 2)), 1, 1)
	for k in 6:
		var lx: float = fmod(k * 113.0 + t * 12.0, 640.0)
		c.draw_rect(Rect2(lx, 60.0 + fmod(t * 25.0 + k * 40.0, 250.0), 3, 2), Color("8ac040"))


static func principal_office(c: CanvasItem, t: float) -> void:
	_room(c, Color("7a2a2a"), Color("4a1a1a"), Color("5a3a2a"))
	_fan(c, 320, 20, t, 5.0)
	# photo wall
	var xs := [40, 110, 180, 250, 320, 390, 460]
	for i in xs.size():
		var x: float = xs[i]
		Art.box(c, x, 60, 52, 62, Color("d8c8a0"))
		c.draw_rect(Rect2(x + 4, 64, 44, 54), Color("8a7a60"))
		Art.box(c, x + 18, 78, 16, 18, Color("c68a5a"))
		c.draw_rect(Rect2(x + 14, 98, 24, 18), Color("3a3a50"))
		Art.text(c, Vector2(x + 26, 132), str(1950 + i * 11), 7, Art.CREAM, 1, 0)
	# the 1923 photo (hidden) in dim gold frame
	var gx := 520.0
	Art.box(c, gx, 54, 70, 80, Art.GOLD)
	c.draw_rect(Rect2(gx + 5, 59, 60, 70), Color("a89870"))
	Art.box(c, gx + 24, 72, 22, 26, Color("c68a5a"))
	c.draw_rect(Rect2(gx + 28, 82, 4, 4), Art.OUTLINE)
	c.draw_rect(Rect2(gx + 38, 82, 4, 4), Art.OUTLINE)
	c.draw_rect(Rect2(gx + 36, 66, 4, 8), Art.GOLD)  # peacock feather glint
	Art.text(c, Vector2(gx + 35, 148), "1923", 9, Art.GOLD, 1, 1)
	Art.text(c, Vector2(gx + 35, 160), "(WHO IS THIS?)", 6, Art.CREAM, 1, 0)
	# big desk + nameplate + moustache
	Art.box(c, 210, 256, 220, 18, Color("4a2a14"))
	Art.box(c, 220, 274, 200, 46, Color("3a1e0e"))
	Art.box(c, 290, 244, 60, 12, Art.GOLD)
	Art.text(c, Vector2(320, 253), "PRINCIPAL", 7, Art.OUTLINE, 1, 0)
	Art.box(c, 230, 236, 20, 20, Color("e0d0a0"))
	InkD.dot(c, Vector2(420, 242), 5 + sin(t * 4.0), Color(1, 0.6, 0.2, 0.9))  # detention flame
	InkD.dot(c, Vector2(420, 238), 3, Color(1, 0.9, 0.4, 0.9))


static func sports_room(c: CanvasItem, t: float) -> void:
	_room(c, Color("8a9a60"), Color("5a6a3a"), Color("7a6a4a"))
	_fan(c, 320, 20, t, 6.0)
	_banner(c, 230, 50, 180, "WINNERS DON'T QUIT", Color("2a5a9a"), t)
	# trophies shelf
	Art.box(c, 20, 140, 150, 8, Art.DESK)
	for i in 5:
		Art.box(c, 30 + i * 28, 118, 12, 22, Art.GOLD)
		c.draw_rect(Rect2(33 + i * 28, 112, 6, 6), Art.GOLD)
	# racks: hockey sticks, javelins, cricket bats
	for i in 5:
		var x: float = 400.0 + i * 26.0
		c.draw_line(Vector2(x, 220), Vector2(x + 10, 120), Art.OUTLINE, 5.0)
		c.draw_line(Vector2(x, 220), Vector2(x + 10, 120), [Color("c0a060"), Color("8a5a2a")][i % 2], 3.0)
	c.draw_line(Vector2(60, 300), Vector2(200, 226), Art.OUTLINE, 4.0)  # javelin
	c.draw_line(Vector2(60, 300), Vector2(200, 226), Color("c8c8c8"), 2.0)
	# balls
	for i in 6:
		var bx: float = 40.0 + i * 24.0
		InkD.dot(c, Vector2(bx, 312), 8, Art.OUTLINE)
		InkD.dot(c, Vector2(bx, 312), 6.5, [Art.RED, Color.WHITE, Art.GOLD][i % 3])
	# mat & hurdle
	Art.box(c, 270, 304, 100, 16, Color("3a5aa0"))
	Art.box(c, 560, 280, 40, 6, Color.WHITE)
	c.draw_rect(Rect2(564, 286, 4, 34), Art.OUTLINE)
	c.draw_rect(Rect2(592, 286, 4, 34), Art.OUTLINE)


static func gate(c: CanvasItem, t: float) -> void:
	for y in range(0, 232, 8):
		c.draw_rect(Rect2(-20, y, 680, 8), Color("f0c070").lerp(Color("88c8e8"), 1.0 - y / 232.0))
	InkD.dot(c, Vector2(90, 70), 22, Color(1, 0.95, 0.7))
	# wall + big gate pillars
	Art.box(c, -10, 190, 660, 100, Color("d9a53a"))
	c.draw_rect(Rect2(-10, 186, 660, 8), Art.CREAM)
	_pillar(c, 200, 40)
	_pillar(c, 400, 40)
	c.draw_rect(Rect2(200, 70, 240, 34), Art.MUSTARD)
	c.draw_rect(Rect2(200, 70, 240, 34), Art.OUTLINE, false, 2.0)
	Art.text(c, Vector2(320, 92), "SHRI VIDYA HIGH SCHOOL", 12, Art.CREAM, 1, 1)
	# iron gate bars
	for x in range(244, 400, 10):
		c.draw_line(Vector2(x, 120), Vector2(x, 320), Art.OUTLINE, 3.0)
	c.draw_rect(Rect2(244, 120, 156, 4), Art.OUTLINE)
	# shoe rack (Ashwatthama's)
	Art.box(c, 20, 240, 100, 8, Art.DESK)
	Art.box(c, 20, 280, 100, 8, Art.DESK)
	Art.box(c, 30, 226, 22, 14, Color("3a3a3a"))
	Art.box(c, 60, 226, 22, 14, Color("6a4a2a"))
	Art.box(c, 74, 258, 38, 22, Color("c8a870"))  # enormous sandals
	Art.text(c, Vector2(70, 220), "SHOE RACK (DO NOT TOUCH)", 6, Art.CREAM, 1, 1)
	# bell + sleepy guard
	Art.box(c, 520, 250, 70, 70, Color("8a5a2a"))
	Art.text(c, Vector2(555, 240), "SECURITY", 8, Art.CREAM, 1, 1)
	InkD.dot(c, Vector2(480, 150 + sin(t * 8.0) * 2.0), 8, Art.GOLD)
	c.draw_line(Vector2(480, 120), Vector2(480, 144), Art.OUTLINE, 2.0)
	c.draw_rect(Rect2(-20, 290, 680, 30), Color("9a8a70"))
	c.draw_rect(Rect2(-20, 320, 680, 60), Color("a0805a"))
	for x in range(0, 640, 32):
		c.draw_line(Vector2(x, 322), Vector2(x - 12, 360), Color(0, 0, 0, 0.15), 1.0)
