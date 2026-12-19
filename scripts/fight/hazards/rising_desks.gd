extends "res://scripts/fight/hazards/hz_base.gd"
## Desks burst up from the floor (damage on rise), then sit as one-way platforms for a few seconds.

var desks: Array = []
var next := 3.0
var interval := 5.0
var _arena = null
const DW := 66.0
const DH := 58.0  ## desktop surface sits ~45% down the prop = the 30px platform


func _init() -> void:
	hz_name = "RISING DESK"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = -4
	if Game.cli.has("dvfast"):
		next = 0.3
		interval = 0.2


func _exit_tree() -> void:
	super()
	for dk in desks:
		if is_instance_valid(_arena):
			_arena.platforms.erase(dk["plat"])
		_free_bang(dk)


## the "!" over a cracking floor is outlined lettering: drawn once on its own node, which only moves and fades
func _free_bang(dk: Dictionary) -> void:
	if dk.get("bang") != null and is_instance_valid(dk["bang"]):
		dk["bang"].queue_free()
	dk["bang"] = null


func tick(arena, d: float) -> void:
	if Game.cli.has("dvfast"):
		arena.cam_fixed = true
		for tm in arena.teams:
			tm.meter = 0.0
	_arena = arena
	next -= d
	if next <= 0.0:
		next = interval * randf_range(0.8, 1.2)
		for i in 2:
			var x := target_x(arena) if i == 0 else randf_range(60.0, 580.0)
			var bang := Node2D.new()
			bang.draw.connect(func(): Ink.letter(bang, Vector2.ZERO, "!", 20.0, Color(1, 0.4, 0.3), {"outline": 2.5, "align": 1}))
			add_child(bang)
			bang.position = Vector2(x, arena.FLOOR_Y - 34.0)
			bang.reset_physics_interpolation()
			desks.append({"x": x, "t": 0.0, "plat": null, "bang": bang})
	for dk in desks:
		dk["t"] += d
		var tt: float = dk["t"]
		if dk["bang"] != null:
			if tt >= 0.9:
				_free_bang(dk)
			else:
				dk["bang"].position = Vector2(dk["x"], arena.FLOOR_Y - 34.0 - tt * 6.0)
				dk["bang"].modulate.a = minf(1.0, 0.6 + 0.5 * absf(sin(tt * 14.0)))
		if tt >= 0.9 and dk["plat"] == null:
			dk["plat"] = Rect2(dk["x"] - 24.0, arena.FLOOR_Y - 30.0, 48.0, 6.0)
			arena.platforms.append(dk["plat"])
			arena.shake_screen(4.0)
			arena.dust(Vector2(dk["x"], arena.FLOOR_Y), 8)
			arena.fx.word(Vector2(dk["x"], arena.FLOOR_Y - 70.0), "THUD!", Color("ffd24a"), 22.0, {"life": 0.5})
			Sfx.play("land")
		if tt >= 0.9 and tt < 1.15:
			for f in targets(arena):
				if absf(f.position.x - dk["x"]) < 24.0 + f.body.x / 2.0 and f.position.y > arena.FLOOR_Y - 34.0:
					strike(arena, f, 60.0, dk["x"], Vector2(60, -380), 1.0, 2, 0.5)
		if tt >= 5.4 and dk["plat"] != null:
			arena.platforms.erase(dk["plat"])
			dk["plat"] = null
			dk["gone"] = true
	desks = desks.filter(func(dk): return not dk.get("gone", false))


func sig():
	var s := []
	for dk in desks:
		var tt: float = dk["t"]
		if tt < 1.02 or tt > 5.0:
			return null  # cracking / rising / sinking: moves every step
		s.append(int(tt * 12.0))  # sitting still: only the 1 Hz glint on the desktop changes
	return s


func _draw() -> void:
	var fy: float = _arena.FLOOR_Y if _arena else 320.0
	var tex := Sprites.image("res://assets/props/desk.png")
	for dk in desks:
		var x: float = dk["x"]
		var tt: float = dk["t"]
		if tt < 0.9:
			# cracking floor: jagged cracks + shaking pebbles, "!" above
			var a := 0.4 + 0.5 * absf(sin(tt * 14.0))
			var sh := sin(tt * 60.0) * (tt / 0.9) * 2.0
			for s in [-1.0, 1.0]:
				var pts := PackedVector2Array([Vector2(x, fy), Vector2(x + s * 9, fy - 2), Vector2(x + s * 16, fy + 2), Vector2(x + s * 25, fy - 1), Vector2(x + s * 32, fy + 3)])
				draw_polyline(pts, Color(Ink.INK, 0.9), 4.0)
				draw_polyline(pts, Color(1, 0.35, 0.25, a), 1.8)
			for i in 3:
				Ink.dot(self, Vector2(x - 12 + i * 12 + sh, fy - 3 - absf(sin(tt * 18 + i)) * 4.0 * tt), 2.0, Color("c8b080"))
		elif tex != null:
			var rise: float = minf(1.0, (tt - 0.9) / 0.12)
			if tt > 5.0:
				rise = maxf(0.0, 1.0 - (tt - 5.0) / 0.4)
			var h := DH * rise
			var ts := tex.get_size()
			var wob := sin((tt - 0.9) * 40.0) * (1.0 - rise) * 2.0 + (sin(tt * 50.0) * 1.2 if tt > 5.0 else 0.0)
			# crop the bottom of the prop while it emerges so it climbs out of the floor
			draw_texture_rect_region(tex, Rect2(x - DW * 0.5 + wob, fy - h, DW, h), Rect2(0, 0, ts.x, ts.y * rise))
			if rise > 0.9:
				draw_line(Vector2(x - 22, fy - 31), Vector2(x + 22, fy - 31), Color(1, 1, 1, 0.25 + 0.15 * sin(tt * 6.0)), 1.5)
