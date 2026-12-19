extends "res://scripts/fight/bosses/monster_base.gd"
## ATTENDANCE stage 1: THE REGISTER, a giant floating attendance book with fountain-pen arms.
## ROLL CALL SLAM (marked floor spot), CHALK VOLLEY, SHUSH!, rising desks, and the STAND WHEN SPEAKING rule.

const FL := 22.0
const EYES := {"idle": [Vector2(335, 265), Vector2(440, 262)], "attack": [Vector2(223, 195), Vector2(338, 200)],
	"shout": [Vector2(280, 217), Vector2(410, 207)]}
const PEN_TIPS := [Vector2(640, 325), Vector2(565, 352)]

var rule_t := 0.0  ## > 0 while punishing
var rule_warn := 0.0
var rule_next := 9.0
var rule_tick := 0.0
var desks = null
var chalk = null
var last_atk := ""
var _volley_t := 0.0
var _volley_i := 0


func _init() -> void:
	super()
	id = "attendance_classroom"
	display_name = "THE REGISTER"
	color = Color("a02838")
	max_hp = 6500.0
	body = Vector2(90, 132)
	px = 0.2
	bxs = {"idle": 320.0, "attack": 255.0, "shout": 300.0, "hurt": 410.0, "idle2": 309.0, "idle3": 310.0, "move1": 330.0, "move2": 364.0, "roar": 376.0, "wind2": 329.0, "strike2": 362.0}
	float_y = FL
	walk_speed = 70.0
	ai_range = 110.0
	wall_bound = false
	atk_gap = Vector2(1.5, 2.6)


func setup_arena(_a) -> void:
	desks = add_hz("rising_desks")


func on_fight_start() -> void:
	arena.callout("ROLL CALL! ANSWER 'PRESENT, SIR!'", Color("ffd24a"), 1.4)
	hold("shout", 0.8)


func on_phase(n: int) -> void:
	hold("roar", 1.2)
	if n == 2:
		announce("TOTAL ABSENCE! EVERYONE ABSENT!", Color("ff6040"))
		chalk = add_hz("chalk_rain")
		atk_gap = Vector2(1.2, 2.0)
		rule_next = minf(rule_next, 3.0)
	else:
		announce("ATTENDANCE: 0%  -  DETENTION FOR ALL!", Color("ff2030"))
		atk_gap = Vector2(0.9, 1.5)
		if chalk:
			chalk.interval = 0.7
		if desks:
			desks.interval = 3.5


func pick_attack():
	var names := ["CHALK VOLLEY", "ROLL CALL SLAM", "SHUSH!"]
	names.erase(last_atk)
	last_atk = names.pick_random()
	if forced() in names:
		last_atk = forced()
		atk_gap = Vector2(0.3, 0.5)
	match last_atk:
		"CHALK VOLLEY":
			return _volley_move()
		"ROLL CALL SLAM":
			return _slam_move()
	return _shush_move()


# ---------------------------------------------------------------- ROLL CALL SLAM
func _slam_move() -> Dictionary:
	var tgt := {"x": position.x}
	var e = enemy()
	if e:
		tgt["x"] = e.position.x
	return mk("ROLL CALL SLAM", 1.0, 0.22, 0.75, 95.0, Rect2(-75, -60, 150, 60), Vector2(260, -300), 0.6, 3,
		{"wf": "wind2", "sf": "attack", "hold": 0.4, "knockdown": true, "callout": "ROLL CALL!",
		"on_start": func(): _slam_mark(tgt), "on_update": func(d): _slam_update(tgt, d), "on_active_start": func(): _slam_hit(tgt)})


func _slam_mark(tgt: Dictionary) -> void:
	var fy: float = arena.FLOOR_Y
	var fn := func(c: CanvasItem, _k: float, age: float):
		var x: float = tgt["x"]
		var lock := clampf((age - 0.6) / 0.32, 0.0, 1.0)  # 0 = still tracking, 1 = locked and red
		var a := 0.25 + 0.5 * lock
		var col := Color("ffd24a").lerp(Color("e0302a"), lock)
		var pts := PackedVector2Array()
		for i in 24:
			pts.append(Vector2(x + cos(TAU * i / 24.0) * 76.0, fy - 4.0 + sin(TAU * i / 24.0) * 14.0))
		c.draw_colored_polygon(pts, Color(col, 0.18 + 0.25 * lock))
		c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(Ink.INK, 0.8), 3.0, true)
		c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(col, 0.95), 1.6, true)
		for s in [-1.0, 0.0, 1.0]:
			var yy := fy - 40.0 - 10.0 * absf(sin(age * 10.0 + s))
			Ink.poly(c, [Vector2(x + s * 30.0 - 9.0, yy - 6.0), Vector2(x + s * 30.0 + 9.0, yy - 6.0), Vector2(x + s * 30.0, yy + 8.0)], Color(col, a + 0.2), 1.5)
		Ink.letter(c, Vector2(x, fy - 62.0), "ABSENT?!" if lock > 0.5 else "ROLL CALL!", 18.0 + 5.0 * lock, col,
			{"outline": 3.0, "align": 1, "skew": 0.2, "rot": -0.06})
	mark(1.25, fn)


func _slam_update(tgt: Dictionary, d: float) -> void:
	var t := move_t
	if t < 0.6:
		float_y = FL + 70.0 * smoothstep(0.0, 0.6, t)
		var e = enemy()
		if e:
			tgt["x"] = move_toward(float(tgt["x"]), e.position.x, 260.0 * d)
		position.x = move_toward(position.x, float(tgt["x"]), 330.0 * d)
		lean = -0.12
	elif t < 0.92:
		float_y = FL + 70.0 + sin(t * 70.0) * 2.0
		position.x = move_toward(position.x, float(tgt["x"]), 330.0 * d)
		sq_extra = Vector2(0.92, 1.1)
		glow = maxf(glow, 0.8)
	elif t < 1.0:
		float_y = lerpf(FL + 70.0, 0.0, (t - 0.92) / 0.08)
		sq_extra = Vector2(0.82, 1.3)
	else:
		float_y = lerpf(0.0, FL, clampf((t - 1.22) / 0.7, 0.0, 1.0))
		sq_extra = Vector2(1.2, 0.82) if t < 1.12 else Vector2.ONE
		lean = 0.0


func _slam_hit(_tgt: Dictionary) -> void:
	var p := Vector2(position.x, arena.FLOOR_Y)
	arena.shake_screen(10.0)
	arena.fx.shockwave(p)
	arena.fx.ring(p + Vector2(0, -8), Color("ffd24a"))
	arena.fx.dust(p, 10, 0)
	arena.fx.word(p + Vector2(0, -80), "SLAM!", Color("ff5a3a"), 40.0, {"life": 0.9})
	arena.cam_punch(p + Vector2(0, -40), 1.08, 0.3)
	Sfx.play("land", -2.0)
	for i in 5:
		arena.fx.krackle(p + Vector2(randf_range(-60, 60), -randf_range(10, 40)), 14.0, Color("f6efdc"))


# ---------------------------------------------------------------- CHALK VOLLEY
func _volley_move() -> Dictionary:
	_volley_i = 0
	_volley_t = 0.0
	return mk("CHALK VOLLEY", 0.6, 0.5, 0.5, 0.0, Rect2(), Vector2.ZERO, 0, 1,
		{"wf": "idle2", "sf": "strike2", "hold": 0.2, "lean_w": -0.18, "callout": "PAY ATTENTION!",
		"on_active": func(d): _volley_tick(d)})


func _volley_tick(d: float) -> void:
	_volley_t -= d
	if _volley_t > 0.0:
		return
	_volley_t = 0.11
	var from := spot(PEN_TIPS[_volley_i % 2], "attack")
	_volley_i += 1
	var base := look_at_foe(from)
	var a := randf_range(-0.14, 0.14) + (phase_n - 1) * randf_range(-0.08, 0.08)
	fire(from, base.rotated(a) * 300.0, {"size": Vector2(24, 11), "dmg": 38.0, "kb": Vector2(120, -80), "draw_fn": func(p): prop_draw(p, "chalk", 34.0, -0.9),
		"life": 2.4, "hitstun": 0.3, "on_expire": func(p): arena.fx.dust(p.position, 2, 0)})
	arena.fx.hit(from, 1, Color("f6efdc"), {"dir": facing})
	Sfx.play("whoosh", -6.0, 1.5)


# ---------------------------------------------------------------- SHUSH!
func _shush_move() -> Dictionary:
	return mk("SHUSH!", 0.75, 0.18, 0.6, 75.0, Rect2(-125, -130, 250, 130), Vector2(240, -260), 0.5, 2,
		{"wf": "shout", "sf": "roar", "hold": 0.3, "knockdown": true, "lean_w": -0.1, "lean_s": 0.0,
		"on_start": func(): _shush_mark(), "on_active_start": func(): _shush()})


func _shush_mark() -> void:
	var cx := position.x
	var fy: float = arena.FLOOR_Y
	var by := position.y - 60.0
	var fn := func(c: CanvasItem, k: float, age: float):
		var pts := PackedVector2Array()
		for i in 28:
			pts.append(Vector2(cx + cos(TAU * i / 28.0) * 125.0, fy - 3.0 + sin(TAU * i / 28.0) * 16.0))
		c.draw_colored_polygon(pts, Color(1.0, 0.94, 0.6, 0.12 + 0.22 * k))
		c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(Ink.INK, 0.8), 3.0, true)
		c.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("ffd24a"), 1.6, true)
		var rr := lerpf(115.0, 30.0, k)
		Ink.ring(c, Vector2(cx, by), rr, 3.0, Color(1, 0.95, 0.7, 0.8), 1.0)
		Ink.letter(c, Vector2(cx, by - 80.0 - 4.0 * sin(age * 20.0)), "SHHH!", 16.0 + 14.0 * k, Color("fff0c0"),
			{"outline": 3.0, "align": 1, "skew": 0.2})
	mark(0.75, fn, true)


func _shush() -> void:
	var p := position + Vector2(0, -60)
	arena.shake_screen(7.0)
	arena.fx.ring(p, Color("fff0c0"))
	arena.fx.shockwave(Vector2(position.x, arena.FLOOR_Y))
	arena.fx.word(p + Vector2(0, -40), "SHHHH!", Color("fff0c0"), 40.0, {"life": 0.8})
	Sfx.play("blast", -6.0, 0.8)


# ---------------------------------------------------------------- STAND WHEN SPEAKING
func boss_process(d: float) -> void:
	if state == "idle" or state == "walk" or state == "jump":
		float_y = move_toward(float_y, FL, 160.0 * d)
	glow = move_toward(glow, 1.0 if (rule_t > 0.0 or rule_warn > 0.0 or phase_n >= 3) else 0.0, d * 3.0)
	rule_next -= d
	if forced() == "RULE":
		rule_next = minf(rule_next, 0.5)
	if rule_t <= 0.0 and rule_warn <= 0.0 and rule_next <= 0.0 and move == null:
		rule_next = maxf(5.0, randf_range(12.0, 16.0) - phase_n * 2.0)
		rule_warn = 1.4
		hold("shout", 1.3)
		Sfx.play("bell", -3.0, 1.2)
		arena.shake_screen(4.0)
		_rule_banner()
	if rule_warn > 0.0:
		dv("RULE_warn")
		rule_warn -= d
		if rule_warn <= 0.0:
			rule_t = 4.0
			rule_tick = 0.2
			arena.fx.word(Vector2(320, 150), "STAND!", Color("ffd24a"), 44.0, {"life": 0.8})
	elif rule_t > 0.0:
		if rule_t < 3.0:
			dv("RULE_active")
		rule_t -= d
		rule_tick -= d
		if rule_tick <= 0.0:
			rule_tick = 0.7
			for f in foes():
				if _breaking(f):
					_rap(f)


func _breaking(f) -> bool:
	return f.state == "crouch" or f.state == "jump" or not f.on_ground


func _rap(f) -> void:
	hurt_foe(f, 30.0, "SIT DOWN!", Vector2(60, -140), 1)
	var p: Vector2 = f.position + Vector2(0, -70)
	var fn := func(c: CanvasItem, e: Dictionary, k: float):
		var tex := Sprites.image("res://assets/props/steel_ruler.png")
		if tex == null:
			return
		var ang := lerpf(-1.5, 0.55, pow(clampf(k * 1.8, 0.0, 1.0), 2.0))
		var sc := 78.0 / float(tex.get_height())
		c.draw_set_transform(e["pos"] + Vector2(18, -16), ang, Vector2(sc, sc))
		c.draw_texture(tex, Vector2(-tex.get_width() * 0.5, 0))
		c.draw_set_transform(Vector2.ZERO)
		if k > 0.5:
			Ink.burst(c, e["pos"] + Vector2(0, 34), 6.0, 20.0, 8, Color("ffd24a"), 1.5, 0.3)
	arena.add_fx({"life": 0.4, "pos": p, "draw": fn})
	arena.fx.word(p + Vector2(0, -22), "THWACK!", Color("ff5a3a"), 26.0, {"life": 0.6})
	arena.fx.text_tag(p + Vector2(0, -50), "SIT DOWN!", Color("ffd24a"))
	Sfx.play("hit1", -4.0)


func _rule_banner() -> void:
	var fn := func(c: CanvasItem, _k: float, age: float):
		var warn := age < 1.4
		var left := clampf(1.0 - (age - 1.4) / 4.0, 0.0, 1.0)
		var slide := clampf(age / 0.2, 0.0, 1.0)
		var y := lerpf(-30.0, 40.0, slide)
		var x0 := 120.0
		var x1 := 520.0
		var pts := PackedVector2Array([Vector2(x0 + 8, y), Vector2(x1 + 8, y), Vector2(x1 - 8, y + 56), Vector2(x0 - 8, y + 56)])
		Ink.panel(c, pts, Color("f6efdc"), 3.0)
		Ink.poly(c, [Vector2(x0 - 4, y - 8), Vector2(x0 + 70, y - 8), Vector2(x0 + 60, y + 10), Vector2(x0 - 8, y + 10)], Color("e0302a"), 2.0)
		Ink.letter(c, Vector2(x0 + 8, y + 5), "RULE!", 14.0, Color.WHITE, {"outline": 2.0, "rot": -0.04})
		Ink.letter(c, Vector2(320, y + 34), "STAND WHEN SPEAKING!", 24.0, Color("e0302a") if not warn else Color("ff9a1a"),
			{"outline": 3.0, "align": 1, "skew": 0.15})
		# pictograms: standing = ok, crouch / jump = rapped
		_pict(c, Vector2(x0 + 36, y + 50), "stand", Color("36b050"))
		_pict(c, Vector2(x1 - 70, y + 50), "crouch", Color("e0302a"))
		_pict(c, Vector2(x1 - 30, y + 50), "jump", Color("e0302a"))
		Ink.letter(c, Vector2(320, y + 52), "GET READY..." if warn else "NO CROUCH / NO JUMP!", 11.0, Ink.INK, {"align": 1})
		if not warn:
			Ink.bar_ruler(c, Rect2(x0 + 60, y + 58, x1 - x0 - 130, 7), left, left, Color("e0302a"))
	mark_screen(1.4 + 4.0 + 0.3, fn)
	# per-player verdict marks, over each fighter's head (world space)
	var vf := func(c: CanvasItem, _k: float, age: float):
		if age < 1.4:
			return
		for f in foes():
			var p: Vector2 = f.position + Vector2(0, -f.body.y - 22.0)
			var bad := _breaking(f)
			var col := Color("e0302a") if bad else Color("36b050")
			Ink.poly(c, [p + Vector2(-11, -11), p + Vector2(11, -11), p + Vector2(11, 11), p + Vector2(-11, 11)], col, 2.0)
			if bad:
				c.draw_line(p + Vector2(-6, -6), p + Vector2(6, 6), Color.WHITE, 3.0)
				c.draw_line(p + Vector2(6, -6), p + Vector2(-6, 6), Color.WHITE, 3.0)
				Ink.letter(c, p + Vector2(0, -16), "SIT!", 11.0, Color("ff6a4a"), {"align": 1, "outline": 2.0})
			else:
				Ink.letter(c, p + Vector2(0, 5), "OK", 11.0, Color.WHITE, {"align": 1, "outline": 1.0})
	mark(1.4 + 4.0 + 0.3, vf, true)


func _pict(c, p: Vector2, kind: String, col: Color) -> void:
	var h := 22.0 if kind != "crouch" else 14.0
	var head := p + Vector2(0, -h - 5.0)
	Ink.capsule(c, p + Vector2(0, -2), p + Vector2(0, -h + 4.0), 3.5, 3.0, col, 1.2)
	Ink.dot(c, head, 5.0, Ink.INK)
	Ink.dot(c, head, 3.8, col)
	if kind == "jump":
		c.draw_line(p + Vector2(-9, 6), p + Vector2(9, 6), Color(col, 0.6), 2.0)


func hud_text() -> String:
	if rule_warn > 0.0:
		return "RULE INCOMING!"
	return "STAND! (no crouch / jump)" if rule_t > 0.0 else ""


# ---------------------------------------------------------------- look
func deco(fn: String) -> void:
	# loose pages orbiting the book (secondary motion)
	var ctr := Vector2(0, -body.y * 0.55)
	var n := 3 + int(glow * 3.0)
	for i in n:
		var a := anim_t * (0.9 + 0.2 * i) + i * TAU / n
		var p := ctr + Vector2(cos(a) * (84.0 + 10.0 * i), sin(a) * 30.0 - 8.0 * sin(anim_t * 2.0 + i))
		var rot := a * 1.4
		var u := Vector2.from_angle(rot) * 7.0
		var v := Vector2.from_angle(rot + PI * 0.5) * 9.0
		Ink.poly(self, [p - u - v, p + u - v, p + u + v, p - u + v], Color("f6efdc"), 1.0)
		draw_line(p - u * 0.5 - v * 0.2, p + u * 0.5 - v * 0.2, Color(Ink.INK, 0.5), 1.0)
		draw_line(p - u * 0.5 + v * 0.3, p + u * 0.3 + v * 0.3, Color(Ink.INK, 0.5), 1.0)
	# angry eye glow
	if glow > 0.05 and EYES.has(fn):
		for e in EYES[fn]:
			var q := loc(e, fn)
			Ink.dot(self, q, 11.0, Color(1.0, 0.15, 0.05, 0.22 * glow))
			Ink.dot(self, q, 6.0, Color(1.0, 0.35, 0.1, 0.55 * glow))
			Ink.dot(self, q, 2.6, Color(1.0, 0.95, 0.7, 0.9 * glow))
