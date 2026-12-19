extends "res://scripts/fight/mobs/mob_base.gd"
## Maths teacher. CHALK THROW sniper shots, POINTER poke, "SILENCE!" short freeze cone.


func _init() -> void:
	id = "teacher_maths"
	display_name = "MATHS MA'AM"
	mob_hp = 1.7
	mob_dmg = 1.4
	is_mob = true
	color = Color("806050")
	max_hp = 550.0
	hp = max_hp
	walk_speed = 90.0
	body = Vector2(24, 54)
	ai_range = 140.0
	intro_line = "HOMEWORK KIDHAR HAI?"
	win_line = "SEE ME AFTER CLASS."
	hurt_lines = ["SHOW YOUR WORKING!", "DISCIPLINE!", "TAKE OUT A SHEET!"]


func chalk(off: Vector2, v: Vector2, dmg: float, o := {}) -> void:
	var d := {"sprite": "chalk", "size": Vector2(16, 6), "gravity": 60.0, "tier": 1, "life": 1.6}
	d.merge(o, true)
	bolt(off, v, dmg, d)


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return null
	match btn:
		"light":
			if dir == "d":
				return mk("CHALK THROW", 0.26, 0.0, 0.5, 0, Rect2(), Vector2.ZERO, 0, 0,
					{"anim": "cast", "frames": {"wind": "crouch", "strike": "heavy"}, "on_start": func(): tele(),
					"on_active_start": func(): chalk(Vector2(31, -26), Vector2(480, -25), 40.0, {"kb": Vector2(140, -40), "hitstun": 0.32})})
			return mk("POINTER", 0.12, 0.06, 0.22, 36, Rect2(10, -50, 36, 12), Vector2(110, 0), 0.26, 1, {"frames": {"strike": "jab"}})
		"heavy":
			return mk("CHALK VOLLEY", 0.3, 0.0, 0.55, 0, Rect2(), Vector2.ZERO, 0, 0,
				{"anim": "cast", "frames": {"wind": "crouch", "strike": "heavy"}, "on_start": func(): tele(),
				"on_active_start": func():
					chalk(Vector2(31, -26), Vector2(460, -25), 30.0)
					chalk(Vector2(31, -26), Vector2(400, -90), 30.0, {"gravity": 200.0})})
		"special":
			return mk("SILENCE!", 0.45, 0.1, 0.55, 12, Rect2(0, -66, 96, 66), Vector2(40, 0), 0.3, 1,
				{"anim": "cast", "frames": {"strike": "sp1"}, "callout": "SILENCE!", "on_start": func(): tele(Color("ff5050")); say("SILENCE!!", 1.2, "shout"),
				"on_active_start": func(): arena.fx.ring(position + Vector2(40 * facing, -50), Color("fff0c0")),
				"on_hit": func(t, _d):
					t.freeze(0.4)
					pop("SHHHH!", Color("fff0c0"))})
		"taunt":
			return taunt_move()
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "min": 0, "max": 56, "w": 2.0},
		{"btn": "light", "dir": "d", "tag": "poke", "min": 70, "max": 340, "cd": 1.4, "w": 2.0},
		{"btn": "heavy", "dir": "n", "tag": "heavy", "min": 90, "max": 340, "cd": 3.5},
		{"btn": "special", "dir": "n", "tag": "heavy", "min": 0, "max": 110, "cd": 6.0},
	]
