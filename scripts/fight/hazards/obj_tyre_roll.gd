extends "res://scripts/fight/hazards/obj_base.gd"
## BIKE SHED: roll the spare tyre across the floor at the enemy.


func _init() -> void:
	super()
	hz_name = "TYRE ROLL"
	pos_x = 70.0
	obj_name = "TYRE ROLL"
	hint = "ROLL TYRE"


func use(arena, f) -> void:
	var dir := dir_to_foe(f)
	lob(f, Vector2(330.0 * dir, 0.0), {"size": Vector2(36, 36), "dmg": 75.0, "kb": Vector2(220, -240), "life": 3.0, "tier": 2,
		"knockdown": true, "hitstun": 0.5, "unblockable": true, "hits_left": 2, "multi_gap": 0.5,
		"process_fn": func(p, _d): _dust(p)},
		func(q): _tyre(q, dir), Vector2(pos_x, fy - 18.0))
	arena.fx.word(Vector2(pos_x, fy - 60.0), "VROOM!", Color("ffa050"), 30.0, {"life": 0.6})
	Sfx.play("whoosh", -2.0, 0.8)


func _dust(p) -> void:
	if int(p.t * 14.0) != int((p.t - 0.016) * 14.0) and _arena:
		_arena.fx.dust(Vector2(p.position.x, fy), 1, 0)


func _wheel(c: CanvasItem, ang: float, r: float) -> void:
	Ink.dot(c, Vector2.ZERO, r + 1.5, Ink.INK)
	Ink.dot(c, Vector2.ZERO, r, Color("2a2630"))
	c.draw_arc(Vector2.ZERO, r - 4.0, 0.0, TAU, 20, Color("4a4658"), 2.0, true)
	Ink.dot(c, Vector2.ZERO, r * 0.45, Color("b8bcc8"))
	for i in 5:
		var a := ang + TAU * i / 5.0
		c.draw_line(Vector2.ZERO, Vector2.from_angle(a) * r * 0.45, Ink.INK, 1.6)
	Ink.dot(c, Vector2.ZERO, 2.0, Ink.INK)


func _tyre(p, dir: int) -> void:
	_wheel(p, p.t * 12.0 * dir, 19.0)


func draw_obj() -> void:
	draw_set_transform(Vector2(pos_x, fy - 18.0), 0.0, Vector2.ONE)
	_wheel(self, 0.3, 19.0)
	draw_set_transform(Vector2.ZERO)


func draw_used() -> void:
	draw_line(Vector2(pos_x - 14, fy - 1), Vector2(pos_x + 14, fy - 1), Color(Ink.INK, 0.35), 2.0)
