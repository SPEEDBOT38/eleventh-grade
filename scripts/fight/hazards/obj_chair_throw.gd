extends "res://scripts/fight/hazards/obj_base.gd"
## CANTEEN: throw a plastic chair.


func _init() -> void:
	super()
	hz_name = "CHAIR THROW"
	pos_x = 74.0
	prop = "chair"
	prop_w = 36.0
	obj_name = "CHAIR THROW"
	hint = "THROW CHAIR"


func use(arena, f) -> void:
	var dir := dir_to_foe(f)
	var p := lob(f, Vector2(400.0 * dir, -250.0), {"size": Vector2(34, 36), "dmg": 65.0, "kb": Vector2(220, -240), "gravity": 600.0,
		"life": 2.5, "tier": 2, "knockdown": true, "hitstun": 0.45, "unblockable": true},
		func(q): proj_prop(q, "chair", 42.0, 8.0 * dir))
	p.position.x = pos_x
	arena.fx.word(Vector2(pos_x, fy - 70.0), "WHAM!", Color("ff6a4a"), 30.0, {"life": 0.6})
	Sfx.play("whoosh", -2.0, 0.8)
