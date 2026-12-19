extends "res://scripts/fight/hazards/obj_base.gd"
## CHEM LAB: tip an acid flask onto the enemy. Splash + a bubbling puddle that burns them for ~5 s.

var puddles: Array = []


func _init() -> void:
	super()
	hz_name = "ACID FLASK"
	pos_x = 566.0
	obj_name = "ACID FLASK"
	hint = "TIP FLASK"


func use(arena, f) -> void:
	var foes := foes_of(f)
	var x: float = foes[0].position.x if not foes.is_empty() else clampf(f.position.x - 120.0 * f.facing, 60.0, 580.0)
	puddles.append({"x": x, "t": 0.0, "team": f.team, "tick": 0.0})
	arena.fx.word(Vector2(x, fy - 60.0), "SPLASH!", Color("6aff6a"), 34.0, {"life": 0.8})
	arena.fx.hit(Vector2(x, fy - 10.0), 2, Color("50e050"), {"dir": 1})
	arena.shake_screen(3.0)
	for e in foes:
		if absf(e.position.x - x) < 48.0:
			hurt(e, 70.0, x, Vector2(80, -240), 2)
	Sfx.play("blast", -6.0, 1.4)


func _update(arena, d: float) -> void:
	for p in puddles:
		p["t"] += d
		p["tick"] -= d
		if p["tick"] <= 0.0 and p["t"] < 5.0:
			p["tick"] = 0.6
			for e in arena.field():
				if e.team != p["team"] and e.hittable() and e.on_ground and absf(e.position.x - p["x"]) < 36.0:
					cds.erase(e.get_instance_id())
					strike(arena, e, 18.0, p["x"], Vector2(40, -110), 0.5, 1, 0.2)
					arena.fx.text_tag(e.position + Vector2(0, -60), "SIZZLE!", Color("60ff60"))
	puddles = puddles.filter(func(p): return p["t"] < 5.6)


func _flask(x: float, tilt: float) -> void:
	draw_set_transform(Vector2(x, fy - 18.0), tilt, Vector2.ONE)
	var body := [Vector2(-5, -34), Vector2(5, -34), Vector2(5, -22), Vector2(16, -4), Vector2(-16, -4), Vector2(-5, -22)]
	Ink.poly(self, body, Color(0.8, 0.95, 1.0, 0.55), 1.6)
	Ink.poly(self, [Vector2(-12, -9), Vector2(12, -9), Vector2(15.5, -4), Vector2(-15.5, -4), Vector2(-13, -8)], Color("50e050"), 0.0)
	Ink.dot(self, Vector2(-3 + sin(t * 4) * 2, -12 - fmod(t * 8, 6.0)), 1.6, Color(0.8, 1, 0.7, 0.9))
	draw_rect(Rect2(-6, -38, 12, 4), Color("a07a4a"))
	draw_set_transform(Vector2.ZERO)


func live() -> bool:
	return true


func draw_obj() -> void:
	# bench + flask
	Ink.poly(self, [Vector2(pos_x - 26, fy - 18), Vector2(pos_x + 26, fy - 18), Vector2(pos_x + 26, fy - 12), Vector2(pos_x - 26, fy - 12)], Color("7a5a3a"), 1.4)
	Ink.poly(self, [Vector2(pos_x - 22, fy - 12), Vector2(pos_x - 18, fy - 12), Vector2(pos_x - 18, fy - 1), Vector2(pos_x - 22, fy - 1)], Color("5a3a22"), 1.0)
	Ink.poly(self, [Vector2(pos_x + 18, fy - 12), Vector2(pos_x + 22, fy - 12), Vector2(pos_x + 22, fy - 1), Vector2(pos_x + 18, fy - 1)], Color("5a3a22"), 1.0)
	_flask(pos_x, sin(t * 2.0) * 0.04)


func draw_used() -> void:
	Ink.poly(self, [Vector2(pos_x - 26, fy - 18), Vector2(pos_x + 26, fy - 18), Vector2(pos_x + 26, fy - 12), Vector2(pos_x - 26, fy - 12)], Color("7a5a3a"), 1.4)


func _draw() -> void:
	super()
	for p in puddles:
		var w: float = 64.0 * clampf(minf(p["t"] * 3.0, (5.6 - p["t"]) * 2.0), 0.0, 1.0)
		var c := Vector2(p["x"], fy - 1.0)
		Ink.blob(self, c, w * 0.5, 6.0, Color("3fb840"), 1.6, 3, 0.1)
		Ink.blob(self, c + Vector2(0, -1), w * 0.4, 3.4, Color("7cf070"), 0.0, 9, 0.12)
		for i in 3:
			var ph := fmod(t * 0.9 + i * 0.33, 1.0)
			Ink.dot(self, c + Vector2(-w * 0.25 + i * w * 0.25, -3.0 - ph * 8.0), 1.5 + 2.4 * ph, Color(0.8, 1, 0.7, 0.9 - ph * 0.5))
