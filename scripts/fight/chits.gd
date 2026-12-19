extends RefCounted
## CHITS (docs/FUN_PASS.md A): perks picked after a won story fight, saved in Game.state["chits"], team 0 only.
## Static part = data + offer logic. Instance part = one per arena (arena.chits, null when nothing is owned), driven by
## small guarded hooks in arena.gd / fighter.gd:  `if chits: chits.<hook>(...)`.
const Projectile = preload("res://scripts/fight/projectile.gd")
const Ink = preload("res://scripts/art/ink.gd")
const PICK := "res://scripts/ui/chit_pick.gd"
const SILENT := ["tutorial", "boss_principal", "boss_ashwatthama"]  ## no chit after these (the story needs that silence)

## kits = party members it suits ([] = suits everyone). tag = the one-word stamp on the slip.
const ALL := [
	{"id": "chalk_bomb", "name": "CHALK BOMB TAG", "tag": "TAG", "kits": [], "text": "Enter like you own the place.",
		"fx": "Tag in: chalk blast pushes enemies back"},
	{"id": "dustbin", "name": "DUSTBIN DIPLOMA", "tag": "PROP", "kits": [], "text": "The bin believes in you.",
		"fx": "Thrown props bounce once and hit again"},
	{"id": "backbench", "name": "BACK-BENCH COUNTER", "tag": "BLOCK", "kits": [], "text": "You were awake the whole time.",
		"fx": "Block just in time: attacker is stunned"},
	{"id": "proxy", "name": "DOUBLE PROXY", "tag": "ASSIST", "kits": ["hero", "tech", "tycoon", "pen"], "text": "\"Present, sir.\" \"Present, sir.\"",
		"fx": "Every assist: partner strikes twice"},
	{"id": "study", "name": "LAST-MINUTE STUDY", "tag": "LOW HP", "kits": ["hero", "rage", "sports", "pen"], "text": "The exam is tomorrow. It is always tomorrow.",
		"fx": "Under 25% health: lights cancel into anything"},
	{"id": "sheet", "name": "EXTRA SHEET", "tag": "AIR", "kits": ["sports", "hero", "duster", "tech"], "text": "Sir, supplement please.",
		"fx": "Press jump again in the air"},
	{"id": "tiffin", "name": "TIFFIN TOSS", "tag": "KO", "kits": ["tycoon", "hero", "rage"], "text": "Share with the class.",
		"fx": "A KO drops a tiffin: first to grab heals"},
	{"id": "bell", "name": "LOUD BELL", "tag": "LAUNCH", "kits": ["rage", "sports", "duster", "hero"], "text": "Period over.",
		"fx": "Launchers make enemies hang in the air longer"},
	{"id": "ruler", "name": "RULER SLAP", "tag": "SWEEP", "kits": ["hero", "pen", "duster", "sports"], "text": "Hands out. Palms up.",
		"fx": "Crouching attack sends a chalk wave along the floor"},
	{"id": "encore", "name": "ENCORE", "tag": "SUPER", "kits": ["rage", "hero", "tycoon", "duster"], "text": "Once more from the top.",
		"fx": "After a super lands: next hit repeats"},
	{"id": "jet", "name": "PAPER JET", "tag": "DASH", "kits": ["tech", "pen", "hero", "sports"], "text": "Physics, finally useful.",
		"fx": "Dashing forward leaves a flying paper plane"},
	{"id": "question", "name": "ONE MORE QUESTION", "tag": "SURVIVE", "kits": [], "text": "Sir, I'm still writing.",
		"fx": "First KO of the fight: stay on 1 health"},
]


static func info(id: String) -> Dictionary:
	for c in ALL:
		if c["id"] == id:
			return c
	return {}


## Owned ids. Dev: --ownchits=a,b,c (or "all") adds chits for this run without touching the save.
static func owned() -> Array:
	var o: Array = Array(Game.state.get("chits", [])).duplicate()
	var dev := str(Game.cli.get("ownchits", ""))
	if dev != "":
		for c in ALL:
			if (dev == "all" or dev == "1" or dev.split(",").has(c["id"])) and not o.has(c["id"]):
				o.append(c["id"])
	return o


static func suits(id: String, party: Array) -> bool:
	var k: Array = info(id).get("kits", [])
	if k.is_empty():
		return false
	for p in party:
		if k.has(p):
			return true
	return false


## Three unowned chits, one of which suits the party (when any unowned one does). Fewer if almost all are owned.
static func offer(party: Array, rng := RandomNumberGenerator.new()) -> Array:
	var have: Array = Array(Game.state.get("chits", []))
	var pool: Array = ALL.map(func(c): return c["id"]).filter(func(i): return not have.has(i))
	var out: Array = []
	var fit: Array = pool.filter(func(i): return suits(i, party))
	if not fit.is_empty():
		out.append(fit[rng.randi() % fit.size()])
		pool.erase(out[0])
	while out.size() < 3 and not pool.is_empty():
		var i: String = pool[rng.randi() % pool.size()]
		pool.erase(i)
		out.append(i)
	out.shuffle()
	return out


## Called by the arena after the result card of a WON story fight. true = the pick screen took over (it ends with Game.step_done()).
static func pick_after(params: Dictionary) -> bool:
	if Game.mode != "story" or str(params.get("type", "")) != "fight" or SILENT.has(str(params.get("fight", ""))):
		return false
	var o := offer(Array(Game.state.get("party", [])))
	if o.is_empty():
		return false
	Game.goto(PICK, {"offer": o})
	return true


## One line for the journal's REPORT CARDS tab.
static func line() -> String:
	var o := owned()
	if o.is_empty():
		return "CHITS: NONE YET. WIN A FIGHT, TAKE A SLIP."
	return "CHITS: " + ", ".join(o.map(func(i): return str(info(i).get("name", i))))


static func make(arena):
	if (Game.mode != "story" or str(arena.params.get("type", "")) != "fight") and not Game.cli.has("chitshow"):
		return null
	var o := owned()
	if o.is_empty():
		return null
	var c = new()
	c.a = arena
	for i in o:
		c.own[i] = true
	return c


# ================================================================ per-fight instance
var a = null  ## the arena
var own := {}
var fired := {}  ## id -> times the effect actually happened (self-check reads this)
var _tags: Array = []  ## fighters tagging in (burst when they land)
var _assist_n := 0
var _proxy: Array = []
var _jumped := {}
var _guard_since := {}
var _enc := {}
var _jet_t := {}
var _low := {}
var _tiffins: Array = []
var _echo: Array = []
var _show_fire := -1.0
var _show_n := 0
var _hang := {}  ## launched enemy -> arena time the bell hang ends
var _question_used := false  ## ONE MORE QUESTION: once per fight for the whole team


func fire(id: String) -> void:
	fired[id] = int(fired.get(id, 0)) + 1


func _mine(f) -> bool:
	return f != null and is_instance_valid(f) and f.team == 0


func _say(pos: Vector2, text: String, col: Color) -> void:
	a.fx.word(pos, text, col, 26.0, {"life": 0.7})


func tick(d: float) -> void:
	if Game.cli.has("chitshow") and not a.teams[0].active.is_empty():  # dev: --chitshow=chalk_bomb|jet|ruler fires it; --chitseq saves 4 frames 0.12 s apart after one firing (shots/burst_<chit>_N.png) and quits
		var sf = a.teams[0].active[0]
		var seq: bool = Game.cli.has("chitseq")
		if _show_fire < 0.0 and a.t > 2.5 or (not seq and a.t > 2.0 and int(a.t * 1.25) != int((a.t - d) * 1.25)):
			_show_fire = a.t if _show_fire < 0.0 else _show_fire
			match str(Game.cli["chitshow"]):
				"chalk_bomb": _chalk_burst(sf)
				"jet": _paper_jet(sf)
				"ruler": _ruler_wave(sf)
		if seq and _show_fire >= 0.0 and _show_n < 4 and a.t >= _show_fire + 0.06 + 0.12 * _show_n:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
			a.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://shots/burst_%s_%d.png" % [Game.cli["chitshow"], _show_n]))
			_show_n += 1
		elif seq and _show_n >= 4:
			a.get_tree().quit()
	for f in a.teams[0].members:
		if f.state == "bench":
			continue
		var id: int = f.get_instance_id()
		if f.on_ground:
			_jumped.erase(id)
		if own.has("backbench"):
			var h: Dictionary = f.inp.get("held", {})
			var e = a.nearest_enemy(f)
			var back := false
			if e != null and f.state in ["idle", "walk", "crouch"]:
				back = (h.get("left", false) and e.position.x > f.position.x) or (h.get("right", false) and e.position.x < f.position.x)
			if back:
				if not _guard_since.has(id):
					_guard_since[id] = a.t
			elif f.state != "blockstun":
				_guard_since.erase(id)
		if own.has("study") and f.hp > 0.0 and f.hp < f.max_hp * 0.25:
			if not _low.has(id):
				_low[id] = true
				_say(f.position + Vector2(0, -80), "EXAM TOMORROW!", Color("ffe040"))
		elif _low.has(id) and f.hp >= f.max_hp * 0.25:
			_low.erase(id)
		if own.has("jet") and f.state == "dash" and f.state_t < 0.1 and a.t - float(_jet_t.get(id, -9.0)) > 0.8:
			_jet_t[id] = a.t
			_paper_jet(f)
		if own.has("ruler") and f.state == "attack" and f.move != null and not f.move.get("_ruler", false) and f.move_t >= float(f.move.get("startup", 0.05)) \
				and (str(f.move.get("_guard", "")) == "low" or f.inp.get("held", {}).get("down", false)) and str(f.move.get("btn", "")) in ["light", "heavy", "special"] and not f.is_assist:
			f.move["_ruler"] = true
			_ruler_wave(f)
	for q in _echo.duplicate():
		if a.t >= float(q["t"]):
			_echo.erase(q)
			var ea = q["att"]
			var ed = q["def"]
			if is_instance_valid(ea) and is_instance_valid(ed) and ed.hittable() and ed.state not in ["bench", "leaving", "tag_in", "ko"]:
				fire("encore")
				_say(ed.position + Vector2(0, -80), "ENCORE!", Color("ffd24a"))
				a.add_fx({"type": "ring", "pos": ed.position + Vector2(0, -30), "life": 0.4, "col": Color("ffd24a")})
				a.apply_hit(ea, ed, q["mv"], ed.position + Vector2(0, -30), ea)
	for e in _hang.keys():
		if not is_instance_valid(e) or a.t > float(_hang[e]) or e.on_ground or e.state != "hitstun":
			_hang.erase(e)
		else:
			e.juggle_g = 0.4
			e.stun = maxf(e.stun, 0.4)
	for k in _tags.duplicate():
		if not is_instance_valid(k) or k.state == "ko":
			_tags.erase(k)
		elif k.state != "tag_in":
			_tags.erase(k)
			_chalk_burst(k)
	for k in _enc.keys().duplicate():
		_enc_tick(k, _enc[k])
	for q in _proxy.duplicate():
		_proxy_tick(q)
	for tf in _tiffins.duplicate():
		_tiffin_tick(tf, d)


# ---------------------------------------------------------------- hooks
func on_hit(att, def, _dmg: float, mv: Dictionary) -> void:
	if att == null or att.team != 0 or mv.get("burst", false):
		return
	if own.has("bell") and not mv.get("projectile", false) and att.is_launcher(mv) and def.team == 1 and def.state == "hitstun" and not def.is_boss:
		_hang[def] = a.t + 1.7
		fire("bell")
		a.fx.word(def.position + Vector2(0, -80), "DING DONG!", Color("ffd24a"), 30.0, {"life": 0.8})
		a.add_fx({"type": "ring", "pos": def.position + Vector2(0, -30), "life": 0.6, "col": Color("ffd24a")})
		a.shake_screen(4.0)
		Sfx.play("bell", -4.0)
	if own.has("encore"):
		if mv.get("super", false) and not _enc.has(att):
			_enc[att] = {"phase": 0, "t": a.t}
		elif _enc.has(att) and int(_enc[att]["phase"]) == 1 and not mv.get("super", false) and not mv.get("projectile", false):
			_enc.erase(att)  # the next hit within 2 s of the super repeats once
			var em: Dictionary = {"name": "ENCORE", "dmg": float(mv.get("dmg", 30.0)) * 0.9, "kb": mv.get("kb", Vector2(120, 0)), "hitstun": float(mv.get("hitstun", 0.3)), "tier": int(mv.get("tier", 1)), "unblockable": true, "burst": true}
			_echo.append({"t": a.t + 0.22, "att": att, "def": def, "mv": em})


func on_block(att, def) -> void:
	if not own.has("backbench") or not _mine(def) or att == null or not is_instance_valid(att) or att.is_boss:
		return
	var since = _guard_since.get(def.get_instance_id())
	if since == null or a.t - float(since) > 0.5:
		return
	_guard_since.erase(def.get_instance_id())
	fire("backbench")
	att.freeze(0.9)
	att.hit_flash = 0.3
	a.fx.word(att.position + Vector2(0, -80), "BACK-BENCH!", Color("9be8ff"), 28.0, {"life": 0.8})
	a.add_fx({"type": "ring", "pos": def.position + Vector2(0, -30), "life": 0.4, "col": Color("9be8ff")})
	a.hitstop_frames(5)


func on_tag(inc) -> void:
	if own.has("chalk_bomb") and _mine(inc):
		_tags.append(inc)


func on_assist(tm, partner, caller, dir: String) -> void:
	if not own.has("proxy") or tm.idx != 0:
		return
	_proxy.append({"b": partner, "caller": caller, "dir": dir, "t0": a.t})
	_say(caller.position + Vector2(0, -90), "PRESENT, SIR!", Color("ffe9a0"))


## true = the KO is cancelled (ONE MORE QUESTION). Otherwise a tiffin may drop.
func on_ko(def) -> bool:
	if own.has("question") and _mine(def) and not def.is_minion and not _question_used:
		_question_used = true
		def.hp = 1.0
		def.invuln = maxf(def.invuln, 0.8)
		fire("question")
		_say(def.position + Vector2(0, -80), "STILL WRITING!", Color("ffe9a0"))
		a.add_fx({"type": "ring", "pos": def.position + Vector2(0, -30), "life": 0.5, "col": Color("ffe9a0")})
		return true
	if own.has("tiffin") and not def.is_minion:
		var tf := Tiffin.new()
		tf.position = def.position + Vector2(0, -50)
		tf.vel = Vector2(def.facing * -40.0, -220.0)
		a.world.add_child(tf)
		_tiffins.append(tf)
		fire("tiffin")
	return false


func on_proj(p) -> void:
	if not own.has("dustbin") or p.team != 0 or not p.has_meta("prop"):
		return
	var prev: Callable = p.on_hit
	p.on_hit = func(q, tgt, dm):
		if prev.is_valid():
			prev.call(q, tgt, dm)
		if q.hits_left <= 0 and not q.has_meta("bounced"):
			q.set_meta("bounced", true)
			q.hits_left = 1
			q.life = maxf(q.life, 1.0)
			q.vel = Vector2(q.vel.x * 0.55, -230.0)
			q.gravity = 520.0
			q.hits[tgt.get_instance_id()] = q.t + 0.35
			fire("dustbin")
			a.fx.word(q.position + Vector2(0, -26), "BOING!", Color("8fd8ff"), 24.0, {"life": 0.5})
			a.fx.dust(q.position, 5, 0)


## light attacks (low health) may cancel into anything, hit or not
func study(f) -> bool:
	if not own.has("study") or f.team != 0 or f.hp >= f.max_hp * 0.25 or f.move == null:
		return false
	if str(f.move.get("btn", "")) != "light" or f.move_t < float(f.move.get("startup", 0.05)):
		return false
	if not f.buffer.is_empty():
		fire("study")
	return true


func extra_jump(f) -> bool:
	if not own.has("sheet") or f.team != 0 or f.on_ground or f.state_t < 0.12 or f.state not in ["jump", "walk", "idle"]:
		return false
	var id: int = f.get_instance_id()
	if _jumped.has(id):
		return false
	_jumped[id] = true
	fire("sheet")
	a.dust(f.position, 6)
	a.add_fx({"type": "ring", "pos": f.position + Vector2(0, -6), "life": 0.35, "col": Color("f6efdc")})
	return true


# ---------------------------------------------------------------- effects
func _chalk_burst(f) -> void:
	fire("chalk_bomb")
	var p: Vector2 = f.position
	a.dust(p, 26)
	for i in 3:
		a.add_fx({"type": "ring", "pos": p + Vector2(0, -10 - i * 6), "life": 0.45 + i * 0.15, "col": Color.WHITE})
	a.fx.shockwave(p + Vector2(0, -20))
	a.fx.word(p + Vector2(0, -90), "CHALK BOMB!", Color("fffaf0"), 38.0, {"life": 0.8})
	a.shake_screen(3.0)
	for e in a.enemies_of(f):
		if e.hittable() and e.state not in ["bench", "leaving", "tag_in", "ko"] and absf(e.position.x - p.x) < 110.0 and absf(e.position.y - p.y) < 90.0:
			a.apply_hit(f, e, {"name": "CHALK BOMB", "dmg": 12.0, "kb": Vector2(300, -110), "hitstun": 0.45, "tier": 1, "unblockable": true, "burst": true}, e.position + Vector2(0, -30), f)


func _proxy_tick(q: Dictionary) -> void:
	var b = q["b"]
	var c = q["caller"]
	if not is_instance_valid(b) or not is_instance_valid(c) or a.t - float(q["t0"]) > 3.0 or c.state in ["ko", "bench"] or b.state == "ko":
		_proxy.erase(q)
		return
	if b.state != "bench" or a.t - float(q["t0"]) < 0.5:
		return
	_proxy.erase(q)
	var e = a.nearest_enemy(c)
	b.enter_assist(c, str(q["dir"]))
	if e != null:  # second wave arrives from the far side of the enemy
		var s: float = signf(e.position.x - c.position.x)
		if s != 0.0:
			b.position.x = clampf(e.position.x + s * 46.0, 30.0, 610.0)
			b.facing = int(-s)
	fire("proxy")
	_say(b.position + Vector2(0, -90), "PRESENT, SIR!", Color("ffe9a0"))


func _enc_tick(f, r: Dictionary) -> void:
	if not is_instance_valid(f) or f.state in ["ko", "bench", "leaving"] or a.t - float(r["t"]) > (8.0 if int(r["phase"]) == 0 else 2.0):
		_enc.erase(f)
		return
	var in_super: bool = f.state == "attack" and f.move != null and f.move.get("super", false)
	if int(r["phase"]) == 0 and not in_super:
		r["phase"] = 1
		r["t"] = a.t


func _paper_jet(f) -> void:
	fire("jet")
	var p = Projectile.new()
	var fc: float = f.facing
	p.position = f.position + Vector2(fc * 30.0, -34.0 * f.unit)
	p.owner_f = f
	p.team = 0
	p.color = Color("f6efdc")
	p.vel = Vector2(fc * 700.0, 0.0)  # ~0.7 s to the screen edge
	p.size = Vector2(60, 24)
	p.dmg = 45.0
	p.kb = Vector2(140, -40)
	p.hitstun = 0.28
	p.tier = 1
	p.life = 0.8
	p.clash = false
	p.z_index = 20
	p.process_fn = func(q, _d):
		if q.has_meta("spin"):
			q.set_meta("spin", float(q.get_meta("spin")) + _d * 14.0)
			q.vel.x *= 0.96
		else:
			q.vel.y = sin(q.t * 12.0) * 40.0
	p.on_hit = func(q, _tgt, _dm):  # spins down when it hits
		q.set_meta("spin", 0.01)
		q.gravity = 900.0
		q.vel = Vector2(q.vel.x * 0.25, -120.0)
		q.life = minf(q.life, 0.45)
	p.draw_fn = func(q):
		var s: float = fc
		var sp: float = float(q.get_meta("spin", 0.0)) * s
		q.draw_set_transform(Vector2.ZERO, sp, Vector2.ONE)
		for i in 4:  # speed trail
			Ink.stroke(q, [Vector2(-38 * s - i * 14 * s, -9 + i * 6), Vector2(-20 * s - i * 14 * s, -9 + i * 6)], 3.0, 0.8, Color(1, 1, 1, 0.85 - i * 0.2))
		var top := PackedVector2Array([Vector2(-34 * s, -12), Vector2(36 * s, 0), Vector2(-34 * s, 14), Vector2(-14 * s, 2)])
		Ink.poly(q, top, Color("fffaf0"), 2.4)
		Ink.poly(q, [Vector2(-14 * s, 2), Vector2(36 * s, 0), Vector2(-34 * s, 14)], Color("cfc4a8"), 0.0)
		for r in 3:  # notebook lines on the wing
			Ink.stroke(q, [Vector2(-28 * s + r * 4 * s, -8 + r * 4), Vector2(-4 * s + r * 4 * s, -3 + r * 3)], 1.0, 1.0, Color(0.45, 0.6, 0.9, 0.9))
		Ink.stroke(q, [Vector2(-14 * s, 2), Vector2(36 * s, 0)], 2.2, 1.0, Color("6a5a90"))
		q.draw_set_transform(Vector2.ZERO)
	a.add_projectile(p)
	Sfx.play("whoosh", -2.0, 1.7)
	a.fx.word(f.position + Vector2(0, -78), "FWISH!", Color("fffaf0"), 26.0, {"life": 0.4})
	if Game.cli.has("chitdbg"):
		print("JET spawn pos=", p.position, " life=", p.life)


func _ruler_wave(f) -> void:
	fire("ruler")
	var p = Projectile.new()
	var fc: float = f.facing
	var x0: float = f.position.x + fc * 30.0
	p.position = Vector2(x0, a.FLOOR_Y - 20.0)
	p.owner_f = f
	p.team = 0
	p.color = Color("f6efdc")
	p.vel = Vector2(fc * 300.0, 0.0)
	p.size = Vector2(46, 40)
	p.dmg = 35.0
	p.kb = Vector2(170, -60)
	p.hitstun = 0.3
	p.tier = 1
	p.life = 220.0 / 300.0  # runs 220 px
	p.clash = false
	p.z_index = 20
	p.hits_left = 3
	p.multi_gap = 0.3
	p.on_expire = func(q): _chalk_line(x0, q.position.x)
	p.draw_fn = func(q):
		var s: float = fc
		var back: float = (q.position.x - x0) * -1.0  # local x of the start point
		Ink.stroke(q, [Vector2(back, 18), Vector2(0, 18)], 3.0, 3.0, Color(1, 1, 1, 0.95))  # the white line left behind
		for i in 6:  # rolling chalk dust, ~40 px high
			var ox: float = -i * 11.0 * s
			var oy: float = 8.0 - absf(sin(q.t * 14.0 + i)) * 20.0
			Ink.puff(q, Vector2(ox, oy), 13.0 - i, 0.5, Color(0.97, 0.95, 0.9, 1.0 - i * 0.12))
	a.add_projectile(p)
	Sfx.play("land", -2.0, 0.6)
	Sfx.play("whoosh", -6.0, 0.8)
	a.fx.word(f.position + Vector2(fc * 60.0, -70.0), "THWAP!", Color("fffaf0"), 34.0, {"life": 0.5})
	a.dust(Vector2(f.position.x + fc * 40.0, a.FLOOR_Y), 8)
	if Game.cli.has("chitdbg"):
		print("RULER spawn pos=", p.position, " life=", p.life)


func _chalk_line(x0: float, x1: float) -> void:
	var l := FadeLine.new()
	l.x0 = x0
	l.x1 = x1
	l.y = a.FLOOR_Y - 2.0
	l.z_index = 5
	a.world.add_child(l)


class FadeLine extends Node2D:
	var x0 := 0.0
	var x1 := 0.0
	var y := 0.0
	var t := 0.0

	func _process(d: float) -> void:
		t += d
		queue_redraw()
		if t > 0.6:
			queue_free()

	func _draw() -> void:
		Ink.stroke(self, [Vector2(x0, y), Vector2(x1, y)], 3.0, 3.0, Color(1, 1, 1, 0.95 * (1.0 - t / 0.6)))


func _tiffin_tick(tf, d: float) -> void:
	if not is_instance_valid(tf):
		_tiffins.erase(tf)
		return
	tf.t += d
	if tf.position.y < a.FLOOR_Y:
		tf.vel.y += 700.0 * d
		tf.position += tf.vel * d
		tf.position.y = minf(tf.position.y, a.FLOOR_Y)
		tf.position.x = clampf(tf.position.x, 30.0, 610.0)
	if tf.t > 10.0:
		tf.queue_free()
		_tiffins.erase(tf)
		return
	for f in a.field():
		if f.state in ["ko", "bench", "leaving", "tag_in"] or f.is_minion:
			continue
		if absf(f.position.x - tf.position.x) < 24.0 and absf(f.position.y - tf.position.y) < 50.0 and tf.t > 0.3:
			f.heal(f.max_hp * 0.2)
			fire("tiffin_grab")
			a.fx.word(f.position + Vector2(0, -80), "YUM!", Color("ffb040"), 26.0, {"life": 0.6})
			a.add_fx({"type": "ring", "pos": f.position + Vector2(0, -30), "life": 0.45, "col": Color("7aff9a")})
			tf.queue_free()
			_tiffins.erase(tf)
			return


class Tiffin extends Node2D:
	var t := 0.0
	var vel := Vector2.ZERO

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var bob := sin(t * 5.0) * 1.5
		var wob := 0.15 * sin(t * 8.0) if vel.y != 0.0 and position.y < 300.0 else 0.0
		draw_set_transform(Vector2(0, bob), wob, Vector2.ONE)
		for i in 3:
			var y := -4.0 - i * 9.0
			Ink.poly(self, [Vector2(-9, y), Vector2(9, y), Vector2(9, y - 8), Vector2(-9, y - 8)], Color("c9ced8") if i != 1 else Color("e8ecf2"), 1.5)
		Ink.stroke(self, [Vector2(-7, -30), Vector2(0, -36), Vector2(7, -30)], 1.5, 1.5, Ink.INK)
		Ink.star(self, Vector2(0, -42), 4.0, Color("7aff9a"), 1.0)
		if t > 7.0 and int(t * 8.0) % 2 == 0:
			Ink.dot(self, Vector2(0, -16), 14.0, Color(1, 1, 1, 0.25))
		draw_set_transform(Vector2.ZERO)
