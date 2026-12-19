extends "res://scripts/fight/fighter.gd"
## ADI "FULL MARKS". The sprite is the HUD: the counter (0..100) floats beside his gold fist in Bangers.
## Landed hits fill it, a clean hit taken shatters it. IOU: every 25 stored = next special free + 1 tier.
## Hand anchors (units, incl. draw_scale): jab 26,-43  low 32,-35  heavy 36,-37  launcher 25,-44  sweep 28,-4  sp1 35,-46
## sp2 32,-47  sp4 32,-41  super 27,-34  tagin 25,-32  (hitboxes below cover the fist / ruler tip).

const Ink = preload("res://scripts/art/ink.gd")

var counter := 0.0  ## 0..100
var stored_damage := 0.0  ## damage dealt since the last reset (FULL MARKS payload)
var iou := 0
var iou_next := 25.0
var history: Array = []  ## last 6 landed hits [{name, dmg, frame}]
var special_cd := 0.0
var _maxed := false
var _guard_t := 0.0
var _guard_age := 0.0
var _rev: Array = []
var _rev_t := 0.0
var _pop_t := 0.0
var _pop_txt := ""
var _said_intro := false
var _said_win := false
var _perk_said := false


func _init() -> void:
	id = "hero"
	display_name = "ADI"
	color = Color("d6dae4")
	walk_speed = 125.0
	ai_range = 44.0
	art = {"shirt": Color("e4e6ee"), "pants": Color("6c7384"), "hair": Color("231a1a"), "hair_style": "side"}


func setup_arena(_a) -> void:
	Sfx.register("trombone", {"parts": [
		{"wave": "saw", "f0": 233, "f1": 233, "dur": 0.16, "vol": 0.3}, {"wave": "saw", "f0": 220, "f1": 220, "dur": 0.16, "vol": 0.3},
		{"wave": "saw", "f0": 208, "f1": 208, "dur": 0.16, "vol": 0.3}, {"wave": "saw", "f0": 196, "f1": 140, "dur": 0.5, "vol": 0.3}]})


func _perk() -> bool:  ## lv8 perk: marks never drop below 10 when hit (half-decay instead of a full shatter)
	return Game.has_method("char_level") and Game.char_level("hero") >= 8


# ---------------------------------------------------------------- counter
func grant_full_marks() -> void:  ## the final boss calls this
	counter = 100.0
	stored_damage = maxf(stored_damage, 300.0)
	iou_next = 125.0
	_maxed = true
	if arena:
		arena.callout("FULL MARKS!", Art.GOLD, 1.4)
		arena.screen_flash(0.6, Art.GOLD)


func _pop(txt: String) -> void:
	_pop_t = 0.9
	_pop_txt = txt
	if arena:
		arena.fx.word(anchor_world("hand_f") + Vector2(facing * 10, -26), txt, Art.GOLD, 16, {"life": 0.7})
		arena.fx.krackle(anchor_world("hand_f"), 11.0, Art.GOLD)


func add_counter(n: float) -> void:
	var before := counter
	counter = minf(100.0, counter + n)
	for m in [25.0, 50.0, 75.0]:
		if before < m and counter >= m and arena:
			_pop("IOU!")
	while counter >= iou_next and iou_next <= 100.0:
		iou += 1
		iou_next += 25.0
		if arena:
			if not arena.data.get("iou_big", false):  # the big callout once per fight; later just the small IOU! pop
				arena.data["iou_big"] = true
				arena.callout("IOU! NEXT SPECIAL FREE", Art.GOLD, 0.8)
	if counter >= 100.0 and not _maxed:
		_maxed = true
		if arena:
			arena.callout("FULL MARKS READY - PRESS SUPER!", Art.GOLD, 1.4)
			arena.screen_flash(0.4, Art.GOLD)
			arena.fx.ring(anchor_world("hand_f"), Art.GOLD)
			Sfx.play("bell")


func _reset_counter() -> void:
	counter = 0.0
	stored_damage = 0.0
	iou = 0
	iou_next = 25.0
	_maxed = false


func on_hit_landed(_def, dmg: float, mv: Dictionary) -> void:
	if mv.get("phantom", false) or mv.get("full_marks", false):
		return
	add_counter(maxf(1.0, dmg / 10.0))
	stored_damage += dmg
	var fr: String = str((mv.get("frames", {}) as Dictionary).get("strike", Rig.ATTACKS.get(str(mv.get("_anim", "punch")), ["jab", ""])[0]))
	history.append({"name": mv.get("name", "HIT"), "dmg": dmg, "frame": fr})
	if history.size() > 6:
		history.pop_front()


func on_hit_taken(_att, _dmg: float, _mv: Dictionary) -> void:
	if counter >= 10.0 and arena:
		if _perk():
			if not _perk_said:
				_perk_said = true
				arena.callout("GRACE MARKS: HALF KEPT", Art.GOLD, 0.8)
			counter *= 0.5
			stored_damage *= 0.5
			_maxed = counter >= 100.0
			return
		_shatter()
	_reset_counter()


func _shatter() -> void:
	var p := anchor_world("hand_f") + Vector2(facing * 10 * unit, -10 * unit)
	var txt := str(int(counter))
	var seed_ := randi() % 1000
	arena.fx.word(p + Vector2(0, -14), "CRACK!", Color("b8bcc8"), 26, {"life": 0.7})
	arena.fx.krackle(p, 26.0, Color("c8ccd8"))
	arena.fx.hit(p, 1, Color("dfe4f0"), {"dir": facing})
	arena.callout("MARKS LOST... " + txt, Color("999999"), 0.9)
	Sfx.play("trombone", -4.0)
	arena.add_fx({"life": 0.8, "pos": p, "txt": txt, "sd": seed_, "draw": _shatter_draw})


func _shatter_draw(c, e, k: float) -> void:
	var p: Vector2 = e["pos"]
	var a := 1.0 - k
	var txt: String = e["txt"]
	var n := txt.length()
	for i in n:  # the digits break apart and fall
		var dir := -1.0 if i % 2 == 0 else 1.0
		var q := p + Vector2(dir * k * 26.0 + (i - n * 0.5) * 8.0, k * k * 60.0 - 8.0)
		Ink.letter(c, q, txt[i], 20.0, Color(Art.GOLD, a), {"outline": 2.0, "rot": dir * k * 2.2, "align": 1})
	for i in 9:  # glass shards
		var ang := TAU * i / 9.0 + float(e["sd"]) * 0.01
		var d := Vector2.from_angle(ang)
		var q := p + d * (6.0 + k * 40.0) + Vector2(0, k * k * 40.0)
		var tri := PackedVector2Array([q, q + d.rotated(0.5) * 8.0, q + d.rotated(-0.7) * 5.0])
		c.draw_colored_polygon(tri, Color(0.85, 0.9, 1.0, a * 0.8))
		c.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.1, 0.08, 0.15, a), 1.0)


func hud_text() -> String:
	if counter >= 100.0:
		return "FULL MARKS!"
	return "MARKS %d%s" % [int(counter), ("  IOU x%d" % iou) if iou > 0 else ""]


func char_process(d: float) -> void:
	special_cd = maxf(0.0, special_cd - d)
	_pop_t = maxf(0.0, _pop_t - d)
	if _guard_t > 0.0:
		_guard_t -= d
		_guard_age += d
	if arena:
		if arena.phase == "intro" and not _said_intro and state != "bench":
			_said_intro = true
			if Game.mode == "free" and arena.params.has("config") and not Game.cli.has("storyfx"):  # versus mode only
				arena.callout("ADI: Sir, ek minute. Marks gin lo.", Art.GOLD, 1.2)
		elif arena.phase == "end" and not _said_win and team == arena.winner:
			_said_win = true
			arena.callout("ADI: Full marks. Hisaab barabar.", Art.GOLD, 1.4)


func can_afford(mv: Dictionary) -> bool:
	if mv.has("cd"):
		if mv.get("iou", false):
			iou -= 1
			_pop("IOU CASHED!")
		elif special_cd > 0.0:
			return false
		else:
			special_cd = float(mv["cd"])
	return true


# ---------------------------------------------------------------- weapon reach
func _reach() -> float:  ## total ruler reach from the feet, in units (sprite ruler tip is at ~37)
	if Game.flag("yardstick"):
		return 120.0
	if Game.flag("folding_ruler"):
		return 78.0
	if Game.flag("ruler"):
		return 70.0
	return 44.0


func _mark(t, _d: float) -> void:
	t.add_buff("marked", 6.0)


func _iou(mv: Dictionary) -> Dictionary:
	if iou > 0:
		mv["iou"] = true
		mv["dmg"] = float(mv["dmg"]) + 25.0
		mv["tier"] = mini(3, int(mv["tier"]) + 1)
	return mv


func _slow(rate: float) -> Callable:
	return func(d): vel.x = move_toward(vel.x, 0.0, rate * d)


# ---------------------------------------------------------------- normals
func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR JAB", 0.05, 0.08, 0.14, 32, Rect2(4, -51, 20, 16), Vector2(90, 40), 0.3, 1, {"anim": "air_punch", "guard": "high", "frames": {"strike": "air_light"}})
			match dir:
				"d":
					return mk("LOW JAB", 0.06, 0.06, 0.14, 30, Rect2(8, -12, 22, 12), Vector2(80, 0), 0.25, 1, {"pose": "low", "guard": "low", "anim": "kick_low", "frames": {"strike": "sweep"}})
				"f":
					return mk("CROSS", 0.09, 0.06, 0.17, 42, Rect2(10, -43, 24, 14), Vector2(150, 0), 0.3, 1, {"anim": "punch", "frames": {"strike": "low"}, "lunge": Vector2(110, 0), "on_update": _slow(500.0)})
				"u":
					return mk("RISING JAB", 0.07, 0.06, 0.16, 37, Rect2(8, -62, 22, 26), Vector2(40, -160), 0.3, 1, {"pose": "high", "frames": {"strike": "jab2"}})
			return mk("JAB", 0.07, 0.05, 0.12, 35, Rect2(8, -50, 22, 14), Vector2(90, 0), 0.25, 1, {"frames": {"strike": "jab"}})
		"heavy":
			if air:
				return mk("AIR SMASH", 0.1, 0.1, 0.2, 80, Rect2(0, -54, 22, 36), Vector2(120, 200), 0.4, 2, {"anim": "air_slam", "guard": "high", "frames": {"strike": "air_heavy"}})
			match dir:
				"u":
					return mk("UPPERCUT", 0.1, 0.08, 0.3, 85, Rect2(6, -66, 22, 40), Vector2(40, -430), 0.6, 2, {"pose": "high", "launch": true, "knockdown": true, "frames": {"wind": "crouch", "strike": "launcher"}})
				"d":
					return mk("SLIDE-STEP", 0.08, 0.16, 0.26, 70, Rect2(8, -14, 22, 14), Vector2(180, 0), 0.4, 2, {"pose": "low", "guard": "low", "lunge": Vector2(300, 0), "on_update": _slow(900.0), "knockdown": true, "frames": {"wind": "crouch", "strike": "sweep"}})
				"f":
					return mk("OVERHAND", 0.14, 0.08, 0.28, 90, Rect2(10, -50, 30, 26), Vector2(260, -80), 0.45, 2, {"guard": "high", "lunge": Vector2(150, 0), "on_update": _slow(450.0), "frames": {"wind": "heavy_wind", "strike": "heavy"}})
			return mk("HOOK", 0.11, 0.08, 0.24, 85, Rect2(8, -48, 30, 22), Vector2(220, -60), 0.4, 2, {"frames": {"wind": "heavy_wind", "strike": "heavy"}})
		"special":
			return _special(dir, air)
		"taunt":
			return mk("TAUNT", 0.1, 0.0, 0.6, 0, Rect2(), Vector2.ZERO, 0, 0, {"on_start": func(): arena.taunt(self)})
	return null


func ai_moves() -> Array:
	var full := func(f): return f.counter >= 100.0
	return [
		{"btn": "light", "dir": "n", "w": 2.0}, {"btn": "light", "dir": "f"}, {"btn": "light", "dir": "d", "tag": "low"},
		{"btn": "heavy", "dir": "n"}, {"btn": "heavy", "dir": "f", "tag": "overhead"}, {"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]},
		{"btn": "heavy", "dir": "d", "tag": "low"},
		{"btn": "special", "dir": "n", "tag": ["zone", "poke"], "min": 30.0, "max": 130.0},
		{"btn": "special", "dir": "f", "tag": "heavy"},
		{"btn": "special", "dir": "d", "tag": "reversal", "need": func(f): return f.special_cd <= 0.0 or f.iou > 0},
		{"btn": "special", "dir": "u", "tag": "antiair", "need": full},
	]


func _special(dir: String, air: bool):
	var r := _reach()
	if air:
		return _iou(mk("RULER DROP", 0.1, 0.15, 0.2, 90, Rect2(0, -54, 30, 52), Vector2(120, 200), 0.4, 2, {"anim": "air_slam", "guard": "high", "frames": {"strike": "air_heavy"}, "cd": 1.5, "on_hit": _mark}))
	match dir:
		"f":
			return _iou(mk("CROSS-OUT", 0.16, 0.1, 0.28, 100, Rect2(10, -50, 28, 18), Vector2(260, -60), 0.45, 2,
				{"anim": "cross", "frames": {"wind": "heavy_wind", "strike": "sp4"}, "lunge": Vector2(240, 0), "on_update": _slow(600.0), "cd": 1.8, "on_hit": _mark, "callout": "CROSS-OUT!"}))
		"d":
			return _measure_twice()
		"u":
			if counter >= 100.0:
				return _full_marks_move()
			return _iou(mk("GRADE UP", 0.1, 0.1, 0.3, 90, Rect2(6, -68, 24, 44), Vector2(60, -420), 0.6, 2, {"pose": "high", "launch": true, "frames": {"wind": "crouch", "strike": "launcher"}, "cd": 2.0, "knockdown": true, "callout": "GRADE UP!"}))
	var multi := 2 if Game.flag("folding_ruler") else 1
	var gold := Game.flag("yardstick")
	return _iou(mk("RULER REACH", 0.14, 0.09 * multi, 0.26, 100 if gold else 85, Rect2(8, -54, r - 8.0, 16), Vector2(220, -30), 0.4, 2,
		{"anim": "throw_item", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "multi": multi, "multi_gap": 0.09, "rl": r, "cd": 1.2, "on_hit": _mark, "spark_color": Art.GOLD if gold else Color.WHITE}))


# MEASURE TWICE: guard-counter stance (sp2_wind), CUT ONCE counter slash (sp2)
func _measure_twice() -> Dictionary:
	return _iou(mk("MEASURE TWICE", 0.02, 0.5, 0.25, 0, Rect2(), Vector2.ZERO, 0, 1,
		{"pose": "mid", "anim": "cast", "frames": {"wind": "sp2_wind", "strike": "sp2_wind"}, "cd": 2.5, "callout": "MEASURE TWICE...", "on_start": _guard_start, "on_end": _guard_end}))


func _guard_start() -> void:
	_guard_t = 0.5
	_guard_age = 0.0


func _guard_end() -> void:
	_guard_t = 0.0


func on_before_hit(att, mv: Dictionary) -> bool:
	if _guard_t > 0.0 and state == "attack" and move != null and move.get("name", "") == "MEASURE TWICE":
		var perfect := _guard_age < 0.12
		_guard_t = 0.0
		if att != null and att.position.x != position.x:
			facing = 1 if att.position.x > position.x else -1
		var cm := mk("CUT ONCE", 0.02, 0.1, 0.3, 160.0 if perfect else 110.0, Rect2(0, -58, _reach() + 4.0, 24), Vector2(320, -120) if perfect else Vector2(220, -60), 0.5, 3 if perfect else 2,
			{"invuln": 0.4, "knockdown": perfect, "anim": "cross", "frames": {"wind": "sp2", "strike": "sp2"}, "rl": _reach(), "on_hit": _mark, "spark_color": Art.GOLD})
		if perfect:
			add_counter(30.0)
			arena.callout("PERFECT! +30", Art.GOLD, 0.9)
			arena.screen_flash(0.5, Art.GOLD)
			arena.hitstop_frames(8)
			arena.fx.ring(position + Vector2(facing * 14, -34), Art.GOLD)
			arena.fx.speed_burst(position + Vector2(facing * 20, -36), Art.GOLD)
			arena.fx.word(position + Vector2(facing * 10, -80), "PERFECT!", Art.GOLD, 26)
		else:
			add_counter(5.0)
			arena.callout("COUNTERED!", color, 0.6)
		arena.spark(position + Vector2(facing * 20, -30), 2, Art.GOLD)
		Sfx.play("block")
		start_move(cm)
		return false
	return true


# ---------------------------------------------------------------- supers
func super_move():
	if counter >= 100.0:
		return _full_marks_move()
	return _reeval_move()


## sp3 wind-up -> sp4 strike. Damage = everything stored. Time-stops, cut-in (super flag), radial gold crack on connect.
func _full_marks_move() -> Dictionary:
	var dmg := clampf(maxf(300.0, stored_damage), 300.0, 520.0)
	return mk("FULL MARKS", 0.6, 0.12, 0.7, dmg, Rect2(10, -58, 30, 34), Vector2(520, -300), 1.0, 3,
		{"full_marks": true, "stagger_boss": true, "unblockable": true, "knockdown": true, "pose": "high", "meter_cost": 0.0, "super": true, "anim": "cross",
		"frames": {"wind": "sp3", "strike": "sp4"}, "invuln": 1.5, "spark_color": Art.GOLD, "callout": "FULL MARKS!",
		"tagline": "Poore marks. Poora hisaab. Ab rona mat.", "on_active_start": _fm_active, "on_update": _fm_tick, "on_hit": _fm_hit})


func _fm_tick(_d: float) -> void:  ## fists blaze during the wind-up
	if move_t < float(move["startup"]) and arena.hitstop <= 0.0 and int(move_t * 60.0) % 5 == 0:
		arena.fx.krackle(anchor_world("hand_f"), 16.0, Art.GOLD)


func _fm_active() -> void:
	arena.screen_flash(0.5, Art.GOLD)
	arena.fx.ring(position + Vector2(0, -30), Art.GOLD)
	arena.fx.speed_burst(anchor_world("hand_f"), Art.GOLD)
	arena.cam_punch(position + Vector2(facing * 30, -40), 1.5, 0.4)


func _fm_hit(t, _d: float) -> void:
	var at: Vector2 = t.position + Vector2(0, -30)
	arena.fx.crack(at, Art.GOLD)
	arena.impact(at, Art.GOLD, 4)
	arena.hitstop = 0.6  # time stops
	arena.screen_flash(1.0, Art.GOLD)
	arena.shake_screen(14.0)
	arena.stamp("FULL MARKS", Vector2(320, 170), Art.GOLD, 1.9, 28)
	arena.fx.word(at + Vector2(0, -50), "PATAAK!", Art.GOLD, 40, {"life": 1.0})
	_reset_counter()


func _reeval_move() -> Dictionary:
	var hs: Array = history.duplicate(true)
	if hs.is_empty():
		for i in 6:
			hs.append({"name": "JAB", "dmg": 38.0, "frame": ["jab", "heavy", "launcher"][i % 3]})
	var n := hs.size()
	return mk("RE-EVALUATION", 0.35, 0.09 * n + 0.1, 0.45, 0, Rect2(), Vector2.ZERO, 0, 3,
		{"callout": "RE-EVALUATION!", "meter_cost": 100.0, "invuln": 0.9 + 0.09 * n, "pose": "high", "anim": "cast",
		"tagline": "Copy check karo. Har galti phir se.", "frames": {"wind": "super_wind", "strike": "super"},
		"on_active_start": _reeval_start.bind(hs), "on_update": _reeval_tick})


func _reeval_start(hs: Array) -> void:
	_rev = hs.duplicate(true)
	_rev_t = 0.0
	arena.shake_screen(4.0)
	arena.fx.krackle(anchor_world("hand_f"), 24.0, Art.GOLD)


func _reeval_tick(d: float) -> void:
	if move == null or move_t < 0.35:
		return
	if _rev.is_empty():
		move["frames"] = {"wind": "super_wind", "strike": "super2"}
		return
	_rev_t -= d
	if _rev_t > 0.0:
		return
	_rev_t = 0.09
	var e = enemy()
	if e == null or not e.hittable():
		_rev.clear()
		return
	var h: Dictionary = _rev.pop_front()
	var last := _rev.is_empty()
	facing = 1 if e.position.x > position.x else -1
	_ghost(position, facing, str(h.get("frame", "jab")))
	position.x = clampf(e.position.x - facing * (24.0 + randf_range(0, 12)), arena.WALL_L + 12, arena.WALL_R - 12)
	_ghost(position + Vector2(-facing * 14, 0), facing, str(h.get("frame", "jab")))
	var m := {"name": "RE-EVAL", "dmg": float(h["dmg"]), "kb": Vector2(380, -160) if last else Vector2(40, -20), "hitstun": 0.5,
		"blockstun": 0.0, "tier": 2 if last else 1, "phantom": true, "unblockable": true, "knockdown": last, "spark_color": Art.GOLD}
	arena.apply_hit(self, e, m, e.position + Vector2(randf_range(-10, 10), -30 + randf_range(-12, 12)), self)
	arena.fx.word(e.position + Vector2(randf_range(-18, 18), -64), str(h["name"]), Art.GOLD, 16, {"life": 0.4})
	if last:
		arena.shake_screen(8.0)
		arena.screen_flash(0.5, Art.GOLD)


## Gold phantom replay of a past strike (rig silhouette).
func _ghost(p: Vector2, f: int, frame: String) -> void:
	var r := get_rig()
	var g := Rig.new(r.look)
	g._fname = frame
	var u := unit * draw_scale
	arena.fx.ghost(func(c, cl, _k): g.draw_silhouette(c, p, f, u, Color(1.0, 0.82, 0.25, cl.a * 0.7)), 0.4, Color(1.0, 0.85, 0.3, 0.8))


# ---------------------------------------------------------------- assist / tag / throw
func assist(dir: String):
	if dir == "d":
		return _copy_assist()
	return mk("BURST RUSH", 0.1, 0.22, 0.25, 42, Rect2(10, -50, 24, 16), Vector2(150, -60), 0.35, 1,
		{"multi": 2, "multi_gap": 0.1, "lunge": Vector2(300, 0), "on_update": _slow(600.0), "frames": {"strike": "heavy"}, "on_start": func(): add_counter(5.0)})


func tag_in_move():
	return mk("SURPRISE QUIZ", 0.0, 0.12, 0.2, 55, Rect2(-4, -46, 34, 34), Vector2(200, -80), 0.4, 2, {"frames": {"wind": "tagin", "strike": "tagin"}, "callout": "SURPRISE QUIZ!", "spark_color": Art.GOLD})


func throw_move(back: bool):
	var m: Dictionary = super.throw_move(back)
	m["frames"] = {"wind": "grab", "strike": "toss"}
	m["name"] = "ROLL NUMBER SLAM" if not back else "BACK-BENCH TOSS"
	return m


## Copy-DNA: ~60% of the partner's assist, hero-flavoured (gold). Works for every partner id.
func _copy_assist():
	var p = partner()
	var pid: String = p.id if p else ""
	var info := func(): arena.callout("COPY-DNA: " + pid.to_upper() + "!", Art.GOLD, 0.8)
	match pid:
		"sports":
			return mk("COPY: DASH", 0.1, 0.25, 0.25, 45, Rect2(0, -46, 36, 36), Vector2(200, -60), 0.5, 2, {"lunge": Vector2(600, 0), "on_update": _slow(800.0), "knockdown": true, "frames": {"strike": "super"}, "on_start": info})
		"rage", "tech", "tycoon", "pen", "duster":
			return mk("COPY: " + pid.to_upper(), 0.2, 0.02, 0.3, 0, Rect2(), Vector2.ZERO, 0, 1, {"on_start": info, "frames": {"wind": "sp1_wind", "strike": "sp1"}, "on_active_start": _copy_fire.bind(pid)})
	return mk("COPY: RUSH", 0.12, 0.2, 0.25, 42, Rect2(10, -50, 24, 16), Vector2(200, -60), 0.4, 2, {"lunge": Vector2(300, 0), "on_update": _slow(600.0), "frames": {"strike": "heavy"}, "on_start": info})


func _copy_fire(pid: String) -> void:
	var gold := Color("ffd24a")
	match pid:
		"rage":
			shoot({"vel": Vector2(380, 0), "size": Vector2(26, 22), "dmg": 54.0, "kb": Vector2(220, -80), "hitstun": 0.4, "tier": 2, "life": 1.2, "sprite": "blast", "color": gold, "knockdown": true, "extra": {"spark_color": gold}})
		"tech":
			shoot({"vel": Vector2(480, 0), "size": Vector2(14, 8), "dmg": 42.0, "sprite": "arrow_teal", "color": Color("3ad0e8"), "offset": Vector2(16, -46)})
		"tycoon":
			shoot({"vel": Vector2(190, -230), "gravity": 600.0, "size": Vector2(12, 12), "dmg": 40.0, "sprite": "coin", "color": gold, "life": 3.0, "knockdown": true})
		"pen":
			for a in [-60.0, 0.0, 60.0]:
				shoot({"vel": Vector2(420, a), "size": Vector2(16, 4), "dmg": 20.0, "sprite": "pen", "color": Color("8a5ad8"), "kb": Vector2(100, -20)})
		"duster":
			shoot({"vel": Vector2(440, 0), "size": Vector2(26, 8), "dmg": 50.0, "sprite": "chalk_slash", "color": Color("f2f0e0"), "kb": Vector2(200, -60), "hits_left": 2})


# ---------------------------------------------------------------- art (the sprite is drawn by the rig)
func draw_extra() -> void:
	if state == "bench" or not rig_anchors.has("hand_f"):
		return
	var fist: Vector2 = rig_anchors["hand_f"]
	var bx := Transform2D.IDENTITY.scaled(Vector2(unit, unit))
	var f := float(facing)
	# ruler / yardstick extension past the sprite's own ruler, along the arm
	if state == "attack" and move != null and move.has("rl"):
		var su: float = move.get("startup", 0.1)
		var ac: float = move.get("active", 0.1)
		if move_t >= su and move_t < su + ac + float(move.get("recovery", 0.2)) * 0.4:
			var ext := maxf(0.0, float(move["rl"]) - absf(fist.x)) * clampf((move_t - su) / 0.06 + 0.4, 0.0, 1.0)
			if ext > 1.0:
				var gold: bool = Game.flag("yardstick") or move.get("name", "") == "CUT ONCE"
				var base := Color("e8b830") if gold else Color("c8ced8")
				var tip := fist + Vector2(f * ext, 0)
				draw_line(fist, tip, Art.OUTLINE, 5.0)
				draw_line(fist, tip, base, 3.0)
				for i in int(ext / 7.0):
					var q := fist + Vector2(f * i * 7.0, 0)
					draw_line(q, q + Vector2(0, 2.5), Art.OUTLINE, 1.0)
				if Game.flag("folding_ruler"):
					Ink.dot(self, fist + Vector2(f * ext * 0.5, 0), 2.2, Art.OUTLINE)
				if gold:
					Ink.krackle(self, tip, 8.0, 4, Art.GOLD, int(anim_t * 12.0))
	# measure-twice perfect window ring
	if _guard_t > 0.0:
		var win := clampf(1.0 - _guard_age / 0.12, 0.0, 1.0)
		if win > 0.0:
			draw_arc(Vector2(f * 14.0, -34.0), 12.0 + 18.0 * win, 0.0, TAU, 24, Color(1.0, 0.85, 0.25, 0.4 + 0.5 * win), 2.0)
		draw_arc(Vector2(f * 14.0, -34.0), 20.0, -1.2 + (0.0 if facing > 0 else PI), 1.2 + (0.0 if facing > 0 else PI), 12, Color(1, 1, 1, 0.6), 2.0)
	# gold glow, intensifies with the value
	var k := counter / 100.0
	var pulse := 0.5 + 0.5 * sin(anim_t * (6.0 + 8.0 * k))
	var r := 3.0 + k * 8.0
	Ink.dot(self, fist, r + 4.0, Color(1.0, 0.85, 0.25, (0.05 + 0.2 * k) * (0.6 + 0.4 * pulse)))
	Ink.dot(self, fist, r, Color(1.0, 0.9, 0.35, (0.1 + 0.4 * k) * (0.5 + 0.5 * pulse)))
	var big: bool = counter >= 100.0 or (state == "attack" and move != null and move.get("full_marks", false))
	if big:  # fists blaze: krackle + rays
		for i in 10:
			var a := anim_t * 3.0 + TAU * i / 10.0
			var d := Vector2.from_angle(a)
			draw_line(fist + d * (r + 2.0), fist + d * (r + 11.0 + 5.0 * pulse), Art.GOLD, 2.0)
		Ink.krackle(self, fist, 14.0, 6, Art.GOLD, int(anim_t * 12.0))
		if rig_anchors.has("hand_b"):
			Ink.krackle(self, rig_anchors["hand_b"], 12.0, 4, Art.GOLD, int(anim_t * 12.0) + 9)
	# the number, floating beside the fist
	var pos := fist + Vector2(f * 12.0, -12.0 - 1.5 * sin(anim_t * 3.0))
	var sz := 11.0 + 8.0 * k + (2.0 * pulse if big else 0.0)
	if int(counter) > 0:  # the FULL MARKS counter never shows a bare 0
		Ink.letter(self, pos, str(int(counter)), sz, Color("ffd24a").lerp(Color.WHITE, 0.3 * pulse * k), {"outline": 2.5, "shadow": Vector2(1, 1.5), "skew": 0.2, "rot": -0.08, "align": 1, "base": bx})
	if _pop_t > 0.0:
		var pk := 1.0 - _pop_t / 0.9
		Ink.letter(self, pos + Vector2(0, -12.0 - 14.0 * pk), _pop_txt, 13.0 + 4.0 * (1.0 - pk), Color(Art.GOLD, minf(1.0, _pop_t * 2.5)), {"outline": 2.5, "rot": 0.1, "align": 1, "base": bx})
	if counter >= 100.0 and state != "attack":
		Ink.letter(self, Vector2(0, float((rig_anchors.get("top", Vector2(0, -60)) as Vector2).y) - 8.0), "FULL MARKS READY - PRESS SUPER", 9.0, Color(Art.GOLD, 0.7 + 0.3 * pulse), {"outline": 2.0, "align": 1, "base": bx})
	if Game.cli.has("hitboxes") and move != null and move.get("hitbox", Rect2()).size != Vector2.ZERO:
		var hb: Rect2 = move["hitbox"]
		if facing < 0:
			hb.position.x = -hb.position.x - hb.size.x
		draw_rect(hb, Color(1, 0.2, 0.2, 0.35), true)
		draw_rect(hb, Color(1, 0.2, 0.2), false, 1.0)
