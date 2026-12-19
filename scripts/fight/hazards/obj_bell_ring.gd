extends "res://scripts/fight/hazards/obj_base.gd"
## ASSEMBLY: ring the school bell. Everyone near it (except the ringer) is stunned and hurt.

var ring_t := -1.0


func _init() -> void:
	super()
	hz_name = "SCHOOL BELL"
	pos_x = 70.0
	prop = "bell_post"
	prop_w = 40.0
	obj_name = "RING THE BELL"
	hint = "RING BELL"


func use(arena, f) -> void:
	ring_t = 0.0
	arena.shake_screen(12.0)
	arena.screen_flash(0.5, Color("fff0a0"))
	arena.fx.word(Vector2(pos_x, fy - 120.0), "TANG TANG TANG!", Color("ffd24a"), 34.0, {"life": 1.0})
	arena.fx.ring(Vector2(pos_x, fy - 80.0), Color("ffd24a"))
	Sfx.play("bell", 0.0, 0.9)
	for e in arena.field():
		if e != f and e.hittable() and absf(e.position.x - pos_x) < 190.0:
			hurt(e, 50.0, pos_x, Vector2(160, -200), 2)
			e.freeze(1.3)
			arena.stamp("DAZED!", e.position + Vector2(0, -70), Color("ffd24a"), 1.0, 10)


func _update(_arena_, d: float) -> void:
	if ring_t >= 0.0:
		ring_t += d
		if ring_t > 1.6:
			ring_t = -1.0


func _bell(rot: float) -> void:
	prop_img(prop, pos_x, prop_w, 0.0, 0.0)
	if rot != 0.0:
		for i in 3:
			var k := fmod(ring_t * 1.6 + i / 3.0, 1.0)
			Ink.ring(self, Vector2(pos_x + 8.0, fy - 78.0), 14.0 + k * 150.0, 3.0, Color(1, 0.85, 0.3, (1.0 - k) * 0.8), 1.0)


func live() -> bool:
	return ring_t >= 0.0


func draw_obj() -> void:
	_bell(0.0)


func draw_used() -> void:
	_bell(1.0 if ring_t >= 0.0 else 0.0)
