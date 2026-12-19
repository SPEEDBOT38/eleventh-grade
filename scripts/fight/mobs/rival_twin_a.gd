extends "res://scripts/fight/mobs/rival_base.gd"
## TWIN A / TWIN B — identical twins (twin_b = same frames, tinted). POINT BEHIND feint (flinch), SWITCHEROO (tag-swap with
## the partner twin, swap places, or pop behind you), ONE-TWO rush, DOUBLE TROUBLE super. Two twins on one team: TWIN BOND.

var swap_cd := 0.0


func _init() -> void:
	id = "rival_twin_a"
	display_name = "TWIN A"
	color = Color("40b0b0")
	max_hp = 950.0
	hp = max_hp
	rival_dmg = 2.15
	walk_speed = 136.0
	ai_range = 44.0
	art = {"shirt": Color("e8f4f4"), "pants": Color("2a4a5a"), "hair_style": "spiky", "hair": Color("20303a"), "badge": Color("40b0b0")}
	taunt_lines = ["Which one am I?", "Teacher can't tell us apart.", "Dekh, peeche!"]
	intro_line = "Main A hoon. Pakka."
	win_line = "Teacher ko pata bhi nahi chalega."
	tag_line = "Switch!"
	tag_name = "SWITCH-IN"
	throw_name = "TWIN TOSS"
	perk_text = "LV8: SWITCHEROO RECHARGES 2x FASTER"
	N = {
		"jab": ["TWIN JAB", Rect2(8, -42, 26, 14), {"startup": 0.07, "dmg": 32}],
		"heavy": ["DOUBLE KICK", Rect2(4, -26, 34, 22), {"multi": 2, "multi_gap": 0.1, "dmg": 42, "active": 0.2, "startup": 0.18, "anim": "kick_high"}],
		"low": ["TWIN SWEEP", Rect2(6, -24, 30, 16)],
		"launcher": ["TWIN LAUNCH", Rect2(0, -52, 26, 42)],
		"air_light": ["AIR TWIN JAB", Rect2(4, -42, 32, 18)],
		"air_heavy": ["TWIN DIVE", Rect2(2, -36, 26, 22)],
	}


func _bonded() -> bool:
	var p = partner()
	return p != null and p.id.begins_with("rival_twin") and p.hp > 0.0


func tick(d: float) -> void:
	swap_cd = maxf(0.0, swap_cd - d * (2.0 if perk else 1.0))
	if _bonded():
		add_buff("twinbond", 0.5, {"dmg": 1.1, "speed": 1.08})


func hud_text() -> String:
	return ("TWIN BOND " if _bonded() else "") + ("" if swap_cd <= 0.0 else "SWAP %ds" % int(ceil(swap_cd)))


func puff(pos: Vector2) -> void:
	fx_sheet(pos + Vector2(0, -24), "smoke", 56.0, 0.5)


func _m_point() -> void:
	for e in arena.enemies_of(self):
		if e.state in ["idle", "walk", "crouch", "run"] and e.on_ground and not e.is_boss and not e.is_blocking(position.x):
			e.freeze(0.35)
			arena.popup("?!", e.position + Vector2(0, -e.body.y - 10), Color("ffe080"))
	arena.fx.word(position + Vector2(facing * -24.0, -50), "PEECHE!", Color("ffe080"), 22)


func _m_switch() -> void:
	if swap_cd > 0.0:
		pop("WHICH ONE?", Color("ffe080"))
		return
	swap_cd = 6.0
	var e = enemy()
	var p = partner()
	var tm = arena.teams[team]
	puff(position)
	ghost_at(position, facing, "idle", color, 0.7)
	if p != null and p.id.begins_with("rival_twin") and p.hp > 0.0 and p.state == "bench" and not is_assist and tm.active.has(self):
		arena._do_tag(tm, self, p, true)
	elif p != null and p.id.begins_with("rival_twin") and p.state in ["idle", "walk", "crouch", "jump"]:
		var x := position.x
		position.x = p.position.x
		p.position.x = x
		puff(position)
		puff(p.position)
	elif e != null:
		position.x = clampf(e.position.x - e.facing * 46.0, 30.0, 610.0)
		facing = 1 if e.position.x > position.x else -1
		invuln = maxf(invuln, 0.4)
		puff(position)


func _m_super() -> void:
	arena.cam_punch(position + Vector2(0, -40), 1.5, 0.5)
	var e = enemy()
	var p = partner()
	if p != null and p.id.begins_with("rival_twin") and p.state == "bench":
		p.enter_assist(self, "n")
	if e != null:
		ghost_at(Vector2(clampf(e.position.x + (e.position.x - position.x) * 0.5 + facing * 40.0, 30.0, 610.0), position.y), -facing, "super", color, 0.7)
	puff(position)


func choose_move(btn: String, dir: String, air: bool):
	if btn != "special":
		return normals(btn, dir, air) if btn != "taunt" else taunt_move()
	if air:
		return mk("AIR ONE-TWO", 0.12, 0.16, 0.25, 55, Rect2(0, -36, 34, 24), Vector2(200, 120), 0.4, 2, {"lunge": Vector2(220, -40), "multi": 2, "multi_gap": 0.1,
			"frames": {"wind": "sp1_wind", "strike": "sp1"}, "anim": "air_punch"})
	match dir:
		"f":
			return mk("ONE-TWO", 0.14, 0.2, 0.3, 36, Rect2(2, -40, 34, 24), Vector2(220, -100), 0.45, 2, {"lunge": Vector2(380, 0), "on_update": _damp, "multi": 2, "multi_gap": 0.1,
				"callout": "ONE-TWO!", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "anim": "punch"})
		"d":
			return mk("SWITCHEROO", 0.1, 0.0, 0.28, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "WHICH ONE?!", "anim": "cast", "frames": {"wind": "super_wind", "strike": "super_wind"},
				"on_active_start": Callable(self, "_m_switch")})
	return mk("POINT BEHIND", 0.22, 0.0, 0.3, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "ARRE, PEECHE DEKH!", "anim": "cast", "frames": {"wind": "sp2", "strike": "sp2"},
		"on_active_start": Callable(self, "_m_point")})


func super_move():
	return mk("DOUBLE TROUBLE", 0.4, 0.5, 0.45, 58, Rect2(-48, -42, 96, 34), Vector2(60, -160), 0.7, 3,
		{"multi": 4, "multi_gap": 0.11, "knockdown": true, "lunge": Vector2(300, 0), "on_update": _damp, "anim": "swing", "frames": {"wind": "super_wind", "strike": "super"},
		"tagline": "Teacher ko confuse kar diya!", "on_active_start": Callable(self, "_m_super")})


func assist(_dir: String):
	return mk("TWIN KICK", 0.12, 0.15, 0.25, 65, Rect2(4, -26, 34, 22), Vector2(240, -100), 0.4, 2,
		{"lunge": Vector2(300, 0), "on_update": _damp, "frames": {"wind": "heavy_wind", "strike": "heavy"}, "anim": "kick_high"})


func ai_think(_ai, _a):
	var e = enemy()
	if e and state in ["idle", "walk"] and arena.phase == "fight" and randf() < 0.01:
		var dd: float = absf(e.position.x - position.x)
		if swap_cd <= 0.0 and dd > 80.0 and randf() < 0.4:
			return {"held": {"down": true}, "pressed": {"special": true}}
		if dd < 120.0 and e.state in ["idle", "walk"]:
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
		{"btn": "special", "dir": "f", "min": 60.0, "max": 200.0, "w": 1.2, "tag": ["heavy", "mobility"]},
	]
