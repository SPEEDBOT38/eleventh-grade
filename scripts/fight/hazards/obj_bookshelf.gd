extends "res://scripts/fight/hazards/obj_base.gd"
## LIBRARY: topple the bookshelf onto the enemy's side. 0.6 s fall, then a crushing line of books.

var fall_t := -1.0
var dir := 1
var hit_done := false
var books: Array = []


func _init() -> void:
	super()
	hz_name = "BOOKSHELF"
	pos_x = 58.0
	prop = "almirah"
	prop_w = 56.0
	obj_name = "BOOKSHELF TOPPLE"
	hint = "TOPPLE SHELF"


func use(arena, f) -> void:
	dir = 1 if pos_x < 320.0 else -1
	fall_t = 0.0
	hit_done = false
	arena.fx.word(Vector2(pos_x, fy - 100.0), "TIMBERRR!", Color("ffd24a"), 32.0, {"life": 0.9})
	Sfx.play("whoosh", -2.0, 0.5)


func _update(arena, d: float) -> void:
	if fall_t < 0.0:
		return
	fall_t += d
	if not hit_done and fall_t >= 0.55:
		hit_done = true
		arena.shake_screen(12.0)
		arena.fx.shockwave(Vector2(pos_x + dir * 80.0, fy))
		arena.fx.dust(Vector2(pos_x + dir * 80.0, fy), 12, 0)
		arena.fx.word(Vector2(pos_x + dir * 80.0, fy - 70.0), "DHADAAM!", Color("ffd24a"), 38.0, {"life": 0.9})
		arena.cam_punch(Vector2(pos_x + dir * 80.0, fy - 40.0), 1.06, 0.3)
		Sfx.play("land", -2.0)
		for i in 10:
			books.append({"x": pos_x + dir * randf_range(30, 170), "vx": randf_range(-40, 40), "r": randf() * TAU, "c": [Color("c04030"), Color("3060c0"), Color("40a060"), Color("d0a030")][i % 4]})
		for e in arena.field():
			if user != null and e.team != user.team and e.hittable() and e.on_ground and (e.position.x - pos_x) * dir > 10.0 and (e.position.x - pos_x) * dir < 175.0:
				hurt(e, 100.0, pos_x, Vector2(120 * dir, -300), 3)
	if fall_t > 4.0:
		books.clear()


func live() -> bool:
	return fall_t >= 0.0 and fall_t < 4.2


func draw_obj() -> void:
	prop_img(prop, pos_x, prop_w)


func draw_used() -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/almirah.png")
	if tex == null:
		return
	var h := prop_w * tex.get_height() / tex.get_width()
	var k := clampf(fall_t / 0.55, 0.0, 1.0)
	var ang := dir * (k * k) * (PI * 0.5)
	if fall_t > 4.0:
		return
	var fade := clampf((4.0 - fall_t) / 0.8, 0.0, 1.0)
	draw_set_transform(Vector2(pos_x, fy), ang, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-prop_w * 0.5, -h, prop_w, h), false, Color(1, 1, 1, fade))
	draw_set_transform(Vector2.ZERO)
	for b in books:
		var bx: float = b["x"]
		draw_set_transform(Vector2(bx, fy - 3.0), b["r"], Vector2.ONE)
		Ink.poly(self, [Vector2(-7, -3), Vector2(7, -3), Vector2(7, 3), Vector2(-7, 3)], Color(b["c"], fade), 1.0)
		draw_set_transform(Vector2.ZERO)
