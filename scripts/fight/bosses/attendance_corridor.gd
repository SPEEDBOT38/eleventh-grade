extends "res://scripts/fight/bosses/monster_base.gd"
## ATTENDANCE stage 2: THE EYE, a cable-hung ball of CCTV cameras. LASER SWEEP (charge -> fire), ZOOM IN (lock-on shots),
## DISCIPLINE NOTICE (paper volley), and moving walls from phase 2.

const FL := 38.0
const LENS := {"idle": Vector2(395, 445), "charge": Vector2(398, 445), "fire": Vector2(490, 390), "hurt": Vector2(449, 325)}

var laser = null
var laser2 = null
var walls = null
var charge := 0.0
var last_atk := ""
var _shots := 0
var _shot_t := 0.0
var zoom := {}  ## {"p": Vector2 locked target}


func _init() -> void:
	super()
	id = "attendance_corridor"
	display_name = "THE EYE"
	color = Color("5a6a8a")
	max_hp = 7500.0
	body = Vector2(100, 98)
	px = 0.2
	bxs = {"idle": 395.0, "charge": 398.0, "fire": 490.0, "hurt": 449.0, "idle2": 404.0, "idle3": 353.0, "move1": 524.0, "move2": 483.0, "wind2": 419.0, "strike2": 454.0, "roar": 412.0}
	float_y = FL
	walk_speed = 60.0
	ai_range = 150.0
	wall_bound = false
	atk_gap = Vector2(1.4, 2.4)


func setup_arena(_a) -> void:
	laser = add_hz("cctv_laser")
	laser.auto = false


func on_fight_start() -> void:
	arena.callout("SMILE! YOU'RE ON CAMERA", Color("ff6060"), 1.4)
	hold("fire", 0.7)


func on_phase(n: int) -> void:
	hold("roar", 1.2)
	if n == 2:
		announce("THE WALLS ARE REARRANGING!", Color("ffb040"))
		walls = add_hz("moving_walls")
		atk_gap = Vector2(1.1, 2.0)
	else:
		announce("ALL CAMERAS ON YOU!", Color("ff3030"))
		laser2 = add_hz("cctv_laser")
		laser2.auto = false
		if walls:
			walls.interval = 5.5
		atk_gap = Vector2(0.9, 1.6)


func eye_pos() -> Vector2:
	var fn := cur_frame()
	return spot(LENS.get(fn, LENS["idle"]), fn)


func pick_attack():
	var names := ["LASER SWEEP", "ZOOM IN", "DISCIPLINE NOTICE"]
	names.erase(last_atk)
	last_atk = names.pick_random()
	if forced() in names:
		last_atk = forced()
		atk_gap = Vector2(0.3, 0.5)
	match last_atk:
		"LASER SWEEP":
			return mk("LASER SWEEP", 1.0, 1.1, 0.5, 0.0, Rect2(), Vector2.ZERO, 0, 1,
				{"wf": "charge", "sf": "fire", "hold": 0.0, "callout": "LASER SWEEP!", "lean_w": 0.0, "lean_s": 0.0,
				"on_start": func(): _sweep(laser, 1.0)})
		"ZOOM IN":
			return mk("ZOOM IN", 0.85, 0.5, 0.6, 0.0, Rect2(), Vector2.ZERO, 0, 2,
				{"wf": "wind2", "sf": "strike2", "callout": "ZOOM IN!", "lean_w": 0.0, "lean_s": 0.0,
				"on_start": func(): _zoom_start(), "on_update": func(d): _zoom_update(d), "on_active_start": func(): _zoom_arm(),
				"on_active": func(d): _zoom_fire(d)})
	return mk("DISCIPLINE NOTICE", 0.6, 0.12, 0.5, 0.0, Rect2(), Vector2.ZERO, 0, 1,
		{"wf": "wind2", "sf": "strike2", "callout": "DISCIPLINE NOTICE!", "on_active_start": func(): _notices()})


# ---------------------------------------------------------------- LASER SWEEP
func _sweep(lz, s: float) -> void:
	if lz == null:
		return
	var e = enemy()
	var tgt: Vector2 = e.position + Vector2(0, -20) if e else Vector2(320, 300)
	var from := spot(LENS["charge"], "charge")
	var base := (tgt - from).angle()
	var sg: float = s if randf() < 0.5 else -s
	lz.src = from
	lz.begin(base - 0.75 * sg, base + 0.75 * sg, 1.0, 1.1)
	if phase_n >= 3 and laser2 and lz == laser:
		laser2.src = from
		laser2.begin(base + 0.75 * sg, base - 0.75 * sg, 1.0, 1.1)


# ---------------------------------------------------------------- ZOOM IN
func _zoom_start() -> void:
	var e = enemy()
	zoom = {"p": (e.position + Vector2(0, -34)) if e else Vector2(320, 280)}
	var z := zoom
	var fn := func(c: CanvasItem, _k: float, age: float):
		var p: Vector2 = z["p"]
		var lock := clampf((age - 0.5) / 0.25, 0.0, 1.0)
		var col := Color("ffd24a").lerp(Color("ff2a2a"), lock)
		var r := lerpf(46.0, 20.0, minf(age / 0.8, 1.0))
		Ink.ring(c, p, r, 3.0, Color(col, 0.9), 1.2)
		for i in 4:
			var a := PI * 0.5 * i + age * (1.0 - lock) * 3.0
			var d := Vector2.from_angle(a)
			c.draw_line(p + d * (r - 8.0), p + d * (r + 12.0), Ink.INK, 5.0)
			c.draw_line(p + d * (r - 8.0), p + d * (r + 12.0), col, 2.5)
		Ink.dot(c, p, 3.0, col)
		Ink.letter(c, p + Vector2(0, -r - 10.0), "LOCKED!" if lock > 0.5 else "TRACKING...", 12.0 + 4.0 * lock, col,
			{"outline": 2.0, "align": 1})
	mark(0.85, fn, true)


func _zoom_update(d: float) -> void:
	if move_t < 0.5:
		var e = enemy()
		if e and not zoom.is_empty():
			zoom["p"] = (zoom["p"] as Vector2).move_toward(e.position + Vector2(0, -34), 300.0 * d)
	var k: float = clampf(move_t / 0.8, 0.0, 1.0)
	if move_t < 0.85:
		var s := 1.0 + 0.16 * k
		sq_extra = Vector2(s, s)
	charge = k


func _zoom_arm() -> void:
	_shots = 0
	_shot_t = 0.0


func _zoom_fire(d: float) -> void:
	_shot_t -= d
	if _shot_t > 0.0 or _shots >= 3 or zoom.is_empty():
		return
	_shot_t = 0.15
	_shots += 1
	var from := eye_pos()
	var dir: Vector2 = ((zoom["p"] as Vector2) - from).normalized().rotated(randf_range(-0.04, 0.04))
	fire(from, dir * 560.0, {"size": Vector2(30, 10), "dmg": 45.0, "kb": Vector2(140, -120), "life": 1.6, "tier": 2, "hitstun": 0.35,
		"clash": false, "draw_fn": func(p): _draw_bolt(p)})
	arena.fx.hit(from, 2, Color("ff4040"), {"dir": facing, "word": "ZAP!"})
	arena.shake_screen(4.0)
	Sfx.play("blast", -8.0, 1.6)


func _draw_bolt(p) -> void:
	p.draw_set_transform(Vector2.ZERO, p.vel.angle(), Vector2.ONE)
	Ink.dot(p, Vector2.ZERO, 14.0, Color(1, 0.2, 0.2, 0.25))
	Ink.capsule(p, Vector2(-14, 0), Vector2(12, 0), 5.0, 3.5, Color("ff3030"), 1.2)
	p.draw_line(Vector2(-12, 0), Vector2(10, 0), Color("ffe8e0"), 2.0)
	p.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- DISCIPLINE NOTICE
func _notices() -> void:
	var from := eye_pos()
	var base := look_at_foe(from)
	var n := 2 + phase_n
	for i in n:
		var a := (i - (n - 1) * 0.5) * 0.28
		fire(from, base.rotated(a) * 260.0, {"size": Vector2(26, 26), "dmg": 52.0, "kb": Vector2(160, -100), "draw_fn": func(p): prop_draw(p, "report_card", 40.0, 0.0, Color.WHITE, 7.0),
			"life": 2.6, "hitstun": 0.35})
	arena.fx.word(from + Vector2(facing * 40, -30), "NOTICE!", Color("fff8d0"), 32.0, {"life": 0.7})
	arena.screen_flash(0.3, Color.WHITE)
	Sfx.play("blast", -6.0, 1.5)


# ---------------------------------------------------------------- state
func boss_process(d: float) -> void:
	if move == null:
		float_y = move_toward(float_y, FL, 160.0 * d)
	var e := eye_pos()
	if laser and laser.st >= 0.0 and not laser.auto:
		laser.src = e
	if laser2 and laser2.st >= 0.0:
		laser2.src = e
	var charging: bool = state == "attack" and move != null and move_t < float(move.get("startup", 0.0)) and (move["name"] == "LASER SWEEP" or move["name"] == "ZOOM IN")
	charge = move_toward(charge, 1.0 if charging else 0.0, d * 2.5)
	glow = move_toward(glow, 1.0 if phase_n >= 3 else 0.0, d * 2.0)


const TRUNK := {"idle": Vector2(-82, 30), "charge": Vector2(-84, -14), "fire": Vector2(-104, -8)}


func deco(fn: String) -> void:
	# ceiling cable trunk: hides the cut where the sprite's cables end and runs up off-screen
	if TRUNK.has(fn):
		var fr := Sprites.frame(id, fn)
		var topy := -(float(fr["ay"]) - 8.0) * px
		var span: Vector2 = TRUNK[fn]
		var x0 := span.x if facing > 0 else -span.y
		var x1 := span.y if facing > 0 else -span.x
		var mid := (x0 + x1) * 0.5
		var sway := sin(anim_t * 1.3) * 2.0
		var top_world := -position.y - 30.0
		var hull := PackedVector2Array([Vector2(x0, topy + 6.0), Vector2(x1, topy + 6.0), Vector2(mid + 22.0 + sway, topy - 44.0), Vector2(mid + 22.0 + sway, top_world),
			Vector2(mid - 22.0 + sway, top_world), Vector2(mid - 22.0 + sway, topy - 44.0)])
		Ink.poly(self, hull, Color("26262e"), 2.0)
		for i in 5:
			var cxp := lerpf(mid - 15.0, mid + 15.0, i / 4.0) + sway
			draw_line(Vector2(cxp, topy - 40.0), Vector2(cxp, top_world), Color(1, 1, 1, 0.07), 1.0)
		for yy in [topy - 18.0, topy - 70.0, topy - 130.0]:
			Ink.poly(self, [Vector2(mid - 25.0 + sway, yy), Vector2(mid + 25.0 + sway, yy), Vector2(mid + 25.0 + sway, yy + 7.0), Vector2(mid - 25.0 + sway, yy + 7.0)], Color("5a5a68"), 1.2)
	var lp: Vector2 = loc(LENS.get(fn, LENS["idle"]), fn)
	# charge: converging sparks + swelling lens glow
	if charge > 0.05:
		var r := 30.0 + 10.0 * charge
		Ink.dot(self, lp, r, Color(1, 0.15, 0.1, 0.18 * charge))
		Ink.dot(self, lp, r * 0.6, Color(1, 0.3, 0.2, 0.3 * charge))
		for i in 9:
			var a := TAU * i / 9.0 + anim_t * 2.0
			var ph := fmod(anim_t * 2.2 + i * 0.37, 1.0)
			var q := lp + Vector2.from_angle(a) * lerpf(70.0, 10.0, ph)
			Ink.dot(self, q, 2.2, Color(1, 0.85, 0.6, ph))
	# firing flare
	if fn == "fire" and state == "attack":
		Ink.burst(self, lp, 14.0, 46.0 + 10.0 * sin(anim_t * 30.0), 10, Color(1, 0.35, 0.3, 0.55), 1.0, anim_t * 6.0)
	# status LED + REC (always on)
	var rec := loc(Vector2(430, 230) if fn != "hurt" else Vector2(480, 150), fn)
	Ink.dot(self, rec, 3.0, Color("ff2020") if int(anim_t * 2.0) % 2 == 0 else Color("701010"))
	if glow > 0.05:
		Ink.dot(self, lp, 36.0, Color(1, 0.1, 0.1, 0.12 * glow * (0.6 + 0.4 * sin(anim_t * 10.0))))
