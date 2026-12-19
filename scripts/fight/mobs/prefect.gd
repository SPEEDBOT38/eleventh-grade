extends "res://scripts/fight/mobs/mob_base.gd"
## Prefect. Badge. NAME WRITE puts you in the book (def/speed debuff). WHISTLE calls ONE junior.
var called := false


func _init() -> void:
	id = "prefect"
	display_name = "PREFECT"
	mob_hp = 1.3
	mob_dmg = 1.0
	is_mob = true
	color = Color("c04040")
	max_hp = 420.0
	hp = max_hp
	walk_speed = 105.0
	body = Vector2(22, 50)
	ai_range = 36.0
	intro_line = "NAME? CLASS? ROLL NO?"
	win_line = "SEE YOU IN PRINCIPAL'S OFFICE."
	hurt_lines = ["I'LL NOTE THAT!", "THIS IS ON RECORD!", "BADGE KA RESPECT KARO!"]


func choose_move(btn: String, dir: String, air: bool):
	if air:
		return mk("BADGE DROP", 0.1, 0.1, 0.18, 30, Rect2(4, -34, 20, 16), Vector2(90, 40), 0.28, 1, {"anim": "air_punch", "guard": "high"})
	match btn:
		"light":
			if dir == "d":
				return mk("SHIN TAP", 0.12, 0.06, 0.2, 26, Rect2(8, -18, 22, 12), Vector2(60, 0), 0.25, 1,
					{"guard": "low", "anim": "kick_low", "pose": "low", "frames": {"strike": "low"}})
			return mk("CLIPBOARD", 0.09, 0.05, 0.18, 30, Rect2(10, -48, 26, 14), Vector2(100, 0), 0.25, 1, {"frames": {"strike": "jab"}})
		"heavy":
			return mk("CLIPBOARD SMACK", 0.24, 0.1, 0.32, 55, Rect2(10, -55, 28, 18), Vector2(190, -60), 0.38, 2,
				{"anim": "swing", "frames": {"wind": "guard2", "strike": "heavy"}, "on_start": func(): tele()})
		"special":
			if dir == "d" and not called:
				return mk("WHISTLE", 0.5, 0.05, 0.4, 0, Rect2(), Vector2.ZERO, 0, 0,
					{"anim": "cast", "callout": "PHEEEE! JUNIOR, IDHAR AAO!", "frames": {"wind": "crouch", "strike": "sp1"},
					"on_active_start": _call_junior})
			return mk("NAME WRITE", 0.26, 0.06, 0.36, 24, Rect2(8, -54, 24, 16), Vector2(60, 0), 0.3, 1,
				{"anim": "cast", "frames": {"strike": "sp1"}, "on_start": func(): tele(Color("ff5050")),
				"on_hit": func(t, _d):
					t.add_buff("named", 5.0, {"def": 1.15, "speed": 0.9})
					arena.fx.stamp(t, "NAME NOTED", Color("e0302a"), 18)
					pop("NAME LIKH DIYA!", Color("ff8080"))})
		"taunt":
			return taunt_move()
	return null


func _call_junior() -> void:
	if called or arena == null:
		return
	called = true
	var x := 600.0 if position.x > 320.0 else 40.0
	var j = arena.add_fighter(team, "junior", Vector2(x, arena.FLOOR_Y), true)
	if j:
		arena.fx.dust(j.position, 8, 0)
		arena.fx.word(j.position + Vector2(0, -40), "AAYA!", Color("7ac0e0"), 22)
		j.say("PREFECT BHAIYA!", 1.4, "shout")


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke", "w": 2.0},
		{"btn": "light", "dir": "d", "tag": ["poke", "low"]},
		{"btn": "heavy", "dir": "n", "tag": "heavy"},
		{"btn": "special", "dir": "n", "tag": "heavy", "cd": 3.0},
		{"btn": "special", "dir": "d", "tag": "heavy", "min": 0, "max": 400, "w": 3.0,
			"need": func(f): return not f.called and f.arena.teams[f.team].active.size() < 4},
	]
