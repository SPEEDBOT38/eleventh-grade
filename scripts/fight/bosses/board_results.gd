extends "res://scripts/fight/bosses/monster_base.gd"
## ACT 3: BOARD RESULTS, a living notice board with a clock face and scythe. RED PEN BARRAGE (red-pen debuff), RESULT SLAM
## (FAILED stamp), TIME'S UP REAP, GRADE THEM! (answer golems), and clock-hand scythe sweeps from phase 2.

const HANDS := [Vector2(45, 232), Vector2(770, 282)]  ## fingertips in the "shout" frame
const CLOCK := {"idle": Vector2(400, 130), "attack": Vector2(352, 110), "shout": Vector2(430, 207), "hurt": Vector2(384, 227)}

var scythe = null
var grade_t := 6.0
var last_atk := ""
var _pen_t := 0.0
var _pen_i := 0


func _init() -> void:
	super()
	id = "board_results"
	display_name = "BOARD RESULTS"
	color = Color("c8a050")
	max_hp = 9000.0
	body = Vector2(112, 160)
	px = 0.24
	bxs = {"idle": 340.0, "attack": 307.0, "shout": 390.0, "hurt": 369.0, "idle2": 421.0, "idle3": 322.0, "move1": 309.0, "move2": 341.0, "wind2": 345.0, "strike2": 349.0, "ko": 282.0}
	walk_speed = 45.0
	ai_range = 90.0
	atk_gap = Vector2(2.5, 4.0)


func on_fight_start() -> void:
	arena.callout("RESULTS DAY. NO ONE PASSED.", Color("ff6060"), 1.5)
	hold("shout", 0.9)
	mark(1.0e6, func(c: CanvasItem, _k: float, age: float): _pen_marks(c, age), true)


func on_phase(n: int) -> void:
	hold("shout", 1.2)
	if n == 2:
		announce("TIME'S UP! PENCILS DOWN!", Color("ffd060"))
		scythe = add_hz("clock_scythe")
		atk_gap = Vector2(2.0, 3.5)
	else:
		announce("GRACE MARKS: DENIED!", Color("ff3030"))
		if scythe:
			scythe.interval = 4.2
		atk_gap = Vector2(1.6, 2.7)


func pick_attack():
	var names := ["RED PEN BARRAGE", "RESULT SLAM", "TIME'S UP REAP"]
	names.erase(last_atk)
	last_atk = names.pick_random()
	if forced() in names:
		last_atk = forced()
		atk_gap = Vector2(0.3, 0.5)
	match last_atk:
		"RESULT SLAM":
			return mk("RESULT SLAM", 0.95, 0.2, 0.8, 120.0, Rect2(-10, -150, 120, 150), Vector2(300, -280), 0.6, 3,
				{"wf": "wind2", "sf": "strike2", "hold": 0.3, "knockdown": true, "lunge": Vector2(190, 0), "lean_w": -0.2, "lean_s": 0.28,
				"callout": "RESULT SLAM!", "on_start": func(): lane_mark(0.95, 10.0, 150.0, 34.0, Color("e0302a")),
				"on_active_start": func(): _slam_fx()})
		"TIME'S UP REAP":
			return mk("TIME'S UP REAP", 0.7, 0.2, 0.6, 100.0, Rect2(5, -92, 135, 92), Vector2(260, -260), 0.55, 2,
				{"wf": "idle", "sf": "attack", "hold": 0.3, "knockdown": true, "lean_w": -0.18, "lean_s": 0.2, "callout": "TIME'S UP!",
				"on_active_start": func(): _reap_fx()})
	_pen_i = 0
	_pen_t = 0.0
	return mk("RED PEN BARRAGE", 0.6, 0.65, 0.55, 0.0, Rect2(), Vector2.ZERO, 0, 1,
		{"wf": "shout", "sf": "shout", "hold": 0.0, "lean_w": 0.0, "lean_s": 0.0, "callout": "RED PEN BARRAGE!",
		"on_active": func(d): _pen_tick(d)})


# ---------------------------------------------------------------- RED PEN BARRAGE
func _pen_tick(d: float) -> void:
	_pen_t -= d
	if _pen_t > 0.0 or _pen_i >= 6 + phase_n * 2:
		return
	_pen_t = 0.085
	var from := spot(HANDS[_pen_i % 2], "shout")
	_pen_i += 1
	var base := look_at_foe(from)
	var ang := randf_range(-0.2, 0.2)
	fire(from, base.rotated(ang) * 370.0, {"size": Vector2(26, 10), "dmg": 36.0, "kb": Vector2(100, -60), "life": 2.2, "tier": 1,
		"draw_fn": func(p): prop_draw(p, "pen", 34.0, 2.0, Color(3.0, 0.45, 0.45)),
		"on_hit": func(_p, tgt, _d): _red_pen(tgt)})
	arena.fx.hit(from, 1, Color("e02020"), {"dir": facing})
	Sfx.play("whoosh", -6.0, 1.7)


func _red_pen(tgt) -> void:
	tgt.add_buff("red_pen", 5.0, {"def": 1.15, "speed": 0.85})
	arena.fx.text_tag(tgt.position + Vector2(0, -tgt.body.y - 12.0), "RED PEN! -15% DEF", Color("ff4040"))


## persistent: scribbled red circle + cross over fighters carrying the red-pen debuff
func _pen_marks(c: CanvasItem, age: float) -> void:
	for f in foes():
		if not f.has_buff("red_pen"):
			continue
		var left: float = f.buffs["red_pen"]["t"]
		var ctr: Vector2 = f.position + Vector2(0, -f.body.y * 0.55)
		var r: float = f.body.y * 0.62
		var pts := PackedVector2Array()
		for i in 22:
			var a := TAU * i / 21.0 * 1.12 + 0.4
			pts.append(ctr + Vector2(cos(a) * r * 1.05, sin(a) * r * (0.95 + 0.06 * sin(a * 3.0))))
		var al := clampf(left, 0.0, 1.0)
		c.draw_polyline(pts, Color(Ink.INK, 0.5 * al), 5.0, true)
		c.draw_polyline(pts, Color(0.88, 0.1, 0.12, 0.9 * al), 2.6, true)
		var q := ctr + Vector2(r * 0.9, -r * 0.7)
		c.draw_line(q + Vector2(-6, -6), q + Vector2(6, 6), Color(0.88, 0.1, 0.12, al), 3.0)
		c.draw_line(q + Vector2(6, -6), q + Vector2(-6, 6), Color(0.88, 0.1, 0.12, al), 3.0)
		Ink.letter(c, ctr + Vector2(0, -r - 6.0), "-%d%%" % int(left * 3.0), 12.0, Color("ff4040"), {"outline": 2.0, "align": 1, "rot": -0.08})


# ---------------------------------------------------------------- RESULT SLAM / REAP
func _slam_fx() -> void:
	var p := position + Vector2(facing * 95.0, 0)
	arena.shake_screen(11.0)
	arena.fx.shockwave(p)
	arena.fx.dust(p, 10, facing)
	arena.fx.stamp(p + Vector2(0, -60), "FAILED", Color("e0302a"), 34)
	arena.cam_punch(p + Vector2(0, -50), 1.08, 0.35)
	arena.fx.word(p + Vector2(facing * 30.0, -110.0), "DHADAAM!", Color("ffd060"), 34.0, {"life": 0.8})
	Sfx.play("land", -2.0)
	for i in 8:
		_paper(p + Vector2(randf_range(-40, 60) * facing, -randf_range(20, 80)))


func _reap_fx() -> void:
	var a := position + Vector2(facing * 20.0, -90.0)
	var b := position + Vector2(facing * 130.0, -28.0)
	arena.fx.smear(a, b, Color("c8d0e0"), 30.0)
	arena.shake_screen(6.0)
	arena.fx.word(position + Vector2(facing * 90.0, -100.0), "SHHK!", Color("e8eef8"), 30.0, {"life": 0.6})


func _paper(p: Vector2) -> void:
	var vx := randf_range(-60, 60)
	var rot0 := randf() * TAU
	var fn := func(c: CanvasItem, e: Dictionary, k: float):
		var q: Vector2 = e["pos"] + Vector2(vx * k, -30.0 * k + 60.0 * k * k)
		var u := Vector2.from_angle(rot0 + k * 7.0) * 6.0
		var v := Vector2.from_angle(rot0 + k * 7.0 + PI * 0.5) * 8.0
		Ink.poly(c, [q - u - v, q + u - v, q + u + v, q - u + v], Color(0.96, 0.94, 0.88, 1.0 - k * k), 1.0)
	arena.add_fx({"life": 0.9, "pos": p, "draw": fn})


# ---------------------------------------------------------------- GRADE THEM!
func boss_process(d: float) -> void:
	glow = move_toward(glow, 1.0 if phase_n >= 3 else 0.0, d * 2.0)
	if forced() == "GRADE THEM!":
		grade_t = minf(grade_t, 0.3)
	grade_t -= d
	if grade_t <= 0.0 and state in ["idle", "walk"] and move == null and minion_count() < 1 + int(ceil(phase_n * 0.5)):
		grade_t = 10.0
		queue_attack(mk("GRADE THEM!", 0.7, 0.1, 0.6, 0.0, Rect2(), Vector2.ZERO, 0, 1,
			{"wf": "shout", "sf": "shout", "callout": "CHECK THEIR ANSWERS!", "on_active_start": func(): _golems()}))


func _golems() -> void:
	for i in 2:
		var x := clampf(position.x + (-90.0 if i == 0 else 90.0), 40.0, 600.0)
		arena.add_fighter(team, {"kit": "answer_golem"}, Vector2(x, arena.FLOOR_Y))
		arena.fx.dust(Vector2(x, arena.FLOOR_Y), 8, 0)
		arena.fx.word(Vector2(x, arena.FLOOR_Y - 70.0), "A+!", Color("ffd060"), 28.0, {"life": 0.8})
		for j in 5:
			_paper(Vector2(x, arena.FLOOR_Y - 30.0))
	arena.shake_screen(5.0)


# ---------------------------------------------------------------- look
func deco(fn: String) -> void:
	# loose graded papers drifting around the board
	var ctr := Vector2(0, -body.y * 0.55)
	for i in 4:
		var a := anim_t * (0.5 + 0.12 * i) + i * TAU / 4.0
		var p := ctr + Vector2(cos(a) * (78.0 + 8.0 * i), sin(a) * 40.0 - 6.0 * sin(anim_t * 2.0 + i))
		var u := Vector2.from_angle(a * 1.3) * 6.0
		var v := Vector2.from_angle(a * 1.3 + PI * 0.5) * 8.0
		Ink.poly(self, [p - u - v, p + u - v, p + u + v, p - u + v], Color("f6efdc"), 1.0)
		draw_line(p - u * 0.4, p + u * 0.4, Color("e0302a"), 1.0)
	# ticking red second hand (races when enraged)
	if CLOCK.has(fn):
		var cp: Vector2 = loc(CLOCK[fn], fn)
		var ang := anim_t * (TAU / 6.0 if glow < 0.5 else TAU / 1.2) - PI / 2.0
		var tip := cp + Vector2.from_angle(ang) * 19.0
		draw_line(cp, tip, Color(Ink.INK, 0.9), 3.0)
		draw_line(cp, tip, Color("e0302a"), 1.6)
		Ink.dot(self, cp, 2.4, Color("e0302a"))
		if glow > 0.05:
			Ink.dot(self, cp, 26.0, Color(1.0, 0.15, 0.1, 0.12 * glow * (0.6 + 0.4 * sin(anim_t * 10.0))))
