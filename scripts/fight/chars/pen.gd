extends "res://scripts/fight/fighter.gd"
## PK — PEN FIGHT KING. Mid-range commander of litter. Pens on the floor (arena.data["pens"] = Array[Vector2], max 12) are his field.

const Ink = preload("res://scripts/art/ink.gd")
const MAX_FIELD := 12
const VIOLET := Color("9a6ad8")
const PEN_ROT := 0.918  ## the pen prop is drawn diagonally: rotate so its tip->clip axis lies along +x

var orbit_n := 0
var orbit_t := 0.0
var orbit_carried := 0
var chip_t := 0.0
var dash_pen := false
var dash_fx_t := 0.0
var exam_acc := 0.0
var exam_n := 0
var stapler_at := 14
var ruler_up := false
var perk_said := false
var voiced := ""


class PD:
	const Sprites = preload("res://scripts/art/sprites.gd")

	## draw a prop sprite centred at pos, rotated by ang, longest side = ln. base = the canvas transform to restore.
	static func prop(c: CanvasItem, name: String, pos: Vector2, ang: float, ln: float, base := Transform2D.IDENTITY, rot_off := 0.0, den := 0.0, col := Color.WHITE) -> void:
		var tex := Sprites.image("res://assets/props/%s.png" % name)
		if tex == null:
			return
		if c.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE:
			c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var ts := tex.get_size()
		var k := ln / (den if den > 0.0 else maxf(ts.x, ts.y))
		c.draw_set_transform_matrix(base * Transform2D(ang + rot_off, Vector2(k, k), 0.0, pos))
		c.draw_texture(tex, -ts * 0.5, col)
		c.draw_set_transform_matrix(base)

	static func pen(c: CanvasItem, pos: Vector2, ang: float, ln: float, base := Transform2D.IDENTITY) -> void:
		prop(c, "pen", pos, ang, ln, base, 0.918, 680.0)


class PenField extends Node2D:
	var arena_ref = null

	func update(_a, _d: float) -> void:
		pass

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if arena_ref == null or not is_instance_valid(arena_ref):
			return
		var pens: Array = arena_ref.data.get("pens", [])
		for i in pens.size():
			var p: Vector2 = pens[i]
			var tilt := sin(float(i) * 2.3 + p.x * 0.07) * 0.35 + (PI if i % 2 == 0 else 0.0)
			draw_ellipse_shadow(p)
			PD.pen(self, p + Vector2(0, -3), tilt, 20.0)

	func draw_ellipse_shadow(p: Vector2) -> void:
		draw_line(p + Vector2(-8, -1), p + Vector2(8, -1), Color(0, 0, 0, 0.22), 2.5)


func _init() -> void:
	id = "pen"
	display_name = "PK"
	color = Color("9a6ad8")
	max_hp = 1000.0
	hp = max_hp
	walk_speed = 118.0
	ai_range = 70.0


# ---------------------------------------------------------------- pen field
func _litter() -> Array:
	if not arena.data.has("pens"):
		arena.data["pens"] = []
	return arena.data["pens"]


func _junk_n() -> int:
	var j = arena.data.get("junk_drops", [])
	return j.size() if j is Array else 0


func pen_count() -> int:
	return mini(MAX_FIELD, _litter().size() + _junk_n())


func add_pens(n: int, x: float) -> void:
	var l := _litter()
	for i in n:
		if l.size() + _junk_n() >= MAX_FIELD:
			return
		l.append(Vector2(clampf(x + randf_range(-40.0, 40.0), 24.0, 616.0), arena.FLOOR_Y + randf_range(0.0, 4.0)))


func setup_arena(a) -> void:
	_litter()
	if not a.data.has("pen_field"):
		var pf := PenField.new()
		pf.arena_ref = a
		a.data["pen_field"] = pf
		a.add_hazard(pf)
		if a.stage != "exam_hall":  # his nerf: the empty exam hall starts with no litter
			for i in 5:
				add_pens(1, 60.0 + i * 130.0)
		a.fighter_ko.connect(func(f): add_pens(2, f.position.x))


func on_ko() -> void:
	_end_orbit()


func _end_orbit() -> void:
	if orbit_carried > 0:
		add_pens(orbit_carried, position.x)
	orbit_carried = 0
	orbit_n = 0
	orbit_t = 0.0


func _lvl8() -> bool:
	return Game.has_method("char_level") and Game.char_level(id) >= 8


func char_process(d: float) -> void:
	_dbg_shots()
	if orbit_t > 0.0:
		orbit_t -= d
		chip_t -= d
		if chip_t <= 0.0:
			chip_t = 0.4
			for e in arena.enemies_of(self):
				if e.hittable() and absf(e.position.x - position.x) < 60.0 and absf(e.position.y - position.y) < 70.0:
					arena.apply_hit(self, e, {"name": "PEN RISE", "dmg": 20.0, "kb": Vector2(70, -40), "hitstun": 0.25, "tier": 0, "blockstun": 0.15},
						e.position + Vector2(0, -30), self)
		if orbit_t <= 0.0 or orbit_n <= 0:
			_end_orbit()
	if arena.phase == "intro" and voiced == "":
		voiced = "intro"
		arena.callout("PK: PEN UTHAO. YEH EXAM HAI.", color, 1.2)
	elif arena.phase == "end" and voiced != "end" and team == arena.winner:
		voiced = "end"
		arena.callout("PK: SIGNATURE DONE. KHATAM.", color, 1.4)


## RULER BLOCK: a parry stance that reflects exactly one projectile per use.
func on_before_hit(att, mv: Dictionary) -> bool:
	if mv.get("projectile", false):
		if ruler_up:
			ruler_up = false
			arena.callout("RETURN TO SENDER", color, 0.7)
			arena.fx.hit(position + Vector2(facing * 20, -34 * unit), 0, color, {"word": "TANG!"})
			Sfx.play("block", -4.0)
			pen_proj(Vector2(26, -36), Vector2(440, -10), 0.0, minf(80.0, float(mv.get("dmg", 40.0))) + 10.0).life = 1.6
			return false
		if orbit_n > 0:
			orbit_n -= 1
			arena.spark(position + Vector2(0, -30), 0, color)
			Sfx.play("block", -6.0)
			return false
	return true


func hud_text() -> String:
	var s := "PEN FIELD %d/%d" % [pen_count(), MAX_FIELD]
	if orbit_n > 0:
		s += "  ORBIT %d" % orbit_n
	return s


func _damp(d: float) -> void:
	vel.x = move_toward(vel.x, 0.0, 800.0 * d)


func on_insulted(_by) -> void:
	pass


# ---------------------------------------------------------------- projectiles
func pen_proj(off: Vector2, v: Vector2, g: float, dmg: float) -> Node2D:
	return shoot({"offset": off, "vel": v, "gravity": g, "size": Vector2(16, 6), "dmg": dmg, "kb": Vector2(110, -60), "hitstun": 0.25,
		"life": 2.0, "shape": "none", "draw_fn": Callable(self, "_draw_pen_proj"), "on_expire": Callable(self, "_pen_landed")})


func _draw_pen_proj(p) -> void:
	PD.pen(p, Vector2.ZERO, p.vel.angle() + PI, 24.0)


func _pen_landed(p) -> void:
	if arena and p.position.y >= arena.FLOOR_Y - 4.0:
		add_pens(1, p.position.x)
		_splat(Vector2(p.position.x, arena.FLOOR_Y), 0.6)


func _splat(pos: Vector2, s: float) -> void:
	var seed_ := randi() % 100
	arena.add_fx({"life": 0.9, "pos": pos, "draw": func(c, _e, k):
		var r: float = (4.0 + 6.0 * s) * (1.0 + 0.2 * k)
		Ink.blob(c, pos + Vector2(0, -1), r * 1.6, r * 0.45, Color(0.35, 0.2, 0.6, 1.0 - k), 0.0, seed_)})


# ---------------------------------------------------------------- moves
func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR FLICK", 0.06, 0.1, 0.13, 36, Rect2(6, -30, 28, 18), Vector2(90, 40), 0.3, 1,
					{"guard": "high", "frames": {"strike": "air_light"}, "anim": "air_punch"})
			if dir == "d":
				return mk("LOW FLICK", 0.07, 0.05, 0.16, 32, Rect2(8, -18, 28, 12), Vector2(80, 0), 0.26, 1,
					{"pose": "low", "guard": "low", "frames": {"wind": "crouch", "strike": "low"}, "anim": "kick_low"})
			if dir == "f":
				return mk("PEN FLICK 2", 0.06, 0.05, 0.12, 36, Rect2(12, -44, 28, 14), Vector2(100, 0), 0.26, 1,
					{"frames": {"strike": "jab2"}, "anim": "punch"})
			return mk("PEN FLICK", 0.06, 0.05, 0.12, 36, Rect2(14, -48, 28, 14), Vector2(90, 0), 0.26, 1, {"frames": {"strike": "jab"}, "anim": "punch"})
		"heavy":
			if air:
				return mk("SET-SQUARE DIVE", 0.1, 0.14, 0.2, 80, Rect2(0, -24, 32, 26), Vector2(120, 220), 0.4, 2,
					{"pose": "low", "frames": {"strike": "air_heavy"}, "anim": "air_slam"})
			if dir == "u":
				return mk("COMPASS LAUNCH", 0.15, 0.08, 0.32, 75, Rect2(4, -68, 30, 50), Vector2(40, -430), 0.6, 2,
					{"pose": "high", "launch": true, "frames": {"wind": "crouch", "strike": "launcher"}, "anim": "uppercut"})
			if dir == "d":
				return mk("SET-SQUARE SWEEP", 0.17, 0.08, 0.3, 70, Rect2(6, -22, 38, 18), Vector2(130, -30), 0.4, 2,
					{"pose": "low", "guard": "low", "knockdown": true, "frames": {"wind": "crouch", "strike": "sweep"}, "anim": "sweep"})
			return mk("RULER WHACK", 0.2, 0.08, 0.3, 85, Rect2(6, -46, 54, 28), Vector2(220, -60), 0.4, 2,
				{"frames": {"wind": "heavy_wind", "strike": "heavy"}, "anim": "swing"})
		"special":
			match dir:
				"f":
					return _dash_move()
				"d":
					return mk("RULER BLOCK", 0.05, 0.4, 0.25, 0, Rect2(), Vector2.ZERO, 0, 0,
						{"armor": 1, "pose": "block", "anim": "cast", "frames": {"wind": "sp4", "strike": "sp4"}, "callout": "RULER BLOCK!",
						"on_start": func(): ruler_up = true,
						"on_end": func(): ruler_up = false})
				"u":
					return _volley_move("PEN VOLLEY")
				_:
					if orbit_n > 0:
						return mk("PEN BARRAGE", 0.14, 0.06, 0.28, 0, Rect2(), Vector2.ZERO, 0, 0,
							{"anim": "cast", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "callout": "FIRE!", "on_active_start": _barrage})
					return mk("PEN RISE", 0.3, 0.1, 0.25, 0, Rect2(), Vector2.ZERO, 0, 0,
						{"callout": "PEN RISE!", "anim": "cast", "frames": {"wind": "sp1_wind", "strike": "sp1"}, "on_active_start": _pen_rise})
		"taunt":
			return mk("TAUNT", 0.1, 0.0, 0.6, 0, Rect2(), Vector2.ZERO, 0, 0, {"on_start": func():
				arena.callout(["PK: LIKHNA BAND.", "PK: PEN HAI, TALWAAR NAHI. PAR...", "PK: SYLLABUS KHATAM?"].pick_random(), color, 0.9)
				for e in arena.enemies_of(self):
					e.on_insulted(self)})
	return null


func throw_move(back: bool):
	return mk("PEN TOSS" if back else "STAPLE THROW", 5.0 / 60.0, 0.05, 0.4, 100, Rect2(-2, -46, 42, 44), Vector2(150, -200), 0.6, 2,
		{"throw": true, "unblockable": true, "knockdown": true, "hard": true, "back": back, "anim": "grab", "pose": "high",
		"frames": {"wind": "grab", "strike": "toss"}})


func _volley_move(nm: String) -> Dictionary:
	return mk(nm, 0.2, 0.08, 0.33, 0, Rect2(), Vector2.ZERO, 0, 0, {"anim": "cast", "frames": {"wind": "sp3", "strike": "sp3"}, "callout": "CLICK-CLACK!",
		"on_active_start": func():
			for i in 3:
				var p = pen_proj(Vector2(21, -31), Vector2(430, -90 + i * 90), 150.0, 36.0)
				p.life = 1.4
			arena.fx.word(position + Vector2(facing * 30, -50 * unit), "THAK!", VIOLET.lightened(0.3), 24)})


func _pen_rise() -> void:
	var l := _litter()
	var n := pen_count()
	orbit_carried = l.size()
	l.clear()
	if n == 0:
		n = 3  # a spare pencil case
		orbit_carried = 0
	orbit_n = n
	orbit_t = 8.0 if _lvl8() else 5.0
	chip_t = 0.0
	arena.dust(position, 6)
	arena.fx.ring(position + Vector2(0, -30), VIOLET)
	if _lvl8() and not perk_said:
		perk_said = true
		arena.callout("BULK PACK: ORBIT LASTS 8s, DASH IS FREE", color, 1.4)


func _barrage() -> void:
	var n := orbit_n
	orbit_n = 0
	orbit_carried = 0
	orbit_t = 0.0
	for i in n:
		var a := deg_to_rad(lerpf(-22.0, 22.0, float(i) / maxf(1.0, n - 1.0)))
		var p = pen_proj(Vector2(18, -36), Vector2(cos(a), sin(a)).normalized() * 470.0, 120.0, 30.0)
		p.life = 1.3


func _dash_move() -> Dictionary:
	var has := pen_count() > 0 or _lvl8()
	return mk("FIGHT-PEN DASH" if has else "WEAK PEN DASH", 0.18, 0.28, 0.3, 105 if has else 45, Rect2(-8, -38, 56, 36), Vector2(260, -150), 0.45, 2,
		{"lunge": Vector2(540, 0), "on_update": _dash_update, "pose": "low", "callout": "FIGHT-PEN DASH!" if has else "", "anim": "cross",
		"frames": {"wind": "sp2_wind", "strike": "sp2"},
		"on_start": func():
			var l := _litter()
			if not _lvl8() and not l.is_empty():
				l.pop_back()
			arena.dust(position, 5),
		"on_active_start": func(): dash_pen = true,
		"on_end": func(): dash_pen = false})


func _dash_update(d: float) -> void:
	_damp(d)
	if dash_pen:
		dash_fx_t -= d
		if dash_fx_t <= 0.0:
			dash_fx_t = 0.06
			_splat(Vector2(position.x - facing * randf_range(0.0, 30.0), arena.FLOOR_Y), 0.7)


func super_move():
	return mk("STATIONERY EXAM", 0.45, 5.8, 0.3, 0, Rect2(), Vector2.ZERO, 0, 3,
		{"armor": 6, "pose": "high", "tagline": "Paper shuru karo. Pen uthao. Sab fail.", "anim": "cast",
		"frames": {"wind": "super_wind", "strike": "super"},
		"on_active_start": func():
			exam_acc = 0.0
			exam_n = 0
			stapler_at = randi_range(12, 24)
			arena.fx.word(position + Vector2(0, -80), "EXAM!", Color("ffd24a"), 34),
		"on_update": _exam_update})


func _exam_update(d: float) -> void:
	var t_in := move_t - 0.45
	if t_in < 0.0:
		return
	if t_in > 5.0:
		move["frames"] = {"wind": "super_wind", "strike": "super2"}  # bored pen-spin pose
		return
	exam_acc += d
	while exam_acc >= 0.16 and exam_n < 40:
		exam_acc -= 0.16
		_meteor(exam_n)
		exam_n += 1


func _meteor(n: int) -> void:
	var e = enemy()
	var tx := randf_range(24.0, 616.0)
	if e and n % 2 == 0:
		tx = clampf(e.position.x + randf_range(-70.0, 70.0), 24.0, 616.0)
	var o := {"vel": Vector2(0, 170.0), "gravity": 750.0, "shape": "none", "life": 3.0, "draw_fn": Callable(self, "_draw_meteor")}
	var kind := "pen"
	if n == stapler_at:
		kind = "stapler"
		o.merge({"size": Vector2(34, 18), "dmg": 190.0, "kb": Vector2(150, -380), "knockdown": true, "tier": 3, "hitstun": 0.8,
			"on_expire": Callable(self, "_stapler_land")})
		arena.callout("THE STAPLER.", Art.GOLD, 1.4)
	elif n % 5 == 4:
		kind = "textbook"
		o.merge({"size": Vector2(22, 20), "dmg": 55.0, "kb": Vector2(120, -80), "hitstun": 0.3, "on_expire": Callable(self, "_dust_land")})
	elif n % 3 == 2:
		kind = "compass"
		o.merge({"size": Vector2(14, 24), "dmg": 42.0, "kb": Vector2(110, -90), "hitstun": 0.3, "on_expire": Callable(self, "_dust_land")})
	else:
		o.merge({"size": Vector2(7, 20), "dmg": 28.0, "kb": Vector2(100, -80), "hitstun": 0.25, "on_expire": Callable(self, "_pen_landed")})
	var p = shoot(o)
	p.position = Vector2(tx, 10.0 + randf_range(0.0, 30.0))
	p.vel.x = randf_range(-25.0, 25.0)
	p.set_meta("kind", kind)
	p.set_meta("spin", randf_range(-6.0, 6.0))


func _stapler_land(p) -> void:
	if p.position.y >= arena.FLOOR_Y - 4.0:
		arena.shake_screen(9.0)
		arena.dust(p.position, 10)
		arena.fx.word(p.position + Vector2(0, -20), "KA-CHUNK!", Color("ffd24a"), 30)
		_splat(Vector2(p.position.x, arena.FLOOR_Y), 1.4)


func _dust_land(p) -> void:
	if p.position.y >= arena.FLOOR_Y - 4.0:
		arena.dust(p.position, 3)


func _draw_meteor(p) -> void:
	var k: String = p.get_meta("kind", "pen")
	var sp: float = p.get_meta("spin", 0.0)
	if k == "stapler":
		PD.prop(p, "stapler", Vector2.ZERO, sin(p.t * 3.0) * 0.25, 64.0)
	elif k == "textbook":
		PD.prop(p, "textbook", Vector2.ZERO, p.t * sp, 38.0)
	elif k == "compass":
		PD.prop(p, "compass", Vector2.ZERO, p.t * sp * 0.5, 46.0)
	else:
		PD.pen(p, Vector2.ZERO, p.vel.angle() + PI, 38.0)


func assist(_dir: String):
	var m := _volley_move("PEN VOLLEY")
	m["callout"] = ""
	return m


func tag_in_move():
	return mk("PEN SPIN", 0.0, 0.14, 0.2, 55, Rect2(-24, -52, 60, 52), Vector2(200, -80), 0.4, 2,
		{"frames": {"wind": "tagin", "strike": "tagin"}, "callout": "PK: NEXT QUESTION."})


# ---------------------------------------------------------------- AI
func ai_moves() -> Array:
	var pens3 := func(f): return f.pen_count() >= 3 or f.orbit_n > 0
	var pens1 := func(f): return f.pen_count() >= 1
	var shot_at := func(f): return f.arena.enemy_projectile_near(f, 150.0)
	return [
		{"btn": "light", "dir": "n"}, {"btn": "light", "dir": "f"}, {"btn": "light", "dir": "d", "tag": "low"},
		{"btn": "light", "dir": "n", "air": true},
		{"btn": "heavy", "dir": "n"}, {"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]}, {"btn": "heavy", "dir": "d", "tag": ["low", "heavy"]},
		{"btn": "heavy", "dir": "n", "air": true},
		{"btn": "special", "dir": "n", "tag": "zone", "w": 2.0, "need": pens3, "cd": 2.0},
		{"btn": "special", "dir": "u", "tag": "zone", "w": 1.5, "cd": 1.5},
		{"btn": "special", "dir": "f", "tag": ["mobility", "heavy"], "need": pens1, "min": 60.0, "max": 220.0, "cd": 3.0},
		{"btn": "special", "dir": "d", "tag": "zone", "w": 3.0, "need": shot_at, "min": 0.0, "max": 400.0, "cd": 2.0},
	]


## dev: --force=btn:dir[,btn:dir...] makes the CPU cycle those inputs (3 s each; super gets free meter) for screenshot passes
func ai_think(_ai, _a):
	var e = enemy()
	if not Game.cli.has("force") or e == null:
		return null
	e.hp = e.max_hp  # dev: punching bag never dies
	var list := str(Game.cli["force"]).split(",")
	var sp := str(list[int(arena.t / 3.0) % list.size()]).split(":")
	var dm := {"f": "right" if facing > 0 else "left", "b": "left" if facing > 0 else "right", "d": "down", "u": "up"}
	var held := {}
	var pressed := {}
	if sp[0] == "super":
		arena.teams[team].meter = 300.0
	if sp[0] in ["light", "heavy"] and absf(e.position.x - position.x) > 48.0:
		held["right" if e.position.x > position.x else "left"] = true
	else:
		if sp.size() > 1 and dm.has(sp[1]):
			held[dm[sp[1]]] = true
		pressed[sp[0]] = true
	return {"held": held, "pressed": pressed}

## dev: --kitshots saves a screenshot at the wind/strike of every move (use with --force=btn:dir,btn:dir,...)
var _caps := {}


func _dbg_shots() -> void:
	if not Game.cli.has("kitshots") or state != "attack" or move == null:
		return
	var nm := str(move.get("name", "?")).replace(" ", "_")
	var su: float = move.get("startup", 0.1)
	var times := [su * 0.8, su + 0.04]
	if move.get("super", false):
		times += [su + 0.7, su + 1.4, su + 2.1, su + 3.0, su + 4.0, su + 5.2]
	for i in times.size():
		var k := "%s_%d" % [nm, i]
		if move_t >= times[i] and not _caps.has(k):
			_caps[k] = true
			var im: Image = arena.get_viewport().get_texture().get_image()
			im.save_png(ProjectSettings.globalize_path("res://shots/kit_%s_%s.png" % [id, k]))
			break


# ---------------------------------------------------------------- art
func draw_extra() -> void:
	if state == "ko" or state == "bench":
		return
	var base := Transform2D.IDENTITY.scaled(Vector2(unit, unit))
	var top: float = rig_anchors["top"].y if rig_anchors.has("top") else -60.0
	# pen-holster counter: 12 neat slots over the head, filled = pens on the field
	var cnt := pen_count()
	var w := 6.0
	var x0 := -w * 6.0
	var y0 := top - 12.0
	draw_rect(Rect2(x0 - 2, y0 - 2, w * 12.0 + 4.0, 12), Color(0.1, 0.07, 0.16, 0.7))
	for i in MAX_FIELD:  # one pen prop per slot, ghosted when empty
		PD.prop(self, "pen", Vector2(x0 + i * w + w * 0.5, y0 + 4.0), PI * 0.5, 17.0, base, 0.918, 680.0, Color.WHITE if i < cnt else Color(1, 1, 1, 0.2))
	# orbiting pens
	if orbit_n > 0:
		for i in mini(orbit_n, MAX_FIELD):
			var a := anim_t * 3.5 + i * TAU / maxf(1.0, float(orbit_n))
			var p := Vector2(cos(a) * 38.0, -34.0 + sin(a) * 14.0)
			PD.pen(self, p, a + PI * 0.5 + PI, 20.0, base)
		var pa := 0.18 + 0.06 * sin(anim_t * 8.0)
		draw_arc(Vector2(0, -34), 38.0, 0.0, TAU, 28, Color(VIOLET, pa), 2.0)
	# ruler block: a faint parry arc
	if ruler_up:
		var c0 := 0.0 if facing > 0 else PI
		draw_arc(Vector2(facing * 14.0, -36), 26.0, c0 - 1.2, c0 + 1.2, 12, Color(1, 0.9, 0.6, 0.8), 2.5)
	# fight-pen dash: the giant_pen prop rides under him like a rocket, ink-splat trail behind
	if dash_pen:
		var gp: Texture2D = Sprites.image("res://assets/props/giant_pen.png")
		if gp != null:
			var gk := 70.0 / gp.get_size().x
			draw_set_transform_matrix(base * Transform2D(0.0, Vector2(facing * gk, gk), 0.0, Vector2(facing * 6.0, -6.0)))
			draw_texture(gp, -gp.get_size() * 0.5)
			draw_set_transform_matrix(base)
		for i in 3:
			Ink.dot(self, Vector2(-facing * (34.0 + i * 8.0), -8.0 + randf_range(-3, 3)), 3.0 - i * 0.7, Color("ffb040"))
	if Game.cli.has("hitboxes") and move != null:
		var r: Rect2 = move.get("hitbox", Rect2())
		if r.size != Vector2.ZERO:
			if facing < 0:
				r.position.x = -r.position.x - r.size.x
			draw_rect(r, Color(1, 0, 0, 0.35))
			draw_rect(r, Color.RED, false, 1.0)
