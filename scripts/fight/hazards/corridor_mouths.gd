extends "res://scripts/fight/hazards/hz_base.gd"
## Mouths open in the corridor walls and BITE inwards. Low bites: jump. High bites: stay low.

var needs_full_view := true  ## arena caps camera zoom so edge hazards stay visible
var mouths: Array = []
var next := 2.5
var interval := 3.2
const WARN := 0.9
const BITE := 0.3
const REACH := 150.0


func _init() -> void:
	hz_name = "CORRIDOR BITE"
	z_index = 5


func tick(arena, d: float) -> void:
	next -= d
	if next <= 0.0:
		next = interval * randf_range(0.8, 1.2)
		mouths.append({"side": 1 if randf() < 0.5 else -1, "high": randf() < 0.5, "t": 0.0, "hit": false})
	for m in mouths:
		m["t"] += d
		var tt: float = m["t"]
		if tt >= WARN and tt < WARN + BITE:
			var r := _rect(m)
			if not m["hit"]:
				m["hit"] = true
				arena.shake_screen(7.0)
				Sfx.play("hit3", -3.0)
			for f in targets(arena):
				if r.intersects(f.hurtbox()):
					strike(arena, f, 75.0, 12.0 if m["side"] > 0 else 628.0, Vector2(300 * m["side"], -200), 1.0, 3, 0.5)
	mouths = mouths.filter(func(m): return m["t"] < WARN + BITE + 0.35)


func _rect(m: Dictionary) -> Rect2:
	var y := 188.0 if m["high"] else 262.0
	var h := 58.0
	return Rect2(12.0, y, REACH, h) if m["side"] > 0 else Rect2(628.0 - REACH, y, REACH, h)


func _draw() -> void:
	for m in mouths:
		var tt: float = m["t"]
		var r := _rect(m)
		var s: int = m["side"]
		var wx: float = 12.0 if s > 0 else 628.0
		var open := 1.0
		var reach := 0.0
		if tt < WARN:
			open = minf(1.0, tt / 0.4)
			reach = 24.0 * open
			var a := 0.15 + 0.25 * absf(sin(tt * 14.0))
			var zone := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y + 8.0), r.end, Vector2(r.position.x, r.end.y - 8.0)])
			Ink.poly(self, zone, Color(1, 0.2, 0.2, a * 0.5), 0.0)
			Ink.stroke(self, PackedVector2Array([zone[0], zone[2]]), 2.0, 2.0, Color(1, 0.3, 0.3, a))
			Ink.letter(self, Vector2(r.get_center().x, r.position.y - 4), "HIGH!" if m["high"] else "JUMP!", 11.0, Color(1, 0.4, 0.3, 0.7 + a), {"align": 1, "outline": 2.0})
		elif tt < WARN + BITE:
			var k := (tt - WARN) / BITE
			reach = lerpf(24.0, REACH, minf(1.0, k * 2.5))
			open = 1.0 - k
		else:
			var k := (tt - WARN - BITE) / 0.35
			reach = lerpf(REACH, 0.0, k)
			open = 0.0
		var gap := r.size.y * 0.5 * open
		var cy := r.get_center().y
		var x0 := wx
		var x1 := wx + s * reach
		# cavern + tongue behind the jaws
		Ink.blob(self, Vector2((x0 + x1) * 0.5, cy), maxf(4.0, absf(x1 - x0) * 0.5), maxf(3.0, gap * 0.5 + 4.0), Color("2a0810"), 2.0, 3)
		Ink.blob(self, Vector2(x0 + s * reach * 0.4, cy + 4.0), maxf(3.0, reach * 0.3), maxf(2.0, gap * 0.3), Color("c0405a"), 1.0, 8)
		for jaw in [-1, 1]:
			var y_in: float = cy + jaw * gap * 0.5
			var y_out: float = cy + jaw * r.size.y * 0.5
			var pts := PackedVector2Array([Vector2(x0, y_out), Vector2(x1, y_in + jaw * 8.0), Vector2(x1, y_in), Vector2(x0, y_in * 0.5 + cy * 0.5)])
			Ink.poly(self, pts, Color("8a1c28"), 2.0)
			Ink.halftone(self, pts, Color(0.2, 0, 0.05, 0.6), 4.0, 0.3)
			var n := 5
			for i in n:
				var tx := lerpf(x0 + s * 6.0, x1, float(i) / n)
				Ink.poly(self, PackedVector2Array([Vector2(tx, y_in), Vector2(tx + s * 9.0, y_in), Vector2(tx + s * 4.0, y_in - jaw * 12.0)]), Color("f4f0e0"), 1.0)
		# a pair of angry eyes above the maw (it is a face in the wall)
		if open > 0.2 or tt >= WARN:
			for e in [-1, 1]:
				Ink.blob(self, Vector2(x0 + s * 10.0, cy - r.size.y * 0.5 - 8.0 + (e + 1) * 5.0), 6.0, 4.0, Color("fff0c0"), 1.5, 2 + e)
