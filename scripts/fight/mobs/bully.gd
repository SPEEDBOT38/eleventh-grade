extends "res://scripts/fight/mobs/mob_base.gd"
## Bully. HAFTA SHOVE wall-splats; LUNCH MONEY steals team meter.


func _init() -> void:
	id = "bully"
	display_name = "BULLY"
	mob_hp = 1.5
	mob_dmg = 1.5
	is_mob = true
	color = Color("a04a30")
	max_hp = 450.0
	hp = max_hp
	walk_speed = 112.0
	body = Vector2(24, 54)
	ai_range = 40.0
	intro_line = "TIFFIN NIKAAL."
	win_line = "HAFTA DE DIYA KAR!"
	hurt_lines = ["ABE!", "TERI TO!", "YE KYA HAI?!"]


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return mk("DROP ELBOW", 0.1, 0.1, 0.2, 38, Rect2(4, -36, 24, 18), Vector2(90, 100), 0.3, 1, {"anim": "air_punch", "frames": {"strike": "air_light"}, "guard": "high"})
	match btn:
		"light":
			if dir == "d":
				return mk("SHIN KICK", 0.12, 0.06, 0.22, 32, Rect2(8, -22, 30, 14), Vector2(70, 0), 0.28, 1,
					{"guard": "low", "anim": "kick_low", "pose": "low", "frames": {"strike": "low"}})
			return mk("KNUCKLE POKE", 0.09, 0.05, 0.18, 34, Rect2(10, -49, 28, 14), Vector2(110, 0), 0.25, 1, {"frames": {"strike": "jab"}})
		"heavy":
			return mk("HAFTA SHOVE", 0.26, 0.1, 0.36, 60, Rect2(10, -52, 30, 20), Vector2(310, -90), 0.45, 2,
				{"anim": "swing", "wallsplat": true, "lunge": Vector2(110, 0), "on_update": _damp, "frames": {"wind": "guard2", "strike": "heavy"},
				"on_start": func(): tele(); say("HAFTA DE!", 1.0, "shout")})
		"special":
			return mk("LUNCH MONEY", 0.3, 0.1, 0.4, 36, Rect2(10, -54, 30, 20), Vector2(60, -20), 0.4, 1,
				{"anim": "cast", "frames": {"wind": "crouch", "strike": "sp1"}, "lunge": Vector2(200, 0), "on_update": _damp,
				"on_start": func(): tele(Color("ff9060")); say("TIFFIN DE!", 1.0, "shout"),
				"on_hit": func(t, _d):
					if t.team == 0 and arena.teams[0].meter > 0.0:
						arena.add_meter(0, -25.0)
						arena.fx.word(t.position + Vector2(0, -50), "-25 METER!", Color("ffd24a"), 20)
					pop("YUM.", Color("ff9060"))})
		"taunt":
			return taunt_move()
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "w": 2.0},
		{"btn": "light", "dir": "d", "tag": ["poke", "low"]},
		{"btn": "heavy", "dir": "n", "tag": "heavy", "cd": 2.0},
		{"btn": "special", "dir": "n", "tag": "heavy", "min": 20, "max": 110, "cd": 5.0},
	]
