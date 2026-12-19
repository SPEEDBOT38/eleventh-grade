extends "res://scripts/fight/fighter.gd"
## KABIR "RAGE ISSUES". Charges = Game.state.insults (persistent, max 20). Every insult is ammo.
## Palm-blast moves cost charges; at 0 charges they fizzle into a comic puff of smoke ("PHUSS").
## Hand anchors (units): jab 27,-46  jab2 28,-43  low 25,-14  heavy 38,-40  launcher 23,-40  sweep 25,-25  air_heavy 20,-12
## sp1 29,-45  sp2 26,-45  sp3 20,-3  sp4(taunt) 24,-42  super 21,-41  tagin 24,-8.

const Ink = preload("res://scripts/art/ink.gd")
const FIRE := Color("ff8a2a")
const GLOW := Color("ffd070")

var _storm_n := 0
var _storm_t := 0.0
var _ai_beg := 0.0
var _trickle := 0.0
var _said_intro := false
var _said_win := false
var _perk_said := false

var charges: int:
	get:
		return int(Game.state.get("insults", 0))
	set(v):
		Game.state["insults"] = clampi(v, 0, 20)


func _init() -> void:
	id = "rage"
	display_name = "KABIR"
	max_hp = 1050.0
	hp = max_hp
	if charges < 4:  # never start a fight empty-handed (set here so the HUD's first frame is right)
		charges = 4
	color = Color("ff7a2a")
	walk_speed = 135.0
	ai_range = 50.0
	art = {"shirt": Color("d8c8a8"), "pants": Color("3a3a48"), "hair": Color("c8501a"), "hair_style": "spiky",
		"blazer": Color("3a2a26"), "badge": Color("ff7a2a")}


func setup_arena(_a) -> void:
	if charges < 4:  # balance: never start a fight empty-handed
		charges = 4
	if not Game.event.is_connected(_on_game_event):
		Game.event.connect(_on_game_event)


func _on_game_event(ev: String, data: Dictionary) -> void:
	if ev == "insult" and data.get("target", "") == "rage" and arena != null and is_instance_valid(self) and state != "ko":
		gain(1)


func gain(n: int) -> void:
	if charges >= 20:
		return
	charges += n
	if arena:
		arena.popup("+%d INSULT" % n, anchor_world("head") + Vector2(0, -16), GLOW)
		arena.fx.krackle(anchor_world("hand_f"), 14.0, FIRE)


func on_insulted(_by) -> void:
	gain(2)


func _perk() -> bool:  ## lv8 perk: SLOW BURN - below 3 insults he stews and gains one every 5 s
	return Game.has_method("char_level") and Game.char_level("rage") >= 8


func hud_text() -> String:  ## tally marks, groups of five
	var s := ""
	for i in charges:
		s += "|"
		if i % 5 == 4:
			s += "/ "
	return "INSULTS %d  %s" % [charges, s]


func char_process(d: float) -> void:
	if charges < 3 and state in ["idle", "walk"]:  # slow burn (balance: base kit, 4 s; lv8 perk 2.5 s)
		_trickle += d
		if _trickle >= (2.5 if _perk() else 4.0):
			_trickle = 0.0
			gain(1)
			if not _perk_said and arena:
				_perk_said = true
				arena.callout("SLOW BURN: STEWING...", color, 0.9)
	if arena:
		if arena.phase == "intro" and not _said_intro and state != "bench":
			_said_intro = true
			arena.callout("KABIR: Roast karo mujhe. Main taiyaar hoon!", color, 1.2)
		elif arena.phase == "end" and not _said_win and team == arena.winner:
			_said_win = true
			arena.callout("KABIR: Gussa? Nahi. Ye toh budget hai.", color, 1.4)


## Charged moves carry "weak": their zero-charge fallback. can_afford swaps the move in place when charges run short.
func can_afford(mv: Dictionary) -> bool:
	var c: int = int(mv.get("charge", 0))
	if c > 0:
		if charges < c:
			if mv.has("weak"):
				var w: Dictionary = mv["weak"]
				mv.clear()
				mv.merge(w)
				return true
			return false
		charges -= c
		if arena:
			arena.popup("-%d" % c, anchor_world("head") + Vector2(0, -8), Color("ffaa66"))
	return true


func _slow(rate: float) -> Callable:
	return func(d): vel.x = move_toward(vel.x, 0.0, rate * d)


# ---------------------------------------------------------------- fx helpers
## Play an 8-frame fx sheet (assets/fx/<name>_1..8.png) on twos at world pos, bottom-centred.
func _sheet(name: String, pos: Vector2, w: float, life := 0.5) -> void:
	if arena:
		arena.add_fx({"life": life, "pos": pos, "w": w, "sheet": name, "draw": _sheet_draw})


func _sheet_draw(c, e, k: float) -> void:
	var i := clampi(int(floorf(k * 4.0) * 2.0) + 1, 1, 8)
	var tex := Sprites.image("res://assets/fx/%s_%d.png" % [e["sheet"], i])
	if tex == null:
		return
	var w: float = e["w"]
	var h: float = w * tex.get_size().y / maxf(tex.get_size().x, 1.0)
	var p: Vector2 = e["pos"]
	c.draw_texture_rect(tex, Rect2(p.x - w * 0.5, p.y - h * 0.75, w, h), false, Color(1, 1, 1, 1.0 - maxf(0.0, k - 0.8) * 5.0))


func _boom(pos: Vector2, w := 70.0) -> void:
	if arena == null:
		return
	_sheet("explosion", pos, w * 0.65, 0.5)  # ponytail: one knob shrinks every Kabir boom
	arena.fx.ring(pos, FIRE)
	Sfx.play("blast", -6.0)


func _boom_at(p) -> void:
	if arena and is_instance_valid(p):
		_boom(p.position, 60.0)
		arena.shake_screen(4.0)


func _blast_fx() -> void:
	var h := anchor_world("hand_f")
	_boom(h + Vector2(facing * 8, 4), 56.0)
	arena.spark(h, 2, Color("ffb050"), facing)
	arena.shake_screen(2.0)


func _phuss() -> void:
	var h := anchor_world("hand_f")
	_sheet("smoke", h + Vector2(facing * 6, 6), 44.0, 0.6)
	arena.fx.word(h + Vector2(0, -22), "PHUSS...", Color("b8b0a8"), 20, {"life": 0.8})


# ---------------------------------------------------------------- normals
func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR JAB", 0.05, 0.08, 0.13, 32, Rect2(4, -49, 22, 16), Vector2(90, 40), 0.3, 1, {"anim": "air_punch", "guard": "high", "frames": {"strike": "air_light"}})
			match dir:
				"d":
					return mk("LOW KICK", 0.06, 0.06, 0.13, 30, Rect2(8, -20, 20, 14), Vector2(80, 0), 0.25, 1, {"pose": "low", "guard": "low", "anim": "kick_low", "frames": {"strike": "low"}})
				"f":
					var weak := mk("FIZZLE PALM", 0.08, 0.06, 0.2, 24, Rect2(10, -50, 24, 16), Vector2(110, -20), 0.3, 1, {"frames": {"strike": "jab2"}, "on_active_start": _phuss})
					return _w(mk("PALM BLAST", 0.08, 0.08, 0.2, 55, Rect2(10, -50, 26, 18), Vector2(240, -60), 0.4, 2,
						{"charge": 1, "frames": {"strike": "jab2"}, "lunge": Vector2(260, 0), "on_update": _slow(900.0), "spark_color": Color("ffb050"), "on_active_start": _blast_fx}), weak)
			return mk("JAB", 0.07, 0.05, 0.11, 30, Rect2(8, -53, 22, 14), Vector2(80, 0), 0.22, 1, {"frames": {"strike": "jab"}})
		"heavy":
			if air:
				return _w(mk("AIR BLAST", 0.1, 0.1, 0.2, 85, Rect2(0, -26, 30, 28), Vector2(140, 220), 0.4, 2, {"charge": 1, "anim": "air_slam", "guard": "high", "frames": {"strike": "air_heavy"}, "spark_color": Color("ffb050"), "on_active_start": _blast_fx}),
					mk("AIR SMASH", 0.1, 0.1, 0.2, 55, Rect2(0, -26, 26, 28), Vector2(110, 180), 0.35, 2, {"anim": "air_slam", "guard": "high", "frames": {"strike": "air_heavy"}}))
			match dir:
				"u":
					return _w(mk("ROCKET UPPER", 0.1, 0.08, 0.3, 80, Rect2(6, -70, 26, 46), Vector2(50, -430), 0.6, 2, {"charge": 1, "pose": "high", "launch": true, "knockdown": true, "frames": {"wind": "crouch", "strike": "launcher"}, "spark_color": Color("ffb050"), "on_active_start": _blast_fx}),
						mk("HEADBUTT UPPER", 0.1, 0.08, 0.3, 55, Rect2(6, -68, 24, 42), Vector2(40, -400), 0.5, 2, {"pose": "high", "launch": true, "frames": {"wind": "crouch", "strike": "launcher"}, "on_active_start": _phuss}))
				"d":
					return mk("SCORCH SLIDE", 0.12, 0.1, 0.26, 62, Rect2(8, -26, 28, 22), Vector2(200, -200), 0.45, 2,
						{"pose": "low", "guard": "low", "anim": "sweep", "frames": {"wind": "crouch", "strike": "sweep"}, "lunge": Vector2(200, 0), "on_update": _slow(700.0), "knockdown": true, "spark_color": Color("ffb050")})
			return _w(mk("EXPLOSIVE PALM", 0.12, 0.1, 0.26, 95, Rect2(10, -52, 34, 24), Vector2(320, -80), 0.5, 2,
				{"charge": 1, "anim": "cross", "frames": {"wind": "heavy_wind", "strike": "heavy"}, "lunge": Vector2(200, 0), "on_update": _slow(700.0), "wallsplat": true, "spark_color": Color("ffb050"), "on_active_start": _blast_fx}),
				mk("SHOVE", 0.12, 0.08, 0.26, 60, Rect2(10, -52, 30, 22), Vector2(180, -40), 0.35, 1, {"anim": "cross", "frames": {"wind": "heavy_wind", "strike": "heavy"}, "on_active_start": _phuss}))
		"special":
			return _special(dir, air)
		"taunt":
			return mk("ROAST ME", 0.1, 0.45, 0.2, 0, Rect2(), Vector2.ZERO, 0, 0, {"frames": {"wind": "sp4", "strike": "sp4"}, "on_start": _beg})
	return null


func _w(strong: Dictionary, weak: Dictionary) -> Dictionary:
	strong["weak"] = weak
	return strong


func _beg() -> void:
	arena.taunt(self)
	gain(1)
	arena.callout("ROAST ME, COWARDS!", color, 0.9)
	arena.fx.word(anchor_world("head") + Vector2(0, -20), "ROAST ME!", FIRE, 22)
	if randf() < 0.5:
		gain(1)


func ai_moves() -> Array:
	var has := func(f): return f.charges >= 1
	return [
		{"btn": "light", "dir": "n", "w": 2.0}, {"btn": "light", "dir": "d", "tag": "low"},
		{"btn": "light", "dir": "f", "tag": "poke", "need": has},
		{"btn": "heavy", "dir": "n", "need": has}, {"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]},
		{"btn": "heavy", "dir": "d", "tag": "low"},
		{"btn": "special", "dir": "n", "tag": "zone", "need": func(f): return f.charges >= 2},
		{"btn": "special", "dir": "f", "tag": "zone", "need": func(f): return f.charges >= 2},
		{"btn": "special", "dir": "d", "tag": "heavy", "need": func(f): return f.charges >= 2},
		{"btn": "special", "dir": "u", "tag": ["reversal", "antiair"], "need": func(f): return f.charges >= 3},
	]


# ---------------------------------------------------------------- specials
func _special(dir: String, air: bool):
	match dir:
		"u":  # FATHER'S DAY: invincible rising blast uppercut
			return mk("FATHER'S DAY", 0.1, 0.14, 0.4, 130, Rect2(0, -86, 36, 82), Vector2(60, -470), 0.7, 3,
				{"charge": 3, "invuln": 0.55, "pose": "high", "launch": true, "knockdown": true, "anim": "uppercut", "frames": {"wind": "sp2_wind", "strike": "sp2"},
				"lunge": Vector2(60, -360), "callout": "FATHER'S DAY!", "spark_color": Color("ffd070"), "on_active_start": _fathers_day})
		"f":
			return mk("HOWITZER", 0.2, 0.02, 0.3, 0, Rect2(), Vector2.ZERO, 0, 2,
				{"charge": 2, "callout": "SUTLI BOMB!", "frames": {"wind": "crouch", "strike": "tagin"}, "on_active_start": _howitzer})
		"d":  # GROUND BLAST: shockwave along the floor
			if air:
				return null
			return mk("GROUND BLAST", 0.22, 0.02, 0.4, 0, Rect2(), Vector2.ZERO, 0, 2,
				{"charge": 2, "callout": "GROUND BLAST!", "pose": "low", "frames": {"wind": "sp3", "strike": "sp3"}, "on_active_start": _ground_blast})
	# LAST WORD: blast scaling with charges spent (up to 5); weak puff at 0
	var n: int = mini(charges, 5)
	var mv := mk("LAST WORD", 0.18, 0.02, 0.32, 0, Rect2(), Vector2.ZERO, 0, 2,
		{"callout": "LAST WORD!" if n > 0 else "...WORD.", "charge": n, "frames": {"wind": "sp1_wind", "strike": "sp1"}})
	mv["on_active_start"] = _last_word.bind(n)
	return mv


func _last_word(n: int) -> void:
	var h := anchor_world("hand_f")
	if n == 0:
		_phuss()
		shoot({"vel": Vector2(200, 0), "size": Vector2(10, 10), "dmg": 12.0, "kb": Vector2(80, -20), "hitstun": 0.2, "tier": 1, "life": 0.3, "sprite": "blast", "color": Color("b8b0a8"), "offset": Vector2(29, -45)})
		return
	var s := 14.0 + n * 6.0
	arena.shake_screen(2.0 + n)
	arena.cam_punch(position + Vector2(facing * 30, -40), 1.15 + 0.04 * n, 0.25)
	_sheet("fire", h + Vector2(facing * 10, 4), 20.0 + n * 5.0, 0.35)
	var p = shoot({"vel": Vector2(360 + n * 20, 0), "size": Vector2(s, s), "dmg": 40.0 + n * 18.0, "kb": Vector2(260, -100), "hitstun": 0.4 + n * 0.04,
		"tier": 1 + mini(2, n / 2), "life": 1.4, "sprite": "blast", "color": FIRE, "knockdown": n >= 4, "offset": Vector2(29, -45),
		"extra": {"spark_color": GLOW}})
	p.on_expire = _boom_at


func _fathers_day() -> void:
	arena.shake_screen(7.0)
	arena.screen_flash(0.35, Color("ffb050"))
	arena.fx.ring(position + Vector2(facing * 10, -30), Color("ffb050"))
	arena.fx.speed_burst(position + Vector2(0, -50), Color("ffb050"))
	arena.stamp("BETA...", position + Vector2(0, -90), Art.RED, 1.0, 14)
	_boom(position + Vector2(facing * 34, -14), 90.0)  # in front of him, not on him
	for i in 6:
		arena.dust(position + Vector2(randf_range(-14, 14), 0), 3)


func _howitzer() -> void:
	var p = shoot({"vel": Vector2(300, -260), "gravity": 520.0, "size": Vector2(20, 20), "dmg": 110.0, "kb": Vector2(260, -120), "hitstun": 0.5, "tier": 2, "life": 3.0,
		"sprite": "sutli_bomb", "color": FIRE, "knockdown": true, "offset": Vector2(24, -12), "on_expire": _boom_at})


func _ground_blast() -> void:
	arena.shake_screen(5.0)
	arena.fx.shockwave(position + Vector2(facing * 20, 0))
	_boom(anchor_world("hand_f") + Vector2(0, 2), 50.0)
	var p = shoot({"vel": Vector2(330, 0), "size": Vector2(44, 18), "dmg": 90.0, "kb": Vector2(200, -240), "hitstun": 0.5, "tier": 2, "life": 0.9,
		"shape": "none", "hits_left": 1, "knockdown": true, "offset": Vector2(26, -9), "extra": {"guard": "low", "spark_color": GLOW}})
	p.set_meta("n", 0.0)
	p.process_fn = _ground_tick
	p.on_expire = _boom_at


func _ground_tick(p, d: float) -> void:
	var m: float = float(p.get_meta("n")) - d
	if m <= 0.0:
		m = 0.07
		arena.fx.dust(p.position + Vector2(0, 8), 2, int(signf(p.vel.x)))
		_sheet("fire", p.position + Vector2(0, 8), 34.0, 0.35)
		arena.fx.shockwave(p.position + Vector2(0, 9))
	p.set_meta("n", m)


func tag_in_move():
	return mk("ENTRANCE BLAST", 0.0, 0.12, 0.2, 60, Rect2(-6, -40, 52, 40), Vector2(260, -100), 0.45, 2,
		{"callout": "I'M HERE!", "frames": {"wind": "tagin", "strike": "tagin"}, "spark_color": Color("ffb050"), "on_active_start": _blast_fx})


func throw_move(back: bool):
	var m: Dictionary = super.throw_move(back)
	m["frames"] = {"wind": "grab", "strike": "toss"}
	m["name"] = "BACK-BENCH BLAST" if back else "COLLAR GRAB"
	return m


# ---------------------------------------------------------------- super / duo / assist
func super_move():
	if charges < 10:
		return null
	return mk("STORED SEMESTER", 0.55, 2.2, 0.5, 0, Rect2(), Vector2.ZERO, 0, 3,
		{"callout": "STORED SEMESTER!", "meter_cost": 100.0, "charge": 10, "super": true, "invuln": 3.2, "pose": "high", "anim": "cast",
		"tagline": "Semester bhar ka gussa. Ek saath. Ab.", "frames": {"wind": "super_wind", "strike": "super"},
		"on_active_start": _storm_start, "on_update": _storm_tick})


func _storm_start() -> void:
	_storm_n = 0
	_storm_t = 0.0
	arena.shake_screen(8.0)
	arena.screen_flash(0.5, Color("ffb050"))


func _storm_tick(d: float) -> void:
	if move == null or move_t < float(move["startup"]):
		return
	_storm_t -= d
	if _storm_t > 0.0 or _storm_n >= 12:
		return
	_storm_t = 0.17
	_storm_n += 1
	if _storm_n >= 11:
		move["frames"] = {"wind": "super_wind", "strike": "super2"}
	arena.darken = 1.0 if _storm_n % 2 == 0 else 0.5
	arena.shake_screen(5.0)
	var e = enemy()
	var tx: float = randf_range(60.0, 580.0)
	if e and _storm_n % 3 != 0:
		tx = e.position.x + randf_range(-30.0, 30.0)
	var p = shoot({"vel": Vector2(0, 0), "size": Vector2(38, 46), "dmg": 32.0, "kb": Vector2(120, -240), "hitstun": 0.5, "tier": 2, "life": 0.22,
		"hits_left": 1, "shape": "none", "knockdown": _storm_n >= 12, "offset": Vector2(0, 0), "multi_gap": 0.05, "extra": {"spark_color": GLOW}})
	p.position = Vector2(tx, arena.FLOOR_Y - 30.0)
	p.on_expire = _boom_at
	_boom(p.position + Vector2(0, 20), 90.0)
	for j in 2:  # screen-filling decoration blasts
		_boom(Vector2(randf_range(30.0, 610.0), arena.FLOOR_Y - randf_range(0.0, 90.0)), randf_range(50.0, 100.0))
	arena.dust(Vector2(tx, arena.FLOOR_Y), 4)
	if _storm_n % 4 == 0:
		arena.screen_flash(0.4, Color("ffb050"))
		arena.cam_punch(Vector2(tx, arena.FLOOR_Y - 40.0), 1.25, 0.2)


func duo_super_move(p):
	if p == null:
		return null
	if p.id == "sports":
		return mk("EXPLOSIVE COUNTER-ATTACK", 0.4, 0.9, 0.5, 0, Rect2(), Vector2.ZERO, 0, 3,
			{"duo_name": "EXPLOSIVE COUNTER-ATTACK!", "invuln": 2.0, "pose": "high", "anim": "cast", "frames": {"wind": "super_wind", "strike": "super"}, "on_active_start": _duo_start, "on_update": _duo_sports_tick})
	if p.id == "pen":
		return mk("PAPERWORK STORM", 0.4, 1.4, 0.5, 0, Rect2(), Vector2.ZERO, 0, 3,
			{"duo_name": "PAPERWORK STORM!", "invuln": 2.3, "pose": "high", "anim": "cast", "frames": {"wind": "super_wind", "strike": "super"}, "on_active_start": _duo_start, "on_update": _duo_pen_tick})
	return null


func _duo_start() -> void:
	_storm_n = 0
	_storm_t = 0.0
	arena.shake_screen(8.0)


func _duo_sports_tick(d: float) -> void:
	if move_t < 0.4:
		return
	_storm_t -= d
	if _storm_t > 0.0 or _storm_n >= 6:
		return
	_storm_t = 0.15
	_storm_n += 1
	var e = enemy()
	if e == null:
		return
	arena.darken = 0.8
	var p = shoot({"vel": Vector2(0, 0), "size": Vector2(44, 50), "dmg": 55.0, "kb": Vector2(260, -200), "hitstun": 0.5, "tier": 2, "life": 0.2,
		"shape": "none", "knockdown": _storm_n >= 6, "offset": Vector2(0, 0), "extra": {"spark_color": Color("ffd23a")}})
	p.position = Vector2(e.position.x + randf_range(-20, 20), arena.FLOOR_Y - 30)
	p.on_expire = _boom_at
	_boom(p.position + Vector2(0, 20), 80.0)
	arena.shake_screen(5.0)
	if _storm_n % 3 == 0:
		arena.screen_flash(0.4, Color("ffd23a"))


func _duo_pen_tick(d: float) -> void:
	if move_t < 0.4:
		return
	_storm_t -= d
	if _storm_t > 0.0 or _storm_n >= 14:
		return
	_storm_t = 0.09
	_storm_n += 1
	arena.darken = 0.5
	var a := randf_range(-0.35, 0.35)
	shoot({"vel": Vector2(cos(a) * 520.0, sin(a) * 520.0 - 20.0), "size": Vector2(18, 6), "dmg": 24.0, "kb": Vector2(140, -40), "hitstun": 0.3, "tier": 1,
		"sprite": "paper_plane", "color": FIRE, "hits_left": 1, "offset": Vector2(24, -42 + randf_range(-14, 14)), "on_expire": _boom_at})
	if _storm_n % 3 == 0:
		arena.shake_screen(3.0)
		arena.fx.text_tag(position + Vector2(facing * 40, -70 + randf_range(-20, 20)), "FORM 16B", Color("f2e6c4"))


func assist(_dir: String):
	return mk("OFFSCREEN BLAST", 0.3, 0.02, 0.45, 0, Rect2(), Vector2.ZERO, 0, 3, {"pose": "high", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "on_active_start": _offscreen})


func _offscreen() -> void:
	var p = shoot({"vel": Vector2(560, 0), "size": Vector2(64, 44), "dmg": 120.0, "kb": Vector2(300, -200), "hitstun": 0.6, "tier": 3, "life": 1.6,
		"sprite": "blast", "color": FIRE, "knockdown": true, "hits_left": 2, "multi_gap": 0.2})
	p.position = Vector2(-20.0 if facing > 0 else 660.0, arena.FLOOR_Y - 34.0)
	p.on_expire = _boom_at
	arena.shake_screen(7.0)
	arena.callout("BAHAR NIKAL!", color, 0.7)


# ---------------------------------------------------------------- AI (only resource begging is bespoke)
func ai_think(_ai, _arena):
	if state != "idle" and state != "walk":
		return null
	_ai_beg -= 1.0 / 60.0
	if charges < 6 and _ai_beg <= 0.0:
		_ai_beg = randf_range(4.0, 8.0)
		var e = enemy()
		if e == null or absf(e.position.x - position.x) > 110.0:  # only when it is safe to be roasted
			return {"held": {}, "pressed": {"taunt": true}}
	return null


# ---------------------------------------------------------------- art (sprite by the rig; this is the heat)
func draw_extra() -> void:
	if state == "bench" or not rig_anchors.has("hand_f"):
		return
	var hf: Vector2 = rig_anchors["hand_f"]
	var hb: Vector2 = rig_anchors.get("hand_b", hf)
	var heat := clampf(charges / 20.0, 0.0, 1.0)
	var seed_ := int(anim_t * 12.0)
	var atk := state == "attack" and move != null
	if charges > 0 or atk:
		var n := 1 + int(heat * 5.0) + (3 if atk else 0)
		for h in [hf, hb]:
			Ink.dot(self, h, 4.0 + heat * 6.0 + sin(anim_t * 14.0), Color(1.0, 0.5, 0.1, 0.12 + 0.25 * heat))
			Ink.krackle(self, h, 5.0 + heat * 9.0, n, FIRE if seed_ % 2 == 0 else GLOW, seed_ + int(h.x))
		if charges >= 8 and seed_ % 3 == 0:
			Ink.bolt(self, hf, hb, FIRE, seed_, 1.6, 5)
	# insult pips: 20 slots, two rows above the head
	if state not in ["ko"] and rig_anchors.has("top"):
		var top: Vector2 = rig_anchors["top"]
		for i in 20:
			var p := Vector2(top.x + (i % 10 - 4.5) * 5.0, top.y - 9.0 - (i / 10) * 6.0)
			if i < charges:
				var fl := 1.0 + 0.25 * sin(anim_t * 10.0 + i)
				var pts := PackedVector2Array([p + Vector2(0, -4.5 * fl), p + Vector2(2.4, 0), p + Vector2(0, 2.2), p + Vector2(-2.4, 0)])
				Ink._fill(self, pts, FIRE if i < 10 else GLOW)  # convex quad: a primitive, not a triangulated polygon
				draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Art.OUTLINE, 1.0)
			else:
				Ink.dot(self, p, 1.1, Color(0.1, 0.07, 0.1, 0.35))
	if Game.cli.has("hitboxes") and move != null and move.get("hitbox", Rect2()).size != Vector2.ZERO:
		var r: Rect2 = move["hitbox"]
		if facing < 0:
			r.position.x = -r.position.x - r.size.x
		draw_rect(r, Color(1, 0.2, 0.2, 0.35), true)
		draw_rect(r, Color(1, 0.2, 0.2), false, 1.0)
