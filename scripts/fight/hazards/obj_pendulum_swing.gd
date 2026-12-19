extends "res://scripts/fight/hazards/obj_base.gd"
## PHYSICS LAB: grab the rope and swing across the room, kicking whoever is in the way.

var swing_t := -1.0
var swing_dir := 1
var hit_done := false


func _init() -> void:
	super()
	hz_name = "ROPE SWING"
	pos_x = 84.0
	obj_name = "ROPE SWING"
	hint = "SWING!"


func use(arena, f) -> void:
	swing_t = 0.0
	swing_dir = dir_to_foe(f)
	hit_done = false
	f.vel = Vector2(560.0 * swing_dir, -250.0)
	f.on_ground = false
	f.invuln = maxf(f.invuln, 0.7)
	arena.fx.word(Vector2(pos_x, fy - 80.0), "WHEEE!", Color("a0d0ff"), 32.0, {"life": 0.8})
	Sfx.play("whoosh", -2.0, 0.6)


func _update(arena, d: float) -> void:
	if swing_t < 0.0:
		return
	swing_t += d
	if not hit_done and user != null and is_instance_valid(user) and swing_t < 0.8:
		for e in foes_of(user):
			if absf(e.position.x - user.position.x) < 40.0 and absf(e.position.y - user.position.y) < 70.0:
				hit_done = true
				hurt(e, 80.0, user.position.x - swing_dir * 30.0, Vector2(280 * swing_dir, -240), 3)
				arena.fx.hit(e.position + Vector2(0, -30.0), 3, Color("a0d0ff"), {"dir": swing_dir, "word": "KICK!"})
				arena.shake_screen(6.0)
	if swing_t > 1.4:
		swing_t = -1.0


func _rope(ang: float) -> void:
	var top := Vector2(pos_x, -10.0)
	var tip := top + Vector2(sin(ang), cos(ang)) * (fy - 70.0)
	Ink.stroke(self, [top, top.lerp(tip, 0.5) + Vector2(cos(ang) * 2, 0), tip], 5.0, 5.0, Ink.INK)
	Ink.stroke(self, [top, top.lerp(tip, 0.5) + Vector2(cos(ang) * 2, 0), tip], 2.6, 2.6, Color("c8a060"))
	Ink.poly(self, [tip + Vector2(-9, 0), tip + Vector2(9, 0), tip + Vector2(7, 8), tip + Vector2(-7, 8)], Color("8a5a2a"), 1.4)


func live() -> bool:
	return true


func draw_obj() -> void:
	_rope(sin(t * 1.6) * 0.06)
	Ink.poly(self, [Vector2(pos_x - 16, -12), Vector2(pos_x + 16, -12), Vector2(pos_x + 6, -4), Vector2(pos_x - 6, -4)], Color("6a6a7c"), 1.4)


func draw_used() -> void:
	if swing_t >= 0.0:
		_rope(swing_dir * sin(minf(swing_t, 1.4) / 1.4 * PI) * 0.9 * -1.0)
	else:
		_rope(0.0)
