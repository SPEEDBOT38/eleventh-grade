extends "res://scripts/fight/hazards/obj_base.gd"
## CANTEEN: grab the samosa tray, heal once.


func _init() -> void:
	super()
	hz_name = "SAMOSA TRAY"
	pos_x = 566.0
	obj_name = "SAMOSA BREAK"
	hint = "EAT SAMOSA"


func use(arena, f) -> void:
	f.heal(130.0)
	arena.fx.word(f.position + Vector2(0, -90.0), "YUM!", Color("ffb040"), 32.0, {"life": 0.8})
	arena.fx.text_tag(f.position + Vector2(0, -70.0), "+130 HP", Color("60ff90"))
	arena.fx.ring(f.position + Vector2(0, -30.0), Color("60ff90"))
	Sfx.play("coin")


func draw_obj() -> void:
	# inked steel tray with a heap of samosas
	Ink.poly(self, [Vector2(pos_x - 28, fy - 12), Vector2(pos_x + 28, fy - 12), Vector2(pos_x + 22, fy - 4), Vector2(pos_x - 22, fy - 4)], Color("b8bcc8"), 1.6)
	for i in 3:
		prop_img("samosa", pos_x - 16 + i * 16, 26.0, 10.0 + (i % 2) * 6.0)
	prop_img("samosa", pos_x, 24.0, 22.0)


func draw_used() -> void:
	Ink.poly(self, [Vector2(pos_x - 28, fy - 12), Vector2(pos_x + 28, fy - 12), Vector2(pos_x + 22, fy - 4), Vector2(pos_x - 22, fy - 4)], Color("b8bcc8"), 1.6)
	for i in 4:
		Ink.dot(self, Vector2(pos_x - 12 + i * 8, fy - 13), 1.5, Color("c88a40"))
