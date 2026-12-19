extends "res://scripts/fight/mobs/mob_base.gd"
## Minion kit: ANSWER SHEET GOLEM. Its hits "grade" you: red-pen debuff (def x1.15, speed x0.85) with red marks.


func _init() -> void:
	id = "answer_golem"
	display_name = "ANSWER GOLEM"
	color = Color("e0e0d0")
	max_hp = 300.0
	body = Vector2(30, 56)
	walk_speed = 72.0
	ai_range = 38.0
	is_mob = true
	intro_line = "0/100."
	win_line = "FAIL."
	hurt_lines = ["PAPER CUT!", "RE-EVALUATION!"]


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return mk("SHEET DROP", 0.1, 0.1, 0.2, 36, Rect2(4, -38, 26, 20), Vector2(90, 90), 0.28, 1, {"anim": "air_kick", "guard": "high"})
	match btn:
		"light":
			if dir == "d":
				return mk("STAPLE KICK", 0.14, 0.06, 0.26, 32, Rect2(8, -18, 28, 14), Vector2(60, 0), 0.28, 1,
					{"guard": "low", "anim": "kick_low", "pose": "low", "frames": {"strike": "low"}})
			return mk("SHEET SLAP", 0.2, 0.07, 0.3, 40, Rect2(10, -48, 34, 16), Vector2(140, -40), 0.3, 1, {"frames": {"strike": "jab"}})
		"heavy":
			return mk("STAPLER BASH", 0.34, 0.1, 0.45, 70, Rect2(10, -60, 32, 36), Vector2(220, -100), 0.45, 2,
				{"anim": "swing", "knockdown": true, "frames": {"strike": "heavy"}, "on_start": func(): tele(Color("ff4040"))})
		"special":
			return mk("RED PEN", 0.3, 0.08, 0.4, 24, Rect2(10, -48, 30, 20), Vector2(60, 0), 0.3, 1,
				{"anim": "cast", "frames": {"strike": "sp1"}, "on_start": func(): tele(Color("ff4040")); say("RE-DO!", 1.0, "shout")})
		"taunt":
			return taunt_move()
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "w": 2.0},
		{"btn": "light", "dir": "d", "tag": ["poke", "low"]},
		{"btn": "heavy", "dir": "n", "tag": "heavy", "cd": 2.0},
		{"btn": "special", "dir": "n", "tag": "heavy", "cd": 4.0},
	]


func on_hit_landed(def, _dmg: float, _mv: Dictionary) -> void:
	if def == null or def.has_buff("red_pen"):
		return
	def.add_buff("red_pen", 6.0, {"def": 1.15, "speed": 0.85})
	arena.callout("GRADED: -2 MARKS!", Color("ff4040"), 0.8)
	arena.fx.stamp(def, "-2", Color("e0302a"), 20)
	arena.add_fx({"life": 6.0, "draw": _mark_draw.bind(def)})


func _mark_draw(c, _fx, k: float, def) -> void:
	if not is_instance_valid(def) or not def.has_buff("red_pen"):
		return
	var u: float = def.unit
	var base: Vector2 = def.position
	var marks := [Vector2(-10, -58), Vector2(9, -40), Vector2(-5, -22)]
	var txt := ["X", "-2", "0/5"]
	for i in 3:
		Art.text(c, base + marks[i] * u * 0.8 + Vector2(0, sin(k * 40.0 + i) * 0.6), txt[i], 8, Color("ff2020"), 1, 1)
	c.draw_line(base + Vector2(-14, -80) * u * 0.8, base + Vector2(14, -86) * u * 0.8, Color("ff2020"), 2.0)
