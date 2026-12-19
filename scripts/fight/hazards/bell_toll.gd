extends "res://scripts/fight/hazards/hz_base.gd"
## The school bell tolls three times; each toll sends a shockwave along the floor. Jump the wave.

var next := 4.0
var interval := 9.0
var st := -1.0
var waves: Array = []  ## {x, v, w}
var tolls := 0
var swing := 0.0
const WARN := 1.2


func _init() -> void:
	hz_name = "THE BELL TOLLS"
	z_index = -3


func tick(arena, d: float) -> void:
	swing = move_toward(swing, 0.0, d * 2.0)
	if st < 0.0:
		next -= d
		if next <= 0.0:
			next = interval * randf_range(0.85, 1.15)
			st = 0.0
			tolls = 0
			arena.callout("THE BELL TOLLS...", Color("ffd060"), 1.0)
	else:
		st += d
		var due := WARN + tolls * 0.9
		if st >= due and tolls < 3:
			tolls += 1
			swing = 1.0
			Sfx.play("bell", -2.0, 0.8)
			arena.shake_screen(6.0)
			arena.add_fx({"type": "ring", "pos": Vector2(320, 40), "life": 0.5, "col": Color("ffd060")})
			if tolls % 2 == 1:
				waves.append({"x": 320.0, "v": -250.0})
				waves.append({"x": 320.0, "v": 250.0})
			else:
				waves.append({"x": 30.0, "v": 250.0})
				waves.append({"x": 610.0, "v": -250.0})
		if tolls >= 3 and st > WARN + 3 * 0.9 + 0.3:
			st = -1.0
	for w in waves:
		w["x"] += w["v"] * d
		for f in targets(arena):
			var r := Rect2(w["x"] - 12.0, 270.0, 24.0, 50.0)
			if r.intersects(f.hurtbox()):
				strike(arena, f, 45.0, w["x"] - signf(w["v"]) * 30.0, Vector2(160 * signf(w["v"]), -260), 1.2, 2, 0.4)
	waves = waves.filter(func(w): return w["x"] > -20.0 and w["x"] < 660.0 and (w["v"] > 0.0 or w["x"] > -20.0))
	# waves that crossed in the middle keep going; remove once off-screen (filter above)


func _draw() -> void:
	# the bell on its post (bell_post prop; 408x1004 -> 92x227): swings about the hook on each toll
	var sc := 0.2255
	var hook := Vector2(268.0, 80.0) * sc
	var org := Vector2(300.0, 52.0)
	var a := sin(t * 3.0) * 0.02 + swing * sin(t * 30.0) * 0.12
	draw_set_transform(org + hook, a)
	img("res://assets/props/bell_post.png", Rect2(-hook, Vector2(408.0, 1004.0) * sc))
	draw_set_transform(Vector2.ZERO)
	if st >= 0.0 and st < WARN:
		Ink.letter(self, Vector2(320, 150), "BONG x3!  JUMP THE WAVES", 13.0, Color(1, 0.85, 0.4, 0.6 + 0.4 * sin(st * 20.0)), {"align": 1, "outline": 2.0})
	for w in waves:
		var x: float = w["x"]
		var s: float = signf(w["v"])
		var crest := PackedVector2Array([Vector2(x + s * 14.0, 320), Vector2(x + s * 6.0, 296), Vector2(x - s * 6.0, 276 - sin(t * 30.0) * 3.0), Vector2(x - s * 16.0, 300), Vector2(x - s * 22.0, 320)])
		Ink.poly(self, crest, Color(1.0, 0.82, 0.3, 0.95), 2.0)
		Ink.poly(self, PackedVector2Array([Vector2(x + s * 6.0, 320), Vector2(x, 298), Vector2(x - s * 8.0, 284), Vector2(x - s * 10.0, 320)]), Color(1.0, 0.96, 0.75), 0.0)
		fxs("teal_burst", Vector2(x, 298), 34.0, t + x * 0.01)
		Ink.puff(self, Vector2(x - s * 26.0, 314), 9.0, 0.5, Color("e8dcb0"))
