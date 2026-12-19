extends Node2D
const Sprites = preload("res://scripts/art/sprites.gd")
## World-space comic FX layer. Arena adds ONE instance (above the fighters; z_index defaults to 50) and calls the API below.
## Everything animates ON TWOS (12 fps): visual state is derived from the age quantised to 1/12 s. Polygons only (Ink.*).
## Hard cap of 200 live items (oldest dropped). All positions are in this node's local space (= world space if added to `world`).
##
## API (all return nothing):
##   hit(pos, tier, col, opts := {})   tier 0 block (blue shield arcs + TAK!) | 1 small starburst | 2 jagged burst + debris
##                                     + word 50% | 3 huge burst + ring + debris + krackle + word.
##                                     opts: "counter": bool (extra ring + COUNTER! tag), "word": String (force a word),
##                                     "dir": -1/1 (direction of the blow; debris/word go that way)
##   word(pos, text := "", col, size := 28, opts := {})   pop-scale sound word. "" = random from the bible list (incl. Devanagari).
##                                     opts: "kind" ("display"|"hindi"), "rot", "skew", "life", "dir"
##   text_tag(pos, text, col)          small floating tag: COUNTER! PUNISH! TECH! GUARD BREAK! FIRST STRIKE!
##   dust(pos, n := 6, dir := 0)       inked puffs; dir = direction of travel (puffs trail behind), 0 = both sides
##   ring(pos, col)   shockwave(pos)   expanding ring / flat ground shockwave ellipse
##   crack(pos, col)                   screen-wide radial cracks (FULL MARKS / big supers)
##   speed_burst(pos, col)             radial speed lines flash
##   smear(from, to, col, width := 14) crescent swing arc (accent edge, white core)
##   trail(points, col, width := 8)    tapered ribbon; points oldest -> newest
##   ghost(draw_callable, life := 0.25, col := Color(.5,.8,1)) afterimage hook; draw_callable(canvas, col_with_alpha, k)
##                                     must draw a flat silhouette (e.g. rig.draw_silhouette(canvas, origin, facing, scale, col))
##   afterimage(src, pos, col, life, flip) src = Callable (-> ghost) or Texture2D (tinted, centred on pos)
##   krackle(pos, r, col)   bolt(a, b, col)
##   stamp(pos_or_node, text, col, size := 22)   report-card stamp slam; emits `shake` when it lands (+ dust)
##   impact_frame(focus_pos, col := WHITE, frames := 3)   flat-colour silhouette frames: asks Post.impact() (needs the Post
##                                     autoload), draws a white backdrop at z `backdrop_z` (set it to a z BELOW the fighters
##                                     and ABOVE the stage so only fighters are dark) + radial speed lines on top.
##   clear()
## Signals: shake(amount), flash(amount, col) -> arena maps them to shake_screen / screen_flash.
## Timing: `speed` multiplies the internal clock (feed arena slowmo; 0 = paused). Hitstop: set speed = 0 or call advance(d) yourself.
## Review helpers: `preview_age` (seconds) pre-ages everything spawned afterwards; advance(secs) steps the clock.

const Ink = preload("res://scripts/art/ink.gd")
const MAX_ITEMS := 200
const IMPACT_STEP := 0.05
const WORDS := ["DHISHOOM!", "THAPPAD!", "DHADAAM!", "PATAAK!", "KHATAK!", "BHADAAM!", "SATAAK!"]
const WORDS_HI := ["ढिशूम!", "धड़ाम!"]
## themed sound-word sets: hit opts "word_set" (arena passes move.word_set / attacker.word_set); opts "word" always wins.
const WORD_SETS := {
	"myth": ["DHARMA!", "ॐ", "PRALAY!", "VAJRA!"], "fire": ["DHADAAM!", "BHOOM!"], "chalk": ["SCREEECH!", "KHARR!"],
	"food": ["CHOMP!", "GAPP!"], "slap": ["THAPPAD!", "PATAAK!", "SATAAK!"],
}
const GOLD := Color("ffd24a")
const POP := [0.35, 1.3, 1.1, 1.0]

signal shake(amount: float)
signal flash(amount: float, col: Color)

var speed := 1.0
var clock := 0.0
var preview_age := 0.0
var review := false
var backdrop_z := -1
var _items: Array = []
var _last_f := -1
var _dirty := false
var _bd: Node2D


func _ready() -> void:
	z_index = 50
	_bd = Node2D.new()
	_bd.z_as_relative = false
	_bd.z_index = backdrop_z
	_bd.draw.connect(_draw_backdrop)
	add_child(_bd)


# ------------------------------------------------------------------ public API
func hit(pos: Vector2, tier: int, col: Color, opts := {}) -> void:
	if not opts.has("word") and WORD_SETS.has(opts.get("word_set", "")) and tier >= 2:
		opts = opts.duplicate()
		var ws: Array = WORD_SETS[opts["word_set"]]
		opts["word"] = ws[randi() % ws.size()]
	var dir: int = int(opts.get("dir", 1))
	if dir == 0:
		dir = 1
	var sd := randi() % 1000
	var wcol := Color.from_hsv(col.h, clampf(col.s + 0.35, 0.45, 1.0), 1.0)
	match clampi(tier, 0, 3):
		0:
			_add({"ty": "shield", "p": pos, "dir": dir, "life": 0.3, "col": Color("5ad2ff"), "s": sd})
			word(pos + Vector2(dir * 12, -24), opts.get("word", "TAK!"), Color("8fe3ff"), 18, {"dir": dir, "life": 0.5})
		1:
			_add({"ty": "burst", "p": pos, "r": 12.0, "n": 6, "life": 0.25, "col": col, "s": sd, "jit": 0.15})
			_debris(pos, dir, 2, col, 0.6)
		2:
			_add({"ty": "burst", "p": pos, "r": 22.0, "n": 8, "life": 0.34, "col": col, "s": sd, "jit": 0.3})
			_debris(pos, dir, 4, col, 0.8)
			if opts.has("word") or randf() < 0.3:
				word(pos + Vector2(dir * 14, -26), opts.get("word", ""), wcol, 17, {"dir": dir})
		_:
			_add({"ty": "burst", "p": pos, "r": 34.0, "n": 10, "life": 0.5, "col": col, "s": sd, "jit": 0.38})
			_add({"ty": "ring", "p": pos, "col": col, "life": 0.3, "r1": 46.0})
			_debris(pos, dir, 7, col, 1.1)
			word(pos + Vector2(dir * 18, -34), opts.get("word", ""), wcol, 23, {"dir": dir, "life": 0.7})
	if opts.get("counter", false):
		_add({"ty": "ring", "p": pos, "col": Color("ff7a1a"), "life": 0.3, "r1": 32.0})
		text_tag(pos + Vector2(-dir * 8, -50), "COUNTER!", Color("ff7a1a"))


func word(pos: Vector2, text := "", col := GOLD, size := 28.0, opts := {}) -> void:
	var kind: String = opts.get("kind", "display")
	if text == "":
		if randf() < 0.3:
			text = WORDS_HI[randi() % WORDS_HI.size()]
		else:
			text = WORDS[randi() % WORDS.size()]
	for ch in text:
		if ch.unicode_at(0) > 0x0900:
			kind = "hindi"
			break
	var dir: int = int(opts.get("dir", 1))
	pos.x = clampf(pos.x, 40.0 + text.length() * size * 0.25, 600.0 - text.length() * size * 0.25)
	_add({"ty": "word", "p": pos, "text": text, "col": col, "size": size, "kind": kind, "life": opts.get("life", 0.7),
		"rot": opts.get("rot", randf_range(-0.14, 0.14) * (1 if dir >= 0 else -1) - 0.04),
		"skew": opts.get("skew", 0.22), "s": randi() % 1000})


func text_tag(pos: Vector2, text: String, col := Color.WHITE) -> void:
	pos.x = clampf(pos.x, 50.0 + text.length() * 3.5, 590.0 - text.length() * 3.5)  # keep inside the arena walls
	_add({"ty": "tag", "p": pos, "text": text, "col": col, "life": 0.95})


func dust(pos: Vector2, n := 6, dir := 0) -> void:
	for i in n:
		var side := float(dir) if dir != 0 else (1.0 if i % 2 == 0 else -1.0)
		var v := Vector2(-side * randf_range(18.0, 70.0), randf_range(-26.0, -4.0))
		if dir != 0:
			v.x = -side * randf_range(8.0, 50.0)
		_add({"ty": "puff", "p": pos + Vector2(randf_range(-14, 14) + (-dir * randf_range(0.0, 22.0)), randf_range(-3, 1)), "v": v, "r": randf_range(6.0, 12.0),
			"life": randf_range(0.42, 0.7)})


func ring(pos: Vector2, col := Color.WHITE) -> void:
	_add({"ty": "ring", "p": pos, "col": col, "life": 0.3, "r1": 32.0})


func shockwave(pos: Vector2) -> void:
	_add({"ty": "shock", "p": pos, "life": 0.4})


func crack(pos: Vector2, col := GOLD) -> void:
	_add({"ty": "crack", "p": pos, "col": col, "life": 1.3, "s": randi() % 1000})


func speed_burst(pos: Vector2, col := Color.WHITE) -> void:
	_add({"ty": "sblines", "p": pos, "col": col, "life": 0.3, "s": randi() % 1000})


func smear(from: Vector2, to: Vector2, col := Color.WHITE, width := 14.0) -> void:
	_add({"ty": "smear", "a": from, "b": to, "col": col, "w": width, "life": 0.33})


func trail(points, col := Color.WHITE, width := 8.0) -> void:
	_add({"ty": "trail", "pts": Ink._as_pts(points), "col": col, "w": width, "life": 0.33})


func ghost(draw_callable: Callable, life := 0.25, col := Color(0.5, 0.8, 1.0)) -> void:
	_add({"ty": "ghost", "fn": draw_callable, "col": col, "life": life})


func afterimage(src, pos := Vector2.ZERO, col := Color(0.5, 0.8, 1.0), life := 0.25, flip := false) -> void:
	if src is Callable:
		ghost(src, life, col)
	elif src is Texture2D:
		_add({"ty": "tex", "tex": src, "p": pos, "col": col, "life": life, "flip": flip})


func krackle(pos: Vector2, r := 30.0, col := GOLD) -> void:
	_add({"ty": "krackle", "p": pos, "r": r, "col": col, "life": 0.42, "s": randi() % 1000})


func bolt(a: Vector2, b: Vector2, col := Color("5ad2ff")) -> void:
	_add({"ty": "bolt", "a": a, "b": b, "col": col, "life": 0.3, "s": randi() % 1000})


func stamp(target, text := "ABSENT", col := Color("e0302a"), size := 22) -> void:
	_add({"ty": "stamp", "target": target, "text": text, "col": col, "size": size, "life": 1.8, "fired": false})


func impact_frame(focus: Vector2, col := Color.WHITE, frames := 3) -> void:
	_add({"ty": "impact", "p": focus, "life": frames * IMPACT_STEP * 1.0, "s": randi() % 1000, "frames": frames})
	var post := get_node_or_null("/root/Post")
	if post:
		if not review:   # review mode: the demo drives Post.hold() itself
			post.impact(frames, col)
			post.aberrate(4.0, 0.2)


func clear() -> void:
	_items.clear()
	_dirty = true


func advance(secs: float) -> void:
	clock += secs
	_expire()
	_dirty = true


func count() -> int:
	return _items.size()


# ------------------------------------------------------------------ internals
## True while a floating word / tag sits inside `r` (world space): prompts hide under it.
func occupied(r: Rect2) -> bool:
	for e in _items:
		if (e["ty"] == "word" or e["ty"] == "tag") and clock - e["t0"] < e["life"] and r.grow(14.0).has_point(e["p"]):
			return true
	return false


func _live(e: Dictionary) -> bool:
	return clock - e["t0"] < e["life"]


## Floating words / tags take the next free slot upward instead of overlapping; at most 2 big words at once (oldest dropped).
func _slot(e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	for _i in 5:
		var hit := false
		for o in _items:
			if (o["ty"] == "word" or o["ty"] == "tag") and _live(o) and absf(o["p"].x - p.x) < 120.0 and absf(o["p"].y - p.y) < 32.0:
				hit = true
				break
		if not hit:
			break
		p.y -= 32.0
	e["p"] = Vector2(p.x, maxf(p.y, 40.0))
	if e["ty"] == "word":
		var words := _items.filter(func(o): return o["ty"] == "word" and _live(o))
		while words.size() >= 2:
			_items.erase(words.pop_front())


func _add(e: Dictionary) -> void:
	e["t0"] = clock - preview_age
	if e["ty"] == "word" or e["ty"] == "tag":
		_slot(e)
	_items.append(e)
	if _items.size() > MAX_ITEMS:
		_items.pop_front()
	_dirty = true


func _debris(pos: Vector2, dir: int, n: int, col: Color, power: float) -> void:
	for i in n:
		var a := (0.0 if dir > 0 else PI) + randf_range(-1.2, 1.2) + (PI if i % 3 == 0 else 0.0) * 0.0
		var sp := randf_range(80.0, 190.0) * power
		_add({"ty": "deb", "p": pos, "v": Vector2.from_angle(a) * sp, "len": randf_range(5.0, 9.0) * (0.7 + power * 0.3),
			"col": col, "life": randf_range(0.28, 0.46)})


func _expire() -> void:
	if _items.is_empty():
		return
	_items = _items.filter(func(e): return clock - e["t0"] < e["life"])


var _bd_had := false


func _process(d: float) -> void:
	clock += d * speed
	for e in _items:
		if e["ty"] == "stamp" and not e["fired"] and clock - e["t0"] >= 0.2:
			e["fired"] = true
			var p := _stamp_pos(e)
			dust(p + Vector2(0, 14), 8, 0)
			shake.emit(7.0)
			flash.emit(0.18, Color.WHITE)
	_expire()
	var f := int(clock * 12.0)
	var has_impact := false
	for e in _items:
		if e["ty"] == "impact":
			has_impact = true
			break
	if _dirty or f != _last_f or has_impact:
		_last_f = f
		_dirty = false
		queue_redraw()
		if has_impact or _bd_had:  # the backdrop only draws for an impact (and one more redraw to clear it)
			_bd.queue_redraw()
		_bd_had = has_impact


func _stamp_pos(e: Dictionary) -> Vector2:
	var t = e["target"]
	if t is Node2D and is_instance_valid(t):
		return to_local((t as Node2D).global_position) + Vector2(0, -40)
	if t is Vector2:
		return t
	return Vector2(320, 160)


func _draw_backdrop() -> void:
	for e in _items:
		if e["ty"] == "impact":
			var p: Vector2 = e["p"]
			_bd.draw_rect(Rect2(p - Vector2(4000, 4000), Vector2(8000, 8000)), Color.WHITE)
			return


func _draw() -> void:
	for e in _items:
		var age: float = clock - e["t0"]
		if age < 0.0:
			continue
		var fr := int(floorf(age * 12.0 + 0.001))
		var qa := fr / 12.0
		var k := clampf(qa / e["life"], 0.0, 1.0)
		match e["ty"]:
			"burst": _d_burst(e, fr, k)
			"shield": _d_shield(e, fr, k)
			"deb": _d_deb(e, qa, k)
			"word": _d_word(e, fr, k)
			"tag": _d_tag(e, fr, qa, k)
			"puff": Ink.puff(self, e["p"] + e["v"] * qa, e["r"], k)
			"ring": _d_ring(e, k)
			"shock": _d_shock(e, k)
			"crack": _d_crack(e, fr, k)
			"sblines": Ink.speed_lines(self, e["p"], 16.0 + 8.0 * fr, 100.0 + 20.0 * fr, 20, Color(e["col"], 1.0), e["s"] + fr * 7, 2.6)
			"smear": _d_smear(e, fr, k)
			"trail": _d_trail(e, k)
			"ghost": (e["fn"] as Callable).call(self, Color(e["col"], [0.55, 0.4, 0.28, 0.18, 0.1][mini(fr, 4)]), k)
			"tex": _d_tex(e, k)
			"krackle": Ink.krackle(self, e["p"], e["r"] * (0.5 + 0.5 * minf(1.0, k * 3.0)), maxi(3, int(26 * (1.0 - k * 0.8))), e["col"], e["s"] + fr)
			"bolt": Ink.bolt(self, e["a"], e["b"], e["col"], e["s"] + fr * 3, 4.0 * (1.0 - k * 0.5))
			"stamp": _d_stamp(e, age)
			"impact": _d_impact(e)


func _bright(c: Color) -> Color:
	return GOLD if c.get_luminance() > 0.82 else c


func _d_burst(e: Dictionary, fr: int, k: float) -> void:
	var sc: float = [0.5, 1.15, 1.0, 0.92, 0.8, 0.6, 0.4][mini(fr, 6)]
	var r: float = e["r"] * sc
	var rot: float = e["s"] * 0.01 + fr * 0.22
	var col: Color = _bright(e["col"])
	var n: int = e["n"]
	Ink.burst(self, e["p"], r * 0.4, r, n, Color(col, 0.85), 2.0, rot, e["jit"], e["s"] + fr)  # ponytail: 85% so the fighters show through
	Ink.burst(self, e["p"], r * 0.3, r * 0.6, n, Color(col.lerp(Color.WHITE, 0.62), 0.8), 0.0, rot + 0.3, e["jit"], e["s"] + fr + 5)
	if k < 0.5:
		Ink.dot(self, e["p"], r * 0.14, Color.WHITE)


func _d_shield(e: Dictionary, fr: int, k: float) -> void:
	var dir: int = e["dir"]
	var ctr := PI if dir > 0 else 0.0
	var c: Vector2 = e["p"] + Vector2(-dir * 4, 0)
	for i in 3:
		var r := (13.0 + i * 8.0) * (0.75 + 0.4 * minf(1.0, fr / 2.0)) + k * 6.0
		var half := 0.9 - i * 0.12
		var w := maxf(1.5, (5.0 - i) * (1.0 - k * 0.5))
		draw_arc(c, r, ctr - half, ctr + half, 12, Ink.INK, w + 3.0, true)
		draw_arc(c, r, ctr - half, ctr + half, 12, e["col"].lerp(Color.WHITE, 0.25 * i), w, true)
	Ink.speed_lines(self, c, 6.0, 28.0, 7, Color("bfefff"), e["s"] + fr, 1.6)


func _d_deb(e: Dictionary, qa: float, k: float) -> void:
	var v: Vector2 = e["v"]
	var p: Vector2 = e["p"] + v * qa + Vector2(0, 520.0 * qa * qa * 0.5)
	var vd := (v + Vector2(0, 520.0 * qa)).normalized()
	var l: float = e["len"] * (1.0 - k * 0.6)
	var col: Color = _bright(e["col"]).lerp(Color.WHITE, 0.3)
	draw_line(p - vd * l, p, Ink.INK, 3.6)  # plain lines (was two tapered Ink.stroke polys per shard: the hottest fx in heavy moments)
	draw_line(p - vd * l * 0.9, p, col, 2.2)


func _d_word(e: Dictionary, fr: int, k: float) -> void:
	var sc: float = POP[mini(fr, POP.size() - 1)]
	var a := 1.0
	if k > 0.65:
		a = [1.0, 0.7, 0.4][clampi(int((k - 0.65) / 0.12), 0, 2)]
	var size: float = e["size"]
	var rise := -6.0 * minf(1.0, fr / 8.0)
	var jit := Vector2(sin(fr * 5.1 + e["s"]), cos(fr * 3.7)) * 0.7
	var col: Color = e["col"]
	Ink.letter(self, e["p"] + Vector2(0, size * 0.32 + rise) + jit, e["text"], size, Color(col, a), {
		"kind": e["kind"], "skew": e["skew"], "rot": e["rot"] + sin(fr * 2.3) * 0.015, "outline": maxf(2.0, size * 0.14),
		"outline_col": Color(Ink.INK, a), "shadow": Vector2(size * 0.09, size * 0.1), "shadow_col": Color(Ink.INK, a),
		"align": 1, "scale": sc * (1.0 - maxf(0.0, k - 0.8) * 0.4)})


func _d_tag(e: Dictionary, fr: int, qa: float, k: float) -> void:
	var sc: float = [0.5, 1.2, 1.0][mini(fr, 2)]
	var p: Vector2 = e["p"] + Vector2(0, -14.0 * minf(1.0, qa / 0.5))
	if k > 0.85:
		return
	var text: String = e["text"]
	var w := Ink.text_w(text, 13, "label") + 12.0
	var h := 15.0
	var xf := Transform2D(-0.05, p).scaled_local(Vector2(sc, sc))
	var pts := PackedVector2Array([Vector2(-w / 2 + 3, -h / 2), Vector2(w / 2 + 3, -h / 2), Vector2(w / 2 - 3, h / 2), Vector2(-w / 2 - 3, h / 2)])
	var tp := PackedVector2Array()
	for q in pts:
		tp.append(xf * q)
	Ink.poly(self, tp, Ink.INK, 1.6, e["col"])
	Ink.letter(self, p + Vector2(0, 5.0 * sc), text, 13, e["col"].lerp(Color.WHITE, 0.2), {"kind": "label", "align": 1, "rot": -0.05, "scale": sc})


func _d_ring(e: Dictionary, k: float) -> void:
	var r: float = lerpf(6.0, e["r1"], 1.0 - pow(1.0 - k, 2.0))
	Ink.ring(self, e["p"], r, maxf(1.0, 4.0 * (1.0 - k)), _bright(e["col"]), 1.0)


func _d_shock(e: Dictionary, k: float) -> void:
	var r: float = lerpf(8.0, 130.0, 1.0 - pow(1.0 - k, 2.0))
	var pts := Ink._ellipse_pts(e["p"], r, r * 0.26, 28)
	pts.append(pts[0])
	var w := maxf(1.2, 6.0 * (1.0 - k))
	draw_polyline(pts, Ink.INK, w + 3.0, true)
	draw_polyline(pts, Ink.PAPER, w, true)


func _d_crack(e: Dictionary, fr: int, k: float) -> void:
	var grow := minf(1.0, (fr + 1) / 3.0)
	var fade := 1.0 - smoothstep(0.65, 1.0, k)
	var n := 13
	var p: Vector2 = e["p"]
	for i in n:
		var a := TAU * i / n + (Ink._r(e["s"], i) - 0.5) * 0.4
		var total := lerpf(70.0, 330.0, Ink._r(e["s"], i + 30.0)) * grow
		var pts := PackedVector2Array([p])
		var cur := p
		var steps := 6
		for j in steps:
			var ang := a + (Ink._r(e["s"], i * 9.0 + j) - 0.5) * 0.7
			cur += Vector2.from_angle(ang) * total / steps
			pts.append(cur)
		Ink.stroke(self, pts, 7.0 * fade, 1.2, Ink.INK)
		Ink.stroke(self, pts, 3.4 * fade, 0.5, _bright(e["col"]))
		if i % 3 == 0 and pts.size() > 3:
			var b := pts[2]
			var bp := PackedVector2Array([b, b + Vector2.from_angle(a + 0.9) * total * 0.22, b + Vector2.from_angle(a + 0.6) * total * 0.4])
			Ink.stroke(self, bp, 3.0 * fade, 0.4, Ink.INK)
	Ink.burst(self, p, 10.0 * grow, 24.0 * grow, 10, Color.WHITE, 2.0, 0.0, 0.3, e["s"])


func _smear_pts(a: Vector2, b: Vector2, w: float, t0: float, t1: float) -> PackedVector2Array:
	var d := b - a
	var nrm := d.orthogonal().normalized()
	var ctrl := (a + b) * 0.5 + nrm * d.length() * 0.45
	var steps := 12
	var out := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in steps + 1:
		var t := lerpf(t0, t1, float(i) / steps)
		var pt := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)
		var tan_v := (ctrl - a).lerp(b - ctrl, t).normalized()
		var nn := tan_v.orthogonal()
		if nn.dot(nrm) > 0.0:
			nn = -nn
		out.append(pt)
		inner.append(pt + nn * w * sin(PI * lerpf(t0, t1, float(i) / steps)) * 1.0 * (0.4 + 0.6 * float(i) / steps))
	inner.reverse()
	out.append_array(inner)
	return out


func _d_smear(e: Dictionary, fr: int, k: float) -> void:
	var t0 := 0.0
	var t1 := 1.0
	match fr:
		0: t1 = 0.5
		1: t1 = 1.0
		2: t0 = 0.3
		_:
			t0 = 0.6
	var w: float = e["w"] * (1.0 - maxf(0.0, k - 0.6) * 1.2)
	var pts := _smear_pts(e["a"], e["b"], w, t0, t1)
	Ink.poly(self, pts, _bright(e["col"]), 1.0)
	Ink.poly(self, _smear_pts(e["a"], e["b"], w * 0.4, t0, t1), Color.WHITE, 0.0)


func _d_trail(e: Dictionary, k: float) -> void:
	var pts: PackedVector2Array = e["pts"]
	if pts.size() < 2:
		return
	var w: float = e["w"] * (1.0 - k * 0.8)
	Ink.stroke(self, pts, 0.5, w + 3.0, Ink.INK)
	Ink.stroke(self, pts, 0.3, w, _bright(e["col"]))
	Ink.stroke(self, pts, 0.2, w * 0.4, Color.WHITE)


func _d_tex(e: Dictionary, k: float) -> void:
	var t: Texture2D = e["tex"]
	var s := t.get_size()
	var a: float = [0.55, 0.4, 0.28, 0.18][clampi(int(k * 4.0), 0, 3)]
	var r := Rect2(e["p"] - Vector2(s.x * 0.5, s.y), s)
	if e["flip"]:
		r = Rect2(Vector2(r.end.x, r.position.y), Vector2(-s.x, s.y))
	draw_texture_rect(t, r, false, Color(e["col"], a))


func _d_stamp(e: Dictionary, age: float) -> void:
	var p := _stamp_pos(e)
	var kk := clampf(age / 0.8, 0.0, 1.0)
	kk = floorf(kk * 12.0) / 12.0
	Ink.stamp(self, p, e["text"], kk, e["col"], e["size"])


func _d_impact(e: Dictionary) -> void:
	var age: float = clock - e["t0"]
	var f := int(age / IMPACT_STEP)
	var fp: Vector2 = e["p"]
	Ink.speed_lines(self, fp, 22.0, 640.0, 46, Ink.INK, e["s"] + f * 11, 5.0)
	Ink.speed_lines(self, fp, 60.0, 520.0, 28, Ink.INK, e["s"] + f * 5 + 99, 3.0)

