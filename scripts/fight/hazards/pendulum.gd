extends "res://scripts/fight/hazards/hz_base.gd"
## Physics-lab pendulum swinging through the floor zone. Hurts everyone. Inked brass rod + bob with a motion smear.

const PIVOT := Vector2(320, -30)
const LEN := 335.0
var amp := 1.05
var period := 3.4
var ang := 0.0
var prev_ang := 0.0
var spd := 0.0


func _init() -> void:
	victims = -1
	hz_name = "PENDULUM"
	z_index = 5


func bob() -> Vector2:
	return PIVOT + Vector2(sin(ang), cos(ang)) * LEN


func tick(arena, d: float) -> void:
	if Game.cli.has("dvfast"):
		arena.cam_fixed = true
		for tm in arena.teams:
			tm.meter = 0.0
	prev_ang = ang
	ang = sin(t * TAU / period) * amp
	var b := bob()
	spd = (ang - prev_ang) / maxf(d, 0.0001)
	for f in targets(arena):
		var r: Rect2 = f.hurtbox()
		var cp := Vector2(clampf(b.x, r.position.x, r.end.x), clampf(b.y, r.position.y, r.end.y))
		if cp.distance_to(b) < 20.0 and absf(spd) > 0.4:
			strike(arena, f, 55.0, b.x - signf(spd) * 40.0, Vector2(260, -220), 1.0, 2, 0.4)
			arena.fx.hit(b, 2, Color("d8c070"), {"dir": int(signf(spd)), "word": "BONK!"})


func _draw() -> void:
	var b := bob()
	var brass := Color("d9b050")
	# ceiling bracket
	Ink.poly(self, [Vector2(PIVOT.x - 26, -12), Vector2(PIVOT.x + 26, -12), Vector2(PIVOT.x + 12, PIVOT.y + 4), Vector2(PIVOT.x - 12, PIVOT.y + 4)], Color("6a6a7c"), 1.5)
	# motion smear (arc the bob just travelled), only when fast
	var sp := clampf(absf(spd) / 1.6, 0.0, 1.0)
	if sp > 0.25:
		var trail := -signf(spd) * 0.26 * sp
		var a1 := PI * 0.5 - ang
		var a0 := a1 + trail
		Ink.smear(self, PIVOT, LEN - 18.0, LEN + 20.0, minf(a0, a1), maxf(a0, a1), Color(1, 1, 1, 0.3 * sp), 0.0)
	Ink.capsule(self, PIVOT, b, 3.0, 2.4, brass, 1.4)
	draw_line(PIVOT + Vector2(-1.2, 2), b.lerp(PIVOT, 0.04) + Vector2(-1.2, 0), Color(1, 1, 0.8, 0.6), 1.0)
	Ink.dot(self, PIVOT, 7.0, Ink.INK)
	Ink.dot(self, PIVOT, 5.0, Color("a0a0b0"))
	# bob: brass lens with bands + glint
	Ink.blob(self, b, 21.0, 21.0, brass, 2.0, 7, 0.02)
	draw_arc(b, 13.0, 0.6, 2.3, 10, Color("8a6a22"), 3.0, true)
	draw_arc(b, 21.0 - 4.0, 3.4, 5.2, 10, Color("fff0b0"), 2.0, true)
	Ink.dot(self, b + Vector2(-7, -8), 4.0, Color(1, 1, 0.9, 0.85))
