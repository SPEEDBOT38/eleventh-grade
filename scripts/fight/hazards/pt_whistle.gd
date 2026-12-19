extends "res://scripts/fight/hazards/hz_base.gd"
## PT whistle: after a warning, every grounded team-0 fighter is paralysed. JUMP when it blows.
## src = whistle position (the Drill Master sets it to his mouth); boss = optional owner (ignored for logic).

var auto := true
var next := 6.0
var interval := 10.0
var st := -1.0
var blown := 0.0
var src := Vector2(320, 110)
var boss = null
var _arena = null
const WARN := 1.5


func _init() -> void:
	hz_name = "PT WHISTLE"
	z_index = 55
	if Game.cli.has("dvfast"):
		next = 0.5
		interval = 0.2
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func blow_warn(arena) -> void:
	if st >= 0.0:
		return
	st = 0.0
	arena.red_edge = WARN
	arena.callout("PT WHISTLE! JUMP!", Color("ff5050"), 1.3)
	Sfx.play("bell", -4.0, 1.6)


func tick(arena, d: float) -> void:
	if Game.cli.has("dvfast"):
		arena.cam_fixed = true
		for tm in arena.teams:
			tm.meter = 0.0
	_arena = arena
	if auto and st < 0.0:
		next -= d
		if next <= 0.0:
			next = interval * randf_range(0.8, 1.2)
			blow_warn(arena)
	blown = maxf(0.0, blown - d)
	if st >= 0.0:
		st += d
		if st >= WARN:
			st = -1.0
			blown = 0.7
			arena.shake_screen(8.0)
			arena.screen_flash(0.7, Color("ffffff"))
			arena.fx.word(src + Vector2(0, -34), "PHEEEE!", Color("fff0a0"), 42.0, {"life": 0.8})
			arena.fx.ring(src, Color("ffffff"))
			Sfx.play("blast", -4.0, 1.4)
			for f in arena.field().filter(func(f): return f.team == 0 and f.hittable() and f.state != "bench"):
				if f.on_ground:
					f.freeze(1.6)
					arena.stamp("FROZEN!", f.position + Vector2(0, -70), Color("ff4040"), 1.2, 10)
				else:
					arena.fx.text_tag(f.position + Vector2(0, -80), "SAFE!", Color("60ff90"))
					arena.spark(f.position + Vector2(0, -30), 1, Color("80ffff"))


func sig():
	return null if st >= 0.0 or blown > 0.0 else false  # idle: nothing is drawn


func _draw() -> void:
	var p := src
	if st >= 0.0:
		var k := st / WARN
		var sc := 1.0 + 0.12 * sin(st * 25.0) + 0.3 * k
		var w := 34.0 * sc
		img("res://assets/props/whistle.png", Rect2(p.x - w * 0.45, p.y - 26.0 - w * 0.5, w, w * 0.97))
		# sound rings: each one swells out from the whistle
		for i in 3:
			var kk := fmod(st * 1.8 + i / 3.0, 1.0)
			Ink.ring(self, p + Vector2(0, -26), 20.0 + kk * 60.0, 3.0, Color(1, 0.35, 0.3, (1.0 - kk) * 0.9), 1.0)
		var big := 18 + int(k * 14.0)
		Ink.letter(self, Vector2(p.x, p.y + 46), "JUMP!", big, Color(1, 0.9, 0.3), {"outline": 4.0, "align": 1, "skew": 0.2, "rot": -0.05})
		# up-arrow over every grounded team-0 fighter in the last moments: jump NOW
		if k > 0.45 and _arena:
			for f in _arena.field():
				if f.team == 0 and f.state != "bench" and f.state != "ko":
					var q: Vector2 = f.position + Vector2(0, -f.body.y - 22.0 - absf(sin(st * 12.0)) * 6.0)
					Ink.poly(self, [q + Vector2(0, -12), q + Vector2(11, 2), q + Vector2(4, 2), q + Vector2(4, 12), q + Vector2(-4, 12), q + Vector2(-4, 2), q + Vector2(-11, 2)],
						Color("60ff90") if f.on_ground else Color("c0c0c0"), 1.5)
	if blown > 0.0:
		var bk := 1.0 - blown / 0.7
		for i in 4:
			var r := 20.0 + bk * 620.0 - i * 40.0
			if r > 4.0:
				Ink.ring(self, p, r, 5.0 - i, Color(1, 1, 1, blown * 1.2), 1.0)
