extends Node2D
## CHIT PICK (docs/FUN_PASS.md A). Three folded slips on a desk flip open one after the other; left/right + J (or mouse) takes one.
## params: {"offer": [chit ids]?}. Adds the slip to Game.state.chits, then Game.step_done() (or params.on_done).
## Dev: --chitdemo takes the middle slip by itself (screenshots); --ownchits=... see chits.gd. Unattended (--ai / --autopilot) picks the first.
const Ink = preload("res://scripts/art/ink.gd")
const Art = preload("res://scripts/art/art.gd")
const Comic = preload("res://scripts/ui/comic.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const Chits = preload("res://scripts/fight/chits.gd")

const XS := [118.0, 320.0, 522.0]
const OPEN_AT := 0.55  ## first flip starts (s)
const OPEN_GAP := 0.6
const FLIP := 0.35
const GRACE := 0.5  ## keys ignored this long, and until confirm has been released once (the press that closed the result card)

var params := {}
var offer: Array = []
var t := 0.0
var sel := 0
var armed := false
var taken := -1
var taken_t := 0.0
var done := false
var _mouse := Vector2(-1, -1)


func can_pause() -> bool:
	return false


func _ready() -> void:
	offer = Array(params.get("offer", []))
	if offer.is_empty():
		offer = Chits.offer(Array(Game.state.get("party", [])))
	Game.event.emit("music", {"id": "menu"})
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _k(i: int) -> float:  ## flip progress of slip i, 0 folded .. 1 open
	return clampf((t - OPEN_AT - i * OPEN_GAP) / FLIP, 0.0, 1.0)


func _is_open(i: int) -> bool:
	return i < offer.size() and _k(i) >= 1.0


func _process(d: float) -> void:
	t += d
	if not armed and t > GRACE and not Input.is_action_pressed("confirm"):
		armed = true
	for i in offer.size():  # a slip flips: whoosh
		var before := clampf((t - d - OPEN_AT - i * OPEN_GAP) / FLIP, 0.0, 1.0)
		if before <= 0.0 and _k(i) > 0.0:
			Sfx.play("whoosh", -8.0, 1.3)
	var unattended: bool = Game.cli.has("autopilot") or Game.cli.has("ai")
	if taken < 0:
		if unattended and t > 1.6 and _is_open(0):
			_take(0)
		elif Game.cli.has("chitdemo") and t > 3.2 and _is_open(mini(1, offer.size() - 1)):
			_take(mini(1, offer.size() - 1))
		var mp := get_global_mouse_position()
		if mp != _mouse:
			_mouse = mp
			for i in offer.size():
				if _is_open(i) and absf(mp.x - XS[i]) < 78.0 and mp.y > 100.0 and mp.y < 330.0 and sel != i:
					sel = i
					Sfx.play("select", -8.0)
	elif t - taken_t > 1.4 and not done:
		_finish()
	queue_redraw()


func _input(e: InputEvent) -> void:
	if not armed or done:
		return
	if taken >= 0:
		if t - taken_t > 0.6 and (e.is_action_pressed("confirm") and not e.is_echo()):
			_finish()
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var mp := get_global_mouse_position()
		for i in offer.size():
			if absf(mp.x - XS[i]) < 78.0 and mp.y > 100.0 and mp.y < 330.0:
				sel = i
				_take(i)
		return
	if e.is_echo():
		return
	if e.is_action_pressed("left"):
		_move(-1)
	elif e.is_action_pressed("right"):
		_move(1)
	elif e.is_action_pressed("confirm"):
		_take(sel)


func _move(dir: int) -> void:
	var n := sel + dir
	if n >= 0 and n < offer.size() and _is_open(n):
		sel = n
		Sfx.play("select", -8.0)


func _take(i: int) -> void:
	if taken >= 0 or not _is_open(i):
		return
	taken = i
	taken_t = t
	var id: String = offer[i]
	var have: Array = Game.state.get("chits", [])
	if not have.has(id):
		have.append(id)
	Game.state["chits"] = have
	Sfx.play("confirm")
	get_tree().create_timer(0.25, true, false, true).timeout.connect(func(): Sfx.play("stamp"))


func _finish() -> void:
	if done:
		return
	done = true
	if params.has("on_done"):
		params["on_done"].call()
	else:
		Game.step_done()


# ================================================================ drawing
func _pts(arr: Array, c: Vector2, sx: float, rot: float, sc := 1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in arr:
		out.append(c + (Vector2(p.x * sx, p.y) * sc).rotated(rot))
	return out


func _draw() -> void:
	# desk: wood gradient, planks, vignette
	Ink.gradient_rect(self, Rect2(0, 0, 640, 360), Color("7a4c2a"), Color("3a2112"))
	for k in 6:
		var y := 60.0 + k * 58.0
		Ink.stroke(self, [Vector2(0, y), Vector2(640, y + 4.0)], 2.0, 1.0, Color("2a170b"))
	Ink.halftone_grad(self, Rect2(0, 0, 640, 360), Color(0, 0, 0, 0.5), 8.0, 0.55, 0.0, true)
	Ink.halftone_grad(self, Rect2(0, 0, 640, 360), Color(1, 0.8, 0.4, 0.18), 7.0, 0.0, 0.6, true)
	# desk clutter: pencil + eraser
	Ink.poly(self, [Vector2(430, 336), Vector2(560, 322), Vector2(562, 328), Vector2(432, 342)], Color("ffd24a"), 2.0)
	Ink.poly(self, [Vector2(560, 322), Vector2(582, 320), Vector2(584, 326), Vector2(562, 328)], Color("f09aa8"), 2.0)
	Ink.poly(self, [Vector2(60, 330), Vector2(96, 326), Vector2(98, 342), Vector2(62, 346)], Color("e8e0d0"), 2.0)
	Comic.header(self, "CHIT", "Pick one. Nobody saw.")
	for i in offer.size():
		if i != taken:
			_slip(i, 0.3 if taken >= 0 else 1.0)
	if taken >= 0:
		_slip(taken, 1.0)
	# hint bar
	if taken < 0:
		var ready: bool = armed and _is_open(sel)
		Ink.letter(self, Vector2(320, 350), "<  >  CHOOSE        J  TAKE", 14, Color("f6efdc") if ready else Color(1, 1, 1, 0.35), {"align": 1, "outline": 3, "skew": 0.12})
	else:
		Ink.letter(self, Vector2(320, 350), "ON YOUR REPORT CARD NOW.", 14, Color("ffd24a"), {"align": 1, "outline": 3, "skew": 0.12})


func _slip(i: int, alpha: float) -> void:
	var k := _k(i)
	var chosen := i == taken
	var on := i == sel and taken < 0 and k >= 1.0
	var bob := sin(t * 2.2 + i) * 1.5 if k < 1.0 else 0.0
	var grow := 1.0
	var lift := 0.0
	var cx: float = XS[i]
	var cy := 218.0 + bob
	if on:
		lift = -10.0 + sin(t * 5.0) * 1.5
	if chosen:
		var kk := clampf((t - taken_t) / 0.35, 0.0, 1.0)
		grow = 1.0 + 0.1 * sin(kk * PI * 0.5)
		lift = -14.0
	var rot: float = [-0.05, 0.03, -0.02][i] * (1.0 - k)
	var c := Vector2(cx, cy + lift)
	var edge := Color("ffd24a") if (on or chosen) else Ink.INK
	var ew := 3.5 if (on or chosen) else 2.0
	if k < 0.5:  # folded twice: a small square of notebook paper with a cross of creases, squashes sideways as it flips
		var sx := cos(k * PI)
		var q := 46.0
		Ink.poly(self, _pts([Vector2(-q + 6, -q + 8), Vector2(q + 6, -q + 7), Vector2(q + 5, q + 9), Vector2(-q + 5, q + 8)], c, sx, rot), Color(0, 0, 0, 0.35 * alpha), 0.0)
		Ink.poly(self, _pts([Vector2(-q, -q), Vector2(q, -q + 1), Vector2(q - 1, q), Vector2(-q + 1, q - 1)], c, sx, rot), Color(Color("f6efdc"), alpha), ew, edge)
		Ink.poly(self, _pts([Vector2(0, -q), Vector2(q, -q + 1), Vector2(q - 1, q), Vector2(0, q)], c, sx, rot), Color(Color("d9cdb0"), 0.7 * alpha), 0.0)
		Ink.poly(self, _pts([Vector2(-q, 0), Vector2(q, 0), Vector2(q - 1, q), Vector2(-q + 1, q - 1)], c, sx, rot), Color(Color("b8a888"), 0.45 * alpha), 0.0)
		for r in 3:  # ruled lines peeking out of the top-left quarter
			var y := -q + 12.0 + r * 11.0
			Ink.stroke(self, _pts([Vector2(-q + 4, y), Vector2(-3, y)], c, sx, rot), 1.0, 1.0, Color(0.55, 0.68, 0.9, 0.7 * alpha))
		Ink.stroke(self, _pts([Vector2(-q + 10, -q + 2), Vector2(-q + 10, -2)], c, sx, rot), 1.0, 1.0, Color(0.88, 0.2, 0.2, 0.6 * alpha))
		Ink.stroke(self, _pts([Vector2(0, -q), Vector2(0, q)], c, sx, rot), 1.6, 1.0, Color(0.35, 0.28, 0.2, alpha))
		Ink.stroke(self, _pts([Vector2(-q, 0), Vector2(q, 0)], c, sx, rot), 1.6, 1.0, Color(0.35, 0.28, 0.2, alpha))
		Ink.letter(self, c + Vector2(14, 28), "?", 22, Color(0.25, 0.3, 0.5, 0.8 * alpha), {"rot": rot, "skew": 0.1})
		return
	# open: a full slip of lined paper, widening back out
	var sx2 := sin(k * PI * 0.5) if k < 1.0 else 1.0
	sx2 = clampf((k - 0.5) * 2.0, 0.0, 1.0)
	var W := 80.0
	var H := 104.0
	var rect := [Vector2(-W, -H), Vector2(W, -H + 2), Vector2(W - 2, H), Vector2(-W + 1, H - 3)]
	Ink.poly(self, _pts([Vector2(-W + 7, -H + 8), Vector2(W + 7, -H + 10), Vector2(W + 5, H + 8), Vector2(-W + 8, H + 5)], c, sx2, rot * 0.0, grow), Color(0, 0, 0, 0.4 * alpha), 0.0)
	Ink.poly(self, _pts(rect, c, sx2, 0.0, grow), Color(Color("f6efdc"), alpha), ew, edge)
	var tex := Sprites.image("res://assets/ui/paper_tex.png")
	if tex != null and sx2 > 0.98:
		draw_texture_rect(tex, Rect2(c.x - W * grow, c.y - H * grow, W * 2.0 * grow, H * 2.0 * grow), false, Color(1, 0.96, 0.85, 0.45 * alpha))
	if k < 1.0:
		return
	var id: String = offer[i]
	var inf := Chits.info(id)
	var a := alpha
	for r in 8:  # ruled lines + red margin
		var y := c.y - 70.0 * grow + r * 17.0 * grow
		draw_line(Vector2(c.x - (W - 6.0) * grow, y + 44.0 * grow), Vector2(c.x + (W - 6.0) * grow, y + 44.0 * grow), Color(0.6, 0.72, 0.9, 0.5 * a), 1.0)
	draw_line(Vector2(c.x - 62.0 * grow, c.y - H * grow + 4.0), Vector2(c.x - 62.0 * grow, c.y + H * grow - 4.0), Color(0.88, 0.2, 0.2, 0.55 * a), 1.2)
	var nm: String = str(inf.get("name", id))
	var fs := minf(19.0, 138.0 / maxf(1.0, Ink.text_w(nm, 19.0)) * 19.0) * grow
	Ink.letter(self, c + Vector2(0, -78) * grow, nm, fs, Color(Color("c8102a"), a), {"align": 1, "skew": 0.12, "outline": 1.5, "outline_col": Color(Ink.INK, a)})
	Ink.stamp(self, c + Vector2(0, -50) * grow, str(inf.get("tag", "")), 1.0, Color(0.15, 0.3, 0.7, a), 11)
	var h := Art.paragraph(self, c + Vector2(-62, -12) * grow, str(inf.get("fx", "")), 124.0 * grow, 11, Color(Ink.INK, a), 14.0)
	Art.paragraph(self, c + Vector2(-62, -12.0 + h + 16.0) * grow, "\"" + str(inf.get("text", "")).trim_prefix("\"").trim_suffix("\"") + "\"", 124.0 * grow, 8, Color(0.2, 0.3, 0.6, a), 10.0)
	var party: Array = Game.state.get("party", [])
	if Chits.suits(id, party):
		var who: Array = []
		for p in party:
			if Array(inf.get("kits", [])).has(p):
				who.append(str(Game.NAMES.get(p, p)))
		Ink.letter(self, c + Vector2(0, 94) * grow, "FITS " + " + ".join(who), 10, Color(0.1, 0.5, 0.2, a), {"align": 1, "skew": 0.1})
	elif Array(inf.get("kits", [])).is_empty():
		Ink.letter(self, c + Vector2(0, 94) * grow, "SUITS EVERYONE", 10, Color(0.4, 0.35, 0.5, a), {"align": 1, "skew": 0.1})
	if on:
		Ink.poly(self, [c + Vector2(-9, -H - 20), c + Vector2(9, -H - 20), c + Vector2(0, -H - 8)], Comic.RED, 1.5)
	if chosen:
		Ink.stamp(self, c + Vector2(0, 40), "KEPT", clampf((t - taken_t - 0.2) / 0.3, 0.0, 1.0), Color("e0302a"), 26)
