extends "res://scripts/fight/fighter.gd"
## ISHAAN "SPORTS QUOTA" v2. The fastest fighter. Glucose 0..100 (energy-drink can gauge) burns on dashes/specials.
## At 0 = CRAMPS (half speed, sweat drops, clutches leg) until 25. Refill at the water coolers on the arena edges
## (free steady refill with a Tycoon teammate); WATER BREAK is a risky manual refill.
## AFTERIMAGE decoy: a real spawned minion fighter (spec {"kit":"sports","is_decoy":true}) so enemy AI genuinely
## targets it (arena.nearest_enemy). It ignores input, negates the first hit it takes (pops), and expires after 3s.
## --hitboxes flag: draws the active hitbox (debug).

const COOLER_X := [24.0, 616.0]

var glucose := 100.0
var cramps := false
var is_decoy := false
var decoy_life := 3.0
var _decoy_pop := false
var _tycoon := false
var _phase := {}
var _lap := {}
var _prev_state := ""
var _fx_t := 0.0
var _said_intro := false
var _said_win := false
var _perk := false


## Cramp state: idle/walk frames are swapped for the cramp / cramp2 art (leg clutch) while cramps are on.
class CrampRig extends "res://scripts/art/rig.gd":
	var cr := false

	func _cramp() -> void:
		if cr and (_fname == "idle" or _fname.begins_with("walk")):
			_fname = "cramp" if int(_clock * 2.5) % 2 == 0 else "cramp2"

	func draw(c: CanvasItem, origin: Vector2, facing: int, scale := 1.0, opts := {}) -> Dictionary:
		_cramp()
		return super.draw(c, origin, facing, scale, opts)

	func draw_silhouette(c: CanvasItem, origin: Vector2, facing: int, scale: float, col: Color) -> void:
		_cramp()
		super.draw_silhouette(c, origin, facing, scale, col)


class Cooler extends Node2D:
	const Sprites = preload("res://scripts/art/sprites.gd")
	var near := false
	var t := 0.0

	func _init() -> void:
		z_index = -1

	func update(arena, d: float) -> void:
		t += d
		near = false
		for f in arena.field():
			if f.id == "sports" and not f.is_decoy and f.state not in ["bench", "ko"]:
				for x in [24.0, 616.0]:
					if absf(f.position.x - x) < 44.0:
						near = true

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var tex: Texture2D = Sprites.image("res://assets/props/cooler.png")
		for x in [24.0, 616.0]:
			if tex != null:
				draw_texture_rect(tex, Rect2(x - 10, 322.0 - 48.0, 20, 48), false)
			else:
				draw_rect(Rect2(x - 8, 280, 16, 40), Color("7ad0f0"))
			if near:
				for i in 3:
					var yy := 300.0 - fmod(t * 30.0 + i * 11.0, 34.0)
					InkD.dot(self, Vector2(x + sin(t * 6.0 + i) * 6.0, yy), 1.8, Color(0.6, 0.9, 1.0, 0.8))


class SpeedWall extends Node2D:
	const Sprites = preload("res://scripts/art/sprites.gd")
	var team := 0
	var life := 8.0
	var t := 0.0

	func _init() -> void:
		z_index = -1

	func update(arena, d: float) -> void:
		life -= d
		t += d
		if life <= 0.0:
			queue_free()
			return
		for f in arena.field():
			if f.team == team and f.state not in ["bench", "ko", "leaving"] and absf(f.position.x - position.x) < 20.0:
				arena.add_meter(team, 26.0 * d)

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var a := clampf(life / 2.0, 0.0, 1.0)
		draw_rect(Rect2(-14, -64, 28, 64), Color(1.0, 0.6, 0.1, 0.12 * a))
		for i in 3:
			var n := int(t * 12.0 + i * 3) % 8 + 1
			var tex: Texture2D = Sprites.image("res://assets/fx/fire_%d.png" % n)
			if tex != null:
				draw_texture_rect(tex, Rect2(-14 + (i - 1) * 8, -58 + (i % 2) * 6, 28, 60), false, Color(1, 1, 1, a))
		draw_rect(Rect2(-12, -2, 24, 3), Color(1, 0.9, 0.3, a))


func _init() -> void:
	id = "sports"
	display_name = "ISHAAN"
	color = Color("ffd23a")
	walk_speed = 165.0  # fastest walk + dash (dash = walk x 2.6)
	jump_vel = -370.0
	ai_range = 40.0
	max_hp = 950.0
	hp = 950.0
	art = {"shirt": Color("f2d23a"), "pants": Color("4a5068"), "hair": Color("2a1c14"), "hair_style": "flat", "badge": Color("d83030")}


func setup_arena(a) -> void:
	if is_decoy:
		display_name = "AFTERIMAGE"
		max_hp = 1.0
		hp = 1.0
		self_modulate = Color(1.0, 0.92, 0.35, 0.5)  # yellow-tinted ghost
		return
	for m in a.teams[team].members:
		if m.id == "tycoon":
			_tycoon = true
	if not a.data.has("coolers"):
		a.data["coolers"] = true
		a.add_hazard(Cooler.new())
	if Game.has_method("char_level") and Game.char_level("sports") >= 8:
		_perk = true  # SECOND WIND
		a.callout("SECOND WIND: half-price dashes, cramps end at 10", color, 1.2)


func hud_text() -> String:
	if cramps:
		return "CRAMPS! %d/%d" % [int(glucose), 10 if _perk else 25]
	return "GLUCOSE %d%%" % int(glucose)


func _say(t: String) -> void:
	if arena:
		arena.popup(t, position + Vector2(0, -100), color)


func speed_mult() -> float:
	var m := 1.0
	for b in buffs.values():
		m *= float(b.get("speed", 1.0))
	if state == "airdash":
		m *= 1.4  # best air dash
	return m * (0.5 if cramps else 1.0)


func get_defense_mult() -> float:
	var m := 1.0
	for b in buffs.values():
		m *= float(b.get("def", 1.0))
	return m * (1.25 if cramps else 1.0)


func get_rig() -> Rig:  # typed: the release runtime cannot infer through an untyped override
	if rig == null:
		rig = CrampRig.new(look_id if look_id != "" else id)
	return rig


func feed_input(i: Dictionary) -> void:
	if is_decoy:
		inp = {"held": {}, "pressed": {}}
		return
	super.feed_input(i)


func take_hit(att, mv: Dictionary, dmg: float, dir: float) -> void:
	if is_decoy:
		return
	super.take_hit(att, mv, dmg, dir)


func on_before_hit(_att, _mv: Dictionary) -> bool:
	if is_decoy:
		if not _decoy_pop:
			_decoy_pop = true
			arena.callout("IT WAS AN AFTERIMAGE!", color, 0.7)
			arena.spark(position + Vector2(0, -30), 2, Color("fff2a0"))
		return false
	return true


func _drain(n: float) -> void:
	glucose = maxf(0.0, glucose - n)
	if glucose <= 0.0 and not cramps:
		cramps = true
		if arena:
			arena.callout("CRAMP!", Color("ff8040"), 1.0)
			arena.popup("CRAMP!", position + Vector2(0, -90), Color("ff8040"))


func _use(n: float) -> bool:
	if glucose <= 0.0 or cramps:
		return false
	_drain(n)
	return true


func can_afford(mv: Dictionary) -> bool:
	var g: float = float(mv.get("glu", 0.0))
	if g > 0.0:
		return _use(g)
	return true


func _slow(rate: float) -> Callable:
	return func(d): vel.x = move_toward(vel.x, 0.0, rate * d)


func _near_cooler() -> bool:
	for x in COOLER_X:
		if absf(position.x - x) < 44.0:
			return true
	return false


# ---------------------------------------------------------------- per-tick
func char_process(d: float) -> void:
	_force()
	if is_decoy:
		decoy_life -= d
		if decoy_life <= 0.0 or _decoy_pop:
			_remove_decoy()
		return
	if arena.phase == "intro" and not _said_intro and team == 0 and state != "bench":
		_said_intro = true
		_say("Sports period mera hai!")
	elif arena.phase == "end" and not _said_win and arena.winner == team and state != "bench":
		_said_win = true
		_say("Race khatam. Sab late!")
	var rate := 1.5
	if cramps:
		rate = 4.0
	if _tycoon:
		rate = maxf(rate, 14.0)
	if _near_cooler():
		rate = 32.0
	glucose = minf(100.0, glucose + rate * d)
	if cramps and glucose >= (10.0 if _perk else 25.0):
		cramps = false
		arena.callout("CRAMPS GONE!", color, 0.6)
	if state != _prev_state:
		if state == "dash":
			_drain(2.0 if _perk else 4.0)
		elif state == "airdash":
			_drain(2.5 if _perk else 5.0)
		_prev_state = state
	# cramp sweat drops
	(get_rig() as CrampRig).cr = cramps
	_fx_t -= d
	if cramps and _fx_t <= 0.0:
		_fx_t = 0.25
		arena.fx.dust(anchor_world("head") + Vector2(0, 6), 1, 0)
	# restore after phase / lap if the move got interrupted
	if not wall_bound and (state != "attack" or move == null or not move.get("movefx", false)):
		_end_run()


func _remove_decoy() -> void:
	arena.spark(position + Vector2(0, -30), 1, Color("fff2a0"))
	arena.teams[team].active.erase(self)
	arena.teams[team].members.erase(self)
	hp = 0.0
	state = "bench"
	visible = false
	queue_free()


func _end_run() -> void:
	wall_bound = true
	_phase = {}
	_lap = {}
	position.x = clampf(position.x, arena.WALL_L + 11.0, arena.WALL_R - 11.0)


## yellow silhouette afterimage + speed lines behind the runner
func _blur(fire := false) -> void:
	if arena == null or arena.fx_back == null:
		return
	var r := get_rig()
	var g := Rig.new(r.look)
	g._fname = r._fname
	g._off = r._off
	g._rot = r._rot
	g._squash = r._squash
	var org := position
	var fc := facing
	var un := unit * draw_scale
	arena.fx_back.ghost(func(c, cl, _k): g.draw_silhouette(c, org, fc, un, Color(cl.r, cl.g, cl.b, cl.a * 0.6)), 0.25,
		Color(1.0, 0.55, 0.1, 0.55) if fire else Color(1.0, 0.92, 0.25, 0.55))
	arena.add_fx({"life": 0.22, "pos": position + Vector2(0, -26), "dir": facing, "draw": _lines_draw})
	if fire:
		arena.add_fx({"life": 0.4, "pos": position, "dir": facing, "draw": _fire_draw})


func _lines_draw(c, e, k: float) -> void:
	var p: Vector2 = e["pos"]
	var dr: int = e["dir"]
	var a := 1.0 - k
	for i in 5:
		var y := p.y - 22.0 + i * 10.0
		var l := 30.0 + i * 7.0
		c.draw_line(Vector2(p.x - dr * 6, y), Vector2(p.x - dr * (6 + l), y), Color(1.0, 0.95, 0.4, a), 2.0)


func _fire_draw(c, e, k: float) -> void:
	var tex: Texture2D = Sprites.image("res://assets/fx/fire_%d.png" % (int(k * 8.0) % 8 + 1))
	if tex != null:
		var p: Vector2 = e["pos"]
		c.draw_texture_rect(tex, Rect2(p.x - 14, p.y - 34, 28, 36), false, Color(1, 1, 1, 1.0 - k))


# ---------------------------------------------------------------- normals
func choose_move(btn: String, dir: String, air: bool):
	match btn:
		"light":
			if air:
				return mk("AIR KICK", 0.08, 0.05, 0.14, 35, Rect2(4, -50, 22, 20), Vector2(90, 40), 0.3, 1, {"guard": "high"})
			match dir:
				"d":
					return mk("LOW KICK", 0.08, 0.05, 0.15, 30, Rect2(10, -18, 28, 18), Vector2(80, 0), 0.25, 1, {"pose": "low", "guard": "low"})
				"f":
					return mk("HIGH SNAP", 0.1, 0.05, 0.16, 38, Rect2(12, -56, 28, 20), Vector2(130, 0), 0.28, 1, {"frames": {"strike": "jab2"}, "anim": "kick"})
			return mk("SNAP KICK", 0.08, 0.05, 0.15, 30, Rect2(12, -46, 28, 18), Vector2(80, 0), 0.22, 1, {"anim": "kick"})
		"heavy":
			if air:
				return mk("DIVE KICK", 0.12, 0.2, 0.2, 80, Rect2(6, -22, 28, 26), Vector2(120, 220), 0.4, 2, {"lunge": Vector2(230, 0), "guard": "high"})
			match dir:
				"d":
					return mk("SLIDING TACKLE", 0.15, 0.2, 0.3, 80, Rect2(8, -16, 44, 16), Vector2(160, -140), 0.5, 2,
						{"glu": 6.0, "pose": "low", "anim": "slide", "guard": "low", "on_active_start": _slide, "on_update": _slow(1000.0), "knockdown": true, "callout": "TACKLE!"})
				"u":
					return mk("SPRING KICK", 0.16, 0.09, 0.3, 75, Rect2(0, -66, 34, 54), Vector2(40, -430), 0.6, 2,
						{"pose": "high", "anim": "uppercut", "launch": true, "knockdown": true, "callout": "SPRING KICK!"})
			return mk("ROUNDHOUSE", 0.2, 0.08, 0.3, 80, Rect2(12, -56, 32, 22), Vector2(230, -60), 0.4, 2, {"anim": "kick_high"})
		"special":
			return _special(dir, air)
		"taunt":
			return taunt_move()
	return null


func _slide() -> void:
	vel.x = facing * 420.0
	arena.dust(position, 5)


func taunt_move() -> Dictionary:
	var m: Dictionary = super.taunt_move()
	m["on_start"] = func():
		arena.taunt(self)
		_say(["Warm-up ho gaya?", "Aa jao, race lagao!", "Quota se aaya hoon!"].pick_random())
	return m


func throw_move(back: bool):
	var m: Dictionary = super.throw_move(back)
	m["frames"] = {"wind": "grab", "strike": "toss"}
	m["hitbox"] = Rect2(-2, -52, 46, 44)
	return m


# ---------------------------------------------------------------- specials
func _special(dir: String, air: bool):
	if air:
		return null
	match dir:
		"f":
			return mk("PHASE RUN", 0.12, 0.55, 0.25, 0, Rect2(), Vector2.ZERO, 0, 2,
				{"glu": 25.0, "invuln": 0.8, "movefx": true, "pose": "low", "frames": {"wind": "sp1_wind", "strike": "sp1"},
				"callout": "PHASE RUN!", "on_active_start": _phase_start, "on_update": _phase_tick, "on_end": _end_run})
		"d":
			return mk("AFTERIMAGE", 0.12, 0.05, 0.25, 0, Rect2(), Vector2.ZERO, 0, 1,
				{"glu": 15.0, "anim": "cast", "frames": {"wind": "sp2_wind", "strike": "sp2_wind"}, "callout": "AFTERIMAGE!", "on_active_start": _make_decoy})
		"u":
			return mk("WATER BREAK", 0.35, 0.0, 0.5, 0, Rect2(), Vector2.ZERO, 0, 0,
				{"anim": "cast", "frames": {"wind": "sp3", "strike": "sp3"}, "on_active_start": _sip, "callout": "WATER BREAK!"})
	# n: DASH STRIKE flying tackle
	return mk("DASH STRIKE", 0.18, 0.18, 0.32, 85, Rect2(8, -58, 40, 34), Vector2(260, -120), 0.45, 2,
		{"glu": 8.0, "anim": "cast", "frames": {"wind": "sp4", "strike": "sp2"}, "knockdown": true, "callout": "DASH STRIKE!",
		"on_active_start": _tackle, "on_update": _slow(1300.0)})


func _tackle() -> void:
	vel.x = facing * 560.0
	arena.fx.speed_burst(position + Vector2(0, -30), Color("fff2a0"))
	_blur()


func _sip() -> void:
	glucose = minf(100.0, glucose + 45.0)
	if cramps and glucose >= (10.0 if _perk else 25.0):
		cramps = false
	arena.popup("+GLUCOSE", position + Vector2(0, -90), color)


func _make_decoy() -> void:
	var d = arena.add_fighter(team, {"kit": "sports", "is_decoy": true, "color": "#ffd23a"}, position, true)
	d.facing = facing
	arena.spark(position + Vector2(0, -30), 2, Color("fff2a0"))
	arena.dust(position, 6)
	vel.x = -facing * 420.0  # skip back; the decoy stays put and baits the enemy
	_blur()


func _phase_start() -> void:
	wall_bound = false
	_phase = {"in": {}, "done": {}}
	vel.x = facing * 650.0
	arena.add_fx({"type": "ring", "pos": position + Vector2(0, -26), "life": 0.3, "col": Color("fff2a0")})


func _pass_hit(st: Dictionary, dmg: float, name: String, last := false) -> void:
	var box := Rect2(position.x - 14.0, position.y - 52.0, 28.0, 52.0)
	for e in arena.enemies_of(self):
		var k: int = e.get_instance_id()
		var ov: bool = box.intersects(e.hurtbox())
		if ov:
			st["in"][k] = true
		elif st["in"].get(k, false) and not st["done"].get(k, false):
			st["done"][k] = true
			var m := {"name": name, "dmg": dmg, "kb": Vector2(260, -160) if last else Vector2(140, -60), "hitstun": 0.45, "blockstun": 0.2, "tier": 2,
				"knockdown": last, "unblockable": true, "spark_color": Color("fff2a0")}
			if e.hittable():
				arena.apply_hit(self, e, m, e.position + Vector2(0, -28), self)


func _phase_tick(d: float) -> void:
	if _phase.is_empty():
		return
	vel.x = move_toward(vel.x, facing * 60.0, 700.0 * d)
	position.x = clampf(position.x, 8.0, 632.0)
	if move_t > 0.25:
		move["frames"] = {"wind": "sp1_wind", "strike": "sp2_wind"}
	_fx_t -= d
	if _fx_t <= 0.0:
		_fx_t = 0.05
		_blur()
	_pass_hit(_phase, 90.0, "PHASE RUN", true)
	if absf(vel.x) < 140.0 and move_t > 0.2:
		move_t = maxf(move_t, float(move["startup"]) + float(move["active"]))


func _lap_start() -> void:
	wall_bound = false
	_lap = {"dir": facing, "n": 0, "in": {}, "done": {}}
	vel.x = facing * 900.0
	arena.shake_screen(5.0)


func _lap_tick(d: float) -> void:
	if _lap.is_empty() or move_t < float(move["startup"]):
		return
	var dr: int = _lap["dir"]
	vel.x = dr * 900.0
	facing = dr
	_fx_t -= d
	if _fx_t <= 0.0:
		_fx_t = 0.045
		_blur(true)
	_pass_hit(_lap, 80.0, "LAP OF FIRE", int(_lap["n"]) >= 2)
	if (dr > 0 and position.x >= arena.WALL_R - 14.0) or (dr < 0 and position.x <= arena.WALL_L + 14.0):
		position.x = clampf(position.x, arena.WALL_L + 14.0, arena.WALL_R - 14.0)
		_lap["n"] += 1
		var w := SpeedWall.new()
		w.team = team
		w.position = Vector2(position.x - dr * 40.0 if _lap["n"] < 3 else 320.0, arena.FLOOR_Y)
		arena.add_hazard(w)
		arena.add_fx({"type": "ring", "pos": w.position + Vector2(0, -30), "life": 0.4, "col": Color("ff8a20")})
		arena.shake_screen(4.0)
		if _lap["n"] >= 3:
			vel.x = 0.0
			move["frames"] = {"wind": "super_wind", "strike": "super2"}  # finish-tape pose
			arena.popup("FIRST POSITION!", position + Vector2(0, -90), Color("ffd23a"))
			move_t = maxf(move_t, float(move["startup"]) + float(move["active"]))
			return
		_lap["dir"] = -dr
		_lap["in"] = {}
		_lap["done"] = {}


func super_move():
	if glucose < 20.0 or cramps:
		return null
	return mk("LAP OF FIRE", 0.3, 3.2, 1.0, 0, Rect2(), Vector2.ZERO, 0, 3,
		{"callout": "LAP OF FIRE!", "tagline": "Race khatam, tum sab disqualified!", "meter_cost": 100.0, "glu": 20.0, "invuln": 4.0, "movefx": true, "pose": "low",
		"anim": "cast", "frames": {"wind": "super_wind", "strike": "super"},
		"on_active_start": _lap_start, "on_update": _lap_tick, "on_end": _end_run})


func duo_super_move(p):
	if p != null and p.id == "rage":
		return mk("EXPLOSIVE COUNTER-ATTACK", 0.35, 1.6, 0.8, 0, Rect2(), Vector2.ZERO, 0, 3,
			{"duo_name": "EXPLOSIVE COUNTER-ATTACK!", "invuln": 2.6, "movefx": true, "pose": "low", "anim": "cast",
			"frames": {"wind": "super_wind", "strike": "super"},
			"on_active_start": _lap_start, "on_update": _duo_tick, "on_end": _end_run})
	return null


func _duo_tick(d: float) -> void:
	_lap_tick(d)
	if not _lap.is_empty() and int(_lap["n"]) >= 1 and not _lap.get("boom", false):
		_lap["boom"] = true
		var e = enemy()
		if e:
			arena.darken = 1.0
			arena.screen_flash(0.7, Color("ffb050"))
			arena.add_fx({"type": "ring", "pos": e.position + Vector2(0, -30), "life": 0.6, "col": Color("ff8a20")})
			var m := {"name": "EXPLOSIVE COUNTER", "dmg": 190.0, "kb": Vector2(360, -300), "hitstun": 0.8, "blockstun": 0.3, "tier": 3, "knockdown": true,
				"unblockable": true, "spark_color": Color("ffb050")}
			arena.apply_hit(self, e, m, e.position + Vector2(0, -30), self)
			arena.shake_screen(12.0)
			arena.stamp("KABOOM", e.position + Vector2(0, -70), Color("ff8a20"), 1.0, 20)


func assist(_dir: String):
	return mk("DASH-THROUGH", 0.1, 0.3, 0.25, 70, Rect2(0, -58, 44, 34), Vector2(200, -60), 0.5, 2,
		{"lunge": Vector2(650, 0), "on_update": _slow(850.0), "knockdown": true, "anim": "cast", "frames": {"wind": "sp2_wind", "strike": "sp2"}})


func tag_in_move():
	return mk("SLIDE IN", 0.0, 0.16, 0.2, 55, Rect2(4, -26, 34, 24), Vector2(200, -80), 0.4, 2,
		{"lunge": Vector2(300, 0), "on_update": _slow(900.0), "anim": "cast", "frames": {"wind": "tagin", "strike": "tagin"},
		"on_start": func(): _say("Sorry, late ho gaya!")})


# ---------------------------------------------------------------- AI
func ai_moves() -> Array:
	return [
		{"btn": "light", "dir": "n", "tag": "poke"},
		{"btn": "light", "dir": "f", "tag": "poke"},
		{"btn": "light", "dir": "d", "tag": ["low", "poke"]},
		{"btn": "light", "dir": "n", "air": true},
		{"btn": "heavy", "dir": "n", "tag": "heavy"},
		{"btn": "heavy", "dir": "d", "tag": ["low", "heavy"], "need": func(f): return f.glucose >= 12.0},
		{"btn": "heavy", "dir": "u", "tag": ["launcher", "antiair"]},
		{"btn": "heavy", "dir": "n", "air": true},
		{"btn": "special", "dir": "n", "tag": ["mobility", "heavy"], "need": func(f): return f.glucose >= 14.0, "cd": 1.5},
		{"btn": "special", "dir": "f", "tag": ["zone", "mobility"], "w": 0.8, "need": func(f): return f.glucose >= 35.0, "cd": 3.0},
		{"btn": "special", "dir": "d", "tag": ["zone"], "w": 0.5, "need": func(f): return f.glucose >= 30.0, "cd": 5.0},
		{"btn": "special", "dir": "u", "tag": ["zone"], "w": 2.0, "need": func(f): return f.glucose < 30.0 and not f._near_cooler(), "cd": 4.0},
	]


# ---------------------------------------------------------------- art (sprites via the rig; overlays only)
func draw_extra() -> void:
	if state == "bench" or is_decoy:
		return
	if Game.cli.has("hitboxes") and move != null and move_active():
		var r: Rect2 = move.get("hitbox", Rect2())
		if facing < 0:
			r.position.x = -r.position.x - r.size.x
		draw_rect(r, Color(1, 0, 0, 0.35))
	# energy-drink can gauge over the head
	var c := Vector2(0, -75)
	var r2 := Rect2(c.x - 3.5, c.y - 6, 7, 12)
	var liq := Color("ff7030") if cramps else (Color("ffe040") if glucose > 25.0 else Color("ff9a30"))
	if cramps and int(anim_t * 6.0) % 2 == 0:
		liq = Color("d83030")
	draw_rect(r2.grow(1.2), Art.OUTLINE)
	draw_rect(r2, Color("2a3a4a"))
	var fh := r2.size.y * glucose / 100.0
	draw_rect(Rect2(r2.position.x, r2.end.y - fh, r2.size.x, fh), liq)
	draw_rect(Rect2(r2.position.x - 1, r2.position.y - 2, r2.size.x + 2, 2.5), Color("c8ced8"))
	draw_rect(Rect2(r2.position.x + 1, r2.position.y + 1, 2, r2.size.y - 3), Color(1, 1, 1, 0.35))
	draw_colored_polygon(PackedVector2Array([c + Vector2(1, -3), c + Vector2(-1.5, 1), c + Vector2(0, 1), c + Vector2(-1, 4), c + Vector2(1.5, -1), c + Vector2(0, -1)]), Color("1a1220") if glucose > 15.0 else Color.WHITE)
	if cramps:
		Art.text(self, c + Vector2(0, -10), "CRAMP!", 8, Color("ff8040"), 1, 2)
		for i in 3:
			var sx := sin(anim_t * 3.0 + i * 2.1) * 12.0
			var sy := -66.0 + fmod(anim_t * 34.0 + i * 13.0, 26.0)
			InkD.dot(self, Vector2(sx, sy), 1.8, Color(0.6, 0.9, 1.0, 0.9))


## debug: --force=btn:dir (e.g. special:f, heavy:u, super) spams one move for team 0 (screenshots)
func _force() -> void:
	var fs := str(Game.cli.get("force", ""))
	if fs == "" or team != 0 or state not in ["idle", "walk"] or arena.phase != "fight":
		return
	if not Game.cli.has("cramp"):
		glucose = 100.0
		cramps = false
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
