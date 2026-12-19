extends Node2D
## Tutorial hazard: comic instruction cards that advance when the player does the thing. Dummies are passive until the last step.
## Used by fights.gd "tutorial" (cfg.hazards = ["tutorial"]). Watches arena.teams[0].active[0].inp + hit_landed. TAB skips a step
## (hold TAB ~1 s to jump to the finale).

const Art = preload("res://scripts/art/art.gd")
const Ink = preload("res://scripts/art/ink.gd")
const AI = preload("res://scripts/fight/ai.gd")

class Passive:
	extends RefCounted
	func get_input(_f, _a) -> Dictionary:
		return {"held": {}, "pressed": {}}

## dev: --tutauto drives team 0 through every card (prints "TUT <id> t=.." per step; a step needing the 45 s fallback is a bug).
class Auto:
	extends RefCounted
	var tut = null
	var n := 0
	func get_input(f, a) -> Dictionary:
		n += 1
		var h := {}
		var p := {}
		var id: String = tut.steps[tut.step]["id"]
		var t: float = tut.step_t
		var en = null
		for m in a.teams[1].active:
			if m.hp > 0.0:
				en = m
		var dx: float = (en.position.x - f.position.x) if en != null else 0.0
		var fwd := "right" if dx > 0.0 else "left"
		var back := "left" if dx > 0.0 else "right"
		var near: bool = absf(dx) < 46.0
		var tick := n % 14 == 0
		match id:
			"move":
				h["left" if fmod(t, 1.0) < 0.5 else "right"] = true
			"jump":
				p["up"] = n % 40 == 0
			"dash":
				var ph := n % 40
				p["right"] = ph == 0 or ph == 6
				h["right"] = ph < 8
			"light", "heavy", "special", "throw":
				if not near:
					h[fwd] = true
				else:
					var btn: String = {"light": "light", "heavy": "heavy", "special": "special", "throw": "heavy"}[id]
					p[btn] = tick
					if id == "throw":
						h[fwd] = true
			"launcher":
				if not near:
					h[fwd] = true
				elif tut.stage == 0:
					h["up"] = true
					p["heavy"] = tick
				else:
					p["up"] = not f.on_ground and n % 10 == 0
					p["light"] = n % 10 == 5
			"block":
				var k := fmod(t, 1.6) < 0.8
				h[back] = true
				h["down"] = not k
			"tag", "backbencher":
				p["tag"] = n % 30 == 0
			"assist":
				p["assist"] = n % 30 == 0
			"super":
				p["super"] = n % 30 == 0
			"finish":
				if tut.ai == null:
					tut.ai = AI.new(0.6)
				return tut.ai.get_input(f, a)
		return {"held": h, "pressed": p}

## keys: tokens; a token that is a symbol/word in SYMS is drawn as plain lettering, everything else as a key-cap.
const SYMS := ["+", "/", "then", "x2", "x3", "..."]
const STEPS := [
	{"id": "move", "title": "MOVE", "text": "Walk left and right.", "keys": ["A", "/", "D"]},
	{"id": "jump", "title": "JUMP", "text": "Jump. Hold a direction to jump across.", "keys": ["W"]},
	{"id": "dash", "title": "DASH", "text": "Double-tap a direction to dash.", "keys": ["D", "D"]},
	{"id": "light", "title": "LIGHT CHAIN", "text": "Tap LIGHT three times on a dummy. The chain auto-combos.", "keys": ["J", "J", "J"]},
	{"id": "heavy", "title": "HEAVY", "text": "Slower, hits harder. Chains: light > heavy > special.", "keys": ["K"]},
	{"id": "launcher", "title": "LAUNCHER > AIR COMBO", "text": "Up + HEAVY launches. Then jump-cancel (UP) and hit LIGHT twice in the air.", "keys": ["W", "+", "K", "then", "W", "J", "J"]},
	{"id": "special", "title": "SPECIAL", "text": "Special move. Down or forward changes it.", "keys": ["L"]},
	{"id": "block", "title": "BLOCK HIGH / LOW", "text": "Hold BACK to block standing. Hold DOWN+BACK to block low.", "keys": ["BACK", "/", "DOWN+BACK"]},
	{"id": "throw", "title": "THROW + TECH", "text": "Right next to a dummy: forward + HEAVY throws. When YOU are thrown, tap HEAVY as you land to tech.", "keys": ["FWD", "+", "K"]},
	{"id": "tag", "title": "TAG", "text": "Swap your partner in.", "keys": ["U"]},
	{"id": "assist", "title": "ASSIST", "text": "Call your partner for one hit. 8 s cooldown.", "keys": ["I"]},
	{"id": "super", "title": "SUPER", "text": "Meter is loaded. Fire your super!", "keys": ["O"]},
	{"id": "backbencher", "title": "BACKBENCHER MODE", "text": "Your partner just got KO'd. Tag anyway: the backbencher rises!", "keys": ["U"]},
	{"id": "finish", "title": "FINISH", "text": "Now KO both dummies. They hit back!", "keys": ["J", "K", "L"]},
]
## From the campaign the tutorial is 5 lessons + the finish (the other 8 stay for free play / menu launches).
const STORY_STEPS := ["move", "light", "block", "tag", "super", "finish"]  # launcher dropped: it was the slow one
var steps: Array = STEPS

var arena = null
var step := 0
var step_t := 0.0
var counter := 0.0
var counter_l := 0.0
var counter_r := 0.0
var stage := 0  ## sub-stage within a step (launcher)
var init_active = null
var started := false
var flash := 0.0
var finished := false
var _tab_prev := false
var _tab_t := 0.0
var _slide := 0.0
var ai = null
var _sig := []


func update(a, _d: float) -> void:
	arena = a


func _start() -> void:
	started = true
	if Game.mode == "story" or Game.cli.has("storytut"):  # --storytut: dev, force the campaign lesson set
		steps = STEPS.filter(func(e): return e["id"] in STORY_STEPS)
	arena.teams[1].ctl = Passive.new()
	if Game.cli.has("tutauto"):
		var au := Auto.new()
		au.tut = self
		arena.teams[0].ctl = au
	arena.hit_landed.connect(_on_hit)
	if not arena.teams[0].active.is_empty():
		init_active = arena.teams[0].active[0]
	for m in arena.teams[1].members:
		m.max_hp = 700.0
	_enter()


func _partner():
	var tm = arena.teams[0]
	for m in tm.members:
		if m != tm.active[0] and not m.is_minion:
			return m
	return null


func _enter() -> void:
	step_t = 0.0
	counter = 0.0
	counter_l = 0.0
	counter_r = 0.0
	stage = 0
	_slide = 0.0
	var id: String = steps[step]["id"]
	if id == "super":
		arena.teams[0].meter = maxf(arena.teams[0].meter, 150.0)
		for m in arena.teams[0].members:  # Kabir's super also needs 10 rage charges, else "Fire your super!" silently fails
			if "charges" in m:
				m.charges = maxi(int(m.charges), 10)
	elif id == "finish":
		arena.teams[1].ctl = AI.new(0.2)
		for m in arena.teams[1].members:  # short finale: dummies start it nearly beaten
			m.hp = m.max_hp * 0.3
			m.disp_hp = m.hp
		var p = _partner()
		if p != null and p.hp <= 0.0:
			p.hp = p.max_hp * 0.6
			p.disp_hp = p.hp
	elif id == "tag":
		init_active = arena.teams[0].active[0] if not arena.teams[0].active.is_empty() else null
	elif id == "backbencher":
		var p = _partner()
		arena.teams[0].bb_used = false
		if p != null:
			p.hp = 0.0
			p.disp_hp = 0.0


func _advance() -> void:
	flash = 1.0
	if Game.cli.has("tutauto"):
		print("TUT %s t=%.1f" % [steps[step]["id"], step_t])
	Sfx.play("coin")
	if arena != null:
		arena.fx.word(Vector2(320, 150), ["NICE!", "GOOD!", "SHABASH!", "YEAH!"].pick_random(), Art.GOLD, 34.0, {"life": 0.7})
	step += 1
	if step >= steps.size():
		step = steps.size() - 1
		return
	_enter()


func _on_hit(att, _def, _dmg: float, mv: Dictionary) -> void:
	if att == null or att.team != 0 or finished:
		return
	var id: String = steps[step]["id"]
	var btn: String = mv.get("btn", "")
	if id == "light" and btn == "light":
		counter += 1.0
	elif id == "heavy" and btn == "heavy":
		counter = 99.0
	elif id == "special" and btn == "special":
		counter = 99.0
	elif id == "throw" and mv.get("throw", false):
		counter = 99.0
	elif id == "launcher":
		if stage == 0 and att.is_launcher(mv):
			stage = 1
			counter = 0.0
		elif stage == 1 and mv.get("_air", false):
			counter += 1.0


func _physics_process(d: float) -> void:
	if arena == null or arena.phase == "end":
		return
	if not started:
		_start()
	flash = maxf(0.0, flash - d * 2.0)
	_slide = minf(1.0, _slide + d * 5.0)
	var tm = arena.teams[0]
	if tm.active.is_empty():
		return
	var a = tm.active[0]
	var held: Dictionary = a.inp.get("held", {})
	var pr: Dictionary = a.inp.get("pressed", {})
	if arena.phase != "fight":
		return
	step_t += d
	var id: String = steps[step]["id"]
	# TAB = skip this step; hold TAB to jump to the finale
	var tab := Input.is_key_pressed(KEY_TAB)
	if tab:
		_tab_t += d
		if _tab_t > 1.0 and id != "finish":
			step = steps.size() - 2
			_advance()
			_tab_t = 0.0
	else:
		_tab_t = 0.0
	if tab and not _tab_prev and id != "finish":
		_advance()
		id = steps[step]["id"]
	_tab_prev = tab
	var ok := false
	match id:
		"move":
			if held.get("left", false) or held.get("right", false):
				if held.get("left", false):
					counter_l += d
				else:
					counter_r += d
			ok = counter_l > 0.35 and counter_r > 0.35
		"jump":
			ok = (pr.get("up", false) and a.on_ground) or not a.on_ground
		"dash":
			ok = a.state in ["dash", "backdash", "airdash"]
		"light", "heavy", "special", "throw":
			ok = counter >= (3.0 if id == "light" else 1.0)
		"launcher":
			ok = stage == 1 and counter >= 2.0
		"block":
			var away: bool = a.on_ground and ((held.get("left", false) and a.facing > 0) or (held.get("right", false) and a.facing < 0))
			if away and a.state in ["idle", "walk", "blockstun", "crouch"]:
				if held.get("down", false):
					counter_r += d
				else:
					counter_l += d
			ok = counter_l > 0.4 and counter_r > 0.4
		"tag":
			ok = tm.active.size() > 0 and tm.active[0] != init_active and init_active != null
		"assist":
			ok = tm.assist_cd > 0.5
		"super":
			ok = tm.meter < 100.0 or (a.move != null and a.move.get("super", false))
		"backbencher":
			ok = a.has_buff("backbencher")
		"finish":
			var alive: Array = arena.teams[1].members.filter(func(m): return m.hp > 0.0)
			finished = alive.is_empty()
	# keep the dummies alive until the finish step
	if id != "finish":
		for m in arena.teams[1].members:
			if m.hp < m.max_hp * 0.3:
				m.hp = m.max_hp * 0.7
				m.disp_hp = m.hp
	if ok and id != "finish":
		_advance()
	elif step_t > 15.0 and id != "finish":
		_advance()  # never hard-lock the tutorial


## Redraw only when the card changes: step, slide-in, key-cap pulse (350 ms), progress bar.
func _process(_d: float) -> void:
	var s := [arena != null, started, step, _slide, int(Time.get_ticks_msec() / 350) % 2, minf(counter, 3.0), minf(counter_l, 0.4), minf(counter_r, 0.4), stage]
	if s != _sig:
		_sig = s
		queue_redraw()


## key-cap: gold rounded square with a letter (wider for words). Returns its width.
func _cap(p: Vector2, key: String, pressed := false) -> float:
	if key in SYMS:
		var w := Ink.text_w(key, 11.0, "body") + 4.0
		Ink.letter(self, p + Vector2(w * 0.5, 4.0), key, 11.0, Ink.INK, {"kind": "body", "align": 1})
		return w + 2.0
	var w := maxf(18.0, Ink.text_w(key, 11.0, "label") + 10.0)
	var dy := 2.0 if pressed else 0.0
	var r := Rect2(p.x, p.y - 9.0 + dy, w, 18.0)
	Ink.poly(self, Ink._rrect_pts(Rect2(r.position + Vector2(0, 2.0 - dy), r.size), 4.0), Color("a07a20"), 1.3)
	Ink.poly(self, Ink._rrect_pts(r, 4.0), Color("ffe08a"), 1.3)
	Ink.letter(self, Vector2(p.x + w * 0.5, p.y + 4.0 + dy), key, 11.0, Ink.INK, {"kind": "label", "align": 1})
	return w + 4.0


func _draw() -> void:
	if arena == null or not started:
		return
	z_index = 90
	var s: Dictionary = steps[step]
	var id: String = s["id"]
	var slide := 1.0 - pow(1.0 - _slide, 3.0)
	var cx := 320.0
	var w := 468.0
	var y := lerpf(-60.0, 84.0, slide)  # below the HUD status lines (y<=62)
	var x0 := cx - w * 0.5
	# the card: slanted paper panel + red caption tab
	var pts := PackedVector2Array([Vector2(x0 + 10, y), Vector2(x0 + w + 10, y), Vector2(x0 + w - 10, y + 64), Vector2(x0 - 10, y + 64)])
	Ink.panel(self, pts, Color("fbf3dc"), 3.0, 2.0, Color("2b2350"))
	var tab_pts := PackedVector2Array([Vector2(x0 - 4, y - 9), Vector2(x0 + 126, y - 9), Vector2(x0 + 118, y + 9), Vector2(x0 - 8, y + 9)])
	Ink.poly(self, tab_pts, Color("e0302a"), 2.0)
	Ink.letter(self, Vector2(x0 + 4, y + 4), "%d/%d" % [step + 1, steps.size()], 12.0, Color.WHITE, {"outline": 1.5, "kind": "label"})
	Ink.letter(self, Vector2(x0 + 44, y + 4), "TRAINING", 10.0, Color("ffe08a"), {"kind": "label"})
	Ink.letter(self, Vector2(x0 + 18, y + 28), s["title"], 22.0, Color("e0302a"), {"outline": 2.5, "skew": 0.15, "rot": -0.02})
	Ink.letter(self, Vector2(x0 + 18, y + 47), s["text"], 11.0, Ink.INK, {"kind": "body"})
	# key caps on the right
	var total := 0.0
	for k in s["keys"]:
		total += (Ink.text_w(k, 11.0, "body") + 6.0) if k in SYMS else (maxf(18.0, Ink.text_w(k, 11.0, "label") + 10.0) + 4.0)
	var kx := x0 + w - 18.0 - total
	var pulse := int(Time.get_ticks_msec() / 350) % 2 == 0
	for k in s["keys"]:
		kx += _cap(Vector2(kx, y + 26.0), k, pulse and not (k in SYMS))
	# progress for the multi-part steps
	var prog := -1.0
	if id == "light":
		prog = counter / 3.0
	elif id == "move" or id == "block":
		prog = (minf(counter_l, 0.4) + minf(counter_r, 0.4)) / 0.8
	elif id == "launcher":
		prog = (0.5 if stage == 1 else 0.0) + 0.25 * minf(counter, 2.0)
	if prog >= 0.0:
		Ink.bar_ruler(self, Rect2(x0 + 18, y + 54, w - 36, 6), clampf(prog, 0.0, 1.0), clampf(prog, 0.0, 1.0), Color("40c080"))
	# step pips + skip hint under the card
	for i in steps.size():
		var c := Color("40c080") if i < step else (Art.GOLD if i == step else Color("554a6a"))
		Ink.dot(self, Vector2(cx - steps.size() * 5.0 + i * 10.0 + 5.0, y + 76.0), 3.0, Ink.INK)
		Ink.dot(self, Vector2(cx - steps.size() * 5.0 + i * 10.0 + 5.0, y + 76.0), 2.2, c)
	Ink.letter(self, Vector2(cx + w * 0.5 - 6.0, y + 84.0), "TAB: SKIP", 9.0, Color(1, 1, 1, 0.8), {"outline": 2.0, "align": 2, "kind": "label"})
	# the NICE! pop comes from arena.fx.word in _advance (one, not two)
