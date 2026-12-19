extends "res://scripts/fight/fighter.gd"
## CIRCUIT — unlockable partner. No powers. Infinite loyalty. Everything is a hug, a shove, or a "bhai" pat.
## Huge HP, slow, armored. Passive BHAI IS WATCHING: 15% less damage while his partner is KO'd or under 30% HP.
## Hitboxes are matched to the sprite hands (hand units * draw_scale 1.2). --hitboxes draws them.

const PINK := Color(1.0, 0.45, 0.6)
const PAT_WORDS := ["bhai!", "arre bhai!", "sorry bhai!", "apna hi hai!"]

var hug_t := 0.0
var watching := false
var perk := false
var perk_told := false
var said_phase := ""


func _init() -> void:
	id = "circuit"
	display_name = "CIRCUIT"
	color = Color("5fb07a")
	max_hp = 1000.0
	hp = max_hp
	walk_speed = 82.0
	jump_vel = -310.0
	body = Vector2(34, 54)
	ai_range = 48.0
	art = {"shirt": Color("c8473a"), "pants": Color("2f3a52"), "wide": 1.4, "hair_style": "spiky", "hair": Color("231a1a"), "fist": Color("c68a5a")}


func setup_arena(_a) -> void:
	perk = Game.has_method("char_level") and Game.char_level("circuit") >= 8


func hud_text() -> String:
	return "BHAI IS WATCHING (-%d%% DMG)" % (20 if perk else 10) if watching else "LOYALTY: INFINITE"


func _damp(d: float) -> void:
	vel.x = move_toward(vel.x, 0.0, 700.0 * d)


## Passive: partner down or under 30% HP -> take less damage.
func _partner_in_need() -> bool:
	if arena == null:
		return false
	for m in arena.teams[team].members:
		if m != self and (m.hp <= 0.0 or m.hp < m.max_hp * 0.3):
			return true
	return false


func get_defense_mult() -> float:
	var m := super.get_defense_mult()
	return m * ((0.8 if perk else 0.9) if watching else 1.0)


# ---------------------------------------------------------------- fx
func hearts(at: Vector2, n := 4) -> void:  ## the heart prop, floating up and fading
	for i in n:
		var ox := randf_range(-14.0, 14.0)
		var life := randf_range(0.7, 1.1)
		var sz := randf_range(7.0, 11.0)
		arena.add_fx({"life": life, "pos": at, "draw": func(c, e, k):
			var tex: Texture2D = Sprites.image("res://assets/props/heart.png")
			if tex == null:
				return
			var q: Vector2 = e["pos"] + Vector2(ox + sin(k * 9.0 + ox) * 2.0, -k * 30.0)
			var s2: float = sz * (0.6 + 0.4 * minf(1.0, k * 6.0))
			c.draw_texture_rect(tex, Rect2(q - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), false, Color(1, 1, 1, 1.0 - k * k))})


func sparkle(at: Vector2, n := 5) -> void:
	for i in n:
		var o := Vector2(randf_range(-26.0, 26.0), randf_range(-26.0, 20.0))
		var s := randf_range(3.0, 6.0)
		arena.add_fx({"life": randf_range(0.4, 0.7), "pos": at + o, "draw": func(c, e, k):
			var q: Vector2 = e["pos"]
			var r: float = maxf(0.6, s * (1.0 - k))
			var col := Color(1.0, 0.95, 0.6, 1.0 - k * 0.6)
			c.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r * 1.6), q + Vector2(r * 0.4, -r * 0.4), q + Vector2(r * 1.6, 0), q + Vector2(r * 0.4, r * 0.4),
				q + Vector2(0, r * 1.6), q + Vector2(-r * 0.4, r * 0.4), q + Vector2(-r * 1.6, 0), q + Vector2(-r * 0.4, -r * 0.4)]), col)})


func say(text: String, col := Color.WHITE) -> void:
	arena.fx.word(position + Vector2(0, -110), text, col, 20, {"kind": "display"})


# ---------------------------------------------------------------- moves
func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR PAT", 0.08, 0.08, 0.16, 38, Rect2(4, -66, 30, 26), Vector2(100, 120), 0.3, 1, {"guard": "high"})
			if dir == "d":
				return mk("ARRE BHAI TRIP", 0.1, 0.06, 0.18, 34, Rect2(8, -34, 38, 24), Vector2(80, 0), 0.28, 1,
					{"pose": "low", "guard": "low", "anim": "kick_low"})
			return mk("BHAI PAT", 0.09, 0.05, 0.16, 38, Rect2(10, -58, 34, 20), Vector2(110, 0), 0.3, 1,
				{"frames": {"wind": "", "strike": "jab"}, "on_hit": func(t, _d):
					arena.fx.text_tag(t.position + Vector2(0, -80), PAT_WORDS.pick_random(), color)})
		"heavy":
			if air:
				return mk("FLYING HUG", 0.13, 0.12, 0.22, 85, Rect2(0, -58, 52, 44), Vector2(100, 240), 0.42, 2,
					{"guard": "high", "on_hit": func(_t, _d): hearts(position + Vector2(facing * 20.0, -60.0), 2)})
			if dir == "u":
				return mk("BHAI BELLY", 0.17, 0.08, 0.36, 75, Rect2(0, -48, 40, 44), Vector2(40, -430), 0.6, 2,
					{"launch": true, "knockdown": true, "pose": "high", "anim": "uppercut", "frames": {"wind": "crouch", "strike": "launcher"},
					"on_active_start": func(): arena.fx.dust(position + Vector2(facing * 30.0, -4.0), 4, facing)})
			if dir == "d":
				return mk("ARRE BHAI SWEEP", 0.2, 0.08, 0.38, 65, Rect2(6, -34, 56, 28), Vector2(160, -60), 0.42, 2,
					{"pose": "low", "guard": "low", "knockdown": true, "anim": "sweep"})
			return mk("BHAI SHOVE", 0.2, 0.08, 0.34, 95, Rect2(6, -58, 50, 32), Vector2(320, -80), 0.5, 2,
				{"lunge": Vector2(120, 0), "on_update": _damp, "wallsplat": true, "armor": 1,
				"on_hit": func(t, _d): arena.fx.text_tag(t.position + Vector2(0, -80), "BHAI SHOVE!", color)})
		"special":
			match dir:
				"d":
					return mk("CHAI BREAK", 0.2, 0.0, 0.6, 0, Rect2(), Vector2.ZERO, 0, 0,
						{"frames": {"wind": "sp2_wind", "strike": "sp2"}, "anim": "cast", "callout": "CHAI PEELO, BHAI.", "on_active_start": func():
							heal(80.0)
							arena.add_meter(team, 30.0)
							hearts(position + Vector2(0, -50), 3)
							sparkle(position + Vector2(0, -60), 3)
							var p = partner()
							if p:
								p.heal(40.0 if not perk else 80.0)})
				"b":
					return mk("ARRE GALE LAG JA", 0.15, 0.0, 0.5, 0, Rect2(), Vector2.ZERO, 0, 0,
						{"frames": {"wind": "sp3", "strike": "sp3"}, "anim": "cast", "callout": "AA, GALE LAG JA!", "on_active_start": func():
							hearts(position + Vector2(facing * 20.0, -60.0), 4)
							var e = enemy()
							if e and absf(e.position.x - position.x) < 120.0:
								e.freeze(0.5)
								arena.fx.text_tag(e.position + Vector2(0, -90), "awkward...", Color.WHITE)})
				"u":
					return mk("MERE BHAI KE LIYE", 0.2, 0.0, 0.45, 0, Rect2(), Vector2.ZERO, 0, 0,
						{"frames": {"wind": "sp4", "strike": "sp4"}, "anim": "cast", "callout": "MERE BHAI KE LIYE!", "on_active_start": func():
							var p = partner()
							var tgt = p if p else self
							tgt.add_buff("bhai", 8.0, {"dmg": 1.15, "def": 0.85, "regen": 6.0})
							hearts(tgt.position + Vector2(0, -50), 4)
							sparkle(tgt.position + Vector2(0, -60), 5)
							arena.fx.text_tag(tgt.position + Vector2(0, -90), "BHAI POWER", PINK)})
				_:
					return mk("BHAI KE LIYE", 0.25, 0.5, 0.38, 90, Rect2(0, -58, 56, 56), Vector2(280, -100), 0.5, 2,
						{"frames": {"wind": "sp1_wind", "strike": "sp1"}, "armor": 3, "lunge": Vector2(360, 0), "callout": "BHAI KE LIYE!", "on_update": _damp,
						"wallsplat": true, "pose": "high", "anim": "shoulder"})
		"taunt":
			var t := taunt_move()
			t["on_start"] = func():
				arena.taunt(self)
				hearts(position + Vector2(0, -60), 2)
			return t
	return null


func throw_move(back: bool):
	return mk("BHAI KA PYAAR" if back else "BEAR HUG", 6.0 / 60.0, 0.05, 0.45, 100.0, Rect2(-2, -54, 46, 50), Vector2(150, -200), 0.6, 2,
		{"throw": true, "unblockable": true, "knockdown": true, "hard": true, "back": back, "anim": "grab", "pose": "high",
		"frames": {"wind": "", "strike": "grab"}, "on_hit": func(_t, _d):
			heal(30.0)
			hearts(position + Vector2(facing * 20.0, -50.0), 3),
		"on_update": func(_d):
			if move != null and move_t > 0.14:
				move["frames"] = {"wind": "", "strike": "toss"}})


func super_move():
	return mk("JAADU KI JHAPPI", 0.45, 0.3, 0.8, 270, Rect2(-4, -66, 62, 66), Vector2(40, -60), 0.5, 3,
		{"frames": {"wind": "super_wind", "strike": "super"}, "anim": "cast", "callout": "JAADU KI JHAPPI!", "armor": 99, "pose": "high",
		"multi": 3, "multi_gap": 0.1, "knockdown": true, "tagline": "Ek jhappi, sab dard barabar. Bhai hai na.",
		"on_active_start": func():
			hug_t = 1.2
			hearts(position + Vector2(0, -40), 8)
			sparkle(position + Vector2(facing * 20.0, -50.0), 6)
			arena.shake_screen(6.0),
		"on_hit": func(t, _d):
			var p = partner()
			if p:
				p.heal(60.0)
				hearts(p.position + Vector2(0, -50), 2)
			heal(25.0)
			hearts(t.position + Vector2(0, -50), 2)
			arena.cam_punch(position + Vector2(facing * 30.0, -50.0), 1.5, 0.3),
		"on_update": func(_d):
			if move != null and move_t > 0.78 and not move.get("_thumb", false):
				move["_thumb"] = true
				move["frames"] = {"wind": "super_wind", "strike": "super2"}
				sparkle(position + Vector2(facing * 20.0, -70.0), 8)
				arena.fx.word(position + Vector2(0, -120), "SAB BADHIYA!", Color("ffd24a"), 22)})


func assist(_dir: String):
	return mk("BHAI SHOVE (ASSIST)", 0.2, 0.1, 0.3, 70, Rect2(6, -58, 50, 32), Vector2(260, -100), 0.5, 2,
		{"lunge": Vector2(240, 0), "on_update": _damp, "on_start": func():
			var p = partner()
			if p:
				p.heal(30.0)
				hearts(p.position + Vector2(0, -50), 3)})


func tag_in_move():
	return mk("ENTRY WITH A HUG", 0.0, 0.14, 0.25, 70, Rect2(-8, -60, 72, 60), Vector2(200, -120), 0.5, 2,
		{"armor": 1, "frames": {"wind": "", "strike": "tagin"}, "anim": "kick_high", "on_start": func():
			arena.callout("CIRCUIT: Bhai ki entry, full pyaar!", color, 0.8)
			hearts(position + Vector2(0, -50), 3)})


func auto_combo() -> Array:
	return [
		{"btn": "light", "dir": "n"},
		{"btn": "light", "dir": "n"},
		{"btn": "heavy", "dir": "u", "launch": true},
		{"btn": "light", "dir": "n", "air": true, "jc": true},
		{"btn": "light", "dir": "n", "air": true},
		{"btn": "heavy", "dir": "n", "air": true, "extra": {"bounce": true}},
	]


func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "min": 0, "max": 56, "w": 2.0, "tag": "poke"},
		{"btn": "light", "dir": "d", "min": 0, "max": 58, "w": 1.2, "tag": "low"},
		{"btn": "light", "dir": "n", "air": true, "min": 0, "max": 70, "w": 1.0, "tag": "poke"},
		{"btn": "heavy", "dir": "n", "min": 20, "max": 70, "w": 1.6, "tag": "heavy"},
		{"btn": "heavy", "dir": "u", "min": 0, "max": 50, "w": 1.2, "tag": "launcher"},
		{"btn": "heavy", "dir": "d", "min": 20, "max": 80, "w": 0.8, "tag": "low"},
		{"btn": "heavy", "dir": "n", "air": true, "min": 0, "max": 80, "w": 1.0, "tag": "overhead"},
		{"btn": "special", "dir": "n", "min": 60, "max": 230, "w": 1.4, "tag": "zone"},
		{"btn": "special", "dir": "d", "min": 150, "max": 600, "w": 0.7, "need": func(f): return f.hp < f.max_hp * 0.75, "tag": "zone"},
		{"btn": "special", "dir": "b", "min": 0, "max": 60, "w": 0.4, "tag": "reversal"},
		{"btn": "special", "dir": "u", "min": 100, "max": 600, "w": 0.6, "need": func(f): return f.partner() != null and not f.partner().has_buff("bhai"), "tag": "zone"},
	]


func on_hit_landed(def, _dmg: float, _mv: Dictionary) -> void:
	if randf() < 0.3:
		hearts(position + Vector2(facing * 20.0, -60.0), 1)
	arena.fx.dust(def.position + Vector2(0, -4), 2, facing)


func on_ko() -> void:
	arena.fx.text_tag(position + Vector2(0, -90), "bhai... tu sambhal lena", Color.WHITE)


## dev: --force=btn:dir[:air] (or super / throw) makes this fighter spam that move when it is free (screenshots).
func _force() -> void:
	var spec := str(Game.cli.get("force", ""))
	if move != null and Game.cli.has("shotat") and move_t >= float(Game.cli["shotat"]) and not has_meta("shot_done"):
		set_meta("shot_done", true)  # --shotat=SECS_INTO_MOVE: screenshot mid-move (windowed runs are ~1 fps under load)
		await get_tree().process_frame
		await get_tree().process_frame
		Game._shot()
		get_tree().quit()
	if spec == "" or move != null or state not in ["idle", "walk", "crouch", "jump"] or arena.phase != "fight":
		return
	var p := spec.split(":")
	var mv = null
	if p[0] == "super":
		mv = super_move()
		if mv != null:
			mv["super"] = true
	elif p[0] == "throw":
		mv = throw_move(false)
	else:
		mv = choose_move(p[0], p[1] if p.size() > 1 else "n", p.size() > 2)
	if mv != null:
		start_move(mv)


func char_process(d: float) -> void:
	_force()
	hug_t = maxf(0.0, hug_t - d)
	var w := _partner_in_need()
	if w and not watching:
		arena.callout("BHAI IS WATCHING", color, 1.0)
		sparkle(position + Vector2(0, -60), 5)
	watching = w
	if perk and not perk_told:
		perk_told = true
		arena.callout("PERK: BHAI KA DIL (-25% DMG, BIGGER CHAI)", color, 1.4)
	if arena.phase != said_phase:
		said_phase = arena.phase
		if said_phase == "intro":
			say("Apun aa gaya, bhai!", color)
		elif said_phase == "end" and arena.winner == team:
			say("Dekha? Pyaar se jeet!", Color("ffd24a"))
	if watching and int(anim_t * 60.0) % 18 == 0:
		hearts(position + Vector2(0, -80), 1)


func draw_extra() -> void:
	if arena == null:
		return
	if watching and state != "ko":
		var p := 0.5 + 0.5 * sin(anim_t * 4.0)
		draw_arc(Vector2(0, -38), 46.0 + p * 3.0, 0, TAU, 28, Color(PINK, 0.25 + 0.15 * p), 2.0)
	if hug_t > 0.0:
		draw_arc(Vector2(0, -38), 44.0 * (1.2 - hug_t) / 1.2 + 10.0, 0, TAU, 28, Color(PINK, hug_t), 3.0)
	if Game.cli.has("hitboxes"):
		if move != null:
			var r: Rect2 = move.get("hitbox", Rect2())
			if r.size != Vector2.ZERO:
				var x := r.position.x if facing > 0 else -r.position.x - r.size.x
				draw_rect(Rect2(x, r.position.y, r.size.x, r.size.y), Color(1, 0.9, 0.1, 0.8 if move_active() else 0.25), false, 1.0)
		draw_rect(Rect2(-body.x / 2.0 / unit, -body.y / unit, body.x / unit, body.y / unit), Color(0.2, 0.8, 1.0, 0.6), false, 1.0)
