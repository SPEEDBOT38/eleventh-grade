extends Node2D
const Sprites = preload("res://scripts/art/sprites.gd")
## Comic fight HUD (ART_BIBLE §8): ruler HP bars, torn-paper portraits, chalk-stick meter, brass bell timer, combo counter,
## callouts, banners. Lives on CanvasLayer 60 (not post-processed, not zoomed). Logical space 640x360.
##
## API
##   setup(arena)                         then it redraws itself every frame from arena state (read with guards, see below)
##   portrait_fn: Callable(canvas, fighter, rect: Rect2)   optional; draw the portrait INSIDE rect (default: coloured initial)
##   banner(text, sub := "", col := GOLD, secs := 1.4)     queue a slanted centre banner ("PERIOD 1" / "FIGHT!" / "K.O.!")
##   round_intro(n := 1)   finish_banner(winner_team: int)  convenience banner sequences
##   clear_banners()
##   auto_banners := true                 when true the HUD fires banners itself on arena.phase changes
##                                        (intro -> "PERIOD n" + "FIGHT!", end -> K.O. banner). Set false to drive them by hand.
##   draw_screen_fx := true               HUD also draws arena.flash (full-screen flash) and arena.red_edge (PT whistle border)
## Reads (all via guarded get): arena.teams[i] {members, active, meter 0-300, assist_cd, combo, combo_dmg?, gaze_locked,
##   max_active, bb_t?}, fighter {display_name, color, hp, max_hp, disp_hp, id, is_boss, hud_text(), state, phases?, phase_idx?},
##   arena.time_left, arena.callouts [{text,col,t,t0}], arena.gaze {on,team,t}, arena.red_edge, arena.flash, arena.flash_col,
##   arena.phase, arena.round?. Teams/fighters may be Objects or Dictionaries.

const Ink = preload("res://scripts/art/ink.gd")
const GOLD := Color("ffd24a")
const RED := Color("e0302a")
const W := 640.0
const H := 360.0

var arena = null
var portrait_fn := Callable()
var auto_banners := true
var draw_screen_fx := true
var t := 0.0
var _cmb := [{"n": 0, "shown": 0, "pop": 0.0, "hold": 0.0}, {"n": 0, "shown": 0, "pop": 0.0, "hold": 0.0}]
var _banners: Array = []
var _prev_phase := ""
var _frozen := -1.0


## -1 = root (clock, combo and banner state, draws nothing). Children are canvas items that each redraw only when their own
## signature changes (Godot keeps a canvas item's commands until queue_redraw): 0 hp bars, 1 chrome (portraits, names, labels,
## ruler ticks and outlines), 2 super meter, 3 stopwatch + badges, 4 bell timer, 5 combo burst plates (turn 6x a second),
## 6 combo lettering, 7 gaze / callouts / banner / screen fx. Child order = draw order.
var _part := -1
const _EVERY := [0.021, 0.08, 0.021, 0.021, 0.04, 0.021, 0.021, 0.021]


func setup(a) -> void:
	arena = a
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _part < 0:
		for k in 8:
			var c = get_script().new()
			c._part = k
			c.arena = a
			c._cmb = _cmb  # shared by reference: the root only mutates them in place
			c._banners = _banners
			c._acc = k * 0.004  # staggered so the parts do not all redraw in one frame
			add_child(c)


## Review helper: freeze the HUD clock (animations stop) at time `tt`.
func freeze(tt: float) -> void:
	_frozen = tt
	t = tt


func banner(text: String, sub := "", col := GOLD, secs := 1.4) -> void:
	_banners.append({"text": text, "sub": sub, "col": col, "t": 0.0, "dur": secs})


func round_intro(n := 1) -> void:
	var sub := str(g(g(arena, "cfg", {}), "intro", "")).to_upper()  # the fight title replaces GET READY
	banner("PERIOD %d" % n, sub if sub != "" else "GET READY", Color("fff1c9"), 1.2)
	banner("FIGHT!", "", GOLD, 0.9)


func finish_banner(winner_team := 0) -> void:
	if winner_team == 0:
		banner("K.O.!", "FULL MARKS", Color("5be37d"), 2.0)
	elif winner_team == 1:
		banner("K.O.!", "SEE ME AFTER CLASS", RED, 2.0)
	else:
		banner("TIME UP!", "PENCILS DOWN", GOLD, 2.0)


func clear_banners() -> void:
	_banners.clear()


# ------------------------------------------------------------------ helpers
static func g(o, key: String, def = null):
	if o == null:
		return def
	if o is Dictionary:
		return o.get(key, def)
	if o is Object and key in o:
		return o.get(key)
	return def


func _txt(p: Vector2, s: String, size: float, col: Color, kind := "label", align := 0, ol := 3.0, extra := {}) -> void:
	var o := {"kind": kind, "outline": ol, "align": align}
	o.merge(extra, true)
	Ink.letter(self, p, s, size, col, o)


func _hud_text(f) -> String:
	if f is Dictionary:
		return str(f.get("hud_text", ""))
	if f is Object and f.has_method("hud_text"):
		return str(f.hud_text())
	return ""


static func _torn(r: Rect2, seed: float, jag := 1.8, step := 7.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var i := 0.0
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for e in 4:
		var a: Vector2 = corners[e]
		var b: Vector2 = corners[(e + 1) % 4]
		var n := maxi(2, int(a.distance_to(b) / step))
		var nrm := (b - a).orthogonal().normalized()
		for j in n:
			i += 1.0
			out.append(a.lerp(b, float(j) / n) + nrm * (Ink._r(seed, i) - 0.5) * 2.0 * jag)
	return out


var _acc := 0.0
var _last_sig := 0


## Hash of everything this part would draw. When it is unchanged (and nothing animates) the redraw is skipped: the canvas commands persist.
func _sig() -> int:
	var teams = g(arena, "teams", [])
	var parts: Array = []
	var anim := false
	if _part >= 4:
		var tl := float(g(arena, "time_left", 99.0))
		parts.append([_boss() != null, ceili(maxf(tl, 0.0)), tl < 900.0])
		if _part == 4:
			anim = tl < 10.0 and tl > 0.0
		elif _part <= 6:
			for i in 2:
				var c: Dictionary = _cmb[i]
				if c["hold"] > 0.0 and c["shown"] >= 2:
					var a := snappedf(clampf(c["hold"] / 0.25, 0.0, 1.0), 0.04)
					if _part == 5:
						parts.append([int(t * 6.0), a])
					else:
						parts.append([c["shown"], floorf(c["pop"] * 24.0), int(t * 12.0) % 2 if c["shown"] >= 10 else 0, a, int(float(g(teams[i], "combo_dmg", 0.0))) if i < teams.size() else 0])
				else:
					parts.append(0)
		else:  # animated pieces change at their own rates, not every frame
			var fl := float(g(arena, "flash", 0.0)) > 0.0
			var re := float(g(arena, "red_edge", 0.0)) > 0.0
			var gz := bool(g(g(arena, "gaze", {}), "on", false))
			var cs: Array = g(arena, "callouts", [])
			parts.append([fl, re, gz, _banners.is_empty(), cs.size()])
			for co in cs:  # scale pop for the first 0.28 s, fade for the last 0.2 s
				parts.append([str(g(co, "text", "")), mini(int((maxf(0.01, float(g(co, "t0", 1.0))) - float(g(co, "t", 0.0))) * 24.0), 7), snappedf(clampf(float(g(co, "t", 0.0)) / 0.2, 0.0, 1.0), 0.04)])
			if not _banners.is_empty():
				var b: Dictionary = _banners[0]
				var tt: float = floorf(b["t"] * 24.0) / 24.0
				parts.append([b["text"], b["sub"], tt if (tt < 0.3 or b["dur"] - tt < 0.2) else -1.0])
			anim = fl or re or gz
	else:
		for i in mini(2, teams.size()):
			var tm = teams[i]
			var m = _main(tm)
			var meter := float(g(tm, "meter", 0.0))
			var cd := float(g(tm, "assist_cd", 0.0))
			var mem: Array = g(tm, "members", [])
			var low: bool = m != null and float(g(m, "hp", 1.0)) < 0.25 * float(g(m, "max_hp", 1.0)) and float(g(m, "hp", 1.0)) > 0.0
			if _part == 0:
				for mm in mem:
					var mhp := maxf(1.0, float(g(mm, "max_hp", 1.0)))
					var hp := float(g(mm, "hp", 0.0))
					parts.append([mm.get_instance_id() if mm is Object else 0, snappedf(hp / mhp, 0.002), snappedf(float(g(mm, "disp_hp", hp)) / mhp, 0.002)])
				if low:
					parts.append(int(t * 8.0) % 2)  # hp colour pulse
			elif _part == 1:
				parts.append([int(meter / 100.0), mem.size(), low, m != null and float(g(m, "hp", 1.0)) < 0.3 * float(g(m, "max_hp", 1.0))])
				for mm in mem:
					parts.append([mm.get_instance_id() if mm is Object else 0, float(g(mm, "hp", 0.0)) > 0.0])
				if m != null:
					parts.append([_hud_text(m), g(m, "phase_idx", g(m, "boss_phase", 0))])
				anim = anim or low
			elif _part == 2:
				parts.append(snappedf(meter, 0.25))
				if meter >= 100.0:
					parts.append([int(t * 6.0) % 2, int(t * 6.0) % 3])  # chalk glow + star blink
			else:
				var bb := _bb(tm, m)
				var gl := float(g(tm, "gaze_locked", 0.0)) > 0.0
				parts.append([ceili(cd), cd <= 0.0, snappedf(cd / maxf(0.1, float(g(tm, "assist_cd_max", 8.0))), 0.004), gl, ceili(bb), mem.size(), cd <= 0.0 and int(t * 6.0) % 2 == 0, (gl or bb > 0.0) and int(t * 10.0) % 2 == 0])
	if anim:
		parts.append(int(t * 24.0))
	return hash(parts)


func _process(d: float) -> void:
	if _part >= 0:
		t = get_parent().t
		portrait_fn = get_parent().portrait_fn
		_acc += d
		if _acc >= _EVERY[_part] and arena != null:
			_acc = 0.0
			var sg := _sig()
			if sg != _last_sig:
				_last_sig = sg
				queue_redraw()
		return
	if _frozen < 0.0:
		t += d
	if arena == null:
		return
	_update_combo(d)
	_update_banners(d)


func _boss():
	var teams = g(arena, "teams", [])
	if teams.size() > 1:
		var m1 = _main(teams[1])
		if m1 != null and bool(g(m1, "is_boss", false)):
			return m1
	return null


func _bb(tm, main) -> float:
	var bb := float(g(tm, "bb_t", 0.0))
	if bb <= 0.0 and main != null and main is Object and main.has_method("has_buff") and main.has_buff("backbencher"):
		bb = float(main.buffs["backbencher"]["t"])
	return bb


func _update_combo(d: float) -> void:
	var teams = g(arena, "teams", [])
	for i in mini(2, teams.size()):
		var c: Dictionary = _cmb[i]
		var n: int = int(g(teams[i], "combo", 0))
		if n >= 2:
			if n != c["n"]:
				c["pop"] = 0.22
			c["shown"] = n
			c["hold"] = 1.0
		else:
			c["hold"] = maxf(0.0, c["hold"] - d)
		c["pop"] = maxf(0.0, c["pop"] - d)
		c["n"] = n


func _update_banners(d: float) -> void:
	if auto_banners:
		var ph: String = str(g(arena, "phase", ""))
		if ph != _prev_phase:
			if ph == "intro":
				round_intro(int(g(arena, "round", 1)))
			elif ph == "end" and _prev_phase != "":
				var ft: String = str(g(arena, "finish_text", ""))
				if ft != "":
					banner(ft, "", GOLD, 2.2)
				else:
					finish_banner(int(g(arena, "winner", -1)))
			_prev_phase = ph
	if not _banners.is_empty():
		var b: Dictionary = _banners[0]
		b["t"] += d
		if b["t"] >= b["dur"]:
			_banners.pop_front()


# ------------------------------------------------------------------ draw
func _draw() -> void:
	if arena == null or _part < 0:
		return
	var teams = g(arena, "teams", [])
	var boss = _boss()
	if _part <= 3:
		for i in mini(2, teams.size()):
			if _part == 3:
				_watch(teams[i], i)
			else:
				_team(teams[i], i, boss != null)
		if boss != null and _part < 2:
			_boss_bar(boss)
	elif _part == 4:
		_bell(Vector2(320, 4 + (32 if boss != null else 0)))
	elif _part <= 6:
		_combos()
	else:
		_gaze(70.0 + (32.0 if boss != null else 0.0))
		_callouts()
		_draw_banner()
		if get_parent().draw_screen_fx:
			_screen_fx()


func _main(tm):
	var act: Array = g(tm, "active", [])
	if not act.is_empty():
		return act[0]
	for m in g(tm, "members", []):
		if float(g(m, "hp", 0.0)) > 0.0:
			return m
	var mem: Array = g(tm, "members", [])
	return mem[0] if not mem.is_empty() else null


func _hp_col(fr: float) -> Color:
	if fr > 0.5:
		return GOLD
	if fr > 0.25:
		return GOLD.lerp(Color("ff7a1a"), (0.5 - fr) / 0.25)
	return Color("ff7a1a").lerp(RED, (0.25 - fr) / 0.25)


func _rx(x: float, w: float, left: bool) -> float:
	return x if left else W - x - w


## Parallelogram of Ink.bar_ruler between fractions f0..f1 (same geometry; flip measures from the right edge).
func _span(r: Rect2, flip: bool, f0: float, f1: float) -> PackedVector2Array:
	var sl := r.size.y * 0.5
	var s := -sl if flip else sl
	var bx := r.position.x + (sl if flip else 0.0)
	var bw := r.size.x - sl
	var l := bx + bw * ((1.0 - f1) if flip else f0)
	var rt := bx + bw * ((1.0 - f0) if flip else f1)
	return PackedVector2Array([Vector2(l + s, r.position.y), Vector2(rt + s, r.position.y), Vector2(rt, r.end.y), Vector2(l, r.end.y)])


## Ink.bar_ruler split over two canvas items: part 0 draws the dark body, damage trail and fill (they change constantly);
## part 1 (chrome, drawn after) draws the tick marks and ink border on top (they never change).
func _ruler(r: Rect2, frac: float, trail: float, col: Color, flip: bool) -> void:
	if _part == 1:
		for i in range(1, 10):
			var q := _span(r, flip, i / 10.0, i / 10.0)
			draw_line(q[3], q[3].lerp(q[0], 0.5 if i == 5 else 0.28), Color(Ink.INK, 0.75), 1.0)
		Ink._outline(self, _span(r, flip, 0.0, 1.0), 1.4, Ink.INK)
		return
	frac = clampf(frac, 0.0, 1.0)
	trail = clampf(maxf(trail, frac), 0.0, 1.0)
	Ink.poly(self, _span(r, flip, 0.0, 1.0), Color("241c33"), 1.6)
	if trail > frac:
		Ink._fill(self, _span(r, flip, frac, trail), Ink.PAPER)
	if frac > 0.0:
		var q := _span(r, flip, 0.0, frac)
		Ink._fill(self, q, col)
		Ink._fill(self, PackedVector2Array([q[0], q[1], q[1].lerp(q[2], 0.3), q[0].lerp(q[3], 0.3)]), Color(1, 1, 1, 0.28))


func _team(tm, i: int, boss_mode: bool) -> void:
	var left := i == 0
	var main = _main(tm)
	if main == null:
		return
	if bool(g(main, "is_boss", false)):
		return   # drawn by _boss_bar
	if _part == 2:
		_meter_block(tm, left)
		return
	var oy := 28.0 if boss_mode else 0.0
	var rw := 200.0 if boss_mode else 236.0
	var hp := float(g(main, "hp", 1.0))
	var mhp := maxf(1.0, float(g(main, "max_hp", 1.0)))
	var fr := clampf(hp / mhp, 0.0, 1.0)
	var trail := float(g(main, "disp_hp", hp)) / mhp
	var low := fr < 0.25 and fr > 0.0
	var pulse: float = 1.0 if (low and int(t * 8.0) % 2 == 0) else 0.0
	var col := _hp_col(fr).lerp(Color.WHITE, pulse * 0.45)
	# portrait
	_ruler(Rect2(_rx(54.0, rw, left), 9.0 + oy, rw, 17.0), fr, trail, col, not left)
	if _part == 1:
		var pr := Rect2(_rx(6.0, 42.0, left), 5.0 + oy, 42.0, 46.0)
		if low:
			pr.position += Vector2(sin(t * 60.0), cos(t * 47.0)) * 0.8
		_portrait(main, pr, i)

	if _part == 1:
		var lbl_x := _rx(58.0, 0.0, left)
		var al := 0 if left else 2
		var nm := str(g(main, "display_name", "???")).to_upper()
		_txt(Vector2(lbl_x if left else W - 58.0, 44.0 + oy), nm, 15, Color.WHITE, "label", al, 3.5, {"skew": 0.12, "shadow": Vector2(1.5, 1.5)})
		var ht := _hud_text(main)
		if ht != "":
			_txt(Vector2(lbl_x if left else W - 58.0, 57.0 + oy), ht, 11, g(main, "color", Color.WHITE).lerp(Color.WHITE, 0.25), "body", al, 3.0)
	# partner / mob list
	var maxa: int = int(g(tm, "max_active", 1))
	var mem: Array = g(tm, "members", [])
	var others: Array = []
	for m in mem:
		if m == main or bool(g(m, "is_minion", false)):
			continue
		if maxa > 1:
			if float(g(m, "hp", 0.0)) <= 0.0:
				continue
		others.append(m)
	if maxa <= 1:
		if not others.is_empty():
			_partner(others[0], left, oy)
	else:
		_mob_list(others, left, oy, maxa)
	if _part == 1:
		_meter_block(tm, left)


func _portrait(f, r: Rect2, i: int) -> void:
	var fcol: Color = g(f, "color", Color("888888"))
	var shadow := _torn(Rect2(r.position + Vector2(2.5, 2.5), r.size), 3.0 + i)
	draw_colored_polygon(shadow, Color(Ink.INK, 0.55))
	var tp := _torn(r, 3.0 + i)
	Ink.poly(self, tp, Ink.PAPER, 1.5)
	var inner := r.grow(-3.5)
	Ink.poly(self, Ink._rrect_pts(inner, 2.0, 1), fcol.darkened(0.45), 1.0)
	Ink.halftone(self, inner, fcol.darkened(0.2), 4.0, 0.45)
	if portrait_fn.is_valid():
		portrait_fn.call(self, f, inner)
	else:
		var ini := str(g(f, "display_name", "?")).substr(0, 1).to_upper()
		_txt(inner.get_center() + Vector2(0, 13), ini, 36, fcol.lerp(Color.WHITE, 0.2), "display", 1, 4.0, {"skew": 0.15})
	Ink._outline(self, Ink._rrect_pts(inner, 2.0, 1), 1.2, Ink.INK)


func _partner(m, left: bool, oy: float) -> void:
	var hp := float(g(m, "hp", 0.0))
	var mhp := maxf(1.0, float(g(m, "max_hp", 1.0)))
	var ko := hp <= 0.0
	var colr: Color = Color("6a6478") if ko else g(m, "color", GOLD).lerp(Color.WHITE, 0.15)
	_ruler(Rect2(_rx(170.0, 116.0, left), 31.0 + oy, 116.0, 9.0), hp / mhp, float(g(m, "disp_hp", hp)) / mhp, colr, not left)
	if _part == 0:
		return
	var nm := str(g(m, "display_name", "")).to_upper() + (" - KO" if ko else "")
	_txt(Vector2(170.0 if left else W - 170.0, 52.0 + oy), nm, 11, Color("d6d0e0") if not ko else Color("8a8498"), "label", 0 if left else 2, 3.0)


func _mob_list(others: Array, left: bool, oy: float, maxa: int) -> void:
	var shown := 0
	for m in others:
		if shown >= 4:
			break
		var hp := float(g(m, "hp", 0.0))
		var mhp := maxf(1.0, float(g(m, "max_hp", 1.0)))
		_ruler(Rect2(_rx(150.0, 100.0, left), 30.0 + oy + shown * 11.0, 100.0, 7.0), hp / mhp, float(g(m, "disp_hp", hp)) / mhp, g(m, "color", Color("ff7a1a")), not left)
		shown += 1
	if _part == 0:
		return
	var extra := others.size() - shown
	var left_n := others.size() + 1
	_txt(Vector2(_rx(256.0, 0.0, left) if left else W - 256.0, 40.0 + oy), "%d LEFT" % left_n, 12, Color("ff9a4a"), "label", 0 if left else 2, 3.0, {"skew": 0.12})
	if extra > 0:
		_txt(Vector2(_rx(150.0, 0.0, left) if left else W - 150.0, 38.0 + oy + shown * 11.0 + 6.0), "+%d" % extra, 10, Color("d6d0e0"), "label", 0 if left else 2, 2.5)


func _boss_bar(b) -> void:
	var hp := float(g(b, "hp", 1.0))
	var mhp := maxf(1.0, float(g(b, "max_hp", 1.0)))
	var fr := clampf(hp / mhp, 0.0, 1.0)
	var r := Rect2(30, 6, 580, 16)
	_ruler(r, fr, float(g(b, "disp_hp", hp)) / mhp, _hp_col(fr), true)
	if _part == 0:
		return
	var phases: int = int(g(b, "phases", g(b, "phase_count", 3)))
	var cur: int = int(g(b, "phase_idx", g(b, "boss_phase", 0)))
	for k in range(1, phases):
		var x := r.position.x + (r.size.x - 8.0) * (1.0 - float(k) / phases) + 4.0
		draw_line(Vector2(x, r.position.y - 2), Vector2(x - 8, r.end.y + 2), Ink.INK, 3.0, true)
		draw_line(Vector2(x, r.position.y - 2), Vector2(x - 8, r.end.y + 2), Color("fff1c9"), 1.2, true)
	# portrait-ish shield badge at the right end and name
	var nm := str(g(b, "display_name", "BOSS")).to_upper()
	_txt(Vector2(612, 41), nm, 18, Color.WHITE, "label", 2, 4.0, {"skew": 0.14, "shadow": Vector2(2, 2)})
	var nw := Ink.text_w(nm, 18, "label")
	for k in phases:
		var cx := 612.0 - nw - 18.0 - k * 14.0
		var done := k < cur
		var now := k == cur
		var dm := PackedVector2Array([Vector2(cx, 28), Vector2(cx + 5, 34), Vector2(cx, 40), Vector2(cx - 5, 34)])
		Ink.poly(self, dm, GOLD if (done or now) else Color("3a3550"), 1.3)
	var ht := _hud_text(b)
	if ht != "":
		_txt(Vector2(612, 55), ht, 11, g(b, "color", Color.WHITE).lerp(Color.WHITE, 0.3), "body", 2, 3.0)


func _meter_block(tm, left: bool) -> void:
	var meter := float(g(tm, "meter", 0.0))
	var by := 342.0
	var x0 := 10.0
	var lv := int(meter / 100.0)
	var al := 0 if left else 2
	if _part == 2:
		for s in 3:
			var fill := clampf((meter - s * 100.0) / 100.0, 0.0, 1.0)
			var sx0 := x0 + s * 50.0
			_chalk(Vector2(sx0 if left else W - sx0 - 44.0, by), 44.0, fill, s, left)
		return
	_txt(Vector2(x0 + 2.0 if left else W - x0 - 2.0, by - 11.0), "SUPER", 9, Color("b9b2cc"), "label", al, 2.5)
	var lvc := Color("fff1c9") if lv < 3 else Color("ffd24a")
	_txt(Vector2(x0 + 44.0 if left else W - x0 - 44.0, by - 11.0), "LV %d" % lv, 13, lvc, "label", al, 3.0, {"skew": 0.12})


## Assist stopwatch and state badges (own canvas item: their text is the dear part, and they change only about once a second).
func _watch(tm, i: int) -> void:
	var left := i == 0
	var main = _main(tm)
	if main == null or bool(g(main, "is_boss", false)):
		return
	var by := 342.0
	var x0 := 10.0
	var sx := x0 + 150.0
	var maxa: int = int(g(tm, "max_active", 1))
	var mem: Array = g(tm, "members", [])
	if maxa <= 1 and mem.size() > 1:
		var cd := float(g(tm, "assist_cd", 0.0))
		var cdm := float(g(tm, "assist_cd_max", 8.0))
		var ax := sx + 12.0
		_stopwatch(Vector2(ax if left else W - ax, by + 2.0), cd, cdm)
	# state badges
	var bx := x0 + 2.0
	var bby := by - 28.0
	if float(g(tm, "gaze_locked", 0.0)) > 0.0:
		_badge(Vector2(bx if left else W - bx, bby), "TAG LOCKED", RED, left)
		bby -= 17.0
	var bb := _bb(tm, main)
	if bb > 0.0:
		_badge(Vector2(bx if left else W - bx, bby), "BACKBENCHER! %d" % ceili(bb), Color("ff7a1a"), left)


func _chalk(p: Vector2, w: float, fill: float, idx: int, left: bool) -> void:
	var a := p + Vector2(4, 0)
	var b := p + Vector2(w - 4, -3)
	var full := fill >= 0.999
	if full:
		var gp := 0.5 + 0.5 * (1.0 if int(t * 6.0) % 2 == 0 else 0.0)
		Ink.capsule(self, a, b, 6.5, 6.5, Color(1, 0.95, 0.6, 0.35 * gp), 0.0)
	Ink.capsule(self, a, b, 4.2, 4.2, Color("3b3450"), 1.2)
	if fill > 0.0:
		var chalk: Color = [Color("fff1c9"), Color("ffe27a"), Color("ffb347")][idx]
		var fa := a.lerp(b, 0.0)
		var fb := a.lerp(b, fill)
		if not left:
			fa = b
			fb = b.lerp(a, fill)
		Ink.capsule(self, fa, fb, 3.6, 3.6, chalk, 0.0)
		draw_line(fa + Vector2(0, -1.6), fb + Vector2(0, -1.6), Color(1, 1, 1, 0.55), 1.0, true)
		for q in 4:
			var tt := Ink._r(idx + 3.0, q)
			Ink.dot(self, fa.lerp(fb, tt) + Vector2(0, 1.0), 0.6, Color(0, 0, 0, 0.18))
	if full:
		var tip := b if left else a
		if int(t * 6.0) % 3 != 0:
			Ink.star(self, tip + Vector2(left as int * 4 - 2, -9), 4.5, Color.WHITE, 0.8, 4, 0.4)


func _stopwatch(c: Vector2, cd: float, cdm: float) -> void:
	var ready := cd <= 0.0
	var r := 10.0
	draw_rect(Rect2(c + Vector2(-2, -r - 4.5), Vector2(4, 4)), Ink.INK)
	draw_rect(Rect2(c + Vector2(-1, -r - 3.5), Vector2(2, 3)), Color("d6d0e0"))
	var glow := ready and int(t * 6.0) % 2 == 0
	if glow:
		Ink.dot(self, c, r + 3.5, Color(1, 0.85, 0.3, 0.4))
	Ink.dot(self, c, r + 1.4, Ink.INK)
	Ink.dot(self, c, r, Color("d6d0e0"))
	Ink.dot(self, c, r - 2.0, GOLD if ready else Color("2b2538"))
	if not ready:
		var f := clampf(cd / maxf(0.1, cdm), 0.0, 1.0)
		var pts := PackedVector2Array([c])
		for i in 13:
			pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * f * i / 12.0) * (r - 2.0))
		Ink._fill(self, pts, Color("e0302a"))
		_txt(c + Vector2(0, 13), str(ceili(cd)), 9, Color.WHITE, "label", 1, 2.5)
	else:
		draw_line(c, c + Vector2(2.5, -4.5), Ink.INK, 1.6, true)
		draw_line(c, c + Vector2(3.5, 1.0), Ink.INK, 1.6, true)
		_txt(c + Vector2(0, 13), "ASSIST", 8, GOLD, "label", 1, 2.5)


func _badge(p: Vector2, text: String, col: Color, left: bool) -> void:
	var w := Ink.text_w(text, 11, "label") + 14.0
	var x := p.x if left else p.x - w
	var pts := PackedVector2Array([Vector2(x + 3, p.y - 11), Vector2(x + w + 3, p.y - 11), Vector2(x + w - 3, p.y + 3), Vector2(x - 3, p.y + 3)])
	var wob := 1.0 if int(t * 10.0) % 2 == 0 else 0.0
	Ink.poly(self, pts, col, 1.6)
	Ink.letter(self, Vector2(x + w * 0.5, p.y - 0.5), text, 11, Color.WHITE, {"kind": "label", "align": 1, "outline": 2.0, "skew": 0.1, "rot": -0.02 * wob})


func _bell(c: Vector2) -> void:
	# c = pivot (top of the bell). Brass bell ~38 wide, swings when < 10 s.
	var tl := float(g(arena, "time_left", 99.0))
	var urgent := tl < 10.0 and tl > 0.0
	var rot := 0.0
	if urgent:
		rot = sin(floorf(t * 24.0) / 24.0 * 18.0) * 0.3
	var xf := Transform2D(rot, c)
	var local := PackedVector2Array()
	for i in 15:
		var a := PI + PI * i / 14.0
		local.append(Vector2(0, 19) + Vector2(cos(a) * 17.0, sin(a) * 16.0))
	for q in [Vector2(17, 27), Vector2(22, 33), Vector2(23, 37), Vector2(-23, 37), Vector2(-22, 33), Vector2(-17, 27)]:
		local.append(q)
	var pts := PackedVector2Array()
	for q in local:
		pts.append(xf * q)
	var brass := Color("d9a53a")
	Ink.dot(self, xf * Vector2(0, 40), 5.5, Ink.INK)
	Ink.dot(self, xf * Vector2(0, 40), 4.2, Color("7a4a2a"))
	Ink.dot(self, xf * Vector2(0, 1), 5.0, Ink.INK)
	Ink.dot(self, xf * Vector2(0, 1), 3.7, brass.lightened(0.2))
	Ink.poly(self, pts, brass, 1.8)
	var sh := PackedVector2Array([xf * Vector2(8, 5), xf * Vector2(16, 17), xf * Vector2(17, 27), xf * Vector2(22, 33), xf * Vector2(23, 37), xf * Vector2(11, 37), xf * Vector2(10, 26)])
	Ink._fill(self, sh, Ink.shade(brass, 0.3))
	var hl := PackedVector2Array([xf * Vector2(-12, 9), xf * Vector2(-7, 4), xf * Vector2(-9, 18), xf * Vector2(-12, 25)])
	Ink._fill(self, hl, Color("fff0b0"))
	var band := PackedVector2Array([xf * Vector2(-17, 28), xf * Vector2(17, 28), xf * Vector2(21, 34), xf * Vector2(-21, 34)])
	Ink._fill(self, band, brass.lightened(0.2))
	Ink._outline(self, pts, 1.4, Ink.INK)
	var txt := "--"
	if tl < 900.0:
		txt = str(int(ceil(maxf(tl, 0.0))))
	# number plate on the dome
	var plate := PackedVector2Array()
	for q in Ink._ellipse_pts(Vector2(0, 19), 11.0, 10.0, 16):
		plate.append(xf * q)
	Ink.poly(self, plate, Color("fff1c9"), 1.2)
	var tcol := Ink.INK
	if urgent:
		tcol = RED if int(t * 6.0) % 2 == 0 else Color("7a0f10")
	var tp := c + Vector2(0, 25.5).rotated(rot)
	Ink.letter(self, tp, txt, 17 if txt.length() < 3 else 13, tcol, {"kind": "label", "align": 1, "rot": rot, "outline": 0.0})


func _combos() -> void:
	for i in 2:
		var c: Dictionary = _cmb[i]
		if c["hold"] <= 0.0 or c["shown"] < 2:
			continue
		var n: int = c["shown"]
		var cx := 566.0 if i == 0 else 74.0
		var a: float = clampf(c["hold"] / 0.25, 0.0, 1.0)
		var pop: float = floorf(c["pop"] * 24.0) / 24.0
		var sc := 1.0 + pop / 0.22 * 0.55
		var col := GOLD
		var lab := ""
		var lsz := 20.0
		if n >= 13:
			lab = "FULL MARKS!!"; col = Color("5be37d"); lsz = 26.0
		elif n >= 10:
			lab = "ZABARDAST!"; col = Color("ff4f8b"); lsz = 25.0
		elif n >= 7:
			lab = "PAKKA!"; col = Color("ff7a1a"); lsz = 23.0
		elif n >= 4:
			lab = "GOOD!"; col = GOLD; lsz = 21.0
		var wob := (1.0 if int(t * 12.0) % 2 == 0 else -1.0) * (0.02 if n >= 10 else 0.0)
		var base := Vector2(cx, 152.0 + (62.0 if "tutorial" in g(arena, "cfg", {}).get("hazards", []) else 0.0))  # below the training card
		# halftone burst plate behind the number
		if _part == 5:
			Ink.poly(self, Ink.star_pts(base + Vector2(0, -16), 34.0, 52.0, 10, 0.1 + int(t * 6.0) * 0.07, 0.0, 1), Color(Ink.INK, 0.8 * a), 0.0)
			continue
		_txt(base + Vector2(0, 14.0 * sc - 14.0), str(n), 52, Color(col, a), "display", 1, 5.0, {"skew": 0.16, "rot": -0.06 + wob, "scale": sc, "shadow": Vector2(3, 3), "outline_col": Color(Ink.INK, a), "shadow_col": Color(Ink.INK, a)})
		_txt(base + Vector2(0, 32), "HITS", 17, Color(1, 1, 1, a), "label", 1, 3.5, {"skew": 0.12, "outline_col": Color(Ink.INK, a)})
		if lab != "":
			_txt(base + Vector2(0, 56), lab, lsz * (1.0 + pop * 1.2), Color(col, a), "display", 1, 4.0, {"skew": 0.2, "rot": 0.05 - wob, "shadow": Vector2(2, 2), "outline_col": Color(Ink.INK, a), "shadow_col": Color(Ink.INK, a)})
		var teams = g(arena, "teams", [])
		var dm := float(g(teams[i], "combo_dmg", 0.0)) if i < teams.size() else 0.0
		if dm > 0.0:
			_txt(base + Vector2(0, 72), "%d DMG" % int(dm), 12, Color(0.9, 0.9, 1.0, a), "body", 1, 3.0, {"outline_col": Color(Ink.INK, a)})


func _gaze(y: float) -> void:
	var gz = g(arena, "gaze", {})
	if not bool(g(gz, "on", false)):
		return
	var c := Vector2(320, y)
	var f := int(t * 12.0)
	for i in 8:
		var a := -PI / 2.0 + (i - 3.5) * 0.28
		var l0 := 22.0 + (4.0 if (f + i) % 2 == 0 else 0.0)
		Ink.stroke(self, [c + Vector2.from_angle(a) * l0, c + Vector2.from_angle(a) * (l0 + 8.0)], 2.2, 0.8, Ink.INK)
	var lens := PackedVector2Array()
	for i in 17:
		var u := float(i) / 16.0
		lens.append(c + Vector2(lerpf(-22, 22, u), -sin(PI * u) * 11.0))
	for i in range(15, 0, -1):
		var u := float(i) / 16.0
		lens.append(c + Vector2(lerpf(-22, 22, u), sin(PI * u) * 11.0))
	Ink.poly(self, lens, Color("fff1c9"), 1.8)
	var ip := c + Vector2(sin(t * 2.0) * 6.0, 0)
	Ink.dot(self, ip, 8.0, Ink.INK)
	Ink.dot(self, ip, 6.6, RED)
	Ink.dot(self, ip, 3.0, Ink.INK)
	Ink.dot(self, ip + Vector2(-2, -2), 1.3, Color.WHITE)
	Ink.stroke(self, [c + Vector2(-24, -14), c + Vector2(0, -20), c + Vector2(24, -12)], 3.5, 1.5, Ink.INK)
	_txt(c + Vector2(0, 28), "WATCHED!", 11, RED, "label", 1, 3.0, {"skew": 0.14})


func _callouts() -> void:
	var cos_ = g(arena, "callouts", [])
	var y := 250.0 if not _banners.is_empty() else (200.0 if "tutorial" in g(arena, "cfg", {}).get("hazards", []) else 104.0)  # never overlap the banner band
	for co in cos_:
		var t0 := maxf(0.01, float(g(co, "t0", 1.0)))
		var tr := float(g(co, "t", 0.0))
		var age := t0 - tr
		var fr := floorf(age * 24.0) / 24.0
		var sc := 1.0
		if fr < 0.12:
			sc = lerpf(1.5, 1.0, fr / 0.12)
		elif fr < 0.2:
			sc = lerpf(1.0, 1.12, (fr - 0.12) / 0.08)
		elif fr < 0.28:
			sc = lerpf(1.12, 1.0, (fr - 0.2) / 0.08)
		var al := clampf(tr / 0.2, 0.0, 1.0)
		var col: Color = g(co, "col", Color.WHITE)
		var text: String = str(g(co, "text", ""))
		var sz := 26.0
		sz *= minf(1.0, 590.0 / (Ink.text_w(text, 26, "display") * maxf(sc, 1.0) + 24.0))  # long callouts ("IOU! NEXT SPECIAL FREE") must stay on screen
		# slanted ink slash behind for legibility
		_txt(Vector2(320, y), text, sz, Color(col, al), "display", 1, 5.0, {"skew": 0.22, "rot": -0.05, "scale": sc, "shadow": Vector2(3, 3), "outline_col": Color(Ink.INK, al), "shadow_col": Color(Ink.INK, al)})
		y += 32.0


func _draw_banner() -> void:
	if _banners.is_empty():
		return
	var b: Dictionary = _banners[0]
	var tt: float = floorf(b["t"] * 24.0) / 24.0
	var dur: float = b["dur"]
	var enter := clampf(tt / 0.16, 0.0, 1.0)
	var exit := clampf((dur - tt) / 0.18, 0.0, 1.0)
	var ease_in := 1.0 - pow(1.0 - enter, 3.0)
	var hh := 36.0 * ease_in * (exit if exit < 1.0 else 1.0)
	var cy := 100.0  # high enough that fighter speech balloons (head height) stay readable under it
	var col: Color = b["col"]
	var sl := 22.0
	var band := PackedVector2Array([Vector2(-30, cy - hh), Vector2(W + 30, cy - hh - sl * 0.6), Vector2(W + 30, cy + hh), Vector2(-30, cy + hh + sl * 0.6)])
	Ink.poly(self, band, Color("1d1730"), 0.0)
	Ink.halftone(self, Rect2(0, cy - hh, W, maxf(hh * 2.0, 1.0)), Color(col, 0.28), 6.0, 0.35)
	var edge_t := PackedVector2Array([band[0], band[1], band[1] + Vector2(0, 4), band[0] + Vector2(0, 4)])
	var edge_b := PackedVector2Array([band[3], band[2], band[2] - Vector2(0, 4), band[3] - Vector2(0, 4)])
	Ink._fill(self, edge_t, col)
	Ink._fill(self, edge_b, col)
	var slide := (1.0 - ease_in) * 380.0
	var slideout := (1.0 - exit) * -380.0
	var sc := 1.0 + (1.0 - ease_in) * 1.6 + (0.06 if enter >= 1.0 and tt < 0.3 else 0.0)
	var big := 56.0
	var sub: String = b["sub"]
	var ty := cy + (6.0 if sub == "" else -2.0)
	if hh > 12.0:
		_txt(Vector2(320 + slide + slideout, ty + 14.0), b["text"], big, col, "display", 1, 6.0, {"skew": 0.2, "rot": -0.04, "scale": sc, "shadow": Vector2(4, 4)})
		if sub != "":
			_txt(Vector2(320 - slide * 0.5 + slideout, cy + 36.0), sub, 16, Color("fff1c9"), "label", 1, 3.0, {"skew": 0.12})


func _screen_fx() -> void:
	var fl := float(g(arena, "flash", 0.0))
	if fl > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(g(arena, "flash_col", Color.WHITE), clampf(fl * 0.8, 0.0, 1.0)))
	var re := float(g(arena, "red_edge", 0.0))
	if re > 0.0:
		var a := 0.55 + (0.25 if int(t * 10.0) % 2 == 0 else 0.0)
		var cr := Color(0.9, 0.12, 0.1, a)
		var z := 9.0
		var top := PackedVector2Array([Vector2(0, 0), Vector2(W, 0)])
		for i in range(40, -1, -1):
			top.append(Vector2(W * i / 40.0, z + (4.0 if i % 2 == 0 else -2.0)))
		Ink._fill(self, top, cr)
		var bot := PackedVector2Array([Vector2(0, H), Vector2(W, H)])
		for i in range(40, -1, -1):
			bot.append(Vector2(W * i / 40.0, H - z - (4.0 if i % 2 == 0 else -2.0)))
		Ink._fill(self, bot, cr)
		Ink._fill(self, PackedVector2Array([Vector2(0, 0), Vector2(z, 0), Vector2(z, H), Vector2(0, H)]), cr)
		Ink._fill(self, PackedVector2Array([Vector2(W - z, 0), Vector2(W, 0), Vector2(W, H), Vector2(W - z, H)]), cr)
		_txt(Vector2(320, 98), "PT WHISTLE!", 26, Color("ff4040"), "display", 1, 4.0, {"skew": 0.2, "rot": -0.04, "shadow": Vector2(3, 3)})

