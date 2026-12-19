extends "res://scripts/fight/hazards/obj_base.gd"
## TERRACE: burst the rooftop water tank; a wave sweeps the floor toward the enemy.

var leak := 0.0


func _init() -> void:
	super()
	hz_name = "WATER TANK"
	pos_x = 580.0
	obj_name = "TANK BURST"
	hint = "BURST TANK"


func use(arena, f) -> void:
	var dir := -1 if pos_x > 320.0 else 1
	leak = 6.0
	lob(f, Vector2(330.0 * dir, 0.0), {"size": Vector2(54, 48), "dmg": 80.0, "kb": Vector2(260, -260), "life": 2.2, "tier": 3,
		"knockdown": true, "hitstun": 0.5, "unblockable": true, "hits_left": 3, "multi_gap": 0.5},
		func(q): _wave(q, dir), Vector2(pos_x + dir * 20.0, fy - 24.0))
	arena.shake_screen(8.0)
	arena.fx.word(Vector2(pos_x, fy - 90.0), "SPLOOOSH!", Color("7ad0ff"), 38.0, {"life": 0.9})
	arena.fx.ring(Vector2(pos_x, fy - 30.0), Color("7ad0ff"))
	Sfx.play("blast", -4.0, 0.6)


func _update(_arena_, d: float) -> void:
	leak = maxf(0.0, leak - d)


func _wave(p, dir: int) -> void:
	var wob := sin(p.t * 20.0) * 3.0
	var pts := PackedVector2Array()
	for i in 12:
		var s := i / 11.0
		pts.append(Vector2(dir * (-26.0 + 52.0 * s), -20.0 - 34.0 * sin(PI * pow(s, 0.7)) * (0.9 + 0.1 * sin(p.t * 14.0 + s * 6.0)) + wob * s))
	pts.append(Vector2(dir * 26.0, 24.0))
	pts.append(Vector2(dir * -26.0, 24.0))
	Ink.poly(p, pts, Color("5ab8f0"), 2.0)
	Ink.poly(p, [Vector2(dir * -18.0, 8.0), Vector2(dir * 18.0, 8.0), Vector2(dir * 22.0, 22.0), Vector2(dir * -22.0, 22.0)], Color("8ad8ff"), 0.0)
	for i in 4:
		Ink.dot(p, Vector2(dir * (-14.0 + i * 10.0), -26.0 - 8.0 * sin(p.t * 9.0 + i)), 2.6, Color(1, 1, 1, 0.85))


func _tank() -> void:
	# legs, tank, band, valve
	for s in [-1.0, 1.0]:
		Ink.poly(self, [Vector2(pos_x + s * 16 - 2, fy - 20), Vector2(pos_x + s * 16 + 2, fy - 20), Vector2(pos_x + s * 18 + 2, fy - 1), Vector2(pos_x + s * 18 - 2, fy - 1)], Color("6a6a7c"), 1.0)
	Ink.blob(self, Vector2(pos_x, fy - 36), 24.0, 18.0, Color("3a8ad0"), 2.0, 5, 0.02)
	draw_arc(Vector2(pos_x, fy - 36), 21.0, 0.4, 1.4, 8, Color(1, 1, 1, 0.55), 2.0, true)
	Ink.poly(self, [Vector2(pos_x - 24, fy - 38), Vector2(pos_x + 24, fy - 38), Vector2(pos_x + 24, fy - 32), Vector2(pos_x - 24, fy - 32)], Color("2a5a98"), 1.0)
	Ink.blob(self, Vector2(pos_x, fy - 56), 5.0, 3.0, Color("6a6a7c"), 1.2, 2, 0.0)
	Ink.dot(self, Vector2(pos_x - 24, fy - 26), 3.5, Color("e0302a"))


func live() -> bool:
	return leak > 0.0


func draw_obj() -> void:
	_tank()


func draw_used() -> void:
	_tank()
	if leak > 0.0:
		for i in 6:
			var ph := fmod(t * 1.6 + i * 0.17, 1.0)
			Ink.dot(self, Vector2(pos_x - 26 - ph * 20.0, fy - 26 + ph * ph * 24.0), 2.2 * (1.0 - ph * 0.4), Color(0.5, 0.82, 1.0, 0.9 * (1.0 - ph)))
