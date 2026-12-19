extends "res://scripts/fight/hazards/hz_base.gd"
## A giant clock hand pivots from the ceiling and sweeps its scythe blade across the floor.

const PIVOT := Vector2(320, -40)
const LEN := 410.0
var auto := true
var next := 4.0
var interval := 6.5
var st := -1.0
var dirn := 1.0
const WARN := 1.1
const SWEEP := 1.5


func _init() -> void:
	hz_name = "CLOCK SCYTHE"
	z_index = 6
	if Game.cli.has("dvfast"):
		next = 0.5
		interval = 0.2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func begin(arena) -> void:
	if st >= 0.0:
		return
	st = 0.0
	dirn = 1.0 if randf() < 0.5 else -1.0
	arena.callout("TIME'S UP!", Color("ffd060"), 0.9)
	Sfx.play("bell", -6.0, 0.7)


func cur_angle() -> float:
	var a0 := PI * 0.5 + 1.15 * dirn
	var a1 := PI * 0.5 - 1.15 * dirn
	if st < WARN:
		return a0 + sin(st * 20.0) * 0.015
	var k := clampf((st - WARN) / SWEEP, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	return lerpf(a0, a1, k)


func tick(arena, d: float) -> void:
	if Game.cli.has("dvfast"):
		arena.cam_fixed = true
		for tm in arena.teams:
			tm.meter = 0.0
	if auto and st < 0.0:
		next -= d
		if next <= 0.0:
			next = interval * randf_range(0.85, 1.15)
			begin(arena)
	if st < 0.0:
		return
	var prev := st
	st += d
	if prev < WARN and st >= WARN:
		arena.shake_screen(6.0)
		arena.fx.word(Vector2(320, 110), "TICK-TOCK!", Color("ffd060"), 36.0, {"life": 0.7})
	if st >= WARN and st < WARN + SWEEP:
		var dir := Vector2.from_angle(cur_angle())
		for f in targets(arena):
			var c: Vector2 = f.position + Vector2(0, -f.body.y * 0.5)
			var rel := c - PIVOT
			var along := rel.dot(dir)
			if along > LEN * 0.4 and along < LEN + 20.0 and absf(rel.cross(dir)) < 16.0 + f.body.y * 0.3:
				strike(arena, f, 85.0, c.x - dir.x * 50.0, Vector2(260, -300), 1.2, 3, 0.5)
	elif st >= WARN + SWEEP + 0.2:
		st = -1.0


func _blade(dir: Vector2) -> PackedVector2Array:
	var nrm := Vector2(-dir.y, dir.x) * dirn
	var pts := PackedVector2Array()
	for i in 11:  # outer edge, root -> tip
		var s := i / 10.0
		pts.append(PIVOT + dir * (LEN * (0.5 + 0.5 * s)) + nrm * (34.0 * sin(PI * pow(s, 0.8))))
	for i in range(10, -1, -1):  # inner edge, tip -> root
		var s := i / 10.0
		pts.append(PIVOT + dir * (LEN * (0.5 + 0.5 * s)) + nrm * (4.0 * sin(PI * s)))
	return pts


func _draw() -> void:
	# clock face at the pivot, always visible
	var c0 := PIVOT + Vector2(0, 30)
	img("res://assets/props/clock.png", Rect2(c0.x - 54, c0.y - 54, 108, 110))
	var ha := t * 0.5
	Ink.capsule(self, c0, c0 + Vector2.from_angle(ha - PI / 2.0) * 34.0, 3.5, 2.0, Color("2a2230"), 1.0)
	Ink.capsule(self, c0, c0 + Vector2.from_angle(ha * 12.0 - PI / 2.0) * 22.0, 3.0, 1.8, Color("2a2230"), 1.0)
	if st < 0.0:
		return
	var ang := cur_angle()
	var dir := Vector2.from_angle(ang)
	var tip := PIVOT + dir * LEN
	var glow := 0.5 + 0.5 * sin(st * 24.0) if st < WARN else 1.0
	# the arc it will sweep (warning)
	if st < WARN:
		var a0 := PI * 0.5 + 1.15 * dirn
		var a1 := PI * 0.5 - 1.15 * dirn
		Ink.smear(self, PIVOT, LEN * 0.55, LEN + 20.0, minf(a0, a1), maxf(a0, a1), Color(1, 0.25, 0.15, 0.08 + 0.1 * glow), 0.0)
	# motion smear behind the blade while sweeping
	else:
		var trail := 0.55 * (-dirn)
		Ink.smear(self, PIVOT, LEN * 0.6, LEN + 14.0, minf(ang, ang + trail), maxf(ang, ang + trail), Color(1, 1, 1, 0.28), 0.0)
	# huge hand: tapered inked arm with a counterweight spade
	Ink.stroke(self, [PIVOT - dir * 40.0, PIVOT + dir * LEN * 0.55], 15.0, 11.0, Ink.INK)
	Ink.stroke(self, [PIVOT - dir * 38.0, PIVOT + dir * LEN * 0.55], 10.0, 7.0, Color("3a3040"))
	var spade := PIVOT - dir * 52.0
	Ink.blob(self, spade, 13.0, 13.0, Color("3a3040"), 2.0, 3, 0.05)
	# scythe blade
	var bl := _blade(dir)
	Ink.poly(self, bl, Color(0.86, 0.9, 0.97), 2.0)
	var edge := PackedVector2Array()
	for i in 11:
		edge.append(bl[i])
	draw_polyline(edge, Color(1, 1, 1, 0.9), 1.5, true)
	if st < WARN:
		draw_line(PIVOT, tip, Color(1, 0.2, 0.2, 0.2 + 0.4 * glow), 2.0)
		Ink.letter(self, Vector2(320, 128), "DUCK BEHIND IT - JUMP!", 12.0, Color(1, 0.75, 0.3, 0.6 + 0.4 * glow), {"outline": 2.5, "align": 1})
