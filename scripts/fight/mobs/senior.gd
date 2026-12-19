extends "res://scripts/fight/mobs/mob_base.gd"
## Senior batch. Big. Slow. "Dadagiri": huge slap, body drop.


func _init() -> void:
	id = "senior"
	display_name = "SENIOR"
	mob_hp = 2.0
	mob_dmg = 2.2
	is_mob = true
	color = Color("8a6a4a")
	max_hp = 600.0
	hp = max_hp
	walk_speed = 85.0
	body = Vector2(26, 58)
	ai_range = 44.0
	intro_line = "ABE JUNIOR, IDHAR AA."
	win_line = "DADAGIRI CHALU RAHEGI!"
	hurt_lines = ["TU JAANTA HAI MAIN KAUN?", "BHAI LOG AAO!", "ISKI TO..."]


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return mk("KNEE DROP", 0.1, 0.12, 0.2, 40, Rect2(4, -40, 22, 20), Vector2(90, 120), 0.3, 1, {"anim": "air_kick", "guard": "high"})
	match btn:
		"light":
			if dir == "d":
				return mk("BOOT", 0.14, 0.06, 0.24, 32, Rect2(8, -20, 30, 14), Vector2(70, 0), 0.28, 1,
					{"guard": "low", "anim": "kick_low", "pose": "low", "frames": {"strike": "low"}})
			return mk("CUFF", 0.11, 0.06, 0.24, 36, Rect2(12, -52, 26, 16), Vector2(120, 0), 0.3, 1, {"frames": {"strike": "jab"}})
		"heavy":
			return mk("DADAGIRI SLAP", 0.42, 0.1, 0.5, 70, Rect2(10, -66, 36, 22), Vector2(300, -90), 0.5, 2,
				{"anim": "swing", "armor": 1, "wallsplat": true, "frames": {"strike": "heavy"}, "guard": "high",
				"on_start": func(): tele(Color("ff5a30")); say("DADAGIRI!", 1.0, "shout"),
				"on_active_start": func(): arena.fx.word(position + Vector2(40 * facing, -70), "THAPPAD!", Color("ffb040"), 26, {"dir": facing}); arena.shake_screen(3.0)})
		"special":
			return mk("SIT-ON-YOU", 0.34, 0.4, 0.5, 80, Rect2(-16, -42, 46, 46), Vector2(110, -200), 0.5, 2,
				{"anim": "cast", "frames": {"wind": "sp1", "strike": "sit"}, "lunge": Vector2(150, -330), "knockdown": true, "guard": "high",
				"on_start": func(): tele(Color("ff5a30")); say("BAITH JAA!", 1.0, "shout"),
				"on_update": func(_d): if on_ground and move_t > 0.4: arena.fx.dust(position, 8, 0); arena.fx.shockwave(position); arena.shake_screen(4.0); _end_move()})
		"taunt":
			return taunt_move()
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "w": 2.0},
		{"btn": "light", "dir": "d", "tag": ["poke", "low"]},
		{"btn": "heavy", "dir": "n", "tag": "heavy", "cd": 2.5},
		{"btn": "special", "dir": "n", "tag": "heavy", "min": 30, "max": 90, "cd": 5.0},
	]
