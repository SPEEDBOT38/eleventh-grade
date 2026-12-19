extends "res://scripts/fight/hazards/hz_base.gd"
## Chalk sticks fall in telegraphed columns: dotted chalk line + X on the floor, then a spinning chalk prop and a fx_chalk burst.

var drops: Array = []
var next := 2.0
var interval := 1.1
var fy := 320.0


func _init() -> void:
	hz_name = "CHALK STRIKE"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 4
	if Game.cli.has("dvfast"):
		next = 0.3
		interval = 0.5


func tick(arena, d: float) -> void:
	if Game.cli.has("dvfast"):
		arena.cam_fixed = true
		for tm in arena.teams:
			tm.meter = 0.0
	fy = arena.FLOOR_Y
	next -= d
	if next <= 0.0:
		next = interval * randf_range(0.7, 1.3)
		drops.append(_telegraph(target_x(arena)))
	for dr in drops:
		dr["t"] += d
		if dr["tele"] != null:
			if dr["t"] >= 0.7:
				dr["tele"].queue_free()
				dr["tele"] = null
			else:  # the flash is a fade of two pre-drawn layers, not a redraw
				var a := 0.35 + 0.45 * sin(dr["t"] * 24.0) * sin(dr["t"] * 24.0)
				dr["tele"].get_child(0).modulate.a = a
				dr["tele"].get_child(1).modulate.a = 0.6 + a * 0.4
		if dr["t"] > 0.7 and dr["t"] < 0.95:
			for f in targets(arena):
				if absf(f.position.x - dr["x"]) < f.body.x / 2.0 + 8.0:
					strike(arena, f, 35.0, dr["x"], Vector2(100, -180), 0.6, 1, 0.3)
		if not dr.get("dust", false) and dr["t"] > 0.88:
			dr["dust"] = true
			arena.dust(Vector2(dr["x"], arena.FLOOR_Y), 5)
			arena.fx.word(Vector2(dr["x"], arena.FLOOR_Y - 50.0), "TAK!", Color("f6efdc"), 18.0, {"life": 0.4})
	drops = drops.filter(func(dr): return dr["t"] < 1.3)


## The floor warning (dotted line, X, "!") is drawn ONCE on a node of its own: ink on the node, white and red layers as children
## whose modulate does the flashing.
func _telegraph(x: float) -> Dictionary:
	var n := Node2D.new()
	n.position = Vector2(x, 0)
	var wt := Node2D.new()
	var rd := Node2D.new()
	n.add_child(wt)
	n.add_child(rd)
	n.draw.connect(func():
		for y in range(0, int(fy) - 6, 16):
			n.draw_line(Vector2(0, y), Vector2(0, y + 8), Color(Ink.INK, 0.5), 4.0)
		for s in [-1.0, 1.0]:
			n.draw_line(Vector2(-9, fy - 3 - 5 * s), Vector2(9, fy - 3 + 5 * s), Color(Ink.INK, 0.7), 5.0))
	wt.draw.connect(func():
		for y in range(0, int(fy) - 6, 16):
			wt.draw_line(Vector2(0, y), Vector2(0, y + 8), Color.WHITE, 2.0))
	rd.draw.connect(func():
		for s in [-1.0, 1.0]:
			rd.draw_line(Vector2(-9, fy - 3 - 5 * s), Vector2(9, fy - 3 + 5 * s), Color(1, 0.35, 0.3), 2.5)
		Ink.letter(rd, Vector2(0, 24), "!", 18.0, Color(1, 0.35, 0.3), {"outline": 2.5, "align": 1}))
	add_child(n)
	return {"x": x, "t": 0.0, "tele": n}


func sig():
	var s := []
	for dr in drops:
		var tt: float = dr["t"]
		if tt >= 0.7 and tt < 0.95:
			return null  # the chalk is falling: moves every step
		s.append(int((tt - 0.88) * 24.0) if tt >= 0.88 else -1)  # else just the 24 fps burst
	return s


func _draw() -> void:
	var chalk := Sprites.image("res://assets/props/chalk.png")
	for dr in drops:
		var x: float = dr["x"]
		var tt: float = dr["t"]
		if tt >= 0.7 and tt < 0.95:
			var y := lerpf(-20.0, fy - 2.0, (tt - 0.7) / 0.18)
			draw_line(Vector2(x, y - 70), Vector2(x, y - 14), Color(1, 1, 1, 0.3), 5.0)  # speed streak
			if chalk != null:
				var k := 34.0 / float(chalk.get_height())
				draw_set_transform(Vector2(x, y - 14), -0.9 + tt * 14.0, Vector2(k, k))
				draw_texture(chalk, -chalk.get_size() * 0.5)
				draw_set_transform(Vector2.ZERO)
		if tt >= 0.88:
			fxs("chalk", Vector2(x, fy - 22.0), 74.0, tt - 0.88, Color.WHITE, 24.0)
