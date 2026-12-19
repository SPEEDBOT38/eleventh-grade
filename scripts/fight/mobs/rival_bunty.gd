extends "res://scripts/fight/mobs/rival_base.gd"
## BUNTY — Kabir's ex-best-friend. Fused sutli bombs (arc, roll, pop on a timer or when you step near), patakha rows,
## constant taunting (which feeds Kabir). Counter: stay away from the fuse, jump the patakha row, punish the long startup.

const TAUNTS := ["still crying, Kabir?", "remember Class 6? I do.", "Kabir! hey Kabir! ...nothing. just Kabir.", "you were funnier when we were friends.", "roast yourself, I'll wait."]
var taunt_t := 4.0
var bombs := 0


func _init() -> void:
	id = "rival_bunty"
	display_name = "BUNTY"
	color = Color("d0303a")
	max_hp = 900.0
	rival_dmg = 1.9
	hp = max_hp
	walk_speed = 124.0
	ai_range = 80.0
	art = {"shirt": Color("e8d8c8"), "pants": Color("3a2a2a"), "hair_style": "spiky", "hair": Color("3a1a1a"), "blazer": Color("8a2030"), "fist": Color("c68a5a")}
	taunt_lines = TAUNTS
	intro_line = "Kabir! Miss me? ...nahi? Theek hai."
	win_line = "Bunty bole toh bole. Haar gaya, Kabir."
	tag_line = "Entry maar di!"
	tag_name = "FIRECRACKER ENTRY"
	throw_name = "LAD-LAD LADI"
	perk_text = "LV8: BOMBS HIT 20% HARDER"
	N = {
		"jab": ["FIRECRACKER JAB", Rect2(6, -42, 24, 16)],
		"heavy": ["SUTLI SMASH", Rect2(4, -34, 28, 26), {"on_hit": func(t, _d): blast(t.position + Vector2(0, -22), 22.0, 30.0, null, "SMASH POP", false)}],
		"low": ["FLOOR PATAKHA", Rect2(6, -14, 26, 14)],
		"launcher": ["ANAR UPPERCUT", Rect2(2, -62, 28, 46)],
		"air_light": ["AIR JAB", Rect2(4, -48, 30, 18)],
		"air_heavy": ["SUTLI DIVE", Rect2(0, -32, 24, 26)],
	}


func tick(d: float) -> void:
	hud_cache = "FUSES %d" % bombs if bombs > 0 else ""
	taunt_t -= d
	if taunt_t > 0.0 or state not in ["idle", "walk"] or arena.phase != "fight":
		return
	var rage := false
	for e in arena.enemies_of(self):
		if e.id == "rage":
			rage = true
	taunt_t = randf_range(5.0, 7.5) if rage else randf_range(12.0, 16.0)
	arena.taunt(self)
	say(TAUNTS.pick_random(), 2.2)


var hud_cache := ""


func hud_text() -> String:
	return hud_cache


func _bm() -> float:
	return 1.2 if perk else 1.0


## Fused bomb: arcs, rolls, pops on timer or when an enemy walks within prox. Spawned at forward-relative offset `off`.
func lob(off: Vector2, v: Vector2, fuse: float, dmg: float, rad := 52.0, prox := 28.0) -> void:
	if bombs >= 3:
		return
	var p = bolt(off, v, 0.0, {"size": Vector2(14, 16), "shape": "none", "life": fuse, "hits_left": 0, "gravity": 0.0, "clash": false,
		"draw_fn": Callable(self, "_draw_bomb"), "process_fn": Callable(self, "_bomb_tick"), "on_expire": Callable(self, "_bomb_boom")})
	p.set_meta("dmg", dmg * _bm())
	p.set_meta("rad", rad)
	p.set_meta("prox", prox)
	bombs += 1


func _bomb_tick(p, d: float) -> void:
	var fy: float = arena.FLOOR_Y - 6.0
	if p.position.y < fy or p.vel.y < 0.0:
		p.vel.y += 760.0 * d
	if p.position.y >= fy:
		p.position.y = fy
		p.vel.y = -p.vel.y * 0.35 if p.vel.y > 90.0 else 0.0
		p.vel.x *= 0.8
	if p.t > 0.3:
		for e in arena.enemies_of(self):
			if e.hittable() and absf(e.position.x - p.position.x) < float(p.get_meta("prox")) and absf(e.position.y - p.position.y) < 44.0:
				p.kill()
				return


func _bomb_boom(p) -> void:
	bombs = maxi(0, bombs - 1)
	blast(p.position, float(p.get_meta("dmg")), float(p.get_meta("rad")), p, "SUTLI BLAST", true)


func _draw_bomb(p) -> void:
	var tex := Sprites.image("res://assets/props/sutli_bomb.png")
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if tex != null:
		p.draw_set_transform(Vector2.ZERO, p.t * 9.0 if p.vel.length() > 40.0 else 0.0, Vector2.ONE)
		p.draw_texture_rect(tex, Rect2(-7, -10, 14, 20), false, Color(1, 0.55, 0.5) if p.life < 0.5 and int(p.t * 16.0) % 2 == 0 else Color.WHITE)
		p.draw_set_transform(Vector2.ZERO)
	if int(p.t * 12.0) % 2 == 0:
		Ink.krackle(p, Vector2(0, -12), 3.0, 3, Color("ffe060"), int(p.t * 12.0))


func _draw_cracker(p) -> void:  # patakha = a mini rope-wrapped sutli bomb (same prop art as the big one), fuse spark on top
	var tex := Sprites.image("res://assets/props/sutli_bomb.png")
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if tex != null:
		p.draw_set_transform(Vector2.ZERO, p.t * 14.0, Vector2.ONE)
		p.draw_texture_rect(tex, Rect2(-4.5, -6.5, 9, 13), false)
		p.draw_set_transform(Vector2.ZERO)
	else:
		Ink.capsule(p, Vector2(-4, 0), Vector2(4, 0), 2.6, 2.6, Color("e0302a"), 1.2)
	if int(p.t * 12.0) % 2 == 0:
		Ink.krackle(p, Vector2(0, -9), 3.0, 3, Color("ffe060"), int(p.t * 12.0))


func _cracker_pop(p, _t = null, _d = 0.0) -> void:
	fx_sheet(p.position + Vector2(0, -4), "explosion", 30.0, 0.35)
	Sfx.play("blast", -10.0)


func _m_row() -> void:
	for i in 3:
		var p = bolt(Vector2(16 + i * 17, -4), Vector2(185, 0), 24.0 * _bm(), {"size": Vector2(10, 8), "shape": "none", "life": 1.2, "hits_left": 1, "tier": 1,
			"kb": Vector2(110, -110), "extra": {"guard": "low"}, "draw_fn": Callable(self, "_draw_cracker"),
			"on_hit": func(pp, _t, _dd): _cracker_pop(pp), "on_expire": Callable(self, "_cracker_pop")})


func choose_move(btn: String, dir: String, air: bool):
	if btn != "special":
		return normals(btn, dir, air) if btn != "taunt" else taunt_move()
	if air:
		return mk("SUTLI DROP", 0.2, 0.0, 0.3, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "BOMB!", "frames": {"wind": "sp1_wind", "strike": "sp1"},
			"on_active_start": func(): lob(Vector2(16, -30), Vector2(150, 140), 1.0, 65.0)})
	match dir:
		"f":
			return mk("PATAKHA ROW", 0.28, 0.0, 0.4, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "PATAKHA ROW!", "anim": "cast",
				"frames": {"wind": "crouch", "strike": "low"}, "on_active_start": Callable(self, "_m_row")})
		"d":
			return mk("LIGHT THE FUSE", 0.3, 0.0, 0.4, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "JALAA DE!", "anim": "cast",
				"frames": {"wind": "sp2", "strike": "sp2"}, "on_active_start": func(): lob(Vector2(26, -4), Vector2.ZERO, 1.7, 85.0, 62.0, 34.0)})
	return mk("SUTLI BOMB", 0.26, 0.0, 0.4, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "SUTLI BOMB!", "frames": {"wind": "sp1_wind", "strike": "sp1"},
		"on_active_start": func(): lob(Vector2(18, -44), Vector2(250, -270), 1.3, 70.0)})


func _sup_start() -> void:
	set_meta("rain", 0.0)
	arena.cam_punch(position + Vector2(0, -50), 1.4, 0.5)


func _sup_rain(d: float) -> void:
	if move_t < 0.5:
		return
	set_meta("rain", float(get_meta("rain", 0.0)) + d)
	if float(get_meta("rain")) >= 0.2:
		set_meta("rain", 0.0)
		var e = enemy()
		var tx := clampf((e.position.x if e else 320.0) + randf_range(-110.0, 110.0), 24.0, 616.0)
		bombs = 0
		lob(world_off(Vector2(tx, arena.FLOOR_Y - 190.0)), Vector2(0, 40), 0.9, 40.0, 46.0, 22.0)


func _sup_end() -> void:
	var e = enemy()
	if e and arena:
		blast(Vector2(e.position.x, arena.FLOOR_Y - 14.0), 90.0 * _bm(), 70.0, null, "DIWALI BLAST", true)


func super_move():
	return mk("DIWALI BLOWOUT", 0.5, 2.4, 0.5, 0, Rect2(), Vector2.ZERO, 0, 3,
		{"armor": 5, "anim": "cast", "frames": {"wind": "super_wind", "strike": "super"}, "tagline": "Bunty bole toh bole... Diwali aaj hi hai!",
		"on_active_start": Callable(self, "_sup_start"), "on_update": Callable(self, "_sup_rain"), "on_end": Callable(self, "_sup_end")})


func assist(_dir: String):
	return mk("SUTLI TOSS", 0.2, 0.0, 0.35, 0, Rect2(), Vector2.ZERO, 0, 0, {"frames": {"wind": "sp1_wind", "strike": "sp1"},
		"on_active_start": func(): lob(Vector2(18, -44), Vector2(280, -260), 1.0, 70.0)})


func ai_moves() -> Array:
	var ok := func(f): return f.bombs < 3
	return [
		{"btn": "light", "dir": "n", "tag": "poke"},
		{"btn": "light", "dir": "d", "tag": "low"},
		{"btn": "heavy", "dir": "n", "tag": "heavy"},
		{"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]},
		{"btn": "light", "dir": "n", "air": true, "tag": "poke"},
		{"btn": "heavy", "dir": "n", "air": true, "tag": "heavy"},
		{"btn": "special", "dir": "n", "min": 90.0, "max": 380.0, "w": 1.5, "tag": "zone", "need": ok},
		{"btn": "special", "dir": "f", "min": 50.0, "max": 260.0, "w": 1.2, "tag": "zone"},
		{"btn": "special", "dir": "d", "min": 40.0, "max": 140.0, "w": 0.6, "tag": "zone", "need": ok},
	]
