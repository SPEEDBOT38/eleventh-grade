extends "res://scripts/fight/hazards/hz_base.gd"
## Chem-lab acid puddles on the floor. Hurts everyone standing in them. Bubbling blobs with rising vapour.

var puddles: Array = []
var move_t := 6.0
var fy := 320.0


func _init() -> void:
	victims = -1
	hz_name = "ACID"
	z_index = -4
	for x in [140.0, 320.0, 500.0]:
		puddles.append({"x": x + randf_range(-30, 30), "w": 56.0, "k": 1.0, "to": -1.0})


func tick(arena, d: float) -> void:
	if Game.cli.has("dvfast"):
		arena.cam_fixed = true
		for tm in arena.teams:
			tm.meter = 0.0
	fy = arena.FLOOR_Y
	move_t -= d
	if move_t <= 0.0:
		move_t = 7.0
		var p: Dictionary = puddles.pick_random()
		p["to"] = randf_range(60.0, 580.0)
	for p in puddles:
		if p["to"] >= 0.0:  # shrink, hop, regrow
			p["k"] = move_toward(p["k"], 0.0, d * 1.5)
			if p["k"] <= 0.0:
				p["x"] = p["to"]
				p["to"] = -1.0
		else:
			p["k"] = move_toward(p["k"], 1.0, d * 1.5)
		if p["k"] > 0.6:
			for f in targets(arena):
				if f.on_ground and f.position.y >= arena.FLOOR_Y - 2.0 and absf(f.position.x - p["x"]) < p["w"] * 0.5:
					strike(arena, f, 22.0, p["x"] + randf_range(-1, 1), Vector2(60, -140), 0.7, 1, 0.2)
					arena.fx.text_tag(f.position + Vector2(0, -60), "SIZZLE!", Color("60ff60"))
					arena.spark(f.position + Vector2(0, -6), 0, Color("60ff60"))


func _draw() -> void:
	var seed_i := 0
	for p in puddles:
		seed_i += 1
		var w: float = p["w"] * p["k"]
		if w < 4.0:
			continue
		var x: float = p["x"]
		var c := Vector2(x, fy - 1.0)
		Ink.blob(self, c, w * 0.5 + 3.0, 6.0 + 2.0 * p["k"], Color("3fb840"), 1.6, seed_i, 0.1)
		Ink.blob(self, c + Vector2(0, -1), w * 0.42, 3.6, Color("7cf070"), 0.0, seed_i + 5, 0.12)
		draw_line(c + Vector2(-w * 0.28, -3.0), c + Vector2(-w * 0.05, -3.5), Color(1, 1, 1, 0.55), 1.3)
		# bubbles: grow, pop with a little ring
		for i in 4:
			var ph := fmod(t * 0.9 + i * 0.27 + x * 0.013, 1.0)
			var bx := x - w * 0.3 + i * w * 0.2 + sin(t * 3.0 + i) * 2.0
			var r := 1.2 + 3.4 * ph
			if ph < 0.85:
				Ink.dot(self, Vector2(bx, fy - 2.0 - ph * 6.0), r + 1.0, Ink.INK)
				Ink.dot(self, Vector2(bx, fy - 2.0 - ph * 6.0), r, Color(0.7, 1.0, 0.6, 0.9))
				Ink.dot(self, Vector2(bx - r * 0.3, fy - 3.0 - ph * 6.0 - r * 0.3), r * 0.3, Color(1, 1, 1, 0.8))
			else:
				draw_arc(Vector2(bx, fy - 8.0), r + (ph - 0.85) * 20.0, 0.0, TAU, 10, Color(0.8, 1.0, 0.7, (1.0 - ph) * 6.0), 1.2)
		# vapour wisps
		for i in 2:
			var ph2 := fmod(t * 0.55 + i * 0.5 + x * 0.007, 1.0)
			Ink.puff(self, Vector2(x + (i * 2 - 1) * w * 0.2 + sin(t + i) * 3.0, fy - 8.0 - ph2 * 28.0), 7.0 * p["k"], ph2, Color(0.6, 1.0, 0.5, 0.5))
