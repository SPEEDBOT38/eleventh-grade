extends "res://scripts/fight/hazards/obj_base.gd"
## CLASSROOM: hurl a spare desk across the room.


func _init() -> void:
	super()
	hz_name = "DESK HURL"
	pos_x = 76.0
	prop = "desk"
	prop_w = 62.0
	obj_name = "DESK HURL"
	hint = "HURL DESK"


func use(arena, f) -> void:
	var dir := dir_to_foe(f)
	var p := lob(f, Vector2(430.0 * dir, -220.0), {"size": Vector2(46, 40), "dmg": 85.0, "kb": Vector2(260, -240), "gravity": 520.0,
		"life": 2.5, "tier": 3, "knockdown": true, "hitstun": 0.5, "unblockable": true},
		func(q): proj_prop(q, "desk", 56.0, 7.0 * dir))
	p.position.x = pos_x
	arena.fx.dust(Vector2(pos_x, fy), 8, 0)
	arena.fx.word(Vector2(pos_x, fy - 70.0), "HURL!", Color("ffd24a"), 30.0, {"life": 0.6})
	arena.shake_screen(4.0)
	Sfx.play("whoosh", -2.0, 0.7)


func draw_used() -> void:
	for i in 3:
		draw_line(Vector2(pos_x - 18 + i * 14, fy - 1), Vector2(pos_x - 8 + i * 14, fy - 3), Color(Ink.INK, 0.35), 2.0)
