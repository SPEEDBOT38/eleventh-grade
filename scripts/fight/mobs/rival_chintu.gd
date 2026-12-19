extends "res://scripts/fight/mobs/rival_base.gd"
## CHINTU — Bunty's partner. Long tiffin flails, LID FRISBEE (goes out and comes back: two hits), ROTI KHA LE (interruptible
## self-heal, 14 s cooldown: punish the chewing), TIFFIN TOWER super.

var roti_cd := 0.0
var lid_out := false


func _init() -> void:
	id = "rival_chintu"
	display_name = "CHINTU"
	color = Color("e0a030")
	max_hp = 980.0
	rival_dmg = 1.9
	hp = max_hp
	walk_speed = 104.0
	body = Vector2(26, 54)
	ai_range = 55.0
	art = {"shirt": Color("f0e0b0"), "pants": Color("4a3a2a"), "wide": 1.2, "hair_style": "side", "fist": Color("c68a5a"), "badge": Color("e0a030")}
	taunt_lines = ["Tiffin mein kya hai? Tera haar.", "Ruk, pehle khaana khaa lun.", "Bunty ne bola, toh maine kiya."]
	intro_line = "Bunty ne bola tha ladne ko. Maine tiffin le liya."
	win_line = "Lunch break khatam. Tum bhi."
	tag_line = "Dabba aa gaya!"
	tag_name = "TIFFIN ENTRY"
	tag_box = Rect2(-10, -50, 60, 46)
	throw_name = "DABBA SLAM"
	perk_text = "LV8: ROTI HEALS +50%"
	N = {
		"jab": ["TIFFIN JAB", Rect2(8, -42, 32, 16), {"dmg": 38}],
		"heavy": ["TIFFIN FLAIL", Rect2(-4, -48, 58, 30), {"multi": 2, "multi_gap": 0.12, "dmg": 46, "active": 0.22, "startup": 0.22}],
		"low": ["TIFFIN SWEEP", Rect2(6, -20, 34, 16)],
		"launcher": ["TIFFIN LIFT", Rect2(0, -64, 32, 48)],
		"air_light": ["AIR TIFFIN", Rect2(4, -48, 36, 18)],
		"air_heavy": ["TIFFIN DROP", Rect2(-4, -52, 30, 42)],
	}


func tick(d: float) -> void:
	roti_cd = maxf(0.0, roti_cd - d)


func hud_text() -> String:
	return "ROTI READY" if roti_cd <= 0.0 else "ROTI %ds" % int(ceil(roti_cd))


func _lid_tick(p, _d: float) -> void:
	p.vel.x = float(p.get_meta("fd")) * 360.0 * cos(p.t * PI / 1.4)


func _lid_end(_p) -> void:
	lid_out = false


func _m_lid() -> void:
	if lid_out:
		return
	lid_out = true
	var p = bolt(Vector2(18, -36), Vector2(360, 0), 38.0, {"size": Vector2(22, 18), "shape": "none", "life": 1.4, "hits_left": 2, "multi_gap": 0.5, "tier": 1,
		"kb": Vector2(60, -40), "draw_fn": prop_fn("tiffin_lid", 24, 19, 22.0), "process_fn": Callable(self, "_lid_tick"), "on_expire": Callable(self, "_lid_end")})
	p.set_meta("fd", float(facing))


func _m_roti() -> void:
	if roti_cd > 0.0:
		pop("NO ROTI LEFT", Color("ff9090"))
		return
	roti_cd = 14.0
	var amt := 85.0 * (1.5 if perk else 1.0)
	heal(amt)
	pop("+%d ROTI" % int(amt), Color("80ff90"))
	fx_prop(position + Vector2(0, -60), "paratha", 22.0, 0.9, 26.0)


func _m_tower() -> void:
	set_meta("lids", 0.0)
	arena.shake_screen(10.0)
	arena.cam_punch(position + Vector2(facing * 40.0, -50), 1.4, 0.5)


func _m_rain(d: float) -> void:
	if move_t < 0.5 or move_t > 1.3:
		return
	set_meta("lids", float(get_meta("lids", 0.0)) + d)
	if float(get_meta("lids")) >= 0.16:
		set_meta("lids", 0.0)
		var e = enemy()
		var ex: float = e.position.x if e else position.x + facing * 80.0
		var wp := Vector2(clampf(ex + randf_range(-50.0, 50.0), 20.0, 620.0), arena.FLOOR_Y - 190.0)
		bolt(world_off(wp), Vector2(0, 160), 34.0, {"gravity": 500.0, "size": Vector2(18, 14), "shape": "none", "life": 2.0, "tier": 2, "kb": Vector2(60, -90),
			"draw_fn": prop_fn("tiffin_lid", 22, 18, 14.0)})


func _spin_fx(_d: float) -> void:
	if int(move_t * 30.0) % 3 == 0 and arena:
		arena.fx.smear(position + Vector2(-34 * facing, -30), position + Vector2(34 * facing, -34), Color(0.8, 0.85, 0.9, 0.6), 7.0)


func choose_move(btn: String, dir: String, air: bool):
	if btn != "special":
		return normals(btn, dir, air) if btn != "taunt" else taunt_move()
	if air:
		return mk("LID DROP", 0.2, 0.0, 0.3, 0, Rect2(), Vector2.ZERO, 0, 0, {"frames": {"wind": "sp1_wind", "strike": "sp1"}, "on_active_start": func():
			bolt(Vector2(16, -30), Vector2(220, 160), 36.0, {"size": Vector2(20, 16), "shape": "none", "life": 1.0, "gravity": 300.0, "draw_fn": prop_fn("tiffin_lid", 22, 18, 20.0)})})
	match dir:
		"f":
			return mk("LID FRISBEE", 0.22, 0.0, 0.35, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "LID FRISBEE!", "frames": {"wind": "sp1_wind", "strike": "sp1"},
				"on_active_start": Callable(self, "_m_lid")})
		"d":
			return mk("ROTI KHA LE", 0.5, 0.0, 0.3, 0, Rect2(), Vector2.ZERO, 0, 0, {"callout": "ROTI KHA LE!", "anim": "cast", "frames": {"wind": "super_wind", "strike": "super_wind"},
				"on_active_start": Callable(self, "_m_roti")})
	return mk("DABBA SPIN", 0.18, 0.4, 0.38, 36, Rect2(-42, -50, 90, 34), Vector2(200, -100), 0.4, 2,
		{"multi": 3, "multi_gap": 0.11, "armor": 1, "callout": "DABBA SPIN!", "anim": "spin", "frames": {"wind": "heavy_wind", "strike": "heavy"}, "on_active": Callable(self, "_spin_fx")})


func super_move():
	return mk("TIFFIN TOWER", 0.5, 0.15, 0.5, 110, Rect2(0, -100, 78, 100), Vector2(120, -300), 0.8, 3,
		{"knockdown": true, "anim": "overhead", "frames": {"wind": "super_wind", "strike": "super"}, "tagline": "Chintu ka chakkar, dabbon ka pahaad!",
		"on_active_start": Callable(self, "_m_tower"), "on_update": Callable(self, "_m_rain")})


func assist(_dir: String):
	return mk("TIFFIN FLAIL (ASSIST)", 0.2, 0.2, 0.3, 60, Rect2(-4, -48, 58, 30), Vector2(230, -80), 0.4, 2,
		{"multi": 2, "multi_gap": 0.12, "frames": {"wind": "heavy_wind", "strike": "heavy"}})


func ai_think(_ai, _a):
	var e = enemy()
	if e and roti_cd <= 0.0 and hp < max_hp * 0.65 and state in ["idle", "walk"] and absf(e.position.x - position.x) > 110.0 and randf() < 0.04:
		return {"held": {"down": true}, "pressed": {"special": true}}
	return null


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke"},
		{"btn": "light", "dir": "d", "tag": "low"},
		{"btn": "heavy", "dir": "n", "min": 20.0, "max": 100.0, "tag": "heavy"},
		{"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]},
		{"btn": "light", "dir": "n", "air": true, "tag": "poke"},
		{"btn": "heavy", "dir": "n", "air": true, "tag": "heavy"},
		{"btn": "special", "dir": "n", "min": 0.0, "max": 70.0, "w": 1.0, "tag": ["heavy", "reversal"]},
		{"btn": "special", "dir": "f", "min": 90.0, "max": 360.0, "w": 1.4, "tag": "zone", "need": func(f): return not f.lid_out},
	]
