extends "res://scripts/fight/bosses/boss_base.gd"
## The possessed PRINCIPAL (Act 3). Dignified and terrifying: cane SIGNATURE SLASH, FIRE BOLT, DETENTION STAMP, FLAME PILLARS (super).
## Phases at 66% / 33%. At 15% HP the possession breaks: flags.flame = true, idle_free frame, arena.finish(true).
## Sprite px -> authored: x * 0.1364 (pxr/pxa helpers). Frames: heavy_wind/heavy (slash), sp1_wind/sp1 (bolt), super (cane raised: stamp call
## + pillars), sp2 (stamping), jab (poke), taunt (balloon), win/idle_free (freed).

var broken := false
var pillars: Array = []  ## {x, t, d}
var stamps: Array = []  ## {x, t, hit}
var super_cd := 14.0
var bolt_n := 0


func _init() -> void:
	super()
	id = "principal"
	display_name = "THE PRINCIPAL"
	color = Color("e0702a")
	max_hp = 20000.0
	unit = 1.5001  # standard unit (fighter.apply_unit snaps exactly 1.5 to 1.0 for bosses)
	body = Vector2(26, 66)
	walk_speed = 110.0
	ai_range = 78.0
	phase_at = [0.66, 0.33]
	atk_gap = Vector2(0.9, 1.5)
	warn_col = Color("a060ff")


func on_fight_start() -> void:
	force_frame = "intro"  # entrance pose; frame is optional (rig ignores a missing one)
	get_tree().create_timer(1.0).timeout.connect(func(): force_frame = "" if force_frame == "intro" else force_frame)
	arena.callout("DETENTION... FOR ETERNITY!", Color("c060ff"), 1.6)
	arena.callout("\"BAITHO! SAB BAITHO!\"", Color("a0ffe0"), 1.4)


func pose_frame() -> String:
	if force_frame != "":
		return force_frame
	if move == null and state == "idle" and flinch_t <= 0.0 and Sprites.has_frame(id, "idle2"):  # idle loop ~4 fps: idle idle2 idle3 idle2
		return "idle" if int(anim_t * 2.0) % 2 == 0 else "idle2"  # idle3 swaps the cane hand and drops the flame: not in the loop
	if state == "walk" and move == null and vel.x * facing < -10.0 and Sprites.has_frame(id, "backstep"):  # retreating
		return "backstep"
	return ""


func on_phase(n: int) -> void:
	atk_gap = Vector2(0.9, 1.5) / (1.0 + 0.35 * (n - 1))
	walk_speed += 15.0
	announce("THE FLAME BURNS HOTTER!" if n == 2 else "PHASE 3: HIS EYES BURN TEAL!", Color("ff8030"), 1.8, 10.0)
	arena.fx.ring(position + Vector2(0, -60), Color("a060ff"))
	arena.fx.shockwave(position)
	force_frame = "super"
	pend = null
	atk_t = 1.0
	get_tree().create_timer(0.7).timeout.connect(func(): force_frame = "" if not broken else force_frame)


func on_ko() -> void:
	_free_flame()


func _free_flame() -> void:
	var fl: Dictionary = Game.state.get("flags", {})
	fl["flame"] = true
	Game.state["flags"] = fl


func take_hit(att, mv: Dictionary, dmg: float, dir: float) -> void:
	if broken:
		return
	super.take_hit(att, mv, dmg, dir)
	if hp <= max_hp * 0.15:
		hp = maxf(hp, 1.0)
		_break()


func _break() -> void:
	if broken:
		return
	broken = true
	done = true
	pend = null
	move = null
	state = "idle"
	vel = Vector2.ZERO
	invuln = 99.0
	pillars.clear()
	stamps.clear()
	force_frame = "idle_free"
	_free_flame()
	arena.hitstop_frames(30)
	arena.callout("THE POSSESSION BREAKS!", Color("80ffd0"), 2.6)
	arena.callout("\"...BETA... END THE BELL... PLEASE...\"", Color.WHITE, 2.6)
	arena.screen_flash(1.0, Color.WHITE)
	arena.shake_screen(12.0)
	arena.fx.ring(position + Vector2(0, -60), Color("80ffd0"))
	arena.fx.shockwave(position)
	arena.fx.word(position + Vector2(0, -130), "SNAP!", Color("80ffd0"), 34)
	arena.impact(position + Vector2(0, -60), Color("80ffd0"))
	Sfx.play("super", -4.0)
	get_tree().create_timer(2.2).timeout.connect(func(): arena.finish(true))


func pick_attack():
	if broken:
		return null
	var r := randf()
	var e = enemy()
	var close: bool = e != null and absf(e.position.x - position.x) < 110.0
	if super_cd <= 0.0 and phase_n >= 2 and r < 0.5:
		super_cd = 22.0 - phase_n * 3.0
		return _super()
	if close and r < 0.5:
		return _slash()
	if r < 0.4:
		return _fire_bolt()
	if r < 0.75:
		return _stamp_move()
	return _slash() if close else _fire_bolt()


func debug_move(nm: String) -> Dictionary:
	match nm:
		"SIGNATURE SLASH": return _slash()
		"FIRE BOLT": return _fire_bolt()
		"DETENTION STAMP": return _stamp_move()
	return _super()


func _slash() -> Dictionary:
	# heavy frame: flaming cane tip at (457,113) from anchor (218,484) -> forward 239 px, up 371 px
	return mk("SIGNATURE SLASH", 0.34, 0.12, 0.45, 105, pxr(-20, -520, 330, -150), Vector2(260, -120), 0.5, 2,
		{"frames": {"wind": "heavy_wind", "strike": "heavy"}, "anim": "swing", "lunge": Vector2(110, 0), "armor": 1,
		"on_active_start": func(): _slash_fx(), "tagline": "SIGNATURE SLASH!"})


func _slash_fx() -> void:
	var a := anchor_world("weapon_tip")
	arena.fx.smear(a + Vector2(-facing * 90, -30), a, Color("ff8a20"), 30.0)
	arena.add_fx({"life": 0.5, "draw": func(c, _fx, k): fx_frame(c, "fire", a + Vector2(0, -10), 40.0 * (1.0 - k * 0.4), k, 16.0)})
	Sfx.play("whoosh", -2.0, 0.7)


func _fire_bolt() -> Dictionary:
	return mk("FIRE BOLT", 0.5, 0.08, 0.5, 0, Rect2(), Vector2.ZERO, 0, 1,
		{"frames": {"wind": "sp1_wind", "strike": "sp1"}, "no_warn": true, "on_active_start": func(): _bolts()})


func _bolts() -> void:
	var from := position + pxa(465, -480) * unit * Vector2(facing, 1)
	var base := look_at_foe(from)
	var n := 1 if phase_n == 1 else (3 if phase_n == 2 else 5)
	for i in n:
		fire(from, base.rotated((i - (n - 1) * 0.5) * 0.2) * (280.0 + 30.0 * phase_n), {"size": Vector2(26, 18), "dmg": 78.0, "kb": Vector2(200, -150),
			"life": 2.4, "tier": 2, "draw_fn": _bolt_draw, "shape": "none", "unblockable": false})
	arena.fx.ring(from, Color("ff8a20"))
	Sfx.play("blast", -4.0)


func _bolt_draw(p) -> void:
	draw_prop(p, "fire_bolt", 58.0 + sin(p.t * 24.0) * 3.0)
	draw_prop(p, "fire_bolt", 90.0, -52.0, Color(0.6, 0.3, 1.0, 0.25))


func _stamp_move() -> Dictionary:
	# super frame = cane overhead (summoning the stamp), sp2 = he stamps the floor himself
	return mk("DETENTION STAMP", 1.0, 0.3, 0.7, 0, Rect2(), Vector2.ZERO, 0, 3,
		{"frames": {"wind": "super", "strike": "sp2"}, "no_warn": true, "anim": "cast", "callout": "DETENTION!",
		"on_start": func(): _stamp_call(), "on_active_start": func(): Sfx.play("stamp", -2.0)})


func _stamp_call() -> void:
	var e = enemy()
	var xs: Array = [e.position.x if e else 320.0]
	if phase_n >= 3 and e:
		xs.append(clampf(e.position.x + (110.0 if randf() < 0.5 else -110.0), 40.0, 600.0))
	for x in xs:
		stamps.append({"x": x, "t": 0.0, "hit": false, "follow": x == xs[0]})


func _super() -> Dictionary:
	return mk("FLAME PILLARS", 0.6, 0.2, 1.1, 0, Rect2(), Vector2.ZERO, 0, 3,
		{"frames": {"wind": "super", "strike": "super"}, "no_warn": true, "super": true, "anim": "cast", "tagline": "BAITHO! SAB BAITHO!",
		"callout": "FLAME PILLARS!", "on_active_start": func(): _pillars()})


func _pillars() -> void:
	var e = enemy()
	var cx: float = e.position.x if e else 320.0
	var n := 5 if phase_n == 2 else 7
	var dir := 1.0 if cx > position.x else -1.0
	# a sweeping line from the principal through the player and beyond; faster in phase 3
	for i in n:
		var x := clampf(position.x + dir * (50.0 + i * 600.0 / n), 30.0, 610.0)
		pillars.append({"x": x, "t": -i * (0.16 if phase_n == 2 else 0.11), "d": 0})
	pillars.append({"x": clampf(cx, 30.0, 610.0), "t": -0.3, "d": 0})
	arena.shake_screen(6.0)


func boss_process(d: float) -> void:
	super_cd -= d
	if not broken and hp <= max_hp * 0.15:
		hp = maxf(hp, 1.0)
		_break()
		return
	for p in pillars:
		p["t"] += d
		if p["t"] > 0.7 and p["t"] < 1.15 and p["d"] == 0:
			p["d"] = 1
			arena.shake_screen(4.0)
			arena.dust(Vector2(p["x"], arena.FLOOR_Y), 5)
			for f in foes():
				if absf(f.position.x - p["x"]) < 26.0 + f.body.x * 0.5:
					hurt_foe(f, 85.0, "DETENTION FLAME", Vector2(60 * signf(f.position.x - p["x"] + 0.1), -340), 3)
	pillars = pillars.filter(func(p): return p["t"] < 1.5)
	for s in stamps:
		s["t"] += d
		if s["follow"] and s["t"] < 0.55:  # tracks the player, then locks (dodge after the lock)
			var fe = enemy()
			if fe:
				s["x"] = move_toward(s["x"], fe.position.x, 300.0 * d)
		if s["t"] >= 0.9 and not s["hit"]:
			s["hit"] = true
			arena.shake_screen(12.0)
			arena.dust(Vector2(s["x"], arena.FLOOR_Y), 12)
			arena.fx.shockwave(Vector2(s["x"], arena.FLOOR_Y))
			arena.hitstop_frames(5)
			for f in foes():
				if absf(f.position.x - s["x"]) < 46.0 + f.body.x * 0.5:
					hurt_foe(f, 150.0, "DETENTION STAMP", Vector2(120 * signf(f.position.x - s["x"] + 0.1), -380), 3)
			var sx: float = s["x"]
			arena.add_fx({"life": 1.4, "draw": func(c, _fx, k): _imprint(c, sx, k)})
			Sfx.play("stamp", 0.0)
	stamps = stamps.filter(func(s): return s["t"] < 2.4)
	# stamp visuals live in world space


func _imprint(c: CanvasItem, x: float, k: float) -> void:
	var fl: float = arena.FLOOR_Y
	var a := 1.0 - maxf(0.0, k - 0.6) / 0.4
	Ink.blob(c, Vector2(x, fl - 3), 60.0, 9.0, Color(0.5, 0.05, 0.08, 0.55 * a), 0.0, 3)
	Ink.letter(c, Vector2(x, fl - 18), "DETENTION", 22.0, Color(0.85, 0.12, 0.14, a), {"align": 1, "rot": -0.08, "outline": 2.0})


func hud_text() -> String:
	return "POSSESSED" if not broken else "FREE"


func draw_extra() -> void:
	super()
	var inv := 1.0 / maxf(unit, 0.01)
	var wp := global_position  # world -> local conversion for world-space telegraphs
	var t := anim_t
	if not broken and rig_anchors.has("head"):
		# possessed eyes: teal glow at the glasses (head anchor sits near the crown; eyes ~ 22% down the sprite)
		var eye: Vector2 = rig_anchors["head"] + Vector2(facing * 5.0, 14.0)
		var pulse := 0.6 + 0.4 * sin(t * 6.0)
		for i in 3:
			Ink.dot(self, eye, 20.0 - i * 6.0, Color(0.2, 1.0, 0.8, (0.08 + 0.07 * i) * pulse))
		Ink.speed_lines(self, eye, 8.0, 18.0 + 6.0 * pulse, 6, Color(0.5, 1.0, 0.9, 0.35), int(t * 6.0), 1.0)
	for p in pillars:
		var x: float = (p["x"] - wp.x) * inv
		var gy: float = (arena.FLOOR_Y - wp.y) * inv
		var tt: float = p["t"]
		if tt < 0.0:
			continue
		if tt < 0.7:
			var a := 0.35 + 0.4 * absf(sin(tt * 16.0))
			Ink.blob(self, Vector2(x, gy - 2), 22.0, 5.0, Color(0.7, 0.3, 1.0, a * 0.6), 1.0, 2)
			Ink.ring(self, Vector2(x, gy - 2), 12.0 + 8.0 * (tt / 0.7), 1.5, Color(1.0, 0.6, 0.2, a))
			fx_frame(self, "fire", Vector2(x, gy - 10), 22.0, tt, 14.0, Color(1, 1, 1, a * 0.8))
		elif tt < 1.15:
			var k := minf(1.0, (tt - 0.7) / 0.1)
			var hh := 150.0 * k * (1.0 - maxf(0.0, tt - 1.0) / 0.3)
			fx_column(self, "fire", x, gy, 62.0, hh, tt, Color(0.85, 0.7, 1.0))
			fx_column(self, "fire", x, gy, 40.0, hh * 0.8, tt + 0.3)
	for s in stamps:
		var x: float = (s["x"] - wp.x) * inv
		var gy: float = (arena.FLOOR_Y - wp.y) * inv
		var tt: float = s["t"]
		if tt < 0.9:
			var k := tt / 0.9
			Ink.blob(self, Vector2(x, gy - 2), 50.0 * (0.5 + 0.5 * k), 10.0 * (0.5 + 0.5 * k), Color(0.5, 0.05, 0.1, 0.3 + 0.3 * k), 1.0, 5)
			ltr(Vector2(x, gy - 6), "!", 20.0, Color(1, 0.25, 0.25, 0.6 + 0.4 * sin(tt * 30.0)), {"align": 1, "outline": 2.0})
			var top: float = lerpf(gy - 420.0, gy, k * k * k)
			_stamp_body(x, top)
		elif tt < 1.4:
			_stamp_body(x, gy - 3.0 + sin((tt - 0.9) * 40.0) * 2.0 - (tt - 0.9) * 60.0 * maxf(0.0, 1.0 - (tt - 0.9) * 4.0))


## A giant rubber stamp whose face is at `face_y` (local draw space).
func _stamp_body(x: float, face_y: float) -> void:
	var handle := PackedVector2Array([Vector2(x - 14, face_y - 70), Vector2(x + 14, face_y - 70), Vector2(x + 18, face_y - 120), Vector2(x - 18, face_y - 120)])
	Ink.poly(self, PackedVector2Array([Vector2(x - 22, face_y - 40), Vector2(x + 22, face_y - 40), Vector2(x + 14, face_y - 72), Vector2(x - 14, face_y - 72)]), Color("a03a22"), 1.5)
	Ink.poly(self, handle, Color("8a2a1a"), 1.5)
	Ink.capsule(self, Vector2(x - 20, face_y - 128), Vector2(x + 20, face_y - 128), 8.0, 8.0, Color("c04a2a"), 1.5)
	var base := PackedVector2Array([Vector2(x - 58, face_y - 40), Vector2(x + 58, face_y - 40), Vector2(x + 62, face_y), Vector2(x - 62, face_y)])
	Ink.poly(self, base, Color("e03030"), 2.0)
	Ink.halftone(self, base, Color(0.4, 0.0, 0.05, 0.5), 4.0, 0.4)
	ltr(Vector2(x, face_y - 10), "DETENTION", 14.0, Color("fff0e0"), {"align": 1, "outline": 2.0})
