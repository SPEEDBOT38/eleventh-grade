extends "res://scripts/fight/fighter.gd"
## NEEL "TECH KID" v2. Zoner / trapper, fragile. JUNK = fight-local ammo (3 + shop junk/5, cap 12) shown as little
## gear/bolt icons over his head. Junk pickups (the `junk` prop) drop from hits and KOs; he collects them by walking.
## SPARK ZAP (n), RC-CAR RAM (f), HOLO PRINCIPAL (d), SCOUT DRONE (u), CCTV STACK super.
## --hitboxes flag: draws the active hitbox (debug).

const Ink = preload("res://scripts/art/ink.gd")
const CYAN := Color("3ad0e8")
const ICE := Color("bfffff")

var junk := 3
var jcap := 12
var cctv_t := 0.0
var _drone_fire := [0.3, 0.7, 1.1]
var _fire_gap := 1.2
var _drone_ang := 0.0
var _trickle := 0.0
var _said_intro := false
var _said_win := false
var _perk := false


class Pickup extends Node2D:
	const Sprites = preload("res://scripts/art/sprites.gd")
	var owner_f = null
	var life := 12.0
	var t := 0.0

	func _init() -> void:
		z_index = -1

	func update(arena, d: float) -> void:
		life -= d
		t += d
		if life <= 0.0 or owner_f == null or not is_instance_valid(owner_f):
			queue_free()
			return
		var o = owner_f
		if o.state in ["bench", "ko", "leaving"]:
			return
		if absf(o.position.x - position.x) < 18.0 and absf(o.position.y - position.y) < 44.0:
			o.collect_junk(self)
			queue_free()

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if life < 3.0 and int(t * 10.0) % 2 == 0:
			return
		var bob: float = round(sin(t * 5.0))
		Ink.dot(self, Vector2(0, -8 + bob), 9.0, Color(0.3, 0.9, 1.0, 0.18))
		var tex: Texture2D = Sprites.image("res://assets/props/junk.png")
		if tex != null:
			draw_texture_rect(tex, Rect2(-7, -16 + bob, 14, 16), false)


func _init() -> void:
	id = "tech"
	display_name = "NEEL"
	color = CYAN
	walk_speed = 125.0
	ai_range = 70.0
	max_hp = 1050.0
	hp = 1050.0
	art = {"shirt": Color("dfe8ec"), "pants": Color("3a4a5a"), "hair": Color("231a1a"), "hair_style": "flat", "glasses": true, "badge": CYAN}


func setup_arena(a) -> void:
	if Game.has_method("char_level") and Game.char_level("tech") >= 8:
		_perk = true  # OVERCLOCK
		jcap = 15
		a.callout("OVERCLOCK: junk cap 15, pickups worth double", color, 1.2)
	junk = mini(jcap, 3 + int(Game.state.get("junk", 0)) / 5)
	a.fighter_ko.connect(_on_any_ko)


func _on_any_ko(f) -> void:
	if f.team != team and arena != null and state != "ko":
		drop_junk(f.position, 2)


func drop_junk(pos: Vector2, n := 1) -> void:
	for i in n:
		var p := Pickup.new()
		p.owner_f = self
		p.position = Vector2(clampf(pos.x + randf_range(-24, 24), 20, 620), arena.FLOOR_Y)
		arena.add_hazard(p)
	arena.add_fx({"type": "text", "pos": pos + Vector2(0, -50), "text": "JUNK!", "life": 0.5, "col": color})


func collect_junk(_p) -> void:
	if junk < jcap:
		junk = mini(jcap, junk + (2 if _perk else 1))
		arena.popup("+JUNK", position + Vector2(0, -96), color)
		arena.spark(position + Vector2(0, -20), 0, color)
		Sfx.play("coin", -8.0)


func on_hit_landed(def, _dmg: float, mv: Dictionary) -> void:
	if mv.get("name", "") != "PROJECTILE" and randf() < 0.25:
		drop_junk(def.position)


func hud_text() -> String:
	return "JUNK %d/%d%s" % [junk, jcap, "  CCTV %ds" % ceili(cctv_t) if cctv_t > 0.0 else ""]


func can_afford(mv: Dictionary) -> bool:
	var j: int = int(mv.get("junk", 0))
	if j > 0:
		if junk < j:
			return false
		junk -= j
	return true


func _say(t: String) -> void:
	if arena:
		arena.popup(t, position + Vector2(0, -104), color)


func _slow(rate: float) -> Callable:
	return func(d): vel.x = move_toward(vel.x, 0.0, rate * d)


# ---------------------------------------------------------------- normals
func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR POKE", 0.08, 0.05, 0.14, 36, Rect2(6, -42, 24, 16), Vector2(90, 40), 0.3, 1, {"guard": "high"})
			match dir:
				"d":
					return mk("LOW WRENCH", 0.09, 0.05, 0.16, 35, Rect2(10, -22, 28, 14), Vector2(80, 0), 0.25, 1, {"pose": "low", "guard": "low", "frames": {"strike": "low"}, "anim": "kick_low"})
				"f":
					return mk("WRENCH SWING", 0.1, 0.06, 0.18, 43, Rect2(8, -42, 26, 16), Vector2(150, -20), 0.3, 1, {"frames": {"strike": "jab2"}, "anim": "punch"})
			return mk("WRENCH JAB", 0.09, 0.05, 0.16, 35, Rect2(10, -46, 32, 16), Vector2(80, 0), 0.24, 1, {"anim": "punch"})
		"heavy":
			if air:
				return mk("AIR BONK", 0.12, 0.1, 0.22, 86, Rect2(6, -22, 28, 26), Vector2(110, 200), 0.4, 2, {"guard": "high"})
			match dir:
				"u":
					return mk("ANTENNA UPPERCUT", 0.16, 0.09, 0.3, 76, Rect2(2, -80, 30, 64), Vector2(40, -430), 0.6, 2,
						{"pose": "high", "launch": true, "knockdown": true, "anim": "uppercut"})
				"d":
					return mk("CABLE TRIP", 0.18, 0.1, 0.3, 81, Rect2(8, -18, 48, 16), Vector2(120, -120), 0.5, 2,
						{"pose": "low", "guard": "low", "knockdown": true, "anim": "kick_low", "frames": {"strike": "low", "wind": "crouch"}})
				"f":
					return mk("SPANNER LUNGE", 0.2, 0.09, 0.32, 92, Rect2(8, -40, 36, 18), Vector2(260, -60), 0.45, 2,
						{"lunge": Vector2(150, 0), "on_update": _slow(500.0), "anim": "stab", "frames": {"strike": "sweep", "wind": "heavy_wind"}})
			return mk("WRENCH SMASH", 0.22, 0.09, 0.3, 97, Rect2(6, -60, 36, 38), Vector2(260, -70), 0.45, 2, {"anim": "overhead"})
		"special":
			return _special(dir, air)
		"taunt":
			return taunt_move()
	return null


func taunt_move() -> Dictionary:
	var m: Dictionary = super.taunt_move()
	m["on_start"] = func():
		arena.taunt(self)
		_say(["Battery 100%, tumhara?", "Ctrl+Alt+Delete!", "Yeh toh bug hai tumhara."].pick_random())
	return m


func throw_move(back: bool):
	var m: Dictionary = super.throw_move(back)
	m["frames"] = {"wind": "grab", "strike": "toss"}
	m["hitbox"] = Rect2(-2, -54, 46, 44)
	return m


# ---------------------------------------------------------------- specials
func _special(dir: String, air: bool):
	if air:
		if junk < 1:
			return null
		return mk("AIR DROP", 0.12, 0.02, 0.25, 0, Rect2(), Vector2.ZERO, 0, 1,
			{"junk": 1, "anim": "cast", "frames": {"wind": "air_heavy", "strike": "air_heavy"}, "on_active_start": _air_drop})
	match dir:
		"d":
			if junk >= 2:
				return mk("HOLO PRINCIPAL", 0.35, 0.05, 0.6, 0, Rect2(), Vector2.ZERO, 0, 2,
					{"junk": 2, "anim": "cast", "frames": {"wind": "sp2_wind", "strike": "sp2"}, "callout": "HOLO PRINCIPAL!", "on_active_start": _holo})
		"f":
			if junk >= 1:
				return mk("RC-CAR RAM", 0.22, 0.02, 0.3, 0, Rect2(), Vector2.ZERO, 0, 2,
					{"junk": 1, "anim": "cast", "frames": {"wind": "sp3", "strike": "sp3"}, "callout": "RC-CAR!", "on_active_start": _rc_car})
		"u":
			if junk >= 1:
				return mk("SCOUT DRONE", 0.24, 0.02, 0.35, 0, Rect2(), Vector2.ZERO, 0, 1,
					{"junk": 1, "anim": "cast", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "callout": "SCOUT DRONE!", "on_active_start": _scout})
		_:
			if junk >= 1:
				return mk("SPARK ZAP", 0.2, 0.1, 0.35, 76, Rect2(8, -56, 42, 34), Vector2(200, -90), 0.45, 2,
					{"junk": 1, "anim": "cast", "frames": {"wind": "sp4", "strike": "sp4"}, "spark_color": ICE, "callout": "ZAP!", "on_active_start": _zap_fx})
	return mk("SPARK POP", 0.18, 0.02, 0.3, 0, Rect2(), Vector2.ZERO, 0, 1,
		{"anim": "cast", "frames": {"wind": "sp4", "strike": "sp4"}, "on_active_start": _zap_shot})


func _bolt_draw(p) -> void:
	Ink.bolt(p, Vector2(-9, 0), Vector2(9, 0), ICE, int(p.t * 20.0), 3.0, 4)


func _zap_shot() -> void:
	var p = shoot({"vel": Vector2(440, 0), "size": Vector2(14, 6), "dmg": 34.0, "color": CYAN, "offset": Vector2(24, -40), "kb": Vector2(120, -20)})
	p.draw_fn = _bolt_draw
	arena.spark(position + Vector2(facing * 24, -40), 0, color)


func _zap_fx() -> void:
	arena.shake_screen(4.0)
	arena.screen_flash(0.2, ICE)
	var o := anchor_world("hand_f")
	for i in 4:
		arena.fx.bolt(o, o + Vector2(facing * randf_range(26, 48), randf_range(-24, 20)), ICE)
	arena.fx.krackle(o + Vector2(facing * 20, 0), 28.0, CYAN)
	arena.fx.word(o + Vector2(facing * 24, -26), "ZZZAP!", ICE, 22, {"dir": facing})


func _air_drop() -> void:
	var p = shoot({"vel": Vector2(160, 260), "size": Vector2(14, 14), "dmg": 78.0, "sprite": "junk", "kb": Vector2(100, 200), "offset": Vector2(14, -20), "tier": 2})
	p.gravity = 400.0


func _scout() -> void:
	arena.data["scouted"] = true
	var p = shoot({"vel": Vector2(260, 0), "size": Vector2(24, 14), "dmg": 0.0, "offset": Vector2(10, -86), "hits_left": 0, "life": 2.5, "clash": false})
	p.draw_fn = _draw_drone_proj
	p.set_meta("seen", {})
	p.process_fn = _scan
	arena.callout("WEAK POINTS MARKED!", color, 1.0)


func _scan(p, _d: float) -> void:
	var seen: Dictionary = p.get_meta("seen")
	for e in arena.enemies_of(self):
		var k: int = e.get_instance_id()
		if not seen.has(k) and absf(e.position.x - p.position.x) < 46.0 and e.state not in ["bench", "ko", "leaving"]:
			seen[k] = true
			e.add_buff("marked", 8.0)
			arena.add_fx({"type": "ring", "pos": e.position + Vector2(0, -28), "life": 0.5, "col": color})
			arena.stamp("MARKED", e.position + Vector2(0, -70), color, 1.0, 10)


func _draw_drone_proj(p) -> void:
	var fl := 1.0 if p.vel.x >= 0.0 else -1.0
	var depth: float = 320.0 - p.position.y
	var a := 0.16 + 0.05 * sin(p.t * 30.0)
	p.draw_colored_polygon(PackedVector2Array([Vector2(0, 6), Vector2(-46, depth), Vector2(46, depth)]), Color(0.3, 0.9, 1.0, a))
	for i in 4:
		var y := 12.0 + fmod(p.t * 120.0 + i * depth * 0.25, depth - 12.0)
		var hw := 46.0 * y / depth
		p.draw_line(Vector2(-hw, y), Vector2(hw, y), Color(0.7, 1.0, 1.0, 0.5), 1.0)
	p.draw_line(Vector2(0, 6), Vector2(-46, depth), ICE, 1.0)
	p.draw_line(Vector2(0, 6), Vector2(46, depth), ICE, 1.0)
	_drone_art(p, Vector2.ZERO, p.t * 30.0, fl)


func _drone_art(c: CanvasItem, pos: Vector2, t: float, fl := 1.0, w := 22.0) -> void:
	var tex: Texture2D = Sprites.image("res://assets/props/drone.png")
	if tex == null:
		return
	var h := w * 0.75
	var bob := sin(t * 0.4) * 1.0
	c.draw_texture_rect(tex, Rect2(pos.x - w / 2.0, pos.y - h / 2.0 + bob, w * fl, h), false)
	var on := int(t * 0.3) % 2 == 0
	Ink.dot(c, pos + Vector2(0, h * 0.2 + bob), 1.2, Color("ff3030") if on else Color.WHITE)


func _rc_car() -> void:
	var p = shoot({"vel": Vector2(330, 0), "size": Vector2(26, 16), "dmg": 84.0, "offset": Vector2(16, -10), "hits_left": 2, "multi_gap": 0.3, "life": 2.0,
		"kb": Vector2(240, -160), "hitstun": 0.5, "tier": 2, "knockdown": true, "sprite": "rc_car", "extra": {"guard": "low"}})
	p.position.y = arena.FLOOR_Y - 8.0
	arena.dust(position + Vector2(facing * 14, 0), 3)


func _holo() -> void:
	arena.darken = 0.7
	arena.screen_flash(0.3, color)
	arena.shake_screen(4.0)
	for e in arena.enemies_of(self):
		e.freeze(0.8 if e.is_boss else 2.0)
		arena.popup("ASSEMBLY POSE!", e.position + Vector2(0, -78), ICE)
	arena.add_fx({"life": 2.0, "pos": Vector2(320, arena.FLOOR_Y), "draw": _holo_draw})
	arena.add_fx({"life": 2.0, "pos": position + Vector2(facing * 34.0, 0.0), "draw": _projector_draw})
	arena.callout("ASSEMBLY! SAB LOG LINE ME!", ICE, 1.4)


func _projector_draw(c, e, k: float) -> void:  ## the holo_projector prop on the floor beaming up at the hologram
	var a := clampf(minf(k * 10.0, (1.0 - k) * 5.0), 0.0, 1.0)
	var p: Vector2 = e["pos"]
	var tex: Texture2D = Sprites.image("res://assets/props/holo_projector.png")
	if tex == null:
		return
	var h := 56.0
	var w := h * tex.get_size().x / tex.get_size().y
	var top := p + Vector2(0, -h * 0.8)
	c.draw_colored_polygon(PackedVector2Array([top + Vector2(-5, 0), top + Vector2(5, 0), Vector2(320.0 + 70.0, p.y - 170.0), Vector2(320.0 - 70.0, p.y - 170.0)]), Color(0.3, 0.9, 1.0, 0.12 * a))
	c.draw_texture_rect(tex, Rect2(p.x - w / 2.0, p.y - h, w, h), false, Color(1, 1, 1, a))


func _holo_draw(c, e, k: float) -> void:
	var a := clampf(minf(k * 8.0, (1.0 - k) * 4.0), 0.0, 1.0)
	var fl := 0.8 + 0.2 * sin(k * 120.0)
	if int(k * 60.0) % 13 == 0:
		fl *= 0.35
	var p: Vector2 = e["pos"]
	var tex: Texture2D = Sprites.bust("principal", "shout")
	var h := 240.0
	var w := h * (950.0 / 900.0)
	var r := Rect2(p.x - w / 2.0, p.y - h + 20.0, w, h)
	Ink.speed_lines(c, Vector2(p.x, p.y - h * 0.5), 70.0, 260.0, 22, Color(0.5, 1.0, 1.0, 0.35 * a), int(k * 12.0), 2.0)
	Ink.dot(c, Vector2(p.x, p.y - h * 0.5), 120.0, Color(0.2, 0.8, 1.0, 0.1 * a))
	if tex != null:
		c.draw_texture_rect(tex, r, false, Color(0.4, 1.0, 1.0, 0.5 * a * fl))
	var y := r.position.y
	while y < r.end.y:
		c.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.7, 1.0, 1.0, 0.22 * a), 1.0)
		y += 4.0
	c.draw_line(Vector2(r.position.x, r.position.y + fmod(k * 300.0, h)), Vector2(r.end.x, r.position.y + fmod(k * 300.0, h)), Color(1, 1, 1, 0.6 * a), 2.0)
	c.draw_rect(Rect2(p.x - 60, p.y + 8, 120, 3), Color(0.4, 1.0, 1.0, 0.6 * a))
	Art.text(c, Vector2(p.x, r.position.y - 4), "ASSEMBLY HOUR", 10, Color(0.8, 1, 1, a), 1)


# ---------------------------------------------------------------- super: CCTV STACK
func super_move():
	if junk < 2:
		return null
	return mk("CCTV STACK", 0.35, 0.05, 0.5, 0, Rect2(), Vector2.ZERO, 0, 3,
		{"callout": "CCTV STACK!", "tagline": "Sab record ho raha hai, beta!", "meter_cost": 100.0, "junk": 2, "pose": "high", "invuln": 0.5,
		"anim": "cast", "frames": {"wind": "super_wind", "strike": "super"}, "on_active_start": _cctv_start,
		"on_update": _super_pose})


func _super_pose(_d: float) -> void:
	if move_t > 0.6:
		move["frames"] = {"wind": "super_wind", "strike": "super2"}


func _cctv_start() -> void:
	cctv_t = 8.0
	_drone_fire = [0.3, 0.7, 1.1]
	arena.data["gaze_revealed"] = true
	arena.shake_screen(5.0)
	arena.screen_flash(0.4, color)
	arena.callout("CAMERAS ONLINE", color, 1.0)


func char_process(d: float) -> void:
	_force()
	if arena.phase == "intro" and not _said_intro and team == 0 and state != "bench":
		_said_intro = true
		_say("Mera code, mera rule.")
	elif arena.phase == "end" and not _said_win and arena.winner == team and state != "bench":
		_said_win = true
		_say("Build successful!")
	# never a chore: a little junk trickles in when he is nearly dry
	if junk < 2 and state not in ["bench", "ko"]:
		_trickle += d
		if _trickle >= 9.0:
			_trickle = 0.0
			junk += 1
			arena.popup("+JUNK", position + Vector2(0, -96), color)
	if cctv_t <= 0.0:
		return
	cctv_t -= d
	_drone_ang += d * 2.4
	if state == "ko":
		cctv_t = 0.0
		return
	for i in 3:
		_drone_fire[i] -= d
		if _drone_fire[i] <= 0.0:
			_drone_fire[i] = _fire_gap
			var e = enemy()
			if e:
				var dp := _drone_pos(i)
				var wp: Vector2 = position + dp * unit
				var v: Vector2 = ((e.position + Vector2(0, -30)) - wp).normalized() * 430.0
				var p = shoot({"offset": Vector2(dp.x * facing, dp.y), "vel": Vector2(v.x * facing, v.y), "size": Vector2(10, 5), "dmg": 24.0, "color": ICE,
					"kb": Vector2(80, -20), "hitstun": 0.25, "tier": 1, "life": 1.2})
				p.draw_fn = _bolt_draw
	if cctv_t <= 0.0:
		arena.callout("CCTV OFFLINE", Color("999999"), 0.6)


func _drone_pos(i: int) -> Vector2:
	var a := _drone_ang + TAU * i / 3.0
	return Vector2(cos(a) * 34.0, -58.0 + sin(a) * 12.0)


# ---------------------------------------------------------------- assist / tag
func assist(_dir: String):
	return mk("DRONE SHOT", 0.2, 0.02, 0.4, 0, Rect2(), Vector2.ZERO, 0, 2,
		{"anim": "cast", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "on_active_start": _assist_shot})


func _assist_shot() -> void:
	var p = shoot({"vel": Vector2(560, 0), "size": Vector2(16, 8), "dmg": 84.0, "offset": Vector2(20, -64), "color": ICE, "kb": Vector2(240, -100), "hitstun": 0.45, "tier": 2, "knockdown": true})
	p.draw_fn = _bolt_draw
	arena.spark(position + Vector2(facing * 20, -64), 1, color)


func tag_in_move():
	return mk("ENTRY ZAP", 0.0, 0.14, 0.2, 55, Rect2(-6, -62, 40, 56), Vector2(200, -80), 0.4, 2,
		{"spark_color": ICE, "anim": "cast", "frames": {"wind": "tagin", "strike": "tagin"}, "on_start": func(): _say("Online aa gaya!")})


# ---------------------------------------------------------------- AI
func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke"},
		{"btn": "light", "dir": "f", "tag": "poke"},
		{"btn": "light", "dir": "d", "tag": ["low", "poke"]},
		{"btn": "light", "dir": "n", "air": true},
		{"btn": "heavy", "dir": "n", "tag": "heavy"},
		{"btn": "heavy", "dir": "f", "tag": "heavy"},
		{"btn": "heavy", "dir": "d", "tag": ["low", "heavy"]},
		{"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]},
		{"btn": "heavy", "dir": "n", "air": true},
		{"btn": "special", "dir": "n", "tag": ["heavy", "poke"], "need": func(f): return f.junk >= 1, "cd": 1.2},
		{"btn": "special", "dir": "f", "tag": ["zone"], "w": 1.5, "need": func(f): return f.junk >= 1, "cd": 2.5},
		{"btn": "special", "dir": "u", "tag": ["zone"], "w": 0.8, "need": func(f): return f.junk >= 1 and not f.arena.data.get("scouted", false), "cd": 8.0},
		{"btn": "special", "dir": "d", "tag": ["zone"], "w": 0.8, "min": 50.0, "max": 200.0, "need": func(f): return f.junk >= 3, "cd": 8.0},
	]


# ---------------------------------------------------------------- art (sprites via the rig; overlays only)
func _gear(p: Vector2, full: bool) -> void:
	var col := Color("8a9aa8") if full else Color(0.4, 0.5, 0.6, 0.35)
	Ink.dot(self, p, 2.6, Art.OUTLINE if full else Color(0, 0, 0, 0.2))
	Ink.dot(self, p, 1.8, col)
	for i in 4:
		var v := Vector2.from_angle(i * PI / 4.0 + 0.4) * 3.0
		draw_line(p - v, p + v, col, 1.2)
	Ink.dot(self, p, 0.8, CYAN if full else Color(0, 0, 0, 0.3))


func draw_extra() -> void:
	if state == "bench":
		return
	if Game.cli.has("hitboxes") and move != null and move_active():
		var r: Rect2 = move.get("hitbox", Rect2())
		if facing < 0:
			r.position.x = -r.position.x - r.size.x
		draw_rect(r, Color(1, 0, 0, 0.35))
	# junk ammo: little gear icons, two rows of six
	for i in jcap:
		_gear(Vector2((i % 6) * 5.5 - 13.75, -78.0 - (i / 6) * 6.0), i < junk)
	if cctv_t > 0.0:
		for i in 3:
			_drone_art(self, _drone_pos(i), anim_t * 20.0 + i, 1.0, 14.0)
		if arena and arena.cfg.get("gaze", false):
			var g: Dictionary = arena.gaze
			var txt := "GAZE ACTIVE!" if g["on"] else "NEXT GAZE ~%ds" % ceili(float(g["next"]))
			Art.text(self, Vector2(0, -98), txt, 8, Color("ff8080") if g["on"] else ICE, 1, 2)
	elif state in ["idle", "walk", "crouch"]:
		_drone_art(self, Vector2(-facing * 24.0, -62.0 + sin(anim_t * 3.0) * 3.0), anim_t * 20.0, 1.0, 14.0)


## debug: --force=btn:dir (e.g. special:f, heavy:u, super) spams one move for team 0 (screenshots)
func _force() -> void:
	var fs := str(Game.cli.get("force", ""))
	if fs == "" or team != 0 or state not in ["idle", "walk"] or arena.phase != "fight":
		return
	junk = jcap
	var pr := fs.split(":")
	var mv = null
	if pr[0] == "super":
		mv = super_move()
		if mv:
			mv["super"] = true
			mv.erase("meter_cost")
	else:
		mv = choose_move(pr[0], pr[1] if pr.size() > 1 else "n", false)
	if mv and can_afford(mv):
		mv["btn"] = pr[0]
		start_move(mv)
