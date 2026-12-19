extends "res://scripts/fight/mobs/rival_base.gd"
## MONITOR — register slams, ruler smacks. NAME ON THE BOARD marks you ("named": +20% damage taken for 5 s, your name
## scribbled in chalk over your head). Counter: don't trade while named; the cast is slow, punish it.


func _init() -> void:
	id = "rival_monitor"
	display_name = "MONITOR"
	color = Color("40a070")
	max_hp = 940.0
	hp = max_hp
	rival_dmg = 1.2
	walk_speed = 106.0
	ai_range = 62.0
	art = {"shirt": Color("e8f0e0"), "pants": Color("2a4a3a"), "glasses": true, "badge": Color("ffd24a"), "hair_style": "flat", "blazer": Color("40a070")}
	taunt_lines = ["Silence! I'm taking names.", "Late again? Naam likh diya.", "Detention. Aaj hi."]
	intro_line = "Sab chup! Naam board pe likh dunga."
	win_line = "Naam likh diya. Detention. Aaj hi."
	tag_line = "Register kholo!"
	tag_name = "MONITOR ENTRY"
	throw_name = "DETENTION"
	perk_text = "LV8: NAMED LASTS 7s"
	N = {
		"jab": ["RULER SMACK", Rect2(8, -54, 34, 16)],
		"heavy": ["REGISTER SLAM", Rect2(4, -38, 30, 28)],
		"low": ["RULER SWEEP", Rect2(6, -22, 32, 14)],
		"launcher": ["SILENCE!", Rect2(0, -64, 28, 50)],
		"air_light": ["AIR SMACK", Rect2(4, -54, 36, 18)],
		"air_heavy": ["REGISTER DIVE", Rect2(0, -46, 24, 32)],
	}


func name_target(e) -> void:
	var secs := 7.0 if perk else 5.0
	var fresh: bool = not e.has_buff("named")
	e.add_buff("named", secs, {"def": 1.2})
	arena.stamp("NAMED!", e.position + Vector2(0, -80), Color("ffffff"), 1.2, 12)
	if not fresh:
		return
	arena.add_fx({"life": secs, "pos": e.position, "draw": func(c, _ev, k):
		if not is_instance_valid(e) or not e.has_buff("named"):
			return
		var p: Vector2 = e.position + Vector2(0, -e.body.y - 16)
		var nm: String = e.display_name.substr(0, 9)
		var w := Art.text_width(nm, 8) + 12.0
		Ink.poly(c, [Vector2(p.x - w / 2.0, p.y - 10), Vector2(p.x + w / 2.0 + 3, p.y - 10), Vector2(p.x + w / 2.0, p.y + 6), Vector2(p.x - w / 2.0 - 3, p.y + 6)], Art.BOARD, 1.4)
		Art.text(c, p + Vector2(0, 1), nm, 8, Color(1, 1, 0.95, 1.0 - maxf(0.0, k - 0.8) * 5.0), 1, 0)
		Ink.stroke(c, [Vector2(p.x - w / 2.0 + 3, p.y + 5), Vector2(p.x, p.y + 6), Vector2(p.x + w / 2.0 - 3, p.y + 5)], 1.5, 0.8, Color(1, 1, 0.9, 0.85))})


func _m_name() -> void:
	var e = enemy()
	if e:
		name_target(e)


func _m_reg() -> void:
	bolt(Vector2(16, -40), Vector2(320, -40), 55.0, {"size": Vector2(18, 20), "shape": "none", "life": 1.4, "gravity": 220.0, "tier": 2, "draw_fn": prop_fn("register", 18, 21, 16.0)})


func _m_sup() -> void:
	arena.cam_punch(position + Vector2(facing * 40.0, -50), 1.5, 0.5)
	for e in arena.enemies_of(self):
		if e.state not in ["bench", "leaving", "tag_in"] and not e.is_boss:
			e.freeze(0.9)
		if e.state != "bench":
			name_target(e)


func _m_slam() -> void:
	arena.shake_screen(9.0)
	fx_sheet(position + Vector2(facing * 60.0, -14), "chalk", 80.0, 0.5)


func choose_move(btn: String, dir: String, air: bool):
	if btn != "special":
		return normals(btn, dir, air) if btn != "taunt" else taunt_move()
	if dir == "f" or air:
		return mk("REGISTER THROW", 0.22, 0.0, 0.35, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "ATTENDANCE!", "frames": {"wind": "sp1_wind", "strike": "sp1"},
			"on_active_start": Callable(self, "_m_reg")})
	return mk("NAME ON THE BOARD", 0.5, 0.0, 0.4, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "NAME ON THE BOARD!", "anim": "cast",
		"frames": {"wind": "sp1_wind", "strike": "sp2"}, "on_active_start": Callable(self, "_m_name")})


func super_move():
	return mk("DISCIPLINE!", 0.5, 0.12, 0.5, 80, Rect2(0, -72, 96, 72), Vector2(160, -240), 0.8, 3,
		{"knockdown": true, "multi": 2, "multi_gap": 0.1, "lunge": Vector2(150, 0), "anim": "swing", "frames": {"wind": "super_wind", "strike": "super"},
		"tagline": "Sab chup! Sabka naam board pe!", "on_start": Callable(self, "_m_sup"), "on_active_start": Callable(self, "_m_slam"), "on_update": _damp})


func assist(_dir: String):
	return mk("NOTE YOUR NAME", 0.3, 0.0, 0.3, 0, Rect2(), Vector2.ZERO, 0, 0, {"frames": {"wind": "sp1_wind", "strike": "sp2"}, "on_active_start": func():
		_m_name()
		_m_reg()})


func ai_think(_ai, _a):
	var e = enemy()
	if e and not e.has_buff("named") and state in ["idle", "walk"] and absf(e.position.x - position.x) < 220.0 and randf() < 0.012:
		return {"held": {}, "pressed": {"special": true}}
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke"},
		{"btn": "light", "dir": "d", "tag": "low"},
		{"btn": "heavy", "dir": "n", "tag": "heavy"},
		{"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]},
		{"btn": "light", "dir": "n", "air": true, "tag": "poke"},
		{"btn": "heavy", "dir": "n", "air": true, "tag": "heavy"},
		{"btn": "special", "dir": "f", "min": 90.0, "max": 360.0, "w": 1.2, "tag": "zone"},
	]
