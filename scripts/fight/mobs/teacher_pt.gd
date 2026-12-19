extends "res://scripts/fight/mobs/mob_base.gd"
## PT sir. WHISTLE freezes nearby players 0.5s (red edge flash). DRILL KICK, STICK SWAT. Everyone's trauma.


func _init() -> void:
	id = "teacher_pt"
	display_name = "PT SIR"
	mob_hp = 1.9
	mob_dmg = 1.8
	is_mob = true
	color = Color("e08040")
	max_hp = 600.0
	hp = max_hp
	walk_speed = 110.0
	body = Vector2(24, 56)
	ai_range = 48.0
	intro_line = "SAVDHAAN! VISHRAAM!"
	win_line = "TEN ROUNDS OF THE GROUND!"
	hurt_lines = ["ABE SAWDHAN!", "FIT INDIA!", "TWENTY PUSH-UPS!"]


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return null
	match btn:
		"light":
			if dir == "d":
				return mk("DRILL KICK", 0.2, 0.08, 0.34, 55, Rect2(8, -12, 34, 14), Vector2(200, -60), 0.4, 2,
					{"guard": "low", "anim": "kick_low", "pose": "low", "lunge": Vector2(140, 0), "on_update": _damp, "frames": {"strike": "low"},
					"on_start": func(): tele()})
			return mk("STICK SWAT", 0.1, 0.06, 0.2, 38, Rect2(12, -50, 38, 12), Vector2(110, 0), 0.26, 1, {"frames": {"strike": "jab"}})
		"heavy":
			return mk("STICK SLAM", 0.34, 0.1, 0.45, 70, Rect2(14, -70, 30, 40), Vector2(240, -100), 0.45, 2,
				{"anim": "swing", "guard": "high", "frames": {"wind": "guard2", "strike": "heavy"}, "on_start": func(): tele(Color("ff7030"))})
		"special":
			return mk("WHISTLE", 0.5, 0.05, 0.45, 0, Rect2(), Vector2.ZERO, 0, 0,
				{"anim": "cast", "callout": "PHEEEEE!", "frames": {"strike": "sp1"}, "on_start": func(): tele(Color("ff4040")),
				"on_active_start": func():
					var any := false
					for e in arena.enemies_of(self):
						if absf(e.position.x - position.x) < 220.0 and e.state not in ["tag_in", "leaving", "ko", "bench"]:
							e.freeze(0.5)
							if e.team == 0:
								any = true
					if any:
						arena.red_edge = 0.6
					arena.fx.ring(position + Vector2(0, -60), Color("ff4040"))
					arena.fx.word(position + Vector2(30 * facing, -80), "PHEEEE!", Color("ff4040"), 26, {"dir": facing})})
		"taunt":
			return taunt_move()
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "w": 2.0},
		{"btn": "light", "dir": "d", "tag": ["heavy", "low"], "min": 20, "max": 90, "cd": 3.0},
		{"btn": "heavy", "dir": "n", "tag": "heavy", "cd": 2.5},
		{"btn": "special", "dir": "n", "tag": "heavy", "min": 0, "max": 200, "cd": 8.0, "w": 2.0},
	]
