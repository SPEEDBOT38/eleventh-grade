extends "res://scripts/fight/hazards/obj_base.gd"
## CORRIDOR: kick the penguin dustbin down the hall.


func _init() -> void:
	super()
	hz_name = "DUSTBIN KICK"
	pos_x = 300.0
	prop = "dustbin"
	prop_w = 34.0
	obj_name = "KICK THE BIN"
	hint = "KICK BIN"


func use(arena, f) -> void:
	var dir := dir_to_foe(f)
	lob(f, Vector2(410.0 * dir, 0.0), {"size": Vector2(34, 42), "dmg": 75.0, "kb": Vector2(240, -220), "life": 1.9, "tier": 2,
		"knockdown": true, "hitstun": 0.5, "unblockable": true, "hits_left": 2, "multi_gap": 0.4, "extra": {"prop": "dustbin"},
		"process_fn": func(p, _d): _trail(p)},
		func(q): proj_prop(q, "dustbin", 40.0, 9.0 * dir), Vector2(pos_x, fy - 20.0))
	arena.fx.word(Vector2(pos_x, fy - 70.0), "KLANG!", Color("8fd8ff"), 30.0, {"life": 0.6})
	arena.fx.dust(Vector2(pos_x, fy), 6, dir)
	Sfx.play("land", -3.0, 1.3)


func _trail(p) -> void:
	if int(p.t * 20.0) != int((p.t - 0.016) * 20.0) and _arena:
		_arena.fx.dust(Vector2(p.position.x, fy), 1, 0)


func draw_used() -> void:
	draw_line(Vector2(pos_x - 14, fy - 1), Vector2(pos_x + 14, fy - 1), Color(Ink.INK, 0.35), 2.0)
